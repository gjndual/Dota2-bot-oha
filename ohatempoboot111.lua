if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local H=assert(GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort'))
if OHA_TEMPO111 then return end;OHA_TEMPO111=true
E('[TEMPO_NATIVE_BOOT] batch=111 nativeLobby10AI fixedSelectedHeroes=false noGameplayFixtures=true actualUserConfig=true')
require('bots.FretBots');Convars:SetFloat('host_timescale',2)
local ready
H:SetContextThink('tempo111',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then Convars:SetFloat('host_timescale',1);return nil end
 if not ready then
  for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id);if not u or u:IsNull()then return .5 end end
  ready=true
  for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id);E('[TEMPO_NATIVE_ROSTER] pid='..id..' team='..u:GetTeamNumber()..' hero='..u:GetUnitName())end
  dofile('bots/ohatempoobserve109');E('[TEMPO_NATIVE_READY] timescale=2 noGameplayFixtures=true')
 end
 return .5
end,.5)
