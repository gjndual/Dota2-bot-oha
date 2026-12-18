-- TEMPORARY 7.42 Turbo11 no-initial-grant observer. Opening and native hero behavior.
if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
E('[TURBO74214_ENTRY] GameRules='..type(GameRules)..' Entities='..type(Entities)..' alreadyReady='..tostring(OHA742_TURBO14_READY))
local function Setup()
if OHA742_TURBO14_READY then return end
local host=assert(GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort'),'native host unavailable');
require('bots.FretBots.RunePickupRuntime').Install()
package.loaded['bots.ohatalent742server12']=nil;require('bots.ohatalent742server12')
E('[TURBO74214_HOST] ok=true')
local loaded,why=pcall(require,'bots.FretBots')
E('[TURBO74214_BOOT] fret='..tostring(loaded)..' reason='..tostring(why)..' client=6983 build=26777257 userConfigUnchanged=true controlledLevelsGoldAndTwoUpgradeItems=false')
if not loaded then return end
Convars:SetFloat('host_timescale',1)
local function T()return GameRules:GetDOTATime(false,false)end
local function V(u)return u and not u:IsNull()end
local function Name(u)return V(u)and u.GetUnitName and u:GetUnitName()or'nil'end
local function Ability(a)return V(a)and a.GetAbilityName and a:GetAbilityName()or'nil'end
local function Safe(phase,fn)local ok,err=pcall(fn);if not ok then E('[TURBO74214_OBSERVER_ERROR] phase='..phase..' error='..tostring(err))end end
local wanted={item_red_ledger=true,item_berserkers_sabatons=true,item_caduceus=true,item_skypiercer=true,item_starforge=true,item_bloodslinger=true,item_ristuls_devotion=true}
local ids={};local ready=false;local seeded=false;local itemStates={};local channels={};local born={};local nextSnapshot=-999;local scenes=false
ListenToGameEvent('dota_player_used_ability',function(e)
 E('[TURBO74214_NATIVE_USE] t='..T()..' pid='..tostring(e.PlayerID)..' ability='..tostring(e.abilityname))
end,nil)
ListenToGameEvent('entity_hurt',function(e)Safe('damage',function()
 local v=e.entindex_killed and EntIndexToHScript(e.entindex_killed);local a=e.entindex_attacker and EntIndexToHScript(e.entindex_attacker)
 if not V(v)or not V(a)then return end;local inf=e.entindex_inflictor and EntIndexToHScript(e.entindex_inflictor)
 if v:IsBuilding()or v:IsHero()and v:GetTeamNumber()~=a:GetTeamNumber()then
  E('[TURBO74214_DAMAGE] t='..T()..' victim='..Name(v)..' victim_entity='..v:entindex()..' attacker='..Name(a)..' attacker_entity='..a:entindex()..' pid='..tostring(a.GetPlayerOwnerID and a:GetPlayerOwnerID())..' damage='..tostring(e.damage)..' hp='..v:GetHealth()..' inflictor='..Ability(inf))
 end
end)end,nil)
ListenToGameEvent('entity_killed',function(e)Safe('death',function()
 local u=e.entindex_killed and EntIndexToHScript(e.entindex_killed)
 if V(u)and(u:IsHero()or u:IsBuilding()or Name(u)=='npc_dota_roshan'or Name(u)=='npc_dota_miniboss')then E('[TURBO74214_DEATH] t='..T()..' unit='..Name(u)..' entity='..u:entindex()..' team='..u:GetTeamNumber())end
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
     E('[TURBO74214_ITEM] t='..now..' pid='..id..' slot='..slot..' name='..name..' toggle='..tostring(a:GetToggleState())..' cd='..a:GetCooldownTimeRemaining()..' castable='..tostring(a:IsFullyCastable())..' hp='..u:GetHealth()..' maxhp='..u:GetMaxHealth()..' modifiers='..table.concat(mods,','))
    end
   end
  end
 end
 if channels[id]~=channel then channels[id]=channel;E('[TURBO74214_CHANNEL] t='..now..' pid='..id..' actual='..channel)end
 E('[TURBO74214_STATE] t='..now..' pid='..id..' hero='..Name(u)..' alive='..tostring(u:IsAlive())..' x='..p.x..' y='..p.y..' z='..p.z..' hp='..u:GetHealth()..' level='..u:GetLevel()..' gold='..u:GetGold()..' lh='..PlayerResource:GetLastHits(id)..' denies='..PlayerResource:GetDenies(id)..' attack='..Name(u:GetAttackTarget())..' inventory='..table.concat(inventory,','))
end
host:SetContextThink('turbo74214_minimal',function()
 local ok,res=pcall(function()
  local now=T()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then Convars:SetFloat('host_timescale',1);E('[TURBO74214_END] t='..now);return nil end
  if not ready then
   local list={};local counts={[2]=0,[3]=0}
   for _,team in ipairs({2,3})do for n=1,PlayerResource:GetPlayerCountForTeam(team)do local id=PlayerResource:GetNthPlayerIDOnTeam(team,n)
    if PlayerResource:GetSteamAccountID(id)==0 then local u=PlayerResource:GetSelectedHeroEntity(id);if not V(u)then return .5 end;list[#list+1]=id;counts[team]=counts[team]+1 end
   end end
   if #list~=10 or counts[2]~=5 or counts[3]~=5 then return .5 end;ids=list;ready=true
   for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);E('[TURBO74214_ROSTER] pid='..id..' team='..u:GetTeamNumber()..' hero='..Name(u)..' entity='..u:entindex())end
   E('[TURBO74214_READY] mode=23_from_native_bot_probe  actualBots=10 humanCoach=true controlledLevel18Gold14000=false ordinaryShopping=true noFinalGearGrants=true')
  end
  if now>120 and not seeded then
   for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);u:SetGold(30000,true);u:SetGold(0,false);while u:GetLevel()<25 do u:HeroLevelUp(false)end;E('[TURBO74214_FIXTURE] t='..now..' pid='..id..' level25gold30000=true noFinalBuildGrant=true')end
   local gear={npc_dota_hero_abyssal_underlord='item_ultimate_scepter',npc_dota_hero_dazzle='item_aghanims_shard',npc_dota_hero_chen='item_aghanims_shard'};for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);local item=gear[Name(u)];if item then u:AddItemByName(item);E('[TURBO74214_UPGRADE_FIXTURE] pid='..id..' hero='..Name(u)..' item='..item..' fixtureOnlyNotPurchaseCredit=true')end end
   seeded=true
  end
  if now>170 and not scenes then scenes=true;local good,why=pcall(require,'bots.ohachen742combined14');E('[TURBO74214_CHEN_SCENE_LOAD] ok='..tostring(good)..' error='..tostring(why))local yes,reason=pcall(require,'bots.ohadazzle742shardscene14');E('[TURBO74214_SHARD_SCENE_LOAD] ok='..tostring(yes)..' error='..tostring(reason))end
  local tor=Entities:FindByClassname(nil,'npc_dota_miniboss')
  if V(tor)and not born[tor:entindex()]then born[tor:entindex()]=true;E('[TURBO74214_TORMENTOR] t='..now..' loc='..tostring(tor:GetAbsOrigin())..' created='..tostring(tor.GetCreationTime and tor:GetCreationTime()))end
  if now>=nextSnapshot then nextSnapshot=now+3;for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);if V(u)then Safe('snapshot_pid'..id,function()Snapshot(u,id,now)end)end end end
  return .5
 end)
 if not ok then E('[TURBO74214_OBSERVER_ERROR] phase=main error='..tostring(res));return 2 end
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
  E('[TURBO74214_CLIFF_TERRAIN] xy='..p.x..','..p.y..' center_E_W_N_S='..table.concat(levels,','))
 end
end)


