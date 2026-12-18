-- Confirmed friendly ground effects, shared by actual spell holders. No orders or team tasks.
local X={}
local profiles={
 warlock_upheaval={radius='aoe',channel=true},
 enigma_black_hole={radius='radius',channel=true},
 enigma_midnight_pulse={radius='radius',duration='duration'},
 disruptor_static_storm={radius='radius',duration='duration'},
 jakiro_macropyre={line=true,width='path_width',duration='duration'}}
local function V(u)return u and not u:IsNull()end
local function D(a,b)local x,y=a.x-b.x,a.y-b.y;return math.sqrt(x*x+y*y)end
function X.Prepare(b,a,action,p)
 local cfg=a and profiles[a:GetName()]
 if not cfg or b~=GetBot()or not p or not p.x or not action:find('OnLocation',1,true)
  or a:IsNull()or a:GetCooldownTimeRemaining()>.1 then return nil end
 X.Observe(b)
 local here=b:GetLocation()
 return {ability=a,name=a:GetName(),point=Vector(p.x,p.y,p.z),origin=Vector(here.x,here.y,here.z),
  at=DotaTime(),before=a:GetCooldownTimeRemaining(),deadline=DotaTime()+6}
end
function X.RecordAccepted(b,p)
 if not p then return end
 local state=b._friendlyGround or{pending={},active={}};b._friendlyGround=state
 -- A replacement order must not confirm a cancelled earlier aim.
 state.pending[p.name]=p
 X.Observe(b)
end
function X.Observe(u)
 local state=u._friendlyGround;if not state then return end
 local now=DotaTime()
 for name,p in pairs(state.pending)do
  local a=p.ability
  if not a or a:IsNull()or now>p.deadline then state.pending[name]=nil
  elseif a:GetCooldownTimeRemaining()>p.before+.05 or u:IsChanneling()and u:GetCurrentActiveAbility()==a then
   local cfg=profiles[name];local radius=cfg.line and a:GetSpecialValueInt(cfg.width)*.5 or a:GetSpecialValueInt(cfg.radius)
   local duration=cfg.channel and a:GetChannelTime()or a:GetSpecialValueFloat(cfg.duration)
   if radius>0 and duration>0 then
    local z={name=name,point=p.point,origin=p.origin,radius=radius,started=now,untilTime=now+duration,channel=cfg.channel,ability=a,owner=u,line=cfg.line}
    if cfg.line then
     local dx,dy=p.point.x-p.origin.x,p.point.y-p.origin.y;local n=math.sqrt(dx*dx+dy*dy)
     if n>1 then local range=a:GetCastRange();z.finish=Vector(p.origin.x+dx/n*range,p.origin.y+dy/n*range,p.point.z)end
    end
    state.active[#state.active+1]=z
    while #state.active>8 do table.remove(state.active,1)end
   end
   state.pending[name]=nil
  end
 end
 for i=#state.active,1,-1 do
  local z=state.active[i]
  if now>z.untilTime or z.channel and(not u:IsAlive()or not u:IsChanneling()or u:GetCurrentActiveAbility()~=z.ability)then table.remove(state.active,i)end
 end
end
function X.Zones(b)
 local out={}
 for _,u in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)or{})do if V(u)and not u:IsIllusion()then
  X.Observe(u)
  local state=u._friendlyGround
  if state then for _,z in ipairs(state.active)do out[#out+1]=z end end
  local a=u:GetCurrentActiveAbility()
  if u:IsAlive()and u:IsChanneling()and a and not a:IsNull()then
   local name=a:GetName();local found=false
   for _,z in ipairs(out)do if z.owner==u and z.ability==a then found=true;break end end
   if not found and name=='warlock_upheaval'then
    local p=u._upheavalPlan
    if p and p.ability==a then out[#out+1]={name=name,point=p.point,radius=a:GetSpecialValueInt('aoe'),untilTime=DotaTime()+.4,owner=u,ability=a}
    else out[#out+1]={name=name,unknown=true,modifier='modifier_warlock_upheaval',untilTime=DotaTime()+.4,owner=u,ability=a}end
   elseif not found and name=='crystal_maiden_freezing_field'then
    out[#out+1]={name=name,point=u:GetLocation(),radius=a:GetAOERadius(),untilTime=DotaTime()+.4,owner=u,ability=a}
   elseif not found and name=='enigma_black_hole'then
    out[#out+1]={name=name,unknown=true,modifier='modifier_enigma_black_hole_pull',untilTime=DotaTime()+.4,owner=u,ability=a}
   end
  end
 end end
 return out
end
function X.Contains(z,p,hull)
 if z.unknown then return false end
 local radius=z.radius+(hull or 0)
 if not z.line then return z.point and D(z.point,p)<=radius end
 if not z.finish then return false end
 local a,c=z.origin,z.finish;local dx,dy=c.x-a.x,c.y-a.y
 local t=math.max(0,math.min(1,((p.x-a.x)*dx+(p.y-a.y)*dy)/math.max(1,dx*dx+dy*dy)))
 local x,y=p.x-a.x-dx*t,p.y-a.y-dy*t
 return x*x+y*y<=radius*radius
end
function X.DisplacementRisk(z,t,point,distance,eta)
 if z.untilTime<DotaTime()+math.min(.25,eta or 0)then return false end
 if z.unknown then return t:HasModifier(z.modifier)end
 if not X.Contains(z,point,t:GetBoundingRadius())then return false end
 -- Native expanding-wave contacts push away from the impact front, not a
 -- reliably exposed aim vector. Preserve edge victims for every possible
 -- displacement; do not fabricate the hidden projectile contact origin.
 if z.line then
  if not z.finish then return true end
  local a,c=z.origin,z.finish;local dx,dy=c.x-a.x,c.y-a.y
  local k=math.max(0,math.min(1,((point.x-a.x)*dx+(point.y-a.y)*dy)/math.max(1,dx*dx+dy*dy)))
  local x,y=point.x-a.x-dx*k,point.y-a.y-dy*k
  return math.sqrt(x*x+y*y)+distance>z.radius+t:GetBoundingRadius()-20
 end
 return D(z.point,point)+distance>z.radius+t:GetBoundingRadius()-20
end
return X
