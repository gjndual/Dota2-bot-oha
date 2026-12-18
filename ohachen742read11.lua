if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local h=PlayerResource:GetSelectedHeroEntity(9)
for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,30000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
 if u~=h and u:GetPlayerOwnerID()==9 then local abilities={}
  for i=0,u:GetAbilityCount()-1 do local a=u:GetAbilityByIndex(i);if a then abilities[#abilities+1]=a:GetAbilityName()..':lv'..a:GetLevel()end end
  E('[CHEN74211_NATIVE_UNIT] id='..u:entindex()..' name='..u:GetUnitName()..' alive='..tostring(u:IsAlive())..' isHero='..tostring(u:IsHero())..' illusion='..tostring(u:IsIllusion())..' persuasion='..tostring(u:HasModifier('modifier_chen_holy_persuasion'))..' abilities='..table.concat(abilities,','))
 end
end
