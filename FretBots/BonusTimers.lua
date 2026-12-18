-- Registers a timer function that's used to do things at certain points during the game

-- This registers the Timer helpers
require 'bots.FretBots.Timers'
 -- global debug flag
require 'bots.FretBots.Debug'
-- DataTables and associated globals
require 'bots.FretBots.DataTables'
-- Settings
require 'bots.FretBots.Settings'
-- Utilities
require 'bots.FretBots.Utilities'
-- Award functions
require 'bots.FretBots.AwardBonus'
-- Flags for tracking status
require 'bots.FretBots.Flags'
-- Neutral Item Helpers
require 'bots.FretBots.NeutralItems'
local StaticNeutralsMatchup = require('bots.FretBots.neutrals_data')

-- local debug flag
local thisDebug = false;
local isDebug = Debug.IsDebug() and thisDebug;
local isDebugChat = isDebug and true

-- announce bonuses to chat?
local isChat = true;

-- Instantiate ourself
if BonusTimers == nil then
	BonusTimers = {}
end

-- timer names
local names =
{
	neutralItemFindTimer = 'NeutralItemFindTimer',
	perMinuteTimer = 'PerMinuteTimer',
	neutralItemDoleTimer = 'NeutralItemDoleTimer',
}
local inits =
{
	neutralItemFindTimer  = false,
	perMinuteTimer        = false,
	neutralItemDoleTimer  = false
}

-- Internal flags for flagging if stuff has been done
-- set to true if any given tier has been awarded
local tiersAwarded = {false,false,false,false,false}
-- current award instance (irrespective of offset). used to index timings
local award = 1
-- default neutral timer find interval
local neutralFindInterval = 1
-- default neutral timer dole interval
local neutralDolenterval = 10
-- max tier
local maxTier = require('bots.FretBots.SettingsNeutralItemTable').maxTier
-- Per Minute Timer Interval
local perMinuteTimerInterval = 60
-- amount of neutrals found per tier
local tierAwards = {
	[2] = {0,0,0,0,0},
	[3] = {0,0,0,0,0}
}
-- current neutral items available to dole
NeutralStash = {
	[2] = {{},{},{},{},{}},
	[3] = {{},{},{},{},{}},
}
-- all items ever found
AwardedNeutrals = {}

