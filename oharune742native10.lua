if not GetScriptDirectory then function GetScriptDirectory()return'bots'end end
local E=require('bots/FuncLib/systems/log').emit
local host=Entities:FindByName(nil,'dota_goodguys_fort')
local h=PlayerResource:GetSelectedHeroEntity(4)
if not h or h:IsNull()or not h:IsAlive()or h:IsChanneling()or h:IsStunned()then E('[RUNE74210_NATIVE_PROBE] skipped_hero_unavailable=true');return end
local nearby=FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,1200,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE,FIND_ANY_ORDER,false)
if #nearby>0 then E('[RUNE74210_NATIVE_PROBE] skipped_combat=true');return end
local rune
for _,r in ipairs(Entities:FindAllByClassname('dota_item_rune'))do
 local p=r:GetAbsOrigin();if p.x>500 and p.x<700 and p.y<-4550 and p.y>-4750 then rune=r;break end
end
if not rune then E('[RUNE74210_NATIVE_PROBE] no_initial_friendly_bounty=true');return end
local old=h:GetAbsOrigin();local p=rune:GetAbsOrigin();local idx=rune:entindex();local before=PlayerResource:GetRunePickups(4);local gold=h:GetGold()
h:Stop();FindClearSpaceForUnit(h,p+Vector(-55,0,0),true)
E('[RUNE74210_NATIVE_PROBE] t='..GameRules:GetDOTATime(false,false)..' fixture=one_safe_treant_position_only nativeAPI=PickupRune rune='..idx..' distance='..(h:GetAbsOrigin()-p):Length2D()..' beforePickups='..before..' gold='..gold)
local ok,why=pcall(function()h:PickupRune(rune)end)
E('[RUNE74210_NATIVE_PROBE] submitted='..tostring(ok)..' detail='..tostring(why))
host:SetContextThink('rune742nativeprobe_restore',function()
 local null=not rune or rune:IsNull();E('[RUNE74210_NATIVE_PROBE_RESULT] t='..GameRules:GetDOTATime(false,false)..' originalRuneGone='..tostring(null)..' pickupsDelta='..(PlayerResource:GetRunePickups(4)-before)..' goldDelta='..(h:GetGold()-gold)..' heroLocation='..tostring(h:GetAbsOrigin()))
 if h:IsAlive()then FindClearSpaceForUnit(h,old,true)end;E('[RUNE74210_NATIVE_PROBE] restored=true noRuneRemovalOrGoldGrant=true');return nil
end,.8)
