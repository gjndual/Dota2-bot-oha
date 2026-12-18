
-- Evaluate a proposed native Fiend's Gate only; never creates a macro mission,
-- moves a hero, clears an action, or cancels an already running warp channel.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(p,q)if not p or not q then return math.huge end;local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Body(u,Fu)
 return V(u)and u:IsHero()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
  and not u:HasModifier('modifier_arc_warden_tempest_double')
  and not u:HasModifier('modifier_meepo_divided_we_stand')
end
local function Ready(u,Fu,delay)
 return HP(u)>=.35 and not u:IsInvulnerable()and not Fu.IsRetreating(u)
  and require(GetScriptDirectory()..'/FuncLib/systems/ground_timing').ControlLeft(u)<=delay
end
local function Profile(a)
 local delay=a:GetSpecialValueFloat('warp_channel_duration')
 return delay>0 and delay or 3.5
end
local function Counts(b,p,Fu,delay)
 local friends,enemies,known={}, {}, {};local foes,origin={},{ }
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if Body(u,Fu)then known[u:GetPlayerID()]=u
   if u~=b and D(u:GetLocation(),p)<=1200 and Ready(u,Fu,delay)
    and not u:HasModifier('modifier_teleporting')then friends[u:GetPlayerID()]=u end
  end
 end
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Body(e,Fu)and e:CanBeSeen()then
   if D(e:GetLocation(),p)<=1400 then enemies[e:GetPlayerID()]=e;foes[#foes+1]=e end
   if D(e:GetLocation(),b:GetLocation())<=1250 then origin[#origin+1]=e end
  end
 end
 -- A teammate already in the radius and teleporting is one body, not two.
 -- Only a public ongoing TP that completes by our actual native warp time counts.
 local incoming={}
 for _,tp in ipairs(GetIncomingTeleports()or{})do
  local left=tp.time_remaining
  if tp.location and type(left)=='number'and left>=0 and left<=delay
   and D(tp.location,p)<=1400 and tp.playerid~=b:GetPlayerID()then
   if IsTeamPlayer(tp.playerid)then
    local u=known[tp.playerid]
    if u and Ready(u,Fu,delay)then friends[tp.playerid]=u;incoming[tp.playerid]=true end
   elseif IsHeroAlive(tp.playerid)then enemies[tp.playerid]=enemies[tp.playerid]or true end
  end
 end
 -- Do not treat a low remaining-health ally under observed focused attacks as a
 -- guaranteed living body three and a half seconds later. No hidden damage history.
 for id,u in pairs(friends)do if not incoming[id]then
  local pressure=0
  for _,e in ipairs(foes)do if e:GetAttackTarget()==u then
   pressure=pressure+e:GetEstimatedDamageToTarget(true,u,delay,DAMAGE_TYPE_ALL)
  end end
  if pressure>=u:GetHealth()then friends[id]=nil end
 end end
 local nf,ne,nt=0,0,0;for _ in pairs(friends)do nf=nf+1 end
 for _ in pairs(enemies)do ne=ne+1 end;for _ in pairs(incoming)do nt=nt+1 end
 return nf,ne,origin,nt,friends
end
function X.Assess(b,a,p,Fu)
 if not b or b~=GetBot()or not Body(b,Fu)or not a or a:IsNull()
  or a:GetName()~='abyssal_underlord_dark_portal'or not p or not p.x then return false,'invalid' end
 if b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return false,'occupied'end
 local now=DotaTime();local cache=b._gateAssessment
 if cache and cache.at==now and cache.ability==a and D(cache.point,p)<.1 then return cache.ok,cache.reason,cache.detail end
 local function Done(ok,reason,detail)
  b._gateAssessment={at=now,ability=a,point=Vector(p.x,p.y,p.z),ok=ok,reason=reason,detail=detail}
  return ok,reason,detail
 end
 if not IsLocationVisible(p)or not IsLocationPassable(p)
  or require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
  or Fu.IsLocationInChrono(p)or Fu.IsLocationInBlackHole(p)or Fu.IsLocationInArena(p,600)then return Done(false,'unsafe_footing')end
 local home=GetAncient(b:GetTeam());local homeTrip=V(home)and D(p,home:GetLocation())<3200
  and require(GetScriptDirectory()..'/FuncLib/systems/base_region').Inside(b:GetTeam(),p,450)
 local guard=require(GetScriptDirectory()..'/FuncLib/systems/highground_guard')
 local needed,_,urgent,crisis=guard.HomeDestination(b)
 if needed and D(p,needed)>1800 and(not homeTrip or D(p,home:GetLocation())>D(b:GetLocation(),home:GetLocation())+500)then
  local required=require(GetScriptDirectory()..'/FuncLib/systems/defence_recall').Assess(b,needed,crisis)
  if required and(urgent or crisis)then return Done(false,'home_defence_needed')end
 end
 local delay=Profile(a);local nf,ne,origin,nt=Counts(b,p,Fu,delay)
 local detail={friends=nf,enemies=ne,incoming=nt,warp=delay,homeTrip=homeTrip}
 for _,e in ipairs(origin)do
  local t=e:GetAttackTarget();local exchange=t==b or b:GetAttackTarget()==e
   or t and V(t)and t:IsHero()and t:GetTeam()==b:GetTeam()and D(t:GetLocation(),b:GetLocation())<850
  if not homeTrip and(exchange or D(e:GetLocation(),b:GetLocation())<650)then return Done(false,'origin_pressure',detail)end
 end
 if not homeTrip and require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Unsafe(b,p)then return Done(false,'lost_fight',detail)end
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Body(e,Fu)and e:CanBeSeen()and D(e:GetLocation(),p)<265 then return Done(false,'enemy_on_exit',detail)end
 end
 if not homeTrip and(nf==0 or nf+1<ne)then return Done(false,'arrival_outnumbered',detail)end
 if HP(b)<.35 and not homeTrip then return Done(false,'caster_low_health',detail)end
 return Done(true,homeTrip and'home_arrival'or'viable_arrival',detail)
end
function X.Pick(b,a,anchor,Fu)
 if not anchor then return nil end
 local home=GetAncient(b:GetTeam());local hp=V(home)and home:GetLocation()or Fu.GetTeamFountain()
 local d=math.max(1,D(hp,anchor));local dx,dy=(hp.x-anchor.x)/d,(hp.y-anchor.y)/d
 for _,offset in ipairs({0,360,600})do
  local p=Vector(anchor.x+dx*offset,anchor.y+dy*offset,anchor.z)
  local ok,reason,detail=X.Assess(b,a,p,Fu)
  if ok then return p,detail end
  -- Moving the exit cannot repair origin combat or an unmet own-base assignment.
  if reason=='origin_pressure'or reason=='home_defence_needed'or reason=='occupied'then return nil end
 end
 return nil
end
function X.Allow(b,a,p,Fu)
 local ok,reason,detail=X.Assess(b,a,p,Fu)
 if not ok and b and DotaTime()>=(b._gateVetoLog or -1)then
  b._gateVetoLog=DotaTime()+2
  print('[GATE_TACTICS] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=veto reason='..reason
   ..' friends='..tostring(detail and detail.friends)..' enemies='..tostring(detail and detail.enemies))
 end
 return ok
end
return X
