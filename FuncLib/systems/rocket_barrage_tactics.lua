
-- Rocket Barrage is immediate and follows its caster; never create a movement or target lease.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()and not u:IsInvulnerable()end
function X.Pool(b,a)
 local radius=a:GetSpecialValueInt('radius');local units,seen={},{}
 local function add(list)
  for _,u in ipairs(list or{})do
   if not seen[u]and V(u)and u:GetTeam()~=b:GetTeam()and GetUnitToUnitDistance(b,u)<=radius then
    seen[u]=true;units[#units+1]=u
   end
  end
 end
 -- Illusions and neutral/controlled creeps consume rockets too; count each native body once.
 add(b:GetNearbyHeroes(radius,true,BOT_MODE_NONE));add(b:GetNearbyCreeps(radius,true));add(b:GetNearbyNeutralCreeps(radius))
 return units
end
function X.Forecast(b,a,u,pool)
 pool=pool or X.Pool(b,a)
 local found=false;for _,v in ipairs(pool)do if v==u then found=true;break end end
 if not found or #pool==0 then return 0,0 end
 local duration=a:GetSpecialValueFloat('barrage_duration')
 local shots=math.floor(a:GetSpecialValueFloat('rockets_per_second')*duration/#pool)
 return a:GetSpecialValueInt('rocket_damage')*shots*(1+b:GetSpellAmp()),duration
end
function X.Lethal(b,a,u,Fu,pool)
 local damage,duration=X.Forecast(b,a,u,pool)
 return damage>0 and Fu.WillKillTarget(u,damage,DAMAGE_TYPE_MAGICAL,duration)
end
function X.Defensive(b,Fu)
 return Fu.IsRetreating(b)or(b:GetHealth()/math.max(1,b:GetMaxHealth())<.5
  and(b:WasRecentlyDamagedByAnyHero(2)or b:WasRecentlyDamagedByTower(2)))
end
function X.CombatSafe(b,Fu)
 if X.Defensive(b,Fu)then return false end
 local allies=1
 for _,u in ipairs(Fu.GetNearbyHeroes(b,800,false,BOT_MODE_NONE)or{})do
  if u~=b and V(u)and not Fu.IsSuspiciousIllusion(u)and not u:IsStunned()then allies=allies+1 end
 end
 local foes,incoming=0,0
 for _,u in ipairs(Fu.GetNearbyHeroes(b,800,true,BOT_MODE_NONE)or{})do
  if V(u)and not Fu.IsSuspiciousIllusion(u)and not u:IsStunned()and not u:IsHexed()then
   foes=foes+1;incoming=incoming+u:GetEstimatedDamageToTarget(true,b,2,DAMAGE_TYPE_ALL)
  end
 end
 return foes<=allies or incoming<b:GetHealth()*.8
end
function X.CanOrder(b,a)
 return #X.Pool(b,a)>0
end
return X
