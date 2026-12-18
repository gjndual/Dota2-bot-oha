-- Passing sentry to deny an enemy pull camp; never walks or uses observer stock.
-- Human evidence:33 early enemyward cases onthese two exactcurrentmap camps;
-- counts are observations, not proof of counterfactual spawn suppression.
local X={revision=1}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
local camps={
 {id='block_neutralcamp_good_1',team=2,location=Vector(3978.453,-5026.539,136.0),minX=3647.3762207344,maxX=4442.9345707344,minY=-5437.930176,maxY=-4648.111816},
 {id='block_neutralcamp_evil_2',team=3,location=Vector(-3910.784,4829.345,128.0),minX=-4260.0,maxX=-3620.0,minY=4550.3027347188,maxY=5340.7275387188}
}
function X.Available(b,kind)
 local now=DotaTime();local profile=Tempo.Current()
 if kind~='sentry'or now<30 or now>profile.laneSoftEnd then return{}end
 local out={};local p=b:GetLocation()
 for _,s in ipairs(camps)do
  local dx,dy=p.x-s.location.x,p.y-s.location.y
  if s.team~=b:GetTeam()and dx*dx+dy*dy<=600*600
   and IsLocationVisible(s.location)and IsLocationPassable(s.location)then
   -- Leave an enemy camp to a friendly core who is currently farming it.
   local owned=false
   for i=1,5 do local a=GetTeamMember(i)
    if a and not a:IsNull()and a:IsAlive()then local t=a:GetAttackTarget()
     if t and not t:IsNull()and t:IsAlive()and t:GetTeam()==4 then
      local l=t:GetLocation();if l.x>s.minX and l.x<s.maxX and l.y>s.minY and l.y<s.maxY then owned=true;break end
     end
    end
   end
   if not owned then out[#out+1]=s end
  end
 end
 return out
end
return X
