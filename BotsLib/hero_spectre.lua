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
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--pos1
}

local nAbilityBuildList = Fu.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_wraith_band",
    "item_power_treads",
    "item_blade_mail",
    "item_magic_wand",
    "item_manta",--
    "item_radiance",--
    "item_ultimate_scepter",
    "item_orchid",
    "item_skadi",--
    "item_basher",
    "item_aghanims_shard",
    "item_bloodthorn",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_abyssal_blade",--
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_5'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local SpectralDagger    = SafeAbility(bot:GetAbilityByName('spectre_spectral_dagger'), 'spectre_spectral_dagger', 'spectre')
-- local Desolate          = bot:GetAbilityByName('spectre_desolate')
local Dispersion        = SafeAbility(bot:GetAbilityByName('spectre_dispersion'), 'spectre_dispersion', 'spectre')
local ShadowStep        = SafeAbility(bot:GetAbilityByName('spectre_shadow_step'), 'spectre_shadow_step', 'spectre')
local Haunt             = SafeAbility(bot:GetAbilityByName('spectre_haunt'), 'spectre_haunt', 'spectre')
local Reality           = SafeAbility(bot:GetAbilityByName('spectre_reality'), 'spectre_reality', 'spectre')

local SpectralDaggerDesire, SpectralDaggerTarget, DaggerType
local DispersionDesire
local ShadowStepDesire, ShadowStepTarget
local HauntDesire
local RealityDesire, RealityLocation

local ShadowStepCastTime = -1
local ShadowStepDuration = 0
local ShadowStepEnemyTarget = nil

local HauntCastTime = -1
local HauntDuration = 0
local RealityEnemyTarget
local HauntEnemyTarget
local RealityPending, RealityRetryAt
local SpectrePlan=require(GetScriptDirectory()..'/FuncLib/systems/spectre_plan')

local botTarget
local bGoingOnSomeone
local bRetreating
local bAttacking
local nBotMP
-- A Reality order is only a request. Continue the assault after native arrival,
-- and discard a stale invocation target when its image has already disappeared.
function X.ObserveReality()
 local p=RealityPending;if not p then return end
 local now=DotaTime()
 if not bot:IsAlive()then RealityPending=nil;return end
 local here=bot:GetLocation();local dx,dy=here.x-p.origin.x,here.y-p.origin.y
 local arrived=dx*dx+dy*dy>200*200 and GetUnitToLocationDistance(bot,p.point)<350
 if not arrived and now-p.at<.75 then return end
 -- Never invalidate a later invocation that happened while this request was pending.
 if ShadowStepEnemyTarget==p.target and ShadowStepCastTime==p.stepStamp then ShadowStepEnemyTarget=nil end
 if HauntEnemyTarget==p.target and HauntCastTime==p.hauntStamp then HauntEnemyTarget=nil end
 RealityPending=nil
 if arrived then
  bot._spectreAssault={target=p.target,stage='dagger',after=now+.1,untilTime=now+3}
  print('[SPECTRE_REALITY] t='..now..' pid='..bot:GetPlayerID()..' phase=arrival_confirmed')
 else
  RealityRetryAt=now+.35
  print('[SPECTRE_REALITY] t='..now..' pid='..bot:GetPlayerID()..' phase=unconfirmed_release')
 end
end
function X.ExecuteReality(point)
 if RealityPending or not point or not RealityEnemyTarget then return false end
 RealityPending={target=RealityEnemyTarget,point=point,origin=bot:GetLocation(),at=DotaTime(),stepStamp=ShadowStepCastTime,hauntStamp=HauntCastTime}
 bot:Action_UseAbilityOnLocation(Reality,point)
 return true
end

