
-- Local spell value only; original mode and shared movement/escape owners remain authoritative.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function Ready(a)return a and not a:IsNull()and a:GetLevel()>0 and a:IsActivated()and not a:IsHidden()and a:IsFullyCastable()end
local function M(n)return require(GetScriptDirectory()..'/FuncLib/systems/'..n)end
local function HP(b)return b:GetHealth()/math.max(1,b:GetMaxHealth())end
local function Protected(t)return t:IsInvulnerable()or t:IsAttackImmune()or t:HasModifier('modifier_abaddon_borrowed_time')or t:HasModifier('modifier_dazzle_shallow_grave')or t:HasModifier('modifier_oracle_false_promise_timer')end
local function Hero(b,t,Fu)return V(t)and t:IsHero()and t:GetTeam()~=b:GetTeam()and not t:IsIllusion()and not Fu.IsSuspiciousIllusion(t)and not Protected(t)end
local function Building(b,t)return V(t)and t:IsBuilding()and t:GetTeam()~=b:GetTeam()and not Protected(t)and not t:HasModifier('modifier_fountain_glyph')and not t:HasModifier('modifier_backdoor_protection_active')end
local function Count(b,r)
 local enemies,friends,damage=0,1,0
 for _,u in ipairs(b:GetNearbyHeroes(r,true,BOT_MODE_NONE)or{})do if V(u)and not u:IsIllusion()then
  enemies=enemies+1
  if u:GetAttackTarget()==b then damage=damage+math.max(0,u:GetEstimatedDamageToTarget(true,b,1.2,DAMAGE_TYPE_ALL))end
 end end
 for _,u in ipairs(b:GetNearbyHeroes(r,false,BOT_MODE_NONE)or{})do if u~=b and V(u)and not u:IsIllusion()and HP(u)>.4 and not u:IsStunned()and not u:IsHexed()then friends=friends+1 end end
 return enemies,friends,damage
end
function X.EscapeCost(b)
 local a=b:GetAbilityByName('clinkz_wind_walk')
 if a and not a:IsNull()and a:GetLevel()>0 and a:IsActivated()and not a:IsHidden()and a:GetCooldownTimeRemaining()<4 then return a:GetManaCost()end
 return 0
end
function X.ManaAfter(b,a)return b:GetMana()-a:GetManaCost()end
function X.Finish(b,t,Fu)
 if not Hero(b,t,Fu)or GetUnitToUnitDistance(b,t)>b:GetAttackRange()+30 then return false end
 local damage=b:GetAttackDamage();local w=b:GetAbilityByName('clinkz_searing_arrows')
 if Ready(w)then damage=damage+w:GetSpecialValueInt('damage_bonus')end
 return Fu.WillKillTarget(t,damage,DAMAGE_TYPE_PHYSICAL,b:GetAttackPoint()+.3)
end
function X.Walk(b,a,t,Fu)
 if not Ready(a)or b:HasModifier('modifier_clinkz_wind_walk')or b:IsInvisible()then return false end
 local foes,allies,incoming=Count(b,1200);local lethal=incoming>b:GetHealth()*.8 or HP(b)<.3
 local pressured=foes>0 and(b:WasRecentlyDamagedByAnyHero(1.5)or incoming>0)
 if Fu.IsRetreating(b)and pressured then
  if not lethal and X.Finish(b,t,Fu)and allies+1>=foes then return false end
  return true
 end
 local own=b:GetAttackTarget()
 if Building(b,own)and GetUnitToUnitDistance(b,own)<=b:GetAttackRange()+50 and HP(b)>.5 and foes<=allies and not lethal then return false end
 if Fu.IsGoingOnSomeone(b)and Hero(b,t,Fu)then
  local distance=GetUnitToUnitDistance(b,t)
  if distance<=b:GetAttackRange()+50 then return false end
  if distance>900 and distance<=2400 and HP(b)>.55 then
   local helpers=Fu.GetAlliesNearLoc(t:GetLocation(),1200)or{};local defenders=Fu.GetEnemiesNearLoc(t:GetLocation(),1200)or{}
   if #helpers>=#defenders or #defenders<=1 and HP(b)>.7 and HP(t)<.8 then return true end
  end
 end
 -- Retain ordinary travel choices, using current destinations rather than a new movement task.
 local destination
 if Fu.IsFarming(b)then destination=b.farmLocation
 elseif Fu.IsLaning(b)and DotaTime()<570 and foes==0 and X.ManaAfter(b,a)>b:GetMaxMana()*.6 then destination=GetLaneFrontLocation(b:GetTeam(),b:GetAssignedLane(),0)
 elseif Fu.IsDoingRoshan(b)then destination=Fu.GetCurrentRoshanLocation()
 elseif Fu.IsDoingTormentor(b)then destination=Fu.GetTormentorLocation(b:GetTeam())end
 return destination and GetUnitToLocationDistance(b,destination)>3200 or false
