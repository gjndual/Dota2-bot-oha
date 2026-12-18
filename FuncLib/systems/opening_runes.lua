-- Opening-rune execution uses current map points, one elected bot per point.
-- No second movement owner after the first35seconds; actual settlement is native.
local X={};local teams={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Body(b)return V(b)and b:IsHero()and not b:IsIllusion()and b:IsBot()and not b.isBear and not b:HasModifier('modifier_arc_warden_tempest_double')end
local function Free(b,Fu)
 if not Body(b)or(b:IsInvulnerable()and DotaTime()>=0)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or(b==GetBot()and b:NumQueuedActions()>0) then return false end
 if b:WasRecentlyDamagedByAnyHero(2)or Fu.GetHP(b)<.6 then return false end
 local enemies=b:GetNearbyHeroes(1000,true,BOT_MODE_NONE)or{}
 local friends=b:GetNearbyHeroes(1000,false,BOT_MODE_NONE)or{}
 if #enemies>0 and(#enemies>=math.max(2,#friends+1)or Fu.IsRetreating(b))then return false end
 return true
end
local function HumanNear(b,p)
 for i=1,5 do local u=GetTeamMember(i);if V(u)and not u:IsBot()and D(u:GetLocation(),p)<500 then return true end end
 return false
end
function X.Plan(b,Fu)
 local now=DotaTime();if now<-90 or now>=35 or not Body(b)then return nil end
 local home=GetAncient(b:GetTeam());if not V(home)then return nil end
 local t=teams[b:GetTeam()];if t and now>=t.at and now<t.at+.25 then return t end
 local previous=t;t={at=now,members={},points={}};teams[b:GetTeam()]=t
 local points={};for _,id in ipairs({RUNE_BOUNTY_1,RUNE_BOUNTY_2,RUNE_POWERUP_1,RUNE_POWERUP_2})do
  local p=GetRuneSpawnLocation(id);if p then points[#points+1]={id=id,loc=p,cost=D(home:GetLocation(),p)}end
 end
 table.sort(points,function(a,z)return a.cost<z.cost end)
 -- Claim our two nearest starting points; do not send five heroes across the map.
 for index=1,math.min(2,#points)do local point=points[index]
  if now<0 or GetRuneStatus(point.id)==RUNE_STATUS_AVAILABLE then
   if not HumanNear(b,point.loc)then
    local best,cost
    -- Preserve the elected visit across quarter-second position updates.
    local prior=previous and previous.points[point.id]
    for i=1,5 do local u=GetTeamMember(i)
     if Body(u)and u:GetPlayerID()==prior and not t.members[prior]and Free(u,Fu)and now>=(u._openingRuneRest or -math.huge)then best,cost=u,-1;break end
    end
    for i=1,5 do local u=GetTeamMember(i)
     if Body(u)and not t.members[u:GetPlayerID()]and Free(u,Fu)and now>=(u._openingRuneRest or -math.huge)then
      local d=D(u:GetLocation(),point.loc)
      if now<0 or d<2500 then
       local value=d+(Fu.GetPosition(u)==2 and 500 or 0)
       if not best or cost>=0 and(value<cost or value==cost and u:GetPlayerID()<best:GetPlayerID())then best,cost=u,value end
      end
     end
    end
    if best then t.members[best:GetPlayerID()]=point;t.points[point.id]=best:GetPlayerID()end
   end
  end
 end
 return t
end
function X.Desire(b,Fu)
 if DotaTime()>=35 then b._openingRune=nil;return 0 end
 local t=X.Plan(b,Fu);local point=t and t.members[b:GetPlayerID()]
 if not point or not Free(b,Fu)then return 0 end
 return DotaTime()<0 and .68 or .9
end
-- A real pre-horn arrival is intentional waiting, not an idle recovery case.
function X.Waiting(b)
 local s=b and b._openingRune
 if DotaTime()>=0 or not s or not V(b)then return false end
 local p=GetRuneSpawnLocation(s.id)
 return p and D(b:GetLocation(),p)<=120 or false
end
function X.Think(b,Fu)
 if X.Desire(b,Fu)<=0 then return false end
 local t=X.Plan(b,Fu);local point=t.members[b:GetPlayerID()];local now=DotaTime();local distance=D(b:GetLocation(),point.loc)
 local s=b._openingRune
 if not s or s.id~=point.id then s={id=point.id,at=now};b._openingRune=s end
 if now<0 then
  if distance>90 and now>=(s.next or -999)then b:Action_MoveToLocation(point.loc);s.next=now+.5 end
  return true
 end
 if GetRuneStatus(point.id)~=RUNE_STATUS_AVAILABLE then b._openingRune=nil;return false end
 if distance<=160 then
  s.arrived=s.arrived or now
  if now-s.arrived>4 then b._openingRuneRest=now+5;b._openingRune=nil;return false end
 else s.arrived=nil end
 if now>=(s.next or -999)then
  if distance>90 then b:Action_MoveToLocation(point.loc);s.next=now+.35
  else
   -- A stale native PICK_UP_RUNE action is not a reason to wait forever.
   b:Action_PickUpRune(point.id);s.next=now+.6
   print('[OPENING_RUNE] t='..now..' pid='..b:GetPlayerID()..' id='..point.id..' phase=native_pickup_order distance='..distance)
  end
 end
 return true
end
return X
