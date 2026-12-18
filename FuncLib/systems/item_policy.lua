-- One shared purchase policy; role skeletons, observed counters and old defence requests share a queue.
local X={}
local profiles=require(GetScriptDirectory()..'/FuncLib/data/item_build_profiles')
local function Valid(u)return u and not u:IsNull()and u:IsAlive()end
local function Have(b,n)return b:FindItemSlot(n)>=0 or require(GetScriptDirectory()..'/FuncLib/systems/patch742_upgrades').Satisfies(b,n)end
local function Copy(a)local r={};for i,n in ipairs(a or{})do r[i]=n end;return r end
-- Finish an already selected Diffusal route in a late slot, including profile/custom lists.
-- No early economy, defensive prerequisite, or existing upgrade order is moved.
function X.CompleteUpgrades(original)
 if not original then return original end
 local q=Copy(original);local base,upgrade
 for i,name in ipairs(q)do if name=='item_diffusal_blade'then base=i elseif name=='item_disperser'then upgrade=i end end
 if not base or upgrade then return q end
 local late={item_moon_shard=true,item_ultimate_scepter_2=true,item_travel_boots_2=true}
 local at=#q+1
 for i=base+2,#q do if late[q[i]]then at=i;break end end
 table.insert(q,at,'item_disperser');return q
end
function X.Resolve(b,original,position)
 if original and original[1]and original[1]:find("^PvN_")then return original end
 -- Its interleaved hero/bear transfer account deliberately repeats some consumable upgrades.
 if b:GetUnitName()=='npc_dota_hero_lone_druid'then return Copy(original)end
 local p=profiles[b:GetUnitName()];if not p then return original end
 if b:GetUnitName()=='npc_dota_hero_invoker'and position<=3 then
  if b._r11InvokerStyle=='pos_2'then return Copy(original)end
  if b._r11InvokerStyle=='pos_2_qe'and p.variants then return Copy(p.variants.pos_2_qe)end
 end
 local q=p.roles[tostring(position)]or p.roles[tostring(p.primary_role)]
 if not q then return original end
 b._r11BuildRole=position
 if b:GetUnitName()=='npc_dota_hero_beastmaster'then return require(GetScriptDirectory()..'/FuncLib/systems/beastmaster_build').Resolve(b,q,position)end
 return Copy(q)
end
local physical={antimage=true,arc_warden=true,bloodseeker=true,broodmother=true,chaos_knight=true,clinkz=true,dragon_knight=true,drow_ranger=true,faceless_void=true,furion=true,gyrocopter=true,huskar=true,juggernaut=true,kez=true,legion_commander=true,life_stealer=true,lone_druid=true,luna=true,lycan=true,medusa=true,meepo=true,monkey_king=true,morphling=true,muerta=true,naga_siren=true,nevermore=true,night_stalker=true,phantom_assassin=true,phantom_lancer=true,razor=true,riki=true,skeleton_king=true,slardar=true,slark=true,sniper=true,spectre=true,sven=true,templar_assassin=true,terrorblade=true,troll_warlord=true,ursa=true,weaver=true,windrunner=true}
local escape={item_ghost=true,item_ethereal_blade=true,item_glimmer_cape=true,item_cyclone=true,item_wind_waker=true}
local regen={item_heart=true,item_satanic=true,item_bloodstone=true}
local control={item_sheepstick=true,item_orchid=true,item_bloodthorn=true,item_abyssal_blade=true}
local evasion={item_butterfly=true,item_radiance=true}
local optional={item_moon_shard=true,item_ultimate_scepter_2=true,item_travel_boots_2=true,item_octarine_core=true,item_heart=true,item_greater_crit=true,item_butterfly=true,item_bloodthorn=true,item_sheepstick=true,item_wind_waker=true,item_skadi=true,item_abyssal_blade=true,item_lotus_orb=true,item_refresher=true}
local core={item_bfury=true,item_radiance=true,item_hand_of_midas=true,item_helm_of_the_dominator=true,item_helm_of_the_overlord=true,item_manta=true,item_ultimate_scepter=true,item_blink=true,item_maelstrom=true}
function X.Observe(b)
 if not Valid(b)or b:IsIllusion()then return end
 local now=DotaTime();local s=b._r11ItemNeeds or{seen={},changes=0};b._r11ItemNeeds=s
 -- The observation throttle can return throughout PRE_GAME. Consumers still
 -- need zero counts before the first observation and after an old partial cache.
 s.seen=s.seen or{}
 for _,key in ipairs({'escape','regen','control','evasion'})do
  if s[key]==nil then s[key]=0 end
 end
 if now<(s.nextObserve or -1)then return end;s.nextObserve=now+2
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if Valid(e)and e:CanBeSeen()and not e:IsIllusion()then
   local key=e:GetPlayerID();local record={at=now,escape=false,regen=false,control=false,evasion=false}
   for slot=0,5 do local a=e:GetItemInSlot(slot);if a then local n=a:GetName();record.escape=record.escape or escape[n];record.regen=record.regen or regen[n];record.control=record.control or control[n];record.evasion=record.evasion or evasion[n]end end
   s.seen[key]=record
  end
 end
 s.escape=0;s.regen=0;s.control=0;s.evasion=0
 for key,v in pairs(s.seen)do
  if now-v.at>180 then s.seen[key]=nil else
   for _,k in ipairs({'escape','regen','control','evasion'})do if v[k]then s[k]=s[k]+1 end end
  end
 end
