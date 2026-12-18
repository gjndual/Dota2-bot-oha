-- Queen of Pain's live spell value. Pure queries; no movement, mode, target or combo owner.
local X={}
local Ground=require(GetScriptDirectory()..'/FuncLib/systems/friendly_ground')
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()and not u:IsInvulnerable()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Bit(v,n)return math.floor(v/n)%2==1 end
local function Left(t,n)local i=t:GetModifierByName(n);return i and i>=0 and math.max(0,t:GetModifierRemainingDuration(i))or 0 end
local function Healing(t)return t:HasModifier('modifier_abaddon_borrowed_time')or t:HasModifier('modifier_item_aeon_disk_buff')end
local function Real(b,u,Fu)return V(u)and u:GetTeam()~=b:GetTeam()and u:IsHero()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)end
local function BlinkReserve(b)
 local a=b:GetAbilityByName('queenofpain_blink')
 return a and not a:IsNull()and a:GetLevel()>0 and not a:IsHidden()and a:GetManaCost()or 0
end
function X.Damage(b,a)
 local n=a:GetName()
 local value=n=='queenofpain_shadow_strike'and a:GetSpecialValueInt('strike_damage')or a:GetSpecialValueInt('damage')
 if value<=0 then value=a:GetAbilityDamage()end
 return value*(1+b:GetSpellAmp())
end
function X.WaveHit(b,a,t,p,Fu)
 local here=b:GetLocation();local dx,dy=p.x-here.x,p.y-here.y;local n=math.sqrt(dx*dx+dy*dy)
 if n<1 then return false end;dx,dy=dx/n,dy/n
 local length=a:GetSpecialValueInt('distance');local speed=a:GetSpecialValueInt('speed')
 local eta=a:GetCastPoint()+GetUnitToUnitDistance(b,t)/math.max(1,speed)
 local q=Fu.GetCorrectLoc(t,eta);if not q then return false end
 local x,y=q.x-here.x,q.y-here.y;local along=x*dx+y*dy;local across=math.abs(x*dy-y*dx)
 local hull=t:GetBoundingRadius()
 local width=a:GetSpecialValueInt('starting_aoe')+(a:GetSpecialValueInt('final_aoe')-a:GetSpecialValueInt('starting_aoe'))*math.max(0,math.min(1,along/math.max(1,length)))
 return along>=0 and along<=length+hull and across<=width+hull-15,q,eta
end
function X.WaveLethal(b,a,t,Fu,eta)
 if Healing(t)or Left(t,'modifier_dazzle_shallow_grave')>eta+a:GetSpecialValueFloat('knockback_duration')
  or Left(t,'modifier_oracle_false_promise_timer')>eta then return false end
 -- This engine returns zero for GetActualIncomingDamage(..., PURE), even
 -- while native Sonic Wave deals its full pure damage. Use the existing
 -- pure-budget helper with regeneration over travel and the actual DOT.
 if t:HasModifier('modifier_abaddon_aphotic_shield')or t:HasModifier('modifier_templar_assassin_refraction_absorb')then return false end
 local damage=X.Damage(b,a)-math.max(0,t:GetHealthRegen())*(eta+a:GetSpecialValueFloat('knockback_duration'))-.8
 return Fu.CanKillTarget(t,damage,DAMAGE_TYPE_PURE)
end
local function Emergency(b,Fu)
 if Fu.IsRetreating(b)and b:WasRecentlyDamagedByAnyHero(2)then return true end
 if b:GetHealth()/math.max(1,b:GetMaxHealth())<.35 and b:WasRecentlyDamagedByAnyHero(2)then return true end
 for _,u in ipairs(b:GetNearbyHeroes(900,false,BOT_MODE_NONE)or{})do
  if V(u)and u:GetHealth()/math.max(1,u:GetMaxHealth())<.25 and u:WasRecentlyDamagedByAnyHero(2)then return true end
 end
 return false
