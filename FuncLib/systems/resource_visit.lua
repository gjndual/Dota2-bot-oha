-- Team-wide bounded ownership for existing early resource windows. No movement/task selection.
local X={}
local function Alive(b)return b and not b:IsNull()and b:IsAlive()end
local function Clear(s,reason)
 s.owner,s.actor,s.candidate,s.leaseUntil=nil,nil,nil,nil;s.retryAt=DotaTime()+.4;s.reason=reason
 if s.attempts>=2 then s.done=true;s.reason='attempt_limit'end
end
function X.Round(b,kind,round,deadline)
 local fort=GetAncient(b:GetTeam());if not fort or fort:IsNull()then return nil end
 local store=fort._ohaResourceVisits or{};fort._ohaResourceVisits=store
 local s=store[kind]
 if not s or round>s.round then s={round=round,deadline=deadline,attempted={},attempts=0};store[kind]=s end
 if round~=s.round then return nil end
 local now=DotaTime()
 if now>=s.deadline then s.done=true;s.owner,s.actor,s.candidate=nil,nil,nil;s.reason='window_closed'
 elseif s.owner and(not Alive(s.actor)or GetHeroDeaths(s.owner)~=s.deaths)then Clear(s,'owner_unavailable')end
 -- An alive owner with a stalled callback may still have a native move order.
 -- Never send another live hero until the owner explicitly releases its own order.
 -- The unchanged resource window is the final bound if its callback never returns.
 return s
end
function X.Acquire(b,kind,round,deadline,candidates)
 local s=X.Round(b,kind,round,deadline);if not s or s.done then return false end
 if not s.owner and DotaTime()>=(s.retryAt or -999)then
  local best
  for _,c in ipairs(candidates or{})do if Alive(c.bot)and c.bot:GetTeam()==b:GetTeam()and not s.attempted[c.pid]
   and(not best or c.score<best.score or c.score==best.score and c.pid<best.pid)then best=c end end
  if best then
   s.owner,s.actor,s.candidate=best.pid,best.bot,best;s.deaths=GetHeroDeaths(best.pid);s.attempted[best.pid]=true;s.attempts=s.attempts+1;s.leaseUntil=DotaTime()+3
   print('[RESOURCE_VISIT] t='..DotaTime()..' team='..b:GetTeam()..' kind='..kind..' round='..round..' phase=claimed pid='..best.pid..' attempt='..s.attempts)
  end
 end
 return s.owner==b:GetPlayerID()
end
function X.Owns(b,kind,round,deadline)
 local s=X.Round(b,kind,round,deadline);return s and not s.done and s.owner==b:GetPlayerID()or false
end
function X.Touch(b,kind,round,deadline)
 local s=X.Round(b,kind,round,deadline);if s and not s.done and s.owner==b:GetPlayerID()then s.leaseUntil=DotaTime()+3;return true end;return false
end
function X.Report(b,kind,round,deadline,complete,reason)
 local s=X.Round(b,kind,round,deadline);if not s or s.owner~=b:GetPlayerID()then return end
 if complete then s.done=true;s.owner,s.actor,s.candidate=nil,nil,nil;s.reason=reason else Clear(s,reason)end
 print('[RESOURCE_VISIT] t='..DotaTime()..' team='..b:GetTeam()..' kind='..kind..' round='..round..' phase='..(complete and'complete'or'failed')..' pid='..b:GetPlayerID()..' reason='..reason)
end
return X
