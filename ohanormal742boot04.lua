--7.42 native lobby, read-only observer boot; preserves actual user configuration.

if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end

local E=print;local host=assert(GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort'))

if OHA_COMPAT742_BOOT then return end;OHA_COMPAT742_BOOT=true

E('[COMPAT742_BOOT] client=6983 build=26777257 actualUserConfigUnchanged=true scenario=normal04 ordinary_builds levelsGoldFixture interfaceProbeExplicit=true')

local loaded,why=pcall(require,'bots.FretBots');E('[COMPAT742_FRET_LOAD] ok='..tostring(loaded)..' error='..tostring(why));if not loaded then return end

Convars:SetFloat('host_timescale',2)

local ready=false

host:SetContextThink('compat742_native',function()

 local ok,res=pcall(function()

  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then Convars:SetFloat('host_timescale',1);return nil end

  if not ready then

   local ids={};local counts={[2]=0,[3]=0}

   for _,team in ipairs({2,3})do for n=1,PlayerResource:GetPlayerCountForTeam(team)do

    local id=PlayerResource:GetNthPlayerIDOnTeam(team,n)

    if PlayerResource:GetSteamAccountID(id)==0 then local u=PlayerResource:GetSelectedHeroEntity(id);if not u or u:IsNull()then return .5 end;ids[#ids+1]=id;counts[team]=counts[team]+1 end

   end end

   if #ids~=10 or counts[2]~=5 or counts[3]~=5 then return .5 end

   ready=true

   for _,id in ipairs(ids)do local u=PlayerResource:GetSelectedHeroEntity(id);E('[COMPAT742_ROSTER] pid='..id..' team='..u:GetTeamNumber()..' hero='..u:GetUnitName()..' nativeBot=true')end

   E('[COMPAT742_READY] actualBots=10 radiant=5 dire=5 fixture=levelsGoldScepter interfaceProbeMayManualCast=true')

   dofile('bots/ohaobserve742');dofile('bots/ohaobjective742survey')

  end

  return .5

 end)

 if not ok then E('[COMPAT742_BOOT_ERROR] '..tostring(res));Convars:SetFloat('host_timescale',1);return nil end

 return res

end,.5)


local fixtureDone=false
host:SetContextThink('normal74204_fixture',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 if not ready or GameRules:GetDOTATime(false,false)<45 then return .5 end
 if not fixtureDone then
  for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id);u:SetGold(14000,true);u:SetGold(0,false);while u:GetLevel()<18 do u:HeroLevelUp(false)end;u:SetHealth(u:GetMaxHealth());u:SetMana(u:GetMaxMana());E('[NORMAL74204_FIXTURE] pid='..id..' ordinaryBuild=true level=18 gold=14000 no_inventory_reset=true')end
  local p=PlayerResource:GetSelectedHeroEntity(1);if not p:HasScepter()then p:AddItemByName('item_ultimate_scepter')end
  fixtureDone=true;dofile('bots/ohaitem742effects');dofile('bots/ohaitem742state');dofile('bots/ohacapabilities74202');dofile('bots/ohamap742survey');dofile('bots/ohaprobe74203')
 end
 if GameRules:GetDOTATime(false,false)<150 then return .5 end
 dofile('bots/ohapugnainterface742');return nil
end,.5)
