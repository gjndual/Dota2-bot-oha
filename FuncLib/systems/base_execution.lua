-- Local building execution only. Original push scheduling and hero combat remain authoritative.
local X={};local serial=0;local outlines={}
local Front=require(GetScriptDirectory()..'/FuncLib/systems/siege_front')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Own(b)return b and b==GetBot()and Body(b)end
local function Enemy(b)return b:GetTeam()==2 and 3 or 2 end
-- Native terrain labels identify floor classes; their numeric order is not
-- physical altitude (build6969 base256=2, outside128=3). Compare to the
-- actual enemy Ancient's floor, never turn '<' or '>=' into an elevation test.
local function FloorLabel(b)
 if not GetHeightLevel then return nil end
 local ancient=GetAncient(Enemy(b));if not V(ancient)then return nil end
 local h=GetHeightLevel(ancient:GetLocation())
 if type(h)=='number'and h>=0 and h<math.huge and h==math.floor(h)then return h end
end
local function OnBaseFloor(b,p)
 if not GetHeightLevel then return true end
 local floor=FloorLabel(b);return floor~=nil and GetHeightLevel(p)==floor
end
local function Push(b)local m=b:GetActiveMode();return m==BOT_MODE_PUSH_TOWER_TOP or m==BOT_MODE_PUSH_TOWER_MID or m==BOT_MODE_PUSH_TOWER_BOT end
local function Travel(b)return b._guardTravel or b._guardReturnLeg or b._counterTask or b:HasModifier('modifier_teleporting')end
-- Invisibility must not prevent an already elected builder from running the
-- ordinary safety/target/approach checks indefinitely (native77 Riki1532..1540).
-- An existing original-push member awaiting its first ordinary role vote must
-- reach that vote too (native80 Riki2411): the builder flag is assigned inside Try.
-- An elected builder also reaches target replacement and bounded wait/release
-- after its old structure falls. No new member is recruited, no role is forced,
-- and no target-legality check is bypassed; covert travel,
-- escapes, smoke, casts, queues and all later building-safety gates still win.
local function HiddenBuilderProtected(b)
 if not b:IsInvisible()then return false end
 local s=b._baseExec;local now=DotaTime()
 local pending=s and s.builder==nil and s.phase=='select'
 if not s or not s.member or not(s.builder or pending)or not(Push(b)or b:GetActiveMode()==BOT_MODE_TEAM_ROAM)
  or(s.phase~='select'and s.phase~='building'and s.phase~='finish'and s.phase~='wait')or s.exit or s.deepExit or s.separationExitAt
  or HP(b)<.65 or b:WasRecentlyDamagedByAnyHero(2)
  or b:HasModifier('modifier_smoke_of_deceit')or b:HasModifier('modifier_item_glimmer_cape_fade')
  or b:HasModifier('modifier_item_shadow_amulet_fade')
  or b._humanPingFocus or b._guardTravel or b._guardReturnLeg or b._counterTask
  or b._spellOwnOrder or b._motionOwn or b._staticLinkEscape
  or now<(b._ohaAbilityOrderAt or -999)+.6 or now<(b._hazardExitUntil or -1)
  or b._battleExit and now<(b._battleExit.untilTime or -1)
  or b._escapeHandoff and now<(b._escapeHandoff.untilTime or -1)
  or b._motionState and b._motionState.exit and now<(b._motionState.holdUntil or -1)
  or b._r11Linear and b._r11Linear.goal and now<(b._r11Linear.untilTime or -1)
  or b._earlyLotus and b._earlyLotus.active or b._wisdomOnce and b._wisdomOnce.active
  or b._outpostTask and b._outpostTask.active then return true end
 return false
end
local function Protected(b)return not Own(b)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:IsInvulnerable()or HiddenBuilderProtected(b)or b:NumQueuedActions()>0 end
local function Fountain(b)return require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Location(b)end
local function Clear(b,why)
 local s=b._baseExec;if s and s.member then print('[BASE_EXEC] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=release reason='..why)end
 b._baseExec=nil;b._baseCombatTarget=nil;b._baseIntentAt=nil;b._baseIntentBuilding=nil;b._baseIntentBuildingAt=nil;b._baseCandidateAt=nil;b._baseRetry=DotaTime()+1
end
-- Approach progress belongs to this body, not damage dealt by its teammates.
local function ClearApproach(s)
 s.approachTarget=nil;s.approachGoal=nil;s.approachOrigin=nil;s.approachBest=nil;s.approachProgressAt=nil;s.approachAttemptAt=nil
end
local function ApproachStalled(b,s,target,goal)
 local now=DotaTime();local here=b:GetLocation()
 if s.approachRecoveryTarget~=target then
  ClearApproach(s);s.approachRecoveries=nil;s.approachFailedGoal=nil;s.approachRecoveryTarget=target
 end
 if not s.approachGoal or now-(s.approachAttemptAt or now)>.6 then
  s.approachTarget=target;s.approachGoal=goal;s.approachOrigin=here;s.approachBest=D(here,goal);s.approachProgressAt=now
 else
  if D(here,s.approachOrigin)>30 then
   s.approachOrigin=here;s.approachProgressAt=now;s.approachRecoveries=nil
  end
  -- A planner changing its mind is not movement. Retain the elapsed clock.
  if D(goal,s.approachGoal)>100 then s.approachGoal=goal;s.approachBest=D(here,goal)end
  local remaining=D(here,s.approachGoal)
  if remaining<(s.approachBest or remaining)-20 then
   s.approachBest=remaining;s.approachProgressAt=now;s.approachOrigin=here;s.approachRecoveries=nil
  end
 end
 s.approachAttemptAt=now
 return now-(s.approachProgressAt or now)>1.25
end
local function Phase(b,s,name,why)
 if name~='building'and name~='finish'then ClearApproach(s);s.approachRecoveries=nil end
 if s.phase~=name then s.phase=name;s.changed=DotaTime();s.nextOrder=nil;s.waitStopped=nil;s.waitTowerGoal=nil;s.waitSupportLostAt=nil;s.waitSupportScanAt=nil;s.waitTowerScanAt=nil;s.waitTowerBestDistance=nil;s.waitTowerProgressAt=nil;s.waitTowerAttemptAt=nil;if name=='combat'or name=='exit'then s.attackTarget=nil end end
 if DotaTime()>=(s.logNext or -1)or s.logged~=name then
  s.logNext=DotaTime()+3;s.logged=name
  print('[BASE_EXEC] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..name..' epoch='..s.epoch..' reason='..(why or'')..' target='..(V(s.target)and s.target:GetUnitName()or'none'))
 end
end
-- Remember real base structures before they fall. The expanded convex boundary excludes
-- similarly high outpost/cliff terrain; the outer release radius supplies hysteresis only.
local function Remember(b)
 local team=Enemy(b);local r=outlines[team]or{points={},hulls={}};outlines[team]=r
 if DotaTime()<(r.next or -999)then return r end;r.next=DotaTime()+2
 local function Keep(key,u)if V(u)and not r.points[key]then r.points[key]=u:GetLocation();r.hulls={}end end
 Keep('fort',GetAncient(team))
 for _,id in ipairs({TOWER_TOP_3,TOWER_MID_3,TOWER_BOT_3,TOWER_BASE_1,TOWER_BASE_2})do Keep('tower'..id,GetTower(team,id))end
 for i=0,5 do Keep('rax'..i,GetBarracks(team,i))end
 return r
end
local function Region(b,p,pad)
 local r=Remember(b);local hull=r.hulls[pad]
 if not hull then
  local a={};for _,q in pairs(r.points)do for _,d in ipairs({{-pad,-pad},{-pad,pad},{pad,-pad},{pad,pad}})do a[#a+1]={x=q.x+d[1],y=q.y+d[2]}end end
  if #a<3 then return false end
  table.sort(a,function(u,v)return u.x<v.x or u.x==v.x and u.y<v.y end)
  local function Cross(o,u,v)return(u.x-o.x)*(v.y-o.y)-(u.y-o.y)*(v.x-o.x)end
  hull={};for _,q in ipairs(a)do while #hull>=2 and Cross(hull[#hull-1],hull[#hull],q)<=0 do table.remove(hull)end;hull[#hull+1]=q end
  local lower=#hull;for i=#a-1,1,-1 do local q=a[i];while #hull>lower and Cross(hull[#hull-1],hull[#hull],q)<=0 do table.remove(hull)end;hull[#hull+1]=q end
  r.hulls[pad]=hull
 end
 for i=1,#hull-1 do local a,c=hull[i],hull[i+1];if(c.x-a.x)*(p.y-a.y)-(c.y-a.y)*(p.x-a.x)<0 then return false end end;return true
end
function X.InScope(b)
 if not V(b)then return false end;local f=GetAncient(Enemy(b));return V(f)and D(b:GetLocation(),f:GetLocation())<4100
end
local function Building(b,u)return V(u)and u:IsBuilding()and u:GetTeam()~=b:GetTeam()end
-- The native Bot API reports -1 for Ancient bounds in build6969. Use only
-- conservative, measured standard-map footprints; valid API radii stay authoritative.
-- Buildings of one unit type have a fixed standard-map footprint per match.
-- Cache unsupported native reads too; repeated -1 calls otherwise flood the
-- engine warning log during every high-ground action without changing geometry.
local targetRadiusCache={}
local function TargetRadius(u)
 local name=u:GetUnitName();local cached=targetRadiusCache[name]
 if cached~=nil then return cached end
 local radius=u:GetBoundingRadius()
 if type(radius)~='number'or not(radius>=0 and radius<math.huge)then
  local known={npc_dota_goodguys_fort=280,npc_dota_badguys_fort=350};radius=known[name]or 0
 end
 targetRadiusCache[name]=radius;return radius
end
local function Attackable(b,u)return Building(b,u)and u:CanBeSeen()and not u:IsInvulnerable()and not u:IsAttackImmune()and not u:HasModifier('modifier_fountain_glyph')and not u:HasModifier('modifier_backdoor_protection_active')end
local function Friends(b,r)
 local a,ids={},{};local function Add(u)if Body(u)and not ids[u:GetPlayerID()]and D(u:GetLocation(),b:GetLocation())<r and HP(u)>.35 and not Travel(u)and not u:IsInvulnerable()and not u:IsStunned()and not u:IsHexed()and OnBaseFloor(b,u:GetLocation())then ids[u:GetPlayerID()]=true;a[#a+1]=u end end
 Add(b);for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,r),false,BOT_MODE_NONE)or{})do Add(u)end;return a
