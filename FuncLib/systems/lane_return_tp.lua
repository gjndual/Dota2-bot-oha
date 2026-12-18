-- One local, early-lane TP option for an existing post-chase tower withdrawal.
-- Never changes lane assignment, selects a fight, buys a TP, or uses an outpost.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Cutoff()return GetGameMode()==23 and 600 or 660 end
local function Log(b,p)print('[LANE_RETURN_TP] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..p)end
local function Body(b,Fu)
 return b and b==GetBot()and V(b)and b:IsHero()and not b:IsIllusion()and not Fu.IsMeepoClone(b)
  and not b:HasModifier('modifier_arc_warden_tempest_double')and not b:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')
  and b:GetUnitName()~='npc_dota_hero_lone_druid_bear'
end
local function EnemiesNear(p,r)
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if V(e)and e:CanBeSeen()and D(e:GetLocation(),p)<r then return true end -- Visible illusions also make a conservative launch/landing unsafe.
 end;return false
end
local function SafePoint(b,p,radius,standing)
 if not standing and not IsLocationPassable(p)or EnemiesNear(p,radius or 1800)then return false end
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_BUILDINGS)or{})do
  if V(e)and e:CanBeSeen()and e:IsTower()and D(e:GetLocation(),p)<e:GetAttackRange()+200 then return false end
 end
 return require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,p)
end
-- A TP can be launched from existing footing; tower damage itself does not interrupt it.
-- Under a tower, require a native damage budget plus 35% HP reserve for the channel.
local function SafeSource(b,tp)
 local p=b:GetLocation();if EnemiesNear(p,2200)then return false end
 local damage=0;local seconds=math.max(3,tp:GetChannelTime())+1
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_BUILDINGS)or{})do
  if V(e)and e:CanBeSeen()and e:IsTower()and D(e:GetLocation(),p)<e:GetAttackRange()+200 then
   damage=damage+math.max(0,e:GetEstimatedDamageToTarget(true,b,seconds,DAMAGE_TYPE_ALL))
  end
 end
 return b:GetHealth()>damage+b:GetMaxHealth()*.35
  and require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,p)
end
-- Called only when the original shared tower-withdrawal branch already fired.
function X.MarkTower(b,t,Fu)
 if not Body(b,Fu)or not V(t)or not t:CanBeSeen()or DotaTime()>=Cutoff()then return end
 local lane=b._towerReturnLane;if not lane or DotaTime()-(b._towerReturnLaneAt or -999)>=2 then return end
 local c,h=t:GetLocation(),b:GetLocation();local fort=GetAncient(b:GetTeam());if not V(fort)then return end
 local home=fort:GetLocation();if (h.x-c.x)*(home.x-c.x)+(h.y-c.y)*(home.y-c.y)>=0 then return end
 local target=b:GetAttackTarget();if V(target)and target:IsHero()then return end
 local goal=GetLaneFrontLocation(b:GetTeam(),lane,0);local radius=t:GetAttackRange()+200
 local function Rear(p)return p and D(p,c)>radius and D(p,home)<D(c,home)-150 end
 if not Rear(goal)then
  goal=nil;local info=GetAmountAlongLane(lane,c)
  if type(info)=='table'and type(info.amount)=='number'then
   for _,offset in ipairs({.02,.035,.05,.065,.09,.12})do
    for _,sign in ipairs({1,-1})do local amount=info.amount+offset*sign
     if amount>.02 and amount<.98 then local p=GetLocationAlongLane(lane,amount)
      if Rear(p)and D(p,c)<2300 then goal=p;break end
     end
    end
    if goal then break end
   end
  end
 end
 if not goal then return end
 if not b._laneReturnCandidate then
  b._laneReturnCandidate={at=DotaTime(),lane=lane,goal=goal,enemyTower=t,deadline=DotaTime()+8}
  Log(b,'existing_deep_tower_withdrawal_candidate_only')
 end
end
function X.Mark(b,s)
 if s and s.lane and s.started and DotaTime()-s.started>=1 and DotaTime()<Cutoff()then
  b._laneReturnCandidate={at=DotaTime(),lane=s.lane,goal=s.goal,enemyTower=s.tower,deadline=DotaTime()+12};Log(b,'walk_failed_candidate_only')
 end
end
local function Free(b)
 return not b:IsInvulnerable()and not b:IsInvisible()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()
  and not b:IsStunned()and not b:IsRooted()and not b:IsHexed()and not b:IsMuted()and b:NumQueuedActions()==0
  and not b._counterTask and not b._counterYield and not b._guardTravel and not b._guardBaseArea and not b._baseExec
  and not b._staticLinkEscape and not b._enigmaCombo and not b._invokerPlan
  and not(b._earlyLotus and b._earlyLotus.active)and not(b._wisdomOnce and b._wisdomOnce.active)
  and not(b._outpostTask and b._outpostTask.active)
