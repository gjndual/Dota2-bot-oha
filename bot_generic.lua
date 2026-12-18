local bot = GetBot()
if not bot then return end
local botName = bot:GetUnitName()
if bot == nil or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local Utils = require( GetScriptDirectory()..'/FuncLib/systems/utils' )
local BotBuild = dofile(GetScriptDirectory() .. "/BotsLib/" .. string.gsub(botName, "npc_dota_", ""));

if BotBuild == nil
then
	log('[ERROR] No build config file found for bot: %s', botName)
	return
end

function MinionThink(hMinionUnit)
	if not Utils.IsValidUnit(hMinionUnit) then return end
    if require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/utils').CantBeControlled(hMinionUnit)then return end
	if hMinionUnit.lastMinionFrameProcessTime == nil then hMinionUnit.lastMinionFrameProcessTime = DotaTime() end
	if DotaTime() - hMinionUnit.lastMinionFrameProcessTime < 0.3 then return end
	hMinionUnit.lastMinionFrameProcessTime = DotaTime()

	if not hMinionUnit:IsChanneling()and not hMinionUnit:IsUsingAbility()and not hMinionUnit:IsCastingAbility()
 and require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/tower_exit').Think(bot,hMinionUnit,require(GetScriptDirectory()..'/FuncLib/func_utils'))then return end
	if require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/owned_frog').Think(bot,hMinionUnit,require(GetScriptDirectory()..'/FuncLib/func_utils'))then return end
    -- A legal Dominate item works for every hero, including old illusion-only callbacks.
    if hMinionUnit:GetUnitName():find('^npc_dota_neutral_')
     and require(GetScriptDirectory()..'/FuncLib/systems/dominate_policy').IsOwned(bot,hMinionUnit)then
        -- Preserve Chen's existing army formation and typed spell controller.
        if botName=='npc_dota_hero_chen'and require(GetScriptDirectory()..'/FuncLib/hero/minion_lib/chen_army').Think(bot,hMinionUnit,require(GetScriptDirectory()..'/FuncLib/func_utils'))then return end
        require(GetScriptDirectory()..'/FuncLib/hero/minion').MinionThink(hMinionUnit)
        return
    end
	BotBuild.MinionThink(hMinionUnit)
end

MinionThink=require(GetScriptDirectory()..'/FuncLib/systems/runtime_guard').Wrap(MinionThink,'MinionThink')
