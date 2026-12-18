-- Local recovery only: preserve modes, objectives and normal fighting.
local X={}
local E=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion')
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Valid(b)return b and not b:IsNull() and b:IsAlive()end
local function Protected(b)
 return b~=GetBot() or not Valid(b) or not b:IsHero() or b:IsIllusion() or b:IsInvulnerable()
  or b:IsChanneling() or b:IsUsingAbility() or b:IsCastingAbility() or b:IsStunned() or b:IsRooted()
  or b:IsHexed() or b:NumQueuedActions()>0
end
local function Log(b,p)local t=DotaTime();if t>=(b._motionLogNext or -1)then b._motionLogNext=t+3;print('[LOCAL_MOTION] t='..t..' pid='..b:GetPlayerID()..' phase='..p)end end
-- The local siege executor already owns approach, wait, and withdrawal
-- recovery. Discard observations from that owner before native combat resumes.
local function SiegeOwnsMove(b)
 return require(GetScriptDirectory()..'/FuncLib/systems/base_execution').OwnsFootwork(b)
end
function X.Remember(b,p)
 if b~=GetBot() or not p or b._motionOwn then return end
 if SiegeOwnsMove(b)then b._motionState=nil;return end
 local s=b._motionState or {};b._motionState=s
 s.attackIntent=nil;s.attackAt=nil;s.goal=p;s.orderAt=DotaTime()
end
local function AttackProtected(b)
 local now=DotaTime();local line=b._r11Linear
 return require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(b,'motion')
  or b._spellOwnOrder or b._enigmaCombo or b._invokerPlan or b._facingCast or b._puckPlan
  or b._darkSeerPlan or b._ohaPendingChannel or now<(b._hazardExitUntil or-1)
  or line and line.goal and now<(line.untilTime or-1)
end
-- Retain only an actual, freshly forwarded hostile nonhero attack intent.
-- No target or task changes occur here; a later proven no-progress interval
-- may ask the native navigator for one short, safe route around the obstacle.
function X.RememberAttack(b,target)
 if Protected(b)or b._motionOwn or not Valid(target)or not target:CanBeSeen()
  or target:GetTeam()==b:GetTeam()or target:IsHero()or target:IsInvulnerable()or target:IsAttackImmune()
  or target:GetUnitName()=='npc_dota_roshan'or target:GetUnitName():find('miniboss',1,true)
  or GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+target:GetBoundingRadius()+80
  or GetUnitToUnitDistance(b,target)>2400 or SiegeOwnsMove(b)
  or AttackProtected(b)then return end
 local s=b._motionState or{};b._motionState=s;s.attackIntent=target;s.attackAt=DotaTime()
 s.goal=target:GetLocation();s.orderAt=DotaTime()
end
local function StalledAttackCandidate(b,s,now,action)
 local t=s.attackIntent
 return BOT_ACTION_TYPE_ATTACK and action==BOT_ACTION_TYPE_ATTACK and now-(s.attackAt or-999)<.8
  and Valid(t)and t:CanBeSeen()and t:GetTeam()~=b:GetTeam()and not t:IsHero()
  and not t:IsInvulnerable()and not t:IsAttackImmune()
  and GetUnitToUnitDistance(b,t)>b:GetAttackRange()+t:GetBoundingRadius()+80
  and not b:WasRecentlyDamagedByAnyHero(2)
  and GameTime()-b:GetLastAttackTime()>math.max(3,b:GetSecondsPerAttack()+.5)
  and now>(b._ohaAbilityOrderAt or-999)+.6
  and not AttackProtected(b)
end
local function Safe(b,p,route)
 if route then return E.Safe(b,p,nil,true)end
 if not E.Safe(b,p)then return false end
 local a=b:GetLocation();local radius=b:GetBoundingRadius()+24
 local trees=b:GetNearbyTrees(500)or{}
 for i=1,8 do
  local q=Vector(a.x+(p.x-a.x)*i/8,a.y+(p.y-a.y)*i/8,a.z)
  if not IsLocationPassable(q)or math.abs(GetHeightLevel(q)-GetHeightLevel(a))>1 then return false end
  for _,id in ipairs(trees)do if D(q,GetTreeLocation(id))<radius then return false end end
 end
 return true
end
local function DefeatOwnsMove(b)
 local hold=b._battleExit
 return hold and DotaTime()<hold.untilTime
  and require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)
end
function X.Redirect(b,p)
 if b._motionState and SiegeOwnsMove(b)then b._motionState=nil;return p end
 local s=b._motionState
 if b._motionOwn or not s or not s.exit or DotaTime()>=(s.holdUntil or -1)or Protected(b)then return p end
 if s.attackRecovery and AttackProtected(b)then s.exit=nil;s.attackIntent=nil;return p end
 if DefeatOwnsMove(b) or D(b:GetLocation(),s.exit)<65 or not Safe(b,s.exit,s.attackRecovery)then s.exit=nil;return p end
 return s.exit
