local X={};local nextAt=-999
function X.Tick(b)
 if not X.caps then X.caps=true;print('[RUNE742_BOT_CAP] pid='..b:GetPlayerID()..' GameRules='..type(GameRules)..' Entities='..type(Entities)..' nativePickup='..type(b.PickupRune)..' nativeOrder='..type(ExecuteOrderFromTable))end
 require(GetScriptDirectory()..'/ohatalent742botread12').Tick(b)
 if GetGameState()<GAME_STATE_GAME_IN_PROGRESS or DotaTime()<1 then return end
 -- TEMPORARY controlled invalid-point request: product wrapper must reject it.
 if not (X.pointProbes and X.pointProbes[b:GetPlayerID()])and b:IsAlive()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()then
  X.pointProbes=X.pointProbes or{};X.pointProbes[b:GetPlayerID()]=true;local before=b._ohaOrderGeneration or 0
  b:Action_MoveToLocation(0)
  print('[POINT74217_GATE_PROBE] t='..DotaTime()..' pid='..b:GetPlayerID()..' ordersBefore='..before..' ordersAfter='..(b._ohaOrderGeneration or 0)..' expectedNoNativeOrder=true')
 end
 X.fractionReads=X.fractionReads or{}
 local names={troll_warlord_battle_trance={'trance_duration'},ursa_earthshock={'hop_duration'},disruptor_kinetic_fence={'formation_time','duration'},medusa_gorgon_grasp={'delay','duration'}}
 for name,keys in pairs(names)do local key=b:GetPlayerID()..':'..name
  if not X.fractionReads[key]then local a=b:GetAbilityByName(name)
   if a and not a:IsNull()and a:GetLevel()>0 then X.fractionReads[key]=true
    for _,k in ipairs(keys)do print('[FRACTION74217_BOT_READ] t='..DotaTime()..' pid='..b:GetPlayerID()..' ability='..name..' key='..k..' int='..a:GetSpecialValueInt(k)..' float='..a:GetSpecialValueFloat(k)..' level='..a:GetLevel())end
   end
  end
 end
 if b:GetUnitName()=='npc_dota_hero_beastmaster'and DotaTime()>=(X.buyNext or-1)then
  X.buyNext=DotaTime()+5;local q=b.purchaseListInReverseOrder or{};local parts=b.currBuyingBasicItemList or{}
  print('[BUY74217_BEAST] t='..DotaTime()..' pid='..b:GetPlayerID()..' gold='..b:GetGold()..' target='..tostring(b.currBuyingItemInPurchaseList)..' basic='..tostring(b.currBuyingBasicItem)..' parts='..table.concat(parts,',')..' next='..tostring(q[#q])..' remaining='..#q..' stash='..b:GetStashValue()..' courier='..b:GetCourierValue()..' secret='..tostring(b.SecretShop))
 end
 if b:GetUnitName()~='npc_dota_hero_chen'or DotaTime()<nextAt then return end;nextAt=DotaTime()+12
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils');local army=require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/chen_army').Units(b)
 local a=b:GetAbilityByName('chen_zealot')
 -- TEMPORARY one-shot native gate test, not a product behaviour.
 if not X.activationProbe and a and b:IsAlive()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()and not b:IsStunned()and not b:IsHexed()and b:NumQueuedActions()==0 and not a:IsActivated()and a:IsFullyCastable()then
  X.activationProbe=true;local before=b._ohaAcceptedAbilityOrderSerial or 0
  b:Action_UseAbility(a)
  print('[ABILITY74217_GATE_PROBE] t='..DotaTime()..' pid='..b:GetPlayerID()..' ability='..a:GetName()..' inactive=true ready=true acceptedBefore='..before..' acceptedAfter='..(b._ohaAcceptedAbilityOrderSerial or 0)..' expectedNoNativeOrder=true')
 end

 print('[CHEN74211_BOT_READ] t='..DotaTime()..' alive='..tostring(b:IsAlive())..' pid='..b:GetPlayerID()..' retreat='..tostring(Fu.IsRetreating(b))..' hit='..tostring(b:WasRecentlyDamagedByAnyHero(3))..' enemies='..#b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)..' next='..tostring(b._chenAnointNext)..' innate='..tostring(a and a:GetName())..' trained='..tostring(a and a:IsTrained())..' ready='..tostring(a and a:IsFullyCastable())..' recallDesire='..require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/chen_army').Recall(b,a,Fu)..' count='..#army)
 for _,u in ipairs(army)do
  local a=u:GetAbilityByName('chen_anoint');local m=u:GetAbilityByName('chen_martyrdom')
  print('[CHEN74211_BOT_CREEP] name='..u:GetUnitName()..' pid='..u:GetPlayerID()..' team='..u:GetTeam()..' martyr='..tostring(m and m:GetName())..' martyrHidden='..tostring(m and m:IsHidden())..' martyrActive='..tostring(m and m:IsActivated())..' zealotBuff='..tostring(u:HasModifier('modifier_chen_zealot_buff'))..' distance='..GetUnitToUnitDistance(b,u)..' hp='..u:GetHealth()..' anoint='..tostring(a and a:GetName())..' ready='..tostring(a and a:IsFullyCastable())..' hidden='..tostring(a and a:IsHidden())..' active='..tostring(a and a:IsActivated())..' trained='..tostring(a and a:IsTrained()))
 end
end
return X