end
local function Enemies(b,r)
 local a,ids={},{};for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,r),true,BOT_MODE_NONE)or{})do
  if Body(u)and u:CanBeSeen()and not ids[u:GetPlayerID()]then ids[u:GetPlayerID()]=true;a[#a+1]=u end
 end;return a
end
local function Wave(b,t)
 for _,c in ipairs(b:GetNearbyLaneCreeps(1600,false)or{})do if V(c)and D(c:GetLocation(),t:GetLocation())<1100 then return true end end;return false
end
-- Death state is public; this never queries an unseen hero's position.
local function PublicWindow(b,healthy)
 local ids=GetTeamPlayers(Enemy(b));if not ids or #ids==0 then return false end
 local alive=0;for _,id in ipairs(ids)do if IsHeroAlive(id)then alive=alive+1 end end
 return alive<=healthy-2
end
-- A barracks has no attack of its own. An already-arrived healthy local
-- group may use a visible unprotected barracks without a world-wide death lead.
-- Do not borrow this exception for towers, hidden/protected targets or fresh entry.
local function LocalBarracksCovered(b,t,friends,enemies,healthy)
 if healthy<3 or HP(b)<.65 or #enemies>healthy-2 then return false end
 local known=false;for i=0,5 do if t==GetBarracks(Enemy(b),i)then known=true;break end end
 if not known then return false end
 for _,tower in ipairs(b:GetNearbyTowers(1600,true)or{})do if V(tower)and GetUnitToUnitDistance(b,tower)<tower:GetAttackRange()+100 then
  local tank=tower:CanBeSeen()and tower:GetAttackTarget()or nil
  if not V(tank)or tank==b or tank:GetTeam()~=b:GetTeam()or HP(tank)<=.5 then return false end
 end end
 return true
end
local function AdvanceCovered(b,t)
 if Wave(b,t)then return true end
 local s=b._baseExec;local continuing=s and s.continuationUntil and DotaTime()<=s.continuationUntil
 if not s or not continuing and not s.member then return false end
 -- Known static structures may be approached through fog in a public advantage window.
 -- Attack orders still require actual visibility and attackability.
 local reveal=Building(b,t)and not t:CanBeSeen()
 if not Attackable(b,t)and not reveal then return false end
 local friends=Friends(b,1400);local enemies=Enemies(b,1400);local healthy=0
 for _,a in ipairs(friends)do if HP(a)>.65 then healthy=healthy+1 end end
 if healthy<2 or #enemies>=#friends or HP(b)<.65 then return false end
 -- An already-arrived owner can outlive the previous destruction window. A fresh
 -- decision requires a visible unprotected structure and a public numerical window;
 -- it never admits a new group, hidden approach or remote push task.
 if not continuing and not reveal and LocalBarracksCovered(b,t,friends,enemies,healthy)then return true end
 if not continuing and(reveal or healthy<3 or HP(b)<=.8 or not PublicWindow(b,healthy))then return false end
 if reveal then return healthy>=3 and HP(b)>.8 and PublicWindow(b,healthy)end
 local tank=t:GetAttackTarget();local covered=V(tank)and tank~=b and tank:GetTeam()==b:GetTeam()and HP(tank)>.5
 return covered or healthy>=3 and HP(b)>.8
end
-- Waiting owns neither a fresh chase nor a stranded survivor. A short loss-of-support
-- grace avoids thrashing when a nearby hero briefly changes modes or footing.
local WaitTowerExit
local function WaitSupportGone(b,s)
 local now=DotaTime()
 if now<(s.waitSupportScanAt or -999)then return s.waitSupportGone==true end
 s.waitSupportScanAt=now+.25
 for _,a in ipairs(Friends(b,1400))do
  if a~=b and HP(a)>.45 and a:GetActiveMode()~=BOT_MODE_RETREAT then s.waitSupportGone=false;return false end
 end
 s.waitSupportGone=true;return true
end
-- Standard-map T3/T4 bounds measured at 144 in native snapshots. Keep a
-- conservative hull if an engine radius is absent; larger valid radii win.
local function TowerAttackReach(b,tower)
 local radius=math.max(144,TargetRadius(tower));local own=b:GetBoundingRadius()
 if type(own)~='number'or own<0 or own~=own or own==math.huge then own=24 end
 return tower:GetAttackRange()+radius+own
end
local function WaitTowerThreat(b,s)
 local now=DotaTime()
 if now<(s.waitTowerScanAt or -999)then return V(s.waitTowerThreat)and s.waitTowerThreat or nil end
 s.waitTowerScanAt=now+.2;local closest,distance
 local recent=b:WasRecentlyDamagedByTower(1.2)
 for _,tower in ipairs(b:GetNearbyTowers(1600,true)or{})do
  if V(tower)and tower:CanBeSeen()then
   local d=GetUnitToUnitDistance(b,tower);local radius=TowerAttackReach(b,tower)
   if d<radius+60 and(tower:GetAttackTarget()==b or recent and d<radius+40)and(not distance or d<distance)then closest,distance=tower,d end
  end
 end
 s.waitTowerThreat=closest;return closest
end
local function ReleaseUnsupportedWait(b,s)
 if s.phase~='wait'then s.waitSupportLostAt=nil;return false end
 if not WaitSupportGone(b,s)or V(b._baseCombatTarget)and b._baseCombatTarget:CanBeSeen()then s.waitSupportLostAt=nil;return false end
 if s.waitTowerGoal or WaitTowerThreat(b,s)then return false end -- Finish a local tower exit first.
 local now=DotaTime();s.waitSupportLostAt=s.waitSupportLostAt or now
 if now-s.waitSupportLostAt<1.25 or Protected(b)then return false end
 Clear(b,'wait_support_lost_handoff');return true
end
local function Hold(b,s,why)
 local due=s.logged~='wait'or DotaTime()>=(s.logNext or -1)
 Phase(b,s,'wait',why)
 local escape=WaitTowerExit(b,s);if escape~=nil then return escape end
 if ReleaseUnsupportedWait(b,s)then return false end
 if due and why=='wave_or_safe_tank_required'and V(s.target)then
  local friends=Friends(b,1400);local healthy=0;for _,a in ipairs(friends)do if HP(a)>.65 then healthy=healthy+1 end end
  local seen=s.target:CanBeSeen()
  print('[BASE_COVERAGE] t='..DotaTime()..' pid='..b:GetPlayerID()..' wave='..tostring(Wave(b,s.target))..' continuation='..tostring(s.continuationUntil and DotaTime()<=s.continuationUntil or false)..' arrived='..#friends..' healthy='..healthy..' publicWindow='..tostring(PublicWindow(b,healthy))..' visibleEnemies='..#Enemies(b,1400)..' targetSeen='..tostring(seen)..' glyph='..tostring(seen and s.target:HasModifier('modifier_fountain_glyph')or false)..' backdoor='..tostring(seen and s.target:HasModifier('modifier_backdoor_protection_active')or false))
 end
 -- A native attack may resume after a previous protective stop. Re-check the
 -- actual target, with a bounded cancel, instead of trusting the old Lua flag.
 -- Try has already yielded while casting/channeling/queued/recent ability orders.
 local stale=Building(b,b:GetAttackTarget())
 if not s.waitStopped or stale and DotaTime()>=(s.waitStopAt or -999)+.5 then
  s.waitStopped=true;s.waitStopAt=DotaTime();b._baseOwnOrder=true
  if stale then b:Action_ClearActions(true)end
  b:Action_MoveToLocation(b:GetLocation());b._baseOwnOrder=nil
 end
 return true
end
local function Threat(b,list)
 local chosen,score
 for _,e in ipairs(list)do
  local dist=GetUnitToUnitDistance(b,e);local p=e:GetLocation();local fd=D(p,Fountain(b))
  local active=e:GetAttackTarget();local victim=V(active)and active:GetTeam()==b:GetTeam()and active:IsHero()
  local firing=false
  for _,a in ipairs(b:GetNearbyHeroes(1400,false,BOT_MODE_NONE)or{})do
   if Body(a)and a:WasRecentlyDamagedByHero(e,1.4)then firing=true;break end
  end
  local reach=b:GetAttackRange()+100
  for i=0,23 do local a=b:GetAbilityInSlot(i);if a and not a:IsHidden()and not a:IsPassive()and a:IsFullyCastable()then reach=math.max(reach,math.min(1200,a:GetCastRange()+100))end end
  local danger=dist<math.max(425,b:GetAttackRange()+100)or(victim or firing)and dist<math.max(1000,reach)or b:WasRecentlyDamagedByHero(e,.8)and dist<1100
  if danger and fd>1750 and Front.Allows(b,p)then local v=1500-dist+((victim or firing)and 350 or 0)+(e:IsChanneling()and 250 or 0)
   if not score or v>score then chosen,score=e,v end
  end
 end;return chosen
end
function X.Observe(b,window)
 if not Own(b)then if b and b._baseExec then Clear(b,'not_alive_body')end;return end
 local now=DotaTime();local f=GetAncient(Enemy(b));if not V(f)then if b._baseExec then Clear(b,'ancient_gone')end;return end
 Remember(b)
 local p=b:GetLocation();local distance=D(p,f:GetLocation());local sample=b._baseSample
 if sample and now>sample.at and now-sample.at<1 and D(p,sample.loc)>math.max(900,b:GetCurrentMovementSpeed()*(now-sample.at)+350)then
  if distance<3600 and (sample.distance>3500 or D(p,Fountain(b))<1900)then b._baseDisplacedUntil=now+3 end
 end
 if not sample or now-sample.at>=.2 then b._baseSample={at=now,loc=p,distance=distance}end
 local t=b:GetAttackTarget()
 if distance<4500 and Building(b,t)and GetUnitToUnitDistance(b,t)<b:GetAttackRange()+500 then b._baseIntentBuilding=t;b._baseIntentBuildingAt=now end
 if distance<4500 and (Push(b)or Building(b,t)and GetUnitToUnitDistance(b,t)<b:GetAttackRange()+500)then b._baseIntentAt=now end
 local s=b._baseExec
 -- Observe a destroyed objective before reacting to an ordinary mode transition.
 if s and s.target and not V(s.target)then s.progressAt=now;s.continuationUntil=now+18;s.target=nil end
 local defendMode=b:GetActiveMode()==BOT_MODE_DEFEND_TOWER_TOP or b:GetActiveMode()==BOT_MODE_DEFEND_TOWER_MID or b:GetActiveMode()==BOT_MODE_DEFEND_TOWER_BOT
 local continuing=s and s.continuationUntil and now<s.continuationUntil
 local urgentHome=defendMode and continuing and require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)
 if s and (distance>4050 or Travel(b)or defendMode and(not continuing or urgentHome))then Clear(b,'leave_or_other_task');return end
 -- A local building owner cannot retain the hero after a real escape off the
 -- base execution outline. Floor classes can repeat outside the base. Brief crossings and near-target
 -- footing recovery keep ownership; casting and live combat still own control.
 if s then
  local near=V(s.target)and GetUnitToUnitDistance(b,s.target)<=b:GetAttackRange()+TargetRadius(s.target)+600
  local departed=not Region(b,p,600)and not near
   and not s.exit and s.phase~='exit'and s.phase~='survival'
   and not Protected(b)and not V(b._baseCombatTarget)
  if departed then
   s.outsideAt=s.outsideAt or now
   if now-s.outsideAt>=.75 then Clear(b,'outside_base_handoff');return end
  else s.outsideAt=nil end
 end
 if s and HP(b)<.3 then s.exit=true end
 if s and b:GetActiveMode()==BOT_MODE_RETREAT then
  s.retreatAt=s.retreatAt or now;if HP(b)<.5 then s.exit=true;s.exitReason='low_hp_retreat' end
 elseif s then s.retreatAt=nil end
 if s and now-(s.progressAt or s.entered)>18 then Clear(b,'no_effective_progress');b._baseRetry=now+4;return end
 if not s then
  if distance>3300 or distance<100 or Travel(b)or HP(b)<.55 or now<(b._baseRetry or -1)or now<(b._baseDisplacedUntil or -1)
   or not b._baseIntentAt or now-b._baseIntentAt>5 or b:GetActiveMode()==BOT_MODE_RETREAT then return end
  if not OnBaseFloor(b,p)then return end
  if not Region(b,p,600)then return end
  local friends=Friends(b,1400);local ready=0;local wave=false
  for _,a in ipairs(friends)do
   local at=a:GetAttackTarget();if Push(a)or Building(a,at)or a._baseExec and a._baseExec.member then ready=ready+1 end
   if # (a:GetNearbyLaneCreeps(1100,false)or{})>0 then wave=true end
  end
  if #friends<2 or ready<1 or not wave or #Enemies(b,1300)>#friends then b._baseCandidateAt=nil;return end
  b._baseCandidateAt=b._baseCandidateAt or now
  -- The existing campaign has just checked this physically arrived cohort.
  -- Its live covered window can hand control to this same local owner without
  -- the old half-second delay letting native lane-front movement pull it downhill.
  local admitted=window and window.opportunity and window.assembled and window.lane==b.laneToPush
   and window.checked and now>=window.checked and now-window.checked<=.6
   and window.members[b:GetPlayerID()]and Building(b,window.target)
   and GetUnitToUnitDistance(b,window.target)<1600 and HP(b)>=.65
  if now-b._baseCandidateAt<.5 and not admitted then return end
  serial=serial+1;s={member=true,epoch=serial,entered=now,progressAt=now,lastLoc=p};b._baseExec=s;Phase(b,s,'select','original_local_push')
 end
 if V(s.target)then
  local hp=s.target:GetHealth();if s.targetHP and hp<s.targetHP-1 then s.progressAt=now;if s.continuationUntil then s.continuationUntil=now+18 end;if s.sideObjective==s.target then s.sideUntil=now+10 end end;s.targetHP=hp
 elseif s.target then s.progressAt=now;s.continuationUntil=now+18;s.target=nil end
 if s.lastLoc and D(p,s.lastLoc)>100 then s.progressAt=now;s.lastLoc=p end
 local en=Enemies(b,1400);b._baseCombatTarget=Threat(b,en)
end
-- Retain only an already-arrived local execution owner in an engine-supported mode.
-- Native push/farm movement is not a Lua order and cannot be caught by order wrappers.
function X.ModeDesire(b)
 X.Observe(b)
 if not Own(b)or not X.Active(b)or Travel(b)then return 0 end
 -- Yield an already acknowledged survival episode even before Try changes the phase.
 local exit=b._battleExit
 if exit and DotaTime()<(exit.untilTime or -999)then return 0 end
 local s=b._baseExec
 if ReleaseUnsupportedWait(b,s)then return 0 end
 -- Eligibility is re-evaluated by the scheduler itself. Waiting for Try to clear
 -- a stale phase would deadlock: no selected team_roam Think means no Try call.
 if s.phase=='combat'and(V(b._baseCombatTarget)or DotaTime()<(s.combatUntil or -1)and #Enemies(b,1400)>0)then return 0 end
 if s.phase=='survival'and(not require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,b:GetLocation())
  or b._staticLinkEscape or DotaTime()<(b._hazardExitUntil or -1)
  or b._battleExit and DotaTime()<b._battleExit.untilTime)then return 0 end
 if Protected(b)then return 0 end
 -- A real home threat yields the local owner before native defend-mode selection.
 if require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)then return 0 end
 return 1.01
