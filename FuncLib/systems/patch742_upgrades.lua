-- Preserve the original essential build, then complete its terminal 7.42 branches.
local X={}
local upgrades={
 {name='item_caduceus',needs={'item_force_staff'},alternate={'item_hurricane_pike'}},
 {name='item_caduceus',needs={'item_phylactery'}},
 {name='item_berserkers_sabatons',needs={'item_armlet'},consumes={'item_phase_boots','item_armlet'},alternate={'item_guardian_greaves','item_boots_of_bearing'},lateAlternate={'item_travel_boots','item_travel_boots_2'}},
 {name='item_skypiercer',needs={'item_heavens_halberd'}},
 {name='item_starforge',needs={'item_meteor_hammer'}},
 {name='item_ristuls_devotion',needs={'item_vladmir'}}
}
local function Has(t,n)for _,v in ipairs(t)do if v==n then return true end end;return false end
local function Contains(Item,name,wanted,depth)
 if name==wanted then return true end
 if not Item or depth>8 or type(Item[name])~='table'then return false end
 for _,part in ipairs(Item[name])do if Contains(Item,part,wanted,depth+1)then return true end end
 return false
end
-- Removed items retain their native definitions and costs, so cost>0 is insufficient.
local removed={item_helm_of_the_overlord=true,item_angels_demise=true,item_javelin=true,
 item_recipe_helm_of_the_overlord=true,item_recipe_angels_demise=true}
local function Replacement(b,n)
 if n=='item_helm_of_the_overlord'then
  return b and b:GetUnitName()=='npc_dota_hero_beastmaster'and'item_ultimate_scepter'or'item_ristuls_devotion'
 elseif n=='item_angels_demise'then return'item_caduceus'end
