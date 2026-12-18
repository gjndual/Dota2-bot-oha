-- TEMPORARY amortized readonly native Bot recipe audit for all compiled role plans.
local X={};local ready=false;local jobs={};local at=1;local roles=0;local visits=0;local bad=0;local seen={}
function X.Tick(b)
 if b:GetPlayerID()~=0 or GetGameState()<GAME_STATE_GAME_IN_PROGRESS then return end
 if not ready then
  local profiles=require(GetScriptDirectory()..'/FuncLib/data/item_build_profiles')
  for hero,p in pairs(profiles)do for role,arr in pairs(p.roles or{})do jobs[#jobs+1]={hero=hero,role=role,arr=arr}end end
  ready=true;print('[ITEM74219_NATIVE_AUDIT] phase=started roles='..#jobs..' readonly=true')
 end
 local job=jobs[at];if not job then return end;at=at+1
 local items=require(GetScriptDirectory()..'/FuncLib/systems/item');local patch=require(GetScriptDirectory()..'/FuncLib/systems/patch742_upgrades')
 local normalized=patch.Normalize(job.arr,{GetUnitName=function()return job.hero end})
 local plan=patch.Plan(normalized,items)
 local function Walk(n,path)
  visits=visits+1
  if patch.Removed(n)then bad=bad+1;print('[ITEM74219_NATIVE_AUDIT] phase=removed_component hero='..job.hero..' role='..tostring(job.role)..' item='..tostring(n))return end
  if seen[n]then return end;seen[n]=true
  for _,part in ipairs(type(items[n])=='table'and items[n]or{})do Walk(part,path..'/'..n)end
  if GetItemCost(n)>0 then
   local raw=GetItemComponents(n)
   for _,parts in ipairs(raw or{})do for _,part in ipairs(parts)do
    if patch.Removed(part)then bad=bad+1;print('[ITEM74219_NATIVE_AUDIT] phase=native_api_stale_component item='..n..' component='..part)end
   end end
  end
 end
 for _,n in ipairs(plan)do Walk(n,'')end;roles=roles+1
 if roles%100==0 or roles==#jobs then print('[ITEM74219_NATIVE_AUDIT] phase='..(roles==#jobs and'finished'or'progress')..' roles='..roles..' visits='..visits..' bad='..bad..' noOrders=true noPurchaseCredit=true')end
end
return X
