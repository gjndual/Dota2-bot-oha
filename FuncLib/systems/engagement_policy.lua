-- Shared visible identity evidence and local target evaluation; no task scheduling.
local X={};local teams={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Fake(b,u,Fu)
 local truth=require(GetScriptDirectory()..'/FuncLib/systems/illusion_identity').Read(u)
 if truth~=nil then return truth end
 if Fu.IsSuspiciousIllusion(u)then return true end
 -- Copies of our own roster cannot be an enemy original (Morphling is exempt).
 if GetSelectedHeroName(u:GetPlayerID())~='npc_dota_hero_morphling'then
  for _,id in ipairs(GetTeamPlayers(b:GetTeam()))do
   if GetSelectedHeroName(id)==u:GetUnitName()then return true end
  end
 end
 return false
end
function X.Observe(b,Fu)
 if b~=GetBot()or not b:IsAlive()then return end
 local now=DotaTime();local t=teams[b:GetTeam()]or{evidence={}};teams[b:GetTeam()]=t
 if now<(b._identityNext or -1)then return end;b._identityNext=now+.15
 local grouped={};local prior=b._identityGroups or{};local observed={}
 for _,u in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(u)and not Fake(b,u,Fu)then
   local id=u:GetPlayerID();grouped[id]=grouped[id]or{};table.insert(grouped[id],u)
   observed[id]=observed[id]or{at=now,units={}};observed[id].units[u]=true
   if u:IsCastingAbility()or u:IsUsingAbility()or u:IsChanneling()then
    t.evidence[id]={unit=u,untilTime=now+3,observed=now}
   end
  end
 end
 for id,ev in pairs(t.evidence)do
  if now>ev.untilTime or not V(ev.unit)or Fake(b,ev.unit,Fu)then t.evidence[id]=nil
  elseif grouped[id]then
   -- A newly ambiguous group invalidates pre-split evidence; current casting renews it.
   local old=prior[id];local added=false
   if old and now-old.at<1 then
    for _,u in ipairs(grouped[id])do if not old.units[u]then added=true end end
   end
   if #grouped[id]>1 and added and ev.observed<=(old and old.at or -999)then t.evidence[id]=nil end
  end
 end
b._identityGroups=observed
end
function X.Real(b,u,Fu,strict)
 if not V(u)or not u:IsHero()or u:GetTeam()==b:GetTeam()or Fake(b,u,Fu)then return false end
 if not strict then return true end
 X.Observe(b,Fu)
 local ev=teams[b:GetTeam()]and teams[b:GetTeam()].evidence[u:GetPlayerID()]
 if ev and ev.unit==u and DotaTime()<ev.untilTime then return true end
 local n=0
 for _,v in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(v)and v:GetPlayerID()==u:GetPlayerID()and not Fake(b,v,Fu)then n=n+1 end
 end
 return n<=1
end
function X.Enemies(b,loc,radius,Fu,strict)
 X.Observe(b,Fu);local out,ids={},{}
 for _,u in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if X.Real(b,u,Fu,strict)and D(u:GetLocation(),loc)<=radius and not ids[u:GetPlayerID()]then
   ids[u:GetPlayerID()]=true;out[#out+1]=u
  end
 end
 return out
end
local function Cursed(u)
 return V(u) and (u:HasModifier('modifier_winter_wyvern_winters_curse')
  or u:HasModifier('modifier_winter_wyvern_winters_curse_aura'))
end
function X.CurseAlternative(b,current,Fu)
 if not V(current)or not current:IsHero()or current:GetTeam()==b:GetTeam()
 or b:GetUnitName()=='npc_dota_hero_winter_wyvern' or not Cursed(current)then return false end
 local best,dist
 for _,u in ipairs(b:GetNearbyHeroes(math.min(900,math.max(675,b:GetAttackRange()+200)),true,BOT_MODE_NONE) or {})do
  if X.Real(b,u,Fu,false) and not Cursed(u) and not u:IsInvulnerable() and not u:IsAttackImmune()
   and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,u:GetLocation())then
   local d=GetUnitToUnitDistance(b,u)
   if not dist or d<dist then best,dist=u,d end
  end
 end
 return true,best
end
function X.FollowCurse(b,Fu)
 if b:IsChanneling() or b:IsUsingAbility() or b:IsCastingAbility() or b:IsStunned()
  or Fu.IsTaunted(b) or Fu.IsRetreating(b) or b:NumQueuedActions()>0 then return false end
 local current=b:GetAttackTarget()
 local previous=b._curseRedirect
 local now=DotaTime()
 if V(current) and not Cursed(current) and current:IsHero() then return false end
 if not Cursed(current) and Fu.IsGoingOnSomeone(b) and Cursed(b:GetTarget())then current=b:GetTarget()end
 if not Cursed(current) and previous and now<previous.untilTime then current=previous.unit end
 local blocked,target=X.CurseAlternative(b,current,Fu)
 if not blocked then b._curseRedirect=nil;return false end
 if previous and now<previous.nextOrder then return false end
 if target then
  local began=previous and previous.unit==current and previous.began or now
  b._curseRedirect={unit=current,target=target,untilTime=began+6,nextOrder=now+.35,began=began}
  b:SetTarget(target)
  if X.CurseFocus(b,Fu)then return false end
  b:Action_AttackUnit(target,false);return true
 end
 if previous then return false end
 b._curseRedirect={unit=current,untilTime=now+1,nextOrder=now+.12}
 b:Action_ClearActions(false)
 return true
end
function X.CurseFocus(b,Fu)
 local state=b._curseRedirect
 if not state or not state.target or DotaTime()>=state.untilTime or not Cursed(state.unit)
  or not V(b) or b:IsChanneling() or b:IsUsingAbility() or b:IsCastingAbility() or b:IsStunned()
  or Fu.IsTaunted(b) or Fu.IsRetreating(b) or b:NumQueuedActions()>0 or b._guardTravel or b._guardBaseArea then return nil end
 local u=state.target
 if not X.Real(b,u,Fu,false) or Cursed(u) or not Fu.CanBeAttacked(u)
  or GetUnitToUnitDistance(b,u)>b:GetAttackRange()+120
  or require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,u:GetLocation())
  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Unsafe(b,u:GetLocation()) then return nil end
 local current=b:GetAttackTarget()
 if V(current) and current:IsHero() and current~=u and not Cursed(current) then return nil end
 return u
