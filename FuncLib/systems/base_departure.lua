
-- Local base departure fence: no field recall, target assignment or movement task.
-- Actual base entry keeps its existing geometry/deadline; a bounded visible approach
-- only prevents a local hero leaving by teleport before those entry tests can trigger.
local X={Revision='20261113-local-outbound-teleport'};local teams={}
local names={item_tpscroll=true,item_travel_boots=true,item_travel_boots_2=true,furion_teleportation=true,wisp_relocate=true}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(p,q)if not p or not q then return math.huge end;local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function Owned(b)
 local owner=GetBot()
 return owner and b and(b==owner or b:GetPlayerID()==owner:GetPlayerID()
  and b:GetTeam()==owner:GetTeam()and b:GetUnitName()==owner:GetUnitName())
end
local function Home(b)
 if not V(b)or not b:IsHero()or b:IsIllusion()or b.isBear or b:HasModifier('modifier_arc_warden_tempest_double')
  or b:HasModifier('modifier_meepo_divided_we_stand')then return end
 local f=GetAncient(b:GetTeam());if not V(f)then return end
 local inside=require(GetScriptDirectory()..'/FuncLib/systems/base_region').Inside
 if b:DistanceFromFountain()<=1600 or D(b:GetLocation(),f:GetLocation())<=3600 and inside(b:GetTeam(),b:GetLocation(),450)then return f end
end
local function Point(t)
 local k=type(t);if k~='table'and k~='userdata'then return end
 return t.x and t or t.GetLocation and t:GetLocation()
end
local function Outside(b,p)return p and not require(GetScriptDirectory()..'/FuncLib/systems/base_region').Inside(b:GetTeam(),p,450)end
local function Structures(team,f)
 local a={f};for _,id in ipairs({TOWER_TOP_3,TOWER_MID_3,TOWER_BOT_3,TOWER_BASE_1,TOWER_BASE_2})do if id then local u=GetTower(team,id);if V(u)then a[#a+1]=u end end end
 for id=0,5 do local u=GetBarracks(team,id);if V(u)then a[#a+1]=u end end
 return a
end
function X.Threat(b)
 local f=Home(b);if not f then return end
 local g=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 if g.LocalBaseThreat(b)then return 'base_entry_or_damage' end
 local now=DotaTime();local team=b:GetTeam();local s=teams[team]
 if not s or now<s.at then s={at=now,next=now};teams[team]=s end
 if now>=s.next then
  s.at=now;s.next=now+.25
  local units,seen={},{}
  for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
   if V(u)and u:IsHero()and not u:IsIllusion()and u:GetTeam()~=team and u:CanBeSeen()
    and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')then
    local id=u:GetPlayerID();if id>=0 and not seen[id]then seen[id]=true;units[#units+1]=u end
   end
  end
  local pressure=false
  for _,a in ipairs(Structures(team,f))do
   local q=a:GetLocation();local n=0
   for _,u in ipairs(units)do
    local p=u:GetLocation();local d=D(p,q);local close=d<=1800
    if not close and d<=3000 then
     local forecast=u:GetExtrapolatedLocation(3)
     local speed=math.max(0,u:GetCurrentMovementSpeed())
     close=forecast and D(p,forecast)<=speed*3+80 and D(forecast,q)<=1700 and d-D(forecast,q)>=200
    end
    if close then n=n+1 end
    if d<=u:GetAttackRange()+300 and u:GetAttackTarget()==a then pressure=true end
   end
   if n>=2 then pressure=true end
  end
  if pressure then s.since=s.since or now;s.untilTime=now+1.5
  else s.since=nil;s.untilTime=nil end
  -- Losing vision preserves only a fixed short hold; a visible withdrawal,
  -- death or real-body count dropping clears the approach immediately.
  if not pressure and #units==0 and s.lastPressure and now-s.lastPressure<1.5 then s.untilTime=s.lastPressure+1.5;s.since=s.lastSince end
  if pressure then s.lastPressure=now;s.lastSince=s.since
  elseif #units>0 then s.lastPressure=nil;s.lastSince=nil end
 end
 if s.untilTime and now<s.untilTime and s.since  then return 'visible_base_approach'end
end
local function Log(b,phase,reason,p)
 if DotaTime()<(b._baseDepartureLog or -1)then return end;b._baseDepartureLog=DotaTime()+2
 print('[BASE_DEPARTURE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..phase..' reason='..tostring(reason)..' target='..tostring(p))
end
function X.Block(b,a,target)
 if not Owned(b)or not a or not names[a:GetName()]or b:IsChanneling()then return false end
 local p=Point(target);if not p or not Home(b)or not Outside(b,p)then return false end
 local why=X.Threat(b);if not why then return false end;Log(b,'hold_outbound',why,p);return true
end
function X.Record(b,a,action,target)
 if not Owned(b)or not a or not names[a:GetName()]or not Home(b)then return end
 b=GetBot()
 b._baseDepartureTrip=nil
 if not action:find('OnLocation',1,true)and not action:find('OnEntity',1,true)then return end
 local p=Point(target)
 if p and Home(b)and Outside(b,p)then b._baseDepartureTrip={ability=a,name=a:GetName(),source=b:GetLocation(),point=Vector(p.x,p.y,p.z or 0),at=DotaTime()}end
end
function X.Observe(b)
 local t=b and b._baseDepartureTrip;if not t then return false end
 if b~=GetBot()or not V(b)or DotaTime()<t.at or DotaTime()-t.at>12 or D(b:GetLocation(),t.source)>240 then b._baseDepartureTrip=nil;return false end
 if not b:IsChanneling()then if DotaTime()-t.at>1.2 then b._baseDepartureTrip=nil end;return false end
 local active=b:GetCurrentActiveAbility()
 if not active or active~=t.ability or active:GetName()~=t.name then b._baseDepartureTrip=nil;return false end
 local why=X.Threat(b);if not why then return false end
 -- Cancel only the recorded OUTBOUND channel from home. No arrival/return
 -- TP, allied channel, combat ultimate or arbitrary current action is cancelled.
 local cancelled=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').CancelChannel(b,t.name,true)
 if cancelled then b._baseDepartureTrip=nil;Log(b,'cancel_outbound_keep_home',why,t.point);return true end
 return false
end
return X
