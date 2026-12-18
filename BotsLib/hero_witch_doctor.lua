local Policy=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy')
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
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,3,3,1,3,6,3,1,1,2,6,2,2,2,6},
}

local nAbilityBuildList = Fu.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = Fu.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_tango",
	"item_enchanted_mango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_essence_distiller",--
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_cyclone",
	"item_black_king_bar",--
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_magic_wand",
    "item_boots",
    "item_tranquil_boots",
	"item_glimmer_cape",--
    "item_pavise",
    'item_pipe',--
    "item_solar_crest",--
    "item_force_staff",--
    "item_boots_of_bearing",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_wind_waker",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_tango",
	"item_enchanted_mango",
	"item_double_branches",

	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_aghanims_shard",
    'item_veil_of_discord',
	"item_shivas_guard",--
	"item_ultimate_scepter",
    "item_maelstrom",
	"item_gungir",--
	"item_cyclone",
	"item_black_king_bar",--
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_3']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",

}

if Fu.Role.IsPvNMode() or Fu.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = Fu.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = Fu.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = true
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
		and hMinionUnit:GetUnitName() ~= 'npc_dota_witch_doctor_death_ward'
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

"npc_dota_hero_witch_doctor"

"Ability1"		"witch_doctor_paralyzing_cask"
"Ability2"		"witch_doctor_voodoo_restoration"
"Ability3"		"witch_doctor_maledict"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"witch_doctor_death_ward"
"Ability10"		"special_bonus_attack_damage_75"
"Ability11"		"special_bonus_armor_6"
"Ability12"		"special_bonus_unique_witch_doctor_3"
"Ability13"		"special_bonus_gold_income_20"
"Ability14"		"special_bonus_unique_witch_doctor_1"
"Ability15"		"special_bonus_unique_witch_doctor_4"
"Ability16"		"special_bonus_unique_witch_doctor_2"
"Ability17"		"special_bonus_unique_witch_doctor_5"


modifier_witchdoctor_cask_thinker
modifier_voodoo_restoration_aura
modifier_voodoo_restoration_heal
modifier_maledict_dot
modifier_maledict
modifier_witch_doctor_death_ward

--]]


local abilityQ = SafeAbility(bot:GetAbilityByName(sAbilityList[1]), 'sAbilityList[1]', 'witch_doctor')
local abilityW = SafeAbility(bot:GetAbilityByName(sAbilityList[2]), 'sAbilityList[2]', 'witch_doctor')
local abilityE = SafeAbility(bot:GetAbilityByName(sAbilityList[3]), 'sAbilityList[3]', 'witch_doctor')
local abilityAS = SafeAbility(bot:GetAbilityByName(sAbilityList[4]), 'sAbilityList[4]', 'witch_doctor')
local abilityR = SafeAbility(bot:GetAbilityByName(sAbilityList[6]), 'sAbilityList[6]', 'witch_doctor')
local talent2 = SafeAbility(bot:GetAbilityByName(sTalentList[2]), 'sTalentList[2]', 'witch_doctor')
local talent6 = SafeAbility(bot:GetAbilityByName(sTalentList[6]), 'sTalentList[6]', 'witch_doctor')

local castQDesire, castQTarget
local castWDesire
local castEDesire, castELocation
local castRDesire, castRLocation
local castASDesire, castASTarget


local aetherRange = 0
local talentDamage = 0



local nLV, nKeepMana, nMP, nHP, hEnemyList, hAllyList

function X.SkillsComplement()

	X.ConsiderCombo()

	if Fu.CanNotUseAbility( bot ) or require(GetScriptDirectory()..'/FuncLib/systems/invisibility_policy').Preserve(bot,Fu) then return end

	local ctx = AbilityCtx.Build(bot)
	nKeepMana = 400
	aetherRange = ctx.aetherRange
	talentDamage = 0
	nLV = ctx.level
	nMP = ctx.mp
	nHP = ctx.hp
	botTarget = ctx.target
	hEnemyList = ctx.enemies
	hAllyList = ctx.allies

	
	castASDesire, castASTarget = X.ConsiderAS()
	if ( castASDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityAS )
		return

	end


	castEDesire, castELocation = X.ConsiderE()
	if ( castEDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityE, castELocation )
		return
	end


	castQDesire, castQTarget = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end


	castWDesire = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		bot:ActionQueue_UseAbility( abilityW )
		return
	end

	castRDesire, castRLocation = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		Fu.SetQueuePtToINT( bot, true )

		if #Policy.Enemies(bot,castRLocation,700,Fu,true)==0 then return end
		if Policy.PrepareUltimate(bot,Fu,abilityR)then return end
		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return

	end

