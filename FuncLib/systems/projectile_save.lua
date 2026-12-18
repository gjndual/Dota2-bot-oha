-- Local Shallow Grave decisions shared by the original hero and copied/stolen spell.
-- These are estimates from currently incoming visible attack projectiles, not guaranteed damage.
local X={}
local function Finite(n)return type(n)=='number'and n==n and n<math.huge and n>-math.huge end
function X.IncomingDamage(unit,radius)
 local total=0
 for _,p in pairs(unit:GetIncomingTrackingProjectiles()or{})do
  local c=p.caster
  if p.is_attack and c~=nil and not c:IsNull()and p.location~=nil
   and GetUnitToLocationDistance(unit,p.location)<radius then
   local raw=c:GetAttackDamage()
   if Finite(raw)and raw>0 then
    local damage=unit:GetActualIncomingDamage(raw,DAMAGE_TYPE_PHYSICAL)
    if Finite(damage)and damage>0 then total=total+damage end
   end
  end
 end
 return total
end
function X.CanGrave(unit,castPoint)
 if unit==nil or unit:IsNull()or not unit:IsAlive()or unit:IsIllusion()or unit:IsInvulnerable()
  or unit:HasModifier('modifier_dazzle_shallow_grave')then return false end
 -- Do not stack the save while another protection comfortably covers the cast.
 for _,name in ipairs({'modifier_oracle_false_promise_timer','modifier_abaddon_borrowed_time','modifier_item_aeon_disk_buff'})do
  if unit:HasModifier(name)then
   local index=unit:GetModifierByName(name)
   if index and index>=0 and unit:GetModifierRemainingDuration(index)>(castPoint or 0)+.35 then return false end
  end
 end
 return true
end
function X.Find(bot,ability,allies,castRange,Fu)
 if not ability:IsFullyCastable()then return nil end
 for _,ally in pairs(allies or{})do
  if Fu.IsValidHero(ally)and ally:GetTeam()==bot:GetTeam()
   and Fu.IsInRange(bot,ally,castRange+200)and X.CanGrave(ally,ability:GetCastPoint())then
   local damage=X.IncomingDamage(ally,1600)
   if damage>0 and damage>=ally:GetHealth()then return ally end
  end
 end
 return nil
end
return X
