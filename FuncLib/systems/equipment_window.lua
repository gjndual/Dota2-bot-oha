-- Shared self-published equipment windows. Advisory cohort costs only: no task/action/desire owner.
-- Evidence: frozen 1000 Turbo +1000 normal/CM, equipment-window-studies-v2.
-- First active inventory observation is not purchase proof. Durations are bounded policy choices.
local X={revision=1}
local combat={item_caduceus=true,item_skypiercer=true,item_starforge=true,item_berserkers_sabatons=true,item_ristuls_devotion=true,item_blink=true,item_overwhelming_blink=true,item_swift_blink=true,item_arcane_blink=true,
 item_black_king_bar=true,item_orchid=true,item_bloodthorn=true,item_sheepstick=true,item_heavens_halberd=true,
 item_harpoon=true,item_force_staff=true,item_glimmer_cape=true,item_hurricane_pike=true,item_gleipnir=true,item_shivas_guard=true}
local economy={item_bfury=true,item_radiance=true,item_maelstrom=true}
function X.Update(b)
 if b~=GetBot()or not b or b:IsNull()or not b:IsHero()or b:IsIllusion()then return nil end
 local now=DotaTime();local s=b._tempoEquipment
 if not b:IsAlive()then if s then s.publishedAt=nil end;return nil end
 if s and now>=s.scannedAt and now<s.scannedAt+1 then return s end
 if not s or now<(s.scannedAt or now)then s={seen={},events={}};b._tempoEquipment=s end
 local initial=s.scannedAt==nil;s.scannedAt=now;s.publishedAt=now
 for slot=0,5 do
  local item=b:GetItemInSlot(slot)
  if item and not item:IsNull()then
   local name=item:GetName()
   if(combat[name]or economy[name])and not s.seen[name]and not initial then
    s.events[name]=now
    print('[TEMPO_EQUIPMENT] t='..now..' pid='..b:GetPlayerID()..' item='..name..' kind='..(combat[name]and'combat'or'economy')..' firstActiveObservation=true purchaseClaim=false')
   end
   s.seen[name]=true
  end
 end
 local ttl=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile').Current().id=='turbo'and 45 or 70
 s.combatReady=false;s.economyFresh=false
 for name,at in pairs(s.events)do
  if now-at<0 or now-at>=ttl then s.events[name]=nil
  elseif economy[name]then s.economyFresh=true
  elseif combat[name]then
   -- Only this hero reads its own activation/cooldown/mana state.
   for slot=0,5 do local item=b:GetItemInSlot(slot)
    if item and not item:IsNull()and item:GetName()==name and item:IsFullyCastable()then s.combatReady=true;break end
   end
  end
 end
 return s
end
function X.Bias(a,now,isCore)
 local s=a and a._tempoEquipment
 if not s or not s.publishedAt or now<s.publishedAt or now-s.publishedAt>1.5 then return 0 end
 if s.combatReady then return -350 end
 if s.economyFresh and isCore then return 350 end
 return 0
end
return X
