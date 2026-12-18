-- Native vector orders for actual owned Fire spirits; ordinary minion AI owns all travel/attacks.
local X={};local installed=false;local spirits={}
local E=require('bots/FuncLib/systems/log').emit
local function V(u)return u and not u:IsNull()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Log(s)E('[BREW_FIRE742] '..s)end
-- Pure local geometry. Bring the target toward nearby friendly formation, never a global chase.
function X.Point(here,target,anchors,length)
 if not here or not target or type(length)~='number'or length<=0 then return nil end
 local best,dist
 for _,p in ipairs(anchors or{})do local d=D(p,target)
  if d>=80 and d<=1400 and(not dist or d<dist)then best,dist=p,d end
 end
 best=best or here;dist=D(best,target);if dist<20 then return nil end
 return Vector(target.x+(best.x-target.x)*length/dist,target.y+(best.y-target.y)*length/dist,target.z)
end
local function Owned(u)
 if not V(u)or not u:IsAlive()or not u:GetUnitName():find('^npc_dota_brewmaster_fire')then return nil end
 local id=u:GetPlayerOwnerID();if id<0 or PlayerResource:GetSteamAccountID(id)~=0 then return nil end
 local h=PlayerResource:GetSelectedHeroEntity(id)
 if not V(h)or not h:IsAlive()or not h:IsRealHero()or h:GetTeamNumber()~=u:GetTeamNumber()then return nil end
 return h,id
end
local function Busy(u)
 if not u:IsAlive()or u:IsInvulnerable()or u:IsStunned()or u:IsHexed()or u:IsSilenced()or u:IsRooted()or u:IsChanneling()or u:IsCommandRestricted()then return true end
 local a=u:GetCurrentActiveAbility();return V(a)and a:IsInAbilityPhase()or false
end
local function Release(s)
 if s.markerOwned and V(s.unit)then local m=s.unit:FindAbilityByName('generic_hidden')
  if V(m)and m:GetLevel()==4 then if s.markerAdded then s.unit:RemoveAbility('generic_hidden')else m:SetLevel(s.markerLevel or 0)end end
 end
 s.pending=nil;s.markerAdded=nil;s.markerLevel=nil;s.markerOwned=nil
end
local function Marker(s)
 local m=s.unit:FindAbilityByName('generic_hidden');if V(m)and m:GetLevel()==4 then return false end;s.markerOwned=true;s.markerAdded=not V(m);s.markerLevel=V(m)and m:GetLevel()or 0
 if not V(m)then m=s.unit:AddAbility('generic_hidden')end
 if not V(m)then return false end;m:SetLevel(4);return m:GetLevel()==4
end
local function SafeGoal(u,target,p)
 if not p or not GridNav:IsTraversable(p)or GridNav:IsBlocked(p)then return false end
 local flags=DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS
 local foes=FindUnitsInRadius(u:GetTeamNumber(),p,nil,850,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,flags,FIND_ANY_ORDER,false)
 local threat=0;for _,e in ipairs(foes)do if e:IsAlive()and e:IsRealHero()and not e:IsIllusion()then threat=threat+1 end end
 local allies=0;for _,a in ipairs(FindUnitsInRadius(u:GetTeamNumber(),p,nil,1100,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_HERO+DOTA_UNIT_TARGET_BASIC,flags,FIND_ANY_ORDER,false))do
  if a:IsAlive()and not a:IsInvulnerable()and(a:IsRealHero()and not a:IsIllusion()or a:GetUnitName():find('^npc_dota_brewmaster_'))then allies=allies+1 end
 end
 if threat>allies+1 then return false end
 local n=u:GetTeamNumber()==2 and'dota_badguys_fort'or'dota_goodguys_fort';local fort=Entities:FindByName(nil,n)
 if V(fort)and D(p,fort:GetAbsOrigin())<math.min(2100,D(target:GetAbsOrigin(),fort:GetAbsOrigin()))then return false end
 return true
end
local function Enemy(u,e,range)
 return V(e)and e:IsAlive()and e:IsRealHero()and not e:IsIllusion()and not e:IsInvulnerable()and not e:IsMagicImmune()
  and not e:HasModifier('modifier_item_lotus_orb_active')and not e:HasModifier('modifier_antimage_counterspell')
  and(not e:IsStunned()and not e:IsHexed()and not e:IsRooted()or e:IsChanneling())
  and D(e:GetAbsOrigin(),u:GetAbsOrigin())<=range
