-- Restore a missing TP resource while unrelated courier stock is pending.
-- Does not choose travel/attack tasks, a launch position, or a landing.
local X={}
local function Valid(u)return u and not u:IsNull()end
local function Body(b,Fu)
 return Valid(b)and b==GetBot()and b:IsHero()and not b:IsIllusion()
  and not b:HasModifier('modifier_arc_warden_tempest_double')and not b:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')and not Fu.IsMeepoClone(b)
  and b:GetUnitName()~='npc_dota_hero_lone_druid_bear'
end
local function Charges(u,lo,hi)
 local n=0;if not Valid(u)then return 0 end
 for slot=lo,hi do local a=u:GetItemInSlot(slot);if a and a:GetName()=='item_tpscroll'then n=n+math.max(0,a:GetCurrentCharges())end end
 return n
end
function X.Held(b)return Charges(b,0,8)+Charges(b,15,15)end
function X.Pending(b,c)return Charges(b,9,14),Charges(c,0,8)end
local function Log(b,phase,detail)
 local now=DotaTime();if now<(b._tpResupplyLogNext or -999)and b._tpResupplyLogPhase==phase then return end
 b._tpResupplyLogNext=now+8;b._tpResupplyLogPhase=phase
 print('[TP_RESUPPLY] t='..now..' pid='..b:GetPlayerID()..' phase='..phase..' '..(detail or''))
end
function X.Purchase(b,Fu)
 if not Body(b,Fu)or DotaTime()<=240 then return false end
 if X.Held(b)>0 then
  if b._tpResupplyRequested then Log(b,'held_confirmed','original_use_policy=true');b._tpResupplyRequested=nil end
  return false
 end
 if not b:IsAlive()or b:GetCourierValue()<=100 then return false end -- Existing ordinary restock remains authoritative.
 local stash,courier=X.Pending(b,b.theCourier)
 if stash+courier>0 then return false end
 local now=DotaTime();if now<(b._tpResupplyBuyAfter or -999)or b:GetGold()<GetItemCost('item_tpscroll')then return false end
 b._tpResupplyBuyAfter=now+10;b._tpResupplyRequested=now
 b:ActionImmediate_PurchaseItem('item_tpscroll')
 Log(b,'purchase_requested','unrelated_courier_value='..b:GetCourierValue()..' native_receipt_pending=true')
 return true
end
-- Called only after the original courier danger, retreat and Gem checks.
function X.Deliver(b,c,state,Fu)
 if not Body(b,Fu)or not b:IsAlive()or not Valid(c)or not c:IsAlive()or X.Held(b)>0 then b._tpResupplyDelivery=nil;return false end
 local stash,courier=X.Pending(b,c);if stash+courier==0 then b._tpResupplyDelivery=nil;return false end
 local now=DotaTime();local tx=b._tpResupplyDelivery
 if not tx then tx={at=now,next=now};b._tpResupplyDelivery=tx end
 if now-tx.at>10 then Log(b,'delivery_unconfirmed','release_original_courier=true');b._tpResupplyDelivery=nil;b._tpResupplyDeliveryBackoff=now+5;return false end
 if now<(b._tpResupplyDeliveryBackoff or -999)then return false end
 if now<tx.next then return true end;tx.next=now+2.3
 if courier>0 then b:ActionImmediate_Courier(c,COURIER_ACTION_TRANSFER_ITEMS);Log(b,'critical_delivery','scroll_on_courier='..courier)
 elseif stash>0 and c:DistanceFromFountain()<800 and(state==COURIER_STATE_AT_BASE or state==COURIER_STATE_IDLE)then
  b:ActionImmediate_Courier(c,COURIER_ACTION_TAKE_STASH_ITEMS);Log(b,'critical_stash_pickup','scroll_in_stash='..stash)
 else return false end
 return true
end
function X.Reason(b)
 local tp=b:GetItemInSlot(15)
 if not tp or tp:GetName()~='item_tpscroll'then return X.Held(b)>0 and'held_scroll_not_in_tp_slot'or'no_held_scroll'end
 if tp:GetCurrentCharges()<=0 then return'zero_charges'end
 local cd=tp:GetCooldownTimeRemaining();if cd>0 then return'cooldown_'..string.format('%.1f',cd)end
 if b:IsMuted()then return'muted'end
 return tp:IsFullyCastable()and'ready_other_safety_gate'or'not_castable'
end
return X