end
function X.AttackExit(b,target)
 if b._motionState and SiegeOwnsMove(b)then b._motionState=nil;return nil end
 local s=b._motionState
 if not s or not s.exit or DotaTime()>=(s.holdUntil or -1)or Protected(b)then return nil end
 if s.attackRecovery and Valid(target)and target:IsHero()then s.exit=nil;s.attackIntent=nil;return nil end
 if Valid(target)and GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+80 then return nil end
 if DefeatOwnsMove(b) then s.exit=nil;return nil end
 return X.Redirect(b,s.exit)
end
-- A retained native MOVE with a stale Lua origin may otherwise wait forever
-- for the original mode to emit another order. Prove stationary navigation,
-- then clear only that unchanged move; choose no destination or new task.
local function RetainedMoveHandoff(b,s,now,action,p)
 local mode=b:GetActiveMode();local narrow=mode==BOT_MODE_LANING
  or BOT_MODE_EVASIVE_MANEUVERS and mode==BOT_MODE_EVASIVE_MANEUVERS
 local age=now-(s.orderAt or -999)
 if s.exit or not narrow or action~=BOT_ACTION_TYPE_MOVE_TO or not s.goal or age<=2 or age>90
  or D(p,s.goal)<320 or type(b._ohaOrderGeneration)~='number'
  or AttackProtected(b)or b:WasRecentlyDamagedByAnyHero(2)
  or now<=(b._ohaAbilityOrderAt or -999)+.6
  or GameTime()-b:GetLastAttackTime()<=math.max(3,b:GetSecondsPerAttack()+.5)
  or #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then s.retainedProbe=nil;return false end
 local sample=s.retainedProbe
 if not sample or sample.generation~=b._ohaOrderGeneration or sample.mode~=mode
  or D(sample.p,p)>48 or now<sample.at then
  s.retainedProbe={p=Vector(p.x,p.y,p.z),at=now,mode=mode,generation=b._ohaOrderGeneration};return false
 end
 if now-sample.at<5 or now<(s.retainedRetry or -1)then return false end
 s.retainedProbe=nil;s.retainedRetry=now+10;s.goal=nil;s.orderAt=nil
 s.anchor=p;s.at=now;s.travel=0;s.last=p
 b._motionOwn=true;b:Action_ClearActions(false);b._motionOwn=nil
 Log(b,'retained_native_move_handoff');return true
