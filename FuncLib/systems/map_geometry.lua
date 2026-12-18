--7.42/build26769674: public objective handles first, MCP-verified map fallback.
-- Position queries only: no movement, task admission, targeting or orders.
local X={Revision='7.42-20261119'};local cache={next=-999,units={}}
local verified={
 fountain={[2]=Vector(-7456,-6938,393.301758),[3]=Vector(7152,6592,377.301758)},
 wisdom={Vector(-8088,768,38.955624),Vector(8167.431641,-1142.111816,37.803406)},
 outpost={[2]=Vector(-4096,-447.999298,256),[3]=Vector(3392,-448.000702,256)},
 roshan={Vector(-3194.276123,2394.622803,7.299805),Vector(2859.759521,-2764.773682,13.997925)},
 tormentor={Vector(-7680,6336,128),Vector(7744,-6208,64)},
 gates={Vector(-2828.644775,8462.505859,248.049316),Vector(2802.046143,-8448.815430,250.846802)}
}
local function V(u)return u and not u:IsNull()end
local function Position(u)
 if not V(u)then return nil end
 -- The shared fog wrapper legally returns nil for an unseen non-building.
 local p=u:GetLocation()
 if not p or type(p.x)~='number'or type(p.y)~='number'or type(p.z)~='number'
  or p.x~=p.x or p.y~=p.y or p.z~=p.z or math.abs(p.x)>20000 or math.abs(p.y)>20000
  or p.x==0 and p.y==0 then return nil end
 return p
end
local function Units()
 if type(GetUnitList)~='function'then return{}end
 local now=DotaTime()
 if now<cache.next-3 or now>=cache.next then
  cache.next=now+2;cache.units={}
  for _,u in pairs(GetUnitList(UNIT_LIST_ALL)or{})do
   if V(u)then local n=u:GetUnitName()or''
    if n=='dota_fountain'or n=='npc_dota_xp_fountain'or n=='npc_dota_unit_twin_gate'or n=='#DOTA_OutpostName_North'or n=='#DOTA_OutpostName_South'then cache.units[#cache.units+1]=u end
   end
  end
 end
 return cache.units
end
local function Find(name,team,side)
 for _,u in ipairs(Units())do if V(u)and u:GetUnitName()==name and(not team or u:GetTeam()==team)then
  local p=Position(u);if p and(not side or(side==1 and p.y>0)or(side==2 and p.y<0))then return p,u end
 end end
end
function X.Fountain(team)return Find('dota_fountain',team)or verified.fountain[team]end
function X.FountainTP(team)
 local p=X.Fountain(team);local a=type(GetAncient)=='function'and GetAncient(team)or nil
 local q=Position(a)
 if q then local dx,dy=q.x-p.x,q.y-p.y;local d=math.max(1,math.sqrt(dx*dx+dy*dy));return Vector(p.x+dx/d*180,p.y+dy/d*180,p.z)end
 return p
end
function X.Wisdom(lane)
 local side=lane==LANE_TOP and 1 or 2
 for _,u in ipairs(Units())do if V(u)and u:GetUnitName()=='npc_dota_xp_fountain'then local p=Position(u);if p and((side==1 and p.x<0)or(side==2 and p.x>0))then return p,u end end end
 return verified.wisdom[side]
end
function X.Outpost(originalTeam)
 local name=originalTeam==2 and'#DOTA_OutpostName_South'or'#DOTA_OutpostName_North'
 return Find(name)or verified.outpost[originalTeam]
end
function X.RoshanPit(top)return verified.roshan[top and 1 or 2]end
function X.TormentorPit(top)return verified.tormentor[top and 1 or 2]end
function X.Gates()
 local a,b=Find('npc_dota_unit_twin_gate',nil,1),Find('npc_dota_unit_twin_gate',nil,2)
 return{a or verified.gates[1],b or verified.gates[2]}
end
function X.Outposts()
 local list={};for _,u in ipairs(Units())do if V(u)and Position(u)then local n=u:GetUnitName();if n=='#DOTA_OutpostName_North'or n=='#DOTA_OutpostName_South'then list[#list+1]=u end end end;return list
end

return X
