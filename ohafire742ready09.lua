-- Native vector order API probe, controlled scene, not autonomous AI acceptance.
if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
if OHA742_FIRE09 then return end;OHA742_FIRE09=true
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local start=GameRules:GetDOTATime(false,false);local round=1;local stage=0;local at=start;local saved={};local fire;local enemy;local owner
local function V(u)return u and not u:IsNull()end
local function Restore()if V(fire)and fire._isolationAdded then fire:RemoveAbility('generic_hidden')end;for _,r in ipairs(saved)do if V(r.u)then r.u:RemoveModifierByName('modifier_stunned');if r.base then r.u:SetBaseMaxHealth(r.base);r.u:CalculateStatBonus(true)end;if r.u:IsAlive()then FindClearSpaceForUnit(r.u,r.loc,true);r.u:SetHealth(math.min(r.hp,r.u:GetMaxHealth()))end end end;OHA742_FIRE09=false;E('[FIRE742_READY09] restored=true')end
E('[FIRE742_ORDER_API] vectorEnum='..tostring(DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION))
if type(DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION)~='number'then OHA742_FIRE09=false;return end
ListenToGameEvent('dota_player_used_ability',function(e)if e.abilityname=='chaos_knight_armageddon'then local u=PlayerResource:GetSelectedHeroEntity(e.PlayerID);local a=V(u)and u:FindAbilityByName(e.abilityname);if V(a)then E('[CK742_NATIVE_CURSOR] t='..GameRules:GetDOTATime(false,false)..' cursor='..tostring(a:GetCursorPosition())..' hero='..tostring(u:GetAbsOrigin()))end end end,nil)
host:SetContextThink('fire742scene09',function()
 local ok,res=pcall(function()
  local now=GameRules:GetDOTATime(false,false);if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME or not Entities:FindByName(nil,'dota_goodguys_fort'):IsAlive()or not Entities:FindByName(nil,'dota_badguys_fort'):IsAlive()or now-start>120 then Restore();return nil end
  if OHA742_CKSCENE06 then return .2 end
  if stage==0 then
   owner=PlayerResource:GetSelectedHeroEntity(7);enemy=PlayerResource:GetSelectedHeroEntity(1)
   if not V(owner)or not V(enemy)then return .5 end
   for _,u in ipairs({owner,enemy})do if not u:IsAlive()then u:RespawnHero(false,false);E('[FIRE742_READY09] explicitFixtureRespawn=true unit='..u:GetUnitName())end end
   if owner:IsChanneling()then return .5 end
   for i,u in ipairs({owner,enemy})do saved[i]={u=u,loc=u:GetAbsOrigin(),hp=u:GetHealth()};u:Stop();FindClearSpaceForUnit(u,Vector(-1000+i*200,1000,128),true);u:SetMana(u:GetMaxMana())end
   saved[2].base=enemy:GetBaseMaxHealth();enemy:SetBaseMaxHealth(saved[2].base+10000);enemy:CalculateStatBonus(true);enemy:SetHealth(enemy:GetMaxHealth());enemy:AddNewModifier(enemy,nil,'modifier_stunned',{duration=10})
   local r=owner:FindAbilityByName('brewmaster_primal_split');if not owner:HasModifier('modifier_brewmaster_primal_split')then r:EndCooldown();owner:CastAbilityNoTarget(r,7)end
   stage=1;at=now;E('[FIRE742_READY09] t='..now..' setup=true nativeRManualSetupOnly=true')
  elseif stage==1 then
   for _,u in ipairs(Entities:FindAllByClassname('npc_dota_creature'))do if u:GetUnitName():find('npc_dota_brewmaster_fire',1,true)and u:GetPlayerOwnerID()==7 and u:IsAlive()then fire=u;break end end
   if not fire then for _,u in ipairs(FindUnitsInRadius(3,owner:GetAbsOrigin(),nil,1600,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do if u:GetUnitName():find('npc_dota_brewmaster_fire',1,true)then fire=u;break end end end
   if not V(fire)then if now-at>5 then E('[FIRE742_READY09] noFireUnit=true');Restore();return nil end;return .1 end
   if not fire:FindAbilityByName('generic_hidden')then fire._isolationAdded=true;fire:AddAbility('generic_hidden'):SetLevel(3)end
   E('[FIRE742_READY09] markerLevel='..tostring(fire:FindAbilityByName('generic_hidden'):GetLevel()))
   local a=fire:FindAbilityByName('brewmaster_fire_pull');if not V(a)or a:GetLevel()<1 then return .1 end
   fire:Stop();FindClearSpaceForUnit(fire,enemy:GetAbsOrigin()+Vector(-100,0,0),true);fire:SetMana(fire:GetMaxMana());a:EndCooldown()
   local directions={Vector(600,0,0),Vector(0,600,0),Vector(-600,0,0),Vector(0,-600,0),Vector(600,0,0),Vector(0,600,0),Vector(-600,0,0),Vector(0,-600,0)};local p=enemy:GetAbsOrigin()+directions[round]
   E('[FIRE742_READY09] t='..now..' phase=two_native_orders targetBefore='..tostring(enemy:GetAbsOrigin())..' endpoint='..tostring(p)..' fire='..fire:entindex())
   E('[FIRE742_READY09_GATE] round='..round..' ready='..tostring(a:IsFullyCastable())..' active='..tostring(a:IsActivated())..' hidden='..tostring(a:IsHidden())..' mana='..fire:GetMana()..' maxmana='..fire:GetMaxMana()..' cost='..a:GetManaCost(a:GetLevel()-1)..' stun='..tostring(fire:IsStunned())..' silence='..tostring(fire:IsSilenced())..' root='..tostring(fire:IsRooted())..' invuln='..tostring(fire:IsInvulnerable())..' alive='..tostring(fire:IsAlive())..' targetInvul='..tostring(enemy:IsInvulnerable())..' targetImmune='..tostring(enemy:IsMagicImmune())..' unitCursor='..type(fire.SetCursorPosition)..' abilityCursor='..type(a.SetCursorPosition))
   if round==1 then
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION,Position=p,AbilityIndex=a:entindex(),Queue=false})
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=a:entindex(),TargetIndex=enemy:entindex(),Queue=false})
   elseif round==2 then
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=a:entindex(),TargetIndex=enemy:entindex(),Queue=false})
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION,Position=p,AbilityIndex=a:entindex(),Queue=false})
   elseif round==3 then
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION,Position=p,AbilityIndex=a:entindex(),Queue=true})
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=a:entindex(),TargetIndex=enemy:entindex(),Queue=true})
   elseif round==4 then
    ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=a:entindex(),TargetIndex=enemy:entindex(),Queue=false})
    host:SetContextThink('fire742_delayed_vector',function()ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION,Position=p,AbilityIndex=a:entindex(),Queue=false});return nil end,.03)
   elseif round==5 then
    fire:CastAbilityOnTarget(enemy,a,7)
   elseif round==6 then
    if fire.SetCursorPosition then fire:SetCursorPosition(p)end
    fire:CastAbilityOnTarget(enemy,a,7)
   elseif round==7 then
    fire:CastAbilityOnTarget(enemy,a,7)
    host:SetContextThink('fire742_direct_cursor',function()if fire.SetCursorPosition then fire:SetCursorPosition(p)end;return nil end,.03)
   elseif round==8 then
    fire:CastAbilityOnTarget(enemy,a,7)
    host:SetContextThink('fire742_direct_vector',function()ExecuteOrderFromTable({UnitIndex=fire:entindex(),OrderType=DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION,Position=p,AbilityIndex=a:entindex(),Queue=false});return nil end,.03)
   end
   E('[FIRE742_READY09] round='..round..' orderVariant=true')
   stage=2;at=now
  elseif stage==2 then
   E('[FIRE742_READY09_STATE] t='..now..' enemy='..tostring(enemy:GetAbsOrigin())..' fire='..tostring(fire:GetAbsOrigin())..' round='..round..' ready='..tostring(fire:FindAbilityByName('brewmaster_fire_pull'):IsFullyCastable())..' castPhase='..tostring(fire:FindAbilityByName('brewmaster_fire_pull'):IsInAbilityPhase())..' cursor='..tostring(fire:FindAbilityByName('brewmaster_fire_pull'):GetCursorPosition())..' cd='..fire:FindAbilityByName('brewmaster_fire_pull'):GetCooldownTimeRemaining())
   if now-at>2 then if round<8 then round=round+1;stage=1;enemy:SetHealth(enemy:GetMaxHealth());enemy:Stop();FindClearSpaceForUnit(enemy,Vector(-600,1000,128),true);enemy:AddNewModifier(enemy,nil,'modifier_stunned',{duration=10})else Restore();return nil end end
  end
  return .1
 end)
 if not ok then E('[FIRE742_READY09_ERROR] '..tostring(res));Restore();return nil end;return res
end,.3)
