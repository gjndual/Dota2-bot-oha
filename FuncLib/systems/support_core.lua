-- One late equipment conversion per team. Never modifies assignedRole, farming, modes or team tasks.
local X={Revision='20261027-support-core-prototype'}
local profiles=require(GetScriptDirectory()..'/FuncLib/data/support_core_profiles')
local function PrimaryMeepo(u)
 if u:GetUnitName()~='npc_dota_hero_meepo'then return true end
 for i=1,5 do if GetTeamMember(i)==u then return true end end
 return false
end
local function Body(u)
 return u and not u:IsNull()and u:IsHero()and not u:IsIllusion()
  and not u:GetUnitName():find('lone_druid_bear',1,true)
  and not u:HasModifier('modifier_arc_warden_tempest_double')
  and PrimaryMeepo(u)
  and not u:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')
end
local function State(b)
 if not b or b:IsNull()then return nil end
 local fort=GetAncient(b:GetTeam());if not fort or fort:IsNull()then return nil end
 local s=fort._ohaSupportCore
 if not s then s={seen={}};fort._ohaSupportCore=s end
 return s
end
local function Value(u)
 local total=0
 for i=0,5 do local a=u:GetItemInSlot(i);if a then total=total+math.max(0,GetItemCost(a:GetName()))end end
 return total
end
local function StructureLoss(team)
 local towers,rax=0,0
 for id=0,10 do local u=GetTower(team,id);if not u or u:IsNull()or not u:IsAlive()then towers=towers+1 end end
 for id=0,5 do local u=GetBarracks(team,id);if not u or u:IsNull()or not u:IsAlive()then rax=rax+1 end end
 return towers,rax
end
local function Kills(team)
 local k=0;for _,id in ipairs(GetTeamPlayers(team,true))do k=k+GetHeroKills(id)end;return k
