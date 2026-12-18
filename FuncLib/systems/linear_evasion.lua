-- Visible native projectiles; Hook windup uses visible facing only, never a hidden aim point.
local X={}
local counters={pudge_meat_hook=true,lina_dragon_slave=true,drow_ranger_multishot=true,drow_ranger_wave_of_silence=true}
local allowed={["lion_impale"]=true,["puck_illusory_orb"]=true,["tusk_ice_shards"]=true,["troll_warlord_whirling_axes_ranged"]=true,["dawnbreaker_celestial_hammer"]=true,["batrider_flamebreak"]=true,["beastmaster_wild_axes"]=true,["death_prophet_carrion_swarm"]=true,["dragon_knight_breathe_fire"]=true,["drow_ranger_multishot"]=true,["drow_ranger_wave_of_silence"]=true,["earth_spirit_boulder_smash"]=true,["earth_spirit_geomagnetic_grip"]=true,["earth_spirit_rolling_boulder"]=true,["earthshaker_fissure"]=true,["elder_titan_earth_splitter"]=true,["grimstroke_dark_artistry"]=true,["hoodwink_hunters_boomerang"]=true,["hoodwink_sharpshooter"]=true,["invoker_deafening_blast"]=true,["invoker_tornado"]=true,["jakiro_dual_breath"]=true,["jakiro_ice_path"]=true,["keeper_of_the_light_illuminate"]=true,["kez_echo_slash"]=true,["kez_talon_toss"]=true,["kunkka_tidal_wave"]=true,["lina_dragon_slave"]=true,["magnataur_shockwave"]=true,["magnataur_skewer"]=true,["mirana_arrow"]=true,["monkey_king_boundless_strike"]=true,["muerta_dead_shot"]=true,["muerta_spectral_slug"]=true,["nyx_assassin_impale"]=true,["pangolier_swashbuckle"]=true,["primal_beast_onslaught"]=true,["primal_beast_rock_throw"]=true,["pudge_meat_hook"]=true,["queenofpain_sonic_wave"]=true,["rattletrap_hookshot"]=true,["ringmaster_impalement"]=true,["shadow_demon_shadow_poison"]=true,["shredder_chakram"]=true,["shredder_timber_chain"]=true,["snapfire_mortimer_kisses"]=true,["snapfire_spit_creep"]=true,["tiny_toss_tree"]=true,["vengefulspirit_wave_of_terror"]=true,["venomancer_venomous_gale"]=true,["void_spirit_astral_step"]=true,["weaver_the_swarm"]=true,["windrunner_powershot"]=true}
local function Point(p)return p and type(p.x)=='number'and type(p.y)=='number'and p.x==p.x and p.y==p.y end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
-- Current-client global range passives. Valve itemdata and native checks
-- confirm Lens and Dagon share one non-stacking group; read visible equipped items only.
local rangeItems={item_aether_lens='cast_range_bonus',item_dagon='cast_range_bonus',item_dagon_2='cast_range_bonus',item_dagon_3='cast_range_bonus',item_dagon_4='cast_range_bonus',item_dagon_5='cast_range_bonus',item_keen_optic='cast_range_bonus',
 item_seer_stone='cast_range_bonus',item_eye_of_the_vizier='cast_range_bonus',
 item_enhancement_keen_eyed='cast_range_bonus',item_enhancement_boundless='bonus_cast_range',
 item_magnifying_monocle='bonus_cast_range',item_spy_gadget='cast_range'}
