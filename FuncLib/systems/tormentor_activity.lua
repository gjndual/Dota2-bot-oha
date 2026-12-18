-- Observation only: a native mode number is not proof of a Tormentor task.
-- No movement, cancellation, target assignment or hidden-enemy reads.
local X={};local seen={}
local function Valid(u)return u and not u:IsNull()and u:IsAlive()end
local function Boss(u)return Valid(u)and u:CanBeSeen()and u:GetUnitName()=='npc_dota_miniboss'end
local function Distance(a,c)
 if not a or not c then return math.huge end
 local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)
end
function X.Assess(b)
 if not Valid(b)or not b:IsHero()or b:IsIllusion()or b.isBear
  or b:HasModifier('modifier_arc_warden_tempest_double')or b:HasModifier('modifier_meepo_divided_we_stand')then return false,'not_real_body'end
 if DotaTime()<(b._tormentorRestUntil or-1)then return false,'yielded_attempt_rest'end
 local watcher=b._watcherPass
 if watcher and DotaTime()<(watcher.deadline or -1)then return false,'passing_watcher_capture'end
 local attack=b:GetAttackTarget()
 if Boss(attack)and Distance(b:GetLocation(),attack:GetLocation())<=math.max(600,b:GetAttackRange()+200)then return true,'actual_boss_attack'end
 local task=b._tormentorWindow
 if task and not task.finished and DotaTime()<task.deadline and task.members[b:GetPlayerID()]and Boss(task.target)and Distance(b:GetLocation(),task.target:GetLocation())<2200 then return true,'bounded_shared_boss_window'end
 local mode=b:GetActiveMode()
 if mode~=BOT_MODE_SIDE_SHOP and mode~=BOT_MODE_WATCHER then return false,'other_mode'end
 local ability=b.GetCurrentActiveAbility and b:GetCurrentActiveAbility()
 if ability and ability:GetName()=='ability_lamp_use'then return false,'watcher_channel'end
 local target=b.GetTarget and b:GetTarget()
 if Valid(target)and target:GetUnitName()=='npc_dota_lantern'then return false,'watcher_target'end
 if Boss(target)and Distance(b:GetLocation(),target:GetLocation())<2200 then return true,'visible_boss_approach'end
 local now=DotaTime();local spawn=GetGameMode()==23 and 450 or 900
 if now<spawn then return false,'before_boss_spawn'end
 -- A short per-team observation cache avoids scanning neutrals for every caller.
 -- A cached handle is revalidated for visibility and life on every use.
 local team=b:GetTeam();local s=seen[team]
 if not s or now<s.at or now-s.at>=.25 then
  s={at=now};seen[team]=s
  for _,u in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS)or{})do if Boss(u)then s.boss=u;break end end
 end
 if Boss(s.boss)and Distance(b:GetLocation(),s.boss:GetLocation())<1600 then return true,'native_mode_near_visible_boss'end
 return false,'native_mode_without_boss_evidence'
end
function X.Active(b)
 local active,reason=X.Assess(b)
 if b and GetBot and b==GetBot()and(b:GetActiveMode()==BOT_MODE_WATCHER or b:GetActiveMode()==BOT_MODE_SIDE_SHOP)then
  local now=DotaTime();local s=b._tormentorObservation
  if not s or now>=(s.next or -1)then
   b._tormentorObservation={reason=reason,next=now+5}
   print('[TORMENTOR_CONTEXT] t='..now..' pid='..b:GetPlayerID()..' mode='..b:GetActiveMode()..' active='..tostring(active)..' reason='..reason)
  end
 end
 return active
end
return X
