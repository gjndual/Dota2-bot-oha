-- Own-base geometry from actual friendly structures; no height-label ordering assumption.
local X={Revision='20261025-own-base-geometry'};local teams={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Remember(team)
 local r=teams[team]or{points={},hulls={}};teams[team]=r
 if DotaTime()<(r.next or -999)then return r end;r.next=DotaTime()+2
 local function Keep(key,u)if V(u)and not r.points[key]then r.points[key]=u:GetLocation();r.hulls={}end end
 Keep('fort',GetAncient(team))
 -- Include the actual friendly fountain; the fallback rear point is only approximate.
 if not r.points.fountain and UNIT_LIST_ALL then
  for _,u in ipairs(GetUnitList(UNIT_LIST_ALL)or{})do
   if V(u)and u:GetTeam()==team and (u:GetUnitName()or''):find('fountain',1,true)then Keep('fountain',u);break end
  end
 end
 for _,id in ipairs({TOWER_TOP_3,TOWER_MID_3,TOWER_BOT_3,TOWER_BASE_1,TOWER_BASE_2})do if id then Keep('tower'..id,GetTower(team,id))end end
 for id=0,5 do Keep('rax'..id,GetBarracks(team,id))end
 if r.points.fort and not r.points.rear then
  local mid=TOWER_MID_3 and r.points['tower'..TOWER_MID_3]
  if mid then local h=r.points.fort;local dx,dy=h.x-mid.x,h.y-mid.y;local len=math.max(1,math.sqrt(dx*dx+dy*dy))
   r.points.rear={x=h.x+dx/len*1800,y=h.y+dy/len*1800};r.hulls={}
  end
 end
 return r
end
function X.Inside(team,p,pad)
 if not p then return false end
 pad=pad or 350;local r=Remember(team);local hull=r.hulls[pad]
 if not hull then
  local a={};for _,q in pairs(r.points)do for _,d in ipairs({{-pad,-pad},{-pad,pad},{pad,-pad},{pad,pad}})do a[#a+1]={x=q.x+d[1],y=q.y+d[2]}end end
  if #a<3 then return false end
  table.sort(a,function(u,v)return u.x<v.x or u.x==v.x and u.y<v.y end)
  local function Cross(o,u,v)return(u.x-o.x)*(v.y-o.y)-(u.y-o.y)*(v.x-o.x)end
  hull={};for _,q in ipairs(a)do while #hull>=2 and Cross(hull[#hull-1],hull[#hull],q)<=0 do table.remove(hull)end;hull[#hull+1]=q end
  local lower=#hull;for i=#a-1,1,-1 do local q=a[i];while #hull>lower and Cross(hull[#hull-1],hull[#hull],q)<=0 do table.remove(hull)end;hull[#hull+1]=q end
  r.hulls[pad]=hull
 end
 for i=1,#hull-1 do local a,b=hull[i],hull[i+1];if(b.x-a.x)*(p.y-a.y)-(b.y-a.y)*(p.x-a.x)<0 then return false end end
 return true
end
return X
