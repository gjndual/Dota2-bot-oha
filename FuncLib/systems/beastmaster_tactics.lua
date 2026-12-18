-- Local Roar/Blink execution only. Shared by actual owners and stolen Roar;
-- copied basic Axes use the same actual travel-time aim without inventing Roar.
local X={Revision='B326-roar-arrival-deadline'}
local function M(n)return require(GetScriptDirectory()..'/FuncLib/systems/'..n)end
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function H(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function D(p,q)local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function Real(b,u,Fu)
 return V(u)and u:IsHero()and u:CanBeSeen()and u:GetTeam()~=b:GetTeam()
  and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)and not u:IsInvulnerable()
  and not u:HasModifier('modifier_arc_warden_tempest_double')
end
local function Ready(a,name)return a and not a:IsNull()and a:GetName()==name and a:IsTrained()
 and not a:IsHidden()and a:IsActivated()and a:IsFullyCastable()end
local function Host(b)return V(b)and b==GetBot()and b:IsHero()and not b:IsIllusion()end
local function Free(b)return not b:IsSilenced()and not b:IsStunned()and not b:IsHexed()
 and not b:IsChanneling()and not b:IsCastingAbility()and not b:IsUsingAbility()and b:NumQueuedActions()==0 end
local function Danger(b,Fu)
 return not V(b)or H(b)<.3 or Fu.IsRetreating(b)or b._escapeHandoff~=nil
  or b._battleExit and DotaTime()<b._battleExit.untilTime
  or b._hazardOwnOrder or b._guardTravel or b._baseExec and(b._baseExec.phase=='exit'or b._baseExec.phase=='survival')
  or not M('spell_safety').SafePoint(b,b:GetLocation())
end
local excluded={'modifier_abaddon_borrowed_time','modifier_oracle_false_promise_timer',
 'modifier_enigma_black_hole_pull','modifier_faceless_void_chronosphere_freeze',
 'modifier_legion_commander_duel','modifier_necrolyte_reapers_scythe','modifier_item_aeon_disk_buff'}
function X.Legal(b,a,t,Fu)
 if not Real(b,t,Fu)or not Fu.CanCastOnMagicImmune(t)
  or not M('control_chain').EntityTargetLegal(b,a,t)then return false end
 for _,n in ipairs(excluded)do if t:HasModifier(n)then return false end end
 if t:HasModifier('modifier_dazzle_shallow_grave')and H(t)<.2 then return false end
 return not M('nightmare_policy').Protected(b,t)
end
function X.Interrupt(b,t,a,extra)
 if not t:IsChanneling()then return false end
 local current=t:GetCurrentActiveAbility();if not current or current:IsNull()then return false end
 local delay=a:GetCastPoint()+(extra or 0)+.12
 if t:HasModifier('modifier_teleporting')then
  local i=t:GetModifierByName('modifier_teleporting');local left=i and i>=0 and t:GetModifierRemainingDuration(i)or 0
  return left>delay
 end
 local policy=M('channel_policy');local cfg=policy.Active(t)
 if not cfg or cfg.protectOnly then return false end
 for _,v in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if V(v)and D(v:GetLocation(),t:GetLocation())<=1400 and policy.Harms(t,v,cfg)then
   local left=policy.Remaining(v,cfg)
   -- A timed victim gives actual remaining control. Untimed harmful channels
   -- justify an immediate local interrupt; never an inferred blink deadline.
   if left>delay or not cfg.timedVictim and(extra or 0)==0 then return true end
  end
 end
 return false
end
local function Rescue(b,t)
 local v=t:GetAttackTarget()
 return V(v)and v:IsHero()and v:GetTeam()==b:GetTeam()and H(v)<.45
  and v:WasRecentlyDamagedByHero(t,1.5)
