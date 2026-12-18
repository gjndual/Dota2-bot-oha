-- Objective assessment only; all movement remains in the existing Roshan mode.
-- Uses visible boss stats and nearby ready bodies, never the whole-map DPS sum.
-- Estimates are deliberately conservative; actual HP/progress still abort the attempt.
local X={revision=5};local cache={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function EvaluateSubset(s)
 if not s.visible or s.bossHP<=0 then return {ready=false,reason='boss_unobserved'}end
 local rows={};local dps=0
 for _,a in ipairs(s.allies or{})do
  if not a.reserved and a.distance<=2200 and a.arrival<=8 and a.hp>=a.maxHP*(a.committed and .4 or .6) and a.rate>0 then rows[#rows+1]=a end
 end
 if #rows==0 then return {ready=false,reason='no_local_ready_body'}end
 local killTime
 for t=1,s.limit do
  local damage=0
  for _,a in ipairs(rows)do
   local duration=math.max(0,t-a.arrival);local hits=math.floor(duration/a.interval)
   -- Fury stacks are capped for the forecast, and no uncast Overpower/Enrage is credited.
   local stacks=math.min(16,hits);local bonus=(stacks>1 and (stacks-1)*stacks/2 or 0)+math.max(0,hits-16)*15
   damage=damage+a.rate*duration+(a.furyHit or 0)*bonus
  end
  damage=damage*.8-(s.regen or 0)*t
  if damage>=s.bossHP then killTime=t;dps=damage/t;break end
 end
 if not killTime then return {ready=false,reason='damage_window_too_long',count=#rows}end
 local tank
 for _,a in ipairs(rows)do
  -- Do not pool five health bars as though perfect aggro swapping were guaranteed.
  local reserve=a.hp-a.maxHP*.35
  local loss=math.max(0,a.incoming-math.max(0,a.regen or 0))*killTime
  if reserve>loss and (not tank or reserve-loss>tank.margin)then tank={id=a.id,margin=reserve-loss}end
 end
 if not tank then return {ready=false,reason='no_safe_tank',count=#rows,killTime=killTime}end
 local members={};for _,a in ipairs(rows)do members[a.id]=true end
 return {ready=true,reason='local_capability',count=#rows,killTime=killTime,dps=dps,tank=tank.id,members=members}
end
-- Enumerate at most31 subsets of five real bodies, smallest cohort first.
-- Do not require every nearby farmer to enter when one/two can safely finish.
function X.Evaluate(s)
 if not s.visible or s.bossHP<=0 then return {ready=false,reason='boss_unobserved'}end
 local candidates={};for _,a in ipairs(s.allies or{})do
  if not a.reserved and a.distance<=2200 and a.arrival<=8 and a.hp>=a.maxHP*(a.committed and .4 or .6)and a.rate>0 then candidates[#candidates+1]=a end
 end
 table.sort(candidates,function(a,b)return a.id<b.id end)
 local last={ready=false,reason='no_local_ready_body'}
 for size=1,#candidates do
  local best
  local function Visit(index,chosen)
   if #chosen==size then
    local sub={visible=s.visible,bossHP=s.bossHP,regen=s.regen,limit=s.limit,allies=chosen};local r=EvaluateSubset(sub);last=r
    if r.ready and(not best or r.killTime<best.killTime)then best=r end;return
   end
   for i=index,#candidates do chosen[#chosen+1]=candidates[i];Visit(i+1,chosen);chosen[#chosen]=nil end
  end
  Visit(1,{})
  if best then return best end
 end
 return last
end
-- A Roshan bash is a short loss of attacks, not a departing team member.
-- Keep only an already native-started local cohort for one bounded interval;
-- forecast the full lost attack time and preserve every real emergency guard.
local function BossStunGrace(a,boss)
 local w=a._roshanWindow;local now=DotaTime()
 if not a:IsStunned()then if w and w.stunSince then w.stunSince[a:GetPlayerID()]=nil end;return false end
 if not w or w.finished or now>=w.deadline or w.target~=boss or not w.members[a:GetPlayerID()]
  or not V(boss)or not boss:CanBeSeen()or GetUnitToUnitDistance(a,boss)>600
  or boss:GetAttackTarget()~=a or a:WasRecentlyDamagedByAnyHero(3)then return false end
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Body(e)and e:GetTeam()~=a:GetTeam()and e:CanBeSeen()and GetUnitToUnitDistance(a,e)<1400 then return false end
 end
 w.stunSince=w.stunSince or{};local id=a:GetPlayerID();w.stunSince[id]=w.stunSince[id]or now
 return now-w.stunSince[id]<=2.25
end
local function Reserved(a,Fu,boss)
 local now=DotaTime();local grace=BossStunGrace(a,boss)
 return a:IsInvulnerable()or a:IsStunned()and not grace or a:IsHexed()or a:IsDisarmed()or a:IsChanneling()or a:WasRecentlyDamagedByAnyHero(3)
  or a._watcherPass and now<(a._watcherPass.deadline or -1)
  or a._lanePull and DotaTime()<(a._lanePull.deadline or -1)
  or Fu.IsRetreating(a)or Fu.IsDefending(a)or a._guardTravel or a._guardBaseArea or a._counterTask or a._campStack
  or a._earlyLotus and a._earlyLotus.active or a._wisdomOnce and a._wisdomOnce.active
  or a._skirmishWindow and not a._skirmishWindow.finished and now<a._skirmishWindow.deadline
  or a._battleExit and now<(a._battleExit.untilTime or-1)
  or a._escapeHandoff and now<(a._escapeHandoff.untilTime or-1)
  or a:HasModifier('modifier_teleporting')
end
function X.Assess(b,boss,Fu,profile)
 if not V(boss)or not boss:CanBeSeen()then return {ready=false,reason='boss_unobserved'}end
 if Reserved(b,Fu,boss)then return {ready=false,reason='urgent_actor_owner'}end
 local id,now=b:GetPlayerID(),DotaTime();local old=cache[b:GetPlayerID()]
 local window=b._roshanWindow
 if not(window and not window.finished and now<window.deadline and window.target==boss and window.members[id])then window=nil end
 -- One native-started cohort owns this boss. Another caller cannot replace
 -- its membership merely because a different subset forecasts a faster kill.
 if not window then for _,a in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  local w=a._roshanWindow
  if w and not w.finished and now<w.deadline and w.target==boss then return {ready=false,reason='other_native_cohort_active'}end
 end end
 if old and old.boss==boss and old.window==window and now-old.at<.5 then return old.result end
 local s={visible=true,bossHP=boss:GetHealth(),regen=boss:GetHealthRegen(),limit=profile.id=='turbo'and 40 or 50,allies={}}
 local campaign=require(GetScriptDirectory()..'/FuncLib/systems/push_campaign')
 for _,a in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if Body(a)and a:GetTeam()==b:GetTeam()and(not window or window.members[a:GetPlayerID()])and(a:IsBot()or a:GetAttackTarget()==boss)then
   local d=GetUnitToUnitDistance(a,boss)
   if d<=2200 then
    local interval=math.max(.2,a:GetSecondsPerAttack())
    local committed=Fu.IsDoingRoshan(a)and(a:GetAttackTarget()==boss or a:GetTarget()==boss)
    local arrival=math.max(0,d-math.max(150,a:GetAttackRange()))/math.max(200,a:GetCurrentMovementSpeed())
    local fury=a:GetAbilityByName('ursa_fury_swipes');local extra=0
    if fury and fury:GetLevel()>0 and not a:HasModifier('modifier_break')and not a:HasModifier('modifier_item_silver_edge_debuff')and not a:HasModifier('modifier_viper_nethertoxin')then extra=boss:GetActualIncomingDamage(fury:GetSpecialValueInt('damage_per_stack'),DAMAGE_TYPE_PHYSICAL)end
    s.allies[#s.allies+1]={id=a:GetPlayerID(),distance=d,arrival=arrival+(a:IsStunned()and BossStunGrace(a,boss)and 2.25 or 0),hp=a:GetHealth(),maxHP=a:GetMaxHealth(),
     rate=boss:GetActualIncomingDamage(a:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)/interval,interval=interval,furyHit=extra,
     incoming=a:GetActualIncomingDamage(boss:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)/math.max(.2,boss:GetSecondsPerAttack())*1.25,
     regen=a:GetHealthRegen(),committed=committed,reserved=Reserved(a,Fu,boss)or not committed and(a:IsUsingAbility()or a:IsCastingAbility())or campaign.HasCommitment and campaign.HasCommitment(a)}
   end
  end
 end
 local result
 if window then
  -- Re-evaluate the SAME bodies with the unchanged damage/tank model. Loss
  -- of any member releases the attempt; never credit an uncommitted substitute.
  result=EvaluateSubset(s)
  if result.ready then
   if result.count~=#window.bodies then result={ready=false,reason='cohort_member_unavailable'}
   else for pid in pairs(window.members)do if not result.members[pid]then result={ready=false,reason='cohort_member_unavailable'};break end end end
  end
 else result=X.Evaluate(s)end
 cache[id]={at=now,boss=boss,window=window,result=result};return result
end
-- A bounded local look into the pit may acquire the visible handle; this is not
-- permission to start hitting an unseen boss or summon distant allies.
function X.CanProbe(b,loc,Fu)
 local _,_,rest=Fu.GetCurrentRoshanLocation();if rest then return false end
 if Reserved(b,Fu,nil)or b:GetLevel()<10 or Fu.IsLaning(b)or b:GetHealth()<b:GetMaxHealth()*.75 or GetUnitToLocationDistance(b,loc)>1800 then return false end
 local campaign=require(GetScriptDirectory()..'/FuncLib/systems/push_campaign')
 local owned=b._roshanProbe and DotaTime()<b._roshanProbe.deadline and b:GetActiveMode()==BOT_MODE_ROSHAN
 if not owned and campaign.HasCommitment and campaign.HasCommitment(b)then return false end
 for _,e in ipairs(b:GetNearbyHeroes(1100,true,BOT_MODE_NONE)or{})do if Body(e)and e:CanBeSeen()then return false end end
 if owned then return true end -- actual selected executor retains its original finite sight budget
 local n=0;for _,a in ipairs(Fu.GetAlliesNearLoc(loc,1800)or{})do if Body(a)and a:GetTeam()==b:GetTeam()and not Reserved(a,Fu,nil)and a:GetHealth()>a:GetMaxHealth()*.6 then n=n+1 end end
 local fury=b:GetAbilityByName('ursa_fury_swipes')
 return n>=2 or fury and fury:GetLevel()>=4
end
return X
