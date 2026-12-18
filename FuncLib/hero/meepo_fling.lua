--7.42 Shard: a short, owner-local creep pickup/throw; never throws a friendly hero into combat.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Ready(a)return a and not a:IsNull()and not a:IsHidden()and a:IsActivated()and a:IsFullyCastable()end
local function Real(b,t,Fu)return V(t)and t:CanBeSeen()and t:GetTeam()~=b:GetTeam()and t:IsHero()
 and not t:IsInvulnerable()and not t:IsMagicImmune()and not Fu.IsSuspiciousIllusion(t)end
local function Issue(b,a,t,kind)
 local serial=b._ohaAcceptedAbilityOrderSerial or 0
 if kind=='point'then b:Action_UseAbilityOnLocation(a,t)else b:Action_UseAbilityOnEntity(a,t)end
 return(b._ohaAcceptedAbilityOrderSerial or 0)~=serial
end
function X.Try(b,Fu)
 if not V(b)or b~=GetBot()or b:IsSilenced()or b:IsStunned()or b:IsHexed()or b:IsChanneling()
  or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return false end
 local pickup=b:GetAbilityByName('meepo_divided_we_stand');local release=b:GetAbilityByName('meepo_fling_release')
 if not pickup or pickup:IsNull()or not release or release:IsNull()then return false end
 local now=DotaTime();local state=b._meepoFling742
 if Ready(release)then
  if now<(b._meepoFlingNext742 or -999)then return false end
  local target=Fu.GetProperTarget(b);local p=b:GetLocation()
  -- Only an owned request for a lane creep permits an offensive throw.
  if state and now-state.at<5 and Real(b,target,Fu)
   and GetUnitToUnitDistance(b,target)<=math.max(release:GetCastRange(),release:GetSpecialValueInt('range'))then
   p=target:GetExtrapolatedLocation(release:GetCastPoint()+.25)
   if require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)then p=b:GetLocation()end
  end
  b._meepoFlingNext742=now+.5
  if Issue(b,release,p,'point')then b._meepoFling742=nil;return true end
  return false
 end
 if state and now-state.at>1.5 then b._meepoFling742=nil end
 if not Ready(pickup)or pickup:IsPassive()or now<(b._meepoPickupNext742 or -999)
  or not Fu.IsGoingOnSomeone(b)or Fu.IsRetreating(b)
  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then return false end
 local target=Fu.GetProperTarget(b);local range=release:GetSpecialValueInt('range')
 if range<=0 or not Real(b,target,Fu)or GetUnitToUnitDistance(b,target)>range
  or GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+120 then return false end
 local cast=pickup:GetCastRange();if cast<=0 then return false end
 for _,u in ipairs(b:GetNearbyLaneCreeps(math.min(1600,cast),false)or{})do
  if V(u)and u:GetTeam()==b:GetTeam()and u:GetUnitName():find('creep_',1,true)
   and u:GetUnitName():find('_melee',1,true)and GetUnitToUnitDistance(b,u)<=cast then
   b._meepoPickupNext742=now+2
   if Issue(b,pickup,u,'unit')then b._meepoFling742={at=now,creep=u};return true end
   return false
  end
 end
 return false
end
return X
