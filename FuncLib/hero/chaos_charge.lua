--7.42 Armageddon: local gap-close or an existing retreat; no macro task selection.
local X={}
local ability='chaos_knight_armageddon'
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(p,q)return math.sqrt((p.x-q.x)^2+(p.y-q.y)^2)end
local function Native(b)return b:HasModifier('modifier_chaos_knight_armageddon_windup')or b:HasModifier('modifier_chaos_knight_armageddon_charge')end
local function Own(b)return V(b)and b==GetBot()and b:GetUnitName()=='npc_dota_hero_chaos_knight'and not b:IsIllusion()end
local function Log(b,phase)
 print('[CK742_CHARGE] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..phase)
end
function X.Active(b)
 if not V(b)then return false end
 local s=b._chaosCharge742;local now=DotaTime()
 if s and now<s.at then b._chaosCharge742=nil;s=nil end
 if Native(b)then
  if b._chaosCharge742Abandon then return false end
  if not s then s={at=now,observed=false};b._chaosCharge742=s end
  -- A directional cast can keep running beyond a local destination. Release
  -- normal Stop/move/attack orders once the intended local trip is complete.
  if s.from and s.point and b:HasModifier('modifier_chaos_knight_armageddon_charge')then
   local span=D(s.from,s.point);local traveled=D(s.from,b:GetLocation())
   if D(b:GetLocation(),s.point)<=220 or traveled>=span+200 then
    b._chaosCharge742=nil;b._chaosCharge742Abandon=true;Log(b,'local_goal_reached_release');return false
   end
  end
  if now-s.at>8 then b._chaosCharge742=nil;b._chaosCharge742Abandon=true;Log(b,'native_state_timeout_release');return false end
  if not s.observed then s.observed=true;Log(b,'native_windup_charge_observed')end
  return true
 end
 b._chaosCharge742Abandon=nil
 if not s then return false end
 if not s.observed and now<s.at+1.8 then return true end
 b._chaosCharge742=nil;Log(b,s.observed and 'native_charge_ended_handoff'or 'no_native_effect_handoff')
 return false
end
function X.Block(b,action,a)
 local owner=GetBot()
 if not owner or not V(b)or b:GetPlayerID()~=owner:GetPlayerID()or b:GetTeam()~=owner:GetTeam()
  or owner:GetUnitName()~='npc_dota_hero_chaos_knight'then return false end
 local foot=action=='Action_ClearActions'or action:find('Move',1,true)or action:find('Attack',1,true)
 local cast=action:find('UseAbility',1,true)
 if not foot and not cast then return false end
 local affected=b==owner or b:IsIllusion() -- Native charge includes Manta/rune and allied Phantasm formations.
 if not affected or not X.Active(owner)then return false end
 -- An immediately lethal emergency may deliberately end a charge with BKB.
 if cast and a and a.GetName and a:GetName()=='item_black_king_bar'
  and owner:GetHealth()/math.max(1,owner:GetMaxHealth())<.18 and owner:WasRecentlyDamagedByAnyHero(1)then
  owner._chaosCharge742=nil;return false
 end
 return true
end
local function Legal(b,p,Fu)
 return p and IsLocationPassable(p)
  and not require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety').Forbidden(b,p)
  and require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').SafeLanding(b,p)
end
function X.Point(b,a,Fu)
 local here=b:GetLocation();local retreat=Fu.IsRetreating(b)
 if retreat then
  if not b:WasRecentlyDamagedByAnyHero(3)and b:GetHealth()/math.max(1,b:GetMaxHealth())>.6 then return nil end
  local home=GetAncient(b:GetTeam());if not V(home)then return nil end
  local goal=home:GetLocation();local d=D(here,goal);if d<600 then return nil end
  local p=Vector(here.x+(goal.x-here.x)/d*1100,here.y+(goal.y-here.y)/d*1100,here.z)
  if Legal(b,p,Fu)then return p,'escape'end;return nil
 end
 if not Fu.IsGoingOnSomeone(b)or b._guardTravel or b._guardBaseArea then return nil end
 local t=Fu.GetProperTarget(b)
 if not V(t)or not t:IsHero()or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()or t:IsIllusion()
  or Fu.IsSuspiciousIllusion(t)or t:IsInvulnerable()then return nil end
 local d=D(here,t:GetLocation());if d<650 or d>1400 then return nil end
 -- Leave mana for the existing Bolt/Rift sequence after landing.
 local reserve=0
 for _,n in ipairs({'chaos_knight_chaos_bolt','chaos_knight_reality_rift'})do
  local q=b:GetAbilityByName(n);if q and not q:IsNull()and q:IsTrained()then reserve=reserve+q:GetManaCost()end
 end
 if b:GetMana()-a:GetManaCost()<reserve then return nil end
 local p=t:GetExtrapolatedLocation(.35)
 if not Legal(b,p,Fu)then return nil end
 local enemies=Fu.GetEnemiesNearLoc(p,800)or{};local allies=Fu.GetAlliesNearLoc(p,1000)or{}
 if #enemies>#allies+1 then return nil end
 return p,'engage'
end
function X.Try(b,Fu)
 if not Own(b)then return false end
 if X.Active(b)then return true end
 if b:IsSilenced()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:IsInvulnerable()
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or b:IsInvisible()then return false end
 local a=b:GetAbilityByName(ability)
 if not a or a:IsNull()or a:IsHidden()or not a:IsTrained()or not a:IsActivated()or not a:IsFullyCastable()then return false end
 local now=DotaTime();if now<(b._chaosCharge742Next or -999)then return false end;b._chaosCharge742Next=now+.25
 -- Native activation is authoritative: hidden Phantasm modifiers are not
 -- exposed by the public Bot modifier query. Manta alone leaves this inactive.
 local p,reason=X.Point(b,a,Fu);if not p then return false end
 local serial=b._ohaAcceptedAbilityOrderSerial or 0;b:Action_UseAbilityOnLocation(a,p)
 if(b._ohaAcceptedAbilityOrderSerial or 0)==serial then return false end
 local here=b:GetLocation();b._chaosCharge742={at=now,from=Vector(here.x,here.y,here.z),point=p,reason=reason,observed=false};Log(b,'accepted_'..reason..'_order_effect_unconfirmed');return true
end
return X
