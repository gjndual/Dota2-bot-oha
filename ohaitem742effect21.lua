-- TEMPORARY readonly aftermath of autonomous native newitem casts.
local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local seq=0
local wanted={item_skypiercer=true,item_caduceus=true,item_starforge=true,item_berserkers_sabatons=true,item_bloodslinger=true}
local function V(u)return u and not u:IsNull()end
ListenToGameEvent('dota_player_used_ability',function(e)
 if not wanted[e.abilityname]then return end
 local id=e.PlayerID;local h=PlayerResource:GetSelectedHeroEntity(id);if not V(h)then return end;seq=seq+1;local token=seq;local item=e.abilityname
 host:SetContextThink('oha742NativeItemEffect21_'..token,function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  local ok,why=pcall(function()
   for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,2200,DOTA_UNIT_TARGET_TEAM_BOTH,DOTA_UNIT_TARGET_HERO+DOTA_UNIT_TARGET_BASIC,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
    local mods={};for _,m in ipairs(u:FindAllModifiers())do local n=m:GetName();if n:find('skypiercer',1,true)or n:find('halberd',1,true)or n:find('caduceus',1,true)or n:find('starforge',1,true)or n:find('sabatons',1,true)or n:find('bloodslinger',1,true)then mods[#mods+1]=n..':'..m:GetStackCount()end end
    if #mods>0 then E('[ITEM74221_NATIVE_EFFECT] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' usedItem='..item..' selectedOwner='..h:GetUnitName()..' receiver='..u:GetUnitName()..' receiverEntity='..u:entindex()..' receiverTeam='..u:GetTeamNumber()..' modifiers='..table.concat(mods,',')..' readonly=true noOrderOrGrant=true')end
   end
  end)
  if not ok then E('[ITEM74221_EFFECT_READ_ERROR] '..tostring(why))end;return nil
 end,.2)
end,nil)
E('[ITEM74221_NATIVE_EFFECT] phase=readonly_listener_started')
