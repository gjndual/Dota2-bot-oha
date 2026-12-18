-- Capability-based local support actions. Never walks or takes a macro task.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Ready(b,a)
 return a and not a:IsNull()and not a:IsHidden()and a:IsActivated()and a:IsFullyCastable()
  and not b:IsSilenced()and not b:IsStunned()and not b:IsHexed()
end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Order(b,a,point)
 local serial=b._ohaAcceptedAbilityOrderSerial or 0
 if point then b:Action_UseAbilityOnLocation(a,point)else b:Action_UseAbility(a)end
 return (b._ohaAcceptedAbilityOrderSerial or 0)>serial
end
function X.HealingWanted(u)
 return V(u)and u:IsHero()and not u:IsIllusion()and not u:IsInvulnerable()
  and not u:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
  and not u:HasModifier('modifier_ice_blast')
end
function X.RestorationAdvice(b,a,duringChannel)
 if not Ready(b,a)or DotaTime()<(b._ohaRestorationNext or -1)then return false end
 if duringChannel then
  local active=b:GetCurrentActiveAbility()
  if not b:IsChanneling()or not active or active:GetName()~='witch_doctor_death_ward'then return false end
 elseif b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return false end
 local radius=a:GetSpecialValueInt('radius');local enabled=a:GetToggleState()
 local allies=b:GetNearbyHeroes(math.min(1600,radius),false,BOT_MODE_NONE)or{};allies[#allies+1]=b
 local start,keep,critical=false,false,false
 for _,u in ipairs(allies)do
  if X.HealingWanted(u)and GetUnitToUnitDistance(b,u)<=radius then
   local hp=HP(u);local missing=u:GetMaxHealth()-u:GetHealth()
   local promise=u:HasModifier('modifier_oracle_false_promise_timer')and(hp<.75 or u:WasRecentlyDamagedByAnyHero(1.5))
   if hp<.6 and missing>=100 or promise then start=true end
   if hp<.9 and missing>=80 or promise then keep=true end
   if hp<.25 then critical=true end
  end
 end
 local desired=enabled and keep or start
 local reserve=math.max(80,b:GetMaxMana()*.22)
 local ultimate=b:GetAbilityByName('witch_doctor_death_ward')
 if ultimate and not ultimate:IsNull()and ultimate:IsTrained()then reserve=math.max(reserve,ultimate:GetManaCost()+75)end
 if critical then reserve=math.max(40,b:GetMaxMana()*.12)end
 if b:GetMana()<reserve then desired=false end
 return enabled~=desired
end
function X.Restoration(b,duringChannel)
 local a=b:GetAbilityByName('witch_doctor_voodoo_restoration')
 if not X.RestorationAdvice(b,a,duringChannel)then return false end
 if Order(b,a)then b._ohaRestorationNext=DotaTime()+.8;return true end
 return false
end
function X.Hand(b,Fu)
 local a=b:GetAbilityByName('chen_hand_of_god')
 if not Ready(b,a)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or b:IsInvisible()or b._enigmaCombo or b._invokerPlan then return false end
 local victim
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if X.HealingWanted(u)and u:GetTeam()==b:GetTeam()and DotaTime()>=(u._ohaGlobalHealUntil or -1)
   and u:WasRecentlyDamagedByAnyHero(1.5)
   and (HP(u)<.25 or u:HasModifier('modifier_oracle_false_promise_timer')and HP(u)<.65)then victim=u;break end
 end
 if victim and Order(b,a)then victim._ohaGlobalHealUntil=DotaTime()+1;return true end
 return false
end
function X.WardPoint(b,a,Fu)
 if not Ready(b,a)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or b:IsInvisible()or b._guardTravel or b._counterTask or b._enigmaCombo or b._invokerPlan
  or Fu.IsRetreating(b)or b:WasRecentlyDamagedByAnyHero(2)
  or not(Fu.IsPushing(b)or Fu.IsDefending(b)or Fu.IsFarming(b)or Fu.IsDoingRoshan(b))then return nil end
 if math.floor(a:GetBehavior()/16)%2~=1 then return nil end
 if b:GetMana()-a:GetManaCost()<math.max(100,b:GetMaxMana()*.35)then return nil end
 for _,e in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)then return nil end
 end
 local t=b:GetAttackTarget()
 if not V(t)or t:IsHero()or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()or t:IsInvulnerable()or t:IsAttackImmune()
  or t:GetHealth()<b:GetAttackDamage()*2 or GetUnitToUnitDistance(b,t)>1000 then return nil end
 local nearby=0
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIES)or{})do
  if V(u)and u:GetUnitName():find('npc_dota_venomancer_plague_ward',1,true)
   and u:GetPlayerID()==b:GetPlayerID()and GetUnitToUnitDistance(u,t)<750 then nearby=nearby+1 end
 end
 local limit=(t:IsBuilding()or Fu.IsDoingRoshan(b))and 2 or 1
 if nearby>=limit then return nil end
 local p,q=t:GetLocation(),b:GetLocation();local dx,dy=q.x-p.x,q.y-p.y;local d=math.max(1,math.sqrt(dx*dx+dy*dy))
 p=Vector(p.x+dx*math.min(250,d)/d,p.y+dy*math.min(250,d)/d,p.z)
 if GetUnitToLocationDistance(b,p)>a:GetCastRange()-15 or not IsLocationPassable(p)then return nil end
 return p
end
function X.Try(b,Fu)
 if X.Hand(b,Fu)or X.Restoration(b,false)then return true end
 local a=b:GetAbilityByName('venomancer_plague_ward');local p=X.WardPoint(b,a,Fu)
 return p and Order(b,a,p)or false
end
return X
