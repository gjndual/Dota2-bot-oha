-- Current Haunt and basic Shadow Step are independent abilities. Local execution only.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Body(u)return V(u)and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')end
function X.CanLand(b,t,Fu)
 if not V(t)or not t:IsHero()or t:IsInvulnerable()or t:IsAttackImmune()or Fu.IsSuspiciousIllusion(t)or HP(b)<.4
  or Fu.IsRetreating(b)or b:IsRooted()then return false end
 local p=t:GetLocation()
 if Fu.IsLocationInChrono(p)or Fu.IsLocationInBlackHole(p)
  or require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)then return false end
 local friends,foes=0,0;local seen={}
 for _,a in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if a~=b and Body(a)and HP(a)>.35 and not a:IsStunned()and not a:IsHexed()and D(a:GetLocation(),p)<1000 then
   local id=a:GetPlayerID();if not seen[id]then seen[id]=true;friends=friends+1 end
  end
 end
 seen={}
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Body(e)and not Fu.IsSuspiciousIllusion(e)and D(e:GetLocation(),p)<1000 then
   local id=e:GetPlayerID();if not seen[id]then seen[id]=true;foes=foes+1 end
  end
 end
 return friends>=1 and friends+1>=foes or foes<=1 and HP(b)>.65
  and b:GetEstimatedDamageToTarget(true,t,3,DAMAGE_TYPE_PHYSICAL)>t:GetHealth()*.65
end
-- Global Haunt is not a substitute for an available local Shadow Step.
-- Count actual visible bodies in distinct ongoing fights, never illusions or fog.
local function HauntValue(b,t,Fu)
 local foes=GetUnitList(UNIT_LIST_ENEMY_HEROES)or{}
 local allies=GetUnitList(UNIT_LIST_ALLIED_HEROES)or{}
 local involved,seen=0,{}
 for _,e in ipairs(foes)do if Body(e)and not Fu.IsSuspiciousIllusion(e)then
  local engaged=false
  for _,a in ipairs(allies)do if a~=b and Body(a)and D(a:GetLocation(),e:GetLocation())<1100
   and(a:GetAttackTarget()==e or a:WasRecentlyDamagedByHero(e,2))then engaged=true;break end end
  if engaged and not seen[e:GetPlayerID()]then seen[e:GetPlayerID()]=true;involved=involved+1 end
 end end
 local focus,finishDamage,urgent=0,0,t:IsChanneling()
 for _,a in ipairs(allies)do if a~=b and Body(a)and D(a:GetLocation(),t:GetLocation())<1000 then
  if a:WasRecentlyDamagedByHero(t,2)and HP(a)<.4 then urgent=true end
  if a:GetAttackTarget()==t then
   focus=focus+1
   local damage=a:GetEstimatedDamageToTarget(true,t,2,DAMAGE_TYPE_ALL)
   if type(damage)=='number'and damage==damage and damage>0 and damage<math.huge then finishDamage=finishDamage+damage end
  end
 end end
 if not urgent and focus>=2 and finishDamage>=t:GetHealth()then return false end
 if involved>=2 then return true end
 local step=b:GetAbilityByName('spectre_shadow_step');local range=step and step:GetCastRange()or 1000
 -- One remote ally can still genuinely need global help. Nearby single-target
 -- fights keep the cheap basic ability; no extra reserve blocks an emergency.
 return GetUnitToUnitDistance(b,t)>range+100 and(focus<2 or urgent)
end
function X.Choose(b,a,global,Fu)
 if not a or a:IsHidden()or not a:IsTrained()or not a:IsFullyCastable()or Fu.IsRetreating(b)then return nil end
 local best,score
 for _,t in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if V(t)and X.CanLand(b,t,Fu)then
   local d=GetUnitToUnitDistance(b,t)
   local supported=false
   for _,ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
    if ally~=b and Body(ally)and HP(ally)>.35 and D(ally:GetLocation(),t:GetLocation())<1000
     and (ally:WasRecentlyDamagedByAnyHero(2)or ally:GetAttackTarget()==t)then supported=true;break end
   end
   if (global and supported and HauntValue(b,t,Fu))
    or (not global and d>500 and d<=a:GetCastRange()and Fu.IsGoingOnSomeone(b))then
    local value=(t:IsChanneling()and 500 or 0)+(t:GetAttackRange()>400 and 150 or 0)
     +(1-HP(t))*200+(supported and 100 or 0)-math.min(6000,d)*.01
    if not score or value>score then best,score=t,value end
   end
  end
 end
 return best