-- master table (items don't get removed from this one)
local masterNeutralTable = require('bots.FretBots.SettingsNeutralItemTable')

-- returns true if we've found every item we can
function BonusTimers:IsFindingDone()
	for team = 2, 3 do
	for i, count in ipairs(tierAwards[team]) do
		if count < Settings.neutralItems.maxPerTier[i] then
			return false
		end
	end
end
	return true
end

function BonusTimers:GetBestItems(neediest, tier)
    local sItemName = nil
    local heroData = StaticNeutralsMatchup[neediest.stats.internalName]['neutral']
    if heroData and heroData[nTier] then
        sItemName = NeutralItems.SelectItem(heroData[nTier])
    else
        sItemName = hNeutralItemsList[nTier][RandomInt(1, #hNeutralItemsList[nTier])]
    end
	if sItemName then
		return {sItemName}
	end
	return NeutralItems:GetTokenTableForTier(tier)
end

-- Helper: select and give the best neutral item to a bot for a tier.
-- Handles ALL state changes: gives item, updates neutralsFound, sets next timing.
local function AwardNeutralToBot(bot, tier, team)
	local items = NeutralItems:GetTokenTableForTier(tier)
	if items == nil then return false end

	local bestItem, bestDesire = nil, 0
	for _, item in ipairs(items) do
		local desire = NeutralItems:GetBotDesireForItem(bot, item)
		Debug:Print(bot.stats.name..': item: '..item.realName..' : '..desire)
		if bestItem == nil or desire > bestDesire then
			bestItem = item
			bestDesire = desire
		end
	end

	if bestItem then
		NeutralItems:GiveToUnit(bot, bestItem)
		if Settings.neutralItems.announce then
			Utilities:AnnounceNeutral(bot, bestItem, MSG_NEUTRAL_FIND)
		end
	end

	-- Update state AFTER giving item
	bot.stats.neutralsFound = tier
	tierAwards[team][tier] = tierAwards[team][tier] + 1

	-- Set timing for next tier (don't call SetBotFindTier — it double-mutates neutralsFound)
	local nextTiming = tier < maxTier and Settings.neutralItems.timings[tier + 1] or nil
	if nextTiming ~= nil then
		local shift = NeutralItems:GetTimingDifficultyScaleShift(tier + 1)
		local variance = Utilities:GetIntegerVariance(Settings.neutralItems.variance)
		bot.stats.neutralTiming = nextTiming + variance + shift
		if bot.stats.neutralTiming < 0 then bot.stats.neutralTiming = 0 end
		Debug:Print(bot.stats.name..': Next timing for tier '..(tier+1)..': '..bot.stats.neutralTiming)
	else
		bot.stats.neutralTiming = -1 -- no more tiers
	end

	if tierAwards[team][tier] >= Settings.neutralItems.maxPerTier[tier] then
		NeutralItems:CloseBotFindTier(tier, team)
	end
	return true
end

-- Awards neutral items to bots based on Settings.
-- Rules:
--   1. Don't award tier N+1 until ALL bots on BOTH teams have tier N
--   2. Award at most one bot per team per tick (prevents cascading)
--   3. Both teams are processed each tick (fairness)
function BonusTimers:NeutralItemFindTimer()
	local gameTime = Utilities:GetAbsoluteTime()
	if gameTime < 0 then return math.ceil(gameTime * -1) end
	if BonusTimers:IsFindingDone() then
		Timers:RemoveTimer(names.neutralItemFindTimer)
		Utilities:Print('NeutralItemFindTimer done.  Unregistering.', MSG_CONSOLE_GOOD)
		return nil
	end

	-- Find the lowest tier that any bot still needs across both teams.
	-- This blocks tier N+1 until everyone has tier N.
	local lowestPendingTier = nil
	for team = 2, 3 do
		for _, bot in pairs(AllBots[team]) do
			if bot.stats then
				local botTier = bot.stats.neutralsFound + 1
				if Settings.neutralItems.maxPerTier[botTier] ~= nil then
					if lowestPendingTier == nil or botTier < lowestPendingTier then
						lowestPendingTier = botTier
					end
				end
			end
		end
	end

	if lowestPendingTier == nil then
		return neutralFindInterval
	end

	-- Award one bot per team that needs lowestPendingTier and whose timer expired.
	for team = 2, 3 do
		local awarded = false
		for _, bot in pairs(AllBots[team]) do
			if not awarded and bot.stats then
				local botTier = bot.stats.neutralsFound + 1
				if botTier == lowestPendingTier
				and bot.stats.neutralTiming ~= nil
				and bot.stats.neutralTiming >= 0
				and gameTime >= bot.stats.neutralTiming
				and tierAwards[team][botTier] < Settings.neutralItems.maxPerTier[botTier] then
					AwardNeutralToBot(bot, botTier, team)
					awarded = true
				end
			end
		end
	end

	return neutralFindInterval
end

-- Awards neutral items to bots based on Settings
function BonusTimers:NeutralItemFindTimer___()
	local gameTime = Utilities:GetAbsoluteTime()
	-- Don't do anything if time is negative
	if gameTime < 0 then return math.ceil(gameTime * -1) end
	-- Stop if we've given all bots tier 5 items
	if BonusTimers:IsFindingDone() then
		Timers:RemoveTimer(names.neutralItemFindTimer)
		Utilities:Print('NeutralItemFindTimer done.  Unregistering.', MSG_CONSOLE_GOOD)
		return nil
	end
	-- Logic to do things here, we'll use this method primarily for giving neutrals to bots
	local interval = 0
	-- loop over all bots
	for team = 2, 3 do
	for _, bot in pairs(AllBots[team]) do
		-- if time is greater than stats.neutralTiming, we try to award an item
		-- negative numbers disable the award
		local tier =  bot.stats.neutralsFound + 1
		if gameTime > bot.stats.neutralTiming and
			 bot.stats.neutralTiming >= 0 and
			 bot.stats.neutralTiming ~= nil and
			 tierAwards[team][tier] < Settings.neutralItems.maxPerTier[tier] then
			-- Register NeutralItemDoleTimer (This will only happen once)
			------ 7.33 Edits - This is now unnecessary
			----if not inits.neutralItemDoleTimer then
			----  print('Item dropped! Registering NeutralItemDoleTimer.')
			----  Timers:CreateTimer(names.neutralItemDoleTimer, {callback =  BonusTimers['NeutralItemDoleTimer']} )
			----  inits.neutralItemDoleTimer = true
			----end
			------ End 7.33 Edits
			-- Increment tiers 'found' for this bot
			bot.stats.neutralsFound = tier
			-- Check if tier still has items to award
			if tierAwards[team][tier] < Settings.neutralItems.maxPerTier[tier] then
				-- increment awards
				tierAwards[team][tier] = tierAwards[team][tier] + 1
				-- Get the neediest bot
				local neediest = NeutralItems:NeediestBotForToken(tier)
				if neediest ~= nil then
					------ 7.33 Edits - This is now obsolete
					------ Based on settings, award this bot a suitable item directly, or
					------ just roll one randomly and leave it for the doler
					----local item
					----if Settings.neutralItems.assignRandomly then
					----  item = NeutralItems:SelectRandomItem(tier)
					------ harder: just get the bot an item we know they like
					----else
					----  item = NeutralItems:SelectRandomItem(tier, neediest)
					----end
					------ End 7.33 Edits
					-- Get the table for this tier for this bot
					-- local items = NeutralItems:GetTokenTableForTier(tier)
					local items = BonusTimers:GetBestItems(neediest, tier)
					Debug:Print(items, "GetBestItems for "..neediest.stats.name)
					-- sanity check
					if items ~= nil then
						-- Debug
						-- for _, item in ipairs(items) do
						-- 	local desire = NeutralItems:GetBotDesireForItem(neediest, item)
						-- 	Debug:Print(neediest.stats.name..': '..' item: '..item.realName.. ' : '..desire)
						-- end

						-- Select the best item
						local bestItem
						if #items == 1
						then
							bestItem = items[1] -- NeutralItems:GetItemForInternalName(items[1])
						else
							local bestDesire = 0
							for _, item in ipairs(items) do
								if bestItem == nil then
									bestItem = item
									bestDesire = NeutralItems:GetBotDesireForItem(neediest, item)
									Debug:Print(neediest.stats.name..': '..item.realName..': '..tostring(bestDesire))
								else
									local desire = NeutralItems:GetBotDesireForItem(neediest, item)
									Debug:Print(neediest.stats.name..': '..item.realName..': '..tostring(desire))
									if desire > bestDesire then
										bestItem = item
										bestDesire = desire
									end
								end
							end
						end
						if bestItem then
							Debug:Print(bestItem, "Best neutral item for "..neediest.stats.name)
							-- Give it
							NeutralItems:GiveToUnit(neediest, bestItem)
							-- perhaps announce the item has been found
							if Settings.neutralItems.announce then
								Utilities:AnnounceNeutral(neediest, bestItem, MSG_NEUTRAL_FIND)
							end
							-- put the item in the stash
							--table.insert(NeutralStash[tier], item)
							-- add the item to the list of awarded items
							-- ##TODO: Query returns to make sure we only put items in the stash
							-- that we created, rather than items the bot may have picked up
							-- on its own in game.  This would probably have holes anyway, since
							-- we can't tell items apart
							--table.insert(AwardedNeutrals, item)
						end
					end
				
					-- Set time for next find
					NeutralItems:SetBotFindTier(bot, tier + 1)
				end
			end
			-- Close the tier if we hit the limit
			if tierAwards[team][tier] >= Settings.neutralItems.maxPerTier[tier] then
				NeutralItems:CloseBotFindTier(tier, team)
			end
		end
	end
	end
	return neutralFindInterval
end

-- converts an ingame name into an item object.
function BonusTimers:GetItemFromName(name)
	for _, item in ipairs(masterNeutralTable.items) do
		if item.name == name then return item end
	end
	return nil
end

-- Manages giving items to bots from the stash
function BonusTimers:NeutralItemDoleTimer()
	pcall(function ()
		repeat
			-- Do we have something to do?
			for team = 2, 3 do
			local itemToDole = BonusTimers:GetNextItemToDole(team)
			if itemToDole ~= nil then
				-- Items in stash only get one chance to be doled, so remove it whether
				-- we actually assign it or not
				BonusTimers:RemoveItemFromStash(itemToDole, team)
				-- try to find a bot that wants it
				for _, bot in ipairs(AllBots[team]) do
					-- Bot wants?
					local botWants, newDesire, currentDesire = NeutralItems:DoesBotPreferItem(bot, itemToDole)
					if botWants then

						--Debug:Print(bot.stats.name..': Wants '..itemToDole.realName..': '..newDesire..', '..currentDesire)
						-- update assignment table
						bot.stats.assignedNeutral = itemToDole
						-- Give item, check for replacement
						local replacedItemName = NeutralItems:GiveToUnit(bot, itemToDole)
						-- if bot had an item . . .
						if replacedItemName ~= nil then
							local item = BonusTimers:GetItemFromName(replacedItemName)
							if item then
								-- announce, maybe
								if Settings.neutralItems.announce then
									--##Temporarily disabled because it's annoying
									--Utilities:AnnounceNeutral(bot, item, MSG_NEUTRAL_RETURN)
								end
								-- return old item to stash
								table.insert(NeutralStash[team][item.tier], item)
							end
						end
						-- announce item taking, maybe
						if Settings.neutralItems.announce then
							Utilities:AnnounceNeutral(bot, itemToDole, MSG_NEUTRAL_TAKE)
						end
						break
					end
				end
				end
			end
		until itemToDole == nil
		return neutralDolenterval
	end)
end

-- Returns the next item to dole, or nil
function BonusTimers:GetNextItemToDole(team)
	for tier = maxTier, 1, -1 do
		if #NeutralStash[team][tier] > 0 then
			return NeutralStash[team][tier][1]
		end
	end
end

-- removes a specific item from the stash
function BonusTimers:RemoveItemFromStash(item, team)
	for _, tierStash in ipairs(NeutralStash[team]) do
		for i, stashItem in ipairs(tierStash) do
			if stashItem == item then
				table.remove(tierStash,i)
				return
			end
		end
	end
end

-- timer for adjusting gpm/xpm
function BonusTimers:PerMinuteTimer()
	-- inform we've registered
	if not inits.perMinuteTimer then
		log('PerMinuteTimer method registered')
		inits.perMinuteTimer = true
	end
	-- if no bots, unregister
	if AllBots == nil then
		Timers:RemoveTimer(names.perMinuteTimer)
		return nil
	end
	local isApply = false

	-- Get GPM/XPM tables
	local gpm, xpm = DataTables:GetPerMinuteTables()
	-- loop over all bots
	for team = 2, 3 do
	for _, bot in pairs(AllBots[team]) do
		if bot ~= nil then
			if bot.stats == nil then
				log('[ERROR]. Bot has no stats:')
				DeepPrintTable(bot)
				return
			end

			-- GPM bonus
			local goldBonus, xpBonus = AwardBonus:GetPerMinuteBonus(bot, gpm, xpm)
			if goldBonus > 0 then
				AwardBonus:gold(bot, goldBonus)
			end
			if xpBonus > 0 then
				AwardBonus:Experience(bot, xpBonus)
			end
		end
	end
	end
	-- return interval
	return perMinuteTimerInterval
end

-- One time bonus given to bots at game start
local startAwards = {}
local function startAwardOnce(bot, key, callback)
	startAwards[bot] = startAwards[bot] or {}
	if startAwards[bot][key] then return end
	callback()
	startAwards[bot][key] = true
end
function BonusTimers:GameStartBonus()
	for team = 2, 3 do
	for _, bot in pairs(AllBots[team]) do
		require('bots.FretBots.AttributeDiagnostics').Snapshot(bot,'initial_before')
	end
	local msg = 'Bots given starting bonuses:'
	local awarded = false
	if Settings.difficulty >= 1 then
		for _, bot in pairs(AllBots[team]) do
			-- HP regen
			startAwardOnce(bot, 'healthRegen', function() bot:SetBaseHealthRegen(bot:GetBaseHealthRegen() * Utilities:RemapValClamped(Settings.difficultyScale / bot:GetBaseHealthRegen(), 0, 10, 1.2, 6)) end)
			-- Mana regen
			startAwardOnce(bot, 'manaRegen', function() bot:SetBaseManaRegen(bot:GetBaseManaRegen() * Utilities:RemapValClamped(Settings.difficultyScale / bot:GetBaseManaRegen(), 0, 10, 1.6, 10)) end)
			-- bot:SetHPRegenGain(5 * Settings.difficultyScale)
			-- bot:SetManaRegenGain(5 * Settings.difficultyScale)
		end
	end
	-- The user's configured death-award limit is authoritative at every difficulty.
	-- Never increase it as a side effect of applying starting bonuses.

	-- Gold
	if Settings.gameStartBonus.gold  > 0 then
		msg = msg .. ' Gold: '.. Settings.gameStartBonus.gold
		awarded = true
		for _, bot in pairs(AllBots[team]) do
			startAwardOnce(bot, 'gold', function() AwardBonus:gold(bot, Settings.gameStartBonus.gold + Settings.difficulty * Settings.gameStartBonusTimesDifficulty.gold) end)
		end
	end
	-- Armor
	if Settings.gameStartBonus.armor  > 0 then
		msg = msg .. ' Armor: '.. Settings.gameStartBonus.armor
		awarded = true
		for _, bot in pairs(AllBots[team]) do
			startAwardOnce(bot, 'armor', function() AwardBonus:armor(bot, Settings.gameStartBonus.armor + Settings.difficulty / 2 * Settings.gameStartBonusTimesDifficulty.armor) end)
		end
	end
	-- magicResist
	if Settings.gameStartBonus.magicResist  > 0 then
		msg = msg .. ' Magic Resist: '.. Settings.gameStartBonus.magicResist
		awarded = true
		for _, bot in pairs(AllBots[team]) do
			startAwardOnce(bot, 'magicResist', function() AwardBonus:magicResist(bot, Settings.gameStartBonus.magicResist + Settings.difficulty / 2 * Settings.gameStartBonusTimesDifficulty.magicResist) end)
		end
	end
	-- Levels
	if Settings.gameStartBonus.levels  > 0 then
		msg = msg .. ' Levels: '.. Settings.gameStartBonus.levels
		awarded = true
		for _, bot in pairs(AllBots[team]) do
			startAwardOnce(bot, 'levels', function() AwardBonus:levels(bot, Settings.gameStartBonus.levels + Settings.difficulty / 2 * Settings.gameStartBonusTimesDifficulty.levels) end)
		end
	end
	-- Stats
	if Settings.gameStartBonus.stats  > 0 then
		msg = msg .. ' Stats: '.. Settings.gameStartBonus.stats
		awarded = true
		for _, bot in pairs(AllBots[team]) do
			startAwardOnce(bot, 'stats', function() AwardBonus:stats(bot, Settings.gameStartBonus.stats + Settings.difficulty / 2 * Settings.gameStartBonusTimesDifficulty.stats) end)
		end
	end
	-- neutral
	if Settings.gameStartBonus.neutral  > 0 then
		msg = msg .. ' Neutral: '.. Settings.gameStartBonus.neutral
		awarded = true
		for _, bot in pairs(AllBots[team]) do
			startAwardOnce(bot, 'neutral', function() AwardBonus:neutral(bot, Settings.gameStartBonus.neutral + Settings.difficulty / 2 * Settings.gameStartBonusTimesDifficulty.neutral) end)
		end
	end

	-- -- do not announce, not accurate now.
	for _, bot in pairs(AllBots[team]) do
		require('bots.FretBots.AttributeDiagnostics').Snapshot(bot,'initial_after')
	end
	-- if awarded then
	-- 	Utilities:Print(msg, MSG_WARNING, ATTENTION)
	-- end
end
end

-- registers the bonus timner listeners
function BonusTimers:Register()
	-- Game start bonus - Special case that happens one time when BonusTimers are registered
	BonusTimers:GameStartBonus()
	-- Register NeutralItemFindTimer
	if not inits.neutralItemFindTimer then
		if isDebug then
			DeepPrintTable(Settings.neutralItems)
		end
		log('Registering NeutralItemFindTimer.')
		Timers:CreateTimer(names.neutralItemFindTimer, {callback =  BonusTimers['NeutralItemFindTimer']} )
		inits.neutralItemFindTimer = true
	end
	-- Register per minute timer (first executed one minute after game start so we're
	-- not dividing by a decimal and inflating GPM/XPM
	if not inits.perMinuteTimer then
		log('Registering PerMinuteTimer.')
		Timers:CreateTimer(names.perMinuteTimer, {endTime = perMinuteTimerInterval, callback =  BonusTimers['PerMinuteTimer']} )
		inits.perMinuteTimer = true
	end
end

-- Keep the horn event immediate, with a bounded-interval fallback if it fails.
-- Register can resume after a partial startup: each starting award is journaled above.
function BonusTimers:TryStartup()
	if self.startupComplete then return true end
	if GameRules:State_Get() ~= DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return false end
	local ok, err = pcall(BonusTimers.Register, BonusTimers)
	if not ok then
		require('bots/FuncLib/systems/log').emit('[FRET_STARTUP] phase=retry step=horn_bonuses detail='..tostring(err))
		return false
	end
	self.startupComplete = true
	if self.startupListener then StopListeningToGameEvent(self.startupListener); self.startupListener = nil end
	require('bots/FuncLib/systems/log').emit('[FRET_STARTUP] phase=bonuses_applied')
	return true
end

function BonusTimers:OnGameRulesStateChange()
	BonusTimers:TryStartup()
end

function BonusTimers:Initialize()
	if GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then return end
	if not Flags.isBonusTimersInitialized then
		self.startupListener = ListenToGameEvent('game_rules_state_change', Dynamic_Wrap(BonusTimers, 'OnGameRulesStateChange'), BonusTimers)
		Timers:CreateTimer('fretBonusStartupRetry', {endTime = 1, callback = function()
			if GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
				if BonusTimers.startupListener then StopListeningToGameEvent(BonusTimers.startupListener); BonusTimers.startupListener = nil end
				return nil
			end
			if BonusTimers:TryStartup() then return nil end
			return 1
		end})
		Flags.isBonusTimersInitialized = true
	end
	-- A late activation must not announce enabled bonuses until Register succeeds.
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS and not BonusTimers:TryStartup() then
		error('FretBots starting bonuses pending; retry scheduled')
	end
end
