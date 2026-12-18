-- Public last-kill history plus actual visible presence. Never assert a hidden spawn.
local X={};local lastKill,kills,lastNow=0,0,-999;local nextScan=-999;local visible=false
function X.UpperBound(turbo,n)
 -- Conservative latest-check estimates. The native visible unit always overrides these.
 return turbo and math.max(240,360-30*n)or math.max(480,660-60*n)
end
function X.Available(turbo)
 local now=DotaTime();if now<lastNow then lastKill=0;kills=0;nextScan=-999;visible=false end;lastNow=now
 local killed=GetRoshanKillTime()
 if killed>lastKill then lastKill=killed;kills=kills+1;visible=false;nextScan=-999 end
 if now>=nextScan then
  nextScan=now+.5;visible=false
  for _,u in ipairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS)or{})do
   if u and not u:IsNull()and u:IsAlive()and u:CanBeSeen()and u:GetUnitName()=='npc_dota_roshan'then visible=true;break end
  end
 end
 return visible or killed<=0 or now-lastKill>=X.UpperBound(turbo,kills)
end
return X
