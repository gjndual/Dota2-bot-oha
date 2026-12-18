--7.42 compatibility for an experimentally observed false-negative bot nav query.
-- Only public, baked terrain; native movement still chooses and executes routes.
local X={Revision='7.42-native-passability-20261119'}
local data=nil
local function GetNavData()
 if not data then data=require(GetScriptDirectory()..'/FuncLib/data/map_742_navigation') end
 return data
end
local native=IsLocationPassable;local active=false;local samples={};local nextProbe=-999
local function Cell(x,y)
 local d=GetNavData();local row=d.rows[y+1];return row and row:sub(x+1,x+1)=='1'
end
function X.StaticPassable(p)
 local d=GetNavData()
 if not p or type(p.x)~='number'or type(p.y)~='number'or p.x~=p.x or p.y~=p.y
  or p.x<d.min or p.y<d.min or p.x>d.max or p.y>d.max then return false end
 local x=(p.x-d.min)/d.step;local y=(p.y-d.min)/d.step
 local a,b=math.floor(x),math.floor(y);local d,e=math.ceil(x),math.ceil(y)
 return Cell(a,b)and Cell(a,e)and Cell(d,b)and Cell(d,e)or false
end
local function Calibrate()
 if active or not GetBot or not native then return end
 local now=DotaTime();if now<nextProbe then return end;nextProbe=now+.5
 local b=GetBot();if not b or b:IsNull()or not b:IsAlive()then return end
 local p=b:GetLocation();local id=b:GetPlayerID()
 if native(p)or not X.StaticPassable(p)then samples[id]=nil;return end
 local prev=samples[id]
 if prev and now-prev.t>=.2 and now-prev.t<4 and (p.x-prev.x)^2+(p.y-prev.y)^2>=64^2 then
  active=true;print('[MAP742_NAV_FALLBACK] t='..now..' pid='..id..' evidence=two_walked_public_open_points_native_false movementStillNative=true')
 else samples[id]={x=p.x,y=p.y,t=now}end
end
local tree={next=-999,points={},bot=nil}
local function NoLocalTree(p)
 local b=GetBot and GetBot();if not b or b:IsNull()or not b.GetNearbyTrees or not GetTreeLocation then return true end
 local here=b:GetLocation();if(p.x-here.x)^2+(p.y-here.y)^2>1500^2 then return true end
 local now=DotaTime()
 if tree.bot~=b or now>=tree.next or now<tree.next-1 then
  tree={bot=b,next=now+.25,points={}}
  for _,id in ipairs(b:GetNearbyTrees(1600)or{})do local q=GetTreeLocation(id);if q then tree.points[#tree.points+1]=q end end
 end
 for _,q in ipairs(tree.points)do if(p.x-q.x)^2+(p.y-q.y)^2<56^2 then return false end end
 return true
end
function X.Passable(p)
 if not p then return false end
 Calibrate()
 if native and native(p)then return true end
 return active and X.StaticPassable(p)and NoLocalTree(p)or false
end
function X.Active()return active end
function X.Install()if type(native)=='function'then IsLocationPassable=X.Passable end end
return X
