--7.42 real Thunderhide: a local Slam never chooses a new macro destination.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
function X.Try(owner,u,Fu)
 if not V(owner)or owner~=GetBot()or not V(u)or u:GetUnitName()~='npc_dota_beastmaster_thunderhide'
  or u:GetPlayerID()~=owner:GetPlayerID()or u:GetTeam()~=owner:GetTeam()then return false end
 local now=DotaTime()
 if now<(u._thunderhide742Until or -999)then return true end
 if u:IsSilenced()or u:IsStunned()or u:IsHexed()or u:IsInvulnerable()
  or u:IsChanneling()or u:IsUsingAbility()or u:IsCastingAbility()or u:NumQueuedActions()>0 then return false end
 local a=u:GetAbilityByName('big_thunder_lizard_slam')
 if not a or a:IsNull()or a:IsHidden()or not a:IsActivated()or not a:IsFullyCastable()or not a:IsTrained()then return false end
 local radius=a:GetSpecialValueInt('radius');if radius<=0 then return false end
 for _,e in ipairs(Fu.GetEnemiesNearLoc(u:GetLocation(),math.min(1600,radius))or{})do
  if V(e)and e:IsHero()and e:CanBeSeen()and not e:IsInvulnerable()and not e:IsMagicImmune()
   and not Fu.IsSuspiciousIllusion(e)and GetUnitToUnitDistance(u,e)<=radius
   and(e==u:GetAttackTarget()or e:IsChanneling()or e:GetAttackTarget()==u or e:GetAttackTarget()==owner)then
   local serial=u._ohaAcceptedAbilityOrderSerial or 0;u:Action_UseAbility(a)
   if(u._ohaAcceptedAbilityOrderSerial or 0)==serial then return false end
   -- Three native slams are0.3s apart; preserve the short sequence, then hand back.
   u._thunderhide742Until=now+math.max(.6,a:GetCastPoint()+.75)
   print('[THUNDERHIDE742] t='..now..' owner='..owner:GetPlayerID()..' phase=slam_order_effect_unconfirmed')
   return true
  end
 end
 return false
end
return X
