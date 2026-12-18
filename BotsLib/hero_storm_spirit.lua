-- Credit goes to Furious Puppy for Bot Experiment

local X = {}
local bot = GetBot()

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local AbilityCtx = require(GetScriptDirectory()..'/FuncLib/systems/ability_context')
local Combo = require(GetScriptDirectory()..'/FuncLib/systems/storm_combo')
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
						{1,3,2,1,1,6,1,3,3,3,6,2,2,2,6},--pos2
}

local nAbilityBuildList = Fu.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_2'] = {
	"item_crystal_maiden_outfit",
	"item_falcon_blade",
    "item_witch_blade",
    "item_kaya_and_sange",--
	"item_black_king_bar",--
    "item_ultimate_scepter",
    "item_devastator",--
    "item_shivas_guard",--
    "item_aghanims_shard",
    "item_sheepstick",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_crystal_maiden_outfit",
	"item_falcon_blade",
    "item_witch_blade",
    "item_kaya_and_sange",--
	"item_black_king_bar",--
    "item_ultimate_scepter",
    "item_devastator",--
    "item_shivas_guard",--
    "item_aghanims_shard",
    "item_sheepstick",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_enchanted_mango",
	"item_enchanted_mango",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_orchid",
    "item_shivas_guard",--
    "item_kaya_and_sange",--
	"item_aghanims_shard",
	"item_sheepstick",--
	"item_moon_shard",
	"item_bloodthorn",--
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_enchanted_mango",
	"item_enchanted_mango",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_orchid",
	"item_glimmer_cape",--
    "item_pavise",
	"item_pipe",
    "item_solar_crest",--
	"item_aghanims_shard",
    "item_shivas_guard",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_bloodthorn",--
	"item_ultimate_scepter_2",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_shivas_guard",
	"item_magic_wand",

	"item_cyclone",
	"item_magic_wand",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end
end

local StaticRemnant 	= SafeAbility(bot:GetAbilityByName("storm_spirit_static_remnant"), 'storm_spirit_static_remnant', 'storm_spirit')
local ElectricVortex 	= SafeAbility(bot:GetAbilityByName("storm_spirit_electric_vortex"), 'storm_spirit_electric_vortex', 'storm_spirit')
local Overload 			= SafeAbility(bot:GetAbilityByName("storm_spirit_overload"), 'storm_spirit_overload', 'storm_spirit')
local BallLightning 	= SafeAbility(bot:GetAbilityByName("storm_spirit_ball_lightning"), 'storm_spirit_ball_lightning', 'storm_spirit')

local StaticRemnantDesire, StaticRemnantLocation
local ElectricVortexDesire, ElectricVortexTarget
local OverloadDesire
local BallLightningDesire, BallLightningLoc

local BallVortexDesire, BallVortexLocation, eta
local botTarget

local bGoingOnSomeone
local bAttacking
local nBotHP
local bInTeamFight
local function QueueStaticRemnant(p)
 local flags=StaticRemnant:GetBehavior()
 if math.floor(flags/16)%2==1 then bot:ActionQueue_UseAbilityOnLocation(StaticRemnant,p);return true end
 if math.floor(flags/4)%2==1 then bot:ActionQueue_UseAbility(StaticRemnant);return true end
 return false
end

-- Budget the entire flight, using current ability specials; keep one short exit.
function X.BallManaCost(distance)
 local maximum=bot:GetMaxMana()
 return BallLightning:GetSpecialValueFloat('ball_lightning_initial_mana_base')
  +maximum*BallLightning:GetSpecialValueFloat('ball_lightning_initial_mana_percentage')/100
  +math.max(0,distance)/100*(BallLightning:GetSpecialValueFloat('ball_lightning_travel_cost_base')
  +maximum*BallLightning:GetSpecialValueFloat('ball_lightning_travel_cost_percent')/100)
end
function X.CanAffordBall(location,followup,escape)
 local cost=X.BallManaCost(GetUnitToLocationDistance(bot,location))
 local reserve=escape and 0 or X.BallManaCost(600)+math.max(0,followup or 0)
 return bot:GetMana()>=cost+reserve+10
end

function X.VortexRadius()
 if not bot:HasScepter()then return 0 end
 local radius=ElectricVortex:GetSpecialValueInt('radius_scepter')
 return radius>0 and radius or 475
end

