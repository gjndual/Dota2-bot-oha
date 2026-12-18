-- Install global `log(fmt, ...)` for this (FretBots) sandbox. Must be required
-- before any log(...) call. IsDebug is set in bots/FretBots/Debug.lua.
require('bots/FuncLib/systems/log')

local function StartFretBots()
-- LinkLuaModifier("modifier_fret_damage_increase", "FretBots/modifiers/modifier_seasonal_party_hat.lua", LUA_MODIFIER_MOTION_NONE)
if GetScriptDirectory == nil then GetScriptDirectory = function() return "bots" end end
-- Version information
local Version = require 'bots.FuncLib.systems.version'
-- Print version to console
log('Open Hyper AI (OHA). Starting Fretbots mode: %s', Version.number)
-- Dependencies
-- global debug flag
require 'bots.FretBots.Debug'
-- Other Flags
require 'bots.FretBots.Flags'
-- DataTables has helper functions for generating data structures we consume, and querying/acting on that data
require 'bots.FretBots.DataTables'
-- Entity Killed monitors kills and provides bonuses (if settings dictate)
require 'bots.FretBots.OnEntityKilled'
-- Entity hurt monitors damage and updates stat tables accordingly
require 'bots.FretBots.OnEntityHurt'
-- Timers for periodic bonuses
require 'bots.FretBots.BonusTimers'
-- Utilities
require 'bots.FretBots.Utilities'
-- Dynamic Difficulty Adjustor
require 'bots.FretBots.DynamicDifficulty'
-- Settings
require 'bots.FretBots.Settings'
-- Timers
require 'bots.FretBots.Timers'
-- Hero Specifc Extensions
require 'bots.FretBots.HeroLoneDruid'
-- Role Determination
require 'bots.FretBots.RoleDetermination'
-- Neutral items
require 'bots.FretBots.NeutralItems'
require 'bots.FretBots.modifiers.Modifier'

-- Instantiate ourself
if FretBots == nil then
	FretBots = {}
end

-- Keep completed startup phases across a deliberate script reload. Never reset bonuses.
FretBots.startup = FretBots.startup or {phases = {}, attempts = 0}
local startup = FretBots.startup
local playersLoadedTimerName = 'playersLoadedTimerName'
local function startupLog(message)
	require('bots/FuncLib/systems/log').emit('[FRET_STARTUP] '..message)
end

function FretBots:Initialize()
	if startup.complete then return end
	if not startup.seeded then FretBots:SetRandomSeed(); startup.seeded = true end
	-- A new timer with the same name replaces a failed/old startup timer safely.
	Timers:CreateTimer(playersLoadedTimerName, {endTime = 1, callback = FretBots['PlayersLoadedTimer']})
end

function FretBots:CheckBots()
	local ready, expected = 0, 0
	for team = DOTA_TEAM_GOODGUYS, DOTA_TEAM_BADGUYS do
		for i = 1, PlayerResource:GetPlayerCountForTeam(team) do
			local id = PlayerResource:GetNthPlayerIDOnTeam(team, i)
			if id and id >= 0 then
				expected = expected + 1
				local hero = PlayerResource:GetSelectedHeroEntity(id)
				if not hero then
					local player = PlayerResource:GetPlayer(id)
					hero = player and player:GetAssignedHero()
				end
				if hero and not hero:IsNull() and hero:IsRealHero() and hero:GetPlayerID() == id then ready = ready + 1 end
			end
		end
	end
	startup.ready, startup.expected = ready, expected
	return expected > 0 and ready == expected
end

