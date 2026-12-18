-- Reassign one reservation to a safe resident: nearer than a distant actor, or healthier than a weakened actor.
-- No new recall, teleport, movement, attack executor or defence deadline.
local X={revision=6}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)if not a or not b then return math.huge end;local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Escaping(a,now)
 local m=a._motionState;local l=a._r11Linear
 return a._motionOwn or a._spellOwnOrder or now<(a._hazardExitUntil or-1)or now<(a._combatTPUntil or-1)
  or m and m.exit and now<(m.holdUntil or-1)or l and l.goal and now<(l.untilTime or-1)
end
function X.Choose(p,roster,enemies,buildings,damageAt,now,available)
 if not p or p.done or p.presenceOnly or p.isAncient or not V(p.building)or now-p.lastHit>=4
  or HP(p.building)<.4 or now-(p.localReliefAt or-999)<2 or not V(p.attacker)or p.attacker:IsHero()then return nil end
 local name=p.building:GetUnitName()or''
 local tier4=name:find('tower4',1,true)~=nil
 if not(tier4 or name:find('tower3',1,true)or name:find('rax',1,true))then return nil end
 local old,count;count=0
 for id in pairs(p.members or{})do old=id;count=count+1 end
 if count~=1 then return nil end
 local previous
 for _,a in ipairs(roster or{})do if V(a)and a:GetPlayerID()==old then previous=a;break end end
 local weakened=previous and HP(previous)<.55
 local distant=previous and D(previous:GetLocation(),p.building:GetLocation())>2500
 if not previous or not(distant or weakened)or previous._guardTravel
  or previous:HasModifier('modifier_teleporting')or previous:IsChanneling()or previous:IsUsingAbility()or previous:IsCastingAbility()
  or previous==GetBot()and previous:NumQueuedActions()>0 then return nil end
 for _,v in ipairs(buildings or{})do
  local hit=(damageAt or{})[v.u]
  if V(v.u)and v.lane~=p.lane and hit and now-hit<4 then return nil end
 end
 local threats,heroes=0,{}
 for _,e in ipairs(enemies or{})do if V(e)and e:CanBeSeen()and e:GetTeam()~=p.building:GetTeam()then
  if e:IsHero()then
   heroes[#heroes+1]=e
   if D(e:GetLocation(),p.building:GetLocation())<1800 then return nil end
  elseif not e:IsBuilding()and not e:IsIllusion()and e:GetAttackTarget()==p.building
   and D(e:GetLocation(),p.building:GetLocation())<=1100 then threats=threats+1 end
 end end
 if threats<1 or threats>8 then return nil end
 local best,score
 for _,a in ipairs(roster or{})do
  if V(a)and a:IsHero()and not a:IsIllusion()and a:GetTeam()==p.building:GetTeam()
   and not p.members[a:GetPlayerID()]and HP(a)>=(weakened and .7 or .6)and not a:IsInvulnerable()
   and not a:HasModifier('modifier_arc_warden_tempest_double')and not a:HasModifier('modifier_meepo_divided_we_stand')
   and not a:IsChanneling()and not a:IsUsingAbility()and not a:IsCastingAbility()and not a:IsStunned()and not a:IsHexed()and not a:IsRooted()
   and (a:GetPlayerID()~=GetBot():GetPlayerID()or GetBot():NumQueuedActions()==0) and not Escaping(a,now)and available(a,p)
   and not require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(a,'defence')
   and require(GetScriptDirectory()..'/FuncLib/systems/base_region').Inside(a:GetTeam(),a:GetLocation(),450)then
   local distance=D(a:GetLocation(),p.building:GetLocation());local safe=distance<=(weakened and 4000 or 1000)
   -- A safe resident behind the T4 can replace the same distant reservation.
   -- Arrival, not a 1000-unit ring, decides this one isolated-creep relief.
   -- No added defender or new deadline; all hero/urgent-owner gates remain.
   if tier4 and distant and not weakened and distance<=2400 and a.GetCurrentMovementSpeed then
    local speed=a:GetCurrentMovementSpeed()
    if type(speed)=='number'and speed>=200 and math.max(0,distance-400)/speed<=6 then safe=true end
   end
   -- T3 and barracks need the same arrival-based handoff as a T4.
   -- Stay inside the original base and transfer one reservation only when
   -- this healthy resident can arrive within 8s and beats the walker by 3s.
   -- A travel margin keeps this from treating straight-line distance as a path.
   if not tier4 and distant and not weakened and distance<=3000
    and a.GetCurrentMovementSpeed and previous.GetCurrentMovementSpeed then
    local speed,oldSpeed=a:GetCurrentMovementSpeed(),previous:GetCurrentMovementSpeed()
    if type(speed)=='number'and speed>=200 and type(oldSpeed)=='number'and oldSpeed>=200 then
     local eta=1.25*math.max(0,distance-400)/speed
     local oldETA=math.max(0,D(previous:GetLocation(),p.building:GetLocation())-400)/oldSpeed
     if eta<=8 and oldETA-eta>=3 then safe=true end
    end
   end
   for _,e in ipairs(heroes)do if D(a:GetLocation(),e:GetLocation())<1600 then safe=false;break end end
   if safe and(not score or distance<score or distance==score and a:GetPlayerID()<best:GetPlayerID())then best,score=a,distance end
  end
 end
 if best then return{from=old,to=best:GetPlayerID(),distance=score,reason=weakened and 'weakened_primary'or'distant_primary'}end
end
return X
