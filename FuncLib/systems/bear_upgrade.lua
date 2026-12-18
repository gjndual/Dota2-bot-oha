-- Only the remaining Disperser components travel to a bear holding Diffusal.
local X={};local parts={item_eagle=true,item_recipe_disperser=true}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Bear(h)
 local ld=require(GetScriptDirectory()..'/FuncLib/systems/utils').GetLoneDruid(h);local b=ld and ld.bear
 if not V(b)or b:GetTeam()~=h:GetTeam()or b:GetPlayerID()~=h:GetPlayerID()
  or b:FindItemSlot('item_diffusal_blade')<0 or b:FindItemSlot('item_disperser')>=0 then return nil end
 return b
end
local function Peace(h,b)
 return V(h)and V(b)and not h:IsChanneling()and not h:IsCastingAbility()and not h:IsUsingAbility()and not h:IsStunned()
  and not b:IsChanneling()and not b:IsStunned()and not b:IsUsingAbility()and not b:IsCastingAbility()
  and not h:WasRecentlyDamagedByAnyHero(3)and not b:WasRecentlyDamagedByAnyHero(3)
  and #(h:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})==0 and #(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})==0
end
function X.Hero(h)
 if not h._ldDisperserUpgrade or h~=GetBot()then return false end
 local b=Bear(h);if not b or not Peace(h,b)or GetUnitToUnitDistance(h,b)>400 or DotaTime()<(h._ldUpgradeOrder or -1)then return false end
 for i=0,8 do local a=h:GetItemInSlot(i)
  if a and parts[a:GetName()]and require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation').PickupSpace(b,a)then
   h._ldUpgradeOrder=DotaTime()+.7;h:Action_DropItem(a,b:GetLocation());return true
  end
 end
 return false
end
function X.Minion(h,b)
 if not h or b~=GetBot()or b~=Bear(h)or not Peace(h,b)then return false end
 for _,d in ipairs(GetDroppedItemList()or{})do
  if d.item and not d.item:IsNull()and d.owner==h and parts[d.item:GetName()]and GetUnitToLocationDistance(b,d.location)<130
   and require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation').PickupSpace(b,d.item)then
   b:Action_PickUpItem(d.item);return true
  end
 end
 return false
end
return X
