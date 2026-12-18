local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
-- Local item decisions only. They never create attack, push or Gank tasks.
local X={}
local function ItemName(a)local n=a:GetName();if n=='item_caduceus'then return'item_force_staff'elseif n=='item_starforge'then return'item_meteor_hammer'end;return n end
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Hero(u)return V(u)and u:IsHero()and not u:IsIllusion()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function Has(u,list)for _,n in ipairs(list)do if u:HasModifier(n)then return true end end;return false end
local function List(b,r,enemy,Fu)
 local out={};for _,u in ipairs(b:GetNearbyHeroes(math.min(1600,r),enemy,BOT_MODE_NONE)or{})do
  if Hero(u)and(not enemy or u:CanBeSeen()and not Fu.IsSuspiciousIllusion(u))then out[#out+1]=u end
 end
 if not enemy then local found=false;for _,u in ipairs(out)do if u==b then found=true end end;if not found then out[#out+1]=b end end
 return out
end
-- Native Bot item range already includes live caster bonuses (B175/B176).
local function Range(a,c)local r=a:GetCastRange();return math.max(0,r)end
local function Incoming(b,Fu)return Fu.IsNotAttackProjectileIncoming(b,500)end
local function Threatened(u,es,physical)
 for _,e in ipairs(es)do
  if e:GetAttackTarget()==u then return true end
  if not physical and(e:IsCastingAbility()or e:IsUsingAbility())and OhaFacing.Check(e,u:GetLocation(),25)then return true end
 end
 return false
end
local function AttackMode(b,c,Fu)if c.engaging~=nil then return c.engaging end;return Fu.IsGoingOnSomeone(b)end
local function Decision(t,kind,motive)return BOT_ACTION_DESIRE_HIGH,t,kind,motive end
local glimmer={'modifier_item_glimmer_cape_fade'}
local crimson={'modifier_item_crimson_guard_nostack','modifier_item_crimson_guard_extra'}
local pipe={'modifier_item_pipe_barrier','modifier_item_pipe_debuff','modifier_item_pipe_barrier_nostack'}
local crest={'modifier_item_solar_crest_armor_addition','modifier_item_pavise_shield'}
local purge={'modifier_ghost_state','modifier_item_ethereal_blade_ethereal','modifier_item_glimmer_cape_fade','modifier_windrunner_windrun','modifier_dark_seer_surge','modifier_rune_haste'}
local function CanEnemy(b,t,Fu,r,a)
 return Hero(t)and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and not Fu.IsSuspiciousIllusion(t)
  and not t:IsInvulnerable()
  and not t:IsMagicImmune()and GetUnitToUnitDistance(b,t)<=r
  -- These charged soul effects neither trigger spell block nor reflect (B239 native).
  and(a and(a:GetName()=='item_urn_of_shadows'or a:GetName()=='item_spirit_vessel'or a:GetName()=='item_essence_distiller')
   or not Has(t,{'modifier_item_sphere_target','modifier_item_lotus_orb_active','modifier_antimage_spell_shield'}))
end
-- Only effects whose local channel-time value is explicitly evaluated below.
-- Toggling, mobility-only actives and speculative Refresher use stay outside.
local channelActions={
 item_glimmer_cape='Action_UseAbilityOnEntity',item_shadow_amulet='Action_UseAbilityOnEntity',
 item_blade_mail='Action_UseAbility',item_shivas_guard='Action_UseAbility',
 item_veil_of_discord='Action_UseAbility',item_invis_sword='Action_UseAbility',
 item_silver_edge='Action_UseAbility',item_trickster_cloak='Action_UseAbility',
 item_ancient_janggo='Action_UseAbility',item_boots_of_bearing='Action_UseAbility'}
local function ChannelSafe(b,a)
 if not b:IsChanneling()or not a or a:IsNull()or not channelActions[a:GetName()]then return false end
 local flag=ABILITY_BEHAVIOR_IGNORE_CHANNEL or DOTA_ABILITY_BEHAVIOR_IGNORE_CHANNEL
 if type(flag)~='number'or flag<=0 or not a.GetBehavior then return false end
 return math.floor(a:GetBehavior()/flag)%2==1
end
-- An item handle may be castable while still in stash; validate actual ownership slot.
-- Main inventory, native neutral slot, and the dedicated TP slot are active.
local blinkNames={item_blink=true,item_overwhelming_blink=true,item_arcane_blink=true,item_swift_blink=true}
-- Refresh from actual active inventory; never retain a cached stash/backpack/sold handle.
function X.ActiveBlink(b)
 if not b then return nil end
 for slot=0,5 do local a=b:GetItemInSlot(slot)
  if a and not a:IsNull()and blinkNames[a:GetName()]then return a end
 end
 return nil
end
function X.OrderInventory(b,a)
 if not a or not a.IsItem or not a:IsItem()then return true end
 for slot=0,16 do
  if b:GetItemInSlot(slot)==a then
   return slot<=5 or slot==16 or(slot==15 and a:GetName()=='item_tpscroll')or(slot>=6 and slot<=8 and (a:GetName()=='item_horn_of_battle_greater'or a:GetName()=='item_roshans_banner'))
  end
 end
 return false
end
function X.CanUse(b,a)
 if not V(b)or not a or a:IsNull()then return false end
 local during=ChannelSafe(b,a)
 if b:IsIllusion()or b:IsInvulnerable()or b:IsMuted()or b:IsStunned()or b:IsHexed()
  or b:IsChanneling()and not during or b:IsUsingAbility()and not during
  or b:IsCastingAbility()or b:NumQueuedActions()>0
  or b:HasModifier('modifier_teleporting')and not during then return false end
 if a:IsPassive()or a:IsHidden()or not a:IsFullyCastable()or not a:IsActivated()then return false end
 return X.OrderInventory(b,a)
end

-- The real hero and independently controlled Double share the same local reaction.
function X.ConsiderBladeMail(bot,hItem,Fu,nearby)
    if not X.CanUse(bot,hItem)then return BOT_ACTION_DESIRE_NONE end
    -- The old team query returns an empty list for the querying Double itself.
    -- Keep that macro query unchanged; use its ordinary real-hero filters locally.
    local function Nearby(radius)
        local out={}
        for _,hero in pairs(bot:GetNearbyHeroes(radius,true,BOT_MODE_NONE)or{})do
            if Fu.IsValidHero(hero)and not Fu.IsMeepoClone(hero)then out[#out+1]=hero end
        end
        return out
    end
    local hNearbyEnemyHeroList=nearby or Nearby(1600)

	local nCastRange = 800
	local sCastType = 'none'
	local hEffectTarget = nil
	local sCastMotive = nil
	local nInRangeEnmyList = Nearby(nCastRange)


	if Fu.IsNotAttackProjectileIncoming( bot, 366 )
		and #nInRangeEnmyList >= 1
	then
		hEffectTarget = bot
		sCastMotive = '反弹弹道'
		return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
	end

	for _, npcEnemy in pairs( hNearbyEnemyHeroList )
	do
		if Fu.IsValidHero( npcEnemy )
			and Fu.CanCastOnNonMagicImmune( npcEnemy )
			and npcEnemy:GetAttackTarget() == bot
			and ( bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 )
				 or Fu.IsAttackProjectileIncoming( bot, 1000 )
                 or npcEnemy:HasModifier('modifier_axe_berserkers_call') )
		then
			hEffectTarget = npcEnemy
			sCastMotive = '反弹敌人伤害:'..Fu.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end
	end

	return BOT_ACTION_DESIRE_NONE

end

-- Friendly cyclone is a last-resort local save. It never starts an approach.
function X.ConsiderWindWakerSave(b,a,Fu)
 if not a or a:GetName()~='item_wind_waker'or not X.CanUse(b,a)then return BOT_ACTION_DESIRE_NONE end
 local range=Range(a,{});local enemies=List(b,1600,true,Fu);local best,score
 local policy=require(GetScriptDirectory()..'/FuncLib/systems/channel_policy')
 local function OtherReady(other,target)
  if other==b or not Hero(other)or not IsPlayerBot(other:GetPlayerID())or other:IsInvisible()
   or other:IsInvulnerable()or other:IsMuted()or other:IsStunned()or other:IsHexed()
   or other:IsChanneling()or other:IsUsingAbility()or other:IsCastingAbility()
   or other:HasModifier('modifier_teleporting')then return false end
  for slot=0,5 do local item=other:GetItemInSlot(slot)
   if item and item:GetName()=='item_wind_waker'and item:IsActivated()and item:IsFullyCastable()
    and GetUnitToUnitDistance(other,target)<=math.max(0,item:GetCastRange())then return true end
  end
  return false
 end
 for _,ally in ipairs(List(b,range,false,Fu))do
  if ally~=b and ally:CanBeSeen()and not ally:IsInvulnerable()
   and GetUnitToUnitDistance(b,ally)<=range
   and not Has(ally,{'modifier_eul_cyclone','modifier_wind_waker','modifier_dazzle_shallow_grave','modifier_abaddon_borrowed_time'})then
   local hp=HP(ally);local disabled=ally:IsStunned()or ally:IsHexed()or ally:IsRooted()
   local pressured=ally:WasRecentlyDamagedByAnyHero(1.5)or Threatened(ally,enemies,false)
   local critical=hp<=.15 and ally:WasRecentlyDamagedByAnyHero(.6)
   local casting=ally:IsUsingAbility()or ally:IsCastingAbility()or ally:IsChanneling()
   if pressured and(hp<.22 or hp<.4 and disabled)and(not casting or critical)
    and policy.AllowAllyOrder(b,'Action_UseAbilityOnEntity',a,ally)then
    local distance=GetUnitToUnitDistance(b,ally);local ahead=0
    -- A total order avoids cyclic preferences between three nearby casters.
    local bucket=math.floor(distance/32);local ownId=b:GetPlayerID()
    for _,other in ipairs(List(b,1600,false,Fu))do
     if OtherReady(other,ally)then
      local otherBucket=math.floor(GetUnitToUnitDistance(other,ally)/32);local otherId=other:GetPlayerID()
      local tiePriority=otherId<ownId or otherId==ownId and b:HasModifier('modifier_arc_warden_tempest_double')and not other:HasModifier('modifier_arc_warden_tempest_double')
      if otherBucket<bucket or otherBucket==bucket and tiePriority then ahead=ahead+1 end
     end
    end
    local preferred=ahead==0;local key=ally:GetPlayerID()..':'..ally:GetUnitName()..':'..tostring(ally:HasModifier('modifier_arc_warden_tempest_double'))
    local now=DotaTime();b._windSaveWaits=b._windSaveWaits or{}
    for id,wait in pairs(b._windSaveWaits)do if now-wait.last>.3 then b._windSaveWaits[id]=nil end end
    if preferred then b._windSaveWaits[key]=nil
    else
     local wait=b._windSaveWaits[key]or{at=now};wait.last=now;b._windSaveWaits[key]=wait
     -- Other controllers report -1 for queued actions. If a preferred caster
     -- does not actually save, bounded staggered fallback avoids waiting forever.
     preferred=now-wait.at>=.35*ahead
    end
    local value=(1-hp)*100+(disabled and 30 or 0)
    if preferred and(not score or value>score)then best=ally;score=value end
   end
  end
 end
 if best then return Decision(best,'unit','last-resort friendly cyclone within native range')end
 return BOT_ACTION_DESIRE_NONE
end

function X.ChannelAction(b,action,a)
 return a and not a:IsNull() and action==channelActions[a:GetName()] and ChannelSafe(b,a)and X.CanUse(b,a)
end

function X.Consider(b,a,c,Fu)
 if not X.CanUse(b,a)then return BOT_ACTION_DESIRE_NONE end
 local n=ItemName(a);local es=List(b,1600,true,Fu)
 if n=='item_red_ledger'then
  -- Reroll only between engagements. The native item owns the actual list and
  -- bounty payout; this never changes any attack target or macro destination.
  if b:IsInvisible()or #es>0 or Fu.IsRetreating(b)or Fu.IsGoingOnSomeone(b)and Hero(c.target)
   or Fu.IsPushing(b)or Fu.IsDefending(b)or b:WasRecentlyDamagedByAnyHero(12)
   or GameTime()-b:GetLastAttackTime()<12 or DotaTime()<(b._ohaAbilityOrderAt or -999)+5 then return BOT_ACTION_DESIRE_NONE end
  local target=b:GetAttackTarget();if V(target)then return BOT_ACTION_DESIRE_NONE end
  return Decision(nil,'none','refresh native bounty list safely between existing tasks')
 elseif n=='item_ancient_janggo'or n=='item_boots_of_bearing'then
  -- Native castability decides charge availability: current Drums is a ready,
  -- repeatable active even when GetCurrentCharges() reports zero.
  local radius=a:GetSpecialValueInt('radius');if radius<=0 or b:IsInvisible()then return BOT_ACTION_DESIRE_NONE end
  local duplicate={'modifier_item_ancient_janggo_active','modifier_item_boots_of_bearing_active'}
  local retreat=c.retreating;if retreat==nil then retreat=Fu.IsRetreating(b)end
  local exiting=require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)
  local function Available(u)
   return not u:IsInvulnerable()and not u:IsInvisible()and not Has(u,duplicate)
    and GetUnitToUnitDistance(b,u)<=radius
  end
  local function Attacking(u,t)
   if not V(t)or t:GetTeam()==b:GetTeam()or not t:CanBeSeen()or t:IsInvulnerable()or t:IsAttackImmune()
    or u:IsDisarmed()or u:IsChanneling()then return false end
   return(t:IsBuilding()or Hero(t)and not Fu.IsSuspiciousIllusion(t))
    and GetUnitToUnitDistance(u,t)<=u:GetAttackRange()+100
  end
  for _,u in ipairs(List(b,math.min(1600,radius),false,Fu))do
   if Available(u)then
    local leaving=Fu.IsRetreating(u);if u==b then leaving=retreat end
    if leaving and not u:IsRooted()and not u:IsChanneling()and #es>0
     and(u:WasRecentlyDamagedByAnyHero(3)or Threatened(u,es,false))then
     return Decision(nil,'none','team speed for an existing threatened retreat')
    end
    if not leaving and not exiting and Attacking(u,u:GetAttackTarget())then
     return Decision(nil,'none','team attack speed for an existing hero or building attack')
    end
    if u==b and not leaving and not exiting and not b:IsRooted()and AttackMode(b,c,Fu)
     and Hero(c.target)and c.target:GetTeam()~=b:GetTeam()and c.target:CanBeSeen()
     and not c.target:IsInvulnerable()and not Fu.IsSuspiciousIllusion(c.target)
     and GetUnitToUnitDistance(b,c.target)<=math.min(680,radius)then
     return Decision(nil,'none','team speed for the original nearby engagement target')
    end
   end
  end
 elseif n=='item_kobold_cup'then
  -- The native cup buff is confirmed on both caster and nearby allies. Only
  -- accelerate an existing local fight/escape; never create a movement task.
  local radius=a:GetSpecialValueInt('buff_radius');if radius<=0 then return BOT_ACTION_DESIRE_NONE end
  local duplicate={'modifier_item_kobold_cup','modifier_item_ancient_janggo_active','modifier_item_boots_of_bearing_active','modifier_rune_haste'}
  local function Mobile(u)
   return not u:IsRooted()and not u:IsStunned()and not u:IsHexed()and not u:IsChanneling()
    and not u:IsInvisible()and not u:HasModifier('modifier_bloodseeker_rupture')and not Has(u,duplicate)
    and u:GetCurrentMovementSpeed()<550
  end
  if not Mobile(b)then return BOT_ACTION_DESIRE_NONE end
  local function Chase(u,t)
   return Hero(t)and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and not t:IsInvulnerable()
    and not Fu.IsSuspiciousIllusion(t)and GetUnitToUnitDistance(u,t)<=1200
    and GetUnitToUnitDistance(u,t)>u:GetAttackRange()+40
  end
  local retreat=c.retreating;if retreat==nil then retreat=Fu.IsRetreating(b)end
  if retreat and(b:WasRecentlyDamagedByAnyHero(3)or Threatened(b,es,false))and #es>0 then
   return Decision(nil,'none','cup speed for an existing threatened retreat')
  end
  local exiting=require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)
  if not retreat and not exiting and AttackMode(b,c,Fu)and Chase(b,c.target)then
   return Decision(nil,'none','cup speed to close an existing visible real target')
  end
  for _,u in ipairs(List(b,math.min(1600,radius),false,Fu))do
   if u~=b and Mobile(u)and GetUnitToUnitDistance(b,u)<=radius then
    if Fu.IsRetreating(u)and(u:WasRecentlyDamagedByAnyHero(3)or Threatened(u,es,false))and #es>0
     or not retreat and not exiting and not Fu.IsRetreating(u)and Chase(u,u:GetAttackTarget())then
     return Decision(nil,'none','cup speed supports an already fighting or escaping nearby ally')
    end
   end
  end
 elseif n=='item_lotus_orb'then
  local best,score;local dispel=require(GetScriptDirectory()..'/FuncLib/systems/dispel')
  for _,u in ipairs(List(b,Range(a,c),false,Fu))do
   if not u:IsInvulnerable()and not u:HasModifier('modifier_item_lotus_orb_active')
    and GetUnitToUnitDistance(b,u)<=Range(a,c)then
    local value=dispel.AnalyzeDebuffs(u).basicScore or 0
    if not u:HasModifier('modifier_antimage_spell_shield')and
     (Fu.IsUnitTargetProjectileIncoming and Fu.IsUnitTargetProjectileIncoming(u,800)
      or Fu.IsWillBeCastUnitTargetSpell and Fu.IsWillBeCastUnitTargetSpell(u,1200))then value=math.max(value,8)end
    if value>=5 and(not score or value>score)then best,score=u,value end
   end
  end
  if best then return Decision(best,'unit','legal basic dispel or observed reflectable threat within actual range')end
 elseif n=='item_glimmer_cape'then
  local best,score;for _,u in ipairs(List(b,Range(a,c),false,Fu))do
   if not u:IsInvulnerable()and not Has(u,glimmer)and GetUnitToUnitDistance(b,u)<=Range(a,c)
    and(u:WasRecentlyDamagedByAnyHero(2)or Threatened(u,es,false))then
    local h=HP(u);local disabled=u:IsStunned()or u:IsRooted()or u:IsHexed()
    local channel=require(GetScriptDirectory()..'/FuncLib/systems/channel_policy').ThreatenedChannel(u,es,Fu)
    if h<.6 or disabled or Fu.IsRetreating(u)or channel then
     local value=(1-h)*100+(channel and 45 or 0)+(disabled and 30 or 0)+(Fu.IsRetreating(u)and 15 or 0)
     if not score or value>score then best=u;score=value end
    end
   end
  end
  if best then return Decision(best,'unit','protect threatened ally, barrier remains useful under detection')end
 elseif n=='item_solar_crest'or n=='item_pavise'then
  local best,score;for _,u in ipairs(List(b,Range(a,c),false,Fu))do
   if not u:IsInvulnerable()and not Has(u,crest)and GetUnitToUnitDistance(b,u)<=Range(a,c)then
    local attacked=Threatened(u,es,true);local target=u:GetAttackTarget()
    local offensive=V(target)and(target:IsHero()and not Fu.IsSuspiciousIllusion(target)or target:IsBuilding())
     and GetUnitToUnitDistance(u,target)<=u:GetAttackRange()+100
    if attacked or n=='item_solar_crest'and offensive then
     local value=(attacked and 60+(1-HP(u))*50 or 0)+(offensive and math.min(60,u:GetAttackDamage()/5)or 0)
     if u==b then value=value*.7 end
     if not score or value>score then best=u;score=value end
    end
   end
  end
  if best then return Decision(best,'unit','physical protection or an ally already attacking')end
 elseif n=='item_pipe'or n=='item_crimson_guard'then
  local physical=n=='item_crimson_guard';local r=a:GetSpecialValueInt(physical and'bonus_aoe_radius'or'barrier_radius');if r<=0 then return BOT_ACTION_DESIRE_NONE end
  local need,urgent=0,false
  for _,u in ipairs(List(b,r,false,Fu))do
   if not u:IsInvulnerable()and not Has(u,physical and crimson or pipe)and GetUnitToUnitDistance(b,u)<=r then
    local threatened=Threatened(u,es,physical)
    if physical then for _,tower in ipairs(u:GetNearbyTowers(900,true)or{})do if tower:GetAttackTarget()==u then threatened=true end end end
    if threatened or not physical and u:WasRecentlyDamagedByAnyHero(1.5)then
     need=need+1;if HP(u)<.65 then urgent=true end
    end
   end
  end
  if need>=2 or need>=1 and urgent then return Decision(nil,'none',physical and'block actual physical focus'or'barrier before or during incoming spell pressure')end
 elseif n=='item_nullifier'then
  local best,score;local candidates={};if c.target then candidates[1]=c.target end
  for _,e in ipairs(es)do candidates[#candidates+1]=e end
  for _,t in ipairs(candidates)do
   if CanEnemy(b,t,Fu,Range(a,c),a)and not t:HasModifier('modifier_item_nullifier_mute')then
    local attacking=b:GetAttackTarget()==t or AttackMode(b,c,Fu)and c.target==t
    local active=Has(t,purge);local escape=false
    for _,name in ipairs({'item_ghost','item_ethereal_blade','item_glimmer_cape','item_cyclone','item_wind_waker'})do if t:FindItemSlot(name)>=0 then escape=true end end
    if active or attacking and escape then
     local value=(active and 100 or 0)+(attacking and 25 or 0)+(1-HP(t))*20
     if not score or value>score then best=t;score=value end
    end
   end
  end
  if best then return Decision(best,'unit','remove or prevent a visible target escape buff')end
 end
 return BOT_ACTION_DESIRE_NONE
end

local function Remaining(u)
 return require(GetScriptDirectory()..'/FuncLib/systems/control_chain').Remaining(u)
end
local function AirborneRemaining(u)
 local remaining=0
 for _,name in ipairs({'modifier_invoker_tornado','modifier_eul_cyclone','modifier_wind_waker'})do
  local i=u:GetModifierByName(name);if i and i>=0 then remaining=math.max(remaining,u:GetModifierRemainingDuration(i))end
 end
 return remaining
end
local function CastDisabledRemaining(u)
 if u:IsStunned()or u:IsHexed()then return math.max(Remaining(u),AirborneRemaining(u))end
 return AirborneRemaining(u)
end
local function CastingSafe(b,es,duration)
 if b:WasRecentlyDamagedByAnyHero(1.5)then return false end
 for _,e in ipairs(es)do
  if GetUnitToUnitDistance(b,e)<1200 and CastDisabledRemaining(e)<duration+.15 then return false end
 end
 for _,t in ipairs(b:GetNearbyTowers(900,true)or{})do if t:GetAttackTarget()==b then return false end end
 return true
end
local previousConsider=X.Consider
function X.Consider(b,a,c,Fu)
 local n=ItemName(a)
 if n~='item_meteor_hammer'and n~='item_disperser'and n~='item_soul_ring'and n~='item_harpoon'and n~='item_phase_boots'and n~='item_diffusal_blade'and n~='item_helm_of_the_dominator'and n~='item_helm_of_the_overlord'then return previousConsider(b,a,c,Fu)end
 if not X.CanUse(b,a)then return BOT_ACTION_DESIRE_NONE end
 local es=List(b,1600,true,Fu);local r=Range(a,c)
 if n=='item_disperser'then
  local dispel=require(GetScriptDirectory()..'/FuncLib/systems/dispel');local best,score
  for _,u in ipairs(List(b,r,false,Fu))do
   if not u:IsInvulnerable()and GetUnitToUnitDistance(b,u)<=r then
    local need=dispel.AnalyzeDebuffs(u).basicScore or 0
    local danger=u:WasRecentlyDamagedByAnyHero(2)or Threatened(u,es,false)
    if need>=4 or danger and Fu.IsRetreating(u)and not u:HasModifier('modifier_disperser_movespeed_buff')then
     local value=need*10+(danger and(1-HP(u))*30 or 0)
     if not score or value>score then best=u;score=value end
    end
   end
  end
  if best then return Decision(best,'unit','legal basic dispel or help retreat')end
  local t=c.target
  if CanEnemy(b,t,Fu,r,a)and AttackMode(b,c,Fu)and not Fu.IsDisabled(t)
   and(t:GetCurrentMovementSpeed()>b:GetCurrentMovementSpeed()or GetUnitToUnitDistance(b,t)>b:GetAttackRange()+80)then
   return Decision(t,'unit','slow the current reachable escaping target')
  end
 elseif n=='item_phase_boots'then
  local target=c.target;local retreat=c.retreating
  if retreat==nil then retreat=Fu.IsRetreating(b)end
  if #es>0 and(retreat or AttackMode(b,c,Fu)and CanEnemy(b,target,Fu,900,a)and GetUnitToUnitDistance(b,target)>b:GetAttackRange()+50)then
   return Decision(nil,'none','short movement boost for current chase or retreat')
  end
 elseif n=='item_diffusal_blade'then
  local target=c.target
  if AttackMode(b,c,Fu)and CanEnemy(b,target,Fu,r,a)and not Fu.IsDisabled(target)
   and GetUnitToUnitDistance(b,target)>math.min(b:GetAttackRange()+60,r*.75)then
   return Decision(target,'unit','slow only the current reachable chase target')
  end
 elseif n=='item_helm_of_the_dominator'or n=='item_helm_of_the_overlord'then
  local target=require(GetScriptDirectory()..'/FuncLib/systems/dominate_policy').Select(b,a,Fu)
  if target then return Decision(target,'unit','nearby owned-army recruitment with actual cap')end
 elseif n=='item_harpoon'then
  local t=c.target
  if not b:IsRooted()and not b:HasModifier('modifier_bloodseeker_rupture')and AttackMode(b,c,Fu)
   and CanEnemy(b,t,Fu,r,a)and Fu.CanCastOnTargetAdvanced(t)
   and GetUnitToUnitDistance(b,t)>b:GetAttackRange()+80
   and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then
   local p=b:GetLocation();local q=t:GetLocation();local f=a:GetSpecialValueInt('pull_distance_pct')/100
   if f>0 and require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').SafeForcedLanding(b,Vector(p.x+(q.x-p.x)*f,p.y+(q.y-p.y)*f,p.z))
    and require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,Vector(p.x+(q.x-p.x)*f,p.y+(q.y-p.y)*f,p.z))then
    return Decision(t,'unit','close only the existing legal safe engagement')
   end
  end
 elseif n=='item_soul_ring'then
  if b:IsSilenced()or b:GetHealth()<170+b:GetMaxHealth()*.45 then return BOT_ACTION_DESIRE_NONE end
  local mode=b.GetActiveMode and b:GetActiveMode()or BOT_MODE_NONE
  if mode~=BOT_MODE_FARM and mode~=BOT_MODE_LANING and not AttackMode(b,c,Fu)then return BOT_ACTION_DESIRE_NONE end
  for i=0,23 do local spell=b:GetAbilityInSlot(i)
   if spell and not spell:IsNull()and not spell:IsPassive()and not spell:IsHidden()and spell:IsTrained()
    and spell:GetCooldownTimeRemaining()==0 and spell:GetManaCost()>b:GetMana()
    and spell:GetManaCost()<=b:GetMana()+a:GetSpecialValueInt('mana_gain')then
    return Decision(nil,'none','bridge an actual ready spell mana deficit')
   end
  end
 elseif n=='item_meteor_hammer'then
  local channel=a:GetChannelTime();local impact=channel+a:GetCastPoint()+a:GetSpecialValueFloat('land_time')
  if channel<=0 or not CastingSafe(b,es,channel)then return BOT_ACTION_DESIRE_NONE end
  if b:HasModifier('modifier_arc_warden_tempest_double')and b:GetRemainingLifespan()<impact+.2 then return BOT_ACTION_DESIRE_NONE end
  local t=c.target
  if Hero(t)and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and not Fu.IsSuspiciousIllusion(t)
   and not t:IsMagicImmune()and GetUnitToUnitDistance(b,t)<=r then
   local remaining=Remaining(t);local air=AirborneRemaining(t)
   local landing=air>0 and air>=impact-.2 and air<=impact+.3
   if remaining>=impact+.15 and not t:IsInvulnerable()or landing then
    return Decision(t:GetLocation(),'ground','follow verified long control with a safe channel')
   end
  end
  local building=b:GetAttackTarget()
  if V(building)and building:IsBuilding()and building:GetTeam()~=b:GetTeam()and building:CanBeSeen()
   and not building:IsInvulnerable()and not building:IsAttackImmune()and GetUnitToUnitDistance(b,building)<=r
   and not building:HasModifier('modifier_backdoor_protection_active')and #es==0 then
   for _,creep in ipairs(b:GetNearbyLaneCreeps(1600,false)or{})do
    if V(creep)and GetUnitToUnitDistance(creep,building)<900 then return Decision(building:GetLocation(),'ground','channel on the building already being attacked with its wave')end
   end
  end
 end
 return BOT_ACTION_DESIRE_NONE
