-- Conservative walking-only fallback when the native passability map rejects even current footing.
-- Accept only a short corridor this same hero actually traversed recently; never a new blink landing.
local X={}
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Owned(b)
 local o=GetBot();if not b or not o then return false end;if b==o then return true end
 return b.GetPlayerID and b.GetTeam and b.IsHero and b.IsIllusion
  and b:GetPlayerID()==o:GetPlayerID()and b:GetTeam()==o:GetTeam()and b:IsHero()and not b:IsIllusion()
end
function X.Record(b)
 if not Owned(b)then return end
 if not b:IsAlive()then b._recentFooting=nil;return end
 local now=DotaTime();local p=b:GetLocation();local s=b._recentFooting or{};b._recentFooting=s
 local last=s[#s]
 if last and(now-(s._at or last.t)>.45 or D(last,p)>140 or math.abs((last.z or 0)-(p.z or 0))>36)then s={};b._recentFooting=s;last=nil end
 s._at=now
 if last and D(last,p)<12 then last.t=now end
 while #s>0 and now-s[1].t>3 do table.remove(s,1)end
 if not last or D(last,p)>=12 then s[#s+1]={x=p.x,y=p.y,z=p.z,t=now}end
 while #s>40 do table.remove(s,1)end
end
local function Near(s,p,now)
 for i=2,#s do local a,c=s[i-1],s[i]
  if now-a.t<=3 and math.abs((p.z or 0)-(a.z or 0))<=24 and math.abs((p.z or 0)-(c.z or 0))<=24 then
   local dx,dy=c.x-a.x,c.y-a.y;local n=dx*dx+dy*dy;local f=n>0 and math.max(0,math.min(1,((p.x-a.x)*dx+(p.y-a.y)*dy)/n))or 0
   local x,y=p.x-a.x-dx*f,p.y-a.y-dy*f;if x*x+y*y<=24*24 then return true end
  end
 end;return false
end
function X.Known(b,p,instant)
 if instant or not Owned(b)or not b:IsAlive()or not p then return false end
 local here=b:GetLocation();if IsLocationPassable(here)or D(here,p)>520 then return false end
 local s=b._recentFooting;local now=DotaTime();if not s or #s<2 or now-s[#s].t>.45 then return false end
 local count=math.max(2,math.ceil(D(here,p)/24))
 for i=0,count do local f=i/count;local q={x=here.x+(p.x-here.x)*f,y=here.y+(p.y-here.y)*f,z=here.z}
  if not Near(s,q,now)then return false end
 end
 -- Newly grown/remaining trees invalidate the remembered corridor.
 if b.GetNearbyTrees and GetTreeLocation then
  for _,id in ipairs(b:GetNearbyTrees(650)or{})do local q=GetTreeLocation(id)
   if q then local dx,dy=p.x-here.x,p.y-here.y;local n=dx*dx+dy*dy;local f=n>0 and math.max(0,math.min(1,((q.x-here.x)*dx+(q.y-here.y)*dy)/n))or 0
    local x,y=q.x-here.x-dx*f,q.y-here.y-dy*f;if x*x+y*y<48*48 then return false end
   end
  end
 end
 return true
end
function X.Points(b)
 local out={};local s=b._recentFooting or{};local now=DotaTime();local h=b:GetLocation()
 for i=#s-1,1,-3 do local p=s[i];local d=D(h,p)
  if now-p.t<=3 and d>=80 and d<=520 then out[#out+1]=Vector(p.x,p.y,p.z)end
 end;return out
end
return X
