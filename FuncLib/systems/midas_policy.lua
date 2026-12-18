-- Farming Transmute uses actual item range and never creates a walk-up task.
-- Main heroes and legal real copies share the same preflight.
local X={Revision='native-threat-v2'}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Range(b,a)return math.max(0,a:GetCastRange())end
function X.Allowed(b,a)
 local owner=GetBot()
 if not V(b)or not V(owner)or not b:IsHero()or b:IsIllusion()or b:GetTeam()~=owner:GetTeam()or b:GetPlayerID()~=owner:GetPlayerID()
  or not a or a:IsNull()or a:GetName()~='item_hand_of_midas'or not a:IsFullyCastable()
  or b:IsInvulnerable()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsMuted()or b:NumQueuedActions()>0 then return false end
 local active=false;for slot=0,5 do if b:GetItemInSlot(slot)==a then active=true;break end end
 if not active or b:WasRecentlyDamagedByAnyHero(2)then return false end
 -- Do not rely on one damage-history query while a real enemy is already
 -- contesting this local area. Farming never takes priority over that contact.
 for _,e in ipairs(b:GetNearbyHeroes(900,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and e:GetTeam()~=b:GetTeam()and e:IsHero()and not e:IsIllusion()then return false end
 end
 if owner._guardTravel or owner._counterTask or owner._ohaPendingChannel
  or owner._battleExit and DotaTime()<owner._battleExit.untilTime
  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(owner)then return false end
 local mode=owner:GetActiveMode()
 if mode==BOT_MODE_RETREAT or mode==BOT_MODE_EVASIVE_MANEUVERS then return false end
 local target=b:GetAttackTarget()
 if V(target)and target:IsHero()and target:GetTeam()~=b:GetTeam()and target:CanBeSeen()and not target:IsIllusion()then return false end
 return true
end
function X.Legal(b,a,t)
 return V(t)and t:CanBeSeen()and not t:IsHero()and not t:IsBuilding()and t:GetTeam()~=b:GetTeam()
  and not t:IsAncientCreep()and not t:IsMagicImmune()and not t:IsInvulnerable()
  and GetUnitToUnitDistance(b,t)<=Range(b,a)
end
function X.Select(b,a)
 if not X.Allowed(b,a)then return nil end
 local best,level
 for _,u in ipairs(b:GetNearbyCreeps(math.min(1600,Range(b,a)),true)or{})do
  if X.Legal(b,a,u)and(not level or u:GetLevel()>level)then best,level=u,u:GetLevel()end
 end
 return best
end
function X.AllowOrder(b,a,t)return X.Allowed(b,a)and X.Legal(b,a,t)end
return X
