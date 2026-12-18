-- Current native Bot cast primitives accept Summon Familiars without executing it (B181).
-- Optional Fret server bridge: owned real AI Visages only, no stats/economy/vision/task changes.
local X={};local installed=false;local states={};local emit=require('bots/FuncLib/systems/log').emit
local function V(u)return u and not u:IsNull()end
local function Log(s)emit('[VISAGE_RUNTIME] '..s)end
local function BotsOnly(h)
 if not V(h)or not h:IsRealHero()or h:GetUnitName()~='npc_dota_hero_visage'then return false end
 local id=h:GetPlayerOwnerID();return id>=0 and PlayerResource:GetSteamAccountID(id)==0
end
local function Familiars(h)
 local out={};for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,30000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_ALL,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
  if V(u)and u:IsAlive()and u:GetUnitName():find('npc_dota_visage_familiar',1,true)==1 and u:GetPlayerOwnerID()==h:GetPlayerOwnerID()then out[#out+1]=u end
 end;return out
end
local function Busy(h)
 if not h:IsAlive()or h:IsInvulnerable()or h:IsInvisible()or h:IsStunned()or h:IsHexed()or h:IsSilenced()or h:IsChanneling()or h:IsCommandRestricted()then return true end
 for i=0,h:GetAbilityCount()-1 do local a=h:GetAbilityByIndex(i);if V(a)and a:IsInAbilityPhase()then return true end end
end
-- Familiar stone orders have the same accepted-but-no-effect Bot primitive issue (B189).
-- Use only actual owned AI minions, visible local targets and legal native ability state.
local function Micro(h,birds,s,now)
 s.birds=s.birds or{};s.stoneLocks=s.stoneLocks or{};local alive={};local id=h:GetPlayerOwnerID()
 for _,u in ipairs(birds)do
  local key=u:GetEntityIndex();alive[key]=true;local state=s.birds[key]or{};s.birds[key]=state
  local a=u:FindAbilityByName('visage_summon_familiars_stone_form')
  if state.pending then
   if u:HasModifier('modifier_visage_summon_familiars_stone_form_buff')or V(a)and a:GetCooldownTimeRemaining()>0 then
    Log('phase=stone_effect_observed pid='..id..' unit='..key);state.pending=nil
   elseif now>=state.pending then state.pending=nil;state.retry=now+5 end
  end
  if V(a)and a:GetLevel()>0 and a:IsActivated()and not a:IsHidden()and a:IsFullyCastable()
   and u:GetMana()>=a:GetManaCost(a:GetLevel()-1)and not state.pending and now>=(state.retry or -999)
   and not u:IsInvulnerable()and not u:IsStunned()and not u:IsHexed()and not u:IsSilenced()
   and not u:IsChanneling()and not u:IsCommandRestricted()and not a:IsInAbilityPhase()then
   local radius=a:GetSpecialValueFor('stun_radius');local target
   local foes=FindUnitsInRadius(h:GetTeamNumber(),u:GetAbsOrigin(),nil,radius,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS,FIND_ANY_ORDER,false)
   for _,e in ipairs(foes)do if e:IsAlive()and not e:IsInvulnerable()and not e:IsMagicImmune()and not e:IsStunned()and not e:IsHexed()
    and now>=(s.stoneLocks[e:GetEntityIndex()]or -999)and(e:IsChanneling()or u:GetAttackTarget()==e)then
     if not target or e:IsChanneling()then target=e end
    end end
   if u:GetHealth()/math.max(1,u:GetMaxHealth())<.35 or target then
    if target then s.stoneLocks[target:GetEntityIndex()]=now+1 end
    state.pending=now+1.5;state.retry=now+2;u:CastAbilityNoTarget(a,id)
    Log('phase=stone_requested pid='..id..' unit='..key..' target='..tostring(target and target:GetEntityIndex()))
   end
  end
 end
 for key in pairs(s.birds)do if not alive[key]then s.birds[key]=nil end end
 for key,t in pairs(s.stoneLocks)do if now>t+2 then s.stoneLocks[key]=nil end end
end
function X.Update(h)
 if not BotsOnly(h)then return false end
 local id=h:GetPlayerOwnerID();local now=GameRules:GetGameTime();local s=states[id]or{};states[id]=s
 if s.hero~=h then s={hero=h};states[id]=s end
 local a=h:FindAbilityByName('visage_summon_familiars');if not V(a)or a:GetLevel()<=0 then return false end
 local birds=Familiars(h);if h:IsAlive()then Micro(h,birds,s,now)end
 local count=#birds;local expected=a:GetSpecialValueFor('familiar_count');if expected<=0 then return false end
 if s.pending then
  if count>s.pending.before then Log('phase=spawn_confirmed pid='..id..' count='..count);s.pending=nil
  elseif now>=s.pending.untilAt then Log('phase=cast_unconfirmed pid='..id..' count='..count);s.pending=nil;s.retry=now+5
  else return false end
 end
 if count>=expected or Busy(h)or now<(s.retry or -999)or not a:IsActivated()or a:IsHidden()or not a:IsFullyCastable()
  or h:GetMana()<a:GetManaCost(a:GetLevel()-1)or h:GetHealth()/math.max(1,h:GetMaxHealth())<.45 then return false end
 -- Replacing one surviving familiar is a peaceful repair, not a midfight reset.
 if count>0 then
  if h:GetHealth()/math.max(1,h:GetMaxHealth())<.7 then return false end
  local flags=DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS
  if #FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,1000,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,flags,FIND_ANY_ORDER,false)>0 then return false end
 end
 if a:GetAutoCastState()then a:ToggleAutoCast();s.retry=now+.3;return false end
 s.pending={before=count,untilAt=now+math.max(1.5,a:GetCastPoint()+1)};s.retry=now+3
 h:CastAbilityNoTarget(a,id);Log('phase=summon_requested pid='..id..' before='..count);return true
end
function X.Install()
 if installed then return true end
 local anchor=Entities:FindByName(nil,'dota_goodguys_fort');assert(V(anchor),'Visage runtime anchor not ready')
 anchor:SetContextThink('ohaVisageSummonRuntime',function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
   if BotsOnly(h)then local ok,e=pcall(X.Update,h);if not ok then local s=states[id]or{};states[id]=s;local t=GameRules:GetGameTime();if t>=(s.errorNext or -999)then s.errorNext=t+10;Log('phase=error pid='..id..' detail='..tostring(e))end end end
  end;return .3
 end,.3);installed=true;return true
end
return X
