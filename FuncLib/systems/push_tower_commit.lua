local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
function X.CanTank(b,t,Fu)
 if not V(b)or b:IsInvulnerable()or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()
  or b:IsStunned()or b:IsHexed()or b:IsDisarmed()then return false end
 if not t then t=(b:GetNearbyTowers(1000,true)or{})[1]end
 if not V(t)or not t:CanBeSeen()or t:HasModifier('modifier_fountain_glyph')then return false end
 local hp,max=b:GetHealth(),b:GetMaxHealth()
 if hp<max*.48 or b:WasRecentlyDamagedByAnyHero(2)then return false end
 local foes=Fu.GetEnemiesNearLoc(b:GetLocation(),1400)
 if #foes>#Fu.GetAlliesNearLoc(b:GetLocation(),1600)then return false end
 local damage=b:GetActualIncomingDamage(t:GetAttackDamage()*math.max(.1,t:GetAttackSpeed())*3,DAMAGE_TYPE_PHYSICAL)
 damage=math.max(0,damage-b:GetHealthRegen()*3)
 return damage<hp*.35 and hp-damage>max*.32
end
return X
