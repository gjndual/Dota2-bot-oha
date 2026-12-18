local X = {}
local bot = GetBot()

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local AbilityCtx = require(GetScriptDirectory()..'/FuncLib/systems/ability_context')
local Minion = require( GetScriptDirectory()..'/FuncLib/hero/minion' )
local sTalentList = Fu.Skill.GetTalentList( bot )
local sAbilityList = Fu.Skill.GetAbilityList( bot )
local sRole = Fu.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}


local tAllAbilityBuildList = {
						{1,3,3,1,3,6,3,1,1,2,6,2,2,2,6},
}

-- Support sustain is available in lane; core variants retain the existing Upheaval focus.
local nAbilityBuildList
if sRole == 'pos_4' or sRole == 'pos_5' then
    nAbilityBuildList = {2,1,2,1,2,6,2,1,1,3,6,3,3,3,6}
else
    nAbilityBuildList = {1,2,3,3,3,6,3,1,1,1,6,2,2,2,6}
end

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_refresher",--
	"item_octarine_core",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_pipe",
	"item_aghanims_shard",
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_boots_of_bearing",--
	"item_refresher",--
	"item_octarine_core",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",

	"item_arcane_boots",
	"item_magic_wand",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_shivas_guard",--
    "item_maelstrom",
	"item_gungir",--
	"item_refresher",--
	"item_octarine_core",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
	"item_mage_outfit",
	"item_shadow_amulet",
	"item_kaya",
	"item_veil_of_discord",
	"item_glimmer_cape",--
	"item_kaya_and_sange",--
    "item_maelstrom",
	"item_shivas_guard",--
	"item_aghanims_shard",
    "item_gungir",
	"item_sheepstick",--
	"item_refresher",--
	"item_heart",--
	-- "item_wind_waker",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",--
}


sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",

	"item_heart",
	"item_glimmer_cape",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true


local abilityQ = SafeAbility(bot:GetAbilityByName(sAbilityList[1]), 'sAbilityList[1]', 'warlock')
local abilityW = SafeAbility(bot:GetAbilityByName(sAbilityList[2]), 'sAbilityList[2]', 'warlock')
local abilityE = SafeAbility(bot:GetAbilityByName(sAbilityList[3]), 'sAbilityList[3]', 'warlock')
local abilityR = SafeAbility(bot:GetAbilityByName(sAbilityList[6]), 'sAbilityList[6]', 'warlock')
local talent2 = SafeAbility(bot:GetAbilityByName(sTalentList[2]), 'sTalentList[2]', 'warlock')
local talent6 = SafeAbility(bot:GetAbilityByName(sTalentList[6]), 'sTalentList[6]', 'warlock')


local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castELocation
local castRDesire, castRLocation
local castRFRDesire, castRFRLocation

local nKeepMana, nMP, nHP, nLV, hEnemyHeroList
local aetherRange = 0

local abilityRef = nil


function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
		and ( not Fu.IsKeyWordUnit( 'npc_dota_warlock_minor_imp', hMinionUnit ) )
	then
		Minion.IllusionThink( hMinionUnit )
	end

	-- if Minion.IsValidUnit( hMinionUnit )
	-- then
	-- 	if string.find(hMinionUnit:GetUnitName(), "warlock_golem") then
	-- 		local target = Fu.GetProperTarget( bot )
	-- 		local hMinionUnitTarget = hMinionUnit:GetTarget()
		
	-- 		if target ~= nil then
	-- 			hMinionUnit:Action_AttackUnit(target, false)
	-- 			return
	-- 		end
	-- 		if hMinionUnitTarget ~= nil then
	-- 			hMinionUnit:Action_AttackUnit(hMinionUnitTarget, false)
	-- 			return
	-- 		end

	-- 		if hEnemyHeroList == nil then
	-- 			hEnemyHeroList = Fu.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	-- 		end
			
	-- 		if bot:IsAlive() and #hEnemyHeroList <= 0 then
	-- 			if GetUnitToUnitDistance(hMinionUnit, bot) > 500 then
	-- 				hMinionUnit:Action_MoveToLocation(bot:GetLocation())
	-- 			else
	-- 				hMinionUnit:Action_MoveToLocation(bot:GetLocation() + RandomVector(200))
	-- 			end
	-- 			return
	-- 		end
	-- 	end

	-- 	Minion.MinionThink(hMinionUnit)
	-- end

