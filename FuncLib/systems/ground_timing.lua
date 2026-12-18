-- Refine an existing combat cast only: no movement, task or cast ownership.
local X={}
local supported={abyssal_underlord_firestorm=true,abyssal_underlord_pit_of_malice=true,
 bloodseeker_blood_bath=true,dragon_knight_breathe_fire=true,dragon_knight_fireball=true}
local history={}
local function motionKey(t)
 if t.GetEntityIndex then return 'entity:'..t:GetEntityIndex()end
 -- Bot handles can be recreated between queries; player/name stays stable.
 -- Without an entity index, Meepo bodies cannot be distinguished safely.
 local name=t:GetUnitName()
 if name=='npc_dota_hero_meepo'then return nil end
 return t:GetPlayerID()..':'..name..':'..tostring(t:HasModifier('modifier_arc_warden_tempest_double'))
end
local extraRoots={'modifier_abyssal_underlord_pit_of_malice_ensare','modifier_rod_of_atos_debuff',
 'modifier_gungnir_debuff','modifier_dragon_knight_dragon_tail',
 'modifier_treant_overgrowth','modifier_ancientapparition_coldfeet_freeze'}
local function dist(p,q)local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function at(p,x,y)return Vector(p.x+x,p.y+y,p.z)end
local function mix(p,q,f)return at(p,(q.x-p.x)*f,(q.y-p.y)*f)end
local function special(a,k,f)local v=a:GetSpecialValueFloat(k);return v and v>0 and v or f end
local function visible(t,b)
 return t and not t:IsNull()and t:IsAlive()and t:CanBeSeen()and t:IsHero()
  and t:GetTeam()~=b:GetTeam()and not t:IsInvulnerable()
  and not require(GetScriptDirectory()..'/FuncLib/func_utils').IsSuspiciousIllusion(t)
end
function X.ControlLeft(t)
 local r=require(GetScriptDirectory()..'/FuncLib/systems/control_chain').Remaining(t)
 for _,n in ipairs(extraRoots)do local i=t:GetModifierByName(n)
  if i and i>=0 then r=math.max(r,t:GetModifierRemainingDuration(i))end
 end
 return r
end
local function observe(t)
 local now=DotaTime();local key=motionKey(t);local h=key and history[key]
 local p=t:GetLocation()
 if not h then h={x=p.x,y=p.y,at=now,readAt=now};if key then history[key]=h end;return h end
 h.readAt=now;h.controlled=t:IsStunned()or t:IsRooted()or t:IsHexed()or t:IsNightmared()
 local dt=now-h.at
 if dt>1 then h.vx,h.vy,h.moving,h.moves=nil,nil,nil,nil end
 if dt>0 and dt<.12 and dist(p,Vector(h.x,h.y,p.z))>math.max(180,t:GetCurrentMovementSpeed()*dt*1.8)then
  h.vx,h.vy,h.moving,h.moves=nil,nil,nil,nil;h.x,h.y,h.at=p.x,p.y,now
 end
 if dt>=.12 then
  local dx,dy=p.x-h.x,p.y-h.y;local d=math.sqrt(dx*dx+dy*dy)
  if dt<=.8 and d>5 and d/dt<=math.max(650,t:GetCurrentMovementSpeed()*1.45)then
   local vx,vy=dx/dt,dy/dt
   local aligned=h.vx and(vx*h.vx+vy*h.vy)>0.8*math.sqrt((vx*vx+vy*vy)*(h.vx*h.vx+h.vy*h.vy))
   h.moves=aligned and(h.moves or 0)+1 or 1
   h.vx,h.vy=vx,vy;h.moving=now
  elseif d>math.max(180,t:GetCurrentMovementSpeed()*dt*1.8)then
   h.vx,h.vy,h.moving,h.moves=nil,nil,nil,nil -- A blink is not a running velocity.
  end
  h.x,h.y,h.at=p.x,p.y,now
 end
 return h
end
function X.Update(b)
 if not b or b:IsNull()or not b:IsAlive()or DotaTime()<(b._groundSampleAt or-1)then return end
 b._groundSampleAt=DotaTime()+.12
 for _,t in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if visible(t,b)then observe(t)end
 end