function X.SkillsComplement()
	if Fu.CanNotUseAbility(bot) then return end

	bGoingOnSomeone = Fu.IsGoingOnSomeone(bot)
	bAttacking = Fu.IsAttacking(bot)
	nBotHP = Fu.GetHP(bot)
	bInTeamFight = Fu.IsInTeamFight(bot, 1200)
	botTarget = Fu.GetProperTarget(bot)

 -- Emergency movement precedes offensive setup; no fixed flight-delay queue.
 BallLightningDesire, BallLightningLoc = X.ConsiderBallLightning(true)
 if BallLightningDesire>0 then
  bot:Action_UseAbilityOnLocation(BallLightning,BallLightningLoc)
  return
 end

 -- Interrupt a real ongoing channel before spending an attack animation.
 ElectricVortexDesire,ElectricVortexTarget=X.ConsiderElectricVortex(true)
 if ElectricVortexDesire>0 then
  if bot:HasScepter() and string.find(bot:GetUnitName(),'storm_spirit') then bot:Action_UseAbility(ElectricVortex)
  else bot:Action_UseAbilityOnEntity(ElectricVortex,ElectricVortexTarget) end
  return
 end
 -- Existing combat only: secure a real multi-hero pull before a single attack/Q.
 if (bGoingOnSomeone or bInTeamFight)and not Fu.IsRetreating(bot)
  and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(bot)
  and bot:HasScepter()and Fu.CanCastAbility(ElectricVortex)
  and #Combo.PullTargets(bot,bot:GetLocation(),X.VortexRadius(),Fu,0)>=2 then
  bot._stormCrowdDecision={at=DotaTime(),phase='multi_pull'}
  bot:Action_UseAbility(ElectricVortex);return
 end
 BallVortexDesire,BallVortexLocation=X.ConsiderBallVortex()
 if BallVortexDesire>0 then
  bot._stormCrowdDecision={at=DotaTime(),phase='group_roll',point=BallVortexLocation}
  bot:Action_UseAbilityOnLocation(BallLightning,BallVortexLocation);return
 end
 -- Give a newly charged attack a short, bounded opportunity before another
 -- ordinary cast overwrites Overload. Never chase or own movement here.
 if Combo.TryAttack(bot,botTarget,Fu,bGoingOnSomeone or bAttacking or bInTeamFight)then return end

	ElectricVortexDesire, ElectricVortexTarget = X.ConsiderElectricVortex()
	if ElectricVortexDesire > 0
	then
		if bot:HasScepter() and string.find(GetBot():GetUnitName(), 'storm_spirit')
		then
			bot:Action_UseAbility(ElectricVortex)
			return
		else
            -- Re-evaluate remnant on the next free tick after the pull starts.
            bot:Action_UseAbilityOnEntity(ElectricVortex, ElectricVortexTarget)
            return
		end
	end

	StaticRemnantDesire, StaticRemnantLocation = X.ConsiderStaticRemnant()
	if StaticRemnantDesire > 0
	then
		Fu.SetQueuePtToINT(bot, true)
		QueueStaticRemnant(StaticRemnantLocation)
		return
	end

 BallLightningDesire,BallLightningLoc=X.ConsiderBallLightning(false)
 if BallLightningDesire>0 then
  bot:Action_UseAbilityOnLocation(BallLightning,BallLightningLoc)
  return
 end


	OverloadDesire = X.ConsiderOverload()
	if OverloadDesire > 0
	then
		bot:Action_UseAbility(Overload)
		return
	end
end

