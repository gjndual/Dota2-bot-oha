-- A nearby, hittable Tombstone is a local combat target, not a map task.
local X={Revision='r1154-nearby-critical-targets'}
-- One bounded executor for nearby hit-count objectives, including during a siege.
local function Kind(u)
 local n=u:GetUnitName()
 if n:find('tombstone',1,true)then return 3 end
 if n=='npc_dota_zeus_cloud'then return 2 end
 if n:find('roshans_banner',1,true)then return 1 end
 return nil
end
X.Kind=Kind
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Protected(b)
 local owner=GetBot()
 return not owner or not V(b)or b:IsBuilding()or b:GetTeam()~=owner:GetTeam()or b:GetPlayerID()~=owner:GetPlayerID()
  or b:IsInvulnerable()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()
  or b:IsDisarmed()or b:NumQueuedActions()>0 or b:IsInvisible()or b:GetHealth()/math.max(1,b:GetMaxHealth())<.45
  or b:GetActiveMode()==BOT_MODE_RETREAT or owner._guardTravel or owner._counterTask or owner._facingCast or owner._puckPlan or owner._enigmaCombo or owner._invokerPlan or owner._darkSeerPlan or owner._ohaPendingChannel
  or DotaTime()<(b._ohaAbilityOrderAt or -999)+.35
end
local function Finish(b,t)
 return V(t)and(t:IsHero()or t:IsBuilding()and t:GetUnitName():find('fort',1,true))and t:CanBeSeen()and not t:IsIllusion()and not t:IsInvulnerable()
  and GetUnitToUnitDistance(b,t)<=b:GetAttackRange()+50
  and(t:IsChanneling()or
   b:GetEstimatedDamageToTarget(true,t,math.min(.8,b:GetSecondsPerAttack()),DAMAGE_TYPE_PHYSICAL)>=t:GetHealth()*1.2)
end
function X.Select(b,current)
 if Protected(b)or Finish(b,current)or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(GetBot())then return nil end
 local now=DotaTime();local c=b._tombstoneScan
 if c and now<c.next then
  local t=c.target
  if V(t)and t:CanBeSeen()and not t:IsInvulnerable()and not t:IsAttackImmune()
   and GetUnitToUnitDistance(b,t)<=math.min(850,b:GetAttackRange()+math.max(0,b:GetBoundingRadius())+210)
   and(not b:IsRooted()or GetUnitToUnitDistance(b,t)<=b:GetAttackRange()+math.max(0,b:GetBoundingRadius())+30)then return t end
  return nil
 end
 c={next=now+.15};b._tombstoneScan=c
 local enemies,allies=0,1
 for _,u in ipairs(b:GetNearbyHeroes(900,true,BOT_MODE_NONE)or{})do if V(u)and u:CanBeSeen()and not u:IsIllusion()then enemies=enemies+1 end end
 for _,u in ipairs(b:GetNearbyHeroes(900,false,BOT_MODE_NONE)or{})do if u~=b and V(u)and not u:IsIllusion()and u:GetHealth()/math.max(1,u:GetMaxHealth())>.4 then allies=allies+1 end end
 if enemies>allies+1 then return nil end
 local reach=b:GetAttackRange()+math.max(0,b:GetBoundingRadius())+30;local best,cost
 for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMIES)or{})do
  if V(u)and u:CanBeSeen()and u:GetTeam()~=b:GetTeam()and Kind(u)
   and not u:IsInvulnerable()and not u:IsAttackImmune()then
   local d=GetUnitToUnitDistance(b,u)
   local p=u:GetLocation();local safe=d<=reach
   if not safe and not b:IsRooted()and d<=math.min(850,reach+180)and enemies<=allies then
    safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,p)
     and require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,p)
     and(not GetHeightLevel or b:GetAttackRange()>=400 or GetHeightLevel(p)==GetHeightLevel(b:GetLocation()))
   end
   local value=(Kind(u)or 0)*1000-d
   -- A ranged unit already able to hit a cloud does not walk past it for a distant objective.
   if d<=reach then value=value+1500 end
   if safe and(not cost or value>cost)then best,cost=u,value end
  end
 end
 c.target=best;return best
end
-- Controlled units reuse the owner's already-approved nearby objective. No
-- global scan or self-only queue/damage-estimation API is used per summon.
function X.ControlledTarget(owner,u,current)
 if owner~=GetBot()or u==owner or not V(owner)or not V(u)or u:IsBuilding()or u:GetTeam()~=owner:GetTeam()
  or u:IsChanneling()or u:IsUsingAbility()or u:IsCastingAbility()or u:IsStunned()or u:IsHexed()or u:IsDisarmed()
  or u:IsInvulnerable()or u:IsInvisible()or u:GetHealth()/math.max(1,u:GetMaxHealth())<.45
  or owner:GetActiveMode()==BOT_MODE_RETREAT or owner._guardTravel or owner._counterTask or owner._facingCast
  or owner._puckPlan or owner._enigmaCombo or owner._invokerPlan or owner._darkSeerPlan
  or DotaTime()<(u._ohaAbilityOrderAt or -999)+.35
  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(owner)then return nil end
 if V(current)and current:IsHero()and current:CanBeSeen()and not current:IsIllusion()
  and(current:IsChanneling()or GetUnitToUnitDistance(u,current)<=u:GetAttackRange()+20
   and current:GetHealth()<=current:GetActualIncomingDamage(u:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)*.8)then return nil end
 local t=owner:GetAttackTarget()
 if not(V(t)and Kind(t))then
  local scan=owner._tombstoneScan;t=scan and DotaTime()<=scan.next and scan.target or nil
 end
 if not V(t)or not t:CanBeSeen()or t:GetTeam()==u:GetTeam()or not Kind(t)
  or t:IsInvulnerable()or t:IsAttackImmune()then return nil end
 -- Only hit immediately; the main hero's policy owns any short approach.
 if GetUnitToUnitDistance(u,t)>u:GetAttackRange()+math.max(0,u:GetBoundingRadius())+20 then return nil end
 return t
end
function X.Desire(b)
 if b~=GetBot()then return 0 end
 return X.Select(b,b:GetAttackTarget())and 1.02 or 0
end
function X.Try(b,allowSkills)
 local t=X.Select(b,b:GetAttackTarget());if not t then return false end
 if b:GetAttackTarget()==t then return not allowSkills end
 if DotaTime()>=(b._tombstoneOrderAt or -999)+.3 then
  b._tombstoneOwnOrder=true;b:Action_AttackUnit(t,false);b._tombstoneOwnOrder=nil;b._tombstoneOrderAt=DotaTime()
  if DotaTime()>=(b._tombstoneLogAt or -1)then b._tombstoneLogAt=DotaTime()+2;print('[TOMBSTONE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=nearby_attack_order target='..t:GetUnitName()..'')end
  return true
 end
 return not allowSkills
end
return X
