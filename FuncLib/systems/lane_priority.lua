-- Team-wide lane choice only. Existing push/rally/base owners still issue every order.
local X={}
function X.Point(p)return p~=nil and type(p.x)=='number'and type(p.y)=='number'and p.x==p.x and p.y==p.y end
local function Live(u)return u and not u:IsNull()and u:IsAlive()end
X.Alive=Live
function X.Choose(options,state,now,team,keepLane,finishLane,windowLane)
 if not state or state.at and now<state.at then state={}end
 local candidates,minOuter={},nil
 for _,o in ipairs(options)do
  if Live(o.target)and type(o.score)=='number'and o.score>=0 and o.score<math.huge then
   candidates[#candidates+1]=o
   if o.tier<=2 and o.threat<math.max(2,o.allies)then minOuter=math.min(minOuter or 3,o.tier)end
  end
 end
 local function Find(lane)for _,o in ipairs(candidates)do if o.lane==lane then return o end end end
 -- A confirmed local high-ground owner is already converting a team victory.
 -- Do not send it back across the map because another lane still has an outer tower.
 local keep=keepLane and Find(keepLane)
 if keep then state.at=now;return keep.lane,state,'active_highground'end
 local finish=finishLane and Find(finishLane)
 if finish then
  state.finishes=state.finishes or{}
  if not state.finishes[finish.target]then state.finishes[finish.target]=now end
  if now-state.finishes[finish.target]<4 then state.at=now;return finish.lane,state,'finish_low_tower'end
 end
 if state.finishes then for target in pairs(state.finishes)do if not Live(target)then state.finishes[target]=nil end end end
 local window=windowLane and Find(windowLane)
 if window then state.at=now;state.lane=window.lane;state.target=window.target;state.tier=window.tier;return window.lane,state,'measured_public_window'end
 local eligible,best={},nil
 for _,o in ipairs(candidates)do
  if not minOuter or o.tier==minOuter and o.threat<math.max(2,o.allies)then
   eligible[#eligible+1]=o
   if not best or o.score<best.score then best=o end
  end
 end
 if not best then return nil,state,'no_objective'end
 local previous
 for _,o in ipairs(eligible)do if o.lane==state.lane then previous=o;break end end
 local chosen=best;local reason=minOuter and'outer_tier_first'or'native_value'
 if previous and(now<(state.holdUntil or-1)or previous.score<=best.score*1.10+1)then
  chosen=previous;reason='stable_lane'
 else
  -- Resolve a genuine equal-score set among its actual minima, never default
  -- to Mid when Top and Bot are tied below Mid. Mirror tie order by map side.
  local order=team==3 and{3,2,1}or{1,2,3}
  for _,lane in ipairs(order)do for _,o in ipairs(eligible)do
   if o.lane==lane and math.abs(o.score-best.score)<.01 then chosen=o;break end
  end;if chosen.lane==lane then break end end
 end
 if chosen.lane~=state.lane or chosen.target~=state.target then
  state.holdUntil=now+8;state.chosenAt=now
 end
 state.at=now;state.lane=chosen.lane;state.target=chosen.target;state.tier=chosen.tier
 return chosen.lane,state,reason
end
return X
