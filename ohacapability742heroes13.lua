local E=require('bots/FuncLib/systems/log').emit
local targets={npc_dota_hero_omniknight='item_ultimate_scepter',npc_dota_hero_dazzle='item_aghanims_shard',npc_dota_hero_chen='item_aghanims_shard'}
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
host:SetContextThink('oha742CapabilitiesByHero13',function()
 if GameRules:GetDOTATime(false,false)<145 then return 1 end
 for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
  if h and not h:IsNull()and targets[h:GetUnitName()]then
   local name=targets[h:GetUnitName()];local key=name=='item_aghanims_shard'and 'modifier_item_aghanims_shard'or'modifier_item_ultimate_scepter';local before=h:HasModifier(key);local found=false
   for i=0,18 do local a=h:GetItemInSlot(i);if a and a:GetAbilityName()==name then found=true end end
   if not before and not found then h:AddItemByName(name)end
   E('[NORMAL74213_CORRECT_CAPABILITY_FIXTURE] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' hero='..h:GetUnitName()..' item='..name..' modifierBefore='..tostring(before)..' alreadyItem='..tostring(found)..' modifierAfter='..tostring(h:HasModifier(key))..' notPurchaseCredit=true')
  end
 end
 return nil
end,.5)
E('[NORMAL74213_FIXTURE_ID_REVIEW] actualbots=1through10 coach0 initial3capabilityitemsfixedIDs2_4_9willBeWrongHero;retainAndRecordExtraFixtureItems;correctByActualHeroNameAt145;NoBalanceCreditAfter120=true')
