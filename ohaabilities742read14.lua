local E=require('bots/FuncLib/systems/log').emit
for k,v in pairs(_G)do if type(k)=='string'and k:find('DOTA_UNIT_ORDER_',1,true)and v==84 then E('[ORDER74214_ENUM] name='..k..' value='..v)end end
for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
 if h and not h:IsNull()then
  for slot=0,h:GetAbilityCount()-1 do local a=h:GetAbilityByIndex(slot)
   if a and a:GetLevel()>0 and(a:GetAbilityName()=='chen_zealot'or a:IsFullyCastable()and not a:IsActivated())then
    E('[ABILITY74214_NATIVE_READ] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' hero='..h:GetUnitName()..' alive='..tostring(h:IsAlive())..' ability='..a:GetAbilityName()..' level='..a:GetLevel()..' ready='..tostring(a:IsFullyCastable())..' hidden='..tostring(a:IsHidden())..' active='..tostring(a:IsActivated())..' behavior='..tostring(a:GetBehaviorInt())..' cd='..a:GetCooldownTimeRemaining())
   end
  end
 end
end