end


--[[

npc_dota_hero_warlock

"Ability1"		"warlock_fatal_bonds"
"Ability2"		"warlock_shadow_word"
"Ability3"		"warlock_upheaval"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"warlock_rain_of_chaos"
"Ability10"		"special_bonus_unique_warlock_5"
"Ability11"		"special_bonus_cast_range_150"
"Ability12"		"special_bonus_exp_boost_60"
"Ability13"		"special_bonus_unique_warlock_3"
"Ability14"		"special_bonus_unique_warlock_4"
"Ability15"		"special_bonus_unique_warlock_6"
"Ability16"		"special_bonus_unique_warlock_2"
"Ability17"		"special_bonus_unique_warlock_1"

modifier_warlock_fatal_bonds
modifier_warlock_shadow_word
modifier_warlock_upheaval
modifier_warlock_rain_of_chaos_death_trigger
modifier_warlock_rain_of_chaos_thinker
modifier_special_bonus_unique_warlock_1
modifier_special_bonus_unique_warlock_2
modifier_warlock_golem_flaming_fists
modifier_warlock_golem_permanent_immolation
modifier_warlock_golem_permanent_immolation_debuff

--]]


function X.SkillsComplement()
	X.WarlockShouldMove()
	if Fu.CanNotUseAbility( bot ) or require(GetScriptDirectory()..'/FuncLib/systems/invisibility_policy').Preserve(bot,Fu) then return end

	local ctx = AbilityCtx.Build(bot)
	nKeepMana = 400
	aetherRange = ctx.aetherRange
	nLV = ctx.level
	nMP = ctx.mp
	nHP = ctx.hp
	hEnemyHeroList = ctx.enemies
	abilityRef = Fu.IsItemAvailable( "item_refresher" )


	-- Evaluate Bonds once; readiness alone does not establish a useful combo target.
	castQDesire, castQTarget = X.ConsiderQ()
	castRFRDesire, castRFRLocation = X.ConsiderRFR()
	if ( castRFRDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRFRLocation + RandomVector( 50 ) )
		bot:ActionQueue_UseAbility( abilityRef )
		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRFRLocation + RandomVector( 50 ) )
		return

	end


	castRDesire, castRLocation = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return

	end


	if ( castQDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end


	castWDesire, castWTarget = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )
		
		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )

		return
	end

	castEDesire, castELocation = X.ConsiderE()
	if ( castEDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityE, castELocation )
		return
	end


end

function X.WarlockShouldMove()
 return require(GetScriptDirectory()..'/FuncLib/systems/upheaval_tactics').Step(bot,Fu)
end

