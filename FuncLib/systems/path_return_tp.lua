-- Bounded last resort after observed navigation failure; never selects a farm/combat target.
local X={revision=3}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function WalkingMode(mode)
 return mode==BOT_MODE_FARM or mode==BOT_MODE_LANING or mode==BOT_MODE_RETREAT
  or mode==BOT_MODE_PUSH_TOWER_TOP or mode==BOT_MODE_PUSH_TOWER_MID or mode==BOT_MODE_PUSH_TOWER_BOT
  or mode==BOT_MODE_EVASIVE_MANEUVERS
end
local function FastCase(b,s,now)
 return b:GetActiveMode()==BOT_MODE_FARM and s and s.goal and now-(s.orderAt or-999)<=.6
  and not IsLocationPassable(s.goal)and not b:IsInvisible()and b:GetHealth()>=b:GetMaxHealth()*.65
end
local function Blocked(b,s,now,action)
 return not s or not s.goal or b~=GetBot()or not V(b)or not b:IsHero()or b:IsIllusion()
  or not WalkingMode(b:GetActiveMode())or action~=BOT_ACTION_TYPE_MOVE_TO
  or now-(s.orderAt or-999)>90 or D(b:GetLocation(),s.goal)<320
  or b:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')or b:IsInvulnerable()or b:HasModifier('modifier_smoke_of_deceit')or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsRooted()or b:IsHexed()or b:IsMuted()or b:NumQueuedActions()>0
  or b:WasRecentlyDamagedByAnyHero(4)
  or GameTime()-b:GetLastAttackTime()<5 or now<(b._ohaAbilityOrderAt or-999)+2
  or b._laneReturnTP or b._humanPingFocus or b._objectiveRegroupOwns
  or b._baseExec or b._invokerPlan or b._enigmaCombo or b._facingCast or b._puckPlan or b._darkSeerPlan or b._ohaPendingChannel
  or require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(b,'motion')
end
function X.Try(b,s,now,action)
 -- A one-frame IDLE produced by our exact prior recovery clear is not a
 -- successful escape. Preserve the no-progress observation only through that
 -- bounded handoff; all combat/task/cast guards still run and no TP is cast here.
 local prior=b._pathTPProbe
 if prior and s and not s.goal and action==BOT_ACTION_TYPE_IDLE
  and now-prior.last<.6 and now>=(s.holdUntil or-999)and now-(s.holdUntil or-999)<.5
  and type(s.recoveryGeneration)=='number'and b._ohaOrderGeneration==s.recoveryGeneration+1
  and s.recoveryMode==b:GetActiveMode()and prior.mode==b:GetActiveMode()and not Blocked(b,{goal=prior.goal,orderAt=now},now,BOT_ACTION_TYPE_MOVE_TO)then
  prior.last=now;return false
 end
 if Blocked(b,s,now,action)then b._pathTPProbe=nil;return false end
 if now<(b._pathTPRetry or-1)then b._pathTPProbe=nil;return false end
 local here=b:GetLocation();local r=b._pathTPProbe
 if not r or r.mode~=b:GetActiveMode()or now-r.last>2 or now<r.at or D(here,r.origin)>128 or D(s.goal,r.goal)>300 then
  b._pathTPProbe={origin=Vector(here.x,here.y,here.z),goal=Vector(s.goal.x,s.goal.y,s.goal.z),at=now,last=now,mode=b:GetActiveMode()};return false
 end
 r.last=now
 local fast=FastCase(b,s,now);local required=fast and 8 or 30
 if now-r.at<required or now<(r.checkAt or-1)then return false end;r.checkAt=now+1
 if s.exit and now<(s.holdUntil or-1)then return false end
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 if Fu.IsMeepoClone(b)or b:HasModifier('modifier_arc_warden_tempest_double')or b:GetUnitName()=='npc_dota_hero_lone_druid_bear'then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)then return false end
 local point=Fu.GetTeamFountain();if not point or D(here,point)<2200 or not IsLocationPassable(point)then return false end
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if V(e)and e:CanBeSeen()and(D(here,e:GetLocation())<2200 or D(point,e:GetLocation())<1800)then return false end
 end
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_BUILDINGS)or{})do
  if V(e)and e:CanBeSeen()and e:IsTower()and(D(here,e:GetLocation())<e:GetAttackRange()+200 or D(point,e:GetLocation())<e:GetAttackRange()+200)then return false end
 end
 local safety=require(GetScriptDirectory()..'/FuncLib/systems/spell_safety')
 if not safety.SafePoint(b,here)or not safety.SafePoint(b,point)then return false end
 local tp=b:GetItemInSlot(15)
 if not tp or tp:GetName()~='item_tpscroll'or not tp:IsFullyCastable()then return false end
 -- Reuse the existing tested TP startup/channel/arrival/timeout order gate.
 b._pathTPRetry=now+90;b._pathTPProbe=nil;b._motionState=nil
 b._laneReturnTP={at=now,point=point,source=Vector(here.x,here.y,here.z),reason=fast and'unreachable_farm_move'or'long_unproductive_walk'}
 b._laneReturnOwnOrder=true
 local ok,err=pcall(b.Action_UseAbilityOnLocation,b,tp,point)
 b._laneReturnOwnOrder=nil
 if not ok then b._laneReturnTP=nil;error(err)end
 print('[PATH_RETURN_TP] t='..now..' pid='..b:GetPlayerID()..' phase=requested_native_receipt_pending reason='..b._laneReturnTP.reason)
 return true
end
return X
