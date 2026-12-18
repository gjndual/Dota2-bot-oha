-- Controlled local stimulus; AI alone chooses Armageddon, never manually cast it.
if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
if OHA742_CKSCENE06 then E('[CK742_SCENE] already_running=true');return end
OHA742_CKSCENE06=true
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
local function V(u)return u and not u:IsNull()end
local function T()return GameRules:GetDOTATime(false,false)end
local stage=0;local at=T();local saved={};local actors;local nextLog=-999
local mods={'modifier_chaos_knight_armageddon_windup','modifier_chaos_knight_armageddon_charge','modifier_chaos_knight_armageddon_formation','modifier_chaos_knight_phantasm_illusion'}
local function Restore()
 for _,s in ipairs(saved)do if V(s.u)then if s.base then s.u:SetBaseMaxHealth(s.base);s.u:CalculateStatBonus(true)end;s.u:RemoveModifierByName('modifier_stunned');if s.u:IsAlive()then FindClearSpaceForUnit(s.u,s.loc,true);s.u:SetHealth(math.min(s.hp,s.u:GetMaxHealth()));s.u:SetMana(math.min(s.mana,s.u:GetMaxMana()))end end end
 E('[CK742_SCENE] t='..T()..' phase=restored noChargeManualCast=true');OHA742_CKSCENE06=false
end
host:SetContextThink('ck742scene06',function()
 local ok,delay=pcall(function()
  local now=T();if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME or now-at>100 then Restore();return nil end
  if stage==0 then
   actors={PlayerResource:GetSelectedHeroEntity(5),PlayerResource:GetSelectedHeroEntity(0),PlayerResource:GetSelectedHeroEntity(6),PlayerResource:GetSelectedHeroEntity(7)}
   for _,u in ipairs(actors)do if not V(u)or not u:IsAlive()or u:GetLevel()<18 or u:IsChanneling()then return .5 end end
   local rr=actors[1]:FindAbilityByName('chaos_knight_phantasm');if not V(rr)or rr:GetLevel()<1 then return .5 end
   local center=Vector(-3000,-2000,128);local offsets={Vector(-300,0,0),Vector(750,0,0),Vector(-500,200,0),Vector(-500,-200,0)}
   for i,u in ipairs(actors)do saved[i]={u=u,loc=u:GetAbsOrigin(),hp=u:GetHealth(),mana=u:GetMana()};u:Stop();FindClearSpaceForUnit(u,center+offsets[i],true);u:SetMana(u:GetMaxMana());u:SetHealth(u:GetMaxHealth());end
   local enemy=actors[2];saved[2].base=enemy:GetBaseMaxHealth();enemy:SetBaseMaxHealth(saved[2].base+10000);enemy:CalculateStatBonus(true);enemy:SetHealth(enemy:GetMaxHealth());enemy:AddNewModifier(enemy,nil,'modifier_stunned',{duration=10})
   local ck=actors[1];local r=ck:FindAbilityByName('chaos_knight_phantasm');r:EndCooldown();ck:CastAbilityNoTarget(r,ck:GetPlayerOwnerID())
   E('[CK742_SCENE] t='..now..' phase=engage_setup R_manual_setup_only=true chargeManual=false enemyGap=1050');stage=1;at=now;return .1
  end
  if now>=nextLog then nextLog=now+.2
   local ck=actors[1];local p=ck:GetAbsOrigin();local found={}
   for _,u in ipairs(Entities:FindAllByClassname('npc_dota_hero_chaos_knight'))do if V(u)and u:IsAlive()then local ms={};for _,n in ipairs(mods)do if u:HasModifier(n)then ms[#ms+1]=n end end;found[#found+1]=u:entindex()..':'..tostring(u:IsIllusion())..':'..table.concat(ms,',')end end
   local a=ck:FindAbilityByName('chaos_knight_armageddon');E('[CK742_SCENE_STATE] t='..now..' stage='..stage..' x='..p.x..' y='..p.y..' hp='..ck:GetHealth()..' cd='..tostring(a and a:GetCooldownTimeRemaining())..' active='..tostring(a and a:IsActivated())..' modifiers='..table.concat(found,';'))
  end
  if stage==1 and now-at>10 then
   for i=3,4 do FindClearSpaceForUnit(actors[i],saved[i].loc,true)end
   local ck=actors[1];local enemy=actors[2];FindClearSpaceForUnit(ck,Vector(-3000,-2000,128),true);FindClearSpaceForUnit(enemy,Vector(-3200,-2000,128),true);enemy:RemoveModifierByName('modifier_stunned');ck:SetHealth(math.max(200,ck:GetMaxHealth()*.28));ck:SetMana(ck:GetMaxMana());local a=ck:FindAbilityByName('chaos_knight_armageddon');if a then a:EndCooldown()end
   for slot=0,18 do local it=ck:GetItemInSlot(slot);if V(it)and it:GetAbilityName()=='item_tpscroll'then it:StartCooldown(20)end end
   ExecuteOrderFromTable({UnitIndex=enemy:entindex(),OrderType=DOTA_UNIT_ORDER_ATTACK_TARGET,TargetIndex=ck:entindex(),Queue=false})
   E('[CK742_SCENE] t='..now..' phase=escape_stimulus lowHP=true cdResetExplicit=true noManualCharge=true');stage=2
  elseif stage==2 and now-at>22 then Restore();return nil end
  return .1
 end)
 if not ok then E('[CK742_SCENE_ERROR] '..tostring(delay));Restore();return nil end
 return delay
end,.2)
