-- Public life state and an observed enemy's public full respawn duration only.
-- Never query unseen locations, health, abilities or cooldowns. Repeatedly sampled
-- final-death counts distinguish a real death from brief reincarnation life states.
local X={};local teams={}
local function Number(n)return type(n)=='number'and n==n and n>=0 and n<math.huge end
local function Enemy(b)return b:GetTeam()==2 and 3 or 2 end
local function Main(u)
 return u and not u:IsNull()and u:IsHero()and not u:IsIllusion()
  and u:GetUnitName():find('npc_dota_hero_',1,true)==1
  and not u:HasModifier('modifier_arc_warden_tempest_double')
  and not u:HasModifier('modifier_meepo_divided_we_stand')
end
function X.Read(b)
 local now=DotaTime();local key=b:GetTeam();local s=teams[key]
 if not s or now<(s.at or now)then s={units={},life={}};teams[key]=s end
 if s.frame and now<(s.at or-1)+.25 then return s.frame end
 local foe=Enemy(b);local ids=GetTeamPlayers(foe)or{};local alive,returns,finalDead=0,{},0
 for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)or{})do
  if Main(u)and u:GetTeam()==foe and u:CanBeSeen()then s.units[u:GetPlayerID()]=u end
 end
 for _,id in ipairs(ids)do
  local live=IsHeroAlive(id)
  local count=type(GetHeroDeaths)=='function'and GetHeroDeaths(id)or nil
  local old=s.life[id]
  if not old then old={alive=live,deaths=count};s.life[id]=old end
  -- Observe both edges. A match loaded while someone is already dead does
  -- not invent that death's start time or convert its age into fresh progress.
  if old.alive and not live then
   old.started=now;old.duration=nil;old.final=count and old.deaths and count>old.deaths or false
  elseif not live and old.started and count and old.deaths and count>old.deaths then old.final=true
  elseif live then old.started=nil;old.final=nil;old.duration=nil end
  if count and old.deaths and count>old.deaths then s.lastFinalDeath=now end
  if live then alive=alive+1
  else
   local left=0;local u=s.units[id]
   if old.started and old.final then
    -- Snapshot the public full duration once. A dead entity can disappear from
    -- the Bot SDK before respawn; that handle loss must not erase a known timer.
    if not old.duration and Main(u)then
     local total=u:GetRespawnTime()
     if Number(total)and total>0 then old.duration=total;old.name=u:GetUnitName()end
    end
    if old.duration then left=math.max(0,old.duration-(now-old.started)-1)end
    if old.name=='npc_dota_hero_skeleton_king'and now-old.started<8 then left=0 end
    if Main(u)and u:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')then left=0 end
   end
   if old.final then finalDead=finalDead+1 end
   returns[#returns+1]=left
  end
  old.alive=live;old.deaths=count or old.deaths
 end
 s.at=now;s.frame={enemyAlive=alive,finalDeadCount=finalDead,enemyCount=#ids,returns=returns,lastFinalDeath=s.lastFinalDeath,at=now}
 return s.frame
end
return X
