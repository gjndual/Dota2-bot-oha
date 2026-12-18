-- Read the current native cast form; talent/stolen/copied forms are not cached.
local X={}
-- Bot sandboxes expose ABILITY_BEHAVIOR_*; do not depend on another
-- hero module initializing the server-style DOTA_* globals.
local POINT=ABILITY_BEHAVIOR_POINT or 16
local UNIT=ABILITY_BEHAVIOR_UNIT_TARGET or 8
function X.PointOnly(a)
 if not a or a:IsNull()then return false end
 local behavior=a:GetBehavior()
 return bit.band(behavior,POINT)~=0
  and bit.band(behavior,UNIT)==0
end
function X.Cast(b,a,target,preferredPoint)
 if not b or b~=GetBot()or b:IsNull()or not b:IsAlive()or not a or a:IsNull()
  or a:IsHidden()or not a:IsFullyCastable()or not target or target:IsNull()
  or not target:IsAlive()or not target:CanBeSeen()then return false end
 local origin=b:GetLocation();local range=math.max(0,a:GetCastRange())
 local before=b._ohaAcceptedAbilityOrderSerial or 0
 if X.PointOnly(a)then
  local q=preferredPoint or target:GetLocation()
  local dx,dy=q.x-origin.x,q.y-origin.y;local d=math.sqrt(dx*dx+dy*dy)
  if d>range then
   local r=math.max(a:GetAOERadius(),a:GetSpecialValueFloat('area_of_effect'))
   if (preferredPoint and d>range+.5)or d>range+r then return false end
   -- Native float vectors can round a clamped boundary point slightly outward.
   local inside=math.max(0,range-1)
   q=Vector(origin.x+dx*inside/d,origin.y+dy*inside/d,origin.z)
  end
  b:Action_UseAbilityOnLocation(a,q)
 elseif bit.band(a:GetBehavior(),UNIT)~=0 then
  local q=target:GetLocation();local dx,dy=q.x-origin.x,q.y-origin.y
  if dx*dx+dy*dy>range*range then return false end
  b:Action_UseAbilityOnEntity(a,target)
 else return false end
 return (b._ohaAcceptedAbilityOrderSerial or 0)>before and b._ohaAcceptedAbilityOrderSpell==a
end
-- Ordinary Ice Wall uses the caster's current facing and native segment dimensions.
function X.IceWallCovers(b,a,location)
 if not b or not a or not location or a:IsNull()or a:GetName()~='invoker_ice_wall'
  or math.floor(a:GetBehavior()/4)%2~=1 then return false end
 local distance=a:GetSpecialValueFloat('wall_place_distance')
 local length=a:GetSpecialValueFloat('wall_total_length')
 local width=a:GetSpecialValueFloat('wall_width')
 if distance<=0 or length<=0 or width<=0 then return false end
 local p=b:GetLocation();local angle=b:GetFacing()*math.pi/180
 local dx,dy=location.x-p.x,location.y-p.y
 local forward=dx*math.cos(angle)+dy*math.sin(angle)
 local sideways=-dx*math.sin(angle)+dy*math.cos(angle)
 local excess=math.max(0,math.abs(sideways)-length/2)
 return (forward-distance)^2+excess^2<=width^2
end
return X
