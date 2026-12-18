-- Nearby visible Roshan resources: allocate, make room, verify pickup, then prepare use.
local X={};local foreignDrops={};local names={item_aegis=true,item_cheese=true,item_refresher_shard=true,item_roshans_banner=true,item_horn_of_battle_greater=true}
local expendable={item_branches=true,item_tango=true,item_tango_single=true,item_clarity=true,item_flask=true,item_enchanted_mango=true}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(b)return b:GetHealth()/math.max(1,b:GetMaxHealth())end
function X.IsLoot(n)return names[n]or false end
-- Only explicit cleanup sites mark a discard. Temporary drops and bear delivery
-- must remain recoverable; this registry never issues an action or claims a pickup.
function X.MarkDiscard(b,a)
 if not b or b:IsNull()or not a or a:IsNull()then return false end
 b._lootDiscarded=b._lootDiscarded or{};b._lootDiscarded[a]=true
 print('[ITEM_DISCARD] t='..DotaTime()..' pid='..b:GetPlayerID()..' item='..a:GetName()..' phase=cleanup_intent noPickupRecovery=true')
 return true
end

-- The election names a player, not that player's expendable clone/body.
function X.CanCollect(b)
 if not b or b:IsNull()or not b:IsHero()or b:IsIllusion()or b.isBear then return false end
 local name=b:GetUnitName()
 if name=='npc_dota_hero_lone_druid_bear'or name:find('npc_dota_lone_druid_bear',1,true)==1
  or b:HasModifier('modifier_arc_warden_tempest_double')
  or b:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')then return false end
 return require(GetScriptDirectory()..'/FuncLib/func_utils').IsRealBot(b)
end
-- Actual positions1/2/3 only; a selected Meepo main is not inferred from a modifier.
function X.CanTakeAegis(b)
 if not X.CanCollect(b)then return false end
 local role=require(GetScriptDirectory()..'/FuncLib/systems/role').GetPosition(b)
 return role==1 or role==2 or role==3
end
local function Free(b)return X.CanCollect(b)and b==GetBot()and V(b)and not b:IsInvulnerable()and not b:IsChanneling()and not b:IsCastingAbility()and not b:IsUsingAbility()and not b:IsStunned()and not b:IsHexed()and not b:IsRooted()and not b:IsInvisible()and b:NumQueuedActions()==0 and not b._guardTravel and not b._counterTask and not b._enigmaCombo and not b._invokerPlan and not b._puckPlan end
local function Space(b,name)
 local free=0;for i=0,(name=='item_aegis'and 5 or 8)do if not b:GetItemInSlot(i)then free=free+1 end end
 if free>0 then return true end
 if name=='item_aegis'then for i=6,8 do if not b:GetItemInSlot(i)then return true end end end
 for i=0,8 do local a=b:GetItemInSlot(i);if a and expendable[a:GetName()]then return true end end
 return false
end
local function MakeRoom(b,name)
 local last=name=='item_aegis'and 5 or 8
 for i=0,last do if not b:GetItemInSlot(i)then return true end end
 if name=='item_aegis'then
  local empty;for i=6,8 do if not b:GetItemInSlot(i)then empty=i;break end end
  if empty then local slot,cost
   for i=0,5 do local a=b:GetItemInSlot(i);if a and a:GetName()~='item_aegis'then local v=GetItemCost(a:GetName());if not cost or v<cost then slot,cost=i,v end end end
   if slot then b:ActionImmediate_SwapItems(slot,empty);return b:GetItemInSlot(slot)==nil end
  end
 end
 for i=8,0,-1 do local a=b:GetItemInSlot(i)
  if a and expendable[a:GetName()]then
   b._lootDiscard=a;X.MarkDiscard(b,a);b:Action_DropItem(a,b:GetLocation());return false
  end
 end;return false
