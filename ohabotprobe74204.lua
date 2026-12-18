-- TEMPORARY read-only Bot API capabilities; no commands.
local X={}
function X.Tick(b)
 if not b or b:IsNull()or not b:IsAlive()then return end
 local now=DotaTime();if now<(b._probe742At or -999)then return end;b._probe742At=now+3
 if b:GetUnitName()=='npc_dota_hero_meepo'and not b._probe742Body then
  b._probe742Body=true;local ok,v=false,'not_exposed';if type(b.IsClone)=='function'then ok,v=pcall(b.IsClone,b)end
  local members={};for i=1,5 do local u=GetTeamMember(i);members[#members+1]=i..':'..tostring(u==b)end
  print('[BOT742_CLONE_API] t='..now..' pid='..b:GetPlayerID()..' type='..type(b.IsClone)..' ok='..tostring(ok)..' clone='..tostring(v)..' members='..table.concat(members,','))
 end
 if b:GetUnitName()=='npc_dota_hero_pugna'and b:HasScepter()then
  local innate=b:GetAbilityByName('pugna_oblivion_savant');local a=b:GetAbilityByName('pugna_life_drain');local charges={}
  for _,n in ipairs({'GetCurrentAbilityCharges'})do local ok,v=false,'not_exposed';if innate and type(innate[n])=='function'then ok,v=pcall(innate[n],innate)end;charges[#charges+1]=n..':'..type(innate and innate[n])..':'..tostring(ok)..':'..tostring(v)end
  local active=b:GetCurrentActiveAbility()
  print('[BOT742_DRAIN_API] t='..now..' active='..tostring(active and active:GetName())..' channel='..tostring(b:IsChanneling())..' casting='..tostring(b:IsCastingAbility())..' cd='..tostring(a and a:GetCooldownTimeRemaining())..' castable='..tostring(a and a:IsFullyCastable())..' charges='..table.concat(charges,','))
 end
end
return X
