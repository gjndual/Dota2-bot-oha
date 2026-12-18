-- Earth Splitter evaluates its actual delayed line, not an 800-radius circle.
local X={}
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
local function Held(e,delay)
 for _,name in ipairs({'modifier_faceless_void_chronosphere_freeze','modifier_enigma_black_hole_pull','modifier_elder_titan_echo_stomp','modifier_elder_titan_echo_stomp_sleep'})do
  local i=e:GetModifierByName(name);if i>=0 and e:GetModifierRemainingDuration(i)>=delay+.15 then return true end
 end
 return false
end
function X.Consider(b,a,Fu,context)
 if not a or a:IsNull()or not a:IsFullyCastable()or b:IsCastingAbility()or b:IsChanneling()then return 0 end
 local range=a:GetCastRange();if range<=0 then range=a:GetSpecialValueInt('AbilityCastRange')end
 local delay=math.max(.1,a:GetSpecialValueFloat('crack_time'))+a:GetCastPoint()
 local width=math.max(1,a:GetSpecialValueFloat('crack_width'))*.5
 local percent=a:GetSpecialValueFloat('damage_pct')/100
 local enemies=require(GetScriptDirectory()..'/FuncLib/systems/engagement_policy').Enemies(b,b:GetLocation(),math.min(1600,range),Fu,true)
 local here=b:GetLocation();local best,bestScore
 for _,e in ipairs(enemies)do if Fu.CanCastOnNonMagicImmune(e)and not e:IsInvulnerable()then
  local held=Held(e,delay);local aim=held and e:GetLocation()or Fu.GetCorrectLoc(e,delay)
  local len=D(here,aim)
  if len>80 and len<=range then
   local dx,dy=(aim.x-here.x)/len,(aim.y-here.y)/len;local hits,cores=0,0
   for _,u in ipairs(enemies)do if not u:IsInvulnerable()and Fu.CanCastOnNonMagicImmune(u)then
    local p=Held(u,delay)and u:GetLocation()or Fu.GetCorrectLoc(u,delay);local vx,vy=p.x-here.x,p.y-here.y
    local along=vx*dx+vy*dy;local perpendicular=math.abs(vx*dy-vy*dx)
    if along>=0 and along<=range and perpendicular<=width then hits=hits+1;if Fu.IsCore(u)then cores=cores+1 end end
   end end
   local raw=e:GetMaxHealth()*percent*.5
   local damage=e:GetActualIncomingDamage(raw,DAMAGE_TYPE_MAGICAL)+e:GetActualIncomingDamage(raw,DAMAGE_TYPE_PHYSICAL)
   local kill=held and damage>=e:GetHealth()*1.08
   local useful=(context and hits>=2 and cores>=1)or held and Fu.IsCore(e)or kill
   if useful then local score=hits*100+cores*20+(held and 30 or 0)+(kill and 60 or 0)
    if not bestScore or score>bestScore then best,bestScore=aim,score end
   end
  end
 end end
 if best then return BOT_ACTION_DESIRE_HIGH,best end
 return BOT_ACTION_DESIRE_NONE
end
return X