end
function X.CurseThink(b,Fu)
 local u=X.CurseFocus(b,Fu)
 if not u then return false end
 local state=b._curseRedirect
 if not state.logged then
  state.logged=true;print('[CURSE_FOCUS] t='..DotaTime()..' pid='..b:GetPlayerID()..' target='..u:GetUnitName())
 end
 if b:GetAttackTarget()~=u or b:GetCurrentActionType()~=BOT_ACTION_TYPE_ATTACK then
  local now=DotaTime()
  if now>=(state.nextFocusOrder or -1)then
   state.nextFocusOrder=now+.4
   b:SetTarget(u);b:Action_AttackUnit(u,false)
  end
 end
 return true
end
-- Actual public save windows. These queries choose local targets; they do not own travel.
local function SaveLeft(t,name)
 if not t:HasModifier(name)then return 0 end
 local i=t:GetModifierByName(name)
 if i and i>=0 then return math.max(0,t:GetModifierRemainingDuration(i))end
 return .25
end
function X.SavedKind(t)
 if not V(t)or not t:IsHero()then return end
 if t:HasModifier('modifier_abaddon_borrowed_time')then return'heals',SaveLeft(t,'modifier_abaddon_borrowed_time')end
 if t:HasModifier('modifier_dazzle_shallow_grave')then return'grave',SaveLeft(t,'modifier_dazzle_shallow_grave')end
 if t:HasModifier('modifier_oracle_false_promise_timer')then return'delayed',SaveLeft(t,'modifier_oracle_false_promise_timer')end