end

local amuletTime = -90
function X.ConsiderCombo()
	if bot:IsAlive()
		and bot:IsChanneling()
		and not bot:IsInvisible()
	then
		local nEnemyTowers = bot:GetNearbyTowers( 880, true )

		if nEnemyTowers[1] ~= nil then return end

		local amulet = Fu.IsItemAvailable( 'item_shadow_amulet' )
		if amulet ~= nil and amulet:IsFullyCastable() and amuletTime < DotaTime()- 10
		then
			amuletTime = DotaTime()
			bot:Action_UseAbilityOnEntity( amulet, bot )
			return
		end

		if not bot:HasModifier( 'modifier_teleporting' )
		then
			local glimer = Fu.IsItemAvailable( 'item_glimmer_cape' )
			if glimer ~= nil and glimer:IsFullyCastable()
			then
				bot:Action_UseAbilityOnEntity( glimer, bot )
				return
			end

			local invissword = Fu.IsItemAvailable( 'item_invis_sword' )
			if invissword ~= nil and invissword:IsFullyCastable()
			then
				bot:Action_UseAbility( invissword )
				return
			end

			local silveredge = Fu.IsItemAvailable( 'item_silver_edge' )
			if silveredge ~= nil and silveredge:IsFullyCastable()
			then
				bot:Action_UseAbility( silveredge )
				return
			end
		end
	end
end


