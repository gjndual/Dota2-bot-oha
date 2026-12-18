-- Only public visible thinkers/ongoing-channel evidence. No enemy hidden-position queries.
local X={Revision='B324-visible-meteor-coordinated-local-exits'}
local Safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Controlled(b)local own=GetBot();return own and b and(b==own or b:GetPlayerID()==own:GetPlayerID()and b:GetTeam()==own:GetTeam())end
local function Free(b)return V(b)and Controlled(b)and not b:IsBuilding()and not b:IsInvulnerable()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()and not b:IsStunned()and not b:IsHexed()and not b:IsRooted()and not b:HasModifier('modifier_bloodseeker_rupture')and not b:HasModifier('modifier_batrider_flaming_lasso')end
local profiles={
 {modifier='modifier_dark_willow_bramble_maze_thinker',kind='bramble',radius=90,margin=45},
 {modifier='modifier_abyssal_underlord_pit_of_malice_thinker',kind='pit',radius=430,margin=90},
 {modifier='modifier_invoker_sun_strike',kind='sunstrike',radius=175,margin=80},
 {modifier='modifier_invoker_sun_strike_thinker',kind='sunstrike',radius=175,margin=80},
 {modifier='modifier_invoker_ice_wall_thinker',kind='icewall',radius=380,margin=80},
 {modifier='modifier_invoker_chaos_meteor_land',kind='meteor',radius=260,margin=100}}
function X.Update(b)
 if not V(b)or not Controlled(b)then return nil end
 require(GetScriptDirectory()..'/FuncLib/systems/recent_footing').Record(b)
 local now=DotaTime();local s=b._spellSafety or{zones={}};b._spellSafety=s
 if now<(s.next or -1)then return s end;s.next=now+.16
 -- Current client: GetAvoidanceZones entered and never returned before a
 -- native server.dll fault (normal41 precise call bracket + crash dump).
 -- pcall cannot catch that fault. Keep public visible thinkers and linear
 -- packets. Native-only bramble buds still lack safe public exposure;
 -- exact bramble-node avoidance remains unaccepted.
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALL)or{})do
  if u and not u:IsNull()and u:GetTeam()~=b:GetTeam()and u:CanBeSeen()and D(b:GetLocation(),u:GetLocation())<1900 then
   local name=u:GetUnitName()
   if name:find('thinker',1,true)or name:find('invoker',1,true)or name:find('underlord',1,true)then
    for _,cfg in ipairs(profiles)do if u:HasModifier(cfg.modifier)then
     local key=tostring(u)..cfg.modifier;local old=s.zones[key];local duration=1
     local index=u:GetModifierByName(cfg.modifier)
     if index and index>=0 then duration=math.max(.2,u:GetModifierRemainingDuration(index))end
     -- A pit already known in fog retains its original lifetime, never a newly sampled hidden location.
     s.zones[key]={unit=u,loc=u:GetLocation(),radius=cfg.radius+cfg.margin,kind=cfg.kind,untilTime=now+duration,
      first=old and old.first or now}
    end end
   end
  end
 end
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()then
   local a=e:GetCurrentActiveAbility()
   if a and not a:IsNull()and e:IsChanneling()and a:GetName()=='crystal_maiden_freezing_field'then
    local radius=a:GetAOERadius();if radius<300 then radius=800 end
    s.zones['field'..e:GetPlayerID()]={loc=e:GetLocation(),radius=radius+80,kind='freezing_field',untilTime=now+.4}
   end
  end
 end
 for k,z in pairs(s.zones)do
  if now>z.untilTime or z.unit and z.unit:IsNull()then s.zones[k]=nil end
 end
 return s
end
local function Risk(s,p)
 local risk=0
 for _,z in pairs(s.zones)do risk=risk+math.max(0,z.radius-D(p,z.loc))end
 return risk
end
-- Exact segment-to-disc distance catches a small bramble even on a long move.
local function RouteClear(s,a,p)
 local dx,dy=p.x-a.x,p.y-a.y;local n=dx*dx+dy*dy
 for _,z in pairs(s.zones)do
  local ax,ay=a.x-z.loc.x,a.y-z.loc.y;local before=math.sqrt(ax*ax+ay*ay)
  if before<z.radius then
   if ax*dx+ay*dy<-.1 or D(p,z.loc)<=before then return false end
  else
   local t=n>0 and math.max(0,math.min(1,-(ax*dx+ay*dy)/n))or 0
   local x,y=ax+dx*t,ay+dy*t
   if x*x+y*y<z.radius*z.radius then return false end
  end
 end
 return true
