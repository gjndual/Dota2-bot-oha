-- Local unsupported hero pursuit at the enemy base. No push task, gathering,
-- build target, spell decision or macro desire is created here.
local X={Revision="B317v8-controller-defeat-exit-handoff"}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)if not a or not b or a.x==nil or a.y==nil or b.x==nil or b.y==nil then return math.huge end;local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')end
local function Safe(b,p)return require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,p)end
local function HazardOwns(b,now)
 local m,l,p=b._motionState,b._r11Linear,b._spellSafety
 return b._spellOwnOrder or b._motionOwn or now<(b._hazardExitUntil or-999)
  or m and m.exit and now<(m.holdUntil or-999)or l and l.goal and now<(l.untilTime or-999)
  or p and p.goal and now<(p.hold or-999)
end
local function EnemyBody(b,u)return Body(u)and u:GetTeam()~=b:GetTeam()and u:CanBeSeen()end
local function Candidate(b,action,target,point)
 if action:find('AttackUnit',1,true)then return EnemyBody(b,target)and target or nil end
 local t=b:GetAttackTarget();if not EnemyBody(b,t)and b.GetTarget then t=b:GetTarget()end
 if not EnemyBody(b,t)then
  local cost
  for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if EnemyBody(b,e)then local d=D(e:GetLocation(),point);if d<500 and(not cost or d<cost)then t=e;cost=d end end
  end
 end
 if EnemyBody(b,t)and D(point,t:GetLocation())<D(b:GetLocation(),t:GetLocation())-80 then return t end
end
local function Assess(b,action,target)
 local owner=GetBot();local now=DotaTime()
 if not owner or not V(b)or not b:IsHero()or b:IsIllusion()or b:GetTeam()~=owner:GetTeam()or b:GetPlayerID()~=owner:GetPlayerID()
  or now<600 or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:IsInvulnerable()
  or b:NumQueuedActions()>0 or b._highgroundChaseOwn or b._baseOwnOrder or b._sproutOwnOrder or b._guardTravel or b._counterTask or b._battleOwnOrder
  or HazardOwns(b,now)
  or b._puckPlan and now<(b._puckPlan.deadline or-999)
  or b._invokerPlan and now<(b._invokerPlan.deadline or-999)
  or b._enigmaCombo and now<(b._enigmaCombo.deadline or-999)
  or b:HasModifier('modifier_bloodseeker_rupture')or b:HasModifier('modifier_batrider_flaming_lasso')then return nil end
 local state=b._baseExec;if state and state.member then return nil end -- existing building owner is authoritative
 if not(action:find('Move',1,true)or action:find('AttackUnit',1,true))then return nil end
 local mode=b==owner and b:GetActiveMode()or owner:GetActiveMode()
 local task=b._highgroundChaseTask
 if b==owner and mode==BOT_MODE_TEAM_ROAM and task then mode=task.mode end
 local farmingHeroAttack=(mode==BOT_MODE_FARM or mode==BOT_MODE_TEAM_ROAM)and action:find('AttackUnit',1,true)and EnemyBody(b,target)
 if not farmingHeroAttack and mode~=BOT_MODE_ATTACK and mode~=BOT_MODE_ROAM and mode~=BOT_MODE_PUSH_TOWER_TOP and mode~=BOT_MODE_PUSH_TOWER_MID and mode~=BOT_MODE_PUSH_TOWER_BOT then return nil end
 local kind=type(target);if kind~='table'and kind~='userdata'then return nil end
 local p=target.x and target or target.IsNull and not target:IsNull()and target:GetLocation();if not p then return nil end
 local fort=GetAncient(GetOpposingTeam());local home=GetAncient(b:GetTeam());if not V(fort)or not V(home)then return nil end
 local here=b:GetLocation();local base=fort:GetLocation()
 if D(here,home:GetLocation())==math.huge then return nil end
 if D(here,base)>4500 or D(p,base)>3300 or D(p,base)>=D(here,base)-100 then return nil end
 local enemy=Candidate(b,action,target,p);if not enemy then return nil end
 -- Reachable self-defence and a stationary attack are never turned into waiting.
 if D(here,enemy:GetLocation())<=b:GetAttackRange()+80 then return nil end
 local scan=b._hgChaseScan
 if not scan or now<scan.at or now>=scan.at+.25 then
  scan={at=now,alive=0,allies=GetUnitList(UNIT_LIST_ALLIED_HEROES)or{}}
  for _,id in ipairs(GetTeamPlayers(GetOpposingTeam()))do if IsHeroAlive(id)then scan.alive=scan.alive+1 end end
  b._hgChaseScan=scan
 end
 local alive=scan.alive;if alive<3 then return nil end
 local needed=math.min(2,alive-2);local arrived=0;local seen={[b:GetPlayerID()]=true};local anchor,score
 for _,a in ipairs(scan.allies)do
  if Body(a)and a:GetTeam()==b:GetTeam()and not seen[a:GetPlayerID()]and not a:IsInvulnerable()and not a:IsStunned()and not a:IsHexed()
   and not a:IsChanneling()and not a:HasModifier('modifier_teleporting')and a:GetHealth()/math.max(1,a:GetMaxHealth())>.45 then
   seen[a:GetPlayerID()]=true;local q=a:GetLocation()
   if D(q,p)<1400 then arrived=arrived+1 end
   if D(q,home:GetLocation())<D(here,home:GetLocation())-100 then local d=D(here,q);if not score or d<score then anchor=q;score=d end end
  end
 end
 if arrived>=needed then return nil end
 -- The original defeated-fight exit is the sole movement owner while active.
 -- Reuse its existing predicate; do not add a new loss threshold or task.
 if require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(owner)then return nil,'lost_fight_exit' end
 return{enemy=enemy,mode=mode,here=here,base=base,home=home,anchor=anchor,arrived=arrived,alive=alive}
