local X = {}
local path = GetScriptDirectory() .. '/FuncLib/systems/'
local Fountain = require(path .. 'fountain_safety')
local Battle = require(path .. 'battle_safety')
local Base = require(path .. 'base_execution')
local Front = require(path .. 'siege_front')

local MAX_DISTANCE = 2500
local MAX_DRIFT = 1200

function X.Safe(b, point, Fu)
 local hold = b._combatPosition
 if hold and hold.untilTime and DotaTime() < hold.untilTime and hold.reason ~= 'contact_spacing' then return false end
 local mode = b:GetActiveMode()
	return b:IsAlive() and not b:IsIllusion() and not Fu.IsMeepoClone(b)
		and b:GetUnitName() ~= 'npc_dota_hero_lone_druid_bear'
		and not b:HasModifier('modifier_arc_warden_tempest_double')
		and Fu.GetHP(b) >= 0.3
		and mode ~= BOT_MODE_RETREAT and mode ~= BOT_MODE_EVASIVE_MANEUVERS
		and mode ~= BOT_MODE_ROSHAN and not Fu.IsDefending(b)
		and not b._guardTravel and not b._guardBaseArea and not Base.Active(b)
		and not Battle.Exiting(b) and not Battle.Unsafe(b, point)
		and not Fountain.Forbidden(b, point) and Front.Allows(b, point)
		and (b:GetLevel() >= 6 or #(b:GetNearbyTowers(1000, true) or {}) == 0)
end

function X.Valid(b, mark, Fu)
	if not mark or GameTime() >= mark.expires then return false end
	local target = mark.target
	if not Fu.IsValidHero(target) or target:GetTeam() == b:GetTeam()
		or target:IsIllusion() or Fu.IsSuspiciousIllusion(target)
		or not Fu.CanBeAttacked(target)
	then return false end
	local point = target:GetLocation()
	return GetUnitToUnitDistance(b, target) < MAX_DISTANCE
		and GetUnitToLocationDistance(target, mark.origin) < MAX_DRIFT
		and X.Safe(b, point, Fu)
end

function X.Target(b, Fu)
	if b ~= GetBot() or not b._humanPingFocus or b._objectiveRegroupOwns
		or b:GetActiveMode() ~= BOT_MODE_ASSEMBLE
	then return nil end
	local mark = b._humanPingFocus
	if X.Valid(b, mark, Fu) then return mark.target end
	return nil
end

-- Called only after emergency/hazard/escape and explicit combo owners.
-- Ordinary positioning may not replace an active player's bounded command.
-- Abilities and item actions keep their original handlers and legality guards.
function X.BlockFootOrder(b, action)
 if b._humanPingOwnOrder or b ~= GetBot() or not b._humanPingFocus then return false end
 if not (action:find('Move',1,true) or action:find('Attack',1,true)) then return false end
 local Fu = require(GetScriptDirectory()..'/FuncLib/func_utils')
 return X.Target(b, Fu) ~= nil
end
return X
