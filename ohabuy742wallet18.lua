-- TEMPORARY purchase-only funding reset, all ten AI heroes equally. No item grants/orders.
local E=require('bots/FuncLib/systems/log').emit
if not OHA74218_SECONDWALLET and GameRules:State_Get()==DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
 OHA74218_SECONDWALLET=true
 for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
  if h and not h:IsNull()and PlayerResource:GetSteamAccountID(id)==0 and h:IsRealHero()and not h:IsIllusion()then
   local before=h:GetGold();h:SetGold(30000,true);h:SetGold(0,false)
   E('[NORMAL74218_PURCHASE_WALLET_FIXTURE] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' before='..before..' after='..h:GetGold()..' noItemGrants=true noOrders=true allTenEqualWallet=true notNaturalEconomyAcceptance=true')
  end
 end
end
