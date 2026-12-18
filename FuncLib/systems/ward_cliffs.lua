-- Passing-only, bounded cliff vision opportunity; no movement/task/desire owner.
local X={}
local Spots=require(GetScriptDirectory()..'/FuncLib/data/ward_cliffs')
local P=require(GetScriptDirectory()..'/FuncLib/systems/ward_plan')
local I=require(GetScriptDirectory()..'/FuncLib/systems/inventory_reservation')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
function X.IsCliff(p)for _,s in ipairs(Spots)do if D(s.location,p)<220 then return true end end;return false end
local function Free(b,Fu)
 if b~=GetBot()or not V(b)or not b:IsHero()or b:IsIllusion()or Fu.IsMeepoClone(b)or b:HasModifier('modifier_arc_warden_tempest_double')
  or b:IsInvulnerable()or Fu.CanNotUseAction(b)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0
  or b:IsInvisible()or b:GetHealth()/math.max(1,b:GetMaxHealth())<.6 or b:WasRecentlyDamagedByAnyHero(4)
  or Fu.IsRetreating(b)or Fu.IsDefending(b)or Fu.IsGoingOnSomeone(b)or b._guardTravel or b._guardBaseArea
  or b._counterTask or b._facingCast or b._puckPlan or b._enigmaCombo or b._invokerPlan or b._darkSeerPlan
  or b._earlyLotus and b._earlyLotus.active or b._wisdomOnce and b._wisdomOnce.active
  or b._outpostTask and b._outpostTask.active or b:HasModifier('modifier_smoke_of_deceit')then return false end
 -- Passing vision cannot borrow the caster from an active team objective.
 if require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard').Other(b,'cliff')then return false end
 if I.Get(b)or b._wardRoutePending or require(GetScriptDirectory()..'/FuncLib/systems/base_execution').Active(b)
  or require(GetScriptDirectory()..'/FuncLib/systems/highground_guard').HasActiveThreat(b)
  or require(GetScriptDirectory()..'/FuncLib/systems/battle_safety').Exiting(b)then return false end
 if #(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})>0 then return false end
 local t=b:GetAttackTarget();return not(V(t)and(t:IsHero()or t:IsBuilding()))
end
local function Reserved(b,s)
 for n=1,5 do local a=GetTeamMember(n);local p=a and a._cliffPending
  if a~=b and p and DotaTime()-p.at<1.5 and p.spot.id==s.id then return true end
 end;return false
end
local function Confirm(b)
 local p=b._cliffPending;if not p then return end
 local now=DotaTime();local effect=p.kind=='gem'and not p.item:IsNull()and p.item:GetCooldownTimeRemaining()>p.cd+.1
  or p.kind~='gem'and P.Near(p.spot.location,p.kind,180)~=nil
 if effect or now-p.at>1.2 then
  local s=b._cliffDone or{};b._cliffDone=s;s[p.spot.id..p.kind]=now+(effect and(p.kind=='gem'and 25 or p.kind=='obs'and 360 or 420)or 6)
  print('[WARD_CLIFF] t='..now..' pid='..b:GetPlayerID()..' phase='..(effect and'effect_observed'or'no_effect_handoff')..' kind='..p.kind..' cliff='..p.spot.id)
  b._cliffPending=nil;I.Release(b,'cliff')
 end
end
function X.Try(b,Fu)
 Confirm(b)
 -- Keep the existing short executor at this same shared priority on non-scan frames.
 -- Otherwise the scan throttle falls through to ordinary item/skill queues.
 if b._cliffAttack and require(GetScriptDirectory()..'/FuncLib/systems/ward_attack').Think(b)then return true end
 local now=DotaTime();if now<30 or b._cliffPending or now<(b._cliffNext or -999)or not Free(b,Fu)then return false end
 b._cliffNext=now+.25
 local done=b._cliffDone or{};local here=b:GetLocation()
 for _,s in ipairs(Spots)do local d=D(here,s.location)
  if d<620 and not Reserved(b,s)then
   -- Only an already attackable, visible cliff ward can be hit while passing.
   for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMY_WARDS)or{})do
    if V(u)and u:CanBeSeen()and D(u:GetLocation(),s.location)<220
     and GetUnitToUnitDistance(b,u)<=math.max(0,b:GetAttackRange()-15)
     and require(GetScriptDirectory()..'/FuncLib/systems/gem').AttackWard(b,u)then return true end
   end
   for _,kind in ipairs({'gem','sentry','obs'})do
    if now>=(done[s.id..kind]or -999)then for slot=0,5 do local h=b:GetItemInSlot(slot)
     local isgem=kind=='gem'and h and not h:IsNull()and h:GetName()=='item_gem'and h:IsFullyCastable()
     if isgem or kind~='gem'and P.HasKind(h,kind)then
      local p=s.location;local range=isgem and h:GetCastRange()or P.Range(h);local legal=false
      if isgem then
       local radius=h:GetSpecialValueInt('active_radius');if radius<=0 then radius=300 end
       legal=range>0 and d<range+radius-35 and not IsLocationVisible(s.location)
       if legal and d>range-15 then p=here+Vector(s.location.x-here.x,s.location.y-here.y,0):Normalized()*math.max(0,range-15)end
      else
       legal=d<=range-20 and P.RouteScore(b,s,h)~=nil and not P.Near(s.location,kind,kind=='obs'and 900 or 850)
        and(kind~='obs'or not P.EnemySentry(s.location))
      end
      if legal and I.Reserve(b,slot,slot,'cliff',1.4)then
       if h:GetName()=='item_ward_dispenser'and h:GetToggleState()~=(kind=='obs')then
        b:Action_UseAbilityOnEntity(h,b);I.Release(b,'cliff');b._cliffNext=now+.4;return true
       end
       b._cliffPending={at=now,item=h,cd=h:GetCooldownTimeRemaining(),kind=kind,spot=s}
       b:Action_UseAbilityOnLocation(h,p)
       print('[WARD_CLIFF] t='..now..' pid='..b:GetPlayerID()..' phase=order kind='..kind..' cliff='..s.id)
       return true
      end
     end
    end end
   end
  end
 end
 return false
end
return X
