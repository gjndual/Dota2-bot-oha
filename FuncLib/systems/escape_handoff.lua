-- A short handoff after an already chosen defensive mobility cast.
-- Keep Valve's original retreat executor; never issue movement or create a task.
local X={};local mobile={chaos_knight_armageddon=true,
 storm_spirit_ball_lightning=true,antimage_blink=true,queenofpain_blink=true,
 faceless_void_time_walk=true,morphling_waveform=true,void_spirit_astral_step=true,
 sandking_burrowstrike=true,magnataur_skewer=true,earth_spirit_rolling_boulder=true,
 pangolier_swashbuckle=true,phantom_assassin_phantom_strike=true,riki_blink_strike=true,
 mirana_leap=true,item_blink=true,item_overwhelming_blink=true,item_arcane_blink=true,item_swift_blink=true}
local travelMods={chaos_knight_armageddon='modifier_chaos_knight_armageddon_charge',mirana_leap='modifier_mirana_leap',morphling_waveform='modifier_morphling_waveform',earth_spirit_rolling_boulder='modifier_earth_spirit_rolling_boulder_caster',magnataur_skewer='modifier_magnataur_skewer_movement',pangolier_swashbuckle='modifier_pangolier_swashbuckle_stunned',sandking_burrowstrike='modifier_sandking_burrowstrike'}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Own(b)return V(b)and b==GetBot()and b:IsHero()and not b:IsIllusion()end
local function Drop(b)b._escapeHandoff=nil end
local function LeapBuff(b)
 local i=b:GetModifierByName('modifier_mirana_leap_buff')
 return i and i>=0 and math.max(0,b:GetModifierRemainingDuration(i))or 0
