-- Local ability-reset value for the actual learned area Vortex capability.
-- No purchases, movement, mode changes, item-reset assumptions or spell queues.
local X={}
function X.StormPull(b,item,Fu)
 if b~=GetBot()or not item or item:IsNull()or not item:IsItem()
  or(item:GetName()~='item_refresher'and item:GetName()~='item_refresher_shard')
  or not item:IsFullyCastable()or not b:IsAlive()or b:IsIllusion()or not b:HasScepter()
  or b:IsStunned()or b:IsHexed()or b:IsSilenced()or b:IsMuted()or b:IsChanneling()
  or b:IsCastingAbility()or b:IsUsingAbility()or b:IsInvulnerable()or b:HasModifier('modifier_storm_spirit_ball_lightning')or b:NumQueuedActions()>0
  or b:GetHealth()/math.max(1,b:GetMaxHealth())<.55
  or Fu.IsRetreating(b)or not(Fu.IsGoingOnSomeone(b)or Fu.IsInTeamFight(b,1200))then return false end
 local active=false
 for slot=0,5 do if b:GetItemInSlot(slot)==item then active=true;break end end
 if not active then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,b:GetLocation())then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then return false end
 local a=b:GetAbilityByName('storm_spirit_electric_vortex')
 if not a or a:IsNull()or not a:IsTrained()or a:IsHidden()or a:IsPassive()
  or not a:IsActivated()or math.floor(a:GetBehavior()/4)%2~=1
  or a:GetCooldownTimeRemaining()<=math.max(2,a:GetCooldown()*.35)then return false end
 -- Resetting E must still leave enough for E and the existing escape budget.
 if b:GetMana()<item:GetManaCost()+a:GetManaCost()+600 then return false end
 local radius=a:GetSpecialValueInt('radius_scepter')
 if radius<=0 then return false end
 local combo=require(GetScriptDirectory()..'/FuncLib/systems/storm_combo')
 local targets=combo.PullTargets(b,b:GetLocation(),radius,Fu,a:GetCastPoint())
 if #targets<2 or not combo.ReadySupport(b,b:GetLocation())then return false end
 local chain=require(GetScriptDirectory()..'/FuncLib/systems/control_chain')
 for _,t in ipairs(targets)do
  if chain.Remaining(t)<=a:GetCastPoint()+.35 then return true end
 end
 return false
end
return X
