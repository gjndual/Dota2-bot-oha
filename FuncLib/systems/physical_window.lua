-- Public physical windows; assessment only. Existing matchup movement owns any short correction.
local X={revision="20261115-physical-v5-active-owners"}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function HP(b)return b:GetHealth()/math.max(1,b:GetMaxHealth())end
local function Value(e,n,k)
 local a=e:GetAbilityByName(n);if not a or a:IsNull()or a:GetLevel()<=0 then return 0 end
 local radius=math.max(0,a:GetSpecialValueInt(k))
 if k=='radius'and a.GetAOERadius then radius=math.max(radius,a:GetAOERadius()or 0)end
 return radius
end
local function Helpers(b,e)
 local n=0
 for _,u in ipairs(b:GetNearbyHeroes(900,false,BOT_MODE_NONE)or{})do
  if u~=b and V(u)and not u:IsIllusion()and not u:IsStunned()and not u:IsHexed()and not u:IsDisarmed()
   and HP(u)>.4 and u:GetAttackTarget()==e and GetUnitToUnitDistance(u,e)<=u:GetAttackRange()+100 then n=n+1 end
 end
 return n
end
local modifiers={clinkz_strafe='modifier_clinkz_strafe',gyrocopter_flak_cannon='modifier_gyrocopter_flak_cannon',nevermore_frenzy='modifier_nevermore_frenzy'}
local function Remember(b,t)
 local old=b._physicalWindowHold
 if not t.keepOutput and(not old or old.unit~=t.unit or old.spell~=t.spell or DotaTime()>old.deadline)then
  local i=t.unit:GetModifierByName(modifiers[t.spell]);local left=i and i>=0 and t.unit:GetModifierRemainingDuration(i)or 0
  if left>0 then b._physicalWindowHold={unit=t.unit,spell=t.spell,radius=t.exitRange,deadline=DotaTime()+math.min(12.5,left)}end
 end
 return t
end
local function KillNow(b,e)
 return GetUnitToUnitDistance(b,e)<=b:GetAttackRange()+30
  and b:GetEstimatedDamageToTarget(true,e,1.2,DAMAGE_TYPE_PHYSICAL)>e:GetHealth()*1.2
end
function X.Threat(b,e)
 if not b or b~=GetBot()or not b:IsAlive()or not V(e)or not e:IsHero()or e:IsIllusion()or e:GetTeam()==b:GetTeam()
  or e:IsInvulnerable()or e:IsStunned()or e:IsHexed()or e:IsDisarmed()
  or b:NumQueuedActions()>0 or b._guardTravel or b._guardBaseArea or b._baseExec and b._baseExec.member or b._baseOwnOrder or b._siegeOwnOrder or b._siegeExec and b._siegeExec.goal and DotaTime()<(b._siegeExec.untilTime or-1) or b._enigmaCombo or b._invokerPlan
  or b._puckPlan or b._facingCast or b:HasModifier('modifier_teleporting')then return nil end
 local spell,radius
 if e:HasModifier('modifier_gyrocopter_flak_cannon')then spell='gyrocopter_flak_cannon';radius=Value(e,spell,'radius')
 elseif e:HasModifier('modifier_nevermore_frenzy')then spell='nevermore_frenzy';radius=Value(e,spell,'soul_collection_radius')
 elseif e:HasModifier('modifier_clinkz_strafe')then spell='clinkz_strafe'
 else return nil end
 local d=GetUnitToUnitDistance(b,e);if d>1600 or KillNow(b,e)then return nil end
 local target=e:GetAttackTarget();local recent=b:WasRecentlyDamagedByHero(e,1.2)
 local incoming=e:GetEstimatedDamageToTarget(true,b,1.2,DAMAGE_TYPE_PHYSICAL)
 local pressured=(target==b or recent)and(HP(b)<.5 or HP(b)<.75 and incoming>b:GetHealth()*.55)
 if pressured and(Helpers(b,e)==0 or incoming>b:GetHealth()*.8)then
  local exit=e:GetAttackRange()+90
  if spell=='gyrocopter_flak_cannon'and target~=b and radius>0 then exit=radius+55 end
  if spell=='nevermore_frenzy'and radius>0 then exit=math.max(exit,radius+40)end
  if d<exit then return Remember(b,{loc=e:GetLocation(),unit=e,kind='physical_window',spell=spell,exitRange=exit,at=DotaTime()})end
 end
 -- A live Flak secondary hit is dangerous even when another unit owns the primary attack.
 if spell=='gyrocopter_flak_cannon'and radius>0 and target and target~=b and V(target)
  and target:GetTeam()==b:GetTeam()and recent and HP(b)<.6 and d<radius+40
  and(incoming>b:GetHealth()*.25 or HP(b)<.35)then
  return Remember(b,{loc=e:GetLocation(),unit=e,kind='physical_window',spell=spell,exitRange=radius+55,at=DotaTime()})
 end
 -- Frenzy has a real moving soul-collection area, not a damaging ground circle.
 -- A ranged unit can retain output outside it; melee units are never ordered to orbit an invented zone.
 if spell=='nevermore_frenzy'and radius>0 and b:GetAttackRange()>=radius+80
  and(b:GetAttackTarget()==e or b:GetTarget()==e)and d<radius+30 and HP(b)>.4
  and incoming<b:GetHealth()*.55 then
  return{loc=e:GetLocation(),unit=e,kind='physical_window',spell=spell,exitRange=radius+40,
   keepOutput=true,maxRange=b:GetAttackRange()-15,at=DotaTime()}
 end
