-- Map state: locations, game phase, objectives, areas
local function Init(Fu)
local Map=require(GetScriptDirectory()..'/FuncLib/systems/map_geometry')

local RadiantFountain = Map.Fountain(TEAM_RADIANT)
local DireFountain = Map.Fountain(TEAM_DIRE)
local DireBottomTormentorLoc = Map.TormentorPit(false)
local RadiantTopTormentorLoc = Map.TormentorPit(true)


function Fu.GetTeamFountain()return Map.Fountain(GetTeam())end
function Fu.GetEnemyFountain()return Map.Fountain(GetOpposingTeam())end

function Fu.GetEscapeLoc()

	local bot = GetBot()
	local team = GetTeam()

	if bot:DistanceFromFountain() > 2500
	then
		return GetAncient( team ):GetLocation()
	else
		if team == TEAM_DIRE
		then
			return DireFountain
		else
			return RadiantFountain
		end
	end

end



--------------------------------------------------ew functions 2018.12.7

function Fu.GetDistanceFromEnemyFountain( bot )

	local EnemyFountain = Fu.GetEnemyFountain()
	local Distance = GetUnitToLocationDistance( bot, EnemyFountain )

	return Distance

end




function Fu.GetDistanceFromAllyFountain( bot )

	local OurFountain = Fu.GetTeamFountain()
	local Distance = GetUnitToLocationDistance( bot, OurFountain )

	return Distance

end




function Fu.GetDistanceFromAncient( bot, bEnemy )

	local targetAncient = GetAncient( GetTeam() )

	if bEnemy then targetAncient = GetAncient( GetOpposingTeam() ) end

	return GetUnitToUnitDistance( bot, targetAncient )

end




function Fu.IsRoshanCloseToChangingSides()
    return DotaTime() % 300 >= 300 - 30
end


function Fu.IsLocHaveTower( nRadius, bEnemy, nLoc )

	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	if ( not bEnemy and Fu.GetLocationToLocationDistance( nLoc, Fu.GetTeamFountain() ) < 2500 )
		or ( bEnemy and Fu.GetLocationToLocationDistance( nLoc, Fu.GetEnemyFountain() ) < 2500 )
	then
		return true
	end

	for i = 0, 10
	do
		local tower = GetTower( nTeam, i )
		if tower ~= nil and GetUnitToLocationDistance( tower, nLoc ) <= nRadius
		then
			 return true
		end
	end

	return false

end




function Fu.GetNearbyLocationToTp( nLoc )

	local nTeam = GetTeam()
	local nFountain = Fu.GetTeamFountain()

	if Fu.GetLocationToLocationDistance( nLoc, nFountain ) <= 2500
	then
		return nLoc
	end

	local targetTower = nil
	local minDist = 99999
	for i=0, 10, 1 do
		local tower = GetTower( nTeam, i )
		if tower ~= nil
			and GetUnitToLocationDistance( tower, nLoc ) < minDist
		then
			 targetTower = tower
			 minDist = GetUnitToLocationDistance( tower, nLoc )
		end
	end

	local watchTowerList = Fu.Site.GetAllWatchTower()
	for _, watchTower in pairs( watchTowerList )
	do
		if watchTower ~= nil
			and watchTower:GetTeam() == nTeam
			and GetUnitToLocationDistance( watchTower, nLoc ) < minDist - 1300
			and ( not Fu.IsEnemyHeroAroundLocation( watchTower:GetLocation(), 600 )
					or Fu.IsAllyHeroAroundLocation( watchTower:GetLocation(), 600 ) )
		then
			 targetTower = watchTower
			 minDist = GetUnitToLocationDistance( watchTower, nLoc ) + 1300
		end
	end

	if targetTower ~= nil
	then
		return Fu.GetLocationTowardDistanceLocation( targetTower, nLoc, 575 )
	end

	return nFountain

end




function Fu.IsInAllyArea( bot )

	local hAllyAcient = GetAncient( GetTeam() )
	local hEnemyAcient = GetAncient( GetOpposingTeam() )
	
	if GetUnitToUnitDistance( bot, hAllyAcient ) + 768 < GetUnitToUnitDistance( bot, hEnemyAcient )
	then
		return true
	end
	
	return false

end




function Fu.IsInEnemyArea( bot )

	local hAllyAcient = GetAncient( GetTeam() )
	local hEnemyAcient = GetAncient( GetOpposingTeam() )
	
	if GetUnitToUnitDistance( bot, hEnemyAcient ) + 1280 < GetUnitToUnitDistance( bot, hAllyAcient )
	then
		return true
	end
	
	return false

end



