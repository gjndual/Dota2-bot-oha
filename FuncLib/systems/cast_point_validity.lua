-- Shared point-shape validation before ability ownership or engine dispatch.
-- Valid coordinates are preserved verbatim; this does not choose another target.
local X={revision=1}
local vectorType=type(Vector(0,0,0))
local function Finite(n)return type(n)=='number'and n==n and n>-math.huge and n<math.huge end
function X.IsPoint(p)
 if type(p)~=vectorType then return false end
 local ok,valid=pcall(function()return Finite(p.x)and Finite(p.y)and Finite(p.z)end)
 return ok and valid or false
end
function X.Allow(b,action,a,p)
 if X.IsPoint(p)then return true end
 if b and DotaTime()>=(b._invalidPointLogNext or-1)then
  b._invalidPointLogNext=DotaTime()+10
  print('[CAST_POINT_REJECT] t='..DotaTime()..' pid='..b:GetPlayerID()..' action='..tostring(action)..' ability='..tostring(a and a.GetName and a:GetName())..' reason=point_unavailable')
 end
 return false
end
return X
