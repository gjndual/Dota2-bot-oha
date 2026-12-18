local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
-- Only the local owner reacts to an actual incoming, disjointable spell.
-- No target search, task change or persistent retreat mode is introduced.
local X={Revision="20261025-delay-turn-guard"}
local blinks={'antimage_blink','queenofpain_blink'}
local items={'item_blink','item_overwhelming_blink','item_swift_blink','item_arcane_blink'}
local function Ready(a)return a and not a:IsNull()and not a:IsHidden()and a:GetLevel()>0 and a:IsFullyCastable()end
local function Dist(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function Free(b)
 return b and b==GetBot()and not b:IsNull()and b:IsAlive()and not b:IsIllusion()
  and not b:IsInvulnerable()and not b:IsStunned()and not b:IsHexed()and not b:IsRooted()
  and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()
  and b:NumQueuedActions()==0 and (not BOT_ACTION_TYPE_DELAY or b:GetCurrentActionType()~=BOT_ACTION_TYPE_DELAY)and not b:HasModifier('modifier_bloodseeker_rupture')
  and not b:HasModifier('modifier_puck_coiled')and not b:HasModifier('modifier_puck_dream_coil')and not(b:HasModifier('modifier_slark_pounce_leash')and not b:IsMagicImmune())and not b:HasModifier('modifier_antimage_counterspell')
end
local function Mobility(b)
 -- Let ready hero defenses handle the projectile without relocating the hero.
 if not b:IsSilenced()then
  if Ready(b:GetAbilityByName('antimage_counterspell'))or Ready(b:GetAbilityByName('puck_phase_shift'))then return nil end
  for _,n in ipairs(blinks)do local a=b:GetAbilityByName(n);if Ready(a)then return a end end
 end
 if not b:IsMuted()then for _,n in ipairs(items)do
  local i=b:FindItemSlot(n);local a=i>=0 and i<=5 and b:GetItemInSlot(i)
  if Ready(a)then return a end
 end end
end
local function Landing(b,c,a,eta)
 local here=b:GetLocation();local origin=c:GetLocation();local dx,dy=here.x-origin.x,here.y-origin.y
 local n=math.sqrt(dx*dx+dy*dy);if n<1 then return nil end
 local length=math.min(600,math.max(0,a:GetCastRange()-24));if length<350 then return nil end
 local enemies=b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{};local towers=b:GetNearbyTowers(1600,true)or{}
 local best,cost
 for _,angle in ipairs({0,math.pi/4,-math.pi/4,math.pi/2,-math.pi/2})do
  local x,y=(dx*math.cos(angle)-dy*math.sin(angle))/n,(dx*math.sin(angle)+dy*math.cos(angle))/n
  local p=Vector(here.x+x*length,here.y+y*length,here.z)
  local safe=IsLocationPassable(p)and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
   and require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,p)
  local risk=0
  -- A spell with a cast point must also finish turning. This is a conservative
  -- allowance, not an invented native turn-rate or promised guaranteed dodge.
  if not a:GetName():find('item_',1,true)and not OhaFacing.Check(b,p,20)then
   if eta<=a:GetCastPoint()+.28 or b:HasModifier('modifier_batrider_sticky_napalm')then safe=false end
  end
  for _,e in ipairs(enemies)do if e and not e:IsNull()and e:IsAlive()and e:CanBeSeen()and not e:IsIllusion()then
   local distance=Dist(p,e:GetLocation());risk=risk+math.max(0,1200-distance)
   if distance<e:GetAttackRange()+180 and distance<Dist(here,e:GetLocation())-80 then safe=false end
  end end
  for _,t in ipairs(towers)do if t and not t:IsNull()and t:IsAlive()and t:CanBeSeen()
   and Dist(p,t:GetLocation())<math.max(750,t:GetAttackRange()+100)then safe=false end end
  if safe and(not cost or risk<cost)then best,cost=p,risk end
 end
 return best
end
function X.Try(b)
 if not Free(b)or DotaTime()<(b._r11ProjectileUntil or -1)then return false end
 local a=Mobility(b);if not a then return false end
 local now=DotaTime();local samples=b._r11ProjectileSample or{};b._r11ProjectileSample=samples
 for key,v in pairs(samples)do if now-v.at>.4 then samples[key]=nil end end
 for _,p in pairs(b:GetIncomingTrackingProjectiles()or{})do
  local c,spell=p.caster,p.ability
  if p.is_attack==false and p.is_dodgeable==true and p.location and c and not c:IsNull()and c:CanBeSeen()
   and c:GetTeam()~=b:GetTeam()and spell and not spell:IsNull()
   and not require(GetScriptDirectory()..'/FuncLib/systems/incoming_spell').IsHarmless(spell:GetName())then
   local key=tostring(c)..':'..spell:GetName();local distance=GetUnitToLocationDistance(b,p.location)
   local previous=samples[key];local speed=p.speed
   if not speed or speed<=0 then if previous and now>previous.at and now-previous.at<.25 then speed=(previous.distance-distance)/(now-previous.at)end end
   samples[key]={at=now,distance=distance}
   -- Enemy GetAbilityDamage is a teammate-only API in the native bot VM.
   -- Use our own actual health; never query or invent enemy ability damage.
   local urgent=b:GetHealth()/math.max(1,b:GetMaxHealth())<=.50
   if urgent and speed and speed>0 then
    local eta=distance/speed;local point=a:GetCastPoint()
    if eta>point+.08 and eta<point+.6 then
     local goal=Landing(b,c,a,eta)
     if goal then b:Action_UseAbilityOnLocation(a,goal);b._r11ProjectileUntil=now+math.max(.25,point+.15);return true end
    end
   end
  end
 end
 return false
end
return X
