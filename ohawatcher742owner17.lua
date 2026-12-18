local E=require('bots/FuncLib/systems/log').emit
local u=EntIndexToHScript(3293)
if not u or u:IsNull()then E('[WATCHER74217_OWN_READ] entityMissing=true');return end
E('[WATCHER74217_OWN_READ] name='..u:GetUnitName()..' team='..u:GetTeamNumber()..' origin='..tostring(u:GetAbsOrigin())..' owner='..tostring(u:GetOwner())..' ownerEntity='..tostring(u:GetOwnerEntity())..' player='..tostring(u:GetPlayerOwnerID()))
for _,m in ipairs(u:FindAllModifiers())do local c=m:GetCaster();E('[WATCHER74217_MOD_READ] name='..m:GetName()..' stack='..m:GetStackCount()..' duration='..m:GetDuration()..' remaining='..m:GetRemainingTime()..' caster='..tostring(c)..' casterTeam='..tostring(c and not c:IsNull()and c:GetTeamNumber()))end
local mt=getmetatable(u);E('[WATCHER74217_META] metatable='..type(mt)..' index='..type(mt and mt.__index))
if type(mt)=='table'then for k,v in pairs(mt)do if type(k)=='string'and(k:lower():find('team')or k:lower():find('capture')or k:lower():find('lamp')or k:lower():find('watch'))then E('[WATCHER74217_METHOD] '..k..':'..type(v))end end end
for _,n in ipairs({'GetCapturingTeam','GetControllingTeam','GetCaptureTeam','GetActiveTeam','GetTeamForVision','GetCurrentTeam','GetWatcherState','GetLampState'})do E('[WATCHER74217_CANDIDATE_METHOD] '..n..':'..type(u[n]))end
for _,n in ipairs({'IsLocationVisible','IsLocationVisibleToTeam','IsUnitVisibleToTeam'})do E('[WATCHER74217_VISIBILITY_CAP] '..n..':'..type(_G[n]))end

local mt=getmetatable(u);if type(mt)=='table'and type(mt.__index)=='table'then for k,v in pairs(mt.__index)do if type(k)=='string'and(k:lower():find('team')or k:lower():find('capture')or k:lower():find('lamp')or k:lower():find('watch')or k:lower():find('vision'))then E('[WATCHER74217_INDEX_METHOD] '..k..':'..type(v))end end end
for _,team in ipairs({2,3})do
 local points={};for _,off in ipairs({Vector(0,0,0),Vector(400,0,0),Vector(0,400,0),Vector(-400,0,0),Vector(0,-400,0),Vector(750,0,0),Vector(0,750,0)})do points[#points+1]=tostring(IsLocationVisible(team,u:GetAbsOrigin()+off))end
 local providers={};for _,h in ipairs(FindUnitsInRadius(team,u:GetAbsOrigin(),nil,2200,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do providers[#providers+1]=h:GetUnitName()..':'..(h:GetAbsOrigin()-u:GetAbsOrigin()):Length2D()end
 E('[WATCHER74217_VISION_READ] team='..team..' center_E_N_W_S_750E_750N='..table.concat(points,',')..' localAlliedProviders='..table.concat(providers,','))
end
