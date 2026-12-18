local E=require('bots/FuncLib/systems/log').emit
if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then E('[DAZZLE74214_SHARD_SCENE] phase=not_executed_postgame');return end
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort');local untilTime=GameRules:GetDOTATime(false,false)+150
host:SetContextThink('oha742DazzleShardScene14',function()
 if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 local now=GameRules:GetDOTATime(false,false)
 if now>untilTime then E('[DAZZLE74214_SHARD_SCENE] t='..now..' phase=not_executed_no_safe_opportunity');return nil end
 for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
  if h and not h:IsNull()and h:GetUnitName()=='npc_dota_hero_dazzle'and h:IsAlive()and not h:IsInvisible()and not h:IsChanneling()and not h:IsInvulnerable()and h:GetHealth()>.65*h:GetMaxHealth()then
   local a=h:FindAbilityByName('dazzle_nothl_projection')
   if a and a:GetLevel()>0 and a:IsFullyCastable()and h:HasModifier('modifier_item_aghanims_shard')then
    local p=h:GetAbsOrigin();local q=p+Vector(p.x>4500 and-550 or 550,0,0)
    local safe=true
    for _,point in ipairs({p,q})do local foes=FindUnitsInRadius(h:GetTeamNumber(),point,nil,1300,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE,FIND_ANY_ORDER,false);if #foes>0 then safe=false end end
    if safe then h:CastAbilityOnPosition(q,a,id);E('[DAZZLE74214_SHARD_SCENE] t='..now..' phase=native_projection_requested_safe_emptypoint pid='..id..' bodyNotRepositioned=true noReturnForced=true normalAIChoosesReturn=true');return nil end
   end
  end
 end
 return 1
end,.5)
