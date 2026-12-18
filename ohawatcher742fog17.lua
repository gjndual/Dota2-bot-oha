-- TEMPORARY native utility capture effect test; before/after real team fog, no FOW grants.
local E=require('bots/FuncLib/systems/log').emit
if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return end
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
local function T()return GameRules:GetDOTATime(false,false)end
local function V(u)return u and not u:IsNull()end
local names={'npc_dota_hero_grimstroke','npc_dota_hero_winter_wyvern'};local index=1;local phase='wait';local deadline=T()+90;local h,id,lamp,a,old,created,started,seenChannel,nativeRequest,returnAt
local function Mask(team,p)local t={};for _,off in ipairs({Vector(0,0,0),Vector(250,0,0),Vector(0,250,0),Vector(-250,0,0),Vector(0,-250,0)})do t[#t+1]=tostring(IsLocationVisible(team,p+off))end;return table.concat(t,',')end
local function Restore()
 if V(h)and not h:IsChanneling()then
  if old and h:IsAlive()then FindClearSpaceForUnit(h,old,true)end;old=nil
  if created then h:RemoveAbility('ability_lamp_use');created=false end
  E('[WATCHER74217_FOG_TEST] t='..T()..' phase=temporary_fixture_restored team='..h:GetTeamNumber())
 end
end
host:SetContextThink('oha742WatcherFog17',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then Restore();return nil end
 local now=T();if now>deadline then Restore();E('[WATCHER74217_FOG_TEST] phase=deadline_not_executed');return nil end
 if phase=='wait'then
  h=nil;for pid=0,23 do local u=PlayerResource:GetSelectedHeroEntity(pid);if V(u)and u:GetUnitName()==names[index]then h,id=u,pid end end
  if not V(h)or not h:IsAlive()or h:IsChanneling()or h:IsStunned()or h:IsInvulnerable()or h:GetHealth()/h:GetMaxHealth()<.7 then return .2 end
  local active=h:GetCurrentActiveAbility();if V(active)and active:IsInAbilityPhase()then return .2 end
  lamp=nil
  for _,u in ipairs(Entities:FindAllByClassname('npc_dota_lantern'))do
   local p=u:GetAbsOrigin()
   if Mask(h:GetTeamNumber(),p)=='false,false,false,false,false'then
    local enemies=FindUnitsInRadius(h:GetTeamNumber(),p,nil,1400,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_NONE,FIND_ANY_ORDER,false)
    local friends=FindUnitsInRadius(h:GetTeamNumber(),p,nil,2400,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false)
    if #enemies==0 and #friends==0 then lamp=u;break end
   end
  end
  if not lamp then return 1 end
  local team=h:GetTeamNumber();old=h:GetAbsOrigin();a=h:FindAbilityByName('ability_lamp_use');created=false
  if not V(a)then a=h:AddAbility('ability_lamp_use');created=V(a);if created then a:SetLevel(1)end end
  if not V(a)then E('[WATCHER74217_FOG_TEST] phase=utility_unavailable');return nil end
  E('[WATCHER74217_FOG_TEST] t='..now..' phase=baseline_dark team='..team..' lamp='..lamp:entindex()..' origin='..tostring(lamp:GetAbsOrigin())..' fog='..Mask(team,lamp:GetAbsOrigin())..' noAlliedProviders2400=true')
  FindClearSpaceForUnit(h,lamp:GetAbsOrigin()+Vector(90,0,0),true);phase='observe';started=now;seenChannel=false;nativeRequest=false
 elseif phase=='observe'then
  if not V(h)or not h:IsAlive()then Restore();return nil end
  local c=h:GetCurrentActiveAbility();local casting=V(c)and c:GetAbilityName()=='ability_lamp_use'
  if h:IsChanneling()and casting and not seenChannel then seenChannel=true;E('[WATCHER74217_FOG_TEST] t='..now..' phase=actual_native_channel team='..h:GetTeamNumber()..' forcedRequest='..tostring(nativeRequest))end
  if seenChannel and not h:IsChanneling()and now-started>=1.3 then Restore();phase='observe_fog';returnAt=now
  elseif not seenChannel and now-started>3 then
   if nativeRequest then Restore();E('[WATCHER74217_FOG_TEST] phase=no_channel_effect');return nil end
   if (h:GetAbsOrigin()-lamp:GetAbsOrigin()):Length2D()>200 then FindClearSpaceForUnit(h,lamp:GetAbsOrigin()+Vector(90,0,0),true)end
   h:CastAbilityOnTarget(lamp,a,id);nativeRequest=true;started=now
  end
 elseif phase=='observe_fog'and now-returnAt>5 then
  local fog=Mask(h:GetTeamNumber(),lamp:GetAbsOrigin())
  local friends=FindUnitsInRadius(h:GetTeamNumber(),lamp:GetAbsOrigin(),nil,2400,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false)
  E('[WATCHER74217_FOG_TEST] t='..now..' phase=after_fixture_left team='..h:GetTeamNumber()..' fog='..fog..' alliedProviders2400='..#friends..' nativeAIOnly='..tostring(not nativeRequest)..' noDirectOwnershipOrFOWWrite=true')
  index=index+1;if index>#names then E('[WATCHER74217_FOG_TEST] phase=finished');return nil end;phase='wait';deadline=now+90
 end
 return .1
end,.2)
E('[WATCHER74217_FOG_TEST] phase=scheduled')