end
function X.SavedAlternative(b,current,Fu,range,spell)
 if not V(current)or not current:IsHero()or current:GetTeam()==b:GetTeam()or not X.SavedKind(current)then return nil end
 range=math.min(1200,range or math.max(700,b:GetAttackRange()+200))
 local best,score
 for _,u in ipairs(b:GetNearbyHeroes(range,true,BOT_MODE_NONE)or{})do
  if u~=current and X.Real(b,u,Fu,true)and not u:IsInvulnerable()and not X.SavedKind(u)
   and (spell and Fu.CanCastOnNonMagicImmune(u)or not spell and not u:IsAttackImmune())
   and GetUnitToUnitDistance(b,u)<=range
   and(not Cursed(u)or b:GetUnitName()=='npc_dota_hero_winter_wyvern')
   and not require(GetScriptDirectory()..'/FuncLib/systems/nightmare_policy').Protected(b,u)
   and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,u:GetLocation())
   and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Unsafe(b,u:GetLocation())then
   local value=(u:IsChanneling()and 180 or 0)+(u:GetAttackTarget()==b and 60 or 0)
    +(1-u:GetHealth()/math.max(1,u:GetMaxHealth()))*80-GetUnitToUnitDistance(b,u)*.15
   if not score or value>score then best,score=u,value end
  end
 end
 return best
end
local function SavedBusy(b,Fu)
 return b~=GetBot()or not b:IsAlive()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsHexed()or b:NumQueuedActions()>0 or Fu.IsRetreating(b)or Fu.IsTaunted(b)
  or b._guardTravel or b._guardBaseArea or b._ohaProphetFlight or b._enigmaCombo or b._invokerPlan or b._puckPlan or b._facingCast
end
function X.SavedFocus(b,current,Fu)
 if not V(current)or not current:IsHero()or current:GetTeam()==b:GetTeam()or not X.SavedKind(current)then return current end
 if SavedBusy(b,Fu)then return current end
 -- Keep the control target available when it is channeling and no better local victim exists.
 return X.SavedAlternative(b,current,Fu)or current
end
function X.SavedDamageAllowed(b,t,a,Fu,damage)
 if not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam()then return true end
 local kind=X.SavedKind(t);if not kind then return true end
 -- Dagon is instantaneous: only actual removal ends the conversion/death-floor veto.
 if kind=='heals'then return false end
 local range=a and a:GetCastRange()or b:GetAttackRange()+100
 if X.SavedAlternative(b,t,Fu,range,a)then return false end
 -- False Promise banks damage; it is not invulnerability. Grave may still be damaged
 -- meaningfully, but do not spend a burst item on a target already at its death floor.
 if kind=='grave'and t:GetHealth()<=math.max(100,(damage or 0)*.15)then return false end
 return true
end
function X.FollowSavedTarget(b,Fu)
 if SavedBusy(b,Fu)or not Fu.IsGoingOnSomeone(b)then return false end
 if b._humanPingFocus and require(GetScriptDirectory()..'/FuncLib/systems/human_ping_focus').Target(b,Fu)then return false end
 local now=DotaTime();local prior=b._savedTargetHandoff
 local current=b:GetAttackTarget()or b:GetTarget();local kind=X.SavedKind(current)
 if not kind then
  -- A brief valid-focus frame must not erase the existing order cooldown.
  if prior and now>=prior.nextOrder then b._savedTargetHandoff=nil end
  return false
 end
 if prior and prior.from==current and now<prior.nextOrder then return false end
 local nextTarget=X.SavedAlternative(b,current,Fu)
 if nextTarget then
  b._savedTargetHandoff={from=current,to=nextTarget,nextOrder=now+.3}
  b:SetTarget(nextTarget);b:Action_AttackUnit(nextTarget,false)
  print('[SAVED_TARGET] t='..now..' pid='..b:GetPlayerID()..' phase=local_alternative from='..current:GetUnitName()..' to='..nextTarget:GetUnitName())
 elseif kind=='heals'then
  b._savedTargetHandoff={from=current,nextOrder=now+.75}
  b:SetTarget(nil)
  if b:GetAttackTarget()==current then b:Action_ClearActions(false)end
  print('[SAVED_TARGET] t='..now..' pid='..b:GetPlayerID()..' phase=stop_conversion_feed')
 end
 return false -- Leave ordinary item/skill evaluation and all macro owners running.
end

