-- Only releases a redundant local movement fence, never recalls or moves a hero.
local X={revision=2}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')end
function X.Allow(b,p,buildings,damageAt,allies,enemies,fort,now)
 if not Body(b)or not V(fort)or not p or p.done or p.presenceOnly or p.isAncient
  or not V(p.building)or not p.members or p.members[b:GetPlayerID()]or now-p.lastHit>12
  or p.building:GetHealth()/math.max(1,p.building:GetMaxHealth())<.4 then return false end
 local creepSource=p.attacker and not p.attacker:IsNull()and not p.attacker:IsHero()
 -- Four seconds is the existing active-pressure horizon. Only a known
 -- nonhero wave gets this quiet handoff; hero/unknown pressure keeps12s.
 local activeHorizon=creepSource and 4 or 12
 local lanes={};local tracked=false
 for _,v in ipairs(buildings or{})do
  if V(v.u)then
  local n=v.u:GetUnitName()or'';local hit=(damageAt or{})[v.u]
  if v.u==p.building then tracked=true end
  if hit and now-hit<activeHorizon then
   if v.u==fort or n:find('tower4',1,true)then return false end
   if v.lane~=p.lane then return false end;lanes[v.lane]=true
  end
  end
 end
 if not tracked then return false end
 local count,units,seen=0,0,{};local nonHeroOnly=true;local actualCreepPressure=false
 for _,e in ipairs(enemies or{})do
  if V(e)and e:GetTeam()~=b:GetTeam()and e:CanBeSeen()and D(e:GetLocation(),fort:GetLocation())<4200 then
   local nearest,dist;local target=e:GetAttackTarget()
   for _,v in ipairs(buildings or{})do if V(v.u)then
    if target==v.u then nearest=v;dist=0;break end
    local d=D(e:GetLocation(),v.u:GetLocation());if not dist or d<dist then nearest,dist=v,d end
   end end
   if nearest and dist<1500 and(not creepSource or e:IsHero()or target and not target:IsNull()and target:IsBuilding()and target:GetTeam()==b:GetTeam())then
    if nearest.u==fort or(nearest.u:GetUnitName()or''):find('tower4',1,true)or nearest.lane~=p.lane then return false end
    units=units+1
    if e:IsHero()then nonHeroOnly=false
    elseif target==p.building then actualCreepPressure=true end
    if Body(e)and not seen[e:GetPlayerID()]then seen[e:GetPlayerID()]=true;count=count+1 end
   end
  end
 end
 -- Unassigned respawned heroes must not be pinned at the fountain by a
 -- small visible creep wave while an elected healthy defender is already there.
 -- Hidden/illusion heroes, another front and an endangered structure do not qualify.
 local creepOnly=count==0 and units>0 and units<=8 and nonHeroOnly and actualCreepPressure
 local quietCleared=creepSource and now-p.lastHit>=4 and count==0 and units==0
 local singleHero=now>=600 and count==1 and units<=8
 if not creepOnly and not singleHero and not quietCleared then return false end
 local arrived,ids=0,{}
 for _,a in ipairs(allies or{})do
  local id=Body(a)and a:GetPlayerID()
  if id and a:GetTeam()==b:GetTeam()and p.members[id]and not ids[id]
   and not a:IsInvulnerable()and not a:IsStunned()and not a:IsHexed()and not a:IsChanneling()
   and not a:HasModifier('modifier_teleporting')and a:GetHealth()/math.max(1,a:GetMaxHealth())>=.6
   and D(a:GetLocation(),p.building:GetLocation())<1400 then ids[id]=true;arrived=arrived+1 end
 end
 return arrived>=((creepOnly or quietCleared)and 1 or 2)
end
return X
