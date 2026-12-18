local X={};local nextAt={}
local wanted={npc_dota_hero_dazzle={'dazzle_poison_touch','damage'},npc_dota_hero_lina={'lina_light_strike_array','light_strike_array_damage'},npc_dota_hero_omniknight={'omniknight_purification','heal'}}
function X.Tick(b)
 if GetGameState()<GAME_STATE_GAME_IN_PROGRESS or DotaTime()<1 then return end
 local r=wanted[b:GetUnitName()];local id=b:GetPlayerID();if not r or DotaTime()<(nextAt[id]or -999)then return end;nextAt[id]=DotaTime()+10
 local a=b:GetAbilityByName(r[1]);if not a then return end;local talents={}
 for i=0,23 do local t=b:GetAbilityInSlot(i);if t and t:GetName():find('special_bonus',1,true)then talents[#talents+1]=i..':'..t:GetName()..':'..t:GetLevel()..':value='..t:GetSpecialValueInt('value')end end
 print('[TALENT74212_BOT] t='..DotaTime()..' pid='..id..' hero='..b:GetUnitName()..' heroLevel='..b:GetLevel()..' ability='..a:GetName()..' abilityLevel='..a:GetLevel()..' key='..r[2]..' specialInt='..a:GetSpecialValueInt(r[2])..' specialFloat='..a:GetSpecialValueFloat(r[2])..' damage='..a:GetAbilityDamage()..' talents='..table.concat(talents,','))
end
return X
