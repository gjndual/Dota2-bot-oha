-- Shared Shackleshot evaluation for native, copied and stolen ability instances.
-- Pure targeting only: no movement, team task or channel ownership.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
function X.Angle(source,primary,anchor)
 local ax,ay=primary.x-source.x,primary.y-source.y
 local bx,by=anchor.x-primary.x,anchor.y-primary.y
 local aa,bb=ax*ax+ay*ay,bx*bx+by*by
 if aa<1 or bb<1 then return 180 end
 return math.deg(math.acos(math.max(-1,math.min(1,(ax*bx+ay*by)/math.sqrt(aa*bb)))))
end
function X.Linked(source,primary,anchor,radius,angle)
 return D(primary,anchor)<=radius and X.Angle(source,primary,anchor)<=angle
end
local function Legal(b,a,u,Fu)
 return V(u)and u:GetTeam()~=b:GetTeam()and not u:IsInvulnerable()
  and(u:IsHero()or u:IsCreep())and GetUnitToUnitDistance(b,u)<=a:GetCastRange()
  and Fu.CanCastOnNonMagicImmune(u)and Fu.CanCastOnTargetAdvanced(u)
end
local function Real(u,Fu)return V(u)and u:IsHero()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)end
local function Pos(u,time)
 return u:GetExtrapolatedLocation(math.min(1,math.max(0,time)))
end
local function Profile(a)
 local r=a:GetSpecialValueInt('shackle_distance');local ang=a:GetSpecialValueInt('shackle_angle')
 if r<=0 or ang<=0 then return nil end
 local speed=a:GetSpecialValueInt('arrow_speed')
 return r,ang,speed>0 and speed or 1650
end
-- Enumerate both primary and secondary hits, predicting only visible motion.
function X.Hits(b,a,primary,Fu,units,trees)
 local r,angle,speed=Profile(a);if not r or not Legal(b,a,primary,Fu)then return {},false end
 local dt=a:GetCastPoint()+GetUnitToUnitDistance(b,primary)/speed
 local source,p=b:GetLocation(),Pos(primary,dt);local hits={}
 if Real(primary,Fu)then hits[#hits+1]=primary end
 local linked=false
 for _,u in ipairs(units)do
  if u~=primary and V(u)and u:GetTeam()~=b:GetTeam()and not u:IsInvulnerable()
    and(u:IsHero()or u:IsCreep())and X.Linked(source,p,Pos(u,dt),r,angle)then
   linked=true;if Real(u,Fu)and Fu.CanCastOnNonMagicImmune(u)then hits[#hits+1]=u end
  end
 end
 -- Native caster-centered queries have a bounded cache. A visible real
 -- primary can supply rear trees outside that cache without querying creeps.
 for _,tree in ipairs(trees or b:GetNearbyTrees(math.min(1600,a:GetCastRange()+r))or{})do
  local loc=GetTreeLocation(tree)
  if loc and(not IsTreeAlive or IsTreeAlive(tree))and X.Linked(source,p,loc,r,angle)then linked=true;break end
 end
 if not linked and Real(primary,Fu)then
  for _,tree in ipairs(primary:GetNearbyTrees(math.min(1600,r+500))or{})do
   local loc=GetTreeLocation(tree)
   if loc and(not IsTreeAlive or IsTreeAlive(tree))and X.Linked(source,p,loc,r,angle)then linked=true;break end
  end
 end
 return hits,linked
end
local function Urgent(b,t,Fu)
 if t:IsChanneling()or t:HasModifier('modifier_teleporting')then return true,'interrupt'end
 local victim=t:GetAttackTarget()
 local saving=V(victim)and victim:GetTeam()==b:GetTeam()and Fu.GetHP(victim)<.45 and GetUnitToUnitDistance(t,victim)<=t:GetAttackRange()+200
 local escape=Fu.IsRetreating(b)and Fu.IsChasingTarget(t,b)and b:WasRecentlyDamagedByHero(t,3)
 if saving or escape then return true,saving and'rescue'or'escape'end
 return false
end
local function Available(b,a,hits)
 local chain=require(GetScriptDirectory()..'/FuncLib/systems/control_chain')
 for _,u in ipairs(hits)do if not chain.ShouldWait(b,u,a,1650)then return true end end
 return false
end
function X.AllowOrder(b,a,t,Fu)
 if b~=GetBot()or not a or a:IsNull()or a:GetName()~='windrunner_shackleshot'then return true end
 if not Legal(b,a,t,Fu)then return false end
 if Real(t,Fu)and Urgent(b,t,Fu)then return true end
 local hits,linked=X.Hits(b,a,t,Fu,GetUnitList(UNIT_LIST_ENEMIES)or{})
 return linked and #hits>0 and Available(b,a,hits)
end
function X.Target(b,a,Fu)
 if not a or a:IsNull()or not Fu.CanCastAbility(a)or b:IsChanneling()then return nil end
 local units=GetUnitList(UNIT_LIST_ENEMIES)or{}
 local radius=select(1,Profile(a));if not radius then return nil end
 local trees=b:GetNearbyTrees(math.min(1600,a:GetCastRange()+radius))or{}
 local desired=Fu.GetProperTarget(b)
 local engaging=Fu.IsGoingOnSomeone(b)or Fu.IsInTeamFight(b,1200)
 local best,score,bestKind
 for _,primary in ipairs(units)do
  if Legal(b,a,primary,Fu)then
   local real=Real(primary,Fu);local urgent,reason=false,nil
   if real then urgent,reason=Urgent(b,primary,Fu)end
   if urgent then
    local value=reason=='interrupt'and 10000 or 8000
    if not score or value>score then best,score,bestKind=primary,value,reason end
   else
    local hits,linked=X.Hits(b,a,primary,Fu,units,trees)
    if linked and engaging and #hits>0 and Available(b,a,hits)then
     local value=0
     for _,u in ipairs(hits)do
      value=value+100+(u==desired and 50 or 0)+math.min(100,u:GetAttackDamage()*u:GetAttackSpeed()/5)
     end
     value=value-GetUnitToUnitDistance(b,primary)/50
     if not score or value>score then best,score,bestKind=primary,value,real and'hero_link'or'alternate_unit'end
    end
   end
  end
 end
 if best and DotaTime()>=(b._shackleDecisionLog or -1)then
  b._shackleDecisionLog=DotaTime()+1
  print(string.format('[SHACKLE_TARGET] t=%.2f pid=%d kind=%s target=%s:%d',DotaTime(),b:GetPlayerID(),bestKind,best:GetUnitName(),best:IsHero()and best:GetPlayerID()or -1))
 end
 return best
end
return X
