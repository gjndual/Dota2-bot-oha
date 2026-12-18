-- TEMPORARY readonly Watcher capability inspection.
local E=require('bots/FuncLib/systems/log').emit
for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
 if h and not h:IsNull()and h:GetUnitName()=='npc_dota_hero_grimstroke'then
  local a=h:FindAbilityByName('ability_lamp_use');local fs={}
  for _,key in ipairs({'Interact','InteractWith','Capture','CaptureOutpost','CaptureWatcher','AddAbility','RemoveAbility','CastAbilityOnTarget','GetAbilityCount'})do fs[#fs+1]=key..':'..type(h[key])end
  E('[WATCHER74216_CAP_HERO] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' lampAbility='..tostring(a)..' methods='..table.concat(fs,',')..' abilityCount='..h:GetAbilityCount())
 end
end
for _,u in ipairs(Entities:FindAllByClassname('npc_dota_lantern'))do
 local mods={};for _,m in ipairs(u:FindAllModifiers())do mods[#mods+1]=m:GetName()..':'..m:GetStackCount()end
 local a=u:FindAbilityByName('ability_lamp_use');local fs={}
 for _,key in ipairs({'Interact','Capture','CaptureOutpost','CaptureWatcher','Use','OnUse','GetAbilityCount'})do fs[#fs+1]=key..':'..type(u[key])end
 E('[WATCHER74216_CAP_LAMP] entity='..u:entindex()..' origin='..tostring(u:GetAbsOrigin())..' team='..u:GetTeamNumber()..' ability='..tostring(a)..' methods='..table.concat(fs,',')..' modifiers='..table.concat(mods,','))
end
E('[WATCHER74216_CAP_DONE] noOrdersNoAbilitiesAdded=true')
