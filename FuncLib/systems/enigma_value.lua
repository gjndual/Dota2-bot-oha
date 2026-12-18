-- Evaluate the current Black Hole opportunity again after refresh; never pre-authorize two casts.
local X={}
local function V(u)return u and not u:IsNull()and u:IsAlive()end
local function HP(u)return u:GetHealth()/math.max(1,u:GetMaxHealth())end
function X.Allow(b,Fu,loc,hole,afterRefresh)
 if not loc or not loc.x or not hole or hole:IsNull()then return false end
 local policy=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy')
 local targets=policy.Enemies(b,loc,hole:GetSpecialValueInt('radius')*.85,Fu,true)
 local available={}
 for _,t in ipairs(targets)do
  if not t:IsInvulnerable()and not t:HasModifier('modifier_enigma_black_hole_pull')then available[#available+1]=t end
 end
 targets=available
 if #targets==0 then return false end
 if require(GetScriptDirectory()..'/FuncLib/systems/defence_boundary').Goal(b,'Action_MoveToLocation',loc)then return false end
 if #targets>=2 then return true end
 -- Ordinary casts and refreshes require two distinct visible real heroes.
 -- Never cancel an already-running channel when its victims move or die.
 return false
end
function X.Record(b,Fu,loc,hole)
 local ids={};for _,t in ipairs(require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').Enemies(b,loc,hole:GetSpecialValueInt('radius'),Fu,true))do ids[#ids+1]=t:GetPlayerID()end
 b._lastBlackHole={at=DotaTime(),ids=ids}
end
function X.Refresh(b,Fu,item)
 if b:IsChanneling()or b:IsUsingAbility()or b:IsCastingAbility()or b._enigmaCombo then return false end
 local hole=b:GetAbilityByName('enigma_black_hole');if not hole or hole:IsNull()or hole:GetCooldownTimeRemaining()<10 then return false end
 if b:GetMana()<hole:GetManaCost()+item:GetManaCost()+50 then return false end
 for _,t in ipairs(b:GetNearbyHeroes(1200,true,BOT_MODE_NONE)or{})do
  if V(t)and t:CanBeSeen()and not Fu.IsSuspiciousIllusion(t)and X.Allow(b,Fu,t:GetLocation(),hole,true)then return true end
 end;return false
end
return X
