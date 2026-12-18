-- Mode policy is data/decisions only. It never issues or clears an action.
-- Corpus: scope-update-2000matches/cohort-primary-2000-20261117:1000 Turbo,1000 normal/CM.
-- Median observations are descriptive; policy timings remain separately chosen and tested.
local X={revision=2}
local profiles={
 turbo={id='turbo',tormentorFrom=450,tormentorBudget=20,tormentorTravel=8,tormentorLease=32,outpostNear=1200,outpostTravel=6,outpostBudget=16,outpostRetry=40,rallyFrom=360,siegeFrom=660,localPressureFrom=120,laneSoftEnd=480,laneHardEnd=600,
  rallyLease=42,rallyNoProgress=12,economyRest=20,rallyTravelBudget=24,
  outerRequired=3,innerRequired=4,outerMax=3,innerMax=4,endgameMax=5,
  lotusPeriod=90,lotusDedicatedRounds=4,wisdomPeriod=420,wisdomClaimWindow=135,wisdomPrepare=8,wisdomTravelBudget=16,resourceVisitBudget=24,
  supportEnd=540,defenceResponseBudget=18,postFightWindow=26,
  observedFirstT1=507.9002,observedFirstT2=989.30005,observedFirstT3=1230.0668},
 normal_cm={id='normal_cm',tormentorFrom=900,tormentorBudget=26,tormentorTravel=12,tormentorLease=42,outpostNear=1600,outpostTravel=8,outpostBudget=20,outpostRetry=60,rallyFrom=480,siegeFrom=1080,localPressureFrom=180,laneSoftEnd=660,laneHardEnd=900,
  rallyLease=60,rallyNoProgress=18,economyRest=32,rallyTravelBudget=36,
  outerRequired=3,innerRequired=4,outerMax=3,innerMax=4,endgameMax=5,
  lotusPeriod=180,lotusDedicatedRounds=3,wisdomPeriod=420,wisdomClaimWindow=90,wisdomPrepare=15,wisdomTravelBudget=20,resourceVisitBudget=30,
  supportEnd=720,defenceResponseBudget=24,postFightWindow=35,
  observedFirstT1=707.3334,observedFirstT2=1437.4668,observedFirstT3=1797.2667}
}
function X.ForMode(mode)return profiles[mode==23 and 'turbo'or 'normal_cm']end
local reportedMode
function X.Current()
 local mode=GetGameMode();local profile=X.ForMode(mode)
 if reportedMode~=mode then
  reportedMode=mode;local bot=GetBot and GetBot();local passable=bot and IsLocationPassable and IsLocationPassable(bot:GetLocation())
  print('[TEMPO_PROFILE] actual_mode='..tostring(mode)..' profile='..profile.id..' initialPositionPassable='..tostring(passable))
 end
 return profile
end
function X.WisdomWindow(now,profile)
 profile=profile or X.Current();local round=math.floor(math.max(0,now)/profile.wisdomPeriod)
 if now>=(round+1)*profile.wisdomPeriod-profile.wisdomPrepare then round=round+1 end
 local start=round*profile.wisdomPeriod
 return {round=round,start=start,deadline=start+profile.wisdomClaimWindow,
  open=round>=1 and now>=start-profile.wisdomPrepare and now<start+profile.wisdomClaimWindow}
end
local function Distance(a,b)
 if not a or not b or type(a.x)~='number'or type(b.x)~='number'then return math.huge end
 local dx,dy=a.x-b.x,a.y-b.y;return math.sqrt(dx*dx+dy*dy)
end
-- Exact membership, not a persistent invitation for every healthy hero.
-- Keep one core and useful nearby support; break ties deterministically on player ID.
function X.SelectMembers(ready,target,required,maximum,existing)
 local candidates={};for _,a in ipairs(ready or{})do
  if type(a.id)=='number'and a.loc and not a.reserved then
   candidates[#candidates+1]={actor=a,cost=Distance(a.loc,target)-(existing and existing[a.id]and 500 or 0)+math.max(-350,math.min(350,a.equipmentBias or 0))}
  end
 end
 table.sort(candidates,function(a,b)if a.cost==b.cost then return a.actor.id<b.actor.id end;return a.cost<b.cost end)
 local members,count,core={},0,false
 local function Add(a)if a and not members[a.id]and count<maximum then members[a.id]=true;count=count+1;core=core or a.core==true end end
 for _,v in ipairs(candidates)do if v.actor.core then Add(v.actor);break end end
 -- When available, include a support in the original budget instead of accidentally
 -- filling all three slots with cores and pulling the supports in later as well.
 if maximum>=3 then for _,v in ipairs(candidates)do if not v.actor.core then Add(v.actor);break end end end
 for _,v in ipairs(candidates)do Add(v.actor)end
 if not core or count<required then return nil,'insufficient_eligible_cohort'end
 return members
end
function X.MemberCount(members)local n=0;for _ in pairs(members or{})do n=n+1 end;return n end
-- A successful objective releases its old owner for a short handoff interval.
-- Failure rests keep their economic budget; fresh assessed windows may bypass it.
function X.NextRest(profile,reason)
 if reason=='home_defence'or reason=='objective_complete'then return 2 end
 if reason=='outnumbered'or reason=='cohort_dead'or reason=='cohort_unfit'then return math.min(8,profile.economyRest)end
 if reason=='no_objective_progress'or reason=='rally_timeout'or reason=='objective_complete'then return profile.economyRest end
 return 3
end
return X
