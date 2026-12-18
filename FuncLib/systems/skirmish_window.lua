-- A short local gank window inside team_roam, not a second movement loop.
-- Human basis: frozen2000 cohort, spatial-fight-analysis-primary2000-20261117.
-- Spatial damage windows are descriptive context, not optimal gank intent labels.
-- Nearby bodies, actual arrival and public target HP matter; combat-event actors
-- alone do not establish numerical superiority. No enemy cooldown queries.
local X={revision=7};local teams={}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u.isBear
 and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Trace(b,why,p)
 local ids={};for id in pairs(p and p.members or{})do ids[#ids+1]=id end;table.sort(ids);for i,id in ipairs(ids)do ids[i]=tostring(id)end
 print('[SKIRMISH_WINDOW] t='..DotaTime()..' team='..b:GetTeam()..' pid='..b:GetPlayerID()..' phase='..why..' target='..tostring(p and V(p.target)and p.target:GetPlayerID())..' members='..table.concat(ids,',')..' assembled='..tostring(p and p.assembled)..' mode='..b:GetActiveMode())
end
-- Pure eligibility/selection boundary; runtime snapshots exclude other owners first.
function X.Select(s)
 if s.homeDanger or s.macroBusy or s.now<s.startAt then return nil,'higher_owner'end
 local best
 for _,t in ipairs(s.targets or{})do
  if t.visible and not t.protected and not t.towerDanger and t.distance<=2200 then
   local ready={};for _,a in ipairs(t.allies or{})do
    if not a.reserved and a.hp>=.6 and a.manaReady and a.distance<=2200 and a.arrival<=9 then ready[#ready+1]=a end
   end
   table.sort(ready,function(a,b)if a.distance==b.distance then return a.id<b.id end;return a.distance<b.distance end)
   local required=math.max(2,t.enemies+1);local members={};local damage,core,near,tool=0,false,false,false
   if required<=3 and #ready>=required then
    for i=1,required do local a=ready[i];members[a.id]=true;damage=damage+a.damage;core=core or a.core;near=near or a.distance<=1100;tool=tool or a.tool end
    if near and tool and damage>=t.health*1.1 then
     local score=(t.value or 1)*1000-t.health*.25-ready[required].distance*.2
     if not best or score>best.score then best={target=t.unit,members=members,required=required,score=score,targetID=t.id,initialHP=t.health}end
    end
   end
  end
 end
 return best,best and'local_advantage'or'no_safe_local_window'
end
local function Reserved(b,Fu)
 return not Body(b)or not b:IsBot()or b:IsInvulnerable()or HP(b)<.6
  or b:HasModifier('modifier_teleporting')or b:HasModifier('modifier_bloodseeker_rupture')
  or Fu.IsRetreating(b)or Fu.IsDefending(b)or Fu.IsDoingRoshan(b)or Fu.IsDoingTormentor(b)
  or b._watcherPass and DotaTime()<(b._watcherPass.deadline or -1)
  or b._lanePull and DotaTime()<(b._lanePull.deadline or -1)
  or b._guardTravel or b._guardBaseArea or b._counterTask or b._campStack
  or b._earlyLotus and b._earlyLotus.active or b._wisdomOnce and b._wisdomOnce.active
  or b._outpostTask and b._outpostTask.active
  or b._battleExit and DotaTime()<(b._battleExit.untilTime or-1)
  or b._escapeHandoff and DotaTime()<(b._escapeHandoff.untilTime or-1)
  or b._cliffPending and DotaTime()<(b._cliffPending.at or-999)+1.4
  or b._wardRoutePending and DotaTime()<(b._wardRoutePending.at or-999)+1.5
  or b._cliffAttack and DotaTime()<(b._cliffAttack.deadline or-1)
  or b._enigmaCombo or b._invokerPlan or b._objectiveReturn and DotaTime()<(b._objectiveReturn.untilTime or-1)
end
local function SafeTarget(b,t,Fu)
 if not Body(t)or not t:CanBeSeen()or t:GetTeam()==b:GetTeam()or not Fu.CanBeAttacked(t)then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,t:GetLocation())then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/nightmare_policy').Protected(b,t)then return false end
 if t:HasModifier('modifier_winter_wyvern_winters_curse')or t:HasModifier('modifier_winter_wyvern_winters_curse_aura')then return false end
 local ancient=GetAncient(t:GetTeam());if V(ancient)and D(t:GetLocation(),ancient:GetLocation())<3500 then return false end
 for id=0,10 do local tower=GetTower(t:GetTeam(),id);if V(tower)and D(tower:GetLocation(),t:GetLocation())<1000 then return false end end
 return true
end
local function End(b,p,reason)
 if p then
  for i=1,5 do local a=GetTeamMember(i);if a and a._skirmishWindow==p then a._skirmishWindow=nil end end
  p.finished=true;p.reason=reason;p.holdUntil=DotaTime()+Tempo.Current().economyRest
  Trace(b,reason,p)
 end
end
function X.Active(b)local p=b._skirmishWindow;return p and not p.finished and DotaTime()<p.deadline and p.members[b:GetPlayerID()]and p or nil end
local function Plan(b,Fu)
 local now=DotaTime();local profile=Tempo.Current();local team=b:GetTeam();local p=teams[team]
 if p and now<(p.checked or-1)+.4 then
  if p.finished then return nil end
  return p
 end
 if p then p.checked=now end
 if p and p.finished then if now<p.holdUntil then return nil end;p=nil end
 if p then
  local home=GetAncient(team)
  if V(home)and #Fu.GetEnemiesNearLoc(home:GetLocation(),3200)>0 then End(b,p,'home_defence');return nil end
  if not SafeTarget(b,p.target,Fu)then End(b,p,'target_lost_or_protected');return nil end
  if now>p.deadline then End(b,p,'bounded_window_expired');return nil end
  local live,arrived,sum=0,0,0
  for i=1,5 do local a=GetTeamMember(i)
   if a and p.members[a:GetPlayerID()]then
    if not Body(a)or HP(a)<.45 or a._battleExit and now<(a._battleExit.untilTime or-1)or a._guardTravel or a._guardBaseArea then End(b,p,'member_lost_or_urgent_owner');return nil end
    live=live+1;local d=D(a:GetLocation(),p.target:GetLocation());if d>2500 then End(b,p,'cohort_separated');return nil end;sum=sum+d;if d<1100 then arrived=arrived+1 end
   end
  end
  local enemies=0;for _,e in ipairs(Fu.GetEnemiesNearLoc(p.target:GetLocation(),1600)or{})do if Body(e)and e:CanBeSeen()then enemies=enemies+1 end end
  if enemies>=live or live<p.required then End(b,p,'local_advantage_lost');return nil end
  if sum<p.bestDistance-120 or p.target:GetHealth()<p.bestHP-40 then p.progressAt=now;p.bestDistance=math.min(sum,p.bestDistance);p.bestHP=math.min(p.bestHP,p.target:GetHealth())end
  p.assembled=arrived>=p.required
  if not p.assembled and now-p.started>(profile.id=='turbo'and 4 or 6)then End(b,p,'assembly_timeout');return nil end
  if sum<(p.bestDistance or math.huge)-150 or p.target:GetHealth()<p.bestHP-50 then p.bestDistance=sum;p.bestHP=math.min(p.bestHP,p.target:GetHealth());p.progressAt=now end
  if now-p.progressAt>6 or arrived==0 then End(b,p,'no_local_progress');return nil end
  return p
 end
 if now<profile.localPressureFrom or Reserved(b,Fu)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:NumQueuedActions()>0 then return nil end
 if now<(b._skirmishScanNext or-1)then return nil end;b._skirmishScanNext=now+.8
 local campaign=require(GetScriptDirectory()..'/FuncLib/systems/push_campaign')
 if campaign.HasCommitment and campaign.HasCommitment(b)then return nil end
 local home=GetAncient(team);local danger=V(home)and #Fu.GetEnemiesNearLoc(home:GetLocation(),3200)>0
 local s={now=now,startAt=profile.localPressureFrom,homeDanger=danger,targets={}}
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do if SafeTarget(b,e,Fu)and GetUnitToUnitDistance(b,e)<=2200 then
  local row={unit=e,id=e:GetPlayerID(),visible=true,health=e:GetHealth(),distance=GetUnitToUnitDistance(b,e),enemies=0,allies={}}
  for _,other in ipairs(Fu.GetEnemiesNearLoc(e:GetLocation(),1600)or{})do if Body(other)and other:CanBeSeen()then row.enemies=row.enemies+1 end end
  row.enemies=math.max(1,row.enemies)
  for i=1,5 do local a=GetTeamMember(i)
   if Body(a)and not Reserved(a,Fu)and not a:IsChanneling()and not a:IsUsingAbility()and not a:IsCastingAbility()and not a:IsStunned()and not a:IsHexed()and not a:IsRooted()and (a~=b or a:NumQueuedActions()==0)and not(campaign.HasCommitment and campaign.HasCommitment(a))then
    local d=GetUnitToUnitDistance(a,e);local tool=false
    local pub=a._teamplay;if pub and now-pub.at<.9 then tool=(pub.ready or 0)>0 or pub.blink end
    row.allies[#row.allies+1]={id=a:GetPlayerID(),hp=HP(a),manaReady=a:GetMana()/math.max(1,a:GetMaxMana())>.2,core=Fu.IsCore(a),distance=d,arrival=math.max(0,d-600)/math.max(200,a:GetCurrentMovementSpeed()),damage=a:GetEstimatedDamageToTarget(true,e,4,DAMAGE_TYPE_ALL)*.8,tool=tool}
   end
  end
  s.targets[#s.targets+1]=row
 end end
 local selected=X.Select(s);if not selected then
  if #s.targets>0 and now>=(b._skirmishDiagNext or-1)then b._skirmishDiagNext=now+10;print('[SKIRMISH_SCAN] t='..now..' pid='..b:GetPlayerID()..' targets='..#s.targets..' result=no_safe_local_window')end
  return nil
 end
 selected.started=now;selected.checked=now;selected.deadline=now+(profile.id=='turbo'and 18 or 24);selected.progressAt=now;selected.bestHP=selected.initialHP;selected.bestDistance=math.huge
 selected.assembled=false
 local arrived=0;for _,t in ipairs(s.targets)do if t.unit==selected.target then for _,a in ipairs(t.allies)do if selected.members[a.id]and a.distance<=1100 then arrived=arrived+1 end end end end
 selected.assembled=arrived>=selected.required
 teams[team]=selected
 for i=1,5 do local a=GetTeamMember(i);if a and selected.members[a:GetPlayerID()]then a._skirmishWindow=selected end end
 Trace(b,'local_window_started',selected);return selected
end
function X.Desire(b,Fu)
 if Reserved(b,Fu)then local p=X.Active(b);if p then End(b,p,'urgent_owner_yield')end;return 0 end
 local p=Plan(b,Fu);if not p or not p.members[b:GetPlayerID()]then return 0 end
 b._skirmishWindow=p
 -- A fully admitted local cohort must win the ordinary .95 attack mode
 -- once, so the selected target/arrival check reaches this executor.
 -- Earlier urgent owners, ongoing casts and all existing safety gates still win.
 return .96
end
function X.Think(b,Fu)
 local p=X.Active(b);if not p then return false end
 if b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:NumQueuedActions()>0 then return true end
 if Reserved(b,Fu)then End(b,p,'urgent_owner_yield');return false end
 p=Plan(b,Fu);if not p or not p.members[b:GetPlayerID()]then return false end
 -- A cached plan can outlive a death/save between scheduler evaluations.
 if not SafeTarget(b,p.target,Fu)then End(b,p,'execution_target_invalid');return false end
 if not p.assembled then
  if GetUnitToUnitDistance(b,p.target)>1000 and DotaTime()>=(b._skirmishNextOrder or-1)then
   local from,to=b:GetLocation(),p.target:GetLocation();local distance=math.max(1,D(from,to));local goal=Vector(to.x+(from.x-to.x)*1000/distance,to.y+(from.y-to.y)*1000/distance,to.z)
   if IsLocationPassable and not IsLocationPassable(goal)then End(b,p,'approach_blocked');return false end
   b._skirmishNextOrder=DotaTime()+.35;b:Action_MoveToLocation(goal)
  end
  return true
 end
 if not p.announced then p.announced=true;Trace(b,'cohort_arrived',p)end
 b:SetTarget(p.target)
 if DotaTime()>=(b._skirmishNextOrder or-1)then b._skirmishNextOrder=DotaTime()+.35;b:Action_AttackUnit(p.target,true)end
 return true
end
function X.OnEnd(b)
 local p=X.Active(b);if not p then return end
 -- Engine combat may take over naturally; only this member's advisory ownership ends.
 b._skirmishWindow=nil
end
return X
