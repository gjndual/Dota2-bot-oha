-- Opportunistic stack within the existing farm owner. No separate roam controller.
-- Only current-map corridors supported by real attack/HP/stack-credit sequences.
-- A completed movement window is NOT reported as a successful spawn/stack.
local X={};local claims={}
local Guard=require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u.isBear
 and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local routes={
 {id='radiant_inner_south',team=2,center=Vector(186,-5197,264),entry=Vector(838,-5042,256),second=55,
  path={Vector(1226,-4924,256),Vector(1566,-4832,256),Vector(1894,-4901,256)},source='9086099184:295..301'},
 {id='dire_inner_north',team=3,center=Vector(-852,4940,265),entry=Vector(-874,4545,256),second=54,
  path={Vector(-836,4252,256),Vector(-906,3926,256),Vector(-1363,3811,256)},source='9088199983:294..301'}
}
local function Trace(b,s,reason)
 print('[CAMP_STACK] t='..DotaTime()..' pid='..b:GetPlayerID()..' camp='..s.route.id..' round='..s.round..' phase='..reason)
end
local function Finish(b,why)
 local s=b._campStack;if not s then return end
 local key=s.route.id..':'..s.round;local c=claims[key]
 if c and c.pid==b:GetPlayerID()then c.finished=true;c.untilTime=s.spawn+4 end
 Trace(b,s,why);b._campStack=nil;b._campStackRetry=DotaTime()+8
end
function X.OnEnd(b)Finish(b,'mode_released')end
local function Unsafe(b,Fu)
 if not Body(b)or Guard.BaseHold(b)or b:IsInvulnerable()or b:GetHealth()/math.max(1,b:GetMaxHealth())<.7
  or b:WasRecentlyDamagedByAnyHero(4)or Fu.IsRetreating(b)or Fu.IsDefending(b)
  or b._watcherPass and DotaTime()<(b._watcherPass.deadline or -1)
  or b._lanePull and DotaTime()<(b._lanePull.deadline or -1)
  or b._guardTravel or b._guardBaseArea or b._counterTask
  or b._battleExit and DotaTime()<(b._battleExit.untilTime or -1)
  or b._earlyLotus and b._earlyLotus.active or b._wisdomOnce and b._wisdomOnce.active
  or b._cliffPending and DotaTime()<(b._cliffPending.at or -999)+1.4
  or b._wardRoutePending and DotaTime()<(b._wardRoutePending.at or -999)+1.5
  or b._cliffAttack and DotaTime()<(b._cliffAttack.deadline or -1)
  or b._outpostTask and b._outpostTask.active
  or b._opportunity and DotaTime()<(b._opportunity.deadline or -1)
  or b._escapeHandoff and DotaTime()<(b._escapeHandoff.untilTime or -1)
  or b:HasModifier('modifier_bloodseeker_rupture')or b:HasModifier('modifier_teleporting')then return true end
 for _,e in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
  if Body(e)and e:CanBeSeen()then return true end
 end
 return false
end
local function Protected(b)return b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsRooted()or b:NumQueuedActions()>0 end
function X.Desire(b,res,Fu)
 if not b._campStack then return res end
 if res<=.15 or Unsafe(b,Fu)then Finish(b,'higher_priority_or_unsafe');return res end
 if DotaTime()>b._campStack.spawn+2 then Finish(b,'spawn_window_finished_unconfirmed');return res end
 return math.max(res,.46)
end
-- Reserve only the economic clearing callbacks for the existing farm owner.
-- Urgent combat/escape/TP/channel handling remains outside and before this gate.
function X.Reserve(b,Fu)
 if b._lanePull then return require(GetScriptDirectory()..'/FuncLib/systems/lane_pull').Reserve(b,Fu)end
 local s=b._campStack;if not s then return false end
 if b:GetActiveMode()~=BOT_MODE_FARM or Unsafe(b,Fu)then Finish(b,'optional_actions_owner_released');return false end
 if DotaTime()>s.spawn+2 then Finish(b,'spawn_window_finished_unconfirmed');return false end
 return true
