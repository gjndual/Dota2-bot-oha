local bot = GetBot()
local botName = bot:GetUnitName();
if bot == nil or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local Wisdom = require(GetScriptDirectory()..'/FuncLib/systems/wisdom')
local Customize = require( GetScriptDirectory()..'/FuncLib/systems/custom_loader' )
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local attempt,lastDPSCheck=nil,-999
local Capability=require(GetScriptDirectory()..'/FuncLib/systems/roshan_capability')
local RoshanActivity=require(GetScriptDirectory()..'/FuncLib/systems/roshan_activity')
local capacity
local probeStarted
local probeCandidate
local ownedBossTarget
local function RealBody(u)return u and not u:IsNull()and u:IsAlive()and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end

local killTime = 0.0
local shouldKillRoshan = false
local DoingRoshanMessage = DotaTime()

-- Shared state across all bots
Fu.Utils.GameStates = Fu.Utils.GameStates or {}
Fu.Utils.GameStates.roshHandle = Fu.Utils.GameStates.roshHandle or nil

-- local rTwinGate = nil
-- local dTwinGate = nil
-- local rTwinGateLoc = Vector(5888, -7168, 256)
-- local dTwinGateLoc = Vector(6144, 7552, 256)

local sinceRoshAliveTime = 0
local roshTimeFlag = false
local initDPSFlag = false

local Roshan

-- Roshan HP dip: when bot HP drops below threshold while being Roshan's target,
-- back off briefly so Roshan retargets another ally, then re-engage.
-- Uses a cooldown to prevent re-triggering the dip repeatedly.
local roshDipUntil = 0
local roshDipCooldown = 0     -- don't re-trigger dip until this time
local ROSH_DIP_DURATION = 1.5 -- seconds to back off so Rosh retargets
local ROSH_DIP_COOLDOWN = 8   -- seconds before same bot can dip again

local function DampenByBotHP(desire)
	if desire <= 0 then return desire end
	if botName == "npc_dota_hero_huskar" then return desire end

	local botHP = Fu.GetHP(bot)
	local roshBeingFought = Fu.Utils.IsValidUnit(Roshan) and Fu.GetHP(Roshan) < 0.9

	-- If being ganked by enemy heroes near Roshan, suppress desire — but not mid-fight
	if bot:WasRecentlyDamagedByAnyHero(2.0) and botHP < 0.4 and not roshBeingFought then
		return desire * RemapValClamped(botHP, 0.1, 0.4, 0.0, 0.5)
	end

	-- HP dip: only trigger for the bot that Roshan is actually hitting,
	-- and only once per cooldown window to prevent infinite back-and-forth.
	local isRoshTarget = Fu.Utils.IsValidUnit(Roshan)
		and Roshan:GetAttackTarget() == bot
	local nearRosh = Fu.Utils.IsValidUnit(Roshan)
		and GetUnitToUnitDistance(bot, Roshan) < 600

	local reliefTank=false
    if Fu.Utils.IsValidUnit(Roshan)then for _,a in ipairs(Fu.GetAlliesNearLoc(Roshan:GetLocation(),600)or{})do
        if a~=bot and RealBody(a)and a:GetTeam()==bot:GetTeam()and Fu.GetHP(a)>.6 and a:GetAttackTarget()==Roshan then reliefTank=true;break end
    end end
	if botHP < 0.5 and isRoshTarget and reliefTank and DotaTime() > roshDipCooldown then
		roshDipUntil = DotaTime() + ROSH_DIP_DURATION
		roshDipCooldown = DotaTime() + ROSH_DIP_COOLDOWN
	end

	bot._roshDipActive = DotaTime() < roshDipUntil

	-- Keep desire high so Roshan mode stays active during the fight
	if roshBeingFought and (bot._roshDipActive or nearRosh) then
		return math.max(desire, BOT_MODE_DESIRE_HIGH)
	end

	return desire
end

-- Boss HP alone is not ownership: an enemy team may have damaged Roshan.
local function AlliedPitFight()
 if not Fu.Utils.IsValidUnit(Roshan)or not Roshan:CanBeSeen()then return false end
 for _,a in ipairs(Fu.GetAlliesNearLoc(Roshan:GetLocation(),1200)or{})do
  if RealBody(a)and a:GetTeam()==bot:GetTeam()and a:GetAttackTarget()==Roshan
   and GetUnitToUnitDistance(a,Roshan)<=math.max(350,a:GetAttackRange()+150)then return true end
 end
 return false
