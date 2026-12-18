-- Recover a native combat/assemble order with no observable progress.
-- Real attack, cast, damage, resource task or a macro owner always wins.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Protected(b)
 if b~=GetBot()or not V(b)or not b:IsHero()or b:IsIllusion()or DotaTime()<570
  or b:IsInvulnerable()or b:IsInvisible()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsRooted()or b:IsHexed()or b:NumQueuedActions()>0
  or b:HasModifier('modifier_teleporting')or b:HasModifier('modifier_smoke_of_deceit')
  or b:HasModifier('modifier_bloodseeker_rupture')or b:WasRecentlyDamagedByAnyHero(2)
  or DotaTime()<(b._ohaAbilityOrderAt or -999)+.6
  or GameTime()-b:GetLastAttackTime()<math.max(2,b:GetSecondsPerAttack()+.5)
  or b._guardTravel or b._guardBaseArea or b._counterTask or b._enigmaCombo or b._invokerPlan
  or b._facingCast or b._puckPlan or b._darkSeerPlan or b._ohaPendingChannel
  or b._objectiveRegroupOwns or b._humanPingFocus then return true end
 local mode=b:GetActiveMode()
 if mode~=BOT_MODE_ATTACK and mode~=BOT_MODE_ASSEMBLE and mode~=BOT_MODE_TEAM_ROAM then return true end
 for _,pair in ipairs({{'_earlyLotus','active'},{'_wisdomOnce','active'},{'_outpostTask','active'}})do
  local s=b[pair[1]];if s and s[pair[2]]then return true end
 end
 for _,pair in ipairs({{'_objectiveReturn','untilTime'},{'_footBounty','untilTime'},{'_opportunity','deadline'},
  {'_battleExit','untilTime'},{'_escapeHandoff','untilTime'},{'_roshanLoot','untilTime'},{'_cliffAttack','deadline'}})do
  local s=b[pair[1]];if s and DotaTime()<(s[pair[2]]or -1)then return true end
 end
 if require(GetScriptDirectory()..'/FuncLib/systems/base_execution').OwnsFootwork(b)then return true end
 local target=b:GetAttackTarget()
 if V(target)and target:CanBeSeen()and not target:IsInvulnerable()and not target:IsAttackImmune()
  and GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+target:GetBoundingRadius()+100 then return true end
 -- Do not replace a fight simply because a ranged hero is standing still.
 for _,u in ipairs(b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{})do
  if V(u)and u:CanBeSeen()and not u:IsIllusion()and not u:IsInvulnerable()and not u:IsAttackImmune()then return true end
 end
 return false
end
local function State(b)
 local s=b and b._stallRecovery
 if not s then return nil end
 if DotaTime()>=s.deadline or Protected(b)or D(b:GetLocation(),s.point)<=70 then
  b._stallRecovery=nil;b._stallSample=nil;return nil
 end
 return s
end
function X.GetDesire(b)return State(b)and 1.03 or 0 end
function X.Block(b,action)
 if b._stallOwnOrder or not(action:find('Move',1,true)or action:find('Attack',1,true)or action=='Action_ClearActions')then return false end
 return State(b)~=nil
end
local function Point(b)
 local here=b:GetLocation();local home=GetAncient(b:GetTeam())
 if not V(home)then return nil end
 local goal=home:GetLocation();local nearest
 for i=1,5 do local a=GetTeamMember(i)
  if a~=b and V(a)and not a:IsIllusion()then
   local d=D(here,a:GetLocation());local m=a:GetActiveMode()
   if d>450 and d<2500 and(m==BOT_MODE_PUSH_TOWER_TOP or m==BOT_MODE_PUSH_TOWER_MID
    or m==BOT_MODE_PUSH_TOWER_BOT or m==BOT_MODE_ATTACK)and(not nearest or d<nearest)then goal=a:GetLocation();nearest=d end
  end
 end
 local n=math.max(1,D(here,goal));local dx,dy=(goal.x-here.x)/n,(goal.y-here.y)/n
 local safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe
 for _,deg in ipairs({0,60,-60,90,-90,135,-135})do
  local angle=deg*math.pi/180
  local p=Vector(here.x+(dx*math.cos(angle)-dy*math.sin(angle))*280,
   here.y+(dx*math.sin(angle)+dy*math.cos(angle))*280,here.z)
  if safe(b,p)then return p end
 end
end
function X.Think(b)
 local s=State(b);local now=DotaTime()
 if not s then
  if Protected(b)then b._stallSample=nil;return false end
  if now<(b._stallRetry or -1)then return false end
  local sample=b._stallSample;local p=b:GetLocation()
  if not sample or now<sample.at or D(p,sample.point)>60 then b._stallSample={point=p,at=now};return false end
  if now-sample.at<4 then return false end
  local point=Point(b);b._stallRetry=now+10;b._stallSample=nil
  if not point then return false end
  s={point=point,deadline=now+1.5,next=now};b._stallRecovery=s
  print('[STALL_RECOVERY] t='..now..' pid='..b:GetPlayerID()..' phase=empty_native_order mode='..b:GetActiveMode())
 end
 if now>=s.next then
  s.next=now+.45;b._stallOwnOrder=true
  local ok,err=pcall(function()
   if not s.cleared then s.cleared=true;b:Action_ClearActions(false)end
   b:Action_MoveToLocation(s.point)
  end)
  b._stallOwnOrder=nil;if not ok then b._stallRecovery=nil;error(err)end
 end
 return true
end
return X
