local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
-- Projectile detection and enemy spell casting checks
local function Init(Fu)
local Incoming=require(GetScriptDirectory()..'/FuncLib/systems/incoming_spell')

local function HasFlag(value,flag)
 return type(value)=="number" and type(flag)=="number" and flag>0 and math.floor(value/flag)%2>=1
end
local function HostileAbility(a)
 return not a.GetTargetTeam or math.floor(a:GetTargetTeam()/2)%2==1
end

function Fu.IsAllyUnitSpell( sAbilityName )
	return Fu.Skill['sAllyUnitAbilityIndex'][sAbilityName] == true
end

function Fu.IsProjectileUnitSpell( sAbilityName )
	return Fu.Skill['sProjectileAbilityIndex'][sAbilityName] == true
end

function Fu.IsOnlyProjectileSpell( sAbilityName )
	return Fu.Skill['sOnlyProjectileAbilityIndex'][sAbilityName] == true
end

function Fu.IsStunProjectileSpell( sAbilityName )
	return Fu.Skill['sStunProjectileAbilityIndex'][sAbilityName] == true
end

function Fu.IsWillBeCastUnitTargetSpell( bot, nRadius )
	if nRadius > 1600 then nRadius = 1600 end
	local enemyList = Fu.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( enemyList )
	do
		if npcEnemy ~= nil and npcEnemy:IsAlive()
			and ( npcEnemy:IsCastingAbility() or npcEnemy:IsUsingAbility() )
			and OhaFacing.Check(npcEnemy, bot:GetLocation(), 20 )
		then
			local nAbility = npcEnemy:GetCurrentActiveAbility()
			if nAbility ~= nil and not Incoming.IsHarmless(nAbility:GetName())
				and HasFlag(nAbility:GetBehavior(),ABILITY_BEHAVIOR_UNIT_TARGET) and HostileAbility(nAbility)
                and not Fu.IsOnlyProjectileSpell(nAbility:GetName())
			then
				local sAbilityName = nAbility:GetName()
				if not Fu.IsAllyUnitSpell( sAbilityName )
				then
					if Fu.IsInRange( npcEnemy, bot, 330 )
						or not Fu.IsProjectileUnitSpell( sAbilityName )
					then
						if not Fu.IsHumanPlayer( npcEnemy )
						then
							return true
						else
							local nCycle = npcEnemy:GetAnimCycle()
							local nPoint = nAbility:GetCastPoint()
							if nCycle > 0.1 and nPoint * ( 1 - nCycle ) < 0.27
							then
								return true
							end
						end
					end
				end
			end
		end
	end
	return false
end

function Fu.IsWillBeCastPointSpell( bot, nRadius )
	local enemyList = Fu.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( enemyList )
	do
		if npcEnemy ~= nil and npcEnemy:IsAlive()
			and ( npcEnemy:IsCastingAbility() or npcEnemy:IsUsingAbility() )
			and OhaFacing.Check(npcEnemy, bot:GetLocation(), 50 )
		then
			local nAbility = npcEnemy:GetCurrentActiveAbility()
			if nAbility ~= nil and not Incoming.IsHarmless(nAbility:GetName()) and nAbility:GetName() ~= 'sven_gods_strength'
			then
				if HasFlag(nAbility:GetBehavior(),ABILITY_BEHAVIOR_POINT)
					or HasFlag(nAbility:GetBehavior(),ABILITY_BEHAVIOR_NO_TARGET)
				then
					return true
				end
			end
		end
	end
	return false
end

function Fu.IsProjectileIncoming( bot, range )
	local incProj = bot:GetIncomingTrackingProjectiles() or {}
	for _, p in pairs( incProj )
	do
		if p.is_dodgeable
			and not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and ( p.caster == nil or p.caster:GetTeam() ~= GetTeam() )
			and ( p.ability ~= nil and not Incoming.IsHarmless(p.ability:GetName())
					and not Fu.IsOnlyProjectileSpell( p.ability:GetName() )
					and ( p.ability:GetName() ~= "medusa_mystic_snake"
							or p.caster == nil
							or p.caster:GetUnitName() == "npc_dota_hero_medusa" ) )
		then
			return true
		end
	end
	return false
end

