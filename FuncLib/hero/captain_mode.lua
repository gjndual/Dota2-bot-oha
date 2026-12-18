--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__CountVarargs(...)
    return select("#", ...)
end

local function __TS__ArraySplice(self, ...)
    local args = {...}
    local len = #self
    local actualArgumentCount = __TS__CountVarargs(...)
    local start = args[1]
    local deleteCount = args[2]
    if start < 0 then
        start = len + start
        if start < 0 then
            start = 0
        end
    elseif start > len then
        start = len
    end
    local itemCount = actualArgumentCount - 2
    if itemCount < 0 then
        itemCount = 0
    end
    local actualDeleteCount
    if actualArgumentCount == 0 then
        actualDeleteCount = 0
    elseif actualArgumentCount == 1 then
        actualDeleteCount = len - start
    else
        actualDeleteCount = deleteCount or 0
        if actualDeleteCount < 0 then
            actualDeleteCount = 0
        end
        if actualDeleteCount > len - start then
            actualDeleteCount = len - start
        end
    end
    local out = {}
    for k = 1, actualDeleteCount do
        local from = start + k
        if self[from] ~= nil then
            out[k] = self[from]
        end
    end
    if itemCount < actualDeleteCount then
        for k = start + 1, len - actualDeleteCount do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
        for k = len - actualDeleteCount + itemCount + 1, len do
            self[k] = nil
        end
    elseif itemCount > actualDeleteCount then
        for k = len - actualDeleteCount, start + 1, -1 do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
    end
    local j = start + 1
    for i = 3, actualArgumentCount do
        self[j] = args[i]
        j = j + 1
    end
    for k = #self, len - actualDeleteCount + itemCount + 1, -1 do
        self[k] = nil
    end
    return out
end
-- End of Lua Library inline imports
local ____exports = {}
local Draft=require(GetScriptDirectory().."/FuncLib/hero/cm_draft")
local lastActionAt=-999
local function TeamPlayers(team)return Draft.Players(team)end
local BansHero, PicksHero, AlreadyInTable, IsUnavailableHero, RandomHero, WasHumansDonePicking, SelectsHero, GetTeamSelectedHeroes, UpdateSelectedHeroes, FillLaneAssignmentTable, UnImplementedHeroes, ListPickedHeroes, AllHeroesSelected, BanCycle, PickCycle, UnavailableHeroes, HeroLanes, allBotHeroes, humanPick, RoleAssignment
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local GameState = ____dota.GameState
local HeroPickState = ____dota.HeroPickState
local Lane = ____dota.Lane
local Team = ____dota.Team
local ____role = require(GetScriptDirectory().."/FuncLib/systems/role")
local CanBeOfflaner = ____role.CanBeOfflaner
local CanBeMidlaner = ____role.CanBeMidlaner
local CanBeSupport = ____role.CanBeSupport
local CanBeSafeLaneCarry = ____role.CanBeSafeLaneCarry
function ____exports.PickCaptain()
    if GetCMCaptain()~=-1 then return end
    -- Give real teammates the native captain selection window. DotaTime may be
    -- zero during draft, so it cannot decide whether a human has had a chance.
    if ____exports.IsHumanPlayerExist()then
        local remaining=GetCMPhaseTimeRemaining()
        if remaining<0 or remaining>1 then return end
    end
    local bot=____exports.GetFirstBot()
    if bot~=nil then SetCMCaptain(bot)end
end
function ____exports.IsHumanPlayerExist()
    local Players = TeamPlayers(GetTeam())
    for ____, id in ipairs(Players) do
        if not IsPlayerBot(id) then
            return true
        end
    end
    return false
end
function ____exports.GetFirstBot()
    local BotId = nil
    local Players = TeamPlayers(GetTeam())
    for ____, id in ipairs(Players) do
        if IsPlayerBot(id) then
            BotId = id
            return BotId
        end
    end
    return BotId
