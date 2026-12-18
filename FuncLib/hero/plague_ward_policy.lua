-- Plague wards receive short, local cleanup only; real combat/buildings retain priority.
local X={}
function X.Target(b,Fu)
 if b~=GetBot()or not b:IsAlive()or b:IsIllusion()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsInvulnerable()or b:IsDisarmed()or b:IsStunned()or b:IsHexed()or b:NumQueuedActions()>0
  or Fu.IsRetreating(b)or Fu.IsRealInvisible(b)or b:GetHealth()/math.max(1,b:GetMaxHealth())<.55 then return nil end
 local target=Fu.GetProperTarget(b)
 if target and not target:IsNull()and target:IsAlive()and(target:IsHero()or target:IsBuilding())then return nil end
 local real=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy')
 if #real.Enemies(b,b:GetLocation(),1000,Fu,true)>0 then return nil end
 local range=b:GetAttackRange();local best,score
 for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMIES)or{})do
  if u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()and u:GetTeam()~=b:GetTeam()
   and u:GetUnitName():find('venomancer_plague_ward',1,true)and Fu.CanBeAttacked(u)then
   local d=GetUnitToUnitDistance(b,u);local damage=math.max(1,u:GetActualIncomingDamage(b:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL))
   local hits=math.ceil(u:GetHealth()/damage)
   -- Melee bots never walk into a full-health ward field just to clear it.
   local travel=range>350 and 100 or 35
   if d<=range+travel and hits<=2 then
    local v=hits*100+d*.15-(u:GetAttackTarget()==b and 60 or 0)
    if not score or v<score then best,score=u,v end
   end
  end
 end
 return best
end
return X
