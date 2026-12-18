-- Early side-lane lotus visits: Turbo 1:30/3:00/4:30/6:00; normal 3:00/6:00/9:00.
-- A round never restarts after success/death. Final round leaves only a finished marker.
local Fu = require(GetScriptDirectory()..'/FuncLib/func_utils')
local X = {}
local Visits=require(GetScriptDirectory()..'/FuncLib/systems/resource_visit')
local Guard=require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard')
local TURBO_STARTS = {90, 180, 270, 360}
local NORMAL_STARTS = {180, 360, 540}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local function Schedule()
    local source=GetGameMode() == (GAMEMODE_TURBO or 23) and TURBO_STARTS or NORMAL_STARTS
    local copy={};for i,v in ipairs(source)do copy[i]=v end;return copy
end
local EMPTY_WAIT = 1
local ROUND_LIMIT = 90
local DESIRE = 0.82 -- above ordinary laning; combat explicitly yields below
local LOTUS_VALUE = {item_famango = 1, item_great_famango = 3, item_greater_famango = 9}

local function Trace(bot, state, phase)
    if state.phase == phase then return end
    state.phase = phase
    print(string.format('[LOTUS_V2] t=%.1f hero=%s round=%d lane=%s phase=%s',
        DotaTime(), bot:GetUnitName(), state.slot, tostring(state.lane), phase))
end

local function AnnounceLoaded(bot, state)
    if state.announced then return end
    state.announced = true
    print('[LOTUS_V2] loaded for '..bot:GetUnitName()..'; executor=TEAM_ROAM')
    local lowest = bot:GetPlayerID()
    for _, pid in pairs(GetTeamPlayers(bot:GetTeam())) do
        if IsPlayerBot(pid) and pid < lowest then lowest = pid end
    end
    if lowest == bot:GetPlayerID() then
        local times = GetGameMode()==23 and '1:30 / 3:00 / 4:30 / 6:00' or '3:00 / 6:00 / 9:00'
        bot:ActionImmediate_Chat('[Lotus v2] loaded: '..times, true)
    end
end

local function Valid(unit)
    return unit ~= nil and not unit:IsNull()
end

local function Eligible(bot)
    return Valid(bot) and bot:IsHero() and not bot:IsIllusion()
        and not bot:HasModifier('modifier_arc_warden_tempest_double')
        and not bot:HasModifier('modifier_meepo_divided_we_stand')
        and not Fu.IsMeepoClone(bot)
        and not bot.isBear
end

local function Inventory(bot)
    local count, free = 0, false
    for slot = 0, 8 do
        local item = bot:GetItemInSlot(slot)
        if item == nil then
            free = true
        elseif LOTUS_VALUE[item:GetName()] then
            count = count + LOTUS_VALUE[item:GetName()] * math.max(1, item:GetCurrentCharges())
        end
    end
    return count, free
end

local function StopOwnAction(bot, state)
    -- A previous lotus order is not ownership of a later order in the same mode.
    -- RememberMove publishes a fresh table for each forwarded main-body movement.
    -- If another controller moved, attacked, queued or cast, release without clearing.
    if state.issuedAction and state.moveIntent and state.moveIntent==bot._originalMove
        and state.orderGeneration~=nil and state.orderGeneration==bot._ohaOrderGeneration
        and bot:IsAlive() and bot:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO
        and bot:NumQueuedActions()==0
        and not bot:IsChanneling() and not bot:IsUsingAbility() and not bot:IsCastingAbility()
        and (bot:GetActiveMode() == BOT_MODE_TEAM_ROAM or bot:GetActiveMode() == BOT_MODE_LOTUS_POOL) then
        bot:Action_ClearActions(true)
    end
    state.issuedAction, state.moveIntent, state.orderGeneration = false, nil, nil
end

local function CompleteFinalRound(state)
    if state.starts and state.slot >= #state.starts then
        state.finished = true
        state.deadline, state.lane, state.pool, state.arrivedAt = nil, nil, nil, nil
        state.nextOrderAt, state.nextSearchAt, state.resumeAfter = nil, nil, nil
        state.inventory, state.deaths, state.issuedAction, state.moveIntent, state.orderGeneration = nil, nil, false, nil, nil
    end
end

local function Finish(bot, state, reason)
    StopOwnAction(bot, state)
    Visits.Report(bot,'lotus',state.slot,state.deadline or DotaTime(),reason=='collected'or reason=='empty_or_unavailable',reason)
    state.active,state.pending = false,false
    state.reason = reason
    state.arrivedAt = nil
    state.pool = nil
    Trace(bot, state, reason)
    CompleteFinalRound(state)
