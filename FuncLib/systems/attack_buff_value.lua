-- Select an ally who is actually landing physical attacks; no movement or task ownership.
local X={}
function X.AlacrityTarget(b,a,Fu,allowBoss)
 local range=Fu.GetProperCastRange(false,b,a:GetCastRange())
 local best,bestKind,bestScore=nil,0,-1
 local units={b};for _,u in ipairs(Fu.GetNearbyHeroes(b,range,false)or{})do if u~=b then units[#units+1]=u end end
 for _,u in ipairs(units)do
  if Fu.IsValidHero(u)and u:GetTeam()==b:GetTeam()and not u:IsIllusion()
   and Fu.IsInRange(b,u,range)and Fu.IsAttacking(u)and not Fu.IsDisabled(u)
   and not u:IsDisarmed()and not u:IsChanneling()and not u:HasModifier('modifier_invoker_alacrity')then
   local t=u:GetAttackTarget();local kind=0
   if (Fu.IsValid(t)or Fu.IsValidBuilding(t))and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and Fu.CanBeAttacked(t)then
    if Fu.IsValidHero(t)and not Fu.IsSuspiciousIllusion(t)then kind=3
    elseif Fu.IsValidBuilding(t)then kind=2
    elseif allowBoss and(Fu.IsRoshan(t)or Fu.IsTormentor(t))then kind=1 end
   end
   if kind>0 then
    local score=u:GetAttackDamage()/math.max(.3,u:GetSecondsPerAttack())
    if kind>bestKind or kind==bestKind and score>bestScore then best,bestKind,bestScore=u,kind,score end
   end
  end
 end
 return best,bestKind
end
return X
