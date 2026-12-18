-- A bounded local combo executor. It never chooses a map task or a distant target.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Ready(b,a)return a and not a:IsNull()and a:GetLevel()>0 and not a:IsHidden()and a:IsActivated()and a:IsFullyCastable()and not b:IsSilenced()end
local function Kit(b)return{orb=b:GetAbilityByName('puck_illusory_orb'),jaunt=b:GetAbilityByName('puck_ethereal_jaunt'),phase=b:GetAbilityByName('puck_phase_shift'),coil=b:GetAbilityByName('puck_dream_coil'),rift=b:GetAbilityByName('puck_waning_rift')}end
local function Blink(b)
 for i=0,5 do local a=b:GetItemInSlot(i)
  if a and(a:GetName()=='item_blink'or a:GetName()=='item_overwhelming_blink'or a:GetName()=='item_swift_blink'or a:GetName()=='item_arcane_blink')then return a end
 end
end
function X.OwnOrb(b)
 for _,p in ipairs(GetLinearProjectiles()or{})do
  if p and p.caster==b and p.ability and p.ability:GetName()=='puck_illusory_orb'and p.location then return p end
 end
end
local function BlinkRange(a)local r=a:GetCastRange();if r<=0 then r=a:GetSpecialValueInt('blink_range')end;return math.max(0,r)end
local function Enemies(b,p,r,Fu)return require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').Enemies(b,p,r,Fu,true)end
local function Landing(b,p,Fu)
 return require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').SafeLanding(b,p)
  and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
  and not Fu.IsLocationInChrono(p)and not Fu.IsLocationInBlackHole(p)
end
local function Home(b)local h=GetAncient(b:GetTeam());return V(h)and h:GetLocation()or nil end
local function EscapePoint(b,range,Fu)
 local home=Home(b);if not home then return nil end;local here=b:GetLocation();local dx,dy=home.x-here.x,home.y-here.y;local len=math.max(1,D(home,here));dx,dy=dx/len,dy/len
 for _,angle in ipairs({0,30,-30,60,-60})do local r=angle*math.pi/180;local x,y=dx*math.cos(r)-dy*math.sin(r),dx*math.sin(r)+dy*math.cos(r)
  local p=Vector(here.x+x*math.min(range,1200),here.y+y*math.min(range,1200),here.z)
  if Landing(b,p,Fu)and #Enemies(b,p,550,Fu)<=#Enemies(b,here,550,Fu)then return p end
 end
end
local function End(b,why)
 if b._puckPlan then print('[PUCK_COMBO] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=end reason='..why)end
 b._puckPlan=nil;b._puckNext=DotaTime()+.6;return false
end
local function Order(b,s,a,kind,p,nextStep)
 local before=a:GetCooldownTimeRemaining();local from=b:GetLocation();b._puckOwnOrder=true
 local ok,e=pcall(function()if kind=='point'then b:Action_UseAbilityOnLocation(a,p)else b:Action_UseAbility(a)end end)
 b._puckOwnOrder=nil;if not ok then error(e)end
 s.pending={ability=a,cd=before,from=from,at=DotaTime(),nextStep=nextStep,name=a:GetName()}
 return true
