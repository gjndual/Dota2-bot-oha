-- TEMPORARY readonly BotVM observation; no controlled requests.
local X={};local nextAt={};local seen={}
function X.Tick(b)
 local id=b:GetPlayerID();local now=DotaTime();if now<(nextAt[id]or-999)then return end;nextAt[id]=now+1
 if GetGameState()<GAME_STATE_GAME_IN_PROGRESS or not b:IsAlive()then return end
 local a=b:GetAbilityByName('ability_lamp_use');local cap=a and not a:IsNull()and a:IsTrained();local active=b:GetCurrentActiveAbility();local name=active and not active:IsNull()and active:GetName()or'nil'
 local sig=tostring(cap)..':'..tostring(b:IsChanneling())..':'..name
 if seen[id]~=sig then seen[id]=sig;print('[WATCHER74219_BOT_READ] t='..now..' pid='..id..' capability='..tostring(cap)..' mode='..b:GetActiveMode()..' channel='..tostring(b:IsChanneling())..' active='..name)end
 if b:GetUnitName()=='npc_dota_hero_lycan'or b:GetUnitName()=='npc_dota_hero_luna'then local q=b.purchaseListInReverseOrder or{};print('[BUY74219_BRANCH] t='..now..' pid='..id..' hero='..b:GetUnitName()..' gold='..b:GetGold()..' target='..tostring(b.currBuyingItemInPurchaseList)..' basic='..tostring(b.currBuyingBasicItem)..' next='..tostring(q[#q])..' remaining='..#q..' stash='..b:GetStashValue()..' courier='..b:GetCourierValue())end
end
return X
