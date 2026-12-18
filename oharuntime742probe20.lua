-- TEMPORARY readonly cleanup-receipt and real bear controller observations.
local X={};local nextAt={};local observed={}
function X.Tick(b)
 if not b or b:IsNull()or not b:IsAlive()or GetGameState()<GAME_STATE_GAME_IN_PROGRESS then return end
 local id=b:GetPlayerID();local now=DotaTime();local key=id..':'..b:GetUnitName()
 if now<(nextAt[key]or-999)then return end;nextAt[key]=now+1
 local st=observed[key]or{};observed[key]=st
 if not st.foreignRead then for _,u in ipairs(b:GetNearbyCreeps(1200,false)or{})do
  if u~=b and not u:IsHero()then local a=u:GetCurrentActiveAbility();print('[ACTIVE74220_GUARD_READ] t='..now..' pid='..id..' other='..u:GetUnitName()..' active='..tostring(a)..' sourceSelf=false readonly=true');st.foreignRead=true;break end
 end end

 for item in pairs(b._lootDiscarded or{})do
  if not item:IsNull()then
   local row=st[item];if not row then row={at=now};st[item]=row end
   if now-row.at>=10 then
    local held=false;for slot=0,14 do if b:GetItemInSlot(slot)==item then held=true end end
    local ground=false;for _,drop in ipairs(GetDroppedItemList()or{})do if drop.item==item then ground=true end end
    local sig=tostring(held)..':'..tostring(ground)
    if row.last~=sig then row.last=sig;print('[DISCARD74220_BOT_RECEIPT] t='..now..' pid='..id..' hero='..b:GetUnitName()..' item='..item:GetName()..' elapsed='..(now-row.at)..' held='..tostring(held)..' ground='..tostring(ground)..' trackedCleanup=true readonly=true')end
   end
  end
 end
 if b:GetUnitName()=='npc_dota_hero_lone_druid'or b.isBear then
  local inv={};for slot=0,14 do local a=b:GetItemInSlot(slot);if a then inv[#inv+1]=slot..':'..a:GetName()end end
  local q=b.purchaseListInReverseOrder or{};local p=b:GetLocation()
  print('[BEAR74220_BOT_READ] t='..now..' pid='..id..' unit='..b:GetUnitName()..' isBear='..tostring(b.isBear)..' x='..p.x..' y='..p.y..' attack='..tostring(b:GetAttackTarget()and b:GetAttackTarget():GetUnitName())..' queueNext='..tostring(q[#q])..' inventory='..table.concat(inv,','))
 end
end
return X
