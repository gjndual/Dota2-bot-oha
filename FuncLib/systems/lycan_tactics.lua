-- Capability-based Wolf Bite: works only when the real borrowed/owned spell is available.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
function X.BiteTarget(b,a,Fu)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()or not a:IsActivated()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or Fu.IsRetreating(b)or b._guardTravel or b._counterTask or b._enigmaCombo or b._invokerPlan
  or b:GetMana()<a:GetManaCost()+100 then return nil end
 local best,score
 for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,a:GetCastRange()),false,BOT_MODE_NONE)or{})do
  if u~=b and V(u)and not u:IsIllusion()and not u:IsInvulnerable()and not u:IsInvisible()
   and not u:IsChanneling()and not u:IsUsingAbility()and not u:IsCastingAbility()and not u:IsStunned()and not u:IsHexed()
   and not u:HasModifier('modifier_lycan_shapeshift')and not u:HasModifier('modifier_lycan_wolf_bite')
   and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')
   and GetUnitToUnitDistance(b,u)<=a:GetCastRange()-10 and u:GetAttackRange()<=350
   and u:GetHealth()/math.max(1,u:GetMaxHealth())>.4 and not Fu.IsRetreating(u)then
   local t=u:GetAttackTarget()or u:GetTarget()
   if V(t)and t:IsHero()and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and not t:IsInvulnerable()
    and not Fu.IsSuspiciousIllusion(t)and GetUnitToUnitDistance(u,t)<=900 then
    local value=u:GetAttackDamage()/math.max(.2,u:GetSecondsPerAttack())
    if Fu.GetPosition(u)<=3 then value=value*1.4 end
    if not score or value>score then best,score=u,value end
   end
  end
 end
 return best
end
function X.TryBite(b,Fu)
 local a=b:GetAbilityByName('lycan_wolf_bite');local t=X.BiteTarget(b,a,Fu);if not t then return false end
 local serial=b._ohaAcceptedAbilityOrderSerial or 0;b:Action_UseAbilityOnEntity(a,t)
 return (b._ohaAcceptedAbilityOrderSerial or 0)>serial
end
return X
