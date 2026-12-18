-- Visible inventory and own observed actions only. Never read server-only enemy cooldowns.

local X={}

-- Instant unit spells only: projectile flight/dodge needs separate impact evidence.

local cheap={life_stealer_open_wounds=true,lion_voodoo=true,shadow_shaman_voodoo=true,

 shadow_shaman_ether_shock=true,lich_frost_nova=true,luna_lucent_beam=true,

 crystal_maiden_frostbite=true,ogre_magi_fireblast=true,ancient_apparition_cold_feet=true,

 zuus_arc_lightning=true,bane_enfeeble=true,arc_warden_flux=true}

local valuable={lion_finger_of_death=true,lina_laguna_blade=true,doom_bringer_doom=true,

 bane_fiends_grip=true,legion_commander_duel=true,necrolyte_reapers_scythe=true,

 venomancer_noxious_plague=true,bloodseeker_rupture=true,batrider_flaming_lasso=true,shadow_shaman_shackles=true,

 beastmaster_primal_roar=true,lich_chain_frost=true,axe_culling_blade=true,

 item_sheepstick=true,item_abyssal_blade=true,item_nullifier=true,item_bloodthorn=true,

 item_orchid=true,item_ethereal_blade=true,item_cyclone=true,item_wind_waker=true,

 item_heavens_halberd=true,item_skypiercer=true,item_diffusal_blade=true,item_disperser=true,item_rod_of_atos=true,

 item_dagon=true,item_dagon_2=true,item_dagon_3=true,item_dagon_4=true,item_dagon_5=true}

local function V(u)return u and not u:IsNull()end

local function Enemy(b,t)return V(t)and t:IsAlive()and t:IsHero()and not t:IsIllusion()

 and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()end

local function Reflects(t)return t:HasModifier('modifier_item_lotus_orb_active')

 or t:HasModifier('modifier_antimage_spell_shield')or t:HasModifier('modifier_antimage_counterspell')

 or t:HasModifier('modifier_item_mirror_shield')end

local function Log(b,phase,name)

 if DotaTime()<(b._spellBlockLogAt or -999)then return end;b._spellBlockLogAt=DotaTime()+1

 print('[SPELL_BLOCK] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase='..phase..' spell='..tostring(name))

end

function X.State(u)

 if not V(u)or not u:CanBeSeen()then return 'none' end

 if u:HasModifier('modifier_item_sphere_target')then return 'ready' end

 for slot=0,5 do local a=u:GetItemInSlot(slot)

  if V(a)and a:GetName()=='item_sphere'and a:IsActivated()then

   -- Native enemy cooldown queries return -1 and spam developer warnings.

   local actor=GetBot and GetBot()

   if not actor or u:GetTeam()~=actor:GetTeam()then return 'unknown',a end

   local cd=a:GetCooldownTimeRemaining();if cd<0 then return 'unknown',a end

   if cd<=0 then return 'ready',a end

  end

 end

 return 'none'

end

function X.Active(u)local state=X.State(u);return state=='ready'or state=='unknown'end

local function RefreshSeen(t,now)

 local a=t.GetCurrentActiveAbility and t:GetCurrentActiveAbility()

 if V(a)and(a:GetName()=='item_refresher'or a:GetName()=='item_refresher_shard')

  and(t:IsUsingAbility()or t:IsCastingAbility())then

  t._spellBlockRenewAt=now;t._spellBlockClaim=nil;return true

 end

 return false

end

local function RefreshMana(t)

 for slot=0,5 do local a=t:GetItemInSlot(slot)

  if V(a)and a:IsActivated()and(a:GetName()=='item_refresher'or a:GetName()=='item_refresher_shard')then

   local cost=a:GetManaCost();if cost>0 then return t:GetMana(),cost end

  end

 end

end

-- A visible applied effect is not evidence that the spell was blocked.

-- In particular a cheap cast can land while Sphere is already on cooldown;

-- its cooldown alone cannot prove Sphere will still be unavailable later.

local applied={

 life_stealer_open_wounds={'modifier_life_stealer_open_wounds'},

 lion_voodoo={'modifier_lion_voodoo'},shadow_shaman_voodoo={'modifier_shadow_shaman_voodoo'},

 lich_frost_nova={'modifier_lich_frost_nova_slow'},crystal_maiden_frostbite={'modifier_crystal_maiden_frostbite'},

 ancient_apparition_cold_feet={'modifier_cold_feet','modifier_cold_feet_freeze'},

 bane_enfeeble={'modifier_bane_enfeeble_effect','modifier_bane_enfeeble'},arc_warden_flux={'modifier_arc_warden_flux'}}

