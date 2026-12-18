-- Ownership for a cohort whose native Roshan mode has actually started.
-- Never orders an ally or starts from a mere desire query. Only a fixed short
-- join lease and measured progress can defer a new optional task or rally.
local X={revision=2}
local Guard=require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Body(a)return V(a)and a:IsHero()and not a:IsIllusion()and not a.isBear and not a:HasModifier('modifier_arc_warden_tempest_double')end
function X.End(b,why)
 local w=b and b._roshanWindow;if not w then return end
 w.finished=true
 for _,a in ipairs(w.bodies or{})do if a._roshanWindow==w then a._roshanWindow=nil;a._roshanCohortRestUntil=DotaTime()+(w.rest or 12)end end
 print('[ROSHAN_COHORT] t='..DotaTime()..' phase=release reason='..tostring(why)..' noAllyOrders=true')
end
function X.Valid(b)
 local w=b and b._roshanWindow
 return w and not w.finished and DotaTime()<w.deadline and V(w.target)and w.target:CanBeSeen()
  and w.members[b:GetPlayerID()]and Body(b)and GetUnitToUnitDistance(b,w.target)<=2200 or false
end
function X.Begin(b,boss,capacity,profile)
 if b~=GetBot()or not Body(b)or not V(boss)or not boss:CanBeSeen()or not capacity or not capacity.ready or not capacity.members[b:GetPlayerID()]then return false end
 if DotaTime()<(b._roshanCohortRestUntil or-1)then return false end
 if X.Valid(b)and b._roshanWindow.target==boss then return true end
 if b._roshanWindow then X.End(b,'expired_mode_reentry');return false end
 local now=DotaTime();local bodies={};local members={}
 for i=1,5 do local a=GetTeamMember(i)
  if Body(a)and a:GetTeam()==b:GetTeam()and capacity.members[a:GetPlayerID()]then
   if a:GetHealth()<a:GetMaxHealth()*.6 or a:IsInvulnerable()or a:IsChanneling()or a:IsUsingAbility()or a:IsCastingAbility()or a:IsStunned()or a:IsHexed()or a:IsDisarmed()or a:WasRecentlyDamagedByAnyHero(2)
    or a._guardTravel or a._guardBaseArea or a._counterTask or Guard.Other(a,'roshan')or a:HasModifier('modifier_teleporting')then return false end
   local other=a._roshanWindow;if other and not other.finished and now<other.deadline then return false end
   bodies[#bodies+1]=a;members[a:GetPlayerID()]=true
  end
 end
 if #bodies~=capacity.count then return false end
 local w={target=boss,bodies=bodies,members=members,started=now,rest=profile.id=='turbo'and 12 or 20,hardDeadline=now+(profile.id=='turbo'and 90 or 120),deadline=now+8,bestHP=boss:GetHealth(),bestDistance={}}
 for _,a in ipairs(bodies)do w.bestDistance[a:GetPlayerID()]=GetUnitToUnitDistance(a,boss);a._roshanWindow=w end
 print('[ROSHAN_COHORT] t='..now..' phase=native_start pid='..b:GetPlayerID()..' members='..#bodies..' joinDeadline='..w.deadline..' hardDeadline='..w.hardDeadline..' noAllyOrders=true')
 return true
end
function X.Refresh(b,boss,capacity,profile)
 if b~=GetBot()then return false end
 if not X.Valid(b)then
  if b._roshanWindow then X.End(b,'lease_or_boss_lost');return false end
  if b:GetActiveMode()~=BOT_MODE_ROSHAN or not X.Begin(b,boss,capacity,profile)then return false end
 end
 local w=b._roshanWindow;local now=DotaTime()
 if not capacity or not capacity.ready or capacity.count~=#w.bodies then X.End(b,'cohort_assessment_changed');return false end
 for _,a in ipairs(w.bodies)do if not capacity.members[a:GetPlayerID()]or a._roshanWindow~=w then X.End(b,'cohort_member_ownership_changed');return false end end
 for _,a in ipairs(w.bodies)do if not Body(a)or a:GetHealth()<a:GetMaxHealth()*.35 or a:WasRecentlyDamagedByAnyHero(2)
  or a._guardTravel or a._guardBaseArea or a._counterTask or Guard.Other(a,'roshan')then X.End(b,'member_emergency');return false end end
 local hp=boss:GetHealth();local id=b:GetPlayerID();local dist=GetUnitToUnitDistance(b,boss)
 local progress=hp<w.bestHP-50 or dist<(w.bestDistance[id]or dist)-160
 if progress then w.bestHP=math.min(w.bestHP,hp);w.bestDistance[id]=math.min(w.bestDistance[id]or dist,dist);w.deadline=math.min(w.hardDeadline,now+(profile.id=='turbo'and 12 or 18))end
 if now>=w.hardDeadline then X.End(b,'absolute_timeout');return false end
 return true
end
return X
