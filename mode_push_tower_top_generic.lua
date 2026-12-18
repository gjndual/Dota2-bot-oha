local Push = require( GetScriptDirectory()..'/FuncLib/systems/push')
local bot = GetBot()
if bot.PushLaneDesire == nil then bot.PushLaneDesire = {0, 0, 0} end

function GetDesire()
    if ShouldSkipBotThink(bot) then return 0 end
	return Push.GetPushDesire(bot, LANE_TOP)
end
function Think()
    if ShouldSkipBotThink(bot) then return end
    Push.PushThink(bot, LANE_TOP)
end

if SafeCall then
  local _origGetDesire = GetDesire
  local _origThink = Think
  if _origGetDesire then GetDesire = SafeCall(_origGetDesire, 0, 'PUSH_TOWER_TOP_GetDesire') end
  if _origThink then Think = SafeCall(_origThink, nil, 'PUSH_TOWER_TOP_Think') end
end

-- Preserve the original scheduler while keeping failures observable.
local PushGuard=require(GetScriptDirectory()..'/FuncLib/systems/runtime_guard')
GetDesire=PushGuard.Wrap(GetDesire,'PUSH_top_GetDesire',0)
Think=PushGuard.Wrap(Think,'PUSH_top_Think',nil)
