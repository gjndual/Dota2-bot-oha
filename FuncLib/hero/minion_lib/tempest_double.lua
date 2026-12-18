-- Tempest Double has independent spells/items, but shares the owner's local objective.
local X={}
local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
local Safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').Safe
local AbilityCtx=require(GetScriptDirectory()..'/FuncLib/systems/ability_context')
local Battle=require(GetScriptDirectory()..'/FuncLib/systems/battle_safety')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Enemy(u)return V(u)and u:CanBeSeen()and not u:IsInvulnerable()and not u:IsAttackImmune()end
local function IsDouble(u)return V(u)and u:GetUnitName()=='npc_dota_hero_arc_warden'and u:HasModifier('modifier_arc_warden_tempest_double')end
function X.Main(d)
 for _,u in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do
  if u~=d and V(u)and u:GetUnitName()=='npc_dota_hero_arc_warden'and u:GetPlayerID()==d:GetPlayerID()and not IsDouble(u)then return u end
 end
end
local function Ready(a)return a and not a:IsNull()and not a:IsHidden()and a:IsFullyCastable()end
local function Log(d,phase)
 if DotaTime()>=(d._tempestLog or -999)then d._tempestLog=DotaTime()+1
  print('[TEMPEST_MICRO] t='..DotaTime()..' owner='..d:GetPlayerID()..' actor='..tostring(d)..' phase='..phase)end
end
local function Cast(d,a,t,point)
 if t then if point then d:Action_UseAbilityOnLocation(a,t)else d:Action_UseAbilityOnEntity(a,t)end else d:Action_UseAbility(a)end
 d._tempestCastUntil=DotaTime()+math.max(.25,a:GetCastPoint()+.15);Log(d,a:GetName());return true
end
local function Item(d,n)for _,i in ipairs({0,1,2,3,4,5,16})do local a=d:GetItemInSlot(i);if a and a:GetName()==n and Ready(a)then return a end end end
local function Move(d,p)
 if not p or GetUnitToLocationDistance(d,p)<100 or not Safe(d,p)then return end
 if DotaTime()<(d._tempestMoveNext or -999)then return end;d._tempestMoveNext=DotaTime()+.45;d:Action_MoveToLocation(p)
end
-- Straight-line contact time is a lower bound. If even this cannot fit,
-- spending the final lifespan walking at that target has no attack return.
function X.CanReachAttackBeforeExpiry(d,target)
 local life=d:GetRemainingLifespan()
 local distance=GetUnitToUnitDistance(d,target)
 if distance<=d:GetAttackRange()then return true end
 if type(life)~='number'or life<0 then return true end
 local speed=d:GetCurrentMovementSpeed()
 if not speed or speed<=0 then return false end
 return (distance-d:GetAttackRange())/speed+.35<life
