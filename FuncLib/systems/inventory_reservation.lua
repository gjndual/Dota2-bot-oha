-- One reservation owner per hero; changes are logged, not every frame.
local X={};local pins={}
local function Log(b,phase,extra)
 print(string.format('[INVENTORY_TRACE] t=%.3f pid=%d phase=%s %s',DotaTime(),b:GetPlayerID(),phase,extra or ''))
end
local function Item(h)
 if not h or h:IsNull() then return 'empty' end
 local cd=h.GetCooldownTimeRemaining and h:GetCooldownTimeRemaining() or -1
 return string.format('%s:%s:charges=%d:cd=%.2f:usable=%s',h:GetName(),tostring(h),h:GetCurrentCharges(),cd,tostring(h:IsFullyCastable()))
end
function X.Get(b)
 if not b:IsHero() or b:IsIllusion() or b:HasModifier('modifier_arc_warden_tempest_double')
  or b:HasModifier('modifier_meepo_divided_we_stand') then return nil end
 local p=b._ohaInventoryReservation or pins[b:GetPlayerID()]
 if p and (DotaTime()>=p.untilTime or not b:IsAlive()) then pins[b:GetPlayerID()]=nil;b._ohaInventoryReservation=nil;p=nil end
 return p
end
-- Guard the full backpack/main exchanges observed immediately before stalls.
-- Native causality is pending verification; retain empty-slot and internal sorting.
function X.CanSwap(b,a,c)
 if not b or b:IsNull()then return false end
 if b:GetUnitName()~='npc_dota_hero_meepo'then return true end
 local crossing=a>=0 and a<=5 and c>=6 and c<=8 or c>=0 and c<=5 and a>=6 and a<=8
 if not crossing then return true end
 return not b:GetItemInSlot(a)or not b:GetItemInSlot(c)
end
function X.Reserve(b,main,bp,owner,seconds)
 if not X.CanSwap(b,main,bp)then return false end
 local existing=X.Get(b);if existing and existing.owner~=owner then return false end
 local p={main=main,bp=bp,owner=owner,untilTime=DotaTime()+seconds,nextTrace=0}
 pins[b:GetPlayerID()]=p;b._ohaInventoryReservation=p
 Log(b,'reserve',string.format('owner=%s main=%d bp=%d',owner,main,bp));return true
end
function X.Release(b,owner)
 local p=X.Get(b);if p and p.owner==owner then pins[b:GetPlayerID()]=nil;b._ohaInventoryReservation=nil;Log(b,'release','owner='..owner) end
end
function X.Renew(b,owner,untilTime)
 local p=X.Get(b);if p and p.owner==owner then p.untilTime=untilTime end
end
function X.Observe(b)
 local p=X.Get(b);if not p or DotaTime()<p.nextTrace then return end;p.nextTrace=DotaTime()+0.25
 local main,bp=b:GetItemInSlot(p.main),b:GetItemInSlot(p.bp)
 local sig=Item(main)..'|'..Item(bp)
 -- Cooldowns are included in a throttled snapshot; handles/charges reveal merges and replacement.
 local identity=tostring(main)..':'..(main and main:GetCurrentCharges() or 0)..'|'..tostring(bp)..':'..(bp and bp:GetCurrentCharges() or 0)
 if identity~=p.identity or DotaTime()>=(p.nextSnapshot or 0) then
  p.identity=identity;p.nextSnapshot=DotaTime()+4
  Log(b,'slots','owner='..p.owner..' main={'..Item(main)..'} bp={'..Item(bp)..'}')
 end
end
function X.BeforeSwap(b,a,c)
 if not X.CanSwap(b,a,c)then return true end
 local p=X.Get(b);if not p then return false end
 if a~=p.main and c~=p.main and a~=p.bp and c~=p.bp then return false end
 local own=b._inventorySwapOwner==p.owner or p.owner=='lotus' and b._lotusOwnSwap
 if own then Log(b,'owner_swap','owner='..p.owner..' slots='..a..','..c);return false end
 if DotaTime()>=(p.nextBlocked or 0) then
  p.nextBlocked=DotaTime()+2
  local source=debug and debug.traceback and debug.traceback('',2) or 'unavailable'
  Log(b,'blocked_swap','owner='..p.owner..' slots='..a..','..c..' source='..source:gsub('\n',' > '))
 end
 return true
