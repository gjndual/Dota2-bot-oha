-- Native castability can stay true while a learned ability is inactive.
-- Do not discard a queued spell waiting behind its activating predecessor.
local X={}
function X.Allow(b,action,a)
 if not a or a.IsNull and a:IsNull()then return false end
 if not a.IsActivated or a:IsActivated()then return true end
 if(action:find('ActionQueue_',1,true)or action:find('ActionPush_',1,true))and b:NumQueuedActions()>0 then return true end
 local now=DotaTime()
 if now>=(b._inactiveAbilityLog or-999)then
  b._inactiveAbilityLog=now+5
  print('[ABILITY_ACTIVATION] t='..now..' pid='..b:GetPlayerID()..' ability='..a:GetName()..' action='..action..' phase=inactive_order_rejected')
 end
 return false
end
return X
