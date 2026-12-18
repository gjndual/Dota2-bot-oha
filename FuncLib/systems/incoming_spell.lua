-- Read-only tracking-spell metadata. Response capability is decided by the caller.
local X={}
local function Valid(u)return u and not u:IsNull()end
local function Flag(v,f)return type(v)=='number'and type(f)=='number'and f>0 and math.floor(v/f)%2>=1 end
-- Spell Steal returns the acquired skill to its owner; it is not incoming damage.
function X.IsHarmless(n)return n=='rubick_spell_steal'end
function X.Describe(b,p,Fu)
 if not p or p.is_attack~=false or not p.location or not Valid(p.ability)then return nil end
 local a=p.ability;local n=a:GetName();if X.IsHarmless(n)then return nil end;local c=p.caster;local owner=c;local snake=n=='medusa_mystic_snake'
 if snake then
  -- Native N268 proves this remains the original owner on hostile bounces and
  -- the friendly mana return. Never change the engine's dodgeability flag.
  owner=nil
  if type(a.GetCaster)=='function'then local ok,u=pcall(a.GetCaster,a);if ok and Valid(u)then owner=u end end
  if not owner and Valid(c)and c:GetUnitName()=='npc_dota_hero_medusa'then owner=c end
 end
 if not Valid(owner)or not owner:IsAlive()or not owner:IsHero()or owner:GetTeam()==b:GetTeam()or not owner:CanBeSeen()then return nil end
 if not snake and(owner:GetUnitName()=='npc_dota_hero_antimage'or owner:GetUnitName()=='npc_dota_hero_templar_assassin')then return nil end
 local secondary=snake and c~=owner
 return {ability=a,name=n,source=owner,lastCaster=c,location=p.location,distance=GetUnitToLocationDistance(b,p.location),
  dodgeable=p.is_dodgeable==true,snakeSecondary=secondary,snake=snake,
  stun=Fu.IsStunProjectileSpell(n),unitTarget=not secondary and Flag(a:GetBehavior(),ABILITY_BEHAVIOR_UNIT_TARGET or 8)and not Fu.IsOnlyProjectileSpell(n)}
end
return X
