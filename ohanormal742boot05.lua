-- TEMPORARY 7.42 normal05 minimal observer + one explicit RedLedger fixture.
if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
E('[NORMAL74205_ENTRY] GameRules='..type(GameRules)..' Entities='..type(Entities)..' alreadyReady='..tostring(OHA742_NORMAL05_READY))
local function Setup()
if OHA742_NORMAL05_READY then return end
local host=assert(GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort'),'native host unavailable');
E('[NORMAL74205_HOST] ok=true')
local loaded,why=pcall(require,'bots.FretBots')
E('[NORMAL74205_BOOT] fret='..tostring(loaded)..' reason='..tostring(why)..' client=6983 build=26777257 userConfigUnchanged=true noLevelGoldComponentGrants=true')
if not loaded then return end
Convars:SetFloat('host_timescale',2)
local function T()return GameRules:GetDOTATime(false,false)end
local function V(u)return u and not u:IsNull()end
local function Name(u)return V(u)and u.GetUnitName and u:GetUnitName()or'nil'end
local function Ability(a)return V(a)and a.GetAbilityName and a:GetAbilityName()or'nil'end
local function Safe(phase,fn)local ok,err=pcall(fn);if not ok then E('[NORMAL74205_OBSERVER_ERROR] phase='..phase..' error='..tostring(err))end end
local wanted={item_red_ledger=true,item_berserkers_sabatons=true,item_caduceus=true,item_skypiercer=true,item_starforge=true,item_bloodslinger=true,item_ristuls_devotion=true}
local ids={};local ready=false;local seeded=false;local itemStates={};local channels={};local born={};local nextSnapshot=-999
ListenToGameEvent('dota_player_used_ability',function(e)
 E('[NORMAL74205_NATIVE_USE] t='..T()..' pid='..tostring(e.PlayerID)..' ability='..tostring(e.abilityname))
end,nil)
ListenToGameEvent('entity_hurt',function(e)Safe('damage',function()
 local v=e.entindex_killed and EntIndexToHScript(e.entindex_killed);local a=e.entindex_attacker and EntIndexToHScript(e.entindex_attacker)
 if not V(v)or not V(a)then return end;local inf=e.entindex_inflictor and EntIndexToHScript(e.entindex_inflictor)
 if v:IsBuilding()or v:IsHero()and v:GetTeamNumber()~=a:GetTeamNumber()then
  E('[NORMAL74205_DAMAGE] t='..T()..' victim='..Name(v)..' victim_entity='..v:entindex()..' attacker='..Name(a)..' attacker_entity='..a:entindex()..' pid='..tostring(a.GetPlayerOwnerID and a:GetPlayerOwnerID())..' damage='..tostring(e.damage)..' hp='..v:GetHealth()..' inflictor='..Ability(inf))
 end
end)end,nil)
ListenToGameEvent('entity_killed',function(e)Safe('death',function()
 local u=e.entindex_killed and EntIndexToHScript(e.entindex_killed)
 if V(u)and(u:IsHero()or u:IsBuilding()or Name(u)=='npc_dota_roshan'or Name(u)=='npc_dota_miniboss')then E('[NORMAL74205_DEATH] t='..T()..' unit='..Name(u)..' entity='..u:entindex()..' team='..u:GetTeamNumber())end
end)end,nil)
local function Snapshot(u,id,now)
 local p=u:GetAbsOrigin();local active=u:GetCurrentActiveAbility();local channel=u:IsChanneling()and Ability(active)or'nil';local inventory={}
 for slot=0,18 do local a=u:GetItemInSlot(slot)
  if V(a)then
   local name=Ability(a);inventory[#inventory+1]=slot..':'..name
   if wanted[name]then
    local sig=slot..':'..tostring(a:GetToggleState())..':'..math.ceil(a:GetCooldownTimeRemaining());local key=a:entindex()
    if itemStates[key]~=sig then itemStates[key]=sig
     local mods={};for _,m in ipairs(u:FindAllModifiers())do local n=m:GetName();if n:find('ledger',1,true)or n:find('armlet',1,true)or n:find('sabatons',1,true)then mods[#mods+1]=n..':'..m:GetStackCount()end end
     E('[NORMAL74205_ITEM] t='..now..' pid='..id..' slot='..slot..' name='..name..' toggle='..tostring(a:GetToggleState())..' cd='..a:GetCooldownTimeRemaining()..' castable='..tostring(a:IsFullyCastable())..' hp='..u:GetHealth()..' maxhp='..u:GetMaxHealth()..' modifiers='..table.concat(mods,','))
    end
   end
  end
 end
 if channels[id]~=channel then channels[id]=channel;E('[NORMAL74205_CHANNEL] t='..now..' pid='..id..' actual='..channel)end
 E('[NORMAL74205_STATE] t='..now..' pid='..id..' hero='..Name(u)..' alive='..tostring(u:IsAlive())..' x='..p.x..' y='..p.y..' z='..p.z..' hp='..u:GetHealth()..' level='..u:GetLevel()..' gold='..u:GetGold()..' lh='..PlayerResource:GetLastHits(id)..' denies='..PlayerResource:GetDenies(id)..' attack='..Name(u:GetAttackTarget())..' inventory='..table.concat(inventory,','))
end
host:SetContextThink('normal74205_minimal',function()
 local ok,res=pcall(function()
  local now=T()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then Convars:SetFloat('host_timescale',1);E('[NORMAL74205_END] t='..now);return nil end
  if not ready then
   local list={};local counts={[2]=0,[3]=0}
   for _,team in ipairs({2,3})do for n=1,PlayerResource:GetPlayerCountForTeam(team)do local id=PlayerResource:GetNthPlayerIDOnTeam(team,n)
    if PlayerResource:GetSteamAccountID(id)==0 then local u=PlayerResource:GetSelectedHeroEntity(id);if not V(u)then return .5 end;list[#list+1]=id;counts[team]=counts[team]+1 end
   end end
   if #list~=10 or counts[2]~=5 or counts[3]~=5 then return .5 end;ids=list;ready=true
   for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);E('[NORMAL74205_ROSTER] pid='..id..' team='..u:GetTeamNumber()..' hero='..Name(u))end
   E('[NORMAL74205_READY] actualBots=10 humanCoach=true noLevelsGoldComponents=true controlledNeutralLedgerAt90Only=true')
  end
  if now>90 and not seeded then
   local u=PlayerResource:GetSelectedHeroEntity(4)
   if V(u)and u:IsAlive()then
    local a=u:AddItemByName('item_red_ledger');if not V(a)then error('Ledger fixture creation failed')end
    local found;for slot=0,18 do if u:GetItemInSlot(slot)==a then found=slot;break end end
    if found and found~=16 then u:SwapItems(found,16)end;seeded=true
    E('[NORMAL74205_LEDGER_FIXTURE] t='..now..' pid=4 originalSlot='..tostring(found)..' requestedNeutralSlot=16 noGoldOrLevelMutation=true')
   end
  end
  local tor=Entities:FindByClassname(nil,'npc_dota_miniboss')
  if V(tor)and not born[tor:entindex()]then born[tor:entindex()]=true;E('[NORMAL74205_TORMENTOR] t='..now..' loc='..tostring(tor:GetAbsOrigin())..' created='..tostring(tor.GetCreationTime and tor:GetCreationTime()))end
  if now>=nextSnapshot then nextSnapshot=now+1;for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);if V(u)then Safe('snapshot_pid'..id,function()Snapshot(u,id,now)end)end end end
  return .5
 end)
 if not ok then E('[NORMAL74205_OBSERVER_ERROR] phase=main error='..tostring(res));return 2 end
 return res
end,.5)

ListenToGameEvent('npc_spawned',function(e)Safe('brew_spawn',function()
 local u=e.entindex and EntIndexToHScript(e.entindex);if not V(u)or not Name(u):find('npc_dota_brewmaster_',1,true)then return end
 local fields={}
 for slot=0,8 do local a=u:GetAbilityByIndex(slot);if V(a)then fields[#fields+1]=Ability(a)..':behavior='..tostring(a.GetBehaviorInt and a:GetBehaviorInt()or a:GetBehavior())..':range='..tostring(a:GetCastRange(u:GetAbsOrigin(),nil))..':SetVector='..type(a.SetVectorTargetPosition)end end
 E('[BREW742_NATIVE_UNIT] t='..T()..' unit='..Name(u)..' entity='..u:entindex()..' spells='..table.concat(fields,','))
end)end,nil)

Safe('four_cliff_ground',function()
 for _,p in ipairs({Vector(-1288.532471,-4351.110352,0),Vector(-4352,-1024,0),Vector(4608,768,0),Vector(1019,3568,0)})do
  local levels={};for _,offset in ipairs({Vector(0,0,0),Vector(256,0,0),Vector(-256,0,0),Vector(0,256,0),Vector(0,-256,0)})do local q=p+offset;levels[#levels+1]=tostring(GetGroundHeight(q,nil))end
  E('[NORMAL74205_CLIFF_TERRAIN] xy='..p.x..','..p.y..' center_E_W_N_S='..table.concat(levels,','))
 end
end)

OHA742_NORMAL05_READY=true
end
local ok,why=pcall(Setup)
if not ok then E('[NORMAL74205_SETUP_ERROR] '..tostring(why))end
