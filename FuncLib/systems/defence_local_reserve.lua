-- Passive extra-lane reservations for heroes already inside their own base.

-- Reuses the selected defence return/clear executor; never issues an action or TP.

local X={revision=4}

local function V(u)return u and not u:IsNull()and u:IsAlive()end

local function D(a,b)if not a or not b then return math.huge end;local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end

local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end

local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()

 and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end

local function IdleOwner(a,now)

 local m=a._motionState;local l=a._r11Linear

 return a._guardTravel or a._motionOwn or a._spellOwnOrder

  or a:HasModifier('modifier_teleporting')or now<(a._combatTPUntil or-1)or now<(a._defendTPPending or-1)

  or now<(a._hazardExitUntil or-1)or m and m.exit and now<(m.holdUntil or-1)

  or l and l.goal and now<(l.untilTime or-1)

end

function X.Decide(previous,primary,roster,enemies,buildings,damageAt,now,available,inside)

 local plans,ended={},{}

 local function Finish()

  for id,p in pairs(previous or{})do if plans[id]~=p then ended[#ended+1]={id=id,plan=p}end end

  return plans,ended

 end

 if not primary or primary.done or primary.isAncient or primary.presenceOnly or not V(primary.building)or not primary.members

  or now-(primary.lastHit or-999)>=4 then return Finish()end

 local team=primary.building:GetTeam();local groups={};local heroes={}

 for _,e in ipairs(enemies or{})do if V(e)and e:CanBeSeen()and e:GetTeam()~=team and e:IsHero()then heroes[#heroes+1]=e end end

 for _,v in ipairs(buildings or{})do

  local u=v.u;local name=V(u)and(u:GetUnitName()or'')or'';local hit=(damageAt or{})[u]

  if V(u)and u:GetTeam()==team and v.lane~=primary.lane and HP(u)>0

   and(name:find('tower3',1,true)or name:find('rax',1,true))and hit and now-hit<4 then

   local group={building=u,lane=v.lane,lastHit=hit,units={}};local safe=true

   for _,h in ipairs(heroes)do if D(h:GetLocation(),u:GetLocation())<2000 then safe=false;break end end

   if safe then

    local seen={}

    for _,e in ipairs(enemies or{})do

     if V(e)and not seen[e]and e:CanBeSeen()and e:GetTeam()~=team and not e:IsHero()and not e:IsBuilding()

      and not e:IsIllusion()and not e:IsInvulnerable()and not(e.IsAttackImmune and e:IsAttackImmune())

      and e:GetAttackTarget()==u and D(e:GetLocation(),u:GetLocation())<=1100 then

      seen[e]=true;group.units[#group.units+1]=e

     end

    end

    if #group.units>=1 and #group.units<=8 then groups[#groups+1]=group end

   end

  end

 end

 table.sort(groups,function(a,b)if a.lastHit~=b.lastHit then return a.lastHit>b.lastHit end;if a.lane~=b.lane then return a.lane<b.lane end;return a.building:GetUnitName()<b.building:GetUnitName()end)

 local claimedLane={}

 for _,g in ipairs(groups)do if not claimedLane[g.lane]then

  local chosen,cost

  for _,a in ipairs(roster or{})do

   local id=Body(a)and a:GetPlayerID()

   if id and a:GetTeam()==team and not primary.members[id]and not plans[id]

    and HP(a)>=.6 and a:GetLevel()>=6 and not a:IsInvulnerable()and not a:IsStunned()and not a:IsHexed()and not a:IsRooted()and not a:IsDisarmed()

    and not a:IsChanneling()and not a:IsUsingAbility()and not a:IsCastingAbility()and (a:GetPlayerID()~=GetBot():GetPlayerID()or GetBot():NumQueuedActions()==0)

    and not IdleOwner(a,now)and inside(team,a:GetLocation(),450)

    and available(a,primary)and not require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(a,'defence')then

    local distance=D(a:GetLocation(),g.building:GetLocation());local safe=distance<=4000

    for _,h in ipairs(heroes)do if D(a:GetLocation(),h:GetLocation())<1600 then safe=false;break end end

    if safe then

     local old=(previous or{})[id];local retained=old and old.building==g.building and not old.done;local score=retained and -10000+distance or distance

     if not cost or score<cost or score==cost and id<chosen:GetPlayerID()then chosen,cost=a,score end

    end

   end

  end

  if chosen then

   local id=chosen:GetPlayerID();local old=(previous or{})[id]

   local p=old and not old.done and old.building==g.building and old or{members={[id]=1},clearClaims={},firstHit=g.lastHit,damageStarted=g.lastHit}

   p.building=g.building;p.lane=g.lane;p.lastHit=g.lastHit;p.attacker=g.units[1];p.attackers=0;p.isAncient=false;p.presenceOnly=false;p.localOnly=true;p.localReserve=true;p.done=false;p.lastThreat=now

   plans[id]=p;claimedLane[g.lane]=true

  end

 end end

 return Finish()

end

return X

