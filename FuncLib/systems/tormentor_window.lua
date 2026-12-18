--7.42 Tormentor: one bounded team_roam owner for scouting, assembly and attack.
-- Official NPC shield/regen/reflection values; unknown earlier kills use the
-- maximum kill component. The1HP bar is never treated as barrier percentage.
local X={revision=5};local teams={};local confirmedKills={};local phases={}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Boss(u)return V(u)and u:CanBeSeen()and u:GetUnitName()=='npc_dota_miniboss'end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
function X.Select(s)
 if not s.visible or s.enemies>0 or s.homeDanger then return nil,'unsafe_or_unseen'end
 local age=math.floor(math.max(0,s.now)/60);local barrier=4000+age*50;local regen=20+age*5
 local reflect=math.min(.30,.15+.05*(s.knownKills or 3))+age*.015;local aura=20+age*2
 local ready={};for _,a in ipairs(s.allies or{})do
  if not a.reserved and a.hp>=a.maxHP*.65 and a.distance<=2200 and a.arrival<=(s.travelBudget or 8)and a.rate>0 then ready[#ready+1]=a end
 end
 table.sort(ready,function(a,b)if a.rate==b.rate then return a.id<b.id end;return a.rate>b.rate end)
 for count=2,math.min(5,#ready)do
  local dps=0;for i=1,count do dps=dps+ready[i].rate*.8 end
  local duration=dps>regen and barrier/(dps-regen)or math.huge
  if duration<=s.budget then
   local safe=true;local members={}
   for i=1,count do local a=ready[i]
    -- Preserve a buffer for mitigation/regen changes; both damage-type estimates
    -- are available, so do not rely on the more optimistic reflection estimate.
    local mitigation=math.max(a.physical or 1,a.magical or 1)
    local loss=(barrier+regen*duration)*reflect/count*mitigation+(aura*duration)*(a.magical or 1)-math.max(0,a.regen or 0)*duration
    if a.hp-loss<a.maxHP*.35 then safe=false end;members[a.id]=true
   end
   if safe then return{members=members,required=count,predictedSeconds=duration,barrierUpperBound=barrier},'group_capability'end
  end
 end
 return nil,'insufficient_damage_or_health_reserve'
end
local function SelfMotion(a)
 return a:HasModifier('modifier_marci_companion_run_motion')or a:HasModifier('modifier_marci_companion_run')or a:HasModifier('modifier_spirit_breaker_charge_of_darkness')
end
local function Reserved(a,Fu)
 return not Body(a)or not a:IsBot()or a:IsInvulnerable()or(a:IsStunned()or a:IsDisarmed())and not(SelfMotion(a)and a._tormentorExecutorPlan)or a:IsHexed()
  or Fu.IsRetreating(a)or Fu.IsDefending(a)or Fu.IsDoingRoshan(a)or a:WasRecentlyDamagedByAnyHero(3)
  or a:HasModifier('modifier_smoke_of_deceit')
  -- Use the same live/expiry checks as all other resource owners. In particular,
  -- a finished counter rotation or an expired camp-stack table is not ownership.
  or require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(a,'tormentor')
end
local function ReservationReason(a,Fu)
 if not Body(a)then return 'not_live_real_body'end
 local now=DotaTime();local facts={}
 local function Add(n,v)if v then facts[#facts+1]=n end end
 Add('other_active_task',require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(a,'tormentor'))
 Add('not_bot',not a:IsBot());Add('invulnerable',a:IsInvulnerable());Add('stunned',a:IsStunned());Add('hexed',a:IsHexed());Add('disarmed',a:IsDisarmed())
 Add('retreat_mode',Fu.IsRetreating(a));Add('defence_mode',Fu.IsDefending(a));Add('roshan_mode',Fu.IsDoingRoshan(a));Add('recent_enemy_hero_damage',a:WasRecentlyDamagedByAnyHero(3))
 Add('watcher',a._watcherPass and now<(a._watcherPass.deadline or-1));Add('lane_pull',a._lanePull and now<(a._lanePull.deadline or-1))
 for _,n in ipairs({'_guardTravel','_guardBaseArea','_counterTask','_campStack'})do Add(n,a[n])end
 Add('lotus',a._earlyLotus and a._earlyLotus.active);Add('wisdom',a._wisdomOnce and a._wisdomOnce.active)
 Add('battle_exit',a._battleExit and now<(a._battleExit.untilTime or-1));Add('escape_handoff',a._escapeHandoff and now<(a._escapeHandoff.untilTime or-1))
 Add('skirmish',a._skirmishWindow and not a._skirmishWindow.finished and now<a._skirmishWindow.deadline)
 Add('base_hold',require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').BaseHold(a));Add('teleport',a:HasModifier('modifier_teleporting'))
 return table.concat(facts,',')
end
X.DebugReservation=ReservationReason -- readonly diagnosis; never starts or changes a task
local function Busy(a)return a:IsChanneling()or a:IsUsingAbility()or a:IsCastingAbility()or a==GetBot()and a:NumQueuedActions()>0 end
local function ClearTarget(a)
 if a._tormentorOwnedTarget and a:GetTarget()==a._tormentorOwnedTarget then a:SetTarget(nil)end;a._tormentorOwnedTarget=nil
end
local function End(b,p,reason)
 if p.finished then return end
 local now=DotaTime();if reason=='objective_complete'then confirmedKills[b:GetTeam()]={at=now,location=p.location}end;p.finished=true;p.reason=reason;p.restUntil=now+(reason=='objective_complete'and 6 or reason=='home_defence'and 3 or Tempo.Current().economyRest)
 for i=1,5 do local a=GetTeamMember(i);if a and a._tormentorWindow==p then
  a._tormentorWindow=nil;a._tormentorExecutorPlan=nil;a._tormentorRestUntil=p.restUntil;ClearTarget(a)
  if reason=='objective_complete'then a.tormentor_kill_time=now;a._tormentorAfter={at=now,untilTime=now+12,location=p.location}end
 end end
 print('[TORMENTOR_WINDOW] t='..now..' team='..b:GetTeam()..' phase='..reason..' releasedAll=true')
end
function X.Active(b)local p=b._tormentorWindow;return p and not p.finished and DotaTime()<p.deadline and p.members[b:GetPlayerID()]and p or nil end
local function HomeDanger(b,Fu)
 local h=GetAncient(b:GetTeam());return V(h)and #Fu.GetEnemiesNearLoc(h:GetLocation(),3200)>0
end
local function VisibleBoss(b)
 local best,dist
 for _,u in ipairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS)or{})do if Boss(u)then local d=GetUnitToUnitDistance(b,u);if d<2200 and(not dist or d<dist)then best,dist=u,d end end end
 return best
end
local function Allies(b,Fu,loc,target,profile)
 local list={};local campaign=require(GetScriptDirectory()..'/FuncLib/systems/push_campaign')
 for i=1,5 do local a=GetTeamMember(i)
  if Body(a)and not Reserved(a,Fu)and not campaign.HasCommitment(a)and not Busy(a)then
   local d=GetUnitToLocationDistance(a,loc)
   list[#list+1]={id=a:GetPlayerID(),distance=d,arrival=math.max(0,d-500)/math.max(200,a:GetCurrentMovementSpeed()),hp=a:GetHealth(),maxHP=a:GetMaxHealth(),regen=a:GetHealthRegen(),
    rate=target and target:GetActualIncomingDamage(a:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)/math.max(.2,a:GetSecondsPerAttack())or 0,
    physical=a:GetActualIncomingDamage(100,DAMAGE_TYPE_PHYSICAL)/100,magical=a:GetActualIncomingDamage(100,DAMAGE_TYPE_MAGICAL)/100}
  end
 end
 return list
end
local function Select(b,Fu,target,profile)
 return X.Select{visible=true,now=DotaTime(),enemies=0,homeDanger=HomeDanger(b,Fu),budget=profile.tormentorBudget,travelBudget=profile.tormentorTravel,allies=Allies(b,Fu,target:GetLocation(),target,profile)}
end
local function Assign(b,p)
 teams[b:GetTeam()]=p
 for i=1,5 do local a=GetTeamMember(i);if a and p.members[a:GetPlayerID()]then a._tormentorWindow=p end end
end
local function Plan(b,Fu)
 local now=DotaTime();local profile=Tempo.Current();local team=b:GetTeam();local p=teams[team]or b._tormentorWindow
 local transition=false
 if type(Fu.CheckTimeOfDay)=='function'then
  local phase=Fu.CheckTimeOfDay();local clock=phases[team]
  if not clock or now<clock.at then clock={phase=phase,at=now,untilTime=-1};phases[team]=clock
  elseif clock.phase~=phase then clock.phase=phase;clock.untilTime=now+5 end
  clock.at=now
  -- The actual first-spawn boss changed pits3.4s after the clock flip. Do
  -- not recruit a new group during that public transition; no actor is held.
  transition=now<profile.tormentorFrom+5 or now<clock.untilTime
 end
 if not p then for i=1,5 do local a=GetTeamMember(i);if a and a._tormentorWindow then p=a._tormentorWindow;break end end end
 if p and p.finished then if now<p.restUntil then return nil end;p=nil end
 if p then
  if require(GetScriptDirectory()..'/FuncLib/systems/wipe_push').Read(b).active then End(b,p,'wipe_push_window');return nil end
  if now>=p.deadline then End(b,p,'bounded_attempt_expired');return nil end
  if HomeDanger(b,Fu)then End(b,p,'home_defence');return nil end
  for _,e in ipairs(Fu.GetEnemiesNearLoc(p.location,2000)or{})do if Body(e)and e:CanBeSeen()then End(b,p,'enemy_contest');return nil end end
  if p.phase=='scout'then
   local scout
   for i=1,5 do local a=GetTeamMember(i);if a and p.members[a:GetPlayerID()]then scout=a;break end end
   if not scout or Reserved(scout,Fu)then End(b,p,'scout_unavailable');return nil end
   local target=VisibleBoss(scout)
   if target then
    local selected=Select(b,Fu,target,profile)
    if not selected then End(b,p,'cohort_no_longer_capable');return nil end
    ClearTarget(scout);scout._tormentorWindow=nil
    selected.target=target;selected.location=target:GetLocation();selected.started=now;selected.deadline=now+math.min(profile.tormentorLease,selected.predictedSeconds*1.5+profile.tormentorTravel);selected.phase='assembly';selected.assembled=false
    Assign(b,selected);p=selected
    print('[TORMENTOR_WINDOW] t='..now..' team='..team..' phase=scout_to_group count='..p.required)
   elseif require(GetScriptDirectory()..'/FuncLib/systems/major_objective_sight').Empty('tormentor',p.location,scout)then End(b,p,'visible_pit_empty');return nil
   else return p end
  end
  if not p.target or p.target:IsNull()then End(b,p,'target_handle_lost');return nil end
  if not p.target:IsAlive()then End(b,p,'objective_complete');return nil end
  if not Boss(p.target)then
  -- Retain only a short approach to the last visible point. A target may
  -- temporarily lose sight or relocate; never extend the original lease.
  -- Never attack or inspect the hidden target's new position/health.
  if p.target:GetUnitName()~='npc_dota_miniboss'then End(b,p,'target_changed');return nil end
  for i=1,5 do local a=GetTeamMember(i);if a and p.members[a:GetPlayerID()]and(Reserved(a,Fu)or HP(a)<.35)then End(b,p,'member_unsafe_during_sight_loss');return nil end end
  if not p.sightLostAt then p.sightLostAt=now;print('[TORMENTOR_WINDOW] t='..now..' team='..team..' phase=bounded_sight_reacquire')end
  if now-p.sightLostAt>1.25 then End(b,p,'lost_sight');return nil end
  p.recoverSight=true;return p
 end
 p.sightLostAt=nil;p.recoverSight=nil
  local arrived,live=0,0
  for i=1,5 do local a=GetTeamMember(i);if a and p.members[a:GetPlayerID()]then
   if a._tormentorWindow~=p then End(b,p,'member_handoff');return nil end
   if Reserved(a,Fu)or HP(a)<.35 then
    print('[TORMENTOR_HANDOFF] t='..now..' reporter='..b:GetPlayerID()..' member='..a:GetPlayerID()..' mode='..a:GetActiveMode()..' hp='..HP(a)..' reasons='..ReservationReason(a,Fu))
    End(b,p,'member_unsafe_or_urgent_owner');return nil end
   live=live+1;if GetUnitToUnitDistance(a,p.target)<1000 then arrived=arrived+1 end
   if a:GetAttackTarget()==p.target and Fu.IsAttacking(a)then p.lastAttack=now end
  end end
  if live<p.required then End(b,p,'member_lost');return nil end
  p.assembled=arrived>=p.required
  if not p.assembled and now-p.started>profile.tormentorTravel then End(b,p,'assembly_timeout');return nil end
  if p.assembled then
   p.phase='attack';p.attackStarted=p.attackStarted or now
   if now-(p.lastAttack or p.attackStarted)>6 then End(b,p,'no_attack_progress');return nil end
  end
  return p
 end
 if require(GetScriptDirectory()..'/FuncLib/systems/wipe_push').Read(b).active then return nil end
 if transition then return nil end
 if now<(b._tormentorRestUntil or-1)or now<profile.tormentorFrom or Reserved(b,Fu)or Busy(b)then return nil end
 if now<(b._tormentorNextScan or-1)then return nil end;b._tormentorNextScan=now+1
 local campaign=require(GetScriptDirectory()..'/FuncLib/systems/push_campaign');if campaign.HasCommitment(b)or HomeDanger(b,Fu)then return nil end
 local target=VisibleBoss(b)
 -- A witnessed kill is public evidence. Do not repeatedly pull a scout back
 -- into that empty objective while its respawn window is still young. A real
 -- visible boss always overrides this memory (including a relocated spawn).
 local killed=confirmedKills[team]
 if not target and killed and now>=killed.at and now-killed.at<(profile.id=='turbo'and 150 or 300)then return nil end
 local loc=target and target:GetLocation();if not target then local rest;loc,_,rest=Fu.GetTormentorLocation(team);if rest then return nil end end
 if not require(GetScriptDirectory()..'/FuncLib/systems/cast_point_validity').IsPoint(loc)then return nil end
 for _,e in ipairs(Fu.GetEnemiesNearLoc(loc,2000)or{})do if Body(e)and e:CanBeSeen()then return nil end end
 local selected=target and Select(b,Fu,target,profile)
 if target and not selected then return nil end
 if not target then
  if IsLocationVisible(loc)then require(GetScriptDirectory()..'/FuncLib/systems/major_objective_sight').Empty('tormentor',loc,b);return nil end
  local ready={};for _,a in ipairs(Allies(b,Fu,loc,nil,profile))do if a.hp>=a.maxHP*.65 and a.distance<2200 and a.arrival<=profile.tormentorTravel then ready[#ready+1]=a end end
  if #ready<2 then return nil end
  table.sort(ready,function(a,c)if a.distance==c.distance then return a.id<c.id end;return a.distance<c.distance end)
  if ready[1].id~=b:GetPlayerID()or ready[1].distance>1600 then return nil end
  selected={members={[b:GetPlayerID()]=true},required=1,phase='scout',location=loc,started=now,deadline=now+profile.tormentorTravel}
 else
  selected.target=target;selected.location=loc;selected.started=now;selected.deadline=now+math.min(profile.tormentorLease,selected.predictedSeconds*1.5+profile.tormentorTravel);selected.phase='assembly';selected.assembled=false
 end
 Assign(b,selected)
 print('[TORMENTOR_WINDOW] t='..now..' team='..team..' phase='..selected.phase..' count='..selected.required..' forecast='..tostring(selected.predictedSeconds))
 return selected
end
function X.Desire(b,Fu)
 if not X.Active(b)and b._tormentorOwnedTarget then ClearTarget(b)end
 if Reserved(b,Fu)then local p=b._tormentorWindow;if p and not p.finished then End(b,p,'urgent_actor_owner')end;return 0 end
 local p=Plan(b,Fu);return p and p.members[b:GetPlayerID()]and(p.phase=='scout'and .7 or 1.01)or 0
end
function X.Think(b,Fu)
 local p=X.Active(b);if not p then return false end
 if Busy(b)or SelfMotion(b)then return true end
 p=Plan(b,Fu);if not p or not p.members[b:GetPlayerID()]then return false end
 b._tormentorExecutorPlan=p -- ownership begins in the selected executor, never in desire alone
 if DotaTime()<(b._tormentorNextOrder or-1)then return true end;b._tormentorNextOrder=DotaTime()+.4
 local c=p.location;local a=b:GetLocation();local d=math.max(1,D(a,c))
 if p.recoverSight then
  local goal=Vector(c.x+(a.x-c.x)*160/d,c.y+(a.y-c.y)*160/d,c.z)
  if IsLocationPassable and not IsLocationPassable(goal)then End(b,p,'sight_approach_blocked');return false end
  ClearTarget(b);b:Action_MoveToLocation(goal);return true
 end
 if p.phase=='scout'then
  local goal=Vector(c.x+(a.x-c.x)*400/d,c.y+(a.y-c.y)*400/d,c.z)
  if IsLocationPassable and not IsLocationPassable(goal)then End(b,p,'approach_blocked');return false end
  b:Action_MoveToLocation(goal);return true
 end
 if not Boss(p.target)then End(b,p,'execute_target_invalid');return false end
 if not p.assembled or GetUnitToUnitDistance(b,p.target)>b:GetAttackRange()+75 then
  local range=p.assembled and math.min(900,math.max(150,b:GetAttackRange()-40))or 650
  local goal=Vector(c.x+(a.x-c.x)*range/d,c.y+(a.y-c.y)*range/d,c.z)
  if IsLocationPassable and not IsLocationPassable(goal)then End(b,p,'approach_blocked');return false end
  if GetUnitToUnitDistance(b,p.target)>range+80 then b:Action_MoveToLocation(goal)
  elseif not p.assembled then
   for _,u in ipairs(b:GetNearbyLaneCreeps(b:GetAttackRange()+100,true)or{})do if V(u)and not u:IsInvulnerable()then b:Action_AttackUnit(u,true);break end end
  end
 else b:SetTarget(p.target);b._tormentorOwnedTarget=p.target;b:Action_AttackUnit(p.target,true)end
 return true
end
function X.OnEnd(b,Fu)
 local p=b._tormentorWindow
 -- The engine can exit an older team_roam task in the same frame a new
 -- Tormentor desire is evaluated. An invitation has not acquired this callback.
 if p and b._tormentorExecutorPlan~=p and not p.finished then return end
 -- Native ability-protection modes may temporarily own execution while a
 -- recruited hero casts at this very objective. Preserve that bounded team
 -- invitation, without issuing or cancelling any ability order. Real urgency,
 -- another target, range loss and the existing deadline still release it.
 local spell=b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or SelfMotion(b)
 if p and not p.finished and Fu and Boss(p.target)and spell
  and(b:GetTarget()==p.target or b:GetAttackTarget()==p.target)
  and GetUnitToUnitDistance(b,p.target)<1200 and HP(b)>=.35
  and not Reserved(b,Fu)and not HomeDanger(b,Fu)then
  local contested=false
  for _,e in ipairs(Fu.GetEnemiesNearLoc(p.location,2000)or{})do
   if Body(e)and e:CanBeSeen()then contested=true;break end
  end
  if not contested and DotaTime()<p.deadline then
   print('[TORMENTOR_HANDOFF] t='..DotaTime()..' member='..b:GetPlayerID()..' phase=objective_ability_protected')
   return
  end
 end
 if p and not p.finished then
  print('[TORMENTOR_HANDOFF] t='..DotaTime()..' member='..b:GetPlayerID()..' phase=mode_exit mode='..b:GetActiveMode()..' casting='..tostring(spell))
  End(b,p,p.target and not p.target:IsNull()and not p.target:IsAlive()and 'objective_complete'or 'mode_handoff')
 end
 b._tormentorWindow=nil;b._tormentorExecutorPlan=nil;ClearTarget(b)
end
return X
