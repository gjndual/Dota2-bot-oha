local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
local bot
local X = {}
local Fu = require(GetScriptDirectory()..'/FuncLib/func_utils')

local ChaosBolt
local RealityRift
local Phantasm

local nHP, hEnemyHeroList

local botTarget

function X.ConsiderStolenSpell(ability)
    bot = GetBot()

    if Fu.CanNotUseAbility(bot) then return end

    botTarget = Fu.GetProperTarget(bot)
    local abilityName = ability:GetName()

	nHP = bot:GetHealth()/bot:GetMaxHealth()
	hEnemyHeroList = Fu.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )

    if abilityName == 'chaos_knight_phantasm'
    then
        Phantasm = ability
        PhantasmDesire = X.ConsiderPhantasm()
        if PhantasmDesire > 0
        then
            bot:ActionQueue_UseAbility(Phantasm)
            return
        end
    end

    if abilityName == 'chaos_knight_reality_rift'
    then
        RealityRift = ability
        RealityRiftDesire, RealityRiftTarget = X.ConsiderRealityRift()
        if RealityRiftDesire > 0
        then
            bot:Action_UseAbilityOnEntity(RealityRift, RealityRiftTarget)
            return
        end
    end

    if abilityName == 'chaos_knight_chaos_bolt'
    then
        ChaosBolt = ability
        ChaosBoltDesire, ChaosBoltTarget = X.ConsiderChaosBolt()
        if ChaosBoltDesire > 0
        then
            bot:Action_UseAbilityOnEntity(ChaosBolt, ChaosBoltTarget)
            return
        end
    end
end

function X.ConsiderChaosBolt()
 local t=require(GetScriptDirectory()..'/FuncLib/systems/targeted_tactics').Disable(bot,ChaosBolt,Fu)
 if t then return BOT_ACTION_DESIRE_HIGH,t end
 if not ChaosBolt:IsFullyCastable()then return BOT_ACTION_DESIRE_NONE end
	if bot:GetActiveMode() == BOT_MODE_ROSHAN
		and bot:GetMana() > 400
	then
		local target =  bot:GetAttackTarget()

		if target ~= nil and target:IsAlive()
			and Fu.GetHP( target ) > 0.2
			and not Fu.IsDisabled( target )
			and not target:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_LOW, target
		end
	end

	return BOT_ACTION_DESIRE_NONE
end


function X.ConsiderRealityRift()
 local kit=require(GetScriptDirectory()..'/FuncLib/systems/targeted_tactics')
 if Fu.IsGoingOnSomeone(bot)then
  local t=kit.Rift(bot,RealityRift,Fu)
  if t then return BOT_ACTION_DESIRE_HIGH,t end
  return BOT_ACTION_DESIRE_NONE
 end
 if not RealityRift:IsFullyCastable()or bot:IsRooted()then return BOT_ACTION_DESIRE_NONE end
 local nCastRange=kit.Range(bot,RealityRift)
	if Fu.IsRetreating( bot )
	then
		local enemies = Fu.GetNearbyHeroes(bot, 800, true, BOT_MODE_NONE )
		local creeps = bot:GetNearbyLaneCreeps( nCastRange, true )

		if enemies[1] ~= nil and creeps[1] ~= nil
		then
			for _, creep in pairs( creeps )
			do
				if OhaFacing.Check(enemies[1], bot:GetLocation(), 30 )
					and OhaFacing.Check(bot, creep:GetLocation(), 30 )
					and GetUnitToUnitDistance( bot, creep ) >= 650
				then
					return BOT_ACTION_DESIRE_LOW, creep
				end
			end
		end
	end


	if hEnemyHeroList[1] == nil
		and bot:GetAttackDamage() >= 150
	then
		local nCreeps = bot:GetNearbyLaneCreeps( 1000, true )
		for i=1, #nCreeps
		do
			local creep = nCreeps[#nCreeps -i + 1]
			if Fu.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and Fu.IsKeyWordUnit( "ranged", creep )
				and GetUnitToUnitDistance( bot, creep ) >= 350
			then
				return BOT_ACTION_DESIRE_LOW, creep
			end
		end
	end

	if bot:GetActiveMode() == BOT_MODE_ROSHAN
		and bot:GetMana() > 400
	then
		local target =  bot:GetAttackTarget()
		if target ~= nil
			and not Fu.IsDisabled( target )
			and not target:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_LOW, target
		end
	end

	return BOT_ACTION_DESIRE_NONE

end

function X.ConsiderPhantasm()

	if not Phantasm:IsFullyCastable() or bot:DistanceFromFountain() < 500 then return BOT_ACTION_DESIRE_NONE end

	local nNearbyEnemyHeroes = Fu.GetEnemyList( bot, 1600 )
	local nNearbyEnemyTowers = bot:GetNearbyTowers( 700, true )
	local nNearbyEnemyBarracks = bot:GetNearbyBarracks( 400, true )
	local nNearbyAlliedCreeps = bot:GetNearbyLaneCreeps( 1000, false )
	local nCastRange = 900

	if Fu.IsGoingOnSomeone( bot )
	then
		if Fu.IsValidHero( botTarget )
			and Fu.IsInRange( bot, botTarget, nCastRange )
			and Fu.CanCastOnMagicImmune( botTarget )
			--and #nNearbyAllyHeroes - #nNearbyEnemyHeroes <= 2
			and ( Fu.GetHP( botTarget ) > 0.5
				  or nHP < 0.7
				  or #nNearbyEnemyHeroes >= 2 )

		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end


	if Fu.IsInTeamFight( bot, 1200 )
	then
		if #nNearbyEnemyHeroes >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end


	if Fu.IsPushing( bot )
		and DotaTime() > 8 * 30
	then
		if ( #nNearbyEnemyTowers >= 1 or #nNearbyEnemyBarracks >= 1 )
			and #nNearbyAlliedCreeps >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end


	if bot:GetActiveMode() == BOT_MODE_RETREAT
		and nHP >= 0.5
		and Fu.IsValidHero( nNearbyEnemyHeroes[1] )
		and GetUnitToUnitDistance( bot, nNearbyEnemyHeroes[1] ) <= 700
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

return X