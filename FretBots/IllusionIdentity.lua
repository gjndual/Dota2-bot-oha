-- Server truth bridge, authorized for this local OHA project. No Lua modifiers.
-- generic_hidden is Valve's inert hidden/not-learnable empty ability (MaxLevel0).
-- Its level is metadata only; it defines no modifiers, specials or stats.
local X={};local marker='generic_hidden';local pending={}
local function TimerHost()
 local host=GameRules:GetGameModeEntity()
 if(not host or host:IsNull())and Entities then
  host=Entities:FindByName(nil,'dota_goodguys_fort')or Entities:FindByName(nil,'dota_badguys_fort')
 end
 return host and not host:IsNull()and host or nil
end
local function V(u)return u and not u:IsNull()and u:IsHero()end
function X.Classify(u)
 if not V(u)or pending[u:entindex()]==u then return false end
 -- Level3 certifies an autonomous illusion; it must never receive Bot control.
 local illusion=u:IsIllusion()
 local expected=illusion and(u:IsControllableByAnyPlayer()and 1 or 3)or 2
 local a=u:FindAbilityByName(marker)
 if not a then a=u:AddAbility(marker)end
 if not a then return false end -- Capacity failure stays unknown in the bot VM.
 if a:GetLevel()~=expected then a:SetLevel(expected)end
 return a:GetLevel()==expected
end
function X.Start()
 if not GameRules or not HeroList or not ListenToGameEvent then return false end
 -- Ordinary lobbies may have no game-mode entity. Use an existing native host;
 -- never create a world unit or alter combat state just to schedule metadata.
 local host=TimerHost()
 if not host then return false end
 if not X.listener then X.listener=ListenToGameEvent('npc_spawned',function(e)
  local u=EntIndexToHScript(e.entindex)
  if V(u)then
   -- Copies may inherit the body's metadata before native illusion initialization.
   -- Expose unknown during that interval; neither the census nor an old callback
   -- may publish an inherited real-body value or classify a reused entity index.
   local id=e.entindex
   pending[id]=u
   local a=u:FindAbilityByName(marker)
   if a and not a:IsNull()and(a:GetLevel()==1 or a:GetLevel()==2 or a:GetLevel()==3)then a:SetLevel(0)end
   if host:IsNull()then return end
   host:SetContextThink('oha_identity_spawn_'..id,function()
    if pending[id]~=u then return nil end
    pending[id]=nil
    X.Classify(u)
    return nil
   end,.03)
  end
 end,nil)end
 host:SetContextThink('oha_identity_census',function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  for _,u in ipairs(HeroList:GetAllHeroes()or{})do X.Classify(u)end
  return 1
 end,0)
 return true
end
return X
