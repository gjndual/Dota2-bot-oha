-- Read server-certified metadata only for visible enemies. Missing metadata is
-- unknown, not real. Allied/owned units retain their exact native IsIllusion API.
local X={}
function X.Read(u)
 if not u or u:IsNull()or not u:IsHero()or not u:CanBeSeen()or u:GetTeam()==GetTeam()then return nil end
 local a=u:GetAbilityByName('generic_hidden')
 if not a or a:IsNull()or not a:IsHidden()then return nil end
 local level=a:GetLevel()
 if level==1 or level==3 then return true elseif level==2 then return false end
 return nil
end
return X
