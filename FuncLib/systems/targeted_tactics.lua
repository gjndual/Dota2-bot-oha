-- Decisions for actual owned unit-target capabilities; no movement or team tasks.
local X={}
local function V(t)return t and not t:IsNull()and t:IsAlive()end
function X.Range(b,a)return math.max(0,a:GetCastRange()+(b.GetCastRangeBonus and b:GetCastRangeBonus()or 0)-10)end
local function Remaining(t,name)local i=t:GetModifierByName(name);return i and i>=0 and math.max(0,t:GetModifierRemainingDuration(i))or 0 end
function X.ControlRemaining(t)
 local n=require(GetScriptDirectory()..'/FuncLib/systems/control_chain').Remaining(t)
 for _,m in ipairs({'modifier_dragon_knight_dragon_tail','modifier_chaos_knight_chaos_bolt','modifier_bane_nightmare'})do n=math.max(n,Remaining(t,m))end
 return n
end
function X.Legal(b,a,t,Fu,track)
 return V(t)and t:IsHero()and t:CanBeSeen()and t:GetTeam()~=b:GetTeam()
  and not t:IsIllusion()and not Fu.IsSuspiciousIllusion(t)and not t:IsInvulnerable()
  and not t:HasModifier('modifier_arc_warden_tempest_double')
  and GetUnitToUnitDistance(b,t)<=X.Range(b,a)
  and require(GetScriptDirectory()..'/FuncLib/systems/control_chain').EntityTargetLegal(b,a,t)
  and (track and Fu.CanCastAbilityOnTarget(t,false)or not track and Fu.CanCastOnNonMagicImmune(t))
  and Fu.CanCastOnTargetAdvanced(t)
end
function X.Arrival(b,a,t)
 local speed=0
 if a:GetName()=='dragon_knight_dragon_tail'then
  if b:HasModifier('modifier_dragon_knight_dragon_form')then speed=a:GetSpecialValueFloat('projectile_speed')end
 elseif a:GetName()=='chaos_knight_chaos_bolt'then speed=a:GetSpecialValueFloat('chaos_bolt_speed')end
 return a:GetCastPoint()+(speed>0 and GetUnitToUnitDistance(b,t)/speed or 0)
end
local function SoftProtected(t)
 return t:HasModifier('modifier_abaddon_borrowed_time')or t:HasModifier('modifier_dazzle_shallow_grave')
  or t:HasModifier('modifier_oracle_false_promise_timer')
end
function X.Disable(b,a,Fu)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()then return nil end
 local current=Fu.GetProperTarget(b);local best,score
 local engage=Fu.IsGoingOnSomeone(b);local fight=Fu.IsInTeamFight(b,1200);local retreat=Fu.IsRetreating(b)
 local damage=a:GetSpecialValueInt(a:GetName()=='chaos_knight_chaos_bolt'and'damage_min'or'damage')
 for _,t in ipairs(b:GetNearbyHeroes(math.min(1600,X.Range(b,a)),true,BOT_MODE_NONE)or{})do
  if X.Legal(b,a,t,Fu,false)then
   local arrival=X.Arrival(b,a,t);local control=X.ControlRemaining(t)
   local channel=t:IsChanneling()
   local tp=Remaining(t,'modifier_teleporting')
   local kill=not SoftProtected(t)and damage>0 and Fu.CanKillTarget(t,damage,DAMAGE_TYPE_MAGICAL)
   local emergency=b:GetHealth()/math.max(1,b:GetMaxHealth())<.4 and t:GetAttackTarget()==b
   if (channel and(tp<=0 or tp>arrival+.05))or kill or control<=arrival+.15 or emergency then
    local active=channel or kill or fight or engage and t==current or retreat and(t:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(t,2))
    if active then
     local n=(channel and 4000 or kill and 2500 or emergency and 2000 or t==current and 1000 or 500)
      -(SoftProtected(t)and 700 or 0)-GetUnitToUnitDistance(b,t)*.1
     if not score or n>score then best,score=t,n end
    end
   end
  end
 end
 return best
end
function X.Interrupt(b,a,Fu)
 local t=X.Disable(b,a,Fu)
 return t and t:IsChanneling()and t or nil
end
function X.Rift(b,a,Fu)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()or b:IsRooted()or not Fu.IsGoingOnSomeone(b)then return nil end
 local t=Fu.GetProperTarget(b)
 if not X.Legal(b,a,t,Fu,false)or SoftProtected(t)
  or t:HasModifier('modifier_faceless_void_chronosphere_freeze')
  or t:HasModifier('modifier_enigma_black_hole_pull')
  or t:HasModifier('modifier_legion_commander_duel')
  or t:HasModifier('modifier_bane_nightmare')then return nil end
 local distance=GetUnitToUnitDistance(b,t)
 if distance<=b:GetAttackRange()+75 and(Remaining(t,'modifier_chaos_knight_reality_rift_debuff')>.6 or X.ControlRemaining(t)>a:GetCastPoint()+.2)then return nil end
 for _,p in pairs(t:GetIncomingTrackingProjectiles()or{})do
  if p.caster==b and p.ability and not p.ability:IsNull()and p.ability:GetName()=='chaos_knight_chaos_bolt'then return nil end
 end
 return t
end
function X.Track(b,a,Fu)
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()then return nil end
 local current=Fu.GetProperTarget(b);local best,score
 local engage=Fu.IsGoingOnSomeone(b);local fight=Fu.IsInTeamFight(b,1200)
 for _,t in ipairs(b:GetNearbyHeroes(math.min(1600,X.Range(b,a)),true,BOT_MODE_NONE)or{})do
  if X.Legal(b,a,t,Fu,true)then
   local marked=t:HasModifier('modifier_bounty_hunter_track')
   local remaining=Remaining(t,'modifier_bounty_hunter_track')
   local target=t:GetAttackTarget()
   local battling=engage and t==current or fight or V(target)and target:IsHero()and target:GetTeam()==b:GetTeam()
    or b:WasRecentlyDamagedByHero(t,2)
   local future=t:GetExtrapolatedLocation(a:GetCastPoint()+.6)
   local leaving=future and GetUnitToLocationDistance(b,future)>X.Range(b,a)-30
   local refresh=math.max(3,a:GetCastPoint()+1.5)
   if not marked or remaining<=refresh or leaving and remaining<8 then
    local n=(battling and 1000 or 0)+(Fu.IsCore(t)and 550 or 0)+(t==current and 200 or 0)
     +(leaving and 350 or 0)+(1-t:GetHealth()/math.max(1,t:GetMaxHealth()))*100
     +(not marked and 400 or 0)-GetUnitToUnitDistance(b,t)*.1
    if not score or n>score then best,score=t,n end
   end
  end
 end
 return best
end
return X