end
function X.SafePoint(b,p)
 local s=X.Update(b);return(not s or Risk(s,p)==0)and require(GetScriptDirectory()..'/FuncLib/systems/meteor_evasion').SafePoint(b,p)
end
-- With a real lingering Upheaval debuff but no public ground thinker, use a
-- bounded stable exit toward the team's safe side. This is not a fabricated AoE center.
local function DebuffGoal(b)
 local s=b._channelDebuffExit;local now=DotaTime()
 local active=false
 if b:HasModifier('modifier_warlock_upheaval')or b:HasModifier('modifier_warlock_upheaval_debuff')then
  for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if V(e)and e:CanBeSeen()and e:IsChanneling()then local a=e:GetCurrentActiveAbility()
    if a and not a:IsNull()and a:GetName()=='warlock_upheaval'then active=true;break end
   end
  end
 end
 if not active then b._channelDebuffExit=nil;return nil end
 if s and now<s.hold and D(b:GetLocation(),s.goal)>65 and Safe(b,s.goal)then return s.goal end
 local home=GetAncient(b:GetTeam());if not V(home)then return nil end
 local here,to=b:GetLocation(),home:GetLocation();local angle=math.atan2(to.y-here.y,to.x-here.x)
 for _,offset in ipairs({0,.35,-.35,.7,-.7,1,-1})do
  local p=Vector(here.x+math.cos(angle+offset)*520,here.y+math.sin(angle+offset)*520,here.z)
  local clear=true
  for i=1,5 do local q=Vector(here.x+(p.x-here.x)*i/5,here.y+(p.y-here.y)*i/5,here.z)
   if not Safe(b,q)or not X.SafePoint(b,q)or require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,q)then clear=false;break end
  end
  if clear then b._channelDebuffExit={goal=p,hold=now+1.1};return p end
 end
 for _,p in ipairs(require(GetScriptDirectory()..'/FuncLib/systems/recent_footing').Points(b))do
  if D(p,to)<D(here,to)-60 and Safe(b,p)and X.SafePoint(b,p)
   and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)then
   b._channelDebuffExit={goal=p,hold=now+1.1};return p
  end
 end
 return nil
