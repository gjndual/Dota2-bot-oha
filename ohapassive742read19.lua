-- TEMPORARY readonly real autonomous unit and passive aura observations.
local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local seen={}
local function V(u)return u and not u:IsNull()end
local function Observe(u)
 if not V(u)or u:GetUnitName()~='npc_dota_grimstroke_ink_creature'then return end
 local control='unavailable';if type(u.IsControllableByAnyPlayer)=='function'then control=tostring(u:IsControllableByAnyPlayer())end
 E('[MINION74219_NATIVE_TRACKER] t='..GameRules:GetDOTATime(false,false)..' entity='..u:entindex()..' owner='..tostring(u:GetPlayerOwnerID())..' controllable='..control..' readonly=true')
end
ListenToGameEvent('npc_spawned',function(e)local ok,why=pcall(function()Observe(e.entindex and EntIndexToHScript(e.entindex))end);if not ok then E('[MINION74219_READ_ERROR] '..tostring(why))end end,nil)
for _,u in ipairs(Entities:FindAllByClassname('npc_dota_creature'))do Observe(u)end
host:SetContextThink('oha742PassiveAuraRead19',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local ok,why=pcall(function()
  for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
   if V(h)and h:IsAlive()and h:GetUnitName()=='npc_dota_hero_lycan'then
    local item;for slot=0,5 do local a=h:GetItemInSlot(slot);if V(a)and a:GetAbilityName()=='item_ristuls_devotion'then item=a end end
    if item then
     local units=FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,1200,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_NONE,FIND_ANY_ORDER,false)
     for _,u in ipairs(units)do local mods={};for _,m in ipairs(u:FindAllModifiers())do local name=m:GetName();if name:find('ristul',1,true)or name:find('vlad',1,true)then mods[#mods+1]=name..':'..m:GetStackCount()end end
      if #mods>0 then local key=u:entindex()..':'..table.concat(mods,',');if not seen[key]then seen[key]=true;E('[RISTUL74219_NATIVE_AURA] t='..GameRules:GetDOTATime(false,false)..' owner='..id..' receiver='..u:GetUnitName()..' entity='..u:entindex()..' modifiers='..table.concat(mods,',')..' mainInventory=true readonly=true')end end
     end
    end
   end
  end
 end)
 if not ok then E('[RISTUL74219_READ_ERROR] '..tostring(why));return nil end
 return 2
end,.2)
E('[MINION74219_NATIVE_TRACKER] phase=readonly_observers_started')