-- Snapshot public status before the cast. Existing control from another cast

-- cannot by itself prove that this new spell landed instead of consuming Sphere.

local function EffectSnapshot(a,t)

 local name=a:GetName();local result={mods={}}

 if name=='lion_voodoo'or name=='shadow_shaman_voodoo'then result.flag=t:IsHexed()

 elseif name=='ogre_magi_fireblast'or name=='luna_lucent_beam'then result.flag=t:IsStunned()end

 local watched=applied[name]or{}

 if #watched>0 and t.NumModifiers and t.GetModifierName and t.GetModifierRemainingDuration then

  local names={};for _,mod in ipairs(watched)do names[mod]=true end

  for i=0,t:NumModifiers()-1 do local mod=t:GetModifierName(i)

   if names[mod]then

    local duration=t:GetModifierRemainingDuration(i);local entry=result.mods[mod]

    if not entry then entry={count=0};result.mods[mod]=entry end

    entry.count=entry.count+1

    if type(duration)=='number'and(not entry.duration or duration>entry.duration)then entry.duration=duration end

   end

  end

 else

  for _,mod in ipairs(watched)do if t:HasModifier(mod)then

   local duration

   if t.GetModifierByName and t.GetModifierRemainingDuration then

    local i=t:GetModifierByName(mod)

    if i and i>=0 then duration=t:GetModifierRemainingDuration(i)end

   end

   result.mods[mod]={duration=duration,count=1}

  end end

 end

 return result

end

local function AppliedSince(p,target,now)

 local before=p.effectBefore

 if not before then return false end

 local current=EffectSnapshot(p.ability,target)

 if current.flag and not before.flag then return true end

 for name,after in pairs(current.mods)do local prior=before.mods[name]

  if not prior or(after.count or 1)>(prior.count or 1)then return true end

  if type(after.duration)=='number'and type(prior.duration)=='number'

   and after.duration>0 and prior.duration>0

   and after.duration>prior.duration-math.max(0,now-p.at)+.15 then return true end

 end

 return false

end

function X.Observe(actor,target,a,now)

 if not V(a)or not Enemy(actor,target)then actor._spellBlockProbe=nil;return end

 local state,item=X.State(target);if state=='none'then return end

 local old=actor._spellBlockProbe

 if old and old.target==target and old.ability==a and now-old.at<.8 and a:GetCooldownTimeRemaining()==0 then return end

 local refreshMana,refreshCost=RefreshMana(target)

 actor._spellBlockProbe={refreshMana=refreshMana,refreshCost=refreshCost,target=target,ability=a,item=item,at=now,cd=a:GetCooldownTimeRemaining(),effectBefore=EffectSnapshot(a,target),

  readyAt=now+math.max(.45,a:GetCastPoint()+.2),renew=target._spellBlockRenewAt}

 target._spellBlockClaim={caster=actor,at=now,untilTime=now+math.max(.8,a:GetCastPoint()+.5)}

end

local function ValidProbe(actor,target,now)

 local p=actor._spellBlockProbe;if not p then return false end

 -- Instant Refresher may have no observable cast phase. A visible mana drop

 -- large enough to fund it invalidates inference; this is conservative, not

 -- proof that Refresher was used and never reads its hidden cooldown.

 if p.refreshMana and V(target)and target:CanBeSeen()and p.refreshMana-target:GetMana()>=p.refreshCost*.75 then

  target._spellBlockRenewAt=now;target._spellBlockClaim=nil;actor._spellBlockProbe=nil;return false

 end

 if not V(actor)or not actor:IsAlive()or p.target~=target or now-p.at>2.5

  or not Enemy(actor,target)or target:IsInvulnerable()or Reflects(target)

  or target:HasModifier('modifier_item_sphere_target')or p.renew~=target._spellBlockRenewAt then

  actor._spellBlockProbe=nil;return false

 end

 if V(p.ability)and AppliedSince(p,target,now)then

  actor._spellBlockLanded={target=target,item=p.item,at=p.at}

  actor._spellBlockProbe=nil

  return false

 end

 local state,item=X.State(target)

 if item~=p.item or state~='unknown'or now<(p.readyAt or p.at+.45)or not V(p.ability)then return false end

 return p.cd==0 and p.ability:GetCooldownTimeRemaining()>.5

