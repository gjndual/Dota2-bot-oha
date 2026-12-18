-- Exact Shadow Wave capability; ready local target only, never a movement/task.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Bit(n,k)return type(n)=='number'and math.floor(n/k)%2==1 end
function X.Choose(b,a,Fu,allies,enemies,target,damage)
 if not a or a:IsNull()or a:GetName()~='dazzle_shadow_wave'or not Fu.CanCastAbility(a)
  or not Bit(a:GetBehavior(),8)then return nil end
 local team=a:GetTargetTeam();local range=Fu.GetProperCastRange(false,b,a:GetCastRange())-15
 local amount=damage or a:GetSpecialValueInt('damage');if amount<=0 then return nil end
 local friends={b};for _,u in pairs(allies or{})do if u~=b then friends[#friends+1]=u end end
 if Bit(team,1)then
  local weakest
  for _,u in ipairs(friends)do if V(u)and u:GetTeam()==b:GetTeam()and not u:IsIllusion()and not u:IsInvulnerable()
   and not u:HasModifier('modifier_ice_blast')and Fu.IsInRange(b,u,range)and HP(u)<.35
   and u:GetMaxHealth()-u:GetHealth()>amount and(not weakest or HP(u)<HP(weakest))then weakest=u end end
  if weakest then return weakest,'urgent_ally' end
 end
 if not Bit(team,2)then return nil end
 local bounce=math.max(0,a:GetSpecialValueInt('bounce_radius'));local radius=math.max(0,a:GetSpecialValueInt('damage_radius'))
 local fight=Fu.IsInTeamFight(b,1200);local going=Fu.IsGoingOnSomeone(b);local retreat=Fu.IsRetreating(b)
 local best,score
 for _,e in pairs(enemies or{})do
  if V(e)and e:GetTeam()~=b:GetTeam()and not Fu.IsSuspiciousIllusion(e)and not e:IsInvulnerable()
   and Fu.IsInRange(b,e,range)and Fu.CanCastOnNonMagicImmune(e)and Fu.CanCastOnTargetAdvanced(e)then
   local healing=0;for _,u in ipairs(friends)do if V(u)and u:GetTeam()==b:GetTeam()and not u:IsIllusion()and not u:IsInvulnerable()
    and not u:HasModifier('modifier_ice_blast')and Fu.IsInRange(e,u,radius)then healing=healing+math.min(amount,u:GetMaxHealth()-u:GetHealth())end end
   local count=0;for _,u in pairs(enemies or{})do if V(u)and u:GetTeam()~=b:GetTeam()and not Fu.IsSuspiciousIllusion(u)
    and not u:IsInvulnerable()and Fu.IsInRange(e,u,bounce)then count=count+1 end end
   local kill=Fu.CanKillTarget(e,amount,DAMAGE_TYPE_PHYSICAL)
   local active=going and e==target or fight and count>=2 or retreat and b:WasRecentlyDamagedByHero(e,1)
   if kill or active or healing>=amount*.5 and(fight or b:WasRecentlyDamagedByAnyHero(1))then
    local value=(kill and 400 or 0)+healing+math.min(3,count)*amount*.5+(e==target and 40 or 0)
    if not score or value>score then best,score=e,value end
   end
  end
 end
 return best,best and 'enemy_scepter_value' or nil
end
return X