end
-- Once outside a genuinely dangerous attack window, do not let an immediate
-- unreachable attack send the same hero straight back in. Other targets and
-- outward retreat/macro movement keep their original executor.
function X.ApproachGoal(b,action,intended)
 local s=b and b._physicalWindowHold
 if not s then return nil end
 local e=s.unit
 if not V(e)or e:GetTeam()==b:GetTeam()or not e:HasModifier(modifiers[s.spell])or DotaTime()>=s.deadline
  or e:IsStunned()or e:IsHexed()or e:IsDisarmed()or HP(b)>.8 then b._physicalWindowHold=nil;return nil end
 if b~=GetBot()or not b:IsAlive()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsRooted()or b:IsHexed()or b:NumQueuedActions()>0
  or b:GetActiveMode()==BOT_MODE_RETREAT or b._guardTravel or b._guardBaseArea or b._baseExec and b._baseExec.member or b._baseOwnOrder or b._siegeOwnOrder or b._siegeExec and b._siegeExec.goal and DotaTime()<(b._siegeExec.untilTime or-1)
  or b._enigmaCombo or b._invokerPlan or b._puckPlan or b._facingCast
  or b:HasModifier('modifier_teleporting')then return nil end
 if KillNow(b,e)or Helpers(b,e)>0 and HP(b)>.5 then b._physicalWindowHold=nil;return nil end
 local here=b:GetLocation();local d=GetUnitToUnitDistance(b,e)
 if d<s.radius-10 or b:GetAttackRange()>=s.radius-10 then return nil end
 local reenter=false
 if action=='Action_AttackUnit'then reenter=intended==e
 elseif action=='Action_MoveToLocation'or action=='Action_MoveDirectly'or action=='Action_AttackMove'then
  if intended and type(intended.x)=='number'and(b:GetAttackTarget()==e or b:GetTarget()==e)then
   local p=e:GetLocation();local dx,dy=intended.x-p.x,intended.y-p.y
   reenter=dx*dx+dy*dy<(s.radius-40)^2
  end
 end
 if not reenter then return nil end
 if DotaTime()>=(s.logNext or-1)then s.logNext=DotaTime()+1
  print('[PHYSICAL_WINDOW_HOLD] t='..DotaTime()..' pid='..b:GetPlayerID()..' spell='..s.spell..' distance='..d..' phase=wait_live_window_keep_other_orders')
 end
 return here
end
return X