end

local baseConsider=X.Consider
local soulDamage={'modifier_item_urn_damage','modifier_item_spirit_vessel_damage','modifier_item_essence_distiller_damage'}
local soulHeal={'modifier_item_urn_heal','modifier_item_spirit_vessel_heal','modifier_item_essence_distiller_heal'}
local function RealHealth(u)
 local hp=u.OriginalGetHealth and u:OriginalGetHealth()or u:GetHealth()
 local max=u.OriginalGetMaxHealth and u:OriginalGetMaxHealth()or u:GetMaxHealth()
 return hp,max
end
function X.Consider(b,a,c,Fu)
 if not a or a:IsNull()then return BOT_ACTION_DESIRE_NONE end
 local name=ItemName(a)
 if name~='item_urn_of_shadows'and name~='item_spirit_vessel'and name~='item_essence_distiller'and name~='item_holy_locket'then return baseConsider(b,a,c,Fu)end
 if not X.CanUse(b,a)or a:GetCurrentCharges()<=0 then return BOT_ACTION_DESIRE_NONE end
 local r=Range(a,c);local es=List(b,1600,true,Fu)
 if name=='item_holy_locket'then
  local best,score;local heal=a:GetCurrentCharges()*a:GetSpecialValueInt('health_restore_per_charge')
  if heal<=0 then return BOT_ACTION_DESIRE_NONE end
  for _,u in ipairs(List(b,r,false,Fu))do
   local hp,max=RealHealth(u);local need=max-hp
   if Hero(u)and not u:IsInvulnerable()and GetUnitToUnitDistance(b,u)<=r and not u:HasModifier('modifier_ice_blast')then
    local danger=u:WasRecentlyDamagedByAnyHero(2)or Threatened(u,es,false)
    if need>=heal*.75 and(need>=250 or danger and hp/max<.45)
     and(danger or a:GetCurrentCharges()>=15)then
     local value=(1-hp/max)*100+(danger and 50 or 0)
     if not score or value>score then best=u;score=value end
    end
   end
  end
  if best then return Decision(best,'unit','charged direct heal on a reachable ally with real missing health')end
  return BOT_ACTION_DESIRE_NONE
 end
 local t=c.target
 if AttackMode(b,c,Fu)and CanEnemy(b,t,Fu,r,a)and not Has(t,soulDamage)
  and not t:HasModifier('modifier_arc_warden_tempest_double')
  and(HP(t)<.95 or t:HasModifier('modifier_invoker_cold_snap_freeze')or GetUnitToUnitDistance(b,t)<=700)then
  return Decision(t,'unit','charged soul effect on current legal in-range enemy')
 end
 -- A visible current combat target can be reached by the native ground latch
 -- without moving the hero. Never turn last-seen/hidden targets into coordinates.
 if name=='item_essence_distiller'and AttackMode(b,c,Fu)and not Fu.IsRetreating(b)
  and not c.retreating and not b:IsInvisible()
  and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then
  local latch=a:GetSpecialValueInt('latch_range')
  if r>25 and latch>100 and CanEnemy(b,t,Fu,r+latch-100,a)
   and GetUnitToUnitDistance(b,t)>r and not Has(t,soulDamage)
   and not t:HasModifier('modifier_arc_warden_tempest_double')
   and(HP(t)<.95 or t:HasModifier('modifier_invoker_cold_snap_freeze'))then
   local origin,goal=b:GetLocation(),t:GetLocation();local dx,dy=goal.x-origin.x,goal.y-origin.y
   local distance=math.sqrt(dx*dx+dy*dy);local reach=r-25
   if distance>reach and distance-reach<=latch-100 then
    local point=Vector(origin.x+dx*reach/distance,origin.y+dy*reach/distance,goal.z)
    if IsLocationPassable(point)then
     -- Allied public item state is reliable across Bot scopes; another bot's
     -- private target/mode is not a transaction receipt. Give a nearer ready
     -- holder a short opportunity, then fall back if no cast was observed.
     local chosen=true;local myDistance=GetUnitToUnitDistance(b,t);local now=DotaTime()
     local peers=b._essenceGroundPeers or{};b._essenceGroundPeers=peers
     for _,u in ipairs(List(b,1600,false,Fu))do
      if u~=b then for slot=0,5 do local other=u:GetItemInSlot(slot)
       if other and not other:IsNull()and other:GetName()==name and other:IsActivated()then
        local key=u:GetPlayerID()..':'..u:GetUnitName()..':'..tostring(u:HasModifier('modifier_arc_warden_tempest_double'))
        local cd,charges=other:GetCooldownTimeRemaining(),other:GetCurrentCharges();local seen=peers[key]
        if not seen or now-seen.at>1 or seen.target~=t:GetPlayerID()then
         seen={target=t:GetPlayerID(),cd=cd,charges=charges,at=now}
         if cd>0 then seen.pendingUntil=now+.35 end;peers[key]=seen
        elseif cd>seen.cd+.1 or charges<seen.charges then seen.pendingUntil=now+.65 end
        seen.cd=cd;seen.charges=charges;seen.at=now
        local active=u.GetCurrentActiveAbility and u:GetCurrentActiveAbility()
        if active and not active:IsNull()and active:GetName()==name and(u:IsUsingAbility()or u:IsCastingAbility())then seen.pendingUntil=now+.65 end
        if not active and(u:IsUsingAbility()or u:IsCastingAbility())then
         seen.unknownBusyAt=seen.unknownBusyAt or now
         if now-seen.unknownBusyAt<.25 then seen.pendingUntil=math.max(seen.pendingUntil or -999,now+.2)end
        else seen.unknownBusyAt=nil end
        if now<(seen.pendingUntil or -999)then chosen=false end
        if charges>0 and other:IsFullyCastable()and not u:IsInvulnerable()and not u:IsChanneling()
         and not u:IsUsingAbility()and not u:IsCastingAbility()and not u:IsMuted()
         and not u:IsStunned()and not u:IsHexed()and not u:IsInvisible()and not Fu.IsRetreating(u)then
         local d=GetUnitToUnitDistance(u,t);local otherLatch=other:GetSpecialValueInt('latch_range');local rr=other:GetCastRange()
         local eligible=d<=rr
         if not eligible and rr>25 and otherLatch>100 then
          local here=u:GetLocation();local x,y=goal.x-here.x,goal.y-here.y;local length=math.sqrt(x*x+y*y)
          if length>rr-25 and length-(rr-25)<=otherLatch-100 then
           eligible=IsLocationPassable(Vector(here.x+x*(rr-25)/length,here.y+y*(rr-25)/length,goal.z))
          end
         end
         if eligible and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(u)
          and(d<myDistance-25 or math.abs(d-myDistance)<=25 and u:GetPlayerID()<=b:GetPlayerID())then
          seen.waitAt=seen.waitAt or now;if now-seen.waitAt<.45 then chosen=false end
         end
        end
       end
      end end
     end
     if chosen then return Decision(point,'ground','native ground latch reaches the existing visible injured combat target')end
    end
   end
  end
 end
 local best,score
 if #es==0 then for _,u in ipairs(List(b,r,false,Fu))do
  local hp,max=RealHealth(u)
  if Hero(u)and not u:IsInvulnerable()and GetUnitToUnitDistance(b,u)<=r and not Has(u,soulHeal)
   and not u:HasModifier('modifier_fountain_aura')and not u:HasModifier('modifier_ice_blast')
   and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:WasRecentlyDamagedByAnyHero(3.2)
   and max-hp>=350 then
   local value=(1-hp/max)*100+(max-hp)*.01
   if not score or value>score then best=u;score=value end
  end
 end end
 if best then return Decision(best,'unit','out-of-combat soul healing without walking out of current task')end
 return BOT_ACTION_DESIRE_NONE
