local E=require('bots/FuncLib/systems/log').emit
if OHA742_PROBE03 then return end;OHA742_PROBE03=true
local untilTime=GameRules:GetDOTATime(false,false)+480;local cloneLogged=false;local prior=''
GameRules:GetGameModeEntity():SetContextThink('probe74203',function()
 local now=GameRules:GetDOTATime(false,false);if now>untilTime or GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local p=PlayerResource:GetSelectedHeroEntity(1)
 if p and p:GetLevel()>=18 then
  local data={}
  for _,n in ipairs({'pugna_oblivion_savant','pugna_nether_blast','pugna_life_drain'})do local a=p:FindAbilityByName(n)
   if a then local ok,charges=pcall(function()return a:GetCurrentAbilityCharges()end)
    data[#data+1]=n..':chargesOK='..tostring(ok)..':charges='..tostring(charges)..':cd='..string.format('%.1f',a:GetCooldownTimeRemaining())..':castable='..tostring(a:IsFullyCastable())
   end
  end
  local mods={};for _,m in ipairs(p:FindAllModifiers())do if m:GetName():find('savant',1,true)then mods[#mods+1]=m:GetName()..':'..m:GetStackCount()end end
  local signature=table.concat(data,'|')..' mods='..table.concat(mods,',')
  if signature~=prior then prior=signature;E('[PROBE742_PUGNA_CHARGES] t='..now..' '..signature)end
 end
 if not cloneLogged and now>30 then
  local list=Entities:FindAllByClassname('npc_dota_hero_meepo')or{};if #list>=2 then cloneLogged=true
   for _,u in ipairs(list)do local id=u:GetPlayerOwnerID();local main=id>=0 and PlayerResource:GetSelectedHeroEntity(id);local items={};for slot=0,8 do local a=u:GetItemInSlot(slot);if a then items[#items+1]=slot..':'..a:GetAbilityName()end end
    local spells={};for slot=0,8 do local a=u:GetAbilityByIndex(slot);if a then spells[#spells+1]=a:GetAbilityName()..':'..a:GetLevel()..':'..tostring(a:IsHidden())end end
    E('[PROBE742_MEEPO_BODY] entity='..u:entindex()..' selected='..tostring(main==u)..' clone='..tostring(u:IsClone())..' items='..table.concat(items,',')..' spells='..table.concat(spells,','))
   end
  end
 end
 return 1
end,0)
