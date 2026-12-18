--TEMPORARY controlled plans/election fixture. No hero combat orders.
local X={};local names={huskar=true,pugna=true,brewmaster=true,chen=true,dazzle=true,chaos_knight=true,meepo=true,lone_druid=true,kez=true,leshrac=true}
local plans={
 huskar={'item_armlet','item_heavens_halberd','item_black_king_bar','item_magic_wand'},pugna={'item_meteor_hammer','item_glimmer_cape','item_magic_wand'},brewmaster={'item_heavens_halberd','item_blink','item_magic_wand'},chen={'item_vladmir','item_mekansm','item_magic_wand'},dazzle={'item_bloodslinger','item_glimmer_cape','item_magic_wand'},chaos_knight={'item_phase_boots','item_armlet','item_black_king_bar','item_magic_wand'},meepo={'item_heavens_halberd','item_magic_wand'},lone_druid={'item_force_staff','item_phylactery','item_magic_wand'},kez={'item_magic_wand'},leshrac={'item_force_staff','item_magic_wand'}}
function X.Prepare(b)
 local h=b:GetUnitName():gsub('npc_dota_hero_','');if GetGameMode()~=23 or not names[h]then return false end
 if not b._item742Pure then
  for _,team in ipairs({2,3})do local ids=GetTeamPlayers(team);if #ids~=5 then return false end;for _,id in ipairs(ids)do if not IsPlayerBot(id)or not names[GetSelectedHeroName(id):gsub('npc_dota_hero_','')]then return false end end end;b._item742Pure=true
 end
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils');if Fu.IsMeepoClone(b)or b:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')then return true end
 if b:GetLevel()<18 then return true end
 if DotaTime()<0 then return true end
 local U=require(GetScriptDirectory()..'/FuncLib/systems/patch742_upgrades');local Item=require(GetScriptDirectory()..'/FuncLib/systems/item')
 if not b._item742Plan then
  b._item742Plan=true;local before={};for i=#b.purchaseListInReverseOrder,1,-1 do before[#before+1]=b.purchaseListInReverseOrder[i]end
  print('[ITEM742_ORDINARY_STARTUP_PLAN] pid='..b:GetPlayerID()..' hero='..h..' role='..Fu.GetPosition(b)..' planned='..table.concat(before,','))
  local input=plans[h];local out=U.Plan(input,Item);b.purchaseListInReverseOrder={};for i=#out,1,-1 do b.purchaseListInReverseOrder[#b.purchaseListInReverseOrder+1]=out[i]end
  b.currBuyingItemInPurchaseList=nil;b.currBuyingBasicItem=nil;b.currBuyingBasicItemList={};b.currBuyingBasicItemRefList={};b.currBuyingRequiredCounts=nil;b.sLastRepeatItem=nil;b.rebuildCount=0;b.countInvCheck=0
  print('[ITEM742_AUTOPLAN_FIXTURE] pid='..b:GetPlayerID()..' input='..table.concat(input,',')..' output='..table.concat(out,',')..' no_final_item_injected=true')
 end
 if DotaTime()>=25 and not b._cap742Bot then
  b._cap742Bot=true
  for slot=0,8 do local a=b:GetAbilityInSlot(slot);if a and not a:IsNull()then print('[CAP742_BOT_META] t='..DotaTime()..' pid='..b:GetPlayerID()..' slot='..slot..' name='..a:GetName()..' behavior='..a:GetBehavior()..' passive='..tostring(a:IsPassive())..' range='..a:GetCastRange()..' vectorMethod='..type(a.SetVectorTargetPosition))end end
 end
 if h=='pugna'and b:IsChanneling()and DotaTime()>=(b._cap742DrainNext or -999)then
  b._cap742DrainNext=DotaTime()+3
  for slot=0,5 do local a=b:GetAbilityInSlot(slot);if a and not a:IsNull()then print('[CAP742_PUGNA_CHANNEL_META] t='..DotaTime()..' name='..a:GetName()..' behavior='..a:GetBehavior()..' ready='..tostring(a:IsFullyCastable())..' cooldown='..a:GetCooldownTimeRemaining())end end
 end
 if h=='huskar'and b:FindItemSlot('item_skypiercer')>=0 and not b._item742SkyAt then b._item742SkyAt=DotaTime()end
 if h=='huskar'and b._item742SkyAt and DotaTime()>=math.max(180,b._item742SkyAt+3)and not b._item742Role then
  b._item742Role=true;b._item742RoleAt=DotaTime();local old=Fu.GetPosition(b);b.assignedRole=3;b.needPurchaseRebuild=true
  print('[ITEM742_ROLE_FIXTURE] pid='..b:GetPlayerID()..' old='..old..' actual='..Fu.GetPosition(b)..' phase=request_real_purchase_rebuild controlled=true')
 end
 if h=='huskar'and b._item742RoleAt and DotaTime()>=b._item742RoleAt+15 and not b._item742RoleRead then
  b._item742RoleRead=true;print('[ITEM742_ROLE_OBSERVED] pid='..b:GetPlayerID()..' skySlot='..b:FindItemSlot('item_skypiercer')..' oldHalberdSlot='..b:FindItemSlot('item_heavens_halberd')..' oldBaseSatisfied='..tostring(U.Satisfies(b,'item_heavens_halberd'))..' future='..table.concat(b.purchaseListInReverseOrder,','))
 end
 if h=='chen'and DotaTime()>=240 and not b._item742Support then
  b._item742Support=true;b.assignedRole=4;local fort=GetAncient(b:GetTeam());fort._ohaSupportCore={seen={},owner={pid=b:GetPlayerID(),hero=b:GetUnitName(),position=4,at=DotaTime(),family='army'}}
  print('[ITEM742_SUPPORT_FIXTURE] pid='..b:GetPlayerID()..' phase=elected_owner_fixture actualPurchaseLogic=true hardGameTriggerNotTested=true')
 end
 if h=='chen'and DotaTime()>=255 and not b._item742SupportRead then
  b._item742SupportRead=true;print('[ITEM742_SUPPORT_OBSERVED] pid='..b:GetPlayerID()..' position='..Fu.GetPosition(b)..' owner='..tostring(require(GetScriptDirectory()..'/FuncLib/systems/support_core').IsOwner(b))..' future='..table.concat(b.purchaseListInReverseOrder,','))
 end
 return false
end
return X