local function VisibleCastBonus(e)
 if e.GetCastRangeBonus then return math.max(0,e:GetCastRangeBonus())end
 if not e:CanBeSeen()or not e.GetItemInSlot then return 0 end
 local values={};local slots={0,1,2,3,4,5,16}
 if type(DOTA_ITEM_NEUTRAL_PASSIVE_SLOT)=='number'and DOTA_ITEM_NEUTRAL_PASSIVE_SLOT>16 and DOTA_ITEM_NEUTRAL_PASSIVE_SLOT<24 then slots[#slots+1]=DOTA_ITEM_NEUTRAL_PASSIVE_SLOT end
 for _,i in ipairs(slots)do local item=e:GetItemInSlot(i)
  if item and not item:IsNull()then
   local name=item:GetName();local field=rangeItems[name]
   if field and not(name=='item_aether_lens'and item:GetCooldownTimeRemaining()>0)then
    local group=(name=='item_aether_lens'or name:find('item_dagon',1,true)==1)and'lens_dagon'or name
    values[group]=math.max(values[group]or 0,item:GetSpecialValueInt(field))
   end
  end
 end
 local bonus=0;for _,v in pairs(values)do bonus=bonus+v end;return bonus
end
local function SpikeReach(e,a)
 return a:GetCastRange()+VisibleCastBonus(e)+a:GetSpecialValueInt('length_buffer')
end
local function Own(b)
 local owner=GetBot()
 return owner and b and not b:IsNull()and b:IsAlive()and not b:IsBuilding()
  and(b==owner or b:GetPlayerID()==owner:GetPlayerID()and b:GetTeam()==owner:GetTeam())
end
local function Hostile(b,p)
 if not p.ability or p.ability:IsNull()or not allowed[p.ability:GetName()]then return false end
 local caster=p.caster
 if caster and not caster:IsNull()then return caster:GetTeam()~=b:GetTeam()end
 if GetTeamForPlayer and type(p.playerid)=='number'and p.playerid>=0 then
  local team=GetTeamForPlayer(p.playerid);return(team==2 or team==3)and team~=b:GetTeam()
 end
 return false
end
function X.Update(b,readPackets)
 if not Own(b)or not GetLinearProjectiles then return nil end
 local now=DotaTime();local s=b._r11Linear or{projectiles={}};b._r11Linear=s
 if now<(s.next or -999)then return s end;s.next=now+.06;s.projectiles={}
 local here=b:GetLocation()
 s.windups=s.windups or{};local present={}
 local foes=b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{}
 s.spikeOrigins=s.spikeOrigins or{};s.packetOrigins=s.packetOrigins or{}
 for key,t in pairs(s.spikeOrigins)do if now-t.at>2 then s.spikeOrigins[key]=nil end end
 for key,t in pairs(s.packetOrigins)do if now-t.last>.3 then s.packetOrigins[key]=nil end end
 -- Bind a projectile to a position actually seen during its cast phase. Never
 -- recalculate its origin from a caster who may have blinked after release.
 for _,e in ipairs(foes)do
  if e and not e:IsNull()and e:IsAlive()and e:CanBeSeen()and e:GetTeam()~=b:GetTeam()and e:IsCastingAbility()then
   local a=e:GetCurrentActiveAbility()
   if a and not a:IsNull()and a:GetName()=='lion_impale'then
    local q=e:GetLocation();s.spikeOrigins[tostring(e)]={at=now,loc=Vector(q.x,q.y,q.z),reach=SpikeReach(e,a)}
   end
  end
 end
 local cookie=require(GetScriptDirectory()..'/FuncLib/systems/snapfire_risk')
 cookie.Observe(b,foes)
 local packets=(readPackets and readPackets()or GetLinearProjectiles())or{};local cookieCounts={}
 for _,p in pairs(packets)do if p.ability and not p.ability:IsNull()and p.ability:GetName()=='snapfire_mortimer_kisses'and p.caster then cookieCounts[p.caster]=(cookieCounts[p.caster]or 0)+1 end end
 for _,p in pairs(packets)do
  if Point(p.location)and Point(p.velocity)and type(p.radius)=='number'and p.radius>0
   and p.radius<1200 and IsLocationVisible(p.location)and D(here,p.location)<1800 and Hostile(b,p)
   and not(p.ability:GetName()=='snapfire_mortimer_kisses'and cookie.LowRiskCookie(b,p,cookieCounts[p.caster]))then
   local caster=p.caster
   if counters[p.ability:GetName()] and (not caster or caster:IsNull()) and type(p.playerid)=='number' then
    for _,e in ipairs(foes)do
     if e and not e:IsNull() and e:IsAlive() and e:CanBeSeen() and e:GetPlayerID()==p.playerid
      and not e:IsIllusion() and e:GetAbilityByName(p.ability:GetName())==p.ability then
      caster=e;break
     end
    end
   end
   local speed=math.sqrt(p.velocity.x*p.velocity.x+p.velocity.y*p.velocity.y)
   if speed>50 and speed<10000 then
    local key=p.handle or tostring(p.ability)..tostring(p.caster);local life
    if p.ability:GetName()=='lion_impale'then
     local t=s.packetOrigins[key]or{first=now};s.packetOrigins[key]=t;t.last=now
     local hint=s.spikeOrigins[tostring(p.caster)]
     if not t.origin and hint and hint.at<=t.first+.08 and now-hint.at<.6 then
      t.origin=hint.loc;t.reach=hint.reach
     end
     if t.origin then life=math.max(0,(t.reach-D(t.origin,p.location))/speed)end
    end
    s.projectiles[#s.projectiles+1]={key=key,loc=p.location,v=p.velocity,radius=p.radius+b:GetBoundingRadius()+28,name=p.ability:GetName(),caster=caster,life=life}
   end
  end
 end
 -- Verified Hook/Spike windups use visible facing and actual live specials only.
 -- Spike is range-bounded; an enemy facing is an estimate, never a hidden aim point.
 -- Cancelled/interrupted windups disappear at the next observation; real packets take over.
 for _,e in ipairs(foes)do
  if e and not e:IsNull()and e:IsAlive()and e:CanBeSeen()and e:GetTeam()~=b:GetTeam()and e:IsCastingAbility()then
   local a=e:GetCurrentActiveAbility()
   if a and not a:IsNull()and(a:GetName()=='pudge_meat_hook'or a:GetName()=='lion_impale'and D(here,e:GetLocation())<=SpikeReach(e,a)+b:GetBoundingRadius()+28)then
    local key=tostring(e);present[key]=true;local first=s.windups[key]or now;s.windups[key]=first
    local name=a:GetName();local radius,speed
    if name=='lion_impale'then radius,speed=a:GetSpecialValueInt('width'),a:GetSpecialValueInt('speed')else radius,speed=a:GetSpecialValueInt('hook_width'),a:GetSpecialValueInt('hook_speed')end
    local cp=a:GetCastPoint();local delay=math.max(0,cp-(now-first)-.08)
    local packet=false;for _,p in ipairs(s.projectiles)do if p.caster==e and p.name==name then packet=true end end
    if not packet and radius>0 and speed>50 and cp>0 and now-first<=cp+.12 then
     local angle=e:GetFacing()*math.pi/180;local q=e:GetLocation()
     -- Native cone talent emits centre and +/-15 degree packets (30 total).
     -- All three must be clear; a sidestep out of centre can enter a side ray.
     local angles={0};if name=='lion_impale'and a:GetSpecialValueInt('cone_shaped')>0 then angles={0,-math.pi/12,math.pi/12}end
     for i,offset in ipairs(angles)do local direction=angle+offset
      s.projectiles[#s.projectiles+1]={key='windup'..key..':'..i,caster=e,loc=Vector(q.x,q.y,q.z),v=Vector(math.cos(direction)*speed,math.sin(direction)*speed,0),radius=radius+b:GetBoundingRadius()+28,name=name,delay=delay,windup=true,life=name=='lion_impale'and SpikeReach(e,a)/speed or nil}
     end
    end
   end
  end
 end
 for key in pairs(s.windups)do if not present[key]then s.windups[key]=nil end end
 return s
end
-- A packet can identify an attacker, but never turn a hidden handle into a target.
function X.CounterSource(b,Fu)
 local s=X.Update(b)
 if not s then return nil end
 local best,dist
 for _,p in ipairs(s.projectiles)do
  local e=p.caster
  if counters[p.name] and not p.windup and e and not e:IsNull()and e:IsAlive()and e:CanBeSeen()
   and e:IsHero() and not e:IsInvulnerable()and not Fu.IsSuspiciousIllusion(e)then
   local d=GetUnitToUnitDistance(b,e)
   if d<=1550 and (not dist or d<dist)then best,dist=e,d end
  end
 end
 return best
end
local function Closest(x,y,vx,vy,duration)
 local den=vx*vx+vy*vy;local t=den>0 and math.max(0,math.min(duration,-(x*vx+y*vy)/den))or 0
 local a,d=x+vx*t,y+vy*t;return math.sqrt(a*a+d*d),t
end
local function CurrentThreat(b,p,destination)
 local here=b:GetLocation();local speed=b:GetCurrentMovementSpeed();local vx,vy=0,0
 if destination and D(here,destination)>50 then
  local n=D(here,destination);vx=(destination.x-here.x)*speed/n;vy=(destination.y-here.y)*speed/n
 elseif b.GetExtrapolatedLocation then
  local future=b:GetExtrapolatedLocation(.2)
  if Point(future)then vx=(future.x-here.x)/.2;vy=(future.y-here.y)/.2 end
 end
 local delay=p.delay or 0
 local d,t=Closest(here.x+vx*delay-p.loc.x,here.y+vy*delay-p.loc.y,vx-p.v.x,vy-p.v.y,math.max(0,math.min(.85-delay,p.life or .85)))
 return d<p.radius and t+delay>.06,t+delay,d
end
local function Reaction(b,goal)
 -- Conservative turn allowance: Bot API exposes facing, but no live turn-rate getter.
 local h=b:GetLocation();local desired=math.atan2(goal.y-h.y,goal.x-h.x)
 local facing=b:GetFacing()*math.pi/180;local delta=math.abs((desired-facing+math.pi)%(2*math.pi)-math.pi)
 return .08+delta*.03/.4
end
local function Clearance(b,p,goal)
 local here=b:GetLocation();local speed=math.max(1,b:GetCurrentMovementSpeed());local n=D(here,goal)
 local walk=n/speed;local reaction=Reaction(b,goal);local delay=p.delay or 0;local horizon=math.min(.9,delay+(p.life or .9))
 local vx,vy=(goal.x-here.x)*speed/math.max(1,n),(goal.y-here.y)*speed/math.max(1,n)
 local cuts={delay,math.max(delay,reaction),math.max(delay,reaction+walk),horizon};table.sort(cuts)
 local last=delay;local result=99999
 for _,t in ipairs(cuts)do t=math.min(horizon,t)
  if t>last then
   local moved=math.min(walk,math.max(0,last-reaction));local ux,uy=here.x+vx*moved,here.y+vy*moved
   local px,py=p.loc.x+p.v.x*math.max(0,last-delay),p.loc.y+p.v.y*math.max(0,last-delay)
   local walking=last>=reaction and last<reaction+walk
   local clearance=Closest(ux-px,uy-py,(walking and vx or 0)-p.v.x,(walking and vy or 0)-p.v.y,t-last)
   result=math.min(result,clearance);last=t
  end
 end
 return result-p.radius
end
-- Read-only swept-walk validation used by other local hazard exits. This
-- reuses the same visible packets, turn allowance and collision calculation.
function X.SafeWalk(b,p,readPackets)
 if not Own(b)or not Point(p)then return false end
 local s=X.Update(b,readPackets);if not s then return true end
 for _,packet in ipairs(s.projectiles)do if Clearance(b,packet,p)<0 then return false end end
 return true
end
function X.Goal(b,destination,valid,readPackets)
 local s=X.Update(b,readPackets);if not s then return nil end
 if b:IsInvulnerable()or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()
  or b:IsStunned()or b:IsRooted()or b:IsHexed()or b:NumQueuedActions()>0
  or b:HasModifier('modifier_bloodseeker_rupture')or b:HasModifier('modifier_batrider_flaming_lasso')then return nil end
 local now=DotaTime();local here=b:GetLocation();local threat,eta
 for _,p in ipairs(s.projectiles)do
  local hit,t=CurrentThreat(b,p,destination)
  if hit and(not eta or t<eta)then threat=p;eta=t end
 end
 if not threat then
  if s.goal and now<(s.untilTime or -1)and D(here,s.goal)>50 and valid(s.goal)then
   for _,p in ipairs(s.projectiles)do
    local dot=(here.x-p.loc.x)*p.v.x+(here.y-p.loc.y)*p.v.y
    if(p.key==s.key or p.caster==s.caster and p.name==s.name)and dot>0 then return s.goal end
   end
  end
  s.goal=nil;return nil
 end
 if s.goal and now<(s.untilTime or -1)and valid(s.goal)and D(here,s.goal)>50 then
  local clear=true;for _,p in ipairs(s.projectiles)do if Clearance(b,p,s.goal)<0 then clear=false;break end end
  if clear then return s.goal end
 end
 local speed=math.sqrt(threat.v.x*threat.v.x+threat.v.y*threat.v.y);local nx,ny=-threat.v.y/speed,threat.v.x/speed
 local offset=(here.x-threat.loc.x)*nx+(here.y-threat.loc.y)*ny
 local best,score
 local function Pick(q)
  if valid(q)then
   local clear=99999;for _,p in ipairs(s.projectiles)do clear=math.min(clear,Clearance(b,p,q))end
   if clear>=0 then
    local value=math.min(80,clear)*.2-D(here,q)*.3-(destination and D(q,destination)*.05 or 0)
    if not score or value>score then best=q;score=value end
   end
  end
 end
 for _,side in ipairs({offset>=0 and 1 or -1,offset>=0 and -1 or 1})do
  local need=math.max(100,threat.radius-side*offset+35)
  for _,step in ipairs({need,250,340})do
   if step<=400 and step/b:GetCurrentMovementSpeed()<eta+.1 then
    for _,forward in ipairs({0,70,-70})do Pick(Vector(here.x+nx*side*step+threat.v.x/speed*forward,here.y+ny*side*step+threat.v.y/speed*forward,here.z))end
   end
  end
 end
 if not best then for _,q in ipairs(require(GetScriptDirectory()..'/FuncLib/systems/local_evasion').FallbackPoints(b,400))do
  if D(here,q)/b:GetCurrentMovementSpeed()<eta+.1 then Pick(q)end
 end end
 if best then
  s.goal=best;s.key=threat.key;s.caster=threat.caster;s.name=threat.name;s.untilTime=now+math.min(.95,eta+.15)
  if now>=(s.logNext or -999)then s.logNext=now+1;print('[LINEAR_EVASION] t='..now..' pid='..b:GetPlayerID()..' ability='..threat.name..' phase=local_exit eta='..eta)end
  return best
 end
 return nil
end
return X
