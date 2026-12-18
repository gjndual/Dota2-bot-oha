local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
local X             = {}
local bot           = GetBot()

local Fu             = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local BeastTactics=require(GetScriptDirectory()..'/FuncLib/systems/beastmaster_tactics')
local AbilityCtx = require(GetScriptDirectory()..'/FuncLib/systems/ability_context')
local Minion        = require( GetScriptDirectory()..'/FuncLib/hero/minion' )
local sTalentList   = Fu.Skill.GetTalentList( bot )
local sAbilityList  = Fu.Skill.GetAbilityList( bot )
local sRole   = Fu.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {10, 0},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{2,1,2,1,2,6,2,1,1,3,6,3,3,3,6},--pos3 (Axes + Razorback, then Raptor)
						-- {2,3,2,3,2,6,2,3,3,1,6,1,1,1,6},--pos1/2 (Razorback + Raptor for fighting)
}

local nAbilityBuildList = tAllAbilityBuildList[1]
-- if sRole == 'pos_1' or sRole == 'pos_2' then
-- 	nAbilityBuildList = tAllAbilityBuildList[2]
-- else
-- 	nAbilityBuildList = tAllAbilityBuildList[1]
-- end

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_bristleback_outfit",
    "item_ultimate_scepter",
    "item_echo_sabre",
	"item_harpoon",--
	"item_assault",--
	"item_black_king_bar",--
    "item_blink",
	"item_abyssal_blade",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_overwhelming_blink",--
	"item_moon_shard",
    "item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
    "item_double_branches",
    "item_tango",
    "item_faerie_fire",

    "item_bottle",
    "item_magic_wand",
    "item_power_treads",
    "item_ultimate_scepter",
    "item_echo_sabre",
	"item_harpoon",--
	"item_black_king_bar",--
    "item_blink",
	"item_travel_boots",
	"item_assault",--
	"item_abyssal_blade",--
	"item_aghanims_shard",
	"item_overwhelming_blink",--
	"item_moon_shard",
    "item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_tank_outfit",
    "item_helm_of_the_dominator",
    "item_helm_of_the_overlord",--
    "item_ultimate_scepter",
	"item_blink",
	"item_heavens_halberd",
	"item_aghanims_shard",
	"item_travel_boots",
	"item_assault",--
	"item_heart",--
	"item_overwhelming_blink",--
	"item_moon_shard",
    "item_refresher",--
    "item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = {
	'item_priest_outfit',
	"item_hand_of_midas",
	"item_ultimate_scepter",
	"item_mekansm",
    "item_blink",
	"item_guardian_greaves",
	"item_aghanims_shard",
	"item_lotus_orb",
	"item_gungir",--
	"item_sheepstick",
	"item_mystic_staff",
	"item_ultimate_scepter_2",
	"item_shivas_guard",
    "item_moon_shard",
	"item_overwhelming_blink",--
}

