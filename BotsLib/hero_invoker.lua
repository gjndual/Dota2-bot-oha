local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
local X = {}
local bot = GetBot()

local Fu = require( GetScriptDirectory()..'/FuncLib/func_utils' )
local InvokerPlan=require(GetScriptDirectory()..'/FuncLib/systems/invoker_plan')
local AbilityCtx = require( GetScriptDirectory()..'/FuncLib/systems/ability_context' )
local Utils = require( GetScriptDirectory()..'/FuncLib/systems/utils' )
local Minion = require( GetScriptDirectory()..'/FuncLib/hero/minion' )
local sTalentList = Fu.Skill.GetTalentList( bot )
local sAbilityList = Fu.Skill.GetAbilityList( bot )
local sRole = Fu.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
{--冰雷
    ['t25'] = {10, 0},
    ['t20'] = {10, 0},
    ['t15'] = {10, 0},
    ['t10'] = {10, 0}},
{--冰火
    ['t25'] = {0, 10},
    ['t20'] = {0, 10},
    ['t15'] = {10, 0},
    ['t10'] = {10, 0}}}

local tAllAbilityBuildList = {
						{2,1,2,1,3,1,2,1,2,2,3,3,3,3,3,3,2,2,1,1,1,2,3,1}, --冰雷核
                        {3,1,3,1,2,3,3,1,1,3,2,3,2,3,2,2,2,2,1,1,1,3,2,1} --冰火核
                        -- {1,2,2,3,2,1,2,1,2,1,2,1,2,1,1,3,3,3,3,3,3},--冰雷辅助
}

local nAbilityBuildList = tAllAbilityBuildList[1]

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList[1] )

local sRoleItemsBuyList = { }

-- 冰雷核
sRoleItemsBuyList['pos_2'] = {
	"item_ranged_carry_outfit",
    "item_urn_of_shadows",
    "item_spirit_vessel",
    -- "item_witch_blade",
    "item_orchid",
    "item_sphere",--
    "item_black_king_bar",--6
	"item_dragon_lance",
	"item_hurricane_pike",--3
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_travel_boots",
    "item_bloodthorn",--5
    -- "item_devastator",--4
    "item_sheepstick",--2
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_travel_boots_2",--1
}