end
function X.Observe(b,Fu)
 if not Body(b)or b~=GetBot()or GetGameMode()==20 or GetGameState()~=GAME_STATE_GAME_IN_PROGRESS then return nil end
 local s=State(b);if not s or s.owner then return s end
 local now=DotaTime();if now<(s.next or -999)then return s end;s.next=now+2
 local turbo=GetGameMode()==23;local gate=turbo and 720 or 1200
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if e and not e:IsNull()and e:IsAlive()and e:CanBeSeen()and e:IsHero()and not Fu.IsSuspiciousIllusion(e)then
   s.seen[e:GetPlayerID()]={at=now,value=Value(e)}
  end
 end
 if now<gate then s.since=nil;return s end
 local enemy=b:GetTeam()==2 and 3 or 2;local killGap=Kills(enemy)-Kills(b:GetTeam())
 local ourT,ourR=StructureLoss(b:GetTeam());local theirT,theirR=StructureLoss(enemy)
 local evidence={};if killGap>=(turbo and 6 or 8)then evidence[#evidence+1]='public_kill_gap'end
 if ourT-theirT>=2 or ourR-theirR>=1 then evidence[#evidence+1]='structure_loss'end
 local ownValues,enemyValues={},{}
 for i=1,5 do local a=GetTeamMember(i)
  if Body(a)and Fu.Role.GetPosition(a)<=3 then ownValues[#ownValues+1]=Value(a)end
 end
 for id,v in pairs(s.seen)do if now-v.at>90 then s.seen[id]=nil else enemyValues[#enemyValues+1]=v.value end end
 table.sort(ownValues,function(a,c)return a>c end);table.sort(enemyValues,function(a,c)return a>c end)
 if #ownValues>=2 and #enemyValues>=2 then
  local ours=ownValues[1]+ownValues[2];local theirs=enemyValues[1]+enemyValues[2]
  if theirs>=ours*1.25+2000 then evidence[#evidence+1]='observed_equipment_gap'end
 end
 s.evidence=evidence;s.killGap=killGap;s.towerGap=ourT-theirT
 if #evidence<2 then s.since=nil;return s end
 s.since=s.since or now;if now-s.since<(turbo and 60 or 90)then return s end
 local best,score;local ids={}
 for i=1,5 do local a=GetTeamMember(i)
  if Body(a)and IsPlayerBot(a:GetPlayerID())and not ids[a:GetPlayerID()]then
   ids[a:GetPlayerID()]=true;local pos=Fu.Role.GetPosition(a);local p=profiles[a:GetUnitName()]
   if (pos==4 or pos==5)and p then
    local value=p.scale+math.min(12,a:GetNetWorth()/1500)+(pos==4 and 1 or 0)
    if not score or value>score or value==score and a:GetPlayerID()<best:GetPlayerID()then best,score=a,value end
   end
  end
 end
 if best then
  s.owner={pid=best:GetPlayerID(),hero=best:GetUnitName(),position=Fu.Role.GetPosition(best),at=now,family=profiles[best:GetUnitName()].family}
  print('[SUPPORT_CORE] t='..now..' team='..b:GetTeam()..' pid='..s.owner.pid..' phase=locked reasons='..table.concat(evidence,',')..' assigned_role_unchanged=true')
 end
 return s
end
function X.IsOwner(b)
 if not Body(b)then return false end
 local s=State(b);return s and s.owner and s.owner.pid==b:GetPlayerID()and s.owner.hero==b:GetUnitName()or false
end
function X.PurchasePosition(b,original)
 if not X.IsOwner(b)then return original end
 local s=b._supportCoreItems;if s and s.paused then return original end
 return profiles[b:GetUnitName()].family=='physical'and 1 or 2
end
function X.IsAttackBuild(b)
 return X.IsOwner(b)and not(b._supportCoreItems and b._supportCoreItems.paused)and profiles[b:GetUnitName()].family=='physical'
end
local function ItemData()return require(GetScriptDirectory()..'/FuncLib/systems/item')end
local function Contains(final,part,data,depth)
 if final==part then return true end
 if depth>8 or type(data[final])~='table'then return false end
 for _,n in pairs(data[final])do if type(n)=='string'and Contains(n,part,data,depth+1)then return true end end
 return false
end
-- Reuse the same terminal recipes when an elected support changes its future build.
local upgradedRoutes={}
local function Route(b)
 local name=b:GetUnitName();local p=profiles[name]
 if not p then return{}end
 local cached=upgradedRoutes[name]
 if not cached or cached.source~=p.route then
  cached={source=p.route,route=require(GetScriptDirectory()..'/FuncLib/systems/patch742_upgrades').Plan(p.route,ItemData())}
  upgradedRoutes[name]=cached
 end
 return cached.route
end
local function ActiveSave(n)return n=='item_force_staff'or n=='item_caduceus'or n=='item_glimmer_cape'end
local function Have(b,n)
 if n=='item_ultimate_scepter'and b:HasScepter()then return true end
 if n=='item_aghanims_shard'and b:HasModifier('modifier_item_aghanims_shard')then return true end
 if n=='item_moon_shard'and b:HasModifier('modifier_item_moon_shard_consumed')then return true end
 local data=ItemData()
 for slot=0,14 do local a=b:GetItemInSlot(slot);if a and Contains(a:GetName(),n,data,0)then return true end end
 -- Only the existing hero/bear transfer map determines which final stocks belong
 -- to the bear. Bear components cannot be spent to assemble a hero purchase.
 if b:GetUnitName()=='npc_dota_hero_lone_druid'then
  local ld=require(GetScriptDirectory()..'/FuncLib/systems/utils').GetLoneDruid(b);local bear=ld and ld.bear
  if bear and not bear:IsNull()and bear:GetTeam()==b:GetTeam()and bear:GetPlayerID()==b:GetPlayerID()
   and(bear:GetUnitName():find('npc_dota_lone_druid_bear',1,true)==1 or bear:GetUnitName()=='npc_dota_hero_lone_druid_bear')and ld.bearItemsMap and ld.bearItemsMap[n]then
   for slot=0,8 do local a=bear:GetItemInSlot(slot);if a and Contains(a:GetName(),n,data,0)then return true end end
  end
 end
 return false
end
local function MissingCost(b,n)
 local data=ItemData();local owned={}
 for slot=0,14 do local a=b:GetItemInSlot(slot);if a then local key=a:GetName();owned[key]=(owned[key]or 0)+1 end end
 local function Cost(name,depth)
  if(owned[name]or 0)>0 then owned[name]=owned[name]-1;return 0 end
  if depth>8 then return GetItemCost(name)end
  if type(data[name])~='table'then return GetItemCost(name)end
  local total=0;for _,part in pairs(data[name])do if type(part)=='string'then total=total+Cost(part,depth+1)end end
  return total
 end
 return Cost(n,0)
end
local function Busy(b)
 return b.currBuyingItemInPurchaseList or b.currBuyingBasicItem or #(b.currBuyingBasicItemList or{})>0
  or b:GetStashValue()>0 or b:GetCourierValue()>0
end
local function Held(b,a)
 for slot=0,14 do if b:GetItemInSlot(slot)==a then return true end end;return false
end
function X.PendingSale(b)return X.IsOwner(b)and b._supportCoreItems and b._supportCoreItems.sale~=nil or false end
function X.AllowSale(b,a)
 if not X.IsOwner(b)then return true end
 local s=b._supportCoreItems;if not s or s.paused then return true end
 local permit=s.salePermit
 return a and permit and permit.item==a and DotaTime()<=permit.untilTime and Held(b,a)or false
end
local uniqueUtility={item_guardian_greaves=true,item_pipe=true,item_crimson_guard=true,item_spirit_vessel=true}
local neverSell={item_gem=true,item_aegis=true,item_cheese=true,item_refresher_shard=true,item_roshans_banner=true,item_horn_of_battle_greater=true,item_rapier=true,
 item_ward_observer=true,item_ward_sentry=true,item_ward_dispenser=true,item_dust=true,item_smoke_of_deceit=true,item_tpscroll=true}
local early={item_clarity=true,item_tango=true,item_flask=true,item_faerie_fire=true,item_enchanted_mango=true,item_blood_grenade=true,item_branches=true,item_magic_stick=true,item_magic_wand=true,item_bracer=true,item_wraith_band=true,item_null_talisman=true,item_soul_ring=true,item_infused_raindrop=true}
local optionalUtility={item_shadow_amulet=true,item_glimmer_cape=true,item_force_staff=true,item_caduceus=true,item_lotus_orb=true,item_aether_lens=true,item_cyclone=true,item_veil_of_discord=true}
local function TeamHasOther(b,n)
 for i=1,5 do local a=GetTeamMember(i);if Body(a)and a:GetPlayerID()~=b:GetPlayerID()and a:FindItemSlot(n)>=0 then return true end end
 return false
end
local function KeepActive(b,n)
 return neverSell[n]or n:find('boots',1,true)or n=='item_power_treads'or n=='item_guardian_greaves'
  or uniqueUtility[n]and not TeamHasOther(b,n)
end
local function OtherActiveSave(b,item)
 for i=1,5 do local ally=GetTeamMember(i)
  if Body(ally)and ally:IsAlive()then for slot=0,5 do local a=ally:GetItemInSlot(slot)
   if a and a~=item and ActiveSave(a:GetName())then return true end
  end end
 end
 return false
end
local function RouteContains(b,n)
 local data=ItemData();for _,target in ipairs(Route(b))do if Contains(target,n,data,0)then return true end end
 return false
end
local function SafeToChange(b,Fu)
 return b:IsAlive()and not b:IsInvulnerable()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()
  and not b:WasRecentlyDamagedByAnyHero(3)and not Fu.IsGoingOnSomeone(b)
  and #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})==0
end
local function Target(b)
 return b.currBuyingItemInPurchaseList or b.purchaseListInReverseOrder and b.purchaseListInReverseOrder[#b.purchaseListInReverseOrder]
end
local OutputPriority
local function CompletedOutput(b,a)
 if not a then return false end
 local n=a:GetName()
 if b._r11ItemNeeds and b._r11ItemNeeds.activeCounterName==n then return true end
 for _,name in ipairs(Route(b))do if name==n then return true end end
 return false
end
local function DuplicateActiveUtility(b,n)
 if n~='item_shivas_guard'and not uniqueUtility[n]then return false end
 for i=1,5 do local ally=GetTeamMember(i)
  if Body(ally)and ally:IsAlive()and ally:GetPlayerID()~=b:GetPlayerID()then
   for slot=0,5 do local a=ally:GetItemInSlot(slot);if a and a:GetName()==n then return true end end
  end
 end
 return false
end
local function Sale(b,Fu,s)
 local now=DotaTime();local tx=s.sale
 if tx then
  if not Held(b,tx.item)and b:GetGold()>=tx.gold+math.max(1,tx.expected-10)then
   print('[SUPPORT_CORE] t='..now..' pid='..b:GetPlayerID()..' phase=sale_confirmed item='..tx.name..' gold_delta='..(b:GetGold()-tx.gold));s.sale=nil;s.salePermit=nil;s.nextSale=now+2;return false
  end
  if now-tx.at>3 then
   print('[SUPPORT_CORE] t='..now..' pid='..b:GetPlayerID()..' phase=sale_unconfirmed item='..tx.name..' held='..tostring(Held(b,tx.item)));s.sale=nil;s.salePermit=nil;s.nextSale=now+30;return false
  end
  return true
 end
 if now<(s.nextSale or -999)or not SafeToChange(b,Fu)then return false end
 local free=0;for slot=0,8 do if not b:GetItemInSlot(slot)then free=free+1 end end
 local target=Target(b);local activation=false
 for slot=6,8 do if CompletedOutput(b,b:GetItemInSlot(slot))then activation=true end end
 -- A failed native full-slot exchange must not strand a completed output item.
 -- Retire gear only during an existing safe home visit; never create a shop trip.
 local replacement,score;local rejected=s.outfitRejected
 if activation and rejected and rejected.count>=2 and b:DistanceFromFountain()<600 then
  for slot=6,8 do local a=b:GetItemInSlot(slot)
   if a==rejected.wanted and CompletedOutput(b,a)then replacement=a;score=OutputPriority(b,a:GetName());break end
  end
  for slot=0,5 do if not b:GetItemInSlot(slot)then replacement=nil;break end end
 end
 if free>0 and not replacement then return false end
 -- A completed conversion item already in the backpack is an available
 -- replacement. Do not wait for an unrelated next purchase to be affordable.
 local needed=not activation and target and MissingCost(b,target)or 0;local best,price
 for slot=0,8 do local a=b:GetItemInSlot(slot)
  if a then local n=a:GetName();local cost=GetItemCost(n)
   local removable=early[n]or optionalUtility[n]and(target~=nil or activation)
    and(not ActiveSave(n)or OtherActiveSave(b,a))
   if replacement then
    removable=slot<=5 and(removable or DuplicateActiveUtility(b,n))and OutputPriority(b,n)<score
   end
   if removable and require(GetScriptDirectory()..'/FuncLib/systems/item_sale').CanAttempt(b,a)and not neverSell[n]and not KeepActive(b,n)and not RouteContains(b,n)and not(target and Contains(target,n,ItemData(),0))and cost>0
    and b:GetGold()+cost*.5>=needed and(not price or cost<price)then best,price=a,cost end
  end
 end
 if not best then return false end
 s.sale={item=best,name=best:GetName(),at=now,gold=b:GetGold(),expected=math.floor(price*.5)}
 s.salePermit={item=best,untilTime=now+.1};b:ActionImmediate_SellItem(best);return true
end
OutputPriority=function(b,n)
 -- Never sell is not the same as permanently occupy an active slot: wards/dust
 -- use their existing temporary reservation when they are actually needed.
 if n=='item_gem'or n=='item_aegis'or n=='item_rapier'or n:find('boots',1,true)or n=='item_power_treads'
  or n=='item_guardian_greaves'or n=='item_berserkers_sabatons'or uniqueUtility[n]and not TeamHasOther(b,n)then return 1000 end
 if ActiveSave(n)then
  local item=b:GetItemInSlot(b:FindItemSlot(n));if item and not OtherActiveSave(b,item)then return 1000 end
 end
 if n=='item_black_king_bar'then return 900 end
 if b._r11ItemNeeds and n==b._r11ItemNeeds.activeCounterName then return 850 end
 for i,name in ipairs(Route(b))do if name==n then return 800-i end end
 if n=='item_blink'or n:find('_blink',1,true)then return 700 end
 if ActiveSave(n)then return 600 end
 return math.min(500,GetItemCost(n)/20)
end
function X.AllowSwap(b,a,c)
 if not X.IsOwner(b)or not b._supportCoreItems or b._supportCoreItems.paused or b._inventorySwapOwner then return true end
 local tx=b._supportCoreItems.outfitSwap
 if tx and(a==tx.main or c==tx.main or a==tx.from or c==tx.from or a==tx.park or c==tx.park)then return false end
 if a>=6 and c<=5 then a,c=c,a end
 if a<0 or a>5 or c<6 or c>8 then return true end
 local main,bp=b:GetItemInSlot(a),b:GetItemInSlot(c);if not main or not bp then return true end
 local reservation=require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation').Get(b)
 if reservation and reservation.owner~='support_core'then return true end
 return OutputPriority(b,bp:GetName())>=OutputPriority(b,main:GetName())
end
function X.Outfit(b)
 if not X.IsOwner(b)or not b._supportCoreItems or b._supportCoreItems.paused or not b:IsAlive()or b:IsInvulnerable()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return false end
 local reserve=require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation');local pin=reserve.Get(b)
 if pin and pin.owner~='support_core'then return false end
 local state=b._supportCoreItems;local attempt=state.outfitAttempt
 if attempt then
  -- The Bot API predicts a swap immediately. Recheck after state replication;
  -- its immediate local inventory is not a native confirmation.
  if DotaTime()-attempt.at<.4 then return false end
  reserve.Release(b,'support_core');state.outfitAttempt=nil
  if b:GetItemInSlot(attempt.main)==attempt.wanted then
   state.outfitRejected=nil
   print('[SUPPORT_CORE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=outfit_confirmed item='..attempt.wanted:GetName())
  elseif b:GetItemInSlot(attempt.main)==attempt.old and b:GetItemInSlot(attempt.from)==attempt.wanted then
   local previous=state.outfitRejected
   local count=previous and previous.wanted==attempt.wanted and previous.count+1 or 1
   state.outfitRejected={wanted=attempt.wanted,count=count,untilTime=DotaTime()+(count>=2 and 30 or 3)}
   print('[SUPPORT_CORE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=outfit_reversed_backoff item='..attempt.wanted:GetName()..' count='..count)
  else state.outfitRejected=nil end
  return false
 end
 local tx=state.outfitSwap
 if tx then
  -- Commit only into a confirmed empty main slot. Never exchange two nonempty
  -- Meepo slots, and never interrupt an ability/channel to finish this step.
  if b:GetItemInSlot(tx.main)==tx.wanted then
   reserve.Release(b,'support_core');state.outfitSwap=nil
   print('[SUPPORT_CORE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=outfit_confirmed item='..tx.wanted:GetName());return false
  end
  if b:GetItemInSlot(tx.main)then reserve.Release(b,'support_core');state.outfitSwap=nil;return false end
  local source=b:GetItemInSlot(tx.from)==tx.wanted and tx.from or b:GetItemInSlot(tx.park)==tx.old and tx.park or nil
  if not source then reserve.Release(b,'support_core');state.outfitSwap=nil;return false end
  if DotaTime()<(tx.next or -999)then return false end;tx.next=DotaTime()+.6
  reserve.Release(b,'support_core')
  if reserve.Reserve(b,tx.main,source,'support_core',1)then reserve.Swap(b,tx.main,source,'support_core');return true end
  return false
 end
 if pin then return false end
 -- Match the existing native swap guard before taking these slots. Completing
 -- an already empty main slot above remains possible under its original rules.
 if DotaTime()<(state.outfitRetryAt or -999)or b:WasRecentlyDamagedByAnyHero(3)
  or #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then return false end
 local from,score
 for slot=6,8 do local a=b:GetItemInSlot(slot);if a then local value=OutputPriority(b,a:GetName());if value>=796 and(not score or value>score)then from,score=slot,value end end end
 if not from then return false end
 local to,low
 for slot=0,5 do local a=b:GetItemInSlot(slot);local value=a and OutputPriority(b,a:GetName())or -1
  if value<score and(not low or value<low)then to,low=slot,value end
 end
 if not to then state.outfitRejected=nil;return false end
 local rejected=state.outfitRejected
 if rejected and rejected.wanted==b:GetItemInSlot(from)and b:GetItemInSlot(to)and DotaTime()<rejected.untilTime then return false end
 if b:GetUnitName()=='npc_dota_hero_meepo'and b:GetItemInSlot(to)then
  if b:WasRecentlyDamagedByAnyHero(3)or #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then return false end
  local park;for slot=6,8 do if not b:GetItemInSlot(slot)then park=slot;break end end
  if not park or not reserve.Reserve(b,to,park,'support_core',1)then return false end
  state.outfitSwap={main=to,from=from,park=park,wanted=b:GetItemInSlot(from),old=b:GetItemInSlot(to),next=DotaTime()+.6}
  reserve.Swap(b,to,park,'support_core');return true
 end
 if not reserve.Reserve(b,to,from,'support_core',1)then return false end
 local attempt={main=to,from=from,wanted=b:GetItemInSlot(from),old=b:GetItemInSlot(to),at=DotaTime()}
 local sequence=b._inventorySwapSequence or 0
 reserve.Swap(b,to,from,'support_core')
 -- A combat/throttle guard refusing the request is not a native reversal.
 if (b._inventorySwapSequence or 0)>sequence then state.outfitAttempt=attempt
 else state.outfitRetryAt=DotaTime()+.6;reserve.Release(b,'support_core')end
 return true
end
function X.Purchase(b,Fu)
 local team=X.Observe(b,Fu)
 if not X.IsOwner(b)or not b:IsAlive()then return false end
 local s=b._supportCoreItems or{installed=false};b._supportCoreItems=s
 s.paused=Fu.Role.GetPosition(b)<=3
 if s.paused then return false end
 if s.sale then return Sale(b,Fu,s)end
 if not s.installed or s.queue~=b.purchaseListInReverseOrder then
  if Busy(b)then return Sale(b,Fu,s)end
  local q={};local route=Route(b)
  for i=#route,1,-1 do if not Have(b,route[i])then q[#q+1]=route[i]end end
  b.purchaseListInReverseOrder=q;s.queue=q;s.installed=true
  print('[SUPPORT_CORE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=future_queue_installed role='..Fu.Role.GetPosition(b)..' items='..table.concat(q,','))
 end
 return Sale(b,Fu,s)
end
local raw=X.Purchase;X.Purchase=function(b,...)
 local ok,v=pcall(raw,b,...);if ok then return v end
 if b and DotaTime()>=(b._supportCoreErrorNext or -999)then b._supportCoreErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=support_core error='..tostring(v))end
 return false
end
return X