ListenToGameEvent('npc_spawned',function(ev)Safe('summon_metadata',function()
 local u=ev.entindex and EntIndexToHScript(ev.entindex)
 if not V(u)or Name(u)~='npc_dota_beastmaster_thunderhide'then return end
 host:SetContextThink('thunderhide742_meta_'..u:entindex(),function()
  if not V(u)then return nil end;local fields={}
  for slot=0,u:GetAbilityCount()-1 do local a=u:GetAbilityByIndex(slot);if V(a)then fields[#fields+1]=Ability(a)..':lv='..a:GetLevel()..':radius='..a:GetSpecialValueFor('radius')..':cd='..a:GetCooldownTimeRemaining()end end
  E('[THUNDERHIDE742_NATIVE_META] t='..T()..' unit='..u:entindex()..' player='..u:GetPlayerOwnerID()..' spells='..table.concat(fields,','));return nil
 end,.3)
end)end,nil)

local good,why=pcall(require,'bots.ohalifecycle742read14');E('[TURBO74214_LIFECYCLE_LOAD] ok='..tostring(good)..' detail='..tostring(why))
OHA742_TURBO14_READY=true
end
local ok,why=pcall(Setup)
if not ok then E('[TURBO74214_SETUP_ERROR] '..tostring(why))end

local seen=0;local en=Entities:First()
while en and seen<20000 do
 local good,cls=pcall(function()return en:GetClassname()end)
 if good and(cls:find('watch',1,true)or cls:find('lamp',1,true))then
  local pos=en:GetAbsOrigin();E('[TURBO74214_NATIVE_WATCHER] class='..cls..' location='..tostring(pos))
 end
 en=Entities:Next(en);seen=seen+1
end
E('[TURBO74214_ENTITY_READ] count='..seen..' noGameOrders=true')