end
function X.Active(b)return Own(b)and b._baseExec and b._baseExec.member or false end
local footworkPhases={select=true,building=true,finish=true,wait=true,exit=true}
function X.OwnsFootwork(b)
 return X.Active(b) and (b._baseOwnOrder or footworkPhases[b._baseExec.phase]) or false
end
-- Completing inventory is non-urgent while a healthy body still owns a local siege.
-- Real retreat, survival/exit and leaving the scope release this deferral immediately.
local inventoryPhases={select=true,building=true,finish=true,wait=true,combat=true}
function X.HoldInventoryTP(b)
 if not X.Active(b)or not X.InScope(b)or HP(b)<.65 or b:GetActiveMode()==BOT_MODE_RETREAT then return false end
 local s=b._baseExec;local exit=b._battleExit
 return not s.exit and inventoryPhases[s.phase]==true and not(exit and DotaTime()<(exit.untilTime or -1))
end
function X.InCombat(b)return X.Active(b)and V(b._baseCombatTarget)and b._baseExec.phase=='combat' or false end
function X.CombatTarget(b)return X.Active(b)and V(b._baseCombatTarget)and b._baseCombatTarget:CanBeSeen()and b._baseCombatTarget or nil end
-- A local alternative after two lanes are actually broken. No new push task is created.
local function LastLane(b,s,fort,friends)
 local enemy=Enemy(b);local broken=0;local remaining,remainingLane
 for _,v in ipairs({{TOWER_TOP_3,0},{TOWER_MID_3,2},{TOWER_BOT_3,4}})do
  local tower=GetTower(enemy,v[1]);local melee,ranged=GetBarracks(enemy,v[2]),GetBarracks(enemy,v[2]+1)
  if not V(tower)and not V(melee)and not V(ranged)then broken=broken+1
  else
   local t=V(tower)and tower or Attackable(b,melee)and melee or ranged
   if Attackable(b,t)and GetUnitToUnitDistance(b,t)<3000 then remaining=t;remainingLane=v[2]end
  end
 end
 if broken~=2 or not remaining then s.sideObjective=nil;s.sideUntil=nil;s.sideLane=nil;return nil end
 local healthy=0;local health,finishDamage=0,0
 for _,a in ipairs(friends)do
  if HP(a)>.65 then healthy=healthy+1 end;health=health+a:GetHealth()
  local damage=a:GetEstimatedDamageToTarget(true,fort,2,DAMAGE_TYPE_PHYSICAL)
  if type(damage)=='number'and damage==damage and damage>0 and damage<math.huge then finishDamage=finishDamage+damage end
 end
 -- Preserve the short, safe finish even if a side objective was previously selected.
 if fort:GetHealth()<finishDamage*.6 and require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,fort:GetLocation())then
  s.sideObjective=nil;s.sideUntil=nil;s.sideLane=nil;return nil
 end
 if s.sideLane==remainingLane and DotaTime()<(s.sideUntil or -1)then s.sideObjective=remaining;return remaining end
 if healthy<3 or HP(b)<.65 then s.sideObjective=nil;s.sideUntil=nil;s.sideLane=nil;return nil end
 -- Different viewing positions must not split the already assembled group.
 for _,a in ipairs(friends)do local o=a._baseExec
  if a~=b and o and o.member and not o.exit and o.sideLane==remainingLane and DotaTime()<(o.sideUntil or -1)then
   s.sideObjective=remaining;s.sideLane=remainingLane;s.sideUntil=o.sideUntil
   s.continuationUntil=math.max(s.continuationUntil or 0,DotaTime()+10);return remaining
  end
 end
 -- Only current, visible real enemies count. No enemy-location query through fog.
 local defenders,incoming=0,0
 for _,e in ipairs(Enemies(b,1600))do if D(e:GetLocation(),fort:GetLocation())<950 then
  defenders=defenders+1
  local damage=e:GetEstimatedDamageToTarget(true,b,4,DAMAGE_TYPE_ALL)
  if type(damage)=='number'and damage==damage and damage>0 and damage<math.huge then incoming=incoming+damage end
 end end
 local danger=not require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,fort:GetLocation())
  or defenders>=2 and(defenders>=healthy or incoming*healthy>health*.55)
 if not danger then s.sideObjective=nil;s.sideUntil=nil;s.sideLane=nil;return nil end
 -- Keep one target and the existing base owner while ordinary combat remains available.
 s.sideObjective=remaining;s.sideLane=remainingLane;s.sideUntil=DotaTime()+10
 s.continuationUntil=math.max(s.continuationUntil or 0,DotaTime()+10)
 return remaining
