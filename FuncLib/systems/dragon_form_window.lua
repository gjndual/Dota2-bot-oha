-- Actual Elder Dragon Form only. Read-only local continuation advice; no task or orders.
local X={}
local Name='dragon_knight_elder_dragon_form'
local Mod='modifier_dragon_knight_dragon_form'
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Real(u)return V(u)and u:IsHero()and not u:IsIllusion()end
function X.Profile(b)
 if not Real(b)then return nil end
 local a=b:GetAbilityByName(Name)
 if not a or a:IsNull()or a:GetLevel()<=0 then return nil end
 local active=b:HasModifier(Mod);local remaining
 if active then
  local i=b:GetModifierByName(Mod)
  if i and i>=0 then local t=b:GetModifierRemainingDuration(i);if type(t)=='number'and t>=0 then remaining=t end end
 end
 local refresh=a:IsActivated()and not a:IsHidden()and a:IsFullyCastable()and not b:IsSilenced()
 local bonus=math.max(0,a:GetSpecialValueInt('bonus_attack_range'))
 return {ability=a,active=active,remaining=remaining,cooldown=a:GetCooldownTimeRemaining(),
  refresh=refresh,plainRange=math.max(100,b:GetAttackRange()-(active and bonus or 0))}
end
function X.AllowCast(b,a)
 if not a or a:IsNull()or a:GetName()~=Name then return true end
 local p=X.Profile(b)
 return not p or not p.active or p.remaining~=nil and p.remaining<=3
end
-- Preserve a finish that is already in reach. A long cooldown alone never
-- orders a retreat, and a refreshed/ready transformation preserves the fight.
function X.ExitReason(b,t)
 local p=X.Profile(b)
 if not p or p.refresh or p.active and(p.remaining==nil or p.remaining>5)
  or not p.active and p.cooldown<=1.5 then return nil end
 if not V(t)or not t:CanBeSeen()or t:GetTeam()==b:GetTeam()or t:IsInvulnerable()
  or not(t:IsHero()or t:IsBuilding())or t:IsHero()and t:IsIllusion()then return nil end
 local distance=GetUnitToUnitDistance(b,t)
 if distance>1100 then return nil end
 if distance<=p.plainRange+100 then return nil end
 local health=b:GetHealth()/math.max(1,b:GetMaxHealth())
 local foes,helpers,focused=0,0,false
 for _,u in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
  if Real(u)and u:CanBeSeen()and GetUnitToUnitDistance(b,u)<1050 then
   foes=foes+1
   if u:GetAttackTarget()==b then focused=true end
  end
 end
 for _,u in ipairs(b:GetNearbyHeroes(1000,false,BOT_MODE_NONE)or{})do
  if u~=b and Real(u)and u:CanBeSeen()and u:GetHealth()/math.max(1,u:GetMaxHealth())>.4
   and not u:IsStunned()and not u:IsHexed()and not u:IsChanneling()
   and GetUnitToUnitDistance(u,t)<800 then helpers=helpers+1 end
 end
 local towerFocus=false
 for _,u in ipairs(b:GetNearbyTowers(1000,true)or{})do if V(u)and u:GetAttackTarget()==b then towerFocus=true end end
 local risk=towerFocus and(health<.8 or foes>helpers)or foes>helpers+1
  or health<.7 and foes>helpers and(focused or b:WasRecentlyDamagedByAnyHero(1.5))
 if not risk then return nil end
 local damage=b:GetEstimatedDamageToTarget(true,t,2,DAMAGE_TYPE_PHYSICAL)
 local kill=type(damage)=='number'and damage>0 and t:GetHealth()/(damage/2)or math.huge
 if distance<=b:GetAttackRange()+35 then
  if p.active and p.remaining and kill<=math.max(0,p.remaining-.35)then return nil end
  if kill<=1 and(p.active and p.remaining and p.remaining>.6 or not p.active)then return nil end
 end
 -- Do not abandon a teammate's close, supported engagement just because R ends.
 if helpers>=foes and not towerFocus then return nil end
 return p.active and'dragon_form_expiring'or'dragon_form_cooldown'
end
return X
