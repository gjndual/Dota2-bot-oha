-- Finish one already-reachable cliff ward attack under the existing ward executor.
-- No approach route, no queue clearing, no deadline extension while polling.
local X={}
local function End(b,why)
 local s=b._cliffAttack;if not s then return false end
 b._cliffAttack=nil;b._cliffAttackRetry=DotaTime()+6
 print('[WARD_ATTACK] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=release reason='..why)
 return false
end
function X.Cancel(b,why)if b then return End(b,why or'cancel')end;return false end
function X.Active(b)
 local s=b and b._cliffAttack;if not s then return false end
 local t=s.target
 if not t or t:IsNull()or not t:IsAlive()then return End(b,'target_removed_or_dead')end
 if DotaTime()>s.deadline then return End(b,'bounded_timeout')end
 if b~=GetBot()or not b:IsAlive()or b:IsInvisible()or b:NumQueuedActions()>0
  or b._guardTravel or b._counterTask or b._guardBaseArea or b._puckPlan or b._facingCast
  or b._enigmaCombo or b._invokerPlan or b._darkSeerPlan
  or require(GetScriptDirectory()..'/FuncLib/systems/base_execution').Active(b)
  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)
  or not require(GetScriptDirectory()..'/FuncLib/systems/gem').CanDeward(b,t)then return End(b,'safety_or_new_owner')end
 return true
end
function X.Begin(b,t)
 if b._cliffAttack then return X.Active(b)and b._cliffAttack.target==t end
 if DotaTime()<(b._cliffAttackRetry or -999)then return false end
 b._cliffAttack={target=t,deadline=DotaTime()+2.2,next=DotaTime()}
 if not X.Active(b)then return false end
 print('[WARD_ATTACK] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=local_start')
 return true
end
function X.BlockOrder(b,action,target)
 if b._cliffAttackOwn or not b._cliffAttack then return false end
 if not(action:find('Move',1,true)or action:find('Attack',1,true)or action=='Action_ClearActions')then return false end
 if not X.Active(b)then return false end
 return not(action=='Action_AttackUnit'and target==b._cliffAttack.target)
end
function X.Think(b)
 if not X.Active(b)then return false end
 local s=b._cliffAttack
 if b:GetAttackTarget()~=s.target and DotaTime()>=s.next then
  b._cliffAttackOwn=true;local ok,err=pcall(b.Action_AttackUnit,b,s.target,false);b._cliffAttackOwn=nil
  if not ok then End(b,'order_error');error(err)end;s.next=DotaTime()+.25
 end
 return true
end
return X
