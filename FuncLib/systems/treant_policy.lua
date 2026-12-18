-- Current attack-modifier Leech Seed and tree-walking active Guise.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Ready(a)return a and not a:IsNull()and not a:IsHidden()and a:IsFullyCastable()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
function X.SeedTarget(b,Fu)
 local a=b:GetAbilityByName('treant_leech_seed');if not Ready(a)or b:IsDisarmed()then return nil end
 local reach=math.max(b:GetAttackRange(),a:GetCastRange())+60;local best,score
 for _,e in ipairs(b:GetNearbyHeroes(math.min(1600,reach),true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)and Fu.CanCastOnNonMagicImmune(e)
   and Fu.CanCastOnTargetAdvanced(e)and not Fu.IsReflectingSpells(e)and not e:HasModifier('modifier_treant_leech_seed_slow')
   and GetUnitToUnitDistance(b,e)<=reach then
   local retreat=Fu.IsRetreating(b)or b._battleExit and DotaTime()<b._battleExit.untilTime
   local heal=HP(b)<.75
   for _,friend in ipairs(b:GetNearbyHeroes(650,false,BOT_MODE_NONE)or{})do if V(friend)and not friend:IsIllusion()and HP(friend)<.75 then heal=true end end
   if retreat or Fu.IsGoingOnSomeone(b)or heal and b:WasRecentlyDamagedByAnyHero(2)then
    local value=(e:GetAttackTarget()==b and 300 or 0)+(heal and 150 or 0)-GetUnitToUnitDistance(b,e)
    if not score or value>score then best,score=e,value end
   end
  end
 end
 return best
end
function X.Prepare(b,Fu)
 local seed=b:GetAbilityByName('treant_leech_seed');local target=X.SeedTarget(b,Fu)
 if seed and not seed:IsNull()and not seed:IsHidden()and seed:GetLevel()>0 then
  local desired=target~=nil and b:GetMana()>=seed:GetManaCost()+50
  if seed:GetAutoCastState()~=desired then seed:ToggleAutoCast()end
 end
 local guise=b:GetAbilityByName('treant_natures_guise')
 if not Ready(guise)or guise:IsPassive()or b:IsInvisible()or b:WasRecentlyDamagedByAnyHero(2.75)
  or not b:HasModifier('modifier_treant_natures_guise_tree_walking')then return false end
 local danger=Fu.IsRetreating(b)or HP(b)<.65
 local engage=Fu.IsGoingOnSomeone(b);local nearby=b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{}
 local ambush=Fu.IsLaning(b)and #nearby>0 and not V(b:GetAttackTarget())
 if not danger and not engage and not ambush then return false end
 -- Close enough for a useful attack/control: do that instead of invisibility spam.
 if target and not danger then return false end
 b:Action_UseAbility(guise);return true
end
function X.PreserveGuise(b,Fu)
 if not b:IsInvisible()or not b:HasModifier('modifier_treant_natures_guise_invis')then return false end
 local t=Fu.GetProperTarget(b)
 return not(V(t)and t:CanBeSeen()and GetUnitToUnitDistance(b,t)<b:GetAttackRange()+130)
  and not b:WasRecentlyDamagedByAnyHero(1)
end
return X