end
local function Start(b,camp,Fu)
 local now=DotaTime();local limit=GetGameMode()==23 and 720 or 1200
 if now<120 or now>limit or now<(b._campStackRetry or -1)or Unsafe(b,Fu)or Protected(b)
  or b:GetActiveMode()~=BOT_MODE_FARM or not camp or not camp.cattr or not camp.cattr.location then return end
 local round=math.floor(now/60);local sec=now%60
 if sec<52 or sec>55.3 or b._campStackLastRound==round then return end
 for key,c in pairs(claims)do if now>c.untilTime then claims[key]=nil end end
 for _,r in ipairs(routes)do
  if r.team==b:GetTeam()and D(camp.cattr.location,r.center)<120 and D(b:GetLocation(),r.entry)<325
   and sec>=52 and sec<=r.second+.3 then
   local clear=true;for _,p in ipairs(r.path)do if not IsLocationPassable(p)then clear=false end end
   if not clear or Fu.Site.IsCampDangerous(b,camp)then return end
   local target,total,pack=nil,0,{}
   for _,u in ipairs(b:GetNearbyNeutralCreeps(900)or{})do
    if V(u)and u:CanBeSeen()and u:GetTeam()==4 and u:GetUnitName():find('^npc_dota_neutral_')and D(u:GetLocation(),r.center)<450 then
     pack[#pack+1]=u;total=total+u:GetHealth()
     if not target or u:GetHealth()>target:GetHealth()then target=u end
    end
   end
   if not target or #pack<2 or GetUnitToUnitDistance(b,target)>b:GetAttackRange()+160 then return end
   -- Prefer collecting a camp that is actually clearable before the next spawn.
   local dps=target:GetActualIncomingDamage(b:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)/math.max(.3,b:GetSecondsPerAttack())
   if total<dps*math.max(1,59-sec)then return end
   local id=b:GetPlayerID();local key=r.id..':'..round;local old=claims[key]
   if old and old.untilTime>now and(old.pid~=id or old.finished)then return end
   for i=1,5 do local a=GetTeamMember(i)
    if a~=b and Body(a)and a:GetActiveMode()==BOT_MODE_FARM and a:GetHealth()/math.max(1,a:GetMaxHealth())>=.7 then
     local d=D(a:GetLocation(),r.entry);local mine=D(b:GetLocation(),r.entry)
     if d<mine-20 or math.abs(d-mine)<=20 and a:GetPlayerID()<id then return end
    end
   end
   local s={route=r,round=round,spawn=(round+1)*60,target=target,hp=target:GetHealth(),step=1,
    started=now,progress=now,best=math.huge,nextOrder=0,phase=sec<r.second-.25 and'prepare'or'attack',pack=pack}
   b._campStack=s;b._campStackLastRound=round;claims[key]={pid=id,untilTime=s.spawn+4};Trace(b,s,s.phase=='prepare'and'prepare_intent'or'attack_intent')
   return s
  end
 end
end
function X.Think(b,camp,Fu)
 local s=b._campStack or Start(b,camp,Fu);if not s then return false end
 local now=DotaTime()
 if Unsafe(b,Fu)then Finish(b,'unsafe_release');return false end
 if now>s.spawn+2 then Finish(b,'spawn_window_finished_unconfirmed');return false end
 local alivePack=false;for _,u in ipairs(s.pack)do if V(u)then alivePack=true;break end end
 if not alivePack then Finish(b,'old_pack_dead');return false end
 if Protected(b)then return true end
 if s.phase=='prepare'then
  if not V(s.target)or not s.target:CanBeSeen()then Finish(b,'target_lost');return false end
  -- Already at this camp under the farm owner: reserve a few seconds of
  -- clearing actions before the empirical attack second, not a long rotation.
  if now<s.spawn-60+s.route.second-.25 then
   if now>=s.nextOrder then b:Action_MoveToLocation(s.route.entry);s.nextOrder=now+.3 end
   return true
  end
  s.phase='attack';s.started=now;s.hp=s.target:GetHealth();s.nextOrder=0;Trace(b,s,'attack_intent')
 end
 if s.phase=='attack'then
  if not V(s.target)or not s.target:CanBeSeen()then Finish(b,'target_lost');return false end
  if s.target:GetHealth()<s.hp or s.target:GetAttackTarget()==b then
   s.phase='pull_out';s.progress=now;Trace(b,s,'actual_aggro_or_hp_loss')
  elseif now-s.started>1.6 then Finish(b,'aggro_timeout');return false
  elseif now>=s.nextOrder then
   b:Action_AttackUnit(s.target,true);s.nextOrder=now+.6;return true
  else return true end
 end
 local goal=s.route.path[s.step];local d=D(b:GetLocation(),goal)
 if d<140 and s.step<#s.route.path then s.step=s.step+1;goal=s.route.path[s.step];d=D(b:GetLocation(),goal);s.best=math.huge end
 if d<s.best-45 then s.progress=now;s.best=d end
 if d<140 and s.step==#s.route.path then return true end
 if now-s.progress>2.5 then Finish(b,'path_no_progress');return false end
 if now>=s.nextOrder then b:Action_MoveToLocation(goal);s.nextOrder=now+.3 end
 return true
end
return X
