-- Passive shared admission guard; never orders, clears or changes a task.
local X={revision=2}
-- Cached actual local fence only; never evaluates/recruits a defence plan here.
-- This avoids recursion: defence scheduling itself asks Other for resources.
function X.BaseHold(b)
 local s=b and b._defenceBaseHold
 return s and s.wasHigh and DotaTime()<(s.untilTime or -1)or false
end
function X.Other(b,ignore)
 local now=DotaTime()
 local rosh=b._roshanWindow
 if ignore~='roshan'and rosh and not rosh.finished and now<rosh.deadline and rosh.members and rosh.members[b:GetPlayerID()]
  and rosh.target and not rosh.target:IsNull()and rosh.target:IsAlive()and rosh.target:CanBeSeen()then return true end
 if ignore~='defence'and X.BaseHold(b)then return true end
 if b._guardTravel or b._guardBaseArea or b:HasModifier('modifier_teleporting')then return true end
 if ignore~='watcher'and b._watcherPass and now<(b._watcherPass.deadline or -1)then return true end
 if ignore~='pull'and b._lanePull and now<(b._lanePull.deadline or -1)then return true end
 local c=b._counterTask
 if c and(c.phase=='ready'or c.phase=='tp'or c.phase=='approach'or c.phase=='return')then return true end
 if b._campStack and now<(b._campStack.spawn or -3)+2 then return true end
 for _,name in ipairs({'_skirmishWindow','_tormentorWindow'})do local p=b[name];if not(name=='_tormentorWindow'and ignore=='tormentor')and p and not p.finished and now<(p.deadline or -1)and p.members and p.members[b:GetPlayerID()]then return true end end
 for _,name in ipairs({'_battleExit','_escapeHandoff'})do local p=b[name];if p and now<(p.untilTime or -1)then return true end end
 for _,name in ipairs({'_earlyLotus','_wisdomOnce','_outpostTask'})do local p=b[name];if p and p.active and not(name=='_outpostTask'and ignore=='outpost')
  and(name~='_outpostTask'or p.casting or p.workRunning and b:GetActiveMode()==BOT_MODE_OUTPOST)then return true end end
 if ignore~='passing'and b._opportunity and now<(b._opportunity.deadline or -1)then return true end
 return false
end
return X
