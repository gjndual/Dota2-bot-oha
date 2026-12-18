-- Read-only native evidence. No hero orders, units, gold, positions or vision changes.
local E=require('bots/FuncLib/systems/log').emit
if OHA_COMPAT742_OBSERVER then return end;OHA_COMPAT742_OBSERVER=true
local host=GameRules:GetGameModeEntity()or assert(Entities:FindByName(nil,'dota_goodguys_fort'));local channels={}
local function Name(u)return u and not u:IsNull()and u.GetUnitName and u:GetUnitName()or'nil'end
local function Ability(a)return a and not a:IsNull()and a.GetAbilityName and a:GetAbilityName()or'nil'end
local function Actor(a)
 if not a or a:IsNull()then return ' attacker_entity=nil attacker_selected_body=false attacker_illusion=nil'end
 local id=a.GetPlayerOwnerID and a:GetPlayerOwnerID();local main=id and id>=0 and PlayerResource:GetSelectedHeroEntity(id)or nil
 return ' attacker_entity='..a:entindex()..' attacker_selected_body='..tostring(a==main)..' attacker_illusion='..tostring(a.IsIllusion and a:IsIllusion())
end
local function Safe(fn)if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return end;local ok,err=pcall(fn);if not ok then E('[TEMPO_OBSERVER_ERROR] '..tostring(err))end end
ListenToGameEvent('dota_player_used_ability',function(e)E('[TEMPO_NATIVE_ABILITY] t='..GameRules:GetDOTATime(false,false)..' pid='..tostring(e.PlayerID)..' ability='..tostring(e.abilityname))end,nil)
ListenToGameEvent('entity_hurt',function(e)Safe(function()
 local v=e.entindex_killed and EntIndexToHScript(e.entindex_killed);local a=e.entindex_attacker and EntIndexToHScript(e.entindex_attacker)
 if not v or not a or v:IsNull()or a:IsNull()then return end
 local inf=e.entindex_inflictor and EntIndexToHScript(e.entindex_inflictor);local n=Name(v)
 if v:IsBuilding()then E('[TEMPO_BUILDING_HURT] t='..GameRules:GetDOTATime(false,false)..' building='..n..' team='..v:GetTeamNumber()..' hp='..v:GetHealth()..' damage='..tostring(e.damage)..' attacker='..Name(a)..' pid='..tostring(a.GetPlayerOwnerID and a:GetPlayerOwnerID())..' inflictor='..Ability(inf)..Actor(a))
 elseif n=='npc_dota_roshan'or n=='npc_dota_miniboss'then
  E('[TEMPO_BOSS_HURT] t='..GameRules:GetDOTATime(false,false)..' unit='..n..' entity='..e.entindex_killed..' hp='..v:GetHealth()..' damage='..tostring(e.damage)..' attacker='..Name(a)..' pid='..tostring(a.GetPlayerOwnerID and a:GetPlayerOwnerID())..' inflictor='..Ability(inf)..Actor(a))
 elseif n:find('^npc_dota_neutral_')and v:GetTeamNumber()==4 and a.GetPlayerOwnerID and a:GetPlayerOwnerID()>=0 then
  E('[TEMPO_NEUTRAL_HURT] t='..GameRules:GetDOTATime(false,false)..' unit='..n..' entity='..e.entindex_killed..' hp='..v:GetHealth()..' damage='..tostring(e.damage)..' attacker='..Name(a)..' pid='..a:GetPlayerOwnerID()..' inflictor='..Ability(inf)..Actor(a))
 elseif n:find('^npc_dota_creep_')and a.GetPlayerOwnerID and a:GetPlayerOwnerID()>=0 then
  E('[TEMPO_LANE_CREEP_HURT] t='..GameRules:GetDOTATime(false,false)..' entity='..e.entindex_killed..' unit='..n..' team='..v:GetTeamNumber()..' hp='..v:GetHealth()..' damage='..tostring(e.damage)..' attacker='..Name(a)..' pid='..a:GetPlayerOwnerID()..' inflictor='..Ability(inf)..Actor(a))
 elseif v:IsHero()and a.GetPlayerOwnerID and v:GetTeamNumber()~=a:GetTeamNumber()then E('[TEMPO_HERO_HURT] t='..GameRules:GetDOTATime(false,false)..' victim='..v:GetPlayerOwnerID()..' illusion='..tostring(v:IsIllusion())..' attacker='..a:GetPlayerOwnerID()..' damage='..tostring(e.damage)..' hp='..v:GetHealth()..' inflictor='..Ability(inf)..' victim_entity='..v:entindex()..Actor(a))end
end)end,nil)
ListenToGameEvent('entity_killed',function(e)Safe(function()
 local u=e.entindex_killed and EntIndexToHScript(e.entindex_killed)
 if u and not u:IsNull()and Name(u):find('^npc_dota_neutral_')and u:GetTeamNumber()==4 then
  local a=e.entindex_attacker and EntIndexToHScript(e.entindex_attacker)
  E('[TEMPO_NEUTRAL_KILL] t='..GameRules:GetDOTATime(false,false)..' unit='..Name(u)..' entity='..e.entindex_killed..' attacker='..Name(a)..' pid='..tostring(a and a.GetPlayerOwnerID and a:GetPlayerOwnerID())..Actor(a))
 end
 if u and not u:IsNull()and(Name(u):find('^npc_dota_creep_goodguys_')or Name(u):find('^npc_dota_creep_badguys_'))then
  local a=e.entindex_attacker and EntIndexToHScript(e.entindex_attacker)
  if a and a.GetPlayerOwnerID and a:GetPlayerOwnerID()>=0 then local pos=u:GetAbsOrigin();E('[TEMPO_LANE_CREEP_KILL] t='..GameRules:GetDOTATime(false,false)..' unit='..Name(u)..' entity='..e.entindex_killed..' team='..u:GetTeamNumber()..' x='..pos.x..' y='..pos.y..' pid='..a:GetPlayerOwnerID()..' attacker='..Name(a)..Actor(a))end
 end
 if u and not u:IsNull()and(Name(u)=='npc_dota_roshan'or Name(u)=='npc_dota_miniboss')then E('[TEMPO_BOSS_KILL] t='..GameRules:GetDOTATime(false,false)..' unit='..Name(u))end
 if u and not u:IsNull()and(u:IsHero()or u:IsBuilding())then E('[TEMPO_NATIVE_DEATH] t='..GameRules:GetDOTATime(false,false)..' unit='..Name(u)..' pid='..tostring(u.GetPlayerOwnerID and u:GetPlayerOwnerID())..' illusion='..tostring(u:IsIllusion())..' team='..u:GetTeamNumber())end
end)end,nil)
ListenToGameEvent('dota_rune_activated_server',function(e)local row={};for k,v in pairs(e)do row[#row+1]=tostring(k)..':'..tostring(v)end;E('[TEMPO_NATIVE_RUNE] t='..GameRules:GetDOTATime(false,false)..' data='..table.concat(row,','))end,nil)
host:SetContextThink('compat742_readonly_observer',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then E('[TEMPO_NATIVE_END] t='..GameRules:GetDOTATime(false,false));return nil end
 local now=GameRules:GetDOTATime(false,false)
 if now>=(OHA_TEMPO_RESOURCE_READ_AT or -1)then
  OHA_TEMPO_RESOURCE_READ_AT=now+2
  for _,point in ipairs({Vector(-8088,768,39),Vector(8167,-1142,38)})do
   for _,resource in ipairs(Entities:FindAllInSphere(point,550)or{})do Safe(function()
    if resource.GetUnitName then local name=Name(resource)
     if name:find('xp_fountain',1,true)or name:find('wisdom',1,true)then
      local pos=resource:GetAbsOrigin();local ab={}
      for slot=0,0 do local a=resource:GetAbilityByIndex(slot);if a then
       local charges=a.GetCurrentAbilityCharges and a:GetCurrentAbilityCharges()or'nil'
       ab[#ab+1]=Ability(a)..':'..tostring(charges)
      end end
      E(string.format('[TEMPO_RESOURCE_STATE] t=%.2f name=%s x=%.1f y=%.1f abilities=%s',now,name,pos.x,pos.y,table.concat(ab,',')))
     end
    end
   end)end
  end
 end

 if now>=(OHA_BOSS_WORLD_AUDIT_NEXT or -1)then
  OHA_BOSS_WORLD_AUDIT_NEXT=now+30
  for _,class in ipairs({'npc_dota_roshan','npc_dota_miniboss'})do for _,u in ipairs(Entities:FindAllByClassname(class)or{})do Safe(function()
   if u.GetUnitName and not u:IsNull()then local pos=u:GetAbsOrigin();E('[TEMPO_BOSS_WORLD] t='..now..' unit='..Name(u)..' alive='..tostring(u:IsAlive())..' hp='..u:GetHealth()..' maxhp='..u:GetMaxHealth()..' x='..pos.x..' y='..pos.y..' z='..pos.z)end
  end)end end
 end
 local ids={}
 for _,team in ipairs({2,3})do for n=1,PlayerResource:GetPlayerCountForTeam(team)do ids[#ids+1]=PlayerResource:GetNthPlayerIDOnTeam(team,n)end end
 for _,id in ipairs(ids)do Safe(function()
  local u=PlayerResource:GetSelectedHeroEntity(id);if not u or u:IsNull()then return end
  local pos=u:GetAbsOrigin();local active=u:GetCurrentActiveAbility();local ch=u:IsChanneling()and Ability(active)or'nil';local items={}
  for slot=0,18 do local item=u:GetItemInSlot(slot);if item then items[#items+1]=slot..':'..Ability(item)..':'..item:GetCurrentCharges()end end
  if channels[id]~=ch then E('[TEMPO_NATIVE_CHANNEL] t='..now..' pid='..id..' channel='..ch..' previous='..tostring(channels[id]));channels[id]=ch end
  if now>=(u._tempoReadonlyEconomyAt or -1)then
   u._tempoReadonlyEconomyAt=now+3
   E(string.format('[TEMPO_NATIVE_ECONOMY] t=%.2f pid=%d lh=%d denies=%d networth=%d',now,id,PlayerResource:GetLastHits(id),PlayerResource:GetDenies(id),PlayerResource:GetNetWorth(id)))
  end
  E(string.format('[TEMPO_NATIVE_STATE] t=%.2f pid=%d team=%d hero=%s alive=%s hp=%.1f maxhp=%.1f mana=%.1f level=%d xp=%d x=%.1f y=%.1f z=%.1f attack=%s channel=%s items=%s',now,id,u:GetTeamNumber(),Name(u),tostring(u:IsAlive()),u:GetHealth(),u:GetMaxHealth(),u:GetMana(),u:GetLevel(),u:GetCurrentXP(),pos.x,pos.y,pos.z,Name(u:GetAttackTarget()),ch,table.concat(items,',')))
 end)end
 return .5
end,.1)
E('[TEMPO_OBSERVER_ENABLED] actualInventoryHPXPChannelsDamageBuildingsRuneEvidence true noOrders true serverCustomBotFieldsNotSharedNotInterpreted')