end
local function WaveValue(b,a,p,Fu,enemies,zones,emergency)
 local count,kills,risk=0,0,0;local ids={}
 for _,u in ipairs(enemies)do if Real(b,u,Fu)and not Healing(u)and not ids[u:GetPlayerID()]then
  local hit,q,eta=X.WaveHit(b,a,u,p,Fu)
  if hit then
   ids[u:GetPlayerID()]=true;count=count+1
   local lethal=X.WaveLethal(b,a,u,Fu,eta)
   if lethal then kills=kills+1
   elseif not emergency then
    for _,z in ipairs(zones)do if Ground.DisplacementRisk(z,u,q,a:GetSpecialValueInt('knockback_distance'),eta)then risk=risk+1;break end end
   end
  end
 end end
 if count==0 or risk>0 or count<2 and kills==0 and not emergency then return nil end
 return count*100+kills*160
end
function X.WavePoint(b,a,Fu)
 local enemies=b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{};local zones=Ground.Zones(b);local emergency=Emergency(b,Fu)
 local here=b:GetLocation();local vectors={}
 for _,u in ipairs(enemies)do if Real(b,u,Fu)then
  local q=Fu.GetCorrectLoc(u,a:GetCastPoint()+GetUnitToUnitDistance(b,u)/math.max(1,a:GetSpecialValueInt('speed')))
  if q then local dx,dy=q.x-here.x,q.y-here.y;local d=math.sqrt(dx*dx+dy*dy)
   if d>1 then vectors[#vectors+1]={x=dx/d,y=dy/d}end end
 end end
 local originals=#vectors
 for i=1,originals do for j=i+1,originals do
  local dx,dy=vectors[i].x+vectors[j].x,vectors[i].y+vectors[j].y;local n=math.sqrt(dx*dx+dy*dy)
  if n>.1 then vectors[#vectors+1]={x=dx/n,y=dy/n}end
 end end
 local best,score
 local range=math.max(100,a:GetCastRange()-16)
 for _,d in ipairs(vectors)do
  local p=Vector(here.x+d.x*range,here.y+d.y*range,here.z)
  local v=WaveValue(b,a,p,Fu,enemies,zones,emergency)
  if v and(not score or v>score)then best,score=p,v end
 end
 return best
end
function X.AllowWave(b,a,p,Fu)
 if not p then return false end
 return WaveValue(b,a,p,Fu,b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{},Ground.Zones(b),Emergency(b,Fu))~=nil
end
-- One live Q effect model for the Q decision and Blink admission. The
-- Scepter point cast bypasses entity spell block and can burst an existing Q.
function X.ShadowEffect(b,a,e,u,Fu,travel)
 local fresh=Left(u,'modifier_queenofpain_shadow_strike')<=travel+.2
 local burst=not fresh and e and not e:IsNull()and e:GetLevel()>0 and a:GetSpecialValueInt('generate_scream')>0
 local damage=X.Damage(b,a)+(burst and X.Damage(b,e)or 0)
 local useful=fresh or burst or Fu.WillKillTarget(u,X.Damage(b,a),DAMAGE_TYPE_MAGICAL,travel)or Fu.IsRetreating(b)
 return useful,damage,fresh,burst
end
function X.ShadowFollowup(b,a,t,Fu,origin)
 if not Real(b,t,Fu)or Healing(t)or not Fu.CanCastOnNonMagicImmune(t)then return false,0 end
 local point=Bit(a:GetBehavior(),16)
 if not point and not Fu.CanCastOnTargetAdvanced(t)then return false,0 end
 local distance=D(origin,t:GetLocation())
 local travel=a:GetCastPoint()+distance/math.max(1,a:GetSpecialValueInt('projectile_speed'))
 local predicted=Fu.GetCorrectLoc(t,travel)
 local reach=a:GetCastRange()-16+(point and math.max(0,a:GetSpecialValueInt('aoe_radius')-16)or 0)
 if not predicted or D(origin,predicted)>reach then return false,0 end
 return X.ShadowEffect(b,a,b:GetAbilityByName('queenofpain_scream_of_pain'),t,Fu,travel)
end
function X.ShadowChoice(b,a,e,Fu)
 local point=Bit(a:GetBehavior(),16);local radius=point and a:GetSpecialValueInt('aoe_radius')or 0
 local range=a:GetCastRange();local here=b:GetLocation();local enemies=b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{}
 local engage=Fu.IsGoingOnSomeone(b)or Fu.IsLaning(b)and Fu.IsAllowedToSpam(b,a:GetManaCost())or Fu.IsRetreating(b)
 local canBurst=e and not e:IsNull()and e:GetLevel()>0 and a:GetSpecialValueInt('generate_scream')>0
 local best,value,reason
 for _,seed in ipairs(enemies)do if Real(b,seed,Fu)and not Healing(seed)then
  local predicted=Fu.GetCorrectLoc(seed,a:GetCastPoint()+GetUnitToUnitDistance(b,seed)/math.max(1,a:GetSpecialValueInt('projectile_speed')))
  if predicted then
   local p=predicted;local d=D(here,p)
   if point and d>range-16 then p=Vector(here.x+(p.x-here.x)*(range-16)/d,here.y+(p.y-here.y)*(range-16)/d,p.z)end
   local score,hits=0,0;local fastKill=false;local burstOrigins={}
   for _,u in ipairs(enemies)do if Real(b,u,Fu)and not Healing(u)
    and Fu.CanCastOnNonMagicImmune(u)and(point or Fu.CanCastOnTargetAdvanced(u))then
    local travel=a:GetCastPoint()+GetUnitToUnitDistance(b,u)/math.max(1,a:GetSpecialValueInt('projectile_speed'))
    local loc=Fu.GetCorrectLoc(u,travel)
    if loc and(point and D(p,loc)<=radius-15 or not point and u==seed and GetUnitToUnitDistance(b,u)<=range-15)then
     local useful,damage,fresh,burst=X.ShadowEffect(b,a,e,u,Fu,travel)
     if useful then
      if burst then burstOrigins[#burstOrigins+1]={unit=u,point=loc}end
      local lethal=Fu.WillKillTarget(u,damage,DAMAGE_TYPE_MAGICAL,travel+(burst and .7 or 0))
      if engage or lethal then
       score=score+u:GetActualIncomingDamage(damage,DAMAGE_TYPE_MAGICAL)+(fresh and a:GetSpecialValueInt('duration_damage')or 0)
       hits=hits+1;fastKill=fastKill or lethal
      end
     end
    end
   end end
   -- Each native reapplication emits a Scream at that victim. Include
   -- nearby recipients and overlapping bursts, using their own mitigation.
   for _,origin in ipairs(burstOrigins)do
    for _,u in ipairs(enemies)do if u~=origin.unit and Real(b,u,Fu)and not Healing(u)then
     local q=Fu.GetCorrectLoc(u,a:GetCastPoint()+.7)
     if q and D(origin.point,q)<=e:GetSpecialValueInt('area_of_effect')-15 then score=score+u:GetActualIncomingDamage(X.Damage(b,e),DAMAGE_TYPE_MAGICAL)end
    end end
   end
   if hits>0 and(fastKill or Fu.IsRetreating(b)or b:GetMana()>=a:GetManaCost()+BlinkReserve(b))
    and(not value or score>value)then best,value,reason=point and p or seed,score,canBurst and'Q-live-Scepter-value'or'Q-live-target-value'end
  end
 end end
 return best,reason
end
function X.ScreamCombat(b,a,Fu)
 if not Fu.IsGoingOnSomeone(b)and not Fu.IsInTeamFight(b,1000)then return false end
 for _,u in ipairs(b:GetNearbyHeroes(a:GetSpecialValueInt('area_of_effect')-20,true,BOT_MODE_NONE)or{})do
  if Real(b,u,Fu)and not Healing(u)and u:GetActualIncomingDamage(X.Damage(b,a),DAMAGE_TYPE_MAGICAL)>0 then return true end
 end
 return false
end
function X.ScreamProductive(b,a,Fu)
 local radius=a:GetSpecialValueInt('area_of_effect');local damage=X.Damage(b,a)
 local recipients={}
 for _,list in ipairs({b:GetNearbyHeroes(radius,true,BOT_MODE_NONE)or{},b:GetNearbyCreeps(radius,true)or{},b:GetNearbyNeutralCreeps(radius)or{}})do
  for _,u in ipairs(list)do if V(u)and u:GetTeam()~=b:GetTeam()and not Healing(u)and GetUnitToUnitDistance(b,u)<=radius
   and u:GetActualIncomingDamage(damage,DAMAGE_TYPE_MAGICAL)>0 then recipients[u]=true end end
 end
 return next(recipients)~=nil
end
return X
