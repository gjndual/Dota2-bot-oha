-- Local Smoke Screen geometry and target value, shared by real, copied and stolen kits.
-- This chooser never issues movement, creates a task or changes macro timing.
local X={}
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
function X.Profile(a)
 local radius=a:GetSpecialValueInt('radius')
 local aoe=a:GetAOERadius()
 if aoe and aoe>0 then radius=math.max(radius,aoe)end
 local range=a:GetCastRange() -- shared native wrapper already includes active range items
 if radius<=24 or range<=0 then return nil end
 return {radius=radius,range=range,delay=a:GetCastPoint()+.15}
end
function X.Choose(b,a,Fu,target,enemies,allies)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()then return nil end
 local profile=X.Profile(a);if not profile then return nil end
 local retreat=Fu.IsRetreating(b);local engage=Fu.IsGoingOnSomeone(b);local fight=Fu.IsInTeamFight(b,1200)
 local here=b:GetLocation();local radius=profile.radius-24;local range=math.max(0,profile.range-8)
 local eligible={}
 for _,u in ipairs(enemies or{})do
  if Fu.IsValidHero(u)and u:CanBeSeen()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
   and Fu.CanCastOnNonMagicImmune(u)and not u:HasModifier('modifier_riki_smoke_screen')then
   local point=Fu.GetCorrectLoc(u,profile.delay)
   if point and D(here,point)<=range+radius then
    local channel=u:IsChanneling()and not u:HasModifier('modifier_teleporting')
    local chasing=retreat and(u:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(u,3)or Fu.IsChasingTarget(u,b))
    local value=0
    if channel then value=value+100 end
    if engage or fight then
     value=value+2
     if u==target then value=value+3 end
     local active=u:GetCurrentActiveAbility()
     if active and not active:IsNull()and not u:IsSilenced()then value=value+6 end
     if not u:IsSilenced()and u:GetPrimaryAttribute()==ATTRIBUTE_INTELLECT then value=value+1 end
     for _,ally in ipairs(allies or{})do
      if ally~=b and Fu.IsValidHero(ally)and GetUnitToUnitDistance(ally,u)<1100
       and(ally:GetAttackTarget()==u or Fu.IsGoingOnSomeone(ally)and ally:GetTarget()==u)then value=value+3 end
     end
    end
    if chasing then value=value+8 end
    if channel or chasing or(engage and u==target)or fight then
     eligible[#eligible+1]={unit=u,point=point,future=Fu.GetCorrectLoc(u,profile.delay+.5),value=value,reason=channel and 'interrupt' or chasing and 'retreat_corridor' or 'team_damage'}
    end
   end
  end
 end
 if #eligible==0 then return nil end
 local centres={}
 for i,e in ipairs(eligible)do
  centres[#centres+1]=e.point
  -- Bias toward the next short step, while still requiring coverage at cast time.
  if not e.unit:IsChanneling()then centres[#centres+1]=Fu.GetCorrectLoc(e.unit,profile.delay+.5)end
  for j=1,i-1 do
   local p=eligible[j].point
   if D(e.point,p)<=2*radius then centres[#centres+1]=Vector((e.point.x+p.x)/2,(e.point.y+p.y)/2,e.point.z)end
  end
 end
 local best,bestValue,bestReason,bestDistance
 for _,point in ipairs(centres)do
  if point then
   local distance=D(here,point)
   local centre=point
   if distance>range then centre=Vector(here.x+(point.x-here.x)*range/distance,here.y+(point.y-here.y)*range/distance,here.z)end
   local value,reason,count=0,nil,0
   for _,e in ipairs(eligible)do
    if D(centre,e.point)<=radius then
     value=value+e.value;count=count+1
     if e.future then value=value+e.value*.2*math.max(0,1-D(centre,e.future)/radius)end
     if not reason or e.reason=='interrupt'or e.reason=='retreat_corridor'and reason~='interrupt'then reason=e.reason end
    end
   end
   -- Require real value: an engaged target, nearby committed damage, a useful
   -- multi-target field, a channel interrupt or an observed pursuing enemy.
   if value>=4 and(value>(bestValue or 0)or value==bestValue and D(here,centre)<bestDistance)then
    best,bestValue,bestReason,bestDistance=centre,value,reason,D(here,centre)
   end
  end
 end
 return best,bestReason,profile,bestValue
end
return X
