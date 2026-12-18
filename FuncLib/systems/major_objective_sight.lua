-- Public sight and bounded empty-pit memory only. Never reads an unseen unit's position.
local X={};local states={};local scan={at=-999,team=-1,units={}}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function State(kind)
 local key=GetTeam()..':'..kind;local s=states[key];if not s or DotaTime()<(s.clock or-999)then s={empty={}};states[key]=s end;s.clock=DotaTime();return s
end
function X.Visible(kind)
 local now=DotaTime();local team=GetTeam()
 if scan.team~=team or now<scan.at or now-scan.at>=.5 then
  scan={at=now,team=team,units={}}
  for _,u in ipairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS)or{})do if V(u)then local n=u:GetUnitName();if n=='npc_dota_roshan'then scan.units.roshan=u elseif n=='npc_dota_miniboss'then scan.units.tormentor=u end end end
 end
 local u=scan.units[kind];if not V(u)then return nil end
 local p=u:GetLocation();if not p or type(p.x)~='number'or type(p.y)~='number'then return nil end
 local s=State(kind);s.point=p;s.seenAt=now;return u,p
end
function X.Location(kind,pits,preferred)
 local u,p=X.Visible(kind);if p then return p,u end
 local s=State(kind);local now=DotaTime()
 if s.point and now-(s.seenAt or-999)<=90 and(not s.emptyAt or s.emptyAt<(s.seenAt or-999))then return s.point end
 local first=preferred or 1;local second=first==1 and 2 or 1
 if now>=(s.empty[first]or-1)then return pits[first]end
 if now>=(s.empty[second]or-1)then return pits[second]end
 -- Both recently observed empty: caller rests rather than claiming a hidden spawn.
 return pits[first],nil,true
end
function X.Empty(kind,p,b)
 if not p or not b or b:IsNull()or not b:IsAlive()or GetUnitToLocationDistance(b,p)>650 or not IsLocationVisible(p)or X.Visible(kind)then return false end
 local map=require(GetScriptDirectory()..'/FuncLib/systems/map_geometry');local pits=kind=='roshan'and{map.RoshanPit(true),map.RoshanPit(false)}or{map.TormentorPit(true),map.TormentorPit(false)}
 local idx=D(p,pits[1])<=D(p,pits[2])and 1 or 2;local s=State(kind);s.empty[idx]=DotaTime()+60;s.emptyAt=DotaTime();return true
end
return X