function Fu.IsAllyHeroAroundLocation( vLoc, nRadius )

	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local npcAlly = GetTeamMember( i )
		if npcAlly ~= nil
			and npcAlly:IsAlive()
			and GetUnitToLocationDistance( npcAlly, vLoc ) <= nRadius
		then
			return true
		end
	end

	return false

end




function Fu.IsEnemyHeroAroundLocation( vLoc, nRadius )
	-- local cacheKey = 'IsEnemyHeroAroundLocation'..tostring(Fu.ToNearest500(vLoc.x))..'-'..tostring(Fu.ToNearest500(vLoc.y))..'-'..tostring(nRadius)
	-- local cache = Fu.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
	do
		if IsHeroAlive( id ) then
			local info = GetHeroLastSeenInfo( id )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
					and Fu.GetLocationToLocationDistance( vLoc, dInfo.location ) <= nRadius
					and dInfo.time_since_seen < 2.0
				then
					-- Fu.Utils.SetCachedVars(cacheKey, true)
					return true
				end
			end
		end
	end

	-- Fu.Utils.SetCachedVars(cacheKey, false)
	return false

end


function Fu.IsEarlyGame()
	-- Turbo: < 7min, Normal: < 12min
	return DotaTime() < (Fu.IsModeTurbo() and 7 * 60 or 12 * 60)
end


function Fu.IsMidGame()
	-- Turbo: 7-20min, Normal: 12-26min
	local t = DotaTime()
	local earlyEnd = Fu.IsModeTurbo() and 7 * 60 or 12 * 60
	local lateStart = Fu.IsModeTurbo() and 20 * 60 or 26 * 60
	return t >= earlyEnd and t < lateStart
end


function Fu.IsLateGame()
	-- Turbo: 20min+, Normal: 26min+
	return DotaTime() >= (Fu.IsModeTurbo() and 20 * 60 or 26 * 60)
end


function Fu.IsModeTurbo()
	-- Engine mode stays valid before courier spawn, after death, and with speed buffs.
	-- Do not scan the global unit list for every macro mode check.
	if type(GetGameMode)=='function' then return GetGameMode()==(GAMEMODE_TURBO or 23) end
	-- Preserve the fallback only for legacy embeddings without the mode API.
	for _, u in pairs(GetUnitList(UNIT_LIST_ALLIES))
	do
		if u ~= nil
		and u:GetUnitName() == 'npc_dota_courier'
		then
			if u:GetCurrentMovementSpeed() == 1100
			then
				return true
			end
		end
	end

    return false
end


function Fu.CheckTimeOfDay()
    -- Read the actual public clock, including Turbo and engine night changes.
    -- Keep the legacy elapsed-cycle second return for existing callers.
    if type(GetTimeOfDay)=='function' then
        local phase=GetTimeOfDay()
        if type(phase)=='number'and phase>=0 and phase<=1 then
            return phase>=.25 and phase<.75 and "day" or "night",DotaTime()%600
        end
    end
    local cycle = 600
    local time = DotaTime() % cycle
    local night = 300

    if time < night then return "day", time
    else return "night", time
    end
end


function Fu.IsRoshanAlive()
 return require(GetScriptDirectory()..'/FuncLib/systems/roshan_spawn').Available(Fu.IsModeTurbo())
end


function Fu.IsInLaningPhase()
	local bot = GetBot()
	if bot.isInLanePhase ~= nil and bot.isInLanePhase then return true end
	return false
end


function Fu.IsLocationInChrono(loc)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if Fu.IsValidHero(enemyHero)
		and not Fu.IsSuspiciousIllusion(enemyHero)
		and GetUnitToLocationDistance(enemyHero, loc) < 300
		and enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
		then
			return true
		end
	end

	for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
	do
		if Fu.IsValidHero(allyHero)
		and not allyHero:IsIllusion()
		and GetUnitToLocationDistance(allyHero, loc) < 300
		and (allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze'))
		then
			return true
		end
	end

	return false
end


function Fu.IsLocationInBlackHole(loc)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if Fu.IsValidHero(enemyHero)
		and not Fu.IsSuspiciousIllusion(enemyHero)
		and GetUnitToLocationDistance(enemyHero, loc) < 300
		and (enemyHero:HasModifier('modifier_enigma_black_hole_pull')
			or enemyHero:HasModifier('modifier_enigma_black_hole_pull_scepter'))
		then
			return true
		end
	end

	return false
end


function Fu.IsEnemyChronosphereInLocation(loc)
	local nRadius = 500

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIES))
	do
		if Fu.IsValid(unit)
		and GetUnitToLocationDistance(unit, loc) <= nRadius
		and unit:HasModifier('modifier_faceless_void_chronosphere_freeze')
		then
			return true
		end
	end

	return false
