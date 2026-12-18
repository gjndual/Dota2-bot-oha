-- A failed visibility/location query is not a facing match. Do not substitute a point.
local X={}
function X.Check(unit,location,degrees)
 if unit==nil or unit:IsNull() or location==nil or type(degrees)~='number' then return false end
 return unit:IsFacingLocation(location,degrees)
end
return X
