-- TEMPORARY native interface probe. Explicit manual server casts are NOT AI acceptance.
local E=require('bots/FuncLib/systems/log').emit
E('[PUGNA742_INTERFACE] phase=load previous='..tostring(OHA742_DRAIN_PROBE));if OHA742_DRAIN_PROBE then return end;OHA742_DRAIN_PROBE=true
local begin=GameRules:GetDOTATime(false,false);local stage=0;local at;local units;local originals={}
local function Valid(u)return u and not u:IsNull()and u:IsAlive()end
local function Restore()
 for u,base in pairs(originals)do if u and not u:IsNull()then u:SetBaseMaxHealth(base);u:CalculateStatBonus(true);if u:IsAlive()then u:SetHealth(math.min(u:GetHealth(),u:GetMaxHealth()))end end end
end
GameRules:GetGameModeEntity():SetContextThink('pugna742_interface',function()
 local now=GameRules:GetDOTATime(false,false)
 if now-begin>180 or GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then Restore();E('[PUGNA742_INTERFACE] phase=closed stage='..stage);return nil end
 local p=PlayerResource:GetSelectedHeroEntity(1);local a=PlayerResource:GetSelectedHeroEntity(0);local e1=PlayerResource:GetSelectedHeroEntity(8);local e2=PlayerResource:GetSelectedHeroEntity(9)
 if not Valid(p)or not Valid(a)or not Valid(e1)or not Valid(e2)then return .2 end
 local r=p:FindAbilityByName('pugna_life_drain');local innate=p:FindAbilityByName('pugna_oblivion_savant')
 if not r or r:GetLevel()==0 or not p:HasScepter()then return .2 end
 if stage==0 then
  local choices={Vector(-1000,-500,0),Vector(-3000,-2000,0),Vector(1000,-2000,0)};local center
  for _,v in ipairs(choices)do local okay=true;for _,d in ipairs({Vector(-400,0,0),Vector(-750,100,0),Vector(0,-150,0),Vector(0,150,0)})do local q=v+d;if not GridNav:IsTraversable(q)or GridNav:IsBlocked(q)then okay=false end end;if okay then center=v;break end end
  if not center then E('[PUGNA742_INTERFACE] phase=no_clear_scene');return nil end
  units={p,a,e1,e2};local offsets={Vector(-400,0,0),Vector(-750,100,0),Vector(0,-150,0),Vector(0,150,0)}
  for i,u in ipairs(units)do u:Stop();FindClearSpaceForUnit(u,center+offsets[i],true);u:SetMana(u:GetMaxMana());if i>=3 then originals[u]=u:GetBaseMaxHealth();u:SetBaseMaxHealth(originals[u]+30000);u:CalculateStatBonus(true);u:SetHealth(u:GetMaxHealth());u:AddNewModifier(u,nil,'modifier_stunned',{duration=10})end end
  for slot=0,5 do local q=p:GetAbilityByIndex(slot);if q and q~=r then q:StartCooldown(30)end end
  for slot=0,5 do local q=a:GetAbilityByIndex(slot);if q then q:StartCooldown(20)end end
  local charged,err=pcall(function()innate:SetCurrentAbilityCharges(2)end);r:EndCooldown();at=now;stage=1
  E('[PUGNA742_INTERFACE] phase=setup controlledPositionsCooldownsHealth=true chargesSet='..tostring(charged)..' error='..tostring(err));return .1
 end
 if stage==1 and now-at>=1 then
  ExecuteOrderFromTable({UnitIndex=p:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=r:entindex(),TargetIndex=e1:entindex(),Queue=false});stage=2;at=now
  E('[PUGNA742_INTERFACE] phase=manual_first_request notAIProof=true');return .1
 end
 if stage==2 and now-at>=1 then
  E('[PUGNA742_INTERFACE] phase=before_second channel='..tostring(p:IsChanneling())..' cooldown='..r:GetCooldownTimeRemaining()..' castable='..tostring(r:IsFullyCastable())..' charges='..innate:GetCurrentAbilityCharges())
  if e2:HasModifier('modifier_pugna_life_drain')or e2:HasModifier('modifier_pugna_life_drain_slow')then E('[PUGNA742_INTERFACE] phase=second_already_AI_connected manual_second_skipped=true')else ExecuteOrderFromTable({UnitIndex=p:entindex(),OrderType=DOTA_UNIT_ORDER_CAST_TARGET,AbilityIndex=r:entindex(),TargetIndex=e2:entindex(),Queue=false})end;stage=3;at=now;return .1
 end
 if stage==3 and now-at>=1 then
  local function Drain(u)return u:HasModifier('modifier_pugna_life_drain')or u:HasModifier('modifier_pugna_life_drain_slow')end
  E('[PUGNA742_INTERFACE] phase=after_second firstDrain='..tostring(Drain(e1))..' secondDrain='..tostring(Drain(e2))..' channel='..tostring(p:IsChanneling())..' cooldown='..r:GetCooldownTimeRemaining()..' charges='..innate:GetCurrentAbilityCharges()..' notAIProof=true');stage=4;at=now;return .1
 end
 if stage==4 and now-at>5 then Restore();E('[PUGNA742_INTERFACE] phase=restored_health probe_complete=true');return nil end
 return .1
end,0)
