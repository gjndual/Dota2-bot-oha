local OhaFacing=require(GetScriptDirectory()..'/FuncLib/systems/safe_facing')
-- Local channel evidence only: never starts an approach, team task or hidden-position query.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
local function OwnHurt(a,e,seconds)return a==GetBot()and a:WasRecentlyDamagedByHero(e,seconds)end
local function Name(a)return a and not a:IsNull()and a:GetName()or nil end
X.Profiles={
 oracle_fortunes_end={preReleaseCombat=true},ringmaster_tame_the_beasts={preReleaseCombat=true},
 shadow_shaman_shackles={timedVictim=true,mods={'modifier_shadow_shaman_shackles'}},
 pudge_dismember={timedVictim=true,mods={'modifier_pudge_dismember'}},
 bane_fiends_grip={timedVictim=true,mods={'modifier_bane_fiends_grip'}},
 enigma_black_hole={mods={'modifier_enigma_black_hole_pull'}},
 lich_sinister_gaze={timedVictim=true,mods={'modifier_lich_sinister_gaze'}},
 primal_beast_pulverize={mods={'modifier_primal_beast_pulverize','modifier_primal_beast_pulverize_debuff'}},
 warlock_upheaval={mods={'modifier_warlock_upheaval','modifier_warlock_upheaval_debuff'},area=true},
 pugna_life_drain={mods={'modifier_pugna_life_drain','modifier_pugna_life_drain_slow'}},
 witch_doctor_death_ward={area=true,wardArea=true},crystal_maiden_freezing_field={area=true,selfRadius=true},
 drow_ranger_multishot={area=true},elder_titan_echo_stomp={selfRadius=true},
 keeper_of_the_light_illuminate={protectOnly=true},windrunner_powershot={protectOnly=true},
 hoodwink_sharpshooter={protectOnly=true},tinker_rearm={protectOnly=true},
 item_starforge={preReleaseCombat=true,preReleaseOnly=true},
 item_meteor_hammer={preReleaseCombat=true,preReleaseOnly=true}}
local generic={generic=true}
function X.Active(u)
 if not V(u)or not u:IsChanneling()then return nil end
 local a=u:GetCurrentActiveAbility();local n=Name(a);local p=n and X.Profiles[n]
 -- Actual runtime channel and active native ability are required. Unlisted
 -- channels receive shared ally protection; enemy interrupts still require
 -- local harm or documented existing-combat inference below, never a guessed cast point or automatic approach.
 if n then return p or generic,a,n end
end
local wardFrame,wardUnits
local function WardThreat(e,a)
 if not GetUnitList then return false end
 if wardFrame~=DotaTime()then wardFrame=DotaTime();wardUnits=GetUnitList(UNIT_LIST_ENEMIES)or{}end
 for _,w in ipairs(wardUnits)do
  if V(w)and w:CanBeSeen()and w:GetUnitName():find('witch_doctor_death_ward',1,true)
   and w:GetTeam()==e:GetTeam()and w:GetPlayerID()==e:GetPlayerID()
   and not a:IsAttackImmune()
   and GetUnitToUnitDistance(w,a)<=w:GetAttackRange()+a:GetBoundingRadius()then return true end
 end
 return false
end
function X.VisibleHarm(e,a,cfg)
 if not V(a)or a:IsIllusion()or a:IsInvulnerable()or cfg.protectOnly then return false end
 for _,mod in ipairs(cfg.mods or{})do if a:HasModifier(mod)then return true end end
 if cfg.wardArea then return WardThreat(e,a)end
 if cfg.selfRadius then
  local active=e:GetCurrentActiveAbility();local r=active and math.max(active:GetAOERadius(),active:GetSpecialValueInt('radius'))or 0
  return r>0 and GetUnitToUnitDistance(e,a)<=r
 end
 if cfg.preReleaseCombat and a:GetAttackTarget()==e and OhaFacing.Check(e,a:GetLocation(),25)then
  local active=e:GetCurrentActiveAbility();local reach=active and active:GetCastRange()+active:GetAOERadius()or 0
  if reach>0 and GetUnitToUnitDistance(e,a)<=reach then return true,'pre_release_combat'end
 end
 return false
