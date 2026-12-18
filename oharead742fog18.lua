-- TEMPORARY readonly visibility and current purchases; no orders or map writes.
local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
local seen={};local nextBuy=0
local function V(u)return u and not u:IsNull()end
host:SetContextThink('oha742ReadOnlyFog18',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local t=GameRules:GetDOTATime(false,false)
 local ok,why=pcall(function()
  for _,lamp in ipairs(Entities:FindAllByClassname('npc_dota_lantern'))do
   local p=lamp:GetAbsOrigin()
   for _,team in ipairs({2,3})do
    local mask={};for _,off in ipairs({Vector(0,0,0),Vector(250,0,0),Vector(0,250,0),Vector(-250,0,0),Vector(0,-250,0)})do mask[#mask+1]=tostring(IsLocationVisible(team,p+off))end
    local friends=FindUnitsInRadius(team,p,nil,2400,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false)
    local fog=table.concat(mask,',');local key=lamp:entindex()..':'..team;local sig=fog..':'..#friends
    if seen[key]~=sig then seen[key]=sig;E('[WATCHER74218_FOG] t='..t..' team='..team..' entity='..lamp:entindex()..' x='..p.x..' y='..p.y..' fog='..fog..' alliedProviders2400='..#friends..' readonly=true')end
   end
  end
  if t>=nextBuy then nextBuy=t+10
   for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
    if V(h)and(h:GetUnitName()=='npc_dota_hero_tinker'or h:GetUnitName()=='npc_dota_hero_beastmaster')then
     local inv={};for slot=0,14 do local it=h:GetItemInSlot(slot);if V(it)then inv[#inv+1]=slot..':'..it:GetAbilityName()end end
     E('[ITEM74218_NATIVE_READ] t='..t..' pid='..id..' hero='..h:GetUnitName()..' gold='..h:GetGold()..' inventory='..table.concat(inv,','))
    end
   end
  end
 end)
 if not ok then E('[WATCHER74218_FOG_ERROR] '..tostring(why));return nil end
 return 3
end,.2)
E('[WATCHER74218_FOG] phase=readonly_monitor_started')
