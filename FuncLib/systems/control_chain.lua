-- Local control handoff; no movement, team tasks, or global cast queue changes.
local X={}
local modifiers={'modifier_ogre_magi_fireblast','modifier_ogre_magi_unrefined_fireblast','modifier_storm_spirit_electric_vortex_pull','modifier_lina_light_strike_array','modifier_skeleton_king_hellfire_blast',
 'modifier_shadow_shaman_shackles','modifier_shadow_shaman_voodoo','modifier_stunned',
 'modifier_beastmaster_primal_roar','modifier_crystal_maiden_frostbite','modifier_sven_storm_bolt','modifier_lion_voodoo','modifier_lion_impale','modifier_sheepstick_debuff',
 'modifier_alchemist_unstable_concoction','modifier_witch_doctor_paralyzing_cask','modifier_nyx_assassin_impale'}
modifiers[#modifiers+1]='modifier_windrunner_shackle_shot'
local controlNames={};for _,n in ipairs(modifiers)do controlNames[n]=true end
local function Disabled(t)return t:IsStunned()or t:IsHexed()or t:IsRooted()or t:IsNightmared()end
function X.Remaining(target)
 if not target or target:IsNull()or not target:CanBeSeen()or not Disabled(target)and not target:HasModifier('modifier_storm_spirit_electric_vortex_pull')then return 0 end
 local remaining=0
 -- Several real Fireblast impacts create distinct modifier_stunned instances.
 -- GetModifierByName returns only one; use the longest observed live instance.
 if target.NumModifiers and target.GetModifierName then
  for i=0,target:NumModifiers()-1 do
   if controlNames[target:GetModifierName(i)]then remaining=math.max(remaining,target:GetModifierRemainingDuration(i))end
  end
 else
  for _,name in ipairs(modifiers)do local i=target:GetModifierByName(name)
   if i and i>=0 then remaining=math.max(remaining,target:GetModifierRemainingDuration(i))end
  end
 end
 return remaining
end
function X.RecordLocation(b,ability,loc)
 local delay=ability:GetCastPoint()+ability:GetSpecialValueFloat('light_strike_array_delay_time')
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE) or {}) do
  if e and not e:IsNull() and e:IsAlive() and e:CanBeSeen() and GetUnitToLocationDistance(e,loc)<=180 then
   e._ohaControlIntent={caster=b,at=DotaTime(),untilTime=DotaTime()+math.min(1.5,delay+0.25)}
  end
 end
end
local entityControl={windrunner_shackleshot=true,lion_voodoo=true,shadow_shaman_voodoo=true,shadow_shaman_shackles=true,
 skeleton_king_hellfire_blast=true,vengefulspirit_magic_missile=true,sven_storm_bolt=true,
 chaos_knight_chaos_bolt=true,ogre_magi_fireblast=true,ogre_magi_unrefined_fireblast=true,bane_nightmare=true}
function X.RecordEntity(b,a,t)
 if b~=GetBot()or not a or not entityControl[a:GetName()]or not t or t:IsNull()or not t:CanBeSeen()
  or t:GetTeam()==b:GetTeam()or not t:IsHero()then return end
 local delay=math.max(.1,a:GetCastPoint())
 if a:GetName()=='windrunner_shackleshot'then delay=delay+GetUnitToUnitDistance(b,t)/1650 end
 if a:GetName()=='skeleton_king_hellfire_blast'or a:GetName()=='sven_storm_bolt'or a:GetName()=='vengefulspirit_magic_missile'then delay=delay+GetUnitToUnitDistance(b,t)/1000 end
 t._ohaControlIntent={caster=b,at=DotaTime(),untilTime=DotaTime()+math.min(1.5,delay+.25)}
