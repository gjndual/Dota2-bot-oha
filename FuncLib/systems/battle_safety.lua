-- Reject only fresh unsafe commitments into an observed lost engagement. No task/desire changes.
local X={};local teams={}
local GroundSafe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
-- Native passability can report a clear endpoint next to a standing trunk.
-- Validate the short walking corridor, retaining native footing/tower checks.
local function Safe(b,p)
 if not GroundSafe(b,p)or not b.GetNearbyTrees or not GetTreeLocation then return false end
 local here=b:GetLocation();local now=DotaTime();local trees=b._battleTreeScan
 if not trees or now<trees.at or now>=trees.next or D(here,trees.from)>100 then
  trees={at=now,next=now+.25,from=here,points={}};b._battleTreeScan=trees
  for _,id in ipairs(b:GetNearbyTrees(650)or{})do local q=GetTreeLocation(id);if q then trees.points[#trees.points+1]=q end end
 end
 local dx,dy=p.x-here.x,p.y-here.y;local length=math.max(1,dx*dx+dy*dy);local radius=b:GetBoundingRadius()+40
 for _,q in ipairs(trees.points)do
  local vx,vy=here.x-q.x,here.y-q.y;local dot=vx*dx+vy*dy;local f=math.max(0,math.min(1,-dot/length))
  local x,y=vx+dx*f,vy+dy*f
  if x*x+y*y<radius*radius then
   -- A body already grazing a trunk may move outward, never deeper into it.
   if vx*vx+vy*vy>=radius*radius or dot<0 or D(p,q)<=D(here,q)+4 then return false end
  end
 end
 return true
end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function Free(b)return V(b)and b==GetBot()and b:IsHero()and not b:IsIllusion()and not b:IsInvulnerable()and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()and not b:IsStunned()and not b:IsHexed()and not b:IsRooted()and not b:HasModifier('modifier_bloodseeker_rupture')and not b:HasModifier('modifier_batrider_flaming_lasso')end
function X.Update(b)
 if not b or b~=GetBot()or not b:IsHero()or b:IsIllusion()then return nil end
 local now=DotaTime();local team=b:GetTeam();local s=teams[team]
 if not s or s.time and now<s.time then s={deaths={},losses={}};teams[team]=s end
 if s.next and now<s.next then return s end;s.time=now;s.next=now+.25;s.dead=0;s.ready={};s.lastLiving=s.lastLiving or{};s.lastAlive=s.lastAlive or{}
 for i=1,5 do local a=GetTeamMember(i)
  if a and not a:IsNull()and a:IsHero()and not a:IsIllusion()and not a:HasModifier('modifier_arc_warden_tempest_double')then
   local id=a:GetPlayerID();local count=GetHeroDeaths(id)
   if s.lastAlive[id]==true and not a:IsAlive()then local old=s.lastLiving[id];s.losses[#s.losses+1]={at=now,loc=old and now-old.at<3 and old.loc or a:GetLocation(),id=id}end
   if a:IsAlive()then local p=a:GetLocation();s.lastLiving[id]={at=now,loc=Vector(p.x,p.y,p.z)}end
   s.deaths[id]=count;s.lastAlive[id]=a:IsAlive()
   if not a:IsAlive()then s.dead=s.dead+1
   elseif HP(a)>.4 and not a:IsStunned()and not a:IsHexed()and not a:IsChanneling()
    and not a:IsInvulnerable()and not a:HasModifier('modifier_teleporting')then s.ready[#s.ready+1]=a end
  end
 end
 for i=#s.losses,1,-1 do if now-s.losses[i].at>12 then table.remove(s.losses,i)end end
 s.enemyAlive=0;for _,id in ipairs(GetTeamPlayers(GetOpposingTeam()))do if IsHeroAlive(id)then s.enemyAlive=s.enemyAlive+1 end end
 local ids,n={},0;for _,loss in ipairs(s.losses)do if not ids[loss.id]then ids[loss.id]=true;n=n+1 end end
 -- A defeat is an episode, not merely a12-second corpse-location sample.
 -- Keep its tactical guard while two allies are still dead and the enemy has
 -- at least four living heroes; real recovery or enemy losses release it.
 if s.dead<2 or s.enemyAlive<4 or s.defeatAt and now<s.defeatAt then s.defeatAt=nil
 elseif n>=2 then s.defeatAt=s.defeatAt or now
 elseif not s.defeatAt and(b:HasModifier('modifier_arc_warden_tempest_double')or b:GetUnitName()=='npc_dota_hero_meepo')then
  -- A newly spawned real clone did not witness the deaths. Inherit only its
  -- selected main body's still-live local exit, never an unrelated ally's task.
  for i=1,5 do local main=GetTeamMember(i)
   if main and main~=b and V(main)and not main:IsIllusion()and main:GetPlayerID()==b:GetPlayerID()and main:GetTeam()==b:GetTeam()then
    local hold=main._battleExit
    if hold and now>=hold.untilTime-3 and now<hold.untilTime and D(b:GetLocation(),hold.battle)<1400 then s.defeatAt=now end
    break
   end
  end
 end
 return s
end
function X.Unsafe(b,p)
 local s=X.Update(b);if not s or DotaTime()<600 or not p then return false end
 local fort=GetAncient(b:GetTeam());local here=b:GetLocation()
 if V(fort)and D(p,fort:GetLocation())<1900 then return false end -- Necessary base defence is never suppressed.
 local friends=0
 for _,a in ipairs(s.ready)do if D(a:GetLocation(),p)<1100 then friends=friends+1 end end
 local enemies,ids=0,{}
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if V(e)and e:CanBeSeen()and not e:IsIllusion()and D(e:GetLocation(),p)<1300 then
   local id=e:GetPlayerID();if not ids[id]then ids[id]=true;enemies=enemies+1 end
  end
 end
 local recent=0
 for _,loss in ipairs(s.losses)do if D(loss.loc,p)<1600 then recent=recent+1 end end
 local enemyFort=GetAncient(GetOpposingTeam())
 local deep=V(fort)and V(enemyFort)and D(p,enemyFort:GetLocation())+1000<D(p,fort:GetLocation())
 local losses=0;local lost={}
 for _,loss in ipairs(s.losses)do if not lost[loss.id]then losses=losses+1;lost[loss.id]=true end end
 -- A fresh team defeat blocks only an unsupported offensive commitment on the
 -- enemy side. Own-base defence, ordinary home-side farming and retreat stay free.
 local remoteLoss=deep and friends<=2 and s.dead>=2 and s.enemyAlive>=4 and(losses>=2 or s.defeatAt~=nil)
 if remoteLoss then return true end
 return friends<=2 and s.dead>=3 and s.enemyAlive>=3 and (enemies>=2 or recent>=2)
  or friends<=1 and s.dead>=2 and recent>=2 and enemies>=2
  -- A fresh local loss plus a visible1v3 is unsafe even if a distant human/ally is alive.
  or friends<=1 and s.dead>=1 and recent>=1 and enemies>=friends+2 and enemies>=3
end
local function Exit(b,s,failed)
 local here=b:GetLocation();local fort=GetAncient(b:GetTeam());if not V(fort)then return nil end
 local anchor=fort:GetLocation();local cost=D(here,anchor)
 for _,a in ipairs(s.ready or{})do if a~=b and D(a:GetLocation(),fort:GetLocation())<D(here,fort:GetLocation())then
  local d=D(here,a:GetLocation());if d<cost then anchor,cost=a:GetLocation(),d end
 end end
 local dx,dy=anchor.x-here.x,anchor.y-here.y;local length=math.max(1,D(here,anchor))
 local threats={};for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do if V(e)and e:CanBeSeen()and not e:IsIllusion()then threats[#threats+1]=e end end
 local best,score
 local function Pick(p)
  for _,old in ipairs(failed or{})do if D(p,old.point)<200 then return end end
  if Safe(b,p)then
   local risk=0
   for _,e in ipairs(threats)do local d=D(p,e:GetLocation());risk=risk+math.max(0,850-d)*2 end
   local value=D(p,anchor)*.2+risk
   if not score or value<score then best,score=p,value end
  end
 end
 for _,step in ipairs({420,280})do for _,angle in ipairs({0,.4,-.4,.8,-.8,1.2,-1.2,1.6,-1.6,2.1,-2.1,math.pi})do Pick(Vector(here.x+(dx*math.cos(angle)-dy*math.sin(angle))/length*step,here.y+(dx*math.sin(angle)+dy*math.cos(angle))/length*step,here.z))end end
 if not best then for _,p in ipairs(require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').FallbackPoints(b,420))do Pick(p)end end
 return best
end
-- Keep one verified local waypoint until reached, unsafe or expired. Replanning
-- every callback can alternate both sides of a ramp and prevent native pathing.
local function Goal(b,s,battle,field)
 field=field or '_battleExit';local hold=b[field];local now=DotaTime();local here=b:GetLocation()
 local routeKey=field..'Route';local route=b[routeKey]
 if not route or now<(route.at or now)or D(here,route.from)>500 then route={at=now,from=here,failed={}};b[routeKey]=route end
 route.at=now
 for i=#route.failed,1,-1 do if now>=route.failed[i].untilTime then table.remove(route.failed,i)end end
 if hold and now<hold.untilTime and D(here,hold.goal)>70 and Safe(b,hold.goal)then
  -- Only continuous actual foot-order callbacks count. A cast/queue gap or a
  -- useful detour resets the sample; this owner retains its fixed waypoint.
  if not hold.checked or now<hold.checked or now-hold.checked>.75
   or not hold.progressPoint or D(here,hold.progressPoint)>70
   or D(here,hold.goal)<(hold.bestDistance or math.huge)-35 then
   hold.progressAt=now;hold.progressPoint=here;hold.bestDistance=D(here,hold.goal)
  end
  hold.checked=now
  if now-(hold.progressAt or now)<1.5 then return hold.goal end
  route.failed[#route.failed+1]={point=hold.goal,untilTime=now+8}
  if #route.failed>6 then table.remove(route.failed,1)end
  if now>=(b._battleRouteLog or -1)then b._battleRouteLog=now+1.5
   print('[BATTLE_SAFETY] t='..now..' pid='..b:GetPlayerID()..' phase=stalled_waypoint_replan failed='..#route.failed..' sameEscapeOwner=true')end
 end
 local q=Exit(b,s,route.failed)
 -- Exhausting short alternatives must not release an unsafe original chase.
 -- Retain a verified escape direction and let ordinary defensive spells/TP run.
 if not q and #route.failed>0 then route.failed={};q=Exit(b,s)end
 if not q then return nil end
 b[field]={goal=q,battle=hold and now<hold.untilTime and hold.battle or battle,untilTime=now+3,
  checked=now,progressAt=now,progressPoint=here,bestDistance=D(here,q)}
 return q
end
function X.OrderGoal(b,action,target)
 if not Free(b)or b._battleOwnOrder or b:NumQueuedActions()>0 then return nil end
 local foot=action:find('Move',1,true)or action:find('Attack',1,true)
 if not foot then return nil end
 local s=X.Update(b);if not s then return nil end
 local hold=b._battleExit
 if hold and DotaTime()<hold.untilTime and s.dead>=2 and b:WasRecentlyDamagedByAnyHero(2) then
  return Goal(b,s,hold.battle)
 end
 local p=target and target.x and target or target and not target:IsNull()and target:GetLocation()
 if not p then return nil end
 if target and not target.x and (target:GetTeam()==b:GetTeam()or not target:IsHero()and not target:IsBuilding())then return nil end
 if not X.Unsafe(b,p)and not(hold and DotaTime()<hold.untilTime and D(p,hold.battle)<1400 and s.dead>=1)then return nil end
 local q=Goal(b,s,p);if not q then return nil end
 if DotaTime()>=(b._battleLog or -1)then b._battleLog=DotaTime()+3;print('[BATTLE_SAFETY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=lost_fight_exit dead='..s.dead)end
 return q
end
-- Shared local exit state, also read by task and offensive displacement entries.
function X.Exiting(b)
 if not b or b~=GetBot()or not V(b)then return false end
 local s=X.Update(b);if not s then return false end
 local hold=b._battleExit;local friends=0
 for _,a in ipairs(s.ready or{})do if D(a:GetLocation(),b:GetLocation())<1100 then friends=friends+1 end end
 if friends>=3 or s.dead<1 then b._battleExit=nil;b._battleExitRoute=nil;return false end
 return X.Unsafe(b,b:GetLocation())or hold and DotaTime()<hold.untilTime and s.dead>=1 or false
end
local closers={item_harpoon=true,item_blink=true,item_overwhelming_blink=true,item_swift_blink=true,item_arcane_blink=true,
 phantom_assassin_phantom_strike=true,antimage_blink=true,queenofpain_blink=true,item_abyssal_blade=true,
 slark_pounce=true,ursa_earthshock=true,faceless_void_time_walk=true,morphling_waveform=true,void_spirit_astral_step=true,
 storm_spirit_ball_lightning=true,earth_spirit_rolling_boulder=true,magnataur_skewer=true,sandking_burrowstrike=true}
function X.BlockCommitment(b,a,target)
 local owner=GetBot()
 if not a or not b or not owner or not V(b)or b:IsChanneling()or(b~=owner and(b:GetPlayerID()~=owner:GetPlayerID()or b:GetTeam()~=owner:GetTeam()))then return false end
 local name=a:GetName();if name~='ability_capture'and not closers[name]then return false end
 if not X.Exiting(owner)then return false end
 local blocked=name=='ability_capture'or name=='item_harpoon'
 if not blocked and target and(type(target)=='table'or type(target)=='userdata')then
  local p=target.x and target or target.GetLocation and target:GetLocation()
  if p then
   local home=GetAncient(b:GetTeam());blocked=X.Unsafe(owner,p)and V(home)and D(p,home:GetLocation())>D(b:GetLocation(),home:GetLocation())+80
  end
 elseif name=='ursa_earthshock'then
  -- This no-target closer follows the caster's facing. Read the currently
  -- owned spell: copied/stolen instances receive the same lost-fight guard.
  local hop=a:GetSpecialValueFloat('hop_distance')
  if type(hop)=='number'and hop>0 and hop<2000 then
   local angle=b:GetFacing()*math.pi/180;local here=b:GetLocation()
   local p=Vector(here.x+math.cos(angle)*hop,here.y+math.sin(angle)*hop,here.z)
   local home=GetAncient(b:GetTeam())
   blocked=V(home)and D(p,home:GetLocation())>D(here,home:GetLocation())+80 and X.Unsafe(owner,p)
  end
 elseif name=='slark_pounce'then
  local angle=b:GetFacing()*math.pi/180;local here=b:GetLocation();local p=Vector(here.x+math.cos(angle)*700,here.y+math.sin(angle)*700,here.z)
  local home=GetAncient(b:GetTeam());blocked=V(home)and D(p,home:GetLocation())>D(here,home:GetLocation())+80 and X.Unsafe(owner,p)
 end
 if blocked and DotaTime()>=(b._battleCommitLog or -1)then b._battleCommitLog=DotaTime()+3;print('[BATTLE_SAFETY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=exit_blocks_commitment spell='..name)end
 return blocked or false
end
-- A controlled real clone reads its owner's exit episode, but uses its own
-- position and route. Unrelated units and useful defensive spells are untouched.
function X.ControlledGoal(b,action,target)
 local owner=GetBot()
 if not owner or b==owner or not V(b)or not b:IsHero()or b:IsIllusion()or b:GetPlayerID()~=owner:GetPlayerID()or b:GetTeam()~=owner:GetTeam()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsRooted()or b:IsHexed()
  or not(action:find('Move',1,true)or action:find('Attack',1,true))or not X.Exiting(owner)then return nil end
 local kind=type(target);local p=(kind=='table'or kind=='userdata')and(target.x and target or target.GetLocation and target:GetLocation())
 if not p then return nil end
 local hold=owner._battleExit
 if not X.Unsafe(owner,p)and not(hold and DotaTime()<hold.untilTime and D(p,hold.battle)<1400)then return nil end
 return Goal(b,X.Update(owner),p,'_battleControlledExit')
end
-- Prevent an unstarted teleport from adding another isolated body to a lost fight.
function X.BlockArrival(b,a,point)
 if not Free(b)or not a or not point then return false end
 local name=a:GetName()
 if name~='item_tpscroll'and name~='item_travel_boots'and name~='item_travel_boots_2'
  and name~='furion_teleportation'and name~='wisp_relocate'and name~='abyssal_underlord_dark_portal'then return false end
 local loc=point.x and point or not point:IsNull()and point:GetLocation()
 if not loc or not X.Unsafe(b,loc)then return false end
 if DotaTime()>=(b._battleArrivalLog or -1)then b._battleArrivalLog=DotaTime()+3;print('[BATTLE_SAFETY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=lost_fight_arrival_cancel')end
 return true
end
function X.Try(b)
 if not Free(b)or b:NumQueuedActions()>0 or DotaTime()<(b._ohaAbilityOrderAt or -999)+.3 then return false end
 local t=b:GetAttackTarget();local hold=b._battleExit
 if X.Exiting(b)and X.Unsafe(b,b:GetLocation())then
  local state=X.Update(b);local q=Goal(b,state,b:GetLocation())
  if q then
   if DotaTime()>=(b._battleLog or -1)then
    b._battleLog=DotaTime()+3
    print('[BATTLE_SAFETY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=proactive_exit dead='..state.dead)
   end
   b._battleOwnOrder=true;b:Action_MoveToLocation(q);b._battleOwnOrder=nil;return true
  end
 end
 if (not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam())and hold and DotaTime()<hold.untilTime then
  local s=X.Update(b);if s and s.dead>=2 and b:WasRecentlyDamagedByAnyHero(2)then
   local q=Goal(b,s,hold.battle);if q then b._battleOwnOrder=true;b:Action_MoveToLocation(q);b._battleOwnOrder=nil;return true end
  end
 end
 if not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam()then return false end
 local q=X.OrderGoal(b,'Action_AttackUnit',t);if not q then return false end
 b._battleOwnOrder=true;b:Action_MoveToLocation(q);b._battleOwnOrder=nil;return true
end
function X.RoshanSpacing(b,Fu)
 if not Free(b)or b:NumQueuedActions()>0 or not Fu.IsDoingRoshan(b)or Fu.GetPosition(b)<4
  or b:GetAttackRange()<400 or DotaTime()<(b._roshanSpaceNext or -1)then return false end
 local enemies=b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{};local threat
 for _,e in ipairs(enemies)do if V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)then threat=e;break end end
 if not threat then return false end
 local crowded=0;for _,a in ipairs(b:GetNearbyHeroes(350,false,BOT_MODE_NONE)or{})do if a~=b and Body(a)then crowded=crowded+1 end end
 if crowded<2 then return false end
 local here=b:GetLocation();local p=threat:GetLocation();local dx,dy=here.x-p.x,here.y-p.y;local length=math.max(1,D(here,p));local sign=b:GetPlayerID()%2==0 and 1 or -1
 local q=Vector(here.x+dx/length*230-dy/length*sign*160,here.y+dy/length*230+dx/length*sign*160,here.z)
 if not Safe(b,q)then return false end
 b._roshanSpaceNext=DotaTime()+3;b._battleOwnOrder=true;b:Action_MoveToLocation(q);b._battleOwnOrder=nil
 print('[BATTLE_SAFETY] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=roshan_rear_spacing');return true
end

do local raw=X.Update;X.Update=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._battle_safetyErrorNext or -1)then b._battle_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=battle_safety function=Update error='..tostring(value))end
 return nil
end end
do local raw=X.Unsafe;X.Unsafe=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._battle_safetyErrorNext or -1)then b._battle_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=battle_safety function=Unsafe error='..tostring(value))end
 return false
end end
do local raw=X.OrderGoal;X.OrderGoal=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._battle_safetyErrorNext or -1)then b._battle_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=battle_safety function=OrderGoal error='..tostring(value))end
 return nil
end end
do local raw=X.Try;X.Try=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._battle_safetyErrorNext or -1)then b._battle_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=battle_safety function=Try error='..tostring(value))end
 return false
end end
do local raw=X.RoshanSpacing;X.RoshanSpacing=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._battle_safetyErrorNext or -1)then b._battle_safetyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=battle_safety function=RoshanSpacing error='..tostring(value))end
 return false
end end
return X
