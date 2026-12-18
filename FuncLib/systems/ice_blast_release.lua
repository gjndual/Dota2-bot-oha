-- Owner-local physical projectile lifecycle; an order is never called a hit.
local X={}
local Aim=require(GetScriptDirectory()..'/FuncLib/systems/ice_blast_tactics')
local MAIN='ancient_apparition_ice_blast'
local RELEASE='ancient_apparition_ice_blast_release'
local function point(p)return Vector(p.x,p.y,p.z or 0)end
local function phase(b,s,name)
 if s.phase==name then return end;s.phase=name;s.changed=DotaTime()
 print(string.format('[ICE_BLAST] t=%.3f pid=%d seq=%d phase=%s',DotaTime(),b:GetPlayerID(),s.seq,name))
end
local function owned(b,a,p)
 return p and p.ability and not p.ability:IsNull()and p.ability:GetName()==MAIN
  and(p.caster==b or p.ability==a)and p.handle~=nil and Aim.Point(p.location)
end
local function projectiles(b,a)
 local out={}
 for _,p in pairs(GetLinearProjectiles()or{})do if owned(b,a,p)then out[p.handle]=p end end
 return out
end
local function archive(b,s)
 local list=b._iceBlastHistory or{};b._iceBlastHistory=list
 list[#list+1]=s;while #list>3 do table.remove(list,1)end
 if not s.done then b._iceBlastHasArchivedFlight=true end
end
function X.RecordAccepted(b,a,action,goal)
 if not b or b~=GetBot()or b:IsIllusion()or not a or a:IsNull()then return end
 local name=a:GetName();local now=DotaTime()
 if name==MAIN and action:find('OnLocation',1,true)and Aim.Point(goal)then
  local old=b._iceBlastShot
  if old then
   if not old.ballKey then old.done=true;phase(b,old,'superseded_unresolved')end
   archive(b,old)
  end
  b._iceBlastSequence=(b._iceBlastSequence or 0)+1
  local ignored={};for key in pairs(projectiles(b,a))do ignored[key]=true end
  local s={seq=b._iceBlastSequence,ability=a,goal=point(goal),origin=point(b:GetLocation()),
   profile=Aim.Profile(a),requested=now,ignored=ignored,queued=action:find('Queue',1,true)~=nil,
   preferred=b:GetTarget(),beforeDebuff={},effects={},overlaps={}}
  for _,t in ipairs(Aim.Enemies(b))do s.beforeDebuff[t:GetPlayerID()]=t:HasModifier('modifier_ice_blast')end
  b._iceBlastShot=s;b._iceBlastObservedAt=nil;phase(b,s,'launch_order_accepted')
 elseif name==RELEASE then
  local s=b._iceBlastShot
  if s and not s.releaseRequested then s.releaseRequested=now
     local dt=now-(s.lastTraceAt or now)
     if s.lastTrace and s.lastVelocity and dt>.2 then
      local q,v=s.lastTrace,s.lastVelocity
      s.releaseEstimate=Vector(q.x+v.x*dt,q.y+v.y*dt,q.z)
     end
     s.releaseAttempts=(s.releaseAttempts or 0)+1;phase(b,s,'release_order_accepted')end
 end
end
local function observeOne(b,s,ps,release)
 local now=DotaTime()
 if s.done then return end
 if not s.ability or s.ability:IsNull()or b:GetAbilityByName(MAIN)~=s.ability then
  s.done=true;phase(b,s,'ability_replaced_unresolved');return
 end
 if s.ballKey then
  local ball=ps[s.ballKey]
  if ball then
   s.lastBall=point(ball.location);s.lastBallAt=now
   if Aim.Distance(ball.location,s.endpoint)<=180 then
    if s.endpointEstimated then phase(b,s,'estimated_release_region_ball_observed')
    else s.regionObserved=true;phase(b,s,'release_region_ball_observed')end
   end
   local r=Aim.Radius(s.profile,s.origin,s.endpoint)
   for _,t in ipairs(Aim.Enemies(b))do
    local id=t:GetPlayerID()
    if Aim.Distance(t:GetLocation(),ball.location)<=300 then s.pathOverlap=true end
    if Aim.Distance(t:GetLocation(),s.endpoint)<=r then s.overlaps[id]=true end
    if s.beforeDebuff[id]==false and t:HasModifier('modifier_ice_blast')and not s.effects[id]then
     s.effects[id]=true
     -- Modifier API gives no source or burst damage attribution. Native event
     -- evidence must separate path debuff/DOT from actual explosion damage.
     print(string.format('[ICE_BLAST] t=%.3f pid=%d seq=%d phase=new_debuff_unattributed target=%d region_overlap=%s',
      now,b:GetPlayerID(),s.seq,id,tostring(s.overlaps[id]or false)))
    end
   end
  elseif now-(s.lastBallAt or s.releaseConfirmed)>.2 then
   s.done=true;phase(b,s,s.regionObserved and'projectile_arrival_observed' or'projectile_ended_unobserved')
  end
  return
 end
 if not b:IsAlive()then s.done=true;phase(b,s,'caster_died_before_release');return end
 if not s.tracerKey then
  if release and not release:IsHidden()then
   for key,p in pairs(ps)do if not s.ignored[key]then
    s.tracerKey=key;s.launchConfirmed=now;s.trace=p;phase(b,s,'tracer_observed');break
   end end
  end
  if not s.tracerKey and now-s.requested>(s.queued and 8 or s.profile.cast+1.2)then
   s.done=true;phase(b,s,'launch_unobserved');return
  end
 end
 if s.tracerKey then
  local trace=ps[s.tracerKey]
  if trace then
   s.trace=trace;s.lastTraceAt=now;s.lastTrace=point(trace.location);s.lastVelocity=trace.velocity and point(trace.velocity)
   local radius=Aim.Radius(s.profile,s.origin,trace.location)
   if not s.goalRegionEntered and Aim.Distance(trace.location,s.goal)<=radius then
    s.goalRegionEntered=now;phase(b,s,'planned_area_entered')
   end
   local v=trace.velocity
   if v and(s.goal.x-trace.location.x)*v.x+(s.goal.y-trace.location.y)*v.y<=0 and not s.goalPassed then
    s.goalPassed=now;phase(b,s,'planned_region_passed')
   end
  end
  -- The old tracer can remain in the same frame that release becomes hidden.
  -- A new owned projectile handle is the physical release receipt.
  if s.releaseRequested or release and release:IsHidden()then
   for key,p in pairs(ps)do
    if key~=s.tracerKey and not s.ignored[key]then
     s.ballKey=key;s.releaseConfirmed=now;s.endpoint=s.releaseEstimate or s.lastTrace or s.goal;s.endpointEstimated=s.releaseEstimate~=nil
     s.lastBall=point(p.location);s.lastBallAt=now;phase(b,s,'release_projectile_observed');break
    end
   end
  end
  if not s.ballKey and not trace and now-(s.lastTraceAt or s.launchConfirmed)>.5 then
   if release and not release:IsHidden()then
    phase(b,s,'tracer_not_currently_observed')
   else
    s.done=true;phase(b,s,s.releaseRequested and'release_unobserved' or'tracer_and_release_unobserved')
   end
  end
 end
 if now-s.requested>26 then s.done=true;phase(b,s,'observation_timeout_unresolved')end
end
function X.Observe(b)
 if not b or b~=GetBot()or b:IsNull()or b:IsIllusion()then return end
 local current=b._iceBlastShot;local history=b._iceBlastHistory
 if not current and not b._iceBlastHasArchivedFlight then return end
 if b._iceBlastObservedAt==DotaTime()then return end;b._iceBlastObservedAt=DotaTime()
 local a=b:GetAbilityByName(MAIN)
 local ps=a and not a:IsNull()and projectiles(b,a)or{}
 local r=b:GetAbilityByName(RELEASE)
 if current then observeOne(b,current,ps,r);if current.done then archive(b,current);b._iceBlastShot=nil end end
 local active=false
 for _,s in ipairs(history or{})do if not s.done then observeOne(b,s,ps,r);if not s.done then active=true end end end
 -- Keep the last three diagnostics but avoid global projectile scans every frame.
 b._iceBlastHasArchivedFlight=active
end
function X.AtGoal(b,r,goal)
 X.Observe(b)
 local s=b and b._iceBlastShot
 if not s or s.done or s.releaseRequested or not s.trace then return false end
 if not r or r:IsNull()or r:IsHidden()or not r:IsFullyCastable()then return false end
 if DotaTime()-(s.lastTraceAt or-1)>.2 then
  -- An owned tracer can leave the public projectile query/FOW. Its native
  -- auxiliary still being active is NOT proof that the tracer has ended.
  if not s.lastTrace or not s.lastVelocity then return false end
  local dt=DotaTime()-s.lastTraceAt;local q=s.lastTrace;local v=s.lastVelocity
  local estimate={location=Vector(q.x+v.x*dt,q.y+v.y*dt,q.z),velocity=v}
  return Aim.ReleaseNow(b,s,estimate)
 end
 return Aim.ReleaseNow(b,s,s.trace)
end
function X.Try(b)
 X.Observe(b)
 local s=b and b._iceBlastShot
 if not s or not b:IsAlive()then return false end
 local r=b:GetAbilityByName(RELEASE)
 if s.releaseRequested and r and not r:IsHidden()and s.trace
  and DotaTime()-s.releaseRequested>.35 then
  s.releaseRequested=nil;phase(b,s,'release_not_executed_retry')
 end
 if s.releaseRequested then return false end
 -- Current Bot primitives (immediate, queue and push) did not execute the
 -- auxiliary during native silence. Wait and retain the ray, then retry after
 -- silence; do not force a server cast or create a blocked queue.
 -- Preserve every own channel/queue/cast; never clear actions to release.
 if b:IsSilenced()or b:IsStunned()or b:IsHexed()or b:IsNightmared()or b:IsChanneling()
  or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 or b:IsInvulnerable()and not b:HasModifier('modifier_fountain_invulnerability')
  or b:HasModifier('modifier_ringmaster_the_box_buff')then return false end
 if DotaTime()<(s.nextTry or-1)or not X.AtGoal(b,r)then return false end
 s.nextTry=DotaTime()+.1
 b:Action_UseAbility(r)
 return s.releaseRequested~=nil
end
return X