end

function X.RecentProbe(actor,target,now)

 if not V(target)or not target:CanBeSeen()or RefreshSeen(target,now)then actor._spellBlockProbe=nil;return false end

 if ValidProbe(actor,target,now)then return true end

 -- Same-team public own-cast records; do not infer a human cast from attack target.

 for i=1,#GetTeamPlayers(actor:GetTeam())do local ally=GetTeamMember(i)

  if V(ally)and ally~=actor and ally:GetTeam()==actor:GetTeam()and ValidProbe(ally,target,now)then return true end

 end

 return false

end

-- Preserve the rejected proof briefly for every consumer, including heroes

-- without an applicable cheap breaker. Reuse the original 2.5s proof window;

-- this never turns an unknown enemy cooldown into a permanent veto.

local function FreshLanded(unit,target,now)

 if not V(unit)then return false end

 local p=unit._spellBlockLanded

 if not p or p.target~=target then return false end

 local state,item=X.State(target)

 if not unit:IsAlive()or now<p.at or now-p.at>2.5

  or state~='unknown'or item~=p.item then unit._spellBlockLanded=nil;return false end

 return true

end

function X.RecentApplied(actor,target,now)

 if not Enemy(actor,target)then return false end

 if FreshLanded(actor,target,now)then return true end

 for i=1,#GetTeamPlayers(actor:GetTeam())do local ally=GetTeamMember(i)

  if V(ally)and ally~=actor and ally:GetTeam()==actor:GetTeam()and FreshLanded(ally,target,now)then return true end

 end

 return false

end

local function OtherClaim(b,t,now)

 local p=t._spellBlockClaim;if not p then return false end

 local c=p.caster;local probe=V(c)and c._spellBlockProbe

 if not V(c)or not c:IsAlive()or c:GetTeam()~=b:GetTeam()or now>p.untilTime

  or not probe or probe.target~=t or not V(probe.ability)or now-probe.at>.8 and probe.ability:GetCooldownTimeRemaining()==0 then

  t._spellBlockClaim=nil;return false

 end

 return c~=b

end

-- Only a whitelist of known blockable valuable unit casts; area/exception spells

-- (e.g. Omnislash), ally saves and unrelated casts remain with existing hero AI.

local function HasBreakerPlan(b,t,requested)

 if b~=GetBot()or not b:IsHero()or b:IsIllusion()or b:IsSilenced()or b:IsHexed()

  or t:IsInvulnerable()or t:IsMagicImmune()or Reflects(t)then return false end

 if b:IsStunned()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0

  or b:HasModifier('modifier_teleporting')or b._enigmaCombo or b._darkSeerPlan or b._invokerPlan then return false end

 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')

 if Fu.IsRetreating(b)or not Fu.IsGoingOnSomeone(b)or Fu.GetProperTarget(b)~=t

  or require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').PendingChannel(b)

  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then return false end

 local reserve=V(requested)and requested:GetManaCost()or 0

 for i=0,23 do local a=b:GetAbilityInSlot(i)

  if V(a)and a:IsUltimate()and not a:IsHidden()and a:GetLevel()>0 and a:IsFullyCastable()then reserve=math.max(reserve,a:GetManaCost())end

 end

 for i=0,23 do local a=b:GetAbilityInSlot(i)

  if V(a)and cheap[a:GetName()]and a:GetLevel()>0 and not a:IsHidden()and a:IsActivated()

   and not a:IsPassive()and not a:IsUltimate()and a:GetChannelTime()<=0

   and math.floor(a:GetBehavior()/8)%2==1 and math.floor(a:GetTargetTeam()/2)%2==1

   and a:GetManaCost()<=225 and a:GetCooldown()<=26

   and a:GetCooldownTimeRemaining()<=a:GetCooldown()+.1

   and b:GetMana()>=a:GetManaCost()+reserve

   and GetUnitToUnitDistance(b,t)<=a:GetCastRange()+(b.GetCastRangeBonus and b:GetCastRangeBonus()or 0)-15 then return true end

 end

 return false

end

-- Unit-target spells with a native Counterspell response; keep ally/point/attack paths unchanged.

