local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
local function T()return GameRules:GetDOTATime(false,false)end
local function Find(name)for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id);if h and not h:IsNull()and h:GetUnitName()==name then return h,id end end end
local caster,cid,target,tid,cp,tp,started,last,seen;local attempts=0;local deadline=T()+120
host:SetContextThink('oha742BanishScenario13',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local now=T()
 if not started then
  caster,cid=Find('npc_dota_hero_shadow_demon');target,tid=Find('npc_dota_hero_chen')
  if not caster or not target or not caster:IsAlive()or not target:IsAlive()then if now>deadline then E('[MODE74213_BANISH_SCENE] phase=not_executed_deadline');return nil end;return 1 end
  local a=caster:FindAbilityByName('shadow_demon_disruption')
  if not a or a:GetLevel()==0 or not a:IsFullyCastable()then if now>deadline then E('[MODE74213_BANISH_SCENE] phase=not_executed_castability');return nil end;return 1 end
  cp,tp=caster:GetAbsOrigin(),target:GetAbsOrigin();caster:Stop();target:Stop()
  FindClearSpaceForUnit(caster,Vector(-2750,-2450,128),true);FindClearSpaceForUnit(target,Vector(-2450,-2450,128),true)
  caster:CastAbilityOnTarget(target,a,cid);attempts=1;started=now
  E('[MODE74213_BANISH_SCENE] t='..now..' phase=native_cast_requested casterPid='..cid..' targetPid='..tid..' isolatedPositionFixture=true restoreIn8s=true')
 end
 local banished=target:HasModifier('modifier_shadow_demon_disruption');local sig=tostring(banished)..':'..tostring(target:IsInvulnerable())
 if sig~=last then last=sig;E('[MODE74213_BANISH_SCENE] t='..now..' phase=actual_state banished='..tostring(banished)..' invuln='..tostring(target:IsInvulnerable())..' targetAlive='..tostring(target:IsAlive()));if banished then seen=true end end
 if now-started>8 then
  if caster:IsAlive()then caster:Stop();FindClearSpaceForUnit(caster,cp,true)end
  if target:IsAlive()then target:Stop();FindClearSpaceForUnit(target,tp,true)end
  E('[MODE74213_BANISH_SCENE] t='..now..' phase=positions_restored actualBanishSeen='..tostring(seen)..' casterAlive='..tostring(caster:IsAlive())..' targetAlive='..tostring(target:IsAlive()));return nil
 end
 return .2
end,.5)
