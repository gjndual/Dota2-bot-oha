-- Admission control for NEW defence trips only. Running channels remain atomic.
local X={};local teams={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()
 and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function Team(b)
 local now=DotaTime();local t=teams[b:GetTeam()]
 if not t or now<t.at then t={at=now,reservations={}};teams[b:GetTeam()]=t end
 t.at=now
 for id,s in pairs(t.reservations)do if now>=s.deadline then t.reservations[id]=nil end end
 return t
end
function X.Assess(b,point,crisis)
 if not point or crisis or D(b:GetLocation(),point)<=2200 then return true,0,0 end
 local ancient=GetAncient(b:GetTeam())
 if V(ancient)and D(point,ancient:GetLocation())<1500 and ancient:GetHealth()/math.max(1,ancient:GetMaxHealth())<.35 then return true,0,0 end
 local enemyIDs={};local enemyCount=0
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Body(e)and e:CanBeSeen()and D(e:GetLocation(),point)<2000 and not enemyIDs[e:GetPlayerID()]then
   enemyIDs[e:GetPlayerID()]=true;enemyCount=enemyCount+1
  end
 end
 local needed=math.max(1,enemyCount)
 -- Full assaults may need everyone; ordinary creep pressure needs one wave clearer.
 local covered,ids=0,{}
 for i=1,5 do local u=GetTeamMember(i)
  if u~=b and Body(u)and not u:IsInvulnerable()and u:GetHealth()/math.max(1,u:GetMaxHealth())>=.4
   and D(u:GetLocation(),point)<1800 then ids[u:GetPlayerID()]=true end
 end
 for _,tp in ipairs(GetIncomingTeleports()or{})do
  if tp.playerid~=b:GetPlayerID()and IsTeamPlayer(tp.playerid)and D(tp.location,point)<2200 then ids[tp.playerid]=true end
 end
 local t=Team(b)
 for id,s in pairs(t.reservations)do
  if id~=b:GetPlayerID()and D(s.point,point)<2200 then ids[id]=true end
 end
 for _ in pairs(ids)do covered=covered+1 end
 return covered<needed,needed,covered
end
function X.Reserve(b,point)
 local t=Team(b);t.reservations[b:GetPlayerID()]={point=point,deadline=DotaTime()+1.2}
end
function X.Allow(b,point,crisis)
 local allowed,needed,covered=X.Assess(b,point,crisis)
 if not allowed and DotaTime()>=(b._recallLog or -1)then b._recallLog=DotaTime()+2
  print('[DEFENCE_RECALL] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=covered needed='..needed..' covered='..covered)end
 return allowed
end
-- Choose one bounded response to an unaccompanied visible wave. This only
-- admits the existing defend mode; it never moves a hero or owns a TP channel.
function X.SelectWaveClearer(s)
 if s.crisis or s.enemies>0 or s.creeps<2 or s.covered>0 then return nil end
 local best
 for _,a in ipairs(s.candidates or{})do
  if not a.reserved and a.hp>=.5 and a.arrival<=s.budget then
   local score=a.arrival+(a.core and 3 or 0)+(a.pushing and 4 or 0)-math.min(3,a.waveTools or 0)
   if not best or score<best.score or score==best.score and a.id<best.id then best={id=a.id,score=score}end
  end
 end
 return best and best.id or nil
end
-- A lane-front wave is not automatically a threat to home buildings.
-- Only public own structures and already visible creeps participate.
function X.HomeWavePressure(b,point,creeps)
 local structures={};for i=0,10 do local u=GetTower(b:GetTeam(),i);if V(u)then structures[#structures+1]=u end end
 local home=GetAncient(b:GetTeam());if V(home)then structures[#structures+1]=home end
 for _,u in ipairs(structures)do
  local p=u:GetLocation()
  if D(point,p)<=3200 then for _,c in ipairs(creeps)do if D(c:GetLocation(),p)<=2400 then return true end end end
 end
 return false
end
function X.WaveCover(b,point,Fu)
 if not point then return false end
 local now=DotaTime();local t=Team(b);local key=math.floor(point.x/500)..':'..math.floor(point.y/500)
 t.waveCovers=t.waveCovers or{}
 for k,v in pairs(t.waveCovers)do if now-v.next>10 then t.waveCovers[k]=nil end end
 local saved=t.waveCovers[key]
 if saved and saved.key==key and now<saved.next then return saved.id==b:GetPlayerID()end
 local s={creeps=0,enemies=0,covered=0,candidates={},budget=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile').Current().defenceResponseBudget}
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do if Body(e)and e:CanBeSeen()and D(e:GetLocation(),point)<2200 then s.enemies=s.enemies+1 end end
 if s.enemies>0 then t.waveCovers[key]={key=key,next=now+.5};return false end
 local pressure={}
 for _,c in ipairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS)or{})do
  if V(c)and c:CanBeSeen()and D(c:GetLocation(),point)<1500 then s.creeps=s.creeps+1;pressure[#pressure+1]=c end
 end
 if s.creeps<2 or not X.HomeWavePressure(b,point,pressure)then t.waveCovers[key]={key=key,next=now+.5};return false end
 for _,tp in ipairs(GetIncomingTeleports()or{})do if IsTeamPlayer(tp.playerid)and D(tp.location,point)<1800 then s.covered=s.covered+1 end end
 local utils=require(GetScriptDirectory()..'/FuncLib/systems/utils')
 for i=1,5 do local a=GetTeamMember(i)
  if Body(a)and a:IsBot()then
   local reserved=a:IsChanneling()or a:IsUsingAbility()or a:IsCastingAbility()or a:IsInvulnerable()or a:WasRecentlyDamagedByAnyHero(3)
    or Fu.IsRetreating(a)or a._guardTravel or a._guardBaseArea or a._counterTask or a._campStack
    or a._earlyLotus and a._earlyLotus.active or a._wisdomOnce and a._wisdomOnce.active
    or a._battleExit and now<(a._battleExit.untilTime or-1)
    or a._escapeHandoff and now<(a._escapeHandoff.untilTime or-1)
    or a._skirmishWindow and not a._skirmishWindow.finished and now<a._skirmishWindow.deadline
    or a:HasModifier('modifier_teleporting')
   local tools=0;local pub=a._teamplay
   if pub and now-pub.at<1 then for _,ab in ipairs(pub.readyAbilities or{})do if ab and not ab:IsNull()and ab:GetAOERadius()>=200 and ab:GetAbilityDamage()>0 then tools=tools+1 end end end
   s.candidates[#s.candidates+1]={id=a:GetPlayerID(),hp=a:GetHealth()/math.max(1,a:GetMaxHealth()),arrival=utils.EstimateDefendArrival(a,point),reserved=reserved,core=Fu.IsCore(a),pushing=Fu.IsPushing(a),waveTools=tools}
  end
 end
 local id=X.SelectWaveClearer(s);t.waveCovers[key]={key=key,next=now+.5,id=id}
 if id and(not saved or saved.id~=id or saved.key~=key)then print('[DEFENCE_WAVE_COVER] t='..now..' team='..b:GetTeam()..' pid='..id..' visibleCreeps='..s.creeps..' deadlineBudget='..s.budget..' x='..point.x..' y='..point.y)end
 return id==b:GetPlayerID()
end
return X
