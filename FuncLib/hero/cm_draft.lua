-- One deterministic role solution shared by CM selection, lanes and hero builds.
local X={};local weights=require(GetScriptDirectory()..'/FuncLib/data/hero_pos_weights').GetHeroPositions()
local counters=require(GetScriptDirectory()..'/FuncLib/data/cm_matchups_741f')
local currentRoles=require(GetScriptDirectory()..'/FuncLib/data/cm_roles_741f')
local memo={}
local rotation=require(GetScriptDirectory()..'/FuncLib/systems/draft_rotation')
local function Weight(hero,pos)local a=currentRoles[hero]or weights[hero];return a and a[pos]or 0 end
local function Qualified(hero,pos)
 local fit=Weight(hero,pos);local peak=0
 for i=1,5 do peak=math.max(peak,Weight(hero,i))end
 return fit>=35 and fit>=peak*.5
end
function X.Fit(hero,pos)return Weight(hero,pos)end
function X.Positions(names,prior,fixed)
 if #names~=5 then return nil end
 local best,score,used,roles=nil,nil,{},{}
 local function Walk(i,total)
  if i==6 then if not score or total>score then score=total;best={unpack(roles)}end;return end
  for pos=1,5 do if not used[pos]and(not fixed or not fixed[i]or fixed[i]==pos)then
   local value=Weight(names[i],pos);value=Qualified(names[i],pos)and value or(value>0 and value-1000 or -10000)
   used[pos]=true;roles[i]=pos;Walk(i+1,total+value+(prior and prior[i]==pos and .001 or 0));used[pos]=nil
  end end
 end
 Walk(1,0);return best,score
end
function X.AssignHeroes(heroes,roles)
 if #heroes~=#roles then return nil end
 local best,score,used,names=nil,nil,{},{}
 local function Walk(i,total)
  if i>#roles then if not score or total>score then score=total;best={unpack(names)}end;return end
  for j,h in ipairs(heroes)do if not used[j]then
   local value=Weight(h,roles[i]);used[j]=true;names[i]=h;Walk(i+1,total+(Qualified(h,roles[i])and value or(value>0 and value-1000 or -10000)));used[j]=nil
  end end
 end
 Walk(1,0);return best
end
function X.Matchup(hero,enemy)
 local a=counters[hero]and counters[hero][enemy];local b=counters[enemy]and counters[enemy][hero]
 local function Shrink(v)return v and math.min(4,v[1])*v[2]/(v[2]+1000)or 0 end
 return math.max(-4,math.min(4,Shrink(a)-Shrink(b)))
end
local function HasRole(mask,pos)return math.floor(mask/2^(pos-1))%2==1 end
-- Mandatory current picks must each receive a distinct legal role; optional
-- available heroes can then fill the missing roles. At most32 role masks.
function X.CanComplete(picked,available)
 if #picked>5 then return false end
 local states={[0]=true};local present={}
 for _,h in ipairs(picked)do
  if present[h]then return false end;present[h]=true
  local nextStates={}
  for mask in pairs(states)do for pos=1,5 do
   if not HasRole(mask,pos)and Qualified(h,pos)then nextStates[mask+2^(pos-1)]=true end
  end end
  states=nextStates;if not next(states)then return false end
 end
 if states[31]then return true end
 local seen={}
 for _,h in ipairs(available)do if not present[h]and not seen[h]then seen[h]=true
  local nextStates={};for mask in pairs(states)do nextStates[mask]=true end
  for mask in pairs(states)do for pos=1,5 do
   if not HasRole(mask,pos)and Qualified(h,pos)then nextStates[mask+2^(pos-1)]=true end
  end end
  states=nextStates;if states[31]then return true end
 end end
 return false
