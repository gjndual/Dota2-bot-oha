-- One envelope for an already committed building owner. No new push task or orders.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Context(b)
 local s=b and b._baseExec
 if not s or not s.member or s.exit or s.phase=='exit'or s.phase=='survival'or not V(s.target)or not s.target:IsBuilding()then return nil end
 local enemy=b:GetTeam()==2 and 3 or 2
 if s.target:GetTeam()~=enemy then return nil end
 local fountain=require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Location(b)
 local anchor=s.target:GetLocation();local length=D(anchor,fountain)
 if length<1 then return nil end
 local x,y=(fountain.x-anchor.x)/length,(fountain.y-anchor.y)/length
 local limit=850
 for _,id in ipairs({TOWER_TOP_3,TOWER_MID_3,TOWER_BOT_3})do
  if s.target==GetTower(enemy,id)then
   limit=650
   for _,tid in ipairs({TOWER_BASE_1,TOWER_BASE_2})do local t=GetTower(enemy,tid)
    if V(t)then local p=t:GetLocation();local depth=(p.x-anchor.x)*x+(p.y-anchor.y)*y
     if depth>0 then limit=math.min(limit,math.max(180,depth-200))end
    end
   end
   break
  end
 end
 return anchor,x,y,limit
end
function X.Allows(b,point)
 if not point or not point.x then return true end
 local anchor,x,y,limit=Context(b);if not anchor then return true end
 return (point.x-anchor.x)*x+(point.y-anchor.y)*y<=limit and D(point,anchor)<=1300
end
function X.BlocksGoal(b,point)
 if X.Allows(b,point)then return false end
 local anchor=Context(b);if not anchor then return false end
 -- Always let an overextended body make actual progress back toward its objective.
 return D(point,anchor)>=D(b:GetLocation(),anchor)-100
end
return X