function X.Resolve(b,current,Fu)
 if not V(current)or not current:IsHero()or current:GetTeam()==b:GetTeam()then return current end
 local cursed,alternate=X.CurseAlternative(b,current,Fu)
 if cursed then return alternate end
 local saved=X.SavedFocus(b,current,Fu);if saved~=current then return saved end
 X.Observe(b,Fu)
 local ev=teams[b:GetTeam()]and teams[b:GetTeam()].evidence[current:GetPlayerID()]
 if ev and V(ev.unit)and DotaTime()<ev.untilTime and ev.unit~=current
  and GetUnitToUnitDistance(b,ev.unit)<=math.max(700,b:GetAttackRange()+250)then return ev.unit end
 if Fake(b,current,Fu)then
  local chosen,score
  for _,u in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
   if X.Real(b,u,Fu,true)and not u:IsInvulnerable()and not u:IsAttackImmune()then
    local d=GetUnitToUnitDistance(b,u)
    if d<=math.max(700,b:GetAttackRange()+200)then
     local value=(u:IsChanneling()and 600 or 0)+(u:GetAttackTarget()==b and 150 or 0)-d
     if not score or value>score then chosen,score=u,value end
    end
   end
  end
  if chosen then return chosen end
 end
 return current
end
function X.Focus(b,current,range,Fu)
 if not Fu.IsGoingOnSomeone(b)or Fu.IsRetreating(b)then return current end
 local function Score(u)
  if not X.Real(b,u,Fu,true)or u:IsInvulnerable()or u:IsAttackImmune()
   or D(b:GetLocation(),u:GetLocation())>range or not Fu.CanCastOnNonMagicImmune(u)then return nil end
  if u:HasModifier('modifier_abaddon_borrowed_time')or u:HasModifier('modifier_dazzle_shallow_grave')then return nil end
  local d=GetUnitToUnitDistance(b,u);local friends,foes=0,0
  for _,a in ipairs(b:GetNearbyHeroes(1600,false,BOT_MODE_NONE)or{})do
   if V(a)and a~=b and not a:IsIllusion()and not a:IsStunned()and D(a:GetLocation(),u:GetLocation())<850 then friends=friends+1 end
  end
  foes=#X.Enemies(b,u:GetLocation(),750,Fu,false)
  local towers=u:GetNearbyTowers(850,false)or{}
  local damage=b:GetEstimatedDamageToTarget(true,u,2.5,DAMAGE_TYPE_PHYSICAL)
  if #towers>0 and friends<2 and damage<u:GetHealth()*1.15 then return nil end
  if foes>friends+2 and damage<u:GetHealth()*1.15 then return nil end
  return damage/math.max(200,u:GetHealth())*300-d*.15+(u:IsChanneling()and 200 or 0)
   +(u:GetAttackTarget()==b and 45 or 0)-math.max(0,foes-friends-1)*85
 end
 local score=Score(current);local best=score and current or nil
 for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,range),true,BOT_MODE_NONE)or{})do
  local v=Score(u)
  if v and(not score or v>score+80)then best,score=u,v end
 end
 return best
end
-- Never pull distant teammates into a fight. Only supplement an existing nearby exchange.
function X.SupportTarget(b,range,Fu)
 if Fu.IsRetreating(b)or b:GetHealth()/math.max(1,b:GetMaxHealth())<.4 then return nil end
 local own=b:GetAttackTarget();if V(own)and own:IsHero()then return nil end
 for _,a in ipairs(b:GetNearbyHeroes(1400,false,BOT_MODE_NONE)or{})do
  if a~=b and V(a)and not a:IsIllusion()and a:WasRecentlyDamagedByAnyHero(1.2)then
   local target=a:GetAttackTarget();if not V(target)then target=a:GetTarget()end
   if X.Real(b,target,Fu,true)and GetUnitToUnitDistance(b,target)<=range
    and #X.Enemies(b,a:GetLocation(),800,Fu,false)<=3 then return target end
  end
 end
end
-- Transport/capture retains its own cancellation and arrival policy.
local transportChannel={item_tpscroll=true,item_travel_boots=true,item_travel_boots_2=true,
 ability_teleport=true,abyssal_underlord_portal_warp=true,twin_gate_portal_warp=true,
 tinker_keen_teleport=true,lone_druid_spirit_bear_return=true,
 templar_assassin_hidden_gates=true,templar_assassin_trap_teleport=true,
 ability_capture=true,ability_lamp_use=true}
