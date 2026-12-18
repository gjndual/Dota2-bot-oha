-- Short-leash eidolon combat/retreat, preserving safe replication attacks and local siege targets.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Attackable(b,target,fountain)
 return V(target) and target:CanBeSeen() and target:GetTeam()~=b:GetTeam()
  and not target:IsInvulnerable() and not target:IsAttackImmune()
  and not fountain.Forbidden(b,target:GetLocation())
end
local function ReplicationTarget(b,u,fountain)
 local reach=math.min(680,u:GetAttackRange()+120)
 local function Suitable(target)
  return Attackable(b,target,fountain) and GetUnitToUnitDistance(b,target)<=850
 end
 local best,score
 for _,target in ipairs(u:GetNearbyLaneCreeps(reach,true) or {})do
  if Suitable(target) then
   local distance=GetUnitToUnitDistance(u,target)
   -- Prefer a creep that can absorb several hits. Keep a live target unless
   -- it is out of reach or about to die and a better target is available.
   local value=math.min(5,target:GetHealth()/math.max(1,u:GetAttackDamage()))*45-distance*.25
   if u:GetAttackTarget()==target then value=value+60 end
   if not score or value>score then best,score=target,value end
  end
 end
 if best then return best end
 -- Neutral hits are opportunistic; don't lead the formation into another camp.
 for _,target in ipairs(u:GetNearbyNeutralCreeps(u:GetAttackRange()) or {})do
  if Suitable(target) then return target end
 end
end
function X.Think(b,u,Fu)
 if not V(u)or not u:GetUnitName():find('eidolon',1,true)then return false end
 if u:IsStunned()or u:IsRooted()or u:IsChanneling()then return true end
 if DotaTime()<(u._eidolonNext or -1)then return true end;u._eidolonNext=DotaTime()+.35
 local retreat=not V(b)or Fu.IsRetreating(b)or u:GetHealth()/math.max(1,u:GetMaxHealth())<.28 or u:WasRecentlyDamagedByTower(1)
 local fountain=require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety')
 if fountain.Forbidden(b,u:GetLocation())then retreat=true end
 if retreat then
  local home=V(b)and b:GetLocation()or GetAncient(b:GetTeam()):GetLocation();local here=u:GetLocation();local n=math.max(1,D(here,home))
  local p=Vector(here.x+(home.x-here.x)/n*300,here.y+(home.y-here.y)/n*300,here.z)
  if IsLocationPassable(p)and not fountain.Forbidden(b,p)then u:Action_MoveToLocation(p)end;return true
 end
 local base=require(GetScriptDirectory()..'/FuncLib/systems/base_execution');if base.Minion(b,u)then return true end
 local target
 for _,e in ipairs(u:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)and e:HasModifier('modifier_enigma_black_hole_pull')then target=e;break end
 end
 target=target or b:GetAttackTarget()
 if not Attackable(b,target,fountain) or GetUnitToUnitDistance(u,target)>=1100 or GetUnitToUnitDistance(b,target)>=1200 then
  target=nil
 end
 if not target or not target:IsHero() then
  for _,e in ipairs(u:GetNearbyHeroes(u:GetAttackRange()+120,true,BOT_MODE_NONE) or {})do
   if Attackable(b,e,fountain) and GetUnitToUnitDistance(b,e)<1000 and not Fu.IsSuspiciousIllusion(e) then
    target=e;break
   end
  end
 end
 target=target or ReplicationTarget(b,u,fountain)
 if target then
  if u:GetAttackTarget()~=target then u:Action_AttackUnit(target,false)end;return true
 end
 local here=b:GetLocation();if not u._eidolonSlot then b._eidolonSlots=(b._eidolonSlots or 0)+1;u._eidolonSlot=b._eidolonSlots end
 local a=(u._eidolonSlot%7)*.8976;local p=Vector(here.x+math.cos(a)*250,here.y+math.sin(a)*250,here.z)
 if D(u:GetLocation(),p)>300 and IsLocationPassable(p)and not fountain.Forbidden(b,p)then u:Action_MoveToLocation(p)end
 return true
end
return X