end
function X.Predict(t,seconds,knownControl)
 local p=t:GetLocation();local h=observe(t);local control=knownControl or X.ControlLeft(t)
 if control>=seconds then return p end
 local dt=math.max(0,seconds-control)
 local disabled=t:IsStunned()or t:IsRooted()or t:IsHexed()or t:IsNightmared()
 if disabled then
  if control<=0 then return p end -- Unknown control duration is not an immediate release.
  if h.moving and(DotaTime()-h.moving<=2.8 or h.controlled)and h.vx then return at(p,h.vx*dt,h.vy*dt)end
  return p -- No invented direction after an unobserved control.
 end
 local q=t:GetExtrapolatedLocation(dt)
 -- Some native motion orders report an idle extrapolation despite visible movement.
 -- Use two consistent, recent position samples only when that report contradicts them.
 if h.vx and(h.moves or 0)>=2 and h.moving and DotaTime()-h.moving<=.35 then
  local distance=math.sqrt(h.vx*h.vx+h.vy*h.vy)*dt
  if not q or dist(p,q)<distance*.45 then q=at(p,h.vx*dt,h.vy*dt)end
 end
 -- Stop/turn uncertainty limits distant predictions for persistent ground zones.
 return q or p
end
function X.Profile(b,a)
 local n=a:GetName();if not supported[n]then return nil end
 local p={name=n,range=math.max(0,a:GetCastRange()),cast=math.max(0,a:GetCastPoint()),radius=special(a,'radius',1)}
 if n=='bloodseeker_blood_bath'then p.hit=p.cast+special(a,'delay',2.6)
 elseif n=='abyssal_underlord_firestorm'then
  p.hit=p.cast;p.count=special(a,'wave_count',6);p.interval=special(a,'wave_interval',1)
  -- Current Bot API hides the consumed shard modifier; Firestorm exposes
  -- its actual upgraded unit-target capability (48 -> 56) after consumption.
  if math.floor(a:GetBehavior()/8)%2==1 then p.count=p.count+special(a,'shard_wave_count_bonus',3);p.interval=p.interval*(1-special(a,'shard_wave_interval_reduction',25)/100)end
 elseif n=='dragon_knight_fireball'then
  p.hit=p.cast;p.count=math.min(12,math.ceil(special(a,'duration',6)/special(a,'burn_interval',.5)));p.interval=special(a,'burn_interval',.5)
 elseif n=='dragon_knight_breathe_fire'then
  p.length=special(a,'range',750);p.start=special(a,'start_radius',150);p.radius=special(a,'end_radius',250);p.speed=special(a,'speed',1050);p.hit=p.cast
 else p.hit=p.cast end
 return p
end
local function legal(t,b,a)
 if not visible(t,b)or t:IsMagicImmune()then return false end
 local sleep=require(GetScriptDirectory()..'/FuncLib/systems/nightmare_policy')
 return not sleep.Protected(b,t)and not t:HasModifier('modifier_necrolyte_reapers_scythe')
end
local function clamp(b,p,r)
 local o=b:GetLocation();local d=dist(o,p)
 return d>r and mix(o,p,r/math.max(d,1))or p
end
local function inside(p,q,r)return dist(p,q)<=r-12 end
local function weight(b,t,p)
 local w=1
 if t==(p.preferred or b:GetTarget())then w=w+.4 end
 if p.name=='dragon_knight_breathe_fire'and not t:HasModifier('modifier_dragonknight_breathefire_reduction')then
  local victim=t:GetAttackTarget()
  if victim and not victim:IsNull()and victim:GetTeam()==b:GetTeam()and victim:IsHero()then
   w=w+math.min(1.5,t:GetEstimatedDamageToTarget(false,victim,2,DAMAGE_TYPE_PHYSICAL)/math.max(1,victim:GetHealth()))
  end
 end
 return w
end
local function predicted(t,dt,p)
 local cache=p.pred[t];local k=math.floor(dt*1000+.5)
 if not cache[k]then cache[k]=X.Predict(t,dt,p.controls[t])end
 return cache[k]
