local Fu = require(GetScriptDirectory()..'/FuncLib/func_utils')
local U = require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/utils')
local I = require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/illusions')

local X = {}

X.ConsiderSpellUsage = {}

local bot

local botHP, botTarget
local thisMinionHP, nAllyHeroes, nEnemyHeroes

-- Reuse an existing named spell decision without taking movement ownership.
-- This entry never invokes generic unit-target fallback or illusion movement.
function X.TryKnownSpell(owner,u,handled)
 if not owner or owner:IsNull()or owner~=GetBot()or not owner:IsAlive()or not u or u:IsNull()or not u:IsAlive()
  or u:IsHero()or u:IsBuilding()or u:IsIllusion()or u:GetTeam()~=owner:GetTeam()
  or u:GetPlayerID()~=owner:GetPlayerID()or GetUnitToUnitDistance(owner,u)>1600
  or U.CanNotUseAbility(u)or u:NumQueuedActions()>0 or Fu.IsRetreating(owner)
  or owner._battleExit and DotaTime()<owner._battleExit.untilTime then return false end
 bot=owner;botTarget=Fu.GetProperTarget(owner);thisMinionHP=Fu.GetHP(u)
 nAllyHeroes=u:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{}
 nEnemyHeroes=u:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{}
 for slot=0,23 do local a=u:GetAbilityInSlot(slot)
  if a and not a:IsNull()and not a:IsHidden()and not a:IsPassive()and Fu.CanCastAbility(a)then
   local name=a:GetName();local consider=X.ConsiderSpellUsage[name]
   if consider and name~='default'and not(handled and handled[name])then
    local range=a:GetCastRange()
    local near=Fu.CheckBitfieldFlag(a:GetBehavior(),ABILITY_BEHAVIOR_UNIT_TARGET)and math.min(1600,math.max(0,range))or 1600
    nAllyHeroes=u:GetNearbyHeroes(near,false,BOT_MODE_NONE)or{}
    nEnemyHeroes=u:GetNearbyHeroes(near,true,BOT_MODE_NONE)or{}
    local desire,target,kind=consider(u,a)
    if desire and desire>0 then
     if kind=='unit'and target and not target:IsNull()and target:IsAlive()and target:CanBeSeen()
      and not target:IsInvulnerable()and GetUnitToUnitDistance(u,target)<=range
      and(target:GetTeam()==u:GetTeam()or not target:IsHero()or not Fu.IsSuspiciousIllusion(target))then
      u:Action_UseAbilityOnEntity(a,target);return true
     elseif kind=='point'and target and (range>0 and GetUnitToLocationDistance(u,target)<=range
      or name=='ogre_bruiser_ogre_smash'and GetUnitToLocationDistance(u,target)<=a:GetSpecialValueInt('radius')
      or name=='eimermole_miners_slam'and GetUnitToLocationDistance(u,target)<=1)then
      u:Action_UseAbilityOnLocation(a,target);return true
     elseif kind=='none'then u:Action_UseAbility(a);return true end
    end
   end
  end
 end
 return false
end