function X.ConsiderR()

	if not abilityR:IsFullyCastable() then return BOT_ACTION_DESIRE_NONE, nil	end

	if (castQDesire or BOT_ACTION_DESIRE_NONE) > BOT_ACTION_DESIRE_NONE
		and bot:GetMana() >= ( abilityQ:GetManaCost() + abilityR:GetManaCost() )
		and nHP > 0.5
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = abilityR:GetCastRange()
	local nCastPoint = abilityR:GetCastPoint()
	local manaCost = abilityR:GetManaCost()
	local nRadius = abilityR:GetSpecialValueInt( "aoe" )
	local hTrueHeroList = Fu.GetEnemyList( bot, 1400 )


	local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
	if ( locationAoE.count >= 2 and #hTrueHeroList >= 2 )
		or locationAoE.count >= 3
	then
		return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
	end
	if locationAoE.count >= 1 and Fu.GetHP( bot ) < 0.38 and #hTrueHeroList >= 1
	then
		return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
	end


	--进攻时
	if Fu.IsGoingOnSomeone( bot )
	then
		local npcTarget = Fu.GetProperTarget( bot )
		if Fu.IsValidHero( npcTarget )
			and Fu.CanCastOnMagicImmune( npcTarget )
			and Fu.IsInRange( npcTarget, bot, nCastRange + 200 )
		then
			if #hTrueHeroList >= 2 then
				return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( nCastPoint )
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderRFR()

	if not abilityR:IsFullyCastable()
		or abilityRef == nil
		or not abilityRef:IsFullyCastable()
	then return BOT_ACTION_DESIRE_NONE, nil end

	if (castQDesire or BOT_ACTION_DESIRE_NONE) > BOT_ACTION_DESIRE_NONE
		and bot:GetMana() >= ( abilityQ:GetManaCost() + abilityR:GetManaCost() )
		and nHP > 0.5
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	if bot:GetMana() < abilityR:GetManaCost() * 2 + abilityRef:GetManaCost()
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = abilityR:GetCastRange()
	local nCastPoint = abilityR:GetCastPoint()
	local manaCost = abilityR:GetManaCost()
	local nRadius = abilityR:GetSpecialValueInt( "aoe" )
	local hTrueHeroList = Fu.GetEnemyList( bot, 1600 )

	--进攻时
	if Fu.IsGoingOnSomeone( bot )
	then
		local npcTarget = Fu.GetProperTarget( bot )
		if Fu.IsValidHero( npcTarget )
			and Fu.CanCastOnMagicImmune( npcTarget )
			and Fu.IsInRange( npcTarget, bot, nCastRange + 200 )
		then
			if #hTrueHeroList >= 3 then
				return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( nCastPoint )
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderE()

	if not abilityE:IsFullyCastable() then return BOT_ACTION_DESIRE_NONE, nil end
	if not require(GetScriptDirectory()..'/FuncLib/systems/upheaval_tactics').CanStart(bot,Fu)then return BOT_ACTION_DESIRE_NONE,nil end

	-- R/Q/W have already declined in this callback. Keep mana for an available golem.
	if abilityR:IsFullyCastable()
		and bot:GetMana() - abilityE:GetManaCost() < abilityR:GetManaCost() + 50
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	if Fu.IsRetreating(bot) or not (Fu.IsInTeamFight(bot,1200) or Fu.IsGoingOnSomeone(bot))then
		return BOT_ACTION_DESIRE_NONE,nil
	end
	local plan=require(GetScriptDirectory()..'/FuncLib/systems/upheaval_tactics')
	local range=plan.Range(bot,abilityE)
	local radius=abilityE:GetSpecialValueInt('aoe')
	local policy=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy')
	local enemies=policy.Enemies(bot,bot:GetLocation(),math.min(1600,range+radius),Fu,false)
	local best,bestCount
	for _,enemy in ipairs(enemies)do
		local p=plan.Point(bot,abilityE,Fu.GetCorrectLoc(enemy,abilityE:GetCastPoint()+.45))
		if p and GetUnitToLocationDistance(bot,p)<=range and IsLocationVisible(p)then
			local count=0
			for _,target in ipairs(enemies)do
				local q=Fu.GetCorrectLoc(target,abilityE:GetCastPoint()+.8)
				if q and Fu.CanCastOnNonMagicImmune(target)
					and Fu.GetLocationToLocationDistance(p,q)<=radius*.85 then count=count+1 end
			end
			if count>=2 and (not bestCount or count>bestCount)then best,bestCount=p,count end
		end
	end
	if best then return BOT_ACTION_DESIRE_HIGH,best end

	return BOT_ACTION_DESIRE_NONE, nil
end

local lastCheck = -90
function X.ConsiderW()

	if not abilityW:IsFullyCastable() then	return BOT_ACTION_DESIRE_NONE, nil	end

	local nCastRange = abilityW:GetCastRange() + 50
	local nCastPoint = abilityW:GetCastPoint()
	local manaCost = abilityW:GetManaCost()
	local nRadius = 0

	if talent6:IsTrained() then nRadius = 250 end

	if DotaTime() >= lastCheck + 0.5 then
		local weakest = nil
		local minHP = 100000
		local allies = Fu.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )
		if #allies > 0 then
			for i=1, #allies do
				if not allies[i]:HasModifier( "modifier_warlock_shadow_word" )
					and Fu.CanCastOnNonMagicImmune( allies[i] )
					and allies[i]:GetHealth() <= minHP
	 				and allies[i]:GetHealth() <= 0.65 * allies[i]:GetMaxHealth()
				then
					weakest = allies[i]
					minHP = allies[i]:GetHealth()
				end
			end
		end
		if weakest ~= nil 
		then
			return BOT_ACTION_DESIRE_HIGH, weakest
		end
		lastCheck = DotaTime()
	end

	if Fu.IsInTeamFight( bot, 1200 )
	then

		if talent6:IsTrained() and false
		then
			local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			if ( locationAoE.count >= 2 )
			then
				return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
			end
		else

			local npcWeakestEnemy = nil
			local npcWeakestEnemyHealth = 10000
			local nEnemysHeroesInRange = Fu.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
			for _, npcEnemy in pairs( nEnemysHeroesInRange )
			do
				if Fu.IsValid( npcEnemy )
					and Fu.CanCastOnNonMagicImmune( npcEnemy )
					and Fu.CanCastOnTargetAdvanced( npcEnemy )
					and not npcEnemy:HasModifier( "modifier_warlock_shadow_word" )
				then
					local npcEnemyHealth = npcEnemy:GetHealth()
					if ( npcEnemyHealth < npcWeakestEnemyHealth )
					then
						npcWeakestEnemyHealth = npcEnemyHealth
						npcWeakestEnemy = npcEnemy
					end
				end
			end

			if ( npcWeakestEnemy ~= nil )
			then
				return BOT_ACTION_DESIRE_HIGH, npcWeakestEnemy
			end

		end
	end

	if Fu.IsGoingOnSomeone( bot )
	then
		local target = Fu.GetProperTarget( bot )
		if Fu.IsValidHero( target )
			and Fu.CanCastOnNonMagicImmune( target )
			and Fu.CanCastOnTargetAdvanced( target )
			and Fu.IsInRange( target, bot, nCastRange )
			and not target:HasModifier( "modifier_warlock_shadow_word" )
		then
			return BOT_ACTION_DESIRE_HIGH, target
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderQ()

	if not abilityQ:IsFullyCastable() then return BOT_ACTION_DESIRE_NONE, nil end

	local nCastRange = abilityQ:GetCastRange() + 50
	local nCastPoint = abilityQ:GetCastPoint()
	local manaCost = abilityQ:GetManaCost()
	local nRadius = abilityQ:GetSpecialValueInt( "search_aoe" )
	local nCount = abilityQ:GetSpecialValueInt( "count" )


	if Fu.IsInTeamFight( bot, 1000 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
		if ( locationAoE.count >= 2 )
		then
			local nEnemyHeroes = Fu.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
			if Fu.IsValidHero( nEnemyHeroes[1] )
				and Fu.CanCastOnNonMagicImmune( nEnemyHeroes[1] )
				and Fu.CanCastOnTargetAdvanced( nEnemyHeroes[1] )
			then
				return  BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]
			end
		end
	end

	if Fu.IsRetreating( bot )
	then
		local target = Fu.GetVulnerableWeakestUnit( bot, true, true, nCastRange - 100 )
		if target ~= nil and Fu.GetUnitAllyCountAroundEnemyTarget( target, nRadius ) >= 3 then
			return BOT_ACTION_DESIRE_HIGH, target
		end
	end

	if Fu.IsGoingOnSomeone( bot )
	then
		local target = Fu.GetProperTarget( bot )
		if Fu.IsValidHero( target )
			and Fu.CanCastOnNonMagicImmune( target )
			and Fu.CanCastOnTargetAdvanced( target )
			and Fu.IsInRange( target, bot, nCastRange )
		then
			if Fu.GetAroundTargetEnemyUnitCount( target, nRadius ) >= 3 then
				return BOT_ACTION_DESIRE_HIGH, target
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X
