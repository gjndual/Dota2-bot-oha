local function MeteorItem(n)return n=='item_meteor_hammer'or n=='item_starforge'end
-- Shared response to a visible damaging/control channel affecting a real nearby ally.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local Policy=require(GetScriptDirectory()..'/FuncLib/systems/channel_policy')
-- Last Word is delayed until expiry/another cast and cannot guarantee an immediate channel interrupt.
-- kind, effective landing delay, projectile speed, pierces immunity. Roots/slows are intentionally absent.
local spells={
 lion_voodoo={'entity',0},lion_impale={'point',.1,1600},shadow_shaman_voodoo={'entity',0},shadow_shaman_shackles={'entity',0},
 vengefulspirit_magic_missile={'entity',0,1500},sven_storm_bolt={'entity',0,1000},chaos_knight_chaos_bolt={'entity',0,700},
 ogre_magi_fireblast={'entity',0},ogre_magi_unrefined_fireblast={'entity',0},skeleton_king_hellfire_blast={'entity',0,1000},
 lina_light_strike_array={'point',.5},leshrac_split_earth={'point',.35},nyx_assassin_impale={'point',.1,1600},jakiro_ice_path={'point',.5},
 earthshaker_fissure={'point',0},earthshaker_enchant_totem={'none',0},tiny_avalanche={'point',.3},
 beastmaster_primal_roar={'entity',0,nil,true},doom_bringer_doom={'entity',0,nil,true},
 -- Remnant-dependent Earth Spirit casts stay with the hero's geometry-aware AI.
 puck_waning_rift={'point',0},death_prophet_silence={'point',0},drow_ranger_wave_of_silence={'point',0,2000},
 skywrath_mage_ancient_seal={'entity',0},
 night_stalker_crippling_fear={'none',0},riki_smoke_screen={'point',0},
 naga_siren_ensnare=nil,slardar_slithereen_crush={'none',0},centaur_hoof_stomp={'none',0},
 centaur_khan_war_stomp={'none',0},polar_furbolg_ursa_warrior_thunder_clap=nil,
 mud_golem_hurl_boulder={'entity',0,1200},dark_troll_warlord_ensnare=nil,
 morphling_adaptive_strike_agi={'entity',0,1150},morphling_adaptive_strike_str={'entity',0,1150},sandking_burrowstrike={'point',0},
 dragon_knight_dragon_tail={'entity',0,1600},tusk_walrus_punch={'entity',0},tidehunter_ravage={'none',.2},
 disruptor_static_storm={'point',.1},disruptor_glimpse={'entity',1.8},brewmaster_earth_hurl_boulder={'entity',0,1000},
 brewmaster_storm_cyclone={'entity',0},rubick_telekinesis={'entity',0},
 lina_flame_cloak=nil,windrunner_shackleshot={'entity',0,1650},
 spirit_breaker_nether_strike={'entity',1,nil,true},kunkka_ghostship={'point',2.5},kunkka_torrent={'point',1.6},
 bane_fiends_grip={'entity',0,nil,true},bane_nightmare={'entity',0},techies_suicide={'point',.8},mars_spear={'point',.1,1400},
 -- Bushwhack needs a tree; Chronosphere can trap the victim too. Keep their original placement evaluators.
 dawmbreaker_fire_wreath=nil,
 axe_berserkers_call={'none',0,nil,true},
 magnataur_reverse_polarity={'none',0,nil,true},
 batrider_flaming_lasso={'entity',0,nil,true},bat_rider_flaming_lasso={'entity',0,nil,true}}
local items={item_sheepstick={'entity',0},item_cyclone={'entity',0},item_wind_waker={'entity',0},
 item_abyssal_blade={'entity',0,nil,true},item_orchid={'entity',0},item_bloodthorn={'entity',0}}
local function Name(a)if not a then return nil end;local ok,n=pcall(function()if not a:IsNull()then return a:GetName()end end);return ok and n or nil end
local function Kind(a,k)local f=a:GetBehavior();if k=='point'and math.floor(f/16)%2==1 then return'point'end;if k=='entity'and math.floor(f/8)%2==1 then return'entity'end;if k=='none'and math.floor(f/4)%2==1 then return'none'end end
local function CanRespond(u,now,queue)
 return V(u) and not u:IsIllusion() and not u:IsInvulnerable() and not u:IsStunned() and not u:IsHexed()
  and not u:IsChanneling() and not u:IsUsingAbility() and not u:IsCastingAbility()
  and (queue==0 or queue==-1) and HP(u)>=.25 and not u._enigmaCombo and not u._invokerPlan
  and now>=(u._interruptNext or -1) and now>=(u._ohaAbilityOrderAt or -999)+.25
