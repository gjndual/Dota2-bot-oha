-- Native visible Chaos Meteor packets report radius zero. Read the visible spell
-- radius instead; no hidden aim/thinker coordinates, no strategic task changes.
local X={Revision='B324-visible-meteor-path-coordination'}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Point(p)return p and type(p.x)=='number'and type(p.y)=='number'and p.x==p.x and p.y==p.y end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Own(b)local o=GetBot();return o and V(b)and not b:IsBuilding()and(b==o or b:GetPlayerID()==o:GetPlayerID()and b:GetTeam()==o:GetTeam())end
local function Free(b)return Own(b)and not b:IsInvulnerable()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()and not b:IsStunned()and not b:IsRooted()and not b:IsHexed()and b:NumQueuedActions()==0 and not b:HasModifier('modifier_bloodseeker_rupture')and not b:HasModifier('modifier_batrider_flaming_lasso')end
local function Burn(b)
 local best=0
 if b:HasModifier('modifier_invoker_chaos_meteor_burn')then
  for i=0,b:NumModifiers()-1 do if b:GetModifierName(i)=='modifier_invoker_chaos_meteor_burn'then best=math.max(best,b:GetModifierRemainingDuration(i))end end
 end
 return best
end
local function Possible(b)
 if not GetSelectedHeroName then return true end
 local now=DotaTime();local t=b._meteorRoster
 if t and now>=t.at and(now<t.next or t.possible and t.complete)then return t.possible end
 local possible,complete=false,true
 for _,id in ipairs(GetTeamPlayers(GetOpposingTeam())or{})do local n=GetSelectedHeroName(id)
  if not n or n==''then complete=false
  elseif n=='npc_dota_hero_invoker'or n=='npc_dota_hero_rubick'or n=='npc_dota_hero_morphling'then possible=true end
 end
 -- Unknown/ability-draft rosters remain eligible. Ordinary other lineups cost no scan.
 if GetGameMode and GAMEMODE_ABILITY_DRAFT and GetGameMode()==GAMEMODE_ABILITY_DRAFT then possible=true end
 b._meteorRoster={at=now,next=now+(complete and 10 or .5),complete=complete,possible=possible or not complete};return b._meteorRoster.possible
end
local function Hostile(b,p)
 local c=p.caster
 if c and not c:IsNull()then return c:GetTeam()~=b:GetTeam()end
 if GetTeamForPlayer and type(p.playerid)=='number'and p.playerid>=0 then local team=GetTeamForPlayer(p.playerid);return(team==2 or team==3)and team~=b:GetTeam()end
 return false
