local X={};local logged={}
function X.Tick(b)
 if not b or b:IsNull()or not b:IsAlive()then return end
 if b:HasModifier('modifier_shadow_demon_disruption')then
  local id=b:GetPlayerID();local t=DotaTime()
  if t>=(logged[id]or-999)then logged[id]=t+1
   print('[MODE74213_BANISH_BOT_READ] t='..t..' pid='..id..' hero='..b:GetUnitName()..' invuln='..tostring(b:IsInvulnerable())..' guardUnavailable='..tostring(require(GetScriptDirectory()..'/FuncLib/systems/native_mode_query').Unavailable(b))..' mode='..b:GetActiveMode()..' desire='..b:GetActiveModeDesire())
  end
 end
end
return X
