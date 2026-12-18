-- Bounded local charged-attack opportunity; no movement, target search or macro task.
local X={}
local function Reset(b)b._stormChargedAttack=nil end
function X.TryAttack(b,target,Fu,combat)
 if not b:HasModifier('modifier_storm_spirit_overload')then Reset(b);return false end
 if not combat or Fu.IsRetreating(b)or b:IsDisarmed()or b:IsStunned()or b:IsHexed()
  or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()
  or b:NumQueuedActions()>0 then return false end
 if not target or target:IsNull()or not target:IsAlive()or not target:IsHero()or not target:CanBeSeen()
  or target:GetTeam()==b:GetTeam()or Fu.IsSuspiciousIllusion(target)or not Fu.CanBeAttacked(target)
  or GetUnitToUnitDistance(b,target)>b:GetAttackRange()+20 then return false end
 local now=DotaTime();local state=b._stormChargedAttack
 if state then
  if now>=state.untilTime or state.target~=target then return false end
  -- A displaced/replaced normal attack cancels this opportunity; no reissue loop.
  return b:GetAttackTarget()==target
 end
 state={target=target,untilTime=now+math.min(.75,math.max(.25,b:GetAttackPoint()+.15))};b._stormChargedAttack=state
 if b:GetAttackTarget()~=target then b:Action_AttackUnit(target,false);return true end
 return true
end
-- Count only visible, currently pullable real bodies, including landing prediction.
function X.PullTargets(b,point,radius,Fu,delay)
 local targets,ids={},{};if not point or radius<=0 then return targets end
 for _,u in ipairs(Fu.GetRealEnemyHeroes()or{})do
  if Fu.IsValidHero(u)and u:CanBeSeen()and not u:IsInvulnerable()and not Fu.IsSuspiciousIllusion(u)
   and Fu.CanCastOnNonMagicImmune(u)then
   local p=delay and delay>0 and Fu.GetCorrectLoc(u,delay)or u:GetLocation();local id=u:GetPlayerID()
   if p and not ids[id]and math.sqrt((p.x-point.x)^2+(p.y-point.y)^2)<=radius then ids[id]=true;targets[#targets+1]=u end
  end
 end
 return targets
end
function X.ReadySupport(b,point)
 for _,u in ipairs(b:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{})do
  if u~=b and not u:IsNull()and u:IsAlive()and not u:IsIllusion()and not u:IsInvulnerable()
   and not u:IsStunned()and not u:IsHexed()and not u:IsChanneling()
   and not u:HasModifier('modifier_arc_warden_tempest_double')
   and not u:HasModifier('modifier_teleporting')and u:GetHealth()/math.max(1,u:GetMaxHealth())>.35
   and GetUnitToLocationDistance(u,point)<=1100
   and require(GetScriptDirectory()..'/FuncLib/systems/control_followup').ReadyAlly(u,point,b,1.5)then return true end
 end
 return false
end
return X
