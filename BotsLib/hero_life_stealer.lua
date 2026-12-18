local X = {}
local bot = GetBot()

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local SpellBlock = require(GetScriptDirectory()..'/FuncLib/systems/spell_block')
local AbilityCtx = require(GetScriptDirectory()..'/FuncLib/systems/ability_context')
local Minion = require( GetScriptDirectory()..'/FuncLib/hero/minion' )
local sTalentList = Fu.Skill.GetTalentList( bot )
local sAbilityList = Fu.Skill.GetAbilityList( bot )
local sRole = Fu.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {10, 0},
						['t15'] = {10, 0},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{2,3,1,3,3,6,3,2,2,2,1,6,1,1,6},--pos1
						-- {2,3,3,3,6,3,2,2,2,6,6},--pos1
}

local nAbilityBuildList = Fu.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRandom = RandomInt(1, 2) == 1 and "item_radiance" or "item_desolator"

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_quelling_blade",

    "item_orb_of_corrosion",
	"item_magic_wand",
    "item_double_gauntlets",
    "item_phase_boots",
    "item_armlet",
    sRandom,--
    "item_aghanims_shard",
    "item_assault",--
    "item_basher",
    "item_nullifier",--
    "item_monkey_king_bar",--
    "item_travel_boots",
    "item_abyssal_blade",--
    "item_moon_shard",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
	'item_priest_outfit',
	"item_hand_of_midas",
	"item_mekansm",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
    "item_basher",
    "item_monkey_king_bar",--
	"item_assault",--
	"item_heavens_halberd",--
	"item_aghanims_shard",
    "item_abyssal_blade",--
	"item_ultimate_scepter",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
	'item_priest_outfit',
	"item_hand_of_midas",
	"item_mekansm",
	"item_glimmer_cape",--
	"item_pipe",--
    "item_basher",
    "item_monkey_king_bar",--
	"item_assault",--
	"item_heavens_halberd",--
	"item_aghanims_shard",
    "item_abyssal_blade",--
	"item_ultimate_scepter",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

local botTarget, infestTarget, infestTargetType
local nAllyHeroes, nEnemyHeroes

function X.MinionThink(hMinionUnit)
    -- Infest suspends the native hero callbacks; its host is not an eligible
    -- Bot action actor. The existing Fret server controller owns only this
    -- actual occupation, so never race it with rejected Minion orders.
    if bot:HasModifier('modifier_life_stealer_infest') then return end
    Minion.MinionThink(hMinionUnit)
end

local Rage          = SafeAbility(bot:GetAbilityByName('life_stealer_rage'), 'life_stealer_rage', 'life_stealer')
-- local Feast         = bot:GetAbilityByName('life_stealer_feast')
-- local GhoulFrenzy   = bot:GetAbilityByName('life_stealer_ghoul_frenzy')
local OpenWounds    = SafeAbility(bot:GetAbilityByName('life_stealer_open_wounds'), 'life_stealer_open_wounds', 'life_stealer')
local Infest        = SafeAbility(bot:GetAbilityByName('life_stealer_infest'), 'life_stealer_infest', 'life_stealer')
local Consume       = SafeAbility(bot:GetAbilityByName('life_stealer_consume'), 'life_stealer_consume', 'life_stealer')
local Control       = SafeAbility(bot:GetAbilityByName('life_stealer_control'), 'life_stealer_control', 'life_stealer')


local RageDesire
local OpenWoundsDesire, OpenWoundsTarget
local InfestDesire, InfestTarget, InfestAction
local ConsumeDesire

local bAttacking = false
local botHP, botMaxMana, botManaRegen