end
local function Route(b,a)
 local now=DotaTime();local here,base,home,anchor,arrived,alive=a.here,a.base,a.home,a.anchor,a.arrived,a.alive
 local hold=b._highgroundChaseRoute
 if hold and now<hold.untilTime and D(here,hold.goal)>65 and Safe(b,hold.goal)then return hold.goal end
 anchor=anchor or home:GetLocation();local dx,dy=anchor.x-here.x,anchor.y-here.y;local n=math.max(1,D(here,anchor));local chosen
 for _,length in ipairs({300,180})do
  for _,angle in ipairs({0,.4,-.4,.8,-.8,1.2,-1.2})do
   local q=Vector(here.x+(dx*math.cos(angle)-dy*math.sin(angle))/n*length,here.y+(dx*math.sin(angle)+dy*math.cos(angle))/n*length,here.z)
   if D(q,base)>D(here,base)+60 and Safe(b,q)then chosen=q;break end
  end
  if chosen then break end
 end
 chosen=chosen or here;b._highgroundChaseRoute={goal=chosen,untilTime=now+.8}
 if now>=(b._highgroundChaseRouteLog or-999)then b._highgroundChaseRouteLog=now+3;print('[HIGHGROUND_CHASE] t='..now..' pid='..b:GetPlayerID()..' phase=unsupported_pursuit_rejoin arrived='..arrived..' enemyAlive='..alive)end
 return chosen
end
local function Drop(b,reason,cool)
 local t=b._highgroundChaseTask
 if t and cool then b._highgroundChaseCooldown={enemy=t.enemy,goal=t.goal,untilTime=DotaTime()+3};b._highgroundChaseResumeAfter=DotaTime()+.2 end
 b._highgroundChaseTask=nil;b._highgroundChaseOffer=nil
 if t then print('[HIGHGROUND_CHASE_MODE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=release reason='..reason)end
