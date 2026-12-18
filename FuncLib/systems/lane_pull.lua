-- Nearby lane pull by a support through the existing farm executor.
-- Only the two current-map small camps have a human-reviewed lane corridor.
-- Contact telemetry is not proof of neutral damage or creep deaths.
local X={revision=9};local claims={}
-- Fu.IsRetreating treats FARM desire above ABSOLUTE as fleeing. An elected
-- resource task must not classify its own execution as retreat. Genuine
-- escape, health, pressure, channels and other owners remain protected.
-- Native MCP records active-mode hysteresis raising .68 to .748; retain headroom.
local PULL_DESIRE=math.min(.6,(BOT_MODE_DESIRE_ABSOLUTE or .7)*.85)
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local Guard=require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard')
local BaseGuard=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u.isBear and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function Point(p)return p and type(p.x)=='number'and type(p.y)=='number'end
local function D(a,c)if not Point(a)or not Point(c)then return math.huge end;local dx,dy=a.x-c.x,a.y-c.y;return math.sqrt(dx*dx+dy*dy)end
local routes={
 [2]={id='radiant_small_lane',lane=LANE_BOT,tower=TOWER_BOT_1,entry=Vector(4470,-5150,136),center=Vector(3978.453,-5026.539,136),path={Vector(4180,-5370,136),Vector(4250,-5780,128)},source='9089599245:201..218;9087276030:141..149'},
 [3]={id='dire_small_lane',lane=LANE_TOP,tower=TOWER_TOP_1,entry=Vector(-4250,5300,128),center=Vector(-3910.784,4829.345,128),path={Vector(-4070,5200,128),Vector(-4110,5660,128)},source='9086799532:260..271;9088899305:288..299'}
}
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Protected(b)return b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:NumQueuedActions()>0 end
local function Unsafe(b,Fu)
 if not Body(b)or not Point(b:GetLocation())or b:IsInvulnerable()or b:IsInvisible()or HP(b)<.75 or Fu.GetPosition(b)<4
  or b._staticLinkEscape or DotaTime()<(b._hazardExitUntil or -1)
  or b._facingCast or b._puckPlan or b._enigmaCombo or b._invokerPlan or b._darkSeerPlan
  or b:WasRecentlyDamagedByAnyHero(4)or Guard.Other(b,'pull')or Protected(b)
  or Fu.IsRetreating(b)or Fu.IsDefending(b)or Fu.IsPushing(b)or Fu.IsGoingOnSomeone(b)or BaseGuard.HasActiveThreat(b)or b:HasModifier('modifier_bloodseeker_rupture')then return true end
 local target=b:GetAttackTarget();if V(target)and(target:IsHero()or target:IsBuilding())then return true end
 for _,e in ipairs(b:GetNearbyHeroes(1100,true,BOT_MODE_NONE)or{})do if V(e)and e:IsHero()and e:CanBeSeen()then return true end end
 return false
end
local function Finish(b,why)
 local s=b._lanePull;if not s then return end
 local c=claims[s.key];if c and c.pid==b:GetPlayerID()then c.finished=true end
 print('[LANE_PULL] t='..DotaTime()..' pid='..b:GetPlayerID()..' camp='..s.route.id..' phase='..why)
 b._lanePull=nil;b._lanePullOffer=nil;b._lanePullNext=DotaTime()+15