end
local function Goal(b,destination)
 local s=X.Update(b);if not s or not Free(b)then return nil end
 local here=b:GetLocation();local risk=Risk(s,here);local now=DotaTime()
 -- Share only inside this pure planning call. Never retain a packet snapshot
 -- across callbacks/frames, and never query while both adapters are cached.
 local framePackets
 local function ReadPackets()
  if not framePackets then framePackets=GetLinearProjectiles and GetLinearProjectiles()or{}end
  return framePackets
 end
 local meteor=require(GetScriptDirectory()..'/FuncLib/systems/meteor_evasion')
 local linear=require(GetScriptDirectory()..'/FuncLib/systems/linear_evasion')
 local exit=meteor.Goal(b,destination,function(p)
  return Safe(b,p)and Risk(s,p)==0 and RouteClear(s,here,p)and linear.SafeWalk(b,p,ReadPackets)
   and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
 end,ReadPackets)
 if exit then return exit end
 if GetLinearProjectiles then
  local line=require(GetScriptDirectory()..'/FuncLib/systems/linear_evasion').Goal(b,destination,function(p)
   return Safe(b,p)and Risk(s,p)==0 and RouteClear(s,here,p)and meteor.SafeWalk(b,p,destination,ReadPackets)
    and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
  end,ReadPackets)
  if line then return line end
 end
 local old=s.goal
 if old and now<(s.hold or -1)and D(here,old)>65 and Safe(b,old)and Risk(s,old)<math.max(1,risk)and RouteClear(s,here,old)then return old end
 if risk<=0 then
  if not destination then return DebuffGoal(b)end
  local unsafe=not RouteClear(s,here,destination)
  if not unsafe then s.goal=nil;return DebuffGoal(b)end
 end
 local best,score
 local knownPoints=require(GetScriptDirectory()..'/FuncLib/systems/recent_footing').Points(b)
 local angles={}
 for i=0,31 do angles[#angles+1]=(i*11.25+(b:GetPlayerID()%5)*7)*math.pi/180 end
 -- A maze has narrow gaps between buds. Add visible disc tangents so exit
 -- selection does not depend on the player's slot rotating a coarse ray grid.
 for _,z in pairs(s.zones)do
  local d=D(here,z.loc)
  if d>z.radius+1 then
   local center=math.atan2(z.loc.y-here.y,z.loc.x-here.x)
   local tangent=math.asin(math.min(1,z.radius/d))+.035
   angles[#angles+1]=center+tangent;angles[#angles+1]=center-tangent
  end
 end
 for _,step in ipairs({300,520,720})do for _,angle in ipairs(angles)do
  local p=Vector(here.x+math.cos(angle)*step,here.y+math.sin(angle)*step,here.z)
  local cost=Risk(s,p)
  if cost<math.max(1,risk)and Safe(b,p)and RouteClear(s,here,p)then
   local increasing=false
   for j=1,5 do local q=Vector(here.x+(p.x-here.x)*j/5,here.y+(p.y-here.y)*j/5,here.z)
    if Risk(s,q)>risk+35 then increasing=true end
   end
   if not increasing then
    local value=-cost*10-step*.06-(destination and D(p,destination)*.05 or 0)
    for _,e in ipairs(b:GetNearbyHeroes(1400,true,BOT_MODE_NONE)or{})do
     if V(e)and e:CanBeSeen()and D(p,e:GetLocation())<D(here,e:GetLocation())-120 then value=value-220 end
    end
    if not score or value>score then best,score=p,value end
   end
  end
 end end
 -- If the native grid is unavailable, use actual recent footfalls rather than guessing terrain.
 for _,p in ipairs(knownPoints)do
  local cost=Risk(s,p);local step=D(here,p)
  if cost<math.max(1,risk)and Safe(b,p)and RouteClear(s,here,p)then
   local value=-cost*10-step*.06-(destination and D(p,destination)*.05 or 0)
   if not score or value>score then best,score=p,value end
  end
 end
 if not best and risk<=0 then best=DebuffGoal(b)end
 if best then
  s.goal=best;s.hold=now+1.1;b._hazardExitUntil=now+1.1
  if now>=(s.logNext or -1)then s.logNext=now+2;print('[SPELL_SAFETY] t='..now..' pid='..b:GetPlayerID()..' phase=stable_exit')end
 end
 -- A blocked route must not fall through to the same unsafe original order.
 -- Stay outside the buds and reconsider on the next observation.
 return best or(destination and not RouteClear(s,here,destination)and here or nil)
end
function X.OrderGoal(b,action,target)
 if b._spellOwnOrder or not Free(b)then return nil end
 if not(action:find('Move',1,true)or action:find('Attack',1,true))then return nil end
 local p=target and target.x and target or target and not target:IsNull()and target:GetLocation()
 if p and target and not target.x and action:find('AttackUnit',1,true)then
  local d=D(b:GetLocation(),p);local reach=b:GetAttackRange()+80
  if d<=reach then p=nil
  else local h=b:GetLocation();p=Vector(h.x+(p.x-h.x)*(d-reach)/d,h.y+(p.y-h.y)*(d-reach)/d,h.z)end
 end
 return Goal(b,p)
end
function X.Interrupt(b,Fu)
 if not Free(b)then return false end
 return require(GetScriptDirectory()..'/FuncLib/systems/channel_rescue').Try(GetBot(),Fu,b)
end
function X.Try(b,Fu)
 if V(b)and Controlled(b)then require(GetScriptDirectory()..'/FuncLib/systems/recent_footing').Record(b)end
 if not Free(b)or b:NumQueuedActions()>0 or DotaTime()<(b._ohaAbilityOrderAt or -999)+.3 then return false end
 if X.Interrupt(b,Fu)then return true end
 local p=Goal(b);if not p then return false end
 b._spellOwnOrder=true;b:Action_MoveToLocation(p);b._spellOwnOrder=nil;return true
end

do local raw=X.Update;X.Update=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spell_safetyErrorNext or -1)then b._spell_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spell_safety function=Update error='..tostring(value))end
 return nil
end end
do local raw=X.SafePoint;X.SafePoint=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spell_safetyErrorNext or -1)then b._spell_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spell_safety function=SafePoint error='..tostring(value))end
 return true
end end
do local raw=X.OrderGoal;X.OrderGoal=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spell_safetyErrorNext or -1)then b._spell_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spell_safety function=OrderGoal error='..tostring(value))end
 return nil
end end
do local raw=X.Interrupt;X.Interrupt=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spell_safetyErrorNext or -1)then b._spell_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spell_safety function=Interrupt error='..tostring(value))end
 return false
end end
do local raw=X.Try;X.Try=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spell_safetyErrorNext or -1)then b._spell_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spell_safety function=Try error='..tostring(value))end
 return false
end end
return X
