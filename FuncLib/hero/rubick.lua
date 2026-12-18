--------------------------------------------------------------------
-- rubick.lua — Smart stolen spell usage for Rubick
--
-- Strategy: classify stolen spells by behavior flags and use
-- situationally rather than requiring per-hero logic for every
-- possible stolen spell.
--------------------------------------------------------------------
local X = {}
local bot = GetBot()

-- Hero-specific handlers (for spells that need special logic)
local Abaddon = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/abaddon')
local AbyssalUnderlord = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/abyssal_underlord')
local Alchemist = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/alchemist')
local AncientApparition = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/ancient_apparition')
local Antimage = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/antimage')
local ArcWarden = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/arc_warden')
local Axe = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/axe')
local Bane = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/bane')
local Batrider = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/batrider')
local Beastmaster = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/beastmaster')
local Bloodseeker = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/bloodseeker')
local BountyHunter = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/bounty_hunter')
local Brewmaster = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/brewmaster')
local Bristleback = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/bristleback')
local Broodmother = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/broodmother')
local Centaur = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/centaur')
local ChaosKnight = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/chaos_knight')
local Chen = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/chen')
local Clinkz = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/clinkz')
local CrystalMaiden = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/crystal_maiden')
local Clockwerk = require(GetScriptDirectory()..'/FuncLib/hero/rubick_hero/rattletrap')

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local botTarget = nil