local bGoingOnSomeone
local bRetreating
function X.SkillsComplement()
    -- Re-fetch ability handles each tick for safety
    Rage       = SafeAbility(bot:GetAbilityByName('life_stealer_rage'), 'life_stealer_rage', 'life_stealer')
    OpenWounds = SafeAbility(bot:GetAbilityByName('life_stealer_open_wounds'), 'life_stealer_open_wounds', 'life_stealer')
    Infest     = SafeAbility(bot:GetAbilityByName('life_stealer_infest'), 'life_stealer_infest', 'life_stealer')
    Consume    = SafeAbility(bot:GetAbilityByName('life_stealer_consume'), 'life_stealer_consume', 'life_stealer')

    -- Copied-kit self-defense stays inside its original accepted-order context.
    if bot._copiedHeroActiveCall=='npc_dota_hero_life_stealer'and require(GetScriptDirectory()..'/FuncLib/systems/survival_spells').TryProjectileRage(bot,Fu)then return end

    bAttacking = Fu.IsAttacking(bot)
    botHP = Fu.GetHP(bot)
	botMaxMana = bot:GetMaxMana()
    botManaRegen = bot:GetManaRegen()
    botTarget = Fu.GetProperTarget(bot)
    nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    bGoingOnSomeone = Fu.IsGoingOnSomeone(bot)
    bRetreating = Fu.IsRetreating(bot)
    ConsumeDesire = X.ConsiderConsume()
    if ConsumeDesire > 0 then
        bot:Action_UseAbility(Consume)
        return
    end

    if not bot:HasModifier('modifier_life_stealer_infest') then
        if Fu.CanNotUseAbility(bot) then return end

	bGoingOnSomeone = Fu.IsGoingOnSomeone(bot)
	bRetreating = Fu.IsRetreating(bot)
    end

    InfestDesire, InfestTarget, InfestAction = X.ConsiderInfest()
    if InfestDesire > 0 then
        if InfestAction=='probe' then
            SpellBlock.Observe(bot,InfestTarget,OpenWounds,DotaTime())
            bot:Action_UseAbilityOnEntity(OpenWounds,InfestTarget)
            return
        end
        bot._safeInfest={at=DotaTime(),host=InfestTarget,offensive=InfestTarget:IsHero()and InfestTarget:GetTeam()~=bot:GetTeam()}
        bot:Action_UseAbilityOnEntity(Infest, InfestTarget)
        return
    end
    if bot:HasModifier('modifier_life_stealer_infest') then return end

    RageDesire = X.ConsiderRage()
    if RageDesire > 0 then
        Fu.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbility(Rage)
        return
    end

    OpenWoundsDesire, OpenWoundsTarget = X.ConsiderOpenWounds()
    if OpenWoundsDesire > 0 then
        SpellBlock.Observe(bot,OpenWoundsTarget,OpenWounds,DotaTime())
        Fu.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(OpenWounds, OpenWoundsTarget)
        return
    end
end

