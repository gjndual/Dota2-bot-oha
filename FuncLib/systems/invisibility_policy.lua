local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
function X.Preserve(b,Fu)
 if not b:IsInvisible()then return false end
 if b:HasModifier('modifier_smoke_of_deceit')or Fu.IsRetreating(b)
  or b:GetHealth()/math.max(1,b:GetMaxHealth())<.4 then return true end
 local t=Fu.GetProperTarget(b)
 if not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()
  or t:IsInvulnerable()or Fu.IsSuspiciousIllusion(t)or GetUnitToUnitDistance(b,t)>800 then return true end
 -- Quiet scouting and travel keep invisibility. An already committed fight may use spells.
 local engaged=b:GetAttackTarget()==t or (Fu.IsGoingOnSomeone(b)and b:WasRecentlyDamagedByAnyHero(1.5))
 if not engaged then return true end
 local allies=b:GetNearbyHeroes(1000,false,BOT_MODE_NONE)or{}
 local enemies=Fu.GetEnemiesNearLoc(b:GetLocation(),1000)or{}
 local real=0
 for _,u in ipairs(enemies)do if V(u)and u:CanBeSeen()and not Fu.IsSuspiciousIllusion(u)then real=real+1 end end
 return real>#allies+1
end
return X
