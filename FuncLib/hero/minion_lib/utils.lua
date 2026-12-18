local U = {}

local nEnemyAncient = GetAncient(GetOpposingTeam())

function U.IsValidUnit(unit)
    return unit ~= nil
        and not unit:IsNull()
        and unit:IsAlive()
        and unit:CanBeSeen()
end

function U.IsValidTarget(unit)
	return U.IsValidUnit(unit)
	   and not unit:IsInvulnerable()
	   and not unit:IsAttackImmune()
end

function U.IsBusy(unit)
	return U.IsValidUnit(unit)
        and (unit:IsUsingAbility()
            or unit:IsCastingAbility()
            or unit:IsChanneling())
end

function U.CantMove(unit)
	return U.IsValidUnit(unit)
        and (unit:IsStunned()
            or unit:IsRooted()
            or unit:IsNightmared()
            or unit:IsInvulnerable() and not unit:HasModifier('modifier_fountain_invulnerability')
			or not unit:GetCurrentMovementSpeed() or unit:GetCurrentMovementSpeed() < 100
            )
end

function U.CanNotUseAbility( unit )
	return not U.IsValidUnit(unit)
			or unit:IsInvulnerable()
			or unit:IsCastingAbility()
			or unit:IsUsingAbility()
			or unit:IsChanneling()
			or unit:IsSilenced()
			or unit:IsStunned()
			or unit:IsHexed()
			or unit:IsNightmared()
			or unit:HasModifier( 'modifier_ringmaster_the_box_buff' )
			or unit:HasModifier( "modifier_doom_bringer_doom" )
			or unit:HasModifier( 'modifier_item_forcestaff_active' )
end


function U.CantAttack(unit)
	return U.IsValidUnit(unit)
        and (unit:IsStunned()
            or unit:IsRooted()
            or unit:IsNightmared()
            or unit:IsDisarmed()
            or unit:IsInvulnerable()
            or unit:GetAttackDamage() <= 0
            )
end

function U.GetWeakestHero(nRadius, thisUnit)
    if not U.IsValidUnit(thisUnit)then return nil end
    local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
    local near=thisUnit:GetNearbyHeroes(nRadius*.5,true,BOT_MODE_NONE)or{}
    local function Real(list)
        local out={}
        for _,u in ipairs(list)do
            if U.IsValidTarget(u)and not Fu.IsSuspiciousIllusion(u)then out[#out+1]=u end
        end
        return U.GetWeakest(out)
    end
    local target=Real(near);if target then return target end
    -- Nearby copies must not prevent looking for a body in the original leash.
    local full=thisUnit:GetNearbyHeroes(nRadius,true,BOT_MODE_NONE)or{}
    target=Real(full);if target then return target end
    -- If no reachable body exists, retain the original defensive copy fallback.
    return U.GetWeakest(#near>0 and near or full)
end

function U.GetWeakestCreep(nRadius, hMinionUnit)
    if U.IsValidUnit(hMinionUnit)
    then
        local nCreeps = hMinionUnit:GetNearbyCreeps(nRadius * 0.5, true) or {}

        if #nCreeps == 0
        then
            nCreeps = hMinionUnit:GetNearbyCreeps(nRadius, true) or {}
        end

        return U.GetWeakest(nCreeps)
    end

    return nil
end

function U.GetWeakestTower(nRadius, hMinionUnit)
    if U.IsValidUnit(hMinionUnit)
    then
        if U.IsValidTarget(nEnemyAncient)
        and GetUnitToUnitDistance(hMinionUnit, nEnemyAncient) <= nRadius
        then
            return nEnemyAncient
        end

		local nTowers = hMinionUnit:GetNearbyTowers(nRadius, true)
        if nTowers == nil or #nTowers == 0
        then
			nTowers = hMinionUnit:GetNearbyBarracks(nRadius, true)
            if nTowers == nil or #nTowers == 0
            then
                nTowers = hMinionUnit:GetNearbyFillers(nRadius, true)
            end
        end

        return U.GetWeakest(nTowers or {})
    end

	return nil
end

function U.GetWeakest(unitList)
	local target = nil
	local minKillTime = 10000

	if #unitList > 0
	then
		for i = 1, #unitList
		do
			local unit = unitList[i]
			if U.IsValidTarget(unit)
			and not U.IsNotAllowedToAttack(unit)
			then
				local killUnitTime = unit:GetHealth() / unit:GetActualIncomingDamage( 3000, DAMAGE_TYPE_PHYSICAL )
				if killUnitTime < minKillTime
				then
					target = unit
					minKillTime = killUnitTime
				end
			end
		end
	end

	return target
end

function U.IsNotAllowedToAttack(unit)
	local unit_name = unit:GetUnitName()
	return unit_name == '#DOTA_OutpostName_North'
		or unit_name == '#DOTA_OutpostName_South'
		or unit_name == 'npc_dota_unit_twin_gate'
end

function U.IsTargetedByHero(unit)
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if U.IsValidUnit(enemy)
		and enemy:IsHero()
		and GetUnitToUnitDistance( unit, enemy ) <= enemy:GetAttackRange() + 300
		and enemy:GetAttackTarget() == unit
		then
			return true
		end
	end

	return false
end

function U.IsTargetedByTower(unit)
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_BUILDINGS))
	do
		if U.IsValidUnit(enemy)
		and enemy:IsTower()
		and GetUnitToUnitDistance( unit, enemy ) <= enemy:GetAttackRange() + 300
		and enemy:GetAttackTarget() == unit
		then
			return true
		end
	end

	return false