-- Behavior flag constants (fallback if Valve doesn't define them)
if DOTA_ABILITY_BEHAVIOR_UNIT_TARGET == nil then DOTA_ABILITY_BEHAVIOR_UNIT_TARGET = 8 end
if DOTA_ABILITY_BEHAVIOR_NO_TARGET == nil then DOTA_ABILITY_BEHAVIOR_NO_TARGET = 4 end
if DOTA_ABILITY_BEHAVIOR_POINT == nil then DOTA_ABILITY_BEHAVIOR_POINT = 16 end
if DOTA_ABILITY_BEHAVIOR_AOE == nil then DOTA_ABILITY_BEHAVIOR_AOE = 32 end
if DOTA_UNIT_TARGET_HERO == nil then DOTA_UNIT_TARGET_HERO = 1 end
if DOTA_UNIT_TARGET_TEAM_FRIENDLY == nil then DOTA_UNIT_TARGET_TEAM_FRIENDLY = 1 end
if DOTA_UNIT_TARGET_TEAM_ENEMY == nil then DOTA_UNIT_TARGET_TEAM_ENEMY = 2 end
if DOTA_UNIT_TARGET_TEAM_BOTH == nil then DOTA_UNIT_TARGET_TEAM_BOTH = 3 end

--------------------------------------------------------------------
-- Main entry: try hero-specific handler first, then smart generic
--------------------------------------------------------------------
function X.ConsiderStolenSpell(ability)
    if bot._beastRoar or bot._beastRoarPending then
        local tactics=require(GetScriptDirectory()..'/FuncLib/systems/beastmaster_tactics')
        local charge=require(GetScriptDirectory()..'/FuncLib/systems/charged_release')
        local state=charge.State(bot,bot:GetAbilityByName('alchemist_unstable_concoction_throw'))
        if state and state.urgent then bot._beastRoar=nil;if charge.Try(bot,Fu)then return true end;return false end
        if tactics.Step(bot,Fu)then return true end
        if tactics.FollowAxes(bot,bot:GetAbilityByName('beastmaster_wild_axes'),Fu)then return true end
    end
    if ability:GetName()=='leshrac_diabolic_edict'then
        return require(GetScriptDirectory()..'/FuncLib/systems/edict_tactics').Try(bot,ability,Fu)
    end
    -- A stolen toggle has a shared on/off decision, including low-mana shutdown.
    if ability:GetName()=='leshrac_pulse_nova'then
        return require(GetScriptDirectory()..'/FuncLib/systems/pulse_policy').Try(bot,ability,Fu)
    end
    if ability:GetName() == 'rubick_empty1' or ability:GetName() == 'rubick_empty2'
        or not ability:IsFullyCastable()
    then return end

    botTarget = Fu.GetProperTarget(bot)
    local charge=require(GetScriptDirectory()..'/FuncLib/systems/charged_release')
    local state=charge.State(bot,bot:GetAbilityByName('alchemist_unstable_concoction_throw'))
    if state and state.urgent then
        if charge.Try(bot,Fu)then return true end
        return false -- No ordinary stolen cast may consume the last release window.
    end

    -- A declined actual Roar must not fall through to a generic disable.
    if ability:GetName()=='beastmaster_primal_roar'then
        return Beastmaster.ConsiderStolenSpell(ability)
    end

    -- The release button is not an ordinary no-target nuke. A declined Ice
    -- Blast must not fall through to a generic present-position cast.
    if ability:GetName()=='ancient_apparition_ice_blast'
     or ability:GetName()=='ancient_apparition_ice_blast_release'
     or ability:GetName()=='ancient_apparition_cold_feet'then
        local before=bot._ohaAbilityOrderSerial or 0
        AncientApparition.ConsiderStolenSpell(ability)
        return (bot._ohaAbilityOrderSerial or 0)~=before
    end

    -- The actual stolen Gate keeps the shared two-end decision; no generic bypass.
    if ability:GetName()=='abyssal_underlord_dark_portal'then
        local before=bot._ohaAbilityOrderSerial or 0
        AbyssalUnderlord.ConsiderStolenSpell(ability)
        return (bot._ohaAbilityOrderSerial or 0)~=before
    end

    -- A declined team-speed ultimate must not become a generic self cast.
    if ability:GetName()=='centaur_stampede'then
        local before=bot._ohaAbilityOrderSerial or 0
        Centaur.ConsiderStolenSpell(ability)
        return (bot._ohaAbilityOrderSerial or 0)~=before
    end

    -- Try hero-specific handlers (these know exact spell mechanics)
    local serial=bot._ohaAbilityOrderSerial or 0
    for _,handler in ipairs({Abaddon,AbyssalUnderlord,Alchemist,AncientApparition,Antimage,ArcWarden,Axe,Bane,Batrider,Beastmaster,Bloodseeker,BountyHunter,Brewmaster,Bristleback,Broodmother,Centaur,ChaosKnight,Chen,Clinkz,CrystalMaiden,Clockwerk})do
        handler.ConsiderStolenSpell(ability)
        if (bot._ohaAbilityOrderSerial or 0)~=serial then return true end
    end

    -- Smart generic usage based on ability classification
    local props = X.ClassifyAbility(ability)
    local castDesire, castTarget = X.SmartCast(ability, props)
    if castDesire > 0 then return X.Dispatch(ability,props,castTarget) end
    return false
end

local function IsEntity(t)
    if t==nil then return false end
    local ok,valid=pcall(function()return type(t.IsNull)=='function'and not t:IsNull()and t:IsAlive()end)
    return ok and valid
end
function X.OrderKind(props,target)
    if IsEntity(target)and props.isUnitTarget then return 'entity' end
    if target~=nil and props.isPointTarget then
        local ok,valid=pcall(function()return type(target.x)=='number'and type(target.y)=='number'end)
        if ok and valid then return 'point' end
    end
    if target==nil and props.isNoTarget then return 'none' end
    return nil
end
function X.Dispatch(ability,props,target)
    local kind=X.OrderKind(props,target)
    if not kind then return false end
    if props.name=='mirana_leap'and kind=='none'then
        local serial=bot._ohaAbilityOrderSerial or 0
        bot:Action_UseAbility(ability)
        return (bot._ohaAbilityOrderSerial or 0)~=serial
    end
    Fu.SetQueuePtToINT(bot,true)
    local serial=bot._ohaAbilityOrderSerial or 0
    if kind=='entity'then bot:ActionQueue_UseAbilityOnEntity(ability,target)
    elseif kind=='point'then bot:ActionQueue_UseAbilityOnLocation(ability,target)
    else bot:ActionQueue_UseAbility(ability)end
    return (bot._ohaAbilityOrderSerial or 0)~=serial
end

--------------------------------------------------------------------
-- Classify ability by its behavior flags
--------------------------------------------------------------------
function X.ClassifyAbility(ability)
    local behavior = ability:GetBehavior()
    local targetTeam = ability:GetTargetTeam()
    local targetType = ability:GetTargetType()

    return {
        name         = ability:GetName(),
        castRange    = ability:GetCastRange(),
        manaCost     = ability:GetManaCost(),
        damage       = ability:GetAbilityDamage(),
        aoeRadius    = ability:GetAOERadius() or 0,
        isUltimate   = ability:IsUltimate(),

        -- Targeting
        isNoTarget   = bit.band(DOTA_ABILITY_BEHAVIOR_NO_TARGET, behavior) ~= 0,
        isUnitTarget = bit.band(DOTA_ABILITY_BEHAVIOR_UNIT_TARGET, behavior) ~= 0,
        isPointTarget= bit.band(DOTA_ABILITY_BEHAVIOR_POINT, behavior) ~= 0,
        isAOE        = bit.band(DOTA_ABILITY_BEHAVIOR_AOE, behavior) ~= 0,

        -- Team
        targetsEnemy = bit.band(DOTA_UNIT_TARGET_TEAM_ENEMY, targetTeam) ~= 0,
        targetsAlly  = bit.band(DOTA_UNIT_TARGET_TEAM_FRIENDLY, targetTeam) ~= 0,
        targetsHero  = bit.band(DOTA_UNIT_TARGET_HERO, targetType) ~= 0,
    }
end

--------------------------------------------------------------------
-- Smart cast: decide when/where/whom based on classification
--------------------------------------------------------------------
local targeted={bounty_hunter_track='Track',dragon_knight_dragon_tail='Disable',chaos_knight_chaos_bolt='Disable',chaos_knight_reality_rift='Rift'}
function X.SmartCast(ability, props)
    if props.name=='silencer_global_silence'then
        local use=require(GetScriptDirectory()..'/FuncLib/systems/silencer_tactics').Decide(bot,ability,Fu)
        return use and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_NONE
    end
    if props.name=='windrunner_shackleshot'then
        local target=require(GetScriptDirectory()..'/FuncLib/systems/shackle_tactics').Target(bot,ability,Fu)
        if target then return BOT_ACTION_DESIRE_HIGH,target end
        return BOT_ACTION_DESIRE_NONE
    end
    if props.name=='ogre_magi_bloodlust'then
        local t=require(GetScriptDirectory()..'/FuncLib/systems/ogre_tactics').BuffTarget(bot,ability,Fu)
        if t then return BOT_ACTION_DESIRE_HIGH,t end
        return BOT_ACTION_DESIRE_NONE
    end
    if props.name=='dragon_knight_breathe_fire'or props.name=='dragon_knight_fireball'then
        local t=Fu.GetProperTarget(bot)
        if(Fu.IsInTeamFight(bot,1200)or Fu.IsGoingOnSomeone(bot)or Fu.IsRetreating(bot))
            and Fu.IsValidHero(t)and Fu.CanCastOnNonMagicImmune(t)and not t:IsIllusion()
            and GetUnitToUnitDistance(bot,t)<=ability:GetCastRange()then
            local point=require(GetScriptDirectory()..'/FuncLib/systems/ground_timing').Refine(bot,ability,t:GetLocation(),t)
            return BOT_ACTION_DESIRE_HIGH,point
        end
        return BOT_ACTION_DESIRE_NONE
    end
    if props.name=='bane_nightmare'then
        local t=require(GetScriptDirectory()..'/FuncLib/systems/nightmare_policy').Target(bot,ability,Fu)
        if t then return BOT_ACTION_DESIRE_HIGH,t end
        return BOT_ACTION_DESIRE_NONE
    end
    if targeted[props.name]then
        local t=require(GetScriptDirectory()..'/FuncLib/systems/targeted_tactics')[targeted[props.name]](bot,ability,Fu)
        if t then return BOT_ACTION_DESIRE_HIGH,t end
        return BOT_ACTION_DESIRE_NONE
    end
    if props.name=='alchemist_unstable_concoction_throw'then
        local target=require(GetScriptDirectory()..'/FuncLib/systems/charged_release').Choose(bot,ability,Fu)
        if target then return BOT_ACTION_DESIRE_HIGH,target end
        return BOT_ACTION_DESIRE_NONE
    end
    if props.name=='alchemist_unstable_concoction'then
        return BOT_ACTION_DESIRE_NONE -- The exact hero handler already evaluated whether to begin.
    end
    if props.name=='mirana_arrow'or props.name=='mirana_leap'or props.name=='mirana_invis'then
        local kit=require(GetScriptDirectory()..'/FuncLib/systems/mirana_tactics')
        local enemies=bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{}
        local allies=bot:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{}
        if props.name=='mirana_arrow'then
            local point=kit.Arrow(bot,ability,Fu,Fu.GetProperTarget(bot),GetUnitList(UNIT_LIST_ENEMY_HEROES))
            if point then return BOT_ACTION_DESIRE_HIGH,point end
        elseif props.name=='mirana_leap'then
            if kit.Leap(bot,ability,Fu,Fu.GetProperTarget(bot),enemies,allies)then return BOT_ACTION_DESIRE_HIGH,nil end
        else
            local team={};for i=1,#GetTeamPlayers(bot:GetTeam())do local u=GetTeamMember(i);if u then team[#team+1]=u end end
            if kit.Moonlight(bot,ability,Fu,team)then return BOT_ACTION_DESIRE_HIGH,nil end
        end
        return BOT_ACTION_DESIRE_NONE
    end
    if props.name=='riki_blink_strike'or props.name=='riki_tricks_of_the_trade'then
        local move=require(GetScriptDirectory()..'/FuncLib/systems/riki_reposition')
        if not move.Ready(bot,ability)then return BOT_ACTION_DESIRE_NONE end
        local enemies=bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{}
        local allies=bot:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{}
        if props.name=='riki_blink_strike'then
            local escape=move.BlinkEscape(bot,ability,Fu,enemies,allies)
            if escape then return BOT_ACTION_DESIRE_HIGH,escape end
        else
            local host=move.TricksAlly(bot,ability,Fu,Fu.GetProperTarget(bot),enemies,allies)
            if host then return BOT_ACTION_DESIRE_HIGH,host end
        end
    end
    if props.name=='riki_smoke_screen' then
        local point=require(GetScriptDirectory()..'/FuncLib/systems/riki_smoke').Choose(bot,ability,Fu,Fu.GetProperTarget(bot),
            bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{},bot:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{})
        if point then return BOT_ACTION_DESIRE_HIGH,point end
        return BOT_ACTION_DESIRE_NONE
    end

    local nCastRange = props.castRange + 200
    local nRadius = props.aoeRadius > 0 and props.aoeRadius or 300
    local enemies = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE) or {}
    local allies = bot:GetNearbyHeroes(1200, false, BOT_MODE_NONE) or {}
    local botHP = Fu.GetHP(bot)
    local isTeamFight = Fu.IsInTeamFight(bot, 1200)
    local isEngaging = Fu.IsGoingOnSomeone(bot)
    local isRetreating = Fu.IsRetreating(bot)

    -- Scepter Freezing Field remains active while other spells are legal.
    -- Its exposed Stop button is a release action, not a fresh teamfight R.
    -- End it only for an actual low-health retreat, to regain movement speed.
    if props.name=='crystal_maiden_freezing_field_stop' then
        if isRetreating and botHP<0.3 and bot:WasRecentlyDamagedByAnyHero(2.0) then
            return BOT_ACTION_DESIRE_HIGH,nil
        end
        return BOT_ACTION_DESIRE_NONE
    end

    -- The same local save rule applies when this exact capability is stolen/copied.
    if props.name=='dazzle_shallow_grave' then
        local Grave=require(GetScriptDirectory()..'/FuncLib/systems/projectile_save')
        local candidates={bot};for _,ally in pairs(allies)do if ally~=bot then candidates[#candidates+1]=ally end end
        local target=Grave.Find(bot,ability,candidates,props.castRange,Fu)
        if target then return BOT_ACTION_DESIRE_HIGH,target end
        for _,ally in ipairs(candidates)do
            if Fu.IsValidHero(ally)and ally:GetTeam()==bot:GetTeam()and Fu.IsInRange(bot,ally,nCastRange)
             and Grave.CanGrave(ally,ability:GetCastPoint())and Fu.GetHP(ally)<.3
             and ally:WasRecentlyDamagedByAnyHero(2)then return BOT_ACTION_DESIRE_HIGH,ally end
        end
        return BOT_ACTION_DESIRE_NONE
    end

    if props.name=='dazzle_shadow_wave' then
        local target=require(GetScriptDirectory()..'/FuncLib/systems/shadow_wave_choice').Choose(bot,ability,Fu,allies,enemies,botTarget)
        if target then return BOT_ACTION_DESIRE_HIGH,target end
    end

    if props.name=='dazzle_nothl_projection' and require(GetScriptDirectory()..'/FuncLib/systems/projection_safety').Risk(bot,bot,Fu,false) then
        return BOT_ACTION_DESIRE_NONE
    end
    -- The shared actual-body evaluator owns emergency return; generic buff casting
    -- must not consume End merely because an enemy is nearby.
    if props.name=='dazzle_nothl_projection_end' then return BOT_ACTION_DESIRE_NONE end

    -- A stolen ordinary Ice Wall is a facing-dependent segment as on its original caster.
    if props.name=='invoker_ice_wall'and props.isNoTarget and not props.isPointTarget then
        local Form=require(GetScriptDirectory()..'/FuncLib/systems/unit_cast_form')
        local function Covered(enemy)
            return Fu.IsValidHero(enemy)and enemy:CanBeSeen()
                and Fu.CanCastOnNonMagicImmune(enemy)and not Fu.IsSuspiciousIllusion(enemy)
                and Form.IceWallCovers(bot,ability,enemy:GetLocation())
        end
        local covered=0;for _,enemy in ipairs(enemies)do if Covered(enemy)then covered=covered+1 end end
        if isTeamFight and covered>=2 then return BOT_ACTION_DESIRE_HIGH,nil end
        if isEngaging and Covered(botTarget)then return BOT_ACTION_DESIRE_MODERATE,nil end
        if isRetreating and botHP<.5 and covered>=1 then return BOT_ACTION_DESIRE_HIGH,nil end
        return BOT_ACTION_DESIRE_NONE
    end

    -- Alacrity is an attack buff, not an emergency heal for the lowest-health ally.
    if props.name=='invoker_alacrity'and props.isUnitTarget and props.targetsAlly then
        if isRetreating then return BOT_ACTION_DESIRE_NONE end
        local recipient=require(GetScriptDirectory()..'/FuncLib/systems/attack_buff_value').AlacrityTarget(
            bot,ability,Fu,Fu.IsDoingRoshan(bot)or Fu.IsDoingTormentor(bot))
        if recipient then return BOT_ACTION_DESIRE_MODERATE,recipient end
        return BOT_ACTION_DESIRE_NONE
    end

    -- ULTIMATE SPELLS: save for team fights or high-value situations
    if props.isUltimate then
        return X.ConsiderUltimate(ability, props, enemies, allies, nCastRange, nRadius, isTeamFight)
    end

    -- ENEMY-TARGETING SPELLS
    if props.targetsEnemy or (not props.targetsAlly and not props.isNoTarget) then

        -- Priority 1: Interrupt channeling enemies
        for _, enemy in pairs(enemies) do
            if Fu.IsValidHero(enemy) and enemy:IsChanneling()
            and Fu.IsInRange(bot, enemy, nCastRange) and not enemy:IsMagicImmune() then
                if props.isUnitTarget then
                    return BOT_ACTION_DESIRE_HIGH, enemy
                elseif props.isPointTarget then
                    return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
                elseif props.isNoTarget and Fu.IsInRange(bot, enemy, nRadius) then
                    return BOT_ACTION_DESIRE_HIGH, nil
                end
            end
        end

        -- Priority 2: Interrupt TP
        local tpTarget = Fu.GetTPTarget(bot, nCastRange)
        if tpTarget and not tpTarget:IsMagicImmune() then
            if props.isUnitTarget then
                return BOT_ACTION_DESIRE_HIGH, tpTarget
            elseif props.isPointTarget then
                return BOT_ACTION_DESIRE_HIGH, tpTarget:GetLocation()
            end
        end

        -- Priority 3: Kill potential (spell can finish off a low HP enemy)
        if props.damage > 0 then
            for _, enemy in pairs(enemies) do
                if Fu.IsValidHero(enemy) and Fu.IsInRange(bot, enemy, nCastRange)
                and not enemy:IsMagicImmune()
                and enemy:GetHealth() < props.damage * 0.8 then
                    if props.isUnitTarget then
                        return BOT_ACTION_DESIRE_HIGH, enemy
                    elseif props.isPointTarget then
                        return BOT_ACTION_DESIRE_HIGH, enemy:GetExtrapolatedLocation(0.3)
                    end
                end
            end
        end

        -- Priority 4: Team fight usage
        if isTeamFight and #enemies >= 2 then
            if props.isUnitTarget and props.isAOE then
                local best,count=nil,1
                for _,enemy in ipairs(enemies)do
                    if Fu.IsValidHero(enemy)and Fu.IsInRange(bot,enemy,nCastRange)
                     and not enemy:IsMagicImmune()and Fu.CanBeAttacked(enemy)then
                        local hits=0
                        for _,other in ipairs(enemies)do
                            if Fu.IsValidHero(other)and GetUnitToUnitDistance(enemy,other)<=nRadius then hits=hits+1 end
                        end
                        if hits>count then best,count=enemy,hits end
                    end
                end
                if best then return BOT_ACTION_DESIRE_HIGH,best end
            end
            if props.isPointTarget then
                local aoe = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
                if aoe.count >= 2 then
                    return BOT_ACTION_DESIRE_HIGH, aoe.targetloc
                end
            end
            if props.isNoTarget and #enemies >= 2 then
                return BOT_ACTION_DESIRE_HIGH, nil
            end
        end

        -- Priority 5: Engaging a target
        if isEngaging and Fu.IsValidHero(botTarget) and Fu.IsInRange(bot, botTarget, nCastRange)
        and Fu.CanBeAttacked(botTarget) and not botTarget:IsMagicImmune() then
            if props.isUnitTarget then
                return BOT_ACTION_DESIRE_MODERATE, botTarget
            elseif props.isPointTarget then
                return BOT_ACTION_DESIRE_MODERATE, botTarget:GetExtrapolatedLocation(0.3)
            elseif props.isNoTarget then
                return BOT_ACTION_DESIRE_MODERATE, nil
            end
        end

        -- Priority 6: Retreating — use for self-defense
        if isRetreating and #enemies >= 1 and botHP < 0.5 then
            local closest = enemies[1]
            if Fu.IsValidHero(closest) and Fu.IsInRange(bot, closest, nCastRange) then
                if props.isUnitTarget then
                    return BOT_ACTION_DESIRE_HIGH, closest
                elseif props.isPointTarget then
                    return BOT_ACTION_DESIRE_HIGH, closest:GetLocation()
                elseif props.isNoTarget then
                    return BOT_ACTION_DESIRE_HIGH, nil
                end
            end
        end
    end

    -- ALLY-TARGETING SPELLS (heals, buffs, shields, saves)
    if props.targetsAlly and props.isUnitTarget then
        -- Save: ally being focused and low HP
        for _, ally in pairs(allies) do
            if Fu.IsValidHero(ally) and ally ~= bot
            and Fu.IsInRange(bot, ally, nCastRange) then
                local allyHP = Fu.GetHP(ally)

                -- Ally about to die
                if allyHP < 0.3 and ally:WasRecentlyDamagedByAnyHero(2.0) then
                    return BOT_ACTION_DESIRE_HIGH, ally
                end

                -- Ally in fight and hurt
                if allyHP < 0.5 and isTeamFight then
                    return BOT_ACTION_DESIRE_MODERATE, ally
                end
            end
        end

        -- Self-cast if we're the one in danger
        if botHP < 0.35 and bot:WasRecentlyDamagedByAnyHero(2.0) then
            return BOT_ACTION_DESIRE_HIGH, bot
        end
    end

    -- NO-TARGET ALLY SPELLS (auras, team buffs)
    if props.isNoTarget and props.targetsAlly and isTeamFight then
        return BOT_ACTION_DESIRE_MODERATE, nil
    end

    return BOT_ACTION_DESIRE_NONE
end

--------------------------------------------------------------------
-- Ultimate handling: more conservative, save for high-value usage
--------------------------------------------------------------------
function X.ConsiderUltimate(ability, props, enemies, allies, nCastRange, nRadius, isTeamFight)
    -- Only use ultimates in team fights or for guaranteed kills
    if not isTeamFight and #enemies < 2 then
        -- Exception: kill potential on a lone enemy
        if props.damage > 0 and Fu.IsValidHero(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and botTarget:GetHealth() < props.damage * 0.8
        and (not botTarget:IsMagicImmune()or props.name=='spirit_breaker_nether_strike'and Fu.CanCastOnMagicImmune(botTarget)) then
            if props.isUnitTarget then
                return BOT_ACTION_DESIRE_HIGH, botTarget
            elseif props.isPointTarget then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(0.3)
            end
        end
        return BOT_ACTION_DESIRE_NONE
    end

    -- Team fight: validate we have advantage before committing
    if not Fu.IsSafeToUseUltimate(bot, bot:GetLocation(), 1200) then
        return BOT_ACTION_DESIRE_NONE
    end

    -- AoE ultimates: use FindAoELocation
    if props.isPointTarget then
        local aoe = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if aoe.count >= 2 then
            return BOT_ACTION_DESIRE_HIGH, aoe.targetloc
        end
    end

    -- Single-target ultimates on highest-threat enemy
    if props.isUnitTarget then
        local bestTarget = nil
        local bestHP = 1
        for _, enemy in pairs(enemies) do
            if Fu.IsValidHero(enemy) and Fu.IsInRange(bot, enemy, nCastRange)
            and (not enemy:IsMagicImmune()or props.name=='spirit_breaker_nether_strike'and Fu.CanCastOnMagicImmune(enemy)) and Fu.CanBeAttacked(enemy)
            and Fu.GetHP(enemy) < bestHP then
                bestHP = Fu.GetHP(enemy)
                bestTarget = enemy
            end
        end
        if bestTarget then
            return BOT_ACTION_DESIRE_HIGH, bestTarget
        end
    end

    -- No-target ultimates in team fights with 2+ enemies
    if props.isNoTarget and #enemies >= 2 then
        return BOT_ACTION_DESIRE_HIGH, nil
    end

    return BOT_ACTION_DESIRE_NONE
end

--------------------------------------------------------------------
-- Utility
--------------------------------------------------------------------
function X.CanCastAbilityROnTarget(nTarget)
    if Fu.CanCastOnTargetAdvanced(nTarget)
        and not nTarget:HasModifier("modifier_arc_warden_tempest_double")
    then
        return Fu.CanCastOnNonMagicImmune(nTarget)
    end
    return false
end

return X
