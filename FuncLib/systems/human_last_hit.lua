-- Early CS courtesy only. Raw lobby order, never dynamic lane/role or cached human presence.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Close(b)if b then b._humanLastHit=nil;b._humanLastHitLog=nil;b._humanLastHitStop=nil;b._humanLastHitBlockLog=nil;b._humanLastHitCreepOrder=nil;b._humanLastHitQueueProtected=nil end end
local function Body(u)return V(u)and u:IsHero()and not u:IsIllusion()and not u:HasModifier('modifier_arc_warden_tempest_double')and not u:HasModifier('modifier_meepo_divided_we_stand')end
function X.ShouldYield(b)
 if not b or DotaTime()>=570 then Close(b);return false end
 if not V(b)or not IsPlayerBot(b:GetPlayerID())then return false end
 local slots=GetTeamPlayers(b:GetTeam(),true)or{};local rank={}
 for i,id in ipairs(slots)do rank[id]=i end
 local own=rank[b:GetPlayerID()];if not own then return false end
 for _,a in ipairs(b:GetNearbyHeroes(600,false,BOT_MODE_NONE)or{})do
  local pid=a:GetPlayerID()
  if a~=b and Body(a)and a:GetTeam()==b:GetTeam()and not IsPlayerBot(pid)and rank[pid]and rank[pid]<own
   and GetUnitToUnitDistance(b,a)<=600 then
   b._humanLastHit={pid=pid,slot=rank[pid],own=own,at=DotaTime()}
   if DotaTime()>=(b._humanLastHitLog or -999)then b._humanLastHitLog=DotaTime()+10;print('[HUMAN_LAST_HIT] t='..DotaTime()..' pid='..b:GetPlayerID()..' yield_to='..pid..' slots='..own..':'..rank[pid])end
   return true
  end
 end
 b._humanLastHit=nil;return false
end
function X.LaneCreep(b,t)
 if not b or not V(t)or t:GetTeam()==b:GetTeam()or t:IsHero()or t:IsBuilding()then return false end
 local n=t:GetUnitName()or'';return n:find('npc_dota_creep_goodguys_',1,true)~=nil or n:find('npc_dota_creep_badguys_',1,true)~=nil
  or n:find('npc_dota_goodguys_siege',1,true)~=nil or n:find('npc_dota_badguys_siege',1,true)~=nil
end
function X.Skip(b,t)return DotaTime()<570 and X.LaneCreep(b,t)and X.ShouldYield(b)end
local function Note(b,reason)
 if DotaTime()>=(b._humanLastHitBlockLog or -999)then b._humanLastHitBlockLog=DotaTime()+5;print('[HUMAN_LAST_HIT] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=blocked reason='..reason)end
end
-- Attack-move has native automatic acquisition, which never enters AttackUnit.
-- Keep the same destination or an already selected visible hero; never select a new fight.
function X.AttackMoveReplacement(b,action,p)
 if not action:find('AttackMove',1,true)or not p or not X.ShouldYield(b)then return nil end
 local t=b:GetAttackTarget()
 if V(t)and not X.LaneCreep(b,t)and not t:IsHero()then return nil end
 if not V(t)or not t:IsHero()then t=b==GetBot()and b:GetTarget()or nil end
 if V(t)and t:IsHero()and t:GetTeam()~=b:GetTeam()and t:CanBeSeen()and GetUnitToUnitDistance(b,t)<=1600 then Note(b,'attackmove_existing_hero');return 'hero',t end
 Note(b,'attackmove_without_creep_acquisition');return 'move',p
end
local damageKeys={'damage','damage_per_second','damage_per_tick','base_damage','initial_damage','impact_damage','burn_damage','nova_damage','dragon_slave_damage','impale_damage'}
local function InArea(b,a,p,u,radius,profile)
 if profile and profile.kind=='line'then
  local origin=b:GetLocation();local q=u:GetLocation();local dx,dy=p.x-origin.x,p.y-origin.y;local len=dx*dx+dy*dy
  if len>1 then local t=math.max(0,math.min(1,((q.x-origin.x)*dx+(q.y-origin.y)*dy)/len));local x,y=origin.x+t*dx,origin.y+t*dy;return(q.x-x)^2+(q.y-y)^2<=radius*radius end
 end
 return GetUnitToLocationDistance(u,p)<=radius
