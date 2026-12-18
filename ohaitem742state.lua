-- Read-only actual item state/effect snapshots; no orders or mutations.
local E=require('bots/FuncLib/systems/log').emit
if OHA742_ITEM_STATE then return end;OHA742_ITEM_STATE=true
local wanted={item_caduceus=true,item_starforge=true,item_skypiercer=true,item_berserkers_sabatons=true,item_bloodslinger=true,item_horn_of_battle_greater=true,item_roshans_banner=true,item_brick=true}
local prior={};local host=GameRules:GetGameModeEntity();local untilTime=GameRules:GetDOTATime(false,false)+600
host:SetContextThink('item742_states',function()
 local now=GameRules:GetDOTATime(false,false);if now>untilTime or GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id)
  if u and not u:IsNull()then for slot=0,16 do local a=u:GetItemInSlot(slot)
   if a and wanted[a:GetAbilityName()]then
    local key=a:entindex();local signature=tostring(a:GetToggleState())..':'..math.ceil(a:GetCooldownTimeRemaining())
    if prior[key]~=signature then
     prior[key]=signature;local target=u:GetAttackTarget()
     E('[ITEM742_STATE] t='..now..' pid='..id..' name='..a:GetAbilityName()..' slot='..slot..' toggle='..tostring(a:GetToggleState())..' cooldown='..a:GetCooldownTimeRemaining()..' fullyCastable='..tostring(a:IsFullyCastable())..' activated='..tostring(a:IsActivated())..' passive='..tostring(a:IsPassive())..' hp='..u:GetHealth()..' maxhp='..u:GetMaxHealth()..' attack='..tostring(target and target:GetUnitName()))
    end
   end
  end end
 end
 return .5
end,0)