end
local function Enemies(b,Fu)
 local out,ids={},{}
 for _,u in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if Real(b,u,Fu)and not ids[u:GetPlayerID()]then ids[u:GetPlayerID()]=true;out[#out+1]=u end
 end
 return out
end
local function Followers(b,point,duration)
 local n=0
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if M('control_followup').ReadyAlly(u,point,b,duration)then n=n+1 end
 end
 return n
end
local function NearCount(enemies,p,r)local n=0;for _,u in ipairs(enemies)do if D(u:GetLocation(),p)<r then n=n+1 end end;return n end
local function SafeLanding(b,p,Fu)
 if M('fountain_safety').Forbidden(b,p)or M('battle_safety').Unsafe(b,p)
  or Fu.IsLocationInChrono(p)or Fu.IsLocationInBlackHole(p)
  or not M('spell_safety').SafePoint(b,p)then return false end
 local enemy=b:GetTeam()==TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT;local towers={}
 for i=0,10 do local t=GetTower(enemy,i);if V(t)then towers[#towers+1]=t end end
 if not M('local_evasion').SafeLanding(b,p,towers)then return false end
 return not M('defence_boundary').Goal(b,'Action_MoveToLocation',p)
end
function X.Landing(b,a,t,blink,Fu,enemies)
 if not Real(b,t,Fu)or not t:GetLocation()then return nil,'unseen_or_invalid_target'end
 local range=a:GetCastRange();local origin=b:GetLocation();local target=t:GetLocation();local distance=D(origin,target)
 if distance<=range then return nil,'already_in_range'end
 if t:IsChanneling()and t:HasModifier('modifier_teleporting')and not X.Interrupt(b,t,a,.3)then return nil,'teleport_deadline_passed'end
 if Danger(b,Fu)or b:IsRooted()or b:IsMuted()or H(b)<.5 or not blink or not blink:IsFullyCastable()then return nil,'not_committable'end
 if M('spell_block').Active(t)and not M('spell_block').RecentProbe(b,t,DotaTime())then return nil,'unverified_spell_block'end
 if not M('spell_block').AllowOrder(b,a,t,'Action_UseAbilityOnEntity')then return nil,'spell_block'end
 local cap=blink:GetSpecialValueFloat('blink_range');if cap<=0 then cap=1200 end
 local radius=math.max(80,range-85);local dx,dy=(origin.x-target.x)/distance,(origin.y-target.y)/distance
 local allies=Followers(b,target,a:GetSpecialValueFloat('duration'));local foes=NearCount(enemies,target,1000)
 local interrupt=X.Interrupt(b,t,a,.3);local kill=t:GetActualIncomingDamage(a:GetSpecialValueFloat('damage'),DAMAGE_TYPE_MAGICAL)>=t:GetHealth()
 if allies<1 and not(interrupt and foes==1 or kill and foes==1)then return nil,'no_effective_followup'end
 if 1+allies<foes then return nil,'outnumbered_at_target'end
 for _,angle in ipairs({0,.35,-.35,.7,-.7})do
  local x,y=dx*math.cos(angle)-dy*math.sin(angle),dx*math.sin(angle)+dy*math.cos(angle)
  local p=Vector(target.x+x*radius,target.y+y*radius,target.z)
  if D(origin,p)<=cap-25 and SafeLanding(b,p,Fu)then return p,'safe_followup'end
 end
 return nil,'no_safe_landing'
end
function X.Choose(b,a,Fu)
 if not Host(b)or not Ready(a,'beastmaster_primal_roar')or not Free(b)then return nil end
 local enemies=Enemies(b,Fu);local blink=M('item_use_value').ActiveBlink(b)
 local selected,top;local preferred=Fu.GetProperTarget(b);local range=a:GetCastRange()
 for _,t in ipairs(enemies)do if X.Legal(b,a,t,Fu)then
  local gap=D(b:GetLocation(),t:GetLocation());local direct=gap<=range
  local interrupt=X.Interrupt(b,t,a,direct and 0 or .3);local rescue=Rescue(b,t)
  local kill=t:GetActualIncomingDamage(a:GetSpecialValueFloat('damage'),DAMAGE_TYPE_MAGICAL)>=t:GetHealth()
  local engaged=Fu.IsGoingOnSomeone(b)or Fu.IsInTeamFight(b,1200)
  local controlled=M('control_chain').Remaining(t)>a:GetCastPoint()+.35
  local teleporting=t:IsChanneling()and t:HasModifier('modifier_teleporting')
  if(not teleporting or interrupt)and(interrupt or rescue or kill or engaged and not Danger(b,Fu))and(not controlled or interrupt or rescue or kill)
   and not Fu.IsTaunted(t)then
   local point,why
   if not direct then point,why=X.Landing(b,a,t,blink,Fu,enemies)end
   if direct or point then
    local score=(interrupt and 10000 or 0)+(rescue and 6000 or 0)+(kill and 3000 or 0)
     +math.min(1500,t:GetEstimatedDamageToTarget(false,b,3,DAMAGE_TYPE_ALL))
     +(preferred==t and 300 or 0)+(direct and 150 or 0)-gap*.1
    if Fu.IsHaveAegis(t)or t:HasModifier('modifier_skeleton_king_reincarnation')then score=score-700 end
    if not top or score>top then selected={target=t,point=point,blink=point and blink or nil,reason=interrupt and'interrupt'or rescue and'rescue'or kill and'kill'or'valuable_combat',score=score};top=score end
   end
  end
 end end
 return selected
end
local function Log(b,phase,t)
 local function Id(u)local ok,id=pcall(function()return u and not u:IsNull()and u:GetPlayerID()end);return ok and id or nil end
 print('[BEAST_ROAR] t='..DotaTime()..' pid='..tostring(Id(b))..' phase='..phase..' target='..tostring(Id(t)))
end
local function PlanDanger(b,s,Fu)
 if not s.direct then return Danger(b,Fu)end
 return not V(b)or b._escapeHandoff~=nil or b._hazardOwnOrder
  or not M('spell_safety').SafePoint(b,b:GetLocation())
end
local function Cancel(b,reason)
 local s=b._beastRoar;b._beastRoar=nil;if s then Log(b,'release_'..reason,s.target)end;return false
end
function X.BlockOrder(b,action,h,target)
 local s=b and b._beastRoar;if not s or b._beastRoarOwn or b~=GetBot()then return false end
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 if DotaTime()>s.deadline or not V(b)or not s.a or s.a:IsNull()or not X.Legal(b,s.a,s.target,Fu)or PlanDanger(b,s,Fu)
  or b:IsStunned()or b:IsHexed()or b:IsSilenced()then return Cancel(b,'external_or_expired')end
 if h and h:GetName()=='beastmaster_primal_roar'and target and target~=s.target
  and X.Legal(b,h,target,Fu)and X.Interrupt(b,target,h,0)then return Cancel(b,'new_critical_channel')end
 -- Short cast execution only; all safety/escape owners can cancel this lease.
 if action:find('Move',1,true)or action:find('Attack',1,true)or action=='Action_ClearActions'then return true end
 if action:find('UseAbility',1,true)then
  -- Preserve explicit life-saving items, releasing before their real order.
  if h and h.IsItem and h:IsItem()and(h:GetName()=='item_force_staff'or h:GetName()=='item_hurricane_pike'
   or h:GetName()=='item_glimmer_cape'or h:GetName()=='item_cyclone'or h:GetName()=='item_wind_waker'
   or h:GetName()=='item_tpscroll'or h:GetName()=='item_black_king_bar')then return Cancel(b,'emergency_item')end
  return true
 end
 return false
end
local function Issue(b,a,t,point)
 local serial=b._ohaAcceptedAbilityOrderSerial or 0;b._beastRoarOwn=true
 if point then b:Action_UseAbilityOnLocation(a,point)elseif t then b:Action_UseAbilityOnEntity(a,t)else b:Action_UseAbility(a)end
 b._beastRoarOwn=nil
 return(b._ohaAcceptedAbilityOrderSerial or 0)>serial and b._ohaAcceptedAbilityOrderSpell==a
end
local function StunSnapshot(t)
 local count,left=0,0
 if t.NumModifiers and t.GetModifierName then
  for i=0,t:NumModifiers()-1 do local n=t:GetModifierName(i)
   if n=='modifier_stunned'or n=='modifier_beastmaster_primal_roar'then count=count+1;left=math.max(left,t:GetModifierRemainingDuration(i))end
  end
 else
  for _,n in ipairs({'modifier_stunned','modifier_beastmaster_primal_roar'})do local i=t:GetModifierByName(n)
   if i and i>=0 then count=count+1;left=math.max(left,t:GetModifierRemainingDuration(i))end
  end
 end
 return count,left
end
function X.RecordAccepted(b,a,t,action)
 if b~=GetBot()or not a or a:IsNull()or a:GetName()~='beastmaster_primal_roar'
  or not action:find('OnEntity',1,true)or not V(t)then return end
 local count,left=StunSnapshot(t)
 b._beastRoarPending={target=t,a=a,at=DotaTime(),cd=a:GetCooldownTimeRemaining(),count=count,left=left}
end
function X.Observe(b)
 local p=b._beastRoarPending;if not p then return end
 if not V(b)or not V(p.target)or not p.a or p.a:IsNull()or DotaTime()-p.at>1.5 then b._beastRoarPending=nil;return end
 if p.a:GetCooldownTimeRemaining()>p.cd and p.target:CanBeSeen()then
  local count,left=StunSnapshot(p.target)
  if count>p.count or left>math.max(0,p.left-(DotaTime()-p.at))+.15 then
   b._beastAxesFollow={target=p.target,a=p.a,at=DotaTime(),untilTime=DotaTime()+1.5}
   b._beastRoarPending=nil;Log(b,'observed_new_stun_after_roar',p.target)
  end
 end
end
function X.Step(b,Fu)
 X.Observe(b)
 local s=b._beastRoar;if not s then return false end
 if not Host(b)or not s.a or s.a:IsNull()or DotaTime()>s.deadline or PlanDanger(b,s,Fu)or not X.Legal(b,s.a,s.target,Fu)
  or b:IsStunned()or b:IsHexed()or b:IsSilenced()then return Cancel(b,'changed_or_expired')end
 if s.stage=='roar'and s.a:GetCooldownTimeRemaining()>s.roarCD then
  if b._beastAxesFollow and b._beastAxesFollow.target==s.target then
   Log(b,'actual_roar_control',s.target);b._beastRoar=nil;return false
  end
  if DotaTime()-s.sent>.35 then return Cancel(b,'no_applied_roar')end
 end
 if not Free(b)then return true end
 if s.stage=='bkb'then
  if s.bkb:GetCooldownTimeRemaining()>s.bkbCD and b:HasModifier('modifier_black_king_bar_immune')then s.stage='blink_ready'
  elseif DotaTime()-s.sent>.4 then return Cancel(b,'no_actual_bkb')else return true end
 end
 if s.stage=='blink'then
  if s.blink:GetCooldownTimeRemaining()>s.blinkCD and D(b:GetLocation(),s.point)<160 then s.stage='roar_ready';Log(b,'actual_blink_arrival',s.target)
  elseif DotaTime()-s.sent>.4 then return Cancel(b,'no_actual_blink')else return true end
 end
 if s.stage=='blink_ready'then
  local point,why=X.Landing(b,s.a,s.target,s.blink,Fu,Enemies(b,Fu))
  if not point then return Cancel(b,why)end;s.point=point;s.blinkCD=s.blink:GetCooldownTimeRemaining()
  if not Issue(b,s.blink,nil,point)then return Cancel(b,'blink_order_declined')end
  s.sent=DotaTime();s.stage='blink';Log(b,'blink_order',s.target);return true
 end
 if s.stage=='roar_ready'then
  if s.target:IsChanneling()and s.target:HasModifier('modifier_teleporting')and not X.Interrupt(b,s.target,s.a,0)then return Cancel(b,'teleport_deadline_passed')end
  if D(b:GetLocation(),s.target:GetLocation())>s.a:GetCastRange()or not s.a:IsFullyCastable()then return Cancel(b,'range_changed')end
  s.roarCD=s.a:GetCooldownTimeRemaining()
  if not Issue(b,s.a,s.target)then return Cancel(b,'roar_order_declined')end
  s.sent=DotaTime();s.stage='roar';Log(b,'roar_order_'..s.reason,s.target);return true
 end
 return true
end
function X.Try(b,a,Fu)
 if b._beastRoar then return X.Step(b,Fu)end
 local choice=X.Choose(b,a,Fu);if not choice then return false end
 local s={a=a,target=choice.target,point=choice.point,blink=choice.blink,reason=choice.reason,direct=choice.point==nil,deadline=DotaTime()+2.4,stage=choice.point and'blink_ready'or'roar_ready'}
 if choice.point then
  for i=0,5 do local item=b:GetItemInSlot(i)
   if item and item:GetName()=='item_black_king_bar'and item:IsFullyCastable()and not b:IsMagicImmune()
    and b:WasRecentlyDamagedByAnyHero(4)and b:GetMana()>=a:GetManaCost()+item:GetManaCost()+choice.blink:GetManaCost()then
    s.bkb=item;s.bkbCD=item:GetCooldownTimeRemaining();s.stage='bkb';break
   end
  end
  if b:GetMana()<a:GetManaCost()+choice.blink:GetManaCost()then return false end
 end
 b._beastRoar=s
 if s.stage=='bkb'then
  if not Issue(b,s.bkb)then return Cancel(b,'bkb_order_declined')end
  s.sent=DotaTime();Log(b,'bkb_order',s.target);return true
 end
 return X.Step(b,Fu)
end
function X.AxesPoint(b,a,t)
 if not V(t)or not t:CanBeSeen()then return nil end
 local origin=b:GetLocation();local range=a:GetCastRange();if range<=0 then return nil end
 local low=a:GetSpecialValueFloat('min_throw_duration');local high=a:GetSpecialValueFloat('max_throw_duration')
 if low<=0 then low=.4 end;if high<low then high=1 end
 local travel=math.max(low,math.min(high,D(origin,t:GetLocation())/range*high))
 local point=M('ground_timing').Predict(t,a:GetCastPoint()+travel)
 -- Iterate once because a fleeing target changes the actual throw distance.
 travel=math.max(low,math.min(high,D(origin,point)/range*high));point=M('ground_timing').Predict(t,a:GetCastPoint()+travel)
 local d=D(origin,point);if d>range then return Vector(origin.x+(point.x-origin.x)*range/d,origin.y+(point.y-origin.y)*range/d,origin.z)end
 return point
end
function X.FollowAxes(b,a,Fu)
 local f=b._beastAxesFollow;if not f then return false end
 if DotaTime()>f.untilTime or not Real(b,f.target,Fu)or Danger(b,Fu)then b._beastAxesFollow=nil;return false end
 local current=b:GetCurrentActiveAbility()
 local backswing=current and not current:IsNull()and current:GetName()=='beastmaster_primal_roar'
  and current:GetCooldownTimeRemaining()>0 and not current:IsInAbilityPhase()
 local free=not b:IsSilenced()and not b:IsStunned()and not b:IsHexed()and not b:IsChanneling()
  and not b:IsCastingAbility()and(not b:IsUsingAbility()or backswing)and b:NumQueuedActions()==0
 if not Ready(a,'beastmaster_wild_axes')or not free then return false end
 if f.target:IsMagicImmune()or D(b:GetLocation(),f.target:GetLocation())>a:GetCastRange()then b._beastAxesFollow=nil;return false end
 local point=X.AxesPoint(b,a,f.target);if not point then return false end
 local sent=Issue(b,a,nil,point);if sent then b._beastAxesFollow=nil;Log(b,'axes_follow_order',f.target)end;return sent
end
return X