function X.SkillsComplement()
    SpectrePlan.ObserveImages(bot)
    X.ObserveReality()
    if Fu.CanNotUseAbility(bot) then return end
    if SpectrePlan.Follow(bot,SpectralDagger,Fu)then return end

	bGoingOnSomeone = Fu.IsGoingOnSomeone(bot)
	bRetreating = Fu.IsRetreating(bot)
	bAttacking = Fu.IsAttacking(bot)
	nBotMP = Fu.GetMP(bot)

    RealityDesire, RealityLocation = X.ConsiderReality()
    if RealityDesire > 0
    then
        X.ExecuteReality(RealityLocation)
        return
    end

    HauntDesire = X.ConsiderHaunt()
    if HauntDesire > 0
    then
        SpectrePlan.BeginImages(bot,Haunt)
        bot:Action_UseAbility(Haunt)
        HauntCastTime = DotaTime()
        return
    end

    ShadowStepDesire, ShadowStepTarget = X.ConsiderShadowStep()
    if ShadowStepDesire > 0
    then
        SpectrePlan.BeginImages(bot,ShadowStep)
        bot:Action_UseAbilityOnEntity(ShadowStep, ShadowStepTarget)
        ShadowStepCastTime = DotaTime()
        return
    end

    SpectralDaggerDesire, SpectralDaggerTarget, DaggerType = X.ConsiderSpectralDagger()
    if SpectralDaggerDesire > 0
    then
        if DaggerType == 'unit'
        then
            bot:Action_UseAbilityOnEntity(SpectralDagger, SpectralDaggerTarget)
        else
            bot:Action_UseAbilityOnLocation(SpectralDagger, SpectralDaggerTarget)
        end

        return
    end

    DispersionDesire = X.ConsiderDispersion()
    if DispersionDesire > 0
    then
        bot:Action_UseAbility(Dispersion)
        return
    end
end

function X.ConsiderSpectralDagger()
    if not SpectralDagger:IsFullyCastable()
    then
        return BOT_ACTION_DESIRE_NONE, nil, nil
    end

    local nCastRange = Fu.GetProperCastRange(false, bot, SpectralDagger:GetCastRange())
    local nCastPoint = SpectralDagger:GetCastPoint()
    local nRadius = SpectralDagger:GetSpecialValueInt('path_radius')
    local nDamage = SpectralDagger:GetSpecialValueInt('damage')
    local nSpeed = SpectralDagger:GetSpecialValueInt('speed')
    botTarget = Fu.GetProperTarget(bot)

    if Fu.IsStuck(bot)
    then
        return BOT_ACTION_DESIRE_HIGH, Fu.Site.GetXUnitsTowardsLocation(bot, Fu.GetEscapeLoc(), nCastRange), 'loc'
    end

    local nEnemyHeroes = Fu.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes) do
        if Fu.IsValidHero(enemyHero) and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.IsInRange(bot,enemyHero,nCastRange)
        and Fu.CanKillTarget(enemyHero,nDamage,DAMAGE_TYPE_MAGICAL)
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')then
            return BOT_ACTION_DESIRE_HIGH,enemyHero,'unit'
        end
    end
    -- Native Dagger accepts both unit and ground casts. Track the selected real
    -- body during actual hero combat; keep ground paths for escape and farming.
    if (bGoingOnSomeone or Fu.IsInTeamFight(bot,1200)or Fu.IsPushing(bot)or Fu.IsDefending(bot))
    and Fu.IsValidHero(botTarget)and Fu.CanCastOnNonMagicImmune(botTarget)
    and Fu.IsInRange(bot,botTarget,nCastRange)and not Fu.IsSuspiciousIllusion(botTarget)
    and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
    and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
    and not botTarget:HasModifier('modifier_oracle_false_promise_timer')then
        return BOT_ACTION_DESIRE_HIGH,botTarget,'unit'
    end

    if Fu.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
		end
	end

    if bGoingOnSomeone
	then
		if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = Fu.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
		end
	end

    if bRetreating
	then
        local nInRangeAlly = Fu.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = Fu.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and Fu.IsValidHero(nInRangeEnemy[1])
        and not Fu.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not Fu.IsDisabled(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(nInRangeEnemy[1], 1200, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (bot:WasRecentlyDamagedByAnyHero(1.5)))
            then
		        return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1], 'unit'
            end
        end

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if Fu.IsValidHero(enemyHero)
            and Fu.CanCastOnNonMagicImmune(enemyHero)
            and Fu.IsInRange(bot, enemyHero, nCastRange)
            and Fu.IsChasingTarget(enemyHero, bot)
            and Fu.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not Fu.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH,enemyHero,'unit'
            end
        end
	end

    if (Fu.IsPushing(bot) or Fu.IsDefending(bot))
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        and nLocationAoE.count >= 4
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
        end

        nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
        end
    end

    if Fu.IsFarming(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)

        if bAttacking
        and nBotMP > 0.45
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
            if nNeutralCreeps ~= nil
            and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3)
                or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep() and nLocationAoE.count >= 2))
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and nLocationAoE.count >= 3
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end
        end
    end

    if Fu.IsLaning(bot)
	then
        local canKill = 0
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        local nInRangeEnemy = Fu.GetNearbyHeroes(bot,1000, true, BOT_MODE_NONE)

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			-- if Fu.IsValid(creep)
			-- and (Fu.IsKeyWordUnit('ranged', creep) or Fu.IsKeyWordUnit('siege', creep) or Fu.IsKeyWordUnit('flagbearer', creep))
			-- and creep:GetHealth() <= nDamage
			-- then
			-- 	local nCreepInRangeHero = creep:GetNearbyHeroes(500, false, BOT_MODE_NONE)

			-- 	if nCreepInRangeHero ~= nil and #nCreepInRangeHero >= 1
            --     and nBotMP > 0.35
			-- 	then
			-- 		return BOT_ACTION_DESIRE_HIGH, creep:GetLocation(), 'loc'
			-- 	end
			-- end

            if Fu.IsValid(creep)
            and creep:GetHealth() <= nDamage
            then
                canKill = canKill + 1
                table.insert(creepList, creep)
            end
		end

        if canKill >= 2
        and nBotMP > 0.25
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
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'loc'
        end
    end

    if Fu.IsDoingTormentor(bot)
    then
        if Fu.IsTormentor(botTarget)
        and Fu.IsInRange(bot, botTarget, 400)
        and bAttacking
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'loc'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, nil
end

