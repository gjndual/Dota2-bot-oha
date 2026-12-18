
-- Evaluate Edict's real split pool. No movement, target assignment or queue owner.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Dist(b,u)local p,q=b:GetLocation(),u:GetLocation();local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function Eligible(b,u,r)return V(u)and u:GetTeam()~=b:GetTeam()and u:CanBeSeen()and not u:IsInvulnerable()and Dist(b,u)<=r end
local function Building(u)return u:IsBuilding()end
local function Exposed(u)return not u:IsInvulnerable()and not u:IsAttackImmune()
 and not u:HasModifier('modifier_fountain_glyph')and not u:HasModifier('modifier_backdoor_protection_active')end
local function ValuableHero(u,Fu)
 return u:IsHero()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
  and not u:HasModifier('modifier_abaddon_borrowed_time')
  and not(u:HasModifier('modifier_dazzle_shallow_grave')and u:GetHealth()<100)
  and not u:HasModifier('modifier_oracle_false_promise_timer')
end
function X.Assess(b,a,Fu)
 if not b or b~=GetBot()or not V(b)or b:IsIllusion()or not a or a:IsNull()
  or a:GetName()~='leshrac_diabolic_edict'or not a:IsTrained()or a:IsHidden()
  or not a:IsActivated()or not a:IsFullyCastable()then return false,'invalid'end
 if Fu.CanNotUseAbility(b)then return false,'occupied'end
 if b:HasModifier('modifier_leshrac_diabolic_edict')then return false,'already_active'end
 local now=DotaTime();local old=b._edictAssessment
 if old and old.at==now and old.ability==a then return old.ok,old.reason,old.detail end
 local function Done(ok,why,d)b._edictAssessment={at=now,ability=a,ok=ok,reason=why,detail=d};return ok,why,d end
 local r=a:GetSpecialValueInt('radius');local all,ids={},{}
 local heroes,buildings,basics={},{},{}
 local function Add(u)
  if not ids[u]and Eligible(b,u,r)then
   ids[u]=true
   -- Protected buildings do not justify a siege cast. Other nearby actual
   -- damage recipients still remain eligible for a useful combat/farming cast.
   if Building(u)then if Exposed(u)then all[#all+1]=u;buildings[#buildings+1]=u end
   else all[#all+1]=u;if u:IsHero()then heroes[#heroes+1]=u else basics[#basics+1]=u end end
  end
 end
 for _,list in ipairs({b:GetNearbyHeroes(r,true,BOT_MODE_NONE)or{},b:GetNearbyCreeps(r,true)or{},
  b:GetNearbyNeutralCreeps(r)or{},b:GetNearbyTowers(r,true)or{},b:GetNearbyBarracks(r,true)or{}})do
  for _,u in ipairs(list)do Add(u)end
 end
 local ancient=GetAncient(b:GetTeam()==TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT);if ancient then Add(ancient)end
 local target=b:GetAttackTarget();if target then Add(target)end
 if #all==0 then return Done(false,'no_actual_recipient')end
 local hits=a:GetSpecialValueInt('num_explosions');local damage=a:GetSpecialValueFloat('damage');local perBlast=a:GetSpecialValueInt('targets')
 if hits<=0 or damage<=0 or perBlast<=0 then return Done(false,'unknown_native_values')end
 local expected=damage*hits*math.min(perBlast,#all)/#all
 local detail={pool=#all,heroes=#heroes,basics=#basics,buildings=#buildings,expected=expected,radius=r}
 local reserve=require(GetScriptDirectory()..'/FuncLib/systems/pulse_policy').Reserve(b,Fu,#heroes>0)
 detail.reserve=reserve
 if b:GetMana()-a:GetManaCost()<reserve then return Done(false,'upcoming_control_escape_budget',detail)end
 -- Pure, debuff-immunity-piercing Edict is still useful against BKB/ethereal
 -- heroes. Do not apply a non-magic-immune spell gate to this actual ability.
 for _,u in ipairs(heroes)do
  if ValuableHero(u,Fu)and(target==u or Fu.IsGoingOnSomeone(b)or Fu.IsInTeamFight(b,1200)or b:WasRecentlyDamagedByAnyHero(3))
   and expected>=math.max(90,math.min(220,u:GetHealth()*.18))then return Done(true,'useful_combat',detail)end
 end
 for _,u in ipairs(buildings)do
  if(target==u or Fu.IsPushing(b)or b._baseExec and b._baseExec.target==u)
   and expected>=math.min(200,math.max(60,u:GetHealth()*.15))then return Done(true,'exposed_building',detail)end
 end
 if target and Eligible(b,target,r)and(Fu.IsDoingRoshan(b)and Fu.IsRoshan(target)or Fu.IsDoingTormentor(b)and Fu.IsTormentor(target))
  and b:GetHealth()/math.max(1,b:GetMaxHealth())>.6 then return Done(true,'actual_boss',detail)end
 if #heroes==0 and #basics>0 and #basics<=3 and Fu.IsFarming(b)
  and(b:GetMana()-a:GetManaCost())/math.max(1,b:GetMaxMana())>.35
  and not b:HasModifier('modifier_leshrac_pulse_nova')then
  local pending=false
  for _,u in ipairs(b:GetNearbyTowers(1000,true)or{})do
   if V(u)and u:CanBeSeen()then pending=true;break end
  end
  if not pending then return Done(true,'small_actual_farm_pool',detail)end
 end
 return Done(false,'split_pool_or_protected_objective',detail)
end
function X.Desire(b,a,Fu)local yes=X.Assess(b,a,Fu);return yes and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_NONE end
function X.Try(b,a,Fu)
 local before=b._ohaAbilityOrderSerial or 0
 if X.Desire(b,a,Fu)>0 then b:Action_UseAbility(a)end
 return (b._ohaAbilityOrderSerial or 0)~=before
end
function X.Allow(b,a,action,Fu)
 if action~='Action_UseAbility'then return false end
 local yes,why,d=X.Assess(b,a,Fu)
 if yes then print('[EDICT_TACTICS] t='..DotaTime()..' pid='..b:GetPlayerID()..' reason='..why..' pool='..tostring(d and d.pool)..' expected='..tostring(d and d.expected)..' reserve='..tostring(d and d.reserve))end
 return yes
end
return X
