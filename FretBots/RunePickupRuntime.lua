--7.42 fallback for accepted Bot pickup orders that leave an actual rune at the feet.
-- Optional Fret server capability. Never routes, teleports, removes runes or grants gold.
local X={};local installed=false;local visits={};local hurt={};local errorsAt=-999
local E=require('bots/FuncLib/systems/log').emit
local function V(u)return u and not u:IsNull()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Body(h)
 if not V(h)or not h:IsAlive()or not h:IsRealHero()or h:IsIllusion()then return false end
 local id=h:GetPlayerOwnerID()
 return id>=0 and PlayerResource:GetSteamAccountID(id)==0
  and PlayerResource:GetSelectedHeroEntity(id)==h
end
local function Busy(h,now)
 if h:IsInvulnerable()or h:IsInvisible()or h:IsChanneling()or h:IsStunned()or h:IsHexed()
  or h:IsRooted()or h:IsCommandRestricted()or h:GetHealth()/math.max(1,h:GetMaxHealth())<.6
  or now<(hurt[h:GetPlayerOwnerID()]or -999)+2 then return true end
 local a=h:GetCurrentActiveAbility()
 if V(a)and a:IsInAbilityPhase()then return true end
 local t=h:GetAttackTarget();if V(t)and t:IsAlive()and D(t:GetAbsOrigin(),h:GetAbsOrigin())<900 then return true end
 -- Only visible local danger matters. This cannot search fog or start a fight.
 local foes=FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,800,
  DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,
  DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS,FIND_ANY_ORDER,false)
 return #foes>0
end
local function HumanNear(h,p)
 for id=0,23 do
  if PlayerResource:GetSteamAccountID(id)~=0 then
   local u=PlayerResource:GetSelectedHeroEntity(id)
   if V(u)and u:IsAlive()and u:GetTeamNumber()==h:GetTeamNumber()and D(u:GetAbsOrigin(),p)<600 then return true end
  end
 end
 return false
end
function X.Tick(now)
 if GameRules:State_Get()~=DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then visits={};return end
 local heroes={}
 for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
  if Body(h)then heroes[#heroes+1]=h end
 end
 local present={};local issued={}
 for _,r in ipairs(Entities:FindAllByClassname('dota_item_rune'))do
  if V(r)then
   local key=r:entindex();present[key]=true;local p=r:GetAbsOrigin();local best,dist
   for _,h in ipairs(heroes)do local d=D(h:GetAbsOrigin(),p)
    if d<=96 and(not dist or d<dist)and not Busy(h,now)and not HumanNear(h,p)then best,dist=h,d end
   end
   local old=visits[key]
   if not best then visits[key]=nil
   elseif not old or old.hero~=best or D(best:GetAbsOrigin(),old.origin)>96 or dist>(old.distance or dist)+24 then
    visits[key]={hero=best,origin=best:GetAbsOrigin(),since=now,distance=dist,retry=now+.15}
   elseif now>=old.retry and now-old.since>=.15 and not issued[best]then
    issued[best]=true
    -- Give the ordinary rune/item executor its first chance. Native PickupRune
    -- performs the real interaction and native team/bottle/rune settlement.
    old.retry=now+2;local id=best:GetPlayerOwnerID();local count=PlayerResource:GetRunePickups(id);old.pending={id=id,before=count,at=now}
    best:PickupRune(r)
    local gone=not V(r);local actual=PlayerResource:GetRunePickups(id)-count
    E('[RUNE742_RUNTIME] t='..GameRules:GetDOTATime(false,false)..' pid='..id..' rune='..key..' phase=native_order_effect_unconfirmed gone='..tostring(gone)..' pickupDelta='..actual..' distance='..dist)
   end
  end
 end
 for key,old in pairs(visits)do if not present[key]then
  if old.pending then local p=old.pending;local delta=PlayerResource:GetRunePickups(p.id)-p.before;E('[RUNE742_RUNTIME] t='..GameRules:GetDOTATime(false,false)..' pid='..p.id..' rune='..key..' phase='..(delta>0 and'pickup_count_confirmed'or'resource_gone_unattributed')..' pickupDelta='..delta)end
  visits[key]=nil
 end end
end
function X.Install()
 if installed then return true end
 local host=Entities:FindByName(nil,'dota_goodguys_fort');assert(V(host),'Rune fallback map anchor not ready')
 ListenToGameEvent('entity_hurt',function(e)
  local u=e.entindex_killed and EntIndexToHScript(e.entindex_killed)
  if Body(u)then hurt[u:GetPlayerOwnerID()]=GameRules:GetGameTime()end
 end,nil)
 host:SetContextThink('oha742NativeRunePickup',function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  local now=GameRules:GetGameTime();local ok,why=pcall(X.Tick,now)
  if not ok and now>=errorsAt then errorsAt=now+10;E('[RUNE742_RUNTIME_ERROR] '..tostring(why))end
  return .2
 end,.2)
 installed=true;return true
end
return X
