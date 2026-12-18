-- One dispatch owner for real controlled frog spells, including legacy hero callbacks.
-- Preserve Chen's existing army controller; other owners use the same generic controller.
local X={};local names={'frogmen_arm_of_the_deep','frogmen_tendrils_of_the_deep','frogmen_congregation_of_the_deep'}
function X.Think(owner,u,Fu)
 if not owner or owner:IsNull()or owner~=GetBot()or not owner:IsHero()or owner:IsIllusion()
  or not u or u:IsNull()or not u:IsAlive()or u:IsHero()or u:IsBuilding()or u:IsIllusion()
  or u:GetTeam()~=owner:GetTeam()or u:GetPlayerID()~=owner:GetPlayerID()then return false end
 local found=false
 for _,name in ipairs(names)do local a=u:GetAbilityByName(name)
  if a and not a:IsNull()then found=true;break end
 end
 if not found then return false end
 -- Native casts, channels and queued orders retain execution ownership.
 if u:IsChanneling()or u:IsUsingAbility()or u:IsCastingAbility()or u:NumQueuedActions()>0 then return true end
 if u:HasModifier('modifier_chen_holy_persuasion')then
  require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/chen_army').Think(owner,u,Fu)
 else require(GetScriptDirectory()..'/FuncLib/hero/minion').MinionThink(u)end
 return true -- Never fall through to a second hero-specific controller in this callback.
end
return X
