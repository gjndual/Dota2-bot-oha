if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local e=Entities:First();local seen=0
while e and seen<20000 do
 local ok,c=pcall(function()return e:GetClassname()end)
 if ok and(c:find('rune',1,true)or c:find('lantern',1,true))then
  E('[RUNE74210_ENTITY] id='..e:entindex()..' class='..c..' name='..tostring(e.GetName and e:GetName())..' location='..tostring(e:GetAbsOrigin())..' RuneTypeAPI='..type(e.GetRuneType)..' touchAPI='..type(e.Touch))
 end
 e=Entities:Next(e);seen=seen+1
end
local u=PlayerResource:GetSelectedHeroEntity(2)
E('[RUNE74210_PICKUP_API_SAFE] hero='..u:GetUnitName()..' PickupRune='..type(u.PickupRune)..' PickupItem='..type(u.PickupItem)..' enum='..tostring(DOTA_UNIT_ORDER_PICKUP_RUNE))
