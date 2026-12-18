-- Cold Feet payoff and cast form only: no movement, team task or macro lease.
local X={}
local Ground=require(GetScriptDirectory()..'/FuncLib/systems/ground_timing')
local Form=require(GetScriptDirectory()..'/FuncLib/systems/unit_cast_form')
local freeze='modifier_ancientapparition_coldfeet_freeze'
local slowMods={'modifier_chilling_touch_super_slow','modifier_chilling_touch_slow','modifier_ice_vortex',
 'modifier_ancient_apparition_chilling_touch','modifier_venomancer_venomous_gale',
 'modifier_drow_ranger_frost_arrows_slow'}
local function V(t)return t and not t:IsNull()and t:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Pos(p)return Vector(p.x,p.y,p.z or 0)end
local function Special(a,n,f)local x=a:GetSpecialValueFloat(n);return x and x>0 and x or f end
local function Held(t)return t:IsStunned()or t:IsRooted()or t:IsHexed()or t:IsNightmared()end
function X.SlowLeft(t)
 local left=0
 for _,name in ipairs(slowMods)do local i=t:GetModifierByName(name)
  if i and i>=0 then
   -- Aura duration can be indefinite; it is not a guarantee of four more seconds.
   local v=t:GetModifierRemainingDuration(i);left=math.max(left,v>0 and v or .4)
  end
 end
 return left
end
function X.Profile(a)
 return {range=math.max(0,a:GetCastRange()),cast=math.max(0,a:GetCastPoint()),
  bind=a:GetDuration()>0 and a:GetDuration()or 4,
  radius=Form.PointOnly(a)and math.max(a:GetAOERadius(),a:GetSpecialValueFloat('area_of_effect'))or 0,
  point=Form.PointOnly(a),breakDistance=Special(a,'break_distance',725),
  damage=Special(a,'damage_per_second',25)}
end
function X.Legal(b,a,t,Fu)
 if not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()
  or t:IsInvulnerable()or Fu.IsSuspiciousIllusion(t)or not Fu.CanCastOnNonMagicImmune(t)
  or t:HasModifier('modifier_cold_feet')or t:HasModifier(freeze)
  or t:HasModifier('modifier_necrolyte_reapers_scythe')
  or require(GetScriptDirectory()..'/FuncLib/systems/nightmare_policy').Protected(b,t)then return false end
 -- The upgraded ground cast does not reflect on Counterspell/Lotus/Linken.
 return Form.PointOnly(a)or Fu.CanCastOnTargetAdvanced(t)
end
function X.AllyThreat(b,e,Fu)
 local best
 for _,a in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if V(a)and a~=b and not a:IsIllusion()and D(a:GetLocation(),e:GetLocation())<1000
   and(a:GetActiveMode()==BOT_MODE_RETREAT or a:GetHealth()/math.max(1,a:GetMaxHealth())<.5)
   and require(GetScriptDirectory()..'/FuncLib/systems/channel_policy').Threat(e,a,Fu)then best=a;break end
 end
 return best
end
local function Speed(b,t)
 b._coldFeetSpeed=b._coldFeetSpeed or{}
 local key=t:GetPlayerID()..':'..t:GetUnitName();local now=DotaTime()
 local s=b._coldFeetSpeed[key];local speed=t:GetCurrentMovementSpeed()
 if not s or now<s.at or now-s.at>6 then s={speed=math.max(300,speed),at=now};b._coldFeetSpeed[key]=s end
 if not Held(t)and X.SlowLeft(t)<=.1 and speed>=s.speed-2 then s.speed=math.max(300,speed);s.at=now end
 return speed,math.max(speed,s.speed)
end
function X.Value(b,a,t,Fu,p,preferred)
 local control=Ground.ControlLeft(t);local slow=X.SlowLeft(t);local current,normal=Speed(b,t)
 local lethal=not t:HasModifier('modifier_abaddon_borrowed_time')
  and not t:HasModifier('modifier_dazzle_shallow_grave')
  and not t:HasModifier('modifier_oracle_false_promise_timer')
  and Fu.CanKillTarget(t,p.damage*.5,DAMAGE_TYPE_MAGICAL)
 if control>p.bind+p.cast+.25 and not lethal then return nil,'wait_long_control'end
 local threat=X.AllyThreat(b,t,Fu)
 local retreat=Fu.IsRetreating(b)and(t:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(t,1.5))
 local active=Fu.IsGoingOnSomeone(b)or Fu.IsInTeamFight(b,1200)or threat or retreat
 if not active then return nil,'no_combat'end
 local free=math.max(0,p.bind-control)
 local slowing=math.min(free,math.max(0,slow-control))
 local escape=current*slowing+normal*(free-slowing)
 local predicted=Ground.Predict(t,p.cast+p.bind,control)
 -- Directional prediction is a second observation, not a guarantee that an
 -- idle combat target will never choose to run.
 local drift=D(t:GetLocation(),predicted)
 local confined=escape<=p.breakDistance-40
 local stationary=drift<120 and t:GetAttackTarget()~=nil
 if not lethal and not threat and not retreat and control<=.1 and slow<=.1
  and current>360 and not stationary then return nil,'fast_without_setup'end
 local score=1+(t==preferred and .25 or 0)+math.min(control,p.bind)*.35
  +(confined and 1 or 0)+(slow>.1 and .45 or 0)+(stationary and .2 or 0)
  +(threat and .8 or 0)+(retreat and .6 or 0)+(lethal and 3 or 0)
 return {target=t,score=score,control=control,slow=slow,lethal=lethal,
  threat=threat or retreat,escape=escape,confined=confined,point=Ground.Predict(t,p.cast,control)}