end
-- Urgent self-defense precedes idle combo steps and ordinary offensive spells.
-- Morph enters through its existing copied controller; generic dispatch declines it.
function X.TryProjectilePhase(b,Fu,copiedEvaluator)
 if not b or b~=GetBot()or b:IsNull()or not b:IsAlive()or not b:IsHero()or b:IsIllusion()then return false end
 local copiedEntry=b:GetUnitName()=='npc_dota_hero_morphling'and not b._copiedHeroActiveCall
 if copiedEntry and type(copiedEvaluator)~='function'then return false end
 local a=b:GetAbilityByName('puck_phase_shift')
 if not Ready(b,a)or a:IsPassive()then return false end
 if b:IsInvulnerable()or b:IsStunned()or b:IsHexed()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:NumQueuedActions()>0 or BOT_ACTION_TYPE_DELAY and b:GetCurrentActionType()==BOT_ACTION_TYPE_DELAY
  or b:HasModifier('modifier_teleporting')or Fu.IsRealInvisible(b)then return false end
 local policy=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy')
 if policy.PendingChannel(b)then return false end
 local old=b._puckPlan
 if old and old.pending then
  -- A completed prior cast may leave its receipt for Step to observe. Do not
  -- advance into the next offensive cast before urgent self-defense.
  local p=old.pending;local prior=p.ability
  local observed=prior and not prior:IsNull()and(prior:GetCooldownTimeRemaining()>p.cd+.1
   or p.name=='puck_ethereal_jaunt'and D(b:GetLocation(),p.from)>220)
  if p.name:find('blink',1,true)then observed=observed and D(b:GetLocation(),p.from)>220 end
  if not observed then return false end
 end
 local hp=b:GetHealth()/math.max(1,b:GetMaxHealth());local best
 local incoming=require(GetScriptDirectory()..'/FuncLib/systems/incoming_spell')
 for _,p in pairs(b:GetIncomingTrackingProjectiles()or{})do
  local v=incoming.Describe(b,p,Fu)
  if v and(v.stun and v.distance<=600 or v.unitTarget and v.distance<=600 or v.snakeSecondary and hp<=.5 and v.distance<=400)
   and not(b:IsMagicImmune()and v.ability:GetDamageType()==DAMAGE_TYPE_MAGICAL and hp>.3)then
   if not best or v.distance<best.distance then best=v end
  end
 end
 if not best then return false end
 if copiedEntry then
  if not b:HasModifier('modifier_morphling_replicate_manager')then return false end
  local first=b:GetAbilityInSlot(0)
  if not first or first:IsNull()or first:GetName()~='puck_illusory_orb'then return false end
  local serial=b._copiedHeroAcceptedSkillSerial or 0
  copiedEvaluator()
  return (b._copiedHeroAcceptedSkillSerial or 0)~=serial or b._puckPlan~=old
 end
 local now=DotaTime();local duration=math.max(.1,a:GetSpecialValueFloat('duration'));local hold=0
 if not best.dodgeable then
  -- Blink cannot disjoint native non-dodgeable bounces. Stay invulnerable until
  -- their bounded arrival, rather than canceling Phase into the same packet.
  hold=duration
  if best.snake then
   local initial=best.ability:GetSpecialValueInt('initial_speed');local back=best.ability:GetSpecialValueInt('return_speed')
   local speed=math.min(initial,back)
   if speed>0 then hold=math.min(duration,best.distance/speed+.15)end
  end
 end
 local s={step='phase',escape=true,deadline=now+duration+.8,projectileHoldUntil=now+hold,projectileAbility=best.ability,projectileDodgeable=best.dodgeable}
 b._puckPlan=s
 print('[PUCK_PROJECTILE_PHASE] t='..now..' pid='..b:GetPlayerID()..' spell='..best.name..' secondary='..tostring(best.snakeSecondary)..' dodgeable='..tostring(best.dodgeable)..' hold='..hold..' owner='..b:GetUnitName())
 return Order(b,s,a,'none',nil,'exit')
end
local function Threat(b,Fu)return b:WasRecentlyDamagedByAnyHero(1.5)or #Enemies(b,b:GetLocation(),650,Fu)>=2 end
function X.Owns(b)
 local s=b._puckPlan
 return s and not b._puckOwnOrder and not b._ohaChannelCancel and b:IsAlive()and not b:IsStunned()and not b:IsHexed()
  and DotaTime()<s.deadline and(s.escape or b:GetHealth()/math.max(1,b:GetMaxHealth())>.3)or false