function X.ConsiderQ()


	if not abilityQ:IsFullyCastable() then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange()
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt('base_damage')
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = Fu.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE )

	local nRadius = abilityQ:GetSpecialValueInt('bounce_range')/2

	--击杀
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if Fu.IsValidHero( npcEnemy )
			and Fu.CanCastOnNonMagicImmune( npcEnemy )
			and Fu.CanCastOnTargetAdvanced( npcEnemy )
		then
			local nDelayTime = nCastPoint + GetUnitToUnitDistance( bot, npcEnemy )/1000
			if Fu.WillMagicKillTarget( bot, npcEnemy, nDamage * 1.6, nDelayTime )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-Kill:'..Fu.Chat.GetNormName( npcEnemy )
			end

			if npcEnemy:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-Check:'..Fu.Chat.GetNormName( npcEnemy )
			end
		end
	end


	--Aoe
	if #nInRangeEnemyList >= 1
	then
		local nAoeLoc = Fu.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if Fu.IsValidHero( npcEnemy )
					and Fu.CanCastOnNonMagicImmune( npcEnemy )
					and Fu.CanCastOnTargetAdvanced( npcEnemy )
					and Fu.IsInLocRange( npcEnemy, nAoeLoc, nRadius + 50 )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-Aoe:'..Fu.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end


	--进攻
	if Fu.IsGoingOnSomeone( bot )
	then
		if Fu.IsValidHero( botTarget )
			and Fu.IsInRange( bot, botTarget, nCastRange )
			and Fu.CanCastOnNonMagicImmune( botTarget )
			and Fu.CanCastOnTargetAdvanced( botTarget )
		then
			local nEnemyCreepList = botTarget:GetNearbyCreeps( nRadius * 1.9, false )
			local nEnemyHeroList = Fu.GetNearbyHeroes(botTarget,  nRadius * 1.9, false, BOT_MODE_NONE )
			if #nEnemyCreepList >= 2 or #nEnemyHeroList >= 2 or nHP < 0.28
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, 'Q-Attack:'..Fu.Chat.GetNormName( botTarget )
			end
		end
	end


	--撤退
	if Fu.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if Fu.IsValidHero( npcEnemy )
				and Fu.CanCastOnNonMagicImmune( npcEnemy )
				and Fu.CanCastOnTargetAdvanced( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 3.0 )
			then
				local nEnemyCreepList = npcEnemy:GetNearbyCreeps( nRadius * 1.9, false )
				local nEnemyHeroList = Fu.GetNearbyHeroes(npcEnemy,  nRadius * 1.9, false, BOT_MODE_NONE )
				if #nEnemyCreepList + #nEnemyHeroList >= 2 or nHP < 0.23
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-Retreat:'..Fu.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end

	--对线期间


	--推线时
	if ( Fu.IsPushing( bot ) or Fu.IsDefending( bot ) or Fu.IsFarming( bot ) )
		and Fu.IsAllowedToSpam( bot, 30 )
		and nSkillLV >= 2
		and #hEnemyList == 0
		and #hAllyList <= 2
	then
		local nEnemyCreeps = bot:GetNearbyLaneCreeps( 999, true )
		local nAllyCreeps = bot:GetNearbyLaneCreeps( 888, false )

		for _, creep in pairs( nEnemyCreeps )
		do
			if Fu.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and Fu.IsInRange( creep, bot, nCastRange + 300 )
			then

				if #nAllyCreeps == 0
					and Fu.GetAroundTargetEnemyUnitCount( creep, nRadius * 2 ) >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-PushAoe"
				end

				if Fu.IsKeyWordUnit( 'ranged', creep )
					and ( Fu.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
							or ( #nEnemyCreeps >= 7 and Fu.GetAroundTargetEnemyUnitCount( creep, nRadius * 2 ) >= 3 ) )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-PushRanged"
				end

				if Fu.IsKeyWordUnit( 'melee', creep )
					and Fu.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
					and ( Fu.GetAroundTargetEnemyUnitCount( creep, nRadius * 2 ) >= 2 or nMP > 0.8 )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-PushMelee"
				end

			end
		end

	end


	--打野时
	if Fu.IsFarming( bot )
		and Fu.GetManaAfter( nManaCost ) > 0.3
		and #hEnemyList == 0
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		if #nNeutralCreeps >= 3
		then
			for _, creep in pairs( nNeutralCreeps )
			do
				if Fu.IsValid( creep )
					and Fu.IsInRange( bot, creep, nCastRange )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-Farm:"..( #nNeutralCreeps )
				end
			end
		end
	end


	--打野清兵(弹射)
	if Fu.IsFarming( bot )
		and Fu.GetManaAfter( nManaCost ) > 0.3
		and #hEnemyList == 0
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		then
			for _, creep in pairs( nEnemyLaneCreeps )
			do
				if Fu.IsValid( creep )
					and Fu.CanBeAttacked( creep )
					and Fu.IsInRange( bot, creep, nCastRange )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-FarmCreeps:"..( #nEnemyLaneCreeps )
				end
			end
		end
	end


	--打Roshan
	if Fu.IsDoingRoshan( bot )
	then
		if Fu.IsRoshan( botTarget )
			and Fu.CanCastOnNonMagicImmune( botTarget )
			and Fu.IsInRange( bot, botTarget, nCastRange )
			and Fu.IsAttacking( bot )
			and Fu.GetManaAfter( nManaCost ) > 0.3
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, "Q-Roshan"
		end
	end

	--打Tormentor
	if Fu.IsDoingTormentor( bot )
	then
		if Fu.IsTormentor( botTarget )
			and Fu.IsInRange( bot, botTarget, nCastRange )
			and Fu.IsAttacking( bot )
			and Fu.GetManaAfter( nManaCost ) > 0.3
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, "Q-Tormentor"
		end
	end


	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderW()
    if require(GetScriptDirectory()..'/FuncLib/systems/support_spells').RestorationAdvice(bot,abilityW,false)then
        return BOT_ACTION_DESIRE_HIGH
    end
    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderE()


	if not abilityE:IsFullyCastable() then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = abilityE:GetCastRange()
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = Fu.GetNearbyHeroes(bot, nCastRange + 32, true, BOT_MODE_NONE )

	local nRadius = abilityE:GetSpecialValueInt( "radius" )

	if Fu.IsInTeamFight( bot, 1200 )
	then
		local nAoeLoc = Fu.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, nAoeLoc, 'E-Fight'
		end
	end


	if Fu.IsGoingOnSomeone( bot )
	then
		if Fu.IsValidHero( botTarget )
			and Fu.IsInRange( bot, botTarget, nCastRange + 99 )
			and Fu.CanCastOnNonMagicImmune( botTarget )
		then
			local nTargetLocation = Fu.GetCastLocation( bot, botTarget, nCastRange, nRadius )
			if nTargetLocation ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'E-Attack:'..Fu.Chat.GetNormName( botTarget )
			end
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderR()
 if not abilityR:IsFullyCastable()or not Policy.MayChannel(bot,Fu)then return BOT_ACTION_DESIRE_NONE end
 if abilityQ:IsFullyCastable()and bot:GetMana()>abilityR:GetManaCost()+abilityQ:GetManaCost()then return 0 end
 if abilityE:IsFullyCastable()and bot:GetMana()>abilityR:GetManaCost()+abilityE:GetManaCost()then return 0 end
 local range=abilityR:GetCastRange()
 local attackRange=abilityR:GetSpecialValueInt('attack_range_tooltip')
 if attackRange<=0 then return BOT_ACTION_DESIRE_NONE end
 local bounceRadius=bot:HasScepter()and abilityR:GetSpecialValueInt('bounce_radius')or 0
 local here=bot:GetLocation()
 local enemies=Policy.Enemies(bot,here,math.min(1600,range+attackRange+bounceRadius),Fu,true)
 local protected=bot:IsMagicImmune();local slot=bot:FindItemSlot('item_black_king_bar')
 local bkb=slot>=0 and slot<=5 and bot:GetItemInSlot(slot)
 protected=protected or bkb and bkb:IsFullyCastable()and bot:GetMana()>=bkb:GetManaCost()+abilityR:GetManaCost()
 local targets={}
 for _,enemy in ipairs(enemies)do
  local disabled=Fu.IsDisabled(enemy)
  if GetUnitToUnitDistance(bot,enemy)<400 and not disabled and not protected
   and bot:WasRecentlyDamagedByAnyHero(1)then return BOT_ACTION_DESIRE_NONE end
  if not enemy:IsAttackImmune()and not enemy:IsInvulnerable()then
   local current=enemy:GetLocation()
   local future=disabled and current or Fu.GetCorrectLoc(enemy,1)
   if future then
    local maledict=enemy:HasModifier('modifier_maledict')
    targets[#targets+1]={current=current,future=future,committed=disabled or maledict,
     weight=1+(disabled and .7 or 0)+(maledict and .5 or 0)}
   end
  end
 end
 local best,value
 for _,target in ipairs(targets)do
  local offset=target.future-here
  local distance=offset:Length2D()
  if distance<=range+attackRange-60 then
   local loc=distance<=range and target.future or here+offset*(range/distance)
   local hits,score,held=0,0,false
   local direct={}
   for _,other in ipairs(targets)do
    if (other.current-loc):Length2D()<attackRange-100 and (other.future-loc):Length2D()<attackRange-60 then
     direct[other]=true
     hits=hits+1;score=score+other.weight;held=held or other.committed
    end
   end
   if hits>0 and bounceRadius>0 then
    for _,secondary in ipairs(targets)do
     if not direct[secondary] then
      for primary in pairs(direct)do
       if (secondary.current-primary.current):Length2D()<bounceRadius-65
        and (secondary.future-primary.future):Length2D()<bounceRadius-65 then
        hits=hits+1;score=score+.6*secondary.weight
        break
       end
      end
     end
    end
   end
   if (hits>=2 or hits==1 and held)and(not value or score>value)then best,value=loc,score end
  end
 end
 if best then return BOT_ACTION_DESIRE_HIGH,best,'R-real-target-window' end
 return BOT_ACTION_DESIRE_NONE
end


function X.ConsiderAS()

	if not abilityAS:IsTrained()
		or not abilityAS:IsFullyCastable() 
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = 700
	local nCastRange = abilityAS:GetCastRange()
	local nCastPoint = abilityAS:GetCastPoint()
	local nManaCost = abilityAS:GetManaCost()

	local tableNearbyEnemyHeroes = Fu.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
	
	
	if #tableNearbyEnemyHeroes >= 1
		and Fu.IsStunProjectileIncoming( bot, 600 )
	then
		return BOT_ACTION_DESIRE_HIGH, "AS-躲眩晕弹道"
	end
	
	

	if Fu.IsRetreating( bot )
		and #tableNearbyEnemyHeroes == 1
	then
		local npcEnemy = tableNearbyEnemyHeroes[1]
		if Fu.IsValidHero(npcEnemy)
			and Fu.CanCastOnMagicImmune(npcEnemy)
			and npcEnemy:GetAttackTarget() == bot
			and Fu.IsInRange( bot, npcEnemy, npcEnemy:GetAttackRange() + 100 )
		then
			return BOT_ACTION_DESIRE_HIGH, "AS-撤退隐藏"
		end		
	end
	
	
	
	if abilityR:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end	

	
	
	if Fu.IsInTeamFight( bot, 900 )
	then
		local nearbyEnemyList = Fu.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
		if #nearbyEnemyList >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, "AS-团战"
		end
	end
	

	if Fu.IsGoingOnSomeone( bot )
	then
		if Fu.IsValidHero( botTarget )
			and Fu.IsInRange( bot, botTarget, nRadius * 0.5 )
			and Fu.CanCastOnMagicImmune( botTarget )
			and botTarget:GetAttackTarget() == bot
			and nHP < 0.5
		then
			return BOT_ACTION_DESIRE_HIGH, "AS-攻击"
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end


return X