end
local function Clamp(b,q,range)
 local p=b:GetLocation();local d=D(p,q)
 if d<=range then return Pos(q)end
 return Vector(p.x+(q.x-p.x)*range/d,p.y+(q.y-p.y)*range/d,p.z)
end
function X.Select(b,a,Fu)
 if not b or b~=GetBot()or not V(b)or b:IsIllusion()or not a or a:IsNull()
  or a:IsHidden()or not a:IsFullyCastable()then if b then b._coldFeetSetup=nil end;return nil end
 local p=X.Profile(a);local preferred=Fu.GetProperTarget(b);local options={}
 local pending=b._coldFeetSetup
 if pending and(pending.ability~=a or DotaTime()>pending.untilTime or not V(pending.target)
  or not pending.target:CanBeSeen()or preferred and preferred~=pending.target)then b._coldFeetSetup=nil;pending=nil end
 for _,t in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if X.Legal(b,a,t,Fu)and D(b:GetLocation(),t:GetLocation())<=p.range+p.radius then
   local plan=X.Value(b,a,t,Fu,p,preferred)
   if plan and(not pending or pending.target~=t or plan.control>.1 or plan.slow>.1)then options[#options+1]=plan end
  end
 end
 if #options==0 then return nil end
 local best
 if p.point then
  local points={}
  for _,v in ipairs(options)do points[#points+1]=Clamp(b,v.point,p.range)end
  for i=1,#options do for j=i+1,#options do
   local a1,a2=options[i].point,options[j].point
   if D(a1,a2)<=p.radius*2 then points[#points+1]=Clamp(b,Vector((a1.x+a2.x)/2,(a1.y+a2.y)/2,a1.z),p.range)end
  end end
  for _,q in ipairs(points)do local score,top=0,nil
   for _,v in ipairs(options)do if D(q,v.point)<=p.radius-12 then
    score=score+v.score;if not top or v.score>top.score then top=v end
   end end
   if top and(not best or score>best.areaScore)then
    best={target=top.target,point=q,score=top.score,areaScore=score,control=top.control,
     slow=top.slow,lethal=top.lethal,threat=top.threat,confined=top.confined}
   end
  end
 else for _,v in ipairs(options)do if not best or v.score>best.score then best=v end end end
 if not best then return nil end
 local touch=b:GetAbilityByName('ancient_apparition_chilling_touch')
 if not p.point and best.control<=.1 and best.slow<=.1 and not best.lethal and not pending
  and touch and not touch:IsNull()and not touch:IsHidden()and touch:IsFullyCastable()
  and not b:IsDisarmed()and not best.target:IsAttackImmune()
  and D(b:GetLocation(),best.target:GetLocation())<=math.max(touch:GetCastRange(),b:GetAttackRange()+touch:GetSpecialValueInt('attack_range_bonus'))
  and b:GetMana()>=a:GetManaCost()+touch:GetManaCost()
  and Fu.CanCastOnTargetAdvanced(best.target)then best.setup=touch end
 return best
end
function X.Try(b,a,Fu)
 if not b or b~=GetBot()or Fu.CanNotUseAbility(b)then return false end
 local plan=X.Select(b,a,Fu);if not plan then return false end
 local before=b._ohaAcceptedAbilityOrderSerial or 0
 local cast=plan.setup or a
 if plan.setup then b:Action_UseAbilityOnEntity(cast,plan.target)
 else Form.Cast(b,a,plan.target,plan.point)end
 local accepted=(b._ohaAcceptedAbilityOrderSerial or 0)>before and b._ohaAcceptedAbilityOrderSpell==cast
 if accepted then
  if plan.setup then b._coldFeetSetup={ability=a,target=plan.target,untilTime=DotaTime()+1.2}
  else b._coldFeetSetup=nil end
  print(string.format('[COLD_FEET] t=%.3f pid=%d phase=%s target=%d control=%.2f slow=%.2f confined=%s',
   DotaTime(),b:GetPlayerID(),plan.setup and'slow_setup_order'or(Form.PointOnly(a)and'point_order'or'unit_order'),
   plan.target:GetPlayerID(),plan.control,plan.slow,tostring(plan.confined)))
 end
 return accepted
end
return X
