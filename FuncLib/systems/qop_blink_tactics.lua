-- Native Blink only. Read-only combat admission: no movement executor or target lease.
local X={}
local Rescue=require(GetScriptDirectory()..'/FuncLib/systems/channel_rescue')
local Chain=require(GetScriptDirectory()..'/FuncLib/systems/control_chain')
local Spells=require(GetScriptDirectory()..'/FuncLib/systems/qop_spell_tactics')
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()and not u:IsInvulnerable()end
local function Ready(a)return a and not a:IsNull()and a:GetLevel()>0 and a:IsActivated()and not a:IsHidden()and a:IsFullyCastable()end
local function Damage(b,a)return Spells.Damage(b,a)end
local function Legal(b,Fu,a,t,point)
 local n=a:GetName()
 if n=='queenofpain_scream_of_pain'then
  return GetUnitToLocationDistance(t,point)<=a:GetSpecialValueInt('area_of_effect')-15 and Fu.CanCastOnNonMagicImmune(t)
 end
 if n=='queenofpain_shadow_strike'then
  return Spells.ShadowFollowup(b,a,t,Fu,point)
 end
 if n=='queenofpain_sonic_wave'then return GetUnitToLocationDistance(t,point)<=a:GetCastRange()-15 end
 return false
end
function X.CanEnter(b,Fu,a,t,point)
 if not V(t)or t:GetTeam()==b:GetTeam()or t:IsIllusion()or Fu.IsSuspiciousIllusion(t)or not point then return false,'target' end
 local mana=b:GetMana();local burst,cost,lethal=false,math.huge,false
 for _,n in ipairs({'queenofpain_shadow_strike','queenofpain_scream_of_pain','queenofpain_sonic_wave'})do
  local spell=b:GetAbilityByName(n)
  if Ready(spell)then
   if Legal(b,Fu,spell,t,b:GetLocation())and mana>=spell:GetManaCost()and n~='queenofpain_sonic_wave'then return false,'already_in_spell_range' end
   if Legal(b,Fu,spell,t,point)then
    burst=true;cost=math.min(cost,spell:GetManaCost())
    local typ=n=='queenofpain_sonic_wave'and DAMAGE_TYPE_PURE or DAMAGE_TYPE_MAGICAL
    local damage=Damage(b,spell)
    if n=='queenofpain_shadow_strike'then local _,qDamage=Spells.ShadowFollowup(b,spell,t,Fu,point);damage=qDamage end
    if Fu.WillKillTarget(t,damage,typ,spell:GetCastPoint()+.5)then lethal=true end
   end
  end
 end
 -- A stolen/copied Blink must budget its real owner's spells, not require
 -- Queen of Pain's other buttons to exist on Rubick or a returned Morphling.
 if b:GetUnitName()~='npc_dota_hero_queenofpain' then
  for i=0,23 do local spell=b:GetAbilityInSlot(i)
   if Ready(spell)and spell~=a and (spell:GetAbilityDamage()>0 or spell:GetDamageType()>0)and not spell:IsPassive()and spell:GetChannelTime()<=0 then
    local flags=spell:GetBehavior();local team=spell:GetTargetTeam();local radius=spell:GetAOERadius()
    local entity=math.floor(flags/8)%2==1
    local pointCast=math.floor(flags/16)%2==1
    local selfArea=math.floor(flags/4)%2==1
    local enemy=math.floor(team/2)%2==1 or team==0 and radius>0
    local reach=entity and spell:GetCastRange()or pointCast and spell:GetCastRange()+radius or selfArea and radius or 0
    if enemy and reach>0 and GetUnitToLocationDistance(t,point)<=reach-15 and Fu.CanCastOnNonMagicImmune(t)then
     burst=true;cost=math.min(cost,spell:GetManaCost())
    end
   end
  end
 end
 local physical=Fu.WillKillTarget(t,b:GetAttackDamage()*2,DAMAGE_TYPE_PHYSICAL,2)
 if physical then cost=0;burst=true;lethal=true end
 if not burst then return false,'no_followup' end
 -- Reserve the next native Blink as well as the cheapest useful spell. Do not
 -- assume that a ready BKB or an uncast mana item has already taken effect.
 if mana<a:GetManaCost()+cost+(lethal and 0 or a:GetManaCost())then return false,'mana_reserve' end
 local help,foes,controls=0,0,0
 for _,u in ipairs(Fu.GetNearbyHeroes(b,1600,false,BOT_MODE_NONE)or{})do
  if u~=b and V(u)and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
   and u:GetHealth()/math.max(1,u:GetMaxHealth())>=.35 and Chain.Remaining(u)<=.5
   and not u:IsChanneling()and GetUnitToLocationDistance(u,point)<=850
   and(not u:IsDisarmed()and GetUnitToLocationDistance(u,point)<=u:GetAttackRange()+200
    or Rescue.ThreatAt(u,t:GetLocation(),t:IsMagicImmune(),a:GetCastPoint()))then help=help+1 end
 end
 for _,u in ipairs(Fu.GetNearbyHeroes(b,1600,true,BOT_MODE_NONE)or{})do
  if V(u)and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)and GetUnitToLocationDistance(u,point)<=900 then
   foes=foes+1
   if Rescue.ThreatAt(u,point,b:IsMagicImmune(),a:GetCastPoint())then controls=controls+1 end
  end
 end
 local score=help-math.max(0,foes-1)-controls
 if score<0 then return false,controls>0 and 'visible_control' or 'unsupported_outnumbered' end
 return true,'supported_entry'
end
function X.BlockOrder(b,Fu,a,point)
 if not a or a:IsNull()or a:GetName()~='queenofpain_blink'or not point or not Fu.IsGoingOnSomeone(b)then return false end
 local t=Fu.GetProperTarget(b)
 -- Defensive/cross-map/farm orders remain with their native owners.
 if not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam()
  or GetUnitToLocationDistance(t,point)>650
  or GetUnitToLocationDistance(t,point)>=GetUnitToUnitDistance(b,t)-150 then return false end
 return not X.CanEnter(b,Fu,a,t,point)
end
return X
