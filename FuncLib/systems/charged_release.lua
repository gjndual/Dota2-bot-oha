-- A real, nearly expired Concoction needs a legal throw before ordinary buffs/items.
-- Capability based: Alchemist, stolen and copied versions share this owner-local check.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
-- Some client modifiers have an indefinite native duration (negative remaining).
-- Observe the owner's real brewing state and read this client's actual explosion special.
function X.Observe(b)
 if not b or b~=GetBot()or not V(b)then if b then b._chargedReleaseWatch=nil end;return end
 local i=b:GetModifierByName('modifier_alchemist_unstable_concoction')
 if not i or i<0 then b._chargedReleaseWatch=nil;return end
 local brew=b:GetAbilityByName('alchemist_unstable_concoction')
 if not brew or brew:IsNull()then b._chargedReleaseWatch=nil;return end
 local duration=brew:GetSpecialValueFloat('brew_explosion')
 if not duration or duration<=0 or duration>20 then return end
 if not b._chargedReleaseWatch then b._chargedReleaseWatch={at=DotaTime(),deadline=DotaTime()+duration}end
end
function X.State(b,a)
 if not b or b~=GetBot()or not a or a:IsNull()or a:GetName()~='alchemist_unstable_concoction_throw'then return nil end
 X.Observe(b)
 local index=b:GetModifierByName('modifier_alchemist_unstable_concoction')
 if not index or index<0 then return nil end
 local brew=b:GetAbilityByName('alchemist_unstable_concoction')
 if not brew or brew:IsNull()then return nil end
 local duration,full=brew:GetSpecialValueFloat('brew_explosion'),brew:GetSpecialValueFloat('brew_time')
 if duration<=0 or full<=0 then return nil end
 local remaining=b:GetModifierRemainingDuration(index)
 if remaining and remaining<0 then local watch=b._chargedReleaseWatch;remaining=watch and watch.deadline-DotaTime()end
 if not remaining or remaining<=0 then return nil end
 return {remaining=remaining,elapsed=math.max(0,duration-remaining),full=full,brew=brew,
  urgent=remaining<=math.max(.95,a:GetCastPoint()+.55)}
end
function X.Remaining(b,a)
 local s=X.State(b,a)
 if s and s.urgent and not a:IsHidden()and a:IsFullyCastable()then return s.remaining end
end
function X.Urgent(b,a)return X.Remaining(b,a)~=nil end
function X.Range(b,a)
 local bonus=b.GetCastRangeBonus and b:GetCastRangeBonus()or 0
 return math.min(1600,math.max(0,a:GetCastRange()+bonus-15))
end
function X.CanTarget(b,a,e,range)
 return V(e)and e:IsHero()and e:CanBeSeen()and e:GetTeam()~=b:GetTeam()
  and not e:IsInvulnerable()and not e:IsMagicImmune()and GetUnitToUnitDistance(b,e)<=range
  and require(GetScriptDirectory()..'/FuncLib/systems/control_chain').EntityTargetLegal(b,a,e)
end
function X.SelectTarget(b,a,Fu,enemies,range,urgent)
 local best,score
 for _,e in ipairs(enemies or{})do
  if X.CanTarget(b,a,e,range)then
   local illusion=e:IsIllusion()or Fu.IsSuspiciousIllusion(e)
   local reflected=Fu.IsReflectingSpells and Fu.IsReflectingSpells(e)
   if urgent or not illusion and not reflected then
    local value=(illusion and 0 or 1000)-(reflected and 1800 or 0)-GetUnitToUnitDistance(b,e)*.1
     +(e:IsChanneling()and 100 or 0)
    if not score or value>score then best,score=e,value end
   end
  end
 end
 return best
end
local function SoftProtected(e)
 return e:HasModifier('modifier_dazzle_shallow_grave')or e:HasModifier('modifier_abaddon_borrowed_time')
  or e:HasModifier('modifier_oracle_false_promise_timer')