end
function X.Swap(b,a,c,owner)
 b._inventorySwapOwner=owner;local ok,err=pcall(b.ActionImmediate_SwapItems,b,a,c);b._inventorySwapOwner=nil
 if not ok then error(err) end
end
-- Stackability/maxima from current client item definitions; 0 means no declared cap.
-- Current client neutral-slot flags; avoid the legacy uninitialized level table.
local pickupNeutral={["item_ancient_guardian"]=true,["item_apex"]=true,["item_arcane_ring"]=true,["item_ascetic_cap"]=true,["item_ash_legion_shield"]=true,["item_avianas_feather"]=true,["item_ballista"]=true,["item_black_grimoire"]=true,["item_black_powder_bag"]=true,["item_book_of_shadows"]=true,["item_bottomless_chalice"]=true,["item_broom_handle"]=true,["item_bullwhip"]=true,["item_ceremonial_robe"]=true,["item_chipped_vest"]=true,["item_cloak_of_flames"]=true,["item_clumsy_net"]=true,["item_conjurers_catalyst"]=true,["item_craggy_coat"]=true,["item_crippling_crossbow"]=true,["item_dagger_of_ristul"]=true,["item_dandelion_amulet"]=true,["item_defiant_shell"]=true,["item_demonicon"]=true,["item_desolator_2"]=true,["item_dezun_bloodrite"]=true,["item_divine_regalia"]=true,["item_divine_regalia_broken"]=true,["item_dormant_curio"]=true,["item_doubloon"]=true,["item_dragon_scale"]=true,["item_duelist_gloves"]=true,["item_eldwurms_edda"]=true,["item_elixer"]=true,["item_elven_tunic"]=true,["item_enchanted_quiver"]=true,["item_enchanters_bauble"]=true,["item_enhancement_alert"]=true,["item_enhancement_audacious"]=true,["item_enhancement_boundless"]=true,["item_enhancement_brawny"]=true,["item_enhancement_crude"]=true,["item_enhancement_curious"]=true,["item_enhancement_dominant"]=true,["item_enhancement_evolved"]=true,["item_enhancement_feverish"]=true,["item_enhancement_fierce"]=true,["item_enhancement_fleetfooted"]=true,["item_enhancement_greedy"]=true,["item_enhancement_hulking"]=true,["item_enhancement_keen_eyed"]=true,["item_enhancement_manic"]=true,["item_enhancement_mystical"]=true,["item_enhancement_nimble"]=true,["item_enhancement_quickened"]=true,["item_enhancement_restorative"]=true,["item_enhancement_thick"]=true,["item_enhancement_timeless"]=true,["item_enhancement_titanic"]=true,["item_enhancement_tough"]=true,["item_enhancement_vampiric"]=true,["item_enhancement_vast"]=true,["item_enhancement_vital"]=true,["item_enhancement_wise"]=true,["item_essence_ring"]=true,["item_ex_machina"]=true,["item_eye_of_the_vizier"]=true,["item_faded_broach"]=true,["item_fallen_sky"]=true,["item_flayers_bota"]=true,["item_flicker"]=true,["item_foragers_kit"]=true,["item_force_boots"]=true,["item_force_field"]=true,["item_fusion_rune"]=true,["item_gale_guard"]=true,["item_giant_maul"]=true,["item_giants_ring"]=true,["item_gossamer_cape"]=true,["item_grisgris"]=true,["item_grove_bow"]=true,["item_gunpowder_gauntlets"]=true,["item_harmonizer"]=true,["item_havoc_hammer"]=true,["item_heavy_blade"]=true,["item_helm_of_the_undying"]=true,["item_horizon"]=true,["item_idol_of_screeauk"]=true,["item_illusionsts_cape"]=true,["item_imp_claw"]=true,["item_iron_talon"]=true,["item_ironwood_tree"]=true,["item_jidi_pollen_bag"]=true,["item_keen_optic"]=true,["item_kobold_cup"]=true,["item_lance_of_pursuit"]=true,["item_light_collector"]=true,["item_magnifying_monocle"]=true,["item_mana_draught"]=true,["item_mango_tree"]=true,["item_martyrs_plate"]=true,["item_mechanical_arm"]=true,["item_medallion_of_courage"]=true,["item_metamorphic_mandible"]=true,["item_mind_breaker"]=true,["item_minotaur_horn"]=true,["item_mirror_shield"]=true,["item_misericorde"]=true,["item_mysterious_hat"]=true,["item_nemesis_curse"]=true,["item_nether_shawl"]=true,["item_ninja_gear"]=true,["item_occult_bracelet"]=true,["item_ocean_heart"]=true,["item_ogre_seal_totem"]=true,["item_orb_of_destruction"]=true,["item_outworld_staff"]=true,["item_paintball"]=true,["item_paladin_sword"]=true,["item_panic_button"]=true,["item_partisans_brand"]=true,["item_penta_edged_sword"]=true,["item_philosophers_stone"]=true,["item_phoenix_ash"]=true,["item_pirate_hat"]=true,["item_pogo_stick"]=true,["item_polliwog_charm"]=true,["item_poor_mans_shield"]=true,["item_possessed_mask"]=true,["item_princes_knife"]=true,["item_prophets_pendulum"]=true,["item_psychic_headband"]=true,["item_pupils_gift"]=true,["item_pyrrhic_cloak"]=true,["item_quickening_charm"]=true,["item_quicksilver_amulet"]=true,["item_rattlecage"]=true,["item_recipe_fallen_sky"]=true,["item_recipe_trident"]=true,["item_repair_kit"]=true,["item_riftshadow_prism"]=true,["item_ring_of_aquila"]=true,["item_rippers_lash"]=true,["item_royal_jelly"]=true,["item_safety_bubble"]=true,["item_searing_signet"]=true,["item_seeds_of_serenity"]=true,["item_seer_stone"]=true,["item_serrated_shiv"]=true,["item_sisters_shroud"]=true,["item_spark_of_courage"]=true,["item_spell_prism"]=true,["item_spellslinger"]=true,["item_spider_legs"]=true,["item_spy_gadget"]=true,["item_stonefeather_satchel"]=true,["item_stormcrafter"]=true,["item_the_leveller"]=true,["item_third_eye"]=true,["item_tier1_token"]=true,["item_tier2_token"]=true,["item_tier3_token"]=true,["item_tier4_token"]=true,["item_tier5_token"]=true,["item_timeless_relic"]=true,["item_titan_sliver"]=true,["item_tome_of_aghanim"]=true,["item_trickster_cloak"]=true,["item_trident"]=true,["item_trusty_shovel"]=true,["item_unrelenting_eye"]=true,["item_unstable_wand"]=true,["item_unwavering_condition"]=true,["item_vambrace"]=true,["item_vampire_fangs"]=true,["item_vindicators_axe"]=true,["item_weighted_dice"]=true,["item_whisper_of_the_dread"]=true,["item_witless_shako"]=true,["item_woodland_striders"]=true}
--7.42 actual neutral pool additions.
pickupNeutral['item_chipped_vest']=true
pickupNeutral['item_ash_legion_shield']=true
pickupNeutral['item_possessed_mask']=true
pickupNeutral['item_dormant_curio']=true
pickupNeutral['item_red_ledger']=true
pickupNeutral['item_weighted_dice']=true
pickupNeutral['item_polliwog_charm']=true
pickupNeutral['item_seeds_of_serenity']=true
pickupNeutral['item_foragers_kit']=true
pickupNeutral['item_kobold_cup']=true
pickupNeutral['item_stonefeather_satchel']=true
pickupNeutral['item_pogo_stick']=true
pickupNeutral['item_psychic_headband']=true
pickupNeutral['item_safety_bubble']=true
pickupNeutral['item_metamorphic_mandible']=true
pickupNeutral['item_jidi_pollen_bag']=true
pickupNeutral['item_brick']=true
pickupNeutral['item_crippling_crossbow']=true
pickupNeutral['item_imp_claw']=true
pickupNeutral['item_gunpowder_gauntlets']=true
pickupNeutral['item_defiant_shell']=true
pickupNeutral['item_partisans_brand']=true
pickupNeutral['item_spellslinger']=true
pickupNeutral['item_mana_draught']=true
pickupNeutral['item_prophets_pendulum']=true
pickupNeutral['item_dandelion_amulet']=true
pickupNeutral['item_idol_of_screeauk']=true
pickupNeutral['item_balmhook']=true
pickupNeutral['item_rattlecage']=true
pickupNeutral['item_stormcrafter']=true
pickupNeutral['item_enchanters_bauble']=true
pickupNeutral['item_ceremonial_robe']=true
pickupNeutral['item_harmonizer']=true
pickupNeutral['item_vile_phial']=true
pickupNeutral['item_serrated_shiv']=true
pickupNeutral['item_revenants_brooch']=true
pickupNeutral['item_fallen_sky']=true
pickupNeutral['item_flicker']=true
pickupNeutral['item_minotaur_horn']=true
pickupNeutral['item_mind_breaker']=true
pickupNeutral['item_divine_regalia']=true
pickupNeutral['item_heavy_blade']=true
pickupNeutral['item_helm_of_the_hivemind']=true
pickupNeutral['item_dezun_bloodrite']=true
pickupNeutral['item_conjurers_catalyst']=true
pickupNeutral['item_giants_ring']=true
pickupNeutral['item_demonicon']=true
pickupNeutral['item_riftshadow_prism']=true
local pickupStack={["item_blood_grenade"]=2,["item_cheese"]=0,["item_clarity"]=0,["item_dust"]=0,["item_enchanted_mango"]=3,["item_famango"]=3,["item_flask"]=0,["item_foragers_health"]=5,["item_foragers_mana"]=5,["item_foragers_stats"]=5,["item_great_famango"]=2,["item_greater_famango"]=3,["item_madstone_bundle"]=0,["item_mutation_tombstone"]=0,["item_river_painter"]=0,["item_river_painter2"]=0,["item_river_painter3"]=0,["item_river_painter4"]=0,["item_river_painter5"]=0,["item_river_painter6"]=0,["item_river_painter7"]=0,["item_royale_with_cheese"]=0,["item_smoke_of_deceit"]=0,["item_tango"]=0,["item_tpscroll"]=0,["item_ward_observer"]=0,["item_ward_sentry"]=0}
function X.PickupSpace(b,a)
 if not b or b:IsNull()or not b:IsAlive()or not a or a:IsNull()then return false end
 local name=a:GetName()
 if name=='item_aegis'and not require(GetScriptDirectory()..'/FuncLib/systems/roshan_loot').CanTakeAegis(b)then return false end
 local last=name=='item_aegis'and 5 or 8
 if name=='item_tpscroll'then local old=b:GetItemInSlot(15);if not old or old:GetName()==name then return true end end
 for i=0,last do if not b:GetItemInSlot(i)then return true end end
 if name~='item_aegis'and not b:GetItemInSlot(16)
  and pickupNeutral[name]==true then return true end
 local cap=pickupStack[name]
 for i=0,8 do local old=b:GetItemInSlot(i)
  if old then
   local n=old:GetName()
   -- Bot item-charge queries on a ground capped stack were followed by native exits.
   -- With no free slot, only an uncapped stack guarantees space without that query.
   if cap==0 and n==name then return true end
   if(name=='item_ward_observer'or name=='item_ward_sentry'or name=='item_ward_dispenser')
    and(n=='item_ward_observer'or n=='item_ward_sentry'or n=='item_ward_dispenser')then return true end
  end
 end
 return false
end
function X.BearTransferReserved(b,a)
 if not b or not a or a:IsNull()or b:GetUnitName()~='npc_dota_hero_lone_druid'or not b._ldItemTransfer then return false end
 local ld=require(GetScriptDirectory()..'/FuncLib/systems/utils').GetLoneDruid(b)
 local bear=ld and ld.bear
 return bear and not bear:IsNull()and bear:IsAlive()and ld.bearItemsMap and ld.bearItemsMap[a:GetName()]
  and bear:FindItemSlot(a:GetName())<0 or false
end
function X.PickupOrder(b,a)
 if not X.PickupSpace(b,a)or X.BearTransferReserved(b,a)then return false end
 local present=false;for _,drop in pairs(GetDroppedItemList()or{})do if drop.item==a then present=true;break end end
 if not present then return false end
 local now=DotaTime();if b._pickupOrderItem==a and now<(b._pickupOrderNext or -1)then return false end
 b._pickupOrderItem=a;b._pickupOrderNext=now+.35
 return true
end

return X
