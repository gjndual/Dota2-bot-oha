-- One nearby executor per team per actual 7-minute resource round.
-- Failed/interrupted visits permit one replacement; later rounds never replay missed work.
-- Lightweight allocation; full safe pathfinding runs only for selected bots.
local Fu = require(GetScriptDirectory()..'/FuncLib/func_utils')
local Path = require(GetScriptDirectory()..'/FuncLib/systems/shrine_path')
local Lease=require(GetScriptDirectory()..'/FuncLib/systems/task_action_lease')
local X = {}
local Visits=require(GetScriptDirectory()..'/FuncLib/systems/resource_visit')
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local EMPTY_WAIT, DESIRE = 1, 0.92
local plans = {}
local diagnostics = {}
local function Valid(u) return u ~= nil and not u:IsNull() end
local function Eligible(b)
    return Valid(b) and b:IsHero() and not b:IsIllusion() and not b.isBear
        and IsPlayerBot(b:GetPlayerID())
        and not b:HasModifier('modifier_arc_warden_tempest_double')
        and not b:HasModifier('modifier_meepo_divided_we_stand')
        and (not Fu.IsMeepoClone or not Fu.IsMeepoClone(b))
end
local function Center(lane)
    return require(GetScriptDirectory()..'/FuncLib/systems/map_geometry').Wisdom(lane)
