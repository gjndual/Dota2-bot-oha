-- Native watcher execution stays untouched. Recover only a bounded stuck visit.
-- Use only the native mode target when exposed; no blind cast or ownership claim.
local X={revision=7}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local Guard=require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard')
local Torm=require(GetScriptDirectory()..'/FuncLib/systems/tormentor_activity')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(b)return V(b)and b:IsHero()and not b:IsIllusion()and not b.isBear and not b:HasModifier('modifier_arc_warden_tempest_double')and not b:HasModifier('modifier_meepo_divided_we_stand')end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Lamp(b)local a=b:GetCurrentActiveAbility();return a and a:GetName()=='ability_lamp_use'end
local function ForeignCast(b)return(b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility())and not Lamp(b)end
local function Busy(b,Fu)
 local engaging=Fu.IsGoingOnSomeone(b)
 if b._watcherRecover and b:GetActiveMode()==BOT_MODE_TEAM_ROAM then
  -- IsGoingOnSomeone includes TEAM_ROAM itself. Our own executor mode is
  -- not a new fight; visible enemies, real targets and other owners still win.
  local target=b.GetTarget and b:GetTarget()or b:GetAttackTarget()
  engaging=V(target)and target:IsHero()and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()or false
 end
 return require(GetScriptDirectory()..'/FuncLib/systems/wipe_push').Read(b).active or Guard.Other(b,'watcher')or Fu.IsDoingRoshan(b)or Torm.Assess(b)or Fu.IsDefending(b)or Fu.IsRetreating(b)or engaging or Fu.IsPushing(b)
  or require(GetScriptDirectory()..'/FuncLib/systems/push_campaign').HasCommitment(b)or b:IsStunned()or b:IsHexed()or b:IsRooted()
  or b._baseExec and b._baseExec.member or b._staticLinkEscape or DotaTime()<(b._hazardExitUntil or-1)
  or b:HasModifier('modifier_smoke_of_deceit')or b:WasRecentlyDamagedByAnyHero(2)or #b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)>0
end
local function Clear(b,why)
 if b._watcherRecover then local r=b._watcherRecover;print('[WATCHER_RECOVERY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..why..' distance='..(r.origin and D(b:GetLocation(),r.origin)or 0)..' remaining='..D(b:GetLocation(),r.goal))end
 b._watcherRecover=nil;b._watcherPass=nil;b._watcherObserved=nil;b._watcherRecoveryRest=DotaTime()+30
end
local function Goal(b)
 local p=b:GetLocation();local lane=b:GetAssignedLane();if lane~=LANE_TOP and lane~=LANE_MID and lane~=LANE_BOT then lane=LANE_MID end
 local toward=GetLaneFrontLocation(b:GetTeam(),lane,-300)
 if not toward or D(p,toward)<300 then local home=GetAncient(b:GetTeam());if not V(home)then return nil end;toward=home:GetLocation()end
 local distance=D(p,toward);if distance<1 then return nil end
 local dx,dy=(toward.x-p.x)/distance,(toward.y-p.y)/distance
 local safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe
 -- Native lamp range is200. The former280 goal with160 arrival margin
 -- handed back after only120 travel, inside the same failed interaction area.
 for _,degrees in ipairs({0,60,-60,90,-90})do
  local angle=degrees*math.pi/180;local length=math.min(1000,distance)
  local goal=Vector(p.x+(dx*math.cos(angle)-dy*math.sin(angle))*length,p.y+(dx*math.sin(angle)+dy*math.cos(angle))*length,p.z)
  if safe(b,goal)then return goal end
 end
 return nil
end
function X.RecoveryDesire(b,Fu)
 if not Body(b)then if b then Clear(b,'body_unavailable')end;return 0 end
 local now=DotaTime();local r=b._watcherRecover
 if r then
  if now>r.deadline or D(b:GetLocation(),r.goal)<64 or Busy(b,Fu)or ForeignCast(b)or b:NumQueuedActions()>0 then Clear(b,'recovery_handoff');return 0 end
  return .94
 end
 if now<0 or now<(b._watcherRecoveryRest or-1)then return 0 end
 local mode=b:GetActiveMode();local s=b._watcherObserved
 -- Native Watcher alternates with Laning during a failed approach. Keep the
 -- same bounded visit across those short flips instead of restarting its timer.
 if mode==BOT_MODE_WATCHER then
  if Torm.Assess(b)then b._watcherObserved=nil;return 0 end
  if not s then s={started=now,deadline=now+(Tempo.Current().id=='turbo'and 6 or 8)};b._watcherObserved=s end
  s.nativeAt=now
  local target=b:GetTarget()
  if target and not target:IsNull()and target:GetUnitName()=='npc_dota_lantern'and target:CanBeSeen()then s.center=target:GetLocation()end
 elseif not(s and mode==BOT_MODE_LANING and now-(s.nativeAt or -999)<1.5)then b._watcherObserved=nil;return 0 end
 local p=b:GetLocation();s.center=s.center or p
 if D(p,s.center)>1100 then b._watcherObserved=nil;return 0 end
 local distance=D(p,s.center)
 if not s.best or distance<s.best-48 then s.best=distance;s.progressAt=now end
 if b:IsChanneling()and Lamp(b)then s.channelSeen=true end
 if Busy(b,Fu)or ForeignCast(b)or b:NumQueuedActions()>0 then b._watcherObserved=nil;return 0 end
 local channelExpired=s.channelSeen and now>s.deadline
 if b:IsChanneling()then
  if not channelExpired or now<=s.deadline+1.5 then return 0 end
 elseif b:IsUsingAbility()or b:IsCastingAbility()then return 0 end
 local target=b:GetAttackTarget()
 local stationary=not V(target)and now-(s.progressAt or now)>=(Tempo.Current().id=='turbo'and 2.5 or 3.5)
  and now>(b._ohaAbilityOrderAt or -999)+.75
  and GameTime()-b:GetLastAttackTime()>math.max(3,b:GetSecondsPerAttack()+.5)
 if not channelExpired and not stationary then return 0 end
 s.recoveryReason=channelExpired and 'channel_visit_expired'or 'empty_approach_no_progress'
 local goal=Goal(b);if not goal then Clear(b,'no_legal_recovery_route');return 0 end
 r={goal=goal,origin=b:GetLocation(),deadline=now+4,nextOrder=now};b._watcherRecover=r;b._watcherPass={deadline=r.deadline,phase='native_stall_recovery'}
 print('[WATCHER_RECOVERY] t='..now..' pid='..b:GetPlayerID()..' phase='..s.recoveryReason..' ownership_unconfirmed=true');return .94
end
function X.RecoveryThink(b,Fu)
 if not b._watcherRecover then return false end
 if X.RecoveryDesire(b,Fu)==0 then return false end
 local r=b._watcherRecover
 if DotaTime()>=r.nextOrder then
  if b:IsChanneling()and Lamp(b)then
   require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').CancelChannel(b,'ability_lamp_use',true,r.goal)
  else b:Action_MoveToLocation(r.goal)end
  r.nextOrder=DotaTime()+.4
 end
 return true
end
function X.OnEnd(b)if b._watcherRecover then Clear(b,'mode_handoff')end end
return X