end
function X.Step(b,Fu)
 local s=b._puckPlan;if not s then return false end
 local now=DotaTime();if b~=GetBot()or not b:IsAlive()or now>s.deadline or b:IsStunned()or b:IsHexed()
  or b:HasModifier('modifier_teleporting')then return End(b,'cancel_or_deadline')end
 if b:IsChanneling()and not b:HasModifier('modifier_puck_phase_shift')then return End(b,'other_channel')end
 local k=Kit(b);local pending=s.pending
 if pending then
  local a=pending.ability;local actual=a and not a:IsNull()and(a:GetCooldownTimeRemaining()>pending.cd+.1
   or pending.name=='puck_phase_shift'and b:HasModifier('modifier_puck_phase_shift')
   or pending.name=='puck_ethereal_jaunt'and D(b:GetLocation(),pending.from)>220)
  if pending.name:find('blink',1,true)then actual=actual and D(b:GetLocation(),pending.from)>220 end
  if actual then s.pending=nil;s.step=pending.nextStep
   print('[PUCK_COMBO] t='..now..' pid='..b:GetPlayerID()..' phase=effect_observed spell='..pending.name)
  elseif now-pending.at>1.1 then return End(b,'cast_effect_not_observed')else return true end
 end
 if not s.escape and(Fu.IsRetreating(b)or b:GetHealth()/math.max(1,b:GetMaxHealth())<.35)then s.escape=true;s.step='exit_orb' end
 if (b:IsUsingAbility()or b:IsCastingAbility())and not b:HasModifier('modifier_puck_phase_shift')then return true end
 if s.step=='coil'then
  local e=s.target
  if not V(e)or not e:CanBeSeen()or not Fu.CanCastOnNonMagicImmune(e)then return End(b,'target_lost')end
  if Ready(b,k.coil)and GetUnitToUnitDistance(b,e)<=k.coil:GetCastRange()-20 then return Order(b,s,k.coil,'point',e:GetLocation(),'rift')end
  s.step='rift'
 end
 if s.step=='rift'then
  local e=s.target;if not V(e)or not e:CanBeSeen()then return End(b,'target_lost')end
  local radius=k.rift:GetSpecialValueInt('radius');local travel=k.rift:GetSpecialValueInt('max_distance');local d=GetUnitToUnitDistance(b,e)
  if Ready(b,k.rift)and d<=radius+travel-40 and not e:IsMagicImmune()then
   local p=b:GetLocation();if d>radius-40 then local n=math.min(travel,math.max(0,d-radius+100));local v=(e:GetLocation()-p):Normalized();p=p+v*n end
   if Landing(b,p,Fu)then return Order(b,s,k.rift,'point',p,'damage_orb')end
  end
  s.step='damage_orb'
 end
 if s.step=='damage_orb'then
  local e=s.target;local blink=Blink(b)
  -- Spend Orb offensively only with a genuinely ready safe Blink exit and
  -- Phase Shift. A Blink used to enter is on cooldown, so it cannot count.
  if not s.escape and V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)and Ready(b,k.orb)and Ready(b,k.phase)
   and blink and not b:IsMuted()and blink:IsFullyCastable()and EscapePoint(b,math.min(1200,BlinkRange(blink)),Fu)
   and GetUnitToUnitDistance(b,e)<=k.orb:GetCastRange()then
   local delay=k.orb:GetCastPoint()+GetUnitToUnitDistance(b,e)/math.max(1,k.orb:GetSpecialValueInt('orb_speed'))
   local p=e:GetExtrapolatedLocation(math.min(.6,delay));s.escape=true
   return Order(b,s,k.orb,'point',p,'phase')
  end
  s.step='exit_orb'
 end
 if s.step=='exit_orb'then
  if not s.escape and not Threat(b,Fu)then return End(b,'combat_return')end
  s.escape=true;local orb=X.OwnOrb(b)
  if not orb and Ready(b,k.orb)then local p=EscapePoint(b,k.orb:GetCastRange(),Fu)
   if p then return Order(b,s,k.orb,'point',p,'phase')end
  end
  s.step='phase'
 end
 if s.step=='phase'then
  local blink=Blink(b);local orb=X.OwnOrb(b);local duration=k.phase:GetSpecialValueFloat('duration')
  if Ready(b,k.phase)and(orb or blink and not b:IsMuted()and blink:GetCooldownTimeRemaining()<duration-.15)then
   return Order(b,s,k.phase,'none',nil,'exit')
  end
  s.step='exit'
 end
 if s.step=='exit'then
  if now<(s.projectileHoldUntil or -1)then return true end
  local blink=Blink(b);local p=blink and not b:IsMuted()and blink:IsFullyCastable()and EscapePoint(b,math.min(1200,BlinkRange(blink)),Fu)
  local orb=X.OwnOrb(b);local home=Home(b);local jaunt=orb and Ready(b,k.jaunt)and D(b:GetLocation(),orb.location)>600
   and home and D(home,orb.location)<D(home,b:GetLocation())-300 and Landing(b,orb.location,Fu)
   and #Enemies(b,orb.location,650,Fu)<=#Enemies(b,b:GetLocation(),650,Fu)
  if p or jaunt then
   if b:HasModifier('modifier_puck_phase_shift')then
    b._puckOwnOrder=true;local canceled=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').CancelChannel(b,'puck_phase_shift',false)
    b._puckOwnOrder=nil;if canceled then s.canceledAt=now;return true end
   end
   if b:IsChanneling()or b:IsInvulnerable()then return true end
   if p then return Order(b,s,blink,'point',p,'done')end
   return Order(b,s,k.jaunt,'none',nil,'done')
  end
  if b:HasModifier('modifier_puck_phase_shift')or orb then return true end
  return End(b,'no_safe_exit')
 end
 return End(b,'completed')