end
-- Contested pit decisions use visible local bodies, not total living heroes.
-- Killing Roshan is not a substitute for handing an actual enemy contest to combat.
local function ContestedPit(roshLoc)
 local enemies,pressing,seen=0,false,{}
 for _,e in ipairs(Fu.GetEnemiesNearLoc(roshLoc,1600)or{})do
  if RealBody(e)and e:CanBeSeen()and e:GetTeam()~=bot:GetTeam()
   and GetUnitToLocationDistance(e,roshLoc)<1600 and not seen[e:GetPlayerID()]then
   seen[e:GetPlayerID()]=true;enemies=enemies+1
   local target=e:GetAttackTarget()
   if RealBody(target)and target:GetTeam()==bot:GetTeam()
    and GetUnitToUnitDistance(bot,e)<1200 then pressing=true end
  end
 end
 if enemies==0 then return false end
 local healthy,ids=0,{}
 for _,a in ipairs(Fu.GetAlliesNearLoc(roshLoc,1600)or{})do
  if RealBody(a)and a:GetTeam()==bot:GetTeam()and Fu.GetHP(a)>.45
   and GetUnitToLocationDistance(a,roshLoc)<1600 and not ids[a:GetPlayerID()]then
   ids[a:GetPlayerID()]=true;healthy=healthy+1
  end
 end
 -- Finish only a visible, already attacked boss within one measured second.
 -- A distant enemy showing on vision cannot forbid this existing last hit.
 local finish=Fu.Utils.IsValidUnit(Roshan)and Roshan:CanBeSeen()and bot:GetAttackTarget()==Roshan
  and GetUnitToUnitDistance(bot,Roshan)<=bot:GetAttackRange()+150
  and not bot:WasRecentlyDamagedByAnyHero(2)and Fu.GetHP(bot)>.55
  and Roshan:GetHealth()<=bot:GetEstimatedDamageToTarget(true,Roshan,1,DAMAGE_TYPE_PHYSICAL)
 return not finish and(pressing or healthy<=enemies or Fu.GetHP(bot)<.5)
end

local function YieldAttempt(reason)
 RoshanActivity.End(bot,reason)
 bot._roshRestUntil=DotaTime()+(Tempo.Current().id=='turbo'and 12 or 20)
 bot._roshDipActive=false;roshDipUntil=0;attempt=nil;probeStarted=nil;bot._roshanProbe=nil
 print('[ROSH_ATTEMPT] t='..DotaTime()..' pid='..bot:GetPlayerID()..' phase=yield reason='..reason)
end
local function AttemptProgress(roshLoc)
 local now=DotaTime();local profile=Tempo.Current();local dist=GetUnitToLocationDistance(bot,roshLoc)
 local hp=Fu.Utils.IsValidUnit(Roshan)and Roshan:GetHealth()or nil
 if not attempt then attempt={started=now,progressAt=now,bestDistance=dist,bestHP=hp}end
 if dist<attempt.bestDistance-160 or hp and attempt.bestHP and hp<attempt.bestHP-50 then
  attempt.progressAt=now;attempt.bestDistance=math.min(attempt.bestDistance,dist);attempt.bestHP=hp or attempt.bestHP
 elseif hp and not attempt.bestHP then attempt.bestHP=hp end
 if bot._battleExit and now<(bot._battleExit.untilTime or -1)then YieldAttempt('battle_exit');return false end
 if bot:WasRecentlyDamagedByAnyHero(2)then YieldAttempt('hero_combat');return false end
 if ContestedPit(roshLoc)then YieldAttempt('visible_pit_contest');return false end
 local healthyOther=0
 for _,a in ipairs(Fu.GetAlliesNearLoc(roshLoc,1200)or{})do
  if a~=bot and RealBody(a)and a:GetTeam()==bot:GetTeam()and Fu.GetHP(a)>.45 then healthyOther=healthyOther+1 end
 end
 if Fu.Utils.IsValidUnit(Roshan)and Roshan:GetAttackTarget()==bot and Fu.GetHP(bot)<.28
  and healthyOther==0 then YieldAttempt('tank_health_reserve');return false end
 if now-attempt.started>(profile.id=='turbo'and 90 or 120)then YieldAttempt('attempt_timeout');return false end
 if now-attempt.progressAt>(profile.id=='turbo'and 12 or 18)then YieldAttempt('no_progress');return false end
 return true
