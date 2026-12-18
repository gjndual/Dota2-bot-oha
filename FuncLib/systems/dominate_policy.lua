-- A nearby legal neutral is an item target, never a new movement/map task.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local weights={npc_dota_neutral_centaur_khan=90,npc_dota_neutral_alpha_wolf=85,npc_dota_neutral_satyr_hellcaller=80,npc_dota_neutral_enraged_wildkin=78,npc_dota_neutral_dark_troll_warlord=83,npc_dota_neutral_ogre_magi=75,npc_dota_neutral_harpy_storm=70,npc_dota_neutral_warpine_raider=78,npc_dota_neutral_big_thunder_lizard=100,npc_dota_neutral_black_dragon=100,npc_dota_neutral_granite_golem=95}
-- The bot view may omit the server's hidden modifier_dominated. Register only
-- a native ownership change after an accepted real item enters cooldown.
function X.RecordAccepted(b,a,t,action)
 if b~=GetBot()or action~='Action_UseAbilityOnEntity'or not a or a:IsNull()
  or(a:GetName()~='item_helm_of_the_dominator'and a:GetName()~='item_helm_of_the_overlord')
  or not V(t)or t:GetTeam()~=TEAM_NEUTRAL or not t:GetUnitName():find('^npc_dota_neutral_')then return end
 b._dominatePending={a=a,target=t,at=DotaTime(),cd=a:GetCooldownTimeRemaining()}
end
function X.Observe(b)
 local p=b and b._dominatePending;if not p then return end
 if not b or b:IsNull()or not V(p.target)or not p.a or p.a:IsNull()or DotaTime()-p.at>1.5 then b._dominatePending=nil;return end
 if p.a:GetCooldownTimeRemaining()>p.cd and p.target:GetTeam()==b:GetTeam()
  and p.target:GetPlayerID()==b:GetPlayerID()then
  b._dominateObserved=b._dominateObserved or{};b._dominateObserved[p.target]=true;b._dominatePending=nil
  print('[DOMINATE_EFFECT] t='..DotaTime()..' pid='..b:GetPlayerID()..' unit='..p.target:GetUnitName()..' phase=actual_item_cooldown_and_owner_change')
 end
end
function X.Owned(b)
 X.Observe(b)
 b._dominateObserved=b._dominateObserved or{}
 -- Compatibility with bot views which do expose the modifier; bounded fallback.
 local now=DotaTime()
 if now>=(b._dominateOwnerScan or-1)then
  b._dominateOwnerScan=now+.5
  for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIES)or{})do
   if V(u)and u:GetTeam()==b:GetTeam()and u:GetPlayerID()==b:GetPlayerID()
    and u:HasModifier('modifier_dominated')then b._dominateObserved[u]=true end
  end
 end
 local out={}
 for u in pairs(b._dominateObserved)do
  if V(u)and u:GetTeam()==b:GetTeam()and u:GetPlayerID()==b:GetPlayerID()then out[#out+1]=u
  else b._dominateObserved[u]=nil end
 end
 return out
end
function X.IsOwned(b,u)
 X.Observe(b)
 return V(u)and u:GetTeam()==b:GetTeam()and u:GetPlayerID()==b:GetPlayerID()
  and b._dominateObserved and b._dominateObserved[u]==true or false
end
local function Legal(b,a,u,range,overlord)
 return V(u)and u:CanBeSeen()and u:GetTeam()==TEAM_NEUTRAL and u:GetUnitName():find('^npc_dota_neutral_')
  and not u:IsInvulnerable()and not u:IsHero()and(not u:IsAncientCreep()or overlord)
  and not u:HasModifier('modifier_dominated')and not u:HasModifier('modifier_chen_holy_persuasion')
  and GetUnitToUnitDistance(b,u)<=range
end
function X.Select(b,a,Fu)
 if not V(b)or b:IsIllusion()or not a or a:IsNull()or not a:IsFullyCastable()
  or(a:GetName()~='item_helm_of_the_dominator'and a:GetName()~='item_helm_of_the_overlord')
  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsMuted()
  or b:NumQueuedActions()>0 or Fu.IsRetreating(b)or b:WasRecentlyDamagedByAnyHero(1)
  or b._guardTravel or b._counterTask or b._battleExit and DotaTime()<(b._battleExit.untilTime or-1)then return nil end
 local active=false;for slot=0,5 do if b:GetItemInSlot(slot)==a then active=true;break end end
 if not active or b:GetMana()<a:GetManaCost()then return nil end
 local count=a:GetSpecialValueInt('count_limit');if count<=0 then return nil end
 -- Live Bot item range already includes caster bonuses; do not add the approach allowance.
 local range=math.max(0,a:GetCastRange());local overlord=a:GetName()=='item_helm_of_the_overlord'
 local now=DotaTime()
 local owned=X.Owned(b);local old=owned[1]
 if #owned>=count and old and HP(old)>=.25 and(not overlord or old:IsAncientCreep())then b._dominateScan={item=a,at=now};return nil end
 -- Do not interrupt a nearby fight to shop for a replacement creep.
 if #(b:GetNearbyHeroes(900,true,BOT_MODE_NONE)or{})>0 and Fu.IsGoingOnSomeone(b)then return nil end
 local cache=b._dominateScan
 if cache and cache.item==a and now>=cache.at and now-cache.at<.35 then
  if not cache.target then return nil end
  if Legal(b,a,cache.target,range,overlord)and(not old or #owned<count or HP(old)<.25
   or overlord and cache.target:IsAncientCreep()and not old:IsAncientCreep())then return cache.target end
 end
 local best,score
 for _,u in ipairs(b:GetNearbyNeutralCreeps(math.min(1600,range))or{})do
  if Legal(b,a,u,range,overlord)then
   local upgrade=old and #owned>=count and HP(old)>=.25
   if not upgrade or u:IsAncientCreep()and not old:IsAncientCreep()then
    local value=(weights[u:GetUnitName()]or 45)+(u:IsAncientCreep()and 60 or 0)-GetUnitToUnitDistance(b,u)*.025
    -- Avoid redundant nearby aura bodies when another useful camp unit is available.
    if u:GetUnitName()=='npc_dota_neutral_alpha_wolf'or u:GetUnitName()=='npc_dota_neutral_granite_golem'then
     for _,ally in ipairs(GetUnitList(UNIT_LIST_ALLIES)or{})do
      if V(ally)and ally:GetPlayerID()~=b:GetPlayerID()and ally:GetUnitName()==u:GetUnitName()and GetUnitToUnitDistance(b,ally)<1600 then value=value-35;break end
     end
    end
    if not score or value>score then best,score=u,value end
   end
  end
 end
 b._dominateScan={item=a,at=now,target=best};return best
end
return X