function X.ConsiderRage()
    if not Fu.CanCastAbility(Rage)
    or bot:HasModifier('modifier_life_stealer_infest')
    or bot:IsMagicImmune()
    or bot:IsInvulnerable()
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if require(GetScriptDirectory()..'/FuncLib/systems/survival_spells').ProjectileRageThreat(bot,Fu)then
        return BOT_ACTION_DESIRE_HIGH
    end

    local nInRangeEnemy = Fu.GetEnemiesNearLoc(bot:GetLocation(), 1200)

    if #nInRangeEnemy > 0 then
        -- Spell/projectile dodge: only use Rage if recently damaged (don't burn it at full HP)
        if bot:WasRecentlyDamagedByAnyHero(3.0) and not Fu.IsRealInvisible(bot) then
            if Fu.IsNotAttackProjectileIncoming(bot, 350)
            or Fu.IsWillBeCastUnitTargetSpell(bot, 500)
            or Fu.IsWillBeCastPointSpell(bot, 500)
            then
                if (bGoingOnSomeone and Fu.IsValidTarget(botTarget) and not Fu.IsInRange(bot, botTarget, bot:GetAttackRange()))
                or (bRetreating and botHP < 0.55) then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            -- Stun-specific projectile dodge (higher priority)
            if Fu.IsStunProjectileIncoming and Fu.IsStunProjectileIncoming(bot, 550) then
                return BOT_ACTION_DESIRE_HIGH
            end
        end

        if (bGoingOnSomeone or (bRetreating and not Fu.IsRealInvisible(bot))) then
            -- Rooted: use Rage only if target is out of attack range (going) or retreating
            if bot:IsRooted() then
                if bRetreating then
                    return BOT_ACTION_DESIRE_HIGH
                elseif bGoingOnSomeone and Fu.IsValidTarget(botTarget)
                and not Fu.IsInRange(bot, botTarget, bot:GetAttackRange()) then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            nInRangeEnemy = Fu.GetEnemiesNearLoc(bot:GetLocation(), 600)
            if bot:IsSilenced()
            and #nInRangeEnemy >= 2
            and bGoingOnSomeone
            and not bot:HasModifier('modifier_item_mask_of_madness_berserk')
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            local nInRangeAlly = Fu.GetAlliesNearLoc(bot:GetLocation(), 1200)
            if #nInRangeEnemy >= #nInRangeAlly
            and botHP < 0.6
            and Fu.IsValidHero(nInRangeEnemy[1])
            and (Fu.IsChasingTarget(nInRangeEnemy[1], bot) or nInRangeEnemy[1]:GetAttackTarget() == bot)
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            -- FIX: #table is always truthy in Lua (returns a number). Use > 0 explicitly.
            if #nInRangeEnemy >= 3 and Fu.IsInTeamFight(bot, 1200)
            and #Fu.GetHeroesTargetingUnit(nInRangeEnemy, bot) > 0
            and not Fu.IsRealInvisible(bot) then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if bot:HasModifier('modifier_jakiro_macropyre_burn')
    or bot:HasModifier('modifier_lich_chainfrost_slow')
    or bot:HasModifier('modifier_crystal_maiden_freezing_field_slow')
    or bot:HasModifier('modifier_puck_coiled')
    or bot:HasModifier('modifier_skywrath_mystic_flare_aura_effect')
    or bot:HasModifier('modifier_snapfire_magma_burn_slow')
    or bot:HasModifier('modifier_sand_king_epicenter_slow')
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderOpenWounds()
    if not Fu.CanCastAbility(OpenWounds)
    or bot:HasModifier('modifier_life_stealer_infest')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

	local nCastRange = Fu.GetProperCastRange(false, bot, OpenWounds:GetCastRange())
    local nManaCost = OpenWounds:GetManaCost()
    local fManaAfter = Fu.GetManaAfter(nManaCost)
    local fManaThreshold1 = Fu.GetManaThreshold(bot, nManaCost, {Rage, Infest})

	if bGoingOnSomeone then
        if  Fu.IsValidTarget(botTarget)
        and Fu.CanBeAttacked(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            if Fu.IsChasingTarget(bot, botTarget)
            or (#Fu.GetHeroesTargetingUnit(nAllyHeroes, botTarget) >= 2 and Fu.GetHP(botTarget) > 0.2)
            then
                if fManaAfter > fManaThreshold1 then
                    return BOT_ACTION_DESIRE_HIGH, botTarget
                end
            end
        end
	end

    if bRetreating and not Fu.IsRealInvisible(bot) then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.IsInRange(bot, enemy, nCastRange)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and Fu.CanCastOnTargetAdvanced(enemy)
            and bot:WasRecentlyDamagedByHero(enemy, 3.0)
            and Fu.IsChasingTarget(enemy, bot)
            and not Fu.IsDisabled(enemy)
            and not enemy:IsDisarmed()
            then
                if Fu.IsChasingTarget(enemy, bot) or #nEnemyHeroes > #nAllyHeroes and botHP < 0.5 then
                    return BOT_ACTION_DESIRE_HIGH, enemy
                end
            end
        end
    end

	if (Fu.IsPushing(bot) or Fu.IsDefending(bot) or Fu.IsFarming(bot)) and botHP < 0.5 and (fManaAfter > fManaThreshold1 or botHP < 0.2) and bAttacking then
		if Fu.IsValid(botTarget)
        and Fu.CanBeAttacked(botTarget)
        and botTarget:IsCreep()
        and Fu.GetHP(botTarget) >= 0.75
        and not Fu.CanKillTarget(botTarget, bot:GetAttackDamage() * 4, DAMAGE_TYPE_PHYSICAL)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
	end

	if Fu.IsDoingRoshan(bot) then
        if  Fu.IsRoshan(botTarget)
        and Fu.CanBeAttacked(botTarget)
        and Fu.CanCastOnTargetAdvanced(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and Fu.GetHP(botTarget) > 0.2
        and bAttacking
        and botHP < 0.5
        and (fManaAfter > fManaThreshold1 or botHP < 0.2)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
	end

	if Fu.IsDoingTormentor(bot) then
        if Fu.IsTormentor(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and bAttacking
        and botHP < 0.5
        and (fManaAfter > fManaThreshold1 or botHP < 0.2)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderInfest()
    if not Fu.CanCastAbility(Infest) or bot:HasModifier('modifier_life_stealer_infest') then return 0,nil end
    -- Offensive Scepter targets must already be within the current cast range.
    local bonus=bot.GetCastRangeBonus and math.max(0,bot:GetCastRangeBonus())or 0
    local range=Infest:GetCastRange()+bonus
    -- Scepter is a local combat action, never a new initiation/roaming task.
    if bot:HasScepter() and bGoingOnSomeone and Fu.IsValidHero(botTarget)
        and botTarget:GetTeam()~=bot:GetTeam()
        and botTarget:CanBeSeen() and not Fu.IsSuspiciousIllusion(botTarget)
        --7.42 Infest respects enemy debuff immunity and spell reflection.
        and not botTarget:IsMagicImmune()and not Fu.IsReflectingSpells(botTarget)
        and Fu.CanBeAttacked(botTarget)
        and Fu.IsInRange(bot,botTarget,range-15)
        and not botTarget:HasModifier('modifier_antimage_spell_shield')
        and not botTarget:HasModifier('modifier_antimage_counterspell')
        and not botTarget:HasModifier('modifier_brewmaster_earth_spell_immunity')
        and not botTarget:HasModifier('modifier_item_aeon_disk_buff')
        and not botTarget:HasModifier('modifier_mirror_shield')
        and not botTarget:IsInvulnerable() and not botTarget:HasModifier('modifier_life_stealer_infest_effect')
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe') then
        local allies=Fu.GetAlliesNearLoc(botTarget:GetLocation(),1000)
        local enemies=Fu.GetEnemiesNearLoc(botTarget:GetLocation(),1000)
        if #allies>=#enemies and (botHP<.65 or bot:IsDisarmed() or Fu.IsChasingTarget(bot,botTarget)) then
            if not SpellBlock.Active(botTarget)or SpellBlock.RecentProbe(bot,botTarget,DotaTime())then
                return BOT_ACTION_DESIRE_HIGH,botTarget
            end
            if OpenWounds and Fu.CanCastAbility(OpenWounds) and Fu.CanCastOnNonMagicImmune(botTarget)
                and not botTarget:HasModifier('modifier_item_lotus_orb_active')
                and Fu.IsInRange(bot,botTarget,OpenWounds:GetCastRange()+bonus-15)
                and bot:GetMana()-OpenWounds:GetManaCost()>=Infest:GetManaCost()then
                return BOT_ACTION_DESIRE_HIGH,botTarget,'probe'
            end
        end
    end
    if botHP > .42 or not bot:WasRecentlyDamagedByAnyHero(1.5) then return 0,nil end
    -- Preserve the original short safe-host approach while already retreating.
    -- An enemy-hero Infest never inherits this approach allowance.
    range=Fu.GetProperCastRange(false,bot,Infest:GetCastRange())+bonus
    local enemies={}
    for _,e in ipairs(nEnemyHeroes or{}) do
        if Fu.IsValidHero(e) and e:CanBeSeen() and not Fu.IsSuspiciousIllusion(e) then enemies[#enemies+1]=e end
    end
    local function Clearance(u)
        local d=1500
        for _,e in ipairs(enemies) do d=math.min(d,GetUnitToUnitDistance(u,e)) end
        return d
    end
    local current=Clearance(bot);local best,score
    local hosts={}
    for _,a in ipairs(nAllyHeroes or{}) do hosts[#hosts+1]=a end
    for _,a in ipairs(bot:GetNearbyLaneCreeps(math.min(1000,range),false) or{}) do hosts[#hosts+1]=a end
    for _,a in ipairs(bot:GetNearbyLaneCreeps(math.min(1000,range),true) or{}) do hosts[#hosts+1]=a end
    for _,a in ipairs(bot:GetNearbyNeutralCreeps(math.min(1000,range)) or{}) do hosts[#hosts+1]=a end
    for _,a in ipairs(hosts) do
        if a~=bot and Fu.IsValid(a) and(a:GetTeam()==bot:GetTeam()or not a:IsHero()and a:IsCreep())and not a:IsIllusion()
            and a:GetUnitName()~='npc_dota_roshan'and a:GetUnitName()~='npc_dota_miniboss'
            and not a:IsBuilding() and not a:IsInvulnerable() and not a:IsChanneling()
            and not a:HasModifier('modifier_life_stealer_infest_effect')
            and Fu.IsInRange(bot,a,range-15) and a:GetHealth()/math.max(1,a:GetMaxHealth())>.45
            and not Fu.IsMeepoClone(a) then
            local clear=Clearance(a)
            if clear>current+100 or botHP<.2 and clear>=current-30 then
                local value=clear+(a:IsHero() and 150 or 0)
                if not score or value>score then best,score=a,value end
            end
        end
    end
    if best then bot.infest_target=best:IsHero() and 'hero' or 'creep';return BOT_ACTION_DESIRE_HIGH,best end
    return 0,nil
end

function X.ConsiderConsume()
    if not bot:HasModifier('modifier_life_stealer_infest') then bot._safeInfest=nil;bot._infestTime=nil end
    Consume=SafeAbility(bot:GetAbilityByName('life_stealer_consume'), 'life_stealer_consume', 'life_stealer')
    if not Fu.CanCastAbility(Consume) then
        return BOT_ACTION_DESIRE_NONE
    end

    local escape=bot._safeInfest
    if escape and escape.offensive and bot:HasModifier('modifier_life_stealer_infest')then return 0 end
    if escape and bot:HasModifier('modifier_life_stealer_infest') then
        local age=DotaTime()-escape.at
        if age<1 then return 0 end
        local botHP=bot:OriginalGetHealth()/math.max(1,bot:OriginalGetMaxHealth())
        local nEnemyHeroes=Fu.GetEnemiesNearLoc(bot:GetLocation(),1600)
        local threats=0
        for _,e in ipairs(nEnemyHeroes or{}) do
            if Fu.IsValidHero(e) and e:CanBeSeen() and not Fu.IsSuspiciousIllusion(e)
                and GetUnitToUnitDistance(bot,e)<800 then threats=threats+1 end
        end
        local host=escape.host
        if (threats==0 and botHP>.65) or age>12 or not host or host:IsNull() or not host:IsAlive()
            or host:GetHealth()/math.max(1,host:GetMaxHealth())<.15 then
            return BOT_ACTION_DESIRE_HIGH
        end
        return 0
    elseif escape and DotaTime()-escape.at>2 then bot._safeInfest=nil end
    local nDamage = Infest:GetSpecialValueInt('damage')
	local nRadius = Infest:GetSpecialValueInt('radius')

    if not bRetreating then
        for _, enemy in pairs(nEnemyHeroes) do
            if Fu.IsValidHero(enemy)
            and Fu.CanBeAttacked(enemy)
            and Fu.IsInRange(bot, enemy, nRadius - 100)
            and Fu.CanCastOnNonMagicImmune(enemy)
            and not enemy:HasModifier('modifier_abaddon_borrowed_time')
            and not enemy:HasModifier('modifier_dazzle_shallow_grave')
            and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = Fu.GetAlliesNearLoc(enemy:GetLocation(), 1200)
                local nInRangeEnemy = Fu.GetEnemiesNearLoc(enemy:GetLocation(), 1200)
                if #nInRangeAlly >= #nInRangeEnemy then
                    if Fu.CanKillTarget(enemy, nDamage, DAMAGE_TYPE_MAGICAL) then
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end
            end
        end
    end

	if bGoingOnSomeone then
		if  Fu.IsValidHero(botTarget)
        and Fu.CanBeAttacked(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nRadius)
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		then
            if botHP > 0.8 then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

	if bRetreating then
        if #nEnemyHeroes == 0 and botHP > 0.9 then
            return BOT_ACTION_DESIRE_HIGH
        end
	end

    if botHP > 0.9 and #nAllyHeroes >= #nEnemyHeroes then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

return X