-- Hand a new immediate channel to the execution hold before native mode Think
-- can cancel it between two desire polls. This lease is local and expires quickly.
local channelOrders={Action_UseAbility=true,Action_UseAbilityOnEntity=true,Action_UseAbilityOnLocation=true}
local queuedChannels={ActionQueue_UseAbility=true,ActionQueue_UseAbilityOnEntity=true,ActionQueue_UseAbilityOnLocation=true,ActionPush_UseAbility=true,ActionPush_UseAbilityOnEntity=true,ActionPush_UseAbilityOnLocation=true}
local function SilenceBlocks(b,a)local item=a.IsItem and a:IsItem();return item and b:IsMuted()or not item and b:IsSilenced()end
local function DropPending(b)b._ohaPendingChannel=nil;return false end
function X.PendingChannel(b)
 local s=b._ohaPendingChannel;if not s then return false end
 if not b:IsAlive()or DotaTime()>s.expires then return DropPending(b)end
 if not s.ability or s.ability:IsNull()then return DropPending(b)end
 -- Only an unstarted projectile-specific Phase depends on a still-incoming
 -- native packet. A hit, disjoint or expired packet must not spend Phase later.
 if s.projectilePlan and not s.executed then
  local plan=s.projectilePlan;local live=false
  if b._puckPlan==plan and plan.projectileAbility and not plan.projectileAbility:IsNull()then
   local name=plan.projectileAbility:GetName()
   for _,p in pairs(b:GetIncomingTrackingProjectiles()or{})do
    if p.is_attack==false and p.location and p.ability and not p.ability:IsNull()
     and p.ability:GetName()==name then live=true;break end
   end
  end
  if not live then
   if b._puckPlan==plan then b._puckPlan=nil end
   if b._copiedHeroPlans and b._copiedHeroPlans._puckPlan==plan then b._copiedHeroPlans._puckPlan=nil end
   return DropPending(b)
  end
 end
 if s.queued and s.action:find('OnEntity',1,true)and(not s.target or s.target:IsNull()or not s.target:IsAlive()or not s.target:CanBeSeen())then return DropPending(b)end
 if s.executed or(s.queued and not s.batch)then
  local a=b:GetCurrentActiveAbility()
  if a==s.ability and(b:IsChanneling()or a:IsInAbilityPhase())then return DropPending(b)end
  if b:IsStunned()or b:IsHexed()or SilenceBlocks(b,s.ability)then return DropPending(b)end
  return true
 end
 local a=s.ability
 if a:IsNull()or not a:IsActivated()or a:IsHidden()or not a:IsFullyCastable()
  or b:IsStunned()or b:IsHexed()or SilenceBlocks(b,a)or b:IsInvulnerable()then return DropPending(b)end
 if s.action=='Action_UseAbilityOnEntity'and(not s.target or s.target:IsNull()
  or not s.target:IsAlive()or not s.target:CanBeSeen())then return DropPending(b)end
 return true
end
function X.ChannelOriginMode(b,expected)
 local s=b._ohaChannelOrigin
 if s and s.ability and not s.ability:IsNull()and DotaTime()<=s.expires and s.ability==b:GetCurrentActiveAbility()
  and s.ability:GetName()==expected and b:IsChanneling()then return s.mode end
 b._ohaChannelOrigin=nil;return nil
