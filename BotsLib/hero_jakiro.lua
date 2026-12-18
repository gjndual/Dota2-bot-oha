local X = {}
local bot = GetBot()

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local AbilityCtx = require(GetScriptDirectory()..'/FuncLib/systems/ability_context')
local Minion = require( GetScriptDirectory()..'/FuncLib/hero/minion' )
local sTalentList = Fu.Skill.GetTalentList( bot )
local sAbilityList = Fu.Skill.GetAbilityList( bot )
local sRole = Fu.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {10, 0},
						['t15'] = {10, 0},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = Fu.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
	"item_mage_outfit",
	"item_ancient_janggo",
	"item_glimmer_cape",
	"item_boots_of_bearing",
	"item_rod_of_atos",
	"item_mjollnir",--
	"item_aghanims_shard",
	"item_veil_of_discord",
	"item_cyclone",
	"item_shivas_guard",
	"item_sheepstick",
	"item_wind_waker",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
	"item_blood_grenade",
	"item_priest_outfit",
	"item_mekansm",
	"item_glimmer_cape",
	"item_aghanims_shard",
	"item_guardian_greaves",
	"item_spirit_vessel",
--	"item_wraith_pact",
	"item_ultimate_scepter",
	"item_shivas_guard",
	"item_moon_shard",
	"item_ultimate_scepter_2",
	"item_sheepstick",

}

sRoleItemsBuyList['pos_5'] = {
	"item_blood_grenade",

	'item_mage_outfit',
	'item_ancient_janggo',
	'item_glimmer_cape',
	'item_boots_of_bearing',
	'item_pipe',
	"item_shivas_guard",
	'item_cyclone',
	'item_sheepstick',
	"item_wind_waker",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
	"item_crystal_maiden_outfit",
	-- "item_falcon_blade",
    "item_witch_blade",
    "item_orchid",
    "item_force_staff",
    "item_ultimate_scepter",
    "item_hurricane_pike",--
    "item_yasha_and_kaya",--
    -- "item_black_king_bar",--
	"item_bloodthorn",--
	-- "item_mjollnir",--
    "item_sphere",--
    "item_aghanims_shard",
    "item_skadi",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",

	"item_ultimate_scepter",
	"item_magic_wand",

	"item_cyclone",
	"item_magic_wand",

	"item_shivas_guard",
	'item_magic_wand',

	"item_skadi",--
    "item_witch_blade",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

--[[

npc_dota_hero_jakiro

"Ability1"		"jakiro_dual_breath"
"Ability2"		"jakiro_ice_path"
"Ability3"		"jakiro_liquid_fire"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"jakiro_macropyre"
"Ability10"		"special_bonus_attack_range_300"
"Ability11"		"special_bonus_spell_amplify_8"
"Ability12"		"special_bonus_exp_boost_40"
"Ability13"		"special_bonus_unique_jakiro_2"
"Ability14"		"special_bonus_unique_jakiro_4"
"Ability15"		"special_bonus_gold_income_25"
"Ability16"		"special_bonus_unique_jakiro_3"
"Ability17"		"special_bonus_unique_jakiro"

modifier_jakiro_dual_breath
modifier_jakiro_dual_breath_slow
modifier_jakiro_dual_breath_burn
modifier_jakiro_ice_path_stun
modifier_jakiro_ice_path
modifier_jakiro_liquidfire
modifier_jakiro_liquid_fire_burn
modifier_jakiro_macropyre
modifier_jakiro_macropyre_burn

--]]

local abilityQ = SafeAbility(bot:GetAbilityByName('jakiro_dual_breath'), 'jakiro_dual_breath', 'jakiro')
local abilityW = SafeAbility(bot:GetAbilityByName('jakiro_ice_path'), 'jakiro_ice_path', 'jakiro')
local abilityE = SafeAbility(bot:GetAbilityByName('jakiro_liquid_fire'), 'jakiro_liquid_fire', 'jakiro')
local abilityAS = bot:GetAbilityByName('jakiro_liquid_ice')
local abilityR = SafeAbility(bot:GetAbilityByName('jakiro_macropyre'), 'jakiro_macropyre', 'jakiro')

local castQDesire, castQTarget
local castWDesire, castWLocation
local castRDesire, castRLocation

local botTarget
local bAttacking
function X.SkillsComplement()
	if Fu.CanNotUseAbility( bot ) then return end

	bAttacking = Fu.IsAttacking(bot)

	castWDesire, castWLocation = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityW, castWLocation )
		return
	end


	castRDesire, castRLocation = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return
	end

	castQDesire, castQTarget = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQTarget )
		return
	end


	if bot:IsDisarmed() then return end
	local fireDesire, fireTarget, firePriority = X.ConsiderE()
	local ability, target
	if fireDesire > 0 and firePriority
	then
		ability, target = abilityE, fireTarget
	else
		local iceDesire, iceTarget = X.ConsiderAS()
		if iceDesire > 0 then
			ability, target = abilityAS, iceTarget
		elseif fireDesire > 0 then
			ability, target = abilityE, fireTarget
		end
	end

	-- Native readiness accounts for the shared cooldown and the Shard split.
	-- Issue one attack modifier at a time and let the engine start its cooldown.
	if ability and target
	then
		Fu.SetQueuePtToINT(bot, true)
		bot:ActionQueue_UseAbilityOnEntity(ability, target)
	end