end

local function InterruptOption(u,e,a,cfg,item,Fu,remaining,preempt)
 local kind=Kind(a,cfg[1])
 if not kind or a:IsHidden() or not a:IsFullyCastable() or u:GetMana()<a:GetManaCost()
  or e:IsInvulnerable() or e:IsMagicImmune() and not cfg[4]
  or kind=='entity' and not Fu.CanCastOnTargetAdvanced(e) then return nil end
 local distance=GetUnitToUnitDistance(u,e)
 local range=kind=='none' and math.max(a:GetSpecialValueInt('radius'),a:GetAOERadius()) or a:GetCastRange()
 local delay=a:GetCastPoint()+(cfg[2] or 0)+(cfg[3] and distance/cfg[3] or 0)
 if distance>math.max(100,range)-15 or remaining>0 and delay>=remaining-.1
  or preempt and (a:IsUltimate() or delay>.35) then return nil end
 return {a=a,target=e,kind=kind,name=a:GetName(),delay=delay,preempt=preempt,
  score=200-delay*40-(a:IsUltimate() and 80 or 0)-(item and 5 or 0)}
end

local function BestInterrupt(u,e,Fu,remaining,preempt)
 local best
 if not u:IsSilenced() then
  for i=0,23 do
   local a=u:GetAbilityInSlot(i)
   local cfg=spells[Name(a)]
   local option=cfg and InterruptOption(u,e,a,cfg,false,Fu,remaining,preempt)
   if option and (not best or option.score>best.score) then best=option end
  end
 end
 if not u:IsMuted() then
  for i=0,5 do
   local a=u:GetItemInSlot(i)
   local cfg=items[Name(a)]
   local option=cfg and InterruptOption(u,e,a,cfg,true,Fu,remaining,preempt)
   if option and (not best or option.score>best.score) then best=option end
  end
 end
 return best
end

-- Read-only landing threat query; does not issue, reserve, or change rescue orders.
local roots={crystal_maiden_frostbite={'entity',0},naga_siren_ensnare={'entity',0},
 treant_overgrowth={'none',0,nil,true},ember_spirit_searing_chains={'none',0},
 abyssal_underlord_pit_of_malice={'point',0},dark_troll_warlord_ensnare={'entity',0}}
function X.ThreatAt(u,point,immune,arrival)
 if not V(u)or not u:CanBeSeen()or u:IsIllusion()or u:IsInvulnerable()then return false end
 arrival=arrival or 0
 if require(GetScriptDirectory()..'/FuncLib/systems/control_chain').Remaining(u)>arrival+.5 then return false end
 local function ready(a,cfg,item)
  if not cfg or not a or a:IsNull()or a:GetLevel()<=0 or a:IsHidden()or not a:IsActivated()
   or u:GetMana()<a:GetManaCost()or immune and not cfg[4]then return false end
  -- The native API forbids enemy cooldown reads (returns -1). An unseen
  -- cooldown is unknown, never proof that a control is spent.
  if u:GetTeam()==GetTeam()and a:GetCooldownTimeRemaining()>arrival then return false end
  if item and u:IsMuted()or not item and u:IsSilenced()then return false end
  local kind=Kind(a,cfg[1]);if not kind then return false end
  local range=kind=='none'and math.max(a:GetSpecialValueInt('radius'),a:GetAOERadius())or a:GetCastRange()
  return GetUnitToLocationDistance(u,point)<=math.max(100,range)+25
 end
 for i=0,23 do local a=u:GetAbilityInSlot(i);local n=Name(a)
  if ready(a,spells[n]or roots[n],false)then return true end
 end
 for i=0,5 do local a=u:GetItemInSlot(i)
  if ready(a,items[Name(a)],true)then return true end
 end
 return false
end

