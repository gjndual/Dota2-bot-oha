-- Native Bot orders from an Infest Minion callback cannot execute Consume.
-- The existing optional server runtime handles this occupation's exit and owned carrier.
-- No economy/stat/vision grants, transport task, or macro mode is introduced.
local X={};local sessions={};local installed=false
local function V(u)return u and not u:IsNull()end
local function Fountain(team)
 local u=Entities:FindByName(nil,team==2 and'ent_dota_fountain_good'or'ent_dota_fountain_bad')
 if V(u)then return u:GetAbsOrigin()end
 return team==2 and Vector(-7456,-6938,393.301758)or Vector(7152,6592,377.301758)
end
local function Time()return GameRules:GetGameTime()end
local Emit=require('bots/FuncLib/systems/log').emit
local function Log(text)Emit('[INFEST_RUNTIME] '..text)end
local function Bot(h)
 if not V(h)or not h:IsRealHero()then return false end
 local id=h:GetPlayerOwnerID()
 return id>=0 and PlayerResource:GetSteamAccountID(id)==0
end
local function Host(h)
 -- Only inspect the owner's current occupied position and its own Infest effect.
 for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,160,DOTA_UNIT_TARGET_TEAM_BOTH,DOTA_UNIT_TARGET_HERO+DOTA_UNIT_TARGET_BASIC,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
  if V(u)and u~=h then local m=u:FindModifierByName('modifier_life_stealer_infest_effect')
   if not m then m=u:FindModifierByName('modifier_life_stealer_infest_enemy_hero')end
   if m and m:GetCaster()==h then return u end
  end
 end
end
local function VisibleEnemies(h,radius)
 local flags=DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE+DOTA_UNIT_TARGET_FLAG_NO_INVIS
 -- Never use server-only real/illusion identity or unseen enemy positions.
 return FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,radius,DOTA_UNIT_TARGET_TEAM_ENEMY,DOTA_UNIT_TARGET_HERO,flags,FIND_ANY_ORDER,false)
