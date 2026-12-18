if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
E('[RUNE74210_STACK_FIXTURE_API] CreateRune='..type(CreateRune)..' bountyEnum='..tostring(DOTA_RUNE_BOUNTY))
if type(CreateRune)~='function'or type(DOTA_RUNE_BOUNTY)~='number'then return end
package.loaded['bots.FretBots.RunePickupRuntime']=nil
require('bots.FretBots.RunePickupRuntime').Install()
local h,id
for _,pid in ipairs({4,1,0,9,8})do local a=PlayerResource:GetSelectedHeroEntity(pid)
 if a and not a:IsNull()and a:IsAlive()and not a:IsChanneling()and not a:IsStunned()and not a:IsRooted()and a:GetHealth()/a:GetMaxHealth()>.7 then h=a;id=pid;break end
end
if not h then E('[RUNE74210_STACK_FIXTURE] no_healthy_hero=true');return end
local p=Vector(595.003418,-4659.990234,169.301758)
local foes=FindUnitsInRadius(h:GetTeamNumber(),p,nil,1100,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS,FIND_ANY_ORDER,false)
if #foes>0 then E('[RUNE74210_STACK_FIXTURE] skip_visible_danger=true');return end
local old=h:GetAbsOrigin();local before=PlayerResource:GetRunePickups(id)
local a=CreateRune(p,DOTA_RUNE_BOUNTY);local b=CreateRune(p+Vector(0,8,0),DOTA_RUNE_BOUNTY)
h:Stop();FindClearSpaceForUnit(h,p+Vector(-35,0,0),true)
E('[RUNE74210_STACK_FIXTURE] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' twoNativeRunesCreated=true positionFixture=true noManualPickup=true goldGrant=false')
Entities:FindByName(nil,'dota_goodguys_fort'):SetContextThink('rune74210stackfixture_restore',function()
 local left=(a and not a:IsNull()and 1 or 0)+(b and not b:IsNull()and 1 or 0)
 E('[RUNE74210_STACK_FIXTURE_RESULT] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' actualPickupDelta='..(PlayerResource:GetRunePickups(id)-before)..' remaining='..left..' heroLocation='..tostring(h:GetAbsOrigin()))
 if h:IsAlive()then FindClearSpaceForUnit(h,old,true)end
 -- Cleanup only uncollected test-created entities, after recording the result.
 if a and not a:IsNull()then UTIL_Remove(a)end;if b and not b:IsNull()then UTIL_Remove(b)end
 E('[RUNE74210_STACK_FIXTURE] restored=true cleaned_only_uncollected_fixture_runes=true');return nil
end,2)
