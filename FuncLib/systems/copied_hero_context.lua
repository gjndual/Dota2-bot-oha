-- One controller for the actual copied kit. No purchasing, leveling or macro ownership.
local X={}
local plans={'_coldFeetSetup','_puckPlan','_facingCast','_enigmaCombo','_invokerPlan','_darkSeerPlan'}
local function Own(b)return b and b==GetBot()and not b:IsNull()and b:IsAlive()and not b:IsIllusion()and b:GetUnitName()=='npc_dota_hero_morphling'end
function X.AllowOrder(b,a)
 if not b or not b._copiedHeroActiveCall then return true end
 if not a or a:IsNull()then return false end
 local n=a:GetName();if n:find('item_',1,true)==1 then return true end
 return not n:find('morphling_',1,true)and not a:IsUltimate()and not a:IsHidden()and a:IsActivated()and a:IsTrained()
end
function X.RecordAccepted(b,a)
 if b and b._copiedHeroActiveCall and a and not a:IsNull()and not a:GetName():find('item_',1,true)then b._copiedHeroAcceptedSkillSerial=(b._copiedHeroAcceptedSkillSerial or 0)+1 end
end
function X.UltimateReserve(b,a,normal)
 if b and b._copiedHeroActiveCall then return 0 end
 return normal
end
function X.Clear(b)
 local s=b and b._copiedHeroPlans
 if s then for key,value in pairs(s)do if b[key]==value then b[key]=nil end end end
 if b then b._copiedHeroPlans=nil;b._copiedHeroActiveCall=nil end
end
function X.Resolve(b,heroName,cache)
 if not Own(b)or type(heroName)~='string'or not heroName:match('^npc_dota_hero_[%w_]+$')or heroName=='npc_dota_hero_morphling'then return nil end
 local first=b:GetAbilityInSlot(0);if not first or first:IsNull()or first:GetName()=='morphling_waveform'then return nil end
 local previous=cache[heroName];if previous and previous.failedUntil and DotaTime()<previous.failedUntil then return nil end;local kit={};local changed=not previous or not previous.controller
 for i=0,7 do local a=b:GetAbilityInSlot(i);if a and a:IsNull()then a=nil end;kit[i]=a;if previous and previous.kit and previous.kit[i]~=a then changed=true end end
 if changed then
  X.Clear(b)
  local Fu=require(GetScriptDirectory()..'/FuncLib/func_utils');local oldAbilities,oldTalents=Fu.Skill.GetAbilityList,Fu.Skill.GetTalentList
  Fu.Skill.GetAbilityList=function(u)
   local original=oldAbilities(u);if u~=b then return original end
   local list={};for i=1,5 do local n=original[i];local a=n and b:GetAbilityByName(n)
    list[i]=a and not a:IsNull()and not n:find('morphling_',1,true)and not a:IsUltimate()and n or'generic_hidden'
   end;list[6]='generic_hidden';return list
  end
  -- Morph's own talent slots are not the copied hero's talent slots.
  -- Native copied ability special values remain authoritative.
  Fu.Skill.GetTalentList=function(u)if u~=b then return oldTalents(u)end;return{'generic_hidden','generic_hidden','generic_hidden','generic_hidden','generic_hidden','generic_hidden','generic_hidden','generic_hidden'}end
  local ok,controller=pcall(dofile,GetScriptDirectory()..'/BotsLib/'..heroName:gsub('npc_dota_',''))
  Fu.Skill.GetAbilityList,Fu.Skill.GetTalentList=oldAbilities,oldTalents
  if not ok or not controller then
   if DotaTime()>(b._copiedHeroLoadErrorAt or -999)+2 then b._copiedHeroLoadErrorAt=DotaTime();print('[COPIED_HERO_CONTEXT] phase=load_failed hero='..heroName..' detail='..tostring(controller))end
   cache[heroName]={kit=kit,failedUntil=DotaTime()+2};return nil
  end
  previous={kit=kit,controller=controller};cache[heroName]=previous
  print('[COPIED_HERO_CONTEXT] t='..DotaTime()..' pid='..b:GetPlayerID()..' phase=native_kit_rebound hero='..heroName)
 end
 return previous.controller
end
function X.Run(b,heroName,cache)
 local c=X.Resolve(b,heroName,cache);if not c or not c.SkillsComplement then return false end
 -- Engine may visit the same kit through several ability slots in one tick.
 if b._copiedHeroRunAt==DotaTime()then return true end;b._copiedHeroRunAt=DotaTime()
 local prior={};for _,k in ipairs(plans)do prior[k]=b[k]end
 b._copiedHeroActiveCall=heroName;local ok,err=pcall(c.SkillsComplement);b._copiedHeroActiveCall=nil
 b._copiedHeroPlans=b._copiedHeroPlans or{}
 for _,k in ipairs(plans)do if b[k]and b[k]~=prior[k]then b._copiedHeroPlans[k]=b[k]end end
 if not ok then print('[COPIED_HERO_CONTEXT] phase=run_failed hero='..heroName..' detail='..tostring(err));return false end
 return true
end
return X