end
function X.Options(pool,pos,enemies,available,allies)
 local legal,fitting,fallback={},{},{};local bestFit=-1;local seen={}
 for _,h in ipairs(pool)do if not seen[h]and available(h)then seen[h]=true
  legal[#legal+1]=h;local f=Weight(h,pos)
  if f>bestFit then bestFit=f;fallback={h}elseif f==bestFit then fallback[#fallback+1]=h end
  if Qualified(h,pos)then fitting[#fitting+1]=h end
 end end
 local candidates=#fitting>0 and fitting or fallback;local feasible={}
 for _,h in ipairs(candidates)do
  local picked={};for _,a in ipairs(allies or{})do picked[#picked+1]=a end;picked[#picked+1]=h
  if X.CanComplete(picked,legal)then feasible[#feasible+1]=h end
 end
 local relaxed=#feasible==0;local list=not relaxed and feasible or candidates
 local options,total={},0
 for _,h in ipairs(list)do
  local match=0;for _,e in ipairs(enemies or{})do match=match+X.Matchup(h,e)end
  match=math.max(-12,math.min(12,match*2))
  -- Role suitability and current public counter evidence affect probability,
  -- rather than raw role frequency making the same hero an almost fixed winner.
  local w=math.exp(math.max(-4,math.min(2,(Weight(h,pos)-bestFit)/24+match/6)))
   /math.sqrt(1+rotation.Count(h))
  options[#options+1]={name=h,weight=w,fit=Weight(h,pos),matchup=match};total=total+w
 end
 return options,total,relaxed
end
function X.Pick(pool,pos,enemies,available,allies)
 local options,total,relaxed=X.Options(pool,pos,enemies,available,allies)
 if total<=0 then return nil end
 local roll=RandomFloat(0,total);local chosen=options[#options]
 for _,c in ipairs(options)do roll=roll-c.weight;if roll<=0 then chosen=c;break end end
 return chosen.name,chosen.fit+chosen.matchup,{eligible=#options,probability=chosen.weight/total,
  fit=chosen.fit,matchup=chosen.matchup,completionFallback=relaxed}
end
function X.Ban(pool,allies,available)
 local best,score
 for _,h in ipairs(pool)do if available(h)then
  local value=RandomInt(0,1000)/500;for _,a in ipairs(allies or{})do value=value+X.Matchup(h,a)end
  if not score or value>score then best,score=h,value end
 end end
 return best
end
function X.Players(team)return GetTeamPlayers(team,true)end
local function Roster(team)
 local players=X.Players(team);if #players~=5 then return nil end
 local names,key={},{tostring(team)}
 for i,id in ipairs(players)do local h=GetSelectedHeroName(id);if not h or h==''then return nil end;names[i]=h;key[#key+1]=id..':'..h end
 return players,names,table.concat(key,'|')
end
function X.ResolveTeam(team,prior,manual)
 local players,names,sig=Roster(team);if not players then return nil end
 local fixed={};local key={sig,tostring(manual)}
 for i,id in ipairs(players)do if manual or not IsPlayerBot(id)then fixed[i]=prior[i]or i end;key[#key+1]=tostring(prior[i])end
 key=table.concat(key,'|');local cache=memo[team]
 if cache and cache.key==key then return cache.roles,players,sig end
 local roles=X.Positions(names,prior,fixed);memo[team]={key=key,roles=roles};return roles,players,sig
end
function X.Publish(team,roles,players,sig)
 local fort=GetAncient(team);if not fort or fort:IsNull()then return end
 local p={signature=sig,byPid={}}
 for i,id in ipairs(players)do p.byPid[id]=roles[i]end;fort._ohaCMRoles=p
end
function X.CurrentRole(b,assignment)
 local team=b:GetTeam();local players,names,sig=Roster(team);if not players then return nil end
 local fort=GetAncient(team);local p=fort and not fort:IsNull()and fort._ohaCMRoles
 if p and p.signature==sig then return p.byPid[b:GetPlayerID()]end
 local key=team==TEAM_RADIANT and'TEAM_RADIANT'or'TEAM_DIRE';local roles=X.ResolveTeam(team,assignment[key],false)
 if roles then for i,id in ipairs(players)do if id==b:GetPlayerID()then return roles[i]end end end
end
return X