end
-- Walking to a dropped item may legitimately bend around a tree or friendly
-- structure. A straight-line mobility check alone rejects those ordinary paths.
local function PickupApproach(b,p)
 local d=GetUnitToLocationDistance(b,p)
 if require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)then return false end
 if d<=100 or require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,p)then return true end
 if d>600 or #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then return false end
 for _,tower in ipairs(b:GetNearbyTowers(1600,true)or{})do if V(tower)then return false end end
 return true -- bounded nearby pickup order delegates the obstacle route to the engine
end
local function Eligible(b,drop)
 if DotaTime()<((b._lootFailed or{})[drop.item]or-1)then return false end
 if drop.item:GetName()=='item_aegis'and not X.CanTakeAegis(b)then return false end
 return X.CanCollect(b)and V(b)and IsPlayerBot(b:GetPlayerID())
  and HP(b)>.45 and not b:IsInvisible()and not b:IsInvulnerable()and not b:IsStunned()and not b:IsChanneling()and GetUnitToLocationDistance(b,drop.location)<900 and PickupApproach(b,drop.location)and Space(b,drop.item:GetName())
  and b:FindItemSlot(drop.item:GetName())<0
end
local function UltimateValue(b,Fu)
 local a=Fu.GetUltimateAbility(b)
 if not a or a:IsNull()or a:IsPassive()or a:GetLevel()<1 then return 0 end
 return math.min(250,a:GetCooldown())
