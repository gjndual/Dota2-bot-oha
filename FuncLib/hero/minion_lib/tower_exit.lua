-- Local early-lane summon exit; never replaces hero strategy or an active summon cast.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
function X.Fragile(n)
 return n:find('forged_spirit',1,true)or n:find('forge_spirit',1,true)or n:find('eidolon',1,true)
  or(n:find('beastmaster',1,true)and n:find('boar',1,true))or n:find('lycan_wolf',1,true)
end
function X.Think(owner,u,Fu)
 if not V(owner)or not V(u)or u:IsHero()or not X.Fragile(u:GetUnitName())then return false end
 if not Fu.IsInLaningPhase()then u._laneTowerExit=nil;return false end
 local t=DotaTime();local state=u._laneTowerExit
 local towers=GetUnitList(UNIT_LIST_ENEMY_BUILDINGS);local targeting
 for _,v in pairs(towers)do if V(v)and v:IsTower()and v:GetAttackTarget()==u then targeting=v;break end end
 if state and(not V(state.tower)or t>state.untilAt)then state=nil;u._laneTowerExit=nil end
 if not state and not targeting then return false end
 if not state then
  local tower=targeting;local origin=tower:GetLocation();local here=u:GetLocation();local dx,dy=here.x-origin.x,here.y-origin.y
  local dist=math.sqrt(dx*dx+dy*dy);if dist<1 then local home=owner:GetLocation();dx,dy=home.x-origin.x,home.y-origin.y;dist=math.max(1,math.sqrt(dx*dx+dy*dy))end
  local radius=tower:GetAttackRange()+225;local fountain=require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety');local p
  for _,angle in ipairs({0,30,-30,60,-60,90,-90})do
   local a=math.rad(angle);local x,y=(dx*math.cos(a)-dy*math.sin(a))/dist,(dx*math.sin(a)+dy*math.cos(a))/dist
   local point=Vector(origin.x+x*radius,origin.y+y*radius,here.z);local safe=IsLocationPassable(point)and not fountain.Forbidden(owner,point)
   if safe then for _,v in pairs(towers)do if V(v)and v:IsTower()and v~=tower and D(point,v:GetLocation())<v:GetAttackRange()+100 then safe=false;break end end end
   if safe then p=point;break end
  end
  if not p then u:Action_MoveToLocation(u:GetLocation());return true end -- Cancel the prior attack if no legal local route exists.
  state={tower=tower,point=p,untilAt=t+4,nextAt=-1};u._laneTowerExit=state
 end
 if not targeting and D(u:GetLocation(),state.tower:GetLocation())>=state.tower:GetAttackRange()+175 then
  state.safeAt=state.safeAt or t;if t-state.safeAt>=.6 then u._laneTowerExit=nil;return false end
 else state.safeAt=nil end
 if u:IsStunned()or u:IsRooted()then return true end
 if t>=state.nextAt then
  u:Action_MoveToLocation(state.point);state.nextAt=t+.2
 end
 return true
end
return X
