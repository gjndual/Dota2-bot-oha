-- Beastmaster's existing army and spell routes; no changes to map tasks.
local X={}
local clear={npc_dota_hero_earthshaker=2,npc_dota_hero_sven=2,npc_dota_hero_axe=1,npc_dota_hero_bristleback=1,npc_dota_hero_gyrocopter=1,npc_dota_hero_kunkka=1,npc_dota_hero_leshrac=1,npc_dota_hero_sand_king=1,npc_dota_hero_enigma=1}
function X.ClearRisk(names)local score=0;for _,name in ipairs(names or{})do score=score+(clear[name]or 0)end;return score end
function X.Resolve(b,army,position,names)
 local out={};for i,n in ipairs(army)do out[i]=n end
 if position~=3 then return out end
 if not names then names={};for _,id in ipairs(GetTeamPlayers(b:GetTeam()==2 and 3 or 2)or{})do names[#names+1]=GetSelectedHeroName(id)end end
 if X.ClearRisk(names)>=3 then
  b._beastBuildRoute='initiation'
  return{'item_tango','item_double_branches','item_quelling_blade','item_magic_stick','item_boots','item_magic_wand','item_power_treads','item_blink','item_black_king_bar','item_ultimate_scepter','item_aghanims_shard','item_assault','item_octarine_core','item_ultimate_scepter_2'}
 end
 b._beastBuildRoute='army'
 -- Finish the boots before the expensive ancient upgrade; retain the Dom first timing.
 local boots,overlord
 for i,n in ipairs(out)do if n=='item_power_treads'then boots=i elseif n=='item_helm_of_the_overlord'then overlord=i end end
 if boots and overlord and boots>overlord then table.remove(out,boots);table.insert(out,overlord,'item_power_treads')end
 return out
end
function X.SkipDuplicateAura(b)
 if b:GetUnitName()~='npc_dota_hero_beastmaster'or b.currBuyingItemInPurchaseList or b.currBuyingBasicItem
  or #(b.currBuyingBasicItemList or{})>0 or b:GetStashValue()>0 or b:GetCourierValue()>0 then return false end
 local q=b.purchaseListInReverseOrder;if not q or q[#q]~='item_assault'then return false end
 for i=1,5 do local ally=GetTeamMember(i)
  if ally and ally~=b and not ally:IsNull()and not ally:IsIllusion()then
   for slot=0,5 do local item=ally:GetItemInSlot(slot)
    if item and item:GetName()=='item_assault'then table.remove(q);print('[BEAST_BUILD] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=completed_gap_skip_duplicate_assault');return true end
   end
  end
 end
 return false
end
-- The army profile ended at Blessing while retaining a wand/basic Blink/Treads.
-- Add one legal terminal upgrade only after the previous purchase and delivery settle.
function X.FinishCoreBuild(b,Fu)
 if b:GetUnitName()~='npc_dota_hero_beastmaster'or Fu.Role.GetPosition(b)>3
  or b.currBuyingItemInPurchaseList or b.currBuyingBasicItem or #(b.currBuyingBasicItemList or{})>0
  or b:GetStashValue()>0 or b:GetCourierValue()>0 then return false end
 local q=b.purchaseListInReverseOrder;if not q or #q>0 then return false end
 local function Has(n)return b:FindItemSlot(n)>=0 end
 local nextItem
 if Has('item_blink')and not Has('item_overwhelming_blink')and not Has('item_swift_blink')and not Has('item_arcane_blink')then nextItem='item_overwhelming_blink'
 elseif not Has('item_octarine_core')then nextItem='item_octarine_core'
 elseif not Has('item_travel_boots_2')and(Has('item_power_treads')or Has('item_travel_boots'))then nextItem=Has('item_travel_boots')and'item_travel_boots_2'or'item_travel_boots'end
 if not nextItem then return false end
 q[1]=nextItem
 print('[BEAST_BUILD] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=terminal_upgrade_queued item='..nextItem)
 return true
end

return X