end

-- R11 force and sustain decisions: bounded actions for the task already in progress.
local function Dist(p,q)local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
local function FacingPoint(u,length)
 local p=u:GetLocation();local angle=u:GetFacing()*math.pi/180
 return Vector(p.x+math.cos(angle)*length,p.y+math.sin(angle)*length,p.z)
end
local noForce={'modifier_bloodseeker_rupture','modifier_faceless_void_chronosphere_freeze','modifier_enigma_black_hole_pull','modifier_legion_commander_duel','modifier_batrider_flaming_lasso'}
local function Movable(u)
 return V(u)and not u:IsIllusion()and not u:IsInvulnerable()and not u:IsChanneling()
  and not u:IsUsingAbility()and not u:IsCastingAbility()and not Has(u,noForce)
end
local function ForceSafe(b,u,p)
 -- Force crosses terrain; only the landing must be passable, while the full
 -- displacement must avoid a newly entered fountain or an observable danger zone.
 if not require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').SafeForcedLanding(u,p)then return false end
 local here=u:GetLocation();local fountain=require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety')
 local safety=require(GetScriptDirectory()..'/FuncLib/systems/spell_safety')
 local already=fountain.Forbidden(b,here)
 for _,f in ipairs({.25,.5,.75,1})do
  local q=Vector(here.x+(p.x-here.x)*f,here.y+(p.y-here.y)*f,here.z)
  if not already and fountain.Forbidden(b,q)or not safety.SafePoint(b,q)then return false end
 end
 if already and Dist(p,fountain.Location(b))<=Dist(here,fountain.Location(b))+150 then return false end
 return true
