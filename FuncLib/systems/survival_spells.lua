-- Local self-preservation spells; never moves a hero or changes team tasks.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Log(b,phase,t)
 local now=DotaTime()
 if now>=(b._survivalLogNext or -1)then b._survivalLogNext=now+1
  print(string.format('[SURVIVAL_SPELL] t=%.2f pid=%d phase=%s target=%s',now,b:GetPlayerID(),phase,t:GetUnitName()))
 end
end
function X.Sunder(b,a,Fu)
 if b~=GetBot()or not a:IsFullyCastable()then return BOT_ACTION_DESIRE_NONE,nil end
 local now=DotaTime();local hp=HP(b);local old=b._sunderHealth
 local dt=old and now-old.at or 0
 local loss=old and old.loss or 0
 if old and dt>=.12 then loss=dt<1.2 and math.max(0,(old.hp-b:GetHealth())/dt)or 0 end
 if not old or now-old.at>=.12 then b._sunderHealth={at=now,hp=b:GetHealth(),loss=loss}end
 if not b:WasRecentlyDamagedByAnyHero(1)then loss=0 end
 local urgent=hp<.35 or hp<.55 and loss>0 and b:GetHealth()/loss<a:GetCastPoint()+1.1
 if not urgent then return BOT_ACTION_DESIRE_NONE,nil end
 local range=Fu.GetProperCastRange(false,b,a:GetCastRange());local best,score
 for _,u in ipairs(Fu.GetNearbyHeroes(b,range,true,BOT_MODE_NONE)or{})do
  if V(u)and u:IsHero()and u:GetTeam()~=b:GetTeam()and not Fu.IsSuspiciousIllusion(u)
   and Fu.CanCastOnNonMagicImmune(u)and Fu.CanCastOnTargetAdvanced(u)
   and GetUnitToUnitDistance(b,u)<=range then
   local gain=HP(u)-hp
   if gain>=.18 and gain*b:GetMaxHealth()>=100 and(not score or gain>score)then best,score=u,gain end
  end
 end
 if best then Log(b,hp<.35 and'sunder_low_health'or'sunder_lethal_rate',best);return BOT_ACTION_DESIRE_HIGH,best end
 return BOT_ACTION_DESIRE_NONE,nil
