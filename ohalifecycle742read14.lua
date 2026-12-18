if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit;local host=Entities:FindByName(nil,'dota_goodguys_fort')
local function V(u)return u and not u:IsNull()end
local function Dazzle(phase,id)
 id=id or 4
 local h=PlayerResource:GetSelectedHeroEntity(id);if not V(h)then return end
 local list={}
 for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,30000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
  if u:GetPlayerOwnerID()==id then local pull=u:FindAbilityByName('dazzle_through_the_realm');list[#list+1]='pullLv='..tostring(pull and pull:GetLevel())..' pullActive='..tostring(pull and pull:IsActivated())..' pullHidden='..tostring(pull and pull:IsHidden())..' ' ..'entity'..u:entindex()..' soul='..tostring(u:HasModifier('modifier_dazzle_nothl_projection_soul_debuff'))..' body='..tostring(u:HasModifier('modifier_dazzle_nothl_projection_physical_body_debuff'))..' hp='..u:GetHealth()..' pos='..tostring(u:GetAbsOrigin())end
 end
 local a=h:FindAbilityByName('dazzle_through_the_realm')
 E('[DAZZLE74214_LIFECYCLE] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' phase='..phase..' shard='..tostring(h:HasModifier('modifier_item_aghanims_shard'))..' pull='..tostring(a and a:IsActivated())..' units='..table.concat(list,' | '))
end
ListenToGameEvent('dota_player_used_ability',function(ev)
 if (ev.abilityname=='dazzle_nothl_projection'or ev.abilityname=='dazzle_nothl_projection_end'or ev.abilityname=='dazzle_through_the_realm')then
  Dazzle(ev.abilityname,ev.PlayerID);host:SetContextThink('dazzle742native_lifecycle14',function()Dazzle('native_after_.8s',ev.PlayerID);return nil end,.8)
 end
end,nil)
for pid=0,23 do local h=PlayerResource:GetSelectedHeroEntity(pid);if V(h)and h:GetUnitName()=='npc_dota_hero_dazzle'then Dazzle('initial_read',pid)end end