end

function X.ConsiderQ()
	if not Fu.CanCastAbility(abilityQ) then return 0 end

	local nCastRange = Fu.GetProperCastRange(false, bot, abilityQ:GetCastRange())
	local nCastPoint = abilityQ:GetCastPoint()
	local manaCost = abilityQ:GetManaCost()
	local nRadius = abilityQ:GetSpecialValueInt( "start_radius" )
	local nDuration = abilityQ:GetDuration()
	local nSpeed = abilityQ:GetSpecialValueInt( 'speed' )
	local nDamage = abilityQ:GetSpecialValueInt( 'burn_damage' )

	local botTarget = Fu.GetProperTarget( bot )
	local nEnemyHeroes = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )

    for _, enemy in pairs(nEnemyHeroes)
    do
        if  Fu.IsValidHero(enemy)
        and Fu.IsInRange(bot, enemy, nCastRange)
        and Fu.CanCastOnNonMagicImmune(enemy)
        and Fu.WillKillTarget(enemy, nDamage, DAMAGE_TYPE_MAGICAL, nDuration)
        and not enemy:HasModifier('modifier_abaddon_borrowed_time')
        and not enemy:HasModifier('modifier_dazzle_shallow_grave')
        and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemy:HasModifier('modifier_oracle_false_promise_timer')
        and not enemy:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemy, nCastPoint)
        end
    end

	if Fu.IsInTeamFight( bot, 1300 )
	then
		local nLocationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
		local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

		if #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_LOW, nLocationAoE.targetloc
		end
	end

	if Fu.IsGoingOnSomeone( bot ) and #nEnemyHeroes == 1
	then
		if Fu.IsValidHero( botTarget )
		and Fu.CanCastOnNonMagicImmune( botTarget )
		and Fu.IsInRange( botTarget, bot, nCastRange )
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(botTarget, nCastPoint)
		end
	end

	if Fu.IsRetreating( bot )
	and not Fu.IsRealInvisible(bot)
	and bot:WasRecentlyDamagedByAnyHero(3.0)
	then
        if Fu.IsValidHero(nEnemyHeroes[1])
        and Fu.CanCastOnNonMagicImmune(nEnemyHeroes[1])
        and Fu.IsInRange(bot, nEnemyHeroes[1], nCastRange)
        and Fu.IsChasingTarget(nEnemyHeroes[1], bot)
        and not nEnemyHeroes[1]:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetLocation()
		end

		local nLocationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nRadius * 1.6, nCastPoint, 0 )
		if nLocationAoE.count >= 2 and #nEnemyHeroes >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	local tEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

	if Fu.IsPushing(bot)
	and Fu.GetManaAfter(manaCost) >= 0.5
	and not Fu.IsThereCoreNearby(1400)
	then
		if #tEnemyLaneCreeps > 3
		and Fu.CanBeAttacked(tEnemyLaneCreeps[1])
		then
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCenterOfUnits(tEnemyLaneCreeps)
		end
	end

	if Fu.IsDefending(bot)
	and Fu.GetManaAfter(manaCost) >= 0.35
	then
		if #tEnemyLaneCreeps > 3
		and Fu.CanBeAttacked(tEnemyLaneCreeps[1])
		then
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCenterOfUnits(tEnemyLaneCreeps)
		end
	end

	if Fu.IsFarming(bot)
	and Fu.GetManaAfter(manaCost) >= 0.4
	then
		local tCreeps = bot:GetNearbyCreeps(nCastRange, true)
		if #tCreeps > 2
		and Fu.CanBeAttacked(tCreeps[1])
		then
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCenterOfUnits(tCreeps)
		end
	end

	if Fu.IsDoingRoshan(bot)
	then
		if  Fu.IsRoshan(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if Fu.IsDoingTormentor(bot)
	then
		if  Fu.IsTormentor(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end

function X.ConsiderW()

	if not Fu.CanCastAbility(abilityW) then return 0 end

	local nCastRange = Fu.GetProperCastRange(false, bot, abilityW:GetCastRange())
	local nCastPoint = abilityW:GetCastPoint()
	local manaCost = abilityW:GetManaCost()
	local nRadius = abilityW:GetSpecialValueInt( "path_radius" )
	local nDelay = abilityW:GetSpecialValueFloat( 'path_delay' )
	local impact = nCastPoint + nDelay
	local castRange = abilityW:GetCastRange() + (bot.GetCastRangeBonus and bot:GetCastRangeBonus() or 0)

	local botTarget = Fu.GetProperTarget( bot )
	local nEnemyHeroes = bot:GetNearbyHeroes( math.min(1600, nCastRange), true, BOT_MODE_NONE )
	local hNearEnemyHeroList = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )

	for _, enemy in pairs( nEnemyHeroes )
	do
		if Fu.IsValidHero(enemy)
		and Fu.IsInRange(bot, enemy, nCastRange)
		and Fu.CanCastOnNonMagicImmune(enemy)
		then
			if enemy:IsChanneling() then
				return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
			end
		end
	end

	if Fu.IsRetreating( bot )
	and not Fu.IsRealInvisible(bot)
	then
		if #nEnemyHeroes > 0 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) then
			local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nRadius * 1.6, nCastPoint, 0 )
			if locationAoE.count >= 1 and #hNearEnemyHeroList >= 1
			then
				return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
			end
		end
	end



	local engaging = Fu.IsGoingOnSomeone(bot)
	local teamFight = Fu.IsInTeamFight(bot, 1300)
	if (engaging or teamFight) and not Fu.IsRetreating(bot)
	then
		local chain = require(GetScriptDirectory()..'/FuncLib/systems/control_chain')
		local target, closest
		for _, enemy in ipairs(nEnemyHeroes) do
			if Fu.IsValidHero(enemy) and Fu.IsInRange(bot, enemy, castRange)
				and Fu.CanCastOnNonMagicImmune(enemy) and not enemy:HasModifier('modifier_jakiro_ice_path_stun')
			then
				local remaining = chain.Remaining(enemy)
				local difference = math.abs(remaining - impact)
				if remaining >= impact - .22 and remaining <= impact + .32
					and (not closest or difference < closest)
				then
					target, closest = enemy, difference
				end
			end
		end
		if target then return BOT_ACTION_DESIRE_HIGH, target:GetLocation() end
	end

	if ( Fu.IsPushing( bot ) or Fu.IsDefending( bot ) ) and Fu.IsAllowedToSpam( bot, manaCost )
	then
		local lanecreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0 )
		if ( locationAoE.count >= 6 and #lanecreeps >= 6 )
		then
			return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
		end
	end


	if teamFight
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, nDelay + nCastPoint, 0 )
		local nInRangeEnemy = Fu.GetEnemiesNearLoc(locationAoE.targetloc, nRadius)
		if #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
		end
	end


	if engaging
	then
		if Fu.IsValidHero( botTarget )
		and Fu.CanCastOnNonMagicImmune( botTarget )
		and Fu.IsInRange( botTarget, bot, nCastRange - 150 )
		and not Fu.IsDisabled( botTarget )
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(botTarget, impact)
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