end
local function PrepareLeap(b,a,action)
 if not Own(b)or b:IsChanneling()or b:IsRooted()or not a:IsFullyCastable()
  or not(action=='Action_UseAbility'or action=='ActionQueue_UseAbility'or action=='ActionPush_UseAbility')then return nil end
 local distance,speed=a:GetSpecialValueInt('leap_distance'),a:GetSpecialValueInt('leap_speed')
 if distance<=0 or speed<=0 then return nil end
 local now=DotaTime();local here=b:GetLocation();local angle=b:GetFacing()*math.pi/180
 local point=Vector(here.x+math.cos(angle)*distance,here.y+math.sin(angle)*distance,here.z)
 local threats={};for _,u in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(u)and u:CanBeSeen()and not u:IsIllusion()then threats[#threats+1]=u end
 end
 local home=GetAncient(b:GetTeam());local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 local defensive=Fu.IsRetreating(b)and V(home)and #threats>0
  and(b:WasRecentlyDamagedByAnyHero(5)or b:GetHealth()/math.max(1,b:GetMaxHealth())<=.6)
  and D(point,home:GetLocation())<=D(here,home:GetLocation())-150
 return {ability=a,name='mirana_leap',leap=true,flightOnly=not defensive,from=Vector(here.x,here.y,here.z),point=point,
  at=now,deadline=now+2.2,commitUntil=now+.18,airSpan=distance/speed+.15,
  buffBefore=LeapBuff(b),cooldown=a:GetCooldownTimeRemaining(),hp=b:GetHealth()/math.max(1,b:GetMaxHealth()),threats=threats}
end
function X.Prepare(b,a,action,target)
 if a and a:GetName()=='mirana_leap'then return PrepareLeap(b,a,action)end
 if not Own(b)or not a or not mobile[a:GetName()]or b:IsChanneling()
  or b:NumQueuedActions()>8 or not(action:find('UseAbilityOnLocation',1,true)or action:find('UseAbilityOnEntity',1,true)
  or a:GetName()=='mirana_leap'and action:find('UseAbility',1,true))then return nil end
 if not require(GetScriptDirectory()..'/FuncLib/func_utils').IsRetreating(b)then return nil end
 if not b:WasRecentlyDamagedByAnyHero(5)and b:GetHealth()/math.max(1,b:GetMaxHealth())>.6 then return nil end
 if a:GetName()=='mirana_leap'then
  local distance=a:GetSpecialValueInt('leap_distance');local angle=b:GetFacing()*math.pi/180;local here=b:GetLocation()
  if distance<=0 then return nil end
  target=Vector(here.x+math.cos(angle)*distance,here.y+math.sin(angle)*distance,here.z)
 end
 local kind=type(target);if kind~='table'and kind~='userdata'then return nil end
 local point=target.x and target or V(target)and target.GetLocation and target:GetTeam()==b:GetTeam()and target:GetLocation()
 local home=GetAncient(b:GetTeam());if not point or not V(home)then return nil end
 local here=b:GetLocation();local distance=D(here,point)
 if distance<300 or D(point,home:GetLocation())>D(here,home:GetLocation())-150 then return nil end
 local threats={};for _,u in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(u)and u:CanBeSeen()and not u:IsIllusion()then threats[#threats+1]=u end
 end
 if #threats==0 then return nil end
 return {ability=a,name=a:GetName(),from=Vector(here.x,here.y,here.z),point=Vector(point.x,point.y,point.z),
  at=DotaTime(),deadline=DotaTime()+math.min(6,1.6+distance/1200),
  cooldown=a:GetCooldownTimeRemaining(),
  hp=b:GetHealth()/math.max(1,b:GetMaxHealth()),threats=threats}
end
function X.Record(b,s)
 if s and Own(b)then b._escapeHandoff=s end -- Only called after the native primitive is reached.
end
local function Update(b)
 local s=b and b._escapeHandoff;if not s then return nil end
 local now=DotaTime()
 if s.name=='chaos_knight_armageddon'and b._chaosCharge742Abandon then Drop(b);return nil end
 if not Own(b)or now<s.at or s.ability:IsNull()then Drop(b);return nil end
 if not s.landedAt then
  if now>=s.deadline then Drop(b);return nil end
  if s.leap then
   local remaining=LeapBuff(b)
   if not s.castObserved and remaining>0 and(s.buffBefore<=0 or remaining>s.buffBefore+.08)then
    s.castObserved=true;s.travelObserved=true;s.airUntil=s.at+s.airSpan
   end
   -- A native primitive without any visible effect must release promptly.
   if not s.castObserved and now>s.at+.3 then Drop(b);return nil end
  end
  local flight=s.name=='storm_spirit_ball_lightning'and b:HasModifier('modifier_storm_spirit_ball_lightning')or travelMods[s.name]and b:HasModifier(travelMods[s.name])
  if s.leap then flight=s.castObserved and now<(s.airUntil or-1)end
  if flight then s.travelObserved=true end
  local spent=s.ability:GetCooldownTimeRemaining()>s.cooldown+.05
  if s.travelObserved or spent then s.castObserved=true end
  local phase=s.ability.IsInAbilityPhase and s.ability:IsInAbilityPhase()
  if s.castObserved and not flight and not phase and not b:IsInvulnerable()and not b:IsUsingAbility()and not b:IsCastingAbility()
   and D(b:GetLocation(),s.from)>=300 and D(b:GetLocation(),s.point)<D(s.from,s.point)-200 then
   if s.flightOnly then Drop(b);return nil end
   s.landedAt=now;s.untilTime=now+2.25;s.hardUntil=now+8
   print('[ESCAPE_HANDOFF] t='..now..' pid='..b:GetPlayerID()..' phase=actual_landing spell='..s.name..' travel='..D(b:GetLocation(),s.from))
  end
 end
 if s.landedAt then
  local home=GetAncient(b:GetTeam())
  if now>=s.hardUntil or not V(home)or D(b:GetLocation(),home:GetLocation())<1900
   or s.hp<.65 and b:GetHealth()/math.max(1,b:GetMaxHealth())>=.65 then Drop(b);return nil end
  local nearest=99999;for _,u in ipairs(s.threats)do
   if V(u)and u:CanBeSeen()then nearest=math.min(nearest,D(b:GetLocation(),u:GetLocation()))
   elseif V(u)then nearest=math.min(nearest,0)end -- Fog alone is not proof that the chase ended.
  end
  if nearest>1600 then Drop(b);return nil end
  if now>=s.untilTime then
   -- Keep only an actually observed close pursuit after the short landing handoff.
   -- Never renew deadlines from footsteps, fog, old damage, or native mode changes.
   local chasing=false;local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
   for _,u in ipairs(s.threats)do
    if V(u)and u:CanBeSeen()and D(b:GetLocation(),u:GetLocation())<=1100
     and(u:GetAttackTarget()==b or Fu.IsChasingTarget(u,b))then chasing=true;break end
   end
   if not chasing then Drop(b);return nil end
  end
 end
 return s
end
function X.Observe(b)Update(b)end -- Observe real travel before the native invulnerability skip.
-- Keep an existing retreat, or request the native executor for observed imminent tower danger.
-- No movement orders, new push task, offensive target, or strategic timing change.
local function TowerDesire(b)
 if not Own(b)then if b then b._towerRetreatHandoff=nil end;return 0 end
 local now=DotaTime();local s=b._towerRetreatHandoff;local hp=b:GetHealth()/math.max(1,b:GetMaxHealth())
 local function Clear(why)
  if s then print('[TOWER_RETREAT_HANDOFF] t='..now..' pid='..b:GetPlayerID()..' phase=release reason='..why)end
  b._towerRetreatHandoff=nil;b._towerRetreatCheckAt=now+2;return 0
 end
 if s then
  if now<s.at or now>=s.untilTime then return Clear('bounded_deadline')end
  if not V(s.tower)then return Clear('tower_gone')end
  if hp>=.65 then return Clear('health_recovered')end
  if b._counterTask or b._guardReturnLeg or b._guardTravel then return Clear('other_owner_handoff')end
  if D(b:GetLocation(),s.from)>=1000 and GetUnitToUnitDistance(b,s.tower)>s.tower:GetAttackRange()+350 and hp>=.55 then return Clear('safe_progress')end
 end
 local base=b._baseExec
 if base and base.member then if s then return Clear('base_owner_handoff')end;return 0 end -- Existing base survival/exit owner remains authoritative.
 if b:IsInvulnerable()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:IsNightmared()or b:NumQueuedActions()>0 then return 0 end
 if not s then
  if now<0 or now<(b._towerRetreatCheckAt or -999)or hp>=.5
   or b._counterTask or b._guardReturnLeg or b._guardTravel or not b:WasRecentlyDamagedByTower(2)then return 0 end
  b._towerRetreatCheckAt=now+.25
  local tower
  for _,u in ipairs(b:GetNearbyTowers(1600,true)or{})do
   if V(u)and u:CanBeSeen()and GetUnitToUnitDistance(b,u)<=u:GetAttackRange()+350 then tower=u;break end
  end
  if not tower then return 0 end
  local mode=b:GetActiveMode();local nativeRetreat=mode==BOT_MODE_RETREAT
  if not nativeRetreat then
   local eligible=mode==BOT_MODE_LANING or mode==BOT_MODE_ATTACK or mode==BOT_MODE_TEAM_ROAM
    or mode==BOT_MODE_ROAM or mode==BOT_MODE_GANK or mode==BOT_MODE_FARM or mode==BOT_MODE_ASSEMBLE or mode==BOT_MODE_EVASIVE_MANEUVERS
    or mode==BOT_MODE_PUSH_TOWER_TOP or mode==BOT_MODE_PUSH_TOWER_MID or mode==BOT_MODE_PUSH_TOWER_BOT
   if not eligible or tower:GetAttackTarget()~=b then return 0 end
   -- Current real tower focus plus a short incoming-damage budget can request
   -- the existing retreat executor before it reaches a nearly lethal HP state.
   -- A large buffed health pool is not unsafe merely because its fraction is low.
   local one=b:GetActualIncomingDamage(tower:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
   local budget=b:GetActualIncomingDamage(tower:GetAttackDamage()*math.max(.1,tower:GetAttackSpeed())*4,DAMAGE_TYPE_PHYSICAL)
   budget=math.max(0,budget-b:GetHealthRegen()*4)
   if b:GetHealth()>math.max(one*4,budget*1.7)then return 0 end
  end
  local p=b:GetLocation();s={at=now,untilTime=now+8,tower=tower,from=Vector(p.x,p.y,p.z)};b._towerRetreatHandoff=s
  print('[TOWER_RETREAT_HANDOFF] t='..now..' pid='..b:GetPlayerID()..' phase='..(nativeRetreat and'original_retreat_retained'or'observed_tower_danger_native_retreat')..' tower='..tower:GetUnitName()..' until='..s.untilTime)
 end
 return 1.02 -- Same native retreat executor as defensive-flight handoff; no foot orders here.
end
function X.Desire(b)
 local s=Update(b)
 if s and s.flightOnly then return 0 end
 if not s then return TowerDesire(b)end
 if b:IsChanneling()or b:IsStunned()or b:IsHexed()or b:IsRooted()then return 0 end
 -- A real defensive flight already moved meaningfully. Retain its original
 -- retreat mode through native invulnerability and the landing-state delay.
 if not s.landedAt then
  if s.travelObserved and D(b:GetLocation(),s.from)>=300 then return 1.02 end
  return 0
 end
 if b:IsInvulnerable()or b:IsUsingAbility()or b:IsCastingAbility()then return 0 end
 return 1.02 -- Bounded local handoff only; Valve still chooses every retreat move/item/TP.
end
function X.LeapInFlight(b)
 local s=Update(b)
 return s and s.leap and(not s.castObserved and DotaTime()<s.commitUntil
  or s.castObserved and DotaTime()<(s.airUntil or-1))or false
end
function X.BlockFlightOrder(b,action)
 if not(action=='Action_ClearActions'or action:find('Move',1,true)or action:find('Attack',1,true))then return false end
 if X.LeapInFlight(b)then return true end
 -- Protect a real Ball Lightning regardless of offensive/defensive intent.
 -- No task timer: native phase/modifier end immediately releases foot orders.
 if Own(b)then
  -- Leap has no cooldown to observe. Record its real flight before rejecting foot orders.
  if b:HasModifier('modifier_mirana_leap')then Update(b);return true end
  if b:HasModifier('modifier_storm_spirit_ball_lightning')then return true end
  if b:IsCastingAbility()or b:IsUsingAbility()then
   local active=b:GetCurrentActiveAbility()
   if active and not active:IsNull()and active:GetName()=='storm_spirit_ball_lightning'
    and active:IsInAbilityPhase()then return true end
  end
 end
 local s=Update(b);if not s or s.landedAt then return false end
 return s.ability.IsInAbilityPhase and s.ability:IsInAbilityPhase()
  or s.name=='storm_spirit_ball_lightning'and b:HasModifier('modifier_storm_spirit_ball_lightning')
  or travelMods[s.name]and b:HasModifier(travelMods[s.name])or s.castObserved and b:IsInvulnerable()or false
end
return X