end
function X.Harms(e,a,cfg)
 local visible,why=X.VisibleHarm(e,a,cfg);if visible then return true,why end
 -- Recent damage history is exposed for this acting bot, not arbitrary unit handles.
 if a==GetBot()and not cfg.protectOnly and not cfg.preReleaseOnly
  and OwnHurt(a,e,.8)then return true end
 return false
end

function X.Remaining(a,cfg)
 if not cfg.timedVictim then return 0 end
 local left=0
 for _,mod in ipairs(cfg.mods or{})do
  if a:HasModifier(mod)then local i=a:GetModifierByName(mod)
   if i and i>=0 then local d=a:GetModifierRemainingDuration(i);if d>0 then left=math.max(left,d)end end
  end
 end
 return left
end
function X.Threat(e,a,Fu)
 if not V(e)or not e:CanBeSeen()or not e:IsHero()or Fu.IsSuspiciousIllusion(e)
  or e:IsInvulnerable()or e:IsStunned()or e:IsHexed()then return false end
 if GetUnitToUnitDistance(e,a)>1200 then return false end
 if e:GetAttackTarget()==a or OwnHurt(a,e,.8)then return true end
 return not e:IsSilenced()and(e:IsCastingAbility()or e:IsUsingAbility())and OhaFacing.Check(e,a:GetLocation(),25)
end
function X.ProtectThreat(b,Fu)
 local best,score,ally
 for _,a in ipairs(b:GetNearbyHeroes(1200,false,BOT_MODE_NONE)or{})do
  if a~=b and V(a)and not a:IsIllusion()and not a:IsInvulnerable()and X.Active(a)then
   for _,e in ipairs(b:GetNearbyHeroes(1400,true,BOT_MODE_NONE)or{})do
    local legacy=e:GetUnitName()=='npc_dota_hero_rubick'and a:GetUnitName()=='npc_dota_hero_enigma'
      and Name(a:GetCurrentActiveAbility())=='enigma_black_hole'and V(e)and e:CanBeSeen()
      and not Fu.IsSuspiciousIllusion(e)and not Fu.IsDisabled(e)
    if legacy or X.Threat(e,a,Fu)then
     local value=(e:GetAttackTarget()==a and 50 or 0)+(OwnHurt(a,e,.8)and 50 or 0)+(legacy and 100 or 0)-GetUnitToUnitDistance(e,a)*.02
     if not score or value>score then best,score,ally=e,value,a end
    end
   end
  end
 end
 return best,ally
end
function X.ThreatenedChannel(a,es,Fu)
 if not V(a)or a:IsInvulnerable()or not X.Active(a)then return false end
 for _,e in ipairs(es or{})do if X.Threat(e,a,Fu)then return true end end
 return false
end
-- Banish/cyclone protection must not casually cancel a useful allied channel.
-- Force Staff is deliberately absent: native item notes say it preserves actions.
local disruptive={item_wind_waker=true,obsidian_destroyer_astral_imprisonment=true,
 shadow_demon_disruption=true,earth_spirit_petrify=true,pudge_dismember=true}
function X.AllowAllyOrder(b,action,spell,target)
 if not action:find('OnEntity',1,true)or not V(b)or not V(target)or target==b
  or target:GetTeam()~=b:GetTeam()or not disruptive[Name(spell)]or not X.Active(target)then return true end
 -- A critically injured channeler can still receive the existing last-resort save.
 if HP(target)>.15 then return false end
 if target==GetBot()and target:WasRecentlyDamagedByAnyHero(.6)then return true end
 local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils')
 for _,e in ipairs(b:GetNearbyHeroes(1400,true,BOT_MODE_NONE)or{})do
  if X.Threat(e,target,Fu)then return true end
 end
 return false
end
return X