function X.ConsiderStaticRemnant()
	if not Fu.CanCastAbility(StaticRemnant)
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = 800
	local nRadius = StaticRemnant:GetSpecialValueInt('static_remnant_radius')
	local nAbilityLevel = StaticRemnant:GetLevel()
	local nManaAfter = Fu.GetManaAfter(StaticRemnant:GetManaCost())
	local nDamage = StaticRemnant:GetSpecialValueInt('static_remnant_damage')
	local nAttackRange = bot:GetAttackRange()

	local nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if  Fu.IsValidHero(enemyHero)
		and Fu.CanCastOnNonMagicImmune(enemyHero)
		and Fu.IsInRange(bot, enemyHero, nCastRange)
		and Fu.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
		and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
		and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
		and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
		and not enemyHero:HasModifier('modifier_oracle_false_promise')
		and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			local bChasingTarget = Fu.IsChasingTarget(bot, enemyHero)
			if not bChasingTarget or (bChasingTarget and Fu.IsInRange(bot, enemyHero, nAttackRange)) then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
		end
	end

	if bGoingOnSomeone
	then
		if  Fu.IsValidTarget(botTarget)
		and Fu.CanCastOnNonMagicImmune(botTarget)
		and Fu.IsInRange(bot, botTarget, nCastRange)
		and not Fu.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			local bChasingTarget = Fu.IsChasingTarget(bot, botTarget)
			if not bChasingTarget or (bChasingTarget and Fu.IsInRange(bot, botTarget, nAttackRange)) then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
			end
		end
	end

	if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) then
		for _, enemyHero in pairs(nEnemyHeroes) do
			if Fu.IsValidHero(enemyHero)
			and Fu.IsInRange(bot, enemyHero, nCastRange)
			and Fu.CanCastOnNonMagicImmune(enemyHero)
			then
				local bTargetChasing = Fu.IsChasingTarget(enemyHero, bot)
				if (bTargetChasing and #nAllyHeroes < #nEnemyHeroes and nBotHP < 0.75) or (nBotHP < 0.5 and bot:WasRecentlyDamagedByHero(enemyHero, 3.0)) then
					return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
				end
			end
		end
	end

	local nEnemyCreeps = bot:GetNearbyCreeps(1200, true)
	if  Fu.IsFarming(bot)
	and nAbilityLevel >= 2
	and nManaAfter > 0.25
	and bAttacking
	then
		if Fu.CanBeAttacked(nEnemyCreeps[1]) and not Fu.IsRunning(nEnemyCreeps[1]) then
			local nLocationAoE = bot:FindAoELocation(true, false, nEnemyCreeps[1]:GetLocation(), 0, nRadius, 0, 0)
			if nLocationAoE.count >= 2 or (nLocationAoE.count == 1 and nEnemyCreeps[1]:IsAncientCreep()) then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	if (Fu.IsPushing(bot) or Fu.IsDefending(bot)) and nManaAfter > 0.25 then
		if Fu.CanBeAttacked(nEnemyCreeps[1]) and not Fu.IsRunning(nEnemyCreeps[1]) then
			local nLocationAoE = bot:FindAoELocation(true, false, nEnemyCreeps[1]:GetLocation(), 0, nRadius, 0, 0)
			if nLocationAoE.count >= 3 then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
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

	local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, nDamage)
	if Fu.IsInLaningPhase() then
		if nLocationAoE.count >= 2 then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	else
		if nLocationAoE.count >= 3 then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderElectricVortex(interruptOnly)
	if not Fu.CanCastAbility(ElectricVortex)
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = Fu.GetProperCastRange(false, bot, ElectricVortex:GetCastRange())
	local hasScepter = bot:HasScepter()
	local nRadius = X.VortexRadius()

	local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if  Fu.IsValidHero(enemyHero)
		and Fu.IsInRange(bot, enemyHero, hasScepter and nRadius or nCastRange)
		and Fu.CanCastOnNonMagicImmune(enemyHero)
		and (hasScepter or Fu.CanCastOnTargetAdvanced(enemyHero))
		then
			if enemyHero:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end

    if interruptOnly then return BOT_ACTION_DESIRE_NONE,0 end

	if  bInTeamFight
	and bot:HasScepter()
	then
		local nInRangeEnemy = Fu.GetEnemiesNearLoc(bot:GetLocation(), nRadius)

		if #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nil
		end
	end

	if bGoingOnSomeone
	then
		if  Fu.IsValidTarget(botTarget)
		and Fu.CanCastOnNonMagicImmune(botTarget)
		and (hasScepter or Fu.CanCastOnTargetAdvanced(botTarget))
		and not Fu.IsDisabled(botTarget)
		then
			if hasScepter
			then
				if Fu.IsInRange(bot, botTarget, nRadius)
				then
					return BOT_ACTION_DESIRE_HIGH, nil
				end
			else
				if Fu.IsInRange(bot, botTarget, nCastRange)
				then
					return BOT_ACTION_DESIRE_HIGH, botTarget
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderOverload()
	if not Fu.CanCastAbility(Overload)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nActivationRadius = 750

	if bGoingOnSomeone
	then
		local nInRangeAlly = bot:GetNearbyHeroes(nActivationRadius, false, BOT_MODE_NONE)

		if #nInRangeAlly >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBallLightning(escapeOnly)
	if not Fu.CanCastAbility(BallLightning)
	or BallLightning ~= nil and BallLightning:IsInAbilityPhase()
	or bot:IsRooted()
	or bot:HasModifier("modifier_storm_spirit_ball_lightning")
	or bot:HasModifier('modifier_bloodseeker_rupture')
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastPoint = BallLightning:GetCastPoint()
	local nMana = bot:GetMana() / bot:GetMaxMana()
	local nSpeed = BallLightning:GetSpecialValueInt('ball_lightning_move_speed')
	local botAttackRange = bot:GetAttackRange()
	local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	if Fu.IsStuck(bot)
	or Fu.IsStunProjectileIncoming(bot, botAttackRange)
	then
		local loc = Fu.GetEscapeLoc()
		local point=Fu.Site.GetXUnitsTowardsLocation(bot,loc,600)
        if X.CanAffordBall(point,0,true)then return BOT_ACTION_DESIRE_HIGH,point end
	end

	if not escapeOnly and not Fu.IsRetreating(bot) and bGoingOnSomeone
	and nMana > 0.15
	then
		if Fu.IsValidTarget(botTarget)
		and Fu.IsInRange(bot, botTarget, 1400)
		and Fu.CanCastOnNonMagicImmune(botTarget)
		and Fu.CanBeAttacked(botTarget)
		and not Fu.IsDisabled(botTarget)
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and Fu.WeAreStronger(bot, 1400)
		then
			local distance = GetUnitToUnitDistance(bot, botTarget)
			if distance > botAttackRange+75 then
				local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
				local point=Fu.GetCorrectLoc(botTarget,nDelay)
                local followup=ElectricVortex:GetManaCost()+StaticRemnant:GetManaCost()
                if X.CanAffordBall(point,followup,false)then return BOT_ACTION_DESIRE_HIGH,point end
			end
		end
	end

	if Fu.IsRetreating(bot)
	and not Fu.IsRealInvisible(bot)
	then
        local pursuer,nearest
        for _,u in ipairs(nEnemyHeroes)do
         if Fu.IsValidHero(u)and u:CanBeSeen()and Fu.IsInRange(bot,u,600)
          and(bot:WasRecentlyDamagedByAnyHero(5)or Fu.IsChasingTarget(u,bot))
          and(Fu.IsChasingTarget(u,bot)or nBotHP<.5 or not Fu.WeAreStronger(bot,1200))then
          local d=GetUnitToUnitDistance(bot,u);if not nearest or d<nearest then pursuer,nearest=u,d end
         end
        end
        if pursuer then
			local loc = Fu.GetTeamFountain()
			local dist = 1400 * (1 - nBotHP)

			if dist < 700 then dist = 700 end

			for length=dist,250,-150 do
                local point=Fu.Site.GetXUnitsTowardsLocation(bot,loc,length)
                if X.CanAffordBall(point,0,true)then return BOT_ACTION_DESIRE_HIGH,point end
            end
		end
	end

	-- if  Fu.IsFarming(bot)
	-- and bAttacking
	-- and nMana > 0.7
	-- then
	-- 	local nCreeps = bot:GetNearbyCreeps(900, true)

	-- 	if Fu.CanBeAttacked(nCreeps[1])
	-- 	and not Fu.IsRunning(nCreeps[1])
	-- 	and (#nCreeps >= 2 or #nCreeps == 1 and nCreeps[1]:IsAncientCreep())
	-- 	and GetUnitToLocationDistance(bot, Fu.GetCenterOfUnits(nCreeps)) > 300
	-- 	then
	-- 		return BOT_ACTION_DESIRE_HIGH, Fu.GetCenterOfUnits(nCreeps)
	-- 	end
	-- end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderBallVortex()
 if not X.CanDoBallVortex()then return BOT_ACTION_DESIRE_NONE,0,0 end
 local radius=X.VortexRadius()
 if #Combo.PullTargets(bot,bot:GetLocation(),radius,Fu,0)>=2 then return BOT_ACTION_DESIRE_NONE,0,0 end
 local speed=BallLightning:GetSpecialValueInt('ball_lightning_move_speed')
 if speed<=0 then return BOT_ACTION_DESIRE_NONE,0,0 end
 local delay=BallLightning:GetCastPoint()+1200/speed+ElectricVortex:GetCastPoint()
 local found=bot:FindAoELocation(true,true,bot:GetLocation(),1200,math.max(1,radius-35),delay,0)
 local point=found and found.targetloc
 if not point or GetUnitToLocationDistance(bot,point)<150 or GetUnitToLocationDistance(bot,point)>1200
  or #Combo.PullTargets(bot,point,radius-35,Fu,delay)<2 or not Combo.ReadySupport(bot,point)
  or not Fu.WeAreStronger(bot,1400)or Fu.IsLocationInChrono(point)or Fu.IsLocationInBlackHole(point)
  or not X.CanAffordBall(point,ElectricVortex:GetManaCost()+StaticRemnant:GetManaCost(),false)then
  return BOT_ACTION_DESIRE_NONE,0,0
 end
 return BOT_ACTION_DESIRE_HIGH,point,delay
end
function X.CanDoBallVortex()
 return Fu.CanCastAbility(ElectricVortex)and Fu.CanCastAbility(BallLightning)
  and string.find(bot:GetUnitName(),'storm_spirit')and bot:HasScepter()
  and(bGoingOnSomeone or bInTeamFight)and nBotHP>.55 and not Fu.IsRetreating(bot)
  and not bot:IsRooted()and not bot:HasModifier('modifier_storm_spirit_ball_lightning')
  and not bot:HasModifier('modifier_bloodseeker_rupture')
  and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(bot)
end
return X
