-- Local decisions for an available Riki mobility capability; never schedules a team task.
local X={}
local Safe=require(GetScriptDirectory()..'/FuncLib/systems/local_evasion')
local Fountain=require(GetScriptDirectory()..'/FuncLib/systems/fountain_safety')
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
function X.Ready(b,a)
 return a and not a:IsNull()and not a:IsHidden()and a:IsFullyCastable()
  and not(b:IsRooted()and bit.band(a:GetBehavior(),524288)~=0)
end
function X.IsEntity(u)
 local ok,valid=pcall(function()return type(u.IsNull)=='function'and V(u)end)
 return ok and valid
end
local function Enemies(b,Fu,enemies)
 local out={}
 for _,u in ipairs(enemies or b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if Fu.IsValidHero(u)and u:CanBeSeen()and not u:IsIllusion()and not Fu.IsSuspiciousIllusion(u)
   and not u:IsInvulnerable()then out[#out+1]=u end
 end
 return out
end
local function Clearance(point,enemies,Fu,delay)
 local distance=10000
 for _,u in ipairs(enemies)do
  distance=math.min(distance,D(point,Fu.GetCorrectLoc(u,delay or 0)or u:GetLocation()))
 end
 return distance
end
local function Landing(b,p)
 return p and not Fountain.Forbidden(b,p)and Safe.SafeLanding(b,p)
end
local function Candidate(b,u,range)
 return V(u)and u~=b and u:CanBeSeen()and not u:IsInvulnerable()
  and not u:HasModifier('modifier_teleporting')and D(b:GetLocation(),u:GetLocation())<=range-8
end
function X.BlinkEscape(b,a,Fu,enemies,allies)
 if not X.Ready(b,a)or not Fu.IsRetreating(b)then return nil end
 enemies=Enemies(b,Fu,enemies)
 if #enemies==0 or not b:WasRecentlyDamagedByAnyHero(3)and HP(b)>.45 then return nil end
 local home=GetAncient(b:GetTeam());if not V(home)then return nil end
 local here=b:GetLocation();local homeLoc=home:GetLocation();local range=a:GetCastRange()
 local clearance=Clearance(here,enemies,Fu,0)
 local candidates={}
 for _,u in ipairs(allies or b:GetNearbyHeroes(math.min(1600,range),false,BOT_MODE_NONE)or{})do candidates[#candidates+1]=u end
 for _,enemy in ipairs({false,true})do for _,u in ipairs(b:GetNearbyCreeps(range,enemy)or{})do candidates[#candidates+1]=u end end
 local best,value
 for _,u in ipairs(candidates)do
  if Candidate(b,u,range)and(u:GetTeam()==b:GetTeam()or not u:IsMagicImmune())then
   local p=u:GetLocation();local future=Fu.GetCorrectLoc(u,a:GetCastPoint()+.25)or p
   local progress=D(here,homeLoc)-D(future,homeLoc)
   local clear=Clearance(future,enemies,Fu,.25)
   if D(here,p)>=350 and progress>=260 and clear>=clearance+196
    and Landing(b,p)and Landing(b,future)then
    local score=progress+math.min(1400,clear)*.65+(u:GetTeam()==b:GetTeam()and 80 or 0)
    if not value or score>value then best,value=u,score end
   end
  end
 end
 return best,best and 'safe_ally_escape'or nil
end
function X.TricksAlly(b,a,Fu,target,enemies,allies)
 if not X.Ready(b,a)or a:GetSpecialValueInt('pocket_riki_enabled')<=0
  or bit.band(a:GetBehavior(),8)==0 then return nil end
 local retreat=Fu.IsRetreating(b)
 if not retreat and not Fu.IsGoingOnSomeone(b)and not Fu.IsInTeamFight(b,1200)then return nil end
 enemies=Enemies(b,Fu,enemies);if #enemies==0 then return nil end
 local here=b:GetLocation();local range=a:GetCastRange();local radius=math.max(a:GetAOERadius()or 0,a:GetSpecialValueInt('radius'))-56
 local duration=a:GetChannelTime()+math.max(0,a:GetSpecialValueFloat('scepter_bonus_duration'))
 local home=GetAncient(b:GetTeam());local homeLoc=V(home)and home:GetLocation()
 local candidates={}
 for _,u in ipairs(allies or b:GetNearbyHeroes(math.min(1600,range),false,BOT_MODE_NONE)or{})do candidates[#candidates+1]=u end
 for _,u in ipairs(b:GetNearbyCreeps(range,false)or{})do candidates[#candidates+1]=u end
 local best,value,why
 for _,u in ipairs(candidates)do
  if Candidate(b,u,range)and u:GetTeam()==b:GetTeam()and not u:IsIllusion()and HP(u)>=(retreat and .45 or .4)then
   local p=u:GetLocation()
   -- The native Scepter speed buff applies while attached; forecast that travel too.
   local horizon=duration*(1+math.max(0,a:GetSpecialValueFloat('scepter_movespeed'))/100)
   local mid=Fu.GetCorrectLoc(u,horizon*.5)or p
   local finish=Fu.GetCorrectLoc(u,horizon)or p
   if Landing(b,p)and Landing(b,mid)and Landing(b,finish)then
    local score,reason
    if retreat and homeLoc and not u:IsStunned()and not u:IsRooted()and not u:IsChanneling()
     and D(here,homeLoc)-D(finish,homeLoc)>=300
     and Clearance(finish,enemies,Fu,horizon)>=Clearance(here,enemies,Fu,0)+196
     and D(finish,homeLoc)<D(p,homeLoc)-120 then
     score=D(here,homeLoc)-D(finish,homeLoc);reason='moving_ally_escape'
    elseif not retreat then
     local hits,weight=0,0
     for _,enemy in ipairs(enemies)do
      local e0=Fu.GetCorrectLoc(enemy,a:GetCastPoint())or enemy:GetLocation()
      local em=Fu.GetCorrectLoc(enemy,horizon*.5)or enemy:GetLocation()
      if not enemy:IsAttackImmune()and D(p,e0)<=radius and D(mid,em)<=radius then
       hits=hits+1;weight=weight+1+(enemy==target and 1 or 0)
      end
     end
     local defenders=0;for _,ally in ipairs(allies or{})do
      if Fu.IsValidHero(ally)and D(ally:GetLocation(),mid)<850 then defenders=defenders+1 end
     end
     local threats=0;for _,enemy in ipairs(enemies)do if D(Fu.GetCorrectLoc(enemy,horizon)or enemy:GetLocation(),finish)<850 then threats=threats+1 end end
     if hits>=2 and threats<=defenders+1 then score=weight*300+HP(u)*80-D(here,p)*.05;reason='stable_ally_team_damage' end
    end
    if score and(not value or score>value)then best,value,why=u,score,reason end
   end
  end
 end
 return best,why
end
return X