local function CanBurnBuilding(target)
	return Fu.IsValidBuilding(target) and Fu.CanBeAttacked(target)
		and not target:HasModifier('modifier_backdoor_protection_active')
		and not target:HasModifier('modifier_jakiro_liquid_fire_burn')
end

function X.ConsiderE()

	if not Fu.CanCastAbility(abilityE) then return 0 end

	local nCastRange = bot:GetAttackRange() + 200
	if nCastRange > 1300 then nCastRange = 1300 end

	local botTarget = Fu.GetProperTarget( bot )
	local aTarget = bot:GetAttackTarget()
	local nEnemyHeroes = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )
	local nRadius = abilityE:GetSpecialValueInt('radius')

	--团战中对作用数量最多或物理输出最强的敌人使用
	if Fu.IsInTeamFight( bot, 1200 )
	then
		local npcMostAoeEnemy = nil
		local nMostAoeECount = 1
		local nEnemysHerosInRange = bot:GetNearbyHeroes( nCastRange + 43, true, BOT_MODE_NONE )
		local nEmemysCreepsInRange = bot:GetNearbyCreeps( nCastRange + 43, true )
		local nAllEnemyUnits = Fu.CombineTwoTable( nEnemysHerosInRange, nEmemysCreepsInRange )

		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( nAllEnemyUnits )
		do
			if Fu.IsValid( npcEnemy )
				and Fu.CanCastOnNonMagicImmune( npcEnemy )
				and not npcEnemy:HasModifier('modifier_jakiro_liquid_fire_burn')
			then

				local nEnemyHeroCount = Fu.GetAroundTargetEnemyHeroCount( npcEnemy, nRadius )
				if ( nEnemyHeroCount > nMostAoeECount )
				then
					nMostAoeECount = nEnemyHeroCount
					npcMostAoeEnemy = npcEnemy
				end

				local victim = npcEnemy:IsHero() and npcEnemy:GetAttackTarget()
				if victim and Fu.IsValidHero(victim) and victim:GetTeam() == bot:GetTeam()
				then
					local npcEnemyDamage = npcEnemy:GetEstimatedDamageToTarget(false, victim, 3.0, DAMAGE_TYPE_PHYSICAL)
					if npcEnemyDamage >= victim:GetHealth() * 0.25 and npcEnemyDamage > nMostDangerousDamage
					then
						nMostDangerousDamage = npcEnemyDamage
						npcMostDangerousEnemy = npcEnemy
					end
				end
			end
		end

		if ( npcMostAoeEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostAoeEnemy, true
		end

		if ( npcMostDangerousEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, true
		end
	end


	if CanBurnBuilding(aTarget)
	and Fu.IsInRange( aTarget, bot, nCastRange )
	then
		return BOT_ACTION_DESIRE_HIGH, aTarget, true
	end


	if aTarget == nil and #nEnemyHeroes == 0
	then
		local hEnemyTowerList = bot:GetNearbyTowers( nCastRange + 36, true )
		local hEnemyBarrackList = bot:GetNearbyBarracks( nCastRange + 36, true )
		local hTarget = hEnemyTowerList[1]
		if hTarget == nil then hTarget = hEnemyBarrackList[1] end
		if CanBurnBuilding(hTarget)
		then
			return BOT_ACTION_DESIRE_HIGH, hTarget, true
		end
	end


	if ( Fu.IsPushing( bot ) or Fu.IsDefending( bot ) )
	then
		local towers = bot:GetNearbyTowers( nCastRange, true )
		if CanBurnBuilding(towers[1])
		then
			return BOT_ACTION_DESIRE_HIGH, towers[1], true
		end
		local barracks = bot:GetNearbyBarracks( nCastRange, true )
		if CanBurnBuilding(barracks[1])
		then
			return BOT_ACTION_DESIRE_HIGH, barracks[1], true
		end
		local creeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if #creeps >= 2 and Fu.IsValid(creeps[1]) and Fu.CanBeAttacked(creeps[1])
		then
			return BOT_ACTION_DESIRE_HIGH, creeps[1]
		end
	end


	if Fu.IsGoingOnSomeone( bot )
	then
		if Fu.IsValidHero( botTarget )
			and Fu.CanCastOnNonMagicImmune( botTarget )
			and not botTarget:HasModifier("modifier_jakiro_liquid_fire_burn")
			and Fu.IsInRange( botTarget, bot, nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if Fu.IsDoingRoshan(bot)
	then
		if  Fu.IsRoshan(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nRadius)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

    if Fu.IsDoingTormentor(bot)
	then
		if  Fu.IsTormentor(botTarget)
        and Fu.IsInRange(bot, botTarget, nRadius)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end


	return BOT_ACTION_DESIRE_NONE

end

function X.ConsiderAS()
	if not Fu.CanCastAbility(abilityAS) or not Fu.IsGoingOnSomeone(bot)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local target = Fu.GetProperTarget(bot)
	local range = math.min(bot:GetAttackRange() + 200, 1300)
	if Fu.IsValidHero(target) and Fu.CanCastOnNonMagicImmune(target)
		and not target:HasModifier('modifier_jakiro_liquid_ice_debuff')
		and Fu.IsInRange(target, bot, range)
	then
		return BOT_ACTION_DESIRE_HIGH, target
	end

	return BOT_ACTION_DESIRE_NONE
end


local function MacropyreFootprint(enemy, here, impact, interval)
	if Fu.IsDisabled(enemy) then
		local p = enemy:GetLocation() - here
		return p, p
	end
	return Fu.GetCorrectLoc(enemy, impact) - here, Fu.GetCorrectLoc(enemy, impact + interval) - here
end

local function MacropyreCoverage(point, x, y, length)
	local along = point.x * x + point.y * y
	if along <= 0 or along > length then return math.huge end
	return math.abs(point.x * y - point.y * x)
end

local function MacropyreLine(enemies, here, length, radius, iceRadius, impact, interval)
	local targets = {}
	for _, enemy in ipairs(enemies) do
		local first, nextTick = MacropyreFootprint(enemy, here, impact, interval)
		targets[#targets + 1] = { first = first, nextTick = nextTick }
	end

	local best, bestScore
	local function Score(direction)
		local dist = direction:Length2D()
		if dist < 1 then return end
		local x, y = direction.x / dist, direction.y / dist
		local burn, slow, alignment = 0, 0, 0
		for _, target in ipairs(targets) do
			local across = math.max(MacropyreCoverage(target.first, x, y, length),
				MacropyreCoverage(target.nextTick, x, y, length))
			if across < radius then
				burn = burn + 1
				alignment = alignment + (1 - across / radius)
			elseif across < radius + iceRadius then
				slow = slow + 1
			end
		end

		-- An ice edge can hold a second hero near the fire, but deals no damage.
		if burn >= 2 or (burn == 1 and slow >= 1) then
			local score = burn + slow * .35 + alignment * .025
			if not bestScore or score > bestScore then
				bestScore = score
				best = here + Vector(x, y, 0) * (length - 16)
			end
		end
	end
	for i, target in ipairs(targets) do
		local p = target.first
		Score(p)
		Score(p + target.nextTick)
		local distance = p:Length2D()
		local inside = radius - 8
		if distance > radius and inside > 0 then
			local x, y = p.x / distance, p.y / distance
			local sin = inside / distance
			local cos = math.sqrt(1 - sin * sin)
			Score(Vector(x * cos - y * sin, y * cos + x * sin, 0))
			Score(Vector(x * cos + y * sin, y * cos - x * sin, 0))
		end
		for j = i + 1, #targets do
			Score(p + targets[j].first)
		end
	end
	return best
end

function X.ConsiderR()
	if not Fu.CanCastAbility(abilityR) then return BOT_ACTION_DESIRE_NONE end

	local range = math.min(1500, abilityR:GetCastRange())
	local radius = abilityR:GetSpecialValueInt('path_width') * .5
	if range <= 0 or radius <= 0 then return BOT_ACTION_DESIRE_NONE end

	local iceRadius = abilityR:GetSpecialValueInt('ice_edge_path_radius')
	local pierces = abilityR:GetSpecialValueInt('pierces_magic_immunity') > 0
	local here = bot:GetLocation()
	local interval = abilityR:GetSpecialValueFloat('burn_interval')
	local impact = abilityR:GetCastPoint() + interval
	local enemies = {}
	for _, enemy in ipairs(Fu.GetNearbyHeroes(bot, math.min(1600, range + radius + iceRadius), true, BOT_MODE_NONE) or {}) do
		if Fu.IsValidHero(enemy) and Fu.CanCastOnMagicImmune(enemy)
			and (pierces or not enemy:IsMagicImmune()) then
			if Fu.GetHP(bot) > .5 and Fu.IsInRange(bot, enemy, range)
				and (enemy:HasModifier('modifier_faceless_void_chronosphere_freeze')
					or enemy:HasModifier('modifier_enigma_black_hole_pull')) then
				return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
			end
			enemies[#enemies + 1] = enemy
		end
	end

	local retreat = Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(2)
	local groupFight = retreat or Fu.IsPushing(bot) or Fu.IsDefending(bot) or Fu.IsInTeamFight(bot, 1300)
	local engaging = Fu.IsGoingOnSomeone(bot)
	if #enemies >= 2 and (groupFight or engaging) then
		local location = MacropyreLine(enemies, here, range, radius, iceRadius, impact, interval)
		if location then
			return engaging and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_LOW, location
		end
	end

	if engaging then
		local target = Fu.GetProperTarget(bot)
		if Fu.IsValidHero(target) and Fu.CanCastOnMagicImmune(target)
			and (pierces or not target:IsMagicImmune()) and target:GetHealth() > 600
			and Fu.IsInRange(target, bot, math.min(600, range - 200))
			and not target:HasModifier('modifier_necrolyte_reapers_scythe') then
			local first, nextTick = MacropyreFootprint(target, here, impact, interval)
			local aim = first + nextTick
			local distance = aim:Length2D()
			if distance > 1 then
				local x, y = aim.x / distance, aim.y / distance
				if MacropyreCoverage(first, x, y, range) < radius
					and MacropyreCoverage(nextTick, x, y, range) < radius then
					return BOT_ACTION_DESIRE_HIGH, here + Vector(x, y, 0) * (range - 16)
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X
