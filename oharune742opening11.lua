if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local all=Entities:FindAllByClassname('dota_item_rune')
E('[RUNE74211_OPENING_READ] t='..GameRules:GetDOTATime(false,false)..' liveRuneCount='..#all)
for _,r in ipairs(all)do E('[RUNE74211_OPENING_ENTITY] id='..r:entindex()..' p='..tostring(r:GetAbsOrigin())..' created='..tostring(r.GetCreationTime and r:GetCreationTime()))end
for id=0,9 do local h=PlayerResource:GetSelectedHeroEntity(id);E('[RUNE74211_OPENING_HERO] pid='..id..' count='..PlayerResource:GetRunePickups(id)..' hero='..h:GetUnitName())end
