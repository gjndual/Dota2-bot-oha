-- One bounded rune visit across native mode re-entry; no independent movement.
local X={revision=2}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local Guard=require(GetScriptDirectory()..'/FuncLib/systems/optional_task_guard')
function X.HasOtherOwner(b)return Guard.Other(b,'passing')end
function X.Filter(b,id,desire)
 local now=DotaTime()
 if now<0 then return desire end -- Preserve pre-horn selection; stop waiting at empty runes after horn.
 if X.HasOtherOwner(b)then return 0 end
 if not b:IsAlive()then b._runeVisit=nil;return 0 end
 if not id or id<0 or desire<=0 then return desire end
 local status=GetRuneStatus(id)
 if status==RUNE_STATUS_MISSING then if b._runeVisit and b._runeVisit.id==id then b._runeVisit=nil end;return 0 end
 b._runeVisitRest=b._runeVisitRest or{}
 if now<(b._runeVisitRest[id]or -1)then return 0 end
 local p=b._runeVisit;local profile=Tempo.Current()
 if p and p.id~=id then b._runeVisitRest[p.id]=now+(profile.id=='turbo'and 20 or 30);p=nil end
 if not p then p={id=id,started=now,deadline=now+(profile.id=='turbo'and 10 or 14)};b._runeVisit=p end
 -- A native UNKNOWN status may persist even at the point on the new map.
 -- Bound the actual close inspection; never add a second movement controller.
 if status~=RUNE_STATUS_AVAILABLE and GetUnitToLocationDistance(b,GetRuneSpawnLocation(id))<=160 then
  p.arrived=p.arrived or now
  if now-p.arrived>=2 then p.deadline=now end
 else p.arrived=nil end
 if now>=p.deadline then
  b._runeVisit=nil;b._runeVisitRest[id]=now+(profile.id=='turbo'and 20 or 30)
  print('[RUNE_VISIT] t='..now..' pid='..b:GetPlayerID()..' id='..id..' phase=timeout_handback')
  return 0
 end
 return desire
end
function X.CanExecute(b,id)
 if DotaTime()<0 then return true end
 if X.HasOtherOwner(b)or not b:IsAlive()then return false end
 if not id or id<0 then return true end
 return X.Filter(b,id,1)>0
end
return X
