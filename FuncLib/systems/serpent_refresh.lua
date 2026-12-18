-- Value gate for the real Mass Serpent Ward capability, including legal copies.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Ward(b)local a=b:GetAbilityByName('shadow_shaman_mass_serpent_ward');return a and not a:IsNull()and a:IsTrained()and not a:IsHidden()and a:IsActivated()and a or nil end
local function Building(b,t,Fu,reach)
 return V(t)and t:IsBuilding()and t:CanBeSeen()and t:GetTeam()~=b:GetTeam()and Fu.CanBeAttacked(t)
 and D(b:GetLocation(),t:GetLocation())<=reach and not t:IsInvulnerable()
 and not t:HasModifier('modifier_fountain_glyph')and not t:HasModifier('modifier_backdoor_protection_active')
 and not t:HasModifier('modifier_backdoor_protection')and not t:HasModifier('modifier_invulnerable')
end
function X.Value(b,a,Fu,point)
 local range=math.max(0,Fu.GetProperCastRange(false,b,a:GetCastRange()))
 local radius=a:GetSpecialValueInt('ward_attack_range');if radius<=0 then radius=550 end
 local limit=range+radius;local enemies={};local seen={}
 for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,limit),true,BOT_MODE_NONE)or{})do
  if V(u)and u:IsHero()and u:CanBeSeen()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
   and u:GetTeam()~=b:GetTeam()and not u:IsInvulnerable()and Fu.CanBeAttacked(u)then
   local id=u:GetPlayerID();local key=id>=0 and id or u
   if not seen[key]then seen[key]=true;enemies[#enemies+1]=u end
  end
 end
 local here=b:GetLocation()
 for _,u in ipairs(enemies)do
  local p=point or u:GetLocation();local d=D(here,p)
  if point and d>range+30 then return false,'cast_point_out_of_range'end
  if not point and d>range and d>0 then p=Vector(here.x+(p.x-here.x)*range/d,here.y+(p.y-here.y)*range/d,here.z)end
  local count=0;for _,e in ipairs(enemies)do if D(p,e:GetLocation())<=radius then count=count+1 end end
  if count>=2 and(Fu.IsGoingOnSomeone(b)or Fu.IsInTeamFight(b,1200)or require(GetScriptDirectory()..'/FuncLib/systems/combat_tp').FightingNearby(b))then return true,'two_real_targets' end
 end
 local attacking=b:GetAttackTarget()
 local base=require(GetScriptDirectory()..'/FuncLib/systems/base_execution')
 local siege=Fu.IsPushing(b)or Building(b,attacking,Fu,limit)or base.Active(b)
 if siege then
  local targets={};local function add(t)if t then targets[#targets+1]=t end end
  add(attacking);for _,t in ipairs(b:GetNearbyTowers(math.min(1600,limit),true)or{})do add(t)end
  for _,t in ipairs(b:GetNearbyBarracks(math.min(1600,limit),true)or{})do add(t)end
  add(GetAncient(b:GetTeam()==2 and 3 or 2))
  for _,t in ipairs(targets)do if Building(b,t,Fu,limit)and(not point or D(point,t:GetLocation())<=radius)then return true,'productive_building' end end
 end
 return false,'single_or_no_productive_target'
end
function X.Refresh(b,item,Fu)
 local a=Ward(b);if not a then return nil end -- Other kits retain their original logic.
 if not V(b)or b:IsIllusion()or not item or item:IsNull()or(item:GetName()~='item_refresher'and item:GetName()~='item_refresher_shard')or not item:IsFullyCastable()
  or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()or b:IsStunned()or b:IsHexed()
  or b:IsSilenced()or b:IsMuted()or b:NumQueuedActions()>0 or Fu.IsRetreating(b)then return false end
 local active=false;for slot=0,5 do if b:GetItemInSlot(slot)==item then active=true;break end end
 if not active or a:GetCooldownTimeRemaining()<=3 or b:GetMana()<item:GetManaCost()+a:GetManaCost()then return false end
 local value=X.Value(b,a,Fu);if not value then return false end
 local duration=a:GetSpecialValueInt('duration');if duration<=0 then duration=45 end
 -- A positive decision is only a cooldown observation, not a successful reset.
 b._serpentRefresh={ability=a,at=DotaTime(),cd=a:GetCooldownTimeRemaining(),untilTime=DotaTime()+duration}
 return true
end
function X.AllowWard(b,a,Fu,point)
 if not a or a:IsNull()or a:GetName()~='shadow_shaman_mass_serpent_ward'then return true end
 local p=b._serpentRefresh;if not p then return true end
 local now=DotaTime();if p.ability~=a or now<p.at or now>p.untilTime or not V(b)then b._serpentRefresh=nil;return true end
 local cd=a:GetCooldownTimeRemaining()
 if not p.confirmed then
  if cd<=0 and p.cd-(now-p.at)>1 then p.confirmed=true
  elseif p.cd-(now-p.at)<=1 then b._serpentRefresh=nil;return true
  else return true end
 end
 if cd>0 then b._serpentRefresh=nil;return true end
 -- Re-evaluate immediately: two enemies can become one after a real reset.
 return X.Value(b,a,Fu,point)
end
return X
