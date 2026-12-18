-- Shared, short-lived pressure signal. No movement/attack orders.
local X={revision=2}
local Tempo=require(GetScriptDirectory()..'/FuncLib/systems/tempo_profile')
function X.Get(bot)
    local now=DotaTime()
    local s=bot._lanePressure or {next=0,hp=bot:GetHealth(),last=now,untilTime=-1}
    bot._lanePressure=s
    if now<0 or now>Tempo.Current().laneHardEnd then s.untilTime=-1;s.target=nil;return {active=false} end
    if now<s.next then return {active=now<s.untilTime,target=s.target} end
    s.next=now+0.25
    local hp=bot:GetHealth();local lost=s.hp-hp;local elapsed=now-s.last
    s.hp=hp;s.last=now
    local target,count,hero=nil,0,false
    if UNIT_LIST_ENEMIES then
        for _,u in ipairs(GetUnitList(UNIT_LIST_ENEMIES) or {}) do
            if u and not u:IsNull() and u:IsAlive() and u:CanBeSeen() and not u:IsBuilding()
                and u:GetAttackTarget()==bot and GetUnitToUnitDistance(bot,u)<1100 then
                count=count+1
                if not target or u:IsHero() then target=u;hero=u:IsHero() end
            end
        end
    end
    -- Preserve prompt hero/burst response. Healthy heroes can absorb a few
    -- ordinary lane-creep hits without yielding the lane to a retreat owner.
    local maxhp=math.max(1,bot:GetMaxHealth())
    local heroPressure=hero and lost>=math.max(8,maxhp*.01)
    local burstPressure=lost>=maxhp*.06
    local creepPressure=count>=2 and lost>=math.max(8,maxhp*.01)
        and(hp/maxhp<.45 or count>=3 and lost>=math.max(30,maxhp*.04))
    if elapsed<=0.6 and(heroPressure or burstPressure or creepPressure)then
        s.untilTime=now+1.5;s.target=target
        if now>=(s.diagNext or 0) then
            s.diagNext=now+5
            print(string.format('[LANE_PRESSURE] t=%.1f pid=%d loss=%.0f attackers=%d hero=%s',
                now,bot:GetPlayerID(),lost,count,tostring(hero)))
        end
    end
    return {active=now<s.untilTime,target=s.target}
end
return X
