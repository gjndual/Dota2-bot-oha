-- Public, centre-relative lane-creep query for nonhero units.
-- The native GetNearbyLaneCreeps API is retained for heroes; no hidden unit locations are read.
local X={};local listed,nextScan
local function Valid(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function Lane(u)
 local n=u:GetUnitName()
 return n:find('npc_dota_creep_goodguys_',1,true)==1 or n:find('npc_dota_creep_badguys_',1,true)==1
end
function X.LaneCreeps(center,radius,enemies)
 if not Valid(center)or type(radius)~='number'or radius<0 then return{}end
 local now=DotaTime()
 if not listed or now>=(nextScan or -1)then listed=GetUnitList(UNIT_LIST_ALL)or{};nextScan=now+.15 end
 enemies=enemies==true
 local out={};local team=center:GetTeam();local p=center:GetLocation();local rr=math.min(radius,1600)^2
 for _,u in ipairs(listed)do
  if Valid(u)and(u:GetTeam()==team)~=enemies and(u:GetTeam()==2 or u:GetTeam()==3)and Lane(u)then
   local q=u:GetLocation();local x,y=q.x-p.x,q.y-p.y
   if x*x+y*y<=rr then out[#out+1]=u end
  end
 end
 return out
end
return X