end

function U.IsTargetedByCreep(unit)
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS))
	do
		if U.IsValidUnit(enemy)
		and enemy:IsCreep()
		and GetUnitToUnitDistance( unit, enemy ) <= enemy:GetAttackRange() + 300
		and enemy:GetAttackTarget() == unit
		then
			return true
		end
	end

    for _, enemy in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS))
	do
		if U.IsValidUnit(enemy)
		and enemy:IsCreep()
		and GetUnitToUnitDistance( unit, enemy ) <= enemy:GetAttackRange() + 300
		and enemy:GetAttackTarget() == unit
		then
			return true
		end
	end

	return false
end

function U.IsShamanFowlPlayChicken(unit)
	if unit:GetUnitName() == 'npc_dota_hero_shadow_shaman'
	and unit:IsIllusion()
	and unit:IsHexed()
	then
		return true
	end

	return false
end

-- Init Spells
-- Resolve the actual controlled unit's ability by identity, never its filtered-list index.
function U.GetNamedAbility(unit, name)
    if unit == nil or unit:IsNull() then return nil end
    if unit.GetAbilityByName then
        local ability = unit:GetAbilityByName(name)
        if ability and not ability:IsNull() and ability:GetName() == name then return ability end
    end
    for slot = 0, 23 do
        local ability = unit:GetAbilityInSlot(slot)
        if ability and not ability:IsNull() and ability:GetName() == name then return ability end
    end
    return nil
end

