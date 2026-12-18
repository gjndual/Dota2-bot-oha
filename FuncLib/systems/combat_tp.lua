-- A local combat handoff gate shared by generic and coordinated TP entries.
local X={}
local closers={phantom_assassin_phantom_strike=true,antimage_blink=true,queenofpain_blink=true,
 item_blink=true,item_overwhelming_blink=true,item_swift_blink=true,item_arcane_blink=true,
 item_abyssal_blade=true,slark_pounce=true,faceless_void_time_walk=true}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
function X.Record(b,a,target)
 if not b or b~=GetBot()or not a then return end
 local n=a:GetName()
 local enemy=(type(target)=='table'or type(target)=='userdata')and target.IsHero and V(target)and target:IsHero()and target:GetTeam()~=b:GetTeam()
 if closers[n]or enemy then b._combatTPUntil=DotaTime()+1.6;b._combatTPSpell=n end
 -- A normal teleport landing may need a short local rescue handoff.
 if n=='item_tpscroll'then b._rescueTP={at=DotaTime(),source=b:GetLocation(),seen=false}end
end
local function ActiveExchange(b)
 -- The engine can switch modes before the nearby exchange actually ends.
 -- Require a visible real enemy and an active exchange, not merely proximity.
 local enemies=b:GetNearbyHeroes(1250,true,BOT_MODE_NONE) or {}
 if #enemies==0 then return false end
 local allies=b:GetNearbyHeroes(1000,false,BOT_MODE_NONE) or {}
 for _,e in ipairs(enemies)do
  if V(e) and e:CanBeSeen() and not e:IsIllusion() then
   local target=e:GetAttackTarget()
   if target==b then return true end
   for _,a in ipairs(allies)do
    if V(a) and a~=b and not a:IsIllusion() and GetUnitToUnitDistance(a,e)<=850
     and (target==a or a:GetAttackTarget()==e or a:WasRecentlyDamagedByAnyHero(2)) then return true end
   end
  end
 end
 return false
end
-- A guard assignment can be scored in another bot's context. Read live
-- combat evidence here, independently of who owns the current callback.
function X.FightingNearby(b)
 local t=b:GetAttackTarget()
 if V(t) and t:IsHero() and t:CanBeSeen() and t:GetTeam()~=b:GetTeam()
  and not t:IsIllusion() and GetUnitToUnitDistance(b,t)<1400 then return true end
 if b:WasRecentlyDamagedByAnyHero(3) then return true end
 return ActiveExchange(b)
end
function X.Allow(b,destination,urgent)
 if not b or b~=GetBot()or not destination then return true end
 local reason
 if GetUnitToLocationDistance(b,destination)<900 then reason='already_local'
 elseif not urgent then
  local t=b:GetAttackTarget()
  local mode=b:GetActiveMode()
  if DotaTime()<(b._combatTPUntil or -999)then reason='recent_combat_order'
  elseif (mode==BOT_MODE_ATTACK and X.FightingNearby(b))
   or (mode~=BOT_MODE_ATTACK and ActiveExchange(b))then reason='local_teamfight'
  elseif V(t)and t:IsHero()and t:CanBeSeen()and t:GetTeam()~=b:GetTeam()
   and GetUnitToUnitDistance(b,t)<=b:GetAttackRange()+180 then reason='close_combat' end
  -- Urgent survival TP remains the escape evaluator's responsibility.
  if mode==BOT_MODE_RETREAT or b:GetHealth()/math.max(1,b:GetMaxHealth())<.25 then reason=nil end
 end
 if not reason then return true end
 if DotaTime()>=(b._combatTPLogNext or -999)then b._combatTPLogNext=DotaTime()+2
  print('[COMBAT_TP] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=veto reason='..reason)end
 return false
end
return X
