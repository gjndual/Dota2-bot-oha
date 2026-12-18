-- TEMPORARY readonly follow-up to native20 recorded natural death at1016.2333.
-- Entity2054 andowner5 were observed in native damage/death events, never invented.
local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local start=GameRules:GetDOTATime(false,false);local deadSeen=false
local function V(u)return u and not u:IsNull()end
local function Inv(u)local t={};for slot=0,8 do local a=u:GetItemInSlot(slot);if V(a)then t[#t+1]=slot..':'..a:GetAbilityName()end end;return table.concat(t,',')end
local old=EntIndexToHScript(2054)
if V(old)and old:GetUnitName():find('npc_dota_lone_druid_bear',1,true)and old:GetPlayerOwnerID()==5 then
 deadSeen=not old:IsAlive();E('[BEAR74220_LIFECYCLE] t='..start..' phase=readonly_baseline entity=2054 deadNow='..tostring(deadSeen)..' inventory='..Inv(old)..' recordedNaturalDeathAt=1016.2333 noDamageFixture=true')
end
host:SetContextThink('oha742NativeBearLifecycle20',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local ok,res=pcall(function()
  local now=GameRules:GetDOTATime(false,false);if now>start+150 then E('[BEAR74220_LIFECYCLE] phase=timeout_not_pass');return nil end
  local owner=PlayerResource:GetSelectedHeroEntity(5)
  if not V(owner)or owner:GetUnitName()~='npc_dota_hero_lone_druid'or not owner:IsAlive()then return 1 end
  for _,u in ipairs(FindUnitsInRadius(owner:GetTeamNumber(),owner:GetAbsOrigin(),nil,25000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_HERO+DOTA_UNIT_TARGET_BASIC,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
   if u:IsAlive()and u:GetUnitName():find('npc_dota_lone_druid_bear',1,true)and u:GetPlayerOwnerID()==5 then
    E('[BEAR74220_LIFECYCLE] t='..now..' phase=actual_live_bear_after_recorded_natural_death owner=5 ownerEntity='..owner:entindex()..' previousEntity=2054 actualEntity='..u:entindex()..' deadBaselineObserved='..tostring(deadSeen)..' inventory='..Inv(u)..' distance='..(u:GetAbsOrigin()-owner:GetAbsOrigin()):Length2D()..' noOrdersOrDamageOrRevival=true');return nil
   end
  end
  return 1
 end)
 if not ok then E('[BEAR74220_LIFECYCLE_READ_ERROR] '..tostring(res));return nil end
 return res
end,.2)
E('[BEAR74220_LIFECYCLE] phase=observe_natural_death_only noFixture=true')
