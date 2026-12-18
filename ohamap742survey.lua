-- Temporary readonly7.42 map survey. Never orders, moves or creates units.
local E=print
E('[MAP742_BEGIN] Entities='..type(Entities)..' GameRules='..type(GameRules))
local function Survey()
local function read(u,m,...)
 local f=u[m];if type(f)~='function'then return nil end
 local ok,v=pcall(f,u,...);if ok then return v end
end
local function val(v) if type(v)=='table'then return tostring(v)end;return tostring(v or'')end
local filters={'tower','fort','rax','fountain','lotus','wisdom','rune','outpost','watch','portal','gate','roshan','miniboss','spawner','neutral','shop','barracks','tormentor','ward_spot','lantern'}
OHA_MAP742={}
local u=Entities:First();local count,matched=0,0
while u and count<30000 do
 count=count+1
 local cls=read(u,'GetClassname')or'';local name=read(u,'GetName')or'';local unit=read(u,'GetUnitName')or''
 local all=string.lower(cls..' '..name..' '..unit);local match=false
 for _,f in ipairs(filters)do if string.find(all,f,1,true)then match=true;break end end
 if match then
  matched=matched+1;local p=read(u,'GetAbsOrigin');local id=read(u,'entindex')or count
  local row={class=cls,name=name,unit=unit,p=p,entity=u};OHA_MAP742[#OHA_MAP742+1]=row
  E('[MAP742_ENTITY] mode='..tostring(GameRules.GetGameMode and GameRules:GetGameMode()or'unknown')..' id='..id..' class='..cls..' name='..name..' unit='..unit..' team='..val(read(u,'GetTeamNumber'))..' pos='..val(p)..' traversable='..tostring(p and GridNav:IsTraversable(p))..' blocked='..tostring(p and GridNav:IsBlocked(p)))
  if string.find(all,'lotus',1,true)or string.find(all,'wisdom',1,true)or string.find(all,'portal',1,true)or string.find(all,'miniboss',1,true)then
   for i=0,(read(u,'GetAbilityCount')or 0)-1 do local a=read(u,'GetAbilityByIndex',i);if a then E('[MAP742_ABILITY] entity='..id..' slot='..i..' name='..val(read(a,'GetAbilityName'))..' behavior='..val(read(a,'GetBehaviorInt'))..' level='..val(read(a,'GetLevel')))end end
  end
 end
 u=Entities:Next(u)
end
E('[MAP742_DONE] mode='..tostring(GameRules.GetGameMode and GameRules:GetGameMode()or'unknown')..' state='..GameRules:State_Get()..' total='..count..' matched='..matched..' readonly=true')

end
local ok,err=pcall(Survey);print("[MAP742_STATUS] ok="..tostring(ok).." error="..tostring(err))
