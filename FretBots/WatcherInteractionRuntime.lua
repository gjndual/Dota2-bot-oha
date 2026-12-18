-- Provision the game's ordinary hidden Watcher interaction; native mode owns all casts.
-- No route, capture order, ownership change, FOW grant or combat-ability activation.
local X={};local installed=false;local E=require('bots/FuncLib/systems/log').emit
function X.Ensure(h)
 if not h or h:IsNull()or not h:IsAlive()or not h:IsRealHero()or h:IsIllusion()then return false end
 local id=h:GetPlayerOwnerID()
 if id<0 or PlayerResource:GetSteamAccountID(id)~=0 or PlayerResource:GetSelectedHeroEntity(id)~=h then return false end
 local capture=h:FindAbilityByName('ability_capture')
 if not capture or capture:IsNull()then capture=h:AddAbility('ability_capture')end
 if capture and not capture:IsNull()then if capture:GetLevel()<1 then capture:SetLevel(1)end;if not capture:IsActivated()then capture:SetActivated(true)end end
 local a=h:FindAbilityByName('ability_lamp_use');local changed=false
 if not a or a:IsNull()then a=h:AddAbility('ability_lamp_use');changed=true end
 if not a or a:IsNull()then return false end
 if a:GetLevel()<1 then a:SetLevel(1);changed=true end
 if not a:IsActivated()then a:SetActivated(true);changed=true end
 if not changed then return false end
 E('[WATCHER742_CAPABILITY] pid='..id..' hero='..h:GetUnitName()..' phase=native_hidden_interaction_restored active='..tostring(a:IsActivated())..' hidden='..tostring(a:IsHidden())..' noOrder=true')
 return true
end
function X.Install()
 if installed then return true end
 local host=Entities:FindByName(nil,'dota_goodguys_fort');if not host or host:IsNull()then return false end
 local nextError=-999
 host:SetContextThink('oha742NativeWatcherCapability',function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  local ok,why=pcall(function()for id=0,23 do X.Ensure(PlayerResource:GetSelectedHeroEntity(id))end end)
  local now=GameRules:GetGameTime();if not ok and now>=nextError then nextError=now+15;E('[WATCHER742_CAPABILITY_ERROR] '..tostring(why))end
  return .25
 end,.2)
 installed=true;return true
end
return X
