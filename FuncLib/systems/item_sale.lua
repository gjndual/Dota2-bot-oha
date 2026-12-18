-- Public Bot sale API has no purchaser/sellability query or success result.
-- Track only an attempted held handle; a still-held item backs off independently.
-- This is neither a sale-success claim nor an ownership guess. No shop/macro task.
local X={}
local reservedLoot={item_aegis=true,item_cheese=true,item_refresher_shard=true,item_roshans_banner=true,item_horn_of_battle_greater=true,item_ultimate_scepter_roshan=true,item_aghanims_shard_roshan=true}
local function Held(b,a)
 for slot=0,16 do if b:GetItemInSlot(slot)==a then return true end end;return false
end
local function Log(b,phase,e)
 print('[ITEM_SALE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..phase..' item='..e.name)
end
function X.Observe(b)
 local s=b and b._itemSaleAttempts;if not s then return end
 local now=DotaTime();if s.polled==now then return end;s.polled=now
 for a,e in pairs(s.items)do
  if not Held(b,a)then
   Log(b,'inventory_left_not_sale_receipt',e);s.items[a]=nil
  elseif e.pending and now-e.at>=2 then
   e.pending=false;e.retryAt=now+30;Log(b,'still_held_backoff',e)
  end
 end
end
function X.CanAttempt(b,a)
 if not b or b:IsNull()or not a or a:IsNull()or reservedLoot[a:GetName()]or not Held(b,a)then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/patch742_upgrades').ProtectComponent(b,a:GetName())then return false end
 X.Observe(b);local s=b._itemSaleAttempts;local e=s and s.items[a]
 return not e or not e.pending and DotaTime()>=(e.retryAt or -999)
end
function X.Begin(b,a)
 if not X.CanAttempt(b,a)then return false end
 local s=b._itemSaleAttempts;if not s then s={items={}};b._itemSaleAttempts=s end
 local e={at=DotaTime(),name=a:GetName(),pending=true};s.items[a]=e
 Log(b,'native_request_no_receipt',e);return true
end
function X.FindSlot(b,name,first,last)
 for slot=first or 0,last or 14 do local a=b:GetItemInSlot(slot)
  if a and a:GetName()==name and X.CanAttempt(b,a)then return slot end
 end;return -1
end
-- Optional transaction advice must never disable the caller on an API failure.
for name,fallback in pairs({Observe=false,CanAttempt=true,Begin=true,FindSlot=-1})do local raw=X[name]
 X[name]=function(b,...)
  local ok,r=pcall(raw,b,...);if ok then return r end
  if b and DotaTime()>=(b._saleAttemptErrorNext or -999)then b._saleAttemptErrorNext=DotaTime()+10;print('[ITEM_SALE] error '..tostring(r))end
  return fallback
 end
end
return X