end
-- A visible allied disable wave can reach a second target just after the first.
-- Reserve only its short, geometrically confirmed arrival window.
local waveFrame,waves
function X.IncomingDisable(b,t)
 if not GetLinearProjectiles then return false end
 local now=DotaTime()
 if waveFrame~=now then waveFrame=now;waves=GetLinearProjectiles()or{}end
 for _,p in pairs(waves)do
  local a,c,loc,v=p.ability,p.caster,p.location,p.velocity
  if a and not a:IsNull()and c and not c:IsNull()and c~=b and c:GetTeam()==b:GetTeam()and loc and v
   and(a:GetName()=='lion_impale'or a:GetName()=='nyx_assassin_impale')then
   local speed2=v.x*v.x+v.y*v.y
   if speed2>1 then
    local q=t:GetLocation();local eta=((q.x-loc.x)*v.x+(q.y-loc.y)*v.y)/speed2
    if eta>=0 and eta<=.6 then
     local predicted=t:GetExtrapolatedLocation(eta)
     local x,y=predicted.x-loc.x-v.x*eta,predicted.y-loc.y-v.y*eta
     local radius=(p.radius or 0)+t:GetBoundingRadius()+16
     if x*x+y*y<=radius*radius then return true end
    end
   end
  end
 end
 return false
end
function X.ShouldWait(b,target,ability,projectileSpeed)
 if not target or target:IsNull() or not target:IsAlive() or not target:IsHero() or not target:CanBeSeen()
  or target:GetTeam()==b:GetTeam() or target:IsChanneling() or target:IsUsingAbility() or target:IsCastingAbility() or b:GetHealth()/math.max(1,b:GetMaxHealth())<0.45
  or b:WasRecentlyDamagedByAnyHero(1) and b:GetHealth()/math.max(1,b:GetMaxHealth())<.65 or target:GetHealth()/math.max(1,target:GetMaxHealth())<0.25 then return false end
 local travel=ability:GetCastPoint()+(projectileSpeed and GetUnitToUnitDistance(b,target)/projectileSpeed or 0)
 local remaining=X.Remaining(target)
 local intent=target._ohaControlIntent
 local pending=intent and intent.caster and intent.caster~=b
     and not intent.caster:IsNull() and intent.caster:IsAlive() and intent.caster:GetTeam()==b:GetTeam()
     and DotaTime()<intent.untilTime and DotaTime()-intent.at<1.5
 pending=pending or X.IncomingDisable(b,target)
 local wait=remaining>travel+0.35 or pending
 if wait and DotaTime()>=(b._controlChainLogNext or 0) then
  b._controlChainLogNext=DotaTime()+3
  print(string.format('[CONTROL_CHAIN] t=%.2f pid=%d phase=await_control remaining=%.2f pending=%s',DotaTime(),b:GetPlayerID(),remaining,tostring(pending or false)))
 end
 return wait
end
function X.ShouldWaitLocation(b,loc,ability,delay,killDamage)
 if not loc then return false end
 local selected,count=nil,0
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE) or {}) do
  if e and not e:IsNull() and e:IsAlive() and e:CanBeSeen() and GetUnitToLocationDistance(e,loc)<=250 then
   count=count+1;selected=e
  end
 end
 if count~=1 then return false end -- Preserve multi-target area controls.
 if killDamage and selected:GetActualIncomingDamage(killDamage,DAMAGE_TYPE_MAGICAL)>=selected:GetHealth() then return false end
 local remaining=X.Remaining(selected)
 if remaining<=ability:GetCastPoint()+(delay or 0)+0.35 then return false end
 return X.ShouldWait(b,selected,ability,nil)
end
function X.ShouldWaitEntity(b,target,ability,speed)
 if not target or target:IsNull() or not target:CanBeSeen() then return false end
 local n=ability:GetName()
 if target:HasModifier('modifier_storm_spirit_electric_vortex_pull')and(n=='lion_voodoo'or n=='shadow_shaman_voodoo'or n=='shadow_shaman_shackles')then
  return X.ShouldWait(b,target,ability,speed)
 end
 if ability:GetAbilityDamage()>0 and target:GetActualIncomingDamage(ability:GetAbilityDamage(),DAMAGE_TYPE_MAGICAL)>=target:GetHealth() then return false end
 local count=0
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE) or {}) do
  if e and not e:IsNull() and e:IsAlive() and e:CanBeSeen() and GetUnitToUnitDistance(e,target)<280 then count=count+1 end
 end
 if count>1 then return false end -- Preserve splash/bounce opportunities.
 return X.ShouldWait(b,target,ability,speed)