end
-- Rank only local continuation objectives after actual building progress.
-- A common arrived-group center avoids each body preferring its nearest lane.
local function ConversionObjective(b,s)
 local now=DotaTime()
 if not s.continuationUntil or now>=s.continuationUntil then return nil end
 local friends=Friends(b,1600);local healthy={};local x,y,speed=0,0,0
 for _,a in ipairs(friends)do if HP(a)>.65 then healthy[#healthy+1]=a;local p=a:GetLocation();x=x+p.x;y=y+p.y;speed=speed+a:GetCurrentMovementSpeed()end end
 if #healthy<2 or HP(b)<.65 or #Enemies(b,1400)>=#friends then return nil end
 local function Located(u)
  if not Building(b,u)or GetUnitToUnitDistance(b,u)>=3000 then return false end
  if not OnBaseFloor(b,u:GetLocation())then return false end
  return require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,u:GetLocation())
 end
 local function Legal(u)
  return Located(u)and(Attackable(b,u)or not u:CanBeSeen()and HP(b)>.8)
 end
 -- Only an already-arrived, healthy continuation cohort shares this local
 -- choice. Its lowest player ID provides one stable anchor; neither remote
 -- allies nor expired/escaping owners can start or redirect a macro push.
 local leader=b
 for _,a in ipairs(healthy)do local state=a._baseExec
  if state and state.member and not state.exit and state.phase~='survival'and state.phase~='exit'
   and state.continuationUntil and now<state.continuationUntil and a:GetPlayerID()<leader:GetPlayerID()then leader=a end
 end
 local function CurrentWindow(u,kind)
  if not Legal(u)or not u:CanBeSeen()then return false end
  return require(GetScriptDirectory()..'/FuncLib/systems/objective_value').Measure(b,u,healthy,
   require(GetScriptDirectory()..'/FuncLib/func_utils'),
   require(GetScriptDirectory()..'/FuncLib/systems/objective_status').Read(b),
   {kind=kind,continuing=true,retainCohort=true,freshProgress=now-(s.progressAt or-999)<=18,
    homeUrgent=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)})~=nil
 end
 local shared=leader~=b and leader._baseExec or nil
 if shared and CurrentWindow(shared.convertTarget,shared.convertKind)then
  if s.convertTarget~=shared.convertTarget then
   print('[BASE_OBJECTIVE] t='..now..' pid='..b:GetPlayerID()..' epoch='..s.epoch..' kind='..tostring(shared.convertKind)..' reason=arrived_leader leader='..leader:GetPlayerID()..' target='..shared.convertTarget:GetUnitName())
  end
  s.convertTarget=shared.convertTarget;s.convertKind=shared.convertKind;s.convertUntil=now+6;s.convertProtectedAt=nil
  s.finishing=shared.convertKind=='ancient';return s.convertTarget
 end
 -- A short visible glyph must not bounce an arrived group between structures.
 -- This preserves only the objective; Try still holds all movement/attacks while protected.
 if Located(s.convertTarget)and s.convertTarget:CanBeSeen()and s.convertTarget:HasModifier('modifier_fountain_glyph')then
  s.convertProtectedAt=s.convertProtectedAt or now
  if now-s.convertProtectedAt<4 then s.finishing=s.convertKind=='ancient';return s.convertTarget end
 elseif Attackable(b,s.convertTarget)then s.convertProtectedAt=nil end
 if CurrentWindow(s.convertTarget,s.convertKind)then s.finishing=s.convertKind=='ancient';return s.convertTarget end
 if Legal(s.target)and Attackable(b,s.target)then return nil end
 local public=require(GetScriptDirectory()..'/FuncLib/systems/objective_status').Read(b)
 local value=require(GetScriptDirectory()..'/FuncLib/systems/objective_value')
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 local homeUrgent=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)
 local enemy=Enemy(b);local candidates={};local function Add(u,kind,tax,fallback)
  if not Legal(u)or not u:CanBeSeen()then return end
  local assessment=value.Measure(b,u,healthy,Fu,public,{kind=kind,continuing=true,retainCohort=true,
   freshProgress=now-(s.progressAt or-999)<=18,homeUrgent=homeUrgent})
  if not assessment then return end
  candidates[#candidates+1]={unit=u,kind=kind,score=assessment.score,window=assessment.kind}
 end
 local opened=false
 for _,v in ipairs({{TOWER_TOP_3,TOWER_TOP_2,0},{TOWER_MID_3,TOWER_MID_2,2},{TOWER_BOT_3,TOWER_BOT_2,4}})do
  local tower=GetTower(enemy,v[1]);if not V(tower)then opened=true end
  if not V(GetTower(enemy,v[2]))then
   if V(tower)then Add(tower,'tier3',0,10)
   else Add(GetBarracks(enemy,v[3]),'melee_rax',-3,9);Add(GetBarracks(enemy,v[3]+1),'ranged_rax',-1,9)end
  end
 end
 local t4a,t4b=GetTower(enemy,TOWER_BASE_1),GetTower(enemy,TOWER_BASE_2)
 if opened then Add(t4a,'tier4',6,12);Add(t4b,'tier4',6,12)end
 if not V(t4a)and not V(t4b)then Add(GetAncient(enemy),'ancient',-5,20)end
 local best;for _,c in ipairs(candidates)do if not best or c.score<best.score then best=c end end
 if not best then s.convertTarget=nil;s.convertKind=nil;return nil end
 s.convertTarget=best.unit;s.convertProtectedAt=nil;s.convertKind=best.kind;s.convertUntil=now+6;s.finishing=best.kind=='ancient'
 print('[BASE_OBJECTIVE] t='..now..' pid='..b:GetPlayerID()..' epoch='..s.epoch..' kind='..best.kind..' score='..best.score..' target='..best.unit:GetUnitName())
 return best.unit
end
local function Pick(b,s)
 local converted=ConversionObjective(b,s);if converted then return converted end
 local enemy=Enemy(b);local f=GetAncient(enemy)
 local t4a,t4b=GetTower(enemy,TOWER_BASE_1 or 9),GetTower(enemy,TOWER_BASE_2 or 10)
 if not V(t4a)and not V(t4b)and Attackable(b,f)then
  local side=LastLane(b,s,f,Friends(b,1600))
  if side then s.finishing=false;return side end
  s.finishing=true;return f
 end
 s.finishing=false
 -- A visible, temporary glyph preserves this arrived owner's objective.
 -- Try still holds every attack and approach while the native protection exists.
 if Building(b,s.target)and s.target:CanBeSeen()and s.target:HasModifier('modifier_fountain_glyph')then return s.target end
 local intent=b._baseIntentBuilding
 if not Building(b,s.target)and Building(b,intent)and DotaTime()-(b._baseIntentBuildingAt or -999)<5
  and intent:CanBeSeen()and intent:HasModifier('modifier_fountain_glyph')then return intent end
 -- Already committed local owners share the lowest-ID arrived owner's legal
 -- objective. No remote ally can start a task; unprotected local coverage still applies.
 local leader=b
 for _,a in ipairs(Friends(b,1600))do local o=a._baseExec
  if a~=b and o and o.member and not o.exit and o.phase~='exit'and o.phase~='survival'
   and a:GetPlayerID()<leader:GetPlayerID()and Attackable(b,o.target)
   and GetUnitToUnitDistance(b,o.target)<2600 and AdvanceCovered(b,o.target)then leader=a end
 end
 if leader~=b then return leader._baseExec.target end
 if Attackable(b,s.target)then return s.target end
 local friends=Friends(b,1600)
 for _,a in ipairs(friends)do local o=a._baseExec
  if a~=b and o and o.member and Attackable(b,o.target)and D(b:GetLocation(),o.target:GetLocation())<2600 then return o.target end
 end
 local target,cost
 local function Add(u,value)
  if Attackable(b,u)then local d=GetUnitToUnitDistance(b,u);if d<3000 then local n=d+value;if not cost or n<cost then target,cost=u,n end end end
 end
 for _,v in ipairs({{TOWER_TOP_3,0},{TOWER_MID_3,2},{TOWER_BOT_3,4}})do
  local tower=GetTower(enemy,v[1]);if V(tower)then Add(tower,250)
  else for i=v[2],v[2]+1 do Add(GetBarracks(enemy,i),0)end end
 end
 if not target then Add(t4a,900);Add(t4b,900)end
 if not target and s.continuationUntil and DotaTime()<s.continuationUntil then
  local function WaitFor(u,hiddenAllowed)
   if Building(b,u)and(u:CanBeSeen()or hiddenAllowed)then local d=GetUnitToUnitDistance(b,u);if d<3000 and(not cost or d<cost)then target,cost=u,d end end
  end
  for _,lane in ipairs({{TOWER_TOP_3,TOWER_TOP_2,0},{TOWER_MID_3,TOWER_MID_2,2},{TOWER_BOT_3,TOWER_BOT_2,4}})do
   local tower=GetTower(enemy,lane[1]);local unlocked=not V(GetTower(enemy,lane[2]))
   if V(tower)then WaitFor(tower,unlocked)
   else WaitFor(GetBarracks(enemy,lane[3]),unlocked);WaitFor(GetBarracks(enemy,lane[3]+1),unlocked)end
  end
  WaitFor(t4a,true);WaitFor(t4b,true)
  if not V(t4a)and not V(t4b)then WaitFor(f,true)end
 end
 -- Keep the existing local objective long enough to stop its native attack
 -- and reconsider as actual backdoor protection changes. Never attack it here.
 if not target and Building(b,s.target)and s.target:CanBeSeen()and s.target:HasModifier('modifier_backdoor_protection_active')then return s.target end
 return target
end
-- If one retained objective lacks local coverage, prefer an already-legal covered
-- base structure under this same owner. Never replace glyph/steal protection with
-- an attack, select through fog, open a new lane task or loosen a movement guard.
-- A conversion already agreed by an arrived healthy cohort must not split
-- because this body briefly lacks the selected tower's wave/tank coverage.
-- Retain only the objective; all existing wait/combat/retreat gates still run.
local function KeepContinuationCohort(b,s,target,friends)
 local now=DotaTime()
 local function Reset()s.cohortTarget=nil;s.cohortHoldUntil=nil;return false end
 if s.convertTarget~=target or not s.continuationUntil or now>=s.continuationUntil
  or not Attackable(b,target)or not OnBaseFloor(b,target:GetLocation())
  or HP(b)<.65 or b:WasRecentlyDamagedByAnyHero(1.2)then return Reset()end
 local healthy,committed,attacking=0,0,0
 for _,a in ipairs(friends)do
  if HP(a)>.65 then
   healthy=healthy+1;local o=a._baseExec
   if a~=b and o and o.member and not o.exit and not a:IsDisarmed()
    and(o.phase=='select'or o.phase=='building'or o.phase=='finish'or o.phase=='wait')
    and(o.target==target or o.convertTarget==target)then
    committed=committed+1
    if a:GetAttackTarget()==target and GetUnitToUnitDistance(a,target)<=a:GetAttackRange()+TargetRadius(target)+96 then attacking=attacking+1 end
   end
  end
 end
 if healthy<3 or committed<2 or not PublicWindow(b,healthy)or #Enemies(b,1400)>=#friends then return Reset()end
 if s.cohortTarget~=target then s.cohortTarget=target;s.cohortHoldUntil=now+4 end
 return attacking>0 or now<=s.cohortHoldUntil
end
local function CoveredAlternative(b,s,blocked)
 local friends=Friends(b,1600);local x,y=0,0
 for _,a in ipairs(friends)do local p=a:GetLocation();x=x+p.x;y=y+p.y end
 if #friends<2 then return nil end
 if KeepContinuationCohort(b,s,blocked,friends)then return nil end
 local anchor=Vector(x/#friends,y/#friends,b:GetLocation().z)
 local function Legal(u)return u~=blocked and Attackable(b,u)and GetUnitToUnitDistance(b,u)<3000
  and OnBaseFloor(b,u:GetLocation())and AdvanceCovered(b,u)end
 local shared,leader
 for _,a in ipairs(friends)do local o=a._baseExec
  if a~=b and o and o.member and not o.exit and Legal(o.target)and(not leader or a:GetPlayerID()<leader)then shared=o.target;leader=a:GetPlayerID()end
 end
 if shared then return shared end
 local enemy=Enemy(b);local target,cost;local opened=false
 local function Add(u,tax)
  if Legal(u)then local value=D(anchor,u:GetLocation())+tax
   if not cost or value<cost then target,cost=u,value end
  end
 end
 for _,v in ipairs({{TOWER_TOP_3,TOWER_TOP_2,0},{TOWER_MID_3,TOWER_MID_2,2},{TOWER_BOT_3,TOWER_BOT_2,4}})do
  local tower=GetTower(enemy,v[1]);if not V(tower)then opened=true end
  if not V(GetTower(enemy,v[2]))then
   if V(tower)then Add(tower,250)else Add(GetBarracks(enemy,v[3]),0);Add(GetBarracks(enemy,v[3]+1),0)end
  end
 end
 if opened then Add(GetTower(enemy,TOWER_BASE_1),900);Add(GetTower(enemy,TOWER_BASE_2),900)end
 return target
end
-- Assault paths may enter the selected tower's range only with a real wave and local support.
local function Path(b,p,t,assault,origin,escapeStart)
 local here=origin or b:GetLocation();local f=Fountain(b)
 local startLabel=GetHeightLevel and GetHeightLevel(here)
 local floor=assault and FloorLabel(b)
 if assault and GetHeightLevel and floor==nil then return false end
 -- A short, contiguous occupied-start prefix may rejoin the base floor.
 -- It may not turn into another off-floor corridor. Footing recovery keeps
 -- its stricter original same-class/192-unit exception instead.
 local floorReached=not GetHeightLevel or startLabel==floor
 local initialBlocked=escapeStart and not IsLocationPassable(here)and D(here,p)<=192
 if escapeStart and(not initialBlocked or not IsLocationPassable(p))then return false end
 local reachedPassable=not initialBlocked
 for i=1,6 do local q=Vector(here.x+(p.x-here.x)*i/6,here.y+(p.y-here.y)*i/6,here.z)
  local passable=IsLocationPassable(q)
  if not passable and(not initialBlocked or reachedPassable)then return false end
  if passable then reachedPassable=true end
  local radius=D(q,f);local start=D(here,f)
  if radius<math.min(1800,start)-1 or start<1800 and radius<start-1 then return false end
  if assault and GetHeightLevel then
   local label=GetHeightLevel(q)
   if escapeStart then
    if label~=startLabel then return false end
   elseif label==floor then floorReached=true
   elseif floorReached or label~=startLabel or D(here,q)>192 then return false end
  end
  if not require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,q)then return false end
 end
 if assault and GetHeightLevel and not escapeStart and not floorReached then return false end
 for _,tower in ipairs(b:GetNearbyTowers(1600,true)or{})do if V(tower)then
  local r=tower:GetAttackRange()+100;local was=D(here,tower:GetLocation());local after=D(p,tower:GetLocation())
  if after<r and after<was-25 then
   local tank=tower:GetAttackTarget();local covered=V(tank)and tank:GetTeam()==b:GetTeam()and tank~=b
   if not assault or not V(t)or not AdvanceCovered(b,t)or #Friends(b,1200)<2 or not covered and HP(b)<.7 then return false end
  end
 end end;return true
end
-- Escape only the hero's actual occupied blocked start cell. Ordinary paths stay strict.
-- A short direct move avoids the native pathfinder routing this local recovery down a ramp.
local function FootingExit(b,t)
 local here=b:GetLocation();if IsLocationPassable(here)then return nil end
 local tp=t:GetLocation();local dx,dy=tp.x-here.x,tp.y-here.y;local length=math.max(1,D(here,tp));local height=GetHeightLevel(here)
 for _,radius in ipairs({64,96,128,160,192})do local best,cost
  for _,angle in ipairs({0,.7854,-.7854,1.5708,-1.5708,2.3562,-2.3562,math.pi})do
   local q=Vector(here.x+(dx*math.cos(angle)-dy*math.sin(angle))/length*radius,here.y+(dx*math.sin(angle)+dy*math.cos(angle))/length*radius,here.z)
   if Region(b,q,350)and GetHeightLevel(q)==height and Path(b,q,t,true,nil,true)then
    local n=D(q,tp);if not cost or n<cost then best,cost=q,n end
   end
  end
  if best then return best end
 end
end
X.SafePath=Path
local function Step(b,to,t,assault,origin)
 local here=origin or b:GetLocation();local dist=D(here,to);local length=math.max(1,dist);local best,score
 for _,a in ipairs({0,.35,-.35,.7,-.7,1.05,-1.05})do
  local dx,dy=to.x-here.x,to.y-here.y;local n=math.min(420,dist)
  local p=Vector(here.x+(dx*math.cos(a)-dy*math.sin(a))/length*n,here.y+(dx*math.sin(a)+dy*math.cos(a))/length*n,here.z)
  if Path(b,p,t,assault,here)then local v=D(p,to);if not score or v<score then best,score=p,v end end
 end;return best
end
-- A retreat may need to skirt the still-standing tower footprint before it
-- can head home. Keep the existing path/tower/fountain/hazard guards, and use
-- the wider fan only when the ordinary forward step has no legal result.
local function ExitStep(b,to)
 local q=Step(b,to,nil,false);if q then return q end
 local here=b:GetLocation();local dx,dy=to.x-here.x,to.y-here.y;local length=math.max(1,D(here,to))
 for _,radius in ipairs({192,288,420})do
  local best,score
  for _,a in ipairs({1.4,-1.4,1.8,-1.8,2.2,-2.2,math.pi})do
   local p=Vector(here.x+(dx*math.cos(a)-dy*math.sin(a))/length*radius,here.y+(dx*math.sin(a)+dy*math.cos(a))/length*radius,here.z)
   if Path(b,p,nil,false)then local n=D(p,to);if not score or n<score then best,score=p,n end end
  end
  if best then return best end
 end
end
-- Short two-leg detour when a destroyed structure still blocks the local grid.
-- Both legs use the unchanged path guards; ownership and objective stay local.
local function Detour(b,t,reach)
 local here=b:GetLocation();local tp=t:GetLocation();local dx,dy=tp.x-here.x,tp.y-here.y;local n=math.max(1,D(here,tp))
 local radius=math.max(100,reach-30)
 for _,turn in ipairs({1.4,-1.4,1.8,-1.8,2.2,-2.2,2.6,-2.6,math.pi})do
  local q=Vector(here.x+(dx*math.cos(turn)-dy*math.sin(turn))/n*420,here.y+(dx*math.sin(turn)+dy*math.cos(turn))/n*420,here.z)
  if Region(b,q,600)and Path(b,q,t,true)then
   for _,a in ipairs({0,.6,-.6,1.2,-1.2,1.8,-1.8,math.pi})do
    local goal=Vector(tp.x+(-dx*math.cos(a)+dy*math.sin(a))/n*radius,tp.y+(-dx*math.sin(a)-dy*math.cos(a))/n*radius,here.z)
    if IsLocationPassable(goal)then
     local nextPoint=Step(b,goal,t,true,q)
     if nextPoint and D(nextPoint,goal)<D(q,goal)-40 then return q,goal end
    end
   end
  end
 end
end
local function OrderLog(b,s,kind,target,point)
 if DotaTime()<(s.orderLogNext or -1)then return end;s.orderLogNext=DotaTime()+1
 local p=point or target and target:GetLocation()or b:GetLocation()
 print('[BASE_ORDER] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..s.phase..' epoch='..s.epoch..' owner='..s.owner..' action='..kind..' x='..math.floor(p.x)..' y='..math.floor(p.y)..' target='..(V(target)and target:GetUnitName()or'none'))
end
local function Issue(b,s,target,point,reason,direct)
 if DotaTime()<(s.nextOrder or -1)then return true end
 b._baseOwnOrder=true;s.owner=reason
 if point then
  if not s.move or D(point,s.move)>80 or DotaTime()>(s.moveAt or -1)+.8 then if direct then b:Action_MoveDirectly(point)else b:Action_MoveToLocation(point)end;OrderLog(b,s,direct and'direct_footing'or'move',nil,point);s.move=point;s.moveAt=DotaTime();s.attackTarget=nil end
 elseif b:GetAttackTarget()~=target and(s.attackTarget~=target or DotaTime()>(s.attackAt or -1)+math.max(1.2,b:GetSecondsPerAttack()+.3))then b:Action_AttackUnit(target,false);OrderLog(b,s,'attack',target,nil);s.move=nil;s.attackTarget=target;s.attackAt=DotaTime()end
 b._baseOwnOrder=nil;s.nextOrder=DotaTime()+.25;s.owner=reason
 return true
end
-- Reuse this owner's existing local path guards. Never create a separate retreat
-- controller or wait at a tower's attack point while its cover condition is false.
WaitTowerExit=function(b,s)
 local tower=WaitTowerThreat(b,s);local goal=s.waitTowerGoal;local here=b:GetLocation()
 if not tower and not goal then return nil end
 if goal and not tower and not V(s.target)then Clear(b,'wait_tower_target_lost_handoff');return false end
 if goal and not tower and AdvanceCovered(b,s.target)then s.waitTowerGoal=nil;s.waitTowerBestDistance=nil;s.waitTowerProgressAt=nil;s.waitTowerAttemptAt=nil;return nil end
 if goal and D(here,goal)<190 and not tower then Clear(b,'wait_tower_safe_handoff');return false end
 if not goal then
  local origin=tower:GetLocation();local d=math.max(1,D(here,origin));local radius=TowerAttackReach(b,tower)+260
  goal=Vector(origin.x+(here.x-origin.x)/d*radius,origin.y+(here.y-origin.y)/d*radius,here.z)
  s.waitTowerGoal=goal;s.waitStopped=nil;s.move=nil;s.nextOrder=nil;s.waitTowerBestDistance=nil;s.waitTowerProgressAt=nil;s.waitTowerAttemptAt=nil
 end
 -- Orders are not movement. Count only consecutive unprotected attempts;
 -- channeling or another legitimate owner may leave a gap between callbacks.
 local now=DotaTime();local remaining=D(here,goal)
 if not s.waitTowerBestDistance or now-(s.waitTowerAttemptAt or now)>.6 or remaining<s.waitTowerBestDistance-30 then
  s.waitTowerBestDistance=remaining;s.waitTowerProgressAt=now
 elseif now-(s.waitTowerProgressAt or now)>1.25 then Clear(b,'wait_tower_motion_stalled_handoff');return false end
 s.waitTowerAttemptAt=now
 local q=Step(b,goal,nil,false)
 if not q or D(here,q)<30 then Clear(b,'wait_tower_no_safe_step');return false end
 return Issue(b,s,nil,q,'wait_tower_exit')
end
-- Separation is one bounded retreat episode, not a frame-by-frame vote.
-- A temporarily missing enemy or one ally crossing the radius cannot reverse it.
-- Resume building selection only after a real healthy cohort has reassembled.
function X.SeparatedExit(s,now,friendCount,enemyCount,healthy)
 if friendCount<=1 and enemyCount>=2 then
  s.separationExitAt=s.separationExitAt or now
  s.separationExitUntil=math.max(s.separationExitUntil or now,now+2)
  s.separationSafeAt=nil
 end
 if not s.separationExitAt then return false end
 if friendCount>=2 and enemyCount<=friendCount and healthy then
  s.separationSafeAt=s.separationSafeAt or now
 else s.separationSafeAt=nil end
 if now>=(s.separationExitUntil or now)and s.separationSafeAt and now-s.separationSafeAt>=1 then
  s.separationExitAt,s.separationExitUntil,s.separationSafeAt=nil,nil,nil
  s.move,s.attackTarget,s.nextOrder=nil,nil,nil
  return false
 end
 return true
end
function X.Try(b,window)
 X.Observe(b,window);local s=b and b._baseExec;if not s or not s.member or b._baseOwnOrder then return false end
 if Protected(b)then if Own(b)then ClearApproach(s)end;return false end
 if b._enigmaCombo or b._invokerPlan or DotaTime()<(b._ohaAbilityOrderAt or -999)+.3 then return false end
 if not require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,b:GetLocation())then Phase(b,s,'survival','current_point_danger');return false end
 if b._staticLinkEscape or DotaTime()<(b._hazardExitUntil or -1)or b._battleExit and DotaTime()<b._battleExit.untilTime then Phase(b,s,'survival','hazard_or_lost_fight');return false end
 if s.phase=='wait'then local escape=WaitTowerExit(b,s);if escape~=nil then return escape end;if ReleaseUnsupportedWait(b,s)then return false end end
 local now=DotaTime();local f=GetAncient(Enemy(b));local here=b:GetLocation();local friends=Friends(b,1400);local en=Enemies(b,1400)
 if b:GetActiveMode()==BOT_MODE_RETREAT and not s.exit and(b:WasRecentlyDamagedByAnyHero(1.2)or #en>#friends)then Phase(b,s,'combat','original_retreat_under_actual_threat');s.combatUntil=now+.8;return false end
 if not s.exit then
  local formExit=require(GetScriptDirectory()..'/FuncLib/systems/dragon_form_window').ExitReason(b,s.target or b:GetAttackTarget())
  if formExit then s.exit=true;s.exitReason=formExit end
 end
 if D(here,Fountain(b))<1750 then s.deepExit=true end
 if s.deepExit and D(here,Fountain(b))>2050 then s.deepExit=nil end
 local recoveredFriends=0;for _,a in ipairs(friends)do if HP(a)>.55 then recoveredFriends=recoveredFriends+1 end end
 local separatedExit=X.SeparatedExit(s,now,#friends,#en,HP(b)>.55 and recoveredFriends>=2)
 if s.exit or s.deepExit or separatedExit then
  Phase(b,s,'exit',s.exitReason or'unsafe_or_separated');local home=GetAncient(b:GetTeam());local q=V(home)and ExitStep(b,home:GetLocation())
  if not q then Clear(b,'exit_no_safe_step_handoff');b._baseRetry=now+4;return false end
  local remaining=V(home)and D(here,home:GetLocation())or 0
  if not s.exitBest or now-(s.exitAttemptAt or now)>.6 or remaining<s.exitBest-35 then
   s.exitBest=remaining;s.exitProgressAt=now
  elseif now-(s.exitProgressAt or now)>1.25 then Clear(b,'exit_motion_stalled_handoff');b._baseRetry=now+4;return false end
  s.exitAttemptAt=now;Issue(b,s,nil,q,'exit')
  if D(here,f:GetLocation())>3500 or #en==0 and HP(b)>.55 and not s.exit and not s.deepExit and not separatedExit then Clear(b,'recovered_outside')end
  return q~=nil
 end
 local target=Pick(b,s)
 if not s.finishing and Attackable(b,target)and not AdvanceCovered(b,target)then
  local alternate=CoveredAlternative(b,s,target)
  if alternate then
   if s.target~=alternate then print('[BASE_COVERED_TARGET] t='..now..' pid='..b:GetPlayerID()..' epoch='..s.epoch..' from='..target:GetUnitName()..' to='..alternate:GetUnitName()..' reason=existing_local_coverage')end
   target=alternate;s.convertTarget=nil;s.convertKind=nil;s.convertUntil=nil;s.convertProtectedAt=nil;s.finishing=false
  end
 end
 if target~=s.target then s.target=target;s.targetHP=V(target)and target:GetHealth()or nil;s.progressAt=now end
 -- Snapshot once: changing native damage estimates inside a comparator can
 -- violate table.sort's ordering contract. Invalid estimates tie at zero.
 local ranks={}
 for index,a in ipairs(friends)do
  local damage=a:GetEstimatedDamageToTarget(true,target or f,2,DAMAGE_TYPE_PHYSICAL)
  if type(damage)~='number'or damage~=damage or damage==math.huge or damage==-math.huge or damage<0 then damage=0 end
  ranks[#ranks+1]={unit=a,damage=damage,pid=a:GetPlayerID(),index=index}
 end
 table.sort(ranks,function(a,c)
  if a.damage~=c.damage then return a.damage>c.damage end
  if a.pid~=c.pid then return a.pid<c.pid end
  return a.index<c.index
 end)
 local builders={};for _,rank in ipairs(ranks)do builders[#builders+1]=rank.unit end
 local chosen={};local ids={}
 for _,a in ipairs(friends)do local state=a._baseExec;if state and state.builder and HP(a)>.45 and not state.exit and #chosen<2 then chosen[#chosen+1]=a;ids[a:GetPlayerID()]=true end end
 for _,a in ipairs(builders)do if #chosen<2 and not ids[a:GetPlayerID()]then chosen[#chosen+1]=a;ids[a:GetPlayerID()]=true end end
 local main=ids[b:GetPlayerID()]or false;s.builder=main
 local threat=X.CombatTarget(b)
 -- Protectors may engage a nearby visible ranged threat before it fires; builders
 -- retain the structure. This is bounded to the already assembled base group.
 if not threat and not main and #friends>=3 and #en<#friends and HP(b)>.55 then
  local reach=math.max(425,b:GetAttackRange()+80)
  for i=0,23 do local a=b:GetAbilityInSlot(i);if a and not a:IsHidden()and not a:IsPassive()and a:IsFullyCastable()then reach=math.max(reach,math.min(1000,a:GetCastRange()))end end
  for _,e in ipairs(en)do
   if Front.Allows(b,e:GetLocation())and GetUnitToUnitDistance(b,e)<=reach and D(e:GetLocation(),Fountain(b))>1850 and(e:GetAttackRange()>=500 or HP(e)<.4)then threat=e;b._baseCombatTarget=e;break end
  end
 end
 local allyUnderFire=false
 if threat then for _,a in ipairs(friends)do
  if a~=b and a:WasRecentlyDamagedByHero(threat,1.4)and HP(a)<.65 and GetUnitToUnitDistance(b,threat)<=math.max(650,b:GetAttackRange()+100)then allyUnderFire=true;break end
 end end
 if threat and main and not allyUnderFire and threat:GetAttackTarget()~=b and not b:WasRecentlyDamagedByHero(threat,.8)and GetUnitToUnitDistance(b,threat)>425 and not threat:IsChanneling()then threat=nil end
 if threat then
  local finish=s.finishing and V(target)and target:GetHealth()<b:GetEstimatedDamageToTarget(true,target,2,DAMAGE_TYPE_PHYSICAL)*#friends*.6
  if not finish or HP(b)<.6 or threat:IsChanneling()then s.waitAt=nil;Phase(b,s,'combat','near_visible_threat');s.combatUntil=now+.8;return false end
 end
 if now<(s.combatUntil or -1)and #en>0 then Phase(b,s,'combat','brief_handoff_hold');return false end
 -- Once no local visible threat remains, take back execution immediately.
 -- Native combat may still carry a pursuit order; stale Lua order caches do not own it.
 if s.phase=='combat'then s.move=nil;s.attackTarget=nil;s.nextOrder=nil;s.routeHeld=nil;s.waitStopped=nil end
 if not target then
  if Building(b,b:GetAttackTarget())and not s.noTargetStopped then
   s.noTargetStopped=true;b._baseOwnOrder=true;b:Action_MoveToLocation(here);b._baseOwnOrder=nil
  end
  Phase(b,s,'wait','no_attackable_building');s.waitAt=s.waitAt or now
  if now-s.waitAt>3 then Clear(b,'no_valid_target');b._baseRetry=now+3 end;return false
 end;s.waitAt=nil;s.noTargetStopped=nil
 if not Attackable(b,target)then
  local continuing=s.continuationUntil and now<s.continuationUntil
  if not target:CanBeSeen()and continuing and AdvanceCovered(b,target)then
   if not s.revealUntil then s.revealUntil=now+12;print('[BASE_REVEAL] t='..now..' pid='..b:GetPlayerID()..' epoch='..s.epoch..' target='..target:GetUnitName()..' reason=continuation_known_structure covered=true')end
   if now<s.revealUntil then s.continuationUntil=math.max(s.continuationUntil,s.revealUntil)
    -- Continue below only to move and reveal the known structure; never attack fog.
   else return Hold(b,s,'reveal_timeout')end
  else return Hold(b,s,'building_protected')end
 else s.revealUntil=nil end
 if #en>#friends or HP(b)<.45 then Phase(b,s,'combat','local_defence_needed');s.combatUntil=now+.8;return false end
 local rate=b:GetEstimatedDamageToTarget(true,target,2,DAMAGE_TYPE_PHYSICAL)/2
 if b:WasRecentlyDamagedByAnyHero(.8)and s.hpAt and now>s.hpAt+.25 then
  local loss=math.max(0,(s.hp-b:GetHealth())/math.max(.25,now-s.hpAt))
  if loss>0 and b:GetHealth()/loss<3 then s.exit=true;return X.Try(b)end
 end
 if not s.hpAt or now>s.hpAt+.5 then s.hpAt=now;s.hp=b:GetHealth()end
 if not s.finishing and not AdvanceCovered(b,target)then return Hold(b,s,'wave_or_safe_tank_required')end
 local reach=b:GetAttackRange()+b:GetBoundingRadius()+TargetRadius(target)-25
 local distance=GetUnitToUnitDistance(b,target)
 local bodyCount=0;for _,a in ipairs(friends)do if HP(a)>.45 then bodyCount=bodyCount+1 end end
 if bodyCount<2 then Phase(b,s,'wait','not_enough_arrived');return false end
 -- Native attack collision may settle a few units outside our conservative stand.
 -- Preserve that selected attack only within 10 units of the full measured reach.
 local selectedNativeAttack=b:GetAttackTarget()==target and distance<=reach+35
 -- Restart within the full measured attack footprint after a protective stop;
 -- a short move can otherwise complete before the conservative stand is reached.
 if (distance<=reach+25 or selectedNativeAttack)and target:CanBeSeen()then
  Phase(b,s,s.finishing and 'finish' or 'building','local_original_commit')
  if D(here,Fountain(b))<1800 then s.exit=true;return false end
  -- A legal attack has no approach-route failure. Do not carry an old wait
  -- deadline across resumed attacks into a later move or casting handoff.
  s.blockedAt=nil;s.pathReadyAt=nil;s.routeHeld=nil;ClearApproach(s);s.approachRecoveries=nil
  return Issue(b,s,target,nil,'building_attack')
 end
 local dx,dy=here.x-target:GetLocation().x,here.y-target:GetLocation().y;local n=math.max(1,math.sqrt(dx*dx+dy*dy))
 local stand=Vector(target:GetLocation().x+dx/n*math.max(100,reach-30),target:GetLocation().y+dy/n*math.max(100,reach-30),here.z)
 if s.routeTarget~=target then s.via=nil;s.attackStand=nil;s.attackStandUntil=nil;s.detourPoint=nil;s.detourUntil=nil;s.detourTryAt=nil;s.routeTarget=target end
 if s.via and D(here,s.via)<280 then s.via=nil end
 -- A blocked closest stand is not proof that the structure has no safe approach.
 -- Keep a short-lived alternative under this same owner; all original path guards apply.
 if s.attackStand and now>=(s.attackStandUntil or -1)then s.attackStand=nil end
 if s.detourPoint and(D(here,s.detourPoint)<70 or now>=(s.detourUntil or -1))then s.detourPoint=nil end
 local point=Step(b,s.detourPoint or s.attackStand or s.via or stand,target,true)
 if not point and distance<=700 then
  local alternate,cost
  for _,a in ipairs({.6,-.6,1.2,-1.2,1.8,-1.8,math.pi})do
   local radius=math.max(100,reach-30)
   local q=Vector(target:GetLocation().x+(dx*math.cos(a)-dy*math.sin(a))/n*radius,target:GetLocation().y+(dx*math.sin(a)+dy*math.cos(a))/n*radius,here.z)
   local travel=D(here,q)
   if travel>1 and Path(b,q,target,true)and(not cost or travel<cost)then alternate,cost=q,travel end
  end
  if alternate then
   point=Step(b,alternate,target,true)
   if point then s.attackStand=alternate;s.attackStandUntil=now+1.5;print('[BASE_STAND] t='..now..' pid='..b:GetPlayerID()..' epoch='..s.epoch..' reason=blocked_nearest_stand x='..math.floor(alternate.x)..' y='..math.floor(alternate.y))end
  end
 end
 if not point and distance<=700 and now>=(s.detourTryAt or -1)then
  s.detourTryAt=now+.5
  local waypoint,goal=Detour(b,target,reach)
  if waypoint then
   s.detourPoint=waypoint;s.detourUntil=now+3;s.attackStand=goal;s.attackStandUntil=now+4
   point=Step(b,waypoint,target,true)
   if point then print('[BASE_DETOUR] t='..now..' pid='..b:GetPlayerID()..' epoch='..s.epoch..' reason=blocked_local_grid x='..math.floor(waypoint.x)..' y='..math.floor(waypoint.y))end
  end
 end
 if not point and distance>700 then
  -- When adjacent ramps have a concave edge, route through the base interior,
  -- never through the lower ground or the fountain to reach another lane.
  local t4a,t4b=GetTower(Enemy(b),TOWER_BASE_1),GetTower(Enemy(b),TOWER_BASE_2)
  local anchor=V(t4a)and V(t4b)and Vector((t4a:GetLocation().x+t4b:GetLocation().x)/2,(t4a:GetLocation().y+t4b:GetLocation().y)/2,here.z)or f:GetLocation()
  for _,d in ipairs({{0,0},{-280,0},{0,-280},{280,0},{0,280}})do local q=Vector(anchor.x+d[1],anchor.y+d[2],here.z)
   if D(here,q)>300 then local step=Step(b,q,target,true);if step then s.via=q;point=step;break end end
  end
 end
 if not point and not IsLocationPassable(here)then
  local footing=FootingExit(b,target)
  if footing then
   s.blockedAt=s.blockedAt or now
   if now-s.blockedAt<=2 then Phase(b,s,'building','occupied_footing_exit');return Issue(b,s,nil,footing,'footing_exit',true)end
  end
 end
 if not point then
  s.blockedAt=s.blockedAt or now;s.pathReadyAt=nil;Phase(b,s,'wait','no_safe_path')
  if now-s.blockedAt>2 then Clear(b,'route_unavailable');b._baseRetry=now+3;return false end
  -- A brief route failure keeps one owner. Stop a now-unsafe previous move once;
  -- never hand it back and take it away again on each ordinary callback.
  if not s.routeHeld then s.routeHeld=true;Issue(b,s,nil,here,'route_pause')end
  return true
 end
 if s.blockedAt then
  s.pathReadyAt=s.pathReadyAt or now
  if now-s.pathReadyAt<.3 then
   if now-s.blockedAt>2 then Clear(b,'unstable_route');b._baseRetry=now+3;return false end
   return true
  end
 end
 if ApproachStalled(b,s,target,point)then
  s.approachFailedGoal=s.approachGoal;s.approachRecoveries=(s.approachRecoveries or 0)+1
  local count=s.approachRecoveries;ClearApproach(s)
  if count<=2 then
   local waypoint,goal=Detour(b,target,reach)
   if waypoint and D(waypoint,s.approachFailedGoal)>100 then
    local step=Step(b,waypoint,target,true)
    if step then
     s.detourPoint=waypoint;s.detourUntil=now+3;s.attackStand=goal;s.attackStandUntil=now+4
     s.move=nil;s.nextOrder=nil;s.attackTarget=nil
     print('[BASE_APPROACH] t='..now..' pid='..b:GetPlayerID()..' phase=retry reason=actual_motion_stalled attempt='..count)
     Phase(b,s,s.finishing and 'finish' or 'building','motion_stall_detour')
     return Issue(b,s,nil,step,'building_approach_detour')
    end
   end
  end
  Clear(b,'approach_motion_stalled_handoff');b._baseRetry=now+4;return false
 end
 s.blockedAt=nil;s.pathReadyAt=nil;s.routeHeld=nil;Phase(b,s,s.finishing and 'finish' or 'building','local_original_commit');return Issue(b,s,nil,point,'building_approach')
end
function X.Intercept(b,action,target,location)
 if action=='Action_ClearActions'then return false end -- Boolean control arguments are never unit/location targets.
 -- An original defeated-fight move already owns this order; never rejoin a building from inside it.
 if not Own(b)or b._baseOwnOrder or b._sproutOwnOrder or b._battleOwnOrder or b._tombstoneOwnOrder or not X.Active(b)then return false end
 local foot=action:find('Move',1,true)or action:find('Attack',1,true)
 local mobility={antimage_blink=true,queenofpain_blink=true,faceless_void_time_walk=true,
  phantom_assassin_phantom_strike=true,storm_spirit_ball_lightning=true,morphling_waveform=true,
  item_blink=true,item_overwhelming_blink=true,item_arcane_blink=true,item_swift_blink=true}
 local spell=action:find('UseAbility',1,true)and target or nil
 local mobile=spell and spell.GetName and mobility[spell:GetName()]
 if not foot and not mobile or Protected(b)then return false end
 local s=b._baseExec
 local point
 if mobile then
  if action:find('OnLocation',1,true)then point=location
  elseif action:find('OnEntity',1,true)and location and not location:IsNull()then point=location:GetLocation()end
 else
  local kind=type(target);local object=kind=='table'or kind=='userdata'
  point=object and(target.x and target or target.IsNull and not target:IsNull()and target:GetLocation())or nil
 end
 if point and Front.BlocksGoal(b,point)and HP(b)>.45 and b:GetActiveMode()~=BOT_MODE_RETREAT then
  local anchor=V(s.target)and s.target:GetLocation()
  local q=anchor and(Step(b,anchor,s.target,true)or Step(b,anchor,s.target,false))
  s.combatUntil=nil;b._baseCombatTarget=nil
  if q then return Issue(b,s,nil,q,'objective_front_rejoin')end
  -- No safe route is not permission to resume the forbidden chase. Release an
  -- owned move once; ordinary safety/retreat callbacks remain free to act.
  if not s.frontStopped then s.frontStopped=true;b._baseOwnOrder=true;b:Action_MoveToLocation(b:GetLocation());b._baseOwnOrder=nil end
  return true
 end
 s.frontStopped=nil
 if mobile then return false end
 if s.phase=='combat'or s.phase=='wait' then
  local kind=type(target);local object=kind=='table'or kind=='userdata'
  local goal=object and(target.x and target or target.IsNull and not target:IsNull()and target:GetLocation())or nil
  if s.phase=='wait'and goal and D(goal,GetAncient(Enemy(b)):GetLocation())>3600 and WaitSupportGone(b,s)then Clear(b,'wait_original_departure_handoff');return false end
  if goal and (D(goal,Fountain(b))<1850 or D(goal,GetAncient(Enemy(b)):GetLocation())>3600)and HP(b)>.45 and b:GetActiveMode()~=BOT_MODE_RETREAT then
   local anchor=V(s.target)and s.target:GetLocation()or GetAncient(Enemy(b)):GetLocation()
   local q=Step(b,anchor,s.target,false)
   if q then return Issue(b,s,nil,q,'bounded_combat')end
   if not s.chaseStopped then s.chaseStopped=true;b._baseOwnOrder=true;b:Action_MoveToLocation(b:GetLocation());b._baseOwnOrder=nil end
   return true
  end;if s.phase=='combat'then return false end
 end
 return X.Try(b)
end
function X.Minion(b,u)
 if not X.Active(b)or not V(u)or u:GetHealth()/math.max(1,u:GetMaxHealth())<.3 or u:IsHero()or u:IsChanneling()or u:IsStunned()or u:IsRooted()then return false end
 local s=b._baseExec
 if s.phase=='exit'or s.phase=='survival'then
  -- Fixed attack summons keep their legal attack controller during withdrawal.
  if require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/utils').IsAttackingWard(u)then return false end
  local speed=u:GetCurrentMovementSpeed()
  if type(speed)=='number'and speed<=0 then return false end
  local home=GetAncient(b:GetTeam());local here=u:GetLocation();local to=V(home)and home:GetLocation();if not to then return false end
  local n=math.max(1,D(here,to));local p=Vector(here.x+(to.x-here.x)/n*350,here.y+(to.y-here.y)/n*350,here.z)
  if IsLocationPassable(p)and D(p,Fountain(b))>=math.min(1800,D(here,Fountain(b)))-1 then
   if DotaTime()>=(u._baseMinionNext or -1)then u._baseMinionNext=DotaTime()+.5;u:Action_MoveToLocation(p)end;return true
  end;return false
 end
 if s.phase~='building'and s.phase~='finish'then return false end
 if not Attackable(b,s.target)or D(u:GetLocation(),s.target:GetLocation())>1600 then return false end
 if D(u:GetLocation(),Fountain(b))<1750 then return false end
 if u:GetAttackTarget()~=s.target then u:Action_AttackUnit(s.target,false)end;return true
end
for _,name in ipairs({'Observe','Try','Intercept','Minion','ModeDesire'})do local raw=X[name];X[name]=function(b,...)
 local ok,v=pcall(raw,b,...);if ok then return v end
 if b and DotaTime()>=(b._baseExecErrorNext or -1)then b._baseExecErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=base_execution function='..name..' error='..tostring(v))end
 if b then b._baseOwnOrder=nil;b._baseExec=nil end;if name=='ModeDesire'then return 0 end;return false
end end
return X
