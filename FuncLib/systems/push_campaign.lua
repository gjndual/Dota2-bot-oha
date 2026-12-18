-- A bounded team rally starts a push without requiring a group to exist first.

local X={revision=25};local teams={};local activity={}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')

local function V(u)return u and not u:IsNull()and u:IsAlive()end

local function Point(p)return p and type(p.x)=='number'and type(p.y)=='number'end
local function D(a,b)if not Point(a)or not Point(b)then return math.huge end;local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end

local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end

local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end

-- A suspended visit is an intention, not an action owner.  In particular,
-- outpost deliberately yields to formed pushes; refusing that yield here
-- would make the two tasks wait for each other forever.
local function RoshanCohort(b)
 local w=b._roshanWindow
 return w and not w.finished and DotaTime()<w.deadline and w.members and w.members[b:GetPlayerID()]
  and V(w.target)and w.target:CanBeSeen()or false
end

local function ResourceOwner(b)
 if RoshanCohort(b)then return true end
 if b._watcherPass and DotaTime()<(b._watcherPass.deadline or -1)then return true end
 local now=DotaTime()
 if b:GetActiveMode()==BOT_MODE_ROSHAN and now>=(b._roshRestUntil or-1)then return true end
 local t=b._tormentorWindow
 if t and not t.finished and now<(t.deadline or-1)and t.members and t.members[b:GetPlayerID()]and(t.phase=='scout'and b._tormentorExecutorPlan==t or V(t.target)and t.target:CanBeSeen())then return true end
 local g=b._skirmishWindow
 if g and not g.finished and now<(g.deadline or-1)and g.members and g.members[b:GetPlayerID()]and V(g.target)and g.target:CanBeSeen()then return true end
 local pull=b._lanePull;if pull and now<(pull.deadline or -1)then return true end
 local stack=b._campStack;if stack and now<(stack.spawn or-999)+2 then return true end
 if (b._earlyLotus and b._earlyLotus.active)or(b._wisdomOnce and b._wisdomOnce.active)then return true end
 local s=b._outpostTask
 if not s or not s.active then return false end
 if not s.casting and not(s.workRunning and b:GetActiveMode()==BOT_MODE_OUTPOST)then return false end
 if not s.casting and not s.workRunning and(s.phase=='pause_push'or s.phase=='pause_formed_push'
  or s.phase=='planning_original_AI'and not s.issued)then return false end
 return true
end

local function LocalBossCohort(b,p)
 if not p or not V(p.target)or not Point(b:GetLocation())or D(b:GetLocation(),p.target:GetLocation())<3000
  or b:WasRecentlyDamagedByAnyHero(3)or type(UNIT_LIST_NEUTRAL_CREEPS)~='number'then return false end
 local now=DotaTime();local old=b._localBossCohort
 if old and now>=old.at and now-old.at<.5 and old.target==p.target and D(old.loc,b:GetLocation())<200 then return old.value end
 local cache={at=now,target=p.target,loc=b:GetLocation(),value=false};b._localBossCohort=cache
 for _,u in ipairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS)or{})do
  if V(u)and u:CanBeSeen()and u:GetUnitName()=='npc_dota_miniboss'and D(b:GetLocation(),u:GetLocation())<=900 then
   local count=0
   for i=1,5 do local a=GetTeamMember(i)
    if Body(a)and a:IsBot()and HP(a)>=.65 and not a:IsChanneling()and not a:IsUsingAbility()and not a:IsCastingAbility()
     and not a:WasRecentlyDamagedByAnyHero(3)and D(a:GetLocation(),u:GetLocation())<=900 then
     local t=a:GetAttackTarget()
     if not V(t)or not(t:IsBuilding()or t:IsHero())then count=count+1 end
    end
   end
   if count>=3 then cache.value=true;return true end
  end
 end
 return false
end
function X.HasCommitment(b)
 if RoshanCohort(b)then return false end
 local p=teams[b:GetTeam()];local now=DotaTime()
 if LocalBossCohort(b,p)then return false end
 if p and not p.opportunity and not p.assembled and p.departAt and now<(p.departAt[b:GetPlayerID()]or -1)then return false end
 if not(p and V(p.target)and not p.paused and now<(p.untilTime or-1)and now-(p.checked or-999)<1 and p.members and p.members[b:GetPlayerID()])then return false end
 -- A paper invitation is not yet action ownership. Preserve a selected native
 -- push mode or a recent execution receipt for this exact objective only.
 local mode=b:GetActiveMode();local lane=mode==BOT_MODE_PUSH_TOWER_TOP and LANE_TOP or mode==BOT_MODE_PUSH_TOWER_MID and LANE_MID or mode==BOT_MODE_PUSH_TOWER_BOT and LANE_BOT
 local e=b._pushExecution
 return lane==p.lane or e and e.target==p.target and e.lane==p.lane and now<e.untilTime or false
end

