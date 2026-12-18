-- Read-only current unit/ability/modifier snapshot, never issues a gameplay order.
local E=require('bots/FuncLib/systems/log').emit
local count=0;local u=Entities:First()
while u and count<30000 do
 count=count+1
 if u.GetUnitName then
  local name=u:GetUnitName()or''
  if name:find('brewmaster_',1,true)or name:find('chen_',1,true)or name:find('thunderhide',1,true)or name:find('lone_druid_bear',1,true)then
   local p=u:GetAbsOrigin();local abilities={}
   for slot=0,23 do local a=u:GetAbilityByIndex(slot);if a then
    abilities[#abilities+1]=a:GetAbilityName()..':'..a:GetLevel()..':'..tostring(a:GetBehaviorInt())..':'..tostring(a:GetCooldownTimeRemaining())
   end end
   E('[CAPABILITY742_UNIT] t='..GameRules:GetDOTATime(false,false)..' entity='..u:entindex()..' name='..name..' pid='..tostring(u.GetPlayerOwnerID and u:GetPlayerOwnerID())..' point='..tostring(p)..' abilities='..table.concat(abilities,','))
  end
 end
 u=Entities:Next(u)
end
E('[CAPABILITY742_CLOCK] t='..GameRules:GetDOTATime(false,false)..' daytime='..tostring(GameRules:IsDaytime())..' timeofday='..GameRules:GetTimeOfDay())
