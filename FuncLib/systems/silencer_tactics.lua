-- Capability-based Global Silence value. Read-only decisions; no macro task or movement.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function D(a,b)local p,q=a:GetLocation(),b:GetLocation();local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function Ready(b,a)
 return b==GetBot()and V(b)and a and not a:IsNull()and a:GetName()=='silencer_global_silence'
  and a:IsFullyCastable()and not a:IsHidden()and a:IsActivated()and not b:IsSilenced()
  and not b:IsStunned()and not b:IsHexed()and not b:IsChanneling()and not b:IsUsingAbility()
  and not b:IsCastingAbility()and b:NumQueuedActions()==0
end
function X.Decide(b,a,Fu)
 if not Ready(b,a)then return false end
 local allies,seen={},{}
 for i=1,5 do local u=GetTeamMember(i);if Body(u)and not seen[u:GetPlayerID()]then allies[#allies+1]=u;seen[u:GetPlayerID()]=true end end
 if not seen[b:GetPlayerID()]then allies[#allies+1]=b end
 local enemies={}
 for _,e in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Body(e)and e:GetTeam()~=b:GetTeam()and e:CanBeSeen()and not e:IsInvulnerable()and not Fu.IsSuspiciousIllusion(e)then enemies[#enemies+1]=e end
 end
 local policy=require(GetScriptDirectory()..'/FuncLib/systems/channel_policy')
 local chain=require(GetScriptDirectory()..'/FuncLib/systems/control_chain')
 local function Threatened(ally,seconds)
  if ally==b and b:WasRecentlyDamagedByAnyHero(seconds)then return true end
  for _,e in ipairs(enemies)do
   if e:GetAttackTarget()==ally and D(e,ally)<=e:GetAttackRange()+200 then return true end
  end
  return false
 end
 -- A silence cannot remove physical attacks. A lone escape channel must
 -- have enough visible physical survival for its remaining channel window.
 local function EscapeCanSurvive(ally)
  local horizon=2
  if ally:HasModifier('modifier_teleporting')then
   local i=ally:GetModifierByName('modifier_teleporting')
   if i and i>=0 then local remaining=ally:GetModifierRemainingDuration(i);if remaining>0 then horizon=remaining end end
  end
  horizon=horizon+a:GetCastPoint()
  local physical=0
  for _,e in ipairs(enemies)do
   if e:GetAttackTarget()==ally and D(e,ally)<=e:GetAttackRange()+200 then
    physical=physical+ally:GetActualIncomingDamage(e:GetAttackDamage()*e:GetAttackSpeed()*horizon,DAMAGE_TYPE_PHYSICAL)
   end
  end
  return ally:GetHealth()+ally:GetHealthRegen()*horizon>physical*1.05
 end
 -- Global Silence pierces existing debuff immunity in this native ability.
 -- A dispel after it lands is still possible; never assume a guaranteed full duration.
 for _,e in ipairs(enemies)do
  if not e:IsSilenced()then
   local cfg=policy.Active(e)
   if cfg and not cfg.generic and not cfg.protectOnly then
    for _,ally in ipairs(allies)do
     if policy.Harms(e,ally,cfg)then return true,'harmful_channel',e end
    end
   end
  end
 end
 for _,center in ipairs(allies)do
  local foes,free,controlled=0,0,0
  for _,e in ipairs(enemies)do if D(e,center)<=1200 then
   foes=foes+1
   local hard=e:IsStunned()or e:IsHexed()or e:IsNightmared()
   local remaining=hard and chain.Remaining(e)or 0
   if hard or e:IsRooted()then controlled=controlled+1 end
   local held=e:HasModifier('modifier_enigma_black_hole_pull')or e:HasModifier('modifier_faceless_void_chronosphere_freeze')
    or hard and(remaining<=0 or remaining>a:GetCastPoint()+.35)
   if not e:IsSilenced()and not held then free=free+1 end
  end end
  if foes>=2 and free>0 then
   local ready,present,combat=0,0,false
   for _,ally in ipairs(allies)do if D(ally,center)<=1400 and(ally==center or HP(ally)>=.25)then
    present=present+1;if HP(ally)>=.25 and not Fu.IsRetreating(ally)then ready=ready+1 end
    if Threatened(ally,2)then combat=true end
    local cfg=ally:IsChanneling()and policy.Active(ally)
    if cfg and not cfg.generic and not cfg.protectOnly then combat=true end

    local t=ally:GetAttackTarget()
    if V(t)and t:IsHero()and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and not t:IsIllusion()then combat=true end
   end end
   if HP(center)<.35 and Threatened(center,1.5)
    and(present>=2 or center:IsChanneling()and EscapeCanSurvive(center))then return true,'rescue',center end
   if ready>=math.max(2,foes-1)and combat then
    return true,controlled>0 and'follow_initiation'or'teamfight',center
   end
  end
 end
 return false
end
return X
