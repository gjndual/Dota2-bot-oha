-- Exact Nothl capability, shared by original/stolen spell holders. No movement/task.
local X={}
local physical='modifier_dazzle_nothl_projection_physical_body_debuff'
local soul='modifier_dazzle_nothl_projection_soul_debuff'
local function BodyValid(b,u)
 return u and not u:IsNull()and u:IsAlive()and not u:IsIllusion()and u:GetTeam()==b:GetTeam()
  and u:GetPlayerID()==b:GetPlayerID()and u:HasModifier(physical)
end
function X.Risk(b, body, Fu, returning)
    if not Fu.IsValid(body) or body:GetTeam() ~= b:GetTeam()
        or body:GetPlayerID() ~= b:GetPlayerID() then return false end
    local hp = Fu.GetHP(body)
    local hit = body:WasRecentlyDamagedByAnyHero(1)
    if returning and hit and hp < .6 then return true end
    local threats, guards = {}, 0
    for _, enemy in pairs(Fu.GetNearbyHeroes(body, 1200, true, BOT_MODE_NONE) or {}) do
        if enemy:CanBeSeen() and not Fu.IsSuspiciousIllusion(enemy)
            and (enemy:GetAttackTarget() == body
                or Fu.IsInRange(body, enemy, math.max(350, enemy:GetAttackRange() + 150))
                or body:WasRecentlyDamagedByHero(enemy, 1)) then
            threats[#threats + 1] = enemy
        end
    end
    if #threats == 0 then return false end
    for _, ally in pairs(Fu.GetNearbyHeroes(body, 700, false, BOT_MODE_NONE) or {}) do
        if ally ~= body and ally ~= b and ally:GetPlayerID() ~= body:GetPlayerID()
            and not ally:IsIllusion() and not ally:IsInvulnerable() and Fu.GetHP(ally) > .4
            and not Fu.IsDisabled(ally) and not ally:IsChanneling() then
            for _, enemy in ipairs(threats) do
                if Fu.IsInRange(ally, enemy, ally:GetAttackRange() + 400) then
                    guards = guards + 1; break
                end
            end
        end
    end
    return guards < #threats and (not returning or hp < .75 or hit)
end


function X.ReturnAbility(b,body,Fu)
 local pull=b:GetAbilityByName('dazzle_through_the_realm')
 if body and not body:IsRooted()
  and not body:HasModifier('modifier_slark_pounce_leash')and not body:HasModifier('modifier_puck_coiled')
  and not body:HasModifier('modifier_puck_dream_coil')and Fu.CanCastAbility(pull)
  and IsLocationPassable(b:GetLocation())
  and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,b:GetLocation())then
  local threats,guards,closest=0,0,99999
  for _,e in ipairs(Fu.GetNearbyHeroes(b,900,true,BOT_MODE_NONE)or{})do
   if e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)then threats=threats+1;closest=math.min(closest,GetUnitToUnitDistance(b,e))end
  end
  for _,a in ipairs(Fu.GetNearbyHeroes(b,800,false,BOT_MODE_NONE)or{})do
   if a~=b and a~=body and a:GetPlayerID()~=b:GetPlayerID()and a:IsAlive()and not a:IsIllusion()and not Fu.IsDisabled(a)then guards=guards+1 end
  end
  if threats==0 or guards>=threats and closest>=450 and Fu.GetHP(body)>.5 then return pull end
 end
 return b:GetAbilityByName('dazzle_nothl_projection_end')
end

-- A no-cooldown return can remain exposed on the former body during handoff.
-- Do not cast it outside a live soul, and never let repeated return orders starve Q/E.
function X.CanRequestReturn(b,a,Fu)
 if not b or b:IsNull()or not b:IsAlive()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsHexed()or b:IsSilenced()then return false end
 if not b:HasModifier(soul)then b._projectionReturnRetry=nil;return false end
 return DotaTime()>=(b._projectionReturnRetry or -999)and Fu.CanCastAbility(a)
end
function X.DispatchReturn(b,body,Fu)
 local a=X.ReturnAbility(b,body,Fu)
 if not X.CanRequestReturn(b,a,Fu)then return false end
 local serial=b._ohaAcceptedAbilityOrderSerial or 0;b:Action_UseAbility(a)
 if(b._ohaAcceptedAbilityOrderSerial or 0)==serial then return false end
 b._projectionReturnRetry=DotaTime()+.75
 print('[PROJECTION_RETURN] t='..DotaTime()..' pid='..b:GetPlayerID()..' ability='..a:GetName()..' phase=accepted_order_effect_unconfirmed')
 return true
end

function X.TryReturn(b,Fu)
 if not b or b:IsNull()or not b:IsAlive()then return false end
 local states=Fu.Utils.GameStates;states.projectionBodies=states.projectionBodies or{}
 if b:HasModifier(physical)then states.projectionBodies[b:GetPlayerID()]=b;return false end
 if not b:HasModifier(soul)then return false end
 local body=states.projectionBodies[b:GetPlayerID()]
 if not BodyValid(b,body)then
  body=nil
  for _,u in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do if BodyValid(b,u)then body=u;break end end
  states.projectionBodies[b:GetPlayerID()]=body
 end
 local a=X.ReturnAbility(b,body,Fu)
 if not body or not Fu.CanCastAbility(a)or b:IsStunned()or b:IsHexed()or b:IsSilenced()
  or b:IsUsingAbility()or b:IsCastingAbility()or b:IsChanneling()or b:NumQueuedActions()>0
  or not X.Risk(b,body,Fu,true)then return false end
 return X.DispatchReturn(b,body,Fu)
end
local raw=X.TryReturn
X.TryReturn=function(b,...)
 local ok,v=pcall(raw,b,...);if ok then return v end
 if b and DotaTime()>=(b._projectionSaveErrorNext or -999)then b._projectionSaveErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=projection_safety error='..tostring(v))end
 return false
end
return X