-- A surplus support may finish a very short local capture; required push bodies remain intact.
function X.CaptureSurplus(b,point)
 local p=teams[b:GetTeam()]
 if not p or not V(p.target)or p.wipe or p.opportunity or p.tier>=3 or not p.members[b:GetPlayerID()]or D(b:GetLocation(),point)>700 or HP(b)<.65 then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/role').GetPosition(b)<=3 then return false end
 local target=b:GetAttackTarget();if V(target)and(target:IsHero()or target:IsBuilding())then return false end
 local rows={};for i=1,5 do local u=GetTeamMember(i)
  if u~=b and Body(u)and p.members[u:GetPlayerID()]and HP(u)>=.6 and not ResourceOwner(u)and not u:IsStunned()and not u:IsChanneling()and not u:WasRecentlyDamagedByAnyHero(3)then rows[#rows+1]=u end
 end
 for _,anchor in ipairs(rows)do local n=0;for _,u in ipairs(rows)do if D(u:GetLocation(),anchor:GetLocation())<=1400 then n=n+1 end end;if n>=p.required then return true end end
 return false
end
-- A dispatched approach must show actual displacement, not just repeated move requests.
function X.ApproachProgress(p,id,now,here,goal)
 p.approaches=p.approaches or{};local a=p.approaches[id]
 if not a or now<a.at or D(a.goal,goal)>300 then p.approaches[id]={at=now,here=here,goal=goal};return true end
 if D(a.here,here)>=100 or D(here,goal)<D(a.here,goal)-80 then a.at=now;a.here=here;return true end
 return now-a.at<4
end
function X.ReleaseApproach(p,id)
 p.members[id]=nil
 local n=0;for _ in pairs(p.members)do n=n+1 end
 return n>=(p.required or 3),n
end
local function Busy(b)

 if Body(b)and b._objectiveReturn then require(GetScriptDirectory()..'/FuncLib/systems/objective_regroup').CompleteReceipt(b)end

 return not Body(b)or b:IsInvulnerable()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()

  or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:NumQueuedActions()>0 or HP(b)<.55 or DotaTime()<(b._pushApproachRest or-1)

  or b._skirmishWindow and not b._skirmishWindow.finished and DotaTime()<b._skirmishWindow.deadline
  or b:HasModifier('modifier_smoke_of_deceit')or b:HasModifier('modifier_teleporting')or b:HasModifier('modifier_bloodseeker_rupture')

  -- Only the already-started short ward transaction yields macro movement.
  -- Expired telemetry never reserves a hero or extends a passing visit.
  or b._cliffPending and DotaTime()<(b._cliffPending.at or -999)+1.4
  or b._wardRoutePending and DotaTime()<(b._wardRoutePending.at or -999)+1.5
  or b._cliffAttack and DotaTime()<(b._cliffAttack.deadline or -1)
  or ResourceOwner(b)

  or (b._opportunity and DotaTime()<(b._opportunity.deadline or -1))or (b._footBounty and DotaTime()<(b._footBounty.untilTime or -1))

  or (b._objectiveReturn and DotaTime()<(b._objectiveReturn.untilTime or -1))

  or b._guardTravel or b._guardBaseArea or b._counterTask or b._enigmaCombo or b._invokerPlan

  or b._escapeHandoff and DotaTime()<(b._escapeHandoff.untilTime or -1)

  or b._battleExit and DotaTime()<(b._battleExit.untilTime or -1)
  or DotaTime()<(b._combatTPUntil or -1)

end

-- Select a real passable lane rally before committing to a lane. Straight
-- tower-to-Ancient geometry can land in trees; rejecting that point must not
-- discard another legal lane or an already occupied safe rendezvous.
local function ThreatFits(s,o,count)
 if o.danger<count then return true end
 -- A full healthy cohort with a material equipment edge may contest equal
 -- visible defenders. Do not treat a bare numerical tie as an absolute veto.
 return o.danger==count and count>=4 and(s.aegis or s.worth>=1.2*math.max(1,s.enemyWorth))
end
local function Required(s,tier,opportunity)
 local profile=s.profile
 if s.wipe and s.wipe.active then return math.min(3,math.max(2,s.alive))end
 if opportunity then return 3 end
 if tier>=3 then return profile.innerRequired end
 if s.now>=(profile.siegeFrom or math.huge)then return math.min(4,math.max(3,s.alive))end
 return profile.outerRequired
end
local function Maximum(s,tier)
 if s.now>=(s.profile.siegeFrom or math.huge)then return 5 end
 return tier>=4 and s.profile.endgameMax or(tier<3 and s.profile.outerMax or s.profile.innerMax)
end
local function RallyPoint(s,o)
 -- A victorious local cohort must not walk away from a reachable tower merely
 -- to touch a rendezvous 1500 units behind it. Distant/scattered members still
 -- use the ordinary safe rally and travel budget below.
 if s.wipe and s.wipe.active then
  local need=math.min(3,math.max(2,s.alive or 5));local best,score
  for _,anchor in ipairs(s.ready or{})do
   if Point(anchor.loc)and D(anchor.loc,o.loc)<=1800 and(not IsLocationPassable or IsLocationPassable(anchor.loc))then
    local count,core=0,false
    for _,a in ipairs(s.ready)do if D(a.loc,anchor.loc)<=1200 and D(a.loc,o.loc)<=2000 then count=count+1;core=core or a.core end end
    if count>=need and core then local cost=D(anchor.loc,o.loc);if not score or cost<score then best,score=anchor.loc,cost end end
   end
  end
  if best then return best end
 end
 if o.opportunity then
  local p=o.opportunity.point
  return Point(p)and(not IsLocationPassable or IsLocationPassable(p))and p or nil
 end
 local wanted=o.front;local toward=D(o.loc,s.home)
 if D(wanted,s.home)>toward-1300 then
  wanted=Vector(o.loc.x+(s.home.x-o.loc.x)*1500/math.max(1,toward),o.loc.y+(s.home.y-o.loc.y)*1500/math.max(1,toward),o.loc.z)
 end
 local points={wanted,o.front,o.fallback}
 for _,p in ipairs(o.rallyCandidates or{})do points[#points+1]=p end
 for _,a in ipairs(s.ready)do
  local d=D(a.loc,o.loc)
  if d>=1250 and d<=3500 and D(a.loc,o.front)<=1800 then points[#points+1]=a.loc end
 end
 local best,score
 for _,p in ipairs(points)do
  if Point(p)and D(p,o.loc)>=1250 and D(p,o.loc)<=3500 and D(p,s.home)<toward
   and(not IsLocationPassable or IsLocationPassable(p))then
   local cost=D(p,wanted)
   if not score or cost<score then best,score=p,cost end
  end
 end
 if best then return best end
 -- A wave stalled on our half must not prohibit organising a team. Stage on
 -- the actual lane first, then advance together instead of demanding that all
 -- legal rendezvous points already lie1250..3500 from the enemy tower.
 for _,p in ipairs(points)do
  if Point(p)and D(p,o.loc)>=1250 and D(p,s.home)<toward
   and D(p,s.home)>1800 and(not IsLocationPassable or IsLocationPassable(p))then
   local cost=D(p,o.front)
   if not score or cost<score then best,score=p,cost end
  end
 end
 return best
end
X.FindRallyPoint=RallyPoint

-- Delay only a near member's admission, not the distant members' travel.
-- Until departure the native economic/combat/resource owners remain free.
-- Existing assembled/highground opportunities never wait for this schedule.
function X.Departures(ready,members,point,now,profile)
 local eta,maxEta={},0
 for _,a in ipairs(ready or{})do if members[a.id]then
  eta[a.id]=D(a.loc,point)*1.25/math.max(200,a.speed or 300);maxEta=math.max(maxEta,eta[a.id])
 end end
 local result={};local slack=profile.id=='turbo'and 3 or 4
 for id,e in pairs(eta)do result[id]=now+math.min(profile.rallyTravelBudget,math.max(0,maxEta-e-slack))end
 return result
end
-- Only actual empty waiting at the rally counts. Travel, real wave attacks,
-- ongoing casts and emergency owners do not accrue an idle-looking quorum wait.
function X.EmptyAssemblyExpired(p,id,now,profile)
 p.emptyWaits=p.emptyWaits or{}
 local w=p.emptyWaits[id]
 if p.assemblyDeadline and now<p.assemblyDeadline then return false end
 if not w or now<w.at or now-w.at>1 then p.emptyWaits[id]={at=now,elapsed=0};return false end
 w.elapsed=w.elapsed+now-w.at;w.at=now
 return w.elapsed>=(profile.id=='turbo'and 6 or 8)
end
local function ClearEmptyWait(p,id)if p.emptyWaits then p.emptyWaits[id]=nil end end
local function DeparturePending(p,id,now)
 return p and not p.opportunity and not p.assembled and p.departAt and now<(p.departAt[id]or -1)
end
X.DeparturePending=DeparturePending

-- Pure decision boundary is tested with complete team snapshots, not mirrored constants.

function X.Decide(s,p)
 local now=s.now;local profile=s.profile or Tempo.Current()
 local wipe=s.wipe and s.wipe.active and now<s.wipe.untilTime
 if p and p.wipe and not wipe then return{holdUntil=now+8,reason='enemy_respawn_window',checked=now}end
 local function Cancel(reason,rest)return{holdUntil=now+(rest or Tempo.NextRest(profile,reason)),reason=reason}end
 if not Point(s.home)then return Cancel('missing_home',3)end
 if s.laning and not wipe then return Cancel('before_mode_rally_window',0)end
 if s.homeDanger then return Cancel('home_defence',2)end
 if s.alive<s.enemyAlive-1 then return Cancel('outnumbered',5)end
 if p and p.last and now<p.last then p=nil end
 if p and p.holdUntil and now<p.holdUntil and not s.hasOpportunity and not wipe then return p end
 if p and p.target and not V(p.target)then
  if not s.hasOpportunity and not wipe then return Cancel('objective_complete')end
  p=nil
 end
 -- A measured public window is short-lived, even while the old rally lease
 -- has time left. Native fight/base/defence owners still execute as before.
 if p and p.opportunity then
  local current
  for _,o in ipairs(s.targets)do if o.target==p.target and o.opportunity then current=o.opportunity;break end end
  if not current then return Cancel('objective_window_closed',2)end
  p.windowKind=current.kind;p.required=3
 end
 if p and p.target and V(p.target)and p.tier<=2 and not s.macroBusy
  and s.distance and s.distance>1600 then
  local finishing=s.targetHP and s.targetHP<=250 and(s.targetAttackers or 0)>0
  if not finishing then for _,o in ipairs(s.targets)do if o.opportunity then p=nil;break end end end
 end

 -- Reconsider a still-live T2 only at a quiet, bounded handoff when another
 -- lane's T1 is safely available. Never interrupt actual combat or an owned
 -- high-ground continuation, and allow a short finish on a near-dead tower.
 if p and p.target and V(p.target)and p.tier==2 and now-(p.started or now)>=12
  and not s.macroBusy and now>=(p.combatQuietUntil or-1)and #s.ready>=3 and s.cores>=1 then
  local finishing=s.targetHP and s.targetMaxHP and s.targetHP<=math.min(250,s.targetMaxHP*.12)and(s.targetAttackers or 0)>0
  if not finishing then for _,o in ipairs(s.targets)do
   if o.tier==1 and V(o.target)and Point(o.front)and Point(o.loc)and ThreatFits(s,o,#s.ready) then p=nil;break end
  end end
 end
 if p and p.target and V(p.target)then
  local count,unfit=0,false
  -- Temporary combat, spell windups and travel preserve membership. A body
  -- below the executor's own 55% quorum threshold cannot be waited on forever.
  for id in pairs(p.members)do
   if s.living and not s.living[id]then p.members[id]=nil
   elseif s.memberHealth and s.memberHealth[id]and s.memberHealth[id]<.55 then unfit=true
   else count=count+1 end
  end
  if count<(p.required or profile.outerRequired)then return Cancel(unfit and'cohort_unfit'or'cohort_dead')end
  local required=Required(s,p.tier,p.opportunity)
  if wipe then required=math.min(required,math.max(2,s.alive));p.wipe=true;p.untilTime=math.min(s.wipe.untilTime,math.max(p.untilTime or 0,now+5))end
   if required>(p.required or 0)then p.assembled=nil;p.regroupPoint=nil end
  p.required=required;p.last=now
  if s.macroBusy then p.combatQuietUntil=now+3 end
  p.paused=s.macroBusy==true or now<(p.combatQuietUntil or -1)
  if p.paused then
   p.pauseAt=p.pauseAt or now
   if now-p.pauseAt<20 then p.untilTime=math.max(p.untilTime,now+3);return p end
   return Cancel('long_team_combat',3)
  end
  p.pauseAt=nil
  if s.targetHP and p.targetHP and s.targetHP<p.targetHP-1 then p.progressAt=now end
  p.targetHP=s.targetHP or p.targetHP
  if s.distance and(not p.bestDistance or s.distance<p.bestDistance-180)then p.bestDistance=s.distance;p.progressAt=now end
  if now<(p.untilTime or 0)then return p end
  if now-(p.progressAt or p.started)<profile.rallyNoProgress then p.untilTime=now+math.min(15,profile.rallyTravelBudget);return p end
  return Cancel('no_objective_progress')
 end
 if #s.ready<(wipe and math.min(3,math.max(2,s.alive))or 3)or s.cores<1 then return Cancel('not_enough_ready',2)end
 -- Early outer pressure keeps its small budget; late sieges require a joined cohort.
 if s.macroBusy then return Cancel('team_combat',2)end
 local best,score,bestPoint,bestMembers;local navigationRejected=false;local unreachable=false
 local hasOuter=false;for _,o in ipairs(s.targets)do if o.tier<=2 and V(o.target)and Point(o.front)and Point(o.loc)and ThreatFits(s,o,#s.ready) then hasOuter=true end end
 for _,o in ipairs(s.targets)do
  local high=o.tier>=3
  local canHigh=s.aegis or s.enemyAlive<=s.alive-2 or s.worth>1.12*math.max(1,s.enemyWorth)
  local probe=high and s.probeLane==o.lane and now<(s.probeUntil or 0)
  local highReady=o.opportunity~=nil or #s.ready>=(wipe and 3 or 4)and s.alive>=s.enemyAlive and canHigh
  if V(o.target)and Point(o.front)and Point(o.loc)and(not high or highReady)and ThreatFits(s,o,#s.ready) then
   local rallyPoint=RallyPoint(s,o)
   if rallyPoint then
   -- Initial invitations must fit the mode travel budget. Existing members keep
   -- their plan through temporary combat/casts; this only screens a new cohort.
   -- A TP in inventory is not an observed arrival and does not shorten this ETA.
   local eligible={}
   for _,a in ipairs(s.ready)do
    local speed=a.speed or 300
    if speed>0 and D(a.loc,rallyPoint)*1.25/speed<=profile.rallyTravelBudget then eligible[#eligible+1]=a end
   end
   local required=Required(s,o.tier,o.opportunity)
   local maximum=Maximum(s,o.tier)
   if o.opportunity or wipe then maximum=math.min(5,#eligible)end
   local members=Tempo.SelectMembers(eligible,o.loc,required,maximum)
   local reaches=true;if wipe then for _,a in ipairs(eligible)do if members and members[a.id]and D(a.loc,o.loc)/math.max(200,a.speed or 300)>s.wipe.untilTime-now-2 then reaches=false end end end
    if members and reaches and ThreatFits(s,o,Tempo.MemberCount(members)) then
   local category=o.tier
   if high and probe and not hasOuter then category=1.5 end
   if high and now<(s.skipHighUntil or 0)and not o.opportunity then category=5 end
   if o.opportunity then category=.75 end
   local cost=category*100000+o.danger*1200
   for _,a in ipairs(eligible)do cost=cost+math.min(16000,D(a.loc,o.front))/#eligible end
   if o.lane==s.preferredLane then cost=cost-400 end
   if not score or cost<score then best,score,bestPoint,bestMembers=o,cost,rallyPoint,members end
   else unreachable=true end
   else navigationRejected=true end
  end
 end
 if not best then
  local out=Cancel(navigationRejected and'no_safe_rally_point'or unreachable and'no_reachable_rally_cohort'or'no_safe_objective',3)
  if navigationRejected and IsLocationPassable and s.ready[1]then out.currentPositionPassable=IsLocationPassable(s.ready[1].loc)end
  return out
 end
 local point=bestPoint
 local required=Required(s,best.tier,best.opportunity)
 local maximum=Maximum(s,best.tier)
 -- Measured local high-ground windows keep the already assessed cohort.
 if best.opportunity then maximum=math.min(5,#s.ready)end
 local members=bestMembers
 local latestArrival=0
 for _,a in ipairs(s.ready)do if members and members[a.id]then latestArrival=math.max(latestArrival,D(a.loc,point)*1.25/math.max(200,a.speed or 300))end end
 if not members then return Cancel('not_enough_selected_members',2)end
 local leader,leaderCost
 for _,a in ipairs(s.ready)do if a.core and members[a.id]then local cost=D(a.loc,best.loc)
  if not leaderCost or cost<leaderCost then leader,leaderCost=a.id,cost end
 end end
 return{lane=best.lane,tier=best.tier,target=best.target,point=point,last=now,started=now,progressAt=now,
  untilTime=wipe and math.min(s.wipe.untilTime,now+profile.rallyLease)or now+profile.rallyLease,wipe=wipe,required=required,members=members,leader=leader,profile=profile.id,
  assemblyDeadline=now+latestArrival+6, departAt=nil,
  opportunity=best.opportunity~=nil,windowKind=best.opportunity and best.opportunity.kind,reason=best.opportunity and'measured_highground_window'or'scheduled_objective'}
end

local function ObjectiveThreat(Fu,front,loc)
 local ids={};local count=0
 for _,point in ipairs({front,loc})do
  for _,u in ipairs(Fu.GetEnemiesNearLoc(point,1800)or{})do
   if V(u)and u:CanBeSeen()and u:IsHero()and not u:IsIllusion()then
    local id=u:GetPlayerID()
    if not ids[id]then ids[id]=true;count=count+1 end
   end
  end
 end
 return count
end

local function Snapshot(b,Fu)

 local profile=Tempo.Current()
 local s={profile=profile,now=DotaTime(),laning=DotaTime()<profile.rallyFrom,homeDanger=false,alive=0,enemyAlive=Fu.GetNumOfAliveHeroes(true),ready={},cohort={},members={},viable={},living={},memberHealth={},fighting=0,cores=0,targets={}}

 s.wipe=require(GetScriptDirectory()..'/FuncLib/systems/wipe_push').Read(b)
 local team=b:GetTeam();local foe=team==2 and 3 or 2;local home=GetAncient(team)

 if not V(home)then return nil end;s.home=home:GetLocation();if not Point(s.home)then return nil end

 s.homeDanger=Fu.Utils.CountEnemyHeroesOnHighGround(team)>0 or #Fu.GetEnemiesNearLoc(s.home,2800)>0
  or require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)

 s.worth,s.enemyWorth=Fu.GetInventoryNetworth();s.worth=s.worth or 0;s.enemyWorth=s.enemyWorth or 0;s.aegis=Fu.DoesTeamHaveAegis()

 local seen={};local nativePush={}

 for i=1,5 do local u=GetTeamMember(i)

  if Body(u)and not seen[u:GetPlayerID()]then

   seen[u:GetPlayerID()]=true

   -- Idle human observer slots do not create a fictitious five-person quorum.

   local loc=u:GetLocation();local active=Point(loc)and(u:IsBot()or u:GetLevel()>=6 and D(loc,s.home)>2200)

   if active then

    s.alive=s.alive+1
    local mode=u:GetActiveMode();local target=u:GetAttackTarget()
    local push=mode==BOT_MODE_PUSH_TOWER_TOP or mode==BOT_MODE_PUSH_TOWER_MID or mode==BOT_MODE_PUSH_TOWER_BOT
    if push then nativePush[#nativePush+1]=loc end
    local fighting=false
    if (mode==BOT_MODE_ATTACK or mode==BOT_MODE_ROAM or mode==BOT_MODE_TEAM_ROAM or mode==BOT_MODE_DEFEND_ALLY)
     and V(target)and target:IsHero()and target:CanBeSeen()and D(loc,target:GetLocation())<1200 then fighting=true end
    if require(GetScriptDirectory()..'/FuncLib/systems/combat_tp').FightingNearby(u)then fighting=true end
    s.living[u:GetPlayerID()]=true;s.memberHealth[u:GetPlayerID()]=HP(u);if fighting then s.fighting=s.fighting+1 end

    local viable=u:GetLevel()>=6 and HP(u)>=.55 and mode~=BOT_MODE_RETREAT and DotaTime()>=(u._pushApproachRest or-1)
     and not ResourceOwner(u)and not u._guardTravel and not u._guardBaseArea and not u._counterTask
     and not u:HasModifier('modifier_teleporting')
    if viable then s.viable[u:GetPlayerID()]=true end
    if viable and not fighting and HP(u)>=.62 and not u:IsInvulnerable()then s.cohort[#s.cohort+1]=u end

    if viable and not fighting and HP(u)>=.62 and not u:IsInvulnerable()and not u:IsChanneling()
     and not u:IsUsingAbility()and not u:IsCastingAbility()and not u:IsStunned()and not u:IsHexed()and not u:IsRooted()then

     local id=u:GetPlayerID();s.members[id]=true;s.ready[#s.ready+1]={id=id,loc=u:GetLocation(),unit=u,core=Fu.GetPosition(u)<=3,speed=u:GetCurrentMovementSpeed(),equipmentBias=require(GetScriptDirectory()..'/FuncLib/systems/equipment_window').Bias(u,s.now,Fu.GetPosition(u)<=3)}

     if Fu.GetPosition(u)<=3 then s.cores=s.cores+1 end

    end

   end

  end

 end

 for _,center in ipairs(nativePush)do
  local n=0;for _,loc in ipairs(nativePush)do if D(center,loc)<1400 then n=n+1 end end
  if n>=3 then s.nativeGroup=true;break end
 end
 local lanes={{LANE_TOP,TOWER_TOP_1,TOWER_TOP_2,TOWER_TOP_3},{LANE_MID,TOWER_MID_1,TOWER_MID_2,TOWER_MID_3},{LANE_BOT,TOWER_BOT_1,TOWER_BOT_2,TOWER_BOT_3}}

 for _,row in ipairs(lanes)do

  for tier=1,3 do local t=GetTower(foe,row[tier+1])

   if V(t)then

    local front=GetLaneFrontLocation(team,row[1],-900)

    s.targets[#s.targets+1]={lane=row[1],tier=tier,target=t,loc=t:GetLocation(),front=front,fallback=GetLaneFrontLocation(team,row[1],-1500),danger=ObjectiveThreat(Fu,front,t:GetLocation())}

    break

   end

  end

 end
 -- A fallen T3 is not the end of team objectives; reinforcements still rally.
 for index,row in ipairs(lanes)do
  if not V(GetTower(foe,row[4]))then
   local first=(index-1)*2
   local target=GetBarracks(foe,first)
   if not V(target)then target=GetBarracks(foe,first+1)end
   local tier=3
   if not V(target)then
    tier=4;target=GetTower(foe,TOWER_BASE_1)
    if not V(target)then target=GetTower(foe,TOWER_BASE_2)end
    if not V(target)then tier=5;target=GetAncient(foe)end
   end
   if V(target)then
    local front=GetLaneFrontLocation(team,row[1],-900)
    s.targets[#s.targets+1]={lane=row[1],tier=tier,target=target,loc=target:GetLocation(),front=front,
     fallback=GetLaneFrontLocation(team,row[1],-1500),danger=ObjectiveThreat(Fu,front,target:GetLocation())}
   end
  end
 end

 for _,o in ipairs(s.targets)do
  o.rallyCandidates={}
  for _,offset in ipairs({-300,-600,-1200,-1800,-2400})do o.rallyCandidates[#o.rallyCandidates+1]=GetLaneFrontLocation(team,o.lane,offset)end
 end
 s.macroBusy=s.fighting>=3
 return s

end

function X.Plan(b,Fu)

 if not Body(b)then return nil end

 local team=b:GetTeam();local old=teams[team];local now=DotaTime()

 if old and old.checked and now>=old.checked and now-old.checked<.5 and(not old.target or V(old.target))then return old.target and old or nil end

 local s=Snapshot(b,Fu);if not s then teams[team]=nil;return nil end
 local h=activity[team]
 if not h or now<(h.last or 0)then h={};activity[team]=h end;h.last=now
 if old and old.target and not V(old.target)and old.tier==2 then h.probeLane=old.lane;h.probeUntil=now+35 end

 -- Public structure transitions are independent of whichever lane our previous
 -- rally happened to own. Missing first observation is not a fresh T2 kill.
 h.towers=h.towers or{}
 for _,row in ipairs({{LANE_TOP,TOWER_TOP_2},{LANE_MID,TOWER_MID_2},{LANE_BOT,TOWER_BOT_2}})do
  local live=V(GetTower(team==2 and 3 or 2,row[2]))
  if h.towers[row[1]]==true and not live then h.probeLane=row[1];h.probeUntil=now+35;h.lastStructure=now end
  h.towers[row[1]]=live
 end
 -- Successful inner structures are fresh conversion evidence too. This is
 -- public alive/dead state, not an unseen location/health query.
 h.innerStructures=h.innerStructures or{}
 local function ObserveStructure(key,u)
  local live=V(u)
  if h.innerStructures[key]==true and not live then h.lastStructure=now end
  h.innerStructures[key]=live
 end
 for _,row in ipairs({{'top',TOWER_TOP_3},{'mid',TOWER_MID_3},{'bot',TOWER_BOT_3},
  {'base1',TOWER_BASE_1},{'base2',TOWER_BASE_2}})do ObserveStructure(row[1],GetTower(team==2 and 3 or 2,row[2]))end
 for id=0,5 do ObserveStructure('rax'..id,GetBarracks(team==2 and 3 or 2,id))end
 local public=require(GetScriptDirectory()..'/FuncLib/systems/objective_status').Read(b)
 local fresh=(public.lastFinalDeath and now-public.lastFinalDeath<=30)or(h.lastStructure and now-h.lastStructure<=35)
 if fresh and not s.homeDanger and not s.macroBusy then
  local cohort={};for _,a in ipairs(s.ready)do cohort[#cohort+1]=a.unit end
  for _,o in ipairs(s.targets)do if o.tier>=3 then
   local actor,dist
   for _,a in ipairs(s.ready)do if a.core then local d=D(a.loc,o.loc);if not dist or d<dist then actor=a.unit;dist=d end end end
   if actor then
    local retained=old and old.opportunity and old.target==o.target
    local measured=cohort
    if retained then measured={};for _,u in ipairs(s.cohort)do if old.members[u:GetPlayerID()]then measured[#measured+1]=u end end end
    local assessment=require(GetScriptDirectory()..'/FuncLib/systems/objective_value').Measure(actor,o.target,measured,Fu,public,
     {retainCohort=retained,kind=o.tier==3 and'tier3'or o.tier==4 and'tier4'or'ancient',freshProgress=true,aegis=s.aegis,worthRatio=s.worth/math.max(1,s.enemyWorth)})
    if assessment then
     local loc=actor:GetLocation();local length=math.max(1,D(loc,o.loc))
     -- One already-arrived anchor stays on its side of the ramp. We do not
     -- invent a second fixed point 1500 units behind the tower.
     assessment.point=loc;o.opportunity=assessment;s.hasOpportunity=true
    end
   end
  end end
 end
 s.probeLane=h.probeLane;s.probeUntil=h.probeUntil;s.skipHighUntil=h.skipHighUntil
 if old and V(old.target)then
  if old.target:CanBeSeen()then s.targetHP=old.target:GetHealth();s.targetMaxHP=old.target:GetMaxHealth()end
  s.targetAttackers=0
  for _,a in ipairs(s.ready)do if a.unit and a.unit:GetAttackTarget()==old.target then s.targetAttackers=s.targetAttackers+1 end end
  local total,n=0,0
  for _,a in ipairs(s.ready)do if old.members[a.id]then total=total+D(a.loc,old.target:GetLocation());n=n+1 end end
  if n>0 then s.distance=total/n end
 else
  local native=require(GetScriptDirectory()..'/FuncLib/systems/push')
  if native.WhichLaneToPush then s.preferredLane=native.WhichLaneToPush(b,nil)end
 end

 local p=X.Decide(s,old);p.checked=now;teams[team]=p
 if p~=old and p.target and p.departAt then for id,at in pairs(p.departAt)do print('[PUSH_DEPARTURE] t='..now..' team='..team..' pid='..id..' notBefore='..at..' nativeOwnersRemainFreeUntilDeparture=true')end end
 if old and old.target and p.reason=='cohort_unfit'then local entries={};for id in pairs(old.members)do entries[#entries+1]=id..':'..tostring(s.memberHealth[id])end;table.sort(entries);print('[PUSH_COHORT_RELEASE] t='..now..' team='..team..' reason=cohort_unfit oldStarted='..old.started..' health='..table.concat(entries,',')..' holdUntil='..p.holdUntil)end
 if old and V(old.target)and p~=old and not p.target and old.tier==3 then h.skipHighUntil=now+90 end
 if (not old or old.target~=p.target or old.reason~=p.reason)and now>=(h.logNext or -1)then
  h.logNext=now+2;print('[PUSH_PLAN] t='..now..' team='..team..' reason='..tostring(p.reason)..' lane='..tostring(p.lane)..' tier='..tostring(p.tier)..' ready='..#s.ready..' fighting='..s.fighting..' profile='..s.profile.id..' members='..Tempo.MemberCount(p.members)..' currentPositionPassable='..tostring(p.currentPositionPassable))
 end

 if p.target and not V(p.target)then return nil end

 return p.target and p or nil

end

local function Participant(b,Fu)

 if Busy(b)or b~=GetBot()or not b:IsBot()then return nil end

 if require(GetScriptDirectory()..'/FuncLib/systems/combat_tp').FightingNearby(b)then return nil end


 if Fu.IsDoingRoshan(b)or Fu.IsDoingTormentor(b)or Fu.IsRetreating(b)

  or Fu.IsDefending(b)and b:GetActiveModeDesire()>.45 then return nil end

 local target=b:GetTarget();if Fu.IsGoingOnSomeone(b)and V(target)and target:CanBeSeen()and target:IsHero()and D(b:GetLocation(),target:GetLocation())<1600 then return nil end

 -- Selection exists before the short movement/TP fields are written.
 -- A real reserved defender must never also acquire rally movement.
 if require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').Get(b)then return nil end
 if require(GetScriptDirectory()..'/FuncLib/systems/base_execution').Active(b)then return nil end

 local p=X.Plan(b,Fu);if not p or p.paused then return nil end
 -- Membership is assigned by the team plan; healthy nonmembers retain economy.
 if p.released or not p.members[b:GetPlayerID()]or DeparturePending(p,b:GetPlayerID(),DotaTime())then return nil end

 return p

end

-- Query only: original lane scoring can retain a live admitted window without
-- recursively asking Plan/WhichLaneToPush to start another plan.
function X.PeekLane(b)
 local p=teams[b:GetTeam()];local now=DotaTime()
 if p and p.target and V(p.target)and not p.paused
  and p.checked and now>=p.checked and now-p.checked<=.75 then return p.lane end
end
function X.LocalWindow(b,lane,Fu)
 local p=Participant(b,Fu)
 if p and p.assembled and p.tier>=3 and p.lane==lane then return p end
end
function X.WindowLane(b,Fu)
 local p=Participant(b,Fu)
 return p and p.lane or nil
end

function X.EarlyDesire(b,lane,Fu)
 local profile=Tempo.Current()
 if DotaTime()<profile.localPressureFrom or DotaTime()>=profile.laneHardEnd or Busy(b)or Fu.IsRetreating(b)or Fu.IsDefending(b)
  or b:GetAssignedLane()~=lane or b:WasRecentlyDamagedByAnyHero(2)then return 0 end
 local map={[LANE_TOP]=TOWER_TOP_1,[LANE_MID]=TOWER_MID_1,[LANE_BOT]=TOWER_BOT_1}
 local t=GetTower(b:GetTeam()==2 and 3 or 2,map[lane])
 if not V(t)or not t:CanBeSeen()or t:IsInvulnerable()or D(b:GetLocation(),t:GetLocation())>1600 then return 0 end
 local creeps=b:GetNearbyLaneCreeps(1600,false)or{};local cover=false
 for _,u in ipairs(creeps)do if V(u)and D(u:GetLocation(),t:GetLocation())<850 then cover=true;break end end
 if not cover or #Fu.GetEnemiesNearLoc(t:GetLocation(),1400)>#Fu.GetAlliesNearLoc(t:GetLocation(),1600)then return 0 end
 return .82
end

function X.Desire(b,lane,Fu)

 local p=Participant(b,Fu)

 if p and p.lane==lane then
  if p.wipe then return 1.005 end
  if p.opportunity then return 1.005 end
  local target=b:GetTarget()
  -- Native Attack can retain .95 with no attack order and a stale unseen
  -- strategic target. Only that empty chase yields to a ready original rally;
  -- a real visible gank keeps its native choice and the .86 rally score.
  if not V(b:GetAttackTarget())and(not V(target)or not target:CanBeSeen())then return .96 end
  return .86
 end

 return 0

end

-- Economy rests change scheduler desire only, never cancel a queued order or skill.
function X.CapPush(b,value)
 local p=teams[b:GetTeam()];local now=DotaTime()
 if not p or p.target or now>=(p.holdUntil or -1)then return value end
 if p.reason~='objective_complete'and p.reason~='no_objective_progress'and p.reason~='rally_timeout'then return value end
 if require(GetScriptDirectory()..'/FuncLib/systems/base_execution').Active(b)then return value end
 return math.min(value,.35)
end

function X.CapFarm(b,value,Fu)

 local p=Participant(b,Fu)

 if p then b._farmCommitUntil=nil;b._farmCommitFloor=nil;return math.min(value,.38)end

 return value

end

local function Log(b,p,phase)
 b._pushExecution={target=p.target,lane=p.lane,untilTime=DotaTime()+1}

 if DotaTime()>=(b._pushRallyLog or -1)then b._pushRallyLog=DotaTime()+2

  print(string.format('[PUSH_RALLY] t=%.2f team=%d pid=%d lane=%d phase=%s required=%d',DotaTime(),b:GetTeam(),b:GetPlayerID(),p.lane,phase,p.required))end

end

local function Advance(b,p,Fu)
 local here=b:GetLocation();local target=p.target;local distance=D(here,target:GetLocation())
 if p.tier>=3 and distance<1900 then
  local base=require(GetScriptDirectory()..'/FuncLib/systems/base_execution')
  if base.Try(b,p)or base.Active(b)then return true end
 end
 local foes=Fu.GetEnemiesNearLoc(here,1400)or{}
 if #foes>=p.required then return false end
 local creeps=b:GetNearbyLaneCreeps(1000,true)or{}
 for _,u in ipairs(creeps)do if V(u)and Fu.CanBeAttacked(u)then
  b:Action_AttackUnit(u,false);Log(b,p,'clear_lane_wave');return true
 end end
 local protected=target:CanBeSeen()and(target:IsInvulnerable()
  or target:HasModifier('modifier_fountain_glyph')or target:HasModifier('modifier_backdoor_protection')
  or target:HasModifier('modifier_backdoor_protection_in_base')or target:HasModifier('modifier_backdoor_protection_active'))
 if protected and distance<1400 then
  p.protectedAt=p.protectedAt or DotaTime()
  if DotaTime()-p.protectedAt>8 then p.untilTime=DotaTime();p.progressAt=-999;return false end
  return false -- native protection/retreat handling; never force attacks through it
 end
 p.protectedAt=nil
 if p.tier<3 and target:CanBeSeen()and Fu.CanBeAttacked(target)and distance<=b:GetAttackRange()+125 then
  local cover=false
  for _,u in ipairs(b:GetNearbyLaneCreeps(1400,false)or{})do if V(u)and D(u:GetLocation(),target:GetLocation())<850 then cover=true;break end end
  if cover or require(GetScriptDirectory()..'/FuncLib/systems/push_tower_commit').CanTank(b,target,Fu)then
   b:Action_AttackUnit(target,false);Log(b,p,'attack_objective');return true
  end
  return false
 end
 local goal
 if type(GetAmountAlongLane)=='function'and type(GetLocationAlongLane)=='function'then
  local a=GetAmountAlongLane(p.lane,here);local z=GetAmountAlongLane(p.lane,target:GetLocation())
  if type(a)=='table'and type(z)=='table'and type(a.amount)=='number'and type(z.amount)=='number'then
   local step=math.min(.045,math.abs(z.amount-a.amount));local amount=a.amount+(z.amount>a.amount and step or-step)
   if(a.distance or 0)>700 then amount=a.amount end
   goal=GetLocationAlongLane(p.lane,amount)
  end
 end
 if not Point(goal)or D(goal,here)<100 then
  local loc=target:GetLocation();local gap=math.max(180,b:GetAttackRange()*.75);local d=math.max(1,distance)
  goal=Vector(loc.x+(here.x-loc.x)*gap/d,loc.y+(here.y-loc.y)*gap/d,loc.z)
 end
 if require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,goal)then return false end
 if IsLocationPassable and not IsLocationPassable(goal)then return false end
 if DotaTime()>=(b._pushRallyNextOrder or-1)then b._pushRallyNextOrder=DotaTime()+.45;b:Action_MoveToLocation(goal)end
 Log(b,p,'advance_lane');return true
end

function X.Think(b,lane,Fu)

 local p=Participant(b,Fu);if not p or p.lane~=lane or b:NumQueuedActions()>0 then return false end

 local nearby,cores=0,0;local anchor,closest

 for i=1,5 do local u=GetTeamMember(i)

  if Body(u)and p.members[u:GetPlayerID()]and HP(u)>=.55 then

   if D(u:GetLocation(),p.point)<=1400 and not u:HasModifier('modifier_teleporting')
    and not u:IsInvulnerable()then nearby=nearby+1;if Fu.GetPosition(u)<=3 then cores=cores+1 end end

   if u:GetPlayerID()==p.leader then anchor=u;closest=D(b:GetLocation(),u:GetLocation())end

  end

 end

 if not Body(anchor)then
  local best
  for i=1,5 do local u=GetTeamMember(i)
   if Body(u)and p.members[u:GetPlayerID()]and HP(u)>=.55 and Fu.GetPosition(u)<=3 then
    local dist=D(u:GetLocation(),p.target:GetLocation())
    if not best or dist<best then anchor=u;best=dist;p.leader=u:GetPlayerID()end
   end
  end
  closest=anchor and D(b:GetLocation(),anchor:GetLocation())or math.huge
 end
 if p.assembled and anchor then
  local joined=0
  for i=1,5 do local u=GetTeamMember(i)
   if Body(u)and p.members[u:GetPlayerID()]and HP(u)>=.55 and not u:HasModifier('modifier_teleporting')
    and D(u:GetLocation(),anchor:GetLocation())<=1400 then joined=joined+1 end
  end
  if joined<p.required then
   p.splitSince=p.splitSince or DotaTime()
   if DotaTime()-p.splitSince>=2 then p.regroupPoint=p.regroupPoint or anchor:GetLocation()end
  else p.splitSince=nil end
 end
 if p.regroupPoint then
  local joined=0
  for i=1,5 do local u=GetTeamMember(i)
   if Body(u)and p.members[u:GetPlayerID()]and HP(u)>=.55 and D(u:GetLocation(),p.regroupPoint)<=1400 then joined=joined+1 end
  end
  if joined>=p.required then p.regroupPoint=nil;p.splitSince=nil end
 end
 if p.wipe then require(GetScriptDirectory()..'/FuncLib/systems/wipe_push').Mark(b,p.lane)end
 b.laneToPush=p.lane

 if nearby>=p.required then p.assembled=true end

 local point=p.regroupPoint or p.point

 if p.assembled and not p.regroupPoint then

  if not anchor or anchor==b or closest<=1400 then
    ClearEmptyWait(p,b:GetPlayerID());Log(b,p,'advance')
    return Advance(b,p,Fu)
   end

  point=anchor:GetLocation()

 end

 if D(b:GetLocation(),point)>230 then
  if not X.ApproachProgress(p,b:GetPlayerID(),DotaTime(),b:GetLocation(),point)then
   -- Release this failed traveller first. A healthy remaining quorum keeps
   -- its same objective instead of losing a productive push to one late actor.
   b._pushApproachRest=DotaTime()+12
   local kept,count=X.ReleaseApproach(p,b:GetPlayerID());p.checked=-999
   if not kept then p.released=true;teams[b:GetTeam()]={reason='rally_timeout',holdUntil=DotaTime()+6,checked=DotaTime()}end
   print('[PUSH_APPROACH_RELEASE] t='..DotaTime()..' pid='..b:GetPlayerID()..' reason=no_actual_travel_progress scope=actor remaining='..count..' keptQuorum='..tostring(kept)..' noClear=true');return false
  end
  ClearEmptyWait(p,b:GetPlayerID())

  if DotaTime()>=(b._pushRallyNextOrder or -1)then b._pushRallyNextOrder=DotaTime()+.45;b:Action_MoveToLocation(point)end

  Log(b,p,p.assembled and'join_group'or'gather');return true

 end

 -- Stay with the wave locally; no stop/clear command can cancel a skill or channel.

 local creeps=b:GetNearbyLaneCreeps(b:GetAttackRange()+150,true)or{}

 for _,u in ipairs(creeps)do if V(u)and Fu.CanBeAttacked(u)then ClearEmptyWait(p,b:GetPlayerID());b:Action_AttackUnit(u,false);Log(b,p,'rally_wave');return true end end

 if X.EmptyAssemblyExpired(p,b:GetPlayerID(),DotaTime(),Tempo.Current())then
  -- Release the shared invitation, not another owner's order. The scheduler
  -- restores farm/combat/defence on its next evaluation; no forced lone advance.
  p.released=true
  teams[b:GetTeam()]={reason='rally_timeout',holdUntil=DotaTime()+Tempo.NextRest(Tempo.Current(),'rally_timeout'),checked=DotaTime()}
  print('[PUSH_ASSEMBLY_RELEASE] t='..DotaTime()..' team='..b:GetTeam()..' pid='..b:GetPlayerID()..' cause=empty_quorum_wait noClearOrForcedAdvance=true')
  return true
 end
 Log(b,p,'wait_quorum');return true

end

function X.DebugPlan(b)return teams[b:GetTeam()]end
return X

