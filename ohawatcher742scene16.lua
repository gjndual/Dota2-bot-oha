-- TEMPORARY native Watcher utility ability test; never changes ownership directly.
local E=require('bots/FuncLib/systems/log').emit
if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return end
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local function T()return GameRules:GetDOTATime(false,false)end
local function V(u)return u and not u:IsNull()end
local h,id;for pid=0,23 do local u=PlayerResource:GetSelectedHeroEntity(pid);if V(u)and u:GetUnitName()=='npc_dota_hero_grimstroke'then h,id=u,pid end end
if not h then return end
local phase='wait';local deadline=T()+100;local lamp,a,created,started;local channelSeen=false;local last=''
local function Clean(why)
 if created and V(h)and not h:IsChanneling()then h:RemoveAbility('ability_lamp_use');E('[WATCHER74216_SCENE] t='..T()..' phase=temporary_ability_removed reason='..why..' abilityCount='..h:GetAbilityCount())end
 return nil
end
host:SetContextThink('oha742WatcherScene16',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return Clean('postgame')end
 local now=T()
 if now>deadline then E('[WATCHER74216_SCENE] t='..now..' phase=not_executed_or_expired');return Clean('deadline')end
 if phase=='wait'then
  if not h:IsAlive()or h:IsChanneling()or h:IsStunned()or h:IsInvulnerable()or h:GetHealth()/h:GetMaxHealth()<.7 then return .2 end
  local active=h:GetCurrentActiveAbility();if V(active)and active:IsInAbilityPhase()then return .2 end
  local enemies=FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,900,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE,FIND_ANY_ORDER,false);if #enemies>0 then return .2 end
  for _,u in ipairs(Entities:FindAllByClassname('npc_dota_lantern'))do if (u:GetAbsOrigin()-h:GetAbsOrigin()):Length2D()<190 and u:GetTeamNumber()~=h:GetTeamNumber()then lamp=u;break end end
  if not lamp then return .2 end
  a=h:FindAbilityByName('ability_lamp_use');if not V(a)then a=h:AddAbility('ability_lamp_use');created=V(a);if created then a:SetLevel(1)end end
  if not V(a)then E('[WATCHER74216_SCENE] phase=native_utility_unavailable');return nil end
  E('[WATCHER74216_SCENE] t='..now..' phase=native_utility_added pid='..id..' created='..tostring(created)..' level='..a:GetLevel()..' active='..tostring(a:IsActivated())..' hidden='..tostring(a:IsHidden())..' teamBefore='..lamp:GetTeamNumber()..' lamp='..lamp:entindex()..' noOrderYet=true')
  phase='observe_native';started=now
 else
  if not V(lamp)or not V(h)then return Clean('unit_invalid')end
  local active=h:GetCurrentActiveAbility();local name=V(active)and active:GetAbilityName()or'nil';local m=lamp:FindModifierByName('modifier_watcher_state');local sig=lamp:GetTeamNumber()..':'..tostring(m and m:GetStackCount())..':'..tostring(h:IsChanneling())..':'..name
  if sig~=last then last=sig;E('[WATCHER74216_SCENE] t='..now..' phase=actual_state team='..lamp:GetTeamNumber()..' state='..tostring(m and m:GetStackCount())..' channel='..tostring(h:IsChanneling())..' active='..name..' stage='..phase)end
  if h:IsChanneling()and name=='ability_lamp_use'then channelSeen=true end
  if lamp:GetTeamNumber()==h:GetTeamNumber()then E('[WATCHER74216_SCENE] t='..now..' phase=actual_capture channelSeen='..tostring(channelSeen)..' control='..phase);return Clean('actual_capture')end
  if phase=='observe_native'and now-started>5 and not h:IsChanneling()then
   if (h:GetAbsOrigin()-lamp:GetAbsOrigin()):Length2D()>200 then return Clean('native_walked_away')end
   if a:IsFullyCastable()then h:CastAbilityOnTarget(lamp,a,id);E('[WATCHER74216_SCENE] t='..now..' phase=controlled_native_interact_request noOwnershipWrite=true');phase='observe_requested';started=now else return Clean('native_unavailable')end
  elseif phase=='observe_requested'and now-started>5 and not h:IsChanneling()then return Clean('effect_not_observed')end
 end
 return .1
end,.2)
E('[WATCHER74216_SCENE] phase=scheduled waitsSafeNativeVisitOnly=true')