-- 冰火核
sRoleItemsBuyList['pos_2_qe'] = {
    "item_tango",
    "item_double_branches",

    "item_bracer",
    "item_magic_wand",
    "item_boots",
    "item_hand_of_midas",
    "item_power_treads",
    -- "item_cyclone", --瞎吹还喜欢走到吹起的点上，以后再改
    "item_orchid",
    "item_sphere",--
    "item_black_king_bar",--
    "item_travel_boots",
    "item_ultimate_scepter",
    "item_bloodthorn",--
	-- "item_hurricane_pike",--
    "item_sheepstick",--
    "item_aghanims_shard",
    -- "item_octarine_core",--
    "item_refresher",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
    -- "item_wind_waker",--
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_2']

sRoleItemsBuyList['pos_4'] = sRoleItemsBuyList['pos_2']

sRoleItemsBuyList['pos_5'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

if Utils['GameStates']['invoker'] == nil then
    if (sRole == 'pos_2' or sRole == 'pos_1') and RandomInt( 1, 9 ) >= 3 then
        Utils['GameStates']['invoker'] = { roleType = 'pos_2_qe' }
    else
        Utils['GameStates']['invoker'] = { roleType = 'pos_2' }
    end
end
-- Apply the selected style on the first initialization as well as reloads.
bot._r11InvokerStyle=Utils['GameStates']['invoker'].roleType
if bot._r11InvokerStyle=='pos_2_qe'then
    X['sBuyList']=sRoleItemsBuyList['pos_2_qe']
    nAbilityBuildList=tAllAbilityBuildList[2]
    nTalentBuildList=Fu.Skill.GetTalentBuild(tTalentTreeList[2])
end

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",

	"item_ultimate_scepter",
	"item_magic_wand",

	"item_sheepstick",
	"item_hand_of_midas",
}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    if Utils.IsUnitWithName(hMinionUnit, 'forged_spirit') then
        botTarget = Fu.GetProperTarget(bot)
        local unitTarget = hMinionUnit:GetAttackTarget()
        if unitTarget == nil then hMinionUnit:GetTarget() end
        
        -- 如果没塔 或者 目标血量低，则攻击目标
        local nEnemyTowers = bot:GetNearbyTowers(700, true)
        if botTarget ~= nil and (#nEnemyTowers < 1 or Fu.GetHP(botTarget) < 0.2) then
            if botTarget ~= nil then
                hMinionUnit:Action_AttackUnit(botTarget, false)
                return
            end
        end

        -- 可带线push
        if unitTarget ~= nil and (#nEnemyTowers < 1 or Fu.GetHP(unitTarget) < 0.2) then
            if unitTarget ~= nil then
                hMinionUnit:Action_AttackUnit(unitTarget, false)
                return
            end
            -- 没固定目标，fallback
            Minion.MinionThink(hMinionUnit)
        end
        
        -- 如果不是冒死也要杀死目前的情况，不要送
        if Fu.GetHP(hMinionUnit) < 0.5 and botTarget ~= nil and Fu.IsInRange(hMinionUnit, botTarget, botTarget:GetAttackRange()) then
            hMinionUnit:Action_MoveToLocation(Fu.GetTeamFountain())
            return
        end

        -- 没合适目标进攻，回到卡尔身边
        -- todo: 小心巫妖大，或者卡自己位
        if Fu.IsLaning(bot) or Fu.IsFarming(bot) then
            if GetUnitToUnitDistance(hMinionUnit, bot) > 500 then
                hMinionUnit:Action_AttackMove(bot:GetLocation() + RandomVector(220))
            end
        end
    else
        Minion.MinionThink(hMinionUnit)
    end
end

local Quas      = SafeAbility(bot:GetAbilityByName('invoker_quas'), 'invoker_quas', 'invoker')
local Wex       = SafeAbility(bot:GetAbilityByName('invoker_wex'), 'invoker_wex', 'invoker')
local Exort     = SafeAbility(bot:GetAbilityByName('invoker_exort'), 'invoker_exort', 'invoker')
local Invoke    = SafeAbility(bot:GetAbilityByName('invoker_invoke'), 'invoker_invoke', 'invoker')

local ColdSnap          = SafeAbility(bot:GetAbilityByName('invoker_cold_snap'), 'invoker_cold_snap', 'invoker')
local GhostWalk         = SafeAbility(bot:GetAbilityByName('invoker_ghost_walk'), 'invoker_ghost_walk', 'invoker')
local Tornado           = SafeAbility(bot:GetAbilityByName('invoker_tornado'), 'invoker_tornado', 'invoker')
local EMP               = SafeAbility(bot:GetAbilityByName('invoker_emp'), 'invoker_emp', 'invoker')
local Alacrity          = SafeAbility(bot:GetAbilityByName('invoker_alacrity'), 'invoker_alacrity', 'invoker')
local ChaosMeteor       = SafeAbility(bot:GetAbilityByName('invoker_chaos_meteor'), 'invoker_chaos_meteor', 'invoker')
local Sunstrike         = SafeAbility(bot:GetAbilityByName('invoker_sun_strike'), 'invoker_sun_strike', 'invoker')
local ForgeSpirit       = SafeAbility(bot:GetAbilityByName('invoker_forge_spirit'), 'invoker_forge_spirit', 'invoker')
local IceWall           = SafeAbility(bot:GetAbilityByName('invoker_ice_wall'), 'invoker_ice_wall', 'invoker')
local DeafeningBlast    = SafeAbility(bot:GetAbilityByName('invoker_deafening_blast'), 'invoker_deafening_blast', 'invoker')
local Cataclysm         = "Cataclysm" -- placeholder, Cataclysm is actually the ability Sunstrike but acts differently

local modifier_wind_waker = "modifier_wind_waker"
local modifier_item_wind_waker = "modifier_item_wind_waker"
local modifier_item_cyclone = "modifier_item_cyclone"
local modifier_eul_cyclone = "modifier_eul_cyclone"
local modifier_invoker_cold_snap = "modifier_invoker_cold_snap"
local modifier_invoker_cold_snap_freeze = "modifier_invoker_cold_snap_freeze"
local modifier_invoker_ghost_walk_self = "modifier_invoker_ghost_walk_self"
local modifier_invoker_ghost_walk_enemy = "modifier_invoker_ghost_walk_enemy"
local modifier_invoker_tornado = "modifier_invoker_tornado"
local modifier_invoker_emp = "modifier_invoker_emp"
local modifier_invoker_emp_pull_thinker = "modifier_invoker_emp_pull_thinker"
local modifier_invoker_emp_pull = "modifier_invoker_emp_pull"
local modifier_invoker_alacrity = "modifier_invoker_alacrity"
local modifier_invoker_chaos_meteor_land = "modifier_invoker_chaos_meteor_land"
local modifier_invoker_chaos_meteor_burn = "modifier_invoker_chaos_meteor_burn"
local modifier_invoker_ice_wall_thinker = "modifier_invoker_ice_wall_thinker"
local modifier_invoker_ice_wall_slow_aura = "modifier_invoker_ice_wall_slow_aura"
local modifier_invoker_deafening_blast_disarm = "modifier_invoker_deafening_blast_disarm"
local modifier_invoker_attack_visuals = "modifier_invoker_attack_visuals"

local TempNonMovableModifierNames = {
    modifier_invoker_tornado,
    'modifier_item_cyclone',
    'modifier_eul_cyclone',
    'modifier_wind_waker', -- movability depends on whether who uses the item.
    'modifier_item_wind_waker',
    'modifier_brewmaster_storm_cyclone'
}

local ColdSnapDesire, ColdSnapTarget
local GhostWalkDesire
local TornadoDesire, TornadoLocation
local EMPDesire, EMPLocation
local AlacrityDesire, AlacrityTarget
local ChaosMeteorDesire, ChaosMeteorLocation
local SunstrikeDesire, SunstrikeLocation
local ForgeSpiritDesire
local IceWallDesire
local DeafeningBlastDesire, DeafeningBlastLocation

local AbilityCooldownTimes = {
    ColdSnap = 20,
    GhostWalk = 35,
    Tornado = 30,
    EMP = 30,
    Alacrity = 17,
    ChaosMeteor = 55,
    Sunstrike = 25,
    ForgeSpirit = 30,
    IceWall = 25,
    DeafeningBlast = 40,
    Cataclysm = 100,

    -- to persist the verified cd after the ability is actually invoked, in case of any unknown neutral items or other cd reductions.
    Verified = { }
}

local AbilityCastedTimes = {
    ColdSnap = -100,
    GhostWalk = -100,
    Tornado = -100,
    EMP = -100,
    Alacrity = -100,
    ChaosMeteor = -100,
    Sunstrike = -100,
    ForgeSpirit = -100,
    IceWall = -100,
    DeafeningBlast = -100,
    Cataclysm = -100,
}

-- local AbilityLastRecordedCastTimes = AbilityCastedTimes

local AbilityNameMap = {
    invoker_cold_snap = 'ColdSnap',
    invoker_ghost_walk = 'GhostWalk',
    invoker_tornado = 'Tornado',
    invoker_emp = 'EMP',
    invoker_alacrity = 'Alacrity',
    invoker_chaos_meteor = 'ChaosMeteor',
    invoker_sun_strike = 'Sunstrike',
    invoker_forge_spirit = 'ForgeSpirit',
    invoker_ice_wall = 'IceWall',
    invoker_deafening_blast = 'DeafeningBlast'
}

-- Combo name, combo avability
local ComboName_RightClick = {"Right Click Combo", true}
local ComboName_EulMB = {"Eul/Cyclone, Meteor & Blast Combo", true}
local ComboName_TMB= {"Tornado, Meteor & Blast Combo", true}
local ComboName_DoT = {"DoT Combo", true}
local ComboName_TEC = {"Tornado & emp", true}
local ComboName_EulC = {"Eul/Cyclone, Cold Snap Combo", true}
local ComboName_ColdSnap = {"Cold Snap Combo", true}
local ComboName_FixedPosition = {"Fixed Position Combo", true}
local ComboName_Slowed = {"Slowed Combo", true}
local ComboName_InstanceHelper = {"Instance Helper", true}
local ComboName_KillSteal = {"Kill Steal", true}
local ComboName_LinkenBreaker = {"Linken Breaker", true}
local ComboName_Interrupt = {"Interrupt", true}
local ComboName_SpellProtect = {"Spell Protection", true}
local ComboName_Defend = {"Defend", true}
local ComboName_IceWallHelper = {"Ice Wall Helper", true}
local ComboName_TS = {"Tornado & Sunstrike/Cataclysm", true}

-- Notes of some invoker combos
-- local InvokerCombos = 
-- {
--     -- Combo Name,      Enemy modifiers,        Combo Abilities in order,       Description
--     {ComboName_RightClick, {}, {ColdSnap, Alacrity, ForgeSpirit}, "cast cold snap, alacrity or forge spirit when right click enemy hero or building"},
--     {ComboName_EulMB, {modifier_wind_waker, modifier_item_wind_waker, modifier_item_cyclone, modifier_eul_cyclone}, {Sunstrike, ChaosMeteor, DeafeningBlast, ColdSnap}, "if target in cyclone, cast deafening blast after chaos meteor"},
--     {ComboName_TMB, {}, {Tornado, ChaosMeteor, DeafeningBlast, ColdSnap}, "cast deafening blast after chaos meteor"},
--     {ComboName_TEC, {}, {Tornado, EMP}, "cast tornado, emp"},
--     -- {ComboName_DoT, {}, {ColdSnap, Alacrity, ForgeSpirit}, "cast cold snap on enemy who is affected by DoT, like chaos meteor, urn, ice wall, etc."},
--     {ComboName_EulC, {modifier_wind_waker, modifier_item_wind_waker, modifier_item_cyclone, modifier_eul_cyclone}, {ColdSnap, Sunstrike, EMP}, "if target in cyclone, cold snap, cast sun strike and EMP"},
--     {ComboName_ColdSnap, {}, {ColdSnap, Sunstrike, EMP}, "cold snap, cast sun strike and EMP"},
--     {ComboName_TS, {}, {Tornado, Sunstrike}, "Tornado, follow by sun strike or Cataclysm"},

--     {ComboName_FixedPosition, {}, {Sunstrike, ChaosMeteor, DeafeningBlast}, "cast sun strike, chaos meteor, DeafeningBlast on fixed enemies."},
--     {ComboName_Slowed, {}, {Sunstrike, ChaosMeteor, EMP, DeafeningBlast}, "cast sun strike, chaos meteor, EMP on slowed enemies."},
--     {ComboName_KillSteal, {}, {DeafeningBlast, Sunstrike}, "cast deafening blast, tornado or sun strike to predicted position to KS"},
--     {ComboName_LinkenBreaker, {}, {ColdSnap}, "cast cold snap to break linken sphere"},
--     {ComboName_Interrupt, {}, {ColdSnap, Tornado}, "interrupt enemy's tp or channelling spell with tornado or cold snap"},
--     {ComboName_Defend, {}, {Tornado, DeafeningBlast, GhostWalk}, "If enemies are too close, auto cast (1) tornado, (2) blast, (3) cold snap, or (4) ghost walk to escape."},
--     {ComboName_IceWallHelper, {}, {IceWall}, "cast ice wall if it can affect an enemy."},

--     {ComboName_SpellProtect, {}, {}, "Protect uncast spell by moving casted spell to second slot"},
--     {ComboName_InstanceHelper, {}, {}, "switch instances, EEE when attacking, WWW when running"},
-- }

local EMPDelay
local TornadoLiftTime

local botTarget

local saveManaInLaning = 280

local previouslyRecordedMana = -1
-- local octarineCoreCooldownReductionsCheck = false

local nEnemyHeroes, nAllyHeroes, isInLaningPhase

local bGoingOnSomeone
local bRetreating
local bAttacking
local nBotHP
local nBotMP
local bInTeamFight
function X.SkillsComplement()

    CheckAbilityUsage()
    if Fu.CanNotUseAbility(bot) then return end

    local ctx = AbilityCtx.Build(bot)
	bGoingOnSomeone = ctx.isEngaging
	bRetreating = ctx.isRetreating
	bAttacking = Fu.IsAttacking(bot)
	nBotHP = ctx.hp
	nBotMP = ctx.mp
	bInTeamFight = ctx.isTeamFight

    nEnemyHeroes = Fu.GetNearbyHeroes(bot, 1600, true)
    nAllyHeroes = Fu.GetNearbyHeroes(bot, 1600, false)
    isInLaningPhase = Fu.IsInLaningPhase(bot)

    -- Ghost Walk stealth: don't break invis with abilities unless dusted
    if bot:HasModifier(modifier_invoker_ghost_walk_self)
    and not bot:HasModifier('modifier_item_dustofappearance')
    and bRetreating then
        return
    end

    botTarget = ctx.target
    TornadoLiftTime = Tornado:GetSpecialValueFloat('lift_duration')
    -- CheckForCooldownReductions()

    if bot:GetLevel()>=6 then
        local spells={
            {ability=GhostWalk,consider=X.ConsiderGhostWalk,weight=9,escape=true},
            {ability=ColdSnap,consider=X.ConsiderColdSnap,weight=4},
            {ability=Tornado,consider=X.ConsiderTornado,weight=3},
            {ability=EMP,consider=X.ConsiderEMP,weight=3},
            {ability=ChaosMeteor,consider=X.ConsiderChaosMeteor,weight=4},
            {ability=DeafeningBlast,consider=X.ConsiderDeafeningBlast,weight=4},
            {ability=Sunstrike,consider=X.ConsiderSunstrike,weight=5},
            {ability=Alacrity,consider=X.ConsiderAlacrity,weight=3},
            {ability=ForgeSpirit,consider=X.ConsiderForgeSpirit,weight=2},
            {ability=IceWall,consider=X.ConsiderIceWall,weight=3,defensive=true},
            {ability=Sunstrike,spell=Cataclysm,consider=X.ConsiderCataclysm,weight=5},
        }
        if InvokerPlan.Step(bot,X,spells,{target=botTarget,retreat=bRetreating,
            fighting=bGoingOnSomeone or bInTeamFight,hp=nBotHP,enemies=#nEnemyHeroes,last=AbilityCastedTimes}) then return end
        -- One owner after Invoke is learned; do not restart the old combo path.
        if #nEnemyHeroes==0 and not bRetreating then X.ConsiderPreInvoke() end
        return
    end
    ConsiderFirstSpell()
    
    -- 有时候queue的action太多了，新的指令可能不会被很快执行
    X.ConsiderClearActions()

    -- 预留让没在cd的技能位置靠前。换占线的3球。这个阶段切球最好不要让大招进入CD
    X.ConsiderPreInvoke()

    -- TODO: Implement the method, refactor the following logic.
    -- X.ConsiderInvoke()

    -- K头第一
    CataclysmDesire = X.ConsiderCataclysm()
    if CataclysmDesire > 0 then X.CastInvokerSpell(Cataclysm) return end

    SunstrikeDesire, SunstrikeLocation = X.ConsiderSunstrike()
    if SunstrikeDesire > 0 then X.CastInvokerSpell(Sunstrike, SunstrikeLocation) return end

    -- 逃命第二
    GhostWalkDesire = X.ConsiderGhostWalk()
    if GhostWalkDesire > 0 then X.CastInvokerSpell(GhostWalk) return end

    ------- 尝试把连招串联起来，判断是否用了可以连招的前置技能 -------
    -- 如果前置技能进入cd，且距离使用它的时间刚刚过去delta时间之内，则可以试试是否能马上切或放下一个连招技能
    local deltaTime = 2

    -- 雷的等级大于4级优先考虑磁暴消耗
    if Wex:GetLevel() >= 4 then
        TornadoDesire, TornadoLocation = X.ConsiderTornado()
        if TornadoDesire > 0 then X.CastInvokerSpell(Tornado, TornadoLocation) return end
        EMPDesire, EMPLocation = X.ConsiderEMP()
        if EMPDesire > 0 then  X.CastInvokerSpell(EMP, EMPLocation) return end
    end

    -- 火的等级大于4级优先考虑陨石连招
    if Exort:GetLevel() >= 4 then
        -- TornadoDesire, TornadoLocation = X.ConsiderTornado()
        -- if TornadoDesire > 0 then X.CastInvokerSpell(Tornado, TornadoLocation) return end

        ChaosMeteorDesire, ChaosMeteorLocation = X.ConsiderChaosMeteor()
        if ChaosMeteorDesire > 0 then X.CastInvokerSpell(ChaosMeteor, ChaosMeteorLocation) return end
    
        DeafeningBlastDesire, DeafeningBlastLocation = X.ConsiderDeafeningBlast()
        if DeafeningBlastDesire > 0 then X.CastInvokerSpell(DeafeningBlast, DeafeningBlastLocation) return end
    end

    if DotaTime() - AbilityCastedTimes['Tornado'] <= deltaTime then
        EMPDesire, EMPLocation = X.ConsiderEMP()
        if EMPDesire > 0 then  X.CastInvokerSpell(EMP, EMPLocation) return end

        ChaosMeteorDesire, ChaosMeteorLocation = X.ConsiderChaosMeteor()
        if ChaosMeteorDesire > 0 then X.CastInvokerSpell(ChaosMeteor, ChaosMeteorLocation) return end
    end

    if DotaTime() - AbilityCastedTimes['ChaosMeteor'] <= deltaTime then
        DeafeningBlastDesire, DeafeningBlastLocation = X.ConsiderDeafeningBlast()
        if DeafeningBlastDesire > 0 then X.CastInvokerSpell(DeafeningBlast, DeafeningBlastLocation) return end

        CataclysmDesire = X.ConsiderCataclysm()
        if CataclysmDesire > 0 then X.CastInvokerSpell(Cataclysm) return end

        ColdSnapDesire, ColdSnapTarget = X.ConsiderColdSnap()
        if ColdSnapDesire > 0 then  X.CastInvokerSpell(ColdSnap, ColdSnapTarget) return end
    end

    if DotaTime() - AbilityCastedTimes['ColdSnap'] <= deltaTime then
        AlacrityDesire, AlacrityTarget = X.ConsiderAlacrity()
        if AlacrityDesire > 0 then X.CastInvokerSpell(Alacrity, AlacrityTarget) return end

        ChaosMeteorDesire, ChaosMeteorLocation = X.ConsiderChaosMeteor()
        if ChaosMeteorDesire > 0 then X.CastInvokerSpell(ChaosMeteor, ChaosMeteorLocation) return end
        
        TornadoDesire, TornadoLocation = X.ConsiderTornado()
        if TornadoDesire > 0 then X.CastInvokerSpell(Tornado, TornadoLocation) return end
    end

    if DotaTime() - AbilityCastedTimes['Alacrity'] <= deltaTime then
        ColdSnapDesire, ColdSnapTarget = X.ConsiderColdSnap()
        if ColdSnapDesire > 0 then  X.CastInvokerSpell(ColdSnap, ColdSnapTarget) return end

        ForgeSpiritDesire = X.ConsiderForgeSpirit()
        if ForgeSpiritDesire > 0 then X.CastInvokerSpell(ForgeSpirit) return end
    end

    if DotaTime() - AbilityCastedTimes['ForgeSpirit'] <= deltaTime then
        ColdSnapDesire, ColdSnapTarget = X.ConsiderColdSnap()
        if ColdSnapDesire > 0 then  X.CastInvokerSpell(ColdSnap, ColdSnapTarget) return end

        AlacrityDesire, AlacrityTarget = X.ConsiderAlacrity()
        if AlacrityDesire > 0 then X.CastInvokerSpell(Alacrity, AlacrityTarget) return end
    end

    if DotaTime() - AbilityCastedTimes['IceWall'] <=  deltaTime then
        ColdSnapDesire, ColdSnapTarget = X.ConsiderColdSnap()
        if ColdSnapDesire > 0 then  X.CastInvokerSpell(ColdSnap, ColdSnapTarget) return end

        ChaosMeteorDesire, ChaosMeteorLocation = X.ConsiderChaosMeteor()
        if ChaosMeteorDesire > 0 then X.CastInvokerSpell(ChaosMeteor, ChaosMeteorLocation) return end

        EMPDesire, EMPLocation = X.ConsiderEMP()
        if EMPDesire > 0 then  X.CastInvokerSpell(EMP, EMPLocation) return end
    end

    if DotaTime() - AbilityCastedTimes['DeafeningBlast'] <= deltaTime then
        SunstrikeDesire, SunstrikeLocation = X.ConsiderSunstrike()
        if SunstrikeDesire > 0 then X.CastInvokerSpell(Sunstrike, SunstrikeLocation) return end

        ColdSnapDesire, ColdSnapTarget = X.ConsiderColdSnap()
        if ColdSnapDesire > 0 then  X.CastInvokerSpell(ColdSnap, ColdSnapTarget) return end
    end


    ------- 考虑正常单独地使用技能 -------

    ForgeSpiritDesire = X.ConsiderForgeSpirit()
    if ForgeSpiritDesire > 0 then X.CastInvokerSpell(ForgeSpirit) return end

    ColdSnapDesire, ColdSnapTarget = X.ConsiderColdSnap()
    if ColdSnapDesire > 0 then  X.CastInvokerSpell(ColdSnap, ColdSnapTarget) return end

    AlacrityDesire, AlacrityTarget = X.ConsiderAlacrity()
    if AlacrityDesire > 0 then X.CastInvokerSpell(Alacrity, AlacrityTarget) return end

    TornadoDesire, TornadoLocation = X.ConsiderTornado()
    if TornadoDesire > 0 then X.CastInvokerSpell(Tornado, TornadoLocation) return end

    EMPDesire, EMPLocation = X.ConsiderEMP()
    if EMPDesire > 0 then  X.CastInvokerSpell(EMP, EMPLocation) return end

    IceWallDesire = X.ConsiderIceWall()
    if IceWallDesire > 0 then X.CastInvokerSpell(IceWall) return end


    -- 物理攻击消耗敌人. 对线消耗

    if isInLaningPhase
    and bot:GetLevel() >= 2
    and bot:GetLevel() <= 12
    and nBotHP > 0.75
    and #nEnemyHeroes <= #nAllyHeroes
    and not bRetreating
    and not bGoingOnSomeone
    and not bInTeamFight then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(300, true)
		local nEnemyTowers = bot:GetNearbyTowers(700, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps > 3 and nEnemyTowers ~= nil and #nEnemyTowers >= 1
        then
			return
		end

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if Fu.IsValidHero(enemyHero)
            and nBotHP >= Fu.GetHP(enemyHero)
            and bot:GetAttackTarget() ~= enemyHero
            and (bot:HasModifier(modifier_invoker_alacrity)
            or enemyHero:HasModifier(modifier_invoker_cold_snap_freeze)
            or enemyHero:HasModifier(modifier_invoker_chaos_meteor_burn))
            then
                bot:ActionQueue_AttackUnit(enemyHero, true)
                return
            end
            
        end
    end
end


-- 先考虑切 (Invoke) 好2个技能。再考虑用任何切出的技能。
-- 切记不要在技能还没出现在技能栏中时，就在代码中queue或者直接action去使用技能。这样会导致bot无法cast那个技能，因为在执行那一行指令的瞬间 (0.033s a frame)，那个技能并不存在，从而导致bot错过了在那个瞬间释放技能。
-- 因为任何一个切球的动作或者Invoke，都在action queue中排列着，都要等动画etc。多余的序列多导致不必要的行为延迟。尤其是当技能还不在技能栏中却要queue该技能时，会出现 queued action type = -1 的情况。

-- 申明一下关键术语：
-- Invoke/切技能，是指用大招召唤出指定的技能，而非使用指定的被召唤技能。
-- Cast/释放技能，是指使用/释放/扔出指定的被召唤技能。

-- 技能Invoke优先级：
-- 2个能combo的没cd的技能
-- 和上一个刚使用的技能能combo的技能
-- 没在cd中的技能
-- cd时间在Invoke cd时间之内的

-- a somewhat better strategy can be using matrix to calculate weighted fields for decisition making. but it means a lot of calculation EVERY frame.
-- nCreep, nEnemyHero, nTower, nDistance, bTeamFight, bOnSomeone, bTargetHero, nTargetHp, nTargetMp, bInAttackRange, bHasModifier..., nModifierRemainTime..., bLaning, bRetreating, bDefending, 
function X.ConsiderInvoke()
    if not Invoke:IsFullyCastable() then return end
    -- TODO: Implement the logic.

end

local lastTimeChangeModifierAbilities = 0

-- If no desire actions, get some abilities actived on the skill list so they can be casted as soon as needed later.
-- 预留技能; 预留球; 让没在cd的技能位置靠前。
-- 注意，这个阶段不能让大招进入CD，不然会影响其他技能的使用判断，因为这里不做太多技能使用的条件判定，缺少正确取舍
function X.ConsiderPreInvoke()

    -- temp don't consider cast-save if not all basic skills are trained.
    if Quas:IsTrained()
        and Wex:IsTrained()
        and Exort:IsTrained() then

        -- reverse the abilities in slots to keep not-in-cd ability longer
        local abilityD = bot:GetAbilityInSlot(3)  -- First invoked slot
        local abilityF = bot:GetAbilityInSlot(4)  -- Second invoked slot
        if abilityD ~= nil and abilityF ~= nil
        and not abilityD:IsFullyCastable()
        and abilityF:IsFullyCastable() and Invoke:IsFullyCastable() then
            -- bot:Action_ClearActions(false)
            if abilityF == ColdSnap then
                X.InvokeActualSpell(ColdSnap)
            elseif abilityF == Tornado then
                X.InvokeActualSpell(Tornado)
            elseif abilityF == GhostWalk then
                X.InvokeActualSpell(GhostWalk)
            elseif abilityF == IceWall then
                X.InvokeActualSpell(IceWall)
            elseif abilityF == EMP then
                X.InvokeActualSpell(EMP)
            elseif abilityF == Alacrity then
                X.InvokeActualSpell(Alacrity)
            elseif abilityF == Sunstrike then
                X.InvokeActualSpell(Sunstrike)
            elseif abilityF == ForgeSpirit then
                X.InvokeActualSpell(ForgeSpirit)
            elseif abilityF == ChaosMeteor then
                X.InvokeActualSpell(ChaosMeteor)
            elseif abilityF == DeafeningBlast then
                X.InvokeActualSpell(DeafeningBlast)
            end
        end
    end

    if DotaTime() - lastTimeChangeModifierAbilities > 1 then

        -- -- idle spells. Maybe buggy. some conditions not seem to work properly.
        if bGoingOnSomeone
        and not bAttacking
        and not bot:WasRecentlyDamagedByAnyHero(4)
        and Invoke:IsFullyCastable() then
            if nEnemyHeroes == nil or #nEnemyHeroes <= 0 then
                if X.CanAbilityPossiblyBeCasted(Tornado) and not X.IsAbilityAvailableOnSlots(Tornado) then
                    log('Invoke Tornado as idel spell')
                    X.InvokeActualSpell(Tornado)
                end
                if X.CanAbilityPossiblyBeCasted(ColdSnap) and not X.IsAbilityAvailableOnSlots(ColdSnap) then
                    log('Invoke ColdSnap as idel spell')
                    X.InvokeActualSpell(ColdSnap)
                end

            end
        end

        -- Choose one desired idle orb first; already having it must not fall into the other branch.
        X.MaintainIdleElements(nBotHP,bRetreating)
        lastTimeChangeModifierAbilities = DotaTime()
    end
end

function X.InvokeElements(Orb1, Orb2, Orb3)
    bot:ActionPush_UseAbility(Orb1)
    bot:ActionPush_UseAbility(Orb2)
    bot:ActionPush_UseAbility(Orb3)
end

function X.MaintainIdleElements(hp,retreat)
    local desired
    if hp < 0.6 then
        if retreat and Wex:IsTrained() then desired=Wex
        elseif Quas:IsTrained() then desired=Quas
        elseif Wex:IsTrained() then desired=Wex
        elseif Exort:IsTrained() then desired=Exort end
    elseif Wex:IsTrained() and (not Exort:IsTrained() or Wex:GetLevel()>=Exort:GetLevel()) then desired=Wex
    elseif Exort:IsTrained() then desired=Exort
    elseif Quas:IsTrained() then desired=Quas end
    if not desired then return false end
    local other=desired~=Quas and bot:HasModifier('modifier_invoker_quas_instance')
        or desired~=Wex and bot:HasModifier('modifier_invoker_wex_instance')
        or desired~=Exort and bot:HasModifier('modifier_invoker_exort_instance')
    if not other then return false end
    X.QueueElements(desired,desired,desired)
    return true
end

function X.QueueElements(Orb1, Orb2, Orb3)
    bot:ActionQueue_UseAbility(Orb1)
    bot:ActionQueue_UseAbility(Orb2)
    bot:ActionQueue_UseAbility(Orb3)
end

-- 卡尔特殊判断，因为卡尔不太需要关注大招cd而主要关注某一些特殊技能（在或不在当前可见技能栏中）的cd
function X.CanUseRefresherShard()
    local ChaosMeteorMana = ChaosMeteor:GetManaCost()
    local SunstrikeMana = Sunstrike:GetManaCost()

    if Sunstrike:GetCooldownTimeRemaining() >= 10 -- 技能快好了的话没必要刷新
    and (Sunstrike:GetCooldownTimeRemaining()/Sunstrike:GetCooldown() <= 0.7 -- 不想马上就刷新因为可能可以再连一些技能，或者技能已经快好了
        or X.CanAbilityPossiblyBeCasted(Cataclysm)
    )
    and X.IsAbilityAvailableOnSlots(Sunstrike)
    and bot:GetMana() >= (SunstrikeMana * 2 + SunstrikeMana) then
        local cataclysmDesire, _ = X.GoodTimeToUseCataclysmGlobally()
        if cataclysmDesire > 0 then
            return true
            end
    end
    
    if ChaosMeteor:GetCooldownTimeRemaining() >= 10 -- 技能快好了的话没必要刷新
    and ChaosMeteor:GetCooldownTimeRemaining()/ChaosMeteor:GetCooldown() <= 0.7 -- 不想马上就刷新因为可能可以再连一些技能，或者技能已经快好了
    and X.IsAbilityAvailableOnSlots(ChaosMeteor)
    and #nEnemyHeroes > 0
    and ( bGoingOnSomeone or Fu.IsInTeamFight( bot ) )
    and bot:GetMana() >= (ChaosMeteorMana * 2 + ChaosMeteorMana) then
        return true
    end

    return false
end

function X.ConsiderClearActions()
    if DotaTime() <= 10 then return end

    -- Invoker enqueues a lot, e.g. for any new spell it possibly needs to enqueue 3 basics and 1 Invoke and 1 Delay. 太多queued可能导致行为延迟过大而错放技能

    local nActions = bot:NumQueuedActions()

    if bot._invokerPlan and DotaTime()<bot._invokerPlan.deadline then return end
    if nActions > 0 then
        if nActions >= 6 then
            log("Clear Invokers queued actions")
            bot:Action_ClearActions(false)
            return
        end

        for i=1, nActions do
            local aType = bot:GetQueuedActionType(i)
            log("Enqueued actions i=%s, type=%s", i, aType)
            if aType == -1 then
                log("Invokers has queued invalid action (-1). Clear action queue.")
                bot:Action_ClearActions(false)
                return
            end
        end

        -- -- 只有当第一个action是 -1 时才clean queue。以免导致它之前的动作被撤销
        -- if bot:GetQueuedActionType(1) == -1 then
        --     print("Invokers has queued invalid action (-1). Clear action queue.")
        --     bot:Action_ClearActions(false)
        -- end
    end
end

-- cast/use a spell available on the slots
function X.CastInvokerSpell(ability, target)
    local sAbility
    if type(ability) == "string" and ability == 'Cataclysm' then
        sAbility = ability
        ability = Sunstrike
    else
        sAbility = ability:GetName()
    end
    
    log('%s - Invoker checking to cast %s', DotaTime(), sAbility) -- can be annoying since this line gets printed a lot if e.g. no enough mana or before invoker trains all elements

    if X.IsAbilityReadyForInvoke(ability) then
        X.InvokeActualSpell(ability)
    end
    if X.IsAbilityReadyForCast(ability)
    then
        log('%s - Invoker has it on slot, going to cast %s', DotaTime(), sAbility)
        -- Only the transaction's own clear may release the preceding attack.
        -- Emergency zone/channel guards still run before the ordinary plan guard.
        local ownOrder=bot._invokerOwnOrder
        bot._invokerOwnOrder=true
        bot:Action_ClearActions(false)
        bot._invokerOwnOrder=ownOrder

        -- bot:ActionQueue_Delay(ability:GetCastPoint())
        if sAbility == Cataclysm then
            bot:ActionQueue_UseAbilityOnEntity(ability, bot)
        elseif ability == ForgeSpirit
            or ability == IceWall
            or ability == GhostWalk then
                bot:ActionQueue_UseAbility(ability)
        elseif ability == DeafeningBlast and bit.band(ability:GetBehavior(),ABILITY_BEHAVIOR_NO_TARGET)~=0 then
                -- Level 25: Deafening Blast becomes a ring (no-target)
                bot:ActionQueue_UseAbility(ability)
        elseif ability == DeafeningBlast
            or ability == Sunstrike
            or ability == ChaosMeteor
            or ability == EMP
            or ability == Tornado then
                bot:ActionQueue_UseAbilityOnLocation(ability, target)
        elseif ability == Alacrity
            or ability == ColdSnap then
                bot:ActionQueue_UseAbilityOnEntity(ability, target)
        else
            log('%s - [ERROR] Tried to cast unsupported spell: %s', DotaTime(), sAbility)
            log("Stack Trace:", debug.traceback())
        end
        log('%s - Invoker tried to cast %s', DotaTime(), sAbility)
    else
        -- log(DotaTime()..' - Invoker trying to cast a spell that is not ready: '..abilityName..', '.. tostring(X.IsAbilityAvailableOnSlots(ability)) ..', '..tostring(ability:IsFullyCastable()))
    end
end

-- Link only to a visible real victim of our confirmed spell, never to a stale
-- location. Invoke in advance, then wait for the observed lift to end in time.
function X.ConsiderLinkedSpell(ability,target,link)
    if not Fu.IsUnitValid(target) or not target:IsAlive() or not target:IsHero()
        or not target:CanBeSeen() or Fu.IsSuspiciousIllusion(target)
        or target:IsMagicImmune() or (target:IsInvulnerable() and not target:HasModifier(modifier_invoker_tornado))
        or not X.CanAbilityPossiblyBeCasted(ability)
        or target:HasModifier('modifier_abaddon_borrowed_time') then return 0 end
    local name=ability:GetName()
    local range=ability:GetCastRange() -- Native hero range already includes active Lens bonuses.
    -- Meteor can legally land at the cast-range edge and cover a lifted victim
    -- with its impact radius; do not walk all the way to the victim's center.
    local radius=name=='invoker_chaos_meteor' and ability:GetSpecialValueInt('area_of_effect') or 0
    local effective=math.max(0,range-50)+math.max(0,radius-80)
    local aim=target:GetLocation()
    if radius>0 and GetUnitToUnitDistance(bot,target)>math.max(0,range-30) then
        aim=Fu.Site.GetXUnitsTowardsLocation(bot,aim,math.max(0,range-30))
    end
    local approach=nil
    if name~='invoker_sun_strike' and not Fu.IsInRange(bot,target,effective) then
        if not Fu.IsInRange(bot,target,1400) then return 0 end
        approach=Fu.Site.GetXUnitsTowardsLocation(bot,target:GetLocation(),GetUnitToUnitDistance(bot,target)-math.max(0,effective-60))
    end
    if link.name=='invoker_chaos_meteor' and name=='invoker_deafening_blast'
        then
        local speed=ability:GetSpecialValueInt('travel_speed')
        if not speed or speed<=0 then speed=1000 end
        local arrival=ability:GetCastPoint()+GetUnitToUnitDistance(bot,target)/speed
        local wait=DotaTime()+arrival<(link.impactAt or 0)-0.1
        if target:HasModifier(modifier_invoker_tornado) then
            local speed=ability:GetSpecialValueInt('travel_speed')
            if not speed or speed<=0 then speed=1000 end
            local arrival=ability:GetCastPoint()+GetUnitToUnitDistance(bot,target)/speed
            wait=wait or Fu.GetModifierTime(target,modifier_invoker_tornado)>arrival+0.12
        end
        return BOT_ACTION_DESIRE_HIGH,Fu.GetCorrectLoc(target,ability:GetCastPoint()+0.2),wait or approach~=nil,approach
    end
    if link.name=='team_control'then
     if name~='invoker_emp'and name~='invoker_chaos_meteor'and name~='invoker_sun_strike'then return 0 end
     if name~='invoker_sun_strike'and not Fu.IsInRange(bot,target,ability:GetCastRange())then return 0 end
     local delay=ability:GetCastPoint()+ability:GetSpecialValueFloat(name=='invoker_chaos_meteor'and'land_time'or'delay')
     local left=0
     for _,modifier in ipairs({'modifier_stunned','modifier_crystal_maiden_frostbite','modifier_shadow_shaman_shackles','modifier_sheepstick_debuff'})do
      local i=target:GetModifierByName(modifier)
      if i and i>=0 then left=math.max(left,target:GetModifierRemainingDuration(i))end
     end
     if delay>0 and left>=delay-.15 and(name~='invoker_emp'or target:GetMana()>100)then
      return BOT_ACTION_DESIRE_HIGH,target:GetLocation(),false
     end
     return 0
    end
    if link.name~='invoker_tornado' then return 0 end
    if not target:HasModifier(modifier_invoker_tornado) then
        if DotaTime()<(link.impactAt or 0)+0.6 and (name=='invoker_emp' or name=='invoker_chaos_meteor' or name=='invoker_sun_strike') then
            return BOT_ACTION_DESIRE_HIGH,aim,true,approach
        end
        return 0
    end
    if name~='invoker_emp' and name~='invoker_chaos_meteor' and name~='invoker_sun_strike' then return 0 end
    if approach then return BOT_ACTION_DESIRE_HIGH,aim,true,approach end
    local delay=ability:GetSpecialValueFloat(name=='invoker_chaos_meteor' and 'land_time' or 'delay')+ability:GetCastPoint()
    if delay<=0 then return 0 end
    local left=Fu.GetModifierTime(target,modifier_invoker_tornado)
    if name=='invoker_emp' and target:GetMana()<80 then return 0 end
    return BOT_ACTION_DESIRE_HIGH,aim,left>delay+0.12
end

function X.ConsiderColdSnap()
    if not X.CanAbilityPossiblyBeCasted(ColdSnap)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local castDeltaRange = 60
	local nCastRange = Fu.GetProperCastRange(false, bot, ColdSnap:GetCastRange())

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.IsInRange(bot, enemyHero, nCastRange - castDeltaRange)
        and (not isInLaningPhase or (isInLaningPhase and Fu.GetManaAfter(ColdSnap:GetManaCost()) > 0.5) or Fu.GetHP(enemyHero) < 0.5)
        and (
            enemyHero:IsChanneling() -- 打断技能
            or enemyHero:HasModifier('modifier_item_urn_damage') -- 配合骨灰
            or enemyHero:HasModifier('modifier_item_spirit_vessel_damage') -- 配合大骨灰
            or enemyHero:HasModifier('modifier_invoker_chaos_meteor_burn') -- 配合陨石
            or Fu.IsChasingTarget(bot, enemyHero)
        )
        and not Fu.IsSuspiciousIllusion(enemyHero)
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if bGoingOnSomeone
	then
		if Fu.IsValidHero(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange - castDeltaRange)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and (not isInLaningPhase
            or (isInLaningPhase and Fu.GetManaAfter(ColdSnap:GetManaCost()) > 0.5 and bAttacking)
            or (isInLaningPhase and nBotMP > 0.5 and Fu.IsAttacking(botTarget)) -- 妨碍补刀
            or Fu.GetHP(botTarget) < 0.5)
		then
            return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	--对线
	if Fu.IsLaning( bot )
	then
        local enemyHero
        if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 then enemyHero = nEnemyHeroes[1] else return BOT_ACTION_DESIRE_NONE, nil end

        if Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        -- and Fu.IsAttacking(bot, enemyHero)
        and Fu.IsInRange(bot, enemyHero, bot:GetAttackRange() - castDeltaRange)
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and bot:GetMana() - ColdSnap:GetManaCost() >= saveManaInLaning
        and ((Fu.GetManaAfter(ColdSnap:GetManaCost()) > 0.4 and bAttacking)
            or (nBotMP > 0.5 and Fu.IsAttacking(enemyHero)) -- 妨碍补刀
        )
		then
            return BOT_ACTION_DESIRE_HIGH, enemyHero, "对线消耗:"..Fu.Chat.GetNormName( enemyHero )
		end
	end

	if bRetreating
	then
        local enemyHero
        if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 then enemyHero = nEnemyHeroes[1] else return BOT_ACTION_DESIRE_NONE, nil end

        if Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.IsChasingTarget(enemyHero, bot)
        and GetUnitToUnitDistance(enemyHero, bot) > enemyHero:GetAttackRange() - 200
        and Fu.IsInRange(bot, enemyHero, nCastRange - castDeltaRange)
        and not Fu.IsSuspiciousIllusion(enemyHero)
		then
            if bot:WasRecentlyDamagedByAnyHero(2)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
		end
	end

    if Fu.IsDoingRoshan(bot)
    then
        if Fu.IsRoshan(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderGhostWalk()
    if not X.CanAbilityPossiblyBeCasted(GhostWalk)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    if bRetreating or (nBotHP <= 0.4 and #nEnemyHeroes >= #nAllyHeroes) then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if Fu.IsValidHero(enemyHero)
            and (Fu.IsChasingTarget(enemyHero, bot)
            or GetUnitToUnitDistance(enemyHero, bot) < enemyHero:GetAttackRange() + 100)
            and ((isInLaningPhase and bot:WasRecentlyDamagedByAnyHero(2) and nBotHP < 0.7) or not isInLaningPhase)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if Fu.IsStunProjectileIncoming( bot, 1200 ) then
        return BOT_ACTION_DESIRE_HIGH
    end

    -- 可能被抓了
    if #nEnemyHeroes >= 2 and #nEnemyHeroes > #nAllyHeroes
    and Fu.IsValidHero(nEnemyHeroes[1])
    and nEnemyHeroes[1]:GetLevel() >= bot:GetLevel() - 2 then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderTornado()
    local deltaTime = 4
    if not X.CanAbilityPossiblyBeCasted(Tornado)
        -- 同时也确保不要在刚刚放了陨石或者推波之后马上用吹风
        or (DotaTime() - AbilityCastedTimes['ChaosMeteor'] <= deltaTime
            or DotaTime() - AbilityCastedTimes['DeafeningBlast'] <= deltaTime
            or DotaTime() - AbilityCastedTimes['Sunstrike'] <= deltaTime
            or DotaTime() - AbilityCastedTimes['Cataclysm'] <= deltaTime)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = Fu.GetProperCastRange(false, bot, Tornado:GetCastRange())
    local nCastPoint = Tornado:GetCastPoint()
	local nRadius = Tornado:GetSpecialValueInt('area_of_effect')
	local nSpeed = Tornado:GetSpecialValueInt('travel_speed')

    if bInTeamFight then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
        local nInRangeAlly = Fu.GetAlliesNearLoc(nLocationAoE.targetloc, nRadius)

        local targetloc = Fu.GetCenterOfUnits(nInRangeEnemy)
        local toTargetLocDistance = GetUnitToLocationDistance(bot, targetloc)
		if #nInRangeEnemy >=2 and #nInRangeAlly < #nInRangeEnemy
        and not Fu.IsLocationInChrono(targetloc)
        and not Fu.IsLocationInBlackHole(targetloc)
        and toTargetLocDistance <= nCastRange
        and toTargetLocDistance > bot:GetAttackRange()
        then
            return BOT_ACTION_DESIRE_HIGH, targetloc
		end
	end

    -- 打断技能
    if botTarget ~= nil and botTarget:IsChanneling()
    and Fu.IsValidHero(botTarget)
    and Fu.CanCastOnNonMagicImmune(botTarget)
    and Fu.IsInRange(bot, botTarget, nCastRange)
    then
        return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
    end

    if bGoingOnSomeone then
		if Fu.IsValidHero(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and (not isInLaningPhase or (isInLaningPhase and Fu.GetManaAfter(Tornado:GetManaCost()) > 0.5) or Fu.GetHP(botTarget) < 0.5)
        and not Fu.IsInRange(bot, botTarget, bot:GetAttackRange())
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not Fu.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_brewmaster_storm_cyclone')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_eul_cyclone')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_invoker_chaos_meteor_burn')
        and not botTarget:HasModifier('modifier_invoker_deafening_blast_disarm')
		then
            if Fu.IsRunning(botTarget) then
                local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(botTarget, nDelay)
            else
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
            end
		end
	end

	--对线消耗
	if Fu.IsLaning( bot ) and (bot:GetMana() - Tornado:GetManaCost() >= saveManaInLaning) then
        local enemyHero
        if nEnemyHeroes ~= nil and #nEnemyHeroes <= 2 and nEnemyHeroes[1] ~= nil then enemyHero = nEnemyHeroes[1] else return BOT_ACTION_DESIRE_NONE, nil end
		
        if enemyHero ~= nil and nBotMP > 0.7
		then
            local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemyHero, nDelay), '对线消耗'
		end
	end

    if bRetreating then
        local enemyHero
        if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 and nEnemyHeroes[1] ~= nil then enemyHero = nEnemyHeroes[1] else return BOT_ACTION_DESIRE_NONE, 0 end
        if Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.IsChasingTarget(enemyHero, bot)
        and Fu.IsInRange(bot, enemyHero, nCastRange - 200)
        and (not isInLaningPhase or (isInLaningPhase and nBotHP < 0.7))
		then
            if bot:WasRecentlyDamagedByAnyHero(3) then
                local nInRangeEnemy2 = Fu.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                if nInRangeEnemy2 ~= nil and #nInRangeEnemy2 >= 1
                then
                    return BOT_ACTION_DESIRE_HIGH, Fu.GetCenterOfUnits(nInRangeEnemy2)
                else
                    local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                    return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemyHero, nDelay)
                end
            end
		end
	end

    if Fu.IsDefending(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        and not Fu.IsLocationInChrono(nLocationAoE.targetloc)
        and not Fu.IsLocationInBlackHole(nLocationAoE.targetloc)
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderEMP()
    if not X.CanAbilityPossiblyBeCasted(EMP)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    EMPDelay = EMP:GetSpecialValueFloat('delay')

	local nCastRange = EMP:GetCastRange()
    local nCastPoint = EMP:GetCastPoint()
	local nRadius = EMP:GetSpecialValueInt('area_of_effect')
    local nDelay = EMPDelay + nCastPoint

	if Fu.IsInTeamFight(bot, 1300)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nDelay, 0)
		if nLocationAoE.count >= 2
        and GetUnitToLocationDistance(bot, nLocationAoE.targetloc) <= nCastRange
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	if bGoingOnSomeone
	then
		if Fu.IsValidHero(botTarget)
		and Fu.CanCastOnNonMagicImmune(botTarget)
        and (not isInLaningPhase or (isInLaningPhase and Fu.GetManaAfter(EMP:GetManaCost()) > 0.5) or Fu.GetHP(botTarget) < 0.5)
		and Fu.IsInRange(bot, botTarget, nCastRange)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_brewmaster_storm_cyclone')
        and not botTarget:HasModifier('modifier_eul_cyclone')
		then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nDelay, 0)
            if nLocationAoE.count >= 1
            and GetUnitToLocationDistance(bot, nLocationAoE.targetloc) <= nCastRange
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
		end
	end

    if Fu.IsValidHero(botTarget)
    and Fu.CanCastOnNonMagicImmune(botTarget)
    and Fu.IsInRange(bot, botTarget, nCastRange)
    and (not isInLaningPhase or (isInLaningPhase and Fu.GetManaAfter(EMP:GetManaCost()) > 0.5) or Fu.GetHP(botTarget) < 0.5)
    and botTarget:HasModifier(modifier_invoker_tornado)
    then
        return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(botTarget, nDelay)
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderAlacrity()
    if not X.CanAbilityPossiblyBeCasted(Alacrity)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

	local nCastRange = Fu.GetProperCastRange(false, bot, Alacrity:GetCastRange())

    local suitableTarget,kind=require(GetScriptDirectory()..'/FuncLib/systems/attack_buff_value').AlacrityTarget(
        bot,Alacrity,Fu,Fu.IsDoingRoshan(bot)or Fu.IsDoingTormentor(bot))
    if kind==2 then return BOT_ACTION_DESIRE_HIGH,suitableTarget end
    if kind==3 and (bGoingOnSomeone or bInTeamFight)
     and (nEnemyHeroes~=nil and #nEnemyHeroes<=1 or not X.CanAbilityPossiblyBeCasted(ChaosMeteor))then
        return BOT_ACTION_DESIRE_HIGH,suitableTarget
    end
    suitableTarget=suitableTarget or bot

	if Fu.IsPushing(bot)
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        then
			return BOT_ACTION_DESIRE_HIGH, bot
		end

		local nEnemyTowers = bot:GetNearbyTowers(700, true)

		if nEnemyTowers ~= nil and #nEnemyTowers >= 1
        and suitableTarget ~= nil
        then
            local nAttackTarget = suitableTarget:GetAttackTarget()

            if Fu.IsValidBuilding(nAttackTarget)
            and Fu.IsAttacking(suitableTarget)
            and not suitableTarget:HasModifier('modifier_invoker_alacrity')
            then
                return BOT_ACTION_DESIRE_HIGH, suitableTarget
            end
		end
	end

	--对线
	if Fu.IsLaning( bot )
    and bot:GetMana() - Alacrity:GetManaCost() >= saveManaInLaning
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        and bAttacking
        then
			return BOT_ACTION_DESIRE_HIGH, bot
		end
        
        local enemyHero
        if nEnemyHeroes ~= nil and #nEnemyHeroes <=2 and nEnemyHeroes[1] ~= nil then enemyHero = nEnemyHeroes[1] else return BOT_ACTION_DESIRE_NONE, nil end

        if Fu.IsValidHero(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and bAttacking
        and botTarget == enemyHero
		then
            return BOT_ACTION_DESIRE_HIGH, bot, "对线消耗:"..Fu.Chat.GetNormName( enemyHero )
		end
	end

    if Fu.IsFarming(bot)
    then
        if bAttacking
        then
            return BOT_ACTION_DESIRE_HIGH, bot
        end
    end

	if Fu.IsDoingRoshan(bot)
    and suitableTarget ~= nil
	then
		if Fu.IsRoshan(botTarget)
        and Fu.IsInRange(suitableTarget, botTarget, 1000)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, suitableTarget
		end
	end

    if Fu.IsDoingTormentor(bot)
    and suitableTarget ~= nil
	then
		if Fu.IsTormentor(botTarget)
        and Fu.IsInRange(suitableTarget, botTarget, 1000)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, suitableTarget
		end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderCmToTarget(target, nDelay, nTravelDistance, nRadius)
    if (Fu.IsValidHero(target)
        or (Fu.IsValidTarget(target) and (Fu.Unit.IsUnitWithName(target, "roshan") or Fu.Unit.IsUnitWithName(target, "boss")))) -- can be roshan or others
    and Fu.CanCastOnNonMagicImmune(target)
    and not Fu.IsSuspiciousIllusion(target)
    and (not isInLaningPhase or (isInLaningPhase and Fu.GetManaAfter(ChaosMeteor:GetManaCost()) > 0.5) or Fu.GetHP(target) < 0.5)
    and not target:HasModifier('modifier_abaddon_borrowed_time')
    and (Fu.GetHP(target) <= 0.9 and Fu.GetHP(target) > 0.15) or target:GetMovementDirectionStability() >= 0.75
    then
        -- if hero is under temp damage immute control
        if target:HasModifier(modifier_invoker_tornado) then
            if DotaTime() >= AbilityCastedTimes['Tornado'] + TornadoLiftTime - nDelay
            then
                return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(target:GetLocation(), target)
            end
        elseif X.CheckTempModifiers(TempNonMovableModifierNames, target, nDelay) > 0 then
            return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(target:GetLocation(), target)
        end

        if target:IsStunned()
        or target:IsRooted()
        or target:IsHexed()
        or target:IsChanneling()
        or X.IsUnderLongDurationStun(target) then
            if Fu.IsRunning(target) then
                return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(target, nDelay)
            end
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nTravelDistance, nRadius, nDelay, 0)
        if nLocationAoE.count >= 2 then
            return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(nLocationAoE.targetloc, target)
        end
        return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(Fu.GetCorrectLoc(target, nDelay), target)
    end

    return 0, nil
end

function X.ConsiderChaosMeteor()
    if not X.CanAbilityPossiblyBeCasted(ChaosMeteor)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = Fu.GetProperCastRange(false, bot, ChaosMeteor:GetCastRange())
    local nLandTime = ChaosMeteor:GetSpecialValueFloat('land_time')
	local nRadius = ChaosMeteor:GetSpecialValueInt('area_of_effect')
	local nTravelDistance = ChaosMeteor:GetSpecialValueInt('travel_distance')
    -- local nCastPoint = ChaosMeteor:GetCastPoint()
    -- local nManaCost = ChaosMeteor:GetManaCost()
    local nDelay = nLandTime -- + nCastPoint

    if DotaTime() - AbilityCastedTimes['Tornado'] <= TornadoLiftTime - nLandTime then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    if bInTeamFight then
		local nLocationAoE = Fu.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nLocationAoE ~= nil
        and GetUnitToLocationDistance(bot, nLocationAoE) <= nCastRange
        and Fu.GetEnemiesAroundLoc(nLocationAoE, nRadius) >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(nLocationAoE, nil)
		end
    end

    if not bRetreating then
        for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
        do
            if Fu.IsInRange(bot, enemyHero, nCastRange) then
                local desire, target = X.ConsiderCmToTarget(enemyHero, nDelay, nTravelDistance, nRadius)
                if desire > 0 then
                    return desire, target
                end
            end
        end
    end

	if bGoingOnSomeone
    and Fu.IsValidTarget(botTarget)
    and bAttacking
    and Fu.IsInRange(bot, botTarget, nCastRange)
	then
        local desire, target = X.ConsiderCmToTarget(botTarget, nDelay, nTravelDistance, nRadius)
        if desire > 0 then
            return desire, target
        end
	end

	--推进时对小兵用
	-- if ( Fu.IsPushing( bot ) or Fu.IsDefending( bot ) or Fu.IsFarming( bot ) )
    -- and Fu.IsAllowedToSpam( bot, nManaCost * 0.8 )
    -- and bot:GetLevel() <= 18 then
    --     if (nAllyHeroes == nil or #nAllyHeroes == 0) and (nEnemyHeroes == nil or #nEnemyHeroes == 0) then
    --         local laneCreepList = bot:GetNearbyLaneCreeps( 1400, true )
    --         if #laneCreepList >= 5
    --             and Fu.IsValid( laneCreepList[1] )
    --             and not laneCreepList[1]:HasModifier( "modifier_fountain_glyph" )
    --         then
    --             local locationAoEHurt = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
    --             if locationAoEHurt.count >= 4
    --             then
    --                 return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(locationAoEHurt.targetloc, nil)
    --             end
    --         end
    --     end
    -- end

	--对线
	if Fu.IsLaning( bot ) then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1400, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 5
        then
			local locationAoEKill = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 500 )
			if locationAoEKill.count >= 3 then
				return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(locationAoEKill.targetloc, nil)
			end
		end

        local enemyHero
        if nEnemyHeroes ~= nil and #nEnemyHeroes <=2 and nEnemyHeroes[1] ~= nil then enemyHero = nEnemyHeroes[1] else return BOT_ACTION_DESIRE_NONE, nil end

        if Fu.IsValidHero(enemyHero)
        and bAttacking
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and Fu.IsInRange(bot, enemyHero, nCastRange)
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and Fu.GetHP(enemyHero) <= 0.8
		then
            if Fu.IsRunning(enemyHero) then
                return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(Fu.GetCorrectLoc(enemyHero, nDelay), enemyHero)
            else
                return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(enemyHero:GetLocation(), enemyHero)
            end
		end
	end

    if Fu.IsDoingRoshan(bot) then
		if Fu.IsRoshan(botTarget)
		and Fu.IsInRange(bot, botTarget, nCastRange)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(botTarget:GetLocation(), botTarget)
		end
	end

    if Fu.IsDoingTormentor(bot) then
		if Fu.IsTormentor(botTarget)
		and Fu.IsInRange(bot, botTarget, 700)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH, X.AdjustCMLocation(botTarget:GetLocation(), botTarget)
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- 稍微调整陨石目标位置，吃多一点砸中和滚中的伤害。也能让石头多滚一会，多一点时间切/放其他技能连击
function X.AdjustCMLocation(loc, target)
    if target == nil or Fu.IsChasingTarget(bot, target) then
        return loc
    end

    local deltaDistance = 250
    local distance = GetUnitToUnitDistance(bot, target)
    -- 往自己这边跑，则往身前放
    if OhaFacing.Check(target, bot:GetLocation(), 20 ) and Fu.IsRunning( target ) and distance < deltaDistance then
        return Utils.GetOffsetLocationTowardsTargetLocation(target:GetLocation(), bot:GetLocation(), distance + 120)
    end

    if distance < deltaDistance + 50 then
        return loc
    end
    return Utils.GetOffsetLocationTowardsTargetLocation(loc, bot:GetLocation(), deltaDistance)
end

function X.CheckTempModifiers(modifierNames, botTarget, nDelay)
    local countMo = 0
    if botTarget == nil then return BOT_ACTION_DESIRE_NONE, countMo end

    for _, mName in pairs(modifierNames) do
        if botTarget:HasModifier(mName) then
            countMo = countMo + 1
            local remaining = Fu.GetModifierTime(botTarget, mName)
            log("%s - Target has modifier %s, the remaining time: %s seconds, delay: %s", DotaTime(), mName, remaining, nDelay)
            if remaining > 0 and remaining <= nDelay
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end
    -- if no such modifiers, should be ok to directly cast ability.
    if countMo == 0 then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

-- 7.39 facet changed
function X.ConsiderCataclysm()
    if not X.CanAbilityPossiblyBeCasted(Cataclysm) then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local desire, _ = X.GoodTimeToUseCataclysmGlobally()
    if desire > 0 then
        return BOT_ACTION_DESIRE_HIGH, 0
    end

    local nCastPoint = Sunstrike:GetCastPoint()
    local nDelay = Sunstrike:GetSpecialValueFloat('delay') + nCastPoint

    if bGoingOnSomeone
    then
        -- if Fu.IsValidHero(botTarget) then
        --     -- if hero is already under control
        --     local tornadoTime = Fu.GetModifierTime( botTarget, modifier_invoker_tornado )
        --     if tornadoTime > 0 and tornadoTime <= nDelay then
        --         return BOT_ACTION_DESIRE_HIGH, 0
        --     elseif X.CheckTempModifiers(TempNonMovableModifierNames, botTarget, nDelay) > 0 then
        --         return BOT_ACTION_DESIRE_HIGH, 0
        --     end
        -- end

        if Fu.IsValidHero(botTarget)
        and Fu.GetHP(botTarget) <= 0.85
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_brewmaster_storm_cyclone')
        and not botTarget:HasModifier('modifier_eul_cyclone')
        and not botTarget:HasModifier(modifier_invoker_tornado)
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not botTarget:HasModifier('modifier_item_aeon_disk_buff')
        and (X.IsUnderLongDurationStun(botTarget)
            or botTarget:IsStunned()
            or botTarget:IsRooted())
        then
            return BOT_ACTION_DESIRE_HIGH, 0
        end

    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.GoodTimeToUseCataclysmGlobally()
    local nDamage = Sunstrike:GetSpecialValueInt('damage')
    local nCastPoint = Sunstrike:GetCastPoint()
    local nDelay = Sunstrike:GetSpecialValueFloat('delay') + nCastPoint

    for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
    do
        -- 敌人可以被大天火击杀
        if Fu.IsValidHero(enemyHero)
        and nDamage * 2 > enemyHero:GetHealth()
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and (X.IsUnderLongDurationStun(enemyHero)
            or enemyHero:IsStunned()
            or enemyHero:IsRooted())
        then
            -- if Fu.IsValidHero(botTarget) then
            --     -- if hero is already under control
            --     local tornadoTime = Fu.GetModifierTime( botTarget, modifier_invoker_tornado )
            --     if tornadoTime > 0 and tornadoTime <= nDelay then
            --         return BOT_ACTION_DESIRE_HIGH, 0
            --     elseif X.CheckTempModifiers(TempNonMovableModifierNames, botTarget, nDelay) > 0 then
            --         return BOT_ACTION_DESIRE_HIGH, 0
            --     end
            -- end

            return BOT_ACTION_DESIRE_HIGH, 0
        end

        -- 不能被即可击杀，但是被大招控制了
        if Fu.IsValidHero(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_brewmaster_storm_cyclone')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_eul_cyclone')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not enemyHero:HasModifier('modifier_item_aeon_disk_buff')
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and (X.IsUnderLongDurationStun(enemyHero)
            or enemyHero:IsStunned()
            or enemyHero:IsRooted())
        then
            return BOT_ACTION_DESIRE_HIGH, 0
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- 敌人被长时间大招固定控制
function X.IsUnderLongDurationStun(enemyHero)
    return enemyHero:HasModifier('modifier_bane_fiends_grip')
    or enemyHero:HasModifier('modifier_legion_commander_duel')
    or enemyHero:HasModifier('modifier_enigma_black_hole_pull')
    or enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
    or enemyHero:HasModifier('modifier_magnataur_reverse_polarity')
    or enemyHero:HasModifier('modifier_tidehunter_ravage')
end

function X.ConsiderSunstrike()
    if not X.CanAbilityPossiblyBeCasted(Sunstrike)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    -- Don't waste sunstrike while enemies are lifted by our Tornado
    if DotaTime() - (AbilityCastedTimes['Tornado'] or 0) <= (TornadoLiftTime or 0) then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nDelay = Sunstrike:GetSpecialValueFloat('delay')
    local nDamage = Sunstrike:GetSpecialValueInt('damage')
    local nAttackRange = bot:GetAttackRange()

    local nAllEnemyHeroes = GetUnitList(UNIT_LIST_ENEMY_HEROES)
    for _, enemyHero in pairs(nAllEnemyHeroes)
    do
        if Fu.IsValidHero(enemyHero)
        and enemyHero:CanBeSeen()
        and not Fu.IsSuspiciousIllusion(enemyHero)
        and Fu.CanCastOnNonMagicImmune(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_brewmaster_storm_cyclone')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_eul_cyclone')
        and not enemyHero:HasModifier(modifier_invoker_tornado)
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not enemyHero:HasModifier('modifier_item_aeon_disk_buff')
        then
            -- Stability-adjusted delay: erratic targets get shorter prediction time
            local nStability = enemyHero:GetMovementDirectionStability()
            local nAdjustedDelay = RemapValClamped(nStability, 0.0, 1.0, 0.0, nDelay)
            local eta = nAdjustedDelay
            local held=require(GetScriptDirectory()..'/FuncLib/systems/control_chain').Remaining(enemyHero)
            if held>nDelay+Sunstrike:GetCastPoint()+.1 then
                return BOT_ACTION_DESIRE_HIGH,enemyHero:GetLocation()
            end

            -- TP interrupt: enemy channeling TP with low HP
            if enemyHero:HasModifier('modifier_teleporting') then
                local remaining = Fu.GetModifierTime(enemyHero, 'modifier_teleporting')
                if remaining ~= nil and remaining > nDelay + 0.05 then
                    if nDamage > enemyHero:GetHealth() then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                    end

                end
            end

            -- Kill snipe: enemy outside attack range with lethal HP (pure damage, no resist)
            if nDamage > enemyHero:GetHealth()
            and GetUnitToUnitDistance(bot, enemyHero) > nAttackRange + 50
            then
                return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemyHero, nDelay)
            end

            -- Assist: ally fighting the enemy nearby, sunstrike adds damage
            if #Fu.GetHeroesNearLocation(false, enemyHero:GetLocation(), 600) >= 1
            and GetUnitToUnitDistance(bot, enemyHero) > nAttackRange + 50
            and Fu.GetHP(enemyHero) < 0.4
            and nStability>.85
            then
                return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemyHero, nDelay)
            end
        end
    end

    -- Roshan/Tormentor: extra damage while fighting
    if Fu.IsDoingRoshan(bot) and Fu.IsRoshan(botTarget) and bAttacking then
        return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
    end
    if Fu.IsDoingTormentor(bot) and Fu.IsTormentor(botTarget) and bAttacking then
        return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderForgeSpirit()
    if not X.CanAbilityPossiblyBeCasted(ForgeSpirit)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if bGoingOnSomeone
	then
		if Fu.IsValidTarget(botTarget)
        and Fu.IsInRange(bot, botTarget, 1200)
		then
            return BOT_ACTION_DESIRE_HIGH
		end
	end
    
    if (Fu.IsLaning( bot ) or Fu.IsFarming(bot))
    and bAttacking
    and bot:GetMana() - ForgeSpirit:GetManaCost() >= saveManaInLaning
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	if Fu.IsPushing(bot) or Fu.IsDefending(bot)
	then
        if bAttacking
        then
            return BOT_ACTION_DESIRE_HIGH
        end
	end

	if Fu.IsDoingRoshan(bot)
	then
		if Fu.IsRoshan(botTarget)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if Fu.IsDoingTormentor(bot)
	then
		if Fu.IsTormentor(botTarget)
        and bAttacking
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

-- Share native Ice Wall geometry with every compatible caster, including Spell Steal.
function X.IceWallCovers(location)
 return require(GetScriptDirectory()..'/FuncLib/systems/unit_cast_form').IceWallCovers(bot,IceWall,location)
end

function X.ConsiderIceWall()
    local ordinary = math.floor(IceWall:GetBehavior()/4)%2==1
    if not X.CanAbilityPossiblyBeCasted(IceWall)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nSpawnDistance = IceWall:GetSpecialValueInt('wall_place_distance')
    local nSimpleIceWallCheckDistance = 300
    local nCastRange = 300
    local nRadius = 1000

	if bGoingOnSomeone
	then
		if Fu.IsValidHero(botTarget)
        and Fu.IsInRange(bot, botTarget, nSimpleIceWallCheckDistance)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsRunning(botTarget)
        and (not isInLaningPhase or (isInLaningPhase and nBotMP > 0.7) or Fu.GetHP(botTarget) < 0.3)
        and ((ordinary and X.IceWallCovers(botTarget:GetLocation())) or (not ordinary and OhaFacing.Check(bot,botTarget:GetLocation(), 30)))
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not Fu.IsDisabled(botTarget)
		then
            return BOT_ACTION_DESIRE_HIGH
		end

        if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
        and Fu.IsValidHero(nEnemyHeroes[1])
        and X.CheckTempModifiers(TempNonMovableModifierNames, nEnemyHeroes[1], 1) > 0
        and Fu.IsInRange(bot, nEnemyHeroes[1], nSimpleIceWallCheckDistance)
        and (not isInLaningPhase or (isInLaningPhase and nBotMP > 0.7) or Fu.GetHP(nEnemyHeroes[1]) < 0.3)
        and Fu.CanCastOnNonMagicImmune(nEnemyHeroes[1])
        and ((ordinary and X.IceWallCovers(nEnemyHeroes[1]:GetLocation())) or (not ordinary and OhaFacing.Check(bot,nEnemyHeroes[1]:GetLocation(), 30))) then
            return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetLocation()
        end
	end

    if bInTeamFight then
        if not ordinary then
            local location=Fu.GetAoeEnemyHeroLocation(bot,nCastRange,nRadius,2)
            if location~=nil then return BOT_ACTION_DESIRE_HIGH,location end
        end
        local covered=0
        for _,enemy in ipairs(nEnemyHeroes or {})do
            if Fu.IsValidHero(enemy) and enemy:CanBeSeen()
            and Fu.CanCastOnNonMagicImmune(enemy) and not Fu.IsSuspiciousIllusion(enemy)
            and X.IceWallCovers(enemy:GetLocation()) then covered=covered+1 end
        end
        if ordinary and covered>=2 then return BOT_ACTION_DESIRE_HIGH end
        if nEnemyHeroes ~= nil then
            for _, enemyHero in pairs(nEnemyHeroes) do
                if Fu.IsValidHero(enemyHero)
                and Fu.CanCastOnNonMagicImmune(enemyHero)
                and Fu.IsInRange(bot, enemyHero, nSimpleIceWallCheckDistance)
                and (not ordinary or not Fu.IsSuspiciousIllusion(enemyHero))
                and (not ordinary or X.IceWallCovers(enemyHero:GetLocation())) then
                    return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(enemyHero, 0.5)
                end
                if X.CheckTempModifiers(TempNonMovableModifierNames, enemyHero, 1) > 0
                and Fu.IsInRange(bot, enemyHero, nSimpleIceWallCheckDistance)
                and Fu.CanCastOnNonMagicImmune(enemyHero)
                and ((ordinary and X.IceWallCovers(enemyHero:GetLocation())) or (not ordinary and OhaFacing.Check(bot,enemyHero:GetLocation(), 30))) then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end
        end
    end

    if bRetreating
	then
        if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
        and Fu.IsValidHero(nEnemyHeroes[1])
        and Fu.IsInRange(bot, nEnemyHeroes[1], nSimpleIceWallCheckDistance)
        and Fu.CanCastOnNonMagicImmune(nEnemyHeroes[1])
        and Fu.IsChasingTarget(nEnemyHeroes[1], bot)
        and bot:WasRecentlyDamagedByAnyHero(2)
        and not Fu.IsSuspiciousIllusion(nEnemyHeroes[1])
        and not Fu.IsDisabled(nEnemyHeroes[1])
        and (nBotHP < 0.6 or Fu.GetTotalEstimatedDamageToTarget(nEnemyHeroes, bot) > bot:GetHealth())
        and not isInLaningPhase
        and ((ordinary and X.IceWallCovers(nEnemyHeroes[1]:GetLocation())) or (not ordinary and OhaFacing.Check(bot,Fu.GetTeamFountain(), 30))) -- ordinary wall must cover the observed pursuer
		then
            return BOT_ACTION_DESIRE_HIGH
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderDeafeningBlast()
    if not X.CanAbilityPossiblyBeCasted(DeafeningBlast)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end
    
	local nCastRange = Fu.GetProperCastRange(false, bot, DeafeningBlast:GetCastRange())
    local nCastPoint = DeafeningBlast:GetCastPoint()
    local nDamage = DeafeningBlast:GetSpecialValueInt('damage')
	local nRadius = DeafeningBlast:GetSpecialValueInt('radius_end')
    local nSpeed = DeafeningBlast:GetSpecialValueInt('travel_speed')

    if (nSpeed == nil) then
        nSpeed = 1000
    end
    
    local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

    if Fu.IsInTeamFight(bot, 1500)
    -- and not ChaosMeteor:IsFullyCastable() -- 等陨石进cd了再考虑用推波
    then
        local nInRangeEnemy = Fu.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

        local targetloc = Fu.GetCenterOfUnits(nInRangeEnemy)
		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
        and not Fu.IsLocationInChrono(targetloc)
        and GetUnitToLocationDistance(bot, targetloc) <= nCastRange
        then
            return BOT_ACTION_DESIRE_HIGH, targetloc
		end
	end

    if bGoingOnSomeone then
		if Fu.IsValidHero(botTarget)
        and Fu.CanCastOnNonMagicImmune(botTarget)
        and Fu.IsInRange(bot, botTarget, nCastRange)
        and (not isInLaningPhase or (isInLaningPhase and Fu.GetManaAfter(DeafeningBlast:GetManaCost()) > 0.5) or Fu.GetHP(botTarget) < 0.5)
        and not Fu.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_brewmaster_storm_cyclone')
        and not botTarget:HasModifier('modifier_eul_cyclone')
        and (botTarget:HasModifier("modifier_invoker_chaos_meteor_burn") or (
            OhaFacing.Check(bot,botTarget:GetLocation(), 30)
            and #nAllyHeroes >= #nEnemyHeroes
        ))
		then
            -- if hero is already under control
            local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint

            if botTarget:HasModifier(modifier_invoker_tornado) then
                if DotaTime() >= AbilityCastedTimes['Tornado'] + TornadoLiftTime - nDelay
                then
                    return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
                end
            elseif X.CheckTempModifiers(TempNonMovableModifierNames, botTarget, nDelay) > 0 then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
            end

            if Fu.IsRunning(botTarget) then
                return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(botTarget, nDelay)
            end
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if bRetreating
    and Fu.IsValidHero(nEnemyHeroes[1])
    and Fu.IsChasingTarget(nEnemyHeroes[1], bot)
    and bot:WasRecentlyDamagedByAnyHero(2)
    and Fu.IsInRange(bot, nEnemyHeroes[1], nCastRange - 300) then
        return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetLocation()
	end

	--击杀
	for _, npcEnemy in pairs( nEnemyHeroes )
	do
		if Fu.IsValidHero( npcEnemy )
			and Fu.CanCastOnNonMagicImmune( npcEnemy )
			and Fu.Utils.IsWithoutSpellShield( npcEnemy )
			and Fu.CanKillTarget( npcEnemy, nDamage, DAMAGE_TYPE_MAGICAL )
		then
            -- if hero is already under control
            local nDelay = (GetUnitToUnitDistance(bot, npcEnemy) / nSpeed) + nCastPoint
			return BOT_ACTION_DESIRE_HIGH, Fu.GetCorrectLoc(npcEnemy, nDelay)
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function ConsiderFirstSpell()
    if bot:GetLevel() == 1
    then
        if Quas:IsTrained()
            and not X.IsAbilityAvailableOnSlots(ColdSnap)
        then
            X.InvokeSpell(Quas, Quas, Quas)
        elseif Wex:IsTrained()
            and not X.IsAbilityAvailableOnSlots(EMP)
        then
            X.InvokeSpell(Wex, Wex, Wex)
        elseif Exort:IsTrained()
            and not X.IsAbilityAvailableOnSlots(Sunstrike)
        then
            X.InvokeSpell(Exort, Exort, Exort)
        end

        return
    end
end

function X.InvokeActualSpell(ability)
    local abilityName

    if type(ability) == "string" and ability == 'Cataclysm' then
        abilityName = ability
    else
        abilityName = ability:GetName()
    end

    log('%s - Invoker going to invoke %s', DotaTime(), abilityName)

    if abilityName == Cataclysm or ability == Sunstrike then
        X.InvokeSpell(Exort, Exort, Exort)
    elseif ability == DeafeningBlast then
        X.InvokeSpell(Quas, Wex, Exort)
    elseif ability == ChaosMeteor then
        X.InvokeSpell(Exort, Exort, Wex)
    elseif ability == ForgeSpirit then
        X.InvokeSpell(Exort, Exort, Quas)
    elseif ability == Alacrity then
        X.InvokeSpell(Wex, Wex, Exort)
    elseif ability == EMP then
        X.InvokeSpell(Wex, Wex, Wex)
    elseif ability == IceWall then
        X.InvokeSpell(Quas, Quas, Exort)
    elseif ability == GhostWalk then
        X.InvokeSpell(Quas, Quas, Wex)
    elseif ability == Tornado then
        X.InvokeSpell(Wex, Wex, Quas)
    elseif ability == ColdSnap then
        X.InvokeSpell(Quas, Quas, Quas)
    else
        log('[ERROR] Tried to invoke unsupported ability: %s', abilityName)
		log("Stack Trace:", debug.traceback())
    end
    log('%s - Invoker tried to invoke %s', DotaTime(), abilityName)
end

function X.InvokeSpell(Orb1, Orb2, Orb3)
    bot:ActionPush_UseAbility(Invoke)
    bot:ActionPush_UseAbility(Orb1)
    bot:ActionPush_UseAbility(Orb2)
    bot:ActionPush_UseAbility(Orb3)
end

-- Check if the ability is ready to be invoked+casted, including those that are not displayed on the ability panel list.
-- First the bot should consider if it can cast the ability, if not, consider invoke the ability. Secondly, only if bot already has the ability on slots, the bot can then consider casting it - to avoid overridding/conflicting actions.
function X.IsAbilityReadyForInvoke(ability)
    return not X.IsAbilityAvailableOnSlots(ability) and X.CanAbilityPossiblyBeCasted(ability) and Invoke:IsFullyCastable()
end

-- check if the ability is actually castble at the moment without doing anything else.
function X.IsAbilityReadyForCast(ability)
    return X.IsAbilityAvailableOnSlots(ability) and ability:IsFullyCastable()
end

-- check if the ability could be casted if assuming it's available on slots right now, so we can consider invoke it or cast it.
function X.CanAbilityPossiblyBeCasted(_ability)
    local sAbility, tAbility
    if type(_ability) == "string" and _ability == 'Cataclysm' then
        sAbility = _ability
        tAbility = Sunstrike
    else
        sAbility = AbilityNameMap[_ability:GetName()]
        tAbility = _ability
    end

    if not X.HaveElementsTrainedToInvokeAbility(_ability) then return false end
    return tAbility:IsFullyCastable()

end

-- check if Invoker has trained the required basic elements for invoking the spell
function X.HaveElementsTrainedToInvokeAbility(ability)
    if type(ability) == "string" and ability == Cataclysm then
        return bot:HasScepter() and X.HaveElementsTrainedToInvokeAbility(Sunstrike)
    elseif ability == DeafeningBlast then
        return Quas:IsTrained() and Wex:IsTrained() and Exort:IsTrained()
    elseif ability == ChaosMeteor then
        return Wex:IsTrained() and Exort:IsTrained()
    elseif ability == ForgeSpirit then
        return Quas:IsTrained() and Exort:IsTrained()
    elseif ability == Sunstrike then
        return Exort:IsTrained()
    elseif ability == Alacrity then
        return Wex:IsTrained() and Exort:IsTrained()
    elseif ability == EMP then
        return Wex:IsTrained()
    elseif ability == IceWall then
        return Quas:IsTrained() and Exort:IsTrained()
    elseif ability == GhostWalk then
        return Quas:IsTrained() and Wex:IsTrained()
    elseif ability == Tornado then
        return Quas:IsTrained() and Wex:IsTrained()
    elseif ability == ColdSnap then
        return Quas:IsTrained()
    else
        log('[ERROR] Checks invokability on an unsupported ability')
		log("Stack Trace:", debug.traceback())
    end
    
    return nil
end

-- check if the available on the skill slots already
function X.IsAbilityAvailableOnSlots(ability)
    return not ability:IsHidden()
end

-- don't need to worry about the use of refresher here, this only need to keep tracking on the usage of the ability.
function CheckAbilityUsage()
    local abilities = { bot:GetAbilityInSlot(3), bot:GetAbilityInSlot(4) }
    for _, ability in pairs(abilities) do
        -- Empty/transitional slots are not invoked spells. Never index the
        -- per-spell history or divide by a zero cooldown for those handles.
        local sAbility = ability and AbilityNameMap[ability:GetName()]
        local lastCast = sAbility and AbilityCastedTimes[sAbility]
        local cooldown = ability and ability:GetCooldown()
        local detectP = 0.9
        if sAbility and type(lastCast) == 'number' and type(cooldown) == 'number' and cooldown > 0
            and X.IsAbilityAvailableOnSlots(ability) and not ability:IsCooldownReady()
            and ability:GetCooldownTimeRemaining()/cooldown >= detectP then
            local timePassedSinceLastCast = DotaTime() - lastCast
            if timePassedSinceLastCast <= 1 or timePassedSinceLastCast >= cooldown * 0.5 or lastCast == -100 then
                local deltaMana = previouslyRecordedMana - ability:GetManaCost()
                local manaRange = 20
                if bot:GetMana() <= deltaMana + manaRange and bot:GetMana() >= deltaMana - manaRange then
                    if ability == Sunstrike and ability:GetCooldownTimeRemaining() > 50 then sAbility = 'Cataclysm' end
                    log('%s - Invoker just used ability %s, reset the cooldown tracking time.', DotaTime(), sAbility)
                    AbilityCastedTimes[sAbility] = DotaTime()
                end
            end
        end
    end
    previouslyRecordedMana = bot:GetMana()
end

return X
