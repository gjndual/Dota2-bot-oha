-- Local task action ownership; observes existing shared order generations only.
local X={}
function X.Forget(s)if s then s._ohaTaskAction=nil end end
function X.RecordMove(b,s,previous)
 local move=b._originalMove
 if move and move~=previous and b._ohaOrderGeneration~=nil then
  s._ohaTaskAction={kind='move',intent=move,generation=b._ohaOrderGeneration}
 else
  local a=s._ohaTaskAction
  if a and(a.generation~=b._ohaOrderGeneration or a.intent~=move)then X.Forget(s)end
 end
end
function X.RecordCapture(b,s,a)
 if a and a:GetName()=='ability_capture'and b._ohaOrderGeneration~=nil then
  s._ohaTaskAction={kind='capture',ability=a,generation=b._ohaOrderGeneration}
 else X.Forget(s)end
end
function X.IsCurrentMove(b,s)
 local a=s and s._ohaTaskAction
 return a~=nil and a.kind=='move'and b==GetBot()and b:IsAlive()
  and a.generation==b._ohaOrderGeneration and a.intent==b._originalMove
  and b:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO and b:NumQueuedActions()==0
  and not b:IsChanneling()and not b:IsUsingAbility()and not b:IsCastingAbility()
end
function X.Stop(b,s,mode,hard)
 local a=s and s._ohaTaskAction;local stop=false
 if a and b==GetBot()and b:IsAlive()and b:GetActiveMode()==mode
  and a.generation==b._ohaOrderGeneration and b:NumQueuedActions()==0 then
  if a.kind=='move'then stop=X.IsCurrentMove(b,s)
  elseif a.kind=='capture'and a.ability==b:GetCurrentActiveAbility()
   and a.ability:GetName()=='ability_capture'
   and(b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility())then stop=true end
 end
 X.Forget(s)
 if stop then b:Action_ClearActions(hard)end
 return stop
end
return X
