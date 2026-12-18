-- TEMPORARY readonly native geometry/effect observer, never issues orders.
local E=require('bots/FuncLib/systems/log').emit
local host=GameRules:GetGameModeEntity()or Entities:FindByName(nil,'dota_goodguys_fort')
if not host or GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return end
local function V(u)return u and not u:IsNull()end
local function T()return GameRules:GetDOTATime(false,false)end
local seen={};local untilWall=0
local function Read()
 local u=Entities:First();local count=0
 while u and count<20000 do
  if u.GetUnitName then
   local name=u:GetUnitName();local ward=name:find('observer_wards',1,true)or name:find('sentry_wards',1,true)
   local wall=false;local mods={}
   if T()<untilWall and u.FindAllModifiers then for _,m in ipairs(u:FindAllModifiers())do local n=m:GetName();if n:find('disruptor_kinetic',1,true)then wall=true;mods[#mods+1]=n end end end
   if ward or wall then
    local k=u:entindex()..':'..table.concat(mods,',')
    if not seen[k]then seen[k]=true;E('[WORLD74215_ACTUAL_ENTITY] t='..T()..' entity='..u:entindex()..' name='..name..' team='..u:GetTeamNumber()..' origin='..tostring(u:GetAbsOrigin())..' mods='..table.concat(mods,','))end
   end
  end
  u=Entities:Next(u);count=count+1
 end
end
host:SetContextThink('oha742World15',function()if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end;Read();return T()<untilWall and .2 or 2 end,0)
ListenToGameEvent('dota_player_used_ability',function(e)if e.abilityname=='disruptor_kinetic_fence'then untilWall=T()+2.5;E('[WORLD74215_FENCE_EVENT] t='..T()..' pid='..e.PlayerID)end end,nil)
ListenToGameEvent('entity_killed',function(e)local u=e.entindex_killed and EntIndexToHScript(e.entindex_killed);if V(u)and u.GetUnitName then local n=u:GetUnitName();if n:find('observer_wards',1,true)or n:find('sentry_wards',1,true)then E('[WORLD74215_WARD_DEATH] t='..T()..' entity='..u:entindex()..' name='..n..' attacker='..tostring(e.entindex_attacker))end end end,nil)
local names={troll_warlord_battle_trance={'trance_duration'},ursa_earthshock={'hop_duration'},disruptor_kinetic_fence={'formation_time','duration'},medusa_gorgon_grasp={'delay','duration'}}
for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id);if V(h)then for n,keys in pairs(names)do local a=h:FindAbilityByName(n);if V(a)then for _,k in ipairs(keys)do E('[FRACTION74215_NATIVE_READ] t='..T()..' pid='..id..' ability='..n..' key='..k..' serverValue='..a:GetSpecialValueFor(k)..' serverIntAPI='..type(a.GetSpecialValueInt)..' serverFloatAPI='..type(a.GetSpecialValueFloat)..' trained='..tostring(a:GetLevel()))end end end end end
E('[WORLD74215_READ_INSTALLED] noOrders=true')