end
local function Clearance(p,es)
 local d=99999;for _,e in ipairs(es)do d=math.min(d,Dist(p,e:GetLocation()))end;return d
end
-- Shared safety check for hero-specific and emergency item paths as well.
function X.ForcedDisplacementAllowed(b,a,u,Fu,bonus)
 if not X.CanUse(b,a)or not V(u)then return false end
 local n=ItemName(a);if n~='item_force_staff'and n~='item_hurricane_pike'then return true end
 if u:GetTeam()==b:GetTeam()then
  local length=a:GetSpecialValueInt('push_length')
  return length>0 and Movable(u)and GetUnitToUnitDistance(b,u)<=a:GetCastRange()+(bonus or 0)
   and ForceSafe(b,u,FacingPoint(u,length))
 end
 if n~='item_hurricane_pike'then return false end
 local cast=a:GetSpecialValueInt('cast_range_enemy')+(bonus or 0)
 local length=a:GetSpecialValueInt('enemy_length')
 if not Movable(b)or length<=0 or not CanEnemy(b,u,Fu,cast,a)then return false end
 local here,q=b:GetLocation(),u:GetLocation();local d=math.max(1,Dist(here,q))
 return ForceSafe(b,b,Vector(here.x+(here.x-q.x)*length/d,here.y+(here.y-q.y)*length/d,here.z))
