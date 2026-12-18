-- Ice Blast geometry only. Public motion/control, no movement or macro orders.
local X={}
local Ground=require(GetScriptDirectory()..'/FuncLib/systems/ground_timing')
function X.Point(p)return p and type(p.x)=='number'and type(p.y)=='number'and p.x==p.x and p.y==p.y end
function X.Distance(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function add(p,v,t)return Vector(p.x+v.x*t,p.y+v.y*t,p.z)end
local function valid(b,t)
 return t and not t:IsNull()and t:IsAlive()and t:IsHero()and t:CanBeSeen()
  and t:GetTeam()~=b:GetTeam()and not t:IsInvulnerable()
  and not require(GetScriptDirectory()..'/FuncLib/func_utils').IsSuspiciousIllusion(t)
end
local function special(a,k,f)local v=a:GetSpecialValueFloat(k);return v and v>0 and v or f end
function X.Profile(a)
 return {speed=special(a,'speed',1500),minimum=special(a,'radius_min',300),
  grow=special(a,'radius_grow',50),maximum=special(a,'radius_max',1000),cast=math.max(0,a:GetCastPoint())}
end
-- Current native trajectories: final ball starts at the CURRENT caster position,
-- at max(750, distance/1.75). See native mechanics evidence; not a tracer delay.
function X.BlastDelay(origin,point)return math.min(1.75,X.Distance(origin,point)/750)end
function X.Radius(p,origin,point)return math.min(p.maximum,p.minimum+X.Distance(origin,point)/p.speed*p.grow)end
function X.Enemies(b)
 local out={}
 for _,t in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if valid(b,t)then out[#out+1]=t end
  if #out>=5 then break end
 end
 return out
end
local function predict(t,eta)return Ground.Predict(t,math.max(0,eta),Ground.ControlLeft(t))end
local function weight(b,t,preferred)
 local w=t==preferred and 1.45 or 1
 if t:GetHealth()/math.max(1,t:GetMaxHealth())<.4 then w=w+.2 end
 return w
end
function X.Coverage(b,p,origin,point,enemies,eta,preferred)
 local radius=X.Radius(p,origin,point);local score,count=0,0
 for _,t in ipairs(enemies)do
  if X.Distance(point,predict(t,eta))<=radius-25 then
   count=count+1;score=score+weight(b,t,preferred)
  end
 end
 return score,count,radius
end
function X.Select(b,a,Fu)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()then return nil end
 local p=X.Profile(a);local origin=b:GetLocation()
 local fight=Fu.GetTeamFightLocation(b)
 local preferred=Fu.GetProperTarget(b)
 local attacking=Fu.IsGoingOnSomeone(b)
 local localFight=Fu.IsInTeamFight(b,1600)
 if not fight and not localFight and not attacking then return nil end
 local enemies={}
 for _,t in ipairs(X.Enemies(b))do
  if fight and X.Distance(t:GetLocation(),fight)<=1800
   or localFight and X.Distance(t:GetLocation(),origin)<=1800
   or attacking and t==preferred then enemies[#enemies+1]=t end
 end
 if #enemies==0 then return nil end
 local points={}
 for _,t in ipairs(enemies)do
  local q=t:GetLocation()
  for i=1,4 do
   local eta=p.cast+X.Distance(origin,q)/p.speed+X.BlastDelay(origin,q)
   q=predict(t,eta)
  end
  points[#points+1]=q
 end
 local n=#points
 for i=1,n do for j=i+1,n do
  if X.Distance(points[i],points[j])<=p.maximum*2 then
   points[#points+1]=Vector((points[i].x+points[j].x)/2,(points[i].y+points[j].y)/2,points[i].z)
  end
 end end
 local best,bestScore
 for _,q in ipairs(points)do
  local eta=p.cast+X.Distance(origin,q)/p.speed+X.BlastDelay(origin,q)
  local score,count=X.Coverage(b,p,origin,q,enemies,eta,preferred)
  if count>0 and(not bestScore or score>bestScore)then best,bestScore=q,score end
 end
 return best
end
-- Choose a release along the already fixed tracer ray. Do not chase targets.
function X.ReleaseNow(b,s,trace)
 local p=s.profile;local v=trace.velocity
 local speed=v and math.sqrt(v.x*v.x+v.y*v.y)or 0
 if speed<1 then return false end
 local q=trace.location
 local left=((s.goal.x-q.x)*v.x+(s.goal.y-q.y)*v.y)/(speed*speed)
 local enemies=X.Enemies(b)
 local deltas={0,.1,.2,.4,.7,1,1.5,2}
 if left>0 then deltas[#deltas+1]=left end
 for _,t in ipairs(enemies)do
  local loc=t:GetLocation()
  local dt=((loc.x-q.x)*v.x+(loc.y-q.y)*v.y)/(speed*speed)
  if dt>0 then deltas[#deltas+1]=dt end
 end
 local bestTime,bestScore=0,-1
 for _,dt in ipairs(deltas)do
  if dt>=0 and dt<=math.max(0,left)+.8 then
   local point=add(q,v,dt)
   local eta=dt+X.BlastDelay(b:GetLocation(),point)
   local score=X.Coverage(b,p,s.origin,point,enemies,eta,s.preferred)
   score=score-dt*.04
   if score>bestScore+.005 then bestScore,bestTime=score,dt end
  end
 end
 -- With no new public target evidence, honor the accepted launch goal. A missed
 -- sample cannot trap the spell forever after the tracer has passed that goal.
 if bestScore>0 and bestTime<=.05 then return true end
 return left<=.05 and(bestScore<=0 or left<-.8)
end
return X