end
local function AttackBuild(b,position)
 if require(GetScriptDirectory()..'/FuncLib/systems/support_core').IsAttackBuild(b)then return true end
 if position>3 then return false end
 local name=b:GetUnitName():gsub('npc_dota_hero_','')
 if physical[name]then return true end
 if b:GetAttackDamage()<160 then return false end
 for _,n in ipairs({'item_desolator','item_greater_crit','item_mjollnir','item_butterfly','item_satanic','item_monkey_king_bar','item_rapier'})do if Have(b,n)then return true end end
 return false
end
local function TeamHas(b,name)
 if not GetTeamMember then return false end
 for i=1,5 do local a=GetTeamMember(i);if a and a~=b and not a:IsNull()and not a:IsIllusion()and a:FindItemSlot(name)>=0 then return true end end
 return false
end
function X.Choose(b,position)
 local s=b._r11ItemNeeds;if not s then return nil end
 if s.escape==nil or s.regen==nil or s.control==nil or s.evasion==nil then return nil end
 local hero=b:GetUnitName():gsub('npc_dota_hero_','');local attack=AttackBuild(b,position)
 local threat=b._teamplayBuildThreat or{};local pressured=(threat.control or 0)>=4 or s.control>0
 if pressured then
  if position>=4 then
   if not Have(b,'item_glimmer_cape')and not Have(b,'item_force_staff')then return'item_glimmer_cape','support_protection'end
  elseif hero~='meepo'and not Have(b,'item_black_king_bar')then return'item_black_king_bar','control_window'end
 end
 if attack and s.escape>0 and not Have(b,'item_nullifier')and b:GetAttackDamage()>=120 then return'item_nullifier','observed_escape'end
 if attack and s.evasion>0 and not Have(b,'item_monkey_king_bar')then return'item_monkey_king_bar','observed_evasion'end
 if s.regen>0 then
  if position>=4 and not Have(b,'item_spirit_vessel')and not TeamHas(b,'item_spirit_vessel')then return'item_spirit_vessel','observed_regen'end
  if attack and hero=='drow_ranger'and not Have(b,'item_black_king_bar')then return'item_black_king_bar','drow_protection'end
  if attack and hero~='drow_ranger'and not Have(b,'item_skadi')then return'item_skadi','observed_regen'end
 end
 return nil
end
-- Match the existing cleanup reserve before optional consumable purchases.
-- A freshly bought Clarity must not immediately become the next cleanup sale.
function X.InventoryCleanupReserve(b,Fu)
 local reserve=b:GetLevel()<=17 and 1 or 2
 if not Fu.IsCore(b)and b:GetLevel()>10 then reserve=2 end
 return reserve