end
function X.Plan(b,Fu)
 for item in pairs(foreignDrops)do if item:IsNull()then foreignDrops[item]=nil end end
 for item in pairs(b._lootDiscarded or{})do if item:IsNull()then b._lootDiscarded[item]=nil end end
 local drops={}
 for _,d in ipairs(GetDroppedItemList()or{})do if d.item and not d.item:IsNull()and names[d.item:GetName()]
  and IsLocationVisible(d.location)and GetUnitToLocationDistance(b,d.location)<1800 then
   local owner=d.owner;local claimed=false
   if owner and owner~=b and V(owner)and owner:GetTeam()==b:GetTeam()and IsPlayerBot(owner:GetPlayerID())then
    foreignDrops=foreignDrops or{};local first=foreignDrops[d.item]or DotaTime();foreignDrops[d.item]=first;claimed=DotaTime()-first<10
   end
   if not claimed then drops[#drops+1]=d end
  end end
 if #drops==0 then return {}end -- no election can exist without a visible nearby drop
 local priority={item_aegis=4,item_refresher_shard=3,item_cheese=2,item_roshans_banner=1,item_horn_of_battle_greater=1}
 table.sort(drops,function(a,c)local x,y=priority[a.item:GetName()],priority[c.item:GetName()]
  if x~=y then return x>y end;if a.location.x~=c.location.x then return a.location.x<c.location.x end;return a.location.y<c.location.y end)
 local allies={};for i=1,5 do local a=GetTeamMember(i);if V(a)then allies[#allies+1]=a end end
 local assigned,used={},{}
 for _,d in ipairs(drops)do local best,score;local name=d.item:GetName()
  for _,a in ipairs(allies)do if not used[a:GetPlayerID()]and Eligible(a,d)then
   local role=Fu.GetPosition(a)or 5;local held=0;for slot=0,8 do local item=a:GetItemInSlot(slot);if item and names[item:GetName()]then held=held+1 end end
   local value=GetUnitToLocationDistance(a,d.location)*.2+held*750
   if name~='item_aegis'then local activeSpace=false;for slot=0,5 do if not a:GetItemInSlot(slot)then activeSpace=true;break end end;if not activeSpace then value=value+400 end end
   if name=='item_aegis'then value=value+(role>3 and 600 or role*60)-HP(a)*60
   elseif name=='item_refresher_shard'then value=value-UltimateValue(a,Fu)*2
   elseif name=='item_cheese'then value=value+HP(a)*150+(role>3 and 120 or 0)
   elseif name=='item_roshans_banner'then value=value+(role<=2 and 150 or 0)end
   if not score or value<score or value==score and a:GetPlayerID()<best:GetPlayerID()then best,score=a,value end
  end end
  if best then assigned[best:GetPlayerID()]=d;used[best:GetPlayerID()]=true end
 end
 return assigned
end
local function InventorySignature(b)
 local list={};for i=0,8 do local a=b:GetItemInSlot(i);if a then list[#list+1]=a:GetName()end end
 table.sort(list);return table.concat(list,',')
end
local function Prepare(b)
 -- No activation work exists without one of these items in a backpack slot.
 local pending=false
 for slot=6,8 do local a=b:GetItemInSlot(slot)
  if a and names[a:GetName()]and a:GetName()~='item_aegis'then pending=true;break end
 end
 if not pending then return false end
 if b:WasRecentlyDamagedByAnyHero(2)or b:GetActiveMode()==BOT_MODE_RETREAT
  or #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then return false end
 local signature=InventorySignature(b);b._lootActivation=b._lootActivation or{}
 for item in pairs(b._lootActivation)do if item:IsNull()or b:FindItemSlot(item:GetName())<0 then b._lootActivation[item]=nil end end
 for _,name in ipairs({'item_cheese','item_refresher_shard','item_roshans_banner'})do
  local slot=b:FindItemSlot(name);local a=slot>=6 and slot<=8 and b:GetItemInSlot(slot)
  if a and DotaTime()>=(b._lootSwapNext or -1)and b._lootActivation[a]~=signature then
   local target,cost
   for i=0,5 do local item=b:GetItemInSlot(i)
    if not item then target=i;break end
    local n=item:GetName();if n~='item_aegis'and not names[n]then local v=GetItemCost(n);if not cost or v<cost then target,cost=i,v end end
   end
   if target then
    -- Native inventory management can reverse a low-value consumable swap.
    -- One attempt per item/composition avoids repeatedly disabling a major.
    local before=b._inventorySwapSequence or 0
    local reservation=require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation')
    local now=DotaTime();local attempt=b._lootSwapAttempt
    if not attempt or attempt.item~=a or attempt.signature~=signature then
     attempt={item=a,signature=signature,untilTime=now+8};b._lootSwapAttempt=attempt
    end
    if now>=attempt.untilTime then
     b._lootActivation[a]=signature;b._lootSwapAttempt=nil;b._lootSwapNext=now+7
     local pin=reservation.Get(b)
     if pin and pin.owner=='roshan_loot'and pin.main==target and pin.bp==slot then reservation.Release(b,'roshan_loot')end
     return false -- an unaccepted swap cannot renew an inventory claim forever
    end
    local pin=reservation.Get(b)
    if pin and pin.owner=='roshan_loot'then
     if pin.main~=target or pin.bp~=slot then b._lootSwapNext=math.min(pin.untilTime,attempt.untilTime);return false end
    elseif not reservation.Reserve(b,target,slot,'roshan_loot',attempt.untilTime-now)then b._lootSwapNext=now+1;return false end
    reservation.Swap(b,slot,target,'roshan_loot')
    if(b._inventorySwapSequence or 0)>before or b:GetItemInSlot(target)==a then
     b._lootActivation[a]=signature;b._lootSwapAttempt=nil;b._lootSwapNext=DotaTime()+7
    else b._lootSwapNext=DotaTime()+1 end -- the shared cooldown/owner gate did not dispatch yet
    return true
   end
  end
 end;return false
end
-- The same bounded elected item is shared by mode arbitration and item Think.
-- A changing nearby roster/inventory must not switch the target every callback
-- or restart the five-second deadline. No ownership is created by desire alone.
local function Ready(b)
 if not Free(b)then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(b,'loot')then return false end
 if b:WasRecentlyDamagedByAnyHero(2)or HP(b)<.5 or b:GetActiveMode()==BOT_MODE_RETREAT
  or #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then return false end
 local now=DotaTime();local visit=b._lootVisit
 if visit and now>=visit.deadline then b._lootVisit=nil;b._roshanLoot=nil;b._lootVisitRest=now+20 end
 return now>=(b._lootRetry or-1)and now>=(b._lootVisitRest or-1)
end
-- Preserve useful ordinary pickup after replacing native item mode. Existing
-- own-item/gem entries still run; never reclaim a deliberate discard/bear transfer
-- or take another living ally's item. Public valuables use the same short budget.
local function OrdinaryAllowed(b,drop)
 local a=drop.item;if not a or a:IsNull()then return false end
 local name=a:GetName()
 if names[name]or name=='item_gem'or name:find('token',1,true)or a==b._lootDiscard or b._lootDiscarded and b._lootDiscarded[a]then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation').BearTransferReserved(b,a)then return false end
 local owner=drop.owner
 if owner==b then return true end
 if owner and not owner:IsNull()and owner:GetTeam()==b:GetTeam()then return false end
 return GetItemCost(name)>=1000
end
local function OrdinaryPlan(b,Fu)
 local best,score
 for _,drop in ipairs(GetDroppedItemList()or{})do
  if drop.location and IsLocationVisible(drop.location)and OrdinaryAllowed(b,drop)and Eligible(b,drop)then
   local chosen,value
   for i=1,5 do local a=GetTeamMember(i)
    if V(a)and OrdinaryAllowed(a,drop)and Eligible(a,drop)then
     local cost=GetUnitToLocationDistance(a,drop.location)
     if drop.item:GetName()=='item_rapier'then local role=Fu.GetPosition(a)or 5;cost=cost+role*60+(role>3 and 600 or 0)end
     if not value or cost<value or cost==value and a:GetPlayerID()<chosen:GetPlayerID()then chosen,value=a,cost end
    end
   end
   if chosen==b then local cost=GetUnitToLocationDistance(b,drop.location)
    if not score or cost<score then best,score=drop,cost end
   end
  end
 end
 return best
end
local function Choice(b,Fu)
 local now=DotaTime();local state=b._roshanLoot
 if state and state.name=='item_aegis'and not X.CanTakeAegis(b)then
  b._lootRoleCancel={item=state.item,untilTime=state.untilTime}
  b._roshanLoot=nil;state=nil
 end
 if state then
  if b:FindItemSlot(state.name)>=0 then
   print('[ROSHAN_LOOT] t='..now..' pid='..b:GetPlayerID()..' phase=pickup_confirmed item='..state.name);b._roshanLoot=nil
  elseif now>state.untilTime then
   b._lootFailed=b._lootFailed or{};b._lootFailed[state.item]=now+15;b._roshanLoot=nil;b._lootRetry=now+1;return nil
  else
   for _,drop in ipairs(GetDroppedItemList()or{})do
    if drop.item==state.item and not drop.item:IsNull()and IsLocationVisible(drop.location)and Eligible(b,drop)and(names[state.name]or OrdinaryAllowed(b,drop))then return drop end
   end
   b._roshanLoot=nil -- taken, no longer visible/reachable, role/space no longer legal
  end
 end
 return X.Plan(b,Fu)[b:GetPlayerID()]or OrdinaryPlan(b,Fu)
end
function X.Desire(b,Fu)
 if not Ready(b)then return 0 end
 local drop=Choice(b,Fu);if not drop then return 0 end
 return names[drop.item:GetName()]and .97 or .6
end
function X.Try(b,Fu)
 if not Free(b)then return false end
 local cancel=b._lootRoleCancel
 if cancel then
  b._lootRoleCancel=nil
  if DotaTime()<cancel.untilTime and not X.CanTakeAegis(b)
   and type(BOT_ACTION_TYPE_PICK_UP_ITEM)=='number'and b:GetCurrentActionType()==BOT_ACTION_TYPE_PICK_UP_ITEM
   and b._pickupOrderItem==cancel.item then b:Action_ClearActions(true);return true end
 end
 if b._lootFailed then for item in pairs(b._lootFailed)do if item:IsNull()then b._lootFailed[item]=nil end end end
 if Prepare(b)then return false end
 if not Ready(b)or b:GetActiveMode()~=BOT_MODE_TEAM_ROAM then return false end
 local drop=Choice(b,Fu);if not drop then return false end
 local item=drop.item;local name=item and not item:IsNull()and item:GetName()
 if not(names[name]or OrdinaryAllowed(b,drop))or name=='item_aegis'and not X.CanTakeAegis(b)then return false end
 local now=DotaTime()
 if not b._lootVisit then b._lootVisit={deadline=now+8}end
 if not b._roshanLoot then b._roshanLoot={item=item,name=name,untilTime=now+5}end
 if name=='item_aegis'and GetUnitToLocationDistance(b,drop.location)>100 then
  local full=true;for slot=0,5 do if not b:GetItemInSlot(slot)then full=false;break end end
  if full then if PickupApproach(b,drop.location)then b:Action_MoveToLocation(drop.location);return true end;return false end
 end
 if not MakeRoom(b,name)then return true end
 if PickupApproach(b,drop.location)then b:Action_PickUpItem(item);return true end
 return false
end
function X.OnEnd(b)if b then b._roshanLoot=nil end end -- no clear-order; the next real owner takes over
local function BannerCommit(b)
 local t=b:GetAttackTarget()
 return V(t)and t:IsBuilding()and t:GetTeam()~=b:GetTeam()and not t:IsInvulnerable()
  and GetUnitToUnitDistance(b,t)<=b:GetAttackRange()+180
end
local function BannerHolder(b,p)
 if not X.CanCollect(b)or not V(b)or not IsPlayerBot(b:GetPlayerID())or b:IsInvulnerable()or b:IsInvisible()
  or b:IsChanneling()or b:IsStunned()or b:IsHexed()or b:IsMuted()
  or not BannerCommit(b)then return false end
 local slot=b:FindItemSlot('item_roshans_banner');local a=slot>=0 and slot<=5 and b:GetItemInSlot(slot)
 return a and(a:IsFullyCastable()or b:IsCastingAbility()or b:IsUsingAbility())and GetUnitToLocationDistance(b,p)<=a:GetCastRange()
end
function X.Banner(b,a)
 if not Free(b)or not a:IsFullyCastable()then return nil end
 local m=b:GetActiveMode();local base=require(GetScriptDirectory()..'/FuncLib/systems/base_execution')
 if not(BannerCommit(b)or base.Active(b)or m==BOT_MODE_PUSH_TOWER_TOP or m==BOT_MODE_PUSH_TOWER_MID or m==BOT_MODE_PUSH_TOWER_BOT)then return nil end
 local tower=(b:GetNearbyTowers(1600,true)or{})[1];local fort=GetAncient(b:GetTeam()==2 and 3 or 2)
 if not V(tower)and(not V(fort)or GetUnitToUnitDistance(b,fort)>2200)then return nil end
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALL)or{})do
  if V(u)and u:GetTeam()==b:GetTeam()and u:GetUnitName()=='npc_dota_unit_roshans_banner'and GetUnitToUnitDistance(b,u)<1200 then return nil end
 end
 local creeps=b:GetNearbyLaneCreeps(1000,false)or{}
 -- The native Banner protects creeps with fountain_glyph. Also avoid wasting it
 -- during an ordinary Glyph; neither case needs another overlapping Banner.
 for _,c in ipairs(creeps)do if V(c)and c:HasModifier('modifier_fountain_glyph')then return nil end end
 for _,c in ipairs(creeps)do if V(c)then local p=c:GetLocation()
  if GetUnitToLocationDistance(b,p)<=a:GetCastRange()and IsLocationPassable(p)and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)then
   -- Deterministic election among actual nearby AI carriers already attacking
   -- this building area. No travel orders and no waiting on human inventory.
   for _,other in ipairs(b:GetNearbyHeroes(1400,false,BOT_MODE_NONE)or{})do
    if other~=b and other:GetPlayerID()<b:GetPlayerID()and BannerHolder(other,p)then return nil end
   end
   return p
  end
 end end;return nil
end
local raw=X.Try;X.Try=function(b,...)
 local ok,v=pcall(raw,b,...);if ok then return v end
 if b and DotaTime()>=(b._lootErrorNext or -1)then b._lootErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=roshan_loot error='..tostring(v))end;return false
end
return X