end
function X.Update(b,readPackets)
 if not Own(b)then return nil end
 local now=DotaTime();local s=b._meteorEvasion
 if not s or now<s.at then s={at=now,next=-999,packets={}};b._meteorEvasion=s end
 if now<s.next then return s end;s.next=now+.10;s.at=now;s.packets={}
 local burn=Burn(b);local was=s.burn or 0;local elapsed=now-(s.burnAt or now)
 local refresh=burn>0 and(was<=0 or burn>math.max(0,was-elapsed)+.12)
 if burn<=0 then s.burnStart=nil;s.lastContact=nil;s.burnYield=nil
 elseif refresh then s.burnStart=s.burnStart or now;s.lastContact=now end
 s.burn=burn;s.burnAt=now
 if not GetLinearProjectiles or not Possible(b)and burn<=0 then return s end
 for _,p in pairs((readPackets and readPackets()or GetLinearProjectiles())or{})do
  local a=p.ability
  if a and not a:IsNull()and a:GetName()=='invoker_chaos_meteor'and Point(p.location)and Point(p.velocity)
   and IsLocationVisible(p.location)and D(b:GetLocation(),p.location)<1900 and Hostile(b,p)then
   local speed=math.sqrt(p.velocity.x*p.velocity.x+p.velocity.y*p.velocity.y)
   if speed>=50 and speed<=1600 then
    local radius=type(p.radius)=='number'and p.radius>=100 and p.radius<=1000 and p.radius or 275
    -- Read upgraded actual AoE only from an actually visible caster.
    if p.caster and not p.caster:IsNull()and p.caster:CanBeSeen()then local actual=a:GetSpecialValueInt('area_of_effect');if actual>=100 and actual<=1000 then radius=math.max(radius,actual)end end
    radius=radius+b:GetBoundingRadius()+45
    local q=Vector(p.location.x,p.location.y,p.location.z)
    s.packets[#s.packets+1]={loc=q,tip=Vector(q.x+p.velocity.x*.75,q.y+p.velocity.y*.75,q.z),v=p.velocity,radius=radius,key=p.handle or tostring(p.caster)..':'..tostring(q.x)..':'..tostring(q.y)}
   end
  end
 end
 return s
end
local function Segment(p,a,z)
 local dx,dy=z.x-a.x,z.y-a.y;local t=math.max(0,math.min(1,((p.x-a.x)*dx+(p.y-a.y)*dy)/math.max(1,dx*dx+dy*dy)))
 local x,y=p.x-a.x-dx*t,p.y-a.y-dy*t;return math.sqrt(x*x+y*y)
end
local function Risk(s,p)local v=0;for _,m in ipairs(s.packets)do v=v+math.max(0,m.radius-Segment(p,m.loc,m.tip))end;return v end
local function RouteRisk(s,a,p)
 local value=0;for j=0,8 do local t=j/8;value=math.max(value,Risk(s,Vector(a.x+(p.x-a.x)*t,a.y+(p.y-a.y)*t,a.z)))end;return value
end
local function Cross(a,b,c)return(b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)end
local function Crossing(s,a,p)
 for _,m in ipairs(s.packets)do
  local gap=math.min(Segment(a,m.loc,m.tip),Segment(p,m.loc,m.tip),Segment(m.loc,a,p),Segment(m.tip,a,p))
  if Cross(a,p,m.loc)*Cross(a,p,m.tip)<0 and Cross(m.loc,m.tip,a)*Cross(m.loc,m.tip,p)<0 then gap=0 end
  if gap<m.radius then return true end
 end
 return false
end
local function Approaching(s,b,destination)
 local h=b:GetLocation();local n=math.max(1,D(h,destination));local speed=b:GetCurrentMovementSpeed();local vx,vy=(destination.x-h.x)*speed/n,(destination.y-h.y)*speed/n
 for _,m in ipairs(s.packets)do
  local x,y=h.x-m.loc.x,h.y-m.loc.y;local dx,dy=vx-m.v.x,vy-m.v.y;local den=dx*dx+dy*dy
  local t=den>0 and math.max(0,math.min(1.25,-(x*dx+y*dy)/den))or 0
  if(x+dx*t)^2+(y+dy*t)^2<m.radius*m.radius then return true end
 end
 return false
end
-- A clear endpoint is insufficient: running with a 300-speed meteor can
-- increase actual contact time. Compare the entire local walk to the current
-- intended walk/stand, using only observed native velocity and our own speed.
-- A Goal call scores many walks against the same immutable packet snapshot.
-- Cache only within that call; never reuse projected positions across frames.
local function ExposureSamples(s)
 local samples={}
 for i=0,22 do local t=i*.1;local row={};samples[i+1]=row
  for _,m in ipairs(s.packets)do row[#row+1]={m.loc.x,m.loc.y,m.v.x*t,m.v.y*t,m.radius,m.radius*m.radius+1}end
 end
 return samples
end
local function Exposure(s,b,goal,samples)
 local h=b:GetLocation();local length=D(h,goal);local speed=math.max(1,b:GetCurrentMovementSpeed());local walk=length/speed
 local vx,vy=(goal.x-h.x)*speed/math.max(1,length),(goal.y-h.y)*speed/math.max(1,length);local total=0;samples=samples or ExposureSamples(s)
 for i=0,22 do local t=i*.1;local moved=math.min(walk,math.max(0,t-.12));local x,y=h.x+vx*moved,h.y+vy*moved
  for _,m in ipairs(samples[i+1])do local dx,dy=x-m[1]-m[3],y-m[2]-m[4];local square=dx*dx+dy*dy
   -- Keep the original sqrt comparison near the boundary, including rounding.
   if square<m[6]then local d=math.sqrt(square);if d<m[5]then total=total+.1+(m[5]-d)*.00005 end end
  end
 end
 return total
end
local function Release(b,s)
 if b._hazardExitUntil==s.hazardUntil then b._hazardExitUntil=nil end
 s.goal=nil;s.hold=nil;s.hazardUntil=nil
end
function X.SafePoint(b,p)
 local s=X.Update(b);return not s or Risk(s,p)<=0
end
-- Pure path compatibility check for a different local evasion executor.
-- No walk or ownership is created; compare to the actual intended walk.
function X.SafeWalk(b,p,baseline,readPackets)
 if not Own(b)or not Point(p)then return false end
 local s=X.Update(b,readPackets);if not s or #s.packets==0 then return true end
 local samples=ExposureSamples(s)
 local here=b:GetLocation();local budget=Exposure(s,b,baseline or here,samples)
 -- An imminent linear hit must not be left unanswered just because escaping
 -- adds a little Meteor contact over a fast walk through an existing overlap.
 -- Only when already inside the visible ball, allow no worse than standing.
 for _,packet in ipairs(s.packets)do if D(here,packet.loc)<packet.radius then
  budget=math.max(budget,Exposure(s,b,here,samples));break
 end end
 return Exposure(s,b,p,samples)<=budget+.04
end
function X.Goal(b,destination,valid,readPackets)
 if not Free(b)then return nil end
 local s=X.Update(b,readPackets);if not s then return nil end
 local now=DotaTime();local here=b:GetLocation();local risk=Risk(s,here)
 local crossing=destination and Crossing(s,here,destination)and Approaching(s,b,destination)
 local fallback=#s.packets==0 and s.burn>0 and s.lastContact and now-s.lastContact<=.8 and s.burnStart and now-s.burnStart<=2.4
 if risk<=0 and not crossing and not fallback then Release(b,s);return nil end
 local samples=ExposureSamples(s)
 local originalExposure=Exposure(s,b,destination or here,samples)
 if s.goal and now<(s.hold or -1)and D(here,s.goal)>65 and valid(s.goal)and Risk(s,s.goal)==0
  and RouteRisk(s,here,s.goal)<=risk+45 and(#s.packets==0 or Exposure(s,b,s.goal,samples)<originalExposure-.04)then return s.goal end
 local angles={};for i=0,23 do angles[#angles+1]=i*math.pi/12 end
 for _,m in ipairs(s.packets)do local a=math.atan2(m.v.y,m.v.x);angles[#angles+1]=a+math.pi/2;angles[#angles+1]=a-math.pi/2;angles[#angles+1]=a+math.pi end
 local home=GetAncient(b:GetTeam());local foes=b:GetNearbyHeroes(1400,true,BOT_MODE_NONE)or{};local best,score
 for _,step in ipairs({180,260,360,520,700})do for _,angle in ipairs(angles)do
  local p=Vector(here.x+math.cos(angle)*step,here.y+math.sin(angle)*step,here.z)
  local exposure=Risk(s,p)==0 and RouteRisk(s,here,p)<=risk+45 and Exposure(s,b,p,samples)or nil
  if exposure and(#s.packets==0 or exposure<originalExposure-.08)and valid(p)then
   local value=-exposure*10000-step*.25-(destination and D(p,destination)*.04 or 0)
   if fallback and V(home)then value=value-D(p,home:GetLocation())*.04 end
   for _,e in ipairs(foes)do if V(e)and e:CanBeSeen()and not e:IsIllusion()then value=value-math.max(0,e:GetAttackRange()+220-D(p,e:GetLocation()))*.65 end end
   if not score or value>score then best,score=p,value end
  end
 end end
 if best then
  s.goal=best;s.hold=now+math.min(2.4,D(here,best)/math.max(1,b:GetCurrentMovementSpeed())+.2);s.hazardUntil=s.hold;b._hazardExitUntil=s.hazardUntil
  if now>=(s.logNext or -999)then s.logNext=now+1;print('[METEOR_EVASION] t='..now..' pid='..b:GetPlayerID()..' phase='..(fallback and'bounded_burn_exit'or'visible_rolling_exit')..' packets='..#s.packets..' risk='..risk)end
 end
 return best
end
return X
