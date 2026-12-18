
-- Own Upheaval only: keep useful channels, release empty ones, reuse the native retreat handoff.
local X={}
local name='warlock_upheaval'
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Visible(u)return V(u)and u:CanBeSeen()and not u:IsInvulnerable()end
local function Dist(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Danger(b,Fu)
 if b:GetHealth()/math.max(1,b:GetMaxHealth())>=.5 or not b:WasRecentlyDamagedByAnyHero(3)then return false end
 for _,e in ipairs(Fu.GetNearbyHeroes(b,1000,true,BOT_MODE_NONE)or{})do
  if Visible(e)and not Fu.IsSuspiciousIllusion(e)then return true end
 end
 return false
end
function X.Range(b,a)
 return math.max(0,a:GetCastRange()-16)
end
function X.Point(b,a,point)
 if not point then return nil end
 local p=b:GetLocation();local distance=Dist(p,point);local range=X.Range(b,a)
 if distance<=range+1 then return point end
 if range<=0 or distance<=0 then return nil end
 return Vector(p.x+(point.x-p.x)*range/distance,p.y+(point.y-p.y)*range/distance,point.z)
end
function X.CanStart(b,Fu,a,point)
 if b~=GetBot()or not V(b)or Danger(b,Fu)then return false end
 if a and(not point or GetUnitToLocationDistance(b,point)>X.Range(b,a)+2)then return false end
 return true
end
function X.Record(b,action,a,point)
 if b~=GetBot()or not V(b)or not a or a:IsNull()or a:GetName()~=name
  or not action:find('OnLocation',1,true)or not point then return end
 if b:IsChanneling()and b:GetCurrentActiveAbility()==a then return end
 local old=b._upheavalPlan
 if old and old.ability==a and DotaTime()-old.orderedAt<.75 and Dist(old.point,point)<1 then return end
 b._upheavalPlan={ability=a,point=Vector(point.x,point.y,point.z),orderedAt=DotaTime()}
end
local function Productive(b,a,point,Fu)
 local radius=a:GetSpecialValueInt('aoe')
 if radius<=0 then return true end -- Unknown live definition must never cancel a useful channel.
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if Visible(e)and not Fu.IsSuspiciousIllusion(e)and Fu.CanCastOnNonMagicImmune(e)
   and GetUnitToLocationDistance(e,point)<=radius+e:GetBoundingRadius()then return true end
 end
 local creeps=0
 for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS)or{})do
  if Visible(u)and Fu.CanCastOnNonMagicImmune(u)and GetUnitToLocationDistance(u,point)<=radius then
   creeps=creeps+1
   local n=u:GetUnitName()
   if n:find('ranged',1,true)or n:find('siege',1,true)or creeps>=3 then return true end
  end
 end
 -- Upgraded ally attack-speed and shard imps can still produce real siege value after heroes leave.
 if a:GetSpecialValueInt('aspd_per_second')>0 then
  for _,u in ipairs(b:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{})do
   local target=V(u)and u:GetAttackTarget()
   if u~=b and V(u)and not u:IsChanneling()and GetUnitToLocationDistance(u,point)<=radius
    and Visible(target)and not target:IsAttackImmune()
    and GetUnitToUnitDistance(u,target)<=u:GetAttackRange()+target:GetBoundingRadius()+100 then return true end
  end
 end
 if b:HasModifier('modifier_item_aghanims_shard')then
  for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMIES)or{})do
   if Visible(u)and not u:IsAttackImmune()and GetUnitToLocationDistance(u,point)<=radius+500 then return true end
  end
 end
 return false
end
local function Stop(b,Fu,reason,goal)
 local ok=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').CancelChannel(b,name,true,goal)
 if ok then
  b._upheavalPlan=nil
  print('[UPHEAVAL_PLAN] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..reason)
 end
 return ok
end
function X.Step(b,Fu)
 if b~=GetBot()or not V(b)then if b then b._upheavalPlan=nil end;return false end
 local now=DotaTime();local a=b:GetCurrentActiveAbility();local s=b._upheavalPlan
 if not b:IsChanneling()or not a or a:IsNull()or a:GetName()~=name then
  if s and(s.started or now-s.orderedAt>3)then b._upheavalPlan=nil end
  return false
 end
 -- The former hero-only emergency condition now follows the actual skill on every capable owner.
 if Danger(b,Fu)then Stop(b,Fu,'stop_danger',Fu.GetTeamFountain());return true end
 if not s or s.ability~=a then return true end
 s.started=s.started or now
 if now<(s.nextCheck or -1)then return true end;s.nextCheck=now+.15
 if Productive(b,a,s.point,Fu)then s.emptySince=nil;return true end
 s.emptySince=s.emptySince or now
 if now-s.started>=1.25 and now-s.emptySince>=.9 then Stop(b,Fu,'stop_empty')end
 return true
end
return X
