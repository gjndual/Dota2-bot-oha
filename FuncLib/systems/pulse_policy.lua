

-- Pulse Nova owns only its toggle decision, never movement or other action queues.

local X={}

local function V(u)return u and not u:IsNull()and u:IsAlive()end

local function D(b,u)local p,q=b:GetLocation(),u:GetLocation();local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end

local function Ready(a,item)return a and not a:IsNull()and(item or a:IsTrained())and not a:IsHidden()and a:IsActivated()and a:GetCooldownTimeRemaining()<=2.5 end

local function Enemy(b,u,Fu,r)

 return V(u)and u:GetTeam()~=b:GetTeam()and u:CanBeSeen()and not u:IsInvulnerable()

  and D(b,u)<=r and Fu.CanCastOnNonMagicImmune(u)

end

local controls={'leshrac_split_earth','leshrac_lightning_storm','rubick_telekinesis'}

local escapes={item_force_staff=true,item_caduceus=true,item_hurricane_pike=true,item_cyclone=true,item_wind_waker=true,item_glimmer_cape=true}

local function Budget(b,Fu,pressure)

 local control,escape,bkb=0,0,0

 for _,n in ipairs(controls)do local a=b:GetAbilityByName(n);if Ready(a)then control=math.max(control,a:GetManaCost())end end

 if pressure or Fu.IsRetreating(b)or b:WasRecentlyDamagedByAnyHero(3)then

  for i=0,5 do local a=b:GetItemInSlot(i)

   if Ready(a,true)and not b:IsMuted()then

    local n=a:GetName()

    if escapes[n]then escape=math.max(escape,a:GetManaCost())

    elseif n=='item_black_king_bar'then bkb=math.max(bkb,a:GetManaCost())end

   end

  end

 end

 return control+escape+bkb

end

local function Targets(b,a,Fu,r)

 local heroes,fakes=0,0

 for _,u in ipairs(b:GetNearbyHeroes(r,true,BOT_MODE_NONE)or{})do

  if Enemy(b,u,Fu,r)then if u:IsIllusion()or Fu.IsSuspiciousIllusion(u)then fakes=fakes+1 else heroes=heroes+1 end end

 end

 if heroes>0 then return true,'real_hero',true end

 if fakes>=2 and b:WasRecentlyDamagedByAnyHero(3)then return true,'nearby_illusions',true end

 local target=b:GetAttackTarget()

 if not target then return false,'no_actual_target',false end

 if(Fu.IsDoingRoshan(b)and Fu.IsRoshan(target)or Fu.IsDoingTormentor(b)and Fu.IsTormentor(target))

  and Enemy(b,target,Fu,r)and b:GetHealth()/math.max(1,b:GetMaxHealth())>.6 then return true,'boss',false end

 if Fu.IsPushing(b)or Fu.IsDefending(b)or Fu.IsFarming(b)then

  local creeps,ancients,ids=0,0,{}

  for _,list in ipairs({b:GetNearbyLaneCreeps(r,true)or{},b:GetNearbyNeutralCreeps(r)or{}})do

   for _,u in ipairs(list)do if not ids[u]and Enemy(b,u,Fu,r)then ids[u]=true;creeps=creeps+1;if u:IsAncientCreep()then ancients=ancients+1 end end end

  end

  if(Fu.IsPushing(b)or Fu.IsDefending(b))and creeps>=1 or creeps>=3 or ancients>=2 then return true,'creeps',false end

 end

 return false,'no_actual_target',false

end

function X.Assess(b,a,Fu)

 if not b or b~=GetBot()or not V(b)or b:IsIllusion()or not a or a:IsNull()

  or a:GetName()~='leshrac_pulse_nova'or not a:IsTrained()or a:IsHidden()or not a:IsActivated()then

  if b then b._pulsePolicy=nil end

  return false,'invalid'

 end

 if Fu.CanNotUseAbility(b)then return false,'occupied'end

 local now=DotaTime();local on=a:GetToggleState();local s=b._pulsePolicy

 if not s or s.ability~=a then s={ability=a,on=on,changed=now};b._pulsePolicy=s end

 if s.on~=on then s.on=on;s.changed=now;s.empty=nil;s.cached=nil end

 if s.cached and s.cached.at==now then return s.cached.ok,s.cached.reason,s.cached.detail end

 local function Done(ok,reason,detail)s.cached={at=now,ok=ok,reason=reason,detail=detail};return ok,reason,detail end

 -- The bot SDK rejects an active toggle order below its activation mana.

 -- Native off itself spends no mana. Close early enough to stay above the

 -- SDK gate, and do not spin on invalid requests after sudden mana loss.

 if not a:IsCooldownReady()then return Done(false,'toggle_cooldown')end

 local radius=a:GetSpecialValueInt('radius')

 local hit,kind,pressure=Targets(b,a,Fu,math.max(1,radius))

 local drain=a:GetSpecialValueFloat('mana_cost_per_second')

 if drain<=0 then return Done(false,'unknown_drain')end

 local reserve=Budget(b,Fu,pressure);local mana=b:GetMana()

 local detail={on=on,mana=mana,reserve=reserve,drain=drain,kind=kind,radius=radius}

 if on then

  local gate=a:GetManaCost()

  if mana<gate then return Done(false,'below_activation_api_gate',detail)end

  if mana<math.max(gate+drain*.5,reserve+drain*1.25)then return Done(true,'reserve_shutdown',detail)end

  if hit then s.empty=nil;return Done(false,'useful_active',detail)end

  s.empty=s.empty or now

  if now-s.empty>=.6 then return Done(true,'empty_shutdown',detail)end

  return Done(false,'range_grace',detail)

 end

 s.empty=nil

 if not hit then return Done(false,'no_actual_target',detail)end

 local cost=a:GetManaCost()

 local margin=kind=='boss'and 4 or kind=='creeps'and 3.5 or 2.5

 local stopFloor=math.max(cost+drain*.5,reserve+drain*1.25)

 if not a:IsFullyCastable()or mana<cost+stopFloor+drain*margin then return Done(false,'start_budget',detail)end

 return Done(true,'useful_start',detail)

end

function X.Desire(b,a,Fu)local yes=X.Assess(b,a,Fu);return yes and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_NONE end

function X.Try(b,a,Fu)

 if X.Desire(b,a,Fu)>0 then b:Action_UseAbility(a);return true end

 return false

end

function X.Allow(b,a,action,Fu)

 if action~='Action_UseAbility'then return false end

 local yes,why,d=X.Assess(b,a,Fu)

 if yes then print('[PULSE_POLICY] t='..DotaTime()..' pid='..b:GetPlayerID()..' reason='..why..' on='..tostring(d and d.on)..' mana='..tostring(d and d.mana)..' reserve='..tostring(d and d.reserve))end

 return yes

end

-- Read-only shared budget for other skills; existing Pulse decisions are unchanged.
function X.Reserve(b,Fu,pressure)return Budget(b,Fu,pressure)end
return X