end
function OnStart()
 -- A selected native mode protects its exact assessed cohort from a newly formed rally.
 RoshanActivity.Begin(bot,Roshan,capacity,Tempo.Current())
 if (not Fu.Utils.IsValidUnit(Roshan)or not Roshan:CanBeSeen())and probeCandidate and DotaTime()-probeCandidate.at<=.5 then
  bot._roshanProbe={deadline=DotaTime()+9,location=probeCandidate.point};probeStarted=DotaTime()
 end
end
function OnEnd()
 if bot._roshanProbe then bot._roshRestUntil=DotaTime()+(Tempo.Current().id=='turbo'and 12 or 20)end
 bot._roshanProbe=nil;probeCandidate=nil;probeStarted=nil
 bot._roshDipActive=false;roshDipUntil=0
 -- Advisory target only: never clear a successor's target or native action queue.
 if ownedBossTarget and bot:GetTarget()==ownedBossTarget then bot:SetTarget(nil)end
 ownedBossTarget=nil
end

local nLastRoshLog = 0
local nLastRoshDiag = 0
local _roshCachedDesire = 0
local _roshDesireUntil = -999
local function ComputeRoshDesire()
	local res = GetDesireHelper()
	-- Diagnostic: per-bot local throttle, every 15s after 3min
	if IsDebug and DotaTime() > 3 * 60 and DotaTime() > nLastRoshDiag + 15 then
		nLastRoshDiag = DotaTime()
		local final = Clamp(res, 0, BOT_MODE_DESIRE_VERYHIGH)
		log(string.format('[ROSH] t=%.0f %s raw=%.2f final=%.2f alive=%s dps=%s kill=%s hg=%s eA=%d aA=%d',
			DotaTime(), string.gsub(bot:GetUnitName(), 'npc_dota_hero_', ''),
			res, final,
			tostring(Fu.IsRoshanAlive()), tostring(initDPSFlag), tostring(shouldKillRoshan),
			tostring(Fu.Utils.IsTeamPushingSecondTierOrHighGround(bot)),
			Fu.GetNumOfAliveHeroes(true), Fu.GetNumOfAliveHeroes(false)
		))
	end
    local ceiling=BOT_MODE_DESIRE_VERYHIGH
    if probeCandidate and DotaTime()-probeCandidate.at<=.5 and res>=.94 then ceiling=.96 end
    -- Native mode arbitration can retain a soft .55 push over a .60 boss bid.
    -- Only the already assessed, visible local bodies get a decisive entry bid;
    -- a formed push, urgent resource/survival owner and all base guards still win.
    if res>0 and capacity and capacity.ready and capacity.members[bot:GetPlayerID()]
     and Fu.Utils.IsValidUnit(Roshan)and Roshan:CanBeSeen()and GetUnitToUnitDistance(bot,Roshan)<=800
     and not bot:IsChanneling()and not bot:IsUsingAbility()and not bot:IsCastingAbility()and bot:NumQueuedActions()==0
     and not require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(bot,'roshan')
     and not require(GetScriptDirectory()..'/FuncLib/systems/push_campaign').HasCommitment(bot)then
        ceiling=1.1;res=math.max(res,1.08)
    end
    res = DampenByBotHP(res)
    if res > 0.4 then Fu.ModeAnnounce(bot, 'say_roshan', 30) end
    return Clamp(res,0,ceiling)
end
function GetDesire()
	if Wisdom.HasPriority(bot) then bot._roshDipActive=false;return 0 end
	if ShouldSkipBotThink(GetBot()) then return 0 end
	local now = DotaTime()
	if now < _roshDesireUntil and now >= _roshDesireUntil - 2.0 then
		return _roshCachedDesire
	end
	local res = ComputeRoshDesire()
	_roshCachedDesire = res
	local gap = (bot:GetActiveMode() == BOT_MODE_ROSHAN) and 0.10 or (0.20 + ((bot:GetPlayerID() or 0) % 5) * 0.015)
	_roshDesireUntil = now + gap
	return res
