if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local runtime=require('bots.FretBots.RunePickupRuntime');runtime.Install()
local all=Entities:FindAllByClassname('dota_item_rune');local best,count
for _,r in ipairs(all)do local n=0;for _,q in ipairs(all)do if(q:GetAbsOrigin()-r:GetAbsOrigin()):Length2D()<60 then n=n+1 end end;if n>=(count or 2)then best=r;count=n end end
if not best then E('[RUNE74210_STACK] no_native_stack_available=true');return end
local h=PlayerResource:GetSelectedHeroEntity(4)
if not h or h:IsNull()or not h:IsAlive()or h:IsChanneling()or h:GetHealth()/h:GetMaxHealth()<.65 then E('[RUNE74210_STACK] no_available_fixture_hero=true count='..count);return end
local p=best:GetAbsOrigin();local flags=DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS
if #FindUnitsInRadius(h:GetTeamNumber(),p,nil,1200,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,flags,FIND_ANY_ORDER,false)>0 then E('[RUNE74210_STACK] destination_combat_skip=true count='..count);return end
local old=h:GetAbsOrigin();local before=PlayerResource:GetRunePickups(4);h:Stop();FindClearSpaceForUnit(h,p+Vector(-55,0,0),true)
local beforeIDs={};for _,r in ipairs(all)do if(r:GetAbsOrigin()-p):Length2D()<60 then beforeIDs[#beforeIDs+1]=r:entindex()end end
E('[RUNE74210_STACK] t='..GameRules:GetDOTATime(false,false)..' count='..count..' point='..tostring(p)..' fixture=placement_only noManualPickup=true ids='..table.concat(beforeIDs,','))
Entities:FindByName(nil,'dota_goodguys_fort'):SetContextThink('rune74210stackrestore',function()
 local left=0;for _,r in ipairs(Entities:FindAllByClassname('dota_item_rune'))do if(r:GetAbsOrigin()-p):Length2D()<60 then left=left+1 end end
 E('[RUNE74210_STACK_RESULT] t='..GameRules:GetDOTATime(false,false)..' actualPickupDelta='..(PlayerResource:GetRunePickups(4)-before)..' originalCount='..count..' remaining='..left..' heroLocation='..tostring(h:GetAbsOrigin()))
 if h:IsAlive()then FindClearSpaceForUnit(h,old,true)end;E('[RUNE74210_STACK] restored=true');return nil
end,3)
