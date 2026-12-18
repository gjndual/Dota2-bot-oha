-- Decisions for native Mirana capabilities. No team-task or macro scheduling.
local X={}
local Safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion')
local Fountain=require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety')
local Chain=require(GetScriptDirectory()..'/FuncLib/systems/control_chain')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Point(p)return p and type(p.x)=='number'and type(p.y)=='number'end
local function D(a,b)if not Point(a)or not Point(b)then return math.huge end;local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Ready(b,a)
 return V(b)and Point(b:GetLocation())and a and not a:IsNull()and not a:IsHidden()and a:IsFullyCastable()
  and not(b:IsRooted()and bit.band(a:GetBehavior(),524288)~=0)
end
local function Real(b,u,Fu)
 return Fu.IsValidHero(u)and Point(u:GetLocation())and u:CanBeSeen()and u:GetTeam()~=b:GetTeam()
  and not u:IsInvulnerable()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
end
local function Held(u)
 local remaining=Chain.Remaining(u)
 for _,name in ipairs({'modifier_rooted','modifier_mirana_arrow_stun'})do
  local i=u:GetModifierByName(name)
  if i and i>=0 then remaining=math.max(remaining,u:GetModifierRemainingDuration(i))end
 end
 return remaining
end
local function Future(u,t,Fu)
 if Held(u)>=t then return u:GetLocation()end
 return Fu.GetCorrectLoc(u,t)or u:GetLocation()
end
function X.ArrowProfile(a)
 local range,speed,width=a:GetSpecialValueInt('arrow_range'),a:GetSpecialValueInt('arrow_speed'),a:GetSpecialValueInt('arrow_width')
 if range<=0 or speed<=0 or width<=0 then return nil end
 return {range=range,speed=speed,width=width,delay=a:GetCastPoint()+.1}