function X.Think(ownerBot, hMinionUnit)
    bot = ownerBot

	if U.CanNotUseAbility(hMinionUnit) then I.Think(bot, hMinionUnit) return end
	if hMinionUnit.abilities == nil then U.InitiateAbility(hMinionUnit) end
    if #hMinionUnit.abilities <= 0 then I.Think(bot, hMinionUnit) return end

	for i = 1, #hMinionUnit.abilities
	do
        local ability = hMinionUnit:GetAbilityByName(hMinionUnit.abilities[i]:GetName())
		if Fu.CanCastAbility(ability)
		then
            botTarget = Fu.GetProperTarget(bot)
            thisMinionHP = Fu.GetHP(hMinionUnit)
            nAllyHeroes = hMinionUnit:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
            nEnemyHeroes = hMinionUnit:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

            local considerFunc = X.ConsiderSpellUsage[ability:GetName()] or X.ConsiderSpellUsage['default']
            hMinionUnit.cast_desire, hMinionUnit.cast_target, hMinionUnit.cast_type = considerFunc(hMinionUnit, ability)
            if hMinionUnit.cast_desire > 0
            then
                if hMinionUnit.cast_type == 'unit'
                then
                    hMinionUnit:Action_UseAbilityOnEntity(ability, hMinionUnit.cast_target)
                    return
                elseif hMinionUnit.cast_type == 'point'
                then
                    hMinionUnit:Action_UseAbilityOnLocation(ability, hMinionUnit.cast_target)
                    return
                elseif hMinionUnit.cast_type == 'none'
                then
                    hMinionUnit:Action_UseAbility(ability)
                    return
                end
            end

            if Fu.CheckBitfieldFlag(ability:GetBehavior(), ABILITY_BEHAVIOR_UNIT_TARGET)
			then
                hMinionUnit.cast_desire, hMinionUnit.cast_target = X.ConsiderUnitTarget(hMinionUnit, ability)
                if hMinionUnit.cast_desire > 0
                then
                    hMinionUnit:Action_UseAbilityOnEntity(ability, hMinionUnit.cast_target)
                    return
                end
            end
		end
	end

    -- Attack, Move
    -- TODO: Personalize for select minions.
	I.Think(bot, hMinionUnit)
end

function X.ConsiderUnitTarget(hMinionUnit, ability)
    if not Fu.CheckBitfieldFlag(ability:GetTargetTeam(),2)then return BOT_ACTION_DESIRE_NONE,nil,''end
	local bAttacking = Fu.IsAttacking(hMinionUnit)
	local nUnitHP = Fu.GetHP(hMinionUnit)
	local nCastRange = ability:GetCastRange()

    -- break linken
    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        -- and (enemyHero:HasModifier('modifier_item_sphere_target') or enemyHero:HasModifier('modifier_mirror_shield_delay'))
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- Cast Spells

X.ConsiderSpellUsage['default'] = function (hMinionUnit, ability)
    log("[WARN] No function for the usage of ability: %s, for unit owned by: %s", ability:GetName(), bot:GetUnitName())
    return 0, nil, nil
end

