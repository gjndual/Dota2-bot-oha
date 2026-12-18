local E=require('bots/FuncLib/systems/log').emit
local id,h
for pid=0,23 do local u=PlayerResource:GetSelectedHeroEntity(pid);if u and not u:IsNull()and u:GetUnitName()=='npc_dota_hero_chen'then id,h=pid,u;break end end
if h then
 for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,30000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
  if u:GetPlayerOwnerID()==id and not u:IsHero()then
   local spells,mods={},{}
   for i=0,u:GetAbilityCount()-1 do local a=u:GetAbilityByIndex(i);if a then spells[#spells+1]=a:GetAbilityName()..':lv='..a:GetLevel()..':active='..tostring(a:IsActivated())..':hidden='..tostring(a:IsHidden())end end
   for _,m in ipairs(u:FindAllModifiers())do mods[#mods+1]=m:GetName()end
   E('[CHEN74213_NATIVE_ARMY] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' unit='..u:GetUnitName()..' entity='..u:entindex()..' alive='..tostring(u:IsAlive())..' mods='..table.concat(mods,',')..' abilities='..table.concat(spells,','))
  end
 end
end