function X.ConsiderDispersion()
    if Dispersion:IsPassive()
    or Dispersion:IsHidden()
    or not Dispersion:IsFullyCastable()
    then
        return BOT_ACTION_DESIRE_NONE
    end

    botTarget = Fu.GetProperTarget(bot)

    if bGoingOnSomeone
    then
        if Fu.IsValidTarget(botTarget)
        then
            local nInRangeAlly = Fu.GetNearbyHeroes(botTarget, 800, true, BOT_MODE_NONE)
            local nTargetInRangeAlly = Fu.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if bRetreating
    and bot:WasRecentlyDamagedByAnyHero(1.5)
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if Fu.IsDoingRoshan(bot)
    then
        if Fu.IsRoshan(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, 500)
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

function X.ConsiderReality()
    local now=DotaTime()
    if RealityPending or now<(RealityRetryAt or -999)or Reality:IsHidden()or not Reality:IsTrained()or not Reality:IsFullyCastable()then return 0,nil end
    if now<ShadowStepCastTime+ShadowStep:GetSpecialValueFloat('duration')and ShadowStepEnemyTarget and SpectrePlan.CanLand(bot,ShadowStepEnemyTarget,Fu)then
        local p=SpectrePlan.RealityPoint(bot,ShadowStepEnemyTarget,Fu)
        if p then RealityEnemyTarget=ShadowStepEnemyTarget;return BOT_ACTION_DESIRE_HIGH,p end
    end
    if now<HauntCastTime+Haunt:GetSpecialValueFloat('duration')and HauntEnemyTarget and SpectrePlan.CanLand(bot,HauntEnemyTarget,Fu)then
        local p=SpectrePlan.RealityPoint(bot,HauntEnemyTarget,Fu)
        if p then RealityEnemyTarget=HauntEnemyTarget;return BOT_ACTION_DESIRE_HIGH,p end
    end
    return 0,nil
end
function X.ConsiderShadowStep()
    ShadowStepEnemyTarget=SpectrePlan.Choose(bot,ShadowStep,false,Fu)
    if ShadowStepEnemyTarget then return BOT_ACTION_DESIRE_HIGH,ShadowStepEnemyTarget end
    return 0,nil
end
function X.ConsiderHaunt()
    HauntEnemyTarget=SpectrePlan.Choose(bot,Haunt,true,Fu)
    if HauntEnemyTarget then return BOT_ACTION_DESIRE_HIGH end
    return 0
end
return X
