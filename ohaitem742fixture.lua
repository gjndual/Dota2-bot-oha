-- TEMPORARY explicit fixtures: public main components, gold, levels only. No cast orders.
local E=require('bots/FuncLib/systems/log').emit
if OHA742_ITEM_FIXTURE then E('[ITEM742_FIXTURE] already_created');return end
local seed={
 npc_dota_hero_morphling={'item_force_staff','item_phylactery'},npc_dota_hero_pugna={'item_meteor_hammer','item_ultimate_scepter'},
 npc_dota_hero_brewmaster={'item_heavens_halberd'},npc_dota_hero_chen={'item_vladmir'},
 npc_dota_hero_dazzle={'item_blood_grenade','item_aghanims_shard'},npc_dota_hero_chaos_knight={'item_phase_boots','item_armlet'},
 npc_dota_hero_meepo={'item_heavens_halberd'},npc_dota_hero_lone_druid={'item_force_staff','item_phylactery'},
 npc_dota_hero_beastmaster={'item_heavens_halberd','item_ultimate_scepter'},npc_dota_hero_undying={'item_meteor_hammer','item_aghanims_shard'}}
local heroes={}
for id=0,9 do
 local u=PlayerResource:GetSelectedHeroEntity(id)
 if PlayerResource:GetSteamAccountID(id)~=0 or not u or u:IsNull()or not seed[u:GetUnitName()]then error('Pure fixed10bot fixture roster required')end
 heroes[#heroes+1]=u
end
OHA742_ITEM_FIXTURE=true
for _,u in ipairs(heroes)do
 for slot=0,14 do local a=u:GetItemInSlot(slot);if a then u:RemoveItem(a)end end
 for _,n in ipairs(seed[u:GetUnitName()])do u:AddItemByName(n)end
 local extra=u:GetPlayerOwnerID()==1 and 'item_brick'or u:GetPlayerOwnerID()==6 and 'item_roshans_banner'or u:GetPlayerOwnerID()==7 and 'item_horn_of_battle_greater'
 if extra then local added=u:AddItemByName(extra)
  if extra~='item_brick'then for slot=0,5 do if u:GetItemInSlot(slot)==added then u:SwapItems(slot,6);break end end end
 end
 u:SetGold(10000,true);u:SetGold(0,false)
 while u:GetLevel()<18 do u:HeroLevelUp(false)end
 u:SetHealth(u:GetMaxHealth());u:SetMana(u:GetMaxMana())
 E('[ITEM742_FIXTURE] pid='..u:GetPlayerOwnerID()..' hero='..u:GetUnitName()..' phase=components_seeded gold=10000 level=18 no_manual_casts=true')
end
local seen={};local host=GameRules:GetGameModeEntity();local untilTime=GameRules:GetDOTATime(false,false)+900
host:SetContextThink('item742_actual_receipts',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME or GameRules:GetDOTATime(false,false)>untilTime then return nil end
 for _,u in ipairs(heroes)do for slot=0,8 do local a=u:GetItemInSlot(slot)
  if a and a:GetAbilityName():match('^item_')and not seen[a:entindex()]then
   seen[a:entindex()]=true
   E('[ITEM742_ACTUAL_INVENTORY] t='..GameRules:GetDOTATime(false,false)..' pid='..u:GetPlayerOwnerID()..' slot='..slot..' name='..a:GetAbilityName()..' gold='..u:GetGold())
  end
 end end
 return .5
end,.5)
local wanted={item_caduceus=true,item_starforge=true,item_skypiercer=true,item_berserkers_sabatons=true,item_bloodslinger=true,item_horn_of_battle_greater=true,item_roshans_banner=true}
ListenToGameEvent('dota_player_used_ability',function(e)
 if not wanted[e.abilityname]then return end
 local u=PlayerResource:GetSelectedHeroEntity(e.PlayerID);local a=u and u:FindItemInInventory(e.abilityname)
 local ok,detail=pcall(function()
  local t=a and a:GetCursorTarget();local p=a and a:GetCursorPosition()
  return ' target='..tostring(t and t:GetUnitName())..' point='..tostring(p)..' toggle='..tostring(a and a:GetToggleState())
 end)
 E('[ITEM742_ACTUAL_USE] t='..GameRules:GetDOTATime(false,false)..' pid='..e.PlayerID..' name='..e.abilityname..' metadataOK='..tostring(ok)..' detail='..tostring(detail))
end,nil)

ListenToGameEvent('npc_spawned',function(e)
 local u=e.entindex and EntIndexToHScript(e.entindex)
 if u and not u:IsNull()and u.GetUnitName then local name=u:GetUnitName()
  if name:find('creep_',1,true)and name:find('mega',1,true)then
   E('[ITEM742_MEGA_SPAWN] t='..GameRules:GetDOTATime(false,false)..' name='..name..' team='..u:GetTeamNumber()..' point='..tostring(u:GetAbsOrigin()))
  end
 end
end,nil)
