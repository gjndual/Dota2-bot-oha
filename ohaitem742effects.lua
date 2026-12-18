-- TEMPORARY read-only native item effects; never packaged.
local E=require('bots/FuncLib/systems/log').emit
OHA742_ITEM_EFFECTS=true
local last={};local untilTime=GameRules:GetDOTATime(false,false)+360
local function Snapshot(u,id,initial)
 local mods={};local ok,err=pcall(function()
  for _,m in ipairs(u:FindAllModifiers())do
   local n=m:GetName()
   if initial or n:find('starforge',1,true)or n:find('skypiercer',1,true)or n:find('ristul',1,true)or n:find('caduceus',1,true)or n:find('force_staff',1,true)or n:find('halberd',1,true)or n:find('sabatons',1,true)or n:find('bloodslinger',1,true)or n:find('roshan',1,true)then
    mods[#mods+1]=n..':'..string.format('%.2f',m:GetRemainingTime())
   end
  end
 end)
 local a=u:GetCurrentActiveAbility();local channel=u:IsChanneling()and a and a:GetAbilityName()or'none'
 local names={};for _,m in ipairs(mods)do names[#names+1]=m:match('^[^:]+')end
 local signature=table.concat(names,'|')..' disarmed='..tostring(u:IsDisarmed())..' channel='..channel
 if initial or last[id]~=signature then last[id]=signature
  E('[ITEM742_EFFECT] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' alive='..tostring(u:IsAlive())..' point='..tostring(u:GetAbsOrigin())..' hp='..u:GetHealth()..' modsOK='..tostring(ok)..' state='..signature..' remaining='..table.concat(mods,'|')..' error='..tostring(err))
 end
end
for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id);if u then Snapshot(u,id,true)end end
GameRules:GetGameModeEntity():SetContextThink('item742_effects',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME or GameRules:GetDOTATime(false,false)>untilTime then return nil end
 for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id);if u and not u:IsNull()then Snapshot(u,id,false)end end
 return .25
end,0)
for _,u in ipairs(Entities:FindAllByClassname('npc_dota_roshans_banner')or{})do E('[ITEM742_BANNER_ENTITY] name='..u:GetUnitName()..' team='..u:GetTeamNumber()..' point='..tostring(u:GetAbsOrigin()))end
