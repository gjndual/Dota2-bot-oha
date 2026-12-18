local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
local function V(u)return u and not u:IsNull()end
local function Name(u)return V(u)and u.GetAbilityName and u:GetAbilityName()or'nil'end
local last={}
host:SetContextThink('oha742WorldRead12',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local lamps=Entities:FindAllByClassname('npc_dota_lantern');local now=GameRules:GetDOTATime(false,false)
 for _,u in ipairs(lamps)do
  local spells,mods={},{};for slot=0,u:GetAbilityCount()-1 do local a=u:GetAbilityByIndex(slot);if V(a)then spells[#spells+1]=Name(a)..':'..a:GetLevel()end end
  for _,m in ipairs(u:FindAllModifiers())do mods[#mods+1]=m:GetName()..':'..m:GetStackCount()end
  local s=u:GetTeamNumber()..':'..table.concat(mods,',')
  if s~=last[u:entindex()]then last[u:entindex()]=s;E('[WATCHER74212_NATIVE_STATE] t='..now..' entity='..u:entindex()..' name='..u:GetUnitName()..' team='..u:GetTeamNumber()..' origin='..tostring(u:GetAbsOrigin())..' spells='..table.concat(spells,',')..' mods='..table.concat(mods,','))end
 end
 for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
  if V(h)and h:IsAlive()then for _,u in ipairs(lamps)do
   local d=(h:GetAbsOrigin()-u:GetAbsOrigin()):Length2D()
   if d<=350 then E('[WATCHER74212_NATIVE_NEAR] t='..now..' pid='..id..' lamp='..u:entindex()..' distance='..d..' alive='..tostring(u:IsAlive())..' team='..u:GetTeamNumber()..' heroTeam='..h:GetTeamNumber()..' channel='..tostring(h:IsChanneling())..' active='..Name(h:GetCurrentActiveAbility()))end
  end end
 end
 return 5
end,1)
E('[WATCHER74212_READ_INSTALLED] noOrders=true')