end
function X.CanSupplyClarity(b,Fu,Item)
 if not Valid(b)then return false,'not_alive' end
 if b:IsIllusion()or b:GetUnitName():find('lone_druid_bear',1,true)
  or b:HasModifier('modifier_arc_warden_tempest_double')
  or b:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')
  or Fu.IsMeepoClone and Fu.IsMeepoClone(b)then return false,'not_main_purchaser' end
 if b:HasModifier('modifier_clarity_potion')then return false,'already_regenerating' end
 if Item.GetItemCharges(b,'item_clarity')>0 then return false,'already_held' end
 local free=Item.GetEmptyInventoryAmount(b)
 local turbo=GetGameMode()==23
 local cleanup=turbo and b:GetLevel()>9 or not turbo and b:GetLevel()>6
   and(b:DistanceFromFountain()<=200 or b:DistanceFromSecretShop()<=200)
 -- The existing roaming cleanup can also discard backpack consumables far from home.
 local roaming=b:GetLevel()>=6 and b:GetNetWorth()>=14000 and b:DistanceFromFountain()>=3000
 local reserve=(cleanup or roaming)and X.InventoryCleanupReserve(b,Fu)or 0
 if free<=reserve then return false,'cleanup_would_resell' end
 return true,'space_survives_cleanup'
end
function X.Purchase(b,Fu)
 if require(GetScriptDirectory()..'/FuncLib/systems/patch742_upgrades').Try(b,Fu)then return end
 if not Valid(b)or b~=GetBot()or b:IsIllusion()or b:GetUnitName():find('lone_druid_bear',1,true)
  or b:HasModifier('modifier_arc_warden_tempest_double')
  or Fu.IsMeepoClone and Fu.IsMeepoClone(b)then return end
 if b:GetUnitName()=='npc_dota_hero_beastmaster'then local army=require(GetScriptDirectory()..'/FuncLib/systems/beastmaster_build');army.SkipDuplicateAura(b);if army.FinishCoreBuild(b,Fu)then return end end
 X.Observe(b);local s=b._r11ItemNeeds;local now=DotaTime()
 if not s then return end
 local position=require(GetScriptDirectory()..'/FuncLib/systems/support_core').PurchasePosition(b,Fu.Role.GetPosition(b));local choice,reason=X.Choose(b,position)
 if not choice then s.choice=nil;return end
 if choice~=s.choice then s.choice=choice;s.since=now end
 -- Observe stable needs while buying; mutate only in the actual completed-item gap.
 -- A timer started while busy used to miss this short gap and starve adaptations.
 if b.currBuyingItemInPurchaseList or b.currBuyingBasicItem or #(b.currBuyingBasicItemList or{})>0
  or b:GetStashValue()>0 or b:GetCourierValue()>0 then return end
 if now<(s.nextPurchase or -1)then return end;s.nextPurchase=now+2
 if now-(s.since or now)<12 or now<(s.lastChange or -999)+90 then return end
 local q=b.purchaseListInReverseOrder;if not q or #q==0 or Have(b,choice)then return end
 -- Finish the essential economy/skill item before inserting a newly discovered optional counter.
 local head=q[#q];local existing
 for i=#q,1,-1 do if q[i]==choice then existing=i;break end end
 if existing then
  if existing==#q then return end
  -- Keep an earlier economy item in its original place even under severe control.
  -- This also covers a starting/boot item ahead of the farm item in custom lists.
  local economy={item_bfury=true,item_radiance=true,item_hand_of_midas=true,
   item_helm_of_the_dominator=true,item_helm_of_the_overlord=true}
  for i=#q,existing+1,-1 do if economy[q[i]]then return end end
  if core[head]and not((b._teamplayBuildThreat or{}).control and b._teamplayBuildThreat.control>=7)then return end
  table.remove(q,existing);q[#q+1]=choice
 else
  if core[head]or not optional[head]then return end
  q[#q]=choice
 end
 s.activeCounterName=choice
 s.lastChange=now;s.changes=(s.changes or 0)+1;s.choice=nil
 b._teamplayDefenceAdvance=true
 print('[ITEM_POLICY] t='..now..' pid='..b:GetPlayerID()..' item='..choice..' reason='..reason..' phase=queue_changed')
end
return X
