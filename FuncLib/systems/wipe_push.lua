-- Public enemy-death window; reuses the campaign and base executors.
local X={};local teams={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
function X.Decide(s,p,now)
 if p and now<p.at then p=nil end
 local deaths=(s.enemyCount or 5)-(s.enemyAlive or 5)
 local returns={};for _,v in ipairs(s.returns or{})do returns[#returns+1]=math.max(0,v)end
 for i=#returns+1,deaths do returns[#returns+1]=0 end
 table.sort(returns)
 local needed=3-(s.enemyAlive or 5);local horizon=returns[needed]
 if p and p.active then
  if s.enemyAlive>=3 or not horizon or horizon<=10 then p.active=false;p.closedAt=now;p.reason='third_enemy_respawn_margin'
  else p.untilTime=math.min(p.untilTime,now+horizon-10);if now>=p.untilTime then p.active=false;p.closedAt=now;p.reason='respawn_deadline'end end
  p.at=now;return p
 end
 local token=s.lastFinalDeath
 if deaths>=4 and(s.finalDeadCount==nil or s.finalDeadCount>=4)and token and(not p or token>(p.token or -1))then
  p={token=token,id=token,at=now,active=false,reason='short_or_unknown_respawns'}
  if horizon and horizon>12 then p.active=true;p.untilTime=now+horizon-10;p.reason='four_or_five_dead'end
 end
 return p or{at=now,active=false}
end
function X.Read(b)
 local now=DotaTime();if now<0 then return{active=false}end
 local id=b:GetTeam();local old=teams[id]
 if old and now>=old.at and now-old.at<.25 then return old end
 local s=require(GetScriptDirectory()..'/FuncLib/systems/objective_status').Read(b)
 local previousActive=old and old.active;local previousID=old and old.id
 local p=X.Decide(s,old,now);teams[id]=p
 if(not old or previousActive~=p.active or previousID~=p.id)and p.id then print('[WIPE_PUSH] t='..now..' team='..id..' active='..tostring(p.active)..' reason='..p.reason..' deadline='..tostring(p.untilTime))end
 return p
end
function X.Mark(b,lane)
 local p=X.Read(b);lane=lane or b:GetAssignedLane();if lane~=LANE_TOP and lane~=LANE_MID and lane~=LANE_BOT then lane=LANE_MID end
 if p.active then b._wipePush={id=p.id,lane=lane,at=DotaTime()}end
end
function X.Resting(b)return DotaTime()<(b._wipePushRest or -1)end
function X.NeedsExit(b)
 if not b or b:IsNull()then return false end
 if X.Resting(b)then return false end
 local mark=b._wipePush;if not mark then return false end
 local p=X.Read(b);return not p.active or p.id~=mark.id
end
function X.ExitDesire(b)
 if not X.NeedsExit(b)then return 0 end
 if not V(b)or not b:IsHero()or b:IsIllusion()then b._wipePush=nil;b._wipeExit=nil;return 0 end
 if b:HasModifier('modifier_bloodseeker_rupture')or b:HasModifier('modifier_teleporting')or b:IsInvulnerable()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsRooted()or b:IsHexed()or b:NumQueuedActions()>0 then return 0 end
 return 1.04
end
function X.ExitThink(b)
 local p=X.Read(b);local target=b:GetAttackTarget()
 if p.active and V(target)and target:IsBuilding()and target:GetTeam()~=b:GetTeam()then X.Mark(b,b.laneToPush)end
 if X.ExitDesire(b)<=0 then return false end
 local now=DotaTime();local s=b._wipeExit;local home=GetAncient(b:GetTeam());if not V(home)then b._wipePush=nil;return false end
 if not s then
  local here=b:GetLocation();local destination=GetLaneFrontLocation(b:GetTeam(),b._wipePush.lane,-2600)
  if not destination or D(here,destination)<500 then local v=home:GetLocation();local d=math.max(1,D(here,v));destination=Vector(here.x+(v.x-here.x)*1800/d,here.y+(v.y-here.y)*1800/d,here.z)end
  s={origin=here,goal=destination,deadline=now+9};b._wipeExit=s
 end
 if now>=s.deadline or D(b:GetLocation(),home:GetLocation())<D(s.goal,home:GetLocation())+200 or D(b:GetLocation(),s.goal)<200 or D(b:GetLocation(),home:GetLocation())<2800 then
  b._wipePush=nil;b._wipeExit=nil;b._wipePushRest=now+8;return false
 end
 if now>=(s.next or -1)then b:Action_MoveToLocation(s.goal);s.next=now+.45 end
 return true
end
return X
