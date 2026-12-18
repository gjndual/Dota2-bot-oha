--TEMPORARY read-only native capability and impact metadata. No orders.
local E=require('bots/FuncLib/systems/log').emit
if OHA742_CAPABILITIES02 then return end;OHA742_CAPABILITIES02=true
local prior={};local untilTime=GameRules:GetDOTATime(false,false)+600
local watch={chaos_knight_armageddon=true,meepo_divided_we_stand=true,meepo_fling_release=true,pugna_nether_blast=true,pugna_decrepify=true,pugna_life_drain=true,leshrac_greater_lightning_storm=true,kez_echo_slash=true,kez_raptor_dance=true}
local function Mods(u)
 local t={};for _,m in ipairs(u:FindAllModifiers())do t[#t+1]=m:GetName()end;return table.concat(t,',')
end
ListenToGameEvent('dota_player_used_ability',function(e)
 if not watch[e.abilityname]then return end
 local u=PlayerResource:GetSelectedHeroEntity(e.PlayerID)
 if not u or u:IsNull()then return end
 E('[CAP742_NATIVE_USE] t='..GameRules:GetDOTATime(false,false)..' pid='..e.PlayerID..' name='..e.abilityname..' mods='..Mods(u))
end,nil)
ListenToGameEvent('entity_hurt',function(e)
 local a=e.entindex_inflictor and EntIndexToHScript(e.entindex_inflictor);local n=a and not a:IsNull()and a.GetAbilityName and a:GetAbilityName()
 if not n or not watch[n]then return end
 E('[CAP742_NATIVE_DAMAGE] t='..GameRules:GetDOTATime(false,false)..' name='..n..' damage='..tostring(e.damage)..' damagebits='..tostring(e.damagebits)..' damageType='..tostring(e.damage_type)..' victim='..tostring(e.entindex_killed))
end,nil)
GameRules:GetGameModeEntity():SetContextThink('capabilities74202',function()
 local now=GameRules:GetDOTATime(false,false);if now>untilTime or GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 if now<20 then return 1 end
 for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id)
  if u and not u:IsNull()then for slot=0,8 do local a=u:GetAbilityByIndex(slot)
   if a and not a:IsNull()then local n=a:GetAbilityName();local sig=table.concat({n,tostring(a:IsHidden()),tostring(a:IsActivated()),tostring(a:IsPassive()),tostring(u:HasScepter()),tostring(u:HasModifier('modifier_item_aghanims_shard'))},':')
    local key=id..':'..slot
    if prior[key]~=sig then prior[key]=sig
     local ok,detail=pcall(function()local behavior=a.GetBehaviorInt and a:GetBehaviorInt()or a:GetBehavior();return ' behavior='..tostring(behavior)..' range='..a:GetCastRange(u:GetAbsOrigin(),nil)..' mana='..a:GetManaCost(a:GetLevel())..' cooldown='..a:GetCooldownTimeRemaining()..' fullyCastable='..tostring(a:IsFullyCastable())..' setVectorMethod='..type(a.SetVectorTargetPosition)end)
     E('[CAP742_NATIVE_META] t='..now..' pid='..id..' slot='..slot..' key='..sig..' metaOK='..tostring(ok)..' detail='..tostring(detail))
    end
   end
  end end
 end
 return 2
end,0)