end
function X.Think(b)
 if Protected(b)then return false end
 if SiegeOwnsMove(b)then b._motionState=nil;return false end
 local now=DotaTime();if now<0 then return false end
 local s=b._motionState or {};b._motionState=s
 local p=b:GetLocation();local action=b:GetCurrentActionType()
 if require(GetScriptDirectory()..'/FuncLib/systems/path_return_tp').Try(b,s,now,action)then return true end
 if s.attackRecovery and AttackProtected(b)then s.exit=nil;s.attackIntent=nil;return false end
 -- Do not replace the live defeat waypoint with an independent recovery move.
 if DefeatOwnsMove(b) then
  s.exit=nil;s.anchor=p;s.at=now;s.travel=0;s.last=p;return false
 end
 if RetainedMoveHandoff(b,s,now,action,p)then return true end
 local attackPath=StalledAttackCandidate(b,s,now,action)
 local moving=action==BOT_ACTION_TYPE_MOVE_TO or action==BOT_ACTION_TYPE_IDLE and s.goal and now-(s.orderAt or -999)<.6 or attackPath
 if not s.exit and(not moving or not s.goal or now-(s.orderAt or -999)>2 or D(p,s.goal)<160)then
  s.anchor=p;s.at=now;s.travel=0;s.last=p;return false
 end
 if not s.exit and now<(s.sampleNext or -1)then return false end
 local tower=false
 for _,u in ipairs(b:GetNearbyTowers(1100,true)or{})do if Valid(u)and u:GetAttackTarget()==b then tower=true;break end end
 local target=b:GetAttackTarget()
 if not moving and Valid(target)and GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+(target:IsBuilding()and 0 or target:GetBoundingRadius())+80
  and (not tower or target:IsBuilding()or target:IsHero()and target:GetHealth()<b:GetAttackDamage()*2)then return false end
 if s.exit and now<(s.holdUntil or -1)then
  if D(p,s.exit)<65 then s.exit=nil;return false end
  if not Safe(b,s.exit,s.attackRecovery)then s.exit=nil;return false end
  if now>=(s.nextOrder or 0)then
   b._motionOwn=true;b:Action_MoveToLocation(s.exit);b._motionOwn=nil;s.nextOrder=now+.45;s.recoveryGeneration=b._ohaOrderGeneration
  end
  return true
 end
 if s.exit then
  local failed=D(p,s.exit)>90
  if failed then s.failed=s.exit;s.failedUntil=now+10 end
  s.exit=nil
  -- A short recovery must not leave its own unreachable native move alive
  -- after the lease ends. Cancel only the exact last self-issued generation;
  -- any newer order, cast, task, attack or mode change owns its own handoff.
  if failed and type(s.recoveryGeneration)=='number'and s.recoveryGeneration==b._ohaOrderGeneration
   and b:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO and b:GetActiveMode()==s.recoveryMode
   and not AttackProtected(b)and not b:WasRecentlyDamagedByAnyHero(2)
   and GameTime()-b:GetLastAttackTime()>math.max(3,b:GetSecondsPerAttack()+.5)
   and now>(b._ohaAbilityOrderAt or -999)+.6 then
   s.goal=nil;s.orderAt=nil;s.anchor=p;s.at=now;s.travel=0;s.last=p
   b._motionOwn=true;b:Action_ClearActions(false);b._motionOwn=nil
   Log(b,'failed_recovery_handoff');return false
  end
 end
 if not moving or not s.goal or now-(s.orderAt or -999)>2 or D(p,s.goal)<160 then s.anchor=p;s.at=now;s.travel=0;s.last=p;return false end
 if not s.anchor or now-(s.sampleAt or -999)>.75 then s.anchor=p;s.at=now;s.travel=0;s.last=p end
 if now<(s.sampleNext or -1)then return false end
 s.sampleNext=now+.25;s.sampleAt=now;s.travel=(s.travel or 0)+D(p,s.last or p);s.last=p
 if D(p,s.anchor)>320 then s.anchor=p;s.at=now;s.travel=0;return false end
 if now-(s.at or now)<(tower and 1.5 or 3)or now<(s.retryAt or -1)then return false end
 if attackPath and #(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})>0 then s.anchor=p;s.at=now;s.travel=0;return false end
 -- A move order that makes no useful progress, or repeated local reversals.
 if D(p,s.anchor)>70 and s.travel<300 then return false end
 local home=GetAncient(b:GetTeam());if not Valid(home)then return false end
 local goal=tower and home:GetLocation()or s.goal;local dx,dy=goal.x-p.x,goal.y-p.y
 local n=math.max(1,math.sqrt(dx*dx+dy*dy));dx,dy=dx/n,dy/n
 local best,score
 for _,deg in ipairs({0,60,-60,90,-90,135,-135,180})do
  local a=deg*math.pi/180;local q=Vector(p.x+(dx*math.cos(a)-dy*math.sin(a))*280,p.y+(dx*math.sin(a)+dy*math.cos(a))*280,p.z)
  if Safe(b,q,attackPath)and(not s.failed or now>(s.failedUntil or 0)or D(q,s.failed)>140)then
   local v=D(q,goal)+(tower and D(q,home:GetLocation())or 0)
   if not score or v<score then best,score=q,v end
  end
 end
 s.retryAt=now+4
 if not best then Log(b,'no_verified_exit');return false end
 s.attackRecovery=attackPath or nil;s.exit=best;s.holdUntil=now+1.4;s.nextOrder=now+.45;s.anchor=p;s.at=now;s.travel=0
 b._motionOwn=true;b:Action_ClearActions(false);b:Action_MoveToLocation(best);b._motionOwn=nil;s.recoveryGeneration=b._ohaOrderGeneration;s.recoveryMode=b:GetActiveMode()
 Log(b,attackPath and 'blocked_attack_route_exit'or tower and 'tower_exit' or 'blocked_move_exit');return true
end

-- Release supplemental advice on native API failure; keep the original AI running.
local defaults={RememberAttack=function()end,Remember=function()end,Redirect=function(_,p)return p end,AttackExit=function()end,Think=function()return false end}
for name,fallback in pairs(defaults)do
 local raw=X[name]
 X[name]=function(b,...)
  if b and DotaTime()<(b._motionFaultUntil or -999)then return fallback(b,...)end
  local ok,a,c=pcall(raw,b,...)
  if ok then return a,c end
  if b then b._motionOwn=nil;b._motionState=nil;b._motionFaultUntil=DotaTime()+10;print('[LOCAL_ADVICE_ERROR] module=local_motion function='..name..' error='..tostring(a))end
  return fallback(b,...)
 end
end
return X
