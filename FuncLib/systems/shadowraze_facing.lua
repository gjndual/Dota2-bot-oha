-- Validate the actual forward blast at dispatch, including copied/stolen razes.
local X={};local distances={nevermore_shadowraze1=200,nevermore_shadowraze2=450,nevermore_shadowraze3=700}
function X.IsRaze(a)return a and distances[a:GetName()]~=nil end
function X.Hit(b,a,u)
 if not u or u:IsNull()or not u:IsAlive()or not u:CanBeSeen()or u:GetTeam()==b:GetTeam()or u:IsBuilding()then return false end
 local range=a:GetSpecialValueInt('shadowraze_range');if range<=0 then range=distances[a:GetName()]end
 local radius=a:GetSpecialValueInt('shadowraze_radius');if radius<=0 then radius=250 end
 local at=b:GetLocation();local angle=b:GetFacing()*math.pi/180;local x,y=at.x+math.cos(angle)*range,at.y+math.sin(angle)*range
 local t=u:GetExtrapolatedLocation(a:GetCastPoint());if not t then return false end
 local dx,dy=t.x-x,t.y-y;return dx*dx+dy*dy<=(math.max(0,radius-24))^2
end
function X.Block(b,a)
 if not X.IsRaze(a)then return false end
 if b:IsChanneling()or b:IsCastingAbility()or b:IsUsingAbility()or b:NumQueuedActions()>0 then return true end
 for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMIES or UNIT_LIST_ENEMY_HEROES)or{})do if X.Hit(b,a,u)then return false end end
 return true
end
return X
