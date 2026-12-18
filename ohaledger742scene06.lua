-- Controlled item active verification, no Settings or Fret tier change.
if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
if OHA742_LEDGER06 then return end;OHA742_LEDGER06=true
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local u=PlayerResource:GetSelectedHeroEntity(4);local at=GameRules:GetDOTATime(false,false);local stage=0;local old,ledger;local loc;local nextLog=-999
local function V(x)return x and not x:IsNull()end
local function Restore()if V(u)then u:RemoveModifierByName('modifier_rooted');if V(ledger)then u:RemoveItem(ledger)end;if V(old)then u:AddItem(old)end end;OHA742_LEDGER06=false;E('[LEDGER742_SCENE] restored=true')end
host:SetContextThink('ledger74206',function()
 local ok,res=pcall(function()
  local now=GameRules:GetDOTATime(false,false)
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME or now-at>(stage==0 and 360 or 50) then Restore();return nil end
  if not V(u)or not u:IsAlive()or u:IsChanneling()then return .5 end
  if stage==0 then
   if not u.stats or not u.stats.neutralTier or u.stats.neutralTier<1 then return .5 end
   old=u:GetItemInSlot(16);if V(old)then u:TakeItem(old)end
   ledger=u:AddItemByName('item_red_ledger');if not V(ledger)then E('[LEDGER742_SCENE_ERROR] AddFailed');Restore();return nil end
   ledger:EndCooldown();loc=u:GetAbsOrigin();FindClearSpaceForUnit(u,Vector(-6750,-6300,256),true);u:SetHealth(u:GetMaxHealth());u:SetMana(u:GetMaxMana());u:AddNewModifier(u,nil,'modifier_rooted',{duration=22});for slot=0,18 do local a=u:GetItemInSlot(slot);if V(a)and a:GetAbilityName()=='item_tpscroll'then a:StartCooldown(35)end end;stage=1;at=now
   E('[LEDGER742_SCENE] t='..now..' grantedAfterInitialNeutral=true initialCooldownExplicitReset=true noTierChange=true beforeTier='..u.stats.neutralTier)
  end
  if now>=nextLog then nextLog=now+1;local m={};for _,m1 in ipairs(u:FindAllModifiers())do if m1:GetName():find('ledger',1,true)then m[#m+1]=m1:GetName()..':'..m1:GetStackCount()end end
   E('[LEDGER742_SCENE_STATE] t='..now..' cd='..tostring(V(ledger)and ledger:GetCooldownTimeRemaining())..' mods='..table.concat(m,','))end
  if stage==1 and V(ledger)and ledger:GetCooldownTimeRemaining()>10 then E('[LEDGER742_SCENE] t='..now..' actualCooldownSpent=true autonomousUseEventRequired=true');stage=2 end
  if stage==2 and now-at>10 then Restore();return nil end
  return .5
 end)
 if not ok then E('[LEDGER742_SCENE_ERROR] '..tostring(res));Restore();return nil end;return res
end,.5)