function U.InitiateAbility(unit)
    if unit ~= nil and not unit:IsNull()
    then
        unit.abilities = {}
		for i = 0, 23
		do
			local ability = unit:GetAbilityInSlot(i)
			if ability and ability:GetName()~='twin_gate_portal_warp' and not ability:IsHidden() and not ability:IsPassive() then
				unit.abilities[#unit.abilities+1] = ability
			end
		end
    end
end

-- Unit Names

function U.IsAttackingWard(unit)
	local unit_name = unit:GetUnitName()
    return string.find(unit_name, 'npc_dota_shadow_shaman_ward')
		or string.find(unit_name, 'npc_dota_venomancer_plague_ward')
		or string.find(unit_name, 'npc_dota_witch_doctor_death_ward')
end

function U.CantBeControlled(unit)
    local unit_name = unit:GetUnitName()
    -- Native looping audio helpers are not selectable/controllable units.
    if unit_name=='npc_dota_looping_sound'then return true end
    -- Spawn callbacks may precede visibility/modifier replication.
    if not unit:CanBeSeen()then return true end
    -- Native Haunt bodies chase automatically; ordinary Manta/Rune illusions stay controllable.
    if unit:IsHero()and unit:IsIllusion()and(unit:HasModifier('modifier_spectre_haunt')or unit:HasModifier('modifier_spectre_shadow_step_illusion'))then return true end
    if unit:IsHero()and unit:IsIllusion()then
        -- The server can certify native autonomous copies even when their
        -- engine-owned modifier is unavailable through the Bot modifier API.
        local marker=unit:GetAbilityByName('generic_hidden')
        if marker and not marker:IsNull()and marker:IsHidden()and marker:GetLevel()==3 then return true end
        local now=DotaTime();local first=unit._ohaControlledFirstSeen
        if not first then first=now;unit._ohaControlledFirstSeen=first end
        local owner=GetBot and GetBot();local a=owner and owner:GetCurrentActiveAbility()
        local recent=owner and owner._ohaAcceptedAbilityOrderSpell
        local recentName=recent and not recent:IsNull()and recent:GetName()
        local age=now-(owner and owner._ohaAbilityOrderAt or -999)
        local nativeHaunt=a and not a:IsNull()and(a:GetName()=='spectre_haunt'or a:GetName()=='spectre_shadow_step'or a:GetName()=='spectre_reality')
        -- Haunt can finish before its first illusion callback acquires the modifier.
        -- A later Manta order replaces the receipt, preserving ordinary illusion control.
        if nativeHaunt or(age>=0 and age<=.9 and(recentName=='spectre_haunt'or recentName=='spectre_shadow_step'or recentName=='spectre_reality'))then return true end
        local pending=owner and owner._ohaPendingChannel
        local grip=a and not a:IsNull()and a:GetName()=='bane_fiends_grip'
        local queued=pending and pending.expires and pending.expires>=now and pending.ability
            and not pending.ability:IsNull()and pending.ability:GetName()=='bane_fiends_grip'
        -- The native clone's first callback can precede its mirrored modifier/channel.
        -- Only a newly seen illusion during its owner's Grip startup receives this short hold.
        if now-first<=.75 and(grip or queued)then return true end
    end
	return unit:HasModifier('modifier_bane_fiends_grip_illusion')
        or unit:HasModifier('modifier_bane_fiends_grip_illusion_can_only_channel')
        -- Native Scepter clones must finish their own startup before IsChanneling becomes true.
        -- These modifiers also cover stolen/copied forms; ordinary illusions remain controllable.
        or unit_name == 'npc_dota_unit_roshans_banner' -- Native autonomous banner; no movement/attack control.
        or unit_name == "npc_dota_zeus_cloud"
        or unit_name == "npc_dota_beastmaster_hawk" -- Native autonomous orbit/dive unit; Bot API rejects movement/control.
        or unit_name == "npc_dota_unit_tidehunter_anchor" -- Engine-owned tether anchor; cannot move, attack, or cast.
        or unit_name == "npc_dota_grimstroke_ink_creature" -- Native spell tracker; Bot API rejects control.
        or unit_name == "npc_dota_largo_frogling" -- Engine-driven spell/cosmetic unit; no controllable attack or skill.
        or unit_name:find('^npc_dota_tinker_turret%d*$') -- Native autonomous turret: Bot API rejects control.
		or string.find(unit_name, 'npc_dota_unit_tombstone')
		or string.find(unit_name, 'npc_dota_pugna_nether_ward')
		or string.find(unit_name, 'npc_dota_techies')
		or unit_name == "npc_dota_rattletrap_cog"
		or unit_name == "npc_dota_rattletrap_rocket"
		or unit_name == "npc_dota_broodmother_web"
		or unit_name == "npc_dota_unit_undying_zombie"
		or unit_name == "npc_dota_unit_undying_zombie_torso"
		or unit_name == "npc_dota_weaver_swarm"
		or unit_name == "npc_dota_death_prophet_torment"
		or unit_name == "npc_dota_gyrocopter_homing_missile"
		or unit_name == "npc_dota_plasma_field"
		or unit_name == "npc_dota_wisp_spirit"
		or unit_name == "npc_dota_beastmaster_axe"
		or unit_name == "npc_dota_troll_warlord_axe"
		or unit_name == "npc_dota_phoenix_sun"
		or unit_name == "npc_dota_treant_eyes"
		or unit_name == "npc_dota_clinkz_skeleton_archer"
		or unit_name == "dota_death_prophet_exorcism_spirit"
		or unit_name == "npc_dota_dark_willow_creature"
		or (unit_name == "npc_dota_hero_hoodwink" and unit:HasModifier('modifier_hoodwink_sharpshooter_windup'))
end

function U.IsMinionWithNoSkill(unit)
    local unit_name = unit:GetUnitName()
	return string.find(unit_name, 'eidolon')
		-- or unit_name == "npc_dota_lesser_eidolon"
		-- or unit_name == "npc_dota_eidolon"
		-- or unit_name == "npc_dota_greater_eidolon"
		-- or unit_name == "npc_dota_dire_eidolon"
		or unit_name == "npc_dota_furion_treant"
		or unit_name == "npc_dota_furion_treant_large"
		or unit_name == "npc_dota_invoker_forged_spirit"
		or unit_name == "npc_dota_broodmother_spiderling"
		or unit_name == "npc_dota_broodmother_spiderite"
		or unit_name == "npc_dota_wraith_king_skeleton_warrior"
		or unit_name == "npc_dota_beastmaster_greater_boar"
		or unit_name == "npc_dota_dark_troll_warlord_skeleton_warrior"
		or string.find(unit_name, 'npc_dota_warlock')
		or string.find(unit_name, 'npc_dota_beastmaster_boar')
		or string.find(unit_name, 'npc_dota_lycan_wolf')
		or string.find(unit_name, 'npc_dota_neutral_kobold')
		or string.find(unit_name, 'npc_dota_creep_goodguys')
		or string.find(unit_name, 'npc_dota_goodguys_siege')
		or string.find(unit_name, 'npc_dota_creep_badguys')
		or string.find(unit_name, 'npc_dota_badguys_siege')
		or string.find(unit_name, 'npc_dota_necronomicon_warrior')

		-- or string.find(unit_name, 'npc_dota_neutral')
		or unit_name == "npc_dota_neutral_centaur_outrunner"
		or unit_name == "npc_dota_neutral_fel_beast"
		or unit_name == "npc_dota_neutral_polar_furbolg_champion"
		or unit_name == "npc_dota_neutral_ogre_mauler"
		or unit_name == "npc_dota_neutral_giant_wolf"
		or unit_name == "npc_dota_neutral_alpha_wolf"
		or unit_name == "npc_dota_neutral_wildkin"
		or unit_name == "npc_dota_neutral_jungle_stalker"
		or unit_name == "npc_dota_neutral_elder_jungle_stalker"
		or unit_name == "npc_dota_neutral_prowler_acolyte"
		or unit_name == "npc_dota_neutral_rock_golem"
		or unit_name == "npc_dota_neutral_granite_golem"
		or unit_name == "npc_dota_neutral_small_thunder_lizard"
		or unit_name == "npc_dota_neutral_gnoll_assassin"
		or unit_name == "npc_dota_neutral_ghost"
		or unit_name == "npc_dota_wraith_ghost"
		or unit_name == "npc_dota_neutral_dark_troll"
		or unit_name == "npc_dota_neutral_forest_troll_berserker"
		or unit_name == "npc_dota_neutral_harpy_scout"
		or unit_name == "npc_dota_neutral_black_drake"
		or unit_name == "npc_dota_neutral_tadpole"
end

-- Actual neutral capabilities can differ from the old name lists.
-- Cached per real unit: no new global scan or repeated 24-slot loop.
function U.HasActiveNeutralSkill(unit)
 if not unit:GetUnitName():find('^npc_dota_neutral_')and unit:GetUnitName()~='npc_dota_beastmaster_thunderhide'then return false end
 if unit._ohaActiveNeutralSkill~=nil then return unit._ohaActiveNeutralSkill end
 local active=false
 for slot=0,23 do local a=unit:GetAbilityInSlot(slot)
  if a and not a:IsNull()and a:GetName()~='twin_gate_portal_warp'and not a:IsHidden()and not a:IsPassive()and a:GetLevel()>0 then active=true;break end
 end
 unit._ohaActiveNeutralSkill=active;return active
end
function U.IsMinionWithSkill(unit)
    if U.HasActiveNeutralSkill(unit)then return true end
    local unit_name = unit:GetUnitName()
	return unit_name == "npc_dota_neutral_centaur_khan"
		or unit_name == "npc_dota_neutral_polar_furbolg_ursa_warrior"
		or unit_name == "npc_dota_neutral_mud_golem"
		or unit_name == "npc_dota_neutral_mud_golem_split"
		or unit_name == "npc_dota_neutral_mud_golem_split_doom"
		or unit_name == "npc_dota_neutral_ogre_magi"
		or unit_name == "npc_dota_neutral_enraged_wildkin"
		or unit_name == "npc_dota_neutral_satyr_soulstealer"
		or unit_name == "npc_dota_neutral_satyr_hellcaller"
		or unit_name == "npc_dota_neutral_prowler_shaman"
		or unit_name == "npc_dota_neutral_big_thunder_lizard"
		or unit_name == "npc_dota_neutral_dark_troll_warlord"
		or unit_name == "npc_dota_neutral_satyr_trickster"
		or unit_name == "npc_dota_neutral_forest_troll_high_priest"
		or unit_name == "npc_dota_neutral_harpy_storm"
		or unit_name == "npc_dota_neutral_black_dragon"
		or unit_name == "npc_dota_neutral_warpine_raider"
		or unit_name == "npc_dota_neutral_froglet_mage"
		or unit_name == "npc_dota_neutral_froglet"
		or unit_name == "npc_dota_neutral_grown_frog_mage"
		or unit_name == "npc_dota_neutral_grown_frog"
		or unit_name == "npc_dota_neutral_ancient_frog_mage"
		or unit_name == "npc_dota_neutral_ancient_frog"
		or string.find(unit_name, 'npc_dota_necronomicon_archer')
end

function U.IsFrozeSigil(unit)
    local unit_name = unit:GetUnitName()
	return string.find(unit_name, 'npc_dota_tusk_frozen_sigil')
end

function U.IsHawk(unit)
    local unit_name = unit:GetUnitName()
	return unit_name == "npc_dota_scout_hawk"
		or string.find(unit_name, 'npc_dota_beastmaster_hawk')
		or unit_name == "npc_dota_greater_hawk"
end

function U.IsTornado(unit)
    local unit_name = unit:GetUnitName()
	return unit_name == "npc_dota_enraged_wildkin_tornado"
end

function U.IsHealingWard(unit)
    local unit_name = unit:GetUnitName()
	return unit_name == "npc_dota_juggernaut_healing_ward"
end

function U.IsBear(unit)
    local unit_name = unit:GetUnitName()
	return unit_name == 'npc_dota_hero_lone_druid_bear'
        or string.find(unit_name, '^npc_dota_lone_druid_bear')
end

function U.IsFamiliar(unit)
    local unit_name = unit:GetUnitName()
	return string.find(unit_name, 'npc_dota_visage_familiar')
end

function U.IsPrimalSplit(unit)
    local unit_name = unit:GetUnitName()
	return string.find(unit_name, 'npc_dota_brewmaster_earth')
	or string.find(unit_name, 'npc_dota_brewmaster_storm')
	or string.find(unit_name, 'npc_dota_brewmaster_fire')
	or string.find(unit_name, 'npc_dota_brewmaster_void')
end

return U