-- Actual nearby group-control response, limited to existing hero skill evaluation.
-- No movement/cast executor, mode desires, global tasks, or remote cooldown reads.
local X={};local pull='modifier_storm_spirit_electric_vortex_pull'
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Own(b)return V(b)and b==GetBot()and b:IsHero()and not b:IsIllusion()end
local function Bit(v,n)return type(v)=='number'and math.floor(v/n)%2==1 end
function X.Publish(b)
 if not Own(b)then return end
 local now=DotaTime();local old=b._groupFollowReady
 if old and now>=old.at and now<old.at+.35 then return end
 local mode=b:GetActiveMode()
 local retreat=mode==BOT_MODE_RETREAT or mode==BOT_MODE_EVASIVE_MANEUVERS
  or mode==BOT_MODE_FARM and b:GetActiveModeDesire()>BOT_MODE_DESIRE_ABSOLUTE
  or b:HasModifier('modifier_bloodseeker_rupture')and b:WasRecentlyDamagedByAnyHero(2)
 local s={at=now,orderAt=b._ohaAbilityOrderAt or -999,caps={},mode=mode,retreat=retreat,busy=true,attack=b:GetAttackTarget(),attackRange=b:GetAttackRange(),attackEnabled=not b:IsDisarmed()};b._groupFollowReady=s
 if b:IsStunned()or b:IsHexed()or b:IsSilenced()or b:IsChanneling()or b:IsUsingAbility()
  or b:IsCastingAbility()or b:IsInvulnerable()or b:NumQueuedActions()>0 then return end
 s.busy=false
 for slot=0,23 do local a=b:GetAbilityInSlot(slot)
  if a and not a:IsNull()and not a:IsHidden()and not a:IsPassive()and a:IsTrained()
   and a:IsActivated()and a:IsFullyCastable()then
   local flags=a:GetBehavior();local team=a:GetTargetTeam();local radius=math.max(0,a:GetAOERadius())
   -- Point/self-area spells may have neither a target-team flag nor a raw
   -- AbilityDamage entry. Use their live declared damage type and actual area;
   -- friendly-target buffs and type-NONE heals do not become enemy capabilities.
   local area=Bit(flags,16)or Bit(flags,4)
   local typedArea=team==0 and area and radius>0 and a.GetDamageType and a:GetDamageType()>0
   local enemy=team==2 or team==3 or a:GetAbilityDamage()>0 and radius>0 or typedArea
   local rootFlag=ABILITY_BEHAVIOR_ROOT_DISABLES or DOTA_ABILITY_BEHAVIOR_ROOT_DISABLES
   if b:IsRooted()and rootFlag and Bit(flags,rootFlag)then enemy=false end
   local range=math.max(0,a:GetCastRange());local reach
   if enemy then
    if Bit(flags,8)then reach=range
    elseif Bit(flags,16)then reach=range+radius
    elseif Bit(flags,4)then reach=radius end
    if reach and reach>0 then s.caps[#s.caps+1]={name=a:GetName(),reach=reach,cast=a:GetCastPoint()}end
   end
  end
 end
end
local function Protected(b)
 return not V(b)or b:IsIllusion()or b:IsInvulnerable()or b:IsStunned()or b:IsHexed()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:GetHealth()/math.max(1,b:GetMaxHealth())<.45
  or (b==GetBot()and b:GetActiveMode()or b._groupFollowReady and b._groupFollowReady.mode)==BOT_MODE_RETREAT
  or (b==GetBot()and b:GetActiveMode()or b._groupFollowReady and b._groupFollowReady.mode)==BOT_MODE_EVASIVE_MANEUVERS
  or b._guardTravel or b._guardBaseArea or b._highgroundChaseTask
  or b._battleExit and DotaTime()<b._battleExit.untilTime
  or b._escapeHandoff~=nil
  or b._baseExec and(b._baseExec.phase=='exit'or b._baseExec.phase=='survival')
end
function X.ReadyAlly(u,point,owner,remaining)
 if not V(owner)or not point or u==owner or Protected(u)or u:GetTeam()~=owner:GetTeam()
  or u:HasModifier('modifier_arc_warden_tempest_double')then return false end
 local now=DotaTime();local s=u._groupFollowReady
 if not s or s.busy or s.retreat or now<s.at or now-s.at>.65 or(u._ohaAbilityOrderAt or-999)>s.at+.001 then return false end
 for _,c in ipairs(s.caps)do
  if D(u:GetLocation(),point)<=c.reach and c.cast<=math.max(.1,remaining or 1.5)then return true end
 end
 -- An already committed real hero attack is useful followup, even with spells on CD.
 local a=s.attack
 if s.attackEnabled and V(a)and a:IsHero()and not a:IsIllusion()and a:CanBeSeen()
  and a:GetTeam()~=u:GetTeam()and u:GetAttackTarget()==a and D(a:GetLocation(),point)<400
  and D(u:GetLocation(),point)<=s.attackRange+200 then return true end
 return false
end
local function Real(b,u,Fu)
 return V(u)and u:CanBeSeen()and u:IsHero()and u:GetTeam()~=b:GetTeam()
  and not u:IsInvulnerable()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
end
function X.Begin(b,Fu)
 if not b then return end;b._groupFollowContext=nil
 if not Own(b)or Protected(b)or Fu.IsRetreating(b)or b:IsSilenced()or b:NumQueuedActions()>0
  or b._invokerPlan or b._enigmaCombo or b._puckPlan
  or b:WasRecentlyDamagedByAnyHero(1)and Fu.GetHP(b)<.65 then return end
 local now=DotaTime();local targets,ids={},{};local remaining=0
 local team=b._teamplay;local enemies=team and now-team.at<.35 and team.enemies or b:GetNearbyHeroes(1400,true,BOT_MODE_NONE)or{}
 for _,u in ipairs(enemies)do
  if Real(b,u,Fu)and u:HasModifier(pull)and not ids[u:GetPlayerID()]then
   local index=u:GetModifierByName(pull);local left=index and index>=0 and u:GetModifierRemainingDuration(index)or 0
   if left>0 then ids[u:GetPlayerID()]=true;targets[#targets+1]=u;remaining=math.max(remaining,left)end
  end
 end
 if #targets>=2 then b._groupFollowSeen={at=now,targets=targets}
 else
  local last=b._groupFollowSeen
  if not last or now<last.at or now-last.at>.35 then b._groupFollowSeen=nil;return end
  targets={};for _,u in ipairs(last.targets)do if Real(b,u,Fu)and GetUnitToUnitDistance(b,u)<=1400 then targets[#targets+1]=u end end
  if #targets<2 then b._groupFollowSeen=nil;return end
  remaining=.35
 end
 X.Publish(b);local ready=b._groupFollowReady
 if not ready or ready.busy or ready.retreat or now-ready.at>.65 or now<ready.at or(b._ohaAbilityOrderAt or-999)>ready.at+.001 then return end
 local current=b:GetTarget();local target,score;local x,y,z=0,0,0
 for _,u in ipairs(targets)do local p=u:GetLocation();x=x+p.x;y=y+p.y;z=z+p.z end
 local center=Vector(x/#targets,y/#targets,z/#targets)
 for _,u in ipairs(targets)do
  if D(u:GetLocation(),center)>500 then return end
  if require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,u:GetLocation())then return end
  for _,c in ipairs(ready.caps)do if GetUnitToUnitDistance(b,u)<=c.reach and c.cast<=remaining+.15 then
   local value=(u==current and 2 or 0)+(1-Fu.GetHP(u))-GetUnitToUnitDistance(b,u)/2000
   if not score or value>score then target,score=u,value end
  end end
 end
 if not target then return end
 b._groupFollowContext={target=target,at=now,remaining=remaining,count=#targets,center=center}
 if now>=(b._groupFollowLog or-1)then b._groupFollowLog=now+.8
  print('[GROUP_FOLLOWUP] t='..now..' pid='..b:GetPlayerID()..' phase=actual_pull_skill_context count='..#targets..' remaining='..remaining)
 end
end
function X.Active(b)
 local s=b and b._groupFollowContext
 return b==GetBot()and s~=nil and DotaTime()>=s.at and DotaTime()-s.at<.1 and V(s.target)and s.target:CanBeSeen()
end
function X.Target(b)return X.Active(b)and b._groupFollowContext.target or nil end
function X.Finish(b)if b then b._groupFollowContext=nil end end
for _,name in ipairs({'Publish','Begin','ReadyAlly'})do
 local raw=X[name]
 X[name]=function(b,...)
  local ok,value=pcall(raw,b,...);if ok then return value end
  if b then b._groupFollowContext=nil;if name=='Publish'then b._groupFollowReady=nil end end
  if b and DotaTime()>=(b._groupFollowErrorAt or-1)then
   b._groupFollowErrorAt=DotaTime()+10;print('[GROUP_FOLLOWUP_ERROR] function='..name..' error='..tostring(value))
  end
  return false
 end
end
return X