end
local function CapturePoints(bot,center)
    local points,zones={},Path.Towers(bot)
    for _,radius in ipairs({160,208,240}) do
        for index=0,23 do
            local a=index*math.pi/12
            local p=Vector(center.x+math.cos(a)*radius,center.y+math.sin(a)*radius,center.z)
            if Path.SafePoint(p,zones) then points[#points+1]=p end
        end
    end
    local location=bot:GetLocation()
    table.sort(points,function(a,b) return Path.Distance(location,a)<Path.Distance(location,b) end)
    return points
end
local function Trace(bot,state,phase)
    if state.phase==phase then return end
    state.phase=phase
    local p=bot:GetLocation()
    print(string.format('[WISDOM_ONCE] t=%.1f team=%d pid=%d hero=%s side=%s phase=%s pos=(%.0f,%.0f) mode=%s',
        DotaTime(),bot:GetTeam(),bot:GetPlayerID(),bot:GetUnitName(),tostring(state.lane),phase,p.x,p.y,tostring(bot:GetActiveMode())))
end
local function WatcherTask(bot)
    if bot:GetActiveMode()~=BOT_MODE_WATCHER then return false end
    local ability=bot.GetCurrentActiveAbility and bot:GetCurrentActiveAbility()
    if ability then return ability:GetName()=='ability_lamp_use' end
    local target=bot.GetTarget and bot:GetTarget()
    return Valid(target) and target:GetUnitName()=='npc_dota_lantern'
end
local function Busy(bot,assigned,visibleEnemies,watcherHandoff)
    local mode=bot:GetActiveMode()
    if bot._counterTask or bot._guardTravel or bot._guardBaseArea
        or bot._battleExit and DotaTime()<(bot._battleExit.untilTime or -1)then return 'reserved_action' end
    if Fu.IsPushing and Fu.IsPushing(bot) then return 'native_push' end
    if mode==BOT_MODE_ASSEMBLE then return 'native_assemble' end
    if bot==GetBot() then
        for _,e in ipairs(bot:GetNearbyHeroes(1100,true,BOT_MODE_NONE) or {}) do
            if Valid(e) and e:IsAlive() and e:CanBeSeen() and GetUnitToUnitDistance(bot,e)<=750 then return 'close_visible_enemy_self' end
        end
    else
        -- The elected ally will recheck this same gate in its own callback.
        -- Use shared visible positions, never a foreign bot's nearby/queue API.
        for _,e in ipairs(visibleEnemies or GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
            if Valid(e) and e:IsAlive() and e:CanBeSeen()
                and e:GetTeam()~=bot:GetTeam()
                and Path.Distance(bot:GetLocation(),e:GetLocation())<=750 then return 'close_visible_enemy_ally' end
        end
    end
    if require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(bot) then return 'base_threat' end
    local grouping=0
    for i=1,5 do local a=GetTeamMember(i)
        if a and a~=bot and a:IsAlive() and Path.Distance(a:GetLocation(),bot:GetLocation())<1400 then
            local m=a:GetActiveMode()
            if m==BOT_MODE_ASSEMBLE or (Fu.IsPushing and Fu.IsPushing(a)) then grouping=grouping+1 end
        end
    end
    if grouping>=2 then return 'formed_push_nearby' end
    if Fu.IsRetreating(bot) or (Fu.IsDefending and Fu.IsDefending(bot)) then return 'native_retreat_or_defence' end
    if (Fu.IsDoingRoshan and Fu.IsDoingRoshan(bot)) or
        (Fu.IsDoingTormentor and Fu.IsDoingTormentor(bot) and not watcherHandoff) then return 'major_boss' end
    if bot:IsChanneling() and not watcherHandoff then return 'channel' end
    local target=bot.GetAttackTarget and bot:GetAttackTarget()
    if Valid(target) and target:IsAlive() and Fu.IsAttacking and Fu.IsAttacking(bot)
        and (target:IsHero() or target:IsBuilding()) then return 'attacking_hero_or_building' end
    local heroTarget=Fu.GetProperTarget and Fu.GetProperTarget(bot)
    -- TEAM_ROAM is also this resource executor. That mode alone must not turn
    -- a stale nearby target into a new combat order after assigning the visitor.
    -- Real attacks, current damage/close enemies and explicit control follow-up keep priority.
    local ownResourceMode=assigned and mode==BOT_MODE_TEAM_ROAM
    local followup=ownResourceMode and require(GetScriptDirectory()..'/FuncLib/systems/control_followup').Active(bot)
    if (not ownResourceMode or followup) and Fu.IsGoingOnSomeone and Fu.IsGoingOnSomeone(bot) and Valid(heroTarget)
        and heroTarget:IsHero() and heroTarget:IsAlive() and heroTarget:CanBeSeen()
        and Path.Distance(bot:GetLocation(),heroTarget:GetLocation())<1600 then return 'nearby_hero_target' end
    if Fu.GetHP and Fu.GetHP(bot)<0.5 then return 'low_health' end
    return bot:WasRecentlyDamagedByAnyHero(3) and 'recent_hero_damage' or false
end
local function NewPlan(bot)
    local plan={candidates={},jobs={},assignments={},index=1,ready=false,rejected={busy=0,unsafe_start=0,far=0}}
    local seen={}
    local function Add(ally)
        if Eligible(ally) and ally:IsAlive() and ally:GetTeam()==bot:GetTeam() then
            local pid=ally:GetPlayerID()
            if seen[pid] then return end
            seen[pid]=true
            plan.candidates[#plan.candidates+1]={bot=ally,pid=pid,deaths=GetHeroDeaths(pid),costs={}}
        end
    end
    for i=1,5 do Add(GetTeamMember(i)) end
    for _,ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do Add(ally) end
    Add(bot)
    table.sort(plan.candidates,function(a,b) return a.pid<b.pid end)
    local zones=Path.Towers(bot)
    local visibleEnemies=GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
    for _,candidate in ipairs(plan.candidates) do
        local start=candidate.bot:GetLocation()
        local busy=Busy(candidate.bot,false,visibleEnemies)
        local safe=Path.SafePoint(start,zones)
        if busy then plan.rejected.busy=plan.rejected.busy+1
        elseif not safe then plan.rejected.unsafe_start=plan.rejected.unsafe_start+1 end
        if not busy and safe then
            for _,lane in ipairs({LANE_TOP,LANE_BOT}) do
                local goal=Center(lane)
                local cost=Path.Distance(start,goal)
                -- Cheap conservative tower-detour estimate, not ten A* searches.
                for _,zone in ipairs(zones) do
                    local dx,dy=goal.x-start.x,goal.y-start.y
                    local length=dx*dx+dy*dy
                    local t=length>0 and ((zone.location.x-start.x)*dx+(zone.location.y-start.y)*dy)/length or 0
                    t=math.max(0,math.min(1,t))
                    local nearest=Vector(start.x+t*dx,start.y+t*dy,start.z)
                    if Path.Distance(nearest,zone.location)<zone.radius then cost=cost+zone.radius*2 end
                end
                -- Compare travel time, rather than treating slow and fast heroes as identical.
                local speed=candidate.bot.GetCurrentMovementSpeed and math.max(200,candidate.bot:GetCurrentMovementSpeed()) or 300
                local position=Fu.GetPosition and Fu.GetPosition(candidate.bot)or 5
                if cost/speed<=Tempo.Current().wisdomTravelBudget and(position>=4 or cost<=800)then
                    candidate.costs[lane]=cost*300/speed+(position<=3 and 1500 or 0)
                end
            end
            if not next(candidate.costs) then plan.rejected.far=plan.rejected.far+1 end
        end
    end
    return plan
end
local function Allocate(bot,plan)
 local choices={}
 for _,c in ipairs(plan.candidates)do for _,lane in ipairs({LANE_TOP,LANE_BOT})do
  if c.costs[lane]then choices[#choices+1]={bot=c.bot,pid=c.pid,score=c.costs[lane],lane=lane,deaths=c.deaths}end
 end end
 Visits.Acquire(bot,'wisdom',plan.round,plan.deadline,choices)
 local shared=Visits.Round(bot,'wisdom',plan.round,plan.deadline);plan.ready=true;plan.used=shared and shared.owner~=nil
 if #choices==0 then print(string.format('[WISDOM_ALLOCATION] t=%.1f team=%d candidates=%d busy=%d unsafe=%d far=%d',DotaTime(),bot:GetTeam(),#plan.candidates,plan.rejected.busy,plan.rejected.unsafe_start,plan.rejected.far))end
end
local function StopOwn(bot,state)
    Lease.Stop(bot,state,BOT_MODE_TEAM_ROAM,true)
    state.issuedAction=false
end
local function ResetRoute(state)
    state.path,state.job,state.index=nil,nil,nil
    state.routeStep,state.nextOrder=96,0
    state.progressPoint,state.progressAt=nil,nil
end
local function Finish(bot,state,reason)
    if not state.active or state.lane==nil then return end
    StopOwn(bot,state)
    Path.ResetNavigation(state)
    state.active=false
    state.arrivedAt,state.emptyAt,state.path,state.job=nil,nil,nil,nil
    state.reason=reason
    local plan=plans[bot:GetTeam()]
    if plan then plan.assignments[bot:GetPlayerID()]=nil end
    -- A completed countdown without a readable charge counter is a finished visit,
    -- not confirmed XP collection. Do not send a duplicate visitor for missing telemetry.
    Visits.Report(bot,'wisdom',state.round,state.roundDeadline,reason=='collected_original_AI'or reason=='empty_original_AI'
        or reason=='xp_changed_unconfirmed_original_AI'or reason=='unavailable_original_AI',reason)
    Trace(bot,state,reason)
end
local function Combat(bot)
    for _,enemy in pairs(bot:GetNearbyHeroes(1000,true,BOT_MODE_NONE) or {}) do
        if Valid(enemy) and enemy:IsAlive() and enemy:IsHero() and enemy:CanBeSeen()
            and enemy:GetTeam()~=bot:GetTeam() then
            local range=math.min(900,math.max(500,enemy:GetAttackRange()+150,bot:GetAttackRange()+150))
            if GetUnitToUnitDistance(bot,enemy)<=range then return true end
        end
    end
    return bot:WasRecentlyDamagedByAnyHero(3) or Fu.IsRetreating(bot)
end
local function FindShrine(center)
    for _,unit in pairs(GetUnitList(UNIT_LIST_ALL) or {}) do
        if Valid(unit) and not unit:IsHero() and unit:CanBeSeen()
            and Path.Distance(unit:GetLocation(),center)<1500 then
            local name=string.lower(unit:GetUnitName() or '')
            local ok,ability=pcall(function() return unit:GetAbilityByName('ability_xp_fountain') end)
            if string.find(name,'xp_fountain',1,true) or string.find(name,'wisdom',1,true)
                or (ok and ability~=nil) then return unit end
        end
    end
end
local function Charges(shrine)
    if not Valid(shrine) or not shrine:CanBeSeen() then return nil,nil end
    local ok,ability=pcall(function() return shrine:GetAbilityByName('ability_xp_fountain') end)
    if not ok or ability==nil then return nil,nil end
    -- Bot API GetCurrentCharges is an item query; this passive shrine ability
    -- is not a readable inventory item. Keep the bounded real capture/XP path.
    return nil,ability
end
function X.Update(bot)
 if not Eligible(bot)then return nil end
 local now=DotaTime();local profile=Tempo.Current();local window=Tempo.WisdomWindow(now,profile);local state=bot._wisdomOnce
 if not state or state.round~=window.round then
  if state and state.active then Finish(bot,state,'next_round_handoff')end
  state={round=window.round,start=window.start,roundDeadline=window.deadline,active=false,issuedAction=false,decided=false}
  bot._wisdomOnce=state
 end
 if not window.open then
  if state.active then Finish(bot,state,'round_window_closed')end
  if window.round>=1 then state.decided=true end
  return state
 end
 local shared=Visits.Round(bot,'wisdom',state.round,state.roundDeadline);if not shared then return state end
 if state.active and not Visits.Owns(bot,'wisdom',state.round,state.roundDeadline)then Finish(bot,state,'team_handoff')end
 if shared.done then if state.active then Finish(bot,state,'team_round_closed')end;state.decided=true;return state end
 if not shared.owner and now>=(shared.nextElection or 0)then
  shared.nextElection=now+2;local plan=NewPlan(bot);plan.team=bot:GetTeam();plan.round=state.round;plan.deadline=state.roundDeadline
  plans[bot:GetTeam()]=plan;Allocate(bot,plan)
 end
 if not state.decided and Visits.Owns(bot,'wisdom',state.round,state.roundDeadline)then
  local assignment=shared.candidate;state.decided=true
  if assignment and bot:IsAlive()and GetHeroDeaths(bot:GetPlayerID())==shared.deaths then
   state.active,state.lane,state.deaths=true,assignment.lane,shared.deaths;state.center=Center(state.lane)
   state.deadline=math.min(now+profile.resourceVisitBudget,state.roundDeadline);state.blockedPoints={};state.candidates=CapturePoints(bot,state.center);ResetRoute(state);Trace(bot,state,'scheduled')
  end
 end
 if state.active then
  Visits.Touch(bot,'wisdom',state.round,state.roundDeadline)
  if not bot:IsAlive()or GetHeroDeaths(bot:GetPlayerID())>state.deaths then Finish(bot,state,'dead_original_AI')
  elseif now>=state.deadline then Finish(bot,state,'timeout_original_AI')
  elseif state.resumeUntil and now>=state.resumeUntil then Finish(bot,state,'planning_handoff_timeout_original_AI')end
 end
 return state
end
function X.IsActive(bot)
    local s=X.Update(bot);return s~=nil and s.active
end
function X.GetDesire(bot)
    local s=X.Update(bot)
    if not s or not s.active or bot:IsInvulnerable() then return 0 end
    -- A route-planning yield can enter the native nearby Watcher task. Keep
    -- this elected visitor for one fixed grace, without cancelling its cast.
    -- Watcher shares Fu.IsDoingTormentor's mode; never exempt actual combat.
    local watcher=WatcherTask(bot) and not s.watcherHandoffDone
        and (s.watcherUntil~=nil or s.phase=='planning_mode_handoff')
    if watcher and not s.watcherUntil then
        s.watcherUntil=math.min(s.deadline,DotaTime()+4)
        s.resumeUntil=s.watcherUntil
    end
    local combat=Combat(bot);local busy=Busy(bot,true,nil,watcher)
    local towerUnsafe=not Path.OutsideTowers(bot:GetLocation(),Path.Towers(bot))
    if combat or busy or towerUnsafe then
        local cause=combat and 'combat' or busy or 'tower_range'
        Finish(bot,s,'interrupted_'..tostring(cause)..'_original_AI');return 0
    end
    if watcher then
        StopOwn(bot,s);Path.Pause(s);Trace(bot,s,'watcher_mode_handoff');return 0
    end
    if s.watcherUntil then s.watcherHandoffDone=true end
    s.busySince=nil
    if Path.Distance(bot:GetLocation(),s.center)>250 then
        if not Path.Prepare(bot,s,s.center,s.lane,s.candidates) then
            StopOwn(bot,s);Trace(bot,s,'planning_original_AI')
            if (s.navFailures or 0)>=2 then Finish(bot,s,'route_failed_replace_original_AI') end
            return 0
        end
    end
    s.resumeUntil=nil
    return DESIRE
end
function X.HasPriority(bot)
    if X.GetDesire(bot)>0 then return true end
    local s=bot._wisdomOnce
    local plan=plans[bot:GetTeam()]
    -- Avoid a Roshan announcement in the short allocation/planning interval.
    return s~=nil and not s.decided and plan~=nil and not plan.ready
        and s.round>=1 and DotaTime()>=s.start and DotaTime()<s.roundDeadline and not Combat(bot)
end
function X.OwnsMovement(bot)
    local s=bot._wisdomOnce
    return s~=nil and s.active and s.issuedAction and Lease.IsCurrentMove(bot,s)
        and bot:GetActiveMode()==BOT_MODE_TEAM_ROAM and not Combat(bot)
end
local function Walk(bot,s)
    local previous=bot._originalMove
    if Path.Move(bot,s) then Lease.RecordMove(bot,s,previous);s.issuedAction=true;Trace(bot,s,'walking_safe_route')
    else StopOwn(bot,s);Trace(bot,s,'route_retry_original_AI') end
end
function X.Think(bot)
    if X.GetDesire(bot)==0 then return false end
    local s=bot._wisdomOnce
    if bot:IsUsingAbility()or bot:IsCastingAbility()or bot:IsChanneling()or bot:NumQueuedActions()>0 then Lease.Forget(s);return true end
    if bot:IsStunned()or bot:IsRooted()then return true end
    if Path.Distance(bot:GetLocation(),s.center)>250 then
        s.arrivedAt,s.emptyAt,s.sawAvailable=nil,nil,nil;Walk(bot,s);return true
    end
    local now=DotaTime()
    if now<s.start then
        StopOwn(bot,s);Trace(bot,s,'pre_spawn_wait');return true
    end
    if now>=(s.nextSearchAt or 0) then
        s.shrine=FindShrine(s.center)
        s.nextSearchAt=now+0.2
    end
    local shrine=s.shrine
    local charges,ability=Charges(shrine)
    if s.loggedCharges~=charges or not s.chargeLogAt or now-s.chargeLogAt>=3 then
        s.loggedCharges=charges;s.chargeLogAt=now
        print(string.format('[WISDOM_RESULT] t=%.2f team=%d pid=%d side=%s charges=%s level=%d xp_needed=%s',
            now,bot:GetTeam(),bot:GetPlayerID(),tostring(s.lane),tostring(charges),bot:GetLevel(),tostring(bot:GetXPNeededToLevel())))
    end
    if not s.arrivedAt then
        StopOwn(bot,s)
        s.arrivedAt=now;s.level=bot:GetLevel();s.xp=bot:GetXPNeededToLevel()
        s.captureTime=3
        if ability then
            local ok,n=pcall(function() return ability:GetSpecialValueFloat('countdown_time') end)
            if ok and type(n)=='number' and n>0 then s.captureTime=n end
        end
        Trace(bot,s,'observing_capture')
    end
    local elapsed=now-s.arrivedAt
    if charges and charges>0 then s.sawAvailable=true;s.emptyAt=nil end
    if charges==0 then
        if s.sawAvailable and (bot:GetLevel()>s.level or bot:GetXPNeededToLevel()<s.xp) then
            Finish(bot,s,'collected_original_AI');return true
        end
        if not s.emptyAt then s.emptyAt=now end
        if now-s.emptyAt>=EMPTY_WAIT then Finish(bot,s,'empty_original_AI');return true end
    elseif elapsed>=s.captureTime then
        if charges==nil and (bot:GetLevel()>s.level or bot:GetXPNeededToLevel()<s.xp) then
            Finish(bot,s,'xp_changed_unconfirmed_original_AI');return true
        end
        -- Some clients hide passive charges. Complete the real countdown FIRST,
        -- then give one second to confirm the result, never abort it at 1s.
        if charges==nil and elapsed>=s.captureTime+EMPTY_WAIT then
            Finish(bot,s,'unavailable_original_AI');return true
        end
        if charges and charges>0 and elapsed>=s.captureTime+8 then
            Finish(bot,s,'contested_or_unavailable_original_AI');return true
        end
    end
    return true
end
function X.OnEnd(bot)
    local s=bot._wisdomOnce
    if not s or not s.active then return end
    StopOwn(bot,s);Path.Pause(s)
    s.arrivedAt,s.emptyAt,s.sawAvailable=nil,nil,nil
    -- A pending bounded route calculation deliberately returns zero desire.
    -- Losing team_roam for that reason is not combat/task cancellation. Keep
    -- the same elected owner briefly; no second visitor or stale move survives.
    if s.phase=='planning_original_AI'and DotaTime()<s.deadline
        and not Combat(bot)and not Busy(bot,true)then
        s.resumeUntil=math.min(s.deadline,DotaTime()+2.5)
        Trace(bot,s,'planning_mode_handoff');return
    end
    Finish(bot,s,'mode_changed_original_AI')
end
return X
