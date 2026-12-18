-- Reject blind contact landings on a visible Black Hole channeler. This is
-- a caster-contact guard, NOT a guessed Black Hole center or full AoE detector.
-- No movement orders, hidden coordinates, task timers or global danger zones.
local X={}
local points={item_blink=true,item_overwhelming_blink=true,item_swift_blink=true,item_arcane_blink=true,
 antimage_blink=true,queenofpain_blink=true,faceless_void_time_walk=true,storm_spirit_ball_lightning=true,
 morphling_waveform=true,void_spirit_astral_step=true}
local entities={phantom_assassin_phantom_strike=true,riki_blink_strike=true}
local function D(a,c)local x,y=a.x-c.x,a.y-c.y;return math.sqrt(x*x+y*y)end
local function V(u)return u and not u:IsNull()and u:IsAlive()end
function X.Block(b,a,action,target)
 local owner=GetBot()
 if not owner or not V(b)or not a or a:IsNull()or type(action)~='string'
  or b~=owner and(b:GetTeam()~=owner:GetTeam()or b:GetPlayerID()~=owner:GetPlayerID())
  or b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()then return false end
 local name=a:GetName();local p
 if points[name]and action:find('OnLocation',1,true)then
  if target and target.x then p=target end
 elseif entities[name]and action:find('OnEntity',1,true)and V(target)then p=target:GetLocation()end
 if not p then return false end
 local now=DotaTime();local cache=b._channelContactScan
 if not cache or now<cache.at or now>=cache.next then
  cache={at=now,next=now+.12,casters={}};b._channelContactScan=cache
  for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
   if V(e)and e:GetTeam()~=b:GetTeam()and e:CanBeSeen()and not e:IsIllusion()and e:IsChanneling()then
    local ability=e:GetCurrentActiveAbility()
    if ability and not ability:IsNull()and ability:GetName()=='enigma_black_hole'then cache.casters[#cache.casters+1]=e end
   end
  end
 end
 for _,e in ipairs(cache.casters)do
  -- Re-check live visibility/channel before using even this short-lived cache.
  if V(e)and e:CanBeSeen()and e:IsChanneling()then
   local active=e:GetCurrentActiveAbility()
   if active and not active:IsNull()and active:GetName()=='enigma_black_hole'then
    local q=e:GetLocation();local before,after=D(b:GetLocation(),q),D(p,q)
    if after<200 and after<before-50 then
     if now>=(b._channelContactLog or -999)then b._channelContactLog=now+.8
      print('[CHANNEL_CONTACT] t='..now..' pid='..b:GetPlayerID()..' spell='..name..' caster='..e:GetUnitName()..' phase=blind_contact_landing_rejected')
     end
     return true
    end
   end
  end
 end
 return false
end
return X