end
local function Select(u,a)
 local flags=DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS
 local range=a:GetCastRange(u:GetAbsOrigin(),nil);local foes=FindUnitsInRadius(u:GetTeamNumber(),u:GetAbsOrigin(),nil,range,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,flags,FIND_CLOSEST,false)
 local target;local current=u:IsAttacking()and u:GetAttackTarget()or nil
 for _,e in ipairs(foes)do if Enemy(u,e,range)and(e==current or e:IsChanneling())then if not target or e:IsChanneling()or e==current and not target:IsChanneling()then target=e end end end
 if not target then return nil end
 local anchors={};for _,ally in ipairs(FindUnitsInRadius(u:GetTeamNumber(),target:GetAbsOrigin(),nil,1400,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_HERO,flags,FIND_ANY_ORDER,false))do
  if ally~=u and ally:IsAlive()and ally:IsRealHero()and not ally:IsIllusion()and not ally:IsInvulnerable()then anchors[#anchors+1]=ally:GetAbsOrigin()end
 end
 local point=X.Point(u:GetAbsOrigin(),target:GetAbsOrigin(),anchors,a:GetSpecialValueFor('pull_distance'))
 if not SafeGoal(u,target,point)then return nil end
 return target,point
end
function X.Update(s,now)
 local u=s.unit;local h,id=Owned(u)
 if not h then if s.bornAt and now-s.bornAt<2 then return true end;Release(s);return false end
 local a=u:FindAbilityByName('brewmaster_fire_pull')
 if not V(a)or a:GetLevel()<1 then Release(s);return false end
 local p=s.pending
 if p then
  if now>=p.untilAt then Release(s);s.retry=now+1;Log('phase=handoff pid='..id..' reason=bounded_cast_complete');return true end
  if not p.cast and now>=p.at+.067 then
   if Busy(u)or not Enemy(u,p.target,a:GetCastRange(u:GetAbsOrigin(),p.target)+20)or not a:IsFullyCastable()or not SafeGoal(u,p.target,p.point)then Release(s);s.retry=now+1;return true end
   ExecuteOrderFromTable({UnitIndex=u:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=a:entindex(),TargetIndex=p.target:entindex(),Position=p.point,IssuerPlayerID=id,PlayerID=id,Queue=false})
   p.cast=true;Log('phase=target_order pid='..id..' unit='..u:entindex()..' effectUnconfirmed=true')
  end
  if p.cast and not p.observed and V(p.target)then
   local movement=D(p.target:GetAbsOrigin(),p.start)
   if movement>200 then p.observed=true;Log('phase=displacement_observed pid='..id..' distance='..movement..' unit='..u:entindex())end
  end
  return true
 end
 if now<(s.retry or-999)or Busy(u)or not a:IsActivated()or a:IsHidden()or not a:IsFullyCastable()then return true end
 local target,point=Select(u,a);if not target then return true end
 if not Marker(s)then Release(s);s.retry=now+3;return true end
 s.pending={target=target,point=point,start=target:GetAbsOrigin(),at=now,untilAt=now+1.1};s.retry=now+2
 ExecuteOrderFromTable({UnitIndex=u:entindex(),OrderType=DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION,AbilityIndex=a:entindex(),TargetIndex=target:entindex(),Position=point,IssuerPlayerID=id,PlayerID=id,Queue=false})
 Log('phase=vector_order pid='..id..' unit='..u:entindex()..' effectUnconfirmed=true');return true
end
local function Register(u)
 if V(u)and u:GetUnitName():find('^npc_dota_brewmaster_fire')then spirits[u:entindex()]={unit=u,bornAt=GameRules:GetGameTime()}end
end
function X.Install()
 if installed then return true end
 local host=Entities:FindByName(nil,'dota_goodguys_fort');assert(V(host),'Fire runtime map anchor not ready')
 ListenToGameEvent('npc_spawned',function(e)if e.entindex then Register(EntIndexToHScript(e.entindex))end end,nil)
 for _,u in ipairs(FindUnitsInRadius(2,Vector(0,0,0),nil,99999,DOTA_UNIT_TARGET_TEAM_BOTH,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do Register(u)end
 host:SetContextThink('ohaBrewFire742',function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then for _,s in pairs(spirits)do Release(s)end;spirits={};return nil end
  local now=GameRules:GetGameTime()
  for key,s in pairs(spirits)do
   local ok,keep=pcall(X.Update,s,now)
   if not ok then Release(s);s.retry=now+3;if now>=(s.errorAt or-999)then s.errorAt=now+10;Log('phase=error detail='..tostring(keep))end
   elseif not keep then spirits[key]=nil end
  end
  return .08
 end,.08);installed=true;return true
end
return X