end
local function CastProtected(b)
 return b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()or b:NumQueuedActions()>0
  or DotaTime()<(b._ohaAbilityOrderAt or-999)+.35
  or require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').PendingChannel(b)
end
function X.Goal(b,action,target)
 local a=Assess(b,action,target);if not a then return nil end
 local t=b._highgroundChaseTask
 if t and t.enemy==a.enemy and DotaTime()<t.deadline and Safe(b,t.goal)then return t.goal end
 local cooldown=b._highgroundChaseCooldown
 local q=cooldown and DotaTime()<cooldown.untilTime and cooldown.enemy==a.enemy and D(b:GetLocation(),cooldown.goal)<800 and Safe(b,cooldown.goal)and cooldown.goal or Route(b,a)
 if b==GetBot()then b._highgroundChaseOffer={enemy=a.enemy,untilTime=DotaTime()+.5}end
 return q
end
local function NativeVictim(b)
 if not BOT_ACTION_TYPE_ATTACK or b:GetCurrentActionType()~=BOT_ACTION_TYPE_ATTACK then return nil end
 local t=b:GetAttackTarget();if V(t)and not EnemyBody(b,t)then return nil end
 if not EnemyBody(b,t)and b.GetTarget then t=b:GetTarget()end
 if V(t)and not EnemyBody(b,t)then return nil end
 if EnemyBody(b,t)then return t end
 local mode=b:GetActiveMode()
 if mode~=BOT_MODE_ATTACK and mode~=BOT_MODE_ROAM and mode~=BOT_MODE_PUSH_TOWER_TOP and mode~=BOT_MODE_PUSH_TOWER_MID and mode~=BOT_MODE_PUSH_TOWER_BOT and mode~=BOT_MODE_TEAM_ROAM then return nil end
 local distance
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if EnemyBody(b,e)then local d=D(b:GetLocation(),e:GetLocation());if not distance or d<distance then t=e;distance=d end end
 end
 return EnemyBody(b,t)and t or nil
end
local function HumanCommand(b)
 local now=DotaTime();local s=b._highgroundChasePing
 if not s or now<s.at or now>=s.at+.25 then
  local h,p=require(GetScriptDirectory()..'/FuncLib/func_utils').GetHumanPing()
  s={at=now,active=h and p and p.normal_ping and GameTime()-p.time<8 or false};b._highgroundChasePing=s
 end
 return s.active