end

local function IsEnemyHero(bot, unit)
    return Valid(unit) and unit:IsAlive() and unit:IsHero()
        and unit:GetTeam() ~= bot:GetTeam() and unit:CanBeSeen()
end

local function Combat(bot)
    -- Lane opponents merely visible at 1600 must not prevent the scheduled departure.
    -- Yield in actual engagement range; stale GetTarget() values are not a fight.
    for _, enemy in pairs(bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE) or {}) do
        if IsEnemyHero(bot, enemy) then
            local range = math.min(900, math.max(500, enemy:GetAttackRange() + 150, bot:GetAttackRange() + 150))
            if GetUnitToUnitDistance(bot, enemy) <= range then return true end
        end
    end
    return bot:WasRecentlyDamagedByAnyHero(3)
        or Fu.IsRetreating(bot)
end

local poolCache={at=-999,units={}}
local function FindPool(bot,lane)
    local now=DotaTime()
    if now<poolCache.at or now-poolCache.at>=1 then
        local found,seen={},{};local lists={UNIT_LIST_ALL}
        if UNIT_LIST_ALLIED_BUILDINGS then lists[#lists+1]=UNIT_LIST_ALLIED_BUILDINGS end
        if UNIT_LIST_ENEMY_BUILDINGS then lists[#lists+1]=UNIT_LIST_ENEMY_BUILDINGS end
        for _,list in ipairs(lists)do for _,unit in pairs(GetUnitList(list)or{})do
            if Valid(unit)and not seen[unit]and not unit:IsHero()then
                seen[unit]=true;local name=string.lower(unit:GetUnitName()or'')
                local isPool=string.find(name,'lotus',1,true)~=nil
                if not isPool and unit:IsBuilding()and unit:CanBeSeen()then
                    local ok,ability=pcall(function()return unit:GetAbilityByName('ability_lotus_pool')end)
                    isPool=ok and ability~=nil
                end
                if isPool then found[#found+1]=unit end
            end
        end end
        poolCache={at=now,units=found}
    end
    local best,bestScore
    for _,unit in ipairs(poolCache.units)do if Valid(unit)then
        local location=unit:GetLocation();local along,distance=GetAmountAlongLane(lane,location)
        local score=type(along)=='table'and along.distance or distance
        if type(score)~='number'then score=GetUnitToLocationDistance(bot,location)end
        if bestScore==nil or score<bestScore then best,bestScore=unit,score end
    end end
    return best
end

local function Candidates(bot,passing)
 local list={};local visible=GetUnitList(UNIT_LIST_ENEMY_HEROES)or{}
 for i=1,5 do local ally=GetTeamMember(i)
  if Eligible(ally)and ally:IsAlive()and not ally:IsInvulnerable()and IsPlayerBot(ally:GetPlayerID())and not Guard.BaseHold(ally)
   and not ally:WasRecentlyDamagedByAnyHero(3)and not Fu.IsRetreating(ally)
   and not ally:IsChanneling()and not ally:IsUsingAbility()and not ally:IsCastingAbility()and not ally:IsStunned()and not ally:IsRooted()
   -- Native NumQueuedActions is valid only on the current bot. The elected owner
   -- rechecks its own queue in GetDesire before issuing any resource order.
   and(ally:GetPlayerID()~=bot:GetPlayerID()or bot:NumQueuedActions()==0)then
   local lane=Fu.GetExpectedLane(ally);local count,free=Inventory(ally);local safe=free or count>0
   for _,e in ipairs(visible)do if IsEnemyHero(ally,e)and GetUnitToUnitDistance(ally,e)<750 then safe=false;break end end
   if passing then
    local mode=ally:GetActiveMode()
    safe=safe and not Fu.IsPushing(ally)and not Fu.IsDefending(ally)and not Fu.IsDoingRoshan(ally)and not Fu.IsDoingTormentor(ally)
     and mode~=BOT_MODE_ASSEMBLE and not ally._counterTask and not ally._guardTravel and not ally._guardBaseArea
     and not(ally._wisdomOnce and ally._wisdomOnce.active)and not(ally._outpostTask and ally._outpostTask.active)
     and not(ally._opportunity and DotaTime()<(ally._opportunity.deadline or -1))
    local target=ally:GetAttackTarget()
    if Valid(target)and target:IsAlive()and(target:IsHero()or target:IsBuilding())then safe=false end
    if safe then for _,side in ipairs({LANE_TOP,LANE_BOT})do local pool=FindPool(ally,side)
     if pool and pool:CanBeSeen()then local p=pool:GetLocation();local d=GetUnitToLocationDistance(ally,p)
      if d<=450 and IsLocationPassable(p)then list[#list+1]={bot=ally,pid=ally:GetPlayerID(),score=d,lane=side,pool=pool}end
     end
    end end
   elseif safe and(lane==LANE_TOP or lane==LANE_BOT)then local pool=FindPool(ally,lane)
    if pool then list[#list+1]={bot=ally,pid=ally:GetPlayerID(),score=GetUnitToLocationDistance(ally,pool:GetLocation()),lane=lane,pool=pool}end
   end
  end
 end
 return list
end
function X.Update(bot)
    if not Eligible(bot) then return nil end
    local now = DotaTime()
    local state = bot._earlyLotus
    if state == nil then
        state = {slot = 0, active = false, issuedAction = false, starts = Schedule()}
        bot._earlyLotus = state
        AnnounceLoaded(bot, state)
    end

    state.starts = state.starts or Schedule()
    state.dedicatedRounds=state.dedicatedRounds or Tempo.Current().lotusDedicatedRounds
    local period=Tempo.Current().lotusPeriod
    -- After the dedicated lane visits, only already-passing actors within450 may
    -- start a3.5second visit. Never replay missed rounds or dispatch a remote hero.
    local currentRound=math.floor(math.max(0,now)/period)
    if currentRound>#state.starts then
        for i=#state.starts+1,currentRound do state.starts[i]=i*period end
        state.finished=false
    end
    if state.finished then return state end
    local starts = state.starts

    -- Advance to the latest scheduled round only: never replay missed rounds.
    local slot = 0
    for index, start in ipairs(starts) do
        if now >= start then slot = index end
    end
    if slot > state.slot then
        if state.active then Finish(bot, state, 'next_round') end
        state.slot = slot
        state.passing=slot>state.dedicatedRounds
        state.deadline = starts[slot] + (state.passing and period or ROUND_LIMIT)
        state.lane = Fu.GetExpectedLane(bot)
        state.pending = (state.passing or bot:IsAlive() and not bot:IsInvulnerable())
            and (state.passing or state.lane == LANE_TOP or state.lane == LANE_BOT)
            and now < state.deadline
        state.arrivedAt, state.pool, state.nextOrderAt, state.nextSearchAt, state.moveIntent, state.orderGeneration = nil, nil, 0, 0, nil, nil
        state.progressPoint,state.progressAt=nil,nil
        state.inventory = Inventory(bot)
        state.deaths = GetHeroDeaths(bot:GetPlayerID())
        state.active=false
        state.reason = state.pending and 'waiting_team_visit' or 'skipped'
        state.phase = nil
        Trace(bot, state, state.reason)
    end
    if not state.pending then CompleteFinalRound(state);return state end
    if Guard.BaseHold(bot)then
        if state.active then Finish(bot,state,'local_base_defence_handoff')end
        return state
    end
    local shared=Visits.Round(bot,'lotus',state.slot,state.deadline)
    if not shared then state.active=false;return state end
    if shared.done then Finish(bot,state,'team_round_closed');return state end
    local wasOwner=state.active
    if not shared.owner and now>=(shared.nextElection or -1)then
        shared.nextElection=now+.6
        Visits.Acquire(bot,'lotus',state.slot,state.deadline,Candidates(bot,state.passing))
    end
    state.active=Visits.Owns(bot,'lotus',state.slot,state.deadline)
    if wasOwner and not state.active then Finish(bot,state,'team_handoff');return state end
    if not wasOwner and state.active and shared.candidate then
        state.lane=shared.candidate.lane;state.pool=shared.candidate.pool
        state.deaths=GetHeroDeaths(bot:GetPlayerID());state.inventory=Inventory(bot)
        if state.passing then state.deadline=math.min(state.deadline,now+3.5)end
    end
    if not state.active then return state end
    Visits.Touch(bot,'lotus',state.slot,state.deadline)
    local inventory = Inventory(bot)
    if not bot:IsAlive() or GetHeroDeaths(bot:GetPlayerID()) > state.deaths then
        Finish(bot, state, 'dead')
    elseif now >= state.deadline then
        Finish(bot, state, 'timeout')
    elseif not state.passing and Fu.GetExpectedLane(bot) ~= state.lane then
        Finish(bot, state, 'lane_changed')
    elseif inventory > state.inventory and (state.arrivedAt ~= nil
        or (Valid(state.pool) and state.issuedAction
            and GetUnitToLocationDistance(bot, state.pool:GetLocation()) <= 400)) then
        Finish(bot, state, 'collected')
    end
    -- Existing lotus consumption must not hide a later successful pickup.
    if not state.finished then state.inventory = inventory end
    return state
end

function X.GetDesire(bot)
    local state = X.Update(bot)
    if state == nil or not state.active or bot:IsInvulnerable() then return 0 end
    if Combat(bot) then
        StopOwnAction(bot, state)
        state.arrivedAt = nil -- resume with a fresh two-second observation after combat
        Finish(bot,state,'combat_failed_original_AI')
        return 0
    end
    if DotaTime()<(state.resumeAfter or -999)then return 0 end
    if (state.pool == nil or not Valid(state.pool)) and DotaTime() >= (state.nextSearchAt or 0) then
        state.pool = FindPool(bot, state.lane)
        state.nextSearchAt = DotaTime() + 1
        if state.pool ~= nil then
            local location = state.pool:GetLocation()
            print(string.format('[LOTUS_V2] pool=%s lane=%s x=%.0f y=%.0f',
                state.pool:GetUnitName(), tostring(state.lane), location.x, location.y))
        end
    end
    if state.pool == nil then
        -- Pool handles may not be exposed until they are visible to this bot.
        -- Retry discovery without taking control away from the original AI.
        Trace(bot, state, 'pool_not_exposed')
        return 0
    end
    local _, free = Inventory(bot)
    if not free and state.inventory == 0 then
        Finish(bot, state, 'inventory_full')
        return 0
    end
    if state.arrivedAt ~= nil and DotaTime() - state.arrivedAt >= EMPTY_WAIT
        and not bot:IsChanneling() then
        Finish(bot, state, 'empty_or_unavailable')
        return 0
    end
    return DESIRE
end

function X.Think(bot)
    if X.GetDesire(bot) == 0 then return false end
    local state = bot._earlyLotus
    if bot:IsUsingAbility() or bot:IsCastingAbility() or bot:IsChanneling() or bot:NumQueuedActions()>0 then
        state.moveIntent, state.orderGeneration = nil, nil
        return true
    end
    local now = DotaTime()
    local location = state.pool:GetLocation()
    local here=bot:GetLocation()
    if not state.progressPoint or Fu.Utils.GetLocationToLocationDistance(here,state.progressPoint)>=96 then state.progressPoint=here;state.progressAt=now
    elseif GetUnitToLocationDistance(bot,location)>200 and now-(state.progressAt or now)>12 then Finish(bot,state,'no_progress_failed');return false end
    -- Current lotus pools collect automatically inside their 350-unit aura.
    -- Older clients expose a hidden channelled ability on the hero instead.
    if GetUnitToLocationDistance(bot, location) > 200 then
        Trace(bot, state, 'moving_to_pool')
        state.arrivedAt = nil
        if now >= state.nextOrderAt then
            local previous = bot._originalMove
            bot:Action_MoveToLocation(location)
            state.moveIntent = bot._originalMove~=previous and bot._originalMove or nil
            state.orderGeneration = state.moveIntent and bot._ohaOrderGeneration or nil
            state.issuedAction = true
            state.nextOrderAt = now + 0.25
        end
        return true
    end
    if state.arrivedAt == nil then
        state.arrivedAt = now
        bot:Action_ClearActions(false)
        state.moveIntent, state.orderGeneration = nil, nil
        state.issuedAction = true
        Trace(bot, state, 'at_pool_waiting')
    end
    if now < state.nextOrderAt then return true end
    local passive = state.pool:GetAbilityByName('ability_lotus_pool')
    if passive ~= nil then return true end -- standing in the aura is the real pickup action
    local pluck = bot:GetAbilityByName('ability_pluck_lotus')
        or bot:GetAbilityByName('ability_pluck_famango')
    if pluck ~= nil and not bot:IsSilenced() and pluck:IsFullyCastable() then
        bot:Action_UseAbilityOnEntity(pluck, state.pool)
        state.issuedAction = true
        state.nextOrderAt = now + 0.75
    end
    return true
end

function X.OnEnd(bot)
    local state = bot._earlyLotus
    if state ~= nil then
        StopOwnAction(bot, state)
        state.arrivedAt = nil
        if state.active then Finish(bot,state,'interrupted_original_AI')end
    end
end

function X.IsActive(bot)
    local state = X.Update(bot)
    return state ~= nil and state.active
end

return X
