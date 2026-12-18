-- Readonly7.42 objective activation monitor; no spawn/time/world mutations.
local E=require('bots/FuncLib/systems/log').emit;local host=Entities:FindByName(nil,'dota_goodguys_fort')
local untilTime=GameRules:GetDOTATime(false,false)+1200;local seen={}
E('[OBJECTIVE742_MONITOR] started='..GameRules:GetDOTATime(false,false))
host:SetContextThink('objective742_monitor',function()
 local now=GameRules:GetDOTATime(false,false)
 if now>untilTime or GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local u=Entities:FindByClassname(nil,'npc_dota_miniboss')
 if u and not seen[u:entindex()]then seen[u:entindex()]=true;E('[OBJECTIVE742_TORMENTOR] t='..now..' point='..tostring(u:GetAbsOrigin())..' alive='..tostring(u:IsAlive())..' creationAPI='..tostring(u.GetCreationTime and u:GetCreationTime())..' gameTime='..GameRules:GetGameTime()..' creationDotaTime='..(now-GameRules:GetGameTime()+u:GetCreationTime()))end
 return .25
end,0)