end
local function State(b)
 if not b or b~=GetBot()or not V(b)or not b:IsHero()or b:IsIllusion()then if b then Drop(b,'invalid_body')end;return nil end
 local now=DotaTime();local t=b._highgroundChaseTask
 if not t and b:GetActiveMode()==BOT_MODE_TEAM_ROAM and now<(b._highgroundChaseResumeAfter or-999)then return nil end
 if CastProtected(b)or b:GetHealth()/math.max(1,b:GetMaxHealth())<.45 then Drop(b,'cast_or_survival');return nil end
 if t and(now<t.started or now>=t.deadline)then Drop(b,'bounded_handoff',true);return nil end
 local offer=b._highgroundChaseOffer
 local enemy=t and t.enemy or offer and now<offer.untilTime and offer.enemy or NativeVictim(b)
 if not EnemyBody(b,enemy)then Drop(b,'target_not_visible');return nil end
 local a,why=Assess(b,'Action_AttackUnit',enemy)
 if not a then Drop(b,why or 'criteria_cleared');return nil end
 local guard=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 local _,ancient,_,crisis=guard.HomeDestination(b)
 if guard.Get(b)or ancient or crisis or HumanCommand(b)then Drop(b,'higher_task');return nil end
 -- A different enemy on top of this body belongs to the original combat code.
 for _,e in ipairs(b:GetNearbyHeroes(900,true,BOT_MODE_NONE)or{})do
  if e~=enemy and EnemyBody(b,e)and D(b:GetLocation(),e:GetLocation())<=math.max(425,b:GetAttackRange()+80)then Drop(b,'close_combat');return nil end
 end
 if t then
  -- Safe requires at least 40 units of tower-risk improvement while walking.
  -- Once actually inside the arrival tolerance, no further step is requested.
  if D(b:GetLocation(),t.goal)<=100 then
   t.arrivedAt=t.arrivedAt or now
   if now-t.arrivedAt>=.6 then Drop(b,'arrived_handoff',true);return nil end
  elseif not Safe(b,t.goal)then
   -- Native movement may continue during the mode handoff. Refresh a stale
   -- local route inside this same bounded transaction, rather than releasing
   -- and immediately reacquiring a second executor. Keep the original deadline.
   if(t.replans or 0)>=2 then Drop(b,'route_replan_exhausted');return nil end
   local goal=Route(b,a)
   if not Safe(b,goal)or D(b:GetLocation(),goal)<100 then Drop(b,'route_became_unsafe');return nil end
   t.replans=(t.replans or 0)+1;t.goal=goal;t.nextOrder=now;t.arrivedAt=nil;t.settledOrder=nil
   print('[HIGHGROUND_CHASE_MODE] t='..now..' pid='..b:GetPlayerID()..' phase=route_refreshed replans='..t.replans..' deadline='..t.deadline)
  end
  return t
 end
 local q;local cooldown=b._highgroundChaseCooldown
 if cooldown and now<cooldown.untilTime and cooldown.enemy==enemy and D(b:GetLocation(),cooldown.goal)<800 and Safe(b,cooldown.goal)then q=cooldown.goal end
 q=q or Route(b,a)
 if not Safe(b,q)then b._highgroundChaseOffer=nil;return nil end
 t={enemy=enemy,mode=a.mode,goal=q,started=now,deadline=now+2.5,nextOrder=0};b._highgroundChaseTask=t;b._highgroundChaseOffer=nil
 print('[HIGHGROUND_CHASE_MODE] t='..now..' pid='..b:GetPlayerID()..' phase=acquire sourceMode='..a.mode..' deadline='..t.deadline)
 return t
end
function X.Update(b)
 if not b or b~=GetBot()then return end
 local t=b._highgroundChaseTask
 if not b:IsAlive()then Drop(b,'death');b._highgroundChaseCooldown=nil;b._highgroundChaseRoute=nil;b._highgroundChaseResumeAfter=nil;return end
 if t and DotaTime()<t.started then Drop(b,'clock_reset');b._highgroundChaseResumeAfter=nil;b._highgroundChaseCooldown=nil;b._highgroundChaseRoute=nil
 elseif t and b:GetActiveMode()==BOT_MODE_RETREAT then Drop(b,'retreat')
 elseif t and DotaTime()>=t.deadline then Drop(b,'bounded_handoff',true)end
end
function X.GetDesire(b)return State(b)and 1.01 or 0 end
function X.Think(b)
 local t=State(b);if not t then return false end
 if b:GetActiveMode()~=BOT_MODE_TEAM_ROAM then return false end
 local now=DotaTime()
 if t.arrivedAt then
  -- A newly reacquired transaction may already be at its retained anchor while
  -- an earlier native attack is still walking. Cancel that residual action once.
  if not t.settledOrder then
   b._highgroundChaseOwn=true;local ok,err=pcall(b.Action_ClearActions,b,true);b._highgroundChaseOwn=nil;if not ok then error(err)end;t.settledOrder=true
  end
  return true
 end
 if now<t.nextOrder then return true end;t.nextOrder=now+.25
 b._highgroundChaseOwn=true;local ok,err=pcall(b.Action_MoveToLocation,b,t.goal);b._highgroundChaseOwn=nil;if not ok then error(err)end
 if not t.targetCleared and b.GetTarget and b:GetTarget()==t.enemy then b:SetTarget(nil);t.targetCleared=true end
 return true
end
function X.OnEnd(b)if b and b._highgroundChaseTask then Drop(b,'mode_handoff')end end
return X
