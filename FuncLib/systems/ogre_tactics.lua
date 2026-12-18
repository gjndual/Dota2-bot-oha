-- Ogre's visible local spell economy and attack-buff value. No movement, tasks or cast executor.
local X={}
local buff='modifier_ogre_magi_bloodlust'
local controls={'ogre_magi_fireblast','ogre_magi_unrefined_fireblast','rubick_telekinesis'}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Ready(a,horizon)return a and not a:IsNull()and a:IsTrained()and not a:IsHidden()and a:IsActivated()and a:GetCooldownTimeRemaining()<=(horizon or 0)end
local function Left(u,n)local i=u:GetModifierByName(n);return i and i>=0 and math.max(0,u:GetModifierRemainingDuration(i))or 0 end
function X.Reserve(b)
 local cost
 -- Use real available skills. A copied/stolen buff never reserves a spell it lacks.
 for _,n in ipairs(controls)do
  local a=b:GetAbilityByName(n)
  if Ready(a,6)then local c=a:GetManaCost();cost=not cost and c or math.min(cost,c)end
 end
 return cost or 0
end
local function Threats(b)
 local out={}
 for _,e in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not e:IsIllusion()and not e:IsInvulnerable()then out[#out+1]=e end
 end
 return out
end
function X.AllowBuff(b,a,t)
 if not b or not a or a:IsNull()or a:GetName()~='ogre_magi_bloodlust'then return true end
 if not V(t)or t:GetTeam()~=b:GetTeam()or Left(t,buff)>2 then return false end
 local mana=b:GetMana()-a:GetManaCost()
 local reserve=X.Reserve(b)
 if mana>=reserve then return true end
 -- Last-mana movement save: only a genuinely pressured retreating ally, with no
 -- affordable in-range disable. It cannot be used to justify a routine refresh.
 if not t:IsHero()or t:IsIllusion()or HP(t)>.35 or not t:WasRecentlyDamagedByAnyHero(1.5)
  or t:IsRooted()or t:IsStunned()or t:IsHexed()or t:IsChanneling()
  or t:GetActiveMode()~=BOT_MODE_RETREAT then return false end
 for _,e in ipairs(Threats(b))do
  if not e:IsMagicImmune()then
   for _,n in ipairs(controls)do
    local q=b:GetAbilityByName(n)
    if Ready(q,0)and q:IsFullyCastable()and GetUnitToUnitDistance(b,e)<=q:GetCastRange()then return false end
   end
  end
 end
 return true
end
function X.AllowOrder(b,a,t)
 if not a or a:IsNull()then return true end
 if a:GetName()=='ogre_magi_bloodlust'then return X.AllowBuff(b,a,t)end
 if a:GetName()~='ogre_magi_ignite'or b:GetMana()-a:GetManaCost()>=X.Reserve(b)then return true end
 if V(t)and t:CanBeSeen()and t:GetTeam()~=b:GetTeam()then
  -- Only the first burn second is a reliable finisher, not the entire dispellable DoT.
  if t:GetActualIncomingDamage(a:GetSpecialValueInt('burn_damage'),DAMAGE_TYPE_MAGICAL)>=t:GetHealth()then return true end
  if b:GetActiveMode()==BOT_MODE_RETREAT and b:WasRecentlyDamagedByHero(t,1.5)then
   for _,n in ipairs(controls)do
    local q=b:GetAbilityByName(n)
    if Ready(q,0)and q:IsFullyCastable()and not t:IsMagicImmune()
     and GetUnitToUnitDistance(b,t)<=q:GetCastRange()then return false end
   end
   return true
  end
 end
 return false
end
function X.BuffScore(b,a,u,Fu)
 if not V(u)or u:GetTeam()~=b:GetTeam()or u:IsIllusion()or u:IsInvulnerable()
  or Left(u,buff)>2 or u:IsStunned()or u:IsHexed()or u:IsDisarmed()or u:IsChanneling()
  or u:IsUsingAbility()or u:IsCastingAbility()then return nil end
 local t=u:GetAttackTarget()
 if not V(t)or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()or t:IsInvulnerable()or t:IsAttackImmune()
  or GetUnitToUnitDistance(u,t)>u:GetAttackRange()+120 then return nil end
 if t:IsHero()and Fu.IsSuspiciousIllusion(t)then return nil end
 if t:HasModifier('modifier_fountain_glyph')or t:HasModifier('modifier_backdoor_protection_active')then return nil end
 local kind=t:IsHero()and 3 or Fu.IsValidBuilding(t)and 2
  or (Fu.IsRoshan(t)or Fu.IsTormentor(t))and 2 or 1
 -- Current task must be productive already; a walking core earns no buff merely
 -- because its sheet damage or role is high.
 local speed=math.max(.2,u:GetAttackSpeed())
 local added=math.max(0,a:GetSpecialValueInt('bonus_attack_speed'))/100
 if u==b then added=added+math.max(0,a:GetSpecialValueInt('self_bonus'))/100 end
 added=math.min(added,math.max(0,7-speed))
 local marginal=u:GetAttackDamage()/math.max(.2,u:GetSecondsPerAttack())*added/speed
 local armor=math.max(0,t:GetActualIncomingDamage(100,DAMAGE_TYPE_PHYSICAL))/100
 local role=u:IsHero()and Fu.GetPosition(u)or 5
 local value=marginal*armor*(role<=3 and 1.12 or 1)
 if kind==3 then value=value*1.5 elseif kind==2 then value=value*1.3 end
 if u:GetHealth()<100 then value=value*.35 end
 return value,kind
end
function X.BuffTarget(b,a,Fu)
 if not Ready(a,0)or not a:IsFullyCastable()then return nil end
 local range=math.max(0,a:GetCastRange()+(b.GetCastRangeBonus and b:GetCastRangeBonus()or 0)-10)
 local units={b};local seen={[b]=true}
 for _,list in ipairs({b:GetNearbyHeroes(range,false,BOT_MODE_NONE)or{},b:GetNearbyTowers(range,false)or{},b:GetNearbyCreeps(range,false)or{}})do
  for _,u in ipairs(list)do if not seen[u]then seen[u]=true;units[#units+1]=u end end
 end
 local best,score,kind
 for _,u in ipairs(units)do
  if GetUnitToUnitDistance(b,u)<=range and X.AllowBuff(b,a,u)then
   local s,k=X.BuffScore(b,a,u,Fu)
   if s and s>0 and(not score or s>score)then best,score,kind=u,s,k end
  end
 end
 -- Preserve a local movement-speed rescue even if its recipient is not attacking.
 if not best then
  for _,u in ipairs(units)do
   if V(u)and u:IsHero()and not u:IsIllusion()and GetUnitToUnitDistance(b,u)<=range
    and u:GetActiveMode()==BOT_MODE_RETREAT and u:WasRecentlyDamagedByAnyHero(2)
    and not u:IsRooted()and not u:IsStunned()and not u:IsHexed()and X.AllowBuff(b,a,u)
    and (not best or HP(u)<HP(best))then best=u;kind=0 end
  end
 end
 return best,kind,score
end
return X
