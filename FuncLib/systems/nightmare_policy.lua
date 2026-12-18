-- Local Nightmare value and visible, actual allied sleep ownership.
-- No mode desires, travel tasks, enemy cooldown reads or new attack timing.
local X={};local teams={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Real(b,u)return V(u)and u:IsHero()and u:CanBeSeen()and u:GetTeam()~=b:GetTeam()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Left(t)local i=t:GetModifierByName('modifier_bane_nightmare');return i and i>=0 and math.max(0,t:GetModifierRemainingDuration(i))or 0 end
local function Manual(b,t)
 local m=b._humanPingFocus
 return b._humanPingOwnOrder or m and m.target==t and GameTime()<m.expires and b:GetActiveMode()==BOT_MODE_ASSEMBLE and not b._objectiveRegroupOwns
end
function X.Observe(b)
 local actor=GetBot();if not V(actor)or not actor:IsHero()or b:GetTeam()~=actor:GetTeam()then return end
 local now=DotaTime();local state=teams[b:GetTeam()]or{records={}};teams[b:GetTeam()]=state
 if now<(state.next or-1)then return end;state.next=now+.08
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if V(u)and u:CanBeSeen()and not u:IsIllusion()and(u:IsCastingAbility()or u:IsUsingAbility())then
   local a=u:GetCurrentActiveAbility()
   if a and a:GetName()=='bane_nightmare'and u.GetAbilityTarget then
    local t=u:GetAbilityTarget()
    if Real(b,t)then
     local prior=state.records[t]
     if not prior and not t:HasModifier('modifier_bane_nightmare')then
      state.records[t]={caster=u,at=now,observed=now}
     elseif prior and prior.caster==u then prior.observed=now
     elseif prior and prior.caster~=u and now-prior.at<.7 then prior.ambiguous=true end
    end
   end
  end
 end
 for t,r in pairs(state.records)do
  if not V(t)or not t:CanBeSeen()or r.ambiguous or now-r.at>9 then state.records[t]=nil
  else
   local remaining=Left(t)
   if remaining>0 then
    if not r.confirmed and now-r.observed<.8 then r.confirmed=true;r.left=remaining;r.untilTime=now+remaining end
    if r.confirmed then
     -- A later, unseen reapplication must not inherit our caster exception.
     if remaining>(r.left or remaining)+.45 then state.records[t]=nil
     else r.left=remaining;r.untilTime=now+remaining end
    end
   elseif r.confirmed or now-r.observed>1.1 then state.records[t]=nil end
  end
 end
end
local function OtherAwake(b,t)
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if e~=t and Real(b,e)and not e:IsInvulnerable()and not e:IsNightmared()and D(e:GetLocation(),t:GetLocation())<=1100 then return true end
 end
 return false
end
function X.Protected(b,t)
 if not V(b)or not Real(b,t)or Manual(b,t)or not t:HasModifier('modifier_bane_nightmare')then return false end
 X.Observe(b);local state=teams[b:GetTeam()];local r=state and state.records[t]
 return r and r.confirmed and r.caster~=b and not r.caster:IsNull()and r.caster:GetTeam()==b:GetTeam()
  and Left(t)>.15 and OtherAwake(b,t)or false
end
function X.Alternative(b,t)
 local best,distance
 local reach=math.min(900,b:GetAttackRange()+110)
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if e~=t and Real(b,e)and not e:IsInvulnerable()and not e:IsAttackImmune()and not X.Protected(b,e)then
   local d=GetUnitToUnitDistance(b,e)
   if d<=reach and(not distance or d<distance)
    and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,e:GetLocation())then best,distance=e,d end
  end
 end
 return best
end
function X.Preserve(b)
 X.Observe(b)
 if b~=GetBot()or not V(b)or b:IsIllusion()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsHexed()or b:NumQueuedActions()>0 then return false end
 local t=b:GetAttackTarget();if not X.Protected(b,t)then return false end
 if DotaTime()<(b._nightmareRedirectNext or-1)then return false end
 b._nightmareRedirectNext=DotaTime()+.25
 local alt=X.Alternative(b,t)
 if alt then b:Action_AttackUnit(alt,false)
 elseif b:GetCurrentActionType()==BOT_ACTION_TYPE_ATTACK then b:Action_ClearActions(false)else return false end
 return true
end
function X.BlockEntity(b,a,t)
 if not a or not t or not X.Protected(b,t)then return false end
 if a:GetName()=='alchemist_unstable_concoction_throw'then return false end
 -- Existing controls may begin their cast as sleep expires; no extra queue.
 return Left(t)>a:GetCastPoint()+.15
end
local function BusyTarget(b,t)
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if V(u)and u~=b and not u:IsIllusion()then
   local m=u._humanPingFocus
   if m and m.target==t and GameTime()<m.expires then return true end
   if u:GetAttackTarget()==t and GetUnitToUnitDistance(u,t)<=u:GetAttackRange()+160 then return true end
   if t:WasRecentlyDamagedByHero(u,1.1)then return true end
  end
 end
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS)or{})do
  if V(u)and u:GetAttackTarget()==t and GetUnitToUnitDistance(u,t)<=u:GetAttackRange()+120 then return true end
 end
 for _,p in pairs(t:GetIncomingTrackingProjectiles()or{})do
  if p.caster and p.caster~=b and p.caster:GetTeam()==b:GetTeam()then return true end
 end
 return false
end
function X.Target(b,a,Fu)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()then return nil end
 X.Observe(b)
 local range=math.max(0,a:GetCastRange()+(b.GetCastRangeBonus and b:GetCastRangeBonus()or 0)-10)
 local current=Fu.GetProperTarget(b);local fight=Fu.IsInTeamFight(b,1200);local engage=Fu.IsGoingOnSomeone(b);local retreat=Fu.IsRetreating(b)
 local enemies={};local total=0
 for _,t in ipairs(b:GetNearbyHeroes(math.min(1600,range),true,BOT_MODE_NONE)or{})do
  if Real(b,t)and not t:IsInvulnerable()then total=total+1 end
  if Real(b,t)and not t:IsInvulnerable()and Fu.CanCastOnNonMagicImmune(t)and Fu.CanCastOnTargetAdvanced(t)
   and not Fu.IsSuspiciousIllusion(t)and not Fu.IsDisabled(t)and not t:IsDisarmed()
   and not t:HasModifier('modifier_legion_commander_duel')and not t:HasModifier('modifier_necrolyte_reapers_scythe')
   and GetUnitToUnitDistance(b,t)<=range then enemies[#enemies+1]=t end
 end
 local best,score
 for _,t in ipairs(enemies)do
  local channel=t:IsChanneling()
  local rescue=retreat and(t:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(t,2))
  local chase=engage and t==current and total==1 and GetUnitToUnitDistance(b,t)>530 and Fu.IsRunning(t)
  local secondary=(fight or engage)and total>=2 and t~=current
  if channel or rescue or chase or secondary then
   if channel or rescue and b:GetHealth()/math.max(1,b:GetMaxHealth())<.4 or not BusyTarget(b,t)then
    local power=math.max(t:GetAttackDamage()*2,t:GetEstimatedDamageToTarget(true,b,6,DAMAGE_TYPE_ALL))
    local n=(channel and 10000 or rescue and 7000 or chase and 1000 or 2000)+power-GetUnitToUnitDistance(b,t)*.1
    if not score or n>score then best,score=t,n end
   end
  end
 end
 return best
end
return X
