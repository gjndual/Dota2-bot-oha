
-- Decide whether an existing Stampede opportunity is useful. No movement, team
-- mission, target changes, queue clearing, or post-buff order ownership.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(p,q)local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Body(u,Fu)
 return V(u)and u:IsHero()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
  and not u:HasModifier('modifier_arc_warden_tempest_double')
  and not u:HasModifier('modifier_meepo_divided_we_stand')
end
local function Enemy(b,u,Fu)return Body(u,Fu)and u:CanBeSeen()and u:GetTeam()~=b:GetTeam()and not u:IsInvulnerable()end
local function Footing(b,p,Fu)
 return not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
  and not Fu.IsLocationInChrono(p)and not Fu.IsLocationInBlackHole(p)
end
local locks={'modifier_bloodseeker_rupture','modifier_batrider_flaming_lasso',
 'modifier_legion_commander_duel','modifier_faceless_void_chronosphere_freeze','modifier_enigma_black_hole_pull'}
local function CanRun(u,duration)
 if u:IsInvulnerable()or u:IsChanneling()or u:HasModifier('modifier_teleporting')then return false end
 for _,n in ipairs(locks)do if u:HasModifier(n)then return false end end
 return require(GetScriptDirectory()..'/FuncLib/systems/ground_timing').ControlLeft(u)<duration-.4
end
function X.Assess(b,a,Fu)
 if not b or b~=GetBot()or not Body(b,Fu)or not a or a:IsNull()
  or a:GetName()~='centaur_stampede'or not a:IsFullyCastable()then return false,'invalid'end
 if b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return false,'occupied'end
 if b:HasModifier('modifier_centaur_cart')or b:HasModifier('modifier_centaur_stampede')then return false,'already_active'end
 local now=DotaTime();local c=b._stampedeAssessment
 if c and c.at==now and c.ability==a then return c.ok,c.reason,c.detail end
 local function Done(ok,reason,detail)b._stampedeAssessment={at=now,ability=a,ok=ok,reason=reason,detail=detail};return ok,reason,detail end
 local duration=a:GetSpecialValueFloat('duration');if duration<=0 then duration=3.5 end
 local allies,enemies,ids={},{},{}
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do if Body(u,Fu)and not ids[u:GetPlayerID()]then ids[u:GetPlayerID()]=true;allies[#allies+1]=u end end
 ids={};for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do if Enemy(b,e,Fu)and not ids[e:GetPlayerID()]then ids[e:GetPlayerID()]=true;enemies[#enemies+1]=e end end
 -- Rescue is independent of offensive parity: a global speed buff is not an
 -- instruction to recruit the other heroes into the endangered ally's fight.
 for _,u in ipairs(allies)do
  if u:WasRecentlyDamagedByAnyHero(3)and CanRun(u,duration)
   and(HP(u)<=.5 or Fu.IsRetreating(u)and HP(u)<.85)then
   for _,e in ipairs(enemies)do
    if D(e:GetLocation(),u:GetLocation())<850 and not Fu.IsDisabled(e)
     and(e:GetAttackTarget()==u or Fu.IsChasingTarget(e,u))then
     return Done(true,'urgent_rescue',{ally=u:GetPlayerID()})
    end
   end
  end
 end

 -- Commitments may legitimately be split between nearby enemy targets. Resolve
 -- each real ally's existing attack/chase once, without assigning it a new target.
 local chasers={}
 for _,u in ipairs(allies)do
  if HP(u)>=.45 and CanRun(u,duration)and not Fu.IsRetreating(u)
   and require(GetScriptDirectory()..'/FuncLib/systems/ground_timing').ControlLeft(u)<.25 then
   local attack=u:GetAttackTarget();local victim
   for _,e in ipairs(enemies)do
    if D(u:GetLocation(),e:GetLocation())<1200 and(attack==e or Fu.IsChasingTarget(u,e))then victim=e;break end
   end
   if victim then chasers[#chasers+1]={unit=u,victim=victim,gap=D(u:GetLocation(),victim:GetLocation())>u:GetAttackRange()+80}end
  end
 end
 for _,e in ipairs(enemies)do
  local p=e:GetLocation()
  if Footing(b,p,Fu)and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Unsafe(b,p)then
   local committed,nearEnemies,gap=0,0,false
   local participants={}
   for _,c in ipairs(chasers)do
    if D(c.unit:GetLocation(),p)<1200 and D(c.victim:GetLocation(),p)<1200 then
     committed=committed+1;gap=gap or c.gap;participants[#participants+1]=c
    end
   end
   -- A different enemy anchor must not hide a third opponent already next to
   -- the real participants. Count the union of their actual threat footprints.
   for _,other in ipairs(enemies)do
    local q=other:GetLocation();local near=D(q,p)<1200
    if not near then for _,c in ipairs(participants)do
     if D(q,c.unit:GetLocation())<1200 or D(q,c.victim:GetLocation())<1200 then near=true;break end
    end end
    if near then nearEnemies=nearEnemies+1 end
   end
   -- Preserve worthwhile close group combat, while a settled two-on-one does not
   -- consume the global escape/chase tool without a remaining distance benefit.
   if committed>=2 and committed>=nearEnemies and(gap or nearEnemies>=2)then
    return Done(true,gap and'confirmed_group_chase'or'confirmed_group_combat',{target=e:GetPlayerID(),committed=committed,enemies=nearEnemies})
   end
  end
 end
 return Done(false,'no_rescue_or_committed_chase')
end
function X.Desire(b,a,Fu)local ok=X.Assess(b,a,Fu);return ok and BOT_ACTION_DESIRE_HIGH or BOT_ACTION_DESIRE_NONE end
function X.Allow(b,a,Fu)
 local ok,reason=X.Assess(b,a,Fu)
 if b and DotaTime()>=(b._stampedeLog or -1)then b._stampedeLog=DotaTime()+2
  print('[STAMPEDE_TACTICS] t='..DotaTime()..' pid='..b:GetPlayerID()..' ok='..tostring(ok)..' reason='..reason)end
 return ok
end
return X
