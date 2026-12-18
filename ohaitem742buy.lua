-- TEMPORARY controlled item-purchase scenario, never packaged.
local X={};local wanted={
 npc_dota_hero_morphling='item_caduceus',npc_dota_hero_pugna='item_starforge',
 npc_dota_hero_brewmaster='item_skypiercer',npc_dota_hero_chen='item_ristuls_devotion',
 npc_dota_hero_dazzle='item_bloodslinger',npc_dota_hero_chaos_knight='item_berserkers_sabatons',
 npc_dota_hero_meepo='item_skypiercer',npc_dota_hero_lone_druid='item_caduceus',
 npc_dota_hero_beastmaster='item_skypiercer',npc_dota_hero_undying='item_starforge'}
function X.Prepare(b)
 if GetGameMode()~=23 or not wanted[b:GetUnitName()]then return false end
 for _,team in ipairs({2,3})do local ids=GetTeamPlayers(team);if #ids~=5 then return false end
  for _,id in ipairs(ids)do if not IsPlayerBot(id)or not wanted[GetSelectedHeroName(id)]then return false end end
 end
 if require(GetScriptDirectory()..'/FuncLib/func_utils').IsMeepoClone(b)then return true end
 if DotaTime()<0 then return true end
 if not b._item742Test then
  b._item742Test=true;b.purchaseListInReverseOrder={wanted[b:GetUnitName()]}
  b.currBuyingItemInPurchaseList=nil;b.currBuyingBasicItem=nil;b.currBuyingBasicItemList={};b.currBuyingBasicItemRefList={};b.currBuyingRequiredCounts=nil
  b.sLastRepeatItem=nil;b.rebuildCount=0;b.countInvCheck=0
  local c=GetItemComponents(wanted[b:GetUnitName()]);local names={}
  for _,parts in ipairs(c or{})do for _,n in ipairs(parts)do names[#names+1]=n end end
  print('[ITEM742_TEST_QUEUE] pid='..b:GetPlayerID()..' target='..wanted[b:GetUnitName()]..' nativeComponents='..table.concat(names,','))
 end
 return false
end
return X
