--------------------------------------------------------------------
-- ability_context.lua
-- Shared precomputed context for hero ability decision-making.
-- Called once per SkillsComplement() tick to avoid redundant API calls.
--------------------------------------------------------------------
local Fu = require(GetScriptDirectory()..'/FuncLib/func_utils')

local AbilityContext = {}

-- Build a context table with common queries precomputed.
-- Pass this to Consider functions instead of each one querying independently.
function AbilityContext.Build(bot)
    if DotaTime()>25 and not bot._roleObserved then
        local ok,role=pcall(function()return Fu.Role.GetPosition(bot)end)
        if ok and role then
            bot._roleObserved=true
            print(string.format('[ROLE_AI] pid=%d hero=%s role=%d lane=%s',bot:GetPlayerID(),bot:GetUnitName(),role,tostring(bot:GetAssignedLane())))
        end
    end
	local ctx = {
		bot         = bot,
		target      = Fu.GetProperTarget(bot),
		enemies     = Fu.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE) or {},
		allies      = Fu.GetNearbyHeroes(bot, 1600, false, BOT_MODE_NONE) or {},
		hp          = Fu.GetHP(bot),
		mp          = Fu.GetMP(bot),
		level       = bot:GetLevel(),
		mana        = bot:GetMana(),
		maxMana     = bot:GetMaxMana(),
		attackRange = bot:GetAttackRange(),
		isRetreating = Fu.IsRetreating(bot),
		isTeamFight  = Fu.IsInTeamFight(bot, 1200),
		isEngaging   = Fu.IsGoingOnSomeone(bot),
	}

	-- Aether lens range bonus (common check across many heroes)
	ctx.aetherRange = Fu.GetAetherLensBonus()

	return ctx
end

-- Anchor Smash uses live attack range and the ability's AoE-adjusted special value.
function AbilityContext.GetAnchorSmashRadius(bot, ability)
    local additionalRange = ability:GetSpecialValueInt('additional_range')
    if not additionalRange or additionalRange <= 0 then
        return 0
    end
    return bot:GetAttackRange() + additionalRange
end

function AbilityContext.GetSparkWraithArmTime(ability)
    local activationDelay = ability:GetSpecialValueFloat('base_activation_delay')
    if not activationDelay or activationDelay <= 0 then
        activationDelay = 1.5 -- Current base delay if the ability API supplies no value.
    end
    return ability:GetCastPoint() + activationDelay
end

-- The first pulse starts at the base radius. Native unit collision adds
-- the target hull; later pulses add one increment each. Pulses span Duration.
function AbilityContext.GetEpicenterProfile(ability)
    local base = ability:GetSpecialValueInt('epicenter_radius_base')
    local increment = ability:GetSpecialValueFloat('epicenter_radius_increment')
    local pulses = ability:GetSpecialValueInt('epicenter_pulses')
    local duration = ability:GetDuration()
    if not base or base <= 0 or not increment or increment < 0
        or not pulses or pulses < 1 or not duration or duration <= 0 then return nil end
    pulses = math.floor(pulses)
    return {
        baseRadius = base, increment = increment, pulses = pulses,
        castPoint = ability:GetCastPoint(), interval = duration / pulses,
        duration = duration, maxRadius = base + (pulses - 1) * increment,
        pulseDamage = ability:GetSpecialValueInt('epicenter_damage'),
    }
end

function AbilityContext.EstimateEpicenterPulses(bot, target, profile)
    if not profile then return 0 end
    local here = bot:GetLocation()
    local hull = target:GetBoundingRadius()
    local hits = 0
    for pulse = 1, profile.pulses do
        local delay = profile.castPoint + pulse * profile.interval
        local location = Fu.GetCorrectLoc(target, delay)
        local radius = profile.baseRadius + (pulse - 1) * profile.increment + hull
        if location and Fu.GetLocationToLocationDistance(here, location) <= radius then
            hits = hits + 1
        end
    end
    return hits
end

-- Native Field grants separate attack-speed and evasion auras. The base
-- thinker name is not the recipient buff; use actual unit effects.
function AbilityContext.HasMagneticField(unit)
    return unit ~= nil and not unit:IsNull()
        and (unit:HasModifier('modifier_arc_warden_magnetic_field_attack_speed')
            or unit:HasModifier('modifier_arc_warden_magnetic_field_evasion')
            or unit:HasModifier('modifier_arc_warden_magnetic_field'))
end

return AbilityContext
