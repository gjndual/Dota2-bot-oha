local X={Revision="20261118-defence-same-siege-rejoin"}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Inside(b,p,pad)return require(GetScriptDirectory()..'/FuncLib/systems/base_region').Inside(b:GetTeam(),p,pad or 350)end
local function Safe(b,p)
 return require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,p)
end
local function HazardOwns(b)
 local now=DotaTime();local m=b._motionState;local p=b._r11Linear
 return b._spellOwnOrder or b._motionOwn or now<(b._hazardExitUntil or -999)
  or m and m.exit and now<(m.holdUntil or -999)or p and p.goal and now<(p.untilTime or -999)
end
local function InScope(b,home)
 local d=D(b:GetLocation(),home:GetLocation());if d<=3400 then return true end
 local s=b._defenceBaseHold
 return d<=4200 and s and s.wasHigh and DotaTime()<(s.untilTime or -1)
end
local function DestinationSafe(b,p)
 -- A normal move may use the navigator around a ramp/own building. Validate
 -- its known own-base destination rather than requiring a straight walk line.
 return require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,p,nil,true)
end
local function Siege(b,home)
 local G=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 if G.AllowSurplusExit(b)then b._defenceBaseHold=nil;return nil end
 local active=G.HasActiveThreat(b)or G.LocalBaseThreat and G.LocalBaseThreat(b)
 local now=DotaTime();local s=b._defenceBaseHold
 local deadline=G.LocalDefenceUntil and G.LocalDefenceUntil(b)
 -- A defender that already entered base keeps the SAME task deadline after a
 -- native step across the ramp. This never acquires a distant field hero.
 if not deadline and s and s.wasHigh and G.ActualDefenceUntil then deadline=G.ActualDefenceUntil(b:GetTeam())end
 -- An explicitly ended actual task must not leave its former deadline alive.
 if s and s.planHold and G.ActualDefenceUntil and not deadline then s.planHold=false;s.untilTime=now end
 if active or deadline then
  if not s then s={};b._defenceBaseHold=s end
  if deadline then s.untilTime=deadline;s.planHold=true
  elseif not s.planHold or now>=s.untilTime then s.untilTime=now+2.5;s.planHold=false end
 elseif not s or now>=s.untilTime then b._defenceBaseHold=nil;return nil end
 local high=Inside(b,b:GetLocation(),450)
 if high then
  s.wasHigh=true
  -- Some native map/API combinations report false even at this hero's real,
  -- occupied ground position. Preserve that observed footing, never invent
  -- a passable point or relax spell/blink destination validation globally.
  local here=b:GetLocation();local floor=home:GetLocation().z or 0
  if GetTower then for _,id in ipairs({TOWER_TOP_3,TOWER_MID_3,TOWER_BOT_3})do if id then local u=GetTower(b:GetTeam(),id);if V(u)then floor=math.max(floor,u:GetLocation().z or 0)end end end end
  s.flatBase=here.z and here.z>=floor-8
  if (not s.footing or Inside(b,here,0)or D(here,s.footing)<65)and here.z and here.z>=floor-8 and IsLocationPassable and not IsLocationPassable(here)then
   s.footing=here;s.footingAt=now;s.footingFloor=floor
  end
 end
 return s.wasHigh and s or nil
end
local HOLD_FOOTING=12
local function ObservedFooting(b,s,here)
 if not s or not s.footing or DotaTime()>=s.untilTime or DotaTime()-(s.footingAt or -999)>=HOLD_FOOTING
  or D(here,s.footing)>=2400 or not Inside(b,s.footing)or s.footing.z<(s.footingFloor or 0)-8 then return nil end
 for _,t in ipairs(b.GetNearbyTowers and b:GetNearbyTowers(1600,true)or{})do
  if V(t)then local radius=t:GetAttackRange()+100
   if D(s.footing,t:GetLocation())<radius and D(s.footing,t:GetLocation())<D(here,t:GetLocation())+40 then return nil end
  end
 end
 return s.footing
end
-- A proven stalled recovery already occupies valid base ground. Keep that
-- exact footing during the SAME existing siege deadline, so a repeated old
-- outward walk is clamped there without reacquiring the recovery executor.
local function SettledHere(b,s)
 local p=s and s.settledFooting;local here=b:GetLocation()
 if p and DotaTime()<s.untilTime and s.flatBase and D(here,p)<=65
  and Inside(b,here,0)and DestinationSafe(b,here)then
  -- Follow only continuously observed small safe steps; a jump or leaving base still invalidates.
  s.settledFooting=Vector(here.x,here.y,here.z);return here end
 if s then s.settledFooting=nil end