end
-- Only images observed after this bot's own acknowledged invocation can be
-- used for Reality. Haunt images expose only modifier_illusion in the Bot API;
-- ordinary Manta/illusion-rune copies must never be substituted for them.
local function OwnedImage(b,u)
 return u and not u:IsNull()and u:IsAlive()and u:IsIllusion()
  and u:GetUnitName()==b:GetUnitName()and u:GetPlayerID()==b:GetPlayerID()and u:GetTeam()==b:GetTeam()
end
local function Images(b)
 local out={};for _,u in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do if OwnedImage(b,u)then out[#out+1]=u end end;return out
end
function X.BeginImages(b,a)
 local s=b._spectreImagePlan or{images={},pending={}};b._spectreImagePlan=s
 local seen={};for _,u in ipairs(Images(b))do seen[u]=true end
 -- A blocked/retried request replaces its old snapshot, so an intervening Manta
 -- cannot later be adopted when the same invocation finally succeeds.
 for i=#s.pending,1,-1 do if s.pending[i].ability==a then table.remove(s.pending,i)end end
 s.pending[#s.pending+1]={ability=a,cd=a:GetCooldownTimeRemaining(),seen=seen,at=DotaTime(),duration=a:GetSpecialValueFloat('duration')}
end
function X.ObserveImages(b)
 local s=b._spectreImagePlan;if not s then return end
 local now=DotaTime()
 for u,untilTime in pairs(s.images)do if now>=untilTime or not OwnedImage(b,u)then s.images[u]=nil end end
 if #s.pending==0 then return end
 local images=Images(b)
 for i=#s.pending,1,-1 do local p=s.pending[i];local count=0
  if now-p.at<=.8 and p.ability:GetCooldownTimeRemaining()>p.cd+.1 then
   for _,u in ipairs(images)do if not p.seen[u]then s.images[u]=now+math.max(.1,p.duration);count=count+1 end end
  end
  if count>0 or now-p.at>.8 then table.remove(s.pending,i)end
 end
end
function X.RealityPoint(b,target,Fu)
 X.ObserveImages(b);local s=b._spectreImagePlan;if not s or not X.CanLand(b,target,Fu)then return nil end
 local best,distance
 for u in pairs(s.images)do
  local p=u:GetLocation();local d=D(p,target:GetLocation())
  if d<=350 and GetUnitToUnitDistance(b,u)>200 and not Fu.IsLocationInChrono(p)and not Fu.IsLocationInBlackHole(p)
   and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
   and(not distance or d<distance)then best,distance=p,d end
 end
 return best
end

function X.Follow(b,dagger,Fu)
 local s=b._spectreAssault;if not s then return false end
 if DotaTime()>s.untilTime or not X.CanLand(b,s.target,Fu)then b._spectreAssault=nil;return false end
 if b:IsUsingAbility()or b:IsCastingAbility()or b:IsChanneling()or b:NumQueuedActions()>0 then return true end
 if DotaTime()<s.after then return true end
 if s.stage=='dagger' then
  s.stage='manta';s.after=DotaTime()+.5
  if dagger:IsFullyCastable()and not b:IsSilenced()and GetUnitToUnitDistance(b,s.target)<=dagger:GetCastRange()then
   b:Action_UseAbilityOnEntity(dagger,s.target);return true
  end
 end
 if s.stage=='manta'then
  b._spectreAssault=nil
  if b:IsMuted()then return false end
  for i=0,5 do local a=b:GetItemInSlot(i)
   if a and a:GetName()=='item_manta'and a:IsFullyCastable()and GetUnitToUnitDistance(b,s.target)<=b:GetAttackRange()+220 then
    b:Action_UseAbility(a);return true
   end
  end
 end
 return false
end

do local raw=X.CanLand;X.CanLand=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spectre_planErrorNext or -1)then b._spectre_planErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spectre_plan function=CanLand error='..tostring(value))end
 return false
end end
do local raw=X.Choose;X.Choose=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spectre_planErrorNext or -1)then b._spectre_planErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spectre_plan function=Choose error='..tostring(value))end
 return nil
end end
do local raw=X.Follow;X.Follow=function(b,...)
 local ok,value=pcall(raw,b,...);if ok then return value end
 if b and DotaTime()>=(b._spectre_planErrorNext or -1)then b._spectre_planErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=spectre_plan function=Follow error='..tostring(value))end
 return false
end end
return X