end

-- Only known single-target disables. Damage channels, area spells and items stay with hero logic.
local sequence={lion_voodoo=0,shadow_shaman_voodoo=0,shadow_shaman_shackles=0,
 skeleton_king_hellfire_blast=1000,vengefulspirit_magic_missile=1000,sven_storm_bolt=1000,
 chaos_knight_chaos_bolt=1000,ogre_magi_fireblast=0,ogre_magi_unrefined_fireblast=0,beastmaster_primal_roar=0}
-- Current client ConsideredHero units; public Bot IsCreep() is false for Bear.
local function CreepHero(t)
 local n=t:GetUnitName()
 if n=='npc_dota_hero_lone_druid_bear'or n=='npc_dota_elder_titan_ancestral_spirit'
  or n=='npc_dota_target_dummy'or n=='npc_dota_goodguys_cny_beast'or n=='npc_dota_badguys_cny_beast'
  or n=='aghsfort_mars_bulwark_soldier'then return true end
 for _,prefix in ipairs({'npc_dota_lone_druid_bear','npc_dota_warlock_golem','npc_dota_visage_familiar',
  'npc_dota_brewmaster_earth_','npc_dota_brewmaster_storm_','npc_dota_brewmaster_fire_','npc_dota_brewmaster_void_',
  'npc_dota_greevil_miniboss_'})do if n:find(prefix,1,true)==1 then return true end end
 return false
end
function X.EntityTargetLegal(b,a,t)
 if not b or not a or a:IsNull()or not t or t:IsNull()then return true end
 if a.GetTargetFlags then local flags=a:GetTargetFlags()
  if type(flags)=='number'and math.floor(flags/131072)%2==1 and CreepHero(t)then return false end
 end
 -- Leave custom/no-target compatibility paths (including self Lotus) intact.
 if a.GetBehavior and math.floor(a:GetBehavior()/8)%2==1 and a.GetTargetTeam then
  local team=a:GetTargetTeam()
  if team==1 and t:GetTeam()~=b:GetTeam()or team==2 and t:GetTeam()==b:GetTeam()then return false end
 end
 return true
end
-- Native ROOT_DISABLES is a per-ability restriction, not a blanket root silence.
-- Apply only to immediate orders; queued/pushed spells may execute after root ends.
function X.AllowImmediateCast(b,a,action)
 if type(action)~='string'or action:sub(1,7)~='Action_'or not b or not b:IsRooted()
  or not a or a:IsNull()or not a.GetBehavior then return true end
 local flag=ABILITY_BEHAVIOR_ROOT_DISABLES or DOTA_ABILITY_BEHAVIOR_ROOT_DISABLES
 if type(flag)~='number'or flag<=0 then return true end
 return math.floor(a:GetBehavior()/flag)%2~=1
end
local function RescueTarget(b,t)
 local victim=t:GetAttackTarget()
 return victim and not victim:IsNull()and victim:IsAlive()and victim:GetTeam()==b:GetTeam()
  and victim:GetHealth()/math.max(1,victim:GetMaxHealth())<.45 and victim:WasRecentlyDamagedByHero(t,1)
end
function X.AllowEntityOrder(b,a,t)
 local ok,result=pcall(function()
  if not X.EntityTargetLegal(b,a,t)then return false end
  if a and not a:IsNull()and a:GetName()=='windrunner_shackleshot'then
   return require(GetScriptDirectory()..'/FuncLib/systems/shackle_tactics').AllowOrder(b,a,t,require(GetScriptDirectory()..'/FuncLib/func_utils'))
  end
  if b~=GetBot()or not a or a:IsItem()or not sequence[a:GetName()]or not t or t:IsNull()
   or not t:IsAlive()or not t:IsHero()or t:IsIllusion()or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()then return true end
  if RescueTarget(b,t)then return true end
  local speed=sequence[a:GetName()]
  return not X.ShouldWaitEntity(b,t,a,speed>0 and speed or nil)
 end)
 if ok then return result end
 if b and DotaTime()>=(b._controlChainErrorNext or -1)then b._controlChainErrorNext=DotaTime()+10;print('[CONTROL_CHAIN_ERROR] '..tostring(result))end
 return true