end
local function CollisionUnits(b,range)
 local s=b._miranaCollision;local now=DotaTime()
 if s and now>=s.at and now-s.at<.12 then return s.units end
 local out,seen={},{}
 for _,kind in ipairs({UNIT_LIST_ENEMIES,UNIT_LIST_NEUTRAL_CREEPS})do
  for _,u in ipairs(GetUnitList(kind)or{})do
   if V(u)and u:CanBeSeen()and not u:IsBuilding()and not u:IsInvulnerable()and not seen[u]
    and D(b:GetLocation(),u:GetLocation())<=range+200 then
    local name=u:GetUnitName()
    if not(name:find('thinker',1,true)or name:find('courier',1,true)or name:find('ward',1,true)and not name:find('npc_dota_hero_',1,true)
     or name:find('outpost',1,true)or name:find('watch_tower',1,true)or name:find('portal',1,true))then
     seen[u]=true;out[#out+1]=u
    end
   end
  end
 end
 b._miranaCollision={at=now,units=out};return out
end
function X.ArrowBlocker(b,a,target,point,Fu,units)
 local p=X.ArrowProfile(a);if not p or not point then return target end
 if a:GetSpecialValueInt('pierce_units')>0 then return nil end
 local start=b and b:GetLocation();if not Point(start)or not Point(point)then return target end;local dx,dy=point.x-start.x,point.y-start.y;local length=math.sqrt(dx*dx+dy*dy)
 if length<1 then return target end
 dx,dy=dx/length,dy/length
 local targetFront=length-p.width-(target and target.GetBoundingRadius and target:GetBoundingRadius()or 24)
 local first,firstAt
 for _,u in ipairs(units or CollisionUnits(b,p.range))do
  if u~=target and V(u)and u:CanBeSeen()then
   local q=u:GetLocation();if not Point(q)then return target end;local along=(q.x-start.x)*dx+(q.y-start.y)*dy
   for _=1,2 do
    local arrival=p.delay+math.max(0,along)/p.speed
    -- A low movement-stability score must not shrink a moving blocker's path:
    -- a creep can still cross the projectile before its intended target.
    q=Held(u)>=arrival and u:GetLocation()or u:GetExtrapolatedLocation(arrival)
    q=q or Future(u,arrival,Fu)
    if not Point(q)then return target end
    along=(q.x-start.x)*dx+(q.y-start.y)*dy
   end
   local across=math.abs((q.x-start.x)*dy-(q.y-start.y)*dx)
   local hull=u.GetBoundingRadius and u:GetBoundingRadius()or 24
   local radius=p.width+hull+12
   if across<=radius and along>=0 then
    local enter=along-math.sqrt(math.max(0,radius*radius-across*across))
    if enter<targetFront and(not firstAt or enter<firstAt)then first,firstAt=u,enter end
   end
  end
 end
 return first,firstAt
end
function X.Arrow(b,a,Fu,target,enemies)
 if not Ready(b,a)then return nil end
 local p=X.ArrowProfile(a);if not p then return nil end
 local best,bestScore,reason;local units
 for _,u in ipairs(enemies or GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Real(b,u,Fu)and Fu.CanCastOnNonMagicImmune(u)then
   local distance=D(b:GetLocation(),u:GetLocation())
   if distance>=100 and distance<=p.range then
    local eta=p.delay+distance/p.speed
    local remaining=Held(u);local channel=u:IsChanneling()
    local retreat=Fu.IsRetreating(b)and(u:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(u,3)or Fu.IsChasingTarget(u,b))
    local engage=Fu.IsGoingOnSomeone(b)and u==target
    local confirmed=remaining>=eta-.08
    local wait=remaining>eta+.4 and not channel and HP(b)>.4 and HP(u)>.2
    local stable=u:GetMovementDirectionStability()>.85
    if not wait and(channel or confirmed or(retreat or engage)and stable and eta<=1.6)then
     local point
     if confirmed or channel then point=u:GetLocation()end
     if not point then
      point=Future(u,eta,Fu)
      for _=1,2 do if not Point(point)then break end;eta=p.delay+D(b:GetLocation(),point)/p.speed;point=Future(u,eta,Fu)end
     end
     if Point(point)and D(b:GetLocation(),point)<=p.range then
      units=units or CollisionUnits(b,p.range)
      if not X.ArrowBlocker(b,a,u,point,Fu,units)then
       local score=(channel and 100 or confirmed and 60 or retreat and 35 or 20)+(u==target and 5 or 0)-eta
       if not bestScore or score>bestScore then best,bestScore,reason=point,score,channel and 'interrupt'or confirmed and 'confirmed_control'or retreat and 'pursuer'or 'predicted_primary' end
      end
     end
    end
   end
  end
 end
 return best,reason
end
function X.LeapPoint(b,a)
 local distance=a:GetSpecialValueInt('leap_distance');if distance<=0 then return nil end
 local p=b:GetLocation();if not Point(p)then return nil end;local facing=b:GetFacing()*math.pi/180
 return Vector(p.x+math.cos(facing)*distance,p.y+math.sin(facing)*distance,p.z),distance
end
local function Landing(b,p)
 return Point(p)and not Fountain.Forbidden(b,p)and Safe.SafeLanding(b,p)
end
function X.Leap(b,a,Fu,target,enemies,allies)
 if not Ready(b,a)or require(GetScriptDirectory()..'/FuncLib/systems/escape_handoff').LeapInFlight(b)then return nil end
 local point,distance=X.LeapPoint(b,a);if not Landing(b,point)then return nil end
 local here=b:GetLocation();local threats={}
 for _,u in ipairs(enemies or b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do if Real(b,u,Fu)then threats[#threats+1]=u end end
 local retreat=Fu.IsRetreating(b)
 if retreat then
  local home=GetAncient(b:GetTeam());if not V(home)or D(here,home:GetLocation())-D(point,home:GetLocation())<180 then return nil end
  local nearest,after=10000,10000;local pursuing=false
  for _,u in ipairs(threats)do
   nearest=math.min(nearest,D(here,u:GetLocation()))
   local future=Future(u,.6,Fu);if not Point(future)then return nil end
   after=math.min(after,D(point,future))
   if u:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(u,3)or Fu.IsChasingTarget(u,b)then pursuing=true end
  end
  if nearest<800 and after>=nearest+220 and(pursuing or HP(b)<.4)then return point,'safe_retreat' end
 elseif Fu.IsGoingOnSomeone(b)and Real(b,target,Fu)and not target:IsAttackImmune()and HP(b)>.4
  and not b:HasModifier('modifier_mirana_leap_buff')then
  local future=Future(target,.6,Fu);local current=D(here,future)
  local enemyCount,allyCount=0,1
  for _,u in ipairs(threats)do if D(point,u:GetLocation())<900 then enemyCount=enemyCount+1 end end
  for _,u in ipairs(allies or{})do if u~=b and V(u)and D(point,u:GetLocation())<1000 then allyCount=allyCount+1 end end
  if current>=math.max(distance-30,b:GetAttackRange()+80)and current<=distance+b:GetAttackRange()+100
   and D(point,future)<current-250 and D(point,future)<=b:GetAttackRange()+100 and enemyCount<=allyCount then return point,'safe_attack' end
 elseif #threats==0 then
  if Fu.IsStuck(b)then return point,'safe_unstick' end
  if Fu.IsFarming(b)and b:GetLevel()>=12 and V(target)and Point(target:GetLocation())and not b:HasModifier('modifier_mirana_leap_buff')
   and D(here,target:GetLocation())>1080 and D(point,target:GetLocation())<D(here,target:GetLocation())-300 then return point,'safe_farm_travel' end
 end
 return nil
end
local revealed={'modifier_item_dustofappearance','modifier_bounty_hunter_track','modifier_slardar_amplify_damage','modifier_truesight'}
function X.Revealed(u)
 for _,name in ipairs(revealed)do if u:HasModifier(name)then return true end end
 return false
end
function X.Moonlight(b,a,Fu,allies)
 if not Ready(b,a)then return nil end
 local speed=a:GetSpecialValueInt('bonus_movement_speed')
 local damage=a:GetSpecialValueFloat('bonus_outgoing_damage_pct')
 local fighters,approach,save,selfFighting=0,0,nil,false
 for _,u in ipairs(allies or{})do
  if V(u)and not u:IsIllusion()and u:GetTeam()==b:GetTeam()and not u:HasModifier('modifier_mirana_moonlight_shadow')then
   local target=Fu.GetProperTarget(u)
   if Real(b,target,Fu)then
    local d=D(u:GetLocation(),target:GetLocation())
    if(u:GetAttackTarget()==target or Fu.IsGoingOnSomeone(u))and d<1200 then fighters=fighters+1;if u==b then selfFighting=true end end
    if Fu.IsGoingOnSomeone(u)and d>=1200 and d<=2800 then
     local buddies=0;for _,v in ipairs(allies)do if V(v)and D(u:GetLocation(),v:GetLocation())<1000 then buddies=buddies+1 end end
     if buddies>=2 then approach=approach+1 end
    end
   end
   if Fu.IsRetreating(u)and not u:IsStunned()and not u:IsRooted()then
    local threatened=false
    for _,enemy in ipairs(u:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
     if Real(b,enemy,Fu)and(u:WasRecentlyDamagedByHero(enemy,3)or enemy:GetAttackTarget()==u or Fu.IsChasingTarget(enemy,u))then threatened=true;break end
    end
    -- Detection removes the invisibility benefit; the native speed buff may still help.
    if threatened and(not X.Revealed(u)or speed>0)then save=u end
   end
  end
 end
 if save then return save,'retreat_speed_and_fade' end
 if selfFighting and fighters>=2 and damage>0 then return b,'caster_damage_in_teamfight' end
 if approach>0 then return b,'existing_team_approach' end
 return nil
end
return X
