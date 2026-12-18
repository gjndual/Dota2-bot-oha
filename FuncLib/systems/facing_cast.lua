-- Only opted-in fixed-facing spells call this bounded local turn step.
local X={}
-- This callback must also release a turn plan when the hero skill handler is
-- skipped by stun, channel, death, or a different action owner.
function X.Observe(b,Fu)
 local s=b and b._facingCast;if not s then return false end
 local now=DotaTime();local expired=now>s.deadline or s.started and now<s.started
 if expired or not b:IsAlive()or Fu.CanNotUseAbility(b)or b:IsChanneling()or b:NumQueuedActions()>0
  or Fu.IsRetreating(b)or b._guardTravel or b._counterTask
  or not s.ability or s.ability:IsNull()or not s.ability:IsFullyCastable()then
  b._facingCast=nil;if expired then b._facingCastRetry=now+.6 end;return false
 end
 return true
end
function X.Try(b,a,p,Fu)
 X.Observe(b,Fu)
 local now=DotaTime();local s=b._facingCast
 local function End()b._facingCast=nil end
 if not b:IsAlive()or Fu.CanNotUseAbility(b)or b:IsChanneling()or b:NumQueuedActions()>0
  or Fu.IsRetreating(b)or b._guardTravel or b._counterTask or not a:IsFullyCastable()or not p then End();return false end
 if now<(b._facingCastRetry or -999)then return false end
 if s and(s.ability~=a or now>s.deadline)then End();b._facingCastRetry=now+.6;return false end
 if GetUnitToLocationDistance(b,p)<12 then End();return false end
 if b:IsFacingLocation(p,12)then End();b:Action_UseAbilityOnLocation(a,p);return true end
 local here=b:GetLocation();local direction=(p-here):Normalized();local step=here+direction*45
 if not require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe(b,step)
  or not require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,step)then End();return false end
 if not s then s={ability=a,started=now,deadline=now+.6,next=now};b._facingCast=s end
 if now>=s.next then b:Action_MoveToLocation(step);s.next=now+.12 end
 return true
end
return X