end

-- Pure disables can become point casts through talents or borrowed abilities.
-- Delay only when every visible covered target already has sufficient control;
-- damaging area spells and requests with a new target retain their hero decision.
local pureArea={lion_voodoo=true,shadow_shaman_voodoo=true}
function X.AllowAreaOrder(b,a,loc)
 local ok,result=pcall(function()
  if b~=GetBot()or not a or a:IsNull()or a:IsItem()or not pureArea[a:GetName()]
   or not a.GetBehavior or not a.GetAOERadius then return true end
  local behavior=a:GetBehavior()
  local point=math.floor(behavior/16)%2==1
  local noTarget=math.floor(behavior/4)%2==1
  if not point and not noTarget or point and not loc then return true end
  local radius=a:GetAOERadius()
  if type(radius)~='number'or radius<=0 then return true end
  local center=loc or b:GetLocation()
  -- NearbyHeroes is bounded; do not infer complete coverage outside its range.
  if GetUnitToLocationDistance(b,center)+radius>1600 then return true end
  local covered=0
  for _,t in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if t and not t:IsNull()and t:IsAlive()and t:CanBeSeen()and t:IsHero()
    and t:GetTeam()~=b:GetTeam()and not t:IsInvulnerable()
    and GetUnitToLocationDistance(t,center)<=radius then
    -- Preserve original deliberate illusion clearing without choosing new targets.
    if t:IsIllusion()or RescueTarget(b,t)or not X.ShouldWait(b,t,a,nil)then return true end
    covered=covered+1
   end
  end
  return covered==0
 end)
 if ok then return result end
 if b and DotaTime()>=(b._controlChainErrorNext or -1)then b._controlChainErrorNext=DotaTime()+10;print('[CONTROL_CHAIN_ERROR] '..tostring(result))end
 return true
end
-- Atos is a tracking root. Keep a second ready item for the end of an
-- observed root, or until an allied Atos already in flight has resolved.
function X.ShouldWaitForAtos(b,a,t)
 if not b or not a or a:IsNull()or a:GetName()~='item_rod_of_atos'
  or not t or t:IsNull()or not t:IsAlive()or not t:IsHero()
  or not t:CanBeSeen()or t:GetTeam()==b:GetTeam()then return false end
 -- Preserve the existing emergency teleport-interrupt decision.
 if t:IsChanneling()and t:HasModifier('modifier_teleporting')then return false end
 if t:IsRooted()then
  local remaining=0;local known=false
  for _,name in ipairs({'modifier_rod_of_atos_debuff','modifier_gungnir_debuff'})do
   local i=t:GetModifierByName(name)
   if i and i>=0 then known=true;remaining=math.max(remaining,t:GetModifierRemainingDuration(i))end
  end
  if not known then return true end
  -- Current native Atos travel was measured at approximately 1500 units/s.
  local arrival=a:GetCastPoint()+GetUnitToUnitDistance(b,t)/1500
  if remaining>arrival+.15 then return true end
 end
 -- A visible spell block may absorb that projectile; keep the existing
 -- spell-block breaker and follow-up policy in charge in that case.
 if require(GetScriptDirectory()..'/FuncLib/systems/spell_block').Active(t)then return false end
 for _,p in pairs(t:GetIncomingTrackingProjectiles()or{})do
  local spell,caster=p.ability,p.caster
  if not p.is_attack and spell and not spell:IsNull()
   and spell:GetName()=='item_rod_of_atos'and caster and not caster:IsNull()
   and caster:GetTeam()==b:GetTeam()then return true end
 end
 return false
end

return X