end
function X.Removed(n)return removed[n]or false end
function X.Normalize(source,b)
 local out,inserted={},{}
 for _,n in ipairs(source or{})do
  local r=removed[n]and Replacement(b,n)or nil
  if r then
   if not Has(out,r)then out[#out+1]=r;inserted[r]=true end
  elseif not removed[n]and not inserted[n]then out[#out+1]=n end
 end
 return out
end
function X.Repair(b)
 if not b or b:IsNull()then return false end
 local q=b.purchaseListInReverseOrder or{};local current=b.currBuyingItemInPurchaseList
 local dirty=removed[current]or removed[b.currBuyingBasicItem]
 for _,n in ipairs(q)do if removed[n]then dirty=true;break end end
 if not dirty then return false end
 local forward={};for i=#q,1,-1 do forward[#forward+1]=q[i]end
 local old=current
 if removed[current]then
  local replacement=Replacement(b,current)
  if replacement then table.insert(forward,1,current)end
 end
 if current and not removed[current]and removed[b.currBuyingBasicItem]and not Has(forward,current)then table.insert(forward,1,current)end
 forward=X.Normalize(forward,b);q={};for i=#forward,1,-1 do q[#q+1]=forward[i]end
 b.purchaseListInReverseOrder=q
 if removed[current]or removed[b.currBuyingBasicItem]then
  b.currBuyingItemInPurchaseList=nil;b.currBuyingBasicItem=nil
  b.currBuyingBasicItemList={};b.currBuyingBasicItemRefList={};b.currBuyingRequiredCounts=nil
  b.lastItemToBuy=nil;b.bPurchaseFromSecret=false;b.SecretShop=false
  b._lastPurchaseAttempt={name=nil,t=-999}
 end
 print('[ITEM742_REMOVED] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=old_target_released previous='..tostring(old)..' next='..tostring(q[#q]))
 return true
end
function X.Plan(source,Item)
 source=X.Normalize(source,type(GetBot)=='function'and GetBot()or nil)
 local armlet=false
 for _,n in ipairs(source)do armlet=armlet or Contains(Item,n,'item_armlet',0)end
 if armlet and not Has(source,'item_guardian_greaves')and not Has(source,'item_boots_of_bearing')and not Has(source,'item_berserkers_sabatons')then
  local kept={};for _,n in ipairs(source)do if n~='item_travel_boots'and n~='item_travel_boots_2'then kept[#kept+1]=n end end;source=kept
 end
 local inserts,scheduled={},{}
 for _,r in ipairs(upgrades)do
  local have=not Has(source,r.name)and not scheduled[r.name];local branch=0
  for _,n in ipairs(r.needs)do
   local at
   for i,v in ipairs(source)do if Contains(Item,v,n,0)then at=i;break end end
   if not at then have=false;break end;branch=math.max(branch,at)
  end
  for _,n in ipairs(r.alternate or{})do if Has(source,n)then have=false;break end end
  if have then
   -- Give two following build entries their existing timing, then finish the branch
   -- before it gets sold for later six-slot replacements.
   local at=math.min(#source,branch+2);inserts[at]=inserts[at]or{};table.insert(inserts[at],r.name);scheduled[r.name]=true
  end
 end
 local out={}
 for i,n in ipairs(source)do out[#out+1]=n;for _,v in ipairs(inserts[i]or{})do out[#out+1]=v end end
 return out
end
-- Purchase equivalence only: a completed terminal item replaces its main branch.
-- Do not treat embedded components as spendable recipe parts.
function X.Satisfies(b,name)
 if not b or b:IsNull()then return false end
 for _,r in ipairs(upgrades)do
  if name==r.name or Has(r.consumes or r.needs,name)then
   local slot=b:FindItemSlot(r.name);if slot>=0 and slot<=14 then return true end
  end
 end
 if name=='item_bloodslinger'or name=='item_blood_grenade'then
  local slot=b:FindItemSlot('item_bloodslinger');return slot>=0 and slot<=14
 end
 return false
end
-- Existing hero-specific Armlet/Force/Halberd/Hammer callers keep working after merging.
-- Only main inventory handles; Phase-to-toggle conversion is deliberately not aliased.
local activeUpgrade={item_armlet='item_berserkers_sabatons',item_force_staff='item_caduceus',
 item_heavens_halberd='item_skypiercer',item_meteor_hammer='item_starforge'}
function X.ActiveEquivalent(b,name)
 local n=activeUpgrade[name];if not n then return nil end
 local slot=b:FindItemSlot(n);if slot>=0 and slot<=5 then return b:GetItemInSlot(slot)end
end
function X.ProtectComponent(b,n)
 for _,r in ipairs(upgrades)do
  if Has(r.consumes or r.needs,n)and(b.currBuyingItemInPurchaseList==r.name or Has(b.purchaseListInReverseOrder or{},r.name))then return true end
 end
 return false
end
function X.Try(b,Fu)
 if not b or b:IsNull()or not b:IsAlive()or b:IsIllusion()or b.isBear or b~=GetBot()
  or b:HasModifier('modifier_arc_warden_tempest_double')
  or Fu and Fu.IsMeepoClone and Fu.IsMeepoClone(b)
  or b.currBuyingItemInPurchaseList or b.currBuyingBasicItem or #(b.currBuyingBasicItemList or{})>0
  or b:GetStashValue()>0 or b:GetCourierValue()>0 then return false end
 local q=b.purchaseListInReverseOrder;if not q or #q>0 then return false end
 for _,r in ipairs(upgrades)do
  if b:FindItemSlot(r.name)<0 then
   local have=true
   for _,n in ipairs(r.needs)do if b:FindItemSlot(n)<0 then have=false;break end end
   for _,n in ipairs(r.alternate or{})do if b:FindItemSlot(n)>=0 then have=false;break end end
   for _,n in ipairs(r.lateAlternate or{})do if b:FindItemSlot(n)>=0 then have=false;break end end
   if have and GetItemCost(r.name)>0 then
    q[1]=r.name;print('[ITEM742_UPGRADE] t='..DotaTime()..' pid='..b:GetPlayerID()..' name='..r.name..' phase=queued_after_original_build');return true
   end
  end
 end
 return false
end
return X