end
local control={centaur_khan_war_stomp={'none',350},dark_troll_warlord_ensnare={'unit'},mud_golem_hurl_boulder={'unit'},mud_golem_rock_throw={'unit'},polar_furbolg_ursa_warrior_thunder_clap={'none',300}}
local damage={satyr_hellcaller_shockwave={'point'},harpy_storm_chain_lightning={'unit'},warpine_raider_seed_shot={'unit'}}
local skeleton='npc_dota_dark_troll_warlord_skeleton_warrior'
local function OwnedSkeletons(h,host,radius)
 local out={}
 for _,u in ipairs(FindUnitsInRadius(h:GetTeamNumber(),host:GetAbsOrigin(),nil,radius,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_BASIC,DOTA_UNIT_TARGET_FLAG_INVULNERABLE,FIND_ANY_ORDER,false))do
  if V(u)and u:IsAlive()and u:GetUnitName()==skeleton and u:GetPlayerOwnerID()==h:GetPlayerOwnerID()and u:GetOwner()==h then out[#out+1]=u end
 end
 return out
end
local function Summons(h,host,s,now,enemies)
 if not V(host)or not host:IsAlive()or host:IsHero()or host:GetPlayerOwnerID()~=h:GetPlayerOwnerID()or host:GetTeamNumber()~=h:GetTeamNumber()then return end
 -- Track only new own skeletons within the actual spell's short spawn window.
 -- Existing summons are left to their original controller, even with the same owner.
 if s.raise then
  if now<=s.raise.untilAt then
   for _,u in ipairs(OwnedSkeletons(h,host,650))do local id=u:entindex()
    if not s.raise.before[id]then s.summons=s.summons or{};s.summons[id]=u end
   end
  else s.raise=nil end
 end
 if not s.summons or now<(s.nextSummons or -999)then return end;s.nextSummons=now+.6
 for id,u in pairs(s.summons)do
  if not V(u)or not u:IsAlive()or u:GetPlayerOwnerID()~=h:GetPlayerOwnerID()or u:GetTeamNumber()~=h:GetTeamNumber()or u:GetOwner()~=h then s.summons[id]=nil
  elseif not u:IsStunned()and not u:IsCommandRestricted()and not u:IsChanneling()then
   local busy=false;for j=0,u:GetAbilityCount()-1 do local a=u:GetAbilityByIndex(j);if V(a)and a:IsInAbilityPhase()then busy=true;break end end
   if not busy then
    local target,best
    for _,e in ipairs(enemies)do if V(e)and e:IsAlive()and not e:IsInvulnerable()and not e:IsAttackImmune()then
     local distance=(u:GetAbsOrigin()-e:GetAbsOrigin()):Length2D()
     if distance<=500 and(not u:IsRooted()or distance<=u:GetAttackRange()+25)and(not best or distance<best)then target,best=e,distance end
    end end
    if target then if u:GetAttackTarget()~=target then u:MoveToTargetToAttack(target)end
    elseif u:GetAttackTarget()or(u:GetAbsOrigin()-host:GetAbsOrigin()):Length2D()>300 then
     if not u:IsRooted()then u:MoveToPosition(host:GetAbsOrigin())elseif u:GetAttackTarget()then u:Stop()end
    end
   end
  end
 end
end
local function Micro(h,host,s,now,hp,enemies)
 -- Occupation alone never authorizes orders to an allied hero or another owner.
 if not V(host)or not host:IsAlive()or host:IsHero()or host:GetPlayerOwnerID()~=h:GetPlayerOwnerID()
  or host:GetTeamNumber()~=h:GetTeamNumber()or host:IsStunned()or host:IsCommandRestricted()or host:IsChanneling()then return end
 if now<(s.nextMicro or -999)then return end
 for i=0,host:GetAbilityCount()-1 do local a=host:GetAbilityByIndex(i)
  if V(a)and a:IsInAbilityPhase()then return end
 end
 if not host:IsSilenced()then
  for i=0,host:GetAbilityCount()-1 do local a=host:GetAbilityByIndex(i)
   if V(a)and not a:IsHidden()and not a:IsPassive()and a:IsActivated()and a:IsFullyCastable()then
    local name=a:GetAbilityName();local spec=control[name]or damage[name]
    if spec then
     for _,e in ipairs(enemies)do
      local dist=(host:GetAbsOrigin()-e:GetAbsOrigin()):Length2D()
      local range=spec[1]=='none'and math.max(a:GetSpecialValueFor('radius'),spec[2]or 0)or a:GetCastRange(host:GetAbsOrigin(),e)
      -- Leave existing disables alone unless this interrupts a channel.
      if not e:IsMagicImmune()and not e:IsInvulnerable()and dist<=range-15
       and(not control[name]or e:IsChanneling()or not(e:IsStunned()or e:IsHexed()or e:IsRooted()))
       and(control[name]or hp>.5)then
       s.nextMicro=now+math.max(.5,a:GetCastPoint()+.15)
       if spec[1]=='none'then host:CastAbilityNoTarget(a,h:GetPlayerOwnerID())
       elseif spec[1]=='point'then host:CastAbilityOnPosition(e:GetAbsOrigin(),a,h:GetPlayerOwnerID())
       else host:CastAbilityOnTarget(e,a,h:GetPlayerOwnerID())end
       Log('phase=host_spell owner='..h:GetPlayerOwnerID()..' name='..name);return
      end
     end
    elseif name=='dark_troll_warlord_raise_dead'and hp>.3 and #enemies>0 and host:GetHealth()/math.max(1,host:GetMaxHealth())>.35 then
     local existing=OwnedSkeletons(h,host,900)
     if #existing==0 then
      local before={};for _,u in ipairs(OwnedSkeletons(h,host,650))do before[u:entindex()]=true end
      s.raise={before=before,untilAt=now+math.max(1.25,a:GetCastPoint()+.7)}
      s.nextMicro=now+math.max(.6,a:GetCastPoint()+.2);host:CastAbilityNoTarget(a,h:GetPlayerOwnerID());Log('phase=host_spell owner='..h:GetPlayerOwnerID()..' name='..name);return
     end
    elseif name=='ogre_magi_frost_armor'and #enemies>0 and not host:HasModifier('modifier_ogre_magi_frost_armor')then
     s.nextMicro=now+math.max(.5,a:GetCastPoint()+.15);host:CastAbilityOnTarget(host,a,h:GetPlayerOwnerID());Log('phase=host_spell owner='..h:GetPlayerOwnerID()..' name='..name);return
    elseif name=='forest_troll_high_priest_heal'and host:GetHealth()/math.max(1,host:GetMaxHealth())<.7 then
     s.nextMicro=now+math.max(.5,a:GetCastPoint()+.15);host:CastAbilityOnTarget(host,a,h:GetPlayerOwnerID());Log('phase=host_spell owner='..h:GetPlayerOwnerID()..' name='..name);return
    elseif name=='big_thunder_lizard_frenzy'then
     local range=a:GetCastRange(host:GetAbsOrigin(),nil)
     for _,ally in ipairs(FindUnitsInRadius(h:GetTeamNumber(),host:GetAbsOrigin(),nil,range,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_NONE,FIND_ANY_ORDER,false))do
      local attack=ally:GetAttackTarget();local engaged=false;for _,e in ipairs(enemies)do if attack==e then engaged=true;break end end
      if engaged and not ally:HasModifier('modifier_big_thunder_lizard_frenzy')then
       s.nextMicro=now+math.max(.5,a:GetCastPoint()+.15);host:CastAbilityOnTarget(ally,a,h:GetPlayerOwnerID());Log('phase=host_spell owner='..h:GetPlayerOwnerID()..' name='..name);return
      end
     end
    end
   end
  end
 end
 -- A defensive carrier keeps one homeward destination for the entire visit.
 -- Do not create a new roaming/attack task or steer an allied hero.
 if not host:IsRooted()then
  s.home=s.home or(Fountain(h:GetTeamNumber()))
  s.nextMicro=now+.6;host:MoveToPosition(s.home)
 end
end
local function CombatReturn(h,enemies,hp)
 -- Rejoin only an already ongoing visible local fight after substantial healing.
 -- This never moves the carrier, chooses a new objective, or recruits an ally.
 if hp<=.8 or #enemies==0 then return false end
 local enemyHome=Fountain(h:GetTeamNumber()==2 and 3 or 2)
 if(h:GetAbsOrigin()-enemyHome):Length2D()<1850 then return false end
 local a=h:FindAbilityByName('life_stealer_infest');local radius=V(a)and a:GetSpecialValueFor('radius')or 700
 local close=false;for _,e in ipairs(enemies)do if(h:GetAbsOrigin()-e:GetAbsOrigin()):Length2D()<=math.max(0,radius-100)then close=true;break end end
 if not close then return false end
 local count,engaged=1,false
 for _,ally in ipairs(FindUnitsInRadius(h:GetTeamNumber(),h:GetAbsOrigin(),nil,1000,DOTA_UNIT_TARGET_TEAM_FRIENDLY,DOTA_UNIT_TARGET_HERO,DOTA_UNIT_TARGET_FLAG_NONE,FIND_ANY_ORDER,false))do
  if V(ally)and ally~=h and ally:IsAlive()and not ally:IsIllusion()then
   count=count+1;local target=ally:GetAttackTarget();for _,e in ipairs(enemies)do if target==e then engaged=true;break end end
  end
 end
 return engaged and count>=#enemies
end
function X.Step(h,now)
 if not Bot(h)then return end
 local key=h:entindex();local s=sessions[key]
 if not h:IsAlive()or not h:HasModifier('modifier_life_stealer_infest')then
  if s then Log('phase=returned owner='..h:GetPlayerOwnerID()..' age='..(now-s.at));sessions[key]=nil end
  return
 end
 local effect=h:FindModifierByName('modifier_life_stealer_infest');if not effect then return end
 if s and(s.owner~=h or s.effect~=effect)then sessions[key]=nil;s=nil end
 local host=Host(h)
 if not s then s={at=now,host=host,nextOrder=-999,owner=h,effect=effect};sessions[key]=s;Log('phase=entered owner='..h:GetPlayerOwnerID()..' host='..tostring(V(host)and host:GetUnitName()))end
 if V(host)then s.host=host end
 -- Enemy heroes are never controlled. Scepter has its own finite native
 -- duration and attacks; do not prematurely Consume it as a healing taxi.
 if V(s.host)and s.host:IsHero()and s.host:GetTeamNumber()~=h:GetTeamNumber()then return end
 local age=now-s.at;if age<1 or now<s.nextOrder then return end
 -- Unknown Scepter host: allow the native finite enemy-hero cycle to finish
 -- before any missing-host fallback. Never force an early burst blindly.
 if not V(s.host)and h:HasScepter()and age<=4.5 then return end
 local hp=h:GetHealth()/math.max(1,h:GetMaxHealth());local carrier=s.host
 local critical=V(carrier)and carrier:GetHealth()/math.max(1,carrier:GetMaxHealth())<.15
 local lost=not V(carrier)or not carrier:IsAlive()
 local enemies=VisibleEnemies(h,800)
 Summons(h,carrier,s,now,enemies)
 local combatReturn=CombatReturn(h,enemies,hp)
 if not((hp>.65 and #enemies==0)or combatReturn or age>12 or critical or lost and age>2)then Micro(h,carrier,s,now,hp,enemies);return end
 local a=h:FindAbilityByName('life_stealer_consume')
 if not V(a)or a:IsHidden()or not a:IsActivated()or not a:IsFullyCastable()then return end
 s.nextOrder=now+.5
 h:CastAbilityNoTarget(a,h:GetPlayerOwnerID())
 Log('phase=consume_attempt owner='..h:GetPlayerOwnerID()..' age='..age..' hp='..hp..' combatReturn='..tostring(combatReturn))
 -- Keep state until the actual modifier disappears; an order is not success.
end
function X.Install()
 if installed then return end
 assert(GameRules and Entities and PlayerResource,'Infest runtime needs the existing server framework')
 local fort=assert(Entities:FindByName(nil,'dota_goodguys_fort'))
 installed=true;local owners={};local nextScan=-999
 fort:SetContextThink('ohaInfestRuntime',function()
  if GameRules:State_Get()>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
  local now=Time()
  if now>=nextScan then nextScan=now+1;owners={}
   for id=0,23 do local h=PlayerResource:GetSelectedHeroEntity(id)
    if Bot(h)and V(h:FindAbilityByName('life_stealer_infest'))then
     owners[#owners+1]=h
    end
   end
  end
  for _,h in ipairs(owners)do if V(h)then local ok,err=pcall(X.Step,h,now)
   if not ok and now>=(h._ohaInfestErrorNext or -999)then h._ohaInfestErrorNext=now+5;Log('phase=error owner='..h:GetPlayerOwnerID()..' detail='..tostring(err))end
  end end
  return .1
 end,.1)
 Log('phase=installed scope=owned_infest_exit_and_carrier')
end
return X
