-- Morph owns form choice; the copied controller owns only its available basic kit.
local X={Revision='B305-native218-r2'}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function Basic(a)return a and not a:IsNull()and not a:GetName():find('morphling_',1,true)and not a:GetName():find('item_',1,true)and not a:IsUltimate()and not a:IsPassive()and not a:IsHidden()and a:IsTrained()and a:IsActivated()end
function X.ScoreTarget(b,e,weight)
 if not V(e)then return 0 end
 local count,damage,affordable=0,0,0
 for i=0,7 do local a=e:GetAbilityInSlot(i);if Basic(a)then count=count+1;damage=damage+math.max(0,a:GetAbilityDamage());if b:GetMana()>=a:GetManaCost()then affordable=affordable+1 end end end
 if count==0 or affordable==0 then return 0 end
 return math.max(.1,weight or .1)*(count+affordable+math.min(4,damage/200))/(1+GetUnitToUnitDistance(b,e)/1500)
end
function X.Begin(b,hero)
 b._morphCopiedPolicy={hero=hero,switchAt=DotaTime(),readyAt=DotaTime()+.8,lastUseful=DotaTime()}
end
function X.Clear(b)
 require(GetScriptDirectory()..'/FuncLib/systems/copied_hero_context').Clear(b);b._morphCopiedPolicy=nil
end
local function Status(b,target)
 local now=DotaTime();local ready=0;local nextReady=math.huge
 for i=0,7 do local a=b:GetAbilityInSlot(i)
  if Basic(a)and b:GetMana()>=a:GetManaCost()then
   local cd=a:GetCooldownTimeRemaining();if cd>.25 then nextReady=math.min(nextReady,now+cd)end
   local range=a:GetCastRange();local noTarget=math.floor(a:GetBehavior()/4)%2==1
   local legal=noTarget or range<=0 or V(target)and GetUnitToUnitDistance(b,target)<=range+125
   if cd<=.25 and legal then ready=ready+1 end
  end
 end
 return ready,nextReady==math.huge and now+8 or nextReady
end
local function PendingCopy(b,hero)
 if hero=='npc_dota_hero_puck'then
  local jaunt=b:GetAbilityByName('puck_ethereal_jaunt')
  return jaunt and not jaunt:IsNull()and jaunt:IsActivated()and require(GetScriptDirectory()..'/FuncLib/hero/puck_tactics').OwnOrb(b)~=nil
 end
 return false
end
local function Sustain(b,hero,ctx)
 if not ctx.isEngaging or not V(ctx.target)or not ctx.target:CanBeSeen()then return false end
 local range=b:GetAttackRange()+200
 if hero=='npc_dota_hero_terrorblade'then
  local transforming=b:HasModifier('modifier_terrorblade_metamorphosis_transform_aura')
  if transforming then local a=b:GetAbilityByName('terrorblade_metamorphosis');if a and not a:IsNull()then range=range+math.max(0,a:GetSpecialValueInt('bonus_range'))end end
  return GetUnitToUnitDistance(b,ctx.target)<=range and(transforming or b:HasModifier('modifier_terrorblade_metamorphosis')or b:HasModifier('modifier_terrorblade_metamorphosis_transform'))
 end
 if GetUnitToUnitDistance(b,ctx.target)>range then return false end
 if hero=='npc_dota_hero_obsidian_destroyer'then local a=b:GetAbilityByName('obsidian_destroyer_arcane_orb');return a and not a:IsNull()and a:IsTrained()end
 return false
end
function X.Step(b,Fu,ctx,hero,baseForm,toggle,cache)
 local now=DotaTime();local s=b._morphCopiedPolicy
 if not s or s.hero~=hero then X.Begin(b,hero);s=b._morphCopiedPolicy end
 local form=baseForm and'base'or'copy'
 if s.form~=form then s.form=form;s.enteredAt=now;require(GetScriptDirectory()..'/FuncLib/systems/copied_hero_context').Clear(b)end
 if b:IsChanneling()then
  local active=b:GetCurrentActiveAbility()
  -- Let the copied hero perform its own legal channel cancellation; never touch TP/items.
  if not baseForm and Basic(active)then require(GetScriptDirectory()..'/FuncLib/systems/copied_hero_context').Run(b,hero,cache)end
  return not baseForm
 end
 if b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return not baseForm end
 local safeToggle=toggle and Fu.CanCastAbility(toggle)
 if baseForm then
  if safeToggle and now>=s.readyAt and now-s.switchAt>=.8 and ctx.isEngaging and not ctx.isRetreating and ctx.hp>.5 and V(ctx.target)and Fu.IsInRange(b,ctx.target,900)then
   b:Action_UseAbility(toggle);s.switchAt=now;print('[MORPH_COPY_POLICY] t='..now..' pid='..b:GetPlayerID()..' phase=reenter hero='..hero);return true
  end
  return false
 end
 local ready,nextReady=Status(b,ctx.target)
 local emergency=ctx.isRetreating or ctx.hp<.35 and #(ctx.enemies or{})>0
 local missingTarget=not V(ctx.target)and #(ctx.enemies or{})==0
 local canReturn=now-(s.enteredAt or now)>=.5 and now-(s.lastUseful or now)>=.35
 -- Give a legal copied escape/control spell the opportunity before returning to Waveform.
 local prior=b._copiedHeroAcceptedSkillSerial or 0
 local ok=require(GetScriptDirectory()..'/FuncLib/systems/copied_hero_context').Run(b,hero,cache)
 if(b._copiedHeroAcceptedSkillSerial or 0)~=prior then s.lastUseful=now;return true end
 if b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b:NumQueuedActions()>0 then return true end
 if PendingCopy(b,hero)then return true end
 if safeToggle and(emergency and canReturn or canReturn and(ready==0 and not Sustain(b,hero,ctx)or missingTarget))then
  b:Action_UseAbility(toggle);s.readyAt=math.max(now+1,nextReady);s.switchAt=now;print('[MORPH_COPY_POLICY] t='..now..' pid='..b:GetPlayerID()..' phase=return hero='..hero..' emergency='..tostring(emergency)..' hp='..ctx.hp..' ready='..ready..' missingTarget='..tostring(missingTarget)..' nextIn='..(s.readyAt-now));return true
 end
 if not ok and canReturn then s.readyAt=now+5;if safeToggle then b:Action_UseAbility(toggle);s.switchAt=now end end
 return true
end
return X