end

local damageProfiles
local function SpellOpportunity(b,e)
 for slot=0,23 do
  local a=b:GetAbilityInSlot(slot)
  if a and not a:IsNull()and not damageProfiles then damageProfiles=require(GetScriptDirectory()..'/FuncLib/data/spell_damage_opportunities')end
  local p=a and not a:IsNull()and damageProfiles[a:GetName()]
  if p and not a:IsHidden()and not a:IsPassive()and a:IsFullyCastable()and a:IsActivated()then
   local damage=p.raw and a:GetAbilityDamage()or 0
   for _,key in ipairs(p.keys)do damage=math.max(damage,a:GetSpecialValueFloat(key))end
   local reach=math.max(a:GetCastRange(),a:GetAOERadius())
   if damage>=100 and reach>0 and GetUnitToUnitDistance(b,e)<=math.min(900,reach)then return true end
  end
 end
 return false
end
local moreConsider=X.Consider
function X.Consider(b,a,c,Fu)
 if not a or a:IsNull()then return BOT_ACTION_DESIRE_NONE end
 local n=ItemName(a)
 if n~='item_force_staff'and n~='item_hurricane_pike'and n~='item_satanic'and n~='item_bloodstone'then return moreConsider(b,a,c,Fu)end
 if not X.CanUse(b,a)then return BOT_ACTION_DESIRE_NONE end
 local es=List(b,1600,true,Fu)
 if n=='item_force_staff'or n=='item_hurricane_pike'then
  local length=a:GetSpecialValueInt('push_length');if length<=0 then return BOT_ACTION_DESIRE_NONE end
  local best,score
  for _,u in ipairs(List(b,Range(a,c),false,Fu))do
   if Movable(u)and GetUnitToUnitDistance(b,u)<=Range(a,c)then
    local sprout=u._sproutEscape
    local trapped=u:HasModifier('modifier_furion_sprout_damage')or sprout and DotaTime()<sprout.deadline and sprout.ring
    local controlled=u:IsRooted()or u:IsStunned()or u:IsHexed()
    local danger=Threatened(u,es,false)or u:WasRecentlyDamagedByAnyHero(2)
     or controlled and Clearance(u:GetLocation(),es)<650
    local retreat=(u==b and c.retreating)or Fu.IsRetreating(u)
    if trapped or danger and(retreat or HP(u)<.5 or u:IsRooted())then
     local p=FacingPoint(u,length)
     if ForceSafe(b,u,p)and(#es==0 and trapped or Clearance(p,es)>Clearance(u:GetLocation(),es)+180)then
      local value=(trapped and 40 or 0)+(1-HP(u))*100+(danger and 50 or 0)
      if not score or value>score then best=u;score=value end
     end
    end
   end
  end
  if best then return Decision(best,'unit','safe facing displacement away from current danger')end
  if n=='item_hurricane_pike'and Movable(b)then
   local enemyRange=a:GetSpecialValueInt('cast_range_enemy')+(c.castBonus or 0)
   local distance=a:GetSpecialValueInt('enemy_length')
   for _,e in ipairs(es)do
    if distance>0 and enemyRange>0 and CanEnemy(b,e,Fu,enemyRange,a)and e:GetAttackTarget()==b
     and((c.retreating==nil and Fu.IsRetreating(b)or c.retreating)or HP(b)<.6)then
     local here,q=b:GetLocation(),e:GetLocation();local d=math.max(1,Dist(here,q))
     local p=Vector(here.x+(here.x-q.x)*distance/d,here.y+(here.y-q.y)*distance/d,here.z)
     if ForceSafe(b,b,p)then return Decision(e,'unit','separate from the actual close aggressor')end
    end
   end
  end
  -- Never shove another hero into a fight. A self chase boost is allowed only
  -- for the already selected target and a materially closer, safe endpoint.
  local t=c.target
  if Movable(b)and AttackMode(b,c,Fu)and CanEnemy(b,t,Fu,1600,a)
   and GetUnitToUnitDistance(b,t)>math.max(450,b:GetAttackRange()+120)
   and not require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then
   local p=FacingPoint(b,length)
   if Dist(p,t:GetLocation())<GetUnitToUnitDistance(b,t)-220 and ForceSafe(b,b,p)then
    local others={};for _,e in ipairs(es)do if e~=t then others[#others+1]=e end end
    if Clearance(p,others)>=math.min(700,Clearance(b:GetLocation(),others))then
     return Decision(b,'unit','safe self movement toward the current reachable target')
    end
   end
  end
 elseif n=='item_satanic'then
  if b:HasModifier('modifier_item_satanic_unholy')then return BOT_ACTION_DESIRE_NONE end
  local debuff=require(GetScriptDirectory()..'/FuncLib/systems/dispel').AnalyzeDebuffs(b)
  if(debuff.basicScore or 0)>=4 and(#es>0 or b:WasRecentlyDamagedByAnyHero(2))then
   return Decision(nil,'none','use the basic dispel while legally able to act')
  end
  local hp,max=RealHealth(b);local t=b:GetAttackTarget()
  if hp/max<.65 and max-hp>=250 and V(t)and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()
   and not t:IsBuilding()and not t:IsInvulnerable()and not t:IsAttackImmune()
   and not b:IsDisarmed()and not b:HasModifier('modifier_ice_blast')
   and GetUnitToUnitDistance(b,t)<=b:GetAttackRange()+75 then
   return Decision(nil,'none','recover health through attacks that can actually connect')
  end
 elseif n=='item_bloodstone'then
  local hp,max=RealHealth(b)
  if max-hp<250 or b:HasModifier('modifier_ice_blast')or b:HasModifier('modifier_item_bloodstone_active')then return BOT_ACTION_DESIRE_NONE end
  -- Silence does not mute items. Estimate only nearby enemies already available
  -- to the current fight; never create a travel or engagement order for healing.
  for _,e in ipairs(es)do
   if GetUnitToUnitDistance(b,e)<=900 and not e:IsInvulnerable()
    and(AttackMode(b,c,Fu)or b:WasRecentlyDamagedByAnyHero(1.5))
    and(b:GetEstimatedDamageToTarget(true,e,2,DAMAGE_TYPE_MAGICAL)
     +b:GetEstimatedDamageToTarget(true,e,2,DAMAGE_TYPE_PURE)>=100 or not b:IsSilenced()and SpellOpportunity(b,e))then
    return Decision(nil,'none','spell lifesteal with missing health and a nearby spell-damage opportunity')
   end
  end
 end
 return BOT_ACTION_DESIRE_NONE
end

local channelInvisibility={item_invis_sword=true,item_silver_edge=true,item_trickster_cloak=true,item_shadow_amulet=true}
local reveals={'modifier_item_dustofappearance','modifier_slardar_amplify_damage','modifier_bounty_hunter_track',
 'modifier_item_gem_of_true_sight','modifier_item_glimmer_cape_fade','modifier_item_shadow_amulet_fade'}
local function ConsiderDuringChannel(b,a,Fu)
 local n=ItemName(a)
 if n=='item_glimmer_cape' or n=='item_ancient_janggo' or n=='item_boots_of_bearing' then
  return X.Consider(b,a,{retreating=false,engaging=false},Fu)
 end
 local es=List(b,1200,true,Fu)
 if n=='item_blade_mail' then
  return X.ConsiderBladeMail(b,a,Fu,es)
 end
 if channelInvisibility[n] then
  if HP(b)<=.65 and not b:IsInvisible() and not Has(b,reveals)
   and #es>0 and Threatened(b,es,true) then
   if n=='item_shadow_amulet' then return Decision(b,'unit','hide a threatened stationary channeler') end
   return Decision(nil,'none','protect a threatened stationary channeler')
  end
 elseif n=='item_shivas_guard' or n=='item_veil_of_discord' then
  local profile=require(GetScriptDirectory()..'/FuncLib/systems/channel_policy').Active(b)
  local radius=a:GetSpecialValueInt(n=='item_shivas_guard' and 'blast_radius' or 'radius')
  if radius<=0 then radius=800 end
  if profile and (profile.area or profile.mods or profile.selfRadius) and Threatened(b,es,false) then
   local count=0
   for _,e in ipairs(es)do
    if not e:IsInvulnerable() and GetUnitToUnitDistance(b,e)<=radius-70 then count=count+1 end
   end
   if count>=2 then return Decision(nil,'none','debuff nearby enemies threatening the active area channel') end
  end
 end
 return BOT_ACTION_DESIRE_NONE
end

function X.TryDuringChannel(b,Fu)
 if not Hero(b) or not b:IsChanneling()then return false end
 local before=b._ohaAcceptedAbilityOrderSerial or 0
 for _,slot in ipairs({0,1,2,3,4,5,16})do
  local a=b:GetItemInSlot(slot)
  if a and ChannelSafe(b,a) and X.CanUse(b,a) then
   local desire,target,kind=ConsiderDuringChannel(b,a,Fu)
   if desire>0 then
    if kind=='unit' then b:Action_UseAbilityOnEntity(a,target) else b:Action_UseAbility(a) end
    if (b._ohaAcceptedAbilityOrderSerial or 0)>before then return true end
   end
  end
 end
 return false
end

local Legacy742Consider=X.Consider
local GreaterHorn=require(GetScriptDirectory()..'/FuncLib/systems/greater_horn')
function X.Consider(b,a,c,Fu)
 local name=a:GetName()
 if name=='item_brick'then
  if not X.CanUse(b,a)then return BOT_ACTION_DESIRE_NONE end
  c=c or{};local t=c.target;local range=a:GetCastRange()
  if CanEnemy(b,t,Fu,range,a)and(AttackMode(b,c,Fu)or b:WasRecentlyDamagedByAnyHero(1.5))then
   return Decision(t,'unit','physical impact and barrier removal against current legal combat target')
  end
  return BOT_ACTION_DESIRE_NONE
 end
 if name~='item_berserkers_sabatons'and name~='item_horn_of_battle_greater'then return Legacy742Consider(b,a,c,Fu)end
 if not X.CanUse(b,a)then return BOT_ACTION_DESIRE_NONE end
 if name=='item_berserkers_sabatons'then
  local target=b:GetAttackTarget();local fighting=V(target)and target:GetTeam()~=b:GetTeam()and not target:IsInvulnerable()and not target:IsAttackImmune()
   and GetUnitToUnitDistance(b,target)<=b:GetAttackRange()+250 and not b:IsDisarmed()
  local danger=b:WasRecentlyDamagedByAnyHero(2)and Fu.IsRetreating(b)
  if not a:GetToggleState()and(fighting or danger and HP(b)>.3)then return Decision(nil,'none','Mordiggian Oath for current combat or threatened escape')end
  if a:GetToggleState()and not fighting and not danger and not b:WasRecentlyDamagedByAnyHero(5)
   and not b:WasRecentlyDamagedByCreep(3)and #(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})==0 then
   return Decision(nil,'none','stop Oath drain after the existing engagement')
  end
 else
  if GreaterHorn.Wants(b,a,Fu)then
   return Decision(nil,'none','Greater Horn global mega wave after Tormentor or current objective pressure')
  end
 end
 return BOT_ACTION_DESIRE_NONE
end
function X.Try(b,a,c,Fu)
 local desire,t,kind,motive=X.Consider(b,a,c,Fu)
 if desire<=0 then return false end
 local serial=b._ohaAcceptedAbilityOrderSerial or 0
 if kind=='unit'then b:Action_UseAbilityOnEntity(a,t)elseif kind=='ground'then b:Action_UseAbilityOnLocation(a,t)else b:Action_UseAbility(a)end
 if a:GetName()=='item_horn_of_battle_greater'then GreaterHorn.Ordered(b,a,serial)end
 return true,motive
end
X.Names={'item_red_ledger','item_brick','item_caduceus','item_starforge','item_berserkers_sabatons','item_horn_of_battle_greater','item_ancient_janggo','item_boots_of_bearing','item_kobold_cup','item_urn_of_shadows','item_spirit_vessel','item_essence_distiller','item_holy_locket','item_helm_of_the_dominator','item_helm_of_the_overlord','item_phase_boots','item_diffusal_blade','item_meteor_hammer','item_disperser','item_soul_ring','item_harpoon','item_pavise','item_glimmer_cape','item_solar_crest','item_pipe','item_crimson_guard','item_nullifier','item_force_staff','item_hurricane_pike','item_satanic','item_bloodstone','item_lotus_orb'}
return X
