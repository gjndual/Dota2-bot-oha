-- Global mega-wave consumable: bounded team election and native consumption receipt.
-- A dispatched order is pending only; a disappearing charge/handle confirms
-- consumption, while actual three-lane creep spawning still requires native QA.
local X={};local seen={}
local function V(u)return u and not u:IsNull()end
local function Observe(b,now)
 local p=b._greaterHornPending
 if p then
  local consumed=not V(p.item)or p.item.GetCurrentCharges and p.item:GetCurrentCharges()<p.charges
  if consumed and now-p.at<=3 then b._greaterHornWaveAt=p.at;b._greaterHornPending=nil
  elseif now-p.at>3 then b._greaterHornPending=nil end
 end
 return b._greaterHornWaveAt and now-b._greaterHornWaveAt<30 or b._greaterHornPending~=nil
end
local function Eligible(b,a)
 return V(b)and b:IsAlive()and not b:IsIllusion()and not b:IsInvulnerable()and not b:IsMuted()and not b:IsStunned()and not b:IsHexed()
  and not b:IsChanneling()and not b:IsCastingAbility()and not b:IsUsingAbility()and(b~=GetBot()or b:NumQueuedActions()==0)
  and V(a)and a:IsFullyCastable()
end
function X.Wants(b,a,Fu)
 local now=DotaTime();for item in pairs(seen)do if not V(item)then seen[item]=nil end end
 seen[a]=seen[a]or now
 local after=b._tormentorAfter
 local useful=Fu.IsPushing(b)or Fu.IsDefending(b)or after and now<(after.untilTime or -1)or now-seen[a]>=30
 if not useful then return false end
 if Observe(b,now)then return false end
 if GetTeamMember then
  for i=1,5 do local other=GetTeamMember(i)
   if other and other~=b then
    if Observe(other,now)then return false end
    if other:IsBot()and other:GetPlayerID()<b:GetPlayerID()then
     local slot=other:FindItemSlot('item_horn_of_battle_greater');local item=slot>=0 and slot<=8 and other:GetItemInSlot(slot)
     local done=other._tormentorAfter
     if Eligible(other,item)and(Fu.IsPushing(other)or Fu.IsDefending(other)or done and now<(done.untilTime or -1)or seen[item]and now-seen[item]>=30)then return false end
    end
   end
  end
 end
 return true
end
function X.Ordered(b,a,serialBefore)
 if(b._ohaAcceptedAbilityOrderSerial or 0)<=(serialBefore or 0)then return false end
 b._greaterHornPending={item=a,at=DotaTime(),charges=a.GetCurrentCharges and a:GetCurrentCharges()or 1}
 return true
end
return X
