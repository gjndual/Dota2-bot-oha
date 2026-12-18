-- Culling Blade's native special already includes trained damage talents.
-- Never multiply the execution threshold by generic spell amplification or add
-- an obsolete talent-slot value a second time. Used by every legal carrier.
local X={}
function X.CullingThreshold(a)
 if not a or a:IsNull()or a:GetName()~='axe_culling_blade'then return 0 end
 return math.max(0,a:GetSpecialValueInt('damage'))
end
return X