sRoleItemsBuyList['pos_5'] = {
	'item_mage_outfit',
	"item_hand_of_midas",
	"item_glimmer_cape",

    "item_pavise",
	"item_ultimate_scepter",
	"item_pipe",--
    "item_blink",
    "item_solar_crest",--
	"item_lotus_orb",--
	"item_aghanims_shard",
	"item_shivas_guard",--
	"item_mystic_staff",
	"item_ultimate_scepter_2",
    "item_moon_shard",
	"item_sheepstick",--
	"item_overwhelming_blink",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_assault",
	"item_quelling_blade",

	"item_abyssal_blade",
	"item_magic_wand",

    "item_black_king_bar",
	"item_magic_wand",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

-- Ability handles initialized at load time; re-fetched each tick in SkillsComplement for Aghs safety
local WildAxes          = SafeAbility(bot:GetAbilityByName('beastmaster_wild_axes'), 'beastmaster_wild_axes', 'beastmaster')
-- 7.41: Boar→Razorback, Hawk→Raptor. Use sAbilityList for resilience to name changes.
local CallOfTheWildBoar = SafeAbility(bot:GetAbilityByName('beastmaster_summon_razorback'), 'beastmaster_summon_razorback', 'beastmaster')
                          or (sAbilityList[2] and SafeAbility(bot:GetAbilityByName(sAbilityList[2]), 'sAbilityList[2]', 'beastmaster'))
local CallOfTheWildHawk = SafeAbility(bot:GetAbilityByName('beastmaster_summon_raptor'), 'beastmaster_summon_raptor', 'beastmaster')
                          or (sAbilityList[3] and SafeAbility(bot:GetAbilityByName(sAbilityList[3]), 'sAbilityList[3]', 'beastmaster'))
-- local InnerBeast     -- 7.41: now innate, cannot be cast
-- local DrumsOfSlom        = bot:GetAbilityByName('beastmaster_drums_of_slom')
local PrimalRoar        = SafeAbility(bot:GetAbilityByName('beastmaster_primal_roar'), 'beastmaster_primal_roar', 'beastmaster')

local WildAxesDesire, WildAxesLocation
local CallOfTheWildBoarDesire
local CallOfTheWildHawkDesire
local PrimalRoarDesire, PrimalRoarTarget
local InnerBeastDesire
local BlackKingBar

local Blink
local BlinkLocation

local BlinkRoarDesire, BlinkRoarTarget
local botTarget

-- Cached per-tick variables
local botHP
local nAllyHeroes
local nEnemyHeroes

if bot.shouldBlink == nil then bot.shouldBlink = false end

local bGoingOnSomeone
local bAttacking
local bInTeamFight
function X.SkillsComplement()
    if BeastTactics.Step(bot,Fu)then return end
    if BeastTactics.FollowAxes(bot,bot:GetAbilityByName('beastmaster_wild_axes'),Fu)then return end

	local ctx = AbilityCtx.Build(bot)
	bGoingOnSomeone = ctx.isEngaging
	bAttacking = Fu.IsAttacking(bot)
	bInTeamFight = ctx.isTeamFight
	if Fu.CanNotUseAbility(bot)
    then
        return
    end

    -- Re-fetch ability handles each tick for safety against Aghs upgrades
    WildAxes = SafeAbility(bot:GetAbilityByName('beastmaster_wild_axes'), 'beastmaster_wild_axes', 'beastmaster')
    CallOfTheWildBoar = SafeAbility(bot:GetAbilityByName('beastmaster_summon_razorback'), 'beastmaster_summon_razorback', 'beastmaster')
                        or (sAbilityList[2] and SafeAbility(bot:GetAbilityByName(sAbilityList[2]), 'sAbilityList[2]', 'beastmaster'))
    CallOfTheWildHawk = SafeAbility(bot:GetAbilityByName('beastmaster_summon_raptor'), 'beastmaster_summon_raptor', 'beastmaster')
                        or (sAbilityList[3] and SafeAbility(bot:GetAbilityByName(sAbilityList[3]), 'sAbilityList[3]', 'beastmaster'))
    PrimalRoar = SafeAbility(bot:GetAbilityByName('beastmaster_primal_roar'), 'beastmaster_primal_roar', 'beastmaster')

    -- Cache per-tick variables
    botTarget = ctx.target
    botHP = ctx.hp
    nAllyHeroes = ctx.allies
    nEnemyHeroes = ctx.enemies

    if BeastTactics.Try(bot,PrimalRoar,Fu)then return end
    if BeastTactics.FollowAxes(bot,WildAxes,Fu)then return end

    --7.42 Scepter grants a separate real controlled Ancient Thunderhide.
    local thunder=bot:GetAbilityByName('beastmaster_summon_thunderhide')
    if thunder and not thunder:IsNull()and not thunder:IsHidden()and thunder:IsFullyCastable()
        and not Fu.IsRetreating(bot)and(Fu.IsPushing(bot)or Fu.IsDefending(bot)or bGoingOnSomeone or Fu.IsFarming(bot))then
        bot:Action_UseAbility(thunder);return
    end

    CallOfTheWildBoarDesire = X.ConsiderCallOfTheWildBoar()
    if CallOfTheWildBoarDesire > 0
    then
        bot:Action_UseAbility(CallOfTheWildBoar)
        return
    end

    CallOfTheWildHawkDesire = X.ConsiderCallOfTheWildHawk()
    if CallOfTheWildHawkDesire > 0
    then
        bot:Action_UseAbility(CallOfTheWildHawk)
        return
    end

    -- Inner Beast is now innate (passive) as of 7.41, no longer castable
    -- InnerBeastDesire = X.ConsiderInnerBeast()
    -- if InnerBeastDesire > 0
    -- then
    --     bot:Action_UseAbility(InnerBeast)
    --     return
    -- end

    WildAxesDesire, WildAxesLocation = X.ConsiderWildAxes()
    if WildAxesDesire > 0
    then
        bot:Action_UseAbilityOnLocation(WildAxes, WildAxesLocation)
        return
    end
end

-- Inner Beast is now innate (passive) as of 7.41, no longer castable
function X.ConsiderInnerBeast()
    return BOT_ACTION_DESIRE_NONE, 0
end

-- Helper: check if a target has aegis or WK reincarnation (not worth ulting)
local function HasAegisOrReincarnation(unit)
    if Fu.IsHaveAegis(unit) then return true end
    if unit:HasModifier('modifier_skeleton_king_reincarnation') then return true end
    return false
end

function X.ConsiderWildAxes()
    if not WildAxes:IsFullyCastable()
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = WildAxes:GetCastRange()
    local nCastPoint = WildAxes:GetCastPoint()
    local nManaCost = WildAxes:GetManaCost()
    local nMana = bot:GetMana() / bot:GetMaxMana()
    local nRadius = WildAxes:GetSpecialValueInt('radius')
    local nDamage = WildAxes:GetSpecialValueInt('axe_damage')

    local nEnemyHeroesLocal = Fu.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroesLocal)
    do
        if Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, BeastTactics.AxesPoint(bot,WildAxes,enemyHero)
        end
    end

    if Fu.IsInTeamFight(bot, nCastRange)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

		if nLocationAoE.count >= 2
        then
            local realEnemyCount = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
            if realEnemyCount ~= nil and #realEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
		end
	end

    if bGoingOnSomeone
	then
        local nInRangeAlly = Fu.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

		if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                -- Converge on the predicted real target at actual axe travel time.
                local vTargetLoc = BeastTactics.AxesPoint(bot,WildAxes,botTarget)
                return BOT_ACTION_DESIRE_HIGH, vTargetLoc
            end
		end
	end

    if Fu.IsRetreating(bot)
    then
        local nInRangeAlly = Fu.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = Fu.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and Fu.IsValidHero(nInRangeEnemy[1])
        and Fu.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and Fu.IsInRange(bot, nInRangeEnemy[1], 600)
        and Fu.IsRunning(nInRangeEnemy[1])
        and OhaFacing.Check(nInRangeEnemy[1],bot:GetLocation(), 30)
        and not Fu.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (botHP < 0.57 and bot:WasRecentlyDamagedByAnyHero(2.7)))
            then
                return BOT_ACTION_DESIRE_HIGH, BeastTactics.AxesPoint(bot,WildAxes,nInRangeEnemy[1])
            end
        end
    end

    if (Fu.IsPushing(bot) or Fu.IsDefending(bot))
	then
        -- Mana reservation: don't waste mana on wave clear if low
        if Fu.GetManaAfter(nManaCost) < 0.3
        then
            return BOT_ACTION_DESIRE_NONE, 0
        end

		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

        if nLocationAoE.count >= 4
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end

        nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
		if nLocationAoE.count >= 2
        then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

    if Fu.IsFarming(bot)
    then
        -- Mana reservation: keep enough mana for combat abilities
        if Fu.GetManaAfter(nManaCost) < 0.3
        then
            return BOT_ACTION_DESIRE_NONE, 0
        end

        local nEnemyLanecreeps = bot:GetNearbyLaneCreeps(800, true)
		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), 800, nRadius, 0, 0)

        if bAttacking
        then
            if nEnemyLanecreeps ~= nil and #nEnemyLanecreeps >= 3
            and nLocationAoE.count >= 3
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end

            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(600)
            if nNeutralCreeps ~= nil
            and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3)
                or (#nNeutralCreeps >= 2 and nLocationAoE.count >= 2 and nNeutralCreeps[1]:IsAncientCreep()))
            and nMana > 0.27
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    if Fu.IsLaning(bot)
	then
        -- Mana reservation: keep mana for harassment and fights
        if Fu.GetManaAfter(nManaCost) < 0.3
        then
            return BOT_ACTION_DESIRE_NONE, 0
        end

        local canKill = 0
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        local nInRangeEnemy = Fu.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		for _, creep in pairs(nEnemyLaneCreeps)
		do
            if Fu.IsValid(creep)
            and creep:GetHealth() <= nDamage
            then
                canKill = canKill + 1
                table.insert(creepList, creep)
            end
		end

        if canKill >= 2
        and Fu.GetMP(bot) > 0.25
        and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, Fu.GetCenterOfUnits(creepList)
        end
	end

    if Fu.IsDoingRoshan(bot)
    then
        if Fu.IsRoshan(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, 500)
        and bAttacking
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if Fu.IsDoingTormentor(bot)
    then
        if Fu.IsTormentor(botTarget)
        and Fu.IsInRange(bot, botTarget, 400)
        and bAttacking
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderCallOfTheWildBoar()
	if not CallOfTheWildBoar:IsFullyCastable()
    then
		return BOT_ACTION_DESIRE_NONE
	end

    local nAttackRange = bot:GetAttackRange()

    if bGoingOnSomeone
	then
        local nInRangeAlly = Fu.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = Fu.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

		if Fu.IsValidTarget(botTarget)
        and Fu.IsInRange(bot, botTarget, 800)
        and not Fu.IsInRange(bot, botTarget, nAttackRange)
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if (Fu.IsPushing(bot) or Fu.IsDefending(bot))
	then
        if bAttacking
        then
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyTowers = bot:GetNearbyTowers(700, true)
            if nEnemyTowers ~= nil and #nEnemyTowers > 0
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if Fu.IsFarming(bot)
    and Fu.GetMP(bot) > 0.33
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nAttackRange + 75)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nAttackRange + 75, true)

        if bAttacking
        then
            if nNeutralCreeps ~= nil
                and (#nNeutralCreeps >= 3
                    or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep()))
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if Fu.IsDoingRoshan(bot)
	then
		if Fu.IsRoshan(botTarget)
        and Fu.IsInRange(bot, botTarget, 400)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if Fu.IsDoingTormentor(bot)
	then
		if Fu.IsTormentor(botTarget)
        and Fu.IsInRange(bot, botTarget, 400)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderCallOfTheWildHawk()
    if not CallOfTheWildHawk:IsFullyCastable()
    then
		return BOT_ACTION_DESIRE_NONE
	end

    if bInTeamFight
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 500, 500, 0, 0)

        if nLocationAoE.count >= 2
        then
            local realEnemyCount = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, 500)
            if realEnemyCount ~= nil and #realEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if bGoingOnSomeone
	then
        local nInRangeAlly = Fu.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)

		if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, 450)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not Fu.IsDisabled(botTarget)
        and not Fu.IsTaunted(botTarget)
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    if Fu.IsRetreating(bot)
    then
        local nInRangeAlly = Fu.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = Fu.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and Fu.IsValidHero(nInRangeEnemy[1])
        and Fu.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and Fu.IsInRange(bot, nInRangeEnemy[1], 450)
        and Fu.IsRunning(nInRangeEnemy[1])
        and OhaFacing.Check(nInRangeEnemy[1],bot:GetLocation(), 30)
        and not Fu.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (botHP < 0.57 and bot:WasRecentlyDamagedByAnyHero(2.7)))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderPrimalRoar()
    local choice=BeastTactics.Choose(bot,PrimalRoar,Fu)
    return choice and not choice.point and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_NONE,choice and not choice.point and choice.target or nil
end
function X.ConsiderBlinkRoar()
    local choice=BeastTactics.Choose(bot,PrimalRoar,Fu)
    BlinkLocation=choice and choice.point or nil;bot.shouldBlink=BlinkLocation~=nil
    return BlinkLocation and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_NONE,BlinkLocation and choice.target or nil
end

return X