end
function X.Protect(b)
 local s=b and b._laneReturnTP;if not s or b~=GetBot()then return false end
 local now=DotaTime();if not V(b)then b._laneReturnTP=nil;Log(b,'death_release');return false end
 local channel=b:IsChanneling()or b:HasModifier('modifier_teleporting')
 if channel then s.sawChannel=true end
 if not channel and D(b:GetLocation(),s.point)<750 and D(b:GetLocation(),s.source)>1200 then
  b._laneReturnTP=nil;b._laneReturnCandidate=nil;b._towerReturn=nil;Log(b,'arrival_observed_original_lane_AI');return false
 end
 if now-s.at>12 or not channel and now-s.at>.9 then
  b._laneReturnTP=nil;Log(b,s.sawChannel and'interrupted_original_AI'or'unconfirmed_original_AI');return false
 end
 return true
end
function X.Block(b,action)
 return b==GetBot()and not b._laneReturnOwnOrder and X.Protect(b)
end
function X.Try(b,Fu)
 if X.Protect(b)then return true end
 local s=b and b._laneReturnCandidate;if not s then return false end
 local now=DotaTime();if now>=Cutoff()or now>=s.deadline or not Body(b,Fu)then b._laneReturnCandidate=nil;return false end
 if b._towerReturnLane~=s.lane or now-(b._towerReturnLaneAt or -999)>=2 then b._laneReturnCandidate=nil;return false end
 if now<(b._laneReturnRetry or -999)or not Free(b)then return false end
 local mode=b:GetActiveMode()
 if mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM and mode~=BOT_MODE_WATCHER and mode~=BOT_MODE_RETREAT then b._laneReturnCandidate=nil;return false end
 local Guard=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 if Guard.HasActiveThreat(b)or b:GetHealth()/math.max(1,b:GetMaxHealth())<.65 or b:WasRecentlyDamagedByAnyHero(3)then return false end
 local target=b:GetAttackTarget();if V(target)and target:IsHero()then return false end
 local tp=b:GetItemInSlot(15)
 if not tp or tp:GetName()~='item_tpscroll'or not tp:IsFullyCastable()or b:GetMana()<tp:GetManaCost()then return false end
 if not SafeSource(b,tp)then return false end
 local ids=s.lane==LANE_TOP and{TOWER_TOP_1,TOWER_TOP_2}or s.lane==LANE_MID and{TOWER_MID_1,TOWER_MID_2}or s.lane==LANE_BOT and{TOWER_BOT_1,TOWER_BOT_2}
 if not ids then b._laneReturnCandidate=nil;return false end
 local best,score
 for _,id in ipairs(ids)do local t=GetTower(b:GetTeam(),id)
  if V(t)and t:GetHealth()/math.max(1,t:GetMaxHealth())>.35 and not t:WasRecentlyDamagedByAnyHero(3)then
   local centre=t:GetLocation();local n=math.max(1,D(centre,s.goal));local p=Vector(centre.x+(s.goal.x-centre.x)/n*350,centre.y+(s.goal.y-centre.y)/n*350,centre.z)
   local walk=D(p,s.goal);local eta=math.max(3,tp:GetChannelTime())+walk/math.max(200,b:GetCurrentMovementSpeed())
   if D(b:GetLocation(),p)>=2200 and walk<=3200 and eta<=13 and SafePoint(b,p)and(not score or eta<score)then best,score=p,eta end
  end
 end
 if not best then return false end
 b._laneReturnRetry=now+90;b._laneReturnCandidate=nil;b._towerReturn=nil
 b._laneReturnTP={at=now,point=best,source=b:GetLocation()}
 b._laneReturnOwnOrder=true;b:Action_UseAbilityOnLocation(tp,best);b._laneReturnOwnOrder=nil
 Log(b,'requested_native_receipt_pending');return true
end
-- Optional local advice must fail open without trapping the original controller.
for name,fallback in pairs({Try=false,Protect=false,Block=false,Mark=false,MarkTower=false})do local raw=X[name]
 X[name]=function(b,...)
  local ok,r=pcall(raw,b,...);if ok then return r end
  if b then b._laneReturnOwnOrder=nil;b._laneReturnTP=nil;b._laneReturnCandidate=nil
   if DotaTime()>=(b._laneReturnErrorNext or -999)then b._laneReturnErrorNext=DotaTime()+10;Log(b,'error '..tostring(r))end
  end;return fallback
 end
end
return X