end


function Fu.IsEnemyBlackHoleInLocation(loc)
	local nRadius = 500

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIES))
	do
		if Fu.IsValid(unit)
		and GetUnitToLocationDistance(unit, loc) <= nRadius
		and (unit:HasModifier('modifier_enigma_black_hole_pull') or unit:HasModifier('modifier_enigma_black_hole_pull_scepter'))
		then
			return true
		end
	end

	return false
end




function Fu.IsLocationInArena(loc, radius)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if Fu.IsValidHero(enemyHero)
		and not Fu.IsSuspiciousIllusion(enemyHero)
		and GetUnitToLocationDistance(enemyHero, loc) < radius
		and (enemyHero:HasModifier('modifier_mars_arena_of_blood_leash')
			or enemyHero:HasModifier('modifier_mars_arena_of_blood_animation'))
		then
			return true
		end
	end

	for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
	do
		if Fu.IsValidHero(allyHero)
		and not allyHero:IsIllusion()
		and GetUnitToLocationDistance(allyHero, loc) < radius
		and (allyHero:HasModifier('modifier_mars_arena_of_blood_animation'))
		then
			return true
		end
	end

	return false
end


function Fu.IsHumanInLoc(vLoc, nRadius)
	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local member = GetTeamMember(i)

		if  member ~= nil and member:IsAlive() and not member:IsBot() and not member:IsIllusion()
		and not member:HasModifier("modifier_arc_warden_tempest_double")
		and not Fu.IsMeepoClone(member)
		and GetUnitToLocationDistance(member, vLoc) <= nRadius
		then
			return true
		end
	end

	return false
end


function Fu.GetCurrentRoshanLocation()
 local top,bottom=Map.RoshanPit(true),Map.RoshanPit(false)
 local preferred=DotaTime()<900 or Fu.CheckTimeOfDay()=='day'
 return require(GetScriptDirectory()..'/FuncLib/systems/major_objective_sight').Location('roshan',{top,bottom},preferred and 1 or 2)
end
function Fu.GetTormentorLocation(team)
 -- The7.42 first spawn is a map location, not a continuously moving day/night target.
 -- Visible position wins; a locally verified empty pit permits one alternative scout.
 return require(GetScriptDirectory()..'/FuncLib/systems/major_objective_sight').Location('tormentor',{Map.TormentorPit(true),Map.TormentorPit(false)},1)
end

-- Team-specific waiting positions near Tormentor (approach from safe side)
local vWaitRadiant_ForRadiant = Vector(7090, -7220, 256)
local vWaitRadiant_ForDire    = Vector(8280, -5350, 128)
local vWaitDire_ForRadiant    = Vector(-8130, 5450, 128)
local vWaitDire_ForDire       = Vector(-6970, 7330, 256)

function Fu.GetTormentorWaitingLocation(team)
	local timeOfDay = Fu.CheckTimeOfDay()
	if timeOfDay == 'day' then
		return GetTeam() == TEAM_RADIANT and vWaitRadiant_ForRadiant or vWaitRadiant_ForDire
	else
		return GetTeam() == TEAM_RADIANT and vWaitDire_ForRadiant or vWaitDire_ForDire
	end
end

local AllyPIDs = nil
function Fu.IsClosestToDustLocation(bot, loc)
	if AllyPIDs == nil then AllyPIDs = GetTeamPlayers(GetTeam()) end

	local closest = nil
	local closestDist = 100000

	for slot, _ in ipairs(AllyPIDs)
	do
		local member = GetTeamMember(slot)

		if Fu.IsValidHero(member)		
		and member:GetItemSlotType(member:FindItemSlot('item_dust')) == ITEM_SLOT_TYPE_MAIN
		and member:GetItemInSlot(member:FindItemSlot('item_dust')):IsFullyCastable()
		and not Fu.IsSuspiciousIllusion(member)
		then
			local dist = GetUnitToLocationDistance(member, loc)

			if dist < closestDist
			then
				closest = member
				closestDist = dist
			end
		end
	end

	if closest ~= nil
	then
		return closest == bot
	end
end


function Fu.GetPushTPLocation(nLane)
	local laneFront = GetLaneFrontLocation(GetTeam(), nLane, 0)
	local bestTpLoc = Fu.GetNearbyLocationToTp(laneFront)
	if Fu.GetLocationToLocationDistance(laneFront, bestTpLoc) < 1600
	then
		return bestTpLoc
	end
end


function Fu.GetDefendTPLocation(nLane)
	return GetLaneFrontLocation(GetTeam(), nLane, -950)
end


end

return Init