end
function X.Try(b,Fu)
 if b._puckPlan then return X.Step(b,Fu)end
 if b~=GetBot()or b:GetUnitName()~='npc_dota_hero_puck'or not b:IsAlive()or DotaTime()<(b._puckNext or -1)
  or Fu.CanNotUseAbility(b)or b:NumQueuedActions()>0 or b._guardTravel or b._counterTask then return false end
 local k=Kit(b);local retreat=Fu.IsRetreating(b)
 if retreat and Threat(b,Fu)then
  if not Ready(b,k.orb)and not Ready(b,k.phase)then return false end
  b._puckPlan={step='exit_orb',escape=true,deadline=DotaTime()+5.5};return X.Step(b,Fu)
 end
 if not Fu.IsGoingOnSomeone(b)then return false end
 local coilReady=Ready(b,k.coil)
 if not coilReady and(not Ready(b,k.rift)or not Ready(b,k.orb)or b:GetMana()<k.rift:GetManaCost()+k.orb:GetManaCost()+75)then return false end
 local e=Fu.GetProperTarget(b);if not V(e)or not e:CanBeSeen()or not Fu.IsValidHero(e)or Fu.IsSuspiciousIllusion(e)
  or not Fu.CanCastOnNonMagicImmune(e)or e:IsInvulnerable()or (coilReady and(e:HasModifier('modifier_puck_coiled')or e:HasModifier('modifier_puck_dream_coil')))then return false end
 local enemies=#Enemies(b,e:GetLocation(),550,Fu);local allies=1
 for _,a in ipairs(b:GetNearbyHeroes(1400,false,BOT_MODE_NONE)or{})do if a~=b and V(a)and not a:IsIllusion()
  and not a:IsChanneling()and GetUnitToUnitDistance(a,e)<900 then allies=allies+1 end end
 if allies<enemies or b:GetHealth()/math.max(1,b:GetMaxHealth())<.55 then return false end
 if enemies<2 and not(Fu.IsCore(e)and allies>=2)and b:GetEstimatedDamageToTarget(true,e,3,DAMAGE_TYPE_ALL)<e:GetHealth()then return false end
 local d=GetUnitToUnitDistance(b,e);local state={step='coil',target=e,escape=false,deadline=DotaTime()+5.5}
 local orb=X.OwnOrb(b)
 if orb and Ready(b,k.jaunt)and d>550 and D(orb.location,e:GetLocation())<280 and Landing(b,orb.location,Fu)then
  b._puckPlan=state;return Order(b,state,k.jaunt,'none',nil,'coil')
 end
 local closeReach=coilReady and k.coil:GetCastRange()-20 or math.max(0,k.rift:GetSpecialValueInt('radius')+k.rift:GetSpecialValueInt('max_distance')-40)
 if d<=closeReach then if not coilReady then state.step='rift'end;b._puckPlan=state;return X.Step(b,Fu)end
 if not coilReady then return false end
 local blink=Blink(b)
 if blink and blink:IsFullyCastable()and not b:IsMuted()and allies>=2 and enemies>=2
  and d<math.min(1100,BlinkRange(blink))and Landing(b,e:GetLocation(),Fu)then
  b._puckPlan=state;return Order(b,state,blink,'point',e:GetLocation(),'coil')
 end
 return false
end
return X