end
function X.Strafe(b,a,t,Fu)
 if not Ready(a)or b:IsDisarmed()or b:HasModifier('modifier_clinkz_strafe')then return false end
 local valid=Hero(b,t,Fu)or Building(b,t)or V(t)and(Fu.IsRoshan(t)or Fu.IsTormentor(t))
 local reach=b:GetAttackRange()+math.max(0,a:GetSpecialValueInt('attack_range_bonus'))-20
 if valid and GetUnitToUnitDistance(b,t)<=reach then
  if Hero(b,t,Fu)and X.Finish(b,t,Fu)then return false end
  local foes,allies=Count(b,1100)
  if foes>allies+1 and HP(b)<.6 then return false end
  return X.ManaAfter(b,a)>=X.EscapeCost(b)
 end
 if Fu.IsFarming(b)or Fu.IsPushing(b)or Fu.IsDefending(b)then
  local pack=b:GetNearbyNeutralCreeps(800)or{};local lane=b:GetNearbyLaneCreeps(800,true)or{}
  return Fu.IsAttacking(b)and(#pack>=3 or #lane>=4)and X.ManaAfter(b,a)>=X.EscapeCost(b)+b:GetMaxMana()*.1
 end
 return false
end
function X.Arrows(b,a,t,Fu)
 if not a or a:IsNull()or a:GetLevel()<=0 or not a:IsActivated()or a:IsHidden()then return end
 local desired=false
 if not b:IsDisarmed()and V(t)and t:GetTeam()~=b:GetTeam()and not Protected(t)and GetUnitToUnitDistance(b,t)<=b:GetAttackRange()+50 then
  local combat=Hero(b,t,Fu)or Building(b,t)or Fu.IsRoshan(t)or Fu.IsTormentor(t)
  local reserve=combat and X.EscapeCost(b)or X.EscapeCost(b)+b:GetMaxMana()*.25
  desired=not M('human_last_hit').Skip(b,t)and (b:GetMana()>=a:GetManaCost()+reserve or combat and X.Finish(b,t,Fu)and b:GetMana()>=a:GetManaCost())
 end
 if a:GetAutoCastState()~=desired then a:ToggleAutoCast()end
end
function X.PactTarget(b,a,Fu)
 if not Ready(a)then return nil end
 local gain=a:GetSpecialValueInt('health_gain');local missing=b:GetMaxHealth()-b:GetHealth()
 local buff=b:HasModifier('modifier_clinkz_death_pact');local left=0
 if buff then local i=b:GetModifierByName('modifier_clinkz_death_pact');left=i and i>=0 and b:GetModifierRemainingDuration(i)or 45 end
 if buff and missing<math.max(100,gain*.7)and left>3 then return nil end
 local focus=b:GetAttackTarget()
 if Hero(b,focus,Fu)and X.Finish(b,focus,Fu)and HP(b)>.4 then return nil end
 local range=a:GetCastRange();local best,score;local seen={}
 for _,list in ipairs({b:GetNearbyCreeps(range,true)or{},b:GetNearbyNeutralCreeps(range)or{}})do
  for _,u in ipairs(list)do if not seen[u]then seen[u]=true
   if V(u)and u:GetTeam()~=b:GetTeam()and u:IsCreep()and not u:IsHero()and not u:IsAncientCreep()and not u:IsInvulnerable()
    and u:GetLevel()<=a:GetSpecialValueInt('creep_level')and GetUnitToUnitDistance(b,u)<=range-12 and not M('human_last_hit').Skip(b,u)then
    local value=GetUnitToUnitDistance(b,u)-math.min(600,u:GetHealth())*.2
    if not score or value<score then best,score=u,value end
   end
  end end
 end
 -- Current native Bot entity-order tests did not consume friendly Skeleton Archers; server-control casts did.
 -- Do not repeatedly submit ineffective friendly orders or consume a productive army; real enemy food remains legal.
 return best
end
return X