end
function X.Think(owner,d)
 -- The engine gives the Double its own bot callbacks. Orders from the owner's
 -- MinionThink use a different controller and can cancel that native stream.
 if d~=GetBot()then return false end
 if not IsDouble(d)or not V(owner)or owner:GetPlayerID()~=d:GetPlayerID()then return false end
 -- Keep death observations alive even while this independent controller is casting.
 Battle.Update(d)
 if require(GetScriptDirectory()..'/FuncLib/systems/dispel').TryItems(d,false)then return true end
 if require(GetScriptDirectory()..'/FuncLib/systems/item_use_value').TryDuringChannel(d,Fu)then return true end
 if d:IsChanneling()or d:IsUsingAbility()or d:IsCastingAbility()or d:IsStunned()or d:IsHexed()
  or DotaTime()<(d._tempestCastUntil or -999)then return true end
 require(GetScriptDirectory()..'/FuncLib/systems/human_last_hit').Observe(d)
 if require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').Try(d,Fu)then return true end
 if require(GetScriptDirectory()..'/FuncLib/systems/channel_rescue').Try(GetBot(),Fu,d)then return true end
 if Battle.Try(d)then return true end
 if not d._tempestSeen then d._tempestSeen=true;Log(d,'dedicated_control')end
 local enemies=d:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{};local target=owner:GetAttackTarget()
 if not Enemy(target)or target:IsHero()and Fu.IsSuspiciousIllusion(target)or GetUnitToUnitDistance(d,target)>1600 then target=nil end
 if not target then for _,e in ipairs(enemies)do if Enemy(e)and not Fu.IsSuspiciousIllusion(e)
  and(not target or e:GetHealth()<target:GetHealth())then target=e end end end
 if require(GetScriptDirectory()..'/FuncLib/systems/spell_block').Try(d,Fu,nil,
  {target=target,engaging=Fu.IsGoingOnSomeone(owner),retreating=Fu.IsRetreating(owner)})then return true end
 local value=require(GetScriptDirectory()..'/FuncLib/systems/item_use_value')
 -- Use the same local friendly save as the real hero; this controller owns its items.
 local wind=Item(d,'item_wind_waker')
 if wind then local desire,t,kind=value.ConsiderWindWakerSave(d,wind,Fu)
  if desire>0 then return Cast(d,wind,t,kind=='ground')end
 end
 local mail=Item(d,'item_blade_mail')
 if mail then local desire,_,kind=value.ConsiderBladeMail(d,mail,Fu)
  if desire>0 then return Cast(d,mail)end
 end
 for _,name in ipairs(value.Names)do local a=Item(d,name)
  if a then local desire,t,kind=value.Consider(d,a,{target=target,engaging=Fu.IsGoingOnSomeone(owner),retreating=Fu.IsRetreating(owner)},Fu)
   if desire>0 then return Cast(d,a,t,kind=='ground')end
  end
 end
 local hp=d:GetHealth()/math.max(1,d:GetMaxHealth());local retreat=Fu.IsRetreating(owner)
 local threatened=#enemies>0 and(hp<.4 or retreat)
 if threatened then
  local bkb=Item(d,'item_black_king_bar');if bkb and not d:IsMagicImmune()and d:WasRecentlyDamagedByAnyHero(1)and Cast(d,bkb)then return true end
  local ghost=Item(d,'item_ghost');if ghost and hp<.3 and Cast(d,ghost)then return true end
  if owner:CanBeSeen()and GetUnitToUnitDistance(owner,d)>300 then Move(d,owner:GetLocation());return true end
 end
 if Enemy(target)and target:IsHero()then
  for _,n in ipairs({'item_sheepstick','item_bloodthorn','item_orchid','item_rod_of_atos'})do local a=Item(d,n)
   if a and not target:IsMagicImmune()and not target:IsStunned()and not target:IsHexed()
    and GetUnitToUnitDistance(d,target)<=a:GetCastRange()and not Fu.IsReflectingSpells(target)
    and not require(GetScriptDirectory()..'/FuncLib/systems/control_chain').ShouldWaitForAtos(d,a,target)then
    if not target:HasModifier('modifier_orchid_malevolence_debuff')and not target:HasModifier('modifier_bloodthorn_debuff')then return Cast(d,a,target)end
   end
  end
  local gleipnir=Item(d,'item_gungir');if gleipnir and not target:IsMagicImmune()and not Fu.IsDisabled(target)
   and Fu.CanCastGungirOnTarget(target)
   and GetUnitToUnitDistance(d,target)<=gleipnir:GetCastRange()then return Cast(d,gleipnir,target:GetLocation(),true)end
  local flux=d:GetAbilityByName('arc_warden_flux')
  if Ready(flux)and not target:IsMagicImmune()and not Fu.IsReflectingSpells(target)
   and GetUnitToUnitDistance(d,target)<=flux:GetCastRange()then
   -- Current Flux is most valuable on isolated targets. Check only visible enemy units.
   local grouped=false;local radius=flux:GetSpecialValueInt('search_radius');if radius<=0 then radius=225 end
   for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMIES)or{})do
    if u~=target and V(u)and u:CanBeSeen()and GetUnitToUnitDistance(u,target)<radius then grouped=true;break end
   end
   if not grouped then return Cast(d,flux,target)end
  end
  local spark=d:GetAbilityByName('arc_warden_spark_wraith')
  if Ready(spark)and GetUnitToUnitDistance(d,target)<=spark:GetCastRange()then
   local delay=AbilityCtx.GetSparkWraithArmTime(spark)
   local aim=Fu.IsDisabled(target)and target:GetLocation()or target:GetExtrapolatedLocation(delay)
   return Cast(d,spark,aim,true)
  end
 end
 if Enemy(target)then
  local field=d:GetAbilityByName('arc_warden_magnetic_field')
  if Ready(field)and not AbilityCtx.HasMagneticField(d)and GetUnitToUnitDistance(d,target)<=d:GetAttackRange()+100 then
   return Cast(d,field,d:GetLocation(),true)
  end
  local lightning=Item(d,'item_mjollnir');if lightning and d:WasRecentlyDamagedByAnyHero(1)then return Cast(d,lightning,d)end
  if not X.CanReachAttackBeforeExpiry(d,target)then
   local close=nil
   for _,u in ipairs(enemies)do
    if Enemy(u)and not Fu.IsSuspiciousIllusion(u)and GetUnitToUnitDistance(d,u)<=d:GetAttackRange()
     and(not close or u:GetHealth()<close:GetHealth())then close=u end
   end
   if not close then
    for _,u in ipairs(d:GetNearbyCreeps(d:GetAttackRange(),true)or{})do
     if Enemy(u)and GetUnitToUnitDistance(d,u)<=d:GetAttackRange()then close=u;break end
    end
   end
   if not close then
    if not d._tempestLifeHolding then d._tempestLifeHolding=true;d:Action_ClearActions(false)end
    Log(d,'short_life_no_contact');return true
   end
   target=close
  end
  d._tempestLifeHolding=nil
  if d:GetAttackTarget()~=target then d:Action_AttackUnit(target,false);Log(d,'local_focus')end
  return true
 end
 local life=d:GetRemainingLifespan()
 if life>2 then
  local midas=Item(d,'item_hand_of_midas')
  if midas then
   local u=require(GetScriptDirectory()..'/FuncLib/systems/midas_policy').Select(d,midas)
   if u then return Cast(d,midas,u)end
  end
 end
 if owner:CanBeSeen()then Move(d,owner:GetLocation())end
 return true
end
return X