end
-- Re-evaluate the current legal targets every tick; no chase or macro task.
function X.Choose(b,a,Fu)
 local s=X.State(b,a);if not s or a:IsHidden()or not a:IsFullyCastable()then return nil,s end
 local range=X.Range(b,a);local enemies=b:GetNearbyHeroes(range,true,BOT_MODE_NONE)or{}
 if s.urgent then return X.SelectTarget(b,a,Fu,enemies,range,true),s,'deadline' end
 local primary=Fu.GetProperTarget(b);local best,bestScore,reason
 local releaseAt=math.max(0,s.full-a:GetCastPoint()-.2)
 for _,e in ipairs(enemies)do
  if X.CanTarget(b,a,e,range)and not e:IsIllusion()and not Fu.IsSuspiciousIllusion(e)
   and not(Fu.IsReflectingSpells and Fu.IsReflectingSpells(e))then
   local distance=GetUnitToUnitDistance(b,e)
   local future=e:GetExtrapolatedLocation(math.max(.35,a:GetCastPoint()+.15))
   local fleeing=future and GetUnitToLocationDistance(b,future)>range-25 and s.elapsed>=.75
   local victim=e:GetAttackTarget()
   local rescue=V(victim)and victim:IsHero()and not victim:IsIllusion()and victim:GetTeam()==b:GetTeam()and victim:GetHealth()/math.max(1,victim:GetMaxHealth())<.4
    and victim:WasRecentlyDamagedByHero(e,1)
   local damage=s.brew:GetSpecialValueInt('max_damage')*math.min(1,s.elapsed/s.full)
   local kill=not SoftProtected(e)and Fu.CanKillTarget(e,damage,DAMAGE_TYPE_PHYSICAL)
   local retreat=Fu.IsRetreating(b)and s.elapsed>=math.min(2,s.full*.4)
   local full=s.elapsed>=releaseAt
   if e:IsChanneling()or rescue or kill or fleeing or retreat or full then
    local score=(e:IsChanneling()and 3000 or rescue and 2200 or kill and 1700 or fleeing and 1400 or retreat and 1100 or 800)
     +(e==primary and 80 or 0)-(SoftProtected(e)and 700 or 0)-distance*.1
    if not bestScore or score>bestScore then best,bestScore,reason=e,score,e:IsChanneling()and'interrupt'or rescue and'rescue'or kill and'partial_damage_kill'or fleeing and'leaving_range'or retreat and'retreat'or'full_brew' end
   end
  end
 end
 return best,s,reason
end
-- Decline a new ordinary channel that would overrun an active self-charge.
function X.BlockNewChannel(b,a)
 if b~=GetBot()or not a or a:IsNull()or a:GetChannelTime()<=0 or b:IsChanneling()then return false end
 if a:GetName()=='puck_phase_shift'or a:GetName()=='riki_tricks_of_the_trade'then return false end
 if(b:IsUsingAbility()or b:IsCastingAbility())and b:GetCurrentActiveAbility()==a then return false end
 local s=X.State(b,b:GetAbilityByName('alchemist_unstable_concoction_throw'))
 return s and s.remaining<a:GetCastPoint()+a:GetChannelTime()+.6 or false
end
function X.RageForBrew(b,r,Fu,s)
 if not s or s.urgent or not r or r:IsNull()or r:IsHidden()or not r:IsFullyCastable()
  or b:IsChanneling()or b:IsStunned()or b:IsHexed()or b:IsSilenced()then return false end
 local transform=r:GetSpecialValueFloat('transformation_time')
 if s.remaining<=math.max(.35,transform)+.45 then return false end
 local threat=false
 for _,e in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
  if V(e)and e:CanBeSeen()and not e:IsIllusion()and(e:GetAttackTarget()==b or b:WasRecentlyDamagedByHero(e,3))then threat=true;break end
 end
 return threat and(b:IsRooted()or b:GetHealth()/math.max(1,b:GetMaxHealth())<.45)
end
function X.Try(b,Fu)
 X.Observe(b)
 if not V(b)or b~=GetBot()or b:IsIllusion()or b:IsInvulnerable()or b:IsChanneling()
  or b:IsUsingAbility()or b:IsCastingAbility()or b:IsStunned()or b:IsHexed()or b:IsSilenced()
  or b:NumQueuedActions()>0 then return false end
 local a=b:GetAbilityByName('alchemist_unstable_concoction_throw')
 if not a or a:IsNull()or a:IsHidden()or not a:IsFullyCastable()then return false end
 local remaining=X.Remaining(b,a);if not remaining then return false end
 local range=X.Range(b,a)
 local best=X.SelectTarget(b,a,Fu,b:GetNearbyHeroes(range,true,BOT_MODE_NONE),range,true)
 if not best then return false end
 local serial=b._ohaAbilityOrderSerial or 0
 b:Action_UseAbilityOnEntity(a,best)
 if(b._ohaAbilityOrderSerial or 0)==serial then return false end
 print('[CHARGED_RELEASE] t='..DotaTime()..' pid='..b:GetPlayerID()..' spell=alchemist_unstable_concoction_throw remaining='..remaining..' target='..best:GetUnitName())
 return true
end
local raw=X.Try;X.Try=function(b,...)
 local ok,result=pcall(raw,b,...);if ok then return result end
 if b and DotaTime()>=(b._chargedReleaseErrorNext or -1)then b._chargedReleaseErrorNext=DotaTime()+10;print('[EXECUTION_ERROR] module=charged_release error='..tostring(result))end
 return false
end
return X