end
local function QueueFrame(b,action,a,target)
 local q=b._ohaQueueFrame;local now=DotaTime()
 if not q or q.at~=now then q={at=now,empty=b:NumQueuedActions()==0,orders={}};b._ohaQueueFrame=q end
 q.orders[#q.orders+1]={action=action,a=a,target=target}
 return q
end
function X.QueueDelay(b,delay)
 if b~=GetBot()or not b:IsHero()or b:IsIllusion()then return false end
 local s=b._ohaPendingChannel
 if s and s.replaying then return false end
 if s and s.batch and not s.executed then s.orders[#s.orders+1]={action='ActionQueue_Delay',a=delay};return true end
 QueueFrame(b,'ActionQueue_Delay',delay);return false
end
function X.DeferChannel(b,action,a,target)
 local queued=action:find('ActionQueue_',1,true)==1
 local pushed=action:find('ActionPush_',1,true)==1
 if b~=GetBot()or not(channelOrders[action]or queuedChannels[action])or not a or a:IsNull()
  or not b:IsHero()or b:IsIllusion()or not b:IsAlive()then return false end
 if a:GetName()=='queenofpain_sonic_wave'and action:find('OnLocation',1,true)
  and not require(GetScriptDirectory()..'/FuncLib/systems/qop_spell_tactics').AllowWave(b,a,target,require(GetScriptDirectory()..'/FuncLib/func_utils'))then return true end
 if a:GetName()=='queenofpain_scream_of_pain'and not action:find('OnEntity',1,true)and not action:find('OnLocation',1,true)
  and not require(GetScriptDirectory()..'/FuncLib/systems/qop_spell_tactics').ScreamProductive(b,a,require(GetScriptDirectory()..'/FuncLib/func_utils'))then return true end
 -- This shared immediate-order guard follows the actual skill on copied/stolen owners too.
 if action=='Action_UseAbility'and a:GetName()=='gyrocopter_rocket_barrage'
  and not require(GetScriptDirectory()..'/FuncLib/systems/rocket_barrage_tactics').CanOrder(b,a)then return true end
 if not require(GetScriptDirectory()..'/FuncLib/systems/dragon_form_window').AllowCast(b,a)then return true end
 if a:GetName()=='queenofpain_blink'and action:find('OnLocation',1,true)
  and require(GetScriptDirectory()..'/FuncLib/systems/qop_blink_tactics').BlockOrder(b,require(GetScriptDirectory()..'/FuncLib/func_utils'),a,target)then return true end
 local s=b._ohaPendingChannel
 if a:GetName()=='warlock_upheaval'then
  local plan=require(GetScriptDirectory()..'/FuncLib/systems/upheaval_tactics')
  if not action:find('OnLocation',1,true)then return true end
  local point=plan.Point(b,a,target)
  if not plan.CanStart(b,require(GetScriptDirectory()..'/FuncLib/func_utils'),a,point)then return true end
  if point~=target then b[action](b,a,point);return true end
  plan.Record(b,action,a,target)
 end
 if not transportChannel[a:GetName()]and require(GetScriptDirectory()..'/FuncLib/systems/charged_release').BlockNewChannel(b,a)then
  if s then DropPending(b)end
  if DotaTime()>=(b._brewChannelGuardNext or-1)then b._brewChannelGuardNext=DotaTime()+1;print('[CHARGED_CHANNEL] phase=not_started_before_expiry pid='..b:GetPlayerID()..' spell='..a:GetName())end
  return true
 end
 if s and s.replaying then return false end
 if s and s.executed and s.ability==a and s.action==action then return false end
 if s and s.batch and not s.executed and queued then
  s.orders[#s.orders+1]={action=action,a=a,target=target};return true
 end
 local q=queued and QueueFrame(b,action,a,target)
 if(not queued and(b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0))
  or b:IsStunned()or b:IsHexed()or SilenceBlocks(b,a)or b:IsInvulnerable()
  or not a:IsActivated()or a:IsHidden()or not a:IsFullyCastable()or a:GetChannelTime()<=0 then
  -- A separately accepted immediate ability supersedes an unstarted batch.
  if s and not s.executed and not queued and a:GetChannelTime()<=0 then DropPending(b)end
  return false
 end
 local name=a:GetName();if transportChannel[name]then return false end
 -- Projectile-triggered Phase already owns a bounded local Puck plan, with
 -- pre-cast foot-order and native channel protection. A WARD-mode handoff is
 -- too slow for a disjointable bolt already in flight (N269). Non-dodgeable
 -- spells require the original stable channel handoff (N270); no other
 -- channel is exempt.
 local phase=b._puckPlan
 if action=='Action_UseAbility'and name=='puck_phase_shift'and b._puckOwnOrder
  and phase and phase.escape and phase.projectileAbility and phase.projectileDodgeable==true and not s
  and phase.deadline>DotaTime()and phase.deadline<=DotaTime()+a:GetChannelTime()+1.25
  and b:GetAbilityByName('puck_phase_shift')==a then
  b._ohaChannelOrigin={ability=a,mode=b:GetActiveMode(),expires=phase.deadline}
  return false
 end
 if action:find('OnEntity',1,true)or action:find('OnLocation',1,true)then
  local p=action:find('OnEntity',1,true)and target and target:GetLocation()or target
  local range=a:GetCastRange()
  if not p or range>0 and GetUnitToLocationDistance(b,p)>range+8 then return false end
 end
 if s and X.PendingChannel(b)then return not queued end
 local orders
 if queued and q.empty and not b:IsUsingAbility()and not b:IsCastingAbility()and not b:IsChanneling()then
  -- The entire current-frame prefix has not executed yet. Move it together,
  -- otherwise the old native mode's OnEnd can discard the rest of the queue.
  orders=q.orders;b:Action_ClearActions(false)
  if b:NumQueuedActions()>0 then return false end
 end
 b._ohaChannelOrigin={ability=a,mode=b:GetActiveMode(),expires=DotaTime()+a:GetChannelTime()+1.25}
 b._ohaPendingChannel={ability=a,action=action,target=target,expires=DotaTime()+.65,
  queued=queued,originMode=b:GetActiveMode(),batch=orders~=nil,orders=orders,
  projectilePlan=not queued and action=='Action_UseAbility'and name=='puck_phase_shift'and b._puckOwnOrder and phase and phase.projectileAbility and phase or nil}
 return not queued or orders~=nil
end
-- Declare a channel-containing combo before its first queued prefix starts.
-- Native queues can start a prefix immediately within the same Lua call.
function X.BeginChannelSequence(b,a)
 if b~=GetBot()or b:NumQueuedActions()>0 or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsChanneling()or X.PendingChannel(b)then return false end
 b._ohaQueueFrame=nil
 if not X.DeferChannel(b,'ActionQueue_UseAbility',a)then return false end
 local s=b._ohaPendingChannel
 if not s or not s.batch then return false end
 s.orders={};return true
end
function X.RunPendingChannel(b)
 if not X.PendingChannel(b)then return false end
 local s=b._ohaPendingChannel
 if s.executed or(s.queued and not s.batch)then return true end
 if b:GetActiveMode()~=BOT_MODE_WARD then return true end
 s.executed=true;s.expires=DotaTime()+(s.batch and 1 or .3)
 if s.batch then
  s.replaying=true
  local ok,err=pcall(function()
   for _,o in ipairs(s.orders)do
    if o.action=='ActionQueue_Delay'then b:ActionQueue_Delay(o.a)
    elseif o.action:find('OnEntity',1,true)or o.action:find('OnLocation',1,true)then b[o.action](b,o.a,o.target)
    else b[o.action](b,o.a)end
   end
  end)
  s.replaying=nil;if not ok then DropPending(b);error(err)end
 elseif s.action=='Action_UseAbility'or s.action=='ActionPush_UseAbility'then b[s.action](b,s.ability)
 else b[s.action](b,s.ability,s.target)end
 return true
end
function X.ChannelProtected(b,action)
 if X.PendingChannel(b)then return action=='Action_ClearActions'or action:find('Move',1,true)~=nil or action:find('Attack',1,true)~=nil end
 local channel=b:IsChanneling()
 local a=b:GetCurrentActiveAbility();if not a then return false end
 if not channel and(not a.IsInAbilityPhase or not a:IsInAbilityPhase()or a:GetChannelTime()<=0)then return false end
 local name=a:GetName()
 if transportChannel[name]or b._ohaChannelCancel==a then return false end
 -- Some upgrades permit walking during a channel; attacks and clearing still cancel it.
 if channel and name=='crystal_maiden_freezing_field'and a:GetSpecialValueInt('can_move')>0
  and(action=='Action_MoveToLocation'or action=='Action_MoveDirectly'
   or action=='ActionPush_MoveToLocation'or action=='ActionQueue_MoveToLocation')then return false end
 return action=='Action_ClearActions'or action:find('Move',1,true)~=nil or action:find('Attack',1,true)~=nil
end
-- A hero's existing explicit stop decision may cancel only its own named channel.
-- Keep the clear and retreat order together: native channel state may update next frame.
function X.CancelChannel(b,expected,stop,goal)
 if b~=GetBot()or not b:IsChanneling()then return false end
 local a=b:GetCurrentActiveAbility();if not a or a:GetName()~=expected then return false end
 local previous=b._ohaChannelCancel;b._ohaChannelCancel=a
 local ok,err=pcall(function()
  b:Action_ClearActions(stop)
  if goal then b:Action_MoveToLocation(goal)end
 end)
 b._ohaChannelCancel=previous
 if not ok then error(err)end
 return true
end

function X.MayChannel(b,Fu)
 if b:IsMagicImmune()then return true end
 local exposedAlly=false
 for _,a in ipairs(b:GetNearbyHeroes(500,false,BOT_MODE_NONE)or{})do
  if a~=b and V(a)and a:IsChanneling()then exposedAlly=true end
 end
 if not exposedAlly then return true end
 for _,e in ipairs(X.Enemies(b,b:GetLocation(),900,Fu,true))do
  if e:GetUnitName()=='npc_dota_hero_naga_siren'and not Fu.IsDisabled(e)then
   local slot=b:FindItemSlot('item_black_king_bar');local a=slot>=0 and slot<=5 and b:GetItemInSlot(slot)
   return a and a:IsFullyCastable()or false
  end
 end
 return true
end
function X.PrepareUltimate(b,Fu,ultimate)
 if b:IsMagicImmune()then return false end
 local enemies=X.Enemies(b,b:GetLocation(),1100,Fu,true)
 if #enemies==0 then return false end
 for _,name in ipairs({'item_black_king_bar','item_glimmer_cape'})do
  local i=b:FindItemSlot(name);local item=i>=0 and i<=5 and b:GetItemInSlot(i)or nil
  if item and item:IsFullyCastable()and (not ultimate or b:GetMana()>=item:GetManaCost()+ultimate:GetManaCost())
   and(name~='item_glimmer_cape'or not b:IsInvisible())then
   if name=='item_glimmer_cape'then
    if DotaTime()<(b._ultimateGlimmerUntil or -1)then return false end
    b._ultimateGlimmerUntil=DotaTime()+4;b:Action_UseAbilityOnEntity(item,b)
   else b:Action_UseAbility(item)end
   return true
  end
 end
 return false
end

for name,fallback in pairs({BeginChannelSequence=function()return false end,QueueDelay=function()return false end,PendingChannel=function()return false end,DeferChannel=function()return false end,RunPendingChannel=function()return false end,ChannelOriginMode=function()end,Observe=function()end,Real=function()return false end,Enemies=function()return{}end,Resolve=function(_,t)return t end,Focus=function(_,t)return t end,SupportTarget=function()end,ChannelProtected=function()return false end,CancelChannel=function()return false end,PrepareUltimate=function()return false end,MayChannel=function()return true end})do
 local raw=X[name];X[name]=function(b,...)
  local ok,a,d=pcall(raw,b,...);if ok then return a,d end
  if b and DotaTime()>=(b._engagement_policyErrorNext or -1)then
   b._engagement_policyErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=engagement_policy function='..name..' error='..tostring(a))
  end
  return fallback(b,...)
 end
end
-- The current native Bot point primitive leaves Aether Remnant's vector endpoint
-- at world origin. Place the watcher beyond the intended target along that ray.
-- This applies by ability name, including legally copied/stolen casts.
function X.RemnantPoint(b,a,p)
 if not a or not a.GetName or a:GetName()~='void_spirit_aether_remnant'then return p end
 if not p or type(p.x)~='number'or type(p.y)~='number'then return nil end
 if math.floor(a:GetBehavior()/1073741824)%2~=1 then return p end
 local range=a:GetCastRange()
 local watch=a:GetSpecialValueInt('remnant_watch_distance')
 local speed=a:GetSpecialValueInt('projectile_speed');if speed<=0 then speed=900 end
 local delay=a:GetSpecialValueFloat('activation_delay')+a:GetCastPoint()
 local target,best
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 for _,u in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if X.Real(b,u,Fu,true)and not u:IsInvulnerable()and not u:IsMagicImmune()then
   local distance=D(p,u:GetLocation())
   if distance<500 and(not best or distance<best)then target,best=u,distance end
  end
 end
 local here=b:GetLocation();local intended=p
 -- Travel to the watcher is part of the activation horizon; predicting just
 -- the 0.4s activation delay leaves a moving target behind the watch line.
 for pass=1,2 do
  if target then intended=require(GetScriptDirectory()..'/FuncLib/systems/ground_timing').Predict(target,delay+D(here,intended)/speed)end
 end
 local length=math.sqrt(intended.x*intended.x+intended.y*intended.y)
 local dx,dy=1,0;if length>1 then dx,dy=intended.x/length,intended.y/length end
 for _,offset in ipairs({160,100,60,30})do
  if watch>=offset+30 then
   local q=Vector(intended.x+dx*offset,intended.y+dy*offset,intended.z)
   if D(here,q)<=range then return q end
  end
 end
 -- Do not issue a known wrongly facing vector cast at the range edge.
 return false
end

return X
