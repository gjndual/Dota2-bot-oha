-- Readonly public terrain survey. No gameplay changes.
local E=print;local h=Entities:FindByName(nil,'dota_goodguys_fort')
for id=0,9 do local u=PlayerResource:GetSelectedHeroEntity(id);if u then local p=u:GetAbsOrigin();E('[NAV742_SERVER_HERO] pid='..id..' point='..tostring(p)..' traversable='..tostring(GridNav:IsTraversable(p))..' blocked='..tostring(GridNav:IsBlocked(p))..' ground='..GetGroundHeight(p,nil))end end
local y=-9216;local step=32
h:SetContextThink('readonly_nav742',function()
 for row=1,4 do
  if y>9216 then E('[NAV742_DONE] min=-9216 max=9216 step=32 readonly=true');return nil end
  local t,b,z={},{},{}
  for x=-9216,9216,step do local p=Vector(x,y,0);t[#t+1]=GridNav:IsTraversable(p)and'1'or'0';b[#b+1]=GridNav:IsBlocked(p)and'1'or'0';z[#z+1]=tostring(math.floor(GetGroundHeight(p,nil)+.5))end
  E('[NAV742_ROW] y='..y..' traversable='..table.concat(t)..' blocked='..table.concat(b)..' heights='..table.concat(z,','));y=y+step
 end
 return .03
end,0)
