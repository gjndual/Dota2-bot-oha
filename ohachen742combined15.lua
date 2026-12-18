local E=require('bots/FuncLib/systems/log').emit
if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then E('[CHEN74215_COMBINED_SCENE] phase=not_executed_postgame');return end
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
local function T()return GameRules:GetDOTATime(false,false)end
local function V(u)return u and not u:IsNull()end
local function FindChen()for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id);if V(h)and h:GetUnitName()=='npc_dota_hero_chen'then return h,id end end end
local function Army(h,id)local out={};for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,30000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do if u:GetPlayerOwnerID()==id and not u:IsHero()and u:HasModifier('modifier_chen_holy_persuasion')then out[#out+1]=u end end;return out end
local phase='wait_regroup';local deadline=T()+120;local unit,original,started,lastP,lastAt,lastDist;local sawJump=false;local oldBasic=false
host:SetContextThink('oha742ChenCombined15',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local now=T();local h,id=FindChen();if not V(h)then return 1 end
 if phase=='wait_regroup'or phase=='wait_resurrection'then
  if now>deadline then E('[CHEN74215_COMBINED_SCENE] t='..now..' phase='..phase..'_not_executed_deadline');return nil end
  if not h:IsAlive()or h:IsChanneling()or h:IsStunned()or h:IsInvulnerable()then return 1 end
  local foes=FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,1400,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE,FIND_ANY_ORDER,false);if #foes>0 then return 1 end
  local army=Army(h,id)
  if phase=='wait_regroup'then
   local a=h:FindAbilityByName('chen_holy_persuasion');if not a or not a:IsFullyCastable()then return 1 end
   for _,u in ipairs(army)do local atk=u:GetAttackTarget()
    if u:IsAlive()and not u:IsChanneling()and not u:HasModifier('modifier_chen_zealot_buff')and(not V(atk)or not atk:IsBuilding()and not atk:IsHero())then unit=u;break end
   end
   if not unit then return 1 end
   original=unit:GetAbsOrigin();local p=h:GetAbsOrigin();local dx=p.x>4500 and -2300 or 2300
   unit:Stop();FindClearSpaceForUnit(unit,p+Vector(dx,0,0),true);started=now;phase='observe_regroup'
   E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=regroup_separation_fixture pid='..id..' entity='..unit:entindex()..' distance='..(unit:GetAbsOrigin()-h:GetAbsOrigin()):Length2D()..' heroNotMoved=true noCastForced=true')
  else
   local a=h:FindAbilityByName('chen_zealot');if not a or not a:IsFullyCastable()then return 1 end
   local active;oldBasic=false
   for _,u in ipairs(army)do if u:IsAlive()then
    if u:HasModifier('modifier_chen_zealot_buff')then active=u end
    local m=u:FindAbilityByName('chen_martyrdom');if m and m:IsHidden()then oldBasic=true end
   end end
   if not active or not oldBasic then return 1 end
   E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=active_zealot_death_fixture entity='..active:entindex()..' name='..active:GetUnitName()..' inactiveOriginalCreepRemains=true ordinaryEnemyApplyDamageFixtureNotCombatBalanceCredit=true')
   local enemy
   for pid=0,23 do local u=PlayerResource:GetSelectedHeroEntity(pid);if V(u)and u:IsAlive()and u:GetTeamNumber()~=h:GetTeamNumber()then enemy=u;break end end
   if not enemy then return 1 end
   ApplyDamage({victim=active,attacker=enemy,damage=active:GetHealth()+active:GetMaxHealth()*4,damage_type=DAMAGE_TYPE_PURE,damage_flags=DOTA_DAMAGE_FLAG_NONE})
   E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=enemy_damage_applied actualAlive='..tostring(active:IsAlive())..' attacker='..enemy:GetUnitName()..' noForceKillNoManualActivation=true');started=now;phase='observe_resurrection'
  end
 end
 if phase=='observe_regroup'then
  if V(unit)and unit:IsAlive()then
   local p=unit:GetAbsOrigin();local dist=(p-h:GetAbsOrigin()):Length2D();local jump=lastP and(p-lastP):Length2D()or 0
   if lastP and jump>600 and lastDist and lastDist>700 and dist<400 then sawJump=true end
   if not lastAt or now-lastAt>=.5 or jump>600 then E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=regroup_actual_position distance='..dist..' stepJump='..jump);lastAt=now end
   lastP=p;lastDist=dist
  end
  if now-started>9 then
   if V(unit)and unit:IsAlive()then unit:Stop();FindClearSpaceForUnit(unit,original,true)end
   E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=regroup_fixture_restored actualTeleportJump='..tostring(sawJump));phase='wait_resurrection';deadline=now+120
  end
 elseif phase=='observe_resurrection'then
  for _,u in ipairs(Army(h,id))do if u:IsAlive()and u:HasModifier('modifier_chen_zealot_buff')then
   E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=actual_zealot_resurrected entity='..u:entindex()..' name='..u:GetUnitName()..' oldHiddenMartyrCreepPresent='..tostring(oldBasic)..' hp='..u:GetHealth());return nil
  end end
  if now-started>12 then E('[CHEN74215_COMBINED_SCENE] t='..now..' phase=resurrection_not_observed');return nil end
 end
 return .2
end,.5)
E('[CHEN74215_COMBINED_SCENE] phase=scheduled optionalScenariosRequireNativeReadiness=true')
