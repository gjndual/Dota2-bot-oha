-- Differentiate an actually observed single Cookie shard from an ultimate barrage.
-- Unknown source stays conservative. This changes no task, target or route.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
function X.Observe(b,enemies)
 local now=DotaTime();local s=b._snapfireSource or{};b._snapfireSource=s
 for _,e in ipairs(enemies or{})do if V(e)then
  local a=e:GetCurrentActiveAbility()
  if a and not a:IsNull()and(e:IsCastingAbility()or e:IsUsingAbility()or e:IsChanneling())then
   local name=a:GetName()
   if name=='snapfire_firesnap_cookie'or name=='snapfire_mortimer_kisses'then
    local t=s[e]or{};s[e]=t
    if name=='snapfire_firesnap_cookie'then t.cookie=now;t.cookieAbility=a else t.ultimate=now end
   end
  end
 end end
 for e,t in pairs(s)do if not V(e)or now-math.max(t.cookie or -999,t.ultimate or -999)>3 then s[e]=nil end end
end
function X.LowRiskCookie(b,p,count)
 local now=DotaTime();local t=b._snapfireSource and b._snapfireSource[p.caster]
 if not t or not t.cookie or now-t.cookie>2 or t.ultimate and now-t.ultimate<3 or count~=1 then return false end
 if b:GetHealth()/math.max(1,b:GetMaxHealth())<.65 or b:GetActiveMode()==BOT_MODE_RETREAT then return false end
 local target=b:GetAttackTarget();if not V(target)then target=b:GetTarget()end
 if not V(target)or not target:IsHero()or target:GetTeam()==b:GetTeam()or require(GetScriptDirectory()..'/FuncLib/func_utils').IsSuspiciousIllusion(target)or target:IsInvulnerable()
  or target:IsAttackImmune()then return false end
 local distance=GetUnitToUnitDistance(b,target)
 if distance<=b:GetAttackRange()+80 or distance>700 then return false end
 local friends,enemies=1,0
 for _,u in ipairs(b:GetNearbyHeroes(900,false,BOT_MODE_NONE)or{})do if u~=b and V(u)and not u:IsIllusion()then friends=friends+1 end end
 for _,u in ipairs(b:GetNearbyHeroes(900,true,BOT_MODE_NONE)or{})do if V(u)and not u:IsIllusion()then enemies=enemies+1 end end
 if enemies>friends then return false end
 -- A short crossing is tolerable only when there is a worthwhile existing kill.
 if target:GetHealth()/math.max(1,target:GetMaxHealth())>.4
  and b:GetEstimatedDamageToTarget(true,target,2,DAMAGE_TYPE_ALL)<target:GetHealth()then return false end
 local a=p.ability;if not a or a:IsNull()then return false end
 local cookie=t.cookieAbility
 if not cookie or cookie:IsNull()or b:IsRooted()then return false end
 local percent=cookie:GetSpecialValueInt('shard_damage_multiplier_tooltip')
 local radius=a:GetSpecialValueInt('impact_radius');local linger=a:GetSpecialValueInt('burn_linger_duration')
 local ground=a:GetSpecialValueInt('burn_ground_duration');local slow=a:GetSpecialValueInt('move_slow_pct')
 local speed=b:GetCurrentMovementSpeed()*math.max(.1,1-slow/100)
 if percent<=0 or percent>100 or radius<=0 or speed<200 or ground<=0 then return false end
 -- Budget a full crossing plus the real lingering burn, including the slow.
 -- A small arbitrary fraction of one burn tick understates a single puddle.
 local exposure=math.min(ground+linger,2*(radius+math.max(0,b:GetBoundingRadius()))/speed+linger)
 local damage=a:GetSpecialValueInt('damage_per_impact')*percent/100+a:GetSpecialValueInt('burn_damage')*exposure
 damage=damage*math.max(0,1-b:GetMagicResist())
 return damage>0 and damage<b:GetHealth()*.18 and b:GetHealth()-damage>b:GetMaxHealth()*.5
end
return X