function FretBots:PlayersLoadedTimer()
	if startup.complete or GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then return nil end
	-- Rune interaction compatibility has no difficulty/stat dependency. Install as
	-- soon as the map exists, so the difficulty vote cannot postpone opening runes.
	if not startup.phases.runePickup742 then
		local ok,ready=pcall(function()return require('bots.FretBots.RunePickupRuntime').Install()end)
		if ok and ready then startup.phases.runePickup742=true end
	end
 if not startup.phases.watcherInteraction742 then
  local ok,ready=pcall(function()return require('bots.FretBots.WatcherInteractionRuntime').Install()end)
  if ok and ready then startup.phases.watcherInteraction742=true end
 end
	startup.attempts = startup.attempts + 1
	local ok, ready = pcall(FretBots.CheckBots, FretBots)
	local waiting = not ok and 'roster_error' or (not ready and 'heroes' or (not Flags.isSettingsFinalized and 'vote' or (Utilities:IsTurboMode() == nil and 'courier' or nil)))
	if waiting then
		if startup.waiting ~= waiting or startup.attempts % 10 == 0 then
			startupLog('phase=waiting reason='..waiting..' ready='..tostring(startup.ready)..' expected='..tostring(startup.expected)..(not ok and ' detail='..tostring(ready) or ''))
		end
		startup.waiting = waiting
		return 1
	end
	startup.waiting = nil
	local phases = {
		{'stats', function() DataTables:Initialize() end},
		-- Fast intro skips can signal PRE_GAME before map entities exist.
		-- Retry the optional Fret server carrier bridge with the other phases.
		{'infest', function() require('bots.FretBots.InfestRuntime').Install() end},
        {'visage', function() require('bots.FretBots.VisageRuntime').Install() end},
        {'brewFire742', function() require('bots.FretBots.BrewFireRuntime').Install() end},
        {'runePickup742', function() require('bots.FretBots.RunePickupRuntime').Install() end},
		{'kills', function() EntityKilled:RegisterEvents() end},
		{'neutrals', function() NeutralItems:InitializeFindTimings() end},
		{'bonuses', function() BonusTimers:Initialize() end},
		{'roles', function() RoleDetermination:Initialize() end},
		{'hurt', function() EntityHurt:RegisterEvents() end},
		{'modifiers', function() Modifier:Initialize() end},
	}
	for _, phase in ipairs(phases) do
		if not startup.phases[phase[1]] then
			local success, err = pcall(phase[2])
			if not success then startupLog('phase=retry step='..phase[1]..' detail='..tostring(err)); return 1 end
			startup.phases[phase[1]] = true
		end
	end
	startup.complete = true
	startupLog('phase=ready heroes='..startup.ready..' bots='..(#AllBots[2]+#AllBots[3])..' difficulty='..tostring(Settings.difficulty)..' scale='..tostring(Settings.difficultyScale))
	local locale = require('bots/FuncLib/systems/localization').GetLocale() or ''
	local message
	if GameRules:State_Get() < DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		message = string.sub(locale,1,2) == 'zh' and 'FretBots 本地初始化完成；开战后应用开局加成。' or 'FretBots local initialization complete; starting bonuses apply at the horn.'
	else
		message = string.sub(locale,1,2) == 'zh' and 'FretBots 本地初始化完成，机器人加成已启用。' or 'FretBots local initialization complete; bot bonuses enabled.'
	end
	Utilities:Print(message, MSG_GOOD)
	return nil
end

-- Sets the random seed for the game, and burns off the initial bad random number
function FretBots:SetRandomSeed()
	local timeString = GetSystemTime()
	timeString = string.gsub(timeString,':','')
	local serverTime = Time()
	serverTime = serverTime - math.floor(serverTime)
	local seed = tonumber(timeString) + serverTime
	seed = math.floor(seed * 100000)
	math.randomseed(seed)
	local temp = math.random()
end

-- Start things up (only once)
if not Flags.isFretBotsInitialized then
	local teamNames = require 'bots.FuncLib.data.team_names'
	if teamNames.maxTeamSize ~= 12 then return end
	-- Welcome Message
	Utilities:Print('Welcome to Open Hyper AI (OHA)! FretBots enabled: ' .. Version.number, MSG_GOOD, MATCH_READY)
	-- Register the listener that will run Initialize() once the game starts
	Utilities:RegsiterGameStateListener(FretBots, 'Initialize', DOTA_GAMERULES_STATE_PRE_GAME )
	Flags.isFretBotsInitialized = true
else
	log("Fretbots mode has already been enabled for this game.")
	if GameRules:State_Get() >= DOTA_GAMERULES_STATE_PRE_GAME and not startup.complete then FretBots:Initialize() end
end

-- Server-authoritative illusion metadata for all OHA enemy targeting paths.
require("bots/FretBots/IllusionIdentity").Start()
end

local function CleanupFretAutoBootListener()
	if _G._ohaFretAutoBootListener and type(StopListeningToGameEvent) == 'function' then
		pcall(StopListeningToGameEvent, _G._ohaFretAutoBootListener)
	end
	_G._ohaFretAutoBootListener = nil
end

local function FindFretTimerHost()
	if GameRules and type(GameRules.GetGameModeEntity) == 'function' then
		local gm = GameRules:GetGameModeEntity()
		if gm and not gm:IsNull() then return gm end
	end
	if Entities then
		local f = Entities:FindByName(nil, 'dota_goodguys_fort')
			or Entities:FindByName(nil, 'dota_badguys_fort')
			or Entities:First()
		if f and not f:IsNull() then return f end
	end
	return nil
end

if GameRules and GameRules:State_Get() >= DOTA_GAMERULES_STATE_HERO_SELECTION then
	_G._ohaFretAutoStarted = true
	CleanupFretAutoBootListener()
	StartFretBots()
else
	local mapName = (type(GetMapName) == 'function' and GetMapName()) or ''
	if string.find(mapName, 'hero_demo', 1, true) then
		return
	end
	local function TryAutoBootFretBots()
		if _G._ohaFretAutoStarted then
			CleanupFretAutoBootListener()
			return nil
		end
		if not GameRules then return 0.5 end
		local st = GameRules:State_Get()
		if st >= DOTA_GAMERULES_STATE_POST_GAME then
			CleanupFretAutoBootListener()
			return nil
		end
		if st >= DOTA_GAMERULES_STATE_HERO_SELECTION then
			local host = FindFretTimerHost()
			if host and not _G._ohaFretHeroSelDelayArmed then
				_G._ohaFretHeroSelDelayArmed = true
				CleanupFretAutoBootListener()
				host:SetContextThink('oha_fret_autoboot_launch', function()
					if not _G._ohaFretAutoStarted then
						_G._ohaFretAutoStarted = true
						StartFretBots()
					end
					return nil
				end, 1.0)
				return nil
			elseif not host then
				_G._ohaFretAutoStarted = true
				CleanupFretAutoBootListener()
				StartFretBots()
				return nil
			end
			return nil
		end
		return 0.5
	end

	if not _G._ohaFretAutoBootListener and type(ListenToGameEvent) == 'function' then
		_G._ohaFretAutoBootListener = ListenToGameEvent('game_rules_state_change', function()
			TryAutoBootFretBots()
		end, nil)
	end
	local host = FindFretTimerHost()
	if host then
		host:SetContextThink('oha_fret_autoboot_poll', TryAutoBootFretBots, 0.5)
	end
	log('FretBots queued to auto-start upon entering Hero Selection.')
end