end
-- A visible boss is entered only with the currently assessed local cohort.
local function GetRequiredAlliesForRoshan()
 if capacity and capacity.ready then return capacity.count end
 return 4
end

-- Try to find Roshan handle: check local, then shared, then scan nearby
local function FindRoshan()
 local visible=require(GetScriptDirectory()..'/FuncLib/systems/major_objective_sight').Visible('roshan')
 if visible then Roshan=visible;Fu.Utils.GameStates.roshHandle=visible;return end
	-- Use shared handle if valid
	local shared = Fu.Utils.GameStates.roshHandle
	if Fu.Utils.IsValidUnit(shared) then
		Roshan = shared
		return
	end
	-- Scan nearby neutral creeps
	local nCreeps = bot:GetNearbyNeutralCreeps(1600)
	for _, c in pairs(nCreeps) do
		if c:GetUnitName() == "npc_dota_roshan" then
			Roshan = c
			Fu.Utils.GameStates.roshHandle = c
			return
		end
	end
end

-- Old damage to the Ancient is not a permanent ban on every future objective.
-- When it is weak, visible creeps still at the Ancient remain a defence reason.
local homeCreepNext=-1;local homeCreepThreat=false
local function HomeCreepsThreatenWeakAncient(home)
 if not home or not Fu.Utils.IsValidUnit(home)or Fu.GetHP(home)>=.6 then return false end
 if DotaTime()<homeCreepNext then return homeCreepThreat end
 homeCreepNext=DotaTime()+.5;homeCreepThreat=false
 for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS)or{})do
  if Fu.Utils.IsValidUnit(u)and u:GetTeam()~=bot:GetTeam()and u:CanBeSeen()
   and GetUnitToLocationDistance(u,home:GetLocation())<1200 then homeCreepThreat=true;break end
 end
 return homeCreepThreat
end

function GetDesireHelper()
	if DotaTime()<(bot._roshRestUntil or -1)or bot._battleExit and DotaTime()<(bot._battleExit.untilTime or -1)then return 0 end
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return BOT_MODE_DESIRE_NONE end

	-- Enemies pushing our HG or at ancient: base defense dominates Roshan.
	local _roshAncient = GetAncient(GetTeam())
	if Fu.Utils.CountEnemyHeroesOnHighGround(GetTeam()) >= 2
		or (_roshAncient and Fu.Utils.CountEnemyHeroesNear(_roshAncient:GetLocation(), 2500) >= 1) then
		return BOT_MODE_DESIRE_NONE
	end

	if not Fu.Utils.IsValidUnit(Roshan) then
		FindRoshan()
	end

	local roshLoc = Fu.GetCurrentRoshanLocation()
	if not roshLoc or ContestedPit(roshLoc)then return BOT_MODE_DESIRE_NONE end
	local nTeam = GetTeam()
	local aliveAlly = Fu.GetNumOfAliveHeroes(false)
	local aliveEnemy = Fu.GetNumOfAliveHeroes(true)


	-- Track Roshan alive time for desire multiplier
	shouldKillRoshan = Fu.IsRoshanAlive()
	if shouldKillRoshan and not roshTimeFlag then
		sinceRoshAliveTime = DotaTime()
		roshTimeFlag = true
	elseif not shouldKillRoshan then
		sinceRoshAliveTime = 0
		roshTimeFlag = false
	end

	if DotaTime()-lastDPSCheck>=1 then
		lastDPSCheck=DotaTime();capacity=Capability.Assess(bot,Roshan,Fu,Tempo.Current());initDPSFlag=capacity.ready and capacity.members[bot:GetPlayerID()]
        if capacity.reason~=(bot._lastRoshCapacityReason or '')then bot._lastRoshCapacityReason=capacity.reason;print('[ROSH_CAPACITY] t='..DotaTime()..' pid='..bot:GetPlayerID()..' reason='..capacity.reason..' count='..tostring(capacity.count)..' killTime='..tostring(capacity.killTime))end
	end

	-- Don't Roshan if enemies are threatening our base
	if Fu.GetEnemiesAroundAncient(bot, 2000)>2 or HomeCreepsThreatenWeakAncient(_roshAncient)then
		return BOT_MODE_DESIRE_NONE
	end

	-- If Roshan is being fought (HP dropping), commit — don't abandon mid-fight
	if Fu.Utils.IsValidUnit(Roshan) then
		local roshHP = Roshan:GetHealth() / Roshan:GetMaxHealth()
		if roshHP < 0.8 and AlliedPitFight() and initDPSFlag then
			return RemapValClamped(roshHP, 0.8, 0.0, 0.9, 1.0)
		end
	end

	-- Visible local contest/base guards above remain authoritative; global alive counts
	-- do not establish whether the actual nearby cohort can finish the boss.


	if shouldKillRoshan and initDPSFlag then
		-- Human pinged Roshan: max desire
		local human, humanPing = Fu.GetHumanPing()
		if human ~= nil and DotaTime() > 5.0 then
			if humanPing ~= nil and humanPing.normal_ping
			and GetUnitToLocationDistance(human, roshLoc) < 4500
			and Fu.GetDistance(humanPing.location, roshLoc) < 600
			and DotaTime() < humanPing.time + 5.0
			then
				return 0.95
			end
		end

		-- Capability replaces the old fixed 15/20-minute unlock. No clock guarantees a kill.

		-- Core desire: Valve's GetRoshanDesire scaled by time since Roshan spawned
		local mul = RemapValClamped(DotaTime(), sinceRoshAliveTime, sinceRoshAliveTime + (2.5 * 60), 1, 2)
		local nRoshanDesire = math.max(.52,RemapValClamped(GetRoshanDesire() * mul, 0, 1, 0, BOT_MODE_DESIRE_ABSOLUTE))

		-- 4+ allies near pit: override to high desire
		local nAlliesNearRosh = Fu.GetAlliesNearLoc(roshLoc, 1600)
		if #nAlliesNearRosh >= 4 then
			nRoshanDesire = 0.9
		end

		-- Reduce (not block) if actively pushing HG
		local bPushingHG = Fu.Utils.IsTeamPushingSecondTierOrHighGround(bot)
		if bPushingHG and #nAlliesNearRosh < 3 then
			nRoshanDesire = nRoshanDesire * 0.6
		end

		return Clamp(nRoshanDesire, 0, BOT_MODE_DESIRE_VERYHIGH)
	end

    if shouldKillRoshan and (not Fu.Utils.IsValidUnit(Roshan)or not Roshan:CanBeSeen())and Capability.CanProbe(bot,roshLoc,Fu)then
        if probeStarted and DotaTime()-probeStarted>9 then YieldAttempt('probe_without_sighting');probeStarted=nil;return 0 end
        probeCandidate={at=DotaTime(),point=roshLoc};return .94
    end
	return BOT_ACTION_DESIRE_NONE
