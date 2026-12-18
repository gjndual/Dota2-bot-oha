if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local lamps=Entities:FindAllByClassname('npc_dota_lantern')
for id=0,9 do local h=PlayerResource:GetSelectedHeroEntity(id)
 if h and not h:IsNull()then
  local a=h:FindAbilityByName('ability_lamp_use');local best,dist
  for _,l in ipairs(lamps)do local d=(h:GetAbsOrigin()-l:GetAbsOrigin()):Length2D();if not dist or d<dist then best=l;dist=d end end
  E('[WATCHER74210_NATIVE_READ] pid='..id..' alive='..tostring(h:IsAlive())..' nearest='..tostring(best and best:entindex())..' distance='..tostring(dist)..' team='..tostring(best and best:GetTeamNumber())..' lampAbility='..tostring(a and a:GetAbilityName())..' trained='..tostring(a and a:GetLevel())..' hidden='..tostring(a and a:IsHidden())..' active='..tostring(a and a:IsActivated())..' ready='..tostring(a and a:IsFullyCastable())..' channel='..tostring(h:IsChanneling()))
 end
end