end
local function Available(h)return not IsUnavailableHero(h)and not IsCMPickedHero(GetTeam(),h)and not IsCMPickedHero(GetOpposingTeam(),h)and not IsCMBannedHero(h)end
local function Picked(team)local t={};for _,h in ipairs(allBotHeroes)do if IsCMPickedHero(team,h)then t[#t+1]=h end end;return t end
function BansHero()
 if not IsPlayerBot(GetCMCaptain())or not IsPlayerInHeroSelectionControl(GetCMCaptain())or GameTime()-lastActionAt<1 then return end
 local h=Draft.Ban(allBotHeroes,Picked(GetTeam()),Available);if not h then return end
 lastActionAt=GameTime();CMBanHero(h);log('[CM_DRAFT] ban=%s public_ally_count=%s',h,#Picked(GetTeam()))
end
function PicksHero()
 if not IsPlayerBot(GetCMCaptain())or not IsPlayerInHeroSelectionControl(GetCMCaptain())or GameTime()-lastActionAt<1 then return end
 local count=#Picked(GetTeam());local pos=({3,4,2,5,1})[count+1];if not pos then return end
 local enemy=Picked(GetOpposingTeam());local h,score,detail=Draft.Pick(allBotHeroes,pos,enemy,Available,Picked(GetTeam()));if not h then return end
 lastActionAt=GameTime();CMPickHero(h);log('[CM_DRAFT] pick=%s position=%s public_enemies=%s score=%s eligible=%s probability=%s completion_fallback=%s',h,pos,#enemy,score,detail and detail.eligible,detail and detail.probability,detail and detail.completionFallback)
end
function AlreadyInTable(hero_name)
    for ____, h in ipairs(humanPick) do
        if hero_name == h then
            return true
        end
    end
    return false
end
function IsUnavailableHero(name)
    for ____, uh in ipairs(UnavailableHeroes) do
        if name == uh then
            return true
        end
    end
    return false
end
function RandomHero()
 local pool={};for _,h in ipairs(allBotHeroes)do if Available(h)then pool[#pool+1]=h end end
 return #pool>0 and pool[RandomInt(1,#pool)]or nil
end
function WasHumansDonePicking()
    local Players = TeamPlayers(GetTeam())
    for ____, id in ipairs(Players) do
        if not IsPlayerBot(id) then
            local selected = GetSelectedHeroName(id)
            if selected == nil or selected == "" then
                return false
            end
        end
    end
    return true
end
function SelectsHero()
 if AllHeroesSelected or not(WasHumansDonePicking()or GetCMPhaseTimeRemaining()<1)then return end
 if GameTime()-lastActionAt<1 then return end
 local players=TeamPlayers(GetTeam());GetTeamSelectedHeroes();local ids,roles={},{};local complete=true
 local role=require(GetScriptDirectory()..'/FuncLib/systems/role');local key=GetTeam()==Team.Radiant and'TEAM_RADIANT'or'TEAM_DIRE'
 for i,id in ipairs(players)do
  local name=GetSelectedHeroName(id)
  if name and name~=''then UpdateSelectedHeroes(name)
  elseif IsPlayerBot(id)then complete=false;ids[#ids+1]=id;roles[#roles+1]=role.RoleAssignment[key][i]or i
  else complete=false end
 end
 if complete then AllHeroesSelected=true;return end
 if #ids~=#ListPickedHeroes then return end
 local names=Draft.AssignHeroes(ListPickedHeroes,roles);if not names then return end
 lastActionAt=GameTime();for i,id in ipairs(ids)do SelectHero(id,names[i]);log('[CM_DRAFT] select pid=%s hero=%s slot_role=%s',id,names[i],roles[i])end
end
function GetTeamSelectedHeroes()
    ListPickedHeroes={}
    for ____, sName in ipairs(allBotHeroes) do
        if IsCMPickedHero(
            GetTeam(),
            sName
        ) then
            ListPickedHeroes[#ListPickedHeroes + 1] = sName
        end
    end
    for ____, sName in ipairs(UnImplementedHeroes) do
        if IsCMPickedHero(
            GetTeam(),
            sName
        ) then
            ListPickedHeroes[#ListPickedHeroes + 1] = sName
        end
    end
end
function UpdateSelectedHeroes(selected)
    do
        local i = 0
        while i < #ListPickedHeroes do
            if ListPickedHeroes[i + 1] == selected then
                __TS__ArraySplice(ListPickedHeroes, i, 1)
                break
            end
            i = i + 1
        end
    end
end
function FillLaneAssignmentTable()
    local TeamMember = TeamPlayers(GetTeam())
    local sTeamName = GetTeam() == Team.Radiant and "TEAM_RADIANT" or "TEAM_DIRE"
    local supportAlreadyAssigned = {TEAM_RADIANT = false, TEAM_DIRE = false}
    do
        local i = 0
        while i < #TeamMember do
            local unit = GetTeamMember(i + 1)
            if unit ~= nil and unit:IsHero() then
                local unit_name = unit:GetUnitName()
                local roleName = ____exports.PairsHeroNameNRole[sTeamName][unit_name]
                if roleName == "support" then
                    if GetTeam() == Team.Radiant then
                        if not supportAlreadyAssigned.TEAM_RADIANT then
                            HeroLanes[sTeamName][i + 1] = Lane.Bot
                            supportAlreadyAssigned.TEAM_RADIANT = true
                            RoleAssignment[sTeamName][i + 1] = 5
                        else
                            HeroLanes[sTeamName][i + 1] = Lane.Top
                            RoleAssignment[sTeamName][i + 1] = 4
                        end
                    else
                        if not supportAlreadyAssigned.TEAM_DIRE then
                            HeroLanes[sTeamName][i + 1] = Lane.Top
                            supportAlreadyAssigned.TEAM_DIRE = true
                            RoleAssignment[sTeamName][i + 1] = 5
                        else
                            HeroLanes[sTeamName][i + 1] = Lane.Bot
                            RoleAssignment[sTeamName][i + 1] = 4
                        end
                    end
                elseif roleName == "midlaner" then
                    HeroLanes[sTeamName][i + 1] = Lane.Mid
                    RoleAssignment[sTeamName][i + 1] = 2
                elseif roleName == "offlaner" then
                    if GetTeam() == Team.Radiant then
                        HeroLanes[sTeamName][i + 1] = Lane.Top
                    else
                        HeroLanes[sTeamName][i + 1] = Lane.Bot
                    end
                    RoleAssignment[sTeamName][i + 1] = 3
                elseif roleName == "carry" then
                    if GetTeam() == Team.Radiant then
                        HeroLanes[sTeamName][i + 1] = Lane.Bot
                    else
                        HeroLanes[sTeamName][i + 1] = Lane.Top
                    end
                    RoleAssignment[sTeamName][i + 1] = 1
                end
            end
            i = i + 1
        end
    end
end
UnImplementedHeroes = {}
ListPickedHeroes = {}
AllHeroesSelected = false
BanCycle = 1
PickCycle = 1
local NeededTime = 28
local Min = 15
local Max = 20
local CMdebugMode = true
UnavailableHeroes = {"npc_dota_hero_techies"}
HeroLanes = {TEAM_RADIANT = {
    [1] = Lane.Bot,
    [2] = Lane.Mid,
    [3] = Lane.Top,
    [4] = Lane.Top,
    [5] = Lane.Bot
}, TEAM_DIRE = {
    [1] = Lane.Top,
    [2] = Lane.Mid,
    [3] = Lane.Bot,
    [4] = Lane.Bot,
    [5] = Lane.Top
}}
allBotHeroes = {}
____exports.PairsHeroNameNRole = {TEAM_RADIANT = {}, TEAM_DIRE = {}}
humanPick = {}
function ____exports.CaptainModeLogic(SupportedHeroes)
    allBotHeroes = SupportedHeroes
    if GetGameState() ~= GameState.HeroSelection then
        return
    end
    if not CMdebugMode then
        NeededTime = RandomInt(Min, Max)
    elseif CMdebugMode then
        NeededTime = 25
    end
    local state = GetHeroPickState()
    if state == HeroPickState.CmCaptainPick then
        ____exports.PickCaptain()
    elseif ((type(IsInCMBanPhase)=="function"and IsInCMBanPhase())or state>=HeroPickState.CmBan1 and state<=HeroPickState.CmBan12) and GetCMPhaseTimeRemaining() <= NeededTime then
        BansHero()
        NeededTime = 0
    elseif ((type(IsInCMPickPhase)=="function"and IsInCMPickPhase())or state>=HeroPickState.CmSelect1 and state<=HeroPickState.CmSelect10) and GetCMPhaseTimeRemaining() <= NeededTime then
        PicksHero()
        NeededTime = 0
    elseif state == HeroPickState.CmPick then
        SelectsHero()
    end
end
function ____exports.AddToList()
    if not IsPlayerBot(GetCMCaptain()) then
        for ____, h in ipairs(allBotHeroes) do
            if IsCMPickedHero(
                GetTeam(),
                h
            ) and not AlreadyInTable(h) then
                humanPick[#humanPick + 1] = h
            end
        end
    end
end
RoleAssignment = {TEAM_RADIANT = {}, TEAM_DIRE = {}}
function ____exports.CMLaneAssignment(roleAssign,manual)
 local key=GetTeam()==Team.Radiant and'TEAM_RADIANT'or'TEAM_DIRE';local roles,players,sig=Draft.ResolveTeam(GetTeam(),roleAssign[key],manual)
 if roles then
  for i,id in ipairs(players)do roleAssign[key][i]=roles[i];HeroLanes[key][i]=roles[i]==2 and Lane.Mid or((roles[i]==1 or roles[i]==5)==(GetTeam()==Team.Radiant)and Lane.Bot or Lane.Top)end
  Draft.Publish(GetTeam(),roles,players,sig)
 end
 return HeroLanes[key]
end
return ____exports