-- Tornado
X.ConsiderSpellUsage['enraged_wildkin_tornado'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    if Fu.IsGoingOnSomeone(bot) then
        if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and not Fu.IsChasingTarget(bot, botTarget)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'point'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Hurricane
X.ConsiderSpellUsage['enraged_wildkin_hurricane'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    if Fu.IsGoingOnSomeone(bot) then
        if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and not Fu.IsChasingTarget(bot, botTarget)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Thunder Clap
X.ConsiderSpellUsage['polar_furbolg_ursa_warrior_thunder_clap'] = function (hMinionUnit, ability)
    local nRadius = ability:GetSpecialValueInt('radius')

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nRadius)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanKillTarget(enemyHero, nRadius, DAMAGE_TYPE_MAGICAL)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
    end

    if Fu.IsGoingOnSomeone(bot) then
        if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nRadius)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
    end

    if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.IsChasingTarget(enemy, bot)
            and Fu.IsInRange(hMinionUnit, enemy, nRadius)
            and not Fu.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.IsRetreating(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
            if  Fu.IsValidHero(nAllyInRangeEnemy[1])
            and Fu.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and Fu.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nRadius)
            and Fu.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not Fu.IsDisabled(nAllyInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Long windup: use an already nearby, stable real target; never create an approach.
X.ConsiderSpellUsage['ogre_bruiser_ogre_smash'] = function (hMinionUnit, ability)
    if not bot or not bot:IsAlive()or Fu.IsRetreating(bot)
      or bot._battleExit and DotaTime()<bot._battleExit.untilTime then return BOT_ACTION_DESIRE_NONE,nil,'' end
    local radius=ability:GetSpecialValueInt('radius')
    if radius<=35 then return BOT_ACTION_DESIRE_NONE,nil,'' end
    local windup=math.max(0,ability:GetCastPoint())
    local function CanHit(t)
        if not Fu.IsValidHero(t)or t:GetTeam()==hMinionUnit:GetTeam()or not t:CanBeSeen()
          or Fu.IsSuspiciousIllusion(t)or not Fu.CanCastOnNonMagicImmune(t)
          or t:IsInvulnerable()or not Fu.IsInRange(hMinionUnit,t,radius-25)then return false end
        local predicted=t:GetExtrapolatedLocation(windup)
        if not predicted or GetUnitToLocationDistance(hMinionUnit,predicted)>radius-25 then return false end
        return require(GetScriptDirectory()..'/FuncLib/systems/control_chain').Remaining(t)>=windup+.15
          or not Fu.IsRunning(t)and t:GetAttackTarget()==hMinionUnit
    end
    if CanHit(botTarget)then return BOT_ACTION_DESIRE_HIGH,botTarget:GetLocation(),'point'end
    for _,t in ipairs(nEnemyHeroes or{})do
        if CanHit(t)then return BOT_ACTION_DESIRE_HIGH,t:GetLocation(),'point'end
    end
    return BOT_ACTION_DESIRE_NONE,nil,''
end

X.ConsiderSpellUsage['ogre_magi_frost_armor'] = function (hMinionUnit, ability)
    local range=ability:GetCastRange();local best,score
    if range<=0 then return BOT_ACTION_DESIRE_NONE,nil,'' end
    for _,ally in ipairs(hMinionUnit:GetNearbyHeroes(math.min(1600,range),false,BOT_MODE_NONE)or{})do
        if Fu.IsValidHero(ally)and not ally:IsIllusion()and ally:GetTeam()==hMinionUnit:GetTeam()
        and not ally:IsInvulnerable()and Fu.IsInRange(hMinionUnit,ally,range)
        and not ally:HasModifier('modifier_ogre_magi_frost_armor')then
            local nearby=ally:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{}
            if #nearby>0 or ally:WasRecentlyDamagedByAnyHero(3)then
                local value=(1-Fu.GetHP(ally))*100+(ally==bot and 15 or 0)
                for _,enemy in ipairs(nearby)do if enemy:GetAttackTarget()==ally then value=value+35 end end
                if not score or value>score then best,score=ally,value end
            end
        end
    end
    if best then return BOT_ACTION_DESIRE_HIGH,best,'unit'end
    return BOT_ACTION_DESIRE_NONE,nil,''
end

-- Ensnare
X.ConsiderSpellUsage['dark_troll_warlord_ensnare'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanCastOnTargetAdvanced(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and (enemyHero:IsChanneling() or Fu.IsCastingUltimateAbility(enemyHero))
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    if Fu.IsGoingOnSomeone(bot) then
        if Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and not Fu.IsDisabled(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
	end

    if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.CanCastOnTargetAdvanced(enemy)
            and Fu.IsChasingTarget(enemy, bot)
            and Fu.IsInRange(hMinionUnit, enemy, nCastRange)
            and not Fu.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, enemy, 'unit'
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.IsRetreating(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
            if  Fu.IsValidHero(nAllyInRangeEnemy[1])
            and Fu.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and Fu.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
            and Fu.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nCastRange)
            and Fu.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not Fu.IsDisabled(nAllyInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1], 'unit'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Raise Dead
X.ConsiderSpellUsage['dark_troll_warlord_raise_dead'] = function (hMinionUnit, ability)

    if Fu.IsGoingOnSomeone(bot) then
        if Fu.IsValidTarget(botTarget)
        and Fu.CanBeAttacked(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, 700)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
	end

    if Fu.IsPushing(bot) then
        if Fu.IsValidBuilding(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, 700)
        and Fu.CanBeAttacked(botTarget) then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
    end

    if Fu.IsDoingTormentor(bot) then
        if Fu.IsTormentor(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, 800)
        and Fu.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Hurl Boulder
X.ConsiderSpellUsage['mud_golem_hurl_boulder'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanCastOnTargetAdvanced(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and (enemyHero:IsChanneling() or Fu.IsCastingUltimateAbility(enemyHero))
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    if Fu.IsGoingOnSomeone(bot) then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and Fu.IsChasingTarget(bot, botTarget)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.CanCastOnTargetAdvanced(enemy)
            and Fu.IsChasingTarget(enemy, bot)
            and Fu.IsInRange(hMinionUnit, enemy, nCastRange)
            and not Fu.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, enemy, 'unit'
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.IsRetreating(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
            if  Fu.IsValidHero(nAllyInRangeEnemy[1])
            and Fu.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and Fu.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
            and Fu.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nCastRange)
            and Fu.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not Fu.IsDisabled(nAllyInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1], 'unit'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Slam
X.ConsiderSpellUsage['big_thunder_lizard_slam'] = function (hMinionUnit, ability)
    local nRadius = ability:GetSpecialValueInt('radius')

    if Fu.IsGoingOnSomeone(bot) then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nRadius)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local nInRangeEnemy = Fu.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
            if #nInRangeEnemy >= 1 then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.IsChasingTarget(enemy, bot)
            and Fu.IsInRange(hMinionUnit, enemy, nRadius)
            and not Fu.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.IsRetreating(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
            if  Fu.IsValidHero(nAllyInRangeEnemy[1])
            and Fu.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and Fu.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nRadius)
            and Fu.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not Fu.IsDisabled(nAllyInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Frenzy
X.ConsiderSpellUsage['big_thunder_lizard_frenzy'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    local target = nil
    local targetDamage = 0

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and not allyHero:IsIllusion()
        and Fu.IsInRange(hMinionUnit, allyHero, nCastRange)
        then
            if Fu.IsGoingOnSomeone(allyHero)
            or (Fu.IsDoingRoshan(allyHero) and Fu.IsRoshan(allyHero:GetAttackTarget()) and Fu.IsAttacking(allyHero) and Fu.GetHP(allyHero:GetAttackTarget()) > 0.4)
            or (Fu.IsDoingTormentor(allyHero) and Fu.IsTormentor(allyHero:GetAttackTarget()) and Fu.IsAttacking(allyHero) and Fu.GetHP(allyHero:GetAttackTarget()) > 0.4)
            then
                local allyHeroDamage = allyHero:GetAttackDamage() * allyHero:GetAttackSpeed()
                if allyHeroDamage > targetDamage then
                    target = allyHero
                    targetDamage = allyHeroDamage
                end
            end
        end
    end

    if target ~= nil then
        return BOT_ACTION_DESIRE_HIGH, target, 'unit'
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Incendiary Bomb
X.ConsiderSpellUsage['ice_shaman_incendiary_bomb'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    if Fu.IsGoingOnSomeone(bot) then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and Fu.GetHP(botTarget) > 0.4
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    if Fu.IsPushing(bot) then
        if Fu.IsValidBuilding(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, 700)
        and Fu.GetHP(botTarget) > 0.35
        and Fu.CanBeAttacked(botTarget) then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Fireball
X.ConsiderSpellUsage['black_dragon_fireball'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local nRadius = ability:GetSpecialValueInt('radius')

    if Fu.IsGoingOnSomeone(bot) then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local nLocationAoE = hMinionUnit:FindAoELocation(true, true, botTarget:GetLocation(), 0, nRadius, 0, 0)
            if nLocationAoE.count >= 1 then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
            end
        end
    end

    local nLocationAoE = hMinionUnit:FindAoELocation(true, true, hMinionUnit:GetLocation(), nCastRange, nRadius, 0, 0)
    local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
    if #nInRangeEnemy >= 2 then
        return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Owned frog controls have point/no-target semantics, never generic unit casts.
-- Reuse original local engagement and formation; do not move to obtain a cast.
local function ConsiderDeepControl(u,a)
 if not bot or Fu.IsRetreating(bot)or bot._battleExit and DotaTime()<bot._battleExit.untilTime
  or u:NumQueuedActions()>0 then return BOT_ACTION_DESIRE_NONE,nil,''end
 local travel=a:GetSpecialValueInt('range');local speed=a:GetSpecialValueInt('speed')
 local width=a:GetSpecialValueInt('projectile_width');local radial=a:GetName()=='frogmen_congregation_of_the_deep'
 local range=radial and travel*.6 or math.min(a:GetCastRange(),travel)
 if range<=0 or speed<=0 or width<=0 then return BOT_ACTION_DESIRE_NONE,nil,''end
 local best,score,point
 for _,t in ipairs(nEnemyHeroes or{})do
  if Fu.IsValidHero(t)and t:IsAlive()and t:CanBeSeen()and t:GetTeam()~=u:GetTeam()
   and not t:IsInvulnerable()and not t:IsAttackImmune()and not Fu.IsSuspiciousIllusion(t)
   and Fu.CanCastOnNonMagicImmune(t)and not Fu.IsDisabled(t)
   and not t:HasModifier('modifier_necrolyte_reapers_scythe')then
   local distance=GetUnitToUnitDistance(u,t);local attack=t:GetAttackTarget()
   local defending=attack and not attack:IsNull()and attack:GetTeam()==u:GetTeam()
    and(attack==u or attack:IsHero())
   local engaged=t==botTarget and Fu.IsGoingOnSomeone(bot)or t:IsChanneling()or defending
    or bot:WasRecentlyDamagedByHero(t,2)or u:WasRecentlyDamagedByHero(t,2)
   if engaged and distance<=range then
    local q=t:GetExtrapolatedLocation(a:GetCastPoint()+distance/speed)
    -- Aim only if the predicted body remains within the actual short projectile.
    -- The no-target six-spoke spell is restricted to its reliably covered inner area.
    if radial or GetUnitToLocationDistance(u,q)<=range then
     local value=(t:IsChanneling()and 1000 or 0)+(t==botTarget and 200 or 0)+(defending and 100 or 0)-distance
     if not score or value>score then best,score,point=t,value,q end
    end
   end
  end
 end
 if best then if radial then return BOT_ACTION_DESIRE_HIGH,nil,'none'end;return BOT_ACTION_DESIRE_HIGH,point,'point'end
 return BOT_ACTION_DESIRE_NONE,nil,''
end
X.ConsiderSpellUsage['frogmen_arm_of_the_deep']=ConsiderDeepControl
X.ConsiderSpellUsage['frogmen_tendrils_of_the_deep']=ConsiderDeepControl
X.ConsiderSpellUsage['frogmen_congregation_of_the_deep']=ConsiderDeepControl

-- Seed Shot
X.ConsiderSpellUsage['warpine_raider_seed_shot'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local nDamage = ability:GetSpecialValueInt('damage')
    local nBounceRange = ability:GetSpecialValueInt('bounce_range')

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanCastOnTargetAdvanced(enemyHero)
        and Fu.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    if Fu.IsGoingOnSomeone(bot) then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and Fu.IsChasingTarget(bot, botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local nLocationAoE = hMinionUnit:FindAoELocation(true, true, botTarget:GetLocation(), 0, nBounceRange, 0, 0)
            if nLocationAoE.count >= 2 then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end

            nLocationAoE = hMinionUnit:FindAoELocation(true, false, botTarget:GetLocation(), 0, nBounceRange, 0, 0)
            if nLocationAoE.count >= 2 then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end
    end

    if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.CanCastOnTargetAdvanced(enemy)
            and Fu.IsChasingTarget(enemy, bot)
            and Fu.IsInRange(hMinionUnit, enemy, nCastRange)
            and not Fu.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, enemy, 'unit'
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.IsRetreating(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
            if  Fu.IsValidHero(nAllyInRangeEnemy[1])
            and Fu.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and Fu.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
            and Fu.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nCastRange)
            and Fu.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not Fu.IsDisabled(nAllyInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1], 'unit'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Vex
X.ConsiderSpellUsage['fel_beast_haunt'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    if Fu.IsGoingOnSomeone(bot)
    and Fu.IsInRange(bot, hMinionUnit, 1600)
    then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    if Fu.IsRetreating(bot)
    and Fu.IsInRange(bot, hMinionUnit, 1600)
    then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if  Fu.IsValidHero(enemyHero)
            and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and Fu.CanCastOnNonMagicImmune(enemyHero)
            and Fu.CanCastOnTargetAdvanced(enemyHero)
            and Fu.IsChasingTarget(enemyHero, bot)
            and not Fu.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Take Off
X.ConsiderSpellUsage['harpy_scout_take_off'] = function (hMinionUnit, ability)
    if Fu.IsStuck(hMinionUnit)
    then
        if ability:GetToggleState() == false
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        else
            return BOT_ACTION_DESIRE_NONE, nil, 'none'
        end
    end

    if ability:GetToggleState() == true
    then
        return BOT_ACTION_DESIRE_HIGH, nil, 'none'
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Chain Lightning
X.ConsiderSpellUsage['harpy_storm_chain_lightning'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local nDamage = ability:GetSpecialValueInt('initial_damage')
    local nJumpDist = ability:GetSpecialValueInt('jump_range')

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanCastOnTargetAdvanced(enemyHero)
        and Fu.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    if Fu.IsGoingOnSomeone(bot)
    and Fu.IsInRange(bot, hMinionUnit, 1600)
    then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    if Fu.IsRetreating(bot)
    and Fu.IsInRange(bot, hMinionUnit, 1600)
    then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if  Fu.IsValidHero(enemyHero)
            and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and Fu.CanCastOnNonMagicImmune(enemyHero)
            and Fu.CanCastOnTargetAdvanced(enemyHero)
            and Fu.IsChasingTarget(enemyHero, bot)
            and not Fu.IsDisabled(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end
    end

    if Fu.IsFarming(bot)
    and Fu.IsInRange(bot, hMinionUnit, 1600)
    then
        local nCreeps = bot:GetNearbyCreeps(1600, true)
        if  nCreeps ~= nil
        and ((#nCreeps >= 3)
            or (#nCreeps >= 2 and nCreeps[1]:IsAncientCreep()))
        and Fu.IsAttacking(bot)
        then
            for _, creep in pairs(nCreeps)
            do
                if  Fu.IsValid(creep)
                and Fu.CanBeAttacked(creep)
                then
                    local nCreepCountAround = Fu.GetNearbyAroundLocationUnitCount(true, false, nJumpDist, creep:GetLocation())
                    if nCreepCountAround >= 2
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep, 'unit'
                    end
                end
            end
        end
    end

    if Fu.IsDoingRoshan(bot)
    then
        -- Remove Spell Block
        if  Fu.IsRoshan(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and Fu.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    if Fu.IsDoingTormentor(bot)
    then
        if  Fu.IsTormentor(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nCastRange)
        and Fu.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Mana Burn
X.ConsiderSpellUsage['satyr_soulstealer_mana_burn'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange + 300)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanCastOnTargetAdvanced(enemyHero)
        and Fu.GetMP(enemyHero) > 0.5
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Purge
X.ConsiderSpellUsage['satyr_trickster_purge'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()

    for _, ally in pairs(nAllyHeroes) do
        if Fu.IsValidHero(ally)
        and Fu.IsInRange(hMinionUnit, ally, nCastRange + 300)
        and not ally:IsIllusion()
        and Fu.IsDisabled(ally)
        then
            return BOT_ACTION_DESIRE_HIGH, ally, 'unit'
        end
    end

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange + 300)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanCastOnTargetAdvanced(enemyHero)
        then
            if enemyHero:HasModifier('modifier_flask_healing')
            or enemyHero:HasModifier('modifier_clarity_potion')
            or enemyHero:HasModifier('modifier_item_pavise_shield')
            or enemyHero:HasModifier('modifier_item_solar_crest_armor_addition')
            or enemyHero:HasModifier('modifier_disperser_movespeed_buff')
            -- more
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Shockwave
X.ConsiderSpellUsage['satyr_hellcaller_shockwave'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local nCastPoint = ability:GetCastPoint()
    local nSpeed = ability:GetSpecialValueInt('speed')
    local nDamage = ability:GetSpecialValueInt('#AbilityDamage')

    for _, enemyHero in pairs(nEnemyHeroes) do
        if  Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local eta = (GetUnitToUnitDistance(hMinionUnit, enemyHero) / nSpeed) + nCastPoint
            return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemyHero, eta), 'point'
        end
    end

    if Fu.IsGoingOnSomeone(bot) and Fu.IsInRange(bot, hMinionUnit, 1300) then
        local nLocationAoE = hMinionUnit:FindAoELocation(true, true, hMinionUnit:GetLocation(), nCastRange, 200, nCastPoint, 0)
        local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, 200)
        if #nInRangeEnemy >= 1 then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Intimidate
X.ConsiderSpellUsage['giant_wolf_intimidate'] = function (hMinionUnit, ability)
    local nRadius = ability:GetSpecialValueInt('radius')

    if Fu.IsGoingOnSomeone(bot) then
        for _, enemyHero in pairs(nEnemyHeroes) do
            if  Fu.IsValidHero(enemyHero)
            and Fu.IsInRange(hMinionUnit, enemyHero, nRadius)
            and Fu.CanBeAttacked(enemyHero)
            and not Fu.IsChasingTarget(bot, enemyHero)
            and not Fu.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    local nInRangeEnemy = Fu.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
    if #nInRangeEnemy >= 2 then
        return BOT_ACTION_DESIRE_HIGH, nil, 'none'
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- War Stomp
X.ConsiderSpellUsage['centaur_khan_war_stomp'] = function (hMinionUnit, ability)
    local nRadius = ability:GetSpecialValueInt('radius')

    if Fu.IsGoingOnSomeone(bot) then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(hMinionUnit, botTarget, nRadius)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
    end

    if Fu.IsRetreating(bot) and not Fu.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.IsChasingTarget(enemy, bot)
            and Fu.IsInRange(hMinionUnit, enemy, nRadius)
            and not Fu.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.IsRetreating(allyHero)
        and not Fu.IsRealInvisible(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
            if  Fu.IsValidHero(nAllyInRangeEnemy[1])
            and Fu.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and Fu.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nRadius)
            and Fu.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not Fu.IsDisabled(nAllyInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    local nInRangeEnemy = Fu.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
    if #nInRangeEnemy >= 2 then
        return BOT_ACTION_DESIRE_HIGH, nil, 'none'
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

-- Forest Troll High Priest: Heal allies
X.ConsiderSpellUsage['forest_troll_high_priest_heal'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local bot = GetBot()
    local nAllyHeroes = hMinionUnit:GetNearbyHeroes(nCastRange, false, BOT_MODE_NONE) or {}

    for _, allyHero in pairs(nAllyHeroes) do
        if Fu.IsValidHero(allyHero)
        and Fu.CanBeAttacked(allyHero)
        and Fu.IsInRange(hMinionUnit, allyHero, nCastRange)
        and not allyHero:IsIllusion()
        and not allyHero:HasModifier('modifier_abaddon_borrowed_time')
        and Fu.GetHP(allyHero) < 0.5
        then
            return BOT_ACTION_DESIRE_HIGH, allyHero, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

-- Chen Martyrdom (heals dominated creep on death)
X.ConsiderSpellUsage['chen_martyrdom'] = function (hMinionUnit, ability)
    -- Only use when the creep is about to die and allies are nearby
    local bot = GetBot()
    local minionHP = Fu.GetHP(hMinionUnit)
    local nAllyHeroes = hMinionUnit:GetNearbyHeroes(900, false, BOT_MODE_NONE) or {}

    if minionHP < 0.2 and #nAllyHeroes >= 1 then
        for _, ally in pairs(nAllyHeroes) do
            if Fu.IsValidHero(ally) and Fu.GetHP(ally) < 0.6 then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

-- Necronomicon Archer Purge
X.ConsiderSpellUsage['necronomicon_archer_purge'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local nEnemyHeroes = hMinionUnit:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}

    for _, enemyHero in pairs(nEnemyHeroes) do
        if Fu.IsValidHero(enemyHero)
        and Fu.CanBeAttacked(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and not enemyHero:IsMagicImmune()
        -- Purge is most useful on hasted/buffed enemies
        and (enemyHero:GetCurrentMovementSpeed() > 400
            or enemyHero:HasModifier('modifier_ghost_state')
            or enemyHero:HasModifier('modifier_item_ghost'))
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

-- Spawnlord Master Freeze (root)
X.ConsiderSpellUsage['spawnlord_master_freeze'] = function (hMinionUnit, ability)
    local nCastRange = ability:GetCastRange()
    local nEnemyHeroes = hMinionUnit:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}

    for _, enemyHero in pairs(nEnemyHeroes) do
        if Fu.IsValidHero(enemyHero)
        and Fu.CanBeAttacked(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nCastRange)
        and not enemyHero:IsMagicImmune()
        and not Fu.IsDisabled(enemyHero)
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

-- Spawnlord Master Stomp (AoE stun)
X.ConsiderSpellUsage['spawnlord_master_stomp'] = function (hMinionUnit, ability)
    local nRadius = ability:GetSpecialValueInt('radius')
    local nEnemyHeroes = hMinionUnit:GetNearbyHeroes(nRadius, true, BOT_MODE_NONE) or {}

    if #nEnemyHeroes >= 2 then
        return BOT_ACTION_DESIRE_HIGH, nil, 'none'
    end

    for _, enemyHero in pairs(nEnemyHeroes) do
        if Fu.IsValidHero(enemyHero)
        and Fu.IsInRange(hMinionUnit, enemyHero, nRadius)
        and enemyHero:IsChanneling()
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end
    end

    return BOT_ACTION_DESIRE_NONE
end
--7.42 new controlled neutral spells. No owner movement or macro assignment.
X.ConsiderSpellUsage['radigull_eggstremism']=function(u,a)
 local t=botTarget
 if Fu.IsValidHero(t)and not Fu.IsSuspiciousIllusion(t)and Fu.CanCastOnNonMagicImmune(t)
  and Fu.CanCastOnTargetAdvanced(t)and GetUnitToUnitDistance(u,t)<=a:GetCastRange()then
  return BOT_ACTION_DESIRE_HIGH,t,'unit'
 end
 return BOT_ACTION_DESIRE_NONE
end
X.ConsiderSpellUsage['eimermole_miners_slam']=function(u,a)
 for _,e in ipairs(nEnemyHeroes or{})do
  if Fu.IsValidHero(e)and not Fu.IsSuspiciousIllusion(e)and Fu.CanCastOnNonMagicImmune(e)
   and GetUnitToUnitDistance(u,e)<=a:GetSpecialValueInt('radius')-35 then
   return BOT_ACTION_DESIRE_HIGH,u:GetLocation(),'point'
  end
 end
 return BOT_ACTION_DESIRE_NONE
end
X.ConsiderSpellUsage['ogre_seal_flop']=function(u,a)
 local t=botTarget;if u:IsRooted()or Fu.IsRetreating(bot)or not Fu.IsValidHero(t)
  or Fu.IsSuspiciousIllusion(t)or not Fu.CanCastOnNonMagicImmune(t)or GetUnitToUnitDistance(u,t)>700 then return BOT_ACTION_DESIRE_NONE end
 local facing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
 if not facing.Check(u,t:GetLocation(),25)then return BOT_ACTION_DESIRE_NONE end
 local here=u:GetLocation();local theta=u:GetFacing()*math.pi/180;local length=a:GetSpecialValueInt('leap_distance')
 local p=Vector(here.x+math.cos(theta)*length,here.y+math.sin(theta)*length,here.z)
 if length>0 and IsLocationPassable(p)and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(bot,p)then return BOT_ACTION_DESIRE_HIGH,nil,'none'end
 return BOT_ACTION_DESIRE_NONE
end

return X