end
function X.OnEnd(b)Finish(b,'mode_handoff')end
local function CoreSafe(b,Fu,r)
 local core;local front=GetLaneFrontLocation(b:GetTeam(),r.lane,0)
 local tower=GetTower(b:GetTeam(),r.tower)
 if not V(tower)or D(front,tower:GetLocation())<1200 then return false end
 for i=1,5 do local a=GetTeamMember(i)
  if a~=b and Body(a)and Fu.GetPosition(a)<=3 and D(a:GetLocation(),front)<1200 and D(a:GetLocation(),b:GetLocation())<3200 then
   if HP(a)<.65 or a:WasRecentlyDamagedByAnyHero(3)then return false end;core=a
  end
 end
 if not core then return false end
 -- The lane core can be ahead of this small camp. Check visible pressure
 -- around that actual ally, rather than dropping enemies outside the support query.
 local enemies=0;for _,e in ipairs(core:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do if V(e)and e:IsHero()and e:CanBeSeen()and D(e:GetLocation(),core:GetLocation())<1000 then enemies=enemies+1 end end
 local allies=0;for i=1,5 do local a=GetTeamMember(i);if a~=b and Body(a)and D(a:GetLocation(),core:GetLocation())<900 then allies=allies+1 end end
 return enemies<=allies,core
end
local function NeutralPack(b,r)
 local pack,target={},nil
 for _,u in ipairs(b:GetNearbyNeutralCreeps(1600)or{})do if V(u)and u:CanBeSeen()and u:GetTeam()==4 and D(u:GetLocation(),r.center)<450 then
  pack[#pack+1]=u
  if u:GetHealth()>u:GetActualIncomingDamage(b:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)*1.5 and(not target or u:GetHealth()>target:GetHealth())then target=u end
 end end
 return target,pack
end
-- Allied lane units are public team information. Project only their current
-- short movement direction; never infer an unseen enemy or a future spawn.
function X.Intercept(r,waves,prepare,team)
 local goal=r.path[#r.path];local candidates={}
 for _,c in ipairs(waves or{})do if V(c)and c:GetTeam()==team and c:GetUnitName():find('^npc_dota_creep_')then
  local p,f=c:GetLocation(),c:GetExtrapolatedLocation(1);if Point(p)and Point(f)then local vx,vy=f.x-p.x,f.y-p.y;local speed=vx*vx+vy*vy
  if speed>40*40 then
   local eta=((goal.x-p.x)*vx+(goal.y-p.y)*vy)/speed
   local at=Vector(p.x+vx*eta,p.y+vy*eta,goal.z)
   if eta>=math.max(1,prepare+1)and eta<=math.min(10,prepare+6)and D(at,goal)<650 and D(at,r.center)<1450 and IsLocationPassable(at)then
    candidates[#candidates+1]={point=at,eta=eta}
   end
  end
 end end end
 for _,a in ipairs(candidates)do local count=0
  for _,c in ipairs(candidates)do if math.abs(a.eta-c.eta)<=1 and D(a.point,c.point)<200 then count=count+1 end end
  if count>=2 then return a.point,a.eta end
 end
end
-- Human trajectories describe a short corridor, not a permanently open pixel.
-- Resolve nearby legal points once per admitted offer, then keep that route stable.
function X.ResolveRoute(r)
 local function Near(p)
  if IsLocationPassable(p)then return p end
  local level=GetHeightLevel and GetHeightLevel(p)
  for _,radius in ipairs({64,96,128,192})do
   for i=0,7 do local angle=i*math.pi/4;local q=Vector(p.x+radius*math.cos(angle),p.y+radius*math.sin(angle),p.z)
    if IsLocationPassable(q)and(not GetHeightLevel or GetHeightLevel(q)==level)then return q end
   end
  end
 end
 local copy={};for k,v in pairs(r)do copy[k]=v end;copy.path={};copy.entry=Near(r.entry);if not copy.entry then return nil end
 for i,p in ipairs(r.path)do local point=Near(p);if not point then return nil end;copy.path[i]=point end
 return copy
end
local function Offer(b,Fu)
 local now=DotaTime();local r=routes[b:GetTeam()]
 if not r or now<60 or now>Tempo.Current().laneSoftEnd or now<(b._lanePullNext or -1)or Unsafe(b,Fu)
  or (Fu.GetExpectedLane and Fu.GetExpectedLane(b)or b:GetAssignedLane())~=r.lane or D(b:GetLocation(),r.center)>2200 then return nil end
 local safe,core=CoreSafe(b,Fu,r);if not safe then return nil end
 r=X.ResolveRoute(r);if not r then return nil end
 for k,v in pairs(claims)do if now>=v.untilTime then claims[k]=nil end end
 local key=r.id..':'..math.floor(now/30);local claim=claims[key]
 if claim and claim.untilTime>now then return nil end
 -- Deterministic native-unit fallback also works in unshared LAN Lua scopes.
 -- A private claims table alone is not treated as a team-wide reservation.
 local mine=D(b:GetLocation(),r.entry)
 for i=1,5 do local a=GetTeamMember(i)
  if a~=b and Body(a)then
   local t=a:GetAttackTarget()
   if V(t)and t:GetTeam()==4 and D(t:GetLocation(),r.center)<500 then return nil end
   if(not IsPlayerBot or IsPlayerBot(a:GetPlayerID()))and Fu.GetPosition(a)>=4 and HP(a)>=.75
    and(Fu.GetExpectedLane and Fu.GetExpectedLane(a)or a:GetAssignedLane())==r.lane
    and D(a:GetLocation(),r.center)<2200 and not a:IsChanneling()and not a:IsUsingAbility()and not a:IsCastingAbility()
    and not a:WasRecentlyDamagedByAnyHero(4)and not Fu.IsRetreating(a)and not Fu.IsDefending(a)and not Fu.IsPushing(a)and not Fu.IsGoingOnSomeone(a)then
    if a:GetActiveMode()==BOT_MODE_FARM then return nil end
    local theirs=D(a:GetLocation(),r.entry)
    if theirs<mine-20 or math.abs(theirs-mine)<=20 and a:GetPlayerID()<b:GetPlayerID()then return nil end
   end
  end
 end
 local target,pack=NeutralPack(b,r)
 for _,u in ipairs(pack)do local t=u:GetAttackTarget();if V(t)and t:GetTeam()==b:GetTeam()then return nil end end
 -- Do not visit a visibly empty/ward-blocked camp, or kill its last survivor.
 if #pack==1 or #pack>=2 and not target then return nil end
 if #pack==0 and D(b:GetLocation(),r.center)<1200 and IsLocationVisible and IsLocationVisible(r.center)then return nil end
 local speed=b.GetCurrentMovementSpeed and math.max(200,b:GetCurrentMovementSpeed())or 300
 local approach=target and math.max(0,GetUnitToUnitDistance(b,target)-b:GetAttackRange())or D(b:GetLocation(),r.entry)
 local prepare=approach/speed;if prepare>5 then return nil end
 local waves=GetUnitList and UNIT_LIST_ALLIED_CREEPS and GetUnitList(UNIT_LIST_ALLIED_CREEPS)or b:GetNearbyLaneCreeps(1600,false)
 local goal,eta=X.Intercept(r,waves,prepare,b:GetTeam());if not goal then return nil end
 return{route=r,target=target,pack=pack,key=key,offered=now,core=core,goal=goal,waveETA=eta,prepareBudget=math.max(1,prepare+1)}
end
function X.GetDesire(b,Fu)
 local s=b._lanePull
 if s then
  if DotaTime()>s.deadline or DotaTime()>Tempo.Current().laneSoftEnd or Unsafe(b,Fu)or not V(s.core)or HP(s.core)<.65 or s.core:WasRecentlyDamagedByAnyHero(3)or Fu.IsRetreating(s.core)then Finish(b,'unsafe_or_expired_handoff');return 0 end
  return PULL_DESIRE
 end
 if DotaTime()<(b._lanePullScan or -1)then return b._lanePullOffer and PULL_DESIRE or 0 end
 b._lanePullScan=DotaTime()+.3;b._lanePullOffer=Offer(b,Fu)
 return b._lanePullOffer and PULL_DESIRE or 0
end
function X.Reserve(b,Fu)
 if not b._lanePull then return false end
 if b:GetActiveMode()~=BOT_MODE_FARM or X.GetDesire(b,Fu)==0 then Finish(b,'owner_released');return false end
 return true
end
function X.Think(b,Fu)
 local now=DotaTime();local s=b._lanePull
 if not s then
  local proposed=b._lanePullOffer;b._lanePullOffer=nil
  -- Engine mode selection can outlive a cached offer. Recompute the full current
  -- opportunity, including its actual moving wave, rather than trusting old ETA
  -- or rejecting an otherwise valid handoff solely by the callback interval.
  if not proposed then return false end
  local o=Offer(b,Fu)
  if not o or o.route.id~=proposed.route.id then return false end
  if claims[o.key]and claims[o.key].untilTime>now then return false end
  s=o;s.started=now;s.deadline=now+(GetGameMode()==23 and 12 or 14);s.hp=V(s.target)and s.target:GetHealth()or nil;s.phase=V(s.target)and GetUnitToUnitDistance(b,s.target)<=b:GetAttackRange()+75 and'attack'or'prepare';s.step=1;s.nextOrder=0;s.best=math.huge;s.progress=now
  b._lanePull=s;claims[s.key]={pid=b:GetPlayerID(),untilTime=(math.floor(now/30)+1)*30,finished=false}
  print('[LANE_PULL] t='..now..' pid='..b:GetPlayerID()..' camp='..s.route.id..' phase='..(s.phase=='attack'and'attack_intent'or'prepare_known_camp'))
 end
 if not X.Reserve(b,Fu)then return false end
 if s.phase=='prepare'then
  if now-s.started>s.prepareBudget then Finish(b,'prepare_timeout');return false end
  local target,pack=NeutralPack(b,s.route)
  if target and #pack>=2 then
   s.target,s.pack=target,pack
   if GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+75 then s.phase='attack';s.hp=target:GetHealth();s.attackStarted=now;s.nextOrder=0 end
  elseif IsLocationVisible and IsLocationVisible(s.route.center)and D(b:GetLocation(),s.route.center)<1000 then Finish(b,'revealed_empty_camp');return false end
  if s.phase=='prepare'then
   local goal=s.route.entry
   if V(s.target)and s.target:CanBeSeen()then local t,h=s.target:GetLocation(),b:GetLocation();if not Point(t)or not Point(h)then Finish(b,'position_unavailable_handoff');return false end;local n=math.max(1,D(t,h));local reach=math.max(50,b:GetAttackRange()-30);goal=Vector(t.x+(h.x-t.x)/n*reach,t.y+(h.y-t.y)/n*reach,t.z)end
   if not IsLocationPassable(goal)then Finish(b,'prepare_path_blocked');return false end
   local distance=D(b:GetLocation(),goal)
   if distance<s.best-30 then s.best=distance;s.progress=now end
   if now-s.progress>2.5 then Finish(b,'prepare_no_progress');return false end
   if now>=s.nextOrder then b:Action_MoveToLocation(goal);s.nextOrder=now+.3 end
   return true
  end
 end
 if not V(s.target)or not s.target:CanBeSeen()then Finish(b,'neutral_lost_handoff');return false end
 if s.phase=='attack'then
  if s.target:GetHealth()<s.hp or s.target:GetAttackTarget()==b then s.phase='meet';s.progress=now;s.aggroAt=now;s.nextOrder=0;print('[LANE_PULL] t='..now..' pid='..b:GetPlayerID()..' phase=actual_aggro_or_hp_loss')
  elseif now-(s.attackStarted or s.started)>1.8 then Finish(b,'aggro_timeout');return false
  elseif now>=s.nextOrder then b:Action_AttackUnit(s.target,true);s.nextOrder=now+.6;return true
  else return true end
 end
 for _,u in ipairs(s.pack)do if V(u)then local a=u:GetAttackTarget()
  if V(a)and a:GetTeam()==b:GetTeam()and a:GetUnitName():find('^npc_dota_creep_')then Finish(b,'neutral_targeted_own_wave_damage_unconfirmed');return false end
 end end
 local goal=s.step==#s.route.path and s.goal or s.route.path[s.step];local distance=D(b:GetLocation(),goal)
 if distance<120 and s.step<#s.route.path then s.step=s.step+1;goal=s.step==#s.route.path and s.goal or s.route.path[s.step];distance=D(b:GetLocation(),goal);s.best=math.huge end
 if distance<s.best-30 then s.best=distance;s.progress=now end
 if distance<120 and s.step==#s.route.path then
  s.arrived=s.arrived or now
  if now-s.arrived>2 then Finish(b,'wave_contact_timeout');return false end
  return true
 end
 if s.aggroAt and now-s.aggroAt>2.2 and D(b:GetLocation(),s.route.center)>500 then
  -- A visible neutral still targeting this hero may spend its first seconds
  -- navigating the camp edge. The native77 Lich sequence aborted before that
  -- chase reached180units. Keep only the existing finite route lease; unseen
  -- targets, genuine path stalls, enemy contact and wave contact still yield.
  local followed=false;for _,u in ipairs(s.pack)do if V(u)and u:CanBeSeen()and Point(u:GetLocation())
    and(u:GetAttackTarget()==b or D(u:GetLocation(),s.route.center)>180)then followed=true;break end end
  if not followed then Finish(b,'pack_did_not_follow');return false end
 end
 if now-s.progress>2.5 then Finish(b,'path_no_progress');return false end
 if now>=s.nextOrder then b:Action_MoveToLocation(goal);s.nextOrder=now+.3 end
 return true
end
return X
