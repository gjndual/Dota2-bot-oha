if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local ok,why=pcall(function()return require('bots.FretBots.RunePickupRuntime').Install()end)
E('[RUNE74210_RUNTIME_INSTALL] ok='..tostring(ok)..' detail='..tostring(why)..' noMovementOrRewardFixture=true')