local function MeteorPeerReady(peer,e,Fu,now)
 -- The Bot API reports -1 for a teammate's queue. Still require a legal,
 -- in-range, fast control and give the teammate only a short chance to act.
 if CanRespond(peer,now,peer:NumQueuedActions()) and BestInterrupt(peer,e,Fu,0,true) then return 'ready' end
 -- A self-centered interrupt already in its cast point has a known target
 -- footprint. We cannot infer where a peer aimed a point or unit spell.
 local a=peer:GetCurrentActiveAbility()
 local cfg=spells[Name(a)]
 if not cfg or cfg[1]~='none' or not a:IsInAbilityPhase() or a:IsUltimate()
  or a:GetCastPoint()+(cfg[2] or 0)>.35 or peer:IsStunned() or peer:IsHexed()
  or e:IsInvulnerable() or e:IsMagicImmune() and not cfg[4] then return false end
 if GetUnitToUnitDistance(peer,e)<=math.max(a:GetSpecialValueInt('radius'),a:GetAOERadius())-15 then return 'casting' end
end

local function CloserMeteorResponder(u,e,Fu,allies,now)
 if not IsPlayerBot then return false end
 local distance=GetUnitToUnitDistance(u,e)
 local nearerReady=false
 for _,a in ipairs(allies) do
  if a~=u and V(a) and a:GetTeam()==u:GetTeam() and not a:IsIllusion() and IsPlayerBot(a:GetPlayerID()) then
   local d=GetUnitToUnitDistance(a,e)
   if d<distance or d==distance and a:GetPlayerID()<u:GetPlayerID() then
    -- An unavailable cross-unit query must leave the local response available.
    local ok,state=pcall(MeteorPeerReady,a,e,Fu,now)
    if ok and state=='casting' then return true end
    if ok and state=='ready' then nearerReady=true end
   end
  end
 end
 if not nearerReady then return false end
 u._ohaMeteorYield=u._ohaMeteorYield or {}
 local pid=e:GetPlayerID()
 local since=u._ohaMeteorYield[pid]
 if not since or now<since or now-since>3 then
  since=now
  u._ohaMeteorYield[pid]=since
 end
 return now-since<.15
end

local function MeteorYield(u,e,now,direct)
 local policy,_,name=Policy.Active(e)
 if not MeteorItem(name) then return false end
 local allies=u:GetNearbyHeroes(1300,false,BOT_MODE_NONE) or {}
 -- Existing self-centered cast orders already cover the channeler. Do not
 -- require a transient attack target to coordinate those orders. Other
 -- orders still need the same public combat evidence as the shared rescue.
 local threatened=direct or Policy.Harms(e,u,policy)
 for _,a in ipairs(allies) do
  if threatened then break end
  if V(a) and a:GetTeam()==u:GetTeam() then threatened=Policy.Harms(e,a,policy) end
 end
 return threatened and CloserMeteorResponder(u,e,require(GetScriptDirectory()..'/FuncLib/func_utils'),allies,now)
end