end
local function coverage(b,t,point,p)
 local r=p.radius;local pos=t:GetLocation()
 if p.name=='dragon_knight_breathe_fire'then
  local origin=b:GetLocation();local d=dist(origin,point);if d<1 then return 0 end
  local q=predicted(t,p.cast+math.min(p.length,dist(origin,pos))/p.speed,p)
  local dx,dy=(point.x-origin.x)/d,(point.y-origin.y)/d
  local x,y=q.x-origin.x,q.y-origin.y;local along=x*dx+y*dy
  local side=math.abs(x*dy-y*dx)
  if along<0 or along>p.length+p.radius then return 0 end
  if along>p.length then return dist(q,at(origin,dx*p.length,dy*p.length))<=p.radius-10 and 1 or 0 end
  return side<=p.start+(p.radius-p.start)*along/p.length-10 and 1 or 0
 end
 if p.name=='bloodseeker_blood_bath'then
  local future=predicted(t,p.hit,p)
  if t:HasModifier('modifier_bloodseeker_rupture')then
   return(inside(point,pos,r)and .6 or 0)+(inside(point,future,r)and .4 or 0)
  end
  return inside(point,future,r)and 1 or 0
 end
 if p.name=='abyssal_underlord_pit_of_malice'then
  -- Cover both entry and the visible escape corridor; do not infer hidden goals.
  local q=predicted(t,p.hit,p);local exit=predicted(t,p.hit+.9,p)
  return(inside(point,q,r)and 1 or 0)+(inside(point,exit,r)and .6 or 0)
 end
 local total,score=0,0
 for i=0,(p.count or 1)-1 do
  local dt=p.hit+i*(p.interval or 1);local confidence=1/(1+math.max(0,dt-2)*.65)
  local q=predicted(t,math.min(dt,3.5),p)
  total=total+confidence
  if inside(point,q,r)then score=score+confidence end
 end
 return score/math.max(1,total)
end
-- This never creates a cast. The caller has already accepted its mana/mode rules.
function X.Refine(b,a,original,preferred)
 if not b or not a or a:IsNull()or a:IsItem()or not original or not original.x then return original end
 local p=X.Profile(b,a);if not p or p.range<=0 then return original end
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 local actor=GetBot()
 if not actor or actor:IsNull()or actor:GetTeam()~=b:GetTeam()or actor:GetPlayerID()~=b:GetPlayerID()then actor=b end
 if not(Fu.IsGoingOnSomeone(actor)or Fu.IsRetreating(actor)or Fu.IsInTeamFight(actor,1200))then return original end
 p.preferred=preferred
 X.Update(b)
 local enemies={}
 for _,t in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if legal(t,b,a)and dist(b:GetLocation(),t:GetLocation())<=p.range+p.radius+150 then enemies[#enemies+1]=t end
  if #enemies>=5 then break end
 end
 p.controls={}
 for _,t in ipairs(enemies)do p.controls[t]=X.ControlLeft(t)end
 -- Do not turn farming, Roshan, or unrelated ground casts into hero casts.
 local combat=false
 for _,t in ipairs(enemies)do if dist(original,t:GetLocation())<=p.radius+100
   or dist(original,X.Predict(t,p.hit,p.controls[t]))<=p.radius+100 then combat=true;break end end
 if not combat then return original end
 p.pred={};p.weights={}
 for _,t in ipairs(enemies)do p.pred[t]={};p.weights[t]=weight(b,t,p)end
 local points={clamp(b,original,p.range)};local anchors={}
 for _,t in ipairs(enemies)do
  local near=t:GetLocation();local horizon=p.hit
  if p.name=='dragon_knight_breathe_fire'then horizon=p.cast+math.min(p.length,dist(b:GetLocation(),near))/p.speed
  elseif p.name=='abyssal_underlord_pit_of_malice'then horizon=p.hit+.6
  elseif p.count then horizon=p.hit+math.min(1.8,(p.count-1)*p.interval*.5)end
  local future=X.Predict(t,horizon,p.controls[t])
  anchors[#anchors+1]=future
  points[#points+1]=clamp(b,future,p.range);points[#points+1]=clamp(b,near,p.range)
  points[#points+1]=clamp(b,mix(near,future,.5),p.range)
 end
 for i=1,#anchors do for j=i+1,#anchors do
  if dist(anchors[i],anchors[j])<=p.radius*1.8 then points[#points+1]=clamp(b,mix(anchors[i],anchors[j],.5),p.range)end
 end end
 local best,score=points[1],-1
 for _,point in ipairs(points)do
  local s=0
  for _,t in ipairs(enemies)do s=s+coverage(b,t,point,p)*p.weights[t]end
  if s>score+.015 then score,best=s,point end
 end
 -- Never move a cast point just to place an area with zero predicted benefit.
 return score>0 and best or original
end
return X
