local E=require('bots/FuncLib/systems/log').emit
local wanted={npc_dota_hero_dazzle={'dazzle_poison_touch','damage'},npc_dota_hero_lina={'lina_light_strike_array','light_strike_array_damage'},npc_dota_hero_omniknight={'omniknight_purification','heal'}}
(GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')):SetContextThink('oha742TalentServerRead12',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 for id=0,9 do local h=PlayerResource:GetSelectedHeroEntity(id)
  if h and not h:IsNull()then local r=wanted[h:GetUnitName()]
   if r then local a=h:FindAbilityByName(r[1]);local talents={}
    for i=0,h:GetAbilityCount()-1 do local t=h:GetAbilityByIndex(i);if t and t:GetAbilityName():find('special_bonus',1,true)then talents[#talents+1]=i..':'..t:GetAbilityName()..':'..t:GetLevel()..':value='..t:GetSpecialValueFor('value')end end
    E('[TALENT74212_SERVER] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' hero='..h:GetUnitName()..' level='..h:GetLevel()..' ability='..a:GetAbilityName()..' abilityLevel='..a:GetLevel()..' key='..r[2]..' special='..a:GetSpecialValueFor(r[2])..' talents='..table.concat(talents,','))
   end
  end
 end
 return 10
end,1)
return true