function X.Try(b,Fu,unit)
 local u=unit or b;local now=DotaTime()
 if b~=GetBot()or not b or b:IsNull()or not V(u)or u:IsIllusion()or u:IsInvulnerable()or u:IsStunned()or u:IsHexed()
  or u:IsChanneling()or u:IsUsingAbility()or u:IsCastingAbility()or u:NumQueuedActions()>0 or HP(u)<.25
  or b._enigmaCombo or b._invokerPlan or now<(u._interruptNext or -1)or u==b and now<(b._ohaAbilityOrderAt or -999)+.25 then return false end
 local allies=u:GetNearbyHeroes(1300,false,BOT_MODE_NONE)or{};allies[#allies+1]=u;local enemies=u:GetNearbyHeroes(1500,true,BOT_MODE_NONE)or{}
 local choice,score
 for _,e in ipairs(enemies)do if V(e)and e:CanBeSeen()and not Fu.IsSuspiciousIllusion(e)and e:IsChanneling()then
  local channelCfg,active,n=Policy.Active(e)
  local victim,preempt
  for _,a in ipairs(allies)do
   if V(a)and a:GetTeam()==b:GetTeam()and not a:IsIllusion()and not a:IsInvulnerable()
    and channelCfg then
    local harmful,why=Policy.Harms(e,a,channelCfg)
    if harmful then victim=a;preempt=why=='pre_release_combat';break end
   end
  end
  local claim=e._ohaInterruptClaim
  if claim and (not V(claim.unit)or now>claim.untilTime)then e._ohaInterruptClaim=nil;claim=nil end
  if victim and(not claim or claim.unit==u)then
   if not MeteorItem(n) or not CloserMeteorResponder(u,e,Fu,allies,now) then
    local option=BestInterrupt(u,e,Fu,Policy.Remaining(victim,channelCfg),preempt)
    if option and (not score or option.score>score) then choice,score=option,option.score end
   end
  end
 end end
 if not choice then return false end
 -- Rejected/redirected spell orders must not claim an interrupt or consume the
 -- local rescue window. A newly owned deferred channel is accepted intent,
 -- while an unchanged/different pending channel is not this rescue's action.
 local serial=u._ohaAcceptedAbilityOrderSerial or 0
 local beforePending=b._ohaPendingChannel
 local issuedTarget,orderAction
 if choice.kind=='entity'then
  issuedTarget=choice.target;orderAction='Action_UseAbilityOnEntity';u:Action_UseAbilityOnEntity(choice.a,issuedTarget)
 elseif choice.kind=='point'then
  issuedTarget=Fu.GetCorrectLoc(choice.target,choice.a:GetCastPoint()+.1);orderAction='Action_UseAbilityOnLocation';u:Action_UseAbilityOnLocation(choice.a,issuedTarget)
 else orderAction='Action_UseAbility';u:Action_UseAbility(choice.a)end
 local pending=b._ohaPendingChannel
 local deferred=u==b and pending and pending~=beforePending and pending.ability==choice.a
  and pending.action==orderAction and pending.target==issuedTarget and pending.expires and pending.expires>=now
 local accepted=(u._ohaAcceptedAbilityOrderSerial or 0)>serial
 if not accepted and not deferred then return false end
 choice.target._ohaInterruptClaim={unit=u,at=now,expectedAt=now+choice.delay,untilTime=now+math.max(.65,math.min(2.5,choice.delay+.25))};u._interruptNext=now+.3;b._localRescueUntil=now+.8
 print('[CHANNEL_RESCUE] t='..now..' pid='..b:GetPlayerID()..' unit='..u:GetUnitName()..' spell='..choice.name..' caster='..choice.target:GetUnitName()..' phase='..(choice.preempt and'pre_release_combat'or'confirmed_harm')..' order='..(accepted and'native_order'or'pending_channel'))
 return true
end
-- Honor a short, already-issued shared interrupt through ordinary spell fallbacks.
-- Native effect is still observed separately; expiry/cancel/death releases the claim.
local circular={lina_light_strike_array=true,leshrac_split_earth=true,tiny_avalanche=true,
 disruptor_static_storm=true,riki_smoke_screen=true,death_prophet_silence=true}
local function PendingOther(u,e,now)
 local claim=e._ohaInterruptClaim
 if not claim or claim.unit==u or not V(claim.unit)or claim.unit:GetTeam()~=u:GetTeam()
  or not claim.untilTime or now>=claim.untilTime or claim.unit:IsStunned()or claim.unit:IsHexed()then return nil end
 if not e:IsChanneling()then return nil end
 return claim
end
local singleEntity={lion_voodoo=true,shadow_shaman_voodoo=true,shadow_shaman_shackles=true,
 ogre_magi_fireblast=true,ogre_magi_unrefined_fireblast=true,skywrath_mage_ancient_seal=true,
 disruptor_glimpse=true,brewmaster_storm_cyclone=true,rubick_telekinesis=true,bane_fiends_grip=true,bane_nightmare=true,
 item_sheepstick=true,item_cyclone=true,item_wind_waker=true,item_abyssal_blade=true,item_orchid=true,item_bloodthorn=true}
local function PreserveOtherTargets(u,e,center,radius)
 if radius<=0 then return false end
 -- Nearby queries are centered on the casting unit, not the spell impact.
 local queryRange=GetUnitToLocationDistance(u,center)+radius+50
 if queryRange>1600 then return true end -- Unknown outer coverage must preserve the original cast.
 for _,other in ipairs(u:GetNearbyHeroes(queryRange,true,BOT_MODE_NONE)or{})do
  if other~=e and V(other)and other:CanBeSeen()and not other:IsInvulnerable()
   and GetUnitToLocationDistance(other,center)<=radius then return true end
 end
 for _,other in ipairs(u:GetNearbyCreeps(queryRange,true)or{})do
  if V(other)and other:CanBeSeen()and not other:IsInvulnerable()
   and GetUnitToLocationDistance(other,center)<=radius then return true end
 end
 return false
end
local function AllowReserved(u,a,action,target)
 if not u or not a or a:IsNull() or type(action)~='string' then return true end
 local queued=action:sub(1,15)=='ActionQueue_Use' or action:sub(1,14)=='ActionPush_Use'
 if action:sub(1,7)~='Action_' and not queued then return true end
 local cfg=spells[a:GetName()]or items[a:GetName()];if not cfg then return true end
 local owner=GetBot();if not owner or u~=owner and(u:GetPlayerID()~=owner:GetPlayerID()or u:GetTeam()~=owner:GetTeam())then return true end
 local kind=Kind(a,cfg[1]);if not kind then return true end
 if kind=='point'and not circular[a:GetName()]then return true end -- Linear/conditional geometry stays with its evaluator.
 local center,radius,candidate
 if kind=='entity'then
  if not singleEntity[a:GetName()]then return true end -- Splash/bounce/facet geometry remains with its evaluator.
  if not target or target:IsNull()or target:GetTeam()==u:GetTeam()or not target:IsHero()then return true end
  candidate=target;center=target:GetLocation();radius=math.max(0,a:GetAOERadius())
 else
  center=kind=='none'and u:GetLocation()or target
  if not center then return true end
  radius=math.max(a:GetAOERadius(),a:GetSpecialValueInt('radius'))
  if radius<=0 or radius>1500 then return true end
  for _,e in ipairs(u:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if V(e)and e:CanBeSeen()and e:GetTeam()~=u:GetTeam()and e:IsChanneling()
    and GetUnitToLocationDistance(e,center)<=radius then
    local _,_,activeName=Policy.Active(e)
    if (not queued or MeteorItem(activeName))
     and (PendingOther(u,e,DotaTime()) or MeteorYield(u,e,DotaTime(),kind=='none')) then candidate=e;break end
   end
  end
 end
 if not V(candidate) or not candidate:CanBeSeen() then return true end
 if queued then
  local _,_,activeName=Policy.Active(candidate)
  if not MeteorItem(activeName) then return true end
 end
 local now=DotaTime();local claim=PendingOther(u,candidate,now)
 local yieldToPeer=not claim and MeteorYield(u,candidate,now,kind=='none')
 if not claim and not yieldToPeer then return true end
 if PreserveOtherTargets(u,candidate,center,radius)then return true end
 local damage=a:GetAbilityDamage()
 if damage>0 and candidate:GetActualIncomingDamage(damage,DAMAGE_TYPE_MAGICAL)>=candidate:GetHealth()then return true end
 -- Let a meaningfully faster emergency disable rescue a critical victim.
 local policy,active=Policy.Active(candidate);local delay=a:GetCastPoint()+(cfg[2]or 0)+(cfg[3]and GetUnitToUnitDistance(u,candidate)/cfg[3]or 0)
 if policy and claim and claim.expectedAt and now+delay+.1<claim.expectedAt then
  for _,ally in ipairs(u:GetNearbyHeroes(1300,false,BOT_MODE_NONE)or{})do
   if V(ally)and HP(ally)<=.2 and Policy.Harms(candidate,ally,policy)then return true end
  end
 end
 if now>=(u._interruptReserveLogNext or -999)then u._interruptReserveLogNext=now+1
  print('[INTERRUPT_RESERVATION] t='..now..' pid='..u:GetPlayerID()..' unit='..u:GetUnitName()..' spell='..a:GetName()..' target='..candidate:GetUnitName()..' phase='..(yieldToPeer and 'closer_meteor_responder' or 'await_issued_interrupt'))
 end
 return false
end
function X.AllowReservedOrder(u,a,action,target)
 local ok,result=pcall(AllowReserved,u,a,action,target);if ok then return result end
 if u and DotaTime()>=(u._interruptReserveErrorNext or -999)then u._interruptReserveErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=channel_rescue function=AllowReservedOrder error='..tostring(result))end
 return true
end
local raw=X.Try;X.Try=function(b,...)
 local ok,v=pcall(raw,b,...);if ok then return v end
 if b and DotaTime()>=(b._channelRescueErrorNext or -1)then b._channelRescueErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=channel_rescue error='..tostring(v))end;return false
end
return X