function Fu.IsUnitTargetProjectileIncoming( bot, range )
	local incProj = bot:GetIncomingTrackingProjectiles() or {}
	for _, p in pairs( incProj )
	do
		if not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and ( p.caster == nil
				 or ( p.caster:GetTeam() ~= bot:GetTeam()
					 and p.caster:IsHero()
					 and p.caster:GetUnitName() ~= "npc_dota_hero_antimage"
					 and p.caster:GetUnitName() ~= "npc_dota_hero_templar_assassin" ) )
			and ( p.ability ~= nil and not Incoming.IsHarmless(p.ability:GetName())
				 and ( p.ability:GetName() ~= "medusa_mystic_snake"
						or p.caster == nil
						or p.caster:GetUnitName() == "npc_dota_hero_medusa" ) )
			and ( HasFlag(p.ability:GetBehavior(),ABILITY_BEHAVIOR_UNIT_TARGET)
				 and not Fu.IsOnlyProjectileSpell(p.ability:GetName()) )
		then
			return true
		end
	end
	return false
end

function Fu.IsStunProjectileIncoming( bot, range )
	local incProj = bot:GetIncomingTrackingProjectiles() or {}
	for _, p in pairs( incProj )
	do
		if not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and p.ability ~= nil and not Incoming.IsHarmless(p.ability:GetName())
			and Fu.IsStunProjectileSpell( p.ability:GetName() )
		then
			return true
		end
	end
	return false
end

function Fu.IsAttackProjectileIncoming( bot, range )
	local incProj = bot:GetIncomingTrackingProjectiles() or {}
	for _, p in pairs( incProj )
	do
		if p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
		then
			return true
		end
	end
	return false
end

function Fu.IsNotAttackProjectileIncoming( bot, range )
	local incProj = bot:GetIncomingTrackingProjectiles() or {}
	for _, p in pairs( incProj )
	do
		if not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and ( p.caster == nil or p.caster:GetTeam() ~= bot:GetTeam() )
			and ( p.ability ~= nil and not Incoming.IsHarmless(p.ability:GetName())
					and ( p.ability:GetName() ~= "medusa_mystic_snake"
							or p.caster == nil
							or p.caster:GetUnitName() == "npc_dota_hero_medusa" ) )
		then
			return true
		end
	end
	return false
end

local sIgnoreAbilityIndex = {
	["antimage_blink"] = true,
	["arc_warden_magnetic_field"] = true,
	["arc_warden_spark_wraith"] = true,
	["arc_warden_tempest_double"] = true,
	["chaos_knight_phantasm"] = true,
	["clinkz_burning_army"] = true,
	["death_prophet_exorcism"] = true,
	["dragon_knight_elder_dragon_form"] = true,
	["juggernaut_healing_ward"] = true,
	["necrolyte_death_pulse"] = true,
	["necrolyte_sadist"] = true,
	["omniknight_guardian_angel"] = true,
	["phantom_assassin_blur"] = true,
	["pugna_nether_ward"] = true,
	["skeleton_king_mortal_strike"] = true,
	["sven_warcry"] = true,
	["sven_gods_strength"] = true,
	["templar_assassin_refraction"] = true,
	["templar_assassin_psionic_trap"] = true,
	["windrunner_windrun"] = true,
	["witch_doctor_voodoo_restoration"] = true,
}

-- Shared visible-cast inference used by all callers, including hero escape skills.
-- Behaviour is a flag set. Friendly spells with declared damage retain the
-- legacy area-warning path; pure allied buffs must not spend an escape skill.
function Fu.DidEnemyCastAbility(unit, radius, facing)
    local bot=unit or GetBot()
    local enemyList=Fu.GetNearbyHeroes(bot,math.min(radius or 1200,1600),true,BOT_MODE_NONE)
    for _,enemy in pairs(enemyList) do
        if enemy and enemy:IsAlive() and enemy:CanBeSeen()
            and OhaFacing.Check(enemy,bot:GetLocation(),facing or 30)
            and (enemy:IsCastingAbility() or enemy:IsUsingAbility()) then
            local ability=enemy:GetCurrentActiveAbility()
            if ability and not ability:IsNull() and not Incoming.IsHarmless(ability:GetName()) then
                local behavior,name=ability:GetBehavior(),ability:GetName()
                local targeted=HasFlag(behavior,ABILITY_BEHAVIOR_UNIT_TARGET)
                local friendly=targeted and (Fu.IsAllyUnitSpell(name) or not HostileAbility(ability))
                local damageType=ability.GetDamageType and ability:GetDamageType()
                local friendlyDamage=friendly and (type(damageType)~='number' or damageType>0)
                if not targeted or friendlyDamage then
                    if (enemy:IsBot() or enemy:GetLevel()>=5) and not sIgnoreAbilityIndex[name] then
                        return true
                    end
                elseif not friendly and not Fu.IsOnlyProjectileSpell(name)
                    and (enemy:IsBot() or enemy:GetLevel()>=6)
                    and (not Fu.IsProjectileUnitSpell(name) or Fu.IsInRange(bot,enemy,400)) then
                    return true
                end
            end
        end
    end
    return false
end

end

return Init