end
function X.BlockOrder(b,action,a,target)
 if DotaTime()>=570 then Close(b);return false end
 if action:find('AttackUnit',1,true)then local block=X.Skip(b,a);if block then Note(b,'lane_attack')end;return block end
 if not action:find('UseAbility',1,true)or not a or not X.ShouldYield(b)then return false end
 if action:find('OnEntity',1,true)then local block=X.LaneCreep(b,target);if block then Note(b,'lane_target_spell')end;return block end
 -- Only a creep-farming spell with no visible hero in its effect area. TP, buffs,
 -- summons, defensive casts and combat spells retain their original decisions.
 if a:IsItem()or a:IsUltimate()then return false end
 local focus=b:GetAttackTarget()
 local damage=a:GetAbilityDamage()
 local profile=require(GetScriptDirectory()..'/FuncLib/systems/illusion_spells')[a:GetName()]
 if damage<=0 then for _,key in ipairs(damageKeys)do damage=math.max(damage,a:GetSpecialValueInt(key))end end
 -- Explicit shared damage profiles cover spells whose native basic damage is zero.
 if damage<=0 and not profile then return false end
 local p=action:find('OnLocation',1,true)and target or b:GetLocation();if not p then return false end
 local radius=math.max(175,a:GetAOERadius(),profile and profile.radius or 0)
 for _,e in ipairs(b:GetNearbyHeroes(1600,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not e:IsIllusion()and InArea(b,a,p,e,radius+200,profile) then return false end
 end
 -- Damage spells used to farm may have no current attack target. Preserve
 -- escape/defensive casts, then inspect actual visible lane creeps near the aim.
 if b:WasRecentlyDamagedByAnyHero(1.5)or b:GetActiveMode()==BOT_MODE_RETREAT then return false end
 if X.LaneCreep(b,focus)and InArea(b,a,p,focus,radius+80,profile)then Note(b,'creep_farm_spell');return true end
 for _,c in ipairs(b:GetNearbyLaneCreeps(1600,true)or{})do
  if X.LaneCreep(b,c)and c:CanBeSeen()and InArea(b,a,p,c,radius+80,profile)then Note(b,'creep_farm_spell');return true end
 end
 return false
end
-- Record only commands that reached the native primitive. This covers an
-- accepted creep chase before an attack target exists, without owning macro moves.
function X.RecordOrder(b,action,a)
 if DotaTime()>=570 then Close(b);return end
 local queued=action:find('ActionQueue_',1,true)or action:find('ActionPush_',1,true)
 if not queued then b._humanLastHitCreepOrder=nil;b._humanLastHitQueueProtected=nil end
 if action:find('AttackUnit',1,true)then
  if X.LaneCreep(b,a)then
   local state=b._humanLastHitCreepOrder or{targets={}};b._humanLastHitCreepOrder=state
   state.targets[#state.targets+1]=a
  elseif queued then b._humanLastHitQueueProtected=true;b._humanLastHitCreepOrder=nil end
 elseif queued and not action:find('Delay',1,true)then
  b._humanLastHitQueueProtected=true;b._humanLastHitCreepOrder=nil
 end
end
function X.Observe(b)
 if not b or not GetBot()or b:GetPlayerID()~=GetBot():GetPlayerID()then return end
 if DotaTime()>=570 then Close(b);return end
 if not V(b)or b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()then return end
 local target=b:GetAttackTarget()
 if V(target)and not X.LaneCreep(b,target)then if b==GetBot()and b:NumQueuedActions()==0 then b._humanLastHitQueueProtected=nil;b._humanLastHitCreepOrder=nil end;return end
 -- Queue indexes are native zero-based. Non-creep queued targets/skills are
 -- explicitly protected because action type alone cannot identify their target.
 if b==GetBot()then
  local count=b:NumQueuedActions()
  if count==0 then b._humanLastHitQueueProtected=nil
  elseif b._humanLastHitQueueProtected or not b.GetQueuedActionType then return
  else for i=0,count-1 do local kind=b:GetQueuedActionType(i)
   if kind~=BOT_ACTION_TYPE_ATTACK and kind~=BOT_ACTION_TYPE_ATTACKMOVE and kind~=BOT_ACTION_TYPE_DELAY then return end
  end end
  if not target then
   local state=b._humanLastHitCreepOrder
   for _,u in ipairs(state and state.targets or{})do if X.LaneCreep(b,u)then target=u;break end end
  end
 end
 if not X.LaneCreep(b,target)then return end
 if X.Skip(b,target)and DotaTime()>=(b._humanLastHitStop or -1)then
  b._humanLastHitStop=DotaTime()+.2;Note(b,'stop_running_creep_attack');b:Action_ClearActions(true)
 end
end
return X