end

local ROSH_GATHER_RADIUS = 1000  -- how close counts as "gathered"
local ROSH_GATHER_DIST   = 900 -- wait this far from pit center (outside pit)
local ROSH_PIT_RADIUS    = 300   -- must be within this distance of roshLoc to count as "inside pit"

function Think()
	-- The engine may call the old mode briefly while arbitration catches up.
	-- Its failed attempt must stay released, not recreate/extend the retry rest.
	if DotaTime()<(bot._roshRestUntil or -1)then return end
    if not Fu.IsRoshanAlive()then
        RoshanActivity.End(bot,'boss_dead')
        attempt=nil;probeStarted=nil
        if ownedBossTarget and bot:GetTarget()==ownedBossTarget then bot:SetTarget(nil)end
        ownedBossTarget=nil;return
    end
	if not bot:IsAlive() or Fu.CanNotUseAction(bot)or bot:IsUsingAbility()or bot:IsCastingAbility()or bot:IsChanneling()or bot:NumQueuedActions()>0 then return end

	local roshLoc = Fu.GetCurrentRoshanLocation()
	if roshLoc == nil then return end
	if not AttemptProgress(roshLoc)then return end

	-- HP dip: back off briefly so Roshan retargets another ally
	if bot._roshDipActive then
		-- Move away from Roshan but stay near pit (not 500 units away)
		local awayDir = Fu.AdjustLocationWithOffsetTowardsFountain(roshLoc, 300)
		bot:Action_MoveToLocation(awayDir)
		return
	end

	-- Find Roshan handle (shared across team)
	if not Fu.Utils.IsValidUnit(Roshan) then
		FindRoshan()
	end

	if not Fu.Utils.IsValidUnit(Roshan)or not Roshan:CanBeSeen()then
        if not Capability.CanProbe(bot,roshLoc,Fu)then YieldAttempt('probe_owner_lost');return end
        if require(GetScriptDirectory()..'/FuncLib/systems/major_objective_sight').Empty('roshan',roshLoc,bot)then YieldAttempt('visible_pit_empty');return end
        if not probeStarted then probeStarted=DotaTime();print('[ROSH_ATTEMPT] t='..DotaTime()..' pid='..bot:GetPlayerID()..' phase=local_probe')end
        if DotaTime()-probeStarted>9 then YieldAttempt('probe_without_sighting');return end
        bot:Action_MoveToLocation(roshLoc);return
    end
    probeStarted=nil
	capacity=Capability.Assess(bot,Roshan,Fu,Tempo.Current())
	if not capacity.ready or not capacity.members[bot:GetPlayerID()]then YieldAttempt('capacity_'..capacity.reason);return end
    if not RoshanActivity.Refresh(bot,Roshan,capacity,Tempo.Current())then YieldAttempt('cohort_lease_lost');return end
	local distToRosh = GetUnitToLocationDistance(bot, roshLoc)
	local insidePit = distToRosh <= ROSH_PIT_RADIUS
	local roshBeingAttacked = AlliedPitFight() and Fu.GetHP(Roshan) < 0.9

	-- Helper: walk into pit center (used by multiple phases)
	local function EnterPit()
		bot:Action_MoveToLocation(roshLoc)
	end

	-- Helper: attack Roshan (only if inside pit)
	local function AttackRoshan()
		if Fu.Utils.IsValidUnit(Roshan) and Fu.CanBeAttacked(Roshan) and GetUnitToUnitDistance(bot,Roshan)<=bot:GetAttackRange()+100 then
			bot:SetTarget(Roshan);ownedBossTarget=Roshan
			bot:Action_AttackUnit(Roshan, true)
		else
			EnterPit()
		end
	end

	-- If Roshan is already being fought (HP < 90%), skip gather — enter pit and attack
	if roshBeingAttacked then
		AttackRoshan()
		return
	end

	-- Count gathered allies near gather point
	local gatherPoint = Fu.AdjustLocationWithOffsetTowardsFountain(roshLoc, ROSH_GATHER_DIST)
	local alliesNearGather = Fu.GetAlliesNearLoc(gatherPoint, ROSH_GATHER_RADIUS)
	local alliesCount = 0
	for _, ally in pairs(alliesNearGather) do
		if Fu.IsValidHero(ally) and ally:IsAlive() and not ally:IsIllusion() then
			alliesCount = alliesCount + 1
		end
	end

	local requiredAllies = GetRequiredAlliesForRoshan()
	local distToGather = GetUnitToLocationDistance(bot, gatherPoint)

	-- PHASE 1: GATHER outside pit — wait for team
	if alliesCount < requiredAllies then
		if distToGather > 50 then
			bot:Action_MoveToLocation(gatherPoint + RandomVector(100))
		end
		if DotaTime() > (bot._lastRoshGatherPing or 0) + 8 then
			bot._lastRoshGatherPing = DotaTime()
			Fu.ModeAnnounce(bot, 'say_roshan', 8)
		end
		return
	end

	-- PHASE 2: ENTER pit — enough allies gathered, walk into pit
	-- Must reach within ROSH_PIT_RADIUS of roshLoc before attacking
	if not Fu.Utils.IsValidUnit(Roshan)or GetUnitToUnitDistance(bot,Roshan)>bot:GetAttackRange()+100 then
		EnterPit()
		return
	end

	-- PHASE 3: ATTACK — inside pit, hit Roshan
	if Fu.Utils.IsValidUnit(Roshan) and Fu.CanBeAttacked(Roshan) then
		bot:SetTarget(Roshan);ownedBossTarget=Roshan
			bot:Action_AttackUnit(Roshan, true)
	else
		-- Roshan not visible yet, walk around pit center to find him
		bot:Action_MoveToLocation(roshLoc + RandomVector(50))
	end
end

local EntryGuard=require(GetScriptDirectory()..'/FuncLib/systems/runtime_guard')
GetDesire=EntryGuard.Wrap(GetDesire,'mode_roshan_generic.lua:GetDesire',0)
Think=EntryGuard.Wrap(Think,'mode_roshan_generic.lua:Think')