end
-- An ordinarily reached safe hold is just as real as a stalled occupied hold.
-- Remember actual footing without issuing an order; subsequent rejected outside
-- chases clamp here instead of recruiting another 220-unit inward recovery.
local function AcceptFooting(b,s)
 local here=b:GetLocation()
 if s and s.flatBase and Inside(b,here,0)and DestinationSafe(b,here)then
  s.settledFooting=Vector(here.x,here.y,here.z)
 end
end
local function HoldPoint(b,home,s)
 local settled=SettledHere(b,s);if settled then return settled end
 local here=b:GetLocation();local anchor=home:GetLocation()
 if s and s.point==s.footing then local p=ObservedFooting(b,s,here);if p then return p end end
 -- Recovery destinations are strictly behind the structure outline. The
 -- wider acquisition margin includes the ramp and must not choose its floor.
 if s and s.point and D(here,s.point)<2400 and Inside(b,s.point,0)and DestinationSafe(b,s.point)then return s.point end
 local best,score
 local function Pick(p,route)
  if Inside(b,p,0)and(route and DestinationSafe(b,p)or not route and Safe(b,p))then
   local cost=D(here,p)+D(p,anchor)*.05
   if not score or cost<score then best,score=p,cost end
  end
 end
 for _,offset in ipairs({0,.5,-.5,1,-1})do
  local dx,dy=anchor.x-here.x,anchor.y-here.y;local n=math.max(1,D(here,anchor))
  for _,step in ipairs({220,400,650})do
   Pick(Vector(here.x+(dx*math.cos(offset)-dy*math.sin(offset))/n*step,here.y+(dx*math.sin(offset)+dy*math.cos(offset))/n*step,here.z),false)
  end
 end
 if not best then
  local structures={home}
  if GetTower then for _,id in ipairs({TOWER_TOP_3,TOWER_MID_3,TOWER_BOT_3,TOWER_BASE_1,TOWER_BASE_2})do if id then local u=GetTower(b:GetTeam(),id);if V(u)then structures[#structures+1]=u end end end end
  if GetBarracks then for id=0,5 do local u=GetBarracks(b:GetTeam(),id);if V(u)then structures[#structures+1]=u end end end
  for _,u in ipairs(structures)do
   local q=u:GetLocation();local dx,dy=anchor.x-q.x,anchor.y-q.y;local n=math.max(1,D(q,anchor))
   if n<=1 then dx,dy=here.x-q.x,here.y-q.y;n=math.max(1,D(here,q))end
   if n>1 then for _,angle in ipairs({0,.5,-.5,1,-1})do for _,step in ipairs({220,400})do
    Pick(Vector(q.x+(dx*math.cos(angle)-dy*math.sin(angle))/n*step,q.y+(dx*math.sin(angle)+dy*math.cos(angle))/n*step,q.z),true)
   end end end
  end
 end
 if not best then best=ObservedFooting(b,s,here)end
 if best and s then s.point=best end
 return best
end
-- Native navigation can stop 67--100 units short of a valid local hold.
-- Accept that final movement tolerance only on observed flat base ground;
-- retain the tighter threshold on slopes and preserve fresh chase guards.
local function Arrived(b,s,point)
 local distance=D(b:GetLocation(),point)
 return distance<=65 or distance<=128 and s.flatBase and Inside(b,b:GetLocation())
end
-- A recovery goal may be unreachable because the native navigator stops at a
-- unit/structure collision. Yield only a stalled, safe in-base recovery;
-- fresh departures and lower-ground returns are checked first by Recovery.
local function StalledInside(b,s)
 local point=s.point;local here=b:GetLocation();local now=DotaTime()
 local action=b:GetCurrentActionType()
 local move=BOT_ACTION_TYPE_MOVE_TO and action==BOT_ACTION_TYPE_MOVE_TO
  or BOT_ACTION_TYPE_MOVE_TO_DIRECTLY and action==BOT_ACTION_TYPE_MOVE_TO_DIRECTLY
  or BOT_ACTION_TYPE_IDLE and action==BOT_ACTION_TYPE_IDLE
 if not point or not s.blockedAt or not s.flatBase or not Inside(b,here)
  or not move or not DestinationSafe(b,here)
  or b:IsStunned()or b:IsRooted()or b:IsHexed()then
  s.stallAt=nil;s.stallLoc=nil;s.stallPoint=nil;return false
 end
 if not s.stallAt or not s.stallLoc or not s.stallPoint or D(point,s.stallPoint)>40 or D(here,s.stallLoc)>16 then
  s.stallAt=now;s.stallLoc=Vector(here.x,here.y,here.z);s.stallPoint=point;return false
 end
 return now-s.stallAt>=1.2
end
local function WalkingOut(b,s)
 local now=DotaTime();local p=b:GetLocation();local a=b:GetCurrentActionType()
 local walking=BOT_ACTION_TYPE_MOVE_TO and a==BOT_ACTION_TYPE_MOVE_TO or BOT_ACTION_TYPE_MOVE_TO_DIRECTLY and a==BOT_ACTION_TYPE_MOVE_TO_DIRECTLY or BOT_ACTION_TYPE_ATTACK and a==BOT_ACTION_TYPE_ATTACK or BOT_ACTION_TYPE_ATTACKMOVE and a==BOT_ACTION_TYPE_ATTACKMOVE
 if not walking then s.walkOut=nil end
 if not s.sampleAt or now-s.sampleAt>=.08 then
  s.walkOut=nil
  if walking and s.sample and s.sampleAt then
   local dt=now-s.sampleAt;local dx,dy=p.x-s.sample.x,p.y-s.sample.y;local speed=math.sqrt(dx*dx+dy*dy)/math.max(.001,dt)
   if dt<=.5 and speed>75 and speed<=800 and Inside(b,p)then
    local future=Vector(p.x+dx/dt*.4,p.y+dy/dt*.4,p.z)
    s.walkOut=not Inside(b,future,0)
   end
  end
  s.sample=Vector(p.x,p.y,p.z);s.sampleAt=now
 end
 return s.walkOut
end

function X.Goal(b,action,target)
 if b~=GetBot()or not V(b)or b:IsIllusion()or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()or b:IsStunned()or b:IsRooted()
  or b._defenceOwnOrder or HazardOwns(b)or not(action:find('Move',1,true)or action:find('AttackUnit',1,true))then return nil end
 local home=GetAncient(b:GetTeam());if not V(home)or not InScope(b,home)then return nil end
 local kind=type(target);if kind~='table'and kind~='userdata'then return nil end
 local goal=target.x and target or target.IsNull and not target:IsNull()and target:GetLocation();if not goal then return nil end
 if not target.x and target:GetTeam()==b:GetTeam()then return nil end
 if target.x and D(b:GetLocation(),goal)<35 then return nil end
 local siege=Siege(b,home)
 local guard=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 if siege and action:find('AttackUnit',1,true)and b._guardClearOwnOrder
  and guard.ClearApproach and guard.ClearApproach(b,target)then return nil end
 local lowerGoal=not Inside(b,goal)
 local here=b:GetLocation();local from=D(here,home:GetLocation());local to=D(goal,home:GetLocation())
 -- During an actual local siege, a short step below the ramp is still a departure.
 -- Reachable attacks remain legal; the per-frame check stops their later chase.
 local reachable=not target.x and D(here,goal)<=b:GetAttackRange()+50
 local survival=b:GetActiveMode()==BOT_MODE_RETREAT or b:GetHealth()/math.max(1,b:GetMaxHealth())<.3
 if siege and not survival and not reachable and (lowerGoal or to>3400 and to>from)then
  local settled=SettledHere(b,siege)
  if settled then
   if DotaTime()>=(b._defenceClampLog or -1)then
    b._defenceClampLog=DotaTime()+3
    print(string.format('[DEFENCE_BOUNDARY] t=%.3f pid=%d phase=settled_footing_clamp action=%s from=%.0f to=%.0f',DotaTime(),b:GetPlayerID(),action,from,to))
   end
   siege.blockedAt=nil;siege.recoverUntil=nil;siege.point=nil;siege.stopped=false
   return settled
  end
  local point=HoldPoint(b,home,siege)
  if point then
   siege.blockedAt=DotaTime();siege.recoverUntil=DotaTime()+1.2
   if DotaTime()>=(b._defenceBoundaryLog or -1)then
    b._defenceBoundaryLog=DotaTime()+3
    print(string.format('[DEFENCE_BOUNDARY] t=%.3f pid=%d phase=base_siege_hold action=%s from=%.0f to=%.0f',DotaTime(),b:GetPlayerID(),action,from,to))
   end
   return point
  end
 end
 -- The active-siege policy already decided this order; the old radial fallback must not pull an in-base defender backwards.
 if siege then return nil end
 if not target.x and not target:IsHero()then return nil end
 local enemies,unique={},{}
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not e:IsIllusion()and not unique[e:GetPlayerID()]then unique[e:GetPlayerID()]=true;enemies[#enemies+1]=e end
 end
 local dead=0;for _,id in ipairs(GetTeamPlayers(b:GetTeam()))do if not IsHeroAlive(id)then dead=dead+1 end end

 local lower=not Inside(b,goal)
 local G=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 local crisis=G.HasActiveThreat(b)and not G.AllowSurplusExit(b)
 local friends=1;local seen={[b:GetPlayerID()]=true}
 for _,a in ipairs(b:GetNearbyHeroes(1400,false,BOT_MODE_NONE)or{})do
  if V(a)and a:IsHero()and not a:IsIllusion()and not seen[a:GetPlayerID()]and a:GetHealth()/math.max(1,a:GetMaxHealth())>.4
   and not a:HasModifier('modifier_teleporting')and not a:IsInvulnerable()then friends=friends+1;seen[a:GetPlayerID()]=true end
 end
 local losing=#enemies>=2 and(#enemies>friends or dead>=3)
 local leaving=to>from+120 and(lower or to>=2700)
 if not(losing and leaving or crisis and to>3400 and to>from+120)then return nil end
 -- Never wait for numbers while the Ancient is immediately being destroyed.
 if home:GetHealth()/math.max(1,home:GetMaxHealth())<.25 then
  for _,e in ipairs(enemies)do if e:GetAttackTarget()==home then return nil end end
 end
 local here=b:GetLocation();local anchor=home:GetLocation();local best,score
 for _,offset in ipairs({0,.5,-.5,1,-1})do
  local dx,dy=anchor.x-here.x,anchor.y-here.y;local n=math.max(1,from)
  local p=Vector(here.x+(dx*math.cos(offset)-dy*math.sin(offset))/n*300,here.y+(dx*math.sin(offset)+dy*math.cos(offset))/n*300,here.z)
  if require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,p)then
   local risk=0;for _,e in ipairs(enemies)do risk=risk+math.max(0,e:GetAttackRange()+200-D(p,e:GetLocation()))end
   local cost=risk+D(p,anchor)*.1;if not score or cost<score then best,score=p,cost end
  end
 end
 if best and DotaTime()>=(b._defenceBoundaryLog or -1)then b._defenceBoundaryLog=DotaTime()+3;print('[DEFENCE_BOUNDARY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=hold_reinforcements own='..friends..' enemy='..#enemies)end
 return best
end
-- Native/default modes can retain an old attack without issuing a new Lua order.
-- Cancel only an out-of-range lower-ground chase or a brief return already begun.
-- An accepted hold on the wrong side of base is not useful defence work.
-- Reuse this same boundary owner and the existing fresh siege anchor; no TP,
-- new task/deadline, enemy chase or lower-ground destination is introduced.
local function SiegeRejoin(b,s,guard,home)
 if b._counterTask or b._guardTravel or b._guardReturnLeg or b._laneReturnTP
  or not(s.settledFooting or s.rejoinBuilding)or not s.flatBase
  or b:GetHealth()/math.max(1,b:GetMaxHealth())<.45 or not Inside(b,b:GetLocation(),0)
  or not guard.ExistingSiegeAnchor then return nil end
 local building=guard.ExistingSiegeAnchor(b)
 if not V(building)or building:GetTeam()~=b:GetTeam()then s.rejoinBuilding=nil;return nil end
 local here,anchor=b:GetLocation(),building:GetLocation()
 if D(here,anchor)<=1200 then s.rejoinBuilding=nil;return nil end
 local homePoint=home:GetLocation();local n=math.max(1,D(anchor,homePoint))
 local goal=Vector(anchor.x+(homePoint.x-anchor.x)/n*380,anchor.y+(homePoint.y-anchor.y)/n*380,here.z)
 local remaining=D(here,goal);if remaining<=200 then s.rejoinBuilding=nil;return nil end
 local dx,dy=(goal.x-here.x)/remaining,(goal.y-here.y)/remaining
 local best,cost
 for _,angle in ipairs({0,.45,-.45,.9,-.9})do
  local distance=math.min(350,remaining)
  local q=Vector(here.x+(dx*math.cos(angle)-dy*math.sin(angle))*distance,here.y+(dx*math.sin(angle)+dy*math.cos(angle))*distance,here.z)
  local left=D(q,goal)
  if left<remaining-100 and Inside(b,q,0)and Safe(b,q)and(not cost or left<cost)then best,cost=q,left end
 end
 if not best then s.rejoinBuilding=nil;return nil end
 s.rejoinBuilding=building;s.point=best;s.stopped=false
 if DotaTime()>=(b._defenceRejoinLog or -1)then
  b._defenceRejoinLog=DotaTime()+1
  print('[DEFENCE_BOUNDARY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=same_siege_rejoin target='..building:GetUnitName()..' remaining='..D(here,anchor)..' same_existing_deadline='..s.untilTime)
 end
 return best
end
local function Recovery(b,planning)
 if b~=GetBot()or not V(b)or b:IsIllusion()then return nil end
 local guard=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 local returning=guard.ReturnActive and guard.ReturnActive(b)
 if returning then
  -- A stale short boundary stop must not pin a selected defender at the fountain.
  local s=b._defenceBaseHold
  if s then s.blockedAt=nil;s.recoverUntil=nil;s.stopped=false end
  return returning.building:GetLocation(),returning,'selected_return'
 end
 local home=GetAncient(b:GetTeam());if not V(home)or not InScope(b,home)then return nil end
 -- Observe arrival even while an existing cast/queue owns actions. No action
 -- below is allowed until those protections end.
 local s=Siege(b,home)
 if not s or HazardOwns(b)or b:IsInvulnerable()or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()
  or not planning and(b:IsStunned()or b:IsRooted()or b:IsHexed())or b:NumQueuedActions()>0
  or BOT_ACTION_TYPE_DELAY and b:GetCurrentActionType()==BOT_ACTION_TYPE_DELAY
  or b:HasModifier('modifier_bloodseeker_rupture')or DotaTime()<(b._ohaAbilityOrderAt or -999)+.35
  or b:GetActiveMode()==BOT_MODE_RETREAT or b:GetHealth()/math.max(1,b:GetMaxHealth())<.3 then return nil end
 -- Give the selected, revalidated building-attacker clear one executor.
 -- A new hero threat, hazard or stale/dead target restores this boundary immediately.
 if guard.ClearApproach and guard.ClearApproach(b)then return nil end
 -- Refresh an already accepted footing during ordinary in-base movement.
 -- Existing cast/queue/hazard protections above still own their whole tick.
 if s.settledFooting then SettledHere(b,s)end
 local target=b:GetAttackTarget();local point
 -- A newly visible enemy inside base releases the local stop even beyond
 -- attack range. Cancel a retained outside chase before yielding; otherwise
 -- C++ can continue that old order while the in-base enemy is ignored.
 local inbase=false
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not e:IsIllusion()and e:GetTeam()~=b:GetTeam()then
   if Inside(b,e:GetLocation())then inbase=true
   elseif Inside(b,b:GetLocation())and D(b:GetLocation(),e:GetLocation())<=b:GetAttackRange()+80 then
    s.recoverUntil=nil;return nil
   end
  end
 end
 if inbase then
  if V(target)and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()and Inside(b,target:GetLocation())then s.blockedAt=nil;s.recoverUntil=nil;return nil end
  if not Inside(b,b:GetLocation())and s.wasHigh then local back=HoldPoint(b,home,s);if back then return back,s end end
  local outside=V(target)and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()
   and not Inside(b,target:GetLocation())and D(b:GetLocation(),target:GetLocation())>b:GetAttackRange()+80
  if not V(target)and(BOT_ACTION_TYPE_ATTACK and b:GetCurrentActionType()==BOT_ACTION_TYPE_ATTACK
   or BOT_ACTION_TYPE_ATTACKMOVE and b:GetCurrentActionType()==BOT_ACTION_TYPE_ATTACKMOVE)then
   for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
    if V(e)and e:CanBeSeen()and not e:IsIllusion()and e:GetTeam()~=b:GetTeam()
     and not Inside(b,e:GetLocation())and D(b:GetLocation(),e:GetLocation())>b:GetAttackRange()+80 then outside=true;break end
   end
  end
  outside=outside or WalkingOut(b,s)
  s.blockedAt=nil;s.recoverUntil=nil;s.stopped=false
  if outside then return b:GetLocation(),s,'combat_handoff' end
  return nil
 end
 -- A real in-base creep/summon is useful defence work. Release the same
 -- executor to native combat, after cancelling a retained outward chase.
 if V(target)and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()and not target:IsInvulnerable()
  and not(target.IsAttackImmune and target:IsAttackImmune())and Inside(b,target:GetLocation())then
  s.blockedAt=nil;s.recoverUntil=nil;return nil
 end
 for _,c in ipairs(b.GetNearbyCreeps and b:GetNearbyCreeps(1400,true)or{})do
  if V(c)and c:CanBeSeen()and not c:IsInvulnerable()and not(c.IsAttackImmune and c:IsAttackImmune())
   and c:GetTeam()~=b:GetTeam()and Inside(b,c:GetLocation())then
   local outside=V(target)and not Inside(b,target:GetLocation())or WalkingOut(b,s)
   s.blockedAt=nil;s.recoverUntil=nil;s.stopped=false
   if outside then return b:GetLocation(),s,'combat_handoff' end
   return nil
  end
 end
 -- The original active defence deadline also forbids a non-combat farm/walk
 -- departure. Keep one accepted footing until that SAME deadline clears;
 -- otherwise yielding every arrival lets native movement restart each frame.
 local rejoin=SiegeRejoin(b,s,guard,home)
 if rejoin then return rejoin,s,'same_siege_rejoin'end
 local accepted=SettledHere(b,s)
 if accepted and s.planHold then
  s.point=accepted;s.blockedAt=DotaTime()
  return accepted,s,'settled_watch'
 end
 -- A reached safe footing must retain the existing local executor while
 -- an unreachable visible outside enemy would restart C++ chase each frame.
 -- In-base combat, ranged attacks, skills, survival and hazards already yielded
 -- above; quiet/ended guard deadlines clear Siege before this branch.
 local settled=SettledHere(b,s)
 if settled then
  for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if V(e)and e:CanBeSeen()and not e:IsIllusion()and e:GetTeam()~=b:GetTeam()
    and not Inside(b,e:GetLocation())and D(b:GetLocation(),e:GetLocation())>b:GetAttackRange()+80 then
    s.point=settled;s.blockedAt=DotaTime()
    return settled,s,'settled_watch'
   end
  end
 end
 -- Acquire the local executor at an already occupied flat ramp lip while
 -- the actual siege is active, before C++ resumes an old outside attack.
 -- Desire may be prepared under stun; Think still never acts under control.
 if s.planHold and s.flatBase and Inside(b,b:GetLocation())and not Inside(b,b:GetLocation(),0)then
  for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if V(e)and e:CanBeSeen()and not e:IsIllusion()and e:GetTeam()~=b:GetTeam()and not Inside(b,e:GetLocation())
    and D(b:GetLocation(),e:GetLocation())>b:GetAttackRange()+80 then
    point=HoldPoint(b,home,s);if point then s.blockedAt=DotaTime()end;break
   end
  end
 end
 if V(target)and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()
  and D(b:GetLocation(),target:GetLocation())>b:GetAttackRange()+80 then
  point=X.Goal(b,'Action_AttackUnit',target)
 end
 if V(target)and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()and Inside(b,target:GetLocation())then return nil end
 local lower=not Inside(b,b:GetLocation())
 -- Native attacks retain an out-of-range chase without a Lua target/order.
 -- An attack action plus a visible unreachable outside hero is enough to
 -- stop that departure before waiting for a physical fall down the ramp.
 local action=b:GetCurrentActionType()
 if not point and not V(target)and not lower and(BOT_ACTION_TYPE_ATTACK and action==BOT_ACTION_TYPE_ATTACK or BOT_ACTION_TYPE_ATTACKMOVE and action==BOT_ACTION_TYPE_ATTACKMOVE)then
  for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if V(e)and e:CanBeSeen()and not e:IsIllusion()and e:GetTeam()~=b:GetTeam()and not Inside(b,e:GetLocation())
    and D(b:GetLocation(),e:GetLocation())>b:GetAttackRange()+80 then
    point=HoldPoint(b,home,s);if point then s.blockedAt=DotaTime()end;break
   end
  end
 end
 if not point and WalkingOut(b,s)then point=HoldPoint(b,home,s);if point then s.blockedAt=DotaTime()end end
 if not point and lower and s.wasHigh then point=HoldPoint(b,home,s);if point then s.blockedAt=DotaTime();s.recoverUntil=DotaTime()+1.2 end end
 -- No new chase/exit above owns this tick. Do not let an unreachable
 -- old recovery point consume the entire siege deadline.
 if not point and StalledInside(b,s)then
  local waited=DotaTime()-s.stallAt;local gap=D(b:GetLocation(),s.point)
  local here=b:GetLocation();s.settledFooting=Vector(here.x,here.y,here.z)
  s.blockedAt=nil;s.recoverUntil=nil;s.point=nil;s.stopped=false
  s.stallAt=nil;s.stallLoc=nil;s.stallPoint=nil
  print('[DEFENCE_BOUNDARY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=stalled_recovery_handoff waited='..waited..' gap='..gap)
  return nil
 end
 -- A settled recovery must yield the original defence executor. Fresh
 -- outside chases above retain their boundary stop and all safety guards.
 if not point and s.stopped and s.point and Arrived(b,s,s.point) then
  AcceptFooting(b,s)
  s.blockedAt=nil;s.recoverUntil=nil;s.point=nil;s.stopped=false
  if DotaTime()>=(b._defenceSettledLog or -1)then
   b._defenceSettledLog=DotaTime()+1
   print('[DEFENCE_BOUNDARY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=settled_hold_handoff')
  end
  return nil
 end
 if not point and s.blockedAt and s.point and DotaTime()<s.untilTime then point=HoldPoint(b,home,s)end
 if not point and s.recoverUntil and DotaTime()<s.recoverUntil then point=HoldPoint(b,home,s)end
 if not point then return nil end
 return point,s
end
function X.GetDesire(b)
 local point=Recovery(b,true)
 -- Bounded local action execution via the existing engine-supported mode.
 -- No new recall, target selection, field task, or attack/Gank schedule.
 return point and 1.02 or 0
end
function X.Think(b)
 local point,s,kind=Recovery(b);if not point then return false end
 if kind=='selected_return'then return require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').ThinkActive(b,true) end
 if kind=='combat_handoff'then
  b._defenceOwnOrder=true;b:Action_ClearActions(false);b._defenceOwnOrder=nil
  if DotaTime()>=(b._defenceHandoffLog or -1)then
   b._defenceHandoffLog=DotaTime()+1
   print(string.format('[DEFENCE_BOUNDARY] t=%.3f pid=%d phase=release_to_inbase_combat',DotaTime(),b:GetPlayerID()))
  end
  return true
 end
 if b:GetActiveMode()==BOT_MODE_TEAM_ROAM and DotaTime()>=(b._defenceEngineLog or -1)then
  b._defenceEngineLog=DotaTime()+1
  print(string.format('[DEFENCE_BOUNDARY] t=%.3f pid=%d phase=engine_recovery x=%.0f y=%.0f',DotaTime(),b:GetPlayerID(),b:GetLocation().x,b:GetLocation().y))
 end
 local action=b:GetCurrentActionType()
 local moving=BOT_ACTION_TYPE_MOVE_TO and action==BOT_ACTION_TYPE_MOVE_TO or BOT_ACTION_TYPE_MOVE_TO_DIRECTLY and action==BOT_ACTION_TYPE_MOVE_TO_DIRECTLY
  or BOT_ACTION_TYPE_ATTACK and action==BOT_ACTION_TYPE_ATTACK or BOT_ACTION_TYPE_ATTACKMOVE and action==BOT_ACTION_TYPE_ATTACKMOVE
 -- A new native attack may arrive AFTER the previous stop in the same frame.
 -- Do not let the movement throttle grant that new chase another .45 seconds.
 local freshChase=s.stopped and moving
 if DotaTime()>=(s.nextOrder or -1)or freshChase then
  s.nextOrder=DotaTime()+.45;b._defenceOwnOrder=true
  if Arrived(b,s,point) then
   AcceptFooting(b,s)
   if not BOT_ACTION_TYPE_IDLE or b:GetCurrentActionType()~=BOT_ACTION_TYPE_IDLE then b:Action_ClearActions(false)end
   s.stopped=true
  else s.stopped=false;b:Action_MoveToLocation(point)end
  b._defenceOwnOrder=nil
 end
 return true
end

return X