end
function X.Cleanse(b,a,Fu)
 if b~=GetBot()or not a:IsTrained()or not a:IsFullyCastable()then return BOT_ACTION_DESIRE_NONE,nil end
 local range=Fu.GetProperCastRange(false,b,a:GetCastRange());local list=Fu.GetNearbyHeroes(b,range,false,BOT_MODE_NONE)or{}
 local units={b};for _,u in ipairs(list)do if u~=b then units[#units+1]=u end end
 local best,score
 for _,u in ipairs(units)do
  if V(u)and u:IsHero()and u:GetTeam()==b:GetTeam()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
   and not u:IsInvulnerable()and GetUnitToUnitDistance(b,u)<=range
   and not u:HasModifier('modifier_shadow_demon_demonic_cleanse')
   and not u:HasModifier('modifier_legion_commander_duel')
   and not u:HasModifier('modifier_doom_bringer_doom')
   and not u:HasModifier('modifier_faceless_void_chronosphere_freeze')
   and not u:HasModifier('modifier_enigma_black_hole_pull')
   and not u:HasModifier('modifier_necrolyte_reapers_scythe')then
   local disabled=u:IsStunned()or u:IsRooted()or u:IsHexed()or u:IsSilenced()or Fu.IsTaunted(u)
   if disabled and u:WasRecentlyDamagedByAnyHero(2)then
    local value=(1-HP(u))*2+(u:IsStunned()and 1 or 0)+(u:IsHexed()and 1 or 0)
    if not score or value>score then best,score=u,value end
   end
  end
 end
 if best then Log(b,'cleanse_ally_control',best);return BOT_ACTION_DESIRE_HIGH,best end
 return BOT_ACTION_DESIRE_NONE,nil
end
-- A visible incoming hard control is already a threat before its first hit.
-- Ability ownership, not hero name, covers the native, copied and stolen Rage.
function X.ProjectileRageThreat(b,Fu)
 if not b or b~=GetBot()or b:IsNull()or not b:IsAlive()or not b:IsHero()or b:IsIllusion()then return false end
 local a=b:GetAbilityByName('life_stealer_rage')
 if not a or a:IsNull()or a:IsHidden()or a:IsPassive()or not a:IsActivated()or not a:IsTrained()or not a:IsFullyCastable()then return false end
 local flag=ABILITY_BEHAVIOR_NO_TARGET or 4
 if math.floor(a:GetBehavior()/flag)%2<1 then return false end
 if b:IsInvulnerable()or b:IsMagicImmune()or b:IsStunned()or b:IsHexed()or b:IsSilenced()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or BOT_ACTION_TYPE_DELAY and b:GetCurrentActionType()==BOT_ACTION_TYPE_DELAY
  or b:HasModifier('modifier_life_stealer_infest')or b:HasModifier('modifier_teleporting')
  or b._puckPlan or Fu.IsRealInvisible(b)then return false end
 local now=DotaTime();if now<(b._firstStunRageUntil or -1)then return false end
 if b:GetHealth()/math.max(1,b:GetMaxHealth())>.85 and not b:WasRecentlyDamagedByAnyHero(3)then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').PendingChannel(b)then return false end
 for _,p in pairs(b:GetIncomingTrackingProjectiles()or{})do
  local c,spell=p.caster,p.ability
  if p.is_attack==false and p.location and c and not c:IsNull()and c:IsAlive()and c:IsHero()
   and c:GetTeam()~=b:GetTeam()and c:CanBeSeen()and spell and not spell:IsNull()
   and Fu.IsStunProjectileSpell(spell:GetName())and GetUnitToLocationDistance(b,p.location)<=750 then
   -- Rage mitigates spell damage and ignores applicable control; it does not
   -- disjoint the projectile or promise zero damage. Never clear movement/tasks.
   return a
  end
 end
 return false
end

-- Chemical Rage's basic dispel is useful against an already landed removable root,
-- even when the ordinary attack's local numbers do not justify a new offensive buff.
-- No footwork/task change; real ability ownership also covers a legally stolen Rage.
function X.ChemicalRageDispel(b,Fu)
 if not b or b~=GetBot()or b:IsNull()or not b:IsAlive()or not b:IsHero()or b:IsIllusion()then return false end
 local a=b:GetAbilityByName('alchemist_chemical_rage')
 if not a or not Fu.CanCastAbility(a)or math.floor(a:GetBehavior()/4)%2~=1 then return false end
 if not b:IsRooted()or b:IsStunned()or b:IsHexed()or b:IsSilenced()or b:IsInvulnerable()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or Fu.IsTaunted(b)or Fu.IsRealInvisible(b)
  or b:HasModifier('modifier_teleporting')or b:HasModifier('modifier_alchemist_unstable_concoction')
  or b._puckPlan or b._enigmaCombo or b._invokerPlan or b._facingCast then return false end
 if DotaTime()<(b._chemicalDispelUntil or-1)then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').PendingChannel(b)then return false end
 local analysis=require(GetScriptDirectory()..'/FuncLib/systems/dispel').AnalyzeDebuffs(b)
 if not analysis.canBasicDispel or (analysis.basicScore or 0)<5 then return false end
 if HP(b)>.65 and not(b:WasRecentlyDamagedByAnyHero(2)and HP(b)<.85)then return false end
 for _,u in ipairs(Fu.GetNearbyHeroes(b,900,true,BOT_MODE_NONE)or{})do
  if V(u)and u:IsHero()and u:GetTeam()~=b:GetTeam()and not Fu.IsSuspiciousIllusion(u)
   and not u:IsStunned()and not u:IsHexed()and GetUnitToUnitDistance(b,u)<=900 then return a end
 end
 return false
end
function X.TryProjectileRage(b,Fu,copiedEvaluator)
 local cleanse=X.ChemicalRageDispel(b,Fu)
 if cleanse then
  b:Action_UseAbility(cleanse);b._chemicalDispelUntil=DotaTime()+.2
  print('[CHEMICAL_RAGE_DISPEL] t='..DotaTime()..' pid='..b:GetPlayerID()..' actualOwner='..b:GetUnitName())
  return true
 end
 -- An urgent copied defense must precede consumables, but its existing copied
 -- controller must still own the order receipt and the decision to return form.
 if b and not b:IsNull()and b:GetUnitName()=='npc_dota_hero_morphling'and b._copiedHeroActiveCall~='npc_dota_hero_life_stealer'then
  if type(copiedEvaluator)~='function'or not b:HasModifier('modifier_morphling_replicate_manager')then return false end
  local first=b:GetAbilityInSlot(0)
  if not first or first:IsNull()or first:GetName()~='life_stealer_rage'or not X.ProjectileRageThreat(b,Fu)then return false end
  local serial=b._copiedHeroAcceptedSkillSerial or 0
  copiedEvaluator()
  return (b._copiedHeroAcceptedSkillSerial or 0)~=serial
 end
 local a=X.ProjectileRageThreat(b,Fu);if not a then return false end
 b:Action_UseAbility(a);b._firstStunRageUntil=DotaTime()+.2
 print('[PROJECTILE_RAGE] t='..DotaTime()..' pid='..b:GetPlayerID()..' actualOwner='..b:GetUnitName()..' priorDamageRequired=false')
 return true
end
return X
