-- Confirm actual blink/Vacuum before Wall. No long blind cast queue.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Ready(a)return a and not a:IsNull()and not a:IsHidden()and a:IsFullyCastable()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Targets(b,Fu,p,r)
 local out={};for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)and not e:IsInvulnerable()and GetUnitToLocationDistance(e,p)<=r then out[#out+1]=e end
 end;return out
end
function X.Escape(b,Fu)
 local surge=b:GetAbilityByName('dark_seer_surge');if not Ready(surge)then return false end
 local retreat=Fu.IsRetreating(b)or b._battleExit and DotaTime()<b._battleExit.untilTime
 if not retreat and not(HP(b)<.55 and b:WasRecentlyDamagedByAnyHero(2))then return false end
 local radius=Fu.GetProperCastRange(false,b,surge:GetCastRange());local target
 if not b:HasModifier('modifier_dark_seer_surge')and #Targets(b,Fu,b:GetLocation(),850)>0 then target=b end
 if not target then
  for _,a in ipairs(b:GetNearbyHeroes(math.min(1600,radius),false,BOT_MODE_NONE)or{})do
   if V(a)and not a:IsIllusion()and not a:HasModifier('modifier_dark_seer_surge')and GetUnitToUnitDistance(b,a)<=radius
    and Fu.IsRetreating(a)and a:WasRecentlyDamagedByAnyHero(2)and #Targets(b,Fu,a:GetLocation(),750)>0 then target=a;break end
  end
 end
 if target then b._darkSeerPlan=nil;b:Action_UseAbilityOnEntity(surge,target);return true end
 return false
end
function X.Step(b,Fu)
 local s=b._darkSeerPlan;if not s then return false end
 if not V(b)or DotaTime()>s.deadline or HP(b)<.35 or b._battleExit and DotaTime()<b._battleExit.untilTime then b._darkSeerPlan=nil;return false end
 if b:IsStunned()or b:IsHexed()or b:IsSilenced()then b._darkSeerPlan=nil;return false end
 if b:IsUsingAbility()or b:IsCastingAbility()or b:IsChanneling()then return true end
 local vacuum=b:GetAbilityByName('dark_seer_vacuum');local wall=b:GetAbilityByName('dark_seer_wall_of_replica')
 if s.phase=='blink'then
  if s.blink:GetCooldownTimeRemaining()<=0 then return true end
  if GetUnitToLocationDistance(b,s.point)>Fu.GetProperCastRange(false,b,vacuum:GetCastRange())or #Targets(b,Fu,s.point,vacuum:GetSpecialValueInt('radius'))<2 then b._darkSeerPlan=nil;return false end
  b:Action_UseAbilityOnLocation(vacuum,s.point);s.phase='vacuum';s.at=DotaTime();return true
 elseif s.phase=='vacuum'then
  if vacuum:GetCooldownTimeRemaining()<=0 then return true end
  local targets=Targets(b,Fu,s.point,vacuum:GetSpecialValueInt('radius'))
  if not Ready(wall)or #targets==0 or GetUnitToLocationDistance(b,s.point)>Fu.GetProperCastRange(false,b,wall:GetCastRange())then b._darkSeerPlan=nil;return false end
  b:Action_UseAbilityOnLocation(wall,s.point);s.phase='wall';return true
 else
  if wall:GetCooldownTimeRemaining()>0 then b._darkSeerPlan=nil end
  return true
 end
end
function X.Combo(b,Fu)
 if b._darkSeerPlan then return X.Step(b,Fu)end
 local vacuum=b:GetAbilityByName('dark_seer_vacuum');local wall=b:GetAbilityByName('dark_seer_wall_of_replica')
 if not Ready(vacuum)or not Ready(wall)or b:GetMana()<vacuum:GetManaCost()+wall:GetManaCost()or Fu.IsRetreating(b)then return false end
 local range=Fu.GetProperCastRange(false,b,vacuum:GetCastRange());local radius=vacuum:GetSpecialValueInt('radius');local best,count
 for _,e in ipairs(Targets(b,Fu,b:GetLocation(),1500))do
  if Fu.CanCastOnNonMagicImmune(e)then
   local group=Targets(b,Fu,e:GetLocation(),radius*.75)
   if #group>=2 and(not count or #group>count)then best,count=e:GetLocation(),#group end
  end
 end
 if not best then return false end
 if GetUnitToLocationDistance(b,best)<=range then
  b._darkSeerPlan={phase='vacuum',point=best,at=DotaTime(),deadline=DotaTime()+2.2};b:Action_UseAbilityOnLocation(vacuum,best);return true
 end
 local blink
 for i=0,5 do local a=b:GetItemInSlot(i);if a and a:GetName():find('blink',1,true)and Ready(a)then blink=a;break end end
 if not blink or GetUnitToLocationDistance(b,best)>1190 or not IsLocationPassable(best)
  or not require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,best)then return false end
 if #Targets(b,Fu,best,1200)>#b:GetNearbyHeroes(1600,false,BOT_MODE_NONE)+1 then return false end
 b._darkSeerPlan={phase='blink',point=best,blink=blink,deadline=DotaTime()+2.8};b:Action_UseAbilityOnLocation(blink,best);return true
end
function X.LaneShell(b,Fu)
 local shell=b:GetAbilityByName('dark_seer_ion_shell');local surge=b:GetAbilityByName('dark_seer_surge')
 if not Ready(shell)or not Fu.IsLaning(b)or HP(b)<.45 or b:GetMana()<shell:GetManaCost()+(surge and surge:GetManaCost()or 50)+60 then return false end
 local range=Fu.GetProperCastRange(false,b,shell:GetCastRange());local radius=shell:GetSpecialValueInt('radius');local best,score
 for _,c in ipairs(b:GetNearbyLaneCreeps(math.min(1600,range),false)or{})do
  if V(c)and c:GetAttackRange()<326 and HP(c)>.5 and not c:HasModifier('modifier_dark_seer_ion_shell')and GetUnitToUnitDistance(b,c)<=range then
   local targets=Targets(b,Fu,c:GetLocation(),radius+180);local enemyCreeps=c:GetNearbyLaneCreeps(radius+120,true)or{}
   local value=#targets*4+#enemyCreeps
   if value>0 and(not score or value>score)then best,score=c,value end
  end
 end
 if best then b:Action_UseAbilityOnEntity(shell,best);return true end
 return false
end
return X
