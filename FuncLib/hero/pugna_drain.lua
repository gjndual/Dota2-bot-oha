--7.42 additional Life Drain targets. Own active drain only; no movement or queued casts.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local saves={'modifier_abaddon_borrowed_time','modifier_oracle_false_promise_timer','modifier_oracle_fates_edict','modifier_item_aeon_disk_buff'}
function X.Try(b,Fu)
 if not V(b)or b:IsSilenced()or b:IsStunned()or b:IsHexed()then if b then b._pugnaDrain742=nil end;return false end
 local active=b:GetCurrentActiveAbility()
 if not b:IsChanneling()or not active or active:IsNull()or active:GetName()~='pugna_life_drain'then b._pugnaDrain742=nil;return false end
 local a=b:GetAbilityByName('pugna_life_drain')
 if not a or a:IsNull()or a:IsHidden()or not a:IsTrained()or not a:IsActivated()
  or b:IsCastingAbility()or b:NumQueuedActions()>0 or a:GetCooldownTimeRemaining()>0
  or b:GetMana()<a:GetManaCost()then return false end
 -- IsFullyCastable can reject the currently channelled handle. The native 7.42
 -- same-spell multi-target behavior is used only after actual cooldown/mana checks.
 local s=b._pugnaDrain742 or{attempted={}};b._pugnaDrain742=s
 local now=DotaTime();if now<(s.next or -999)then return false end
 local best,score;local range=a:GetCastRange()
 for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,range),true,BOT_MODE_NONE)or{})do
  if V(u)and u:IsHero()and u:GetTeam()~=b:GetTeam()and u:CanBeSeen()and not u:IsIllusion()
   and not Fu.IsSuspiciousIllusion(u)and not u:IsInvulnerable()and not u:IsMagicImmune()
   and not s.attempted[u]and GetUnitToUnitDistance(b,u)<=range
   and not u:HasModifier('modifier_pugna_life_drain')and not u:HasModifier('modifier_pugna_life_drain_slow')
   and Fu.CanCastOnTargetAdvanced(u)then
   local saved=false;for _,m in ipairs(saves)do if u:HasModifier(m)then saved=true;break end end
   if not saved then local victim=u:GetAttackTarget();local threatens=V(victim)and victim:IsHero()and victim:GetTeam()==b:GetTeam()
    local value=(threatens and 100 or 0)-GetUnitToUnitDistance(b,u)*.02
    if not score or value>score then best,score=u,value end
   end
  end
 end
 if not best then return false end
 s.next=now+.75;local serial=b._ohaAcceptedAbilityOrderSerial or 0
 b:Action_UseAbilityOnEntity(a,best)
 if(b._ohaAcceptedAbilityOrderSerial or 0)~=serial then
  s.attempted[best]=true
  print('[PUGNA_MULTI_DRAIN] t='..now..' pid='..b:GetPlayerID()..' phase=additional_target_order target='..best:GetUnitName()..' effectUnconfirmed=true')
  return true
 end
 return false
end
return X
