-- Queries only. A non-actionable unit may not have a native active mode yet.
-- Do not enter the engine's GetMode on spawned/banished bodies or owned clones.
local X={}
function X.Unavailable(b)
 if not b or b:IsNull()or not b:IsHero()or not b:IsAlive()or b:IsIllusion()or b:IsInvulnerable()then return true end
 if not IsPlayerBot(b:GetPlayerID())then return true end
 if b:HasModifier('modifier_arc_warden_tempest_double')or b:HasModifier('modifier_meepo_divided_we_stand')then return true end
 local state=GetGameState()
 if state<GAME_STATE_PRE_GAME then return true end
 if state==GAME_STATE_PRE_GAME then local p=b:GetLocation();if p.x==0 and p.y==0 and p.z==0 then return true end end
 return false
end
function X.Install()
 local api=CDOTA_Bot_Script
 if not api or api._oha742ModeQueryGuard then return end
 local mode,desire=api.GetActiveMode,api.GetActiveModeDesire
 if type(mode)~='function'or type(desire)~='function'then return end
 api.GetActiveMode=function(b)
  if X.Unavailable(b)then return BOT_MODE_NONE end
  return mode(b)
 end
 api.GetActiveModeDesire=function(b)
  if X.Unavailable(b)then return 0 end
  return desire(b)
 end
 -- The native ally mode filter also enters GetMode internally, bypassing
 -- Lua's guarded GetActiveMode. Retrieve the same radius, then safely filter.
 local nearby=api.GetNearbyHeroes
 if type(nearby)=='function'then api.GetNearbyHeroes=function(b,radius,enemies,filter)
  local units=nearby(b,radius,enemies,BOT_MODE_NONE)
  if enemies or filter==nil or filter==BOT_MODE_NONE or not units then return units end
  local selected={}
  for _,u in ipairs(units)do
   if not X.Unavailable(u)and u:GetActiveMode()==filter then selected[#selected+1]=u end
  end
  return selected
 end end
 -- Native ability query requires a bot controller; an ordinary controlled
 -- creep can cast/channel but is not another hero bot. Its public casting
 -- flags remain available; never enter this unsupported per-bot query.
 local active=api.GetCurrentActiveAbility
 if type(active)=='function'then api.GetCurrentActiveAbility=function(b)
  if not b or b:IsNull()then return nil end
  if b~=GetBot()and not b:IsHero()then return nil end
  return active(b)
 end end
 api._oha742ModeQueryGuard=true
end
return X