local counterUnit={chen_penitence=true,leshrac_lightning_storm=true}

function X.AllowOrder(b,a,t,action)

 if not V(b)or not V(a)or not Enemy(b,t)then return true end

 local name=a:GetName()

 if counterUnit[name]and t:HasModifier('modifier_antimage_counterspell')then Log(b,'hold_native_counterspell',name);return false end

 if not valuable[name]and not cheap[name]then return true end

 local now=DotaTime();local state=X.State(t);if state=='none'then return true end

 if cheap[name]then return not OtherClaim(b,t,now)end

 if X.RecentProbe(b,t,now)then return true end

 if X.RecentApplied(b,t,now)then Log(b,'hold_applied_unverified',name);return false end

 -- An unknown enemy cooldown must not veto unsupported heroes forever.

 -- Keep the original decision when no applicable local breaker plan exists.

 local p=b._spellBlockProbe;local pending=p and p.target==t and V(p.ability)and now-p.at<=.9

 if state=='unknown'and not pending and not OtherClaim(b,t,now)and not HasBreakerPlan(b,t,a)then return true end

 Log(b,'hold_valuable',name);return false

end

function X.RecordOrder(b,a,t)

 if V(a)and cheap[a:GetName()]and Enemy(b,t)then X.Observe(b,t,a,DotaTime())end

end

function X.Try(b,Fu,requested,context)

 context=context or {}

 if not V(b)or b~=GetBot()or not b:IsAlive()or not b:IsHero()or b:IsIllusion()

  or b:IsInvulnerable()or b:IsInvisible()or b:IsSilenced()or b:IsStunned()or b:IsHexed()

  or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0

  or b:HasModifier('modifier_teleporting')or b._enigmaCombo or b._darkSeerPlan or b._invokerPlan

  or (context.retreating==true or context.retreating==nil and Fu.IsRetreating(b))

  or not(context.engaging==true or context.engaging==nil and Fu.IsGoingOnSomeone(b))then return false end

 if require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').PendingChannel(b)

  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then return false end

 local t=context.target or Fu.GetProperTarget(b);if not Enemy(b,t)or t:IsInvulnerable()or t:IsMagicImmune()

  or Fu.IsSuspiciousIllusion(t)or Reflects(t)or not X.Active(t)then return false end

 local now=DotaTime();if X.RecentProbe(b,t,now)or OtherClaim(b,t,now)then return false end

 local old=b._spellBlockProbe

 if old and old.target==t and now-old.at<.9 then return false end

 local reserve=V(requested)and requested:GetManaCost()or 0

 for i=0,23 do local a=b:GetAbilityInSlot(i)

  if V(a)and a:IsUltimate()and not a:IsHidden()and a:GetLevel()>0 and a:IsFullyCastable()then reserve=math.max(reserve,a:GetManaCost())end

 end

 local best,cost

 for i=0,23 do local a=b:GetAbilityInSlot(i)

  if V(a)and cheap[a:GetName()]and a:GetLevel()>0 and not a:IsHidden()and a:IsActivated()

   and not a:IsPassive()and not a:IsUltimate()and a:GetChannelTime()<=0 and a:IsFullyCastable()

   and math.floor(a:GetBehavior()/8)%2==1 and math.floor(a:GetTargetTeam()/2)%2==1

   and a:GetManaCost()<=225 and a:GetCooldown()<=26

   and b:GetMana()>=a:GetManaCost()+reserve

   and GetUnitToUnitDistance(b,t)<=a:GetCastRange()+(b.GetCastRangeBonus and b:GetCastRangeBonus()or 0)-15 then

   if not cost or a:GetManaCost()<cost then best,cost=a,a:GetManaCost()end

  end

 end

 if not best then return false end

 local serial=b._ohaAbilityOrderSerial or 0

 b:Action_UseAbilityOnEntity(best,t)

 if(b._ohaAbilityOrderSerial or 0)<=serial then return false end

 Log(b,'breaker_order',best:GetName());return true

end

-- Metadata for coverage audits, not a claim that each named spell was native-tested.

X.AppliedEvidenceVersion='new-visible-effect-not-consumption';X.UnknownPolicy='applicable-breaker-plan';X.PublicManaGuard=true;X.CheapProfiles=cheap;X.ValuableProfiles=valuable

return X

