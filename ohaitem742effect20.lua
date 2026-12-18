-- TEMPORARY readonly item effect after real native AI casts; never orders/grants.
local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local seq=0
local function V(u)return u and not u:IsNull()end
local function Name(u)return V(u)and u:GetUnitName()or'nil'end
ListenToGameEvent('dota_player_used_ability',function(e)
 if e.abilityname~='item_disperser'then return end
 local id=e.PlayerID;local h=PlayerResource:GetSelectedHeroEntity(id);if not V(h)then return end;seq=seq+1;local token=seq
 host:SetContextThink('oha742NativeItemEffect20_'..token,function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  local ok,why=pcall(function()
   local caster='unresolved';local bear
   local units=FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,25000,DOTA_UNIT_TARGET_TEAM_BOTH,DOTA_UNIT_TARGET_HERO+DOTA_UNIT_TARGET_BASIC,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false)
   local matches={}
   for _,u in ipairs(units)do
    if u:GetPlayerOwnerID()==id and(u==h or Name(u):find('npc_dota_lone_druid_bear',1,true))then
     for slot=0,5 do local a=u:GetItemInSlot(slot);if V(a)and a:GetAbilityName()=='item_disperser'then matches[#matches+1]=u end end
    end
   end
   if #matches==1 then caster=Name(matches[1]);bear=matches[1]end
   local n=0
   for _,u in ipairs(units)do local mods={}
    for _,m in ipairs(u:FindAllModifiers())do local name=m:GetName();if name:find('disperser',1,true)or name:find('diffusal',1,true)then mods[#mods+1]=name..':'..m:GetStackCount()end end
    if #mods>0 then n=n+1;E('[ITEM74220_NATIVE_EFFECT] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' item=item_disperser caster='..caster..' receiver='..Name(u)..' receiverEntity='..u:entindex()..' modifiers='..table.concat(mods,',')..' readonly=true')end
   end
   if n==0 then E('[ITEM74220_NATIVE_EFFECT] pid='..id..' item=item_disperser phase=no_modifier_effect_observed caster='..caster..' notPass=true')end
  end)
  if not ok then E('[ITEM74220_EFFECT_READ_ERROR] '..tostring(why))end
  return nil
 end,.2)
end,nil)
E('[ITEM74220_NATIVE_EFFECT] phase=readonly_listener_started')
