-- Shared objective admission only; existing rally/base/defence owners execute.
-- Human reference corpus and limits: staging/human-push-patterns-20261115.
-- No game-mode clock scaling: use live structure HP, usable DPS, actual travel,
-- wave coverage and conservative public respawn bounds from the caller.
local X={}
local function Number(v)return type(v)=='number'and v==v and v>=0 and v<math.huge end
function X.Assess(s)
 if s.homeUrgent or s.otherOwner then return nil,'priority_owner'end
 if not s.visible or not s.attackable or not s.safe then return nil,'no_legal_covered_objective'end
 local uncovered=not s.wave
 if uncovered and not(s.continuing and(s.arrived or 0)>=3 and(s.minHP or 0)>=.8 and(s.defenders or 0)==0)then return nil,'no_legal_covered_objective'end
 if not Number(s.health)or not Number(s.dps)or s.health<=0 or s.dps<=0
  or not Number(s.travel)then return nil,'no_measured_work'end
 local shortLocal=s.continuing and s.wave and(s.arrived or 0)==2 and(s.minHP or 0)>=.8
  and(s.enemyAlive or 5)<=1 and(s.defenders or 0)==0
 if not Number(s.arrived)or s.arrived<(shortLocal and 2 or 3)or(s.cores or 0)<1 or(s.minHP or 0)<.65
  or not Number(s.defenders)or s.defenders>=s.arrived then return nil,'no_usable_local_cohort'end
 local kill=s.health/s.dps;local work=s.travel+kill
 if(shortLocal or uncovered)and work>8 then return nil,'local_finish_too_slow'end
 local reserve=4 -- Exit/setup margin, not an assertion about enemy travel or death duration.
 local needed=math.max(1,s.arrived-(s.enemyAlive or 5))
 local returns={}
 for _,n in ipairs(s.returns or{})do if Number(n)then returns[#returns+1]=n end end
 -- Omitted/unknown dead bodies may return immediately; they cannot be
 -- dropped from the order statistic and accidentally enlarge the window.
 local missing=math.max(0,(s.enemyCount or 5)-(s.enemyAlive or 5)-#returns)
 for i=1,missing do returns[#returns+1]=0 end
 table.sort(returns)
 local horizon=returns[needed]
 local kind
 -- Unknown/unobserved death starts provide no guaranteed window.
 if s.enemyAlive and s.enemyAlive<s.arrived and horizon and work+reserve<horizon
  and work<=26 and s.freshProgress then kind='public_advantage_conversion'
 -- Shield pressure is a short probe with four real nearby heroes, a ready
 -- wave and a very short measured tower job. It never assumes hidden enemies left.
 elseif s.aegis and s.arrived>=4 and(s.minHP or 0)>=.75 and s.defenders<=2
  and(s.worthRatio or 0)>=1.12 and work<=12 and s.freshProgress then
  kind='covered_aegis_probe';horizon=work+reserve
 end
 if not kind then return nil,'window_too_short_or_unknown'end
 return{kind=kind,kill=kill,work=work,horizon=horizon,reserve=reserve,
  score=work+s.defenders*5,arrived=s.arrived}
end
-- Bodies that are already inside base choose local conversion before asking
-- the macro planner to recruit another group. No forced ancient-first branch.
function X.Rank(s)
 local assessment,why=X.Assess(s);if not assessment then return nil,why end
 local tax=s.kind=='melee_rax'and-3 or s.kind=='ranged_rax'and-1 or s.kind=='tier4'and 6 or s.kind=='ancient'and-5 or 0
 local score=assessment.score+tax
 if s.kind=='ancient'and assessment.kill<=6 and s.defenders==0 then score=score-100 end
 assessment.score=score
 return assessment
end

-- Read live inputs without granting movement ownership or asking the planner
-- recursively. Caller supplies real ready bodies; remote/duplicate bodies
-- cannot manufacture an arrived quorum.
function X.Measure(b,u,cohort,Fu,status,context)
 context=context or{}
 local function V(a)return a and not a:IsNull()and a:IsAlive()end
 local function D(p,q)if not p or not q then return math.huge end;local x,y=p.x-q.x,p.y-q.y;return math.sqrt(x*x+y*y)end
 if not V(b)or not b:IsHero()or b:IsIllusion()then return nil,'not_usable_body'end
 local s={kind=context.kind,enemyAlive=status.enemyAlive,enemyCount=status.enemyCount,returns=status.returns,
  freshProgress=context.freshProgress,homeUrgent=context.homeUrgent,otherOwner=context.otherOwner,
  aegis=context.aegis,worthRatio=context.worthRatio,continuing=context.continuing,
  arrived=0,cores=0,minHP=1,defenders=0,dps=0,travel=0}
 if not V(u)or not u:IsBuilding()or u:GetTeam()==b:GetTeam()then return nil,'no_live_enemy_building'end
 s.visible=u:CanBeSeen()
 -- Hidden target state is not read. Reaching visibility remains native AI's job.
 if not s.visible then return nil,'not_visible'end
 s.attackable=not u:IsInvulnerable()and not u:IsAttackImmune()
  and not u:HasModifier('modifier_fountain_glyph')and not u:HasModifier('modifier_backdoor_protection_active')
 s.safe=require(GetScriptDirectory()..'/FuncLib/systems/spell_safety').SafePoint(b,u:GetLocation())
 s.health=u:GetHealth();local units,ids={},{}
 for _,a in ipairs(cohort or{})do
  if V(a)and a:IsHero()and a:GetTeam()==b:GetTeam()and not a:IsIllusion()
   and not a:HasModifier('modifier_arc_warden_tempest_double')and not a:HasModifier('modifier_meepo_divided_we_stand')
   and not ids[a:GetPlayerID()]and not a.isBear and a:GetLevel()>=6
   and D(a:GetLocation(),b:GetLocation())<=1600 and D(a:GetLocation(),u:GetLocation())<=2400
   and not a:IsInvulnerable()and not a:IsStunned()and not a:IsHexed()and not a:IsRooted()
   and not a:IsChanneling()and(context.retainCohort or not a:IsUsingAbility()and not a:IsCastingAbility())
   and a:GetActiveMode()~=BOT_MODE_RETREAT and not a:HasModifier('modifier_teleporting')
   and not a._guardTravel and not a._guardBaseArea and not a._counterTask
   and not(a._battleExit and DotaTime()<(a._battleExit.untilTime or-1))then
   local hp=a:GetHealth()/math.max(1,a:GetMaxHealth())
   local attack=a:GetAttackTarget()
   if hp>=.65 and not(V(attack)and attack:IsHero()and attack:GetTeam()~=b:GetTeam())then
    ids[a:GetPlayerID()]=true;units[#units+1]=a;s.arrived=s.arrived+1;s.minHP=math.min(s.minHP,hp)
    if Fu.GetPosition(a)<=3 then s.cores=s.cores+1 end
    local damage=a:GetEstimatedDamageToTarget(true,u,2,DAMAGE_TYPE_PHYSICAL)
    if not a:IsUsingAbility()and not a:IsCastingAbility()and Number(damage)then s.dps=s.dps+damage/2*.75 end -- No proc/attack uptime guarantee.
    local travel=math.max(0,D(a:GetLocation(),u:GetLocation())-a:GetAttackRange()-144)/math.max(1,a:GetCurrentMovementSpeed())
    s.travel=math.max(s.travel,travel)
    for _,c in ipairs(a:GetNearbyLaneCreeps(1600,false)or{})do
     if V(c)and D(c:GetLocation(),u:GetLocation())<1100 then s.wave=true;break end
    end
   end
  end
 end
 local enemyIDs={}
 for _,e in ipairs(Fu.GetEnemiesNearLoc(u:GetLocation(),1800)or{})do
  if V(e)and e:IsHero()and not e:IsIllusion()and e:CanBeSeen()and not enemyIDs[e:GetPlayerID()]then
   enemyIDs[e:GetPlayerID()]=true;s.defenders=s.defenders+1
  end
 end
 local assessment,reason=X.Rank(s)
 return assessment,reason,s
end

return X
