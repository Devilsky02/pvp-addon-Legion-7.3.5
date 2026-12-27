-- Focused contracts using real addon code, not a game client emulator.
local root = arg[1] or '.'
strmatch = string.match -- Legion global alias
local count = 0
local function read(path)
    local f = assert(io.open(root .. '/' .. path, 'rb'))
    local s = f:read('*a'); f:close(); return s
end
local function slice(path, first, last, prefix, ...)
    local s = read(path)
    local a = assert(s:find(first, 1, true), first)
    local b = assert(s:find(last, a + #first, true), last)
    return assert(loadstring((prefix or '') .. '\n' .. s:sub(a, b - 1), '@' .. path))(...)
end
local function load(path, ...)
    return assert(loadfile(root .. '/' .. path))(...)
end
local function eq(a,b) assert(a == b, tostring(a) .. ' ~= ' .. tostring(b)) end
local function test(name, fn) fn(); count = count + 1; print('PASS ' .. name) end
local stubs = {
    {'ATT/libs/LibStub.lua','ATTPrivateLibStub'},
    {'BigDebuffs/libs/LibStub/LibStub.lua','UwowCompatLibStub'},
    {'OmniBar/libs/LibStub/LibStub.lua','OmniBarCompatLibStub'},
    {'sArena/Ace3/LibStub/LibStub.lua','sArenaLegionLibStub'},
}
local function permutations(order, used)
    if #order == 4 then
        for _, v in ipairs(stubs) do _G[v[2]] = nil end
        local original = {}; _G.LibStub = original
        for _, i in ipairs(order) do load(stubs[i][1]) end
        for i, v in ipairs(stubs) do
            local lib = assert(_G[v[2]]:NewLibrary('CI-Isolation', 1)); lib.owner = i
        end
        for i, v in ipairs(stubs) do eq(_G[v[2]]('CI-Isolation').owner, i) end
        eq(_G.LibStub, original)
        return
    end
    for i=1,4 do if not used[i] then
        used[i]=true; order[#order+1]=i; permutations(order,used); order[#order]=nil; used[i]=nil
    end end
end
test('private LibStub registries: all 24 load orders', function() permutations({}, {}) end)
local combat, errors = false, 0
local log = {Error=function() errors=errors+1 end, Warning=function() end}
local api = {InCombatLockdown=function() return combat end, UnitIsUnit=function(a,b) return a==b end, issecretvalue=function() return false end}
local sorting = {}
local addon = {Modules={Sorting=sorting}, WoW={Api=api,Capabilities={},WowEx={UnitGUIDSafe=function(u) return u=='party1' and 'A' end},Events={},Unit={IsPet=function() return false end,IsRaidTarget=function() return false end}}, Logging={Log=log}, Configuration={Specs={GetSpecInfo=function(_,s) return s==256 end}},Providers={},Scheduling={}}
load('FrameSort/Modules/Sorting/Sorting.lua','FrameSort',addon)
load('FrameSort/Modules/Inspector.lua','FrameSort',addon)
FrameSortApi = {v3={Sorting=sorting}}
ATT = {}; UnitGUID = function(u) return u=='party1' and 'A' end
local A = {members={A={spec=256,class='PRIEST'}},specOwner={[256]='PRIEST'}}
slice('ATT/ATT.lua','function ATT:GetFrameSortSpec(unit)','function A.inspectTick(t)','local A = ...', A)
test('ATT spec bridge into real FrameSort Inspector',function()
    eq(addon.Modules.Inspector:FriendlyUnitSpec('party1'),256)
    A.members.A.class='MAGE'; eq(addon.Modules.Inspector:FriendlyUnitSpec('party1'),nil); A.members.A.class='PRIEST'
end)
test('ATT registers only once with FrameSort',function()
    A.registerFrameSort(); A.registerFrameSort(); sorting:NotifySorted(); eq(A.frameSortChanged,true)
end)
BigDebuffs = {active=true, db={profile={unitFrames={enabled=true,arena={enabled=true}}}}}
local refresh = 0
function BigDebuffs:UNIT_AURA_ALL_UNITS() refresh=refresh+1 end
InCombatLockdown = api.InCombatLockdown
slice('BigDebuffs/BigDebuffs.lua','function BigDebuffs:ConnectFrameSort()','function BigDebuffs:OnEnable()')
test('BigDebuffs post-sort refresh and lockdown deferral',function()
    BigDebuffs:ConnectFrameSort(); BigDebuffs:ConnectFrameSort(); sorting:NotifySorted(); eq(refresh,1)
    combat=true; sorting:NotifySorted(); eq(refresh,1); eq(BigDebuffs.pendingUnitFrameRefresh,true); combat=false
    BigDebuffs.active=false; sorting:NotifySorted(); eq(refresh,1); BigDebuffs.active=true
end)
slice('BigDebuffs/BigDebuffs.lua','function BigDebuffs:IsSArenaAuraIntegrationActive()','function BigDebuffs:RefreshSArenaAuraModes()')
sArenaFrameMixin = {}
slice('sArena/sArena.lua','function sArenaFrameMixin:GetPortraitAuraMode()','function sArenaFrameMixin:GetPortraitAuraPriority(id, mode)')
local owner = setmetatable({parent={db={profile={portraitAuraMode='auto'}}}},{__index=sArenaFrameMixin})
test('sArena portrait auto mode follows BigDebuffs activation',function()
    eq(owner:GetEffectivePortraitAuraMode(),'cc'); BigDebuffs.active=false; eq(owner:GetEffectivePortraitAuraMode(),'all')
    owner.parent.db.profile.portraitAuraMode='off'; eq(owner:GetEffectivePortraitAuraMode(),'off'); BigDebuffs.active=true
end)
local unitKeys={arena1='arena'}; local anchors={sArena={units={arena1='sArenaEnemyFrame1'}}}
slice('BigDebuffs/BigDebuffs.lua','local function ArenaPortraitIdentityMatches(unit, owner)','function BigDebuffs:UNIT_AURA(unit)','local unitKeys, anchors = ...',unitKeys,anchors)
sArenaEnemyFrame1=owner; local updates=0
function BigDebuffs:UNIT_AURA(u) eq(u,'arena1'); updates=updates+1 end
test('sArena portrait notification rejects stale frame',function()
    BigDebuffs:OnSArenaPortraitChanged('arena1',{}); eq(updates,0)
    BigDebuffs:OnSArenaPortraitChanged('arena1',owner); eq(updates,1)
end)
test('FrameSort isolates failed callback from other addons',function()
    sorting:RegisterPostSortCallback(function() error('injected failure') end)
    local good=0; sorting:RegisterPostSortCallback(function() good=good+1 end)
    sorting:NotifySorted(); eq(good,1); eq(errors,1)
end)

-- Test the real sArena provider independently of the post-sort API.
local providerErrors, providerBugs, calls = 0,0,0
local providerAddon = {
    WoW={Frame={},Events={ARENA_OPPONENT_UPDATE='ARENA_OPPONENT_UPDATE',ARENA_PREP_OPPONENT_SPECIALIZATIONS='ARENA_PREP_OPPONENT_SPECIALIZATIONS'},Api={
        hooksecurefunc=function(object,method,callback)
            local original=object[method]
            object[method]=function(self,...)
                original(self,...); callback(self,...)
            end
        end,
    }},
    Providers={All={}},Language={LuaEx={}},Logging={Log={
        Error=function() providerErrors=providerErrors+1 end,
        Bug=function() providerBugs=providerBugs+1 end,
    }},
}
local function newArenaOwner() return {UpdateFrameSettings=function(self) self.layoutCalls=(self.layoutCalls or 0)+1 end} end
sArena = newArenaOwner()
load('FrameSort/Providers/sArena.lua','FrameSort',providerAddon)
local provider=providerAddon.Providers.sArena
local goodCallback=function(p,reason) eq(p,provider); assert(type(reason)=='string'); calls=calls+1 end
test('sArena provider rejects non-functions and deduplicates callbacks',function()
    provider:RegisterRequestSortCallback(false)
    provider:RegisterRequestSortCallback({})
    eq(providerBugs,2)
    provider:RegisterRequestSortCallback(goodCallback)
    provider:RegisterRequestSortCallback(goodCallback)
    provider:ProcessEvent('ARENA_OPPONENT_UPDATE')
    eq(calls,1)
end)
test('sArena provider isolates sort callback errors',function()
    local delivered=0
    provider:RegisterRequestSortCallback(function() error('injected provider failure') end)
    provider:RegisterRequestSortCallback(function() delivered=delivered+1 end)
    sArena:UpdateFrameSettings()
    eq(providerErrors,1); eq(delivered,1); eq(calls,2); eq(sArena.layoutCalls,1)
end)
test('sArena provider ignores hooks belonging to replaced owner',function()
    local previous=sArena
    sArena=newArenaOwner()
    provider:Init()
    local before=calls
    previous:UpdateFrameSettings()
    eq(calls,before)
    sArena:UpdateFrameSettings()
    eq(calls,before+1)
end)

-- The real enemy cooldown model, with deliberately synthetic durations.
-- These are engine invariants, not claims about any spell on UWoW.
OmniBar={enemyRules={durationEvidence={},chargeTalents={},talents={},pvpTalents={},replacements={},artifacts={},priorityArtifact={},priorityAuras={},aliasPairs={},equivalent={},deathReset={}},cooldowns={[900001]={},[900002]={}}}
function OmniBar:GetDuration(id) return id==900001 and 10 or 60 end
function OmniBar:GetMaxCharges(id) return id==900001 and 2 or 1 end
load('OmniBar/EnemyState.lua')
local engine=OmniBar.enemyEngine
test('OmniBar charges recharge sequentially and are isolated by GUID',function()
    local bar={zone='arena'}
    local a,b=engine:Get(bar,'A',100),engine:Get(bar,'B',100)
    local c=assert(engine:Cast(a,900001,100,1,'X'))
    local other=assert(engine:Cast(b,900001,101,2,'X'))
    engine:Cast(a,900001,102,3,'X')
    eq(c.spent,2); eq(c.finish,110); eq(other.spent,1); eq(other.finish,111)
    engine:Advance(c,110); eq(c.spent,1); eq(c.finish,120)
    engine:Advance(c,120); eq(c.spent,0); eq(c.finish,nil)
end)
test('OmniBar duplicate combat-log packet does not consume a second charge',function()
    local bar={zone='arena'}
    local s=engine:Get(bar,'A',100)
    local c=assert(engine:Cast(s,900001,100,1,'X'))
    local same,duplicate=engine:Cast(s,900001,100,1,'X')
    eq(same,c); eq(duplicate,true); eq(c.spent,1)
end)
test('OmniBar short shared lockout never overwrites a longer active cooldown',function()
    local bar={zone='arena'}
    local s=engine:Get(bar,'A',100)
    local c=assert(engine:Cast(s,900002,100,1,'X'))
    eq(engine:Lockout(s,900002,105),c); eq(c.finish,160)
end)

-- Untracked successful casts can reduce a tracked cooldown. A repeated
-- packet must not apply the same reduction twice, even after another cast.
local rules=OmniBar.enemyRules
rules.resets={}
rules.reductions={[2060]={[2050]=6}}
rules.holyWords={[2050]=true}
local function priestState()
    local s=engine:Get({zone='arena'},'priest',100)
    s.spec=257
    s.spells[2050]={key=2050,id=2050,spent=1,max=1,duration=60,finish=160}
    return s,s.spells[2050]
end
test('OmniBar untracked reduction trigger deduplication',function()
    local s,c=priestState()
    local updates=0
    local notify=function() updates=updates+1 end
    engine:Effects(s,2060,100,notify,42,'A')
    eq(c.finish,154)
    engine:Effects(s,2060,100.01,notify,42,'B')
    eq(c.finish,148)
    engine:Effects(s,2060,100.02,notify,42,'A')
    eq(c.finish,148); eq(updates,2)
    engine:Effects(s,2060,100.03,notify,43,'A')
    eq(c.finish,142); eq(updates,3)
end)
test('OmniBar reduction deduplication preserves unstamped and independent sources',function()
    local s,c=priestState()
    local other,oc=priestState()
    local notify=function() end
    engine:Effects(s,2060,100,notify,42,'A')
    engine:Effects(other,2060,100,notify,42,'A')
    eq(c.finish,154); eq(oc.finish,154)
    engine:Effects(s,2060,100,notify,nil,'A')
    engine:Effects(s,2060,100,notify,nil,'A')
    eq(c.finish,142)
    for i=1,40 do engine:Effects(s,999999,100,notify,i+100,'A') end
    eq(#s.effectPackets,32)
    engine:Effects(s,999999,102,notify,200,'A')
    eq(#s.effectPackets,1)
end)

-- Real ATT cast dispatcher with deliberately synthetic starting timers.
local attModel={
    index={[900001]={class='MONK',spellID=900001}},
    spellcast_shared_cdstart={},
    canonical=function(_,id) return id end,
    num=function(v,lo,hi) return type(v)=='number' and v>=lo and v<=hi end,
    modifierRank=function() return nil end,
    talentControlled=function() return false end,
    specMatches=function() return true end,
    model=function() return 20,2 end,
}
slice('ATT/ATT.lua','local max,min,floor=math.max,math.min,math.floor','local function soul(m,id,t)','local A = ...',attModel)
local function monk()
    local m=attModel.newMember('monk','party1','MONK')
    m.spec=268
    m.states[115399]={charges=0,max=1,duration=120,endAt=220}
    return m
end
test('ATT repeated CLEU trigger cannot reduce cooldown twice',function()
    local m=monk()
    attModel.cast(m,121253,'CLEU','monk',100,1,'enemy')
    eq(m.states[115399].endAt,216)
    attModel.cast(m,121253,'CLEU','monk',100.01,1,'enemy')
    eq(m.states[115399].endAt,216)
    attModel.cast(m,121253,'CLEU','monk',100.02,2,'enemy')
    eq(m.states[115399].endAt,212)
end)
test('ATT repeated CLEU after matching UNIT packet is ignored',function()
    local m=monk()
    attModel.cast(m,121253,'UNIT','monk',100)
    attModel.cast(m,121253,'CLEU','monk',100.01,1,'enemy')
    attModel.cast(m,121253,'CLEU','monk',100.02,1,'enemy')
    eq(m.states[115399].endAt,216)
end)
test('ATT duplicate protection preserves independent spends and bounds history',function()
    local m=monk()
    attModel.cast(m,900001,'CLEU','monk',100,1,'enemy')
    eq(m.states[900001].charges,1)
    attModel.cast(m,900001,'CLEU','monk',100.01,1,'enemy')
    eq(m.states[900001].charges,1)
    attModel.cast(m,900001,'CLEU','monk',100.02,2,'enemy')
    eq(m.states[900001].charges,0)
    eq(m.states[900001].endAt,120)
    for i=1,40 do attModel.cast(m,999999,'CLEU','monk',100.03,100+i,'enemy') end
    eq(#m.castPackets,32)
    attModel.cast(m,999999,'CLEU','monk',102,200,'enemy')
    eq(#m.castPackets,1)
end)

-- Separate icons for both buttons must expose the same Brewmaster charge
-- pool, including when only one authoritative API/peer sample arrives.
attModel.index[115308]={class='MONK',spellID=115308}
attModel.index[119582]={class='MONK',spellID=119582}
attModel.spellcast_shared_cdstart[115308]={119582,21}
attModel.spellcast_shared_cdstart[119582]={115308,21}
local function eqBrew(m)
    local a,b=m.states[115308],m.states[119582]
    assert(a and b and a~=b,'separate brew icon states expected')
    for _,k in ipairs({'max','charges','endAt','duration','authoritative','sampleAt'}) do eq(a[k],b[k]) end
    return a,b
end
test('ATT shared brews mirror authoritative charge samples both ways',function()
    local m=monk()
    eq(attModel.applySample(m,115308,8,18,2,4,100),true)
    local a,b=eqBrew(m)
    eq(a.charges,2); eq(b.max,4); eq(b.endAt,108)
    b.lockEnd=125
    eq(attModel.applySample(m,119582,5,18,3,4,103),true)
    a,b=eqBrew(m)
    eq(a.charges,3); eq(a.endAt,108); eq(b.lockEnd,125); eq(a.lockEnd,nil)
    eq(attModel.applySample(m,119582,0,18,4,4,108),true)
    a,b=eqBrew(m); eq(a.charges,4); eq(b.endAt,nil)
end)
test('ATT shared brews preserve capacity and recharge after alternating casts',function()
    local m=monk()
    attModel.applySample(m,115308,8,18,2,4,100)
    attModel.cast(m,119582,'CLEU','monk',101,1,'enemy')
    local a,b=eqBrew(m)
    eq(a.charges,1); eq(a.max,4); eq(a.endAt,108); eq(a.castAt,101)
    attModel.cast(m,115308,'CLEU','monk',102,2,'enemy')
    a,b=eqBrew(m); eq(b.charges,0); eq(b.endAt,108); eq(b.castAt,102)
end)
test('ATT shared brew samples are scoped to Brewmaster and reject invalid data',function()
    local m=monk()
    eq(attModel.applySample(m,115308,8,18,5,4,100),false)
    eq(m.states[115308],nil); eq(m.states[119582],nil)
    m.spec=269
    eq(attModel.applySample(m,115308,8,18,2,4,100),true)
    eq(m.states[119582],nil)
end)

-- Guardian Angel: a confirmed primary cast may qualify for the already
-- configured 90s remaining cooldown, not an arbitrary secondary aura.
local guardianATT={
    index={[47788]={class='PRIEST',spellID=47788}},
    spellcast_shared_cdstart={},members={},pets={},summons={},
    canonical=function(_,id) return id end,
    num=function(v,lo,hi) return type(v)=='number' and v>=lo and v<=hi end,
    modifierRank=function(m,id) return m.talents[id] and 1 end,
    talentControlled=function() return false end,
    specMatches=function() return true end,
    model=function() return 240,1 end,
}
slice('ATT/ATT.lua','local max,min,floor=math.max,math.min,math.floor','\nend\ndo\n\nlocal function now()','local A = ...',guardianATT)
local savedGetTime=GetTime
local clock=100
GetTime=function() return clock end
local function packet(t,event,src,dest,id,extra)
    clock=t
    guardianATT.combat(t,event,false,src,'',0,0,dest,'',0,0,id,'',0,extra)
end
local function guardianPriest()
    local m=guardianATT.newMember('priest','party1','PRIEST')
    m.spec=257;m.talents[200209]=true
    guardianATT.members={priest=m}
    return m
end
local function near(a,b) assert(math.abs(a-b)<.0001,tostring(a)..' ~= '..tostring(b)) end
test('ATT Guardian Spirit requires confirmed primary target and keeps UNIT pairing',function()
    local m=guardianPriest()
    guardianATT.cast(m,47788,'UNIT','priest',100)
    packet(100.05,'SPELL_CAST_SUCCESS','priest','primary',47788)
    packet(100.1,'SPELL_AURA_APPLIED','priest','primary',47788)
    packet(100.11,'SPELL_AURA_APPLIED','priest','secondary',47788)
    eq(m.marks['guardian:secondary'],nil)
    packet(105,'SPELL_AURA_REFRESH','priest','primary',47788)
    packet(110.1,'SPELL_AURA_REMOVED','priest','primary',47788)
    packet(110.2,'SPELL_AURA_REMOVED','priest','primary',47788)
    guardianATT.finalizePriority(m,110.5)
    near(m.states[47788].endAt,200.1)
end)
test('ATT Guardian Spirit secondary expiry or sacrifice cannot shorten primary cooldown',function()
    local m=guardianPriest()
    packet(100,'SPELL_CAST_SUCCESS','priest','primary',47788)
    packet(100.1,'SPELL_AURA_APPLIED','priest','primary',47788)
    packet(100.1,'SPELL_AURA_APPLIED','priest','secondary',47788)
    packet(110.1,'SPELL_AURA_REMOVED','priest','secondary',47788)
    guardianATT.finalizePriority(m,110.5)
    eq(m.states[47788].endAt,340)
    packet(110.1,'SPELL_AURA_REMOVED','priest','primary',47788)
    packet(110.2,'SPELL_HEAL','priest','primary',48153)
    guardianATT.finalizePriority(m,110.6)
    eq(m.states[47788].endAt,340)
end)
test('ATT Guardian Spirit dispel cancels pending expiry',function()
    local m=guardianPriest()
    packet(100,'SPELL_CAST_SUCCESS','priest','primary',47788)
    packet(100.1,'SPELL_AURA_APPLIED','priest','primary',47788)
    packet(110.1,'SPELL_AURA_REMOVED','priest','primary',47788)
    packet(110.2,'SPELL_DISPEL','enemy','primary',12345,47788)
    guardianATT.finalizePriority(m,110.6)
    eq(m.states[47788].endAt,340)
end)
GetTime=savedGetTime
test('OmniBar Guardian Spirit duplicate removals preserve original expiry',function()
    local bar={zone='arena'}
    local s=engine:Get(bar,'priest',100)
    s.spec=257;s.auras[200209]=true
    rules.guardian=47788
    local c={key=47788,id=47788,spent=1,max=1,duration=240,finish=340,lastAt=100,dest='primary'}
    s.spells[47788]=c
    engine:TargetAura(bar,s,47788,'primary',true,100.1)
    engine:TargetAura(bar,s,47788,'primary',false,110.1)
    engine:TargetAura(bar,s,47788,'primary',false,110.7)
    engine:FinalizeGuardian(bar,110.8,function() end)
    near(c.finish,200.1)
end)

-- Execute the actual DR module with mocked Legion aura data and frame methods.
local drClock=100
local drAuras={}
GetTime=function() return drClock end
UnitExists=function() return true end
UnitGUID=function(unit) return unit end
UnitAura=function(unit,i)
    local aura=drAuras[i]
    if aura then return "CC",nil,nil,nil,nil,aura.duration,aura.expires,aura.caster,nil,nil,aura.id end
end
wipe=function(t) for k in pairs(t) do t[k]=nil end return t end
sArenaMixin={defaultSettings={profile={}},auraList={},interruptList={}}
sArenaFrameMixin={}
SlashCmdList=SlashCmdList or {}
load('sArena/Modules/DiminishingReturns.lua')
local function drFrame()
    local f={unit="arena1",parent={db={profile={drCategories=sArenaMixin.defaultSettings.profile.drCategories}}}}
    setmetatable(f,{__index=sArenaFrameMixin})
    for _,cat in ipairs(sArenaMixin.drCategories) do
        f[cat]={severity=1,Border={SetVertexColor=function(self,r,g,b) self.color={r,g,b} end},Icon={SetTexture=function() end},Cooldown={SetCooldown=function(self,start,duration) self.ending=start+duration end,Clear=function() end},Show=function(self) self.shown=true end,Hide=function(self) self.shown=false end}
    end
    f.UpdateDRPositions=function() end
    return f
end
test('sArena DR distinguishes stamped refreshes from interleaved duplicate packets',function()
    drClock=100
    local f=drFrame()
    drAuras={{id=853,caster="paladin",duration=6,expires=106}}
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",1000)
    eq(f.Stun.severity,2);near(f.Stun.drEnd,124)
    drClock=100.05
    drAuras[1].duration=3;drAuras[1].expires=103.05
    f:FindDR("SPELL_AURA_REFRESH",853,"paladin",1001)
    eq(f.Stun.severity,3);near(f.Stun.drEnd,121.05)
    drClock=100.2
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",1000)
    f:FindDR("SPELL_AURA_REFRESH",853,"paladin",1001)
    eq(#f.Stun.drPackets,2);near(f.Stun.drEnd,121.05)
    eq(f.Stun.Border.color[1],1);eq(f.Stun.Border.color[2],1)
    drClock=101
    f:FindDR("SPELL_AURA_REMOVED",853,"paladin",1002)
    near(f.Stun.drEnd,119)
    drClock=101.1
    drAuras[1].expires=102.6
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",1003)
    near(f.Stun.drEnd,120.6)
    drClock=101.2
    f:FindDR("SPELL_AURA_REMOVED",853,"paladin",1002)
    assert(f.Stun.activeAuras["853:paladin"])
    near(f.Stun.drEnd,120.6)
    f:ResetDR()
    eq(f.Stun.drPackets,nil);eq(f.Stun.drEnd,nil);eq(f.Stun.severity,1)
end)
test('sArena DR rejects delayed removal and refresh of a replaced aura beyond packet cache',function()
    drClock=300
    local f=drFrame()
    drAuras={{id=853,caster="paladin",duration=6,expires=306}}
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",6000)
    drClock=301
    f:FindDR("SPELL_AURA_REMOVED",853,"paladin",6001)
    drClock=302
    drAuras[1].expires=305
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",6002)
    near(f.Stun.drEnd,323);eq(f.Stun.severity,3)
    drClock=303.5
    f:FindDR("SPELL_AURA_REMOVED",853,"paladin",6001)
    f:FindDR("SPELL_AURA_REFRESH",853,"paladin",6000)
    eq(f.Stun.activeAuras["853:paladin"],305)
    near(f.Stun.drEnd,323);eq(f.Stun.Border.color[2],1)
    drClock=304
    f:FindDR("SPELL_AURA_REMOVED",853,"paladin",6003)
    eq(f.Stun.activeAuras["853:paladin"],nil)
    near(f.Stun.drEnd,322)
    eq(f.Stun.applicationStamps["853:paladin"],nil)
    drClock=322
    f:FinishDR(f.Stun);eq(f.Stun.severity,1);eq(f.Stun.applicationStamps,nil)
end)

test('sArena DR retains application timestamp when unknown caster becomes known',function()
    drClock=400
    local f=drFrame()
    drAuras={{id=118,duration=8,expires=408}}
    f:FindDR("SPELL_AURA_APPLIED",118,nil,7000)
    eq(f.Incapacitate.applicationStamps["118:?"],7000)
    drClock=401
    drAuras[1].caster="mage"
    f:RefreshDRDurations()
    eq(f.Incapacitate.applicationStamps["118:?"],nil)
    eq(f.Incapacitate.applicationStamps["118:mage"],7000)
    drClock=402
    f:FindDR("SPELL_AURA_BROKEN",118,"breaker",6999)
    eq(f.Incapacitate.activeAuras["118:mage"],408);near(f.Incapacitate.drEnd,426)
    drClock=403
    f:FindDR("SPELL_AURA_BROKEN",118,"breaker",7001)
    eq(f.Incapacitate.activeAuras["118:mage"],nil);near(f.Incapacitate.drEnd,421)
    f:ResetDR();eq(f.Incapacitate.applicationStamps,nil)
end)

test('sArena DR does not discard confirmed overlapping auras with unknown caster',function()
    drClock=200
    local f=drFrame()
    drAuras={{id=853,caster="one",duration=6,expires=206},{id=853,caster="two",duration=3,expires=203}}
    f:FindDR("SPELL_AURA_APPLIED",853,"one",2000)
    f:FindDR("SPELL_AURA_APPLIED",853,"two",2001)
    f:RefreshDRDurations()
    assert(f.Stun.confirmedAuras["853:one"] and f.Stun.confirmedAuras["853:two"])
    drClock=201
    drAuras={{id=853,duration=2,expires=203}}
    f:RefreshDRDurations()
    eq(f.Stun.activeAuras["853:one"],206);eq(f.Stun.activeAuras["853:two"],203)
    near(f.Stun.drEnd,224)
    drClock=202
    drAuras={{id=853,caster="two",duration=3,expires=203}}
    f:RefreshDRDurations()
    eq(f.Stun.activeAuras["853:one"],nil)
    near(f.Stun.drEnd,221)
    drClock=203
    drAuras={}
    f:FindDR("SPELL_AURA_REMOVED",853,"two",2002)
    near(f.Stun.drEnd,221)
    drClock=221
    f:RefreshDRDurations()
    eq(f.Stun.drEnd,nil);eq(f.Stun.severity,1);eq(f.Stun.drPackets,nil)
end)

test('sArena DR prefers exact caster duration over an earlier unknown overlapping aura',function()
    drClock=500
    local f=drFrame()
    drAuras={{id=853,duration=8,expires=508},{id=853,caster="paladin",duration=3,expires=503}}
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",8000)
    near(f.Stun.activeAuras["853:paladin"],503);near(f.Stun.drEnd,521)
    f:FindDR("SPELL_AURA_APPLIED",853,"other",8001)
    near(f.Stun.activeAuras["853:other"],500);near(f.Stun.drEnd,521)
    drAuras={{id=853,caster="paladin",duration=3,expires=503},{id=853,caster="other",duration=6,expires=506}}
    f:RefreshDRDurations()
    near(f.Stun.activeAuras["853:other"],506);near(f.Stun.drEnd,524)
    f:ResetDR()
    drAuras={{id=853,duration=4,expires=504}}
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",8002)
    near(f.Stun.activeAuras["853:paladin"],504)
end)

test('sArena ambiguous broken aura cannot remove a matching breaker identity',function()
    drClock=600
    local f=drFrame()
    drAuras={{id=853,caster="one",duration=6,expires=606},{id=853,caster="two",duration=3,expires=603}}
    f:FindDR("SPELL_AURA_APPLIED",853,"one",9000)
    f:FindDR("SPELL_AURA_APPLIED",853,"two",9001)
    f:RefreshDRDurations()
    drClock=601
    f:FindDR("SPELL_AURA_BROKEN",853,"one",9002)
    near(f.Stun.activeAuras["853:one"],606);near(f.Stun.activeAuras["853:two"],603)
    near(f.Stun.drEnd,624)
    drAuras={{id=853,caster="one",duration=6,expires=606}}
    f:RefreshDRDurations()
    eq(f.Stun.activeAuras["853:two"],nil);near(f.Stun.drEnd,624)
    drClock=602
    f:FindDR("SPELL_AURA_BROKEN_SPELL",853,"two",9003)
    eq(f.Stun.activeAuras["853:one"],nil);near(f.Stun.drEnd,620)
end)

test('sArena DR reconciliation reads harmful auras once and preserves ambiguous sources',function()
    drClock=250
    local f=drFrame()
    f.Stun.activeAuras={["853:?"]=250}
    f.Stun.lastApplied={["853:?"]=250}
    f.Stun.drEnd=268
    drAuras={{id=853,caster="one",duration=6,expires=256},{id=853,caster="two",duration=3,expires=253},{id=99999,duration=10,expires=260}}
    local original=UnitAura
    local reads=0
    UnitAura=function(...) reads=reads+1;return original(...) end
    f:RefreshDRDurations()
    eq(reads,4);eq(f.Stun.activeAuras["853:?"],250);eq(f.Stun.activeAuras["853:one"],nil)
    drAuras={{id=853,caster="one",duration=6,expires=256}}
    reads=0;f:RefreshDRDurations()
    eq(reads,2);eq(f.Stun.activeAuras["853:?"],nil);eq(f.Stun.activeAuras["853:one"],256)
    near(f.Stun.drEnd,274)
    assert(f.Stun.confirmedAuras["853:one"])
    UnitAura=original
end)

test('sArena DR reconciliation never overwrites exact duration with another anonymous visible copy',function()
    drClock=700
    local f=drFrame()
    drAuras={{id=853,caster="paladin",duration=3,expires=703}}
    f:FindDR("SPELL_AURA_APPLIED",853,"paladin",10000)
    f:RefreshDRDurations()
    near(f.Stun.activeAuras["853:paladin"],703)
    drAuras={{id=853,caster="paladin",duration=4,expires=704},{id=853,duration=8,expires=708}}
    f:RefreshDRDurations()
    near(f.Stun.activeAuras["853:paladin"],704);near(f.Stun.drEnd,722)
    drAuras={{id=853,duration=9,expires=709},{id=853,caster="paladin",duration=5,expires=705}}
    f:RefreshDRDurations()
    near(f.Stun.activeAuras["853:paladin"],705);near(f.Stun.drEnd,723)
    drAuras={{id=853,duration=10,expires=710},{id=853,caster="other",duration=6,expires=706}}
    f:RefreshDRDurations()
    near(f.Stun.activeAuras["853:paladin"],705);near(f.Stun.drEnd,723)
    assert(f.Stun.confirmedAuras["853:paladin"])
    drAuras={{id=853,duration=6,expires=706}}
    f:RefreshDRDurations()
    near(f.Stun.activeAuras["853:paladin"],706);near(f.Stun.drEnd,724)
end)

test('sArena resets all DR categories with one layout pass',function()
    local f=drFrame()
    local layouts=0
    f.UpdateDRPositions=function() layouts=layouts+1 end
    for _,category in ipairs(sArenaMixin.drCategories) do
        local dr=f[category]
        dr.drEnd=500;dr.severity=3;dr.activeAuras={test=482};dr.shown=true
    end
    f:ResetDR()
    eq(layouts,1)
    for _,category in ipairs(sArenaMixin.drCategories) do
        local dr=f[category]
        eq(dr.drEnd,nil);eq(dr.severity,1);eq(next(dr.activeAuras),nil);eq(dr.shown,false)
    end
    f:ResetDRCategory("Stun");eq(layouts,2)
end)

test('sArena DR categories remain independent and custom racial is opt-in',function()
    drClock=300
    local f=drFrame()
    drAuras={{id=853,caster="one",duration=6,expires=306},{id=118,caster="two",duration=8,expires=308}}
    f:FindDR("SPELL_AURA_APPLIED",853,"one",3000)
    f:FindDR("SPELL_AURA_APPLIED",118,"two",3001)
    near(f.Stun.drEnd,324);near(f.Incapacitate.drEnd,326)
    f:FindDR("SPELL_AURA_APPLIED",287712,"three",3002)
    eq(f.Stun.lastDRSpell,853)
    f.parent.db.profile.uwowCustomRacials=true
    f:FindDR("SPELL_AURA_APPLIED",287712,"three",3003)
    eq(f.Stun.lastDRSpell,287712);eq(f.Incapacitate.severity,2)
end)

test('sArena Legion Wyvern Sting and Howl of Terror share their intended categories',function()
    local list=sArenaMixin.drSpellList
    eq(list[19386],list[3355]);eq(list[19386],"Incapacitate")
    eq(list[5484],list[118699]);eq(list[5484],"Disorient")
    eq(list[213691],"Incapacitate") -- UWoW July 2024
    eq(list[204080],nil) -- passive talent
    eq(list[212183],nil) -- smoke bomb is not ordinary DR
    eq(list[202914],nil);eq(list[205369],nil) -- preparatory effects
    drClock=400
    local f=drFrame()
    drAuras={{id=19386,caster="hunter",duration=6,expires=406}}
    f:FindDR("SPELL_AURA_APPLIED",19386,"hunter",4000)
    near(f.Incapacitate.drEnd,424);eq(f.Incapacitate.severity,2)
    drClock=401
    drAuras={{id=3355,caster="hunter",duration=4,expires=405}}
    f:FindDR("SPELL_AURA_REMOVED",19386,"hunter",4001)
    f:FindDR("SPELL_AURA_APPLIED",3355,"hunter",4002)
    eq(f.Incapacitate.severity,3);near(f.Incapacitate.drEnd,423)
    drAuras={{id=5484,caster="warlock",duration=6,expires=407}}
    f:FindDR("SPELL_AURA_APPLIED",5484,"warlock",4003)
    eq(f.Disorient.severity,2);near(f.Disorient.drEnd,425)
    drClock=402
    drAuras={{id=118699,caster="warlock",duration=3,expires=405}}
    f:FindDR("SPELL_AURA_REMOVED",5484,"warlock",4004)
    f:FindDR("SPELL_AURA_APPLIED",118699,"warlock",4005)
    eq(f.Disorient.severity,3);near(f.Disorient.drEnd,423)
end)

test('sArena historical Legion control auras share their intended DR groups',function()
    local list=sArenaMixin.drSpellList
    local groups={{"Stun",853,200166,207171,120086,232055},{"Root",122,228600},{"Silence",15487,199683},{"Incapacitate",3355,209790}}
    for _,group in ipairs(groups) do
        for i=3,#group do
            local id=group[i]
            eq(list[id],group[1]);eq(list[id],list[group[2]])
            drClock=500
            local f=drFrame()
            drAuras={{id=id,caster="one",duration=6,expires=506}}
            f:FindDR("SPELL_AURA_APPLIED",id,"one",5000)
            local state=f[group[1]]
            eq(state.severity,2);near(state.drEnd,524)
            drClock=501
            drAuras={{id=group[2],caster="two",duration=3,expires=504}}
            f:FindDR("SPELL_AURA_REMOVED",id,"one",5001)
            f:FindDR("SPELL_AURA_APPLIED",group[2],"two",5002)
            eq(state.severity,3);near(state.drEnd,522)
        end
    end
    eq(list[157997],nil) -- historical Legion DRData excludes Ice Nova
    eq(list[191427],nil) -- Metamorphosis cast, not the landing stun
    eq(list[113656],nil) -- Fists of Fury channel, not the stun aura
end)

-- Real sArena racial module and trinket API handlers.
local racialClock=600
GetTime=function() return racialClock end
UnitRace=function() return "Human","Human" end
GetSpellTexture=function(id) return id end
load('sArena/Modules/Racials.lua')
slice('sArena/sArena.lua','function sArenaFrameMixin:SetTrinketSpell(spellID)','local function ResetStatusBar(f)')
local function racialFrame()
    local function texture()
        return {SetTexture=function(self,id) self.value=id end,GetTexture=function(self) return self.value end}
    end
    local function cooldown()
        return {SetCooldown=function(self,start,duration) self.start=start;self.duration=duration end,Clear=function(self) self.start=nil;self.duration=nil end,GetCooldownTimes=function(self) return (self.start or 0)*1000,(self.duration or 0)*1000 end}
    end
    return setmetatable({unit="arena1",parent={db={profile={racialCategories={Human=true}}}},Trinket={Texture=texture(),Cooldown=cooldown()},Racial={Texture=texture(),Cooldown=cooldown()}},{__index=sArenaFrameMixin})
end
test('sArena Adaptation correction preserves later shared and independent timing samples',function()
    local f=racialFrame()
    racialClock=600
    f:FindRacial("SPELL_CAST_SUCCESS",195710,true)
    near(f.trinketFallbackEnd,780)
    racialClock=600.2
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    eq(f.Trinket.spellID,214027);near(f.trinketFallbackEnd,660)
    near(f.Trinket.Cooldown.duration,60)
    racialClock=650
    f:FindRacial("SPELL_CAST_SUCCESS",59752,true)
    near(f.trinketFallbackEnd,680)
    f:CorrectAdaptationFallback(214027)
    near(f.trinketFallbackEnd,680)
    f.trinketApiStart=650;f.trinketApiEnd=680
    f:CorrectAdaptationFallback(214027)
    near(f.trinketApiEnd,680)
    f.trinketApiStart=600.1;f.trinketApiEnd=780.1
    f:CorrectAdaptationFallback(214027)
    near(f.trinketApiEnd,660)
    f:ResetTrinket();f:ResetRacial()
    eq(f.trinketFallbackEnd,nil);eq(f.trinketApiEnd,nil);eq(f.racialEnd,nil)
end)
test('sArena passive medallion auras do not start cooldowns and explicit medallion stays distinct',function()
    local f=racialFrame()
    racialClock=800
    f:FindRacial("SPELL_AURA_APPLIED",214027,false)
    eq(f.trinketFallbackEnd,nil)
    f:FindRacial("SPELL_CAST_SUCCESS",196029,true)
    eq(f.trinketFallbackEnd,nil)
    f:FindRacial("SPELL_CAST_SUCCESS",208683,true)
    eq(f.Trinket.spellID,208683);near(f.trinketFallbackEnd,920)
    racialClock=810
    f:FindRacial("SPELL_CAST_SUCCESS",59752,true)
    near(f.trinketFallbackEnd,920)
    near(f.racialEnd,930)
end)

test('sArena Adaptation aura cannot replace a separately confirmed longer gladiator medallion',function()
    local f=racialFrame()
    racialClock=1400
    f:FindRacial("SPELL_CAST_SUCCESS",208683,true)
    near(f.trinketFallbackEnd,1520);eq(f.Trinket.spellID,208683)
    racialClock=1400.2
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    eq(f.Trinket.spellID,208683);eq(f.trinketObservedCast,208683)
    near(f.trinketFallbackEnd,1520);near(f.Trinket.Cooldown.duration,120)
    near(f.racialEnd,1430)
    racialClock=1521
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    eq(f.Trinket.spellID,214027);near(f.trinketFallbackEnd,1581)
    near(f.racialEnd,1551)
end)

test('sArena repeated Adaptation lockout aura cannot restart cooldown or racial lockout',function()
    local f=racialFrame()
    racialClock=1600
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    near(f.trinketFallbackEnd,1660);near(f.racialEnd,1630)
    racialClock=1610
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    near(f.trinketObservedAt,1600);near(f.trinketFallbackEnd,1660);near(f.racialEnd,1630)
    racialClock=1659.9
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    near(f.trinketFallbackEnd,1660);near(f.racialEnd,1630)
    racialClock=1660
    f:FindRacial("SPELL_AURA_APPLIED",195901,false)
    near(f.trinketObservedAt,1660);near(f.trinketFallbackEnd,1720);near(f.racialEnd,1690)
    racialClock=1660.2
    f:FindRacial("SPELL_CAST_SUCCESS",195710,true)
    near(f.trinketFallbackEnd,1720);near(f.racialEnd,1690)
end)

test('sArena reconciles a racial shared lockout from the original medallion timestamp',function()
    local token
    UnitRace=function() return token,token end
    local f=racialFrame()
    racialClock=1000
    f:FindRacial("SPELL_CAST_SUCCESS",208683,true)
    eq(f.racialEnd,nil)
    racialClock=1010;token="Human"
    f:UpdateRacial()
    near(f.racialStart,1000);near(f.racialEnd,1030)
    near(f.Racial.Cooldown.start,1000);near(f.Racial.Cooldown.duration,30)
    racialClock=1015
    f:UpdateRacial()
    near(f.racialEnd,1030)
    racialClock=1020
    f:FindRacial("SPELL_CAST_SUCCESS",59752,true)
    near(f.racialEnd,1140)
    f:UpdateRacial()
    near(f.racialEnd,1140)
    f:ResetTrinket();f:ResetRacial()
    token=nil;racialClock=1200
    f:FindRacial("SPELL_CAST_SUCCESS",208683,true)
    racialClock=1231;token="Human"
    f:UpdateRacial()
    eq(f.racialEnd,nil)
    eq(f.Racial.Cooldown.duration,nil)
    f:ResetTrinket();f:ResetRacial()
    token=nil;racialClock=1300
    f:FindRacial("SPELL_CAST_SUCCESS",208683,true)
    racialClock=1310;token="Orc"
    f:UpdateRacial()
    eq(f.racialEnd,nil)
    UnitRace=function() return "Human","Human" end
end)

-- Real portrait selection, timer lifecycle and BigDebuffs notification.
load('sArena/Modules/Auras.lua')
local portraitClock, portraitExists, portraitGUID = 2000,true,"enemy1"
local portraitAuras, portraitTimers = {},{}
GetTime=function() return portraitClock end
UnitExists=function() return portraitExists end
UnitGUID=function(unit) if unit=="arena1" then return portraitExists and portraitGUID or nil end return unit end
UnitAura=function(unit,i,filter)
    local a=portraitAuras[filter] and portraitAuras[filter][i]
    if a then return "Aura",nil,a.id,nil,nil,a.duration,a.expires,a.caster,nil,nil,a.id end
end
local function portraitTimer(duration,fn)
    local t={duration=duration,fn=fn,Cancel=function(self) self.cancelled=true end}
    portraitTimers[#portraitTimers+1]=t
    return t
end
slice('sArena/sArena.lua','function sArenaFrameMixin:GetPortraitAuraMode()','function sArenaMixin:RefreshPortraitModes()',
    'local auraList = ...',sArenaMixin.auraList)
slice('sArena/sArena.lua','function sArenaFrameMixin:HandleAuraRemoval(event, spellID, sourceGUID)','function sArenaFrameMixin:SetLifeState()',
    'local auraList, interruptList, NewTimer = ...',sArenaMixin.auraList,sArenaMixin.interruptList,portraitTimer)
slice('sArena/sArena.lua','function sArenaFrameMixin:UpdateClassIcon()','function sArenaFrameMixin:SetTrinketSpell(spellID)',
    'local classIcons={MAGE=135150}')
local function portraitFrame()
    local f=racialFrame()
    f.class="MAGE";f.opponentGUID=portraitGUID
    f.parent.db.profile.portraitAuraMode="auto"
    f.ClassIcon=f.Racial.Texture
    f.ClassIconCooldown=f.Racial.Cooldown
    return f
end
test('sArena portrait interrupt packets cannot extend or replace a longer lockout twice',function()
    portraitClock=2000;portraitExists=true;portraitAuras={};portraitTimers={}
    BigDebuffs=nil
    local f=portraitFrame()
    f:FindInterrupt("SPELL_INTERRUPT",2139,100,"mage",4)
    near(f.currentInterruptExpirationTime,2006)
    local original=portraitTimers[1]
    portraitClock=2000.2
    f:FindInterrupt("SPELL_INTERRUPT",1766,101,"rogue",16)
    eq(#portraitTimers,1)
    portraitClock=2000.8
    f:FindInterrupt("SPELL_INTERRUPT",2139,100,"mage",4)
    near(f.currentInterruptExpirationTime,2006)
    portraitClock=2001.1
    -- Within one second of the shorter original packet, despite the longer lock.
    f:FindInterrupt("SPELL_INTERRUPT",1766,101,"rogue",16)
    near(f.currentInterruptExpirationTime,2006)
    eq(#portraitTimers,1)
    f:FindInterrupt("SPELL_INTERRUPT",1766,102,"rogue",16)
    near(f.currentInterruptExpirationTime,2006.1)
    eq(original.cancelled,true)
    original.fn()
    eq(f.currentInterruptSpellID,1766)
    f:ClearInterrupt()
    eq(f.interruptPackets,nil)
    portraitTimers[2].fn()
    eq(f.currentInterruptSpellID,nil)
end)
test('sArena interrupt aliases cannot restart one observed lockout',function()
    portraitClock=2200;portraitExists=true;portraitAuras={};portraitTimers={}
    BigDebuffs=nil
    local f=portraitFrame()
    f:FindInterrupt("SPELL_INTERRUPT",119910,300,"warlock",4)
    near(f.currentInterruptExpirationTime,2206)
    eq(f.currentInterruptSpellID,119910)
    portraitClock=2200.2
    f:FindInterrupt("SPELL_INTERRUPT",19647,300,"warlock",4)
    f:FindInterrupt("SPELL_INTERRUPT",132409,300,"warlock",4)
    near(f.currentInterruptExpirationTime,2206)
    eq(f.currentInterruptSpellID,119910);eq(#portraitTimers,1)
    portraitClock=2200.4
    f:FindInterrupt("SPELL_INTERRUPT",19647,300,"warlock",16)
    near(f.currentInterruptExpirationTime,2206.4)
    eq(#portraitTimers,2)
    portraitClock=2200.6
    f:FindInterrupt("SPELL_INTERRUPT",119910,300,"other",16)
    near(f.currentInterruptExpirationTime,2206.6)
    eq(#portraitTimers,3)
end)

test('sArena interrupt aliases preserve independent casts and unknown-source packets',function()
    portraitClock=2300;portraitExists=true;portraitAuras={};portraitTimers={}
    BigDebuffs=nil
    local f=portraitFrame()
    f:FindInterrupt("SPELL_INTERRUPT",91802,400,"ghoul",4)
    near(f.currentInterruptExpirationTime,2302)
    portraitClock=2300.2
    f:FindInterrupt("SPELL_INTERRUPT",91807,400,"ghoul",4)
    near(f.currentInterruptExpirationTime,2302);eq(#portraitTimers,1)
    f:FindInterrupt("SPELL_INTERRUPT",91807,401,"ghoul",4)
    near(f.currentInterruptExpirationTime,2302.2);eq(#portraitTimers,2)
    portraitClock=2310
    f:ClearInterrupt()
    f:FindInterrupt("SPELL_INTERRUPT",106839,500,nil,4)
    portraitClock=2310.2
    f:FindInterrupt("SPELL_INTERRUPT",93985,500,nil,4)
    near(f.currentInterruptExpirationTime,2314.2)
    eq(f.currentInterruptSpellID,93985)
end)

test('sArena hidden portrait removal prefers confirmed caster and preserves ambiguous break events',function()
    portraitClock=2400;portraitExists=false;portraitAuras={};portraitTimers={}
    BigDebuffs=nil
    local f=portraitFrame()
    f.visibleAuras={
        {id=853,texture=853,duration=6,expiration=2406},
        {id=853,texture=853,duration=3,expiration=2403,source="paladin"},
        {id=118,texture=118,duration=8,expiration=2408,source="mage"},
    }
    f:FindAura()
    f:HandleAuraRemoval("SPELL_AURA_BROKEN",853,"paladin")
    eq(#f.visibleAuras,3)
    f:HandleAuraRemoval("SPELL_AURA_REMOVED",853,"paladin")
    eq(#f.visibleAuras,2);eq(f.visibleAuras[1].source,nil);eq(f.visibleAuras[2].id,118)
    f:HandleAuraRemoval("SPELL_AURA_REMOVED",853,"other")
    eq(#f.visibleAuras,1);eq(f.currentAuraSpellID,118)
    f:HandleAuraRemoval("SPELL_AURA_REMOVED",118,"other")
    eq(#f.visibleAuras,1)
    f:HandleAuraRemoval("SPELL_AURA_BROKEN_SPELL",118,"breaker")
    eq(#f.visibleAuras,0);eq(f.currentAuraSpellID,nil);eq(f.ClassIcon:GetTexture(),135150)
    portraitExists=true
end)

test('sArena portrait commits timer state before synchronous native callbacks',function()
    portraitClock=2500;portraitExists=true;portraitAuras={};portraitTimers={}
    BigDebuffs=nil
    local f=portraitFrame()
    local calls,clears=0,0
    f.ClassIconCooldown.SetCooldown=function(self,start,duration)
        calls=calls+1
        eq(f.currentClassIconSpell,853);eq(f.currentClassIconStartTime,start)
        f.currentAuraSpellID=nil;f.currentAuraDuration=0
        f:UpdateClassIcon()
    end
    f.ClassIconCooldown.Clear=function()
        clears=clears+1
        eq(f.currentClassIconSpell,nil)
        f:UpdateClassIcon()
    end
    f.currentAuraSpellID=853;f.currentAuraTexture=853;f.currentAuraDuration=6;f.currentAuraStartTime=2500
    f:UpdateClassIcon()
    eq(calls,1);eq(clears,1);eq(f.currentClassIconSpell,nil)
    eq(f.currentClassIconDuration,nil);eq(f.ClassIcon:GetTexture(),135150)
end)

test('sArena portrait restores class and notifies BigDebuffs after control expires or mode changes',function()
    portraitClock=2100;portraitExists=true;portraitAuras={};portraitTimers={}
    local observed={}
    BigDebuffs={IsSArenaAuraIntegrationActive=function() return true end,
        OnSArenaPortraitChanged=function(self,unit,frame,id) observed[#observed+1]={id=id,texture=frame.ClassIcon:GetTexture()} end}
    local f=portraitFrame()
    portraitAuras={HELPFUL={{id=642,duration=8,expires=2108}},HARMFUL={{id=853,duration=6,expires=2106,caster="paladin"}}}
    f:FindAura()
    eq(f.currentAuraSpellID,853);eq(observed[#observed].id,853);eq(observed[#observed].texture,853)
    f.parent.db.profile.portraitAuraMode="off"
    f:FindAura()
    eq(f.currentAuraSpellID,nil);eq(f.ClassIcon:GetTexture(),135150);eq(f.ClassIconCooldown.duration,nil)
    f.parent.db.profile.portraitAuraMode="auto"
    portraitAuras={HELPFUL={{id=642,duration=8,expires=2108}}}
    f:FindInterrupt("SPELL_INTERRUPT",1766,200,"rogue",4)
    eq(f.currentAuraSpellID,1766)
    portraitClock=2105
    portraitTimers[1].fn()
    eq(f.currentAuraSpellID,nil);eq(f.ClassIcon:GetTexture(),135150);eq(observed[#observed].id,nil)
    BigDebuffs=nil
    f:FindAura()
    eq(f.currentAuraSpellID,642)
end)

-- Execute the real deferred layout, mouse and preview paths. Protected
-- operations in this harness fail immediately if called during combat.
local locked,instance=false,"none"
InCombatLockdown=function() return locked end
IsInInstance=function() return instance~="none",instance end
local queueDB={profile={currentLayout="BlizzArena"}}
local secureCalls=0
local function safe() assert(not locked,"protected operation during combat");secureCalls=secureCalls+1 end
slice('sArena/sArena.lua','function sArenaMixin:QueueLayout(layout)','function sArenaMixin:Initialize()', 'local db=...',queueDB)
slice('sArena/sArena.lua','function sArenaMixin:SetMouseState(state)','function sArenaFrameMixin:OnLoad(', '')
slice('sArena/sArena.lua','function sArenaMixin:OnEvent(event, ...)','local function ChatCommand(input)', 'local db, UpdateBlizzVisibility = ...',queueDB,function(...) safe(); return true end)
load('sArena/Modules/Test.lua')
local function secureOwner()
    local o=setmetatable({testing=true,db=queueDB,events={},layoutsApplied={}}, {__index=sArenaMixin})
    function o:RegisterEvent(event) self.events[event]=true end
    function o:UnregisterEvent(event) self.events[event]=nil end
    function o:PrepareSecureVisibility() safe() end
    function o:SetLayout(_,layout) safe();self.layoutsApplied[#self.layoutsApplied+1]=layout;assert(not self.testing,"preview must be hidden before layout is applied") end
    local function mouse() return {EnableMouse=function(self,value) safe();self.value=value end} end
    for i=1,3 do o["arena"..i]={CastBar=mouse(),Stun=mouse(),SpecIcon=mouse(),Trinket=mouse(),Racial=mouse(),OnEvent=function(self,event) safe();eq(event,"PLAYER_ENTERING_WORLD");self.dismissed=true end} end
    return o
end
test('sArena deferred protected operations preserve explicit layout and dismiss preview after combat',function()
    local o=secureOwner()
    locked=true;instance="none"
    local before=secureCalls
    o:QueueLayout("Xaryu")
    o:QueueLayout()
    eq(o.pendingLayout,"Xaryu")
    o:QueueLayout("BlizzTourney")
    o:QueueLayout()
    eq(o.pendingLayout,"BlizzTourney")
    o:SetMouseState(true);o:SetMouseState(false)
    o:HideTest()
    eq(o.pendingHideTest,true);eq(o.testing,true);eq(o.pendingMouse,false)
    o:OnEvent("PLAYER_REGEN_ENABLED")
    eq(secureCalls,before);eq(o.events.PLAYER_REGEN_ENABLED,true)
    locked=false
    o:OnEvent("PLAYER_REGEN_ENABLED")
    eq(o.testing,false);eq(o.pendingHideTest,nil);eq(o.pendingLayout,nil);eq(o.pendingMouse,nil)
    eq(#o.layoutsApplied,1);eq(o.layoutsApplied[1],"BlizzTourney")
    for i=1,3 do eq(o["arena"..i].dismissed,true);eq(o["arena"..i].CastBar.value,false) end
    eq(o.events.PLAYER_REGEN_ENABLED,nil)
end)
test('sArena incomplete secure driver keeps combat-end retry registered',function()
    local o=secureOwner()
    locked=false;instance="arena"
    local attempts=0
    function o:PrepareSecureVisibility()
        safe();attempts=attempts+1;return attempts>=3
    end
    o:OnEvent("PLAYER_ENTERING_WORLD")
    eq(attempts,1);eq(o.events.PLAYER_REGEN_ENABLED,true)
    locked=true;o:OnEvent("PLAYER_REGEN_ENABLED")
    eq(attempts,1);eq(o.events.PLAYER_REGEN_ENABLED,true)
    locked=false;o:OnEvent("PLAYER_REGEN_ENABLED")
    eq(attempts,2);eq(o.events.PLAYER_REGEN_ENABLED,true)
    o:OnEvent("PLAYER_REGEN_ENABLED")
    eq(attempts,3);eq(o.events.PLAYER_REGEN_ENABLED,nil)
    instance="none"
end)

test('sArena world transition cancels stale preview dismissal and never hides live arena as a preview',function()
    local o=secureOwner()
    locked=true;instance="none";o:HideTest();eq(o.pendingHideTest,true)
    locked=false;instance="arena"
    o:OnEvent("PLAYER_ENTERING_WORLD")
    eq(o.pendingHideTest,nil);eq(o.testing,false)
    o:HideTest()
    for i=1,3 do eq(o["arena"..i].dismissed,nil) end
    eq(o.events.COMBAT_LOG_EVENT_UNFILTERED,true)
    instance="none"
end)

-- Actual FrameSort scheduler, with guarded protected operations.
local function newScheduler()
    local s={locked=true,errors=0,trace={}}
    local addon={WoW={Api={InCombatLockdown=function() return s.locked end},Events={PLAYER_REGEN_ENABLED="regen",PLAYER_ENTERING_WORLD="world"},Capabilities={}},
        Logging={Log={Error=function() s.errors=s.errors+1 end}},Scheduling={}}
    load("FrameSort/Scheduling/Scheduler.lua","FrameSort",addon)
    s.queue=addon.Scheduling.Scheduler
    function s:record(name)
        assert(not self.locked,"protected operation during lockdown")
        self.trace[#self.trace+1]=name
    end
    return s
end
test('FrameSort scheduler retains protected work during lockdown and coalesces keyed requests',function()
    local s=newScheduler();local q=s.queue
    q:RunWhenCombatEnds(function() s:record("first") end)
    q:RunWhenCombatEnds(function() s:record("obsolete") end,"Runner")
    q:RunWhenCombatEnds(function() s:record("latest") end,"Runner")
    q:ProcessEvent("regen")
    eq(#s.trace,0);eq(s.errors,0)
    s.locked=false
    q:ProcessEvent("regen")
    eq(table.concat(s.trace,","),"first,latest")
    q:ProcessEvent("regen");eq(#s.trace,2)
end)
test('FrameSort scheduler supersedes stale deferred work even during queue drain',function()
    local s=newScheduler();local q=s.queue
    q:RunWhenCombatEnds(function() s:record("obsolete macro") end,"EditMacro1")
    q:RunWhenCombatEnds(function() s:record("obsolete sort") end,"Runner")
    q:RunWhenCombatEnds(function()
        s:record("unkeyed")
        q:RunWhenCombatEnds(function() s:record("new sort") end,"Runner")
    end)
    s.locked=false
    q:RunWhenCombatEnds(function() s:record("new macro") end,"EditMacro1")
    q:ProcessEvent("regen")
    eq(table.concat(s.trace,","),"new macro,unkeyed,new sort")
    eq(s.errors,0)
end)
test('FrameSort scheduler preserves FIFO work if combat resumes and isolates callback errors',function()
    local s=newScheduler();local q=s.queue
    q:RunWhenCombatEnds(function()
        s:record("first")
        s.locked=true
        q:RunWhenCombatEnds(function() s:record("new") end)
    end)
    q:RunWhenCombatEnds(function() s:record("second") end)
    q:RunWhenCombatEnds(function() error("synthetic callback failure") end)
    q:RunWhenCombatEnds(function() s:record("last") end,"Runner")
    s.locked=false;q:ProcessEvent("regen")
    eq(table.concat(s.trace,","),"first");eq(s.errors,0)
    s.locked=false;q:ProcessEvent("regen")
    eq(table.concat(s.trace,","),"first,second,new,last");eq(s.errors,1)
end)

-- Run the actual restricted snippets as ordinary Lua 5.1 with explicit
-- restricted-API stand-ins. This checks state transitions, not client security.
local secureSource=read("FrameSort/Modules/Sorting/SecureInCombat.lua")
local function secureSnippet(name,env)
    local pattern="local "..name.." = %[=%[(.-)%]=%]"
    local body=assert(secureSource:match(pattern),name)
    return setfenv(assert(loadstring(body,"@"..name)),setmetatable(env,{__index=_G}))
end
local function journalFixture()
    local parent={}
    local f={attrs={},points={"CENTER",parent,"CENTER",0,0}}
    function f:GetParent() return parent end
    function f:IsProtected() return true,true end
    function f:GetName() return "sArenaEnemyFrame1" end
    function f:GetPoint() return unpack(self.points) end
    function f:GetNumPoints() return #self.points>0 and 1 or 0 end
    function f:ClearAllPoints() self.points={} end
    function f:SetPoint(p,r,rp,x,y) self.points={p,r=="$parent" and parent or r,rp,x,y} end
    function f:GetAttribute(k) return self.attrs[k] end
    function f:SetAttribute(k,v) self.attrs[k]=v end
    local button={attrs={type="target",unit="arena1",FSUnitsCount=3,FSIndex=2}}
    button.GetAttribute=f.GetAttribute;button.SetAttribute=f.SetAttribute
    local control={attrs={JournalPending=true,JournalSide="Enemy",EnemyRecoveryButtonCount=1,ArenaDynamicEnabled=true,Busy=true},calls={},notifications=0}
    control.GetAttribute=f.GetAttribute;control.SetAttribute=f.SetAttribute
    function control:GetFrameRef(k)
        if k=="EnemyRecoveryButton1" then return button end
        if k=="ArenaDynamicFrame1" then return f end
        return self.refs and self.refs[k]
    end
    function control:CallMethod() self.notifications=self.notifications+1 end
    local env={self=control,control=control,strmatch=string.match,SecureCmdOptionParse=function() return "combat" end,
        newtable=function(...) return {...} end,FSJournal={{F=f,Parent=parent,OP="CENTER",OR=parent,ORP="CENTER",OX=0,OY=0,NP="CENTER",NR=parent,NRP="CENTER",NX=10,NY=0,Markers={}}}}
    local routines={}
    for _,name in ipairs({"JournalVerify","JournalDisableTargets","JournalRecover","DirtyVisibility","DirtyUnit"}) do
        -- All snippets share one restricted environment, as in SecureHandler.
        routines[name]=secureSnippet(name,env)
    end
    function control:RunAttribute(name,...)
        self.calls[#self.calls+1]=name
        if name=="SortArenaDynamic" then return false end
        return assert(routines[name],name)(...)
    end
    return control,f,button,env,routines
end
test('FrameSort failed journal verification immediately disables stale positional actions',function()
    local c,f,b,env,r=journalFixture()
    eq(r.JournalVerify(),false)
    eq(c.attrs.RecoveryBlocked,true);eq(c.attrs.JournalPending,true)
    eq(b.attrs.FSRecoveryDisabled,true);eq(b.attrs.type,nil);eq(b.attrs.unit,"none")
    eq(b.attrs.FSUnitsCount,0);eq(b.attrs.FSIndex,0)
    eq(#env.FSJournal,1)
    eq(r.JournalRecover(),true)
    eq(c.attrs.JournalPending,false);eq(env.FSJournal,nil)
    eq(f.points[4],0)
end)
test('FrameSort visibility events preserve pending anchor journal and avoid premature notifications',function()
    local c,f,b,env,r=journalFixture()
    env.self=f
    c.attrs.Busy=false
    r.DirtyVisibility()
    eq(#c.calls,0);eq(c.attrs["state-framesort-run"],"dirty")
    eq(#env.FSJournal,1);eq(c.notifications,0)
    c.attrs.JournalPending=false
    function c:RunAttribute(name)
        eq(name,"SortArenaDynamic")
        self.calls[#self.calls+1]=name
        self.attrs.JournalPending=true
        return true
    end
    r.DirtyVisibility()
    eq(#c.calls,1);eq(c.attrs.Busy,true);eq(c.notifications,0)
    eq(c.attrs["state-framesort-run"],"dirty")
    r.DirtyVisibility()
    eq(#c.calls,1)
end)
test('FrameSort secure wrappers ignore stale frame identities and disarmed slots',function()
    local c,f,b,env,r=journalFixture()
    c.attrs.JournalPending=false;c.attrs.Busy=false
    local stale={GetName=function() return f:GetName() end}
    env.self=stale;env.name="unit"
    r.DirtyVisibility();r.DirtyUnit();eq(#c.calls,0);eq(c.attrs["state-framesort-run"],nil)
    env.self=f;r.DirtyVisibility();eq(#c.calls,1)
    c.attrs.ArenaDynamicEnabled=false;c.attrs["state-framesort-run"]=nil
    r.DirtyVisibility();r.DirtyUnit();eq(#c.calls,1);eq(c.attrs["state-framesort-run"],nil)
    c.refs={FriendlyFrame1=f,DynamicWatch1=stale}
    c.attrs.FriendlyCount=1
    r.DirtyUnit();eq(c.attrs["state-framesort-run"],"dirty")
    c.attrs.FriendlyCount=0;c.attrs["state-framesort-run"]=nil
    r.DirtyUnit();eq(c.attrs["state-framesort-run"],nil)
    c.attrs.DynamicEnabled=true;c.attrs.DynamicWatchCount=1;env.self=stale
    r.DirtyUnit();eq(c.attrs["state-framesort-run"],"dirty")
    c.attrs.DynamicWatchCount=0;c.attrs["state-framesort-run"]=nil
    r.DirtyVisibility();eq(c.attrs["state-framesort-run"],nil)
end)

test('FrameSort anchor journal refuses to overwrite independently changed anchors',function()
    local c,f,b,env,r=journalFixture()
    f.points[4]=99
    eq(r.JournalRecover(),false)
    eq(f.points[4],99);eq(c.attrs.JournalPending,true);eq(#env.FSJournal,1)
end)


test('FrameSort journal recovery accepts native rounding but rejects foreign or invalid anchors',function()
    local c,f,b,env,r=journalFixture()
    -- JournalVerify accepts this coordinate as the applied destination.
    f.points[4],f.points[5]=10.005,-0.005
    eq(r.JournalVerify(),true)
    local original=f.SetPoint
    function f:SetPoint(p,rel,rp,x,y) original(self,p,rel,rp,x+0.005,y-0.005) end
    eq(r.JournalRecover(),true)
    eq(c.attrs.JournalPending,false);eq(env.FSJournal,nil)
    eq(f.points[4],0.005);eq(f.points[5],-0.005)
    for _,offset in ipairs({0.02,-0.02,math.huge,0/0}) do
        c,f,b,env,r=journalFixture()
        f.points[4]=10+offset
        eq(r.JournalVerify(),false)
        eq(r.JournalRecover(),false)
        eq(c.attrs.JournalPending,true)
        if offset==offset then eq(f.points[4],10+offset) else assert(f.points[4]~=f.points[4]) end
    end
    c,f,b,env,r=journalFixture()
    f.points[4]=10.005;f.points[1]="TOP"
    eq(r.JournalRecover(),false);eq(f.points[1],"TOP")
end)

-- Real macro parser, role rotation and Legion specialization table.
local roles={player="DAMAGER",party1="HEALER",party2="DAMAGER",party3="HEALER",party4="TANK"}
local enemySpecs={arena1=65,arena2=63,arena3=73}
local specRoles={[65]="HEALER",[63]="DAMAGER",[73]="TANK"}
local sortAddon={WoW={Api={GetTimePreciseSec=function() return 1 end,UnitIsUnit=function(a,b) return a==b end,
    GetSpecializationInfoByID=function(id) return id,nil,nil,nil,specRoles[id] end},
    WowEx={Role={Tank="TANK",Healer="HEALER",Dps="DAMAGER"},UnitGroupRolesAssignedSafe=function(u) return roles[u] end},
    Capabilities={HasRoleAssignments=function() return true end,HasSpecializations=function() return true end,HasEnemySpecSupport=function() return true end},
    Unit={PetFor=function(_,u) return u=="none" and u or u=="player" and "pet" or u:gsub("(%d+)$","pet%1") end},Frame={},Events={}},
    Collections={},Configuration={},Logging={Log={Debug=function() end,Error=function() end,Bug=function() end}},
    Modules={Macro={},Inspector={EnemyUnitSpec=function(_,u) return enemySpecs[u] end},
        Sorting={SortedFrames={},Comparer={FriendlySortMode=function() return true end,EnemySortMode=function() return true end,SortFunction=function() return nil end,EnemySortFunction=function() return nil end}}}}
load("FrameSort/Collections/Enumerable.lua","FrameSort",sortAddon)
load("FrameSort/Configuration/Spec.lua","FrameSort",sortAddon)
load("FrameSort/Modules/Macro/Parser.lua","FrameSort",sortAddon)
load("FrameSort/Modules/Sorting/SortedUnits.lua","FrameSort",sortAddon)
local parser=sortAddon.Modules.Macro.Parser
local sorted=sortAddon.Modules.Sorting.SortedUnits
local allies={"party1","player","party2","party3","party4"}
local opponents={"arena2","arena1","arena3"}
test('FrameSort macro rewrites are all-or-nothing and keep literal selectors',function()
    local body="#FS F1 X EH F2P\n/cast [@old,help][@focus,help] Spell\n/cast [target=old,harm][@old] Other"
    local expected="#FS F1 X EH F2P\n/cast [@party1,help][@focus,help] Spell\n/cast [target=arena1,harm][@pet] Other"
    eq(parser:GetNewBody(body,allies,opponents),expected)
    eq(parser:GetNewBody("#FS F1 F2\n/cast [@old] Spell",allies,opponents),nil)
    eq(parser:GetNewBody("#FS F1 X\n/cast [@old] Spell",allies,opponents),nil)
    eq(parser:GetNewBody("#FS EF5\n/cast [@old] Spell",allies,opponents),"#FS EF5\n/cast [@none] Spell")
    local f,e=parser:CombatDependencies(body)
    eq(f,true);eq(e,true)
    f,e=parser:CombatDependencies("#FS X EH\n/cast [@focus][@old] Spell")
    eq(f,false);eq(e,true)
end)
test('FrameSort role map cycles match secure publisher and exclude false entries',function()
    sorted:ResetFriendlyCycles()
    sorted:CycleFriendlyRoles({HEALER=true,DAMAGER=false},1)
    local input={"party1","player","party2","party3","party4"}
    eq(table.concat(sorted:Sort(input,true),","),"party3,player,party2,party1,party4")
    local attrs={}
    local manager={SetAttribute=function(_,k,v) attrs[k]=v end}
    eq(sorted:PublishCombatCycles(manager,"Dynamic",true),true)
    eq(attrs.DynamicCycleCount,1);eq(attrs.DynamicCycle1HEALER,true);eq(attrs.DynamicCycle1DAMAGER,false)
    sorted:ResetFriendlyCycles()
    sorted:CycleFriendlyRoles({"HEALER"},1)
    input={"party1","player","party2","party3","party4"}
    eq(table.concat(sorted:Sort(input,true),","),"party3,player,party2,party1,party4")
    sorted:ResetFriendlyCycles()
    sorted:ResetEnemyCycles()
    sorted:CycleEnemyRoles({DAMAGER=true,HEALER=true,TANK=false},1)
    eq(table.concat(sorted:Sort({"arena2","arena1","arena3"},false),","),"arena1,arena2,arena3")
    eq(sorted:PublishCombatCycles(manager,"ArenaDynamic",false),true)
    eq(attrs.ArenaDynamicCycle1TANK,false)
    sorted:ResetEnemyCycles()
end)
test('FrameSort Legion specialization catalog covers all 36 specs and 12 classes',function()
    local specs=sortAddon.Configuration.Specs
    local expected={{71,72,73},{65,66,70},{253,254,255},{259,260,261},{256,257,258},{250,251,252},{262,263,264},{62,63,64},{265,266,267},{268,269,270},{102,103,104,105},{577,581}}
    local seen,counts={},{}
    for class,ids in ipairs(expected) do
        for _,id in ipairs(ids) do
            local info=assert(specs:GetSpecInfo(id))
            eq(info.ClassId,class);assert(not seen[id]);seen[id]=true
            counts[info.Type]=(counts[info.Type] or 0)+1
        end
    end
    eq(#specs.Specs,36);eq(counts[specs.Type.Tank],6);eq(counts[specs.Type.Healer],6)
    eq(counts[specs.Type.Hunter],3);eq(counts[specs.Type.Caster],9);eq(counts[specs.Type.Melee],12)
end)

-- Real Inspector event handling with mutable unit tokens and a shared inspect API.
local function inspectorFixture()
    local f={guid="A",clock=100,needed=false,queued={},hooks={},requests={},spec=256,changes=0}
    local api={GetTimePreciseSec=function() return f.clock end,issecretvalue=function() return false end,
        wipe=function(t) for k in pairs(t) do t[k]=nil end end,UnitExists=function() return true end,
        UnitIsUnit=function(a,b) return a==b end,UnitIsConnected=function() return true end,
        CanInspect=function() return true end,GetInspectSpecialization=function() return f.spec end,
        ClearInspectPlayer=function() error("must not clear shared inspect buffer") end,
        IsInGroup=function() return true end,InCombatLockdown=function() return false end,
        hooksecurefunc=function(name,fn) f.hooks[name]=fn end}
    api.NotifyInspect=function(unit)
        f.requests[#f.requests+1]=unit
        f.hooks.NotifyInspect(unit)
    end
    local addon={WoW={Api=api,WowEx={UnitGUIDSafe=function(u) if u=="party1" then return f.guid end end,
        GetInspectSpecializationSafe=function() return f.spec end},
        Capabilities={HasSpecializations=function() return true end,HasC_TooltipInfo=function() return false end},
        Unit={FriendlyUnits=function() return {"party1"} end,IsPet=function() return false end,IsRaidTarget=function() return false end},
        Events={INSPECT_READY="ready",GROUP_ROSTER_UPDATE="roster",PLAYER_SPECIALIZATION_CHANGED="spec",PLAYER_ENTERING_WORLD="world"},
        SortGroupActive=function() return false end},
        Configuration={Specs={GetSpecInfo=function(_,id) return id==256 or id==257 end}},
        Logging={Log={Debug=function() end,Warning=function() end,Error=function(_,msg) error(msg) end}},
        Scheduling={Scheduler={RunAfter=function(_,delay,fn) f.queued[#f.queued+1]=fn end}},
        Modules={},DB={}}
    load("FrameSort/Modules/Inspector.lua","FrameSort",addon)
    f.module=addon.Modules.Inspector
    f.module.IsNeeded=function() return f.needed end
    f.module:Init()
    f.module:RegisterCallback(function() f.changes=f.changes+1 end)
    f.cache=addon.DB.SpecCache
    function f:tick()
        self.clock=self.clock+.5
        local fn=assert(table.remove(self.queued,1));fn()
    end
    f.notify=api.NotifyInspect
    return f
end
test('FrameSort Inspector binds external inspection to the originally requested GUID',function()
    local saved=ATT;ATT=nil
    local f=inspectorFixture()
    f.hooks.NotifyInspect("party1")
    f.guid="B"
    f.module:ProcessEvent("ready","A")
    f.module:ProcessEvent("ready","B")
    eq(f.cache.A,nil);eq(f.cache.B,nil);eq(f.changes,0)
    f.hooks.NotifyInspect("party1")
    f.module:ProcessEvent("ready","B")
    eq(f.cache.B.SpecId,256);eq(f.changes,1)
    f.spec=257
    f.module:ProcessEvent("ready","B") -- completed request cannot be reused
    eq(f.cache.B.SpecId,256);eq(f.changes,1)
    f.hooks.NotifyInspect("party1")
    f.module:ProcessEvent("world")
    f.module:ProcessEvent("ready","B")
    eq(f.cache.B.SpecId,256)
    ATT=saved
end)
test('FrameSort Inspector retries after token reuse and rejects unknown specializations',function()
    local saved,notify,inspectFrame=ATT,NotifyInspect,InspectFrame
    ATT=nil;InspectFrame=nil
    local f=inspectorFixture()
    NotifyInspect=f.notify
    f.needed=true;f.module:ProcessEvent("roster");f:tick()
    eq(#f.requests,1)
    f.guid="B"
    f.module:ProcessEvent("ready","B")
    eq(f.cache.B,nil)
    f:tick() -- abandon A immediately rather than waiting ten seconds
    eq(#f.requests,2)
    f.spec=999999
    f.module:ProcessEvent("ready","B")
    eq(f.cache.B.SpecId,nil);eq(f.changes,0)
    f.hooks.NotifyInspect("party1");f.spec=257
    f.module:ProcessEvent("ready","B")
    eq(f.cache.B.SpecId,257);eq(f.changes,1)
    ATT,NotifyInspect,InspectFrame=saved,notify,inspectFrame
end)
test('FrameSort shared ATT specialization cache follows the same bound without competing inspection',function()
    local saved=ATT;ATT=nil
    local f=inspectorFixture()
    for i=1,2048 do f.cache["old"..i]={SpecId=256,LastSeen=100} end
    ATT={GetFrameSortSpec=function(_,unit) return unit=="party1" and 257 or nil end}
    f.needed=true;f.module:ProcessEvent("roster");f:tick()
    eq(f.cache.A.SpecId,257);eq(f.module:FriendlyUnitSpec("party1"),257)
    local n=0;for _ in pairs(f.cache) do n=n+1 end
    eq(n,1);eq(#f.requests,0);eq(f.changes,1)
    f:tick();eq(f.changes,1);eq(#f.requests,0)
    ATT=saved
end)

-- Actual Comparer, Legion catalog and configuration. Use stable mock unit data.
local function comparerFixture()
    local f={specReads=0,lookupReads=0,missing={},specs={arena1=63,arena2=65,arena3=73,party1=65,party2=63,party3=73,player=63},
        mode="Role",playerMode="None",reverse=false}
    local roleFor={[63]="DAMAGER",[65]="HEALER",[73]="TANK",[66]="TANK",[71]="DAMAGER"}
    local classFor={[63]=8,[65]=2,[73]=1,[66]=2,[71]=1}
    f.roles={};f.classes={}
    local function spec(u) f.specReads=f.specReads+1;return f.specs[u] end
    local addon={WoW={Api={GetTimePreciseSec=function() return 1 end,UnitExists=function(u) return not f.missing[u] end,
        UnitIsUnit=function(a,b) return a==b end,UnitName=function(u) return u end,
        UnitClass=function(u) return nil,nil,f.classes[u] or classFor[f.specs[u]] end,
        GetSpecializationInfoByID=function(id) return id,nil,nil,nil,roleFor[id] end},
        WowEx={Role={Tank="TANK",Healer="HEALER",Dps="DAMAGER"},UnitGroupRolesAssignedSafe=function(u) return f.roles[u] or roleFor[f.specs[u]] end},
        Capabilities={HasRoleAssignments=function() return true end},
        Unit={IsPet=function(_,u) return u:find("pet",1,true)~=nil end,IsPlayer=function(_,u) return u=="player" end,
            IsRaidTarget=function() return false end,PetOwner=function(_,u) return (u:gsub("pet","")) end}},
        Configuration={SortingMethod={Secure="Secure",Traditional="Traditional"}},Collections={},Numerics={},
        Modules={Sorting={},Inspector={FriendlyUnitSpec=function(_,u) return spec(u) end,EnemyUnitSpec=function(_,u) return spec(u) end}},
        Logging={Log={Debug=function() end,Error=function(_,msg) error(msg) end}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",addon)
    load("FrameSort/Configuration/SortMode.lua","FrameSort",addon)
    load("FrameSort/Configuration/Spec.lua","FrameSort",addon)
    load("FrameSort/Configuration/Defaults.lua","FrameSort",addon)
    addon.DB=addon.Configuration.DbDefaults
    local original=addon.Configuration.Specs.GetSpecInfo
    addon.Configuration.Specs.GetSpecInfo=function(self,id) f.lookupReads=f.lookupReads+1;return original(self,id) end
    load("FrameSort/Modules/Sorting/Comparer.lua","FrameSort",addon)
    f.c=addon.Modules.Sorting.Comparer
    f.unit=addon.WoW.Unit
    f.config=addon.DB.Options.Sorting
    f.addon=addon
    f.originalFriendlySortMode=f.c.FriendlySortMode
    f.originalEnemySortMode=f.c.EnemySortMode
    f.c.FriendlySortMode=function() return true,f.playerMode,f.mode,f.reverse end
    f.c.EnemySortMode=function() return true,f.mode,f.reverse end
    return f
end
local function strictOrder(compare,t)
    for _,a in ipairs(t) do
        assert(not compare(a,a))
        for _,b in ipairs(t) do
            if a~=b then assert(compare(a,b)~=compare(b,a),a.."/"..b) end
            for _,c in ipairs(t) do
                if compare(a,b) and compare(b,c) then assert(compare(a,c),a.."/"..b.."/"..c) end
            end
        end
    end
end
test('FrameSort enemy pets follow owner role ordering even without owner frames',function()
    local f=comparerFixture()
    local t={"arenapet1","arenapet2","arenapet3"}
    local compare=f.c:EnemySortFunction(t)
    strictOrder(compare,t)
    table.sort(t,compare)
    eq(table.concat(t,","),"arenapet3,arenapet2,arenapet1")
    f.reverse=true
    compare=f.c:EnemySortFunction(t)
    table.sort(t,compare)
    eq(table.concat(t,","),"arenapet1,arenapet2,arenapet3")
    eq(f.specReads,6)
end)
test('FrameSort player-middle comparator stays transitive with absent prep-room units',function()
    local f=comparerFixture()
    f.mode="Group";f.playerMode="Middle";f.missing.party3=true
    local t={"party3","party2","player","party1"}
    local compare=f.c:SortFunction(t)
    strictOrder(compare,t)
    table.sort(t,compare)
    eq(table.concat(t,","),"party1,player,party2,party3")
    f.reverse=true
    compare=f.c:SortFunction(t)
    strictOrder(compare,t)
    table.sort(t,compare)
    eq(table.concat(t,","),"party3,party2,player,party1")
end)
test('FrameSort role keys are computed once per comparator and new passes refresh specs',function()
    local f=comparerFixture()
    local t={"party1","party2","party3"}
    f.c:BeginPass()
    local compare=f.c:SortFunction(t)
    local before=f.lookupReads
    strictOrder(compare,t)
    eq(f.lookupReads-before,3)
    local previous=f.lookupReads
    for i=1,20 do compare("party1","party2");compare("party3","party2") end
    eq(f.lookupReads,previous);eq(f.specReads,3)
    f.c:EndPass()
    f.specs.party1=63;f.specs.party2=65
    f.c:BeginPass()
    compare=f.c:SortFunction(t)
    table.sort(t,compare)
    eq(table.concat(t,","),"party3,party2,party1");eq(f.specReads,6)
    f.c:EndPass()
end)

-- Exercise the actual provider functions with partial Legion-era frame data.
local function providerFixture()
    local addon={Providers={All={}},WoW={Api={UnitName=function() return "Player" end,GetRealmName=function() return "Realm" end,UIParent={}},
        Frame={ContainerType={EnemyArena=1,Party=2,Raid=3},LayoutType={Hard=1,Soft=2}},WowEx={IsAddOnEnabled=function() return true end,
        IsInInstance=function() return true,"arena" end,ArenaOpponentsCount=function() return 3 end},Events={ARENA_OPPONENT_UPDATE="opponent"},Capabilities={}},
        Logging={Log={Error=function() end,Bug=function() end}},Scheduling={},Numerics={},Configuration={},
        Modules={Sorting={Comparer={CompareTopLeftFuzzy=function(_,a,b) return a.rank<b.rank end}}},
        Language={},Collections={}}
    load("FrameSort/Language/LuaEx.lua","FrameSort",addon)
    load("FrameSort/Collections/Enumerable.lua","FrameSort",addon)
    for _,name in ipairs({"Blizzard","Gladdy","Gladius","GladiusEx"}) do load("FrameSort/Providers/"..name..".lua","FrameSort",addon) end
    return addon
end
test('FrameSort Blizzard detection isolates incompatible frames',function()
    local a=providerFixture()
    a.WoW.Api.CompactPartyFrame={IsVisible=function() error("unavailable") end}
    a.WoW.Api.CompactRaidFrameContainer={IsVisible=function() return false end,IsEventRegistered=function(_,event) return event=="GROUP_ROSTER_UPDATE" end}
    eq(a.Providers.Blizzard:Enabled(),true)
end)
test('FrameSort Gladdy and Gladius enumerate sparse arena slots and tolerate incomplete profiles',function()
    local a=providerFixture()
    GladdyFrame={};GladdyXZ={profileKeys={["Player - Realm"]="p"},profiles={p={powerBarEnabled=true}}}
    GladdyButtonFrame1={};GladdyButtonFrame2=nil;GladdyButtonFrame3={};GladdyButtonFrame4={}
    local c=a.Providers.Gladdy:Containers()[1]
    local frames=c.Frames()
    eq(#frames,2);eq(frames[2],GladdyButtonFrame3);eq(c.Spacing().Vertical,96)
    Gladius=nil
    eq(#a.Providers.Gladius:Containers(),0)
    local calls=0
    a.Providers.Gladius:RegisterRequestSortCallback(function() calls=calls+1 end)
    a.Providers.Gladius:Init()
    a.Providers.Gladius:ProcessEvent("opponent");eq(calls,1)
    Gladius={db={}};Gladius2DB=nil
    GladiusButtonFramearena1={};GladiusButtonFramearena2=nil;GladiusButtonFramearena3={};GladiusButtonFramearena4={}
    c=a.Providers.Gladius:Containers()[1];frames=c.Frames()
    eq(#frames,2);eq(frames[2],GladiusButtonFramearena3)
    local offset=c.FramesOffset();eq(offset.X,0);eq(offset.Y,0)
    Gladius={buttons={arena1={GetEffectiveScale=function() return 0 end,GetHeight=function() return 20 end}},db={x={arena1=12},y={arena1=50}}}
    offset=c.FramesOffset();eq(offset.X,12);eq(offset.Y,30)
    GladdyFrame,GladdyXZ,Gladius,Gladius2DB=nil,nil,nil,nil
    GladdyButtonFrame1,GladdyButtonFrame3,GladdyButtonFrame4=nil,nil,nil
    GladiusButtonFramearena1,GladiusButtonFramearena3,GladiusButtonFramearena4=nil,nil,nil
end)
test('FrameSort GladiusEx spacing tolerates missing frame geometry',function()
    local a=providerFixture()
    local bottom,top=nil,50
    a.WoW.Frame.ExtractUnitFrames=function() return {{rank=1,GetBottom=function() return bottom end},{rank=2,GetTop=function() return top end}} end
    GladiusExArenaFrame={}
    local c=a.Providers.GladiusEx:Containers()[1]
    eq(c.Spacing().Vertical,0)
    bottom=65;eq(c.Spacing().Vertical,15)
    GladiusExArenaFrame=nil
end)

-- Test actual provider dispatch closures without introducing game-wide stubs.
local function providerUpvalue(fn, name)
    for i=1,100 do
        local n,v=debug.getupvalue(fn,i)
        if not n then break end
        if n==name then return v end
    end
    error("Missing provider upvalue: "..name)
end
test('FrameSort provider sort callbacks reject invalid values, deduplicate and isolate errors',function()
    local a=providerFixture()
    local failures,invalid=0,0
    a.Logging.Log.Error=function() failures=failures+1 end
    a.Logging.Log.Bug=function() invalid=invalid+1 end
    for _,name in ipairs({"ElvUI","Cell","Grid2","Suf","BattleGroundEnemies"}) do
        load("FrameSort/Providers/"..name..".lua","FrameSort",a)
    end
    for _,p in ipairs(a.Providers.All) do
        local calls=0
        local good=function(owner,reason) eq(owner,p);eq(reason,"test");calls=calls+1 end
        p:RegisterRequestSortCallback("invalid")
        p:RegisterRequestSortCallback(function() error("injected provider error") end)
        p:RegisterRequestSortCallback(good);p:RegisterRequestSortCallback(good)
        providerUpvalue(p.ProcessEvent,"RequestSort")("test")
        eq(calls,1)
    end
    eq(failures,9);eq(invalid,9)
end)
test('FrameSort ElvUI LoadUnits does not duplicate hooks or notify stale frames',function()
    local a=providerFixture()
    local errors=0
    a.Logging.Log.Error=function() errors=errors+1 end
    a.Logging.Log.Debug=function() end
    local plugin={SecureHook=function(self,owner,method,fn) self.loaded=fn end}
    a.WoW.ExternalLibrary=function() return {RegisterPlugin=function() end} end
    local E={db={FrameSort={Enabled=true}},GetModule=function() return {} end,
        NewModule=function() return plugin end,RegisterModule=function() end}
    local oldElv,oldParty,oldArena=ElvUI,ElvUF_PartyGroup1,ElvUF_Arena1
    ElvUI={E,{}, {}, {}, {}}
    local function frame(parent)
        return {hooks={},GetParent=function() return parent end,HookScript=function(self,event,fn)
            local list=self.hooks[event] or {};self.hooks[event]=list;list[#list+1]=fn
        end}
    end
    local parent=frame()
    ElvUF_PartyGroup1=frame(parent);ElvUF_Arena1=frame()
    load("FrameSort/Providers/ElvUI.lua","FrameSort",a)
    local p=a.Providers.ElvUI
    local updates,sorts=0,0
    local update=function(owner) eq(owner,p);updates=updates+1 end
    p:RegisterContainersChangedCallback(true)
    p:RegisterContainersChangedCallback(function() error("injected container error") end)
    p:RegisterContainersChangedCallback(update);p:RegisterContainersChangedCallback(update)
    p:RegisterRequestSortCallback(function() sorts=sorts+1 end)
    p:Init();plugin.Initialize();plugin.loaded();plugin.loaded()
    eq(updates,2);eq(errors,2)
    eq(#ElvUF_PartyGroup1.hooks.OnEvent,1);eq(#parent.hooks.OnShow,1);eq(#ElvUF_Arena1.hooks.OnEvent,1)
    local stale=ElvUF_PartyGroup1
    ElvUF_PartyGroup1=frame(parent);plugin.loaded()
    stale.hooks.OnEvent[1](stale,"GROUP_ROSTER_UPDATE");eq(sorts,0)
    ElvUF_PartyGroup1.hooks.OnEvent[1](ElvUF_PartyGroup1,"GROUP_ROSTER_UPDATE");eq(sorts,1)
    parent.hooks.OnShow[1](parent);eq(sorts,2);eq(#parent.hooks.OnShow,1)
    E.Options={args={}};plugin.InsertOptions()
    local toggle=E.Options.args.FrameSort.args.Enabled
    toggle.set(nil,false);eq(sorts,3);eq(p:Enabled(),false);eq(p:RestoreWhenDisabled(),true)
    toggle.set(nil,false);eq(sorts,3)
    ElvUF_PartyGroup1.hooks.OnEvent[1](ElvUF_PartyGroup1,"GROUP_ROSTER_UPDATE");eq(sorts,3)
    toggle.set(nil,true);eq(sorts,4);eq(p:Enabled(),true);eq(p:RestoreWhenDisabled(),false)
    ElvUI,ElvUF_PartyGroup1,ElvUF_Arena1=oldElv,oldParty,oldArena
end)


test('FrameSort Grid2 SUF and Cell attach existing and replacement headers only once',function()
    local a=providerFixture()
    local events=a.WoW.Events
    events.GROUP_ROSTER_UPDATE="roster";events.PLAYER_ENTERING_WORLD="world"
    events.PLAYER_ROLES_ASSIGNED="roles";events.PLAYER_SPECIALIZATION_CHANGED="spec"
    events.UNIT_PET="pet";events.ARENA_PREP_OPPONENT_SPECIALIZATIONS="prep"
    local function frame()
        return {hooks={},HookScript=function(self,event,fn) self.hooks[#self.hooks+1]=fn end}
    end
    local saves={}
    local function save(key) saves[#saves+1]={key,_G[key]} end
    for _,key in ipairs({"Grid2LayoutHeader1","Grid2Layout","SUFHeaderparty","SUFHeaderarena","ShadowUF","CellPartyFrameHeader"}) do save(key);_G[key]=nil end
    local lifecycle={}
    a.WoW.Api.hooksecurefunc=function(owner,method,fn)
        lifecycle[owner]=lifecycle[owner] or {}
        table.insert(lifecycle[owner],fn)
    end
    Grid2Layout={LoadLayout=function() end};ShadowUF={OnInitialize=function() end}
    for _,cfg in ipairs({{"Grid2","Grid2LayoutHeader1",Grid2Layout},{"Suf","SUFHeaderparty",ShadowUF},{"Cell","CellPartyFrameHeader"}}) do
        local name,key,owner=unpack(cfg)
        load("FrameSort/Providers/"..name..".lua","FrameSort",a)
        local p=a.Providers[name]
        local calls=0;p:RegisterRequestSortCallback(function() calls=calls+1 end)
        local original=frame();_G[key]=original
        p:Init();p:Init();eq(#original.hooks,1)
        if owner then eq(#lifecycle[owner],1);lifecycle[owner][1]();eq(#original.hooks,1) end
        p:ProcessEvent("roster");eq(calls,0)
        original.hooks[1](original,"roster");eq(calls,1)
        _G[key]=nil;p:ProcessEvent("roster");eq(calls,2)
        local replacement=frame();_G[key]=replacement
        p:ProcessEvent("roster");eq(calls,3);eq(#replacement.hooks,1)
        original.hooks[1](original,"roster");eq(calls,3)
        replacement.hooks[1](replacement,"roster");eq(calls,4)
        p:ProcessEvent("roster");eq(calls,4);eq(#replacement.hooks,1)
        if owner then
            local nextHeader=frame();_G[key]=nextHeader
            lifecycle[owner][1]();eq(calls,5);eq(#nextHeader.hooks,1)
            lifecycle[owner][1]();eq(calls,5);eq(#nextHeader.hooks,1)
        end
    end
    local p=a.Providers.Suf
    local calls=0;p:RegisterRequestSortCallback(function() calls=calls+1 end)
    p:ProcessEvent("opponent");eq(calls,1)
    SUFHeaderarena=frame();p:ProcessEvent("opponent");eq(calls,2);eq(#SUFHeaderarena.hooks,1)
    p:ProcessEvent("opponent");eq(calls,2)
    for _,entry in ipairs(saves) do _G[entry[1]]=entry[2] end
end)
test('FrameSort header providers preserve event fallback when HookScript fails',function()
    local a=providerFixture()
    a.WoW.Events.GROUP_ROSTER_UPDATE="roster"
    local saved=CellPartyFrameHeader
    CellPartyFrameHeader={HookScript=function() error("incompatible header") end}
    local failures,calls=0,0
    a.Logging.Log.Error=function() failures=failures+1 end
    load("FrameSort/Providers/Cell.lua","FrameSort",a)
    local p=a.Providers.Cell
    p:RegisterRequestSortCallback(function() calls=calls+1 end)
    p:Init();p:ProcessEvent("roster")
    eq(failures,2);eq(calls,1)
    CellPartyFrameHeader=saved
end)


-- Model hooksecurefunc's post-hook wrapper and method replacement, not secure execution.
local function arenaHookFixture()
    local a=providerFixture()
    local ev=a.WoW.Events
    ev.PLAYER_ENTERING_WORLD="world";ev.GROUP_ROSTER_UPDATE="roster"
    ev.ARENA_PREP_OPPONENT_SPECIALIZATIONS="prep"
    local f={a=a,installs=0,fail=false,errors=0}
    a.Logging.Log.Error=function() f.errors=f.errors+1 end
    a.WoW.Api.hooksecurefunc=function(owner,method,callback)
        if f.fail then error("hook unavailable") end
        f.installs=f.installs+1
        local original=owner[method]
        owner[method]=function(...) original(...);callback(...) end
    end
    return f
end

test('FrameSort arena method hooks recover after owner or method replacement',function()
    local f=arenaHookFixture()
    local a=f.a
    local oldG,oldX=Gladius,GladiusEx
    local currentGladdy
    a.WoW.ExternalLibrary=function(name) eq(name,"Gladdy");return currentGladdy end
    local noop=function() end
    local setters={
        {"Gladius","UpdateUnit",function(v) Gladius=v end},
        {"GladiusEx","UpdateFrames",function(v) GladiusEx=v end},
        {"Gladdy","UpdateFrame",function(v) currentGladdy=v end},
    }
    for _,cfg in ipairs(setters) do
        local name,method,set=unpack(cfg)
        local p=a.Providers[name]
        local calls=0
        p:RegisterRequestSortCallback(function() calls=calls+1 end)
        set(nil);p:Init();p:ProcessEvent("opponent");eq(calls,1)
        local owner={[method]=noop};set(owner)
        local before=f.installs
        p:ProcessEvent("opponent");eq(calls,2);eq(f.installs,before+1)
        p:Init();p:ProcessEvent("opponent");eq(calls,2);eq(f.installs,before+1)
        owner[method]();eq(calls,3)
        local stale=owner[method];owner[method]=noop
        p:ProcessEvent("opponent");eq(calls,4);eq(f.installs,before+2)
        stale();eq(calls,4);owner[method]();eq(calls,5)
        local second={[method]=noop};set(second);f.fail=true
        p:ProcessEvent("opponent");eq(calls,6)
        owner[method]();eq(calls,6)
        f.fail=false;p:ProcessEvent("opponent");eq(calls,7)
        second[method]();eq(calls,8)
        p:ProcessEvent("opponent");eq(calls,8);eq(f.installs,before+3)
    end
    eq(f.errors,3)
    Gladius,GladiusEx=oldG,oldX
end)

test('FrameSort BGE tracks arena and roster hooks independently',function()
    local f=arenaHookFixture()
    local a=f.a
    local old=BattleGroundEnemies
    local visible={IsVisible=function() return true end}
    local noop=function() end
    BattleGroundEnemies={Enemies=visible,Allies=visible,UpdateArenaPlayers=noop}
    load("FrameSort/Providers/BattleGroundEnemies.lua","FrameSort",a)
    local p=a.Providers.BattleGroundEnemies
    local calls=0;p:RegisterRequestSortCallback(function() calls=calls+1 end)
    p:Init();p:Init();eq(f.installs,1)
    p:ProcessEvent("opponent");eq(calls,0)
    p:ProcessEvent("roster");eq(calls,1)
    BattleGroundEnemies.UpdateArenaPlayers();eq(calls,2)
    BattleGroundEnemies.GROUP_ROSTER_UPDATE=noop
    p:ProcessEvent("roster");eq(calls,3);eq(f.installs,2)
    p:ProcessEvent("roster");eq(calls,3)
    BattleGroundEnemies.GROUP_ROSTER_UPDATE();eq(calls,4)
    local stale=BattleGroundEnemies
    BattleGroundEnemies={Enemies=visible,Allies=visible,UpdateArenaPlayers=noop,GROUP_ROSTER_UPDATE=noop}
    p:ProcessEvent("world");eq(calls,5);eq(f.installs,4)
    stale.UpdateArenaPlayers();stale.GROUP_ROSTER_UPDATE();eq(calls,5)
    BattleGroundEnemies.UpdateArenaPlayers();BattleGroundEnemies.GROUP_ROSTER_UPDATE();eq(calls,7)
    BattleGroundEnemies=old
end)


test('FrameSort Legion driver shim requires real StateDriver and only maps state attributes',function()
    local a={WoW={Api={CreateFrame=function() return {} end}}}
    load("FrameSort/WoW/Shims.lua","FrameSort",a)
    eq(a.WoW.Api.RegisterAttributeDriver,nil);eq(a.WoW.Api.UnregisterAttributeDriver,nil)
    local frame={}
    local registered,removed=0,0
    local api={CreateFrame=function() return {} end,
        RegisterStateDriver=function(f,state,condition)
            eq(f,frame);eq(state,"framesort-state-run");eq(condition,"[combat] combat; peace");registered=registered+1
        end,
        UnregisterStateDriver=function(f,state) eq(f,frame);eq(state,"framesort-state-run");removed=removed+1 end}
    load("FrameSort/WoW/Shims.lua","FrameSort",{WoW={Api=api}})
    api.RegisterAttributeDriver(frame,"state-framesort-state-run","[combat] combat; peace")
    api.UnregisterAttributeDriver(frame,"state-framesort-state-run")
    eq(registered,1);eq(removed,1)
    eq(pcall(api.RegisterAttributeDriver,frame,"not-state-run","x"),false)
    eq(pcall(api.UnregisterAttributeDriver,frame,"state-"),false)
    eq(registered,1);eq(removed,1)
end)

test('FrameSort Legion capabilities detect actual callable APIs',function()
    local api={GetArenaOpponentSpec=true,GetSpecializationInfoByID=function() end,GetNumArenaOpponents=function() end}
    local a={WoW={Api=api}}
    load("FrameSort/WoW/Capabilities.lua","FrameSort",a)
    local c=a.WoW.Capabilities
    eq(c.HasEnemySpecSupport(),false);eq(c.HasSpecializations(),false);eq(c.CanGetArenaNameplates(),false)
    api.GetArenaOpponentSpec=function() end
    api.GetSpecialization=function() end;api.GetSpecializationInfo=function() end
    eq(c.HasEnemySpecSupport(),true);eq(c.HasSpecializations(),true)
    api.GetNumArenaOpponents=nil;api.GetNumArenaOpponentSpecs=true
    eq(c.HasEnemySpecSupport(),false)
    api.GetNumArenaOpponentSpecs=function() end;eq(c.HasEnemySpecSupport(),true)
    api.GetBuildInfo=function() return "7.3.5","26972","",70300 end
    api.C_NamePlate={GetNamePlateForUnit=function() end}
    eq(c.CanGetArenaNameplates(),true)
end)

test('FrameSort Legion arena and group counts reject malformed API samples',function()
    local specCount,enemyCount,groupCount=3,4,3
    local api={IsInInstance=function() return true,"arena" end,
        GetNumArenaOpponentSpecs=function() return specCount end,GetNumArenaOpponents=function() return enemyCount end,
        GetNumGroupMembers=function() return groupCount end,issecretvalue=function() return false end}
    local a={WoW={Api=api,Capabilities={HasSpecializations=function() return true end,HasEnemySpecSupport=function() return true end}},Logging={Log={Error=function() end}}}
    load("FrameSort/WoW/WowEx.lua","FrameSort",a)
    local w=a.WoW.WowEx
    eq(w.ArenaOpponentsCount(),3)
    for _,bad in ipairs({0,-1,2.5,6,math.huge,0/0,"3"}) do
        specCount=bad;eq(w.ArenaOpponentsCount(),3)
    end
    specCount=0;groupCount=0;enemyCount=6;eq(w.ArenaOpponentsCount(),5)
    enemyCount=2.5;eq(w.ArenaOpponentsCount(),0)
    for _,bad in ipairs({-1,1.5,41,math.huge,0/0,"3"}) do
        groupCount=bad;eq(w.GroupMembersCount(),0)
    end
    api.GetNumGroupMembers=nil;api.GetNumRaidMembers=function() return 0 end
    api.GetNumPartyMembers=function() return 2 end
    eq(w.GroupMembersCount(),3)
    api.GetNumPartyMembers=function() return 0 end;eq(w.GroupMembersCount(),0)
    w.MockInstance(false,"none");eq(w.ArenaOpponentsCount(),0)
end)

test('FrameSort safe unit metadata rejects invalid specs roles and GUIDs',function()
    local spec,role,guid=256,"HEALER","Player-1"
    local api={GetArenaOpponentSpec=function() return spec end,GetInspectSpecialization=function() return spec end,
        UnitGroupRolesAssigned=function() return role end,UnitGUID=function() return guid end,
        issecretvalue=function() return false end}
    local a={WoW={Api=api,Capabilities={}},Logging={Log={Error=function() end}}}
    load("FrameSort/WoW/WowEx.lua","FrameSort",a)
    local w=a.WoW.WowEx
    eq(w.GetArenaOpponentSpecSafe(1),256);eq(w.GetInspectSpecializationSafe("party1"),256)
    for _,bad in ipairs({0,-1,2.5,math.huge,0/0,"256",true}) do
        spec=bad;eq(w.GetArenaOpponentSpecSafe(1),nil);eq(w.GetInspectSpecializationSafe("party1"),nil)
    end
    spec=256;eq(w.GetArenaOpponentSpecSafe(0),nil);eq(w.GetArenaOpponentSpecSafe(6),nil)
    eq(w.UnitGroupRolesAssignedSafe("party1"),"HEALER")
    role="UNKNOWN";eq(w.UnitGroupRolesAssignedSafe("party1"),nil)
    role="NONE";eq(w.UnitGroupRolesAssignedSafe("party1"),"NONE")
    eq(w.UnitGUIDSafe("party1"),"Player-1")
    guid="";eq(w.UnitGUIDSafe("party1"),nil);guid=17;eq(w.UnitGUIDSafe("party1"),nil)
    api.UnitGUID=function() error("invalid unit") end;eq(w.UnitGUIDSafe("party1"),nil)
end)


local function frameUnitFixture()
    local api={MAX_PARTY_MEMBERS=4,MAX_RAID_MEMBERS=40,
        UnitIsUnit=function(unit,other) return unit==other end,
        UnitIsFriend=function() return true end,UnitIsEnemy=function() return false end,
        issecretvalue=function() return false end}
    local a={WoW={Api=api,WowEx={},Capabilities={}},Collections={},
        Logging={Log={Error=function() end,Warning=function() end,Bug=function() end}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/WoW/Unit.lua","FrameSort",a)
    load("FrameSort/WoW/Frame.lua","FrameSort",a)
    return a.WoW.Frame,a.WoW.Unit
end

test('FrameSort resolves valid secure unit attributes and invalidates frame cache after reassignment',function()
    local f=frameUnitFixture()
    local attr="party1pet"
    local reads=0
    local frame={unit=true,GetAttribute=function(_,key) eq(key,"unit");reads=reads+1;return attr end}
    eq(f:GetFrameUnit(frame),"partypet1")
    frame.unit="";eq(f:GetFrameUnit(frame),"partypet1")
    frame.unit="raid2";eq(f:GetFrameUnit(frame),"raid2")
    frame.unit=nil;reads=0
    f:BeginPass()
    eq(f:GetFrameUnit(frame),"partypet1")
    attr="arena2";eq(f:GetFrameUnit(frame),"partypet1");eq(reads,1)
    f:InvalidatePass();eq(f:GetFrameUnit(frame),"arena2");eq(reads,2)
    attr=nil;f:InvalidatePass();eq(f:GetFrameUnit(frame),nil)
    attr="arena3";eq(f:GetFrameUnit(frame),nil)
    f:EndPass();eq(f:GetFrameUnit(frame),"arena3")
    eq(f:GetFrameUnit({GetName=function() return "CompactArenaFramePet2" end}),"arenapet2")
    eq(f:GetFrameUnit({GetName=function() return 123 end}),nil)
end)

test('FrameSort excludes invalid geometry and inaccessible frames without reading their attributes',function()
    local f=frameUnitFixture()
    local function frame(name,top,left)
        return {unit="party1",GetName=function() return name end,
            GetTop=function() return top end,GetLeft=function() return left end,IsVisible=function() return true end}
    end
    local valid=frame("Member1",0,-10)
    local invalid=frame("Member2",math.huge,2)
    local nan=frame("Member3",2,0/0)
    local wrong=frame("Member4","50",2)
    local forbidden={IsForbidden=function() return true end,GetAttribute=function() error("forbidden attribute read") end}
    local inaccessible={IsForbidden=function() error("inaccessible frame") end}
    local c={IsVisible=function() return true end,GetChildren=function() return valid,invalid,nan,wrong,forbidden,inaccessible end}
    local frames=f:ExtractUnitFrames(c)
    eq(#frames,1);eq(frames[1],valid)
    eq(f:GetFrameUnit(forbidden),nil);eq(f:GetFrameUnit(inaccessible),nil)
    local hidden={IsForbidden=function() return true end,GetChildren=function() error("forbidden children read") end}
    eq(#f:ExtractUnitFrames(hidden,false,false),0)
    local group=frame("CompactRaidGroup1",10,0)
    local invalidGroup=frame("CompactRaidGroup2",0/0,0)
    c.GetChildren=function() return group,invalidGroup end
    c.IsVisible=function() return false end
    eq(#f:ExtractGroups(c,true),0)
    local groups=f:ExtractGroups(c,false);eq(#groups,1);eq(groups[1],group)
end)

test('FrameSort pet and target owner helpers only transform matching unit tokens',function()
    local _,u=frameUnitFixture()
    eq(u:PetOwner("party2pet"),"party2");eq(u:PetOwner("RAIDPET4"),"raid4")
    eq(u:PetOwner("arenapet3"),"arena3");eq(u:PetOwner("playerpet"),"player")
    eq(u:PetOwner("peterson"),"peterson");eq(u:PetOwner("pet"),"player")
    eq(u:PetFor("PARTY2",false),"partypet2")
    eq(u:PetFor("arena3pet",true),"arenapet3")
    eq(u:PetFor(12,false),"none")
    eq(u:TargetOwner("raid4targettarget"),"raid4")
    eq(u:TargetOwner("target"),"target");eq(u:TargetOwner("targetdummy"),"targetdummy")
    eq(u:IsPet(true),false);eq(u:IsRaidTarget({}),false)
    eq(u:IsPlayer(12),false);eq(u:IsFriendlyUnit({}),false);eq(u:IsEnemyUnit(""),false)
end)


test('FrameSort API resolves callable Legion globals when modern namespaces are incomplete',function()
    local keys={"C_SpecializationInfo","C_AddOns","GetSpecialization","GetSpecializationInfo","GetAddOnMetadata"}
    local saved={}
    for _,key in ipairs(keys) do saved[key]=_G[key] end
    local oldSpec=function() return 2 end
    local newInfo=function() return 256 end
    GetSpecialization=oldSpec;GetSpecializationInfo=function() return 63 end
    GetAddOnMetadata=function() return "legacy" end
    C_SpecializationInfo={GetSpecialization=true,GetSpecializationInfo=newInfo}
    C_AddOns={GetAddOnMetadata="invalid"}
    local a={WoW={}}
    load("FrameSort/WoW/WoW.lua","FrameSort",a)
    eq(a.WoW.Api.GetSpecialization,oldSpec)
    eq(a.WoW.Api.GetSpecializationInfo,newInfo)
    eq(a.WoW.Api.GetAddOnMetadata(),"legacy")
    for _,key in ipairs(keys) do _G[key]=saved[key] end
end)

test('FrameSort Inspector requires callable inspection functions',function()
    local M={}
    local wow={CanInspect=function() end,NotifyInspect=function() end,ClearInspectPlayer=function() end,GetInspectSpecialization=function() end}
    local capabilities={HasSpecializations=function() return true end}
    slice("FrameSort/Modules/Inspector.lua","function M:CanRun()","function M:IsNeeded()","local M, wow, capabilities = ...",M,wow,capabilities)
    eq(M:CanRun(),true)
    wow.CanInspect=false;eq(M:CanRun(),false)
    wow.CanInspect=function() end;wow.NotifyInspect="invalid";eq(M:CanRun(),false)
    wow.NotifyInspect=function() end;capabilities.HasSpecializations=function() return false end;eq(M:CanRun(),false)
end)

test('FrameSort event dispatcher preserves registration and world-entry cache ordering',function()
    local order,registered={},{}
    local created,missing,errors=0,0,0
    local arena=false
    local frame={RegisterEvent=function(_,event)
        if event=="START_TIMER" then error("unsupported event") end
        registered[event]=true
    end,SetScript=function(self,event,fn) eq(event,"OnEvent");self.handler=fn end}
    local function step(name)
        return {ProcessEvent=function() order[#order+1]=name end}
    end
    local a={WoW={Api={CreateFrame=function() created=created+1;return frame end},
        WowEx={IsInstanceArena=function() return arena end},
        Capabilities={HasSpecializations=function() return true end,HasEnemySpecSupport=function() return true end,HasPvPMatchState=function() return false end}},
        Modules={Sorting={SortedUnits=step("cache")},Inspector=step("inspector"),AutoLeader=step("leader"),HidePlayer=step("hide")},
        Providers={},Scheduling={Scheduler=step("scheduler")},
        Logging={Log={IsEnabled=function() return true end,Debug=function() end,
            ErrorOnce=function() missing=missing+1 end,Error=function() errors=errors+1 end}}}
    a.Modules.Inspector.CanRun=function() return true end
    a.Modules.ProcessEvent=step("runner").ProcessEvent
    local bad={Name=function() error("bad name") end,ProcessEvent=function() error("bad provider") end}
    local good=step("provider")
    a.Providers.EnabledNotSelfManaged=function() return {bad,good} end
    load("FrameSort/WoW/Events.lua","FrameSort",a)
    load("FrameSort/Modules/EventDispatcher.lua","FrameSort",a)
    local m=a.Modules.EventDispatcher
    m:Init();m:Init()
    eq(created,1);eq(missing,1)
    eq(registered.PLAYER_ENTERING_WORLD,true);eq(registered.START_TIMER,nil)
    eq(registered.PLAYER_REGEN_ENABLED,true);eq(registered.INSPECT_READY,true)
    eq(registered.ARENA_PREP_OPPONENT_SPECIALIZATIONS,true)
    frame.handler(frame,"PLAYER_ENTERING_WORLD",nil,"arg",nil)
    eq(table.concat(order,","),"cache,scheduler,provider,inspector,leader,hide,runner");eq(errors,1)
    order={};frame.handler(frame,"GROUP_ROSTER_UPDATE")
    eq(table.concat(order,","),"scheduler,cache,provider,inspector,leader,hide,runner");eq(errors,2)
    order={};frame.handler(frame,"ARENA_OPPONENT_UPDATE","arena1")
    eq(table.concat(order,","),"scheduler,cache,inspector,leader,hide,runner");eq(errors,2)
    arena=true;order={};frame.handler(frame,"ARENA_OPPONENT_UPDATE","arena1")
    eq(table.concat(order,","),"scheduler,cache,provider,inspector,leader,hide,runner");eq(errors,3)
end)


test('FrameSort health checks isolate broken providers and detect SortGroup without Blizzard frames',function()
    local bad={Name=function() return "Broken" end,Containers=function() error("broken provider") end}
    local goodFrame={IsVisible=function() return true end}
    local good={Name=function() return "Working" end,Containers=function()
        return {{Frame={},Frames=function() return {goodFrame} end}}
    end}
    local blizzard={Name=function() return "Blizzard" end,Enabled=function() return false end}
    local active=true
    local providers={All={blizzard,bad,good},Blizzard=blizzard}
    function providers:EnabledNotSelfManaged() return {bad,good} end
    function providers:EnabledSelfManaged() return {} end
    function providers:Enabled() return {bad,good} end
    local failures=0
    local a={WoW={Api={IsInGroup=function() return true end},
        Capabilities={HasEditMode=function() return false end},
        WowEx={IsAddOnEnabled=function() return false end},
        Frame={IsForbidden=function() return false end},
        SortGroupActive=function() return active end},
        Collections={},Providers=providers,Configuration={SortingMethod={Traditional=1,Secure=2}},
        Language={},Locale={Current=setmetatable({},{__index=function(_,key) return key end})},
        Logging={Log={ErrorOnce=function() failures=failures+1 end}},Health={},
        DB={Options={Sorting={Method=2,World={Enabled=false},Raid={Enabled=false},EnemyArena={Enabled=false}},Spacing={}}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/Language/LuaEx.lua","FrameSort",a)
    load("FrameSort/Health/HealthCheck.lua","FrameSort",a)
    local healthy,results=a.Health.HealthCheck:IsHealthy()
    eq(results[1].Passed,true);eq(results[6].Passed,false);eq(healthy,false);eq(failures,1)
    active=false;healthy,results=a.Health.HealthCheck:IsHealthy()
    eq(results[6].Passed,true);eq(healthy,true)
    local o=a.DB.Options
    o.Sorting.Method=1
    o.Spacing.Party={Vertical=8,Horizontal=0}
    o.Sorting.Arena={Twos={Enabled=true},Default={Enabled=false}}
    _,results=a.Health.HealthCheck:IsHealthy();eq(results[4].Passed,false)
    o.Sorting.Arena.Twos.Enabled=false
    o.Sorting.Dungeon={Enabled=true}
    _,results=a.Health.HealthCheck:IsHealthy();eq(results[4].Passed,false)
    o.Sorting.Dungeon.Enabled=false
    _,results=a.Health.HealthCheck:IsHealthy();eq(results[4].Passed,true)
    o.Sorting.World.Enabled=true
    o.Spacing.Party.Vertical=0
    o.Spacing.Raid={Vertical=0,Horizontal=8}
    _,results=a.Health.HealthCheck:IsHealthy();eq(results[4].Passed,false)
    o.Sorting.Method=2
    _,results=a.Health.HealthCheck:IsHealthy();eq(results[4].Passed,true)
end)

test('FrameSort log recovers malformed saved buffers and deduplicates callbacks',function()
    local defaults={Buffer={},Head=1,Size=0,Max=3}
    local a={WoW={Api={GetTimePreciseSec=function() return 10 end,
        CopyTable=function() return {Buffer={},Head=1,Size=0,Max=3} end},Events={}},
        Locale={Current={}},Logging={},Configuration={DbDefaults={Log=defaults}},
        DB={Options={Logging={Enabled=true}},Log={Buffer="invalid",Head=0/0,Size=math.huge,Max=3}}}
    load("FrameSort/Logging/Log.lua","FrameSort",a)
    local l=a.Logging.Log
    local count=0;local callback=function() count=count+1 end
    l:AddLogCallback("invalid");l:AddLogCallback(callback);l:AddLogCallback(callback)
    l:Debug("one");l:Debug("two");l:Debug("three");l:Debug("four")
    eq(count,4);eq(a.DB.Log.Size,3)
    local messages={}
    l:IterateLog(function(entry) messages[#messages+1]=entry.Message end)
    eq(table.concat(messages,","),"two,three,four")
    a.DB.Log.Buffer[2]={Message="bad",Level=1,Timestamp=math.huge}
    messages={};l:IterateLog(function(entry) messages[#messages+1]=entry.Message end)
    eq(table.concat(messages,","),"three,four")
    a.DB.Log="broken";l:Debug("recovered")
    eq(a.DB.Log.Size,1)
    a.DB.Log.Head=0/0;l:IterateLog(function() error("invalid log read") end)
    a.DB.Options.Logging.Enabled=false;a.DB.Log="broken";l:ClearBufferIfDisabled()
    eq(a.DB.Log.Size,0);eq(type(a.DB.Log.Buffer),"table")
end)

test('FrameSort Runner coalesces requests and disarms OnUpdate without losing reentrant work',function()
    local function noop() end
    local writes,creates,runs=0,0,0
    local frame={SetScript=function(self,script,fn) eq(script,"OnUpdate");writes=writes+1;self.update=fn end}
    local provider={Name=function() return "provider" end,RegisterRequestSortCallback=function(self,fn) self.request=fn end}
    local modules={Sorting={SortedUnits={Init=noop},Init=noop},AutoLeader={Init=noop},
        HidePlayer={Init=noop},Targeting={Init=noop},Macro={Init=noop},Nameplates={Init=noop},
        Inspector={Init=noop,RegisterCallback=noop}}
    local a={Providers={All={provider}},Scheduling={Scheduler={}},Modules=modules,Collections={},
        WoW={Api={CreateFrame=function() creates=creates+1;return frame end},Events={PLAYER_REGEN_DISABLED="combat",PLAYER_REGEN_ENABLED="peace",PLAYER_ENTERING_WORLD="world"},
            Unit={},Frame={},SortGroupActive=function() return false end},
        Logging={Log={Debug=noop,Error=function(_,msg) error(msg) end}}}
    modules.Sorting.Comparer={}
    load("FrameSort/Modules/Runner.lua","FrameSort",a)
    modules:Init();modules:Init();eq(creates,1)
    modules.Run=function(self,providers)
        runs=runs+1
        if runs==1 then eq(#providers,1);provider.request(provider,"reentrant") end
    end
    for i=1,20 do provider.request(provider,"event") end
    eq(writes,1);frame.update();eq(runs,1);eq(writes,3)
    frame.update();eq(runs,2);eq(frame.update,nil);eq(writes,4)
    provider.request(provider,"combat");modules:ProcessEvent("combat")
    eq(runs,3);eq(frame.update,nil);eq(writes,6)
end)


test('FrameSort Enumerable preserves false values and stable array exhaustion',function()
    local a={Collections={}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    local e=a.Collections.Enumerable
    local seq=e:From({false,true,false}):ToTable()
    eq(#seq,3);eq(seq[1],false);eq(seq[2],true);eq(seq[3],false)
    local item,index=e:From({false,true}):First();eq(item,false);eq(index,1)
    item,index=e:From({true,false}):Last();eq(item,false);eq(index,2)
    item,index=e:From({true,false,true,false}):Nth(2,function(v) return v==false end)
    eq(item,false);eq(index,4)
    eq(e:From({false,true}):All(function(v) return v end),false)
    eq(e:From({false}):Any(),true)
    eq(e:From({false,true}):IndexOf(false),1)
    local filtered=e:From({false,true,false}):Where(function(v) return v end):ToTable()
    eq(#filtered,1);eq(filtered[1],true)
    local combined=e:From({false}):Concat({true,false}):Distinct():ToTable()
    eq(#combined,2);eq(combined[1],false);eq(combined[2],true)
    local source=e:From({1});eq(source.Next(),1);eq(source.Next(),nil);eq(source.Next(),nil)
    eq(#e:From({1,2,3}):Take(-1):ToTable(),0)
    eq(#e:From({1,2,3}):Take(1.5):ToTable(),1)
end)

test('FrameSort Enumerable aggregates without materializing intermediate arrays',function()
    local a={Collections={}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    local e=a.Collections.Enumerable
    local function source()
        local s=e:From({3,1,3,2})
        s.ToTable=function() error("unexpected allocation") end
        return s
    end
    eq(source():Min(),1);eq(source():Max(),3);eq(source():Sum(),9)
    eq(source():Min(function(v) return -v end),3)
    eq(source():Max(function(v) return -v end),1)
    eq(source():Sum(function(v) return v*2 end),18)
    eq(e:New():Min(),nil);eq(e:New():Max(),nil);eq(e:New():Sum(),0)
    local dict=source():ToDictionary(function(v) return v end,function(v,i,previous) return (previous or 0)+i end)
    eq(dict[3],4);eq(dict[1],2);eq(dict[2],4)
end)

test('FrameSort LuaEx and Math handle malformed inputs without corrupting geometry',function()
    local errors=0
    local a={Language={},Numerics={},Logging={Log={Error=function() errors=errors+1 end}}}
    load("FrameSort/Language/LuaEx.lua","FrameSort",a)
    load("FrameSort/Numerics/Math.lua","FrameSort",a)
    local l,m=a.Language.LuaEx,a.Numerics.Math
    eq(l:SafeGet({a={b=false}},{"a","b"}),false)
    eq(l:SafeGet({a=17},{"a","b"}),nil)
    eq(l:SafeGet({a=false},{"a","b"}),nil)
    eq(l:SafeGet({a=1},"a"),nil)
    eq(m:Round(1.234,2),1.23);eq(m:Round(-1.5),-1)
    eq(m:Round(15,-1),20)
    eq(m:Round(0/0),0);eq(m:Round(math.huge),0);eq(m:Round("123"),0)
    eq(m:Round(1.234,math.huge),1.234)
    eq(m:Round(1e308,308),1e308)
    eq(errors,4)
end)


local function configurationFixture()
    local function copy(value)
        assert(type(value)=="table")
        local result={}
        for k,v in pairs(value) do result[k]=type(v)=="table" and copy(v) or v end
        return result
    end
    local function noop() end
    local a={WoW={Api={CopyTable=copy},Capabilities={}},Configuration={},Collections={},
        Modules={Inspector={}},Logging={Log={Debug=noop,Warning=noop,Error=noop,Bug=noop}}}
    for _,file in ipairs({"Collections/Enumerable","Configuration/SortMode","Configuration/SortingMethod","Configuration/Spec","Configuration/Defaults","Configuration/Upgrader"}) do
        load("FrameSort/"..file..".lua","FrameSort",a)
    end
    return a,copy(a.Configuration.DbDefaults)
end

test('FrameSort current options repair only malformed settings and retain custom priority',function()
    local a,db=configurationFixture()
    local o=db.Options
    o.Sorting.Method="Invalid";o.Sorting.World.GroupSortMode="Invalid"
    o.Sorting.World.PlayerSortMode="Bottom";o.Sorting.World.Enabled=false
    o.Sorting.Arena.Twos.Reverse=true;o.Sorting.Miscellaneous.PlayerRoleSort="Hidden"
    o.Sorting.Ordering={Tanks=4,Healers=1,Casters=4,Hunters=2,Melee=0/0,Unknown=3}
    o.Sorting.SpecPriority.Healers={[1]=270,[3]=65,[4]=270,[6]=99999,[8]=71,[10]=105,extra=264}
    o.Spacing.Party.Horizontal=150;o.Spacing.Party.Vertical=math.huge
    o.Nameplates.EnemyFormat="Custom";o.Locale="ruRU"
    eq(a.Configuration.Upgrader:UpgradeDb(db),true)
    eq(o.Sorting.Method,"Secure");eq(o.Sorting.World.GroupSortMode,"Group")
    eq(o.Sorting.World.PlayerSortMode,"Bottom");eq(o.Sorting.World.Enabled,false)
    eq(o.Sorting.Arena.Twos.Reverse,true);eq(o.Sorting.Miscellaneous.PlayerRoleSort,"None")
    eq(o.Sorting.Ordering.Tanks,4);eq(o.Sorting.Ordering.Healers,1);eq(o.Sorting.Ordering.Hunters,2)
    eq(o.Sorting.Ordering.Casters,3);eq(o.Sorting.Ordering.Melee,5);eq(o.Sorting.Ordering.Unknown,nil)
    eq(table.concat(o.Sorting.SpecPriority.Healers,","),"270,65,105")
    eq(o.Spacing.Party.Horizontal,150);eq(o.Spacing.Party.Vertical,0)
    eq(o.Nameplates.EnemyFormat,"Custom");eq(o.Locale,"ruRU")
    eq(a.Configuration.Upgrader:UpgradeDb(db),true)
    eq(table.concat(o.Sorting.SpecPriority.Healers,","),"270,65,105")
end)

test('FrameSort version migration rejects malformed versions and requires forward progress',function()
    local a,db=configurationFixture()
    local u=a.Configuration.Upgrader
    for _,v in ipairs({"26",0,-1,25.5,0/0,math.huge,27}) do
        db.Options.Version=v;eq(u:UpgradeDb(db),false)
    end
    db.Options.Version=25
    db.Options.Sorting.World.Reverse=true
    eq(u:UpgradeDb(db),true);eq(db.Options.Version,26);eq(db.Options.Sorting.World.Reverse,true)
    db.Options.Version=25
    u.UpgradeToVersion26=function() return true end
    eq(u:UpgradeDb(db),false)
end)

test('FrameSort localized spec lookup accepts Legion catalog and removes stale names',function()
    local a=configurationFixture()
    local wow=a.WoW.Api
    local name="Discipline"
    wow.GetClassInfo=function(id) if id==5 then return "Priest","PRIEST" end end
    wow.GetNumSpecializationsForClassID=function() return 4 end
    wow.GetSpecializationInfoForClassID=function(_,i)
        if i==1 then return 256,name elseif i==2 then return 71,"Wrong class"
        elseif i==3 then return 99999,"Unknown" else return 257,true end
    end
    local s=a.Configuration.Specs
    eq(#s.Specs,36);s:Init()
    eq(s:SpecIdFromName("PRIEST","Discipline"),256)
    eq(s:SpecIdFromTooltip("Discipline Priest"),256)
    eq(s:SpecIdFromName("PRIEST","Wrong class"),nil)
    eq(s:SpecIdFromName("PRIEST","Unknown"),nil)
    name="Послушание";s:Init()
    eq(s:SpecIdFromName("PRIEST","Discipline"),nil)
    eq(s:SpecIdFromName("PRIEST",name),256)
    wow.GetNumSpecializationsForClassID=function() return math.huge end
    s:Init();eq(s:SpecIdFromName("PRIEST",name),nil)
end)

test('FrameSort configuration callbacks reject invalid and duplicate registrations',function()
    local a=configurationFixture()
    load("FrameSort/Configuration/Options.lua","FrameSort",a)
    local count=0
    local fn=function() count=count+1 end
    a.Configuration:RegisterConfigurationChangedCallback(true)
    a.Configuration:RegisterConfigurationChangedCallback(fn)
    a.Configuration:RegisterConfigurationChangedCallback(fn)
    a.Configuration:RegisterConfigurationChangedCallback(function() error("broken callback") end)
    a.Configuration:RegisterConfigurationChangedCallback(function() count=count+1 end)
    a.Configuration:NotifyChanged();eq(count,2)
end)


test('FrameSort failed legacy migrations retain a single original database backup',function()
    local a,db=configurationFixture()
    local saved,savedBackup=FrameSortDB,FrameSortDBBackup
    local original={Options={Version=25,Locale="ruRU"},marker="original"}
    FrameSortDB=original;FrameSortDBBackup=nil
    local critical=0
    a.Logging.Log.Critical=function() critical=critical+1 end
    a.WoW.WowEx={}
    local u=a.Configuration.Upgrader
    u.UpgradeDb=function(self,candidate)
        candidate.Options.Locale="changed"
        return false
    end
    slice("FrameSort/Init.lua","function addon:InitDB()","---Initialises the addon.","local addon, wow, fsLog = ...",a,a.WoW.Api,a.Logging.Log)
    a:InitDB()
    eq(FrameSortDBBackup,original);eq(original.Options.Locale,"ruRU")
    eq(FrameSortDB.Options.Version,26);eq(a.DB,FrameSortDB);eq(critical,1)
    u.UpgradeDb=function() return true end
    a:InitDB();eq(FrameSortDBBackup,original);eq(critical,1)
    FrameSortDB,FrameSortDBBackup=saved,savedBackup
end)

test('FrameSort spec priority panel completes lists and cancels hidden drags',function()
    local a,db=configurationFixture();a.DB=db
    local c=a.Configuration
    c.Panels={};c.VerticalSpacing=12
    c.SettingsSize=function() return 600,600 end
    c.MultilineTextBlock=function() return {} end
    local change
    c.Dropdown=function(_,parent,items,get,set) change=set;return {SetPoint=function() end} end
    local notified=0;c.NotifyChanged=function() notified=notified+1 end
    local runs=0;a.Modules.Run=function() runs=runs+1 end
    a.Modules.Sorting={Comparer={InvalidateCache=function() end}}
    a.Locale={Current=setmetatable({},{__index=function(_,key) return key end})}
    local frames={}
    local function noop() end
    local function make()
        local f={scripts={},shown=true}
        local mt={__index=function(self,k)
            if k=="CreateTexture" or k=="CreateFontString" then return function() return make() end end
            if k:match("^[A-Z]") then return noop end
        end}
        function f:SetScript(event,fn) self.scripts[event]=fn end
        function f:Hide() self.shown=false end
        function f:Show() self.shown=true end
        function f:IsShown() return self.shown end
        function f:GetTop() return 400 end
        function f:GetBottom() return 20 end
        return setmetatable(f,mt)
    end
    local wow=a.WoW.Api
    wow.CreateFrame=function() local f=make();frames[#frames+1]=f;return f end
    wow.UIParent={GetEffectiveScale=function() return 1 end}
    wow.GetCursorPosition=function() return 100,100 end
    wow.GetSpecializationInfoByID=function() return nil end
    db.Options.Sorting.SpecPriority.Tanks={581,581,99999,65}
    load("FrameSort/Configuration/Panels/SpecPriority.lua","FrameSort",a)
    local panel=c.Panels.SpecPriority:Build({name="FrameSort"})
    local order=db.Options.Sorting.SpecPriority.Tanks
    eq(#order,6);eq(order[1],581)
    local row,ghost
    for _,f in ipairs(frames) do if f.scripts.OnDragStart and not row then row=f end end
    assert(row)
    row.scripts.OnDragStart()
    for _,f in ipairs(frames) do if f.scripts.OnUpdate then ghost=f end end
    assert(ghost);panel.scripts.OnHide()
    eq(ghost.scripts.OnUpdate,nil);eq(ghost.shown,false)
    row.scripts.OnDragStop();eq(order[1],581);eq(runs,0)
    row.scripts.OnDragStart();change(c.Specs.Type.Healer)
    eq(ghost.scripts.OnUpdate,nil);eq(#db.Options.Sorting.SpecPriority.Healers,6)
    row.scripts.OnDragStop();eq(runs,0);eq(notified,0)
end)

test('FrameSort spacing input rejects NaN and keeps unchanged values stable',function()
    local a,db=configurationFixture();a.DB=db
    local s=a.Configuration;s.Panels={};s.VerticalSpacing=12;s.TextBlock=function() return {} end
    local calls=0;s.NotifyChanged=function() calls=calls+1 end
    s.RegisterConfigurationChangedCallback=function(_,fn) assert(type(fn)=="function") end
    local schedules=0
    a.Scheduling={Scheduler={RunWhenCombatEnds=function() schedules=schedules+1 end}}
    a.Modules.Sorting={Run=function() end}
    a.Locale={Current=setmetatable({},{__index=function(_,key) return key end})}
    local globals={}
    local function noop() end
    local function make(name)
        local f={scripts={},text="",value=0}
        local mt={__index=function(_,k) if k=="CreateFontString" then return function() return make() end end if k:match("^Set") then return noop end end}
        function f:GetName() return name end
        function f:SetScript(event,fn) self.scripts[event]=fn end
        function f:SetText(value) self.text=tostring(value) end
        function f:GetText() return self.text end
        function f:SetValue(value) self.value=value end
        function f:SetFontObject(value) self.font=value end
        return setmetatable(f,mt)
    end
    a.WoW.Api.CreateFrame=function(_,name)
        local f=make(name)
        if name then globals[name]={old=_G[name]};_G[name]=f end
        return f
    end
    load("FrameSort/Configuration/Panels/Spacing.lua","FrameSort",a)
    s.Panels.Spacing:Build({name="FrameSort"})
    local slider=_G.FrameSortSldPartyXSpacing
    slider.scripts.OnValueChanged(slider,0,true);eq(calls,0)
    slider.scripts.OnValueChanged(slider,0/0,true);eq(calls,0);eq(slider.EditBox.font,"GameFontRed")
    slider.scripts.OnValueChanged(slider,5,true);eq(db.Options.Spacing.Party.Horizontal,5);eq(calls,1);eq(schedules,1)
    slider.scripts.OnValueChanged(slider,5,true);eq(calls,1)
    for name,v in pairs(globals) do _G[name]=v.old end
end)


test('FrameSort preserves cleared sort mode selections across database upgrades',function()
    local a,db=configurationFixture()
    local o=db.Options.Sorting
    o.World.PlayerSortMode="";o.World.GroupSortMode=""
    o.Dungeon.PlayerSortMode="None";o.Dungeon.GroupSortMode="Role"
    o.EnemyArena.GroupSortMode=""
    eq(a.Configuration.Upgrader:UpgradeDb(db),true)
    eq(o.World.PlayerSortMode,"None");eq(o.World.GroupSortMode,"")
    eq(o.Dungeon.PlayerSortMode,"None");eq(o.Dungeon.GroupSortMode,"Role")
    eq(o.EnemyArena.GroupSortMode,"")
    eq(a.Configuration.Upgrader:UpgradeDb(db),true)
    eq(o.World.PlayerSortMode,"None");eq(o.World.GroupSortMode,"")
end)

local function sortPanelFixture()
    local a,db=configurationFixture();a.DB=db
    local c=a.Configuration;c.Panels={};c.VerticalSpacing=12;c.HorizontalSpacing=50
    local frames={}
    local function noop() end
    local function make()
        local f={scripts={},shown=true,checked=false}
        function f:SetPoint(...) self.point={...} end
        function f:SetScript(e,fn) self.scripts[e]=fn end
        function f:HookScript(e,fn) self.scripts[e]=fn end
        function f:SetChecked(v) self.checked=not not v end
        function f:GetChecked() return self.checked end
        function f:SetShown(v) self.shown=not not v end
        function f:SetText(v) self.text=v end
        function f:CreateFontString() return make() end
        f.Text={SetText=noop,SetFontObject=noop}
        return setmetatable(f,{__index=function(_,k) if k:match("^Set") then return noop end end})
    end
    a.WoW.Api.CreateFrame=function() local f=make();frames[#frames+1]=f;return f end
    a.WoW.Api.GetLocale=function() return "ruRU" end
    a.Locale={Current=setmetatable({},{__index=function(_,k) return k end})}
    c.MultilineTextBlock=function() return {} end
    local callbacks={}
    c.RegisterConfigurationChangedCallback=function(_,fn) callbacks[#callbacks+1]=fn end
    c.NotifyChanged=function() for _,fn in ipairs(callbacks) do fn() end end
    return a,frames
end

test('FrameSort ordering menu reflects replaced config and invalidates cache before callbacks',function()
    local a=sortPanelFixture()
    local c=a.Configuration
    local ddls={}
    c.Dropdown=function(_,panel,items,get,set)
        local d={get=get,set=set,SetPoint=function() end}
        function d:FrameSortRefresh() self.value=get() end
        ddls[#ddls+1]=d;d:FrameSortRefresh();return d
    end
    local invalidated,runs=0,0
    a.Modules.Sorting={Comparer={InvalidateCache=function() invalidated=invalidated+1 end}}
    a.Modules.Run=function() runs=runs+1 end
    load("FrameSort/Configuration/Panels/Ordering.lua","FrameSort",a)
    local p=c.Panels.SpecOrdering:Build({name="FrameSort"})
    c:RegisterConfigurationChangedCallback(function() eq(invalidated,runs+1) end)
    ddls[1].set(2)
    eq(invalidated,1);eq(runs,1);eq(ddls[1].value,2);eq(ddls[2].value,1)
    ddls[1].set(2);eq(runs,1)
    a.DB.Options.Sorting.Ordering={Tanks=5,Healers=4,Casters=3,Hunters=2,Melee=1}
    p.scripts.OnShow();eq(ddls[1].value,5);eq(ddls[5].value,1)
end)

test('FrameSort sorting method panel tracks reload reminder and rejects combat changes',function()
    local a,frames=sortPanelFixture()
    local combat,reloads=false,0
    a.WoW.Api.InCombatLockdown=function() return combat end
    a.WoW.Api.ReloadUI=function() reloads=reloads+1 end
    load("FrameSort/Configuration/Panels/SortingMethod.lua","FrameSort",a)
    local p=a.Configuration.Panels.SortingMethod:Build({name="FrameSort"})
    local secure,traditional,reload=frames[2],frames[3],frames[4]
    eq(traditional.point[3],"BOTTOMLEFT");eq(reload.point[3],"BOTTOMLEFT")
    eq(secure.checked,true);eq(traditional.checked,false);eq(reload.shown,false)
    traditional:SetChecked(true);traditional.scripts.OnClick()
    eq(a.DB.Options.Sorting.Method,"Traditional");eq(secure.checked,false);eq(reload.shown,true)
    combat=true;secure:SetChecked(true);secure.scripts.OnClick()
    eq(a.DB.Options.Sorting.Method,"Traditional");eq(secure.checked,false)
    reload.scripts.OnClick();eq(reloads,0)
    combat=false;secure:SetChecked(true);secure.scripts.OnClick()
    eq(a.DB.Options.Sorting.Method,"Secure");eq(reload.shown,false);eq(traditional.checked,false)
    secure:SetChecked(false);secure.scripts.OnClick();eq(secure.checked,true)
end)

test('FrameSort keybinding labels match all Legion binding declarations',function()
    local a=sortPanelFixture()
    local xml=read("FrameSort/Bindings.xml")
    local declarations={}
    local count=0
    for name in xml:gmatch('<Binding name="([^"]+)"') do declarations[name]=true;count=count+1 end
    local source=read("FrameSort/Configuration/Panels/Keybindings.lua")
    local names=0
    for name in source:gmatch('_G%["BINDING_NAME_([^"]+)"%]') do
        eq(declarations[name],true);declarations[name]=nil;names=names+1
    end
    eq(count,30);eq(names,count);eq(next(declarations),nil)
end)


test('FrameSort nameplates use add-event fallback and restore only owned text',function()
    local saved=CompactUnitFrame_UpdateName;CompactUnitFrame_UpdateName=nil
    local config={FriendlyEnabled=true,EnemyEnabled=false,FriendlyFormat="$framenumber",EnemyFormat="$framenumber"}
    local guid,text,writes="A","Original",0
    local name={GetText=function() return text end,SetText=function(_,v) text=v;writes=writes+1 end}
    local unitFrame={name=name}
    local plate={UnitFrame=unitFrame,namePlateUnitToken="nameplate1"}
    local eventFrame={RegisterEvent=function(_,e) eq(e,"NAME_PLATE_UNIT_ADDED") end,SetScript=function(self,e,fn) self.handler=fn end}
    local created,registered,specReads=0,0,0
    local noop=function() end
    local a={DB={Options={Nameplates=config}},WoW={
        Api={InCombatLockdown=function() return false end,UnitIsPlayer=function() return true end,
            UnitName=function() error("unnecessary name lookup") end,
            GetSpecializationInfoByID=function() return 256,"Discipline" end,
            C_NamePlate={GetNamePlateForUnit=function() return plate end,GetNamePlates=function() return {plate} end},
            CreateFrame=function() created=created+1;return eventFrame end},
        WowEx={IsAddOnEnabled=function() return false end,UnitGUIDSafe=function() return guid end},
        Capabilities={HasSpecializations=function() return true end},
        Frame={IsForbidden=function(_,f) return f.forbidden end},
        Unit={IsFriendlyUnit=function() return true end},Events={NAME_PLATE_UNIT_ADDED="NAME_PLATE_UNIT_ADDED"},
        SortGroupActive=function() return false end},
        Modules={Sorting={SortedUnits={FrameNumberForUnit=function() return 2,"party1" end}},
            Inspector={FriendlyUnitSpec=function() specReads=specReads+1;return 256 end}},
        Configuration={RegisterConfigurationChangedCallback=function() registered=registered+1 end},
        Logging={Log={Debug=noop,Warning=noop,ErrorOnce=noop}}}
    load("FrameSort/Modules/Nameplates.lua","FrameSort",a)
    local m=a.Modules.Nameplates;m:Init();m:Init()
    eq(created,1);eq(registered,1)
    eventFrame.handler(eventFrame,"NAME_PLATE_UNIT_ADDED","nameplate1")
    eq(text,"2");eq(writes,1);eq(specReads,0)
    m:Run();eq(writes,1)
    config.FriendlyFormat="$spec";m:Run();eq(text,"Discipline");eq(specReads,1)
    config.FriendlyEnabled=false;m:Run();eq(text,"Original");eq(writes,3)
    config.FriendlyEnabled=true;config.FriendlyFormat="$framenumber";m:Run();eq(text,"2")
    text="Other addon";config.FriendlyEnabled=false;m:Run();eq(text,"Other addon")
    config.FriendlyEnabled=true;m:Run();guid="B";text="New unit";config.FriendlyEnabled=false;m:Run()
    eq(text,"New unit")
    config.FriendlyEnabled=true;config.FriendlyFormat="$framenumber";m:Run();eq(text,"2")
    local replacement={unit="nameplate1",name={}}
    plate.UnitFrame=replacement
    config.FriendlyEnabled=false;m:Run()
    eq(text,"2") -- old frame no longer belongs to that nameplate token
    CompactUnitFrame_UpdateName=saved
end)

test('FrameSort macro module initialization installs event and hook once',function()
    local hooks,frames,events=0,0,0
    local noop=function() end
    local a={WoW={Api={hooksecurefunc=function(name,fn) eq(name,"EditMacro");hooks=hooks+1 end,
        CreateFrame=function() frames=frames+1;return {SetScript=noop,RegisterEvent=function(_,e) eq(e,"UPDATE_MACROS");events=events+1 end} end},
        Events={UPDATE_MACROS="UPDATE_MACROS"},Unit={}},
        Scheduling={Scheduler={}},Modules={Macro={Parser={}},Sorting={SortedUnits={}}},Collections={},
        Logging={Log={Debug=noop}}}
    load("FrameSort/Modules/Macro/Macro.lua","FrameSort",a)
    a.Modules.Macro:Init();a.Modules.Macro:Init()
    eq(hooks,1);eq(frames,1);eq(events,1)
end)

test('FrameSort macro help documents the actual enemy damage selector',function()
    local s=read("FrameSort/Configuration/Panels/MacroVariables.lua")
    assert(s:find("ET, EH, ED = EnemyTank, EnemyHealer, EnemyDPS.",1,true))
    assert(not s:find("ET, EH, DP",1,true))
    assert(read("FrameSort/Modules/Macro/Parser.lua"):find('type == "enemydps" or type == "ed"',1,true))
end)


test('FrameSort API versions restore sorting on disable and reject malformed options',function()
    local a,db=configurationFixture();a.DB=db;a.Api={}
    local runs,notifications=0,0
    a.Modules.Sorting={Comparer={},SortedUnits={}}
    a.Modules.Macro={Parser={}}
    a.Modules.Run=function() runs=runs+1 end
    a.Configuration.NotifyChanged=function() notifications=notifications+1 end
    a.WoW.Frame={};a.WoW.Unit={}
    for _,version in ipairs({"v1","v2","v3"}) do load("FrameSort/Api/"..version..".lua","FrameSort",a) end
    for i,version in ipairs({"v1","v2","v3"}) do
        local o=a.Api[version].Options
        db.Options.Sorting.World.Enabled=true
        o:SetEnabled("World",false)
        eq(db.Options.Sorting.World.Enabled,false);eq(runs,i)
        o:SetPlayerSortMode("World","None")
        eq(db.Options.Sorting.World.PlayerSortMode,"None")
        runs=runs-1
        local ok,result=pcall(o.SetEnabled,o,"World","false")
        if version=="v3" then eq(ok,true);eq(result,false) else eq(ok,false) end
        eq(db.Options.Sorting.World.Enabled,false)
        ok,result=pcall(o.SetPlayerSortMode,o,"EnemyArena","Top")
        if version=="v3" then eq(ok,true);eq(result,false) else eq(ok,false) end
        eq(db.Options.Sorting.EnemyArena.PlayerSortMode,nil)
    end
    eq(notifications,6)
    eq(pcall(a.Api.v1.Options.SetEnabled,a.Api.v1.Options,"Ordering",true),false)
    eq(pcall(a.Api.v2.Options.SetSpacing,a.Api.v2.Options,"Party",math.huge,0),false)
    eq(a.Api.v3.Options:SetSpacing("Party",0,0/0),false)
    eq(db.Options.Spacing.Party.Horizontal,0)
end)

test('FrameSort API v3 preserves multiple return values with nil holes',function()
    local a,db=configurationFixture();a.DB=db;a.Api={}
    a.Modules.Sorting={Comparer={},SortedUnits={FrameNumberForUnit=function() return nil,"party1",nil end}}
    a.Modules.Macro={Parser={}};a.WoW.Frame={};a.WoW.Unit={}
    load("FrameSort/Api/v3.lua","FrameSort",a)
    local f=a.Api.v3.Frame
    local first,second=f:FrameNumberForUnit("party1")
    eq(first,nil);eq(second,"party1")
    eq(select("#",f:FrameNumberForUnit("party1")),3)
end)

test('FrameSort locale falls back to English text for missing translations and invalid selections',function()
    local a,db=configurationFixture();a.DB=db
    a.Locale={Current={},enUS={Special="English text"},ruRU={Other="Русский"}}
    a.WoW.Api.GetLocale=function() return "ruRU" end
    a.Logging.Log.WarnOnce=function() end;a.Logging.Log.ErrorOnce=function() end
    load("FrameSort/Locales/Locale.lua","FrameSort",a)
    a.Locale:Init()
    eq(a.Locale.Current.Other,"Русский");eq(a.Locale.Current.Special,"English text")
    eq(a.Locale.Current.Untranslated,"Untranslated")
    db.Options.Locale="Current";a.Locale:Init();eq(a.Locale.Current.Special,"English text")
    db.Options.Locale="unknown";a.Locale:Init();eq(a.Locale.Current.Special,"English text")
end)


test('FrameSort role cycles retain validated snapshots and reject invalid instructions',function()
    sorted:ResetFriendlyCycles();sorted:ResetEnemyCycles()
    local roles={HEALER=true,DAMAGER=false}
    eq(sorted:CycleFriendlyRoles(roles,1),true)
    roles.HEALER=false;roles.DAMAGER=true
    eq(sorted:CycleFriendlyRoles({"UNKNOWN"},1),false)
    eq(sorted:CycleFriendlyRoles({HEALER=false},1),false)
    eq(sorted:CycleFriendlyRoles({"HEALER"},0/0),false)
    eq(sorted:CycleFriendlyRoles({"HEALER"},1.5),false)
    eq(sorted:CycleFriendlyRoles({"HEALER"},"bad"),false)
    eq(sorted:CycleEnemyRoles({HEALER=1},1),false)
    local attrs={}
    local manager={SetAttribute=function(_,k,v) attrs[k]=v end}
    eq(sorted:PublishCombatCycles(manager,"Dynamic",true),true)
    eq(attrs.DynamicCycleCount,1);eq(attrs.DynamicCycle1HEALER,true);eq(attrs.DynamicCycle1DAMAGER,false)
    eq(table.concat(sorted:Sort({"party1","player","party2","party3","party4"},true),","),"party3,player,party2,party1,party4")
    eq(sorted:PublishCombatCycles(manager,"ArenaDynamic",false),true);eq(attrs.ArenaDynamicCycleCount,0)
    local enemy={"DAMAGER","HEALER"}
    eq(sorted:CycleEnemyRoles(enemy,1),true);enemy[1]="TANK"
    eq(sorted:PublishCombatCycles(manager,"ArenaDynamic",false),true)
    eq(attrs.ArenaDynamicCycleCount,1);eq(attrs.ArenaDynamicCycle1DAMAGER,true);eq(attrs.ArenaDynamicCycle1TANK,false)
    sorted:ResetFriendlyCycles();sorted:ResetEnemyCycles()
end)

test('FrameSort API v3 reports rejected cycle instructions without scheduling a run',function()
    local a,db=configurationFixture();a.DB=db;a.Api={}
    local runs=0
    a.Modules.Sorting={Comparer={},SortedUnits={
        CycleFriendlyRoles=function(_,roles,cycles) return cycles==1 end,
        CycleEnemyRoles=function() return false end}}
    a.Modules.Run=function() runs=runs+1 end
    a.Modules.Macro={Parser={}};a.WoW.Frame={};a.WoW.Unit={}
    a.WoW.Api.InCombatLockdown=function() return false end
    load("FrameSort/Api/v3.lua","FrameSort",a)
    local f=a.Api.v3.Frame
    eq(f:CycleFriendlyRoles({"HEALER"},-1),false);eq(runs,0)
    eq(f:CycleEnemyRoles({"HEALER"},1),false);eq(runs,0)
    eq(f:CycleFriendlyRoles({"HEALER"},1),true);eq(runs,1)
end)


test('ATT and BigDebuffs fall back to a callable FrameSort API and register only once',function()
    local previousApi, previousRegistered, previousBigDebuffs, previousCallback = FrameSortApi,A.frameSortRegistered,BigDebuffs,A.frameSortCallback
    BigDebuffs={}
    slice('BigDebuffs/BigDebuffs.lua','function BigDebuffs:ConnectFrameSort()','function BigDebuffs:OnEnable()')
    local callbacks={}
    local fallback={RegisterPostSortCallback=function(_,fn) callbacks[#callbacks+1]=fn;return true end}
    FrameSortApi={v3={Sorting={RegisterPostSortCallback=function() return false end}},v2={Sorting=fallback},v1=true}
    A.frameSortRegistered=nil
    BigDebuffs.frameSortConnected=nil;BigDebuffs.frameSortCallback=nil
    A.registerFrameSort();A.registerFrameSort();BigDebuffs:ConnectFrameSort();BigDebuffs:ConnectFrameSort()
    eq(#callbacks,2);eq(A.frameSortRegistered,fallback);eq(BigDebuffs.frameSortConnected,true)
    FrameSortApi={v3=true,v2={Sorting=false},v1={Sorting=fallback}}
    A.frameSortRegistered=nil;BigDebuffs.frameSortConnected=nil
    A.registerFrameSort();BigDebuffs:ConnectFrameSort();eq(#callbacks,4)
    FrameSortApi=previousApi;A.frameSortRegistered=previousRegistered;A.frameSortCallback=previousCallback
    BigDebuffs=previousBigDebuffs
end)

test('ATT spec bridge does not accept unknown spec with missing class metadata',function()
    local original,previousATT,previousGUID=A.members.A,ATT,UnitGUID
    ATT={};UnitGUID=function(u) return u=='party1' and 'A' end
    slice('ATT/ATT.lua','function ATT:GetFrameSortSpec(unit)','local function frameSortChanged','local A = ...', A)
    A.members.A={spec=999999}
    eq(ATT:GetFrameSortSpec("party1"),nil)
    A.members.A={spec=256,class="PRIEST"}
    eq(ATT:GetFrameSortSpec("party1"),256)
    A.members.A.frameSortSpecPending=true
    local spec,pending=ATT:GetFrameSortSpec("party1");eq(spec,nil);eq(pending,true)
    A.members.A=original;ATT=previousATT;UnitGUID=previousGUID
end)

test('sArena provider handles replaced methods and reuses existing owner hooks',function()
    local original=sArena
    local first=newArenaOwner();sArena=first;provider:Init()
    local wrapped=first.UpdateFrameSettings
    local before=calls
    first:UpdateFrameSettings();eq(calls,before+1)
    sArena=newArenaOwner();provider:Init()
    sArena=first;provider:Init();eq(first.UpdateFrameSettings,wrapped)
    first:UpdateFrameSettings();eq(calls,before+2)
    first.UpdateFrameSettings=function() end
    provider:Init()
    local current=first.UpdateFrameSettings
    wrapped(first);eq(calls,before+2)
    current(first);eq(calls,before+3)
    provider:Init();eq(first.UpdateFrameSettings,current)
    sArena=original
end)


test('private libraries recover damaged registry metadata without touching global LibStub',function()
    local original=_G.LibStub
    local sentinel={};_G.LibStub=sentinel
    for _,entry in ipairs(stubs) do
        local name=entry[2]
        local previous=_G[name]
        _G[name]=false
        load(entry[1])
        local registry=_G[name]
        local lib=assert(registry:NewLibrary("CI-Test",1))
        lib.marker=true
        registry.minor=0/0
        registry.minors["CI-Test"]=math.huge
        registry.libs["CI-Broken"]=true
        registry.minors["CI-Broken"]=100
        load(entry[1])
        eq(_G[name],registry)
        eq(registry:GetLibrary("CI-Broken",true),nil)
        eq(registry:NewLibrary("CI-Test",2),lib)
        eq(lib.marker,true)
        assert(type(registry:NewLibrary("CI-Broken",1))=="table")
        eq(pcall(registry.NewLibrary,registry,"CI-NaN",0/0),false)
        eq(pcall(registry.NewLibrary,registry,"CI-Inf",math.huge),false)
        eq(registry:NewLibrary("CI-Test",1),nil)
        eq(_G.LibStub,sentinel)
        _G[name]=previous
    end
    _G.LibStub=original
end)

test('ATT and OmniBar optional Masque lookups tolerate invalid and failing registries',function()
    local oldCompat,oldStub,oldOmni=UwowCompatLibStub,LibStub,OmniBarCompatLibStub
    local function getter(path,first,last,name)
        local source=read(path)
        local start=assert(source:find(first,1,true))
        local finish=assert(source:find(last,start+#first,true))
        return assert(loadstring(source:sub(start,finish-1).."\nreturn "..name))()
    end
    local att=getter("ATT/ATT.lua","local function getMasque()","local function masqueEnabled(icon)","getMasque")
    local glow=getter("ATT/libs/LibATTButtonGlow.lua","local function GetMasque()","lib.unusedOverlays2","GetMasque")
    local omni=getter("OmniBar/OmniBar.lua","local function GetMasque()","local function HasMasqueSkin(icon)","GetMasque")
    local api={Group=function() end}
    UwowCompatLibStub={GetLibrary=function() error("unavailable registry") end}
    LibStub={GetLibrary=function(_,name) eq(name,"Masque");return api end}
    OmniBarCompatLibStub=nil
    for _,get in ipairs({att,glow,omni}) do eq(get(),api) end
    UwowCompatLibStub=5;LibStub={GetLibrary=function() return true end}
    for _,get in ipairs({att,glow,omni}) do eq(get(),nil) end
    UwowCompatLibStub,LibStub,OmniBarCompatLibStub=oldCompat,oldStub,oldOmni
end)


local dropdownPaths={
    {"BigDebuffs/libs/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","UwowCompatLibStub"},
    {"OmniBar/libs/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","OmniBarCompatLibStub"},
    {"sArena/Ace3/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","sArenaLegionLibStub"},
}

test('AceGUI dropdowns use private unnamed Legion regions in all three addons',function()
    local oldCreate,oldParent=CreateFrame,UIParent
    local function noop() end
    local function region()
        return setmetatable({scripts={},points={},SetScript=function(self,k,v) self.scripts[k]=v end,
            SetBackdrop=function(self,v) self.backdrop=v end,
            SetPoint=function(self,point,...) self.points[point]={...} end,
            CreateTexture=function() return region() end,CreateFontString=function() return region() end},
            {__index=function(_,k) if k:match("^Set") or k=="ClearAllPoints" or k=="Hide" then return noop end end})
    end
    CreateFrame=function(_,name,parent,template)
        eq(name,nil);eq(template,nil)
        return region()
    end
    UIParent={}
    for _,entry in ipairs(dropdownPaths) do
        local previous=_G[entry[2]]
        local constructors={}
        local ace={RegisterWidgetType=function(_,name,ctor) constructors[name]=ctor end,
            GetNextWidgetNum=function() return 1 end,RegisterAsWidget=noop}
        _G[entry[2]]=function() return ace end
        load(entry[1])
        local widget=assert(constructors.Dropdown)()
        assert(widget.button and widget.text and widget.button_cover)
        eq(widget.button,widget.dropdown.Button)
        eq(widget.text,widget.dropdown.Text)
        eq(widget.dropdown.backdrop.edgeSize,10)
        eq(widget.button_cover.points.TOPLEFT[1],widget.dropdown)
        eq(widget.button_cover.points.BOTTOMRIGHT[1],widget.dropdown)
        eq(widget.button_cover.points.BOTTOMRIGHT[3],-25)
        widget.button.scripts.OnClick(widget.button) -- not acquired yet
        widget.disabled=true;widget.pullout={Open=function() error("disabled dropdown opened") end}
        widget.button_cover.scripts.OnClick(widget.button_cover)
        _G[entry[2]]=previous
    end
    CreateFrame,UIParent=oldCreate,oldParent
end)

test('AceGUI pullout scroll clamps zero range and restores finite offsets',function()
    for _,entry in ipairs(dropdownPaths) do
        local src=read(entry[1])
        local a=assert(src:find("local function Finite(value)",1,true))
        local b=assert(src:find("local function OnAcquire(self)",a,true))
        local get=assert(loadstring("local min,max,floor=math.min,math.max,math.floor\n"..src:sub(a,b-1).."\nreturn SetScroll,MoveScroll,FixScroll"))
        local scroll,move,fix=get()
        local content,height=100,100
        local slider={shown=true,SetValue=function(self,v) assert(v==v and v>=0 and v<=1000);self.value=v end,
            Hide=function(self) self.shown=false end,Show=function(self) self.shown=true end,IsShown=function(self) return self.shown end}
        local function noop() end
        local obj={scrollStatus={offset=50,scrollvalue=500},scrollFrame={GetHeight=function() return height end},FixScroll=fix,
            itemFrame={GetHeight=function() return content end,ClearAllPoints=noop,SetPoint=noop},slider=slider,SetScroll=scroll}
        fix(obj);eq(slider.shown,false);eq(obj.scrollStatus.offset,0);eq(obj.scrollStatus.scrollvalue,0)
        move(obj,1);eq(obj.scrollStatus.offset,0)
        content=200;scroll(obj,1500);eq(obj.scrollStatus.offset,100);eq(obj.scrollStatus.scrollvalue,1000)
        scroll(obj,0/0);eq(obj.scrollStatus.offset,0)
        obj.scrollStatus.offset=300;fix(obj);eq(obj.scrollStatus.offset,100)
        content=80;fix(obj);eq(obj.scrollStatus.offset,0);eq(slider.shown,false)
    end
end)


local aceDirectories={"BigDebuffs/libs","OmniBar/libs","sArena/Ace3"}

local function aceSlice(path, first, last, prefix, suffix, ...)
    local s=read(path)
    local a=assert(s:find(first,1,true))
    local b=assert(s:find(last,a+#first,true))
    return assert(loadstring(prefix.."\n"..s:sub(a,b-1).."\n"..suffix,"@"..path))(...)
end

test('AceGUI sliders reject nonfinite values and clamp stored values to range',function()
    for _,dir in ipairs(aceDirectories) do
        local methods,changed,mouseup=aceSlice(dir.."/AceGUI-3.0/widgets/AceGUIWidget-Slider.lua",
            "local function Finite(value)","local SliderBackdrop",
            "local min,max,floor=math.min,math.max,math.floor; local PlaySound=function() end",
            "return methods,Slider_OnValueChanged,Slider_OnMouseUp")
        local function noop() end
        local text={SetText=noop,SetFormattedText=noop}
        local obj={slider={SetValue=function(self,v) self.value=v end,SetMinMaxValues=noop,SetValueStep=noop},
            editbox=text,lowtext=text,hightext=text,min=0,max=100,step=1,value=50,
            Fire=function(self) self.events=(self.events or 0)+1 end}
        obj.slider.obj=obj
        methods.SetSliderValues(obj,0,20,1)
        eq(obj.value,20);eq(obj.slider.value,20)
        methods.SetValue(obj,100);eq(obj.value,20)
        methods.SetValue(obj,0/0);methods.SetValue(obj,math.huge);eq(obj.value,20)
        methods.SetSliderValues(obj,30,10,-1);eq(obj.min,10);eq(obj.max,30);eq(obj.step,1)
        changed(obj.slider,100);eq(obj.value,30);eq(obj.events,1)
        changed(obj.slider,0/0);eq(obj.events,1)
        obj.disabled=true;changed(obj.slider,15);mouseup(obj.slider);eq(obj.value,30);eq(obj.events,1)
    end
end)

test('AceGUI disabled editboxes ignore drag and commit; callbacks retain new text',function()
    for _,dir in ipairs(aceDirectories) do
        local fire,drag,changed=aceSlice(dir.."/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua",
            "local function Active(self, generation)","local methods = {",
            "local GetCursorInfo=function() error('disabled drag read cursor') end; local PlaySound=function() end",
            "return EditBox_OnEnterPressed,EditBox_OnReceiveDrag,EditBox_OnTextChanged")
        local value="input"
        local obj={disabled=true,lasttext="",button={Show=function() error("unexpected button") end},Fire=function() error("disabled callback") end}
        local frame={obj=obj,GetText=function() return value end}
        fire(frame);drag(frame);changed(frame);eq(obj.lasttext,"input")
        obj.disabled=false
        obj.Fire=function(self) self.lasttext="replacement";value="replacement" end
        value="another"
        changed(frame);eq(obj.lasttext,"replacement")
    end
end)

test('AceConfigDialog retains reentrant refresh work and detaches idle update',function()
    for _,dir in ipairs(aceDirectories) do
        local dialog={OpenFrames={demo={GetUserDataTable=function() return {} end}}}
        local frame={apps={demo=true},closing={},closeAllOverride={},
            SetScript=function(self,event,fn) eq(event,"OnUpdate");self.update=fn end}
        local calls=0
        function dialog:Open(name)
            eq(name,"demo");calls=calls+1
            if calls==1 then frame.apps.demo=true end
        end
        local refresh=aceSlice(dir.."/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua",
            "local function RefreshOnUpdate(this)","-- Upgrade the OnUpdate script",
            "local AceConfigDialog=...; local emptyTbl={}",
            "return RefreshOnUpdate",dialog)
        refresh(frame);eq(calls,1);eq(frame.apps.demo,true);eq(frame.update,refresh)
        frame.update(frame);eq(calls,2);eq(next(frame.apps),nil);eq(frame.update,nil)
    end
end)


test('CallbackHandler rolls back failed event registration and isolates queued failures',function()
    local oldError,oldSecure=geterrorhandler,securecallfunction
    local reports=0
    geterrorhandler=function() return function() reports=reports+1 end end
    securecallfunction=nil
    for _,entry in ipairs({
        {"BigDebuffs/libs","UwowCompatLibStub"},
        {"OmniBar/libs","OmniBarCompatLibStub"},
        {"sArena/Ace3","sArenaLegionLibStub"},
    }) do
        local old=_G[entry[2]]
        _G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        load(entry[1].."/CallbackHandler-1.0/CallbackHandler-1.0.lua")
        local target={}
        local reg=_G[entry[2]]("CallbackHandler-1.0"):New(target)
        local fail=true
        local registered,unused,delivered=0,0,0
        function reg:OnUsed(_,event)
            if event=="BAD" and fail then error("unsupported event") end
            registered=registered+1
        end
        function reg:OnUnused() unused=unused+1 end
        local function callback(event,a,b,c)
            eq(event,"BAD");eq(a,1);eq(b,nil);eq(c,3)
            delivered=delivered+1
        end
        eq(pcall(target.RegisterCallback,"owner","BAD",callback),false)
        eq(next(reg.events.BAD),nil)
        fail=false
        target.RegisterCallback("owner","BAD",callback)
        reg:Fire("BAD",1,nil,3);eq(delivered,1);eq(registered,1)
        target.UnregisterCallback("owner","BAD");eq(unused,1)
        fail=true
        local successful=0
        target.RegisterCallback("driver","DRIVER",function()
            target.RegisterCallback("queued","BAD",callback)
            target.RegisterCallback("queued","GOOD",function() successful=successful+1 end)
            target.RegisterCallback("cancelled","CANCEL",function() error("cancelled callback ran") end)
            target.UnregisterCallback("cancelled","CANCEL")
        end)
        local before=reports
        reg:Fire("DRIVER")
        eq(reports,before+1);eq(reg.recurse,0);eq(reg.insertQueue,nil)
        eq(next(reg.events.BAD),nil);eq(next(reg.events.CANCEL),nil)
        reg:Fire("GOOD");eq(successful,1)
        fail=false
        target.RegisterCallback("queued","BAD",callback)
        reg:Fire("BAD",1,nil,3);eq(delivered,2)
        _G[entry[2]]=old
    end
    geterrorhandler,securecallfunction=oldError,oldSecure
end)

test('AceEvent failed client registration stays retryable',function()
    local oldStub,oldCreate,oldError=UwowCompatLibStub,CreateFrame,geterrorhandler
    geterrorhandler=function() return function(err) error(err) end end
    UwowCompatLibStub=nil
    load("BigDebuffs/libs/LibStub/LibStub.lua")
    load("BigDebuffs/libs/CallbackHandler-1.0/CallbackHandler-1.0.lua")
    local blocked=true
    local registered,unregistered,delivered=0,0,0
    local frame={RegisterEvent=function(_,event) eq(event,"CI_EVENT");if blocked then error("unavailable") end;registered=registered+1 end,
        UnregisterEvent=function(_,event) eq(event,"CI_EVENT");unregistered=unregistered+1 end,
        SetScript=function(self,_,fn) self.handler=fn end}
    CreateFrame=function() return frame end
    load("BigDebuffs/libs/AceEvent-3.0/AceEvent-3.0.lua")
    local ace=UwowCompatLibStub("AceEvent-3.0")
    local owner={}
    ace:Embed(owner)
    local cb=function() delivered=delivered+1 end
    eq(pcall(owner.RegisterEvent,owner,"CI_EVENT",cb),false)
    blocked=false;owner:RegisterEvent("CI_EVENT",cb)
    owner:RegisterEvent("CI_EVENT",cb);eq(registered,1)
    frame.handler(frame,"CI_EVENT");eq(delivered,1)
    owner:UnregisterAllEvents();eq(unregistered,1)
    frame.handler(frame,"CI_EVENT");eq(delivered,1)
    UwowCompatLibStub,CreateFrame,geterrorhandler=oldStub,oldCreate,oldError
end)

test('AceHook retries failed installs and clears secure and replaced script metadata',function()
    local oldStub,oldSecure,oldHook=UwowCompatLibStub,issecurevariable,hooksecurefunc
    UwowCompatLibStub=nil
    load("BigDebuffs/libs/LibStub/LibStub.lua")
    issecurevariable=function() return false end
    hooksecurefunc=function() error("blocked hook") end
    load("BigDebuffs/libs/AceHook-3.0/AceHook-3.0.lua")
    local ace=UwowCompatLibStub("AceHook-3.0")
    local obj={};ace:Embed(obj)
    local blocked=true
    local original=function() end
    local frame={script=original,GetScript=function(self) return self.script end,
        HasScript=function() return true end,
        SetScript=function(self,_,fn) self.script=fn end,
        HookScript=function(self,_,fn) if blocked then error("blocked") end;self.secure=fn end}
    local called=0;local handler=function() called=called+1 end
    eq(pcall(obj.SecureHookScript,obj,frame,"OnShow",handler),false)
    eq(obj:IsHooked(frame,"OnShow"),false);eq(next(ace.scripts),nil)
    blocked=false;obj:SecureHookScript(frame,"OnShow",handler)
    frame.secure();eq(called,1);eq(obj:Unhook(frame,"OnShow"),true)
    frame.secure();eq(called,1);eq(next(ace.scripts),nil)
    obj:HookScript(frame,"OnShow",handler);local stale=frame.script
    frame.script=original
    eq(obj:Unhook(frame,"OnShow"),true);eq(frame.script,original);eq(next(ace.scripts),nil)
    stale();eq(called,1)
    local invalid={method=true}
    eq(pcall(obj.Hook,obj,invalid,"method",handler),false)
    UwowCompatLibStub,issecurevariable,hooksecurefunc=oldStub,oldSecure,oldHook
end)


test('LibDualSpec validates Legion spec indices and preserves profiles during invalid events',function()
    local keys={"CreateFrame","UnitClass","GetNumSpecializationsForClassID","GetSpecializationInfoForClassID",
        "GetSpecialization","GetLocale","IsLoggedIn","wipe"}
    local saved={}
    for _,key in ipairs(keys) do saved[key]=_G[key] end
    for _,entry in ipairs({{"BigDebuffs/libs","UwowCompatLibStub"},{"OmniBar/libs","OmniBarCompatLibStub"}}) do
        local old=_G[entry[2]];_G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        local spec=1
        local frame={events={},RegisterEvent=function(self,e) self.events[e]=true end,
            UnregisterEvent=function(self,e) self.events[e]=nil end,
            RegisterUnitEvent=function() error("unsupported unit registration") end,
            SetScript=function(self,e,fn) self.handler=fn end}
        CreateFrame=function() return frame end
        UnitClass=function() return "Demon Hunter","DEMONHUNTER",12 end
        GetNumSpecializationsForClassID=function() return 0/0 end
        GetSpecializationInfoForClassID=function() return nil end
        GetSpecialization=function() return spec end
        GetLocale=function() return "ruRU" end
        IsLoggedIn=function() return true end
        wipe=function(t) for k in pairs(t) do t[k]=nil end end
        load(entry[1].."/LibDualSpec-1.0/LibDualSpec-1.0.lua")
        local lib=_G[entry[2]]("LibDualSpec-1.0")
        eq(lib.currentSpec,1);eq(frame.events.PLAYER_SPECIALIZATION_CHANGED,true)
        assert(lib.options.specProfile1.name());assert(lib.options.specProfile2.name())
        eq(lib.options.specProfile3,nil)
        local char={enabled=true,[1]="Original",[2]=true}
        local db={profile="Original",GetCurrentProfile=function(self) return self.profile end,
            SetProfile=function(self,name) assert(type(name)=="string");self.profile=name end}
        lib.registry[db]={db={char=char}}
        for k,v in pairs(lib.mixin) do db[k]=v end
        eq(db:GetDualSpecProfile(2),"Original")
        db:SetDualSpecProfile("Tank",2);eq(char[2],"Tank")
        db:SetDualSpecProfile("Bad",1.5);db:SetDualSpecProfile("Bad",0/0)
        db:SetDualSpecProfile({},1);db:SetDualSpecProfile("",1);eq(char[1],"Original")
        spec=2;frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","party1");eq(db.profile,"Original")
        frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(db.profile,"Tank")
        spec=math.huge;frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(lib.currentSpec,0);eq(db.profile,"Tank")
        eq(char[1],"Original");eq(char[2],"Tank")
        _G[entry[2]]=old
    end
    for _,key in ipairs(keys) do _G[key]=saved[key] end
end)

test('AceDBOptions profile suggestions follow each database and explicit flags',function()
    for _,dir in ipairs(aceDirectories) do
        local handler=aceSlice(dir.."/AceDBOptions-3.0/AceDBOptions-3.0.lua",
            "local function generateDefaultProfiles(db)","--[[\n\tthe real options table",
            "local L={default='Default'}; local UnitClass=function() return 'Priest' end; local AceDBOptions={handlers={}}",
            "return getOptionsHandler")
        local function db(char,realm)
            return {keys={char=char,realm=realm,class="PRIEST"},GetCurrentProfile=function() return "Current" end,
                GetProfiles=function() return {"Current","Existing"} end}
        end
        local a,b=db("First","Realm A"),db("Second","Realm B")
        local ha,hb=handler(a,false),handler(b,false)
        eq(ha:ListProfiles({arg="common"}).First,"First")
        local list=hb:ListProfiles({arg="common"})
        eq(list.Second,"Second");eq(list["Realm B"],"Realm B");eq(list.First,nil)
        eq(handler(b,true),hb);eq(hb:ListProfiles({arg="common"}).Second,nil)
        eq(handler(b),hb);eq(hb:ListProfiles({arg="common"}).Second,nil)
        handler(b,false);eq(hb:ListProfiles({arg="common"}).Second,"Second")
        eq(hb:ListProfiles({arg="nocurrent"}).Current,nil)
    end
end)


test('AceAddon does not enable addons inside nested initialization events',function()
    local oldCreate,oldLogin,oldError=CreateFrame,IsLoggedIn,geterrorhandler
    for _,entry in ipairs({{"BigDebuffs/libs","UwowCompatLibStub"},{"OmniBar/libs","OmniBarCompatLibStub"}}) do
        local old=_G[entry[2]];_G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        local frame={RegisterEvent=function() end,SetScript=function(self,_,fn) self.handler=fn end}
        CreateFrame=function() return frame end
        IsLoggedIn=function() return true end
        local errors=0
        geterrorhandler=function() return function() errors=errors+1 end end
        load(entry[1].."/AceAddon-3.0/AceAddon-3.0.lua")
        local ace=_G[entry[2]]("AceAddon-3.0")
        local a=ace:NewAddon("CI-Parent")
        local complete,enabled=false,0
        function a:OnInitialize()
            self:Enable()
            eq(enabled,0)
            local b=ace:NewAddon("CI-Child")
            function b:OnEnable() eq(complete,true);enabled=enabled+1 end
            frame.handler(frame,"ADDON_LOADED","CI-Child")
            eq(enabled,0)
            complete=true
        end
        function a:OnEnable() eq(complete,true);enabled=enabled+1 end
        frame.handler(frame,"ADDON_LOADED","CI-Parent")
        eq(enabled,2);eq(errors,0)
        eq(ace:GetAddon("CI-Child").baseName,"CI-Child")
        frame.handler(frame,"PLAYER_LOGIN");eq(enabled,2)
        _G[entry[2]]=old
    end
    CreateFrame,IsLoggedIn,geterrorhandler=oldCreate,oldLogin,oldError
end)

test('AceLocale keeps registration writes bound to their own applications',function()
    local oldLocale,oldGame,oldError=GetLocale,GAME_LOCALE,geterrorhandler
    GetLocale=function() return "ruRU" end;GAME_LOCALE=nil
    local errors=0;geterrorhandler=function() return function() errors=errors+1 end end
    for _,entry in ipairs({{"BigDebuffs/libs","UwowCompatLibStub"},{"OmniBar/libs","OmniBarCompatLibStub"}}) do
        local old=_G[entry[2]];_G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        load(entry[1].."/AceLocale-3.0/AceLocale-3.0.lua")
        local locale=_G[entry[2]]("AceLocale-3.0")
        local a=locale:NewLocale("A","enUS",true)
        local b=locale:NewLocale("B","enUS",true,"raw")
        a.Name="English";b.Name="Other";a.OnlyA=true
        local ru=locale:NewLocale("A","ruRU")
        ru.Name="Русский"
        a.Name="Default"
        eq(locale:GetLocale("A").Name,"Русский");eq(locale:GetLocale("A").OnlyA,"OnlyA")
        eq(locale:GetLocale("B").Name,"Other");eq(locale:GetLocale("B").OnlyA,nil)
        locale:NewLocale("B","ruRU",false,"raw").Name="B RU"
        eq(locale:GetLocale("B").Name,"B RU")
        GAME_LOCALE="enGB"
        assert(locale:NewLocale("C","enUS"))
        GAME_LOCALE=nil
        _G[entry[2]]=old
    end
    eq(errors,0);GetLocale,GAME_LOCALE,geterrorhandler=oldLocale,oldGame,oldError
end)

test('AceDB backs up nonstring profile keys without modifying valid profile tables',function()
    for _,dir in ipairs(aceDirectories) do
        local validate=aceSlice(dir.."/AceDB-3.0/AceDB-3.0.lua",
            "local function recover(sv, container, key, label)","-- Actual database initialization function",
            "","return validateSavedSections")
        local valid={value=17}
        local damaged={marker=true}
        local sv={profiles={Good=valid,[9]=damaged,[""]={keep=true}},profileKeys={Valid="Good",Invalid=9}}
        validate(sv)
        eq(sv.profiles.Good,valid);eq(valid.value,17);eq(sv.profiles[9],nil)
        eq(sv.profiles[""].keep,true);eq(sv.profileKeys.Valid,"Good");eq(sv.profileKeys.Invalid,nil)
        eq(#sv.__UwowCompatRecovery,2)
        local found=false
        for _,item in ipairs(sv.__UwowCompatRecovery) do
            if item.path=="profiles/9" then eq(item.value,damaged);found=true end
        end
        eq(found,true)
        validate(sv);eq(#sv.__UwowCompatRecovery,2)
    end
end)


test('ATT timer refresh skips identical visual writes and respects invalidation',function()
    local updates,swipes,texts=0,0,0
    local update=aceSlice("ATT/ATT.lua","local function updateIcon(icon,m,t)","local function isRaidGr()",
        "local A, setCD=...; local db={castFlash=true}; local hasMethod=function(o,k) return type(o[k])=='function' end",
        "return updateIcon",{advance=function(st,t) if st.endAt and t>=st.endAt then st.endAt=nil;st.charges=st.max end end},
        function() updates=updates+1 end)
    local icon={abilityID=1,cd={SetDrawSwipe=function() swipes=swipes+1 end,SetHideCountdownNumbers=function() end},
        chargesText={SetText=function(_,v) texts=texts+1 end}}
    local m={states={[1]={endAt=20,duration=10,max=2,charges=1}}}
    update(icon,m,10);eq(updates,1);eq(texts,1)
    for i=1,50 do update(icon,m,10+i/100) end
    eq(updates,1);eq(texts,1);eq(swipes,1)
    icon.timerKey=nil;update(icon,m,12);eq(updates,2);eq(texts,2)
    update(icon,m,20);eq(updates,3);eq(texts,3);eq(icon.active,nil)
    m.states[1]=nil;update(icon,m,21);update(icon,m,22);eq(updates,4);eq(texts,4)
    icon.passiveMedallion=true;update(icon,m,23);update(icon,m,24);eq(updates,5);eq(texts,5)
end)

test('OmniBar visible aura scan resolves enemy once and retains removal callbacks',function()
    local gets,names,changes=0,0,0
    local state={auras={},visibleEvidence={[3]=true}}
    local list={1,2}
    local engine={Get=function() gets=gets+1;return state end,
        HasAura=function() return false end,
        Aura=function(_,s,id,active,now,notify)
            eq(s,state);changes=changes+1
            if notify then notify({id=id}) end
        end}
    local rules={modeAuras={[1]=true},auraEvidence={[2]=true,[3]=true},priorityAuras={}}
    local synced=0
    local observe=aceSlice("OmniBar/OmniBar.lua","local function ReadVisibleAuras(unit)","function OmniBar_OnEvent",
        "local Engine,Rules,SyncEnemyCooldown,UnitAura,GetUnitName=...; local IsHostilePlayer=function() return true end; local UnitGUID=function() return 'G' end; local GetTime=function() return 10 end; local UnitIsVisible=function() return true end",
        "return ObserveVisibleAuras",engine,rules,function() synced=synced+1 end,
        function(_,i) if list[i] then return "Aura",nil,nil,nil,nil,nil,30,"target",nil,nil,list[i] end end,
        function() names=names+1;return "Enemy" end)
    local bar={enemyState={G=state}}
    observe(bar,"target");eq(gets,1);eq(names,1);eq(changes,3);eq(synced,3)
    eq(state.visibleMode[1],true);eq(state.visibleEvidence[2],true);eq(state.visibleEvidence[3],nil)
    eq(state.auras[2],30)
    list={};observe(bar,"target");eq(gets,1);eq(changes,5);eq(synced,4)
    eq(next(state.visibleMode),nil);eq(next(state.visibleEvidence),nil)
end)


test('BigDebuffs aura batches reuse known GUID and keep filters and recycled units separate',function()
    local reads,guids=0,0
    local identity="G1"
    local function reader(unit,index,filter)
        reads=reads+1
        if index>2 then return end
        return identity..index..(filter or ""),nil,123,nil,nil,10,30,nil,nil,nil,100+index
    end
    local begin,finish,buff,debuff=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local RawUnitDebuff, RawUnitBuff = UnitDebuff, UnitBuff","local unitKeys, unitSlots",
        "local UnitDebuff,UnitBuff,UnitGUID=...; local wipe=function(t) for k in pairs(t) do t[k]=nil end end",
        "return BeginAuraBatch,EndAuraBatch,UnitBuff,UnitDebuff",
        reader,reader,function() guids=guids+1;return identity end)
    begin()
    eq(buff("target",1,nil,"G1"),"G11")
    eq(buff("focus",1,nil,"G1"),"G11");eq(reads,1);eq(guids,0)
    eq(select(11,buff("target",1,nil,"G1")),101)
    eq(debuff("target",1,nil,"G1"),"G11");eq(reads,2)
    eq(buff("target",3,nil,"G1"),nil);eq(buff("target",4,nil,"G1"),nil);eq(reads,3)
    eq(buff("target",1,"PLAYER","G1"),"G11PLAYER");eq(reads,4)
    identity="G2"
    eq(buff("target",1,nil,"G2"),"G21");eq(reads,5)
    begin();eq(buff("target",1,nil,"G2"),"G21");finish();eq(reads,5)
    finish();begin();eq(buff("target",1), "G21");eq(reads,6);eq(guids,1);finish()
end)

test('BigDebuffs totem time uses supplied clock without inventing fallback durations',function()
    local clocks=0
    local timer,summons,sources=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local totemAura = data.TotemAuras","-- Rare totem changes only",
        "local GetTime=...; local data={TotemAuras={[101]=201},TotemSummonDurations={[201]=15}}; local AuraTime=function(v) return type(v)=='number' and v==v and v>=0 and v<math.huge end; local UnitGUID=function(unit) return unit end",
        "return TotemTime,totemSummons,totemAuraSources",function() clocks=clocks+1;return 10 end)
    local d,e,kind=timer(101,5,12,nil,"target",10)
    eq(d,5);eq(e,12);eq(kind,"aura");eq(clocks,0)
    summons.T={spell=201,owner="owner",duration=15,expires=20}
    d,e,kind=timer(101,0,0,"T","target",10);eq(d,15);eq(e,20);eq(kind,"summon estimate (totem GUID)")
    d,e,kind=timer(101,0,9,"T","target",10);eq(e,9);eq(kind,nil)
    d,e,kind=timer(999,0,0,"T","target",10);eq(e,0);eq(kind,nil)
    sources.target={[101]={T=true}}
    d,e,kind=timer(101,0,0,nil,"target",10);eq(e,20);eq(kind,"summon estimate (aura event)")
    d,e,kind=timer(101,0,0,nil,"target",20);eq(e,0);eq(kind,nil)
    eq(clocks,0);timer(101,5,12,nil,"target");eq(clocks,1)
end)

test('BigDebuffs extra buff slots reuse sorted aura metadata',function()
    local reads,guids,clocks=0,0,0
    local db={active=true,db={profile={raidFrames={enabled=true,increaseBuffs=true}}},ShowInRaids=function() return true end,
        ResolveSpell=function() end}
    local assigned={}
    local hook=aceSlice("BigDebuffs/BigDebuffs.lua",
        'HookIfAvailable("CompactUnitFrame_UpdateBuffs", function(frame)',"-- Legion nameplates",
        "local BigDebuffs,UnitBuff,UnitGUID,GetTime,assigned=...; local hook; local HookIfAvailable=function(_,fn) hook=fn end; local SafeFrame=function() return true end; local UnitIsPlayer=function() return true end; local UnitIsConnected=function() return true end; local UnitIsDeadOrGhost=function() return false end; local HideExtraBuffs=function() end; local CompactUnitFrame_UtilShouldDisplayBuff=function() return true end; local CompactUnitFrame_UtilIsBossAura=function() return false end; local CompactUnitFrame_UtilSetBuff=function(button,unit,index) assigned[#assigned+1]=index end; local AuraTime=function(v) return type(v)=='number' and v>=0 end; local IsNonAura=function() return false end; local wipe=function(t) for k in pairs(t) do t[k]=nil end end; local MAX_BUFFS=6; local SetCountdown=function() end; local TotemTime=function(id,d,e,caster,unit,now) assert(now==10);assert(caster=='caster'..id);return d,e end",
        "return hook",db,function(_,i) reads=reads+1;if i<=5 then return "Buff",nil,1,nil,nil,20,30+i,"caster"..i,nil,nil,i,true end end,
        function() guids=guids+1;return "G" end,function() clocks=clocks+1;return 10 end,assigned)
    local function button()
        return {Hide=function() end,cooldown={SetCooldown=function(self,start,d) self.start,self.duration=start,d end,Show=function() end,Hide=function() end}}
    end
    local f={displayedUnit="party1",buffFrames={},bdExtraBuffs={[4]=button(),[5]=button(),[6]=button()},optionTable={displayBuffs=true},maxBuffs=3}
    hook(f)
    eq(reads,6);eq(guids,1);eq(clocks,1)
    eq(assigned[1],5);eq(assigned[2],4)
    eq(f.bdExtraBuffs[4].cooldown.start,15);eq(f.bdExtraBuffs[5].cooldown.start,14)
end)


test('FrameSort inspector quorum counts only roster members without a temporary collection',function()
    local units={"player","party1","party2","party3","party4","party5","pet","partypet1"}
    local known={player=true,party1=true,party2=true,party3=true}
    local queries,sorts=0,0
    local onInfo=aceSlice("FrameSort/Modules/Runner.lua","local function OnInspectorInfo()","function M:ProcessEvent(",
        "local fsUnit,fsInspector,ScheduleSort=...;local fsLog={Debug=function() end}","return OnInspectorInfo",
        {FriendlyUnits=function() return units end,IsPet=function(_,u) return u:find('pet',1,true)~=nil end,
         IsRaidTarget=function(_,u) return u:match("^raid%d+target")~=nil end},
        {FriendlyUnitSpec=function(_,u) queries=queries+1;assert(not u:find('pet',1,true) and not u:match("^raid%d+target"));return known[u] end},
        function() sorts=sorts+1 end)
    onInfo();eq(queries,6);eq(sorts,0)
    known.party4=true;onInfo();eq(queries,12);eq(sorts,1)
    known.party5=true;onInfo();eq(sorts,2)
    units={"player","party1","pet"};known={player=true};onInfo();eq(sorts,3)
    known={};onInfo();eq(sorts,3)
    units={"pet"};onInfo();eq(sorts,3)
    units={};onInfo();eq(sorts,3)
    units={"raid1","raid2","raid3","raid4","raid5","raid6","raid7","raid1target","raid1targettarget","raidpet1"}
    known={raid1=true,raid2=true,raid3=true,raid4=true,raid5=true,raid6=true}
    local before=queries
    onInfo();eq(queries,before+7);eq(sorts,3)
    known.raid7=true;onInfo();eq(queries,before+14);eq(sorts,4)
end)

test('FrameSort inspector never treats auxiliary target aliases as player specialization',function()
    local checks=0
    local m={}
    local wow={UnitIsUnit=function() checks=checks+1;return true end,
        GetSpecialization=function() return 1 end,GetSpecializationInfo=function() return 256 end}
    local unit={IsPet=function(_,u) return u=="pet" end,
        IsRaidTarget=function(_,u) return u:match("^raid%d+target")~=nil end}
    aceSlice("FrameSort/Modules/Inspector.lua","function M:FriendlyUnitSpec(unit)","function M:EnemyUnitSpec(unit)",
        "local M,wow,fsUnit=...","return M",m,wow,unit)
    eq(m:FriendlyUnitSpec("pet"),nil)
    eq(m:FriendlyUnitSpec("raid1target"),nil)
    eq(m:FriendlyUnitSpec("raid1targettarget"),nil)
    eq(checks,0)
    eq(m:FriendlyUnitSpec("player"),256)
    eq(m:FriendlyUnitSpec("raid1"),256);eq(checks,1)
end)

test('sArena portrait parses durations only for eligible textures and spell IDs',function()
    local mixin={}
    local reads,conversions=0,0
    local entries={HELPFUL={{id=999,duration=4,expires=104},{id=10,duration=4,expires=104,texture=10}},
        HARMFUL={{id=20,duration=0,expires=106,texture=20},{id=30,duration=5,expires=99,texture=30},{id=10,duration=8,expires=108}}}
    local reader=function(_,i,filter)
        reads=reads+1
        local a=entries[filter][i]
        if a then return "Aura",nil,a.texture,nil,nil,a.duration,a.expires,"caster",nil,nil,a.id end
    end
    aceSlice("sArena/sArena.lua","function sArenaFrameMixin:FindAura()","function sArenaFrameMixin:ClearInterrupt(",
        "local sArenaFrameMixin,UnitAura,tonumber=...;local auraList={[10]=2,[20]=1,[30]=1};local GetTime=function() return 100 end;local UnitExists=function() return true end;local UnitGUID=function(u) return u end",
        "",mixin,reader,function(v) conversions=conversions+1;return tonumber(v) end)
    local f={unit="arena1",GetEffectivePortraitAuraMode=function() return "auto" end,
        GetPortraitAuraPriority=function(_,id) return id==10 and 2 or 1 end,UpdateClassIcon=function() end}
    mixin.FindAura(f)
    eq(reads,7);eq(conversions,6);eq(#f.visibleAuras,2);eq(f.currentAuraSpellID,20)
    eq(f.currentAuraDuration,6);eq(f.currentAuraStartTime,100);eq(f.currentAuraSourceGUID,"caster")
end)


test('OmniBar protects occupied global bar and icon names including false values',function()
    local keys={"OmniBar991","OmniBar991Icon1","OmniBar991Icon1_1"}
    local saved={}
    for _,key in ipairs(keys) do saved[key]=rawget(_G,key) end
    local owner={framesByKey={}}
    local canUse=aceSlice("OmniBar/Validation.lua","function OmniBar:CanUseBarKey(key)","function OmniBar:NormalizePosition(settings)",
        "local OmniBar=...","return OmniBar.CanUseBarKey",owner)
    _G.OmniBar991=nil;assert(canUse(owner,"OmniBar991"))
    _G.OmniBar991=false;assert(not canUse(owner,"OmniBar991"))
    local bar={numIcons=0,settings={maxIcons=5},icons={},GetName=function() return "OmniBar991" end}
    _G.OmniBar991=bar;owner.framesByKey.OmniBar991=bar;assert(canUse(owner,"OmniBar991"))
    _G.OmniBar991Icon1=false;_G.OmniBar991Icon1_1={}
    local chosen
    local create=aceSlice("OmniBar/OmniBar.lua","function OmniBar_CreateIcon(self)","local function SpellBelongsToSpec",
        "local OmniBar_CreateIcon; local CreateFrame=...; local OmniBar_ConfigureIcon=function() end",
        "return OmniBar_CreateIcon",function(_,name) chosen=name;return {} end)
    local icon=create(bar)
    eq(chosen,"OmniBar991Icon1_2");eq(bar.icons[1],icon);eq(icon.poolIndex,1);eq(_G.OmniBar991Icon1,false)
    for _,key in ipairs(keys) do _G[key]=saved[key] end
end)

test('FrameSort provider failures cannot corrupt registration or interrupt other providers',function()
    local errors,sorted=0,0
    local a={Collections={},Providers={All={}},Logging={Log={Debug=function() end,Error=function() errors=errors+1 end,ErrorOnce=function() errors=errors+1 end}},
        Scheduling={Scheduler={RunWhenEnteringWorldOnce=function(_,fn) fn() end}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/Providers/Provider.lua","FrameSort",a)
    local m=a.Providers
    local bad={Name=function() error("broken name") end,Enabled=function() error("broken enabled") end,IsVisible=function() return true end,
        Init=function() error("broken init") end}
    local good={Name=function() return "Good" end,Enabled=function() return true end,IsVisible=function() return true end,
        Init=function() end,IsSelfManaged=true,Sort=function() sorted=sorted+1;return true end}
    eq(m:RegisterFrameProvider(bad,true),true)
    eq(m:RegisterFrameProvider(bad,false),true);eq(bad.IsExternal,true)
    eq(#m.All,1);eq(m:SafeName(bad),"<unnamed provider>")
    eq(m:RegisterFrameProvider(good,false),true)
    m:Init()
    local enabled=m:Enabled()
    eq(#enabled,1);eq(enabled[1],good)
    eq(m:RequestSelfManagedProvidersSort(),true);eq(sorted,1);assert(errors>0)
end)


test('FrameSort targeting initialization defers protected writes and creates named buttons only once',function()
    local locked=true
    local names,created,wrapped={},0,0
    local function safe() assert(not locked,"protected write during combat") end
    local wow={UIParent={},InCombatLockdown=function() return locked end,GetCVarBool=function() return false end,
        CreateFrame=function(kind,name)
            safe();eq(kind,"Button");assert(not names[name],name);names[name]=true;created=created+1
            return {SetAttribute=function() safe() end,RegisterForClicks=function() safe() end}
        end,
        SecureHandlerSetFrameRef=function() safe() end,
        SecureHandlerWrapScript=function() safe();wrapped=wrapped+1 end}
    local a={WoW={Api=wow},Modules={Sorting={}},Collections={},Logging={Log={Debug=function() end,Error=function() end}}}
    load("FrameSort/Modules/Targeting.lua","FrameSort",a)
    local m=a.Modules.Targeting
    eq(m:Init(),false);eq(created,0)
    locked=false;eq(m:Init(),true);eq(created,30);eq(wrapped,6)
    eq(m:Init(),true);eq(created,30);eq(wrapped,6)
    locked=true;eq(m:Init(),true);eq(created,30)
end)

test('sArena secure visibility retries incomplete drivers and stays inactive until complete',function()
    local old={}
    local keys={"sArenaMixin","InCombatLockdown","IsInInstance","CreateFrame","SecureHandlerSetFrameRef","RegisterStateDriver","geterrorhandler"}
    for _,key in ipairs(keys) do old[key]=_G[key] end
    local locked=true
    local instance="arena"
    local creates,errors=0,0
    local counts,refs,binds={},{},{}
    local failRef
    local driver={attrs={},SetAttribute=function(self,k,v) assert(not locked);self.attrs[k]=v end}
    sArenaMixin={}
    InCombatLockdown=function() return locked end
    IsInInstance=function() return true,instance end
    CreateFrame=function() assert(not locked);creates=creates+1;return driver end
    SecureHandlerSetFrameRef=function(d,key,frame)
        assert(not locked);eq(d.attrs.ArenaActive,false)
        if failRef==key then error("frame reference unavailable") end
        refs[key]=frame;binds[key]=(binds[key] or 0)+1
    end
    RegisterStateDriver=function(_,state,condition)
        assert(not locked)
        counts[state]=(counts[state] or 0)+1
        if state=="opponent2" and counts[state]==1 then error("driver unavailable") end
        assert(condition:find("exists",1,true))
    end
    geterrorhandler=function() return function() errors=errors+1 end end
    load("sArena/Modules/SecureVisibility.lua")
    local owner=setmetatable({arena1={},arena2={},arena3={}},{__index=sArenaMixin})
    eq(owner:PrepareSecureVisibility(),false);eq(creates,0)
    locked=false
    eq(owner:PrepareSecureVisibility(),false);eq(driver.attrs.ArenaActive,false);eq(errors,1)
    eq(counts.opponent1,1);eq(counts.opponent2,1);eq(counts.opponent3,1)
    eq(owner:PrepareSecureVisibility(),true);eq(driver.attrs.ArenaActive,true)
    eq(creates,1);eq(counts.opponent1,1);eq(counts.opponent2,2);eq(counts.opponent3,1)
    eq(refs.Arena2,owner.arena2);eq(binds.Arena2,1)
    local previous=owner.arena2
    owner.arena2={}
    locked=true;eq(owner:PrepareSecureVisibility(),false);eq(refs.Arena2,previous)
    locked=false;failRef="Arena2"
    eq(owner:PrepareSecureVisibility(),false);eq(driver.attrs.ArenaActive,false);eq(refs.Arena2,previous);eq(errors,2)
    failRef=nil;eq(owner:PrepareSecureVisibility(),true);eq(refs.Arena2,owner.arena2);eq(binds.Arena2,2)
    eq(counts.opponent2,2);eq(driver.attrs.ArenaActive,true)
    local third=owner.arena3;owner.arena3=nil
    eq(owner:PrepareSecureVisibility(),false);eq(driver.attrs.ArenaActive,false)
    owner.arena3=third;eq(owner:PrepareSecureVisibility(),true);eq(binds.Arena3,1)
    eq(counts.opponent3,1)
    owner.arena1={};eq(owner:PrepareSecureVisibility(),true);eq(refs.Arena1,owner.arena1)
    eq(counts.opponent1,1);eq(binds.Arena1,2)
    eq(owner:PrepareSecureVisibility(),true);eq(binds.Arena1,2);eq(binds.Arena2,2);eq(binds.Arena3,1)
    instance="none";eq(owner:PrepareSecureVisibility(),true);eq(driver.attrs.ArenaActive,false)
    locked=true;eq(owner:PrepareSecureVisibility(),false);eq(creates,1)
    for _,key in ipairs(keys) do _G[key]=old[key] end
end)


test('FrameSort macro changes coalesce into a full rescan of current slots',function()
    local locked=false
    local nextFrame,editHook,eventHook,deferred
    local queued,runs,disarms,edits=0,0,0,0
    local macros={[1]="FS old",[2]="ordinary"}
    local failResult
    local wow={InCombatLockdown=function() return locked end,GetTimePreciseSec=function() return 1 end,
        GetMacroInfo=function(id) assert(type(id)=="number" and id>=1 and id<=3);return nil,nil,macros[id] end,
        EditMacro=function(id,_,_,body)
            assert(not locked);edits=edits+1
            if failResult then return failResult end
            macros[id]=body;editHook(id);eventHook();return id
        end,
        hooksecurefunc=function(name,fn) eq(name,"EditMacro");editHook=fn end,
        CreateFrame=function() return {SetScript=function(_,_,fn) eventHook=fn end,RegisterEvent=function() end} end}
    local a={WoW={Api=wow,Events={UPDATE_MACROS="UPDATE_MACROS"},Unit={IsPet=function() return false end,IsRaidTarget=function() return false end}},
        Collections={},Scheduling={Scheduler={RunNextFrame=function(_,fn) queued=queued+1;nextFrame=fn end}},
        Modules={Macro={Parser={IsFrameSortMacro=function(_,body) return body:sub(1,2)=="FS" end,
            GetNewBody=function() return "FS correct" end,CombatDependencies=function() return true,false end}},
            Sorting={SortedUnits={FriendlyUnits=function() return {"player"} end,ArenaUnits=function() return {} end},
                Secure={InCombat={Disarm=function() disarms=disarms+1;return not locked end}}}},
        Logging={Log={Debug=function() end,Error=function() end}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/Modules/Macro/Macro.lua","FrameSort",a)
    local m=a.Modules.Macro;m.MaxMacros=3;m:Init()
    function a.Modules:Run()
        runs=runs+1
        if locked then deferred=function() m:Run() end else m:Run() end
    end
    m:Run();eq(macros[1],"FS correct");eq(m:IsReadyForCombat(),true);eq(queued,0)
    locked=true;editHook(1);eventHook();editHook("macro name")
    eq(queued,1);eq(m:IsReadyForCombat(),false)
    macros[1]="ordinary";macros[2]="FS moved"
    nextFrame();eq(runs,1);eq(edits,1);assert(deferred)
    locked=false;deferred();eq(macros[1],"ordinary");eq(macros[2],"FS correct")
    eq(m:IsReadyForCombat(),true);eq(m:AllowsDynamicCombat("Friendly"),false);eq(m:AllowsDynamicCombat("Enemy"),true)
    eq(queued,1);eq(edits,2)
    macros[2]="FS old";failResult=0;m:Run();eq(m:IsReadyForCombat(),false);eq(macros[2],"FS old")
    assert(disarms>=3)
end)

test('FrameSort disarm preserves inaccessible recovery buttons for a later safe retry',function()
    local locked=true
    local forbidden=true
    local blocked={attrs={FSRecoveryDisabled=true}}
    local available={attrs={FSRecoveryDisabled=true}}
    local function setup(b)
        function b:GetAttribute(k) assert(not locked);assert(not (self==blocked and forbidden));return self.attrs[k] end
        function b:SetAttribute(k,v) assert(not locked);assert(not (self==blocked and forbidden));self.attrs[k]=v end
    end
    setup(blocked);setup(available)
    local manager={GetAttribute=function() return false end}
    local recovery={{Button=blocked,Type="target"},{Button=available,Type="focus"}}
    local writes={}
    local disarm,pending=aceSlice("FrameSort/Modules/Sorting/SecureInCombat.lua","function M:Disarm()","function M:Prepare()",
        "local wow,manager,recoveryButtons,frameUtil,Set=...;local M={};local log={Error=function() end};local sorting={Secure={}};local prepared={}",
        "return M.Disarm,function() return #recoveryButtons end",
        {InCombatLockdown=function() return locked end},manager,recovery,
        {IsForbidden=function(_,b) return b==blocked and forbidden end},
        function(k,v) assert(not locked);writes[k]=v end)
    eq(disarm(),false);eq(pending(),2);eq(available.attrs.type,nil)
    locked=false;eq(disarm(),false);eq(pending(),1);eq(available.attrs.type,"focus")
    eq(available.attrs.FSRecoveryDisabled,nil);eq(blocked.attrs.FSRecoveryDisabled,true);eq(writes.RecoveryBlocked,true);eq(writes.FriendlyCount,nil)
    forbidden=false
    local original=blocked.SetAttribute
    blocked.SetAttribute=function(self,k,v) if k~="type" then original(self,k,v) end end
    eq(disarm(),false);eq(pending(),1);eq(blocked.attrs.type,nil);eq(blocked.attrs.FSRecoveryDisabled,true)
    blocked.SetAttribute=function(self,k,v) if k=="FSRecoveryDisabled" then error("transient recovery write") end;original(self,k,v) end
    eq(disarm(),false);eq(pending(),1);eq(blocked.attrs.type,"target");eq(blocked.attrs.FSRecoveryDisabled,true)
    blocked.SetAttribute=original
    eq(disarm(),true);eq(pending(),0);eq(blocked.attrs.type,"target");eq(blocked.attrs.FSRecoveryDisabled,nil)
    eq(writes.FriendlyCount,0);eq(writes.EnemyCount,0);eq(writes.DynamicWatchCount,0)
    eq(writes.FriendlyRecoveryButtonCount,0);eq(writes.EnemyRecoveryButtonCount,0)
end)


test('ATT dropdown labels remain independent when the shared list belongs to another control',function()
    local source=read("ATT/libs/MSA-ATTDropDownMenu.lua")
    local first=assert(source:find("local function RefreshOwnValueText(",1,true))
    local last=assert(source:find("function ATT_MSA_DropDownMenuButton_OnClick(",first,true))
    local env=setmetatable({ATT_MSA_DROPDOWNMENU_MENU_LEVEL=1,ATT_MSA_DROPDOWNMENU_MAXBUTTONS=2,
        VIDEO_QUALITY_LABEL6="Manual",
        ATT_MSA_DropDownMenu_SetText=function(frame,label) frame.label=label end,
        ATT_MSA_DropDownMenu_GetButtonWidth=function() return 100 end},{__index=_G})
    env._G=env
    setfenv(assert(loadstring(source:sub(first,last-1),"@ATT dropdown selection")),env)()
    local class={values={"MAGE","Mage","ROGUE","Rogue"},noResize=true}
    local spec={values={"62","Arcane","63","Fire"},noResize=true,GetName=function() return "Spec" end}
    local marks=0
    local function texture() return {Show=function() marks=marks+1 end,Hide=function() marks=marks+1 end} end
    local function button(id,value,label)
        return {value=value,GetID=function() return id end,GetText=function() return label end,
            IsShown=function() return true end,LockHighlight=function() end,UnlockHighlight=function() end}
    end
    env.ATT_MSA_DropDownList1={dropdown=spec,numButtons=2}
    env.ATT_MSA_DropDownList1Button1=button(1,"62","Arcane")
    env.ATT_MSA_DropDownList1Button2=button(2,"63","Fire")
    for i=1,2 do
        env["ATT_MSA_DropDownList1Button"..i.."Check"]=texture()
        env["ATT_MSA_DropDownList1Button"..i.."UnCheck"]=texture()
    end
    env.SpecIcon=texture()
    env.ATT_MSA_DropDownMenu_SetSelectedValue(class,"MAGE")
    eq(class.label,"Mage");eq(marks,0);eq(env.ATT_MSA_DropDownMenu_GetSelectedID(class),nil)
    env.ATT_MSA_DropDownMenu_SetSelectedValue(spec,"62");eq(spec.label,"Arcane")
    env.ATT_MSA_DropDownMenu_SetSelectedValue(spec,"63");eq(spec.label,"Fire")
    local before=marks
    env.ATT_MSA_DropDownMenu_SetSelectedValue(class,"MAGE")
    eq(class.label,"Mage");eq(spec.label,"Fire");eq(marks,before)
    spec.values={"259","Assassination","260","Outlaw"}
    env.ATT_MSA_DropDownMenu_SetSelectedValue(spec,"259")
    eq(spec.label,"Assassination")
    env.ATT_MSA_DropDownMenu_SetSelectedValue(spec,"unknown");eq(spec.label,"")
    env.ATT_MSA_DropDownMenu_SetSelectedValue(class,"ROGUE",true);eq(class.label,"ROGUE")
    env.ATT_MSA_DropDownMenu_SetSelectedValue(class,"ROGUE");eq(class.label,"Rogue")
end)


test('BigDebuffs Flow layout measures both sides of the alignment line and nested height',function()
    local layout
    local ace={RegisterLayout=function(_,name,fn) eq(name,"Flow");layout=fn end}
    aceSlice("BigDebuffs/libs/AceGUI-3.0/AceGUI-3.0.lua",'AceGUI:RegisterLayout("Flow",',"-- Get alignment method",
        "local AceGUI=...;local math_max,math_min=math.max,math.min;local safelayoutcall=function(o,m,...) o[m](o,...) end;local safecall=function(fn,...) fn(...) end",
        "",ace)
    local reported
    local content={width=420,obj={LayoutFinished=function(_,_,h) reported=h end}}
    local function widget(w,h,offset,widthMode)
        local frame={width=w,height=h,points={}}
        function frame:ClearAllPoints() self.points={} end
        function frame:Show() end
        function frame:SetPoint(point,rel,relpoint,x,y)
            eq(rel,content);self.points[point]={x=x or 0,y=y or 0}
        end
        local child={frame=frame,alignoffset=offset,width=widthMode}
        function child:SetWidth(value) frame.width=value end
        return child
    end
    local a=widget(200,44,26)
    local b=widget(200,48,26)
    local c=widget(200,60,5)
    local d=widget(200,40,35)
    local e=widget(10,20,nil,"fill")
    function e:DoLayout() self.frame.height=75 end
    local f=widget(10,24,12)
    layout(content,{a,b,c,d,e,f})
    local function top(x) return -x.frame.points.TOPLEFT.y end
    local function bottom(x) return top(x)+x.frame.height end
    eq(top(a),top(b));eq(b.frame.points.TOPLEFT.x,200)
    eq(top(c)+5,top(d)+35)
    assert(top(d)>=math.max(bottom(a),bottom(b))+3)
    assert(top(e)>=math.max(bottom(c),bottom(d))+3)
    eq(e.frame.width,420);eq(top(f),bottom(e)+3)
    eq(reported,bottom(f))
    content.width=210
    layout(content,{a,b,c,d,e,f})
    eq(b.frame.points.TOPLEFT.x,0)
    assert(top(b)>=bottom(a)+3);eq(e.frame.width,210)
end)

test('BigDebuffs dropdown reserves space below its title and aligns with labeled sliders',function()
    local self={label={SetText=function(o,v) o.text=v end,GetText=function(o) return o.text end,Show=function(o) o.shown=true end,Hide=function(o) o.shown=false end,
        SetWidth=function(o,w) o.width=w end,SetHeight=function(o,h) o.height=h end,
        GetStringHeight=function(o) return math.ceil(#(o.text or "")*7/math.max(1,o.width))*14 end},
        text={text="",SetText=function(o,v) o.text=v end,SetWidth=function(o,w) o.width=w end,SetHeight=function(o,h) o.height=h end,
            GetStringHeight=function(o) return math.ceil(#o.text*7/math.max(1,o.width))*14 end},
        dropdown={SetPoint=function(o,_,_,_,_,y) o.top=y end},frame={width=170},SetHeight=function(o,h) o.height=h end}
    local setLabel,resize,setText=aceSlice("BigDebuffs/libs/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","local function LayoutDropdown(self, width)","-- exported\n\tlocal function SetValue(self, value)","local max=math.max","return SetLabel,OnWidthSet,SetText")
    setLabel(self,"Font");eq(self.dropdown.top,-18);eq(self.height,44);eq(self.alignoffset,26);eq(self.label.shown,true)
    setLabel(self,string.rep("Long translated title ",5))
    assert(self.height>44);eq(self.dropdown.top,-self.label.height-2);eq(self.alignoffset,self.label.height+10)
    local tall=self.height
    resize(self,500);assert(self.height<tall)
    setLabel(self,nil);eq(self.dropdown.top,0);eq(self.height,26);eq(self.alignoffset,12);eq(self.label.shown,false)
    setText(self,string.rep("Long selected value ",7));assert(self.height>26)
    local valueTall=self.height;resize(self,500);assert(self.height<valueTall)
    setText(self,"");eq(self.height,26)
end)

test('OmniBar Flow layout measures both sides of the alignment line and nested height',function()
    local layout
    local ace={RegisterLayout=function(_,name,fn) eq(name,"Flow");layout=fn end}
    aceSlice("OmniBar/libs/AceGUI-3.0/AceGUI-3.0.lua",'AceGUI:RegisterLayout("Flow",',"-- Get alignment method",
        "local AceGUI=...;local math_max,math_min=math.max,math.min;local safelayoutcall=function(o,m,...) o[m](o,...) end;local safecall=function(fn,...) fn(...) end",
        "",ace)
    local reported
    local content={width=420,obj={LayoutFinished=function(_,_,h) reported=h end}}
    local function widget(w,h,offset,widthMode)
        local frame={width=w,height=h,points={}}
        function frame:ClearAllPoints() self.points={} end
        function frame:Show() end
        function frame:SetPoint(point,rel,relpoint,x,y)
            eq(rel,content);self.points[point]={x=x or 0,y=y or 0}
        end
        local child={frame=frame,alignoffset=offset,width=widthMode}
        function child:SetWidth(value) frame.width=value end
        return child
    end
    local a=widget(200,44,26)
    local b=widget(200,48,26)
    local c=widget(200,60,5)
    local d=widget(200,40,35)
    local e=widget(10,20,nil,"fill")
    function e:DoLayout() self.frame.height=75 end
    local f=widget(10,24,12)
    layout(content,{a,b,c,d,e,f})
    local function top(x) return -x.frame.points.TOPLEFT.y end
    local function bottom(x) return top(x)+x.frame.height end
    eq(top(a),top(b));eq(b.frame.points.TOPLEFT.x,200)
    eq(top(c)+5,top(d)+35)
    assert(top(d)>=math.max(bottom(a),bottom(b))+3)
    assert(top(e)>=math.max(bottom(c),bottom(d))+3)
    eq(e.frame.width,420);eq(top(f),bottom(e)+3)
    eq(reported,bottom(f))
    content.width=210
    layout(content,{a,b,c,d,e,f})
    eq(b.frame.points.TOPLEFT.x,0)
    assert(top(b)>=bottom(a)+3);eq(e.frame.width,210)
end)

test('OmniBar dropdown reserves space below its title and aligns with labeled sliders',function()
    local self={label={SetText=function(o,v) o.text=v end,GetText=function(o) return o.text end,Show=function(o) o.shown=true end,Hide=function(o) o.shown=false end,
        SetWidth=function(o,w) o.width=w end,SetHeight=function(o,h) o.height=h end,
        GetStringHeight=function(o) return math.ceil(#(o.text or "")*7/math.max(1,o.width))*14 end},
        text={text="",SetText=function(o,v) o.text=v end,SetWidth=function(o,w) o.width=w end,SetHeight=function(o,h) o.height=h end,
            GetStringHeight=function(o) return math.ceil(#o.text*7/math.max(1,o.width))*14 end},
        dropdown={SetPoint=function(o,_,_,_,_,y) o.top=y end},frame={width=170},SetHeight=function(o,h) o.height=h end}
    local setLabel,resize,setText=aceSlice("OmniBar/libs/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","local function LayoutDropdown(self, width)","-- exported\n\tlocal function SetValue(self, value)","local max=math.max","return SetLabel,OnWidthSet,SetText")
    setLabel(self,"Font");eq(self.dropdown.top,-18);eq(self.height,44);eq(self.alignoffset,26);eq(self.label.shown,true)
    setLabel(self,string.rep("Long translated title ",5))
    assert(self.height>44);eq(self.dropdown.top,-self.label.height-2);eq(self.alignoffset,self.label.height+10)
    local tall=self.height
    resize(self,500);assert(self.height<tall)
    setLabel(self,nil);eq(self.dropdown.top,0);eq(self.height,26);eq(self.alignoffset,12);eq(self.label.shown,false)
    setText(self,string.rep("Long selected value ",7));assert(self.height>26)
    local valueTall=self.height;resize(self,500);assert(self.height<valueTall)
    setText(self,"");eq(self.height,26)
end)

test('sArena Flow layout measures both sides of the alignment line and nested height',function()
    local layout
    local ace={RegisterLayout=function(_,name,fn) eq(name,"Flow");layout=fn end}
    aceSlice("sArena/Ace3/AceGUI-3.0/AceGUI-3.0.lua",'AceGUI:RegisterLayout("Flow",',"-- Get alignment method",
        "local AceGUI=...;local math_max,math_min=math.max,math.min;local safelayoutcall=function(o,m,...) o[m](o,...) end;local safecall=function(fn,...) fn(...) end",
        "",ace)
    local reported
    local content={width=420,obj={LayoutFinished=function(_,_,h) reported=h end}}
    local function widget(w,h,offset,widthMode)
        local frame={width=w,height=h,points={}}
        function frame:ClearAllPoints() self.points={} end
        function frame:Show() end
        function frame:SetPoint(point,rel,relpoint,x,y)
            eq(rel,content);self.points[point]={x=x or 0,y=y or 0}
        end
        local child={frame=frame,alignoffset=offset,width=widthMode}
        function child:SetWidth(value) frame.width=value end
        return child
    end
    local a=widget(200,44,26)
    local b=widget(200,48,26)
    local c=widget(200,60,5)
    local d=widget(200,40,35)
    local e=widget(10,20,nil,"fill")
    function e:DoLayout() self.frame.height=75 end
    local f=widget(10,24,12)
    layout(content,{a,b,c,d,e,f})
    local function top(x) return -x.frame.points.TOPLEFT.y end
    local function bottom(x) return top(x)+x.frame.height end
    eq(top(a),top(b));eq(b.frame.points.TOPLEFT.x,200)
    eq(top(c)+5,top(d)+35)
    assert(top(d)>=math.max(bottom(a),bottom(b))+3)
    assert(top(e)>=math.max(bottom(c),bottom(d))+3)
    eq(e.frame.width,420);eq(top(f),bottom(e)+3)
    eq(reported,bottom(f))
    content.width=210
    layout(content,{a,b,c,d,e,f})
    eq(b.frame.points.TOPLEFT.x,0)
    assert(top(b)>=bottom(a)+3);eq(e.frame.width,210)
end)

test('sArena dropdown reserves space below its title and aligns with labeled sliders',function()
    local self={label={SetText=function(o,v) o.text=v end,GetText=function(o) return o.text end,Show=function(o) o.shown=true end,Hide=function(o) o.shown=false end,
        SetWidth=function(o,w) o.width=w end,SetHeight=function(o,h) o.height=h end,
        GetStringHeight=function(o) return math.ceil(#(o.text or "")*7/math.max(1,o.width))*14 end},
        text={text="",SetText=function(o,v) o.text=v end,SetWidth=function(o,w) o.width=w end,SetHeight=function(o,h) o.height=h end,
            GetStringHeight=function(o) return math.ceil(#o.text*7/math.max(1,o.width))*14 end},
        dropdown={SetPoint=function(o,_,_,_,_,y) o.top=y end},frame={width=170},SetHeight=function(o,h) o.height=h end}
    local setLabel,resize,setText=aceSlice("sArena/Ace3/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","local function LayoutDropdown(self, width)","-- exported\n\tlocal function SetValue(self, value)","local max=math.max","return SetLabel,OnWidthSet,SetText")
    setLabel(self,"Font");eq(self.dropdown.top,-18);eq(self.height,44);eq(self.alignoffset,26);eq(self.label.shown,true)
    setLabel(self,string.rep("Long translated title ",5))
    assert(self.height>44);eq(self.dropdown.top,-self.label.height-2);eq(self.alignoffset,self.label.height+10)
    local tall=self.height
    resize(self,500);assert(self.height<tall)
    setLabel(self,nil);eq(self.dropdown.top,0);eq(self.height,26);eq(self.alignoffset,12);eq(self.label.shown,false)
    setText(self,string.rep("Long selected value ",7));assert(self.height>26)
    local valueTall=self.height;resize(self,500);assert(self.height<valueTall)
    setText(self,"");eq(self.height,26)
end)


test('FrameSort journal handles survive scalar-only RunAttribute argument filtering',function()
    local c,frame,button,env,routines=journalFixture()
    routines.JournalAdd=secureSnippet("JournalAdd",env)
    local function shortSnippet(name)
        local body=assert(secureSource:match("local "..name.." = %[%[(.-)%]%]"),name)
        return setfenv(assert(loadstring(body,"@"..name)),env)
    end
    for _,name in ipairs({"JournalBegin","JournalArm","JournalCommit"}) do routines[name]=shortSnippet(name) end
    function c:RunAttribute(name,...)
        local args={}
        for i=1,select("#",...) do
            local v=select(i,...)
            local t=type(v)
            if t=="string" or t=="number" or t=="boolean" then args[i]=v end
        end
        return assert(routines[name],name)(unpack(args,1,select("#",...)))
    end
    c:RunAttribute("JournalCommit")
    c:RunAttribute("JournalBegin","Enemy")
    -- Former call: handle becomes nil at the restricted call boundary.
    eq(c:RunAttribute("JournalAdd",frame,"CENTER","$parent","CENTER",10,0),false)
    eq(#env.FSJournal,0)
    env.FSJournalInput={F=frame,NP="CENTER",NR="$parent",NRP="CENTER",NX=10,NY=0}
    eq(c:RunAttribute("JournalAdd"),true)
    eq(env.FSJournalInput,nil);eq(#env.FSJournal,1);eq(env.FSJournal[1].F,frame)
    eq(c:RunAttribute("JournalAdd"),false)
    local sibling={IsProtected=function() return true,true end}
    env.FSJournalInput={F=frame,NP="CENTER",NR=sibling,NRP="CENTER",NX=10,NY=0}
    eq(c:RunAttribute("JournalAdd"),true);eq(env.FSJournal[2].NR,sibling)
    c:RunAttribute("JournalCommit")
    eq(env.FSJournal,nil);eq(env.FSJournalInput,nil)
    c:RunAttribute("JournalBegin","Friendly")
    env.FSJournalInput={F=nil,NP="CENTER",NR="$parent",NRP="CENTER",NX=10,NY=0}
    eq(c:RunAttribute("JournalAdd"),false);eq(#env.FSJournal,0);eq(env.FSJournalInput,nil)
end)

test('FrameSort all three restricted sort paths stage journal input instead of passing frame handles',function()
    for _,name in ipairs({"SecureInCombat","SecureDynamic","SecureArena"}) do
        local s=read("FrameSort/Modules/Sorting/"..name..".lua")
        assert(s:find('FSJournalInput.F=',1,true),name)
        assert(s:find('RunAttribute("JournalAdd")',1,true),name)
        assert(not s:find('RunAttribute("JournalAdd",',1,true),name)
    end
end)


test('BigDebuffs localized labels are measured without clipping and reserve room',function()
    local measure,hosts=0,0
    local scratch={SetFont=function() end,SetText=function(o,v) o.text=v end,
        GetStringWidth=function(o) measure=measure+1;return #o.text*7 end}
    local fit=aceSlice("BigDebuffs/libs/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua",
        "local measureText\n","--[[\nGroup Types",
        "local CreateFrame=...;local UIParent={};local math_max=math.max","return FitControlLabel",
        function() hosts=hosts+1;return {Hide=function() end,CreateFontString=function() return scratch end} end)
    local function region(text)
        return {GetFont=function() return "font",12,"" end,GetText=function() return text end}
    end
    local function control(kind,label,w)
        return {type=kind,frame={width=w or 170},text=region(label),label=region(label),
            image={GetTexture=function() end},SetFullWidth=function(o,v) o.width=v and "fill" end,
            SetWidth=function(o,v) o.frame.width=v end}
    end
    local short=control("CheckBox","Enabled");fit(short);eq(short.width,nil)
    local long=control("CheckBox","Hide all other harmful effects");fit(long);eq(long.width,"fill")
    local slider=control("Slider","Maximum number of debuffs");fit(slider);eq(slider.width,"fill")
    local dropdown=control("Dropdown","Font");dropdown.list={x="A very long font selection value"};fit(dropdown);eq(dropdown.width,"fill")
    local button=control("Button","Enable or disable the test mode");fit(button);assert(button.frame.width>170);eq(button.width,nil)
    local wide=control("CheckBox","Hide all other harmful effects",340);fit(wide);eq(wide.width,nil)
    local before=measure;long.width="fill";fit(long);eq(measure,before);eq(hosts,1)
end)


test('FrameSort empty group mode preserves center and agrees with restricted ordering',function()
    local f=comparerFixture()
    f.mode="";f.playerMode="Middle"
    local tokens={"party4","party2","player","party3","party1"}
    local compare=f.c:SortFunction(tokens)
    strictOrder(compare,tokens);table.sort(tokens,compare)
    eq(table.concat(tokens,","),"party1,party2,player,party3,party4")
    local path="FrameSort/Modules/Sorting/SecureDynamic.lua"
    local src=read(path)
    assert(src:find('mode=="" or mode=="Group"',1,true))
    local first=assert(src:find("            for i=2,#order do",1,true))
    local last=assert(src:find("            for k=1,self:GetAttribute",first,true))
    local restrictedOrder=assert(loadstring("local order,mode,reverse,playerMode,player=...;local strmatch=string.match\n"..src:sub(first,last-1).."\nreturn order"))
    for _,reverse in ipairs({false,true}) do
        f.reverse=reverse
        local input={"party4","party2","player","party3","party1"}
        table.sort(input,f.c:SortFunction(input))
        local order={}
        for _,u in ipairs({"party4","party2","player","party3","party1"}) do order[#order+1]={Unit=u} end
        restrictedOrder(order,"",reverse,"Middle","player")
        eq(order[3].Unit,"player")
        for i,u in ipairs(input) do eq(order[i].Unit,u) end
    end
end)

test('FrameSort frame number resolves a visible nameplate to its canonical group token',function()
    local m={FriendlyUnits=function() return {"party1","player","party2"} end,
        ArenaUnits=function() return {"arena1","arena2"} end}
    local get=aceSlice("FrameSort/Modules/Sorting/SortedUnits.lua","function M:FrameNumberForUnit(unit)","function M:ProcessEvent",
        "local M,fsUnit,wow=...","return M.FrameNumberForUnit",m,
        {IsFriendlyUnit=function(_,u) return u=="nameplate1" end,ResolveUnit=function(_,u) return u end},
        {UnitIsUnit=function(a,b) return (a=="party2" and b=="nameplate1") or (a=="arena2" and b=="nameplate2") end,
            issecretvalue=function() return false end})
    local n,u=get(m,"nameplate1");eq(n,3);eq(u,"party2")
    n,u=get(m,"nameplate2");eq(n,2);eq(u,"arena2")
    n,u=get(m,"nameplate3");eq(n,nil);eq(u,nil)
end)

test('OmniBar localized labels are measured without clipping and reserve room',function()
    local measure,hosts=0,0
    local scratch={SetFont=function() end,SetText=function(o,v) o.text=v end,
        GetStringWidth=function(o) measure=measure+1;return #o.text*7 end}
    local fit=aceSlice("OmniBar/libs/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua",
        "local measureText\n","--[[\nGroup Types",
        "local CreateFrame=...;local UIParent={};local math_max=math.max","return FitControlLabel",
        function() hosts=hosts+1;return {Hide=function() end,CreateFontString=function() return scratch end} end)
    local function region(text)
        return {GetFont=function() return "font",12,"" end,GetText=function() return text end}
    end
    local function control(kind,label,w)
        return {type=kind,frame={width=w or 170},text=region(label),label=region(label),
            image={GetTexture=function() end},SetFullWidth=function(o,v) o.width=v and "fill" end,
            SetWidth=function(o,v) o.frame.width=v end}
    end
    local short=control("CheckBox","Enabled");fit(short);eq(short.width,nil)
    local long=control("CheckBox","Hide all other harmful effects");fit(long);eq(long.width,"fill")
    local slider=control("Slider","Maximum number of debuffs");fit(slider);eq(slider.width,"fill")
    local dropdown=control("Dropdown","Font");dropdown.list={x="A very long font selection value"};fit(dropdown);eq(dropdown.width,"fill")
    local button=control("Button","Enable or disable the test mode");fit(button);assert(button.frame.width>170);eq(button.width,nil)
    local wide=control("CheckBox","Hide all other harmful effects",340);fit(wide);eq(wide.width,nil)
    local before=measure;long.width="fill";fit(long);eq(measure,before);eq(hosts,1)
end)

test('sArena localized labels are measured without clipping and reserve room',function()
    local measure,hosts=0,0
    local scratch={SetFont=function() end,SetText=function(o,v) o.text=v end,
        GetStringWidth=function(o) measure=measure+1;return #o.text*7 end}
    local fit=aceSlice("sArena/Ace3/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua",
        "local measureText\n","--[[\nGroup Types",
        "local CreateFrame=...;local UIParent={};local math_max=math.max","return FitControlLabel",
        function() hosts=hosts+1;return {Hide=function() end,CreateFontString=function() return scratch end} end)
    local function region(text)
        return {GetFont=function() return "font",12,"" end,GetText=function() return text end}
    end
    local function control(kind,label,w)
        return {type=kind,frame={width=w or 170},text=region(label),label=region(label),
            image={GetTexture=function() end},SetFullWidth=function(o,v) o.width=v and "fill" end,
            SetWidth=function(o,v) o.frame.width=v end}
    end
    local short=control("CheckBox","Enabled");fit(short);eq(short.width,nil)
    local long=control("CheckBox","Hide all other harmful effects");fit(long);eq(long.width,"fill")
    local slider=control("Slider","Maximum number of debuffs");fit(slider);eq(slider.width,"fill")
    local dropdown=control("Dropdown","Font");dropdown.list={x="A very long font selection value"};fit(dropdown);eq(dropdown.width,"fill")
    local button=control("Button","Enable or disable the test mode");fit(button);assert(button.frame.width>170);eq(button.width,nil)
    local wide=control("CheckBox","Hide all other harmful effects",340);fit(wide);eq(wide.width,nil)
    local before=measure;long.width="fill";fit(long);eq(measure,before);eq(hosts,1)
end)


test('FrameSort assigned DPS cannot inherit tank rank from missing or conflicting specs',function()
    local f=comparerFixture()
    f.config.Ordering={Tanks=1,Healers=2,Casters=3,Melee=4,Hunters=5}
    f.specs.party1=nil;f.classes.party1=1;f.roles.party1="DAMAGER"
    f.specs.party2=66;f.roles.party2="TANK"
    f.specs.party3=65;f.roles.party3="HEALER"
    local t={"party1","party2","party3","player"}
    local function check(expected)
        local compare=f.c:SortFunction(t)
        strictOrder(compare,t);table.sort(t,compare);eq(table.concat(t,","),expected)
    end
    check("party2,party3,player,party1")
    f.specs.party1=73 -- stale Protection specialization, assigned DPS
    check("party2,party3,player,party1")
    f.roles.party2="NONE" -- known Protection Paladin without assigned role
    check("party2,party3,player,party1")
    local _,_,all,dps=f.c:CombatOrdering()
    eq(all[1],1);eq(dps[1],4);eq(dps[2],4)
    f.config.Ordering={Tanks=5,Healers=2,Casters=3,Melee=1,Hunters=4}
    f.c:InvalidateCache()
    _,_,all,dps=f.c:CombatOrdering()
    eq(dps[1],1);eq(dps[2],1)
    check("party1,party3,player,party2")
end)

test('FrameSort restricted role keys respect assigned role and DPS-only fallback',function()
    local src=read("FrameSort/Modules/Sorting/SecureDynamic.lua")
    local a=assert(src:find("                local r=roles[u];",1,true))
    local b=assert(src:find('                if mode=="Role" and not c',a,true))
    local make=assert(loadstring("local self,roles,classes,specs,u,player=...;local e={}\n"..src:sub(a,b-1).."\nreturn e"))
    local attrs={DynamicTank=1,DynamicHealer=2,DynamicClassOrder1=1,DynamicClassOrder2=1,
        DynamicDpsClassOrder1=4,DynamicDpsClassOrder2=4,DynamicSpecClass73=1,DynamicSpecRole73="TANK",
        DynamicSpecOrder73=1,DynamicSpecPriority73=1,DynamicSpecClass66=2,DynamicSpecRole66="TANK",
        DynamicSpecOrder66=1,DynamicSpecPriority66=2}
    local manager={GetAttribute=function(_,k) return attrs[k] end}
    local roles={party1="DAMAGER",party2="TANK"}
    local classes={party1=1,party2=2}
    local specs={party2=66}
    local function key(u) return make(manager,roles,classes,specs,u,"player") end
    eq(key("party1").Category,4);eq(key("party2").Category,1)
    specs.party1=73;eq(key("party1").Category,4);eq(key("party1").Priority,999)
    roles.party2=nil;eq(key("party2").Category,1);eq(key("party2").HasRole,0)
end)


test('FrameSort health panel wraps translated diagnostics, scrolls, and clears stale rows',function()
    local frames,texts={},{}
    local function frame(kind)
        local f={kind=kind,width=0,height=0,shown=true,scripts={}}
        function f:SetPoint(_,_,_,x,y) self.x=x;self.y=y end
        function f:ClearAllPoints() end
        function f:SetSize(w,h) self.width=w;self.height=h end
        function f:SetWidth(w) self.width=w end
        function f:SetHeight(h) self.height=h end
        function f:GetWidth() return self.width end
        function f:SetScrollChild(child) self.child=child end
        function f:UpdateScrollChildRect() self.updated=true end
        function f:SetVerticalScroll(v) self.offset=v end
        function f:SetScript(k,v) self.scripts[k]=v end
        function f:SetJustifyH() end
        function f:SetJustifyV() end
        function f:SetWordWrap() end
        function f:SetFontObject(v) self.font=v end
        function f:SetText(v) self.text=v end
        function f:GetStringWidth() return #(self.text or "")*7 end
        function f:GetStringHeight() return math.max(1,math.ceil(self:GetStringWidth()/math.max(1,self.width)))*14 end
        function f:SetShown(v) self.shown=v end
        function f:Hide() self.shown=false end
        function f:CreateFontString() local t=frame("FontString");texts[#texts+1]=t;return t end
        frames[#frames+1]=f
        return f
    end
    local results={{Description=string.rep("Long localized diagnosis ",8),Applicable=true,Passed=false,Help=string.rep("Long help text ",20)},
        {Description="Second check",Applicable=false,Passed=false}}
    local healthy=false
    local a={WoW={Api={CreateFrame=frame}},Health={HealthCheck={IsHealthy=function() return healthy,results end}},
        Configuration={VerticalSpacing=12,Panels={},SettingsSize=function() return 300,200 end},
        Logging={Log={Error=function() end,Debug=function() end}},
        Locale={Current=setmetatable({},{__index=function(_,k) return k end})}}
    load("FrameSort/Configuration/Panels/HealthCheck.lua","FrameSort",a)
    local panel=a.Configuration.Panels.Health:Build({name="FrameSort"})
    local scroll,content=frames[2],frames[3]
    scroll.width=240
    panel.scripts.OnShow()
    eq(scroll.child,content);eq(scroll.offset,0);eq(scroll.updated,true)
    local description,status,help,second,na=texts[4],texts[5],texts[6],texts[7],texts[8]
    eq(status.text,"Failed");eq(na.text,"N/A");eq(na.font,"GameFontWhite")
    eq(description.y,status.y);eq(description.width+12,status.x)
    eq(second.y<description.y-description:GetStringHeight(),true)
    eq(help.shown,true);eq(content.height>200,true)
    local tall=content.height
    scroll.width=480;scroll.scripts.OnSizeChanged()
    eq(content.height<tall,true)
    healthy=true;results={{Description="Short",Applicable=true,Passed=true}}
    panel.scripts.OnShow()
    eq(status.text,"Passed!");eq(help.shown,false);eq(second.shown,false);eq(na.shown,false)
end)

test('FrameSort combat exit coalesces deferred and provider refreshes into one fresh pass',function()
    local function noop() end
    local locked=false
    local frame={SetScript=function(self,script,fn) eq(script,"OnUpdate");self.update=fn end}
    local provider={Name=function() return "provider" end,RegisterRequestSortCallback=function(self,fn) self.request=fn end}
    local layouts,passes,prepare=0,0,0
    local modules={
        Sorting={SortedUnits={Init=noop,InvalidateCache=noop},Init=noop,
            Comparer={BeginPass=function() passes=passes+1 end,EndPass=noop},
            Secure={InCombat={Disarm=function() return true end,Prepare=function() prepare=prepare+1 end}},
            Run=function(_,p) eq(locked,false);eq(p,nil);layouts=layouts+1 end},
        AutoLeader={Init=noop,Run=noop},HidePlayer={Init=noop,Run=noop},Targeting={Init=noop,Run=noop},
        Macro={Init=noop,Run=noop},Nameplates={Init=noop,Run=noop},Inspector={Init=noop,RegisterCallback=noop}}
    local a={Providers={All={provider}},Scheduling={},Modules=modules,
        WoW={Api={CreateFrame=function() return frame end,InCombatLockdown=function() return locked end,GetTimePreciseSec=function() return 0 end},
            Events={PLAYER_REGEN_DISABLED="combat",PLAYER_REGEN_ENABLED="peace",PLAYER_ENTERING_WORLD="world"},
            Capabilities={},Unit={},Frame={BeginPass=noop,EndPass=noop},SortGroupActive=function() return false end},
        Logging={Log={Debug=noop,Error=function(_,msg,err) error(string.format(msg,err)) end}}}
    load("FrameSort/Scheduling/Scheduler.lua","FrameSort",a)
    load("FrameSort/Modules/Runner.lua","FrameSort",a)
    modules:Init()
    locked=true
    provider.request(provider,"before lockdown")
    modules:ProcessEvent("combat")
    eq(layouts,0);eq(frame.update,nil)
    provider.request(provider,"roster in combat")
    frame.update()
    eq(layouts,0);eq(passes,0);eq(prepare,0)
    locked=false
    a.Scheduling.Scheduler:ProcessEvent("peace")
    -- The dispatcher still has to notify the providers and other modules.
    eq(layouts,0);assert(frame.update)
    provider.request(provider,"layout changed during dispatch")
    modules:ProcessEvent("peace")
    eq(layouts,0)
    frame.update()
    eq(layouts,1);eq(passes,1);eq(prepare,1);eq(frame.update,nil)
end)

test('FrameSort middle ignores main tank and assist target chains and pets',function()
    local f=comparerFixture()
    f.mode="Group";f.playerMode="Middle"
    function f.unit:IsRaidTarget(u)
        local root,suffix=u:match("^(raid%d+)(target.*)$")
        if not root then return false end
        return true,#suffix/6
    end
    function f.unit:TargetOwner(u) return u:match("^(raid%d+)") or u end
    for _,reverse in ipairs({false,true}) do
        f.reverse=reverse
        local t={"raid4","raid1targettarget","raid2","player","raid1","raid1target","raid3","raidpet1"}
        local compare=f.c:SortFunction(t)
        strictOrder(compare,t);table.sort(t,compare)
        local roster={}
        for _,u in ipairs(t) do
            if not f.unit:IsPet(u) and not f.unit:IsRaidTarget(u) then roster[#roster+1]=u end
        end
        eq(roster[3],"player")
        local first,second,third
        for i,u in ipairs(t) do
            if u=="raid1" then first=i elseif u=="raid1target" then second=i elseif u=="raid1targettarget" then third=i end
        end
        eq(second,first+1);eq(third,second+1)
    end
end)

test('FrameSort secure and normal middle positions agree for complete parties of every size',function()
    local f=comparerFixture()
    f.playerMode="Middle"
    local src=read("FrameSort/Modules/Sorting/SecureDynamic.lua")
    local first=assert(src:find("            for i=2,#order do",1,true))
    local last=assert(src:find("            for k=1,self:GetAttribute",first,true))
    local restricted=assert(loadstring("local order,mode,reverse,playerMode,player,names=...;local strmatch=string.match\n"..src:sub(first,last-1).."\nreturn order"))
    for _,mode in ipairs({"","Group","Alphabetical"}) do
        f.mode=mode
        for _,reverse in ipairs({false,true}) do
            f.reverse=reverse
            for n=1,5 do
                local tokens={"player"}
                for j=n-1,1,-1 do tokens[#tokens+1]="party"..j end
                local order,names={},{}
                for _,u in ipairs(tokens) do order[#order+1]={Unit=u};names[u]=u end
                local compare=f.c:SortFunction(tokens)
                strictOrder(compare,tokens);table.sort(tokens,compare)
                restricted(order,mode,reverse,"Middle","player",names)
                eq(tokens[math.floor((n-1)/2)+1],"player")
                for j,u in ipairs(tokens) do eq(order[j].Unit,u) end
            end
        end
    end
end)

test('FrameSort friendly role cycles match restricted NONE handling without moving auxiliary frames',function()
    sorted:ResetFriendlyCycles()
    eq(sorted:CycleFriendlyRoles({"NONE"},1),true)
    local input={"party1","raid1","raid1target","player","raid2","raidpet1","raid3","pet"}
    local prior=roles.raid2
    roles.raid2="NONE"
    local attrs={}
    local manager={SetAttribute=function(_,k,v) attrs[k]=v end,GetAttribute=function(_,k) return attrs[k] end}
    eq(sorted:PublishCombatCycles(manager,"Dynamic",true),true)
    local src=read("FrameSort/Modules/Sorting/SecureDynamic.lua")
    local a=assert(src:find("            for k=1,self:GetAttribute",1,true))
    local b=assert(src:find("            local moved=false",a,true))
    local rotate=assert(loadstring("local self,roles,order=...;local newtable=function() return {} end\n"..src:sub(a,b-1).."\nreturn order"))
    local roster={}
    for _,u in ipairs(input) do
        if u=="player" or u:match("^party%d+$") or u:match("^raid%d+$") then roster[#roster+1]={Unit=u} end
    end
    rotate(manager,roles,roster)
    eq(table.concat(sorted:Sort(input,true),","),"party1,raid3,raid1target,player,raid1,raidpet1,raid2,pet")
    local i=0
    for _,u in ipairs(input) do
        if u=="player" or u:match("^party%d+$") or u:match("^raid%d+$") then i=i+1;eq(roster[i].Unit,u) end
    end
    roles.raid2=prior
    sorted:ResetFriendlyCycles()
end)

test('FrameSort role comparator matches restricted keys and order for all Legion specs',function()
    local f=comparerFixture()
    local src=read("FrameSort/Modules/Sorting/SecureDynamic.lua")
    local a=assert(src:find("                local r=roles[u];",1,true))
    local b=assert(src:find('                if mode=="Role" and not c',a,true))
    local key=assert(loadstring("local self,roles,classes,specs,u,player=...;local e={Unit=u}\n"..src:sub(a,b-1).."\nreturn e"))
    a=assert(src:find("            for i=2,#order do",1,true))
    b=assert(src:find("            for k=1,self:GetAttribute",a,true))
    local orderBy=assert(loadstring("local order,mode,reverse,playerMode,player=...;local strmatch=string.match\n"..src:sub(a,b-1).."\nreturn order"))
    local catalog=sortAddon.Configuration.Specs
    local tokens={"player"}
    local classes,assigned,known={},{},{}
    for i,s in ipairs(catalog.Specs) do
        local u=i==1 and "player" or "raid"..i
        if i>1 then tokens[#tokens+1]=u end
        f.specs[u]=s.SpecId;f.classes[u]=s.ClassId
        f.roles[u]=s.Type==catalog.Type.Tank and "TANK" or s.Type==catalog.Type.Healer and "HEALER" or "DAMAGER"
        classes[u]=s.ClassId;assigned[u]=f.roles[u];known[u]=s.SpecId
    end
    for _,custom in ipairs({false,true}) do
        if custom then f.config.Ordering={Tanks=5,Healers=3,Casters=4,Hunters=1,Melee=2} end
        f.c:InvalidateCache()
        local _,priorities,all,dps=f.c:CombatOrdering()
        local cfg=f.config.Ordering
        local attrs={DynamicTank=cfg.Tanks,DynamicHealer=cfg.Healers,DynamicFirstDps=math.min(cfg.Casters,cfg.Hunters,cfg.Melee)}
        for id=1,12 do attrs["DynamicClassOrder"..id]=all[id];attrs["DynamicDpsClassOrder"..id]=dps[id] end
        for _,s in ipairs(catalog.Specs) do
            local id=s.SpecId
            attrs["DynamicSpecClass"..id]=s.ClassId
            attrs["DynamicSpecRole"..id]=s.Type==catalog.Type.Tank and "TANK" or s.Type==catalog.Type.Healer and "HEALER" or "DAMAGER"
            attrs["DynamicSpecOrder"..id]=cfg[catalog:SpecTypeKey(s.Type)]
            attrs["DynamicSpecPriority"..id]=priorities[id]
        end
        local manager={GetAttribute=function(_,k) return attrs[k] end}
        for _,top in ipairs({false,true}) do
            f.config.Miscellaneous.PlayerRoleSort=top and "Top" or "None"
            attrs.DynamicPlayerRoleTop=top
            for _,reverse in ipairs({false,true}) do
                f.reverse=reverse
                for _,mode in ipairs({"None","Top","Middle","Bottom"}) do
                    f.playerMode=mode
                    local normal,restricted={},{}
                    for i,u in ipairs(tokens) do normal[i]=u;restricted[i]=key(manager,assigned,classes,known,u,"player") end
                    table.sort(normal,f.c:SortFunction(normal))
                    orderBy(restricted,"Role",reverse,mode,"player")
                    for i,u in ipairs(normal) do eq(restricted[i].Unit,u) end
                end
            end
        end
    end
end)

test('Suite AceGUI checkbox and slider heights follow wrapped labels and shrink on reuse',function()
    local function region(value)
        local t={text=value,width=200,height=0}
        function t:ClearAllPoints() end
        function t:SetPoint(_,_,_,x,y) self.x=x;self.y=y end
        function t:SetWidth(w) self.width=w end
        function t:SetHeight(h) self.height=h end
        function t:GetText() return self.text end
        function t:SetText(v) self.text=v end
        function t:GetStringHeight() return math.ceil(#(self.text or "")*7/math.max(1,self.width))*14 end
        return t
    end
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceGUI-3.0/widgets/"
        local align=aceSlice(path.."AceGUIWidget-CheckBox.lua","local function AlignImage","--[[-----------------------------------------------------------------------------\nScripts",
            "","return AlignImage")
        local check={frame={width=170},text=region(string.rep("Localized checkbox ",8)),desc=region(string.rep("Description ",6)),
            checkbg={GetWidth=function() return 24 end,GetHeight=function() return 24 end},
            image={GetTexture=function() return nil end,GetWidth=function() return 16 end},
            SetHeight=function(self,h) self.height=h end}
        align(check)
        eq(check.text.width,144);assert(check.text.height>18)
        assert(check.desc.y < -check.text.height)
        assert(check.height>=-check.desc.y+check.desc.height)
        local narrow=check.height
        align(check,500);assert(check.height<narrow)
        check.image.GetTexture=function() return 1 end
        align(check,170);eq(check.text.width,126)
        check.text.text="Short";check.desc.text=""
        align(check,500);eq(check.height,24)
        local methods=aceSlice(path.."AceGUIWidget-Slider.lua","local function Finite(value)","local SliderBackdrop",
            "local min,max,floor=math.min,math.max,math.floor","return methods")
        local slider={frame={width=170},label=region(""),SetHeight=function(self,h) self.height=h end}
        methods.SetLabel(slider,string.rep("Localized slider ",8))
        assert(slider.height>48);eq(slider.alignoffset,slider.label.height+10)
        local tall=slider.height
        methods.OnWidthSet(slider,500);assert(slider.height<tall)
        methods.SetLabel(slider,"Short");eq(slider.height,48);eq(slider.alignoffset,26)
    end
end)

test('Suite AceGUI color labels reserve height for narrow menus and reset on reuse',function()
    for _,dir in ipairs(aceDirectories) do
        local methods=aceSlice(dir.."/AceGUI-3.0/widgets/AceGUIWidget-ColorPicker.lua","local function LayoutLabel(self, width)","--[[-----------------------------------------------------------------------------\nConstructor",
            "","return methods")
        local label={text="",width=1,height=0}
        function label:SetWidth(w) self.width=w end
        function label:SetHeight(h) self.height=h end
        function label:SetText(t) self.text=t end
        function label:GetStringHeight() return math.ceil(#self.text*7/math.max(1,self.width))*14 end
        local o={text=label,frame={width=170},SetHeight=function(self,h) self.height=h end}
        methods.SetLabel(o,string.rep("Long translated color label ",5))
        eq(label.width,147);assert(o.height>24)
        local tall=o.height
        methods.OnWidthSet(o,500);assert(o.height<tall)
        methods.SetLabel(o,nil);eq(o.height,24)
    end
end)

test('Suite AceGUI pullout rows use actual heights and stable sequence',function()
    for _,dir in ipairs(aceDirectories) do
        local layout=aceSlice(dir.."/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua","local function LayoutItems(self, show)","-- exported\n    local function AddItem",
            "local min,max=math.min,math.max","return LayoutItems")
        local function frame(h)
            local f={height=h,points={}}
            function f:GetHeight() return self.height end
            function f:SetHeight(v) self.height=v end
            function f:ClearAllPoints() self.points={} end
            function f:SetPoint(p,_,_,_,y) self.points[p]=y or 0 end
            return f
        end
        local o={items={},frame=frame(0),itemFrame=frame(0),maxHeight=65}
        for _,h in ipairs({17,31,17}) do
            o.items[#o.items+1]={frame=frame(h),Show=function(self) self.shown=true end}
        end
        layout(o,true)
        eq(o.items[1].frame.points.TOPLEFT,-2)
        eq(o.items[2].frame.points.TOPLEFT,-20)
        eq(o.items[3].frame.points.TOPLEFT,-52)
        eq(o.itemFrame.height,76);eq(o.frame.height,65)
        for _,item in ipairs(o.items) do eq(item.shown,true) end
        o.maxHeight=200;layout(o,false);eq(o.frame.height,110)
        o.items={};layout(o,false);eq(o.itemFrame.height,8);eq(o.frame.height,42)
    end
end)

test('Suite AceGUI button captions wrap at allocated width and retain auto-width',function()
    for _,dir in ipairs(aceDirectories) do
        local methods=aceSlice(dir.."/AceGUI-3.0/widgets/AceGUIWidget-Button.lua","local function LayoutText(self, width)","--[[-----------------------------------------------------------------------------\nConstructor",
            "","return methods")
        local text={text="",width=0}
        function text:SetText(t) self.text=t end
        function text:SetWidth(w) self.width=w end
        function text:SetHeight(h) self.height=h end
        function text:GetStringWidth() return #self.text*7 end
        function text:GetStringHeight() return math.ceil(self:GetStringWidth()/math.max(1,self.width))*14 end
        local o={text=text,frame={width=170}}
        function o:SetHeight(h) self.height=h end
        function o:SetWidth(w) self.frame.width=w;methods.OnWidthSet(self,w) end
        methods.SetText(o,string.rep("Long button caption ",5))
        assert(o.height>24);eq(text.width,140)
        local tall=o.height;methods.OnWidthSet(o,500);assert(o.height<tall)
        methods.SetAutoWidth(o,true);eq(o.frame.width,text:GetStringWidth()+30);eq(o.height,24)
        methods.SetAutoWidth(o,false);o:SetWidth(170);methods.SetText(o,"Short");eq(o.height,24)
    end
end)

test('Suite AceGUI section headings and inline group titles reserve wrapped height',function()
    local function region()
        local o={width=0,height=0,text=""}
        function o:SetWidth(w) self.width=w end
        function o:SetHeight(h) self.height=h end
        function o:SetText(t) self.text=t end
        function o:GetText() return self.text end
        function o:GetStringWidth() return #self.text*7 end
        function o:GetStringHeight() return math.ceil(self:GetStringWidth()/math.max(1,self.width))*14 end
        return o
    end
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceGUI-3.0/widgets/"
        local heading=aceSlice(path.."AceGUIWidget-Heading.lua","local function LayoutHeading(self, width)","--[[-----------------------------------------------------------------------------\nConstructor",
            "","return methods")
        local o={frame={width=170},label=region(),left={SetPoint=function() end},right={Show=function() end,Hide=function() end},
            SetHeight=function(self,h) self.height=h end}
        heading.SetText(o,string.rep("Translated heading ",6))
        assert(o.height>18);eq(o.label.width,138)
        local tall=o.height;heading.OnWidthSet(o,500);assert(o.height<tall)
        heading.SetText(o,"");eq(o.height,18)
        local group=aceSlice(path.."AceGUIContainer-InlineGroup.lua","local function LayoutTitle(self, width)","--[[-----------------------------------------------------------------------------\nConstructor",
            "","return methods")
        local g={frame={width=170,height=100},titletext=region(),content=region(),border={SetPoint=function(self,_,_,_,_,y) self.y=y end}}
        function g:SetHeight(h) self.frame.height=h;group.OnHeightSet(self,h) end
        group.SetTitle(g,string.rep("Long group title ",6))
        assert(g.titleHeight>18);eq(g.border.y,1-g.titleHeight);eq(g.content.height,60)
        group.LayoutFinished(g,nil,80);eq(g.frame.height,80+g.titleHeight+22);eq(g.content.height,80)
        g.frame.width=500;group.OnWidthSet(g,500);eq(g.content.width,480);eq(g.content.height,80)
        group.SetTitle(g,"");eq(g.titleHeight,18);eq(g.frame.height,120)
        g.noAutoHeight=true;group.SetTitle(g,string.rep("Long group title ",15));eq(g.frame.height,120)
    end
end)

test('ATT ability editor measures localized rows and reserves order button space',function()
    local layout=aceSlice("ATT/ATT.lua","local function LayoutAbilityRow(button, width, orderbtn)","local function CreateListButton(parent,index)","","return LayoutAbilityRow")
    local label={text="",width=1}
    function label:SetWidth(w) self.width=w end
    function label:SetHeight(h) self.height=h end
    function label:GetStringHeight() return math.ceil(#self.text*7/math.max(1,self.width))*14 end
    local b={Text=label,SetHeight=function(self,h) self.height=h end,SetHitRectInsets=function(self,_,r) self.hit=r end}
    local order={ClearAllPoints=function() end,SetPoint=function(self,_,_,_,x) self.x=x end}
    label.text=string.rep("Localized ability ",8)
    local h=layout(b,252,order)
    eq(label.width,154);eq(order.x,160);eq(b.hit,-156);assert(h>32);eq(b.height,h)
    assert(2+24+order.x+62<=252)
    local pvpHeight=layout(b,250)
    eq(label.width,218);assert(pvpHeight<h)
    label.text="Short"
    eq(layout(b,252,order),32);eq(b.height,32)
end)

test('ATT preserves a valid selected specialization when reselecting class and normalizes saved IDs',function()
    local a={specs={MAGE={62,63,64},WARRIOR={71,72,73}},specOwner={[62]="MAGE",[63]="MAGE",[64]="MAGE",[71]="WARRIOR",[72]="WARRIOR",[73]="WARRIOR"}}
    local db={classSelected="MAGE",specSelected="63"}
    local src=read("ATT/ATT.lua")
    local first=assert(src:find("            local specs = A.specs[value]",1,true))
    local last=assert(src:find("            ATT:UpdateScrollBar()",first,true))
    local choose=assert(loadstring("local A,db,value=...\n"..src:sub(first,last-1)))
    choose(a,db,"MAGE");eq(db.specSelected,"63")
    choose(a,db,"WARRIOR");eq(db.specSelected,"71")
    choose(a,db,"UNKNOWN");eq(db.classSelected,"WARRIOR")
    db.specSelected="63";choose(a,db,"WARRIOR");eq(db.specSelected,"71")
    first=assert(src:find('    if not A.specs[db.classSelected]',1,true))
    last=assert(src:find("\nend",first,true))
    local normalize=assert(loadstring("local A,db=...\n"..src:sub(first,last-1)))
    db.classSelected="MAGE";db.specSelected=63;normalize(a,db);eq(db.specSelected,"63")
    db.specSelected=71;normalize(a,db);eq(db.specSelected,"62")
    db.classSelected="UNKNOWN";normalize(a,db);eq(db.classSelected,"WARRIOR");eq(db.specSelected,"71")
end)

test('ATT slider sync is silent and user changes clamp and snap to step',function()
    local path="ATT/libs/LibATTSimpleOptions.lua"
    local sync,set,changed=aceSlice(path,"local function Finite(value)","function panelMeta:MakeSlider(...)","","return slider_SyncValue,slider_SetValue,slider_OnValueChanged")
    local o={attStep=.05,native=1,value=1,callbacks=0,min=.05,max=2,currentTextFunc=tostring}
    o.currentText={SetText=function(self,v) self.text=v end}
    local native={SetValue=function(self,v) self.native=v;changed(self,v) end}
    setmetatable(o,{__index=native})
    function o:GetMinMaxValues() return self.min,self.max end
    function o:GetValue() return self.native end
    function o.changeFunc(v) o.callbacks=o.callbacks+1;o.applied=v end
    o.SetValue=set
    eq(sync(o,1.237),true);eq(o.value,1.25);eq(o.currentText.text,"1.25");eq(o.callbacks,0)
    changed(o,1.25);eq(o.callbacks,0)
    changed(o,99);eq(o.value,2);eq(o.applied,2);eq(o.callbacks,1)
    set(o,0/0);set(o,math.huge);eq(o.value,2);eq(o.callbacks,1)
    set(o,-1);eq(o.value,.05);eq(o.callbacks,2)
    o.min=-140;o.max=140;o.attStep=1
    sync(o,-2.6);eq(o.value,-3);eq(o.callbacks,2)
    changed(o,3.7);eq(o.value,4);eq(o.callbacks,3)
end)

test('ATT panel refresh reads registered controls without writing profile values',function()
    local path="ATT/libs/LibATTSimpleOptions.lua"
    local refresh=aceSlice(path,"local function RefreshControl(control)","local function panel_okay(self)",
        "local panelMeta={}","end; return panelMeta.Refresh,RefreshControl")
    local selected="FIRE"
    local control={getCurrent=function() return selected end,getFunc=function() error("must prefer getCurrent") end,
        SyncValue=function(self,v) self.value=v end,SetValue=function() error("must not write") end}
    local other={getFunc=function() return false end,SyncValue=function(self,v) self.value=v end}
    local ignored={getFunc=function() error("unmanaged control") end,SetValue=function() error("must not write") end}
    local panel={controls={[control]=true,[other]=true,[ignored]=true},refreshFunc=function(self) self.refreshed=true end}
    refresh(panel);eq(control.value,"FIRE");eq(other.value,false);eq(panel.refreshed,true)
    panel.controls[control]=nil;selected="ARCANE";refresh(panel);eq(control.value,"FIRE")
    local src=read(path)
    assert(src:find("function panelMeta:UpdateToggle()\n    -- Only this panel",1,true))
end)

test('ATT dropdown and toggle reconcile normalized settings after user callbacks',function()
    local path="ATT/libs/LibATTSimpleOptions.lua"
    local src=read(path)
    local f=assert(src:find("local function RefreshControl(control)",1,true))
    local e=assert(src:find("\ndo\n",f,true))
    local prefix=src:sub(f,e-1)
    local sync,set=aceSlice(path,"local function dropDown_SyncValue(self, value)","local helper__num",
        "local ATT_MSA_DropDownMenu_SetSelectedValue=function(self,v) self.label=v end\n"..prefix,"return dropDown_SyncValue,dropDown_SetValue")
    local selected="FIRE";local o={getCurrent=function() return selected end}
    o.SyncValue=sync;o.changeFunc=function(v) if v=="ARCANE" then selected=v end end
    set(o,"INVALID");eq(o.value,"FIRE");eq(o.label,"FIRE")
    set(o,"ARCANE");eq(o.value,"ARCANE");eq(o.label,"ARCANE")
    local toggleSync,toggleSet=aceSlice(path,"local function toggle_SyncValue(self, value)","local function toggle_OnClick(self)",prefix,"return toggle_SyncValue,toggle_SetValue")
    local t={getFunc=function() return false end,SetChecked=function(self,v) self.checked=v end,changeFunc=function() end}
    t.SyncValue=toggleSync;toggleSet(t,true);eq(t.value,false);eq(t.checked,false)
end)

test('ATT main options grid reserves translated labels, value row and editor spacing',function()
    local globals={}
    local layout=aceSlice("ATT/ATT.lua","local function MeasureOptionLabel(label, width)","function ATT:CreateOptions()","local _G=...","return LayoutMainOptions",globals)
    local function region(text,h)
        local r={text=text,height=h or 0,points={}}
        function r:SetWidth(w) self.width=w end
        function r:SetHeight(h) self.height=h end
        function r:GetHeight() return self.height end
        function r:GetStringHeight() return math.ceil(#self.text*7/math.max(1,self.width))*14 end
        function r:SetWordWrap() end
        function r:SetNonSpaceWrap() end
        function r:SetJustifyH() end
        function r:SetJustifyV() end
        function r:ClearAllPoints() self.points={} end
        function r:SetPoint(point,relative,relativePoint,x,y) self.points[point]={x=x,y=y,relative=relative,relativePoint=relativePoint} end
        return r
    end
    local function control(name,text,isSlider)
        local o=region("",isSlider and 17 or 26)
        function o:GetName() return name end
        function o:SetHitRectInsets(l,r,t,b) self.hit={l,r,t,b} end
        globals[name.."Text"]=region(text)
        if isSlider then
            globals[name.."Low"]=region("Minimum")
            globals[name.."High"]=region("Maximum")
            o.currentText=region("0.05")
        end
        return o
    end
    local canvas={}
    local a=control("a",string.rep("Long translated toggle ",9))
    local b=control("b","Short")
    local c=control("c","Sparse third column")
    local s1=control("s1",string.rep("Translated slider ",7),true)
    local s2=control("s2","Size",true)
    local s3=control("s3","Offset",true)
    local function top(o) return -o.points.TOPLEFT.y end
    local offset=layout(canvas,{{a,b},{[3]=c}},{{s1,s2},{s3}})
    eq(top(a),top(b));assert(top(c)>=top(a)+globals.aText.height+12)
    eq(c.points.TOPLEFT.x,385);assert(a.hit[4]<0)
    eq(top(s1),top(s2))
    local s1Bottom=top(s1)+s1:GetHeight()-s1.currentText.points.TOP.y+s1.currentText.height
    assert(top(s3)-globals.s3Text.height-4>s1Bottom)
    local s3Bottom=top(s3)+s3:GetHeight()-s3.currentText.points.TOP.y+s3.currentText.height
    assert(433+offset>=s3Bottom+24)
    globals.aText.text="Short";globals.s1Text.text="Short"
    local shortOffset=layout(canvas,{{a,b},{[3]=c}},{{s1,s2},{s3}})
    assert(shortOffset<=offset);eq(a.hit[4],0)
end)

test('ATT modal scale fits available panel without enlarging native dialog',function()
    local scale=aceSlice("ATT/ATT.lua","local function DialogScale(","local function openDialog(","","return DialogScale")
    eq(scale(370,350,580,600),1)
    eq(scale(370,350,394,374),1)
    eq(scale(370,350,209,600),.5)
    eq(scale(370,350,580,199),.5)
    eq(scale(370,350,0,0),1)
end)

test('ATT modal list measures variable rows and reserves footer and header space',function()
    local path="ATT/ATT.lua"
    local src=read(path)
    local a=assert(src:find("local function LayoutAbilityRow",1,true))
    local b=assert(src:find("local function CreateListButton",a,true))
    local prefix=src:sub(a,b-1)
    local function region(text)
        local f={text=text or "",width=1,points={}}
        function f:SetWidth(w) self.width=w end
        function f:SetHeight(h) self.height=h end
        function f:SetSize(w,h) self.width=w;self.height=h end
        function f:GetWidth() return self.width end
        function f:GetStringHeight() return math.ceil(#self.text*7/math.max(1,self.width))*14 end
        function f:SetPoint(p,relative,relativePoint,x,y) self.points[p]={x=x,y=y} end
        function f:ClearAllPoints() self.points={} end
        function f:SetJustifyH() end
        function f:SetJustifyV() end
        function f:SetFont() end
        function f:SetWordWrap() end
        function f:SetNonSpaceWrap() end
        function f:SetHitRectInsets(l,r,t,b) self.hit={l,r,t,b} end
        function f:SetScrollChild(c) self.child=c end
        return f
    end
    local body,layout=aceSlice(path,"local function CreateDialogBody(dialog, scroll)","local function LayoutProfileToggle",
        prefix.."\nlocal CreateFrame=...;local GameFontNormal={GetFont=function() return 'font' end}",
        "return CreateDialogBody,LayoutDialogOption",function() return region() end)
    local dialog=region();dialog.width=370;dialog.attBodyTop=87
    local scroll,child=body(dialog,true)
    eq(scroll.points.TOPLEFT.y,-87);eq(scroll.points.BOTTOMRIGHT.y,42);eq(scroll.points.BOTTOMRIGHT.x,-38)
    eq(child.width,320);eq(scroll.child,child)
    local first=region();first.Text=region(string.rep("Localized medallion ",12))
    local second=region();second.Text=region("Short")
    local offset=layout(first,child,0);assert(offset>32);eq(first.Text.width,288)
    local total=layout(second,child,offset)
    eq(second.points.TOPLEFT.y,-offset);eq(total,offset+32)
    eq(first.hit[2],-290)
    local editor=body(dialog,false);eq(editor.points.TOPLEFT.y,-87);eq(editor.points.BOTTOMRIGHT.y,42)
end)

test('ATT scoped ability dialogs reject profile and specialization changes',function()
    local matches=aceSlice("ATT/ATT.lua","local function DialogScopeMatches(","local function LayoutDialogToggle(","","return DialogScopeMatches")
    local first,second={},{}
    eq(matches({},first,"63"),true)
    local dialog={attProfile=first,attSpec="63"}
    eq(matches(dialog,first,63),true)
    eq(matches(dialog,first,"64"),false)
    eq(matches(dialog,second,"63"),false)
end)

test('ATT priority dialog measures title, slider and alerts before positioning footer',function()
    local path="ATT/ATT.lua"
    local globals={}
    local src=read(path)
    local a=assert(src:find("local function MeasureOptionLabel",1,true))
    local b=assert(src:find("local function LayoutMainOptions",a,true))
    local layout=aceSlice(path,"local function LayoutDialogToggle(","function ATT:UpdateScrollBar()",
        "local _G=...\n"..src:sub(a,b-1),"return LayoutPriorityDialog",globals)
    local function region(text,h)
        local r={text=text or "",height=h or 0,points={}}
        function r:SetWidth(w) self.width=w end
        function r:GetWidth() return self.width end
        function r:SetHeight(h) self.height=h end
        function r:GetHeight() return self.height end
        function r:GetStringHeight() return math.ceil(#self.text*7/math.max(1,self.width))*14 end
        function r:SetWordWrap() end
        function r:SetNonSpaceWrap() end
        function r:SetJustifyH() end
        function r:SetJustifyV() end
        function r:ClearAllPoints() self.points={} end
        function r:SetPoint(p,relative,relativePoint,x,y) self.points[p]={x=x,y=y} end
        function r:SetHitRectInsets(l,r,t,b) self.hit={l,r,t,b} end
        return r
    end
    local dialog=region("",250);dialog.width=340
    dialog.attFit=function() dialog.fitted=true end
    local title=region(string.rep("Long localized ability ",12))
    local slider=region("",17);slider.currentText=region("10")
    function slider:GetName() return "order" end
    globals.orderText=region("Order");globals.orderLow=region("1");globals.orderHigh=region("10")
    local sound=region("",24);function sound:GetName() return "sound" end
    local text=region("",24);function text:GetName() return "text" end
    globals.soundText=region(string.rep("Sound alert ",9));globals.textText=region("Text alert")
    layout(dialog,title,slider,sound,text)
    assert(-slider.points.TOP.y-globals.orderText.height-4>=12+title.height+12)
    local valueBottom=-slider.points.TOP.y+slider.height-slider.currentText.points.TOP.y+slider.currentText.height
    assert(-sound.points.TOPLEFT.y>=valueBottom+12)
    assert(-text.points.TOPLEFT.y>=-sound.points.TOPLEFT.y+globals.soundText.height+11)
    assert(dialog.height>=-text.points.TOPLEFT.y+24+42);eq(dialog.fitted,true)
end)

test('ATT footer action rows reserve wrapped captions and maintain column bounds',function()
    local path="ATT/ATT.lua"
    local src=read(path)
    local a=assert(src:find("local function MeasureOptionLabel",1,true))
    local b=assert(src:find("local function LayoutMainOptions",a,true))
    local layout,fit=aceSlice(path,"local function FitActionButton(","function ATT:CreateAbilityEditor()",src:sub(a,b-1),"return LayoutActionRows,FitActionButton")
    local function button(text)
        local label={text=text}
        function label:SetWidth(w) self.width=w end
        function label:SetHeight(h) self.height=h end
        function label:SetWordWrap() end
        function label:SetNonSpaceWrap() end
        function label:GetStringHeight() return math.ceil(#self.text*7/self.width)*14 end
        function label:ClearAllPoints() end
        function label:SetPoint() end
        function label:SetJustifyH() end
        function label:SetJustifyV() end
        local o={}
        function o:GetFontString() return label end
        function o:SetSize(w,h) self.width=w;self.height=h end
        function o:ClearAllPoints() end
        function o:SetPoint(p,rel,rp,x,y) self.x=x;self.y=y end
        return o
    end
    local a,b,c,d,e=button(string.rep("Localized action ",6)),button("Test"),button("Profile"),button("Custom"),button("Visibility")
    local bottom=layout({},{{a,b,c,d},{e}},734)
    assert(a.height>30);eq(b.height,30);eq(a.y,b.y)
    eq(d.x,444);assert(d.x+d.width<=580)
    eq(e.y,a.y-a.height-11);eq(bottom,-e.y+e.height+11)
    eq(fit(b,116,30),30);eq(b.width,116)
end)

test('AceGUI dropdown item types are anonymous and discard stale pooled state across three libraries',function()
    local previousCreate=CreateFrame
    local function noop() end
    local function region()
        return setmetatable({scripts={},SetScript=function(self,event,fn) self.scripts[event]=fn end,
            CreateFontString=function() return region() end,CreateTexture=function() return region() end,
            SetParent=function(self,p) self.parent=p end,
            Hide=function(self) self.hidden=true end,Show=function(self) self.hidden=false end},
            {__index=function(_,k) if k:match("^Set") or k=="ClearAllPoints" then return noop end end})
    end
    local created={}
    CreateFrame=function(kind,name)
        eq(kind,"Button");eq(name,nil)
        local f=region();created[#created+1]=f;return f
    end
    for _,entry in ipairs(dropdownPaths) do
        local previous=_G[entry[2]]
        local constructors,registry={},{}
        local ace={RegisterWidgetType=function(_,kind,ctor) constructors[kind]=ctor end,RegisterAsWidget=noop,
            GetNextWidgetNum=function() return 1 end}
        _G[entry[2]]=setmetatable({NewLibrary=function() return registry end},{__call=function() return ace end})
        local path=entry[1]:gsub("DropDown.lua$","DropDown-Items.lua")
        load(path)
        eq(registry.GetItemBase().version,3000)
        local seen={}
        for _,kind in ipairs({"Header","Execute","Toggle","Menu","Separator"}) do
            local item=assert(constructors["Dropdown-Item-"..kind])()
            assert(not seen[item.frame]);seen[item.frame]=true
            item.pullout={};item.parent={};item.specialOnEnter=noop;item.specialOnLeave=noop
            local closed=0
            if kind=="Menu" then
                item:CloseMenu()
                item:SetMenu({type="Dropdown-Pullout",Close=function() closed=closed+1 end})
            end
            item:OnRelease()
            eq(item.pullout,nil);eq(item.parent,nil);eq(item.specialOnEnter,nil);eq(item.specialOnLeave,nil)
            eq(item.frame.parent,nil);eq(item.frame.hidden,true)
            if kind=="Menu" then
                eq(closed,1);eq(item.submenu,nil);item:CloseMenu();eq(closed,1)
            end
        end
        _G[entry[2]]=previous
    end
    eq(#created,15)
    CreateFrame=previousCreate
end)

test('AceGUI scroll containers clamp offsets, agree on wheel direction and cancel pooled updates',function()
    for _,dir in ipairs(aceDirectories) do
        local methods=aceSlice(dir.."/AceGUI-3.0/widgets/AceGUIContainer-ScrollFrame.lua",
            "local function Finite(value)","--[[-----------------------------------------------------------------------------\nConstructor",
            "local min,max,floor=math.min,math.max,math.floor;local FixScrollOnUpdate=function() end","return methods")
        local function region(height)
            local o={height=height,points={},scripts={}}
            function o:GetHeight() return self.height end
            function o:SetHeight(h) self.height=h end
            function o:ClearAllPoints() self.points={} end
            function o:SetPoint(p,x,y) self.points[p]={x=x,y=y} end
            function o:SetScript(event,fn) self.scripts[event]=fn end
            function o:Hide() self.shown=false end
            function o:Show() self.shown=true end
            return o
        end
        local o={localstatus={},scrollframe=region(100),content=region(300),scrollbar=region(0),layouts=0}
        for k,v in pairs(methods) do o[k]=v end
        o.content.original_width=200
        function o:DoLayout() self.layouts=self.layouts+1 end
        function o.scrollbar:SetValue(v) self.value=v;o:SetScroll(v) end
        o:OnAcquire();o:FixScroll()
        eq(o.scrollBarShown,true);eq(o.content.width,180)
        o:MoveScroll(-1);eq(o.localstatus.offset,45)
        o:MoveScroll(-1);eq(o.localstatus.offset,90)
        o:MoveScroll(1);eq(o.localstatus.offset,45)
        o:MoveScroll(0);eq(o.localstatus.offset,45)
        o:SetScroll(1500);eq(o.localstatus.offset,200);eq(o.localstatus.scrollvalue,1000)
        o:SetScroll(0/0);eq(o.localstatus.offset,0)
        o:SetScroll(math.huge);eq(o.localstatus.offset,0)
        o:SetScroll(1000);o.content.height=150;o:FixScroll();eq(o.localstatus.offset,50)
        o.content.height=101;o:FixScroll();eq(o.localstatus.offset,0);eq(o.scrollBarShown,nil);eq(o.content.width,200)
        o:LayoutFinished(nil,300);eq(o.content.height,320);assert(o.scrollframe.scripts.OnUpdate)
        local external={offset=77,scrollvalue=350};o:SetStatusTable(external)
        o:OnRelease();eq(o.scrollframe.scripts.OnUpdate,nil);eq(o.status,nil);eq(o.released,true)
        eq(external.offset,77);eq(external.scrollvalue,350)
        local layouts=o.layouts;o:FixScroll();o:MoveScroll(-1);o:LayoutFinished(nil,999)
        eq(o.layouts,layouts);eq(o.content.height,nil)
        -- A reused frame receives fresh content geometry from the layout.
        o.content.height=300;o:OnAcquire();eq(o.released,nil);eq(o.localstatus.offset,0)
        o.content.height=nil;o:FixScroll();eq(o.localstatus.offset,0);eq(o.scrollBarShown,nil)
        o.content.height=300;o.scrollframe.height=0/0;o:SetScroll(500);eq(o.localstatus.offset,0)
    end
end)

test('AceConfigDialog hidden panel cleanup leaves independent standalone windows open',function()
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua"
        local frame={closing={},apps={},closeAllOverride={},hiddenPanels={},SetScript=function(self,_,fn) self.update=fn end}
        local dialog={frame=frame,OpenFrames={}}
        local standalone={Hide=function() error("unrelated window closed") end}
        dialog.OpenFrames.demo=standalone
        local refresh=aceSlice(path,"local function RefreshOnUpdate(this)","-- Upgrade the OnUpdate script",
            "local AceConfigDialog=...;local emptyTbl={}","return RefreshOnUpdate",dialog)
        local clear=aceSlice(path,"local function ClearBlizPanel(widget, event)","--- Add an option table",
            "local AceConfigDialog,RefreshOnUpdate=...","return ClearBlizPanel",dialog,refresh)
        local function panel(visible)
            return {visible=visible,releases=0,IsVisible=function(self) return self.visible end,
                ReleaseChildren=function(self) self.releases=self.releases+1 end}
        end
        local hidden,shown,later=panel(false),panel(true),panel(false)
        hidden.ReleaseChildren=function(self) self.releases=self.releases+1;clear(later) end
        clear(hidden);clear(shown)
        eq(next(frame.closing),nil);eq(frame.update,refresh)
        refresh(frame);eq(hidden.releases,1);eq(shown.releases,0);eq(later.releases,0)
        eq(dialog.OpenFrames.demo,standalone);eq(frame.update,refresh)
        frame.update(frame);eq(later.releases,1);eq(frame.update,nil)
    end
end)

test('AceConfigDialog opening root clears stale base path and nested title follows actual group',function()
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua"
        local leaf={name="Leaf",type="group",args={}}
        local options={name="Root",type="group",args={parent={name="Parent",type="group",args={leaf=leaf}}}}
        local function widget(kind)
            local o={type=kind,user={basepath={"stale"}}}
            function o:ReleaseChildren() end
            function o:SetUserData(k,v) self.user[k]=v end
            function o:SetTitle(v) self.title=v end
            function o:SetStatusTable() end
            function o:SetCallback() end
            return o
        end
        local dialog={OpenFrames={},frame={},GetStatusTable=function() return {} end,FeedGroup=function() end}
        local reg={GetOptionsTable=function() return function() return options end end}
        local gui={Create=function() return widget("Frame") end}
        local getSub=aceSlice(path,"local function GetSubOption(group, key)","--Option member type definitions", "", "return GetSubOption")
        aceSlice(path,"function AceConfigDialog:Open(appName, container, ...)","-- convert pre-39",
            "local AceConfigDialog,reg,gui,GetSubOption=...;local function RegisterEscapeFrame() end;local old_CloseSpecialWindows=true;local MAJOR='AceConfigDialog-3.0';local tinsert,format=table.insert,string.format;local function new() return {} end;local function del() end;local function copy(t) local r={} for k,v in pairs(t) do r[k]=v end return r end;local function GetOptionsMemberValue(_,option) return option.name end;local FrameOnClose=function() end",
            "",dialog,reg,gui,getSub)
        local panel=widget("BlizOptionsGroup")
        dialog:Open("demo",panel,"parent","leaf");eq(panel.title,"Root - Leaf");eq(panel.user.basepath[2],"leaf")
        dialog:Open("demo",panel);eq(panel.user.basepath,nil);eq(panel.title,"Root")
        dialog:Open("demo","parent");eq(dialog.OpenFrames.demo.user.basepath[1],"parent")
        dialog:Open("demo");eq(dialog.OpenFrames.demo.user.basepath,nil)
    end
end)

test('AceGUI core retains reentrant focus and rejects releasing or pooled widgets',function()
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceGUI-3.0/AceGUI-3.0.lua"
        local ace={objPools={EditBox={}}}
        local helpers=aceSlice(path,"local function isInactive(widget)","-------------------\n-- API Functions --", "local AceGUI=...", "return isInactive",ace)
        aceSlice(path,"function AceGUI:IsReleasing(widget)","-------------\n-- Widgets --",
            "local AceGUI,isInactive=...;local function safecall(fn,...) if fn then return fn(...) end end","",ace,helpers)
        local a,b,c={type="EditBox"},{type="EditBox"},{type="EditBox"}
        local clears=0
        function a:ClearFocus() clears=clears+1;ace:SetFocus(c) end
        ace:SetFocus(a);ace:ClearFocus();eq(ace.FocusedWidget,c);eq(clears,1)
        ace:SetFocus(a);ace:SetFocus(b);eq(ace.FocusedWidget,c);eq(clears,2)
        c.isQueuedForRelease=true;ace:ClearFocus();ace:SetFocus(c);eq(ace.FocusedWidget,nil)
        c.isQueuedForRelease=nil;ace.objPools.EditBox[c]=true;ace:SetFocus(c);eq(ace.FocusedWidget,nil)
        ace:SetFocus(b);ace:SetFocus(nil);eq(ace.FocusedWidget,nil)
    end
end)

test('AceGUI core detaches release batches and allows callback removal',function()
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceGUI-3.0/AceGUI-3.0.lua"
        local ace={WidgetBase={},WidgetContainerBase={},objPools={Button={}}}
        local inactive,detach=aceSlice(path,"local function isInactive(widget)","-------------------\n-- API Functions --", "local AceGUI=...", "return isInactive,detachChild",ace)
        aceSlice(path,"function AceGUI:IsReleasing(widget)","-----------\n-- Focus --", "local AceGUI,isInactive=...", "",ace,inactive)
        aceSlice(path,"do\n\tlocal WidgetBase = AceGUI.WidgetBase","------------------\n-- Widget API",
            "local AceGUI,isInactive,detachChild=...;local tinsert=table.insert;local function safecall(fn,...) if fn then return true,fn(...) end end","",ace,inactive,detach)
        local methods=ace.WidgetContainerBase
        local parent=setmetatable({children={},events={}},{__index=methods})
        local a,b,c={type="Button",parent=parent},{type="Button",parent=parent},{type="Button",parent=parent}
        local releases={}
        function ace:Release(child)
            assert(not releases[child],"duplicate release")
            releases[child]=true;self.objPools.Button[child]=true;detach(child);child.parent=nil
            if child==a then parent:ReleaseChildren();parent.children[1]=c end
        end
        parent.children={a,b}
        parent:ReleaseChildren()
        eq(releases[a],true);eq(releases[b],true);eq(#parent.children,1);eq(parent.children[1],c)
        parent:ReleaseChildren();eq(releases[c],true);eq(#parent.children,0)
        parent.children={a};parent:ReleaseChildren();eq(#parent.children,0)
        local d,e={type="Button"},{type="Button"};parent.isQueuedForRelease=true
        parent:AddChild(d);parent:AddChildren(e);eq(releases[d],true);eq(releases[e],true);eq(#parent.children,0)
        local calls=0;parent:SetCallback("OnValueChanged",function() calls=calls+1 end)
        parent:Fire("OnValueChanged");eq(calls,1)
        parent:SetCallback("OnValueChanged",nil);parent:Fire("OnValueChanged");eq(calls,1);eq(parent.events.OnValueChanged,nil)
    end
end)

test('AceDB profile copy resets each loaded namespace once and preserves source tables',function()
    for _,dir in ipairs(aceDirectories) do
        local path=dir.."/AceDB-3.0/AceDB-3.0.lua"
        local src=read(path)
        local a=assert(src:find("local function copyTable(src, dest)",1,true))
        local b=assert(src:find("-- Called to add defaults",a,true))
        local methods=aceSlice(path,"function DBObjectLib:CopyProfile(name, silent)","--- Resets the entire database",
            "local DBObjectLib={}\n"..src:sub(a,b-1),"return DBObjectLib")
        local reset=methods.ResetProfile
        local resets={}
        methods.ResetProfile=function(db,...) resets[db]=(resets[db] or 0)+1;return reset(db,...) end
        local function db(profiles)
            local o={keys={profile="Active"},profiles=profiles,profile=profiles.Active,sv={},events={}}
            o.callbacks={Fire=function(_,event,owner,name) eq(owner,o);o.events[#o.events+1]={event,name} end}
            return o
        end
        local root=db({Active={old=true},Source={nested={value=7}}})
        local child=db({Active={old=true},Source={nested={value=8}}})
        local absent=db({Active={old=true}})
        root.children={loaded=child,absent=absent}
        local unloaded={profiles={Active={old=true},Source={nested={value=9}}}}
        root.sv.namespaces={unloaded=unloaded}
        methods.CopyProfile(root,"Source")
        for _,o in ipairs({root,child,absent}) do
            eq(resets[o],1);eq(o.profile.old,nil)
            eq(#o.events,1);eq(o.events[1][1],"OnProfileCopied")
        end
        eq(root.profile.nested.value,7);eq(child.profile.nested.value,8);eq(unloaded.profiles.Active.nested.value,9)
        eq(next(absent.profile),nil)
        root.profile.nested.value=1;child.profile.nested.value=2;unloaded.profiles.Active.nested.value=3
        eq(root.profiles.Source.nested.value,7);eq(child.profiles.Source.nested.value,8);eq(unloaded.profiles.Source.nested.value,9)
    end
end)

test('AceDBOptions ignores stale active and removed profile selections',function()
    for _,dir in ipairs(aceDirectories) do
        local methods=aceSlice(dir.."/AceDBOptions-3.0/AceDBOptions-3.0.lua",
            "local function IsInactiveProfile(db, value)","--[[ create and return a handler",
            "local OptionsHandlerPrototype={}","return OptionsHandlerPrototype")
        local active="Default";local profiles={"Default","Arena","Raid"}
        local copies,deletes=0,0
        local db={GetCurrentProfile=function() return active end,GetProfiles=function() return profiles,#profiles end,
            CopyProfile=function(_,v) eq(v,"Arena");copies=copies+1 end,
            DeleteProfile=function(_,v) eq(v,"Raid");deletes=deletes+1 end}
        local o={db=db}
        methods.CopyProfile(o,{},nil);methods.CopyProfile(o,{},"Missing");methods.CopyProfile(o,{},"Default")
        methods.DeleteProfile(o,{},123);methods.DeleteProfile(o,{},"Missing");methods.DeleteProfile(o,{},"Default")
        eq(copies,0);eq(deletes,0)
        methods.CopyProfile(o,{},"Arena");methods.DeleteProfile(o,{},"Raid");eq(copies,1);eq(deletes,1)
        active="Arena";profiles={"Default","Arena"}
        methods.CopyProfile(o,{},"Arena");methods.DeleteProfile(o,{},"Raid");eq(copies,1);eq(deletes,1)
    end
end)

test('CallbackHandler queued registrations remain cancellable and replaceable during OnUsed',function()
    local oldError,oldSecure=geterrorhandler,securecallfunction
    local reports=0
    geterrorhandler=function() return function() reports=reports+1 end end
    securecallfunction=nil
    for _,entry in ipairs({
        {"BigDebuffs/libs","UwowCompatLibStub"},
        {"OmniBar/libs","OmniBarCompatLibStub"},
        {"sArena/Ace3","sArenaLegionLibStub"},
    }) do
        local old=_G[entry[2]]
        _G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        load(entry[1].."/CallbackHandler-1.0/CallbackHandler-1.0.lua")
        local target={}
        local reg=_G[entry[2]]("CallbackHandler-1.0"):New(target)
        local cancelled,replaced,original,late=0,0,0,0
        local function stale() original=original+1 end
        function reg:OnUsed(_,event)
            if event=="CANCEL" then
                local current=next(self.events.CANCEL)
                local other=current=="a" and "b" or "a"
                target.UnregisterCallback(other,"CANCEL")
            elseif event=="REPLACE" then
                local current=next(self.events.REPLACE)
                local other=current=="a" and "b" or "a"
                target.RegisterCallback(other,"REPLACE",function() replaced=replaced+1 end)
                self:Fire("NESTED")
            end
        end
        target.RegisterCallback("nested","NESTED",function()
            target.RegisterCallback("later","LATE",function() late=late+1 end)
        end)
        target.RegisterCallback("driver","DRIVER",function()
            target.RegisterCallback("a","CANCEL",function() cancelled=cancelled+1 end)
            target.RegisterCallback("b","CANCEL",function() cancelled=cancelled+1 end)
            target.RegisterCallback("a","REPLACE",stale)
            target.RegisterCallback("b","REPLACE",stale)
        end)
        local before=reports
        reg:Fire("DRIVER")
        eq(reg.recurse,0);eq(reg.insertQueue,nil);eq(reg.flushing,nil);eq(reports,before)
        reg:Fire("CANCEL");eq(cancelled,1)
        reg:Fire("REPLACE");eq(original,1);eq(replaced,1)
        reg:Fire("LATE");eq(late,1)
        _G[entry[2]]=old
    end
    geterrorhandler,securecallfunction=oldError,oldSecure
end)

test('AceHook inactive secure wrappers release captured handlers and failed unhooks can retry',function()
    local oldStub,oldSecure,oldHook=UwowCompatLibStub,issecurevariable,hooksecurefunc
    UwowCompatLibStub=nil
    load("BigDebuffs/libs/LibStub/LibStub.lua")
    issecurevariable=function() return false end
    hooksecurefunc=function() error("unexpected global hook") end
    load("BigDebuffs/libs/AceHook-3.0/AceHook-3.0.lua")
    local ace=UwowCompatLibStub("AceHook-3.0")
    local owner={};ace:Embed(owner)
    local original=function() return "original" end
    local blocked=false
    local frame={script=original,GetScript=function(self) return self.script end,
        HasScript=function() return true end,
        SetScript=function(self,_,fn) if blocked then error("restore blocked") end;self.script=fn end,
        HookScript=function(self,_,fn) self.secure=fn end}
    local weak=setmetatable({}, {__mode="v"})
    local calls=0
    local function makeHandler()
        local payload={count=0}
        weak[1]=payload
        return function() payload.count=payload.count+1;calls=calls+1 end
    end
    owner:SecureHookScript(frame,"OnShow",makeHandler())
    frame.secure();eq(calls,1);assert(weak[1])
    eq(owner:Unhook(frame,"OnShow"),true)
    eq(next(ace.secureDispatch),nil);eq(next(ace.handlers),nil)
    frame.secure();eq(calls,1)
    collectgarbage("collect");collectgarbage("collect");eq(weak[1],nil)
    function owner:OnShow(arg) eq(arg,"argument");calls=calls+1 end
    owner:SecureHookScript(frame,"OnShow","OnShow")
    frame.secure("argument");eq(calls,2)
    owner:UnhookAll();eq(next(ace.secureDispatch),nil)
    owner:RawHookScript(frame,"OnShow",function() return "hook" end)
    local wrapper=frame.script
    blocked=true
    eq(pcall(owner.Unhook,owner,frame,"OnShow"),false)
    eq(owner:IsHooked(frame,"OnShow"),true);eq(frame.script,wrapper)
    eq(owner.hooks[frame].OnShow,original)
    blocked=false;eq(owner:Unhook(frame,"OnShow"),true)
    eq(frame.script,original);eq(owner:IsHooked(frame,"OnShow"),false)
    eq(next(ace.scripts),nil);eq(next(ace.actives),nil);eq(next(ace.handlers),nil)
    UwowCompatLibStub,issecurevariable,hooksecurefunc=oldStub,oldSecure,oldHook
end)

test('AceAddon stops superseded enable and disable transitions after embedded callbacks',function()
    local oldCreate,oldLogin,oldError=CreateFrame,IsLoggedIn,geterrorhandler
    for _,entry in ipairs({{"BigDebuffs/libs","UwowCompatLibStub"},{"OmniBar/libs","OmniBarCompatLibStub"}}) do
        local old=_G[entry[2]];_G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        local frame={RegisterEvent=function() end,SetScript=function(self,_,fn) self.handler=fn end}
        CreateFrame=function() return frame end
        IsLoggedIn=function() return true end
        local errors=0;geterrorhandler=function() return function() errors=errors+1 end end
        load(entry[1].."/AceAddon-3.0/AceAddon-3.0.lua")
        local stub=_G[entry[2]]
        local ace=stub("AceAddon-3.0")
        local first=stub:NewLibrary("CI-First",1)
        local second=stub:NewLibrary("CI-Second",1)
        function first:Embed() end
        function second:Embed() end
        local a=ace:NewAddon("CI-Transition","CI-First","CI-Second")
        local stop=true
        local en,dis=0,0
        function first:OnEmbedEnable(owner)
            if stop then owner:Disable() end
        end
        function second:OnEmbedEnable() en=en+1 end
        function second:OnEmbedDisable() dis=dis+1 end
        frame.handler(frame,"ADDON_LOADED","CI-Transition")
        eq(ace.statuses[a.name],false);eq(en,0);eq(dis,1)
        stop=false;a:Enable();eq(ace.statuses[a.name],true);eq(en,1)
        local resume=true
        function first:OnEmbedDisable(owner)
            if resume then resume=false;owner:Enable() end
        end
        a:Disable();eq(ace.statuses[a.name],true);eq(en,2);eq(dis,1)
        a:Disable();eq(ace.statuses[a.name],false);eq(dis,2)
        eq(errors,0)
        _G[entry[2]]=old
    end
    CreateFrame,IsLoggedIn,geterrorhandler=oldCreate,oldLogin,oldError
end)

test('LibDualSpec isolates option labels and refreshes only changed specialization or profile',function()
    local keys={"CreateFrame","UnitClass","GetNumSpecializationsForClassID","GetSpecializationInfoForClassID",
        "GetSpecialization","GetLocale","IsLoggedIn","wipe"}
    local saved={}
    for _,key in ipairs(keys) do saved[key]=_G[key] end
    for _,entry in ipairs({{"BigDebuffs/libs","UwowCompatLibStub"},{"OmniBar/libs","OmniBarCompatLibStub"}}) do
        local old=_G[entry[2]];_G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        local stub=_G[entry[2]]
        local opt=stub:NewLibrary("AceDBOptions-3.0",1);opt.optionTables={}
        local spec=1
        local frame={RegisterEvent=function() end,UnregisterEvent=function() end,
            RegisterUnitEvent=function() end,SetScript=function(self,_,fn) self.handler=fn end}
        CreateFrame=function() return frame end
        UnitClass=function() return "Demon Hunter","DEMONHUNTER",12 end
        GetNumSpecializationsForClassID=function() return 2 end
        GetSpecializationInfoForClassID=function(_,i) return i,"Spec "..i end
        GetSpecialization=function() return spec end
        GetLocale=function() return "ruRU" end
        IsLoggedIn=function() return true end
        wipe=function(t) for k in pairs(t) do t[k]=nil end end
        load(entry[1].."/LibDualSpec-1.0/LibDualSpec-1.0.lua")
        local lib=stub("LibDualSpec-1.0")
        local function database(label)
            local db={profile="First",GetCurrentProfile=function(self) return self.profile end,
                SetProfile=function(self,name) self.profile=name end}
            lib.registry[db]={db={char={enabled=true,[1]="First",[2]="Second"}}}
            for k,v in pairs(lib.mixin) do db[k]=v end
            local panel={handler={db=db},args={new={name=label.." new",desc=label},choose={name=label.." choose"}}}
            opt.optionTables[db]=panel
            lib:EnhanceOptions(panel,db)
            return db,panel.plugins["LibDualSpec-1.0"]
        end
        local a,pa=database("A")
        local b,pb=database("B")
        eq(pa.new.name,"A new");eq(pb.new.name,"B new")
        eq(pa.choose.name,"A choose");eq(pb.choose.name,"B choose")
        assert(pa~=pb and pa.specProfile1~=pb.specProfile1)
        local registry=stub:NewLibrary("AceConfigRegistry-3.0",1)
        local updates=0
        function registry:IterateOptionsTables() return pairs({demo=true}) end
        function registry:NotifyChange(name) eq(name,"demo");updates=updates+1 end
        frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(updates,0)
        spec=2;frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","party1");eq(updates,0)
        frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(updates,1);eq(a.profile,"Second");eq(b.profile,"Second")
        frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(updates,1)
        a.profile="Manual";frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(a.profile,"Second");eq(updates,2)
        spec=nil;frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(updates,3);eq(a.profile,"Second")
        frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(updates,3)
        spec=2;frame.handler(frame,"PLAYER_SPECIALIZATION_CHANGED","player");eq(updates,4)
        _G[entry[2]]=old
    end
    for _,key in ipairs(keys) do _G[key]=saved[key] end
end)

test('AceConfigRegistry validates replacement and dynamic root tables without repeated checks',function()
    for _,entry in ipairs({
        {"BigDebuffs/libs","UwowCompatLibStub"},
        {"OmniBar/libs","OmniBarCompatLibStub"},
        {"sArena/Ace3","sArenaLegionLibStub"},
    }) do
        local old=_G[entry[2]];_G[entry[2]]=nil
        load(entry[1].."/LibStub/LibStub.lua")
        load(entry[1].."/CallbackHandler-1.0/CallbackHandler-1.0.lua")
        load(entry[1].."/AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua")
        local registry=_G[entry[2]]("AceConfigRegistry-3.0")
        local validate=registry.ValidateOptionsTable
        local checks=0
        function registry:ValidateOptionsTable(...) checks=checks+1;return validate(self,...) end
        local function group() return {type="group",args={}} end
        local function get(name,ui) return registry:GetOptionsTable(name,ui or "dialog","CI-1.0") end
        local first=group()
        registry:RegisterOptionsTable("demo",first)
        eq(get("demo"),first);eq(get("demo"),first);eq(checks,1)
        eq(get("demo","cmd"),first);eq(checks,2)
        first.args.invalid={type="not-a-widget",name="Invalid"}
        registry:RegisterOptionsTable("demo",first)
        eq(pcall(get,"demo"),false);eq(checks,3)
        first.args.invalid=nil
        eq(get("demo"),first);eq(checks,4)
        local second=group()
        registry:RegisterOptionsTable("demo",second)
        eq(get("demo"),second);eq(checks,5)
        local current=group()
        registry:RegisterOptionsTable("dynamic",function(ui,uiName,name)
            eq(ui,"dialog");eq(uiName,"CI-1.0");eq(name,"dynamic");return current
        end)
        eq(get("dynamic"),current);eq(get("dynamic"),current);eq(checks,6)
        current=group();current.args.bad={name="Bad"}
        eq(pcall(get,"dynamic"),false);eq(checks,7)
        current=group();eq(get("dynamic"),current);eq(checks,8)
        current={type="toggle",name="Not a root"};eq(pcall(get,"dynamic"),false);eq(checks,8)
        current=nil;eq(pcall(get,"dynamic"),false)
        registry:RegisterOptionsTable("skip",group(),true);get("skip");eq(checks,8)
        eq(pcall(registry.RegisterOptionsTable,registry,"",group()),false)
        eq(pcall(registry.GetOptionsTable,registry,"demo","dialog",nil),false)
        _G[entry[2]]=old
    end
end)

test('BigDebuffs aura scopes unwind after nested render failures and never retain stale aura rows',function()
    local reads,version=0,1
    local function reader(unit,index)
        reads=reads+1
        if index>1 then return end
        return "Aura"..version
    end
    local batch,buff,depth=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local RawUnitDebuff, RawUnitBuff = UnitDebuff, UnitBuff","local unitKeys, unitSlots",
        "local UnitDebuff,UnitBuff,UnitGUID=...;local wipe=function(t) for k in pairs(t) do t[k]=nil end end",
        "return WithAuraBatch,UnitBuff,function() return auraDepth,next(auraCache) end",
        reader,reader,function() return "GUID" end)
    local ok,err=pcall(batch,function()
        eq(buff("target",1),"Aura1")
        eq(buff("focus",1),"Aura1");eq(reads,1)
        batch(function()
            eq(buff("focus",1),"Aura1")
            error("render failed")
        end)
    end)
    eq(ok,false);assert(tostring(err):find("render failed",1,true))
    local d,entry=depth();eq(d,0);eq(entry,nil)
    version=2
    batch(function()
        eq(buff("target",1),"Aura2")
        local nested=pcall(batch,function()
            eq(buff("focus",1),"Aura2");error("nested failure")
        end)
        eq(nested,false);eq(depth(),1)
        eq(buff("focus",1),"Aura2");eq(reads,2)
    end)
    d,entry=depth();eq(d,0);eq(entry,nil)
    version=3
    eq(buff("target",1),"Aura3");eq(reads,3)
    batch(function() eq(buff("target",1),"Aura3");eq(buff("focus",1),"Aura3") end)
    eq(reads,4);eq(depth(),0)
end)

test('BigDebuffs native combat log only forwards fallback evidence for observed channels',function()
    local bd={Spells={[1766]={type="interrupts"},[91802]={type="interrupts"},[31935]={type="silence"},[231665]={type="interrupts"}},units={},channelEvidence={},recentInterrupt={}}
    local forwarded,totems={},{}
    function bd:COMBAT_LOG_EVENT_UNFILTERED(event,stamp,kind,...)
        eq(event,"COMBAT_LOG_EVENT_UNFILTERED");eq(stamp,123)
        forwarded[#forwarded+1]={kind,select(6,...),select(10,...)}
    end
    local handler=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local function InterruptEventSpell(event, id)","function BigDebuffs:UpdateCombatLogRegistration()",
        "local BigDebuffs,totemAura,totemDuration,ObserveTotem=...",
        "return CombatLogOnEvent",bd,{[101]=201},{[201]=15},function(_,kind,source,dest,spell)
            totems[#totems+1]={kind,source,dest,spell}
        end)
    local function fire(kind,guid,spell,auraType)
        handler(nil,"COMBAT_LOG_EVENT_UNFILTERED",123,kind,false,"SOURCE","name",0,0,guid,"target",0,0,spell,"spell",1,auraType)
    end
    fire("SPELL_CAST_SUCCESS","unobserved",1766)
    fire("SPELL_MISSED","unobserved",1766)
    fire("SPELL_INTERRUPT",nil,1766)
    fire("SPELL_INTERRUPT","unobserved",999)
    eq(#forwarded,0)
    fire("SPELL_INTERRUPT","unobserved",1766);eq(#forwarded,1);eq(forwarded[1][2],"unobserved")
    fire("SPELL_INTERRUPT","unobserved",91807);eq(#forwarded,2);eq(forwarded[2][3],91807)
    fire("SPELL_INTERRUPT","unobserved",31935);eq(#forwarded,3)
    bd.channelEvidence.observed={}
    fire("SPELL_CAST_SUCCESS","observed",1766);fire("SPELL_MISSED","observed",1766)
    eq(#forwarded,5)
    fire("SPELL_CAST_SUCCESS","observed",999);fire("SPELL_MISSED","observed",999)
    eq(#forwarded,5)
    fire("SPELL_AURA_APPLIED","observed",101,"BUFF")
    fire("SPELL_SUMMON","totem",201)
    eq(#totems,2);eq(totems[1][4],101);eq(totems[2][4],201)
    fire("UNIT_DIED","unobserved");eq(#forwarded,5);eq(#totems,3)
    fire("UNIT_DIED","observed");eq(#forwarded,6);eq(#totems,4)
    bd.units.tracked={}
    fire("UNIT_DESTROYED","tracked");eq(#forwarded,7);eq(#totems,5)
end)

test('BigDebuffs interrupt driver skips early sweeps and refreshes each expired school',function()
    local now=100
    local driver={shown=false,Hide=function(self) self.shown=false end,
        Show=function(self) self.shown=true end,IsShown=function(self) return self.shown end,
        SetScript=function(self,_,fn) self.tick=fn end}
    local bd={active=true,units={},Spells={[2139]={type="interrupts"},[1766]={type="interrupts"}}}
    local updates={}
    function bd:UpdateGUID(guid) updates[guid]=(updates[guid] or 0)+1 end
    aceSlice("BigDebuffs/BigDebuffs.lua","local function SelectInterrupt(data, now)","local reductionBuffIDs",
        "local BigDebuffs,GetTime,CreateFrame=...;local function Finite(v,f,lo,hi) if type(v)~='number' or v~=v then v=f end return math.min(hi,math.max(lo,v)) end;local GetSpellTexture=function(id) return id end",
        "",bd,function() return now end,function() return driver end)
    local expire=bd.ExpireInterrupts
    local sweeps=0
    function bd:ExpireInterrupts(t) sweeps=sweeps+1;return expire(self,t) end
    bd:TrackInterrupt("A",2139,6,4)
    bd:TrackInterrupt("A",1766,3,16)
    eq(driver.nextExpiry,103);eq(bd.units.A.expires,106);eq(updates.A,2)
    local best=bd:GetVisibleInterrupt("A",function(_,id) if id==1766 then return 1 end end)
    eq(best.spellId,1766)
    for i=1,20 do now=100+i/10;driver.tick(driver,0.1) end
    eq(sweeps,0);eq(updates.A,2)
    bd:TrackInterrupt("B",1766,0.5,8);near(driver.nextExpiry,102.5)
    now=102.5;driver.tick(driver,0.1)
    eq(sweeps,1);eq(bd.units.B,nil);eq(updates.B,2);eq(driver.nextExpiry,103)
    now=103;driver.tick(driver,0.1)
    eq(sweeps,2);eq(bd.units.A.locks[16],nil);eq(bd.units.A.expires,106);eq(updates.A,3)
    eq(driver.nextExpiry,106)
    eq(bd:GetVisibleInterrupt("A",function(_,id) if id==1766 then return 1 end end),nil)
    now=105;driver.tick(driver,0.1);eq(sweeps,2)
    local update=bd.UpdateGUID
    function bd:UpdateGUID(guid)
        update(self,guid)
        if guid=="A" and not self.units.A then self:TrackInterrupt("C",1766,2,4) end
    end
    now=106;driver.tick(driver,0.1)
    eq(sweeps,3);eq(bd.units.A,nil);eq(updates.A,4);eq(driver.nextExpiry,108);eq(driver.shown,true)
    now=108;driver.tick(driver,0.1)
    eq(sweeps,4);eq(next(bd.units),nil);eq(driver.nextExpiry,nil);eq(driver.shown,false)
    now=110;bd:TrackInterrupt("D",2139,4,20)
    eq(driver.nextExpiry,114);eq(driver.shown,true);assert(bd.units.D.locks[4] and bd.units.D.locks[16])
end)

test('BigDebuffs totem aura refresh coalesces affected GUIDs and preserves full summon refreshes',function()
    local guid={target="A",focus="B",party1="A",nameplate1="A",nameplate2="B",nameplate3="C",raid1="A",raid2="C"}
    local calls,scheduled={},{}
    local now=100
    local bd={active=true,Nameplates={nameplate1={},nameplate2={},nameplate3={}},frames={}}
    local function hit(unit) calls[unit]=(calls[unit] or 0)+1 end
    function bd:UNIT_AURA(unit) hit(unit) end
    function bd:UNIT_AURA_NAMEPLATE(unit) hit(unit) end
    for _,unit in ipairs({"raid1","raid2"}) do
        bd.frames[{displayedUnit=unit,buffFrames={},IsVisible=function() return true end}]=true
    end
    local observe,refresh,summons,sources,timer=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local totemAura = data.TotemAuras","local function HookIfAvailable",
        "local BigDebuffs,UnitGUID,GetTime,C_Timer,CompactUnitFrame_UpdateBuffs=...;local data={TotemAuras={[101]=201},TotemSummonDurations={[201]=15}};local units={'target','focus','party1'};local SafeFrame=function() return true end;local WithAuraBatch=function(fn) fn() end;local AuraTime=function(v) return type(v)=='number' and v==v and v>=0 and v<math.huge end",
        "return ObserveTotem,RefreshTotemTimers,totemSummons,totemAuraSources,TotemTime",
        bd,function(unit) return guid[unit] end,function() return now end,
        {After=function(delay,fn) scheduled[#scheduled+1]={delay,fn} end},function(frame) hit(frame.displayedUnit) end)
    local function flush()
        local pending=scheduled
        scheduled={}
        for _,row in ipairs(pending) do
            if row[1]==0 then row[2]() else scheduled[#scheduled+1]=row end
        end
    end
    observe(bd,"SPELL_SUMMON","owner","T",201)
    eq(#scheduled,2);flush();eq(#scheduled,1)
    for unit in pairs(guid) do eq(calls[unit],1) end
    calls={}
    observe(bd,"SPELL_AURA_APPLIED","T","A",101)
    observe(bd,"SPELL_AURA_REFRESH","T","A",101)
    eq(#scheduled,2);flush()
    for _,unit in ipairs({"target","party1","nameplate1","raid1"}) do eq(calls[unit],1) end
    eq(calls.focus,nil);eq(calls.nameplate2,nil);eq(calls.raid2,nil)
    local d,e,kind=timer(101,0,0,nil,"target",now)
    eq(d,15);eq(e,115);eq(kind,"summon estimate (aura event)")
    calls={}
    observe(bd,"SPELL_AURA_REMOVED","T","A",101)
    observe(bd,"SPELL_AURA_APPLIED","T","B",101)
    guid.nameplate1="C" -- token recycled before flush
    eq(#scheduled,2);flush()
    eq(calls.target,1);eq(calls.focus,1);eq(calls.nameplate1,nil);eq(calls.nameplate2,1)
    eq(select(3,timer(101,0,0,nil,"target",now)),nil)
    calls={}
    observe(bd,"SPELL_AURA_APPLIED","T","A",101)
    refresh(bd);eq(#scheduled,2);flush()
    for unit in pairs(guid) do eq(calls[unit],1) end
    calls={}
    observe(bd,"UNIT_DESTROYED",nil,"T")
    eq(summons.T,nil);eq(next(sources),nil)
    flush();for unit in pairs(guid) do eq(calls[unit],1) end
    calls={}
    local expired=table.remove(scheduled,1);expired[2]();eq(#scheduled,0);eq(next(calls),nil)
    refresh(bd,"A");bd.bdTotemRefresh=nil;flush();eq(next(calls),nil)
end)

test('BigDebuffs raid post-hook shares one aura snapshot with selection and icon rendering',function()
    local reads,guids,clocks=0,0,0
    local version=1
    local function reader(unit,index,filter)
        reads=reads+1
        if filter=="RAID" then index=3 end
        if index>3 then return end
        return "Aura"..index,nil,1000+version,nil,nil,10,30,nil,nil,nil,100+index
    end
    local function unitGUID() guids=guids+1;return "GUID" end
    local batch,debuff=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local RawUnitDebuff, RawUnitBuff = UnitDebuff, UnitBuff","local unitKeys, unitSlots",
        "local UnitDebuff,UnitBuff,UnitGUID=...;local wipe=function(t) for k in pairs(t) do t[k]=nil end end",
        "return WithAuraBatch,UnitDebuff",reader,reader,unitGUID)
    local bd={active=true,WarningDebuffs={102},frames={},db={profile={raidFrames={
        enabled=true,redirectBliz=true,maxDebuffs=1,default=10,warning=20,warningList={[102]=true}},
        priority={cc=2}}}}
    function bd:ShowInRaids() return true end
    function bd:IsDispellable() return false end
    function bd:ResolveSpell(id) return id,{type="cc"} end
    function bd:GetDebuffSize() return 50 end
    function bd:GetVisibleInterrupt() end
    local assigned={}
    local function setDebuff(button,unit,index,filter,boss,buff,test,interrupt,guid,now)
        eq(guid,"GUID");eq(now,10)
        local _,_,texture,_,_,_,_,_,_,_,id=debuff(unit,index,filter,guid)
        assigned[#assigned+1]=id;button.texture=texture
    end
    local hook=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local warningRanks = {}","function BigDebuffs:IsPriorityBigDebuff",
        "local BigDebuffs,WithAuraBatch,UnitDebuff,UnitGUID,GetTime,CompactUnitFrame_UtilSetDebuff=...;local hook;local HookIfAvailable=function(_,fn) hook=fn end;local SafeFrame=function() return true end;local UnitIsPlayer=function() return true end;local UnitIsDeadOrGhost=function() return false end;local UnitIsConnected=function() return true end;local HideBigDebuffs=function() error('unexpected hide') end;local HideIconHighlight=function() end;local IsInInstance=function() return true,'raid' end;local AuraTime=function(v) return type(v)=='number' and v>=0 end;local IsNonAura=function() return false end;local IsPriorityDebuff=function() return false end;local CompactUnitFrame_UtilIsBossAura=function() return false end;local wipe=function(t) for k in pairs(t) do t[k]=nil end end",
        "return hook",bd,batch,debuff,unitGUID,function() clocks=clocks+1;return 10 end,setDebuff)
    local function button(index,filter)
        return {index=index,filter=filter,shown=true,GetID=function(self) return self.index end,
            IsShown=function(self) return self.shown end,Hide=function(self) self.shown=false end}
    end
    local frame={displayedUnit="raid1",optionTable={displayDebuffs=true},
        BigDebuffs={button(),button(),button()},debuffFrames={button(1),button(2),button(1,"RAID")},
        GetHeight=function() return 100 end}
    bd.frames[frame]=true
    hook(frame)
    eq(reads,5);eq(guids,1);eq(clocks,1)
    eq(assigned[1],101);eq(assigned[2],102);eq(#assigned,2)
    eq(frame.debuffFrames[1].shown,false);eq(frame.debuffFrames[2].shown,false);eq(frame.debuffFrames[3].shown,true)
    eq(frame.BigDebuffs[1].texture,1001)
    version=2;assigned={}
    for _,native in ipairs(frame.debuffFrames) do native.shown=true end
    hook(frame)
    eq(reads,10);eq(guids,2);eq(clocks,2)
    eq(frame.BigDebuffs[1].texture,1002);eq(frame.debuffFrames[3].shown,true)
end)

test('BigDebuffs extra buffs reuse visibility decisions without merging identical spell instances',function()
    local combat=false
    local combatReads,visibilityReads,selfReads,resolves=0,0,0,0
    local ids={1,2,3,20,20,30,30,40}
    local bd={active=true,db={profile={raidFrames={enabled=true,showAllClassBuffs=true},priority={defensive=4}}}}
    function bd:ShowInRaids() return true end
    function bd:ResolveSpell(id)
        resolves=resolves+1
        if id==40 then return 40,{type="defensive"},{priority=7} end
    end
    local assigned={}
    local function readBuff(unit,i)
        if not ids[i] then return end
        return "Buff",nil,1,nil,nil,20,30+i,"caster"..i,nil,nil,ids[i],true
    end
    local hook=aceSlice("BigDebuffs/BigDebuffs.lua",
        'HookIfAvailable("CompactUnitFrame_UpdateBuffs", function(frame)',"-- Legion nameplates",
        "local BigDebuffs,UnitBuff,UnitAffectingCombat,SpellGetVisibilityInfo,SpellIsSelfBuff,assigned=...;local hook;local HookIfAvailable=function(_,fn) hook=fn end;local SafeFrame=function() return true end;local UnitIsPlayer=function() return true end;local UnitIsConnected=function() return true end;local UnitIsDeadOrGhost=function() return false end;local HideExtraBuffs=function() end;local UnitGUID=function() return 'G' end;local GetTime=function() return 10 end;local CompactUnitFrame_UtilShouldDisplayBuff=function(_,i) return i<=3 end;local CompactUnitFrame_UtilIsBossAura=function() return false end;local CompactUnitFrame_UtilSetBuff=function(_,_,i) assigned[#assigned+1]=i end;local AuraTime=function(v) return type(v)=='number' and v>=0 end;local IsNonAura=function() return false end;local wipe=function(t) for k in pairs(t) do t[k]=nil end end;local MAX_BUFFS=6",
        "return hook",bd,readBuff,function(unit) eq(unit,"player");combatReads=combatReads+1;return combat end,
        function(id,context)
            visibilityReads=visibilityReads+1
            eq(context,combat and "RAID_INCOMBAT" or "RAID_OUTOFCOMBAT")
            if id==20 then return true,combat,false end
            return false,false,false
        end,
        function(id) eq(id,30);selfReads=selfReads+1;return false end,assigned)
    local function button() return {Hide=function() end} end
    local frame={displayedUnit="party1",buffFrames={},bdExtraBuffs={[4]=button(),[5]=button(),[6]=button()},optionTable={displayBuffs=true},maxBuffs=3}
    hook(frame)
    eq(combatReads,1);eq(visibilityReads,2);eq(selfReads,1);eq(resolves,5)
    eq(#assigned,3);eq(assigned[1],8);eq(assigned[2],7);eq(assigned[3],6)
    for k in pairs(assigned) do assigned[k]=nil end
    combat=true;hook(frame)
    eq(combatReads,2);eq(visibilityReads,4);eq(selfReads,2);eq(resolves,10)
    eq(assigned[1],8);eq(assigned[2],7);eq(assigned[3],6)
    eq(#frame.bdBuffCandidates,5)
    eq(frame.bdBuffVisibilityCache[20],true)
end)

test('BigDebuffs roster refresh shares aura rows across aliases and respects combat attachment rules',function()
    local reads,version=0,1
    local identities={player="P",target="A",party1="A",raid1="A",raid2="P"}
    local function guid(unit) return identities[unit] end
    local function reader(unit,index)
        reads=reads+1
        if index==1 then return identities[unit]..version end
    end
    local batch,buff,depth=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local RawUnitDebuff, RawUnitBuff = UnitDebuff, UnitBuff","local unitKeys, unitSlots",
        "local UnitDebuff,UnitBuff,UnitGUID=...;local wipe=function(t) for k in pairs(t) do t[k]=nil end end",
        "return WithAuraBatch,UnitBuff,function() return auraDepth end",reader,reader,guid)
    local combat,show=false,true
    local attaches,hides,refreshes=0,0,0
    local observed={}
    local bd={active=true,lastShowInRaids=true,UnitFrames={party1={}},frames={}}
    function bd:ShowInRaids() return show end
    function bd:Refresh() refreshes=refreshes+1 end
    function bd:AttachUnitFrame(unit) eq(unit,"party1");attaches=attaches+1 end
    function bd:UNIT_AURA(unit)
        batch(function() observed[unit]=buff(unit,1) end)
    end
    for _,unit in ipairs({"raid1","raid2"}) do
        bd.frames[{displayedUnit=unit,optionTable={},debuffFrames={},IsVisible=function() return true end}]=true
    end
    bd.frames[{displayedUnit="raid3",optionTable={},debuffFrames={},IsVisible=function() return false end}]=true
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:UNIT_AURA_ALL_UNITS(fromSort)","function BigDebuffs:OnDisable()",
        "local BigDebuffs,WithAuraBatch,InCombatLockdown,HideUnitFrame,CompactUnitFrame_UpdateDebuffs=...;local units={'player','target','party1'};local unitKeys={player='player',target='target',party1='party'};local SafeFrame=function() return true end",
        "",bd,batch,function() return combat end,function(frame) eq(frame,bd.UnitFrames.party1);hides=hides+1 end,
        function(frame) batch(function() observed[frame.displayedUnit]=buff(frame.displayedUnit,1) end) end)
    bd:UNIT_AURA_ALL_UNITS()
    eq(reads,2);eq(depth(),0);eq(hides,1);eq(attaches,1)
    eq(observed.target,"A1");eq(observed.party1,"A1");eq(observed.raid1,"A1");eq(observed.raid2,"P1");eq(observed.raid3,nil)
    combat=true;version=2;bd:UNIT_AURA_ALL_UNITS()
    eq(reads,4);eq(depth(),0);eq(hides,1);eq(attaches,2);eq(observed.raid1,"A2")
    show=false;bd:UNIT_AURA_ALL_UNITS();eq(refreshes,1);eq(reads,4)
    eq(bd.lastShowInRaids,false)
    bd.active=false;bd:UNIT_AURA_ALL_UNITS();eq(reads,4);eq(attaches,2)
end)

test('BigDebuffs UNIT_AURA queue coalesces GUID aliases and ignores recycled tokens and stale callbacks',function()
    local identities={target="A",focus="A",party1="B",nameplate1="A",raid1="A",raid2="B"}
    local pending,calls={},{}
    local function hit(unit) calls[unit]=(calls[unit] or 0)+1 end
    local bd={active=true,Nameplates={nameplate1={}},nameplateTokens={nameplate1=true},frames={}}
    function bd:UNIT_AURA(unit) hit(unit) end
    function bd:UNIT_AURA_NAMEPLATE(unit) hit(unit) end
    for _,unit in ipairs({"raid1","raid2"}) do
        bd.frames[{displayedUnit=unit,unit=unit,BigDebuffs={},optionTable={},debuffFrames={},buffFrames={},IsVisible=function() return true end}]=true
    end
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:FlushAuraEvents(queue)","-- Keep individual school lockouts.",
        "local BigDebuffs,UnitGUID,C_Timer,CompactUnitFrame_UpdateDebuffs,CompactUnitFrame_UpdateBuffs=...;local units={'target','focus','party1'};local unitKeys={target=true,focus=true,party1=true};local SafeFrame=function() return true end;local WithAuraBatch=function(fn) fn() end",
        "",bd,function(unit) return identities[unit] end,{After=function(delay,fn) eq(delay,0);pending[#pending+1]=fn end},
        function(frame) hit(frame.displayedUnit) end,function(frame) hit(frame.displayedUnit..'buff') end)
    bd:AuraEvent(nil,"target");bd:AuraEvent(nil,"focus");bd:AuraEvent(nil,"target")
    eq(#pending,1)
    identities.nameplate1="C"
    table.remove(pending,1)()
    eq(calls.target,1);eq(calls.focus,1);eq(calls.raid1,1);eq(calls.raid1buff,1)
    eq(calls.nameplate1,nil);eq(calls.party1,nil);eq(calls.raid2,nil)
    calls={}
    bd:AuraEvent(nil,"raid2");table.remove(pending,1)()
    eq(calls.party1,1);eq(calls.raid2,nil);eq(calls.raid2buff,nil)
    calls={}
    bd:AuraEvent(nil,"target");local old=table.remove(pending,1)
    bd.pendingAuraGUIDs=nil
    bd:AuraEvent(nil,"party1");local current=table.remove(pending,1)
    old();eq(next(calls),nil);current();eq(calls.party1,1);eq(calls.raid2,1)
end)

test('BigDebuffs nameplate refresh preserves pending retries and discovers plates before GUID assignment',function()
    local identities={nameplate3="G3"}
    local plates={{namePlateUnitToken="nameplate2"},{UnitFrame={unit="nameplate4"}}}
    local added,removed={},{}
    local bd={active=true,db={profile={nameplates={enabled=true}}},
        nameplateTokens={nameplate1=true,nameplate5=true},plateRetries={nameplate1=3}}
    function bd:NAME_PLATE_UNIT_ADDED(_,unit)
        added[unit]=(added[unit] or 0)+1
        self.nameplateTokens[unit]=true
        if identities[unit] then self.plateRetries[unit]=nil
        else self.plateRetries[unit]=self.plateRetries[unit] or 8 end
    end
    function bd:NAME_PLATE_UNIT_REMOVED(_,unit)
        removed[unit]=(removed[unit] or 0)+1
        self.nameplateTokens[unit]=nil;self.plateRetries[unit]=nil
    end
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:RefreshNameplates()","SLASH_BigDebuffs1",
        "local BigDebuffs,C_NamePlate,UnitGUID=...;local SafeFrame=function(f) return type(f)=='table' end",
        "",bd,{GetNamePlateForUnit=function() end,GetNamePlates=function() return plates end},function(unit) return identities[unit] end)
    bd:RefreshNameplates()
    eq(bd.plateRetries.nameplate1,3);eq(removed.nameplate1,nil);eq(added.nameplate1,nil)
    eq(added.nameplate2,1);eq(added.nameplate3,1);eq(added.nameplate4,1);eq(removed.nameplate5,1)
    eq(bd.plateRetries.nameplate2,8);eq(bd.plateRetries.nameplate4,8)
    bd.plateRetries.nameplate2=2;bd:RefreshNameplates()
    eq(bd.plateRetries.nameplate2,2);eq(added.nameplate2,1)
    identities.nameplate1="G1";identities.nameplate2="G2"
    bd:RefreshNameplates()
    eq(added.nameplate1,1);eq(added.nameplate2,2)
    eq(bd.plateRetries.nameplate1,nil);eq(bd.plateRetries.nameplate2,nil)
    bd.db.profile.nameplates.enabled=false
    bd:RefreshNameplates()
    eq(removed.nameplate4,1);eq(bd.plateRetries.nameplate4,nil)
end)

test('BigDebuffs nameplate bindings follow recycled GUIDs, reaction and dual-layout changes',function()
    local guid,hostile="A",true
    local root={}
    local plate={GetFrameLevel=function() return 5 end,GetHeight=function() return 20 end}
    local created,configured,rendered=0,0,0
    local function create(_,name,parent)
        created=created+1
        local f={name=name,actualParent=parent,cooldown={SetFrameLevel=function() end}}
        function f:GetParent() return self.actualParent end
        function f:SetParent(p) self.actualParent=p end
        function f:GetName() return self.name end
        function f:GetFrameLevel() return self.level end
        function f:SetFrameLevel(level) self.level=level end
        function f:ClearAllPoints() self.point=nil end
        function f:EnableMouse() end
        function f:SetScript() end
        function f:UnregisterEvent() end
        return f
    end
    local function hide(f)
        f.hides=(f.hides or 0)+1
        f.currentGUID=nil;f.cdExpires=nil
    end
    local config={enabled=true,enemy=true,friendly=true,npc=true,dualLayout=true,
        enemyAnchor={anchor="RIGHT",size=40,x=2,y=0},
        friendlyAnchor={friendlyAnchorEnabled=true,anchor="TOP",size=20,x=8,y=0}}
    local bd={active=true,db={profile={nameplates=config}},Nameplates={},nameplateTokens={},nameplatePool={},plateRetries={}}
    function bd:UpdateAuraIcon(unit,frame,cfg,priority,side)
        rendered=rendered+1;frame.lastSide=side
    end
    aceSlice("BigDebuffs/BigDebuffs.lua","local function ReleaseSecondPlate(frame)","function BigDebuffs:RefreshNameplates()",
        "local BigDebuffs,UIParent,C_NamePlate,UnitGUID,UnitCanAttack,CreateFrame,HideUnitFrame,PlaceIcon=...;local SafeFrame=function(f) return type(f)=='table' end;local ResolvePlateAnchor=function(p) return p,p end;local SetCountdown=function() end;local IsInInstance=function() return false,'none' end;local UnitIsUnit=function() return false end;local UnitIsPlayer=function() return true end;local SweepyBoopSuppresses=function() return false end;local WithAuraBatch=function(fn,...) fn(...) end",
        "",bd,root,{GetNamePlateForUnit=function() return plate end},function() return guid end,function() return hostile end,create,hide,
        function(f,anchor,point,relative,x,y,size) configured=configured+1;f.point=point;f.size=size end)
    bd:NAME_PLATE_UNIT_ADDED(nil,"nameplate1")
    local f=bd.Nameplates.nameplate1;local second=f.bdSecond
    eq(created,2);eq(configured,2);eq(rendered,2);eq(f.bdPlateGUID,"A")
    eq(f.point,"RIGHT");eq(second.point,"LEFT")
    bd:UNIT_AURA_NAMEPLATE("nameplate1");eq(configured,2);eq(rendered,4)
    -- No aura need be visible for the old attachment to be stale.
    guid="B";second.currentGUID="A";second.cdExpires=99
    bd:UNIT_AURA_NAMEPLATE("nameplate1")
    eq(f.bdPlateGUID,"B");eq(f.hides,1);eq(second.hides,1);eq(second.cdExpires,nil)
    eq(configured,4);eq(created,2)
    hostile=false;bd:UNIT_AURA_NAMEPLATE("nameplate1")
    eq(f.bdPlateHostile,false);eq(f.size,20);eq(second.size,20);eq(configured,6)
    config.dualLayout=false;bd:UNIT_AURA_NAMEPLATE("nameplate1")
    eq(f.bdPlateDual,false);eq(f.point,"TOP");eq(second.unit,nil);eq(second:GetParent(),root);eq(configured,7)
    config.dualLayout=true;bd:UNIT_AURA_NAMEPLATE("nameplate1")
    eq(f.bdSecond,second);eq(second.unit,"nameplate1");eq(configured,9);eq(created,2)
    bd:NAME_PLATE_UNIT_REMOVED(nil,"nameplate1")
    eq(f.bdPlateGUID,nil);eq(f.bdPlateHostile,nil);eq(f.bdPlateDual,nil)
    eq(f.unit,nil);eq(second.unit,nil);eq(#bd.nameplatePool,1)
    guid="C";bd:NAME_PLATE_UNIT_ADDED(nil,"nameplate2")
    eq(bd.Nameplates.nameplate2,f);eq(f.bdPlateGUID,"C");eq(second.unit,"nameplate2")
    eq(created,2);eq(#bd.nameplatePool,0)
end)

test('BigDebuffs RoundSwipe reuses textures, avoids repeated visibility writes and stops idle driver',function()
    local now=10
    local function region()
        local f={shown=true,shows=0,hides=0,coords=0}
        function f:IsShown() return self.shown end
        function f:Show() self.shows=self.shows+1;self.shown=true end
        function f:Hide() self.hides=self.hides+1;self.shown=false end
        function f:SetScript(_,fn) self.tick=fn end
        function f:SetAlpha(a) self.alpha=a end
        function f:SetTexture(t) self.texture=t end
        function f:SetTexCoord(...) self.coords=self.coords+1 end
        function f:ClearAllPoints() end
        function f:SetAllPoints(target) self.target=target end
        function f:SetDrawLayer() end
        return f
    end
    local driver=region()
    local ns={}
    assert(loadstring("local CreateFrame,GetTime=...; return function(...)\n"..read("BigDebuffs/RoundSwipe.lua").."\nend"))(function() return driver end,function() return now end)("BigDebuffs",ns)
    local R=ns.RoundSwipe
    local created=0
    local frame={cdExpires=16,cdDuration=6,cooldown={IsShown=function() return true end,
        SetDrawSwipe=function(self,v) self.draw=v end,SetSwipeTexture=function(self,v) self.texture=v end,
        SetSwipeColor=function(self,r,g,b,a) self.alpha=a end}}
    function frame:IsVisible() return true end
    function frame:CreateTexture() created=created+1;return region() end
    R.SetMode(frame,true);local tex=frame.roundSwipe
    eq(frame.cooldown.draw,false);eq(frame.cooldown.alpha,0);eq(created,1)
    R.Update(frame);eq(tex.shows,1);eq(driver.shows,1);eq(tex.coords,1)
    R.Update(frame);eq(tex.shows,1);eq(driver.shows,1);eq(tex.coords,1)
    now=13;driver.tick(driver,0.04);eq(tex.coords,2);eq(tex.shows,1)
    R.SetMode(frame,false);eq(frame.cooldown.draw,true);eq(frame.cooldown.alpha,0.6)
    eq(tex.shown,false);eq(driver.shown,false)
    local hides=driver.hides;R.Stop(frame);eq(driver.hides,hides)
    R.SetMode(frame,true);eq(frame.roundSwipe,tex);eq(created,1);R.Update(frame)
    eq(tex.shown,true);eq(driver.shown,true)
    now=16;driver.tick(driver,0.04);eq(tex.shown,false);eq(driver.shown,false)
    frame.cdExpires=0/0;R.Update(frame);eq(driver.shown,false)
end)

test('BigDebuffs OmniCC hooks late loading once and suppresses only owned finish effects',function()
    local addon={TriggerEffect=function() end}
    local bd={active=true,hooks={}}
    local hook,installs,forwarded= nil,0,0
    function bd:IsHooked() return hook~=nil end
    function bd:RawHook(target,method,callback)
        eq(target,addon);eq(method,"TriggerEffect");installs=installs+1
        hook=callback
        self.hooks[target]={TriggerEffect=function(object,cooldown,value)
            eq(object,addon);forwarded=forwarded+1;return value
        end}
    end
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:ConnectOmniCC()","function BigDebuffs:OnEnable()",
        "local BigDebuffs,OmniCC=...","",bd,addon)
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:ArenaUILoaded(","function BigDebuffs:ArenaUpdate(",
        "local BigDebuffs=...;local InstallRaidHooks=function() end","",bd)
    local setCountdown=aceSlice("BigDebuffs/BigDebuffs.lua","local function SetCountdown(cooldown, config)","local function CountdownChanged",
        "local ApplyCountdownFont=function() end","return SetCountdown")
    local own={}
    setCountdown(own,{cooldownCount=true});eq(own.bdOwnedCooldown,true)
    local foreign={GetName=function() return "OtherBigDebuffsCooldown" end}
    bd.active=false;bd:ArenaUILoaded(nil,"OmniCC");eq(installs,0)
    bd.active=true;bd:ArenaUILoaded(nil,"OmniCC");eq(installs,1)
    bd:ConnectOmniCC();eq(installs,1)
    eq(hook(addon,own,123),nil);eq(forwarded,0)
    eq(hook(addon,foreign,456),456);eq(forwarded,1)
    bd.active=false;eq(hook(addon,own,789),789);eq(forwarded,2)
end)

test('BigDebuffs restores the latest sArena cooldown alpha without altering foreign timer state',function()
    local restore,sync=aceSlice("BigDebuffs/BigDebuffs.lua",
        "local function RestoreArenaPortraitCooldown(frame)","local tooltipFrames",
        "local SafeFrame=function(f) return type(f)=='table' and not f.forbidden end",
        "return RestoreArenaPortraitCooldown,SyncArenaPortraitCooldown")
    local function cooldown(alpha)
        return {alpha=alpha,writes=0,
            GetAlpha=function(self) return self.alpha end,
            SetAlpha=function(self,a) self.alpha=a;self.writes=self.writes+1 end,
            Clear=function() error("foreign timer cleared") end,
            Hide=function() error("foreign timer hidden") end,
            SetCooldown=function() error("foreign timer overwritten") end}
    end
    local cd=cooldown(0.8)
    local portrait={}
    local owner={ClassIcon=portrait,ClassIconCooldown=cd}
    local frame={bdFittedPortrait=true,bdArenaPortrait=true,parent=owner,anchor=portrait,current=123,
        visible=true,IsVisible=function(self) return self.visible end}
    sync(frame);eq(cd.alpha,0);eq(cd.writes,1)
    sync(frame);eq(cd.writes,1)
    cd:SetAlpha(0.45);sync(frame);eq(cd.alpha,0)
    frame.visible=false;sync(frame);eq(cd.alpha,0.45);eq(frame.bdSuppressedArenaCooldown,nil)
    frame.visible=true;sync(frame)
    frame.currentGUID="new";owner.opponentGUID="old"
    sync(frame);eq(cd.alpha,0.45);eq(frame.bdSuppressedArenaCooldown,nil)
    owner.opponentGUID="new";sync(frame);eq(cd.alpha,0)
    local nextCD=cooldown(0.7);owner.ClassIconCooldown=nextCD
    sync(frame);eq(cd.alpha,0.45);eq(nextCD.alpha,0)
    nextCD:SetAlpha(0.3);restore(frame);eq(nextCD.alpha,0.3)
    sync(frame);frame.bdFittedPortrait=false;sync(frame);eq(nextCD.alpha,0.3)
    frame.bdFittedPortrait=true;sync(frame);nextCD.GetAlpha=nil
    restore(frame);eq(frame.bdSuppressedArenaCooldown,nil)
    owner.ClassIconCooldown=cooldown(0);sync(frame);restore(frame);eq(owner.ClassIconCooldown.alpha,0)
end)

test('BigDebuffs tooltip polling stops immediately and rejects stale hovered GUIDs',function()
    local driver={shown=false,elapsed=0,Show=function(self) self.shown=true end,
        Hide=function(self) self.shown=false end,IsShown=function(self) return self.shown end,
        SetScript=function(self,_,fn) self.tick=fn end}
    local bd={active=true,db={profile={unitFrames={tooltips=true},nameplates={tooltips=true}}}}
    local guid, aura="A", 123
    local tips={shows=0,hides=0}
    function tips:IsOwned(f) return self.owner==f end
    function tips:SetOwner(f) self.owner=f end
    function tips:Hide() self.hides=self.hides+1;self.owner=nil end
    function tips:Show() self.shows=self.shows+1 end
    function tips:SetUnitDebuff() end
    function tips:SetUnitBuff() end
    function tips:SetSpellByID(id) self.spell=id end
    local mouseChecks=0
    local prefix="local BigDebuffs,CreateFrame,GameTooltip,UnitGUID,MouseIsOver,ReadAura=...;local SafeFrame=function(f) return type(f)=='table' and not f.forbidden end;local TooltipSafe=function() return true end;local RawUnitDebuff=ReadAura;local RawUnitBuff=ReadAura;local SweepyBoopSuppresses=function() return false end;local tooltipFrames=setmetatable({},{__mode='k'})"
    local src=read("BigDebuffs/BigDebuffs.lua")
    local a=assert(src:find("local function RemoveTooltipPolling(frame)",1,true))
    local b=assert(src:find("local function HideUnitFrame(frame)",a,true))
    local c=assert(src:find("local function SetTooltipPolling(frame, enabled)",b,true))
    local d=assert(src:find("local TEST_PERIOD",c,true))
    local poll=assert(loadstring(prefix.."\n"..src:sub(a,b-1)..src:sub(c,d-1).."\nreturn SetTooltipPolling"))(bd,function() return driver end,tips,function() return guid end,function() mouseChecks=mouseChecks+1;return true end,function() return "Aura",nil,nil,nil,nil,nil,nil,nil,nil,nil,aura end)
    local f={unit="target",currentGUID="A",auraID=123,visible=true,shown=true}
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.visible end
    function f:GetID() return 1 end
    poll(f,true);eq(driver.shown,true)
    driver.tick(driver,0.1);eq(tips.shows,1);eq(f.tooltipHover,true)
    driver.tick(driver,0.1);eq(tips.shows,1)
    guid="B";driver.tick(driver,0.1);eq(tips.hides,1);eq(f.tooltipHover,nil)
    f.visible=false;local checks=mouseChecks;driver.tick(driver,0.1);eq(mouseChecks,checks)
    f.visible=true;f.currentGUID="B";driver.tick(driver,0.1);eq(tips.shows,2)
    aura=456;driver.tick(driver,0.1);eq(tips.hides,2);eq(f.tooltipHover,nil)
    aura=nil;driver.tick(driver,0.1);eq(tips.shows,2)
    aura=123;driver.tick(driver,0.1);eq(tips.shows,3)
    f.buff=true;bd:UpdateUnitTooltip(f,true);eq(tips.shows,4)
    aura=456;driver.tick(driver,0.1);eq(tips.hides,3);eq(f.tooltipHover,nil)
    f.buff=nil;f.interrupt=1766;bd:UpdateUnitTooltip(f,true);eq(tips.spell,1766);eq(tips.shows,5)
    guid="C";driver.tick(driver,0.1);eq(tips.hides,4);eq(f.tooltipHover,nil)
    guid=nil;f.interrupt=nil;f.bdTestAura=true;bd:UpdateUnitTooltip(f,true);eq(tips.spell,123);eq(tips.shows,6)
    f.auraID=nil;driver.tick(driver,0.1);eq(tips.hides,5);eq(f.tooltipHover,nil)
    poll(f,false);eq(driver.shown,false);eq(driver.elapsed,0)
    poll(f,true);f.forbidden=true;driver.tick(driver,0.1);eq(driver.shown,false)
end)

test('BigDebuffs clears transient combat state even without a registered combat log',function()
    local summons,sources={T={expires=120}},{A={[101]={T=true}}}
    local driver={nextExpiry=120,elapsed=0.08,shown=true,Hide=function(self) self.shown=false end}
    local registrations,unregistrations=0,0
    local frame={SetScript=function() end,RegisterEvent=function() registrations=registrations+1 end,
        UnregisterEvent=function() unregistrations=unregistrations+1 end}
    local bd={active=false,units={A={}},channelEvidence={A={}},recentInterrupt={A={}},
        bdTotemRefresh={},pendingAuraGUIDs={},interruptDriver=driver,
        db={profile={unitFrames={enabled=true},nameplates={enabled=true},raidFrames={enabled=true}}}}
    local clear=aceSlice("BigDebuffs/BigDebuffs.lua","local function ClearCombatState(self)","function BigDebuffs:ConnectFrameSort()",
        "local BigDebuffs,totemSummons,totemAuraSources,CreateFrame=...;local wipe=function(t) for k in pairs(t) do t[k]=nil end end;local CombatLogOnEvent=function() end",
        "return ClearCombatState",bd,summons,sources,function() return frame end)
    local function clean()
        eq(next(summons),nil);eq(next(sources),nil);eq(next(bd.units),nil)
        eq(next(bd.channelEvidence),nil);eq(next(bd.recentInterrupt),nil)
        eq(bd.bdTotemRefresh,nil);eq(bd.pendingAuraGUIDs,nil)
        eq(driver.nextExpiry,nil);eq(driver.elapsed,0);eq(driver.shown,false)
    end
    bd:UpdateCombatLogRegistration();clean();eq(unregistrations,0)
    bd.active=true;bd:UpdateCombatLogRegistration();eq(registrations,1);eq(bd.cleuRegistered,true)
    summons.T={};sources.A={};bd.units.A={};bd.bdTotemRefresh={};driver.shown=true;driver.nextExpiry=130
    clear(bd);clean();eq(bd.cleuRegistered,true)
    bd.active=false;bd:UpdateCombatLogRegistration();clean();eq(unregistrations,1);eq(bd.cleuRegistered,nil)
    local refreshes=0
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:TotemUpdate()","local function HookIfAvailable",
        "local BigDebuffs,RefreshTotemTimers=...","",bd,function() refreshes=refreshes+1 end)
    bd:TotemUpdate();eq(refreshes,0)
    bd.active=true;bd:TotemUpdate();eq(refreshes,0)
    bd:UpdateCombatLogRegistration();bd:TotemUpdate();eq(refreshes,1)
end)

test('OmniBar combat dispatch filters unused dispels and shares one clock across pet casts',function()
    local clock,reads,relevant,cancels=100,0,0,0
    local player,pet=64+1024,64+256+4096
    local function now() reads=reads+1;return clock end
    local bitMock={band=function(a,b)
        local v,p=0,1
        while a>0 and b>0 do
            if a%2==1 and b%2==1 then v=v+p end
            a=math.floor(a/2);b=math.floor(b/2);p=p*2
        end
        return v
    end}
    local resolve=aceSlice("OmniBar/OmniBar.lua","local function ResolvePetOwner(","local sharedRacialID",
        "local bit=...;local UnitGUID=function() end;local UnitIsPlayer=function() return false end;local GetTime=function() error('unexpected additional clock read') end",
        "return ResolvePetOwner",bitMock)
    local rules={guardian=47788,guardianHeal=48153,vulnerable=9002,modeAuras={},auraEvidence={},priorityAuras={}}
    local effects,casts={},0
    local engine={}
    function engine:Relevant(event,id) relevant=relevant+1;return id==9001 or event=="SPELL_SUMMON" or event=="SPELL_DISPEL" or event=="SPELL_STOLEN" end
    function engine:CancelGuardian(bar,guid) cancels=cancels+1;eq(guid,"target") end
    function engine:Get(bar,guid,t,name) return {guid=guid,name=name,spells={}} end
    function engine:Cast(state,id,t) casts=casts+1;eq(t,clock) end
    function engine:Evidence(state,id,t) eq(t,clock) end
    function engine:Effects(state,id,t) effects[#effects+1]={state.guid,t} end
    local handle=aceSlice("OmniBar/OmniBar.lua","local function HandleLog(","local function ReadVisibleAuras",
        "local Engine,Rules,GetTime,bit,ResolvePetOwner,IsPlayerSource=...;local auraOnly={};local cooldowns={};local sharedRacialID={};local wipe=function(t) for k in pairs(t) do t[k]=nil end end",
        "return HandleLog",engine,rules,now,bitMock,resolve,function(flags) return flags==player or flags==pet end)
    local bar={specs={},active={}}
    local function fire(event,stamp,guid,flags,dest,destFlags,id,extra)
        handle(bar,stamp,event,false,guid,"caster",flags,0,dest,"destination",destFlags,0,id,nil,nil,extra)
    end
    fire("SPELL_DISPEL",1,"owner",player,"target",player,9001,123)
    eq(relevant,0);eq(reads,0);eq(cancels,0)
    fire("SPELL_STOLEN",2,"owner",player,"target",player,9001,47788)
    eq(relevant,1);eq(cancels,1);eq(reads,0)
    fire("SPELL_SUMMON",3,"owner",player,"Pet-1",pet,9001)
    eq(bar.petOwners["Pet-1"].guid,"owner");eq(reads,1)
    fire("SPELL_CAST_SUCCESS",4,"Pet-1",pet,"target",player,9001)
    eq(reads,2);eq(casts,1);eq(effects[1][1],"owner");eq(effects[1][2],100)
    eq(bar.adaptationSeen,nil)
    local packets=bar.castPackets
    fire("SPELL_CAST_SUCCESS",4,"Pet-1",pet,"target",player,9001)
    eq(reads,3);eq(casts,1);eq(relevant,4)
    clock=100.5
    fire("SPELL_CAST_SUCCESS",5,"Pet-1",pet,"target",player,9001)
    eq(bar.castPackets,packets);eq(reads,4);eq(casts,2);eq(effects[2][1],"owner")
    clock=701
    fire("SPELL_CAST_SUCCESS",6,"Pet-1",pet,"target",player,9001)
    eq(bar.petOwners["Pet-1"],nil);eq(effects[3][1],"Pet-1");eq(reads,5)
    clock=700
    fire("SPELL_CAST_SUCCESS",6,"Pet-1",pet,"target",player,9001)
    eq(casts,4);eq(effects[4][2],700);eq(bar.castPackets,packets)
end)

test('OmniBar enemy state capacity prefers idle records and remains bounded when all timers are active',function()
    local rules={durationEvidence={},chargeTalents={},talents={},pvpTalents={},replacements={},artifacts={},priorityArtifact={},priorityAuras={},aliasPairs={},equivalent={},deathReset={}}
    local addon={enemyRules=rules,cooldowns={[1]={}},GetDuration=function() return 600 end,GetMaxCharges=function() return 1 end}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Evidence(s,id,now)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local bar={zone="pvp"}
    local first=e:Get(bar,"active",100)
    first.spells[1]={key=1,id=1,duration=600,max=1,spent=1,finish=700}
    for i=1,255 do e:Get(bar,"idle"..i,100+i) end
    eq(bar.enemyCount,256)
    e:Get(bar,"new",356)
    eq(bar.enemyCount,256);eq(bar.enemyState.active,first);eq(bar.enemyState.idle1,nil)
    eq(bar.enemyState.idle2.guid,"idle2")
    for _,state in pairs(bar.enemyState) do
        state.spells[1]={key=1,id=1,duration=600,max=1,spent=1,finish=1000}
    end
    e:Get(bar,"allActive",357)
    eq(bar.enemyCount,256);eq(bar.enemyState.active,nil)
    local n=0;for _ in pairs(bar.enemyState) do n=n+1 end;eq(n,256)
    e:Prune(bar,2500,false);eq(bar.enemyCount,0)
end)

test('OmniBar spec reconciliation preserves active recharge progress and shared lockout duration',function()
    local addon={enemyRules={durationEvidence={},chargeTalents={}},cooldowns={[1]={}},
        GetDuration=function(_,id,spec) eq(id,1);return spec==261 and 30 or 60 end,
        GetMaxCharges=function(_,id,spec) return spec==261 and 2 or 1 end}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Evidence(s,id,now)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local s=e:Get({zone="arena"},"rogue",100)
    local c={key=1,id=1,duration=60,max=1,spent=1,finish=160}
    local shared={key=2,id=2,duration=30,max=1,spent=1,finish=140,sharedOnly=true}
    s.spells[1],s.spells[2]=c,shared
    e:SetSpec(s,261,110)
    eq(c.duration,30);eq(c.finish,130);eq(c.max,2);eq(c.spent,1);eq(c.spec,261)
    eq(shared.finish,140);eq(shared.duration,30);eq(shared.spec,261)
    c.spent=2;e:SetSpec(s,259,115)
    eq(c.duration,60);eq(c.finish,160);eq(c.max,1);eq(c.spent,1);eq(c.spec,259)
    eq(shared.finish,140);eq(shared.spec,259)
    e:Advance(c,160);eq(c.finish,nil);eq(c.spent,0)
    e:SetSpec(s,261,161);eq(c.finish,nil);eq(c.spent,0)
end)

test('OmniBar charge completion clears stale correction and reset markers only after the final charge',function()
    local addon={enemyRules={durationEvidence={},chargeTalents={},resets={},reductions={},holyPower={}},cooldowns={[1953]={}}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Proc(s,id,now,notify,critical,stamp,dest)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local state=e:Get({zone="arena"},"mage",100)
    state.spec=62
    local c={key=1953,id=1953,duration=15,max=2,spent=2,finish=110,uncertain=true,resetTarget="X",resetUntil=110}
    state.spells[1953]=c
    local notifications=0
    local notify=function(record) eq(record,c);notifications=notifications+1 end
    e:Effects(state,195676,105,notify,1,"X")
    eq(c.spent,1);eq(c.finish,120);eq(c.uncertain,true);eq(notifications,1)
    e:Effects(state,212801,106,notify,2,"X")
    eq(c.spent,0);eq(c.finish,nil);eq(c.uncertain,nil);eq(c.resetTarget,nil);eq(c.resetUntil,nil);eq(notifications,2)
    c.spent,c.finish,c.uncertain,c.resetTarget,c.resetUntil=2,115,true,"Y",120
    e:Advance(c,114.99);eq(c.spent,2);eq(c.finish,115)
    e:Advance(c,115);eq(c.spent,1);eq(c.finish,130);eq(c.uncertain,true)
    e:Advance(c,145);eq(c.spent,0);eq(c.finish,nil);eq(c.uncertain,nil);eq(c.resetTarget,nil);eq(c.resetUntil,nil)
end)

test('OmniBar legacy cooldown callback cannot recover a charge before its deadline',function()
    local now,clears,hides,starts=109.98,0,0,0
    local bar={settings={showUnused=false},active={}}
    local container={GetParent=function() return bar end}
    local icon={active=true,charges=2,duration=10,Count={SetText=function(self,n) self.text=n end},
        GetParent=function() return container end}
    local cd={finish=110,GetParent=function() return icon end}
    icon.cooldown=cd;bar.active[1]=icon
    local finish=aceSlice("OmniBar/OmniBar.lua","function OmniBar_CooldownFinish(self, force)","function OmniBar_RefreshIcons(self)",
        "local GetTime,ClearCooldown,HideIcon,OmniBar_StartCooldown=...;local OmniBar_Position=function() end;local OmniBar_UpdateBorders=function() end",
        "return OmniBar_CooldownFinish",function() return now end,
        function(i) clears=clears+1;i.cooldown.finish=nil;i.charges=nil end,
        function(b,i) hides=hides+1;i.active=nil end,
        function(b,i,start) starts=starts+1;i.cooldown.finish=start+i.duration end)
    finish(cd);eq(icon.charges,2);eq(cd.finish,110);eq(starts,0)
    now=110;finish(cd);eq(icon.charges,1);eq(cd.finish,120);eq(starts,1)
    now=119.99;finish(cd);eq(clears,0);eq(hides,0)
    now=125;finish(cd);eq(clears,1);eq(hides,1);eq(bar.restorePending,true)
end)

test('OmniBar delayed target death preserves newer cooldown and its pending death watch',function()
    local addon={enemyRules={},cooldowns={}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Relevant(event,id)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local bar={zone='arena'}
    local a,b=e:Get(bar,'rogue',100),e:Get(bar,'hunter',100)
    local old={key=137619,id=137619,spent=1,max=1,duration=60,finish=160,resetTarget='X',resetUntil=160,lastStamp=9}
    local newer={key=131894,id=131894,spent=1,max=1,duration=60,finish=162,resetTarget='X',resetUntil=117,lastStamp=11}
    a.spells[137619]=old; b.spells[131894]=newer
    bar.enemyDeathTargets.X=160
    local updates={}
    local notify=function(s,c) updates[#updates+1]=s.guid end
    e:Death(bar,'Y',104,notify,10);eq(#updates,0)
    e:Death(bar,'X',105,notify,10)
    eq(old.finish,nil);eq(newer.finish,162);eq(bar.enemyDeathTargets.X,117);eq(#updates,1);eq(updates[1],'rogue')
    e:Death(bar,'X',105.1,notify,10);eq(newer.finish,162);eq(#updates,1);eq(bar.enemyDeathTargets.X,117)
    e:Death(bar,'X',106,notify,12);eq(newer.finish,nil);eq(#updates,2);eq(updates[2],'hunter');eq(bar.enemyDeathTargets.X,nil)
    e:Death(bar,'X',107,notify,12);eq(#updates,2)
    newer.spent,newer.finish,newer.resetTarget,newer.resetUntil,newer.lastStamp=1,180,'X',120,13
    bar.enemyDeathTargets.X=120
    e:Death(bar,'X',121,notify,14);eq(newer.finish,180);eq(#updates,2)
    newer.resetUntil=135;bar.enemyDeathTargets.X=135
    e:Death(bar,'X',122,notify);eq(newer.finish,nil);eq(#updates,3)
end)

test('OmniBar full reset clears all spent charges and ignores repeated trigger after a new cast',function()
    local addon={enemyRules={resets={[235219]={122,120,11426,45438}},reductions={},holyPower={}},cooldowns={}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Proc(s,id,now,notify,critical,stamp,dest)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local s=e:Get({zone='arena'},'mage',100);s.spec=64
    local c={key=122,id=122,spent=2,max=2,duration=30,finish=130,uncertain=true}
    local unrelated={key=999999,id=999999,spent=1,max=1,duration=60,finish=160}
    s.spells[122]=c;s.spells[999999]=unrelated
    local calls=0
    local notify=function(record) eq(record,c);calls=calls+1 end
    e:Effects(s,235219,101,notify,77,'mage')
    eq(c.spent,0);eq(c.finish,nil);eq(c.uncertain,nil);eq(calls,1);eq(unrelated.finish,160)
    c.spent,c.finish=1,131
    e:Effects(s,235219,101.1,notify,77,'mage');eq(c.spent,1);eq(c.finish,131);eq(calls,1)
    e:Effects(s,235219,101.2,notify,78,'mage');eq(c.spent,0);eq(c.finish,nil);eq(calls,2)
end)

test('OmniBar critical and hunter damage reductions reject interleaved duplicate packets',function()
    local addon={enemyRules={fireCrit={[133]=true},iceCrit={},hunterHit=19434},cooldowns={}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","local function OlderGuardianEvent(stamp,castStamp)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local bar={zone='arena'}
    local a,b=e:Get(bar,'mageA',100),e:Get(bar,'mageB',100)
    local function record(s,id)
        local c={key=id,id=id,spent=1,max=1,duration=60,finish=160}
        s.spells[id]=c;return c
    end
    local c,d=record(a,190319),record(b,190319)
    a.spec,b.spec=63,63;a.auras[155148]=true;b.auras[155148]=true
    local calls=0;local notify=function() calls=calls+1 end
    e:Proc(a,133,100,notify,true,10,'X')
    e:Proc(a,133,100.1,notify,true,10,'Y')
    e:Proc(a,133,100.2,notify,true,10,'X')
    eq(c.finish,158);eq(calls,2)
    e:Proc(b,133,100.2,notify,true,10,'X');eq(d.finish,159)
    e:Proc(a,133,100.3,notify,false,11,'X');eq(c.finish,158)
    e:Proc(a,133,100.3,notify,true,11,'X');eq(c.finish,157)
    e:Proc(a,133,100.4,notify,true,nil,'X')
    e:Proc(a,133,100.5,notify,true,nil,'X');eq(c.finish,155)
    local h=e:Get(bar,'hunter',100);h.spec=254;h.auras[248443]=true;h.vulnerable={X=110,Y=110}
    local hc=record(h,186257)
    e:Proc(h,19434,100,notify,false,20,'X')
    e:Proc(h,19434,100.1,notify,false,20,'Y')
    e:Proc(h,19434,100.2,notify,false,20,'X');eq(hc.finish,150)
    h.mode='pve';e:Proc(h,19434,100.3,notify,false,21,'X');eq(hc.finish,150)
    for i=1,40 do e:Proc(a,133,100.6,notify,true,100+i,'X') end
    eq(#a.damagePackets,32)
    e:Proc(a,133,102,notify,true,200,'X');eq(#a.damagePackets,1)
end)

test('OmniBar soul heal reductions reject exact repeats and preserve sequential recharge',function()
    local addon={enemyRules={soulHeal={[178963]=true,[228532]=true,[203794]=true,[210042]=true}},cooldowns={}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","local function OlderGuardianEvent(stamp,castStamp)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local bar={zone='arena'}
    local a,b=e:Get(bar,'havoc',100),e:Get(bar,'vengeance',100)
    a.spec,b.spec=577,581;a.auras[201468]=true;b.auras[218612]=true
    local c={key=198013,id=198013,spent=1,max=1,duration=60,finish=160}
    a.spells[198013]=c
    local d={key=203720,id=203720,spent=2,max=2,duration=15,finish=101}
    b.spells[203720]=d
    local calls=0;local notify=function() calls=calls+1 end
    e:Heal(a,178963,100,notify,10,'havoc')
    e:Heal(a,228532,100.1,notify,11,'havoc')
    e:Heal(a,178963,100.2,notify,10,'havoc');eq(c.finish,150);eq(calls,2)
    e:Heal(b,203794,100,notify,10,'vengeance')
    eq(d.spent,1);eq(d.finish,115);eq(calls,3)
    e:Heal(b,210042,100.1,notify,11,'vengeance');eq(d.finish,114)
    e:Heal(b,203794,100.2,notify,10,'vengeance');eq(d.finish,114);eq(calls,4)
    b.auras[218612]=nil;e:Heal(b,203794,100.3,notify,12,'vengeance');eq(d.finish,114)
    b.auras[218612]=true;e:Heal(b,203794,100.4,notify,nil,'vengeance');eq(d.finish,113)
    e:Heal(b,203794,100.5,notify,nil,'vengeance');eq(d.finish,112)
    for i=1,40 do e:Heal(b,203794,100.6,notify,100+i,'vengeance') end
    eq(#b.healPackets,32)
    e:Heal(b,203794,102,notify,200,'vengeance');eq(#b.healPackets,1)
end)

test('OmniBar confirmed spec change clears replacement evidence but preserves observed cooldowns',function()
    local addon={enemyRules={durationEvidence={},chargeTalents={}},cooldowns={[1]={},[2]={parent=1}},
        GetDuration=function(_,id,spec) return id==2 and 60 or 30 end,GetMaxCharges=function() return 1 end}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Evidence(s,id,now)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine
    local s=e:Get({zone='arena'},'enemy',100)
    local c={key=1,id=2,duration=60,max=1,spent=1,finish=160}
    s.spells[1]=c;s.replacements[1]=2;s.talents[2]=100;s.pvpObserved=100
    e:SetSpec(s,62,101);eq(s.replacements[1],2);eq(s.talents[2],100)
    e:SetSpec(s,62,102);eq(s.replacements[1],2)
    e:SetSpec(s,63,103);eq(s.replacements[1],nil);eq(s.talents[2],nil);eq(s.pvpObserved,nil)
    eq(s.spells[1],c);eq(c.id,2);eq(c.finish,160);eq(c.spec,63)
    e:Advance(c,160);eq(c.finish,nil);eq(s.replacements[1],nil)
end)

test('OmniBar ready replacement icon loses stale hint without changing an active cast icon',function()
    local rules={replacements={[2]=true,[3]=true}}
    local cds={[1]={icon=101},[2]={parent=1,icon=102},[3]={parent=1,icon=103}}
    local e={Advance=function() end}
    local function start(bar,i,at) i.cooldown.finish=at+i.duration end
    local function done(cd) cd.finish=nil end
    local ready,sync=aceSlice("OmniBar/OmniBar.lua","local function RefreshReadyReplacement(state,icon)","-- Defaults",
        "local Rules,cooldowns,Engine,OmniBar_StartCooldown,OmniBar_CooldownFinish=...;local GetTime=function() return 100 end",
        "return RefreshReadyReplacement,SyncEnemyCooldown",rules,cds,e,start,done)
    local s={guid='enemy',spec=63,replacements={}}
    local i={active=true,sourceGUID='enemy',spellID=1,lastSpellID=2,displaySpellID=2,cooldown={finish=160},
        icon={SetTexture=function(self,v) self.texture=v end},Count={SetText=function() end}}
    local c={key=1,id=2,duration=60,max=1,spent=1,finish=160,spec=63}
    sync({},s,c,i);eq(i.displaySpellID,2);eq(i.icon.texture,102);eq(i.cooldown.finish,160)
    c.finish=nil;c.spent=0
    sync({},s,c,i);eq(i.displaySpellID,1);eq(i.lastSpellID,1);eq(i.icon.texture,101);eq(i.cooldown.finish,nil)
    s.replacements[1]=3;i.displaySpellID=2;i.lastSpellID=2
    ready(s,i);eq(i.displaySpellID,3);eq(i.icon.texture,103)
    i.displaySpellID=2;s.replacements[1]=2;ready(s,i);eq(i.displaySpellID,2)
end)

test('OmniBar Guardian Angel only shortens the exact original cast',function()
    local addon={enemyRules={guardian=47788},cooldowns={}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Interrupt(s,id,dest,now,notify)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine;local bar={zone='arena'}
    local s=e:Get(bar,'priest',100);s.spec=257;s.auras[200209]=true
    local c={key=47788,id=47788,spent=1,max=1,duration=180,finish=280,lastAt=100,lastStamp=10,dest='X'}
    s.spells[47788]=c
    local calls=0;local notify=function(state,record) eq(state,s);eq(record,c);calls=calls+1 end
    e:TargetAura(bar,s,47788,'X',true,100.1,10)
    e:TargetAura(bar,s,47788,'Y',true,100.2,10);eq(s.guardian.dest,'X')
    e:TargetAura(bar,s,47788,'X',false,110.1,9);eq(s.guardian.removed,nil)
    e:TargetAura(bar,s,47788,'X',false,110.1,20)
    e:FinalizeGuardian(bar,110.2,notify);eq(calls,0);eq(bar.guardianPending,true)
    e:TargetAura(bar,s,47788,'X',false,110.3,20)
    e:FinalizeGuardian(bar,110.6,notify);near(c.finish,200.1);eq(calls,1)
    c.finish,c.lastAt,c.lastStamp=380,200,30
    e:TargetAura(bar,s,47788,'X',true,200.1,30)
    e:TargetAura(bar,s,47788,'X',false,210.1,40)
    -- Even if the cooldown model is corrected before finalization, do not
    -- apply the old aura result to a different cast or replacement record.
    c.finish,c.lastAt,c.lastStamp=390,210,41
    e:FinalizeGuardian(bar,210.6,notify);eq(c.finish,390);eq(calls,1)
    eq(s.guardian,nil)
    c.finish,c.lastAt,c.lastStamp=480,300,50
    e:TargetAura(bar,s,47788,'X',true,300.1,50)
    e:TargetAura(bar,s,47788,'X',false,310.1,60)
    local replacement={key=47788,id=47788,spent=1,max=1,duration=180,finish=480,lastAt=300,lastStamp=50,dest='X'}
    s.spells[47788]=replacement
    e:FinalizeGuardian(bar,310.6,notify);eq(replacement.finish,480);eq(calls,1)
end)

test('OmniBar Guardian Spirit cancellations respect cast order and observed talent',function()
    local addon={enemyRules={guardian=47788},cooldowns={}}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Interrupt(s,id,dest,now,notify)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine;local bar={zone='arena'}
    local s=e:Get(bar,'priest',100);s.spec=257;s.auras[200209]=true
    local c={key=47788,id=47788,spent=1,max=1,duration=180,finish=280,lastAt=100,lastStamp=10,dest='X'}
    s.spells[47788]=c
    local calls=0;local notify=function() calls=calls+1 end
    e:TargetAura(bar,s,47788,'X',true,100.1,10)
    e:CancelGuardian(bar,'X',9);eq(s.guardian.dest,'X')
    e:TargetAura(bar,s,47788,'X',false,110.1,20)
    e:CancelGuardian(bar,'Y',20);eq(s.guardian.removed,110.1)
    e:CancelGuardian(bar,'X',20);eq(s.guardian,nil)
    e:FinalizeGuardian(bar,110.6,notify);eq(c.finish,280);eq(calls,0)
    e:TargetAura(bar,s,47788,'X',true,100.1,10)
    e:TargetAura(bar,s,47788,'X',false,105,15);eq(s.guardian,nil)
    e:TargetAura(bar,s,47788,'X',true,100.1,10)
    e:TargetAura(bar,s,47788,'X',false,110.1,20)
    s.auras[200209]=nil
    e:FinalizeGuardian(bar,110.6,notify);eq(c.finish,280);eq(calls,0)
end)

test('OmniBar Adaptation pairs ambiguous honorable medallion casts in either packet order',function()
    local addon={enemyRules={durationEvidence={},chargeTalents={},talents={},pvpTalents={[195901]=true},replacements={},artifacts={},priorityArtifact={},priorityAuras={},aliasPairs={},equivalent={},deathReset={}},
        cooldowns={[208683]={},[195710]={parent=208683},[195901]={parent=208683}},
        GetDuration=function(_,id) return ({[208683]=120,[195710]=180,[195901]=60})[id] end,
        GetMaxCharges=function() return 1 end}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:ProcCooldown(s,id,now)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine;local bar={zone='arena'}
    local a,b,c,d=e:Get(bar,'A',100),e:Get(bar,'B',100),e:Get(bar,'C',100),e:Get(bar,'D',100)
    local x=e:Cast(a,195710,100,10,'A');eq(x.finish,280)
    local y,duplicate=e:Cast(a,195901,100.2,11,'A')
    eq(y,x);eq(duplicate,true);eq(x.id,195901);eq(x.duration,60);eq(x.finish,160);eq(x.spent,1);eq(x.lastAt,100)
    e:Cast(a,195901,100.4,12,'A');eq(x.finish,160)
    local reverse=e:Cast(b,195901,100,10,'B')
    local r,dup=e:Cast(b,195710,100.2,11,'B');eq(r,reverse);eq(dup,true);eq(r.finish,160);eq(r.id,195901)
    local explicit=e:Cast(c,208683,100,10,'C')
    e:Cast(c,195901,100.2,11,'C');eq(explicit.finish,220);eq(explicit.id,208683)
    local honorable=e:Cast(d,195710,100,10,'D')
    e:Cast(d,195901,102,12,'D');eq(honorable.finish,280);eq(honorable.id,195710)
    e:Lockout(a,208683,105);eq(x.finish,160)
    e:Advance(x,160);eq(x.spent,0);eq(x.finish,nil)
    local fresh=e:Cast(a,195710,161,20,'A');eq(fresh.finish,341);eq(fresh.id,195710)
end)

test('OmniBar shared racial detection prefers known race over incomplete nonshared cast evidence',function()
    local token='Scourge';local visible=true
    local race=aceSlice("OmniBar/OmniBar.lua","local sharedRacialID =","local function ApplySharedLockout(",
        "local UnitRace,UnitGUID,UnitIsPlayer=...","return SharedRacialForGUID",
        function() return 'race',token end,function(unit) if visible and unit=='target' then return 'G' end end,function() return true end)
    local bar={observedRacials={G=20577}}
    local id,known=race(bar,'G');eq(id,7744);eq(known,true)
    token='Orc';id,known=race(bar,'G');eq(id,nil);eq(known,true)
    visible=false;id,known=race(bar,'G');eq(id,nil);eq(known,true)
    bar.observedRacials.G=nil;id,known=race(bar,'G');eq(id,nil);eq(known,false)
    bar.observedRacials.G=59752;id,known=race(bar,'G');eq(id,59752);eq(known,true)
end)

test('OmniBar retains positively identified pet owners across visibility changes and expires them',function()
    local units={arena1='Owner-A',arenapet1='Pet-A'}
    local bitMock={band=function(a,b) if a==4096 then return 4096 else return 0 end end}
    local resolve=aceSlice("OmniBar/OmniBar.lua","local function ResolvePetOwner(","local sharedRacialID",
        "local bit,UnitGUID,UnitIsPlayer,GetUnitName=...","return ResolvePetOwner",
        bitMock,function(unit) return units[unit] end,function(unit) return unit=='arena1' or unit=='target' end,
        function(unit) return unit=='arena1' and 'Alice' or 'Bob' end)
    local bar={}
    local g,n=resolve(bar,'Pet-A','pet',4096,100)
    eq(g,'Owner-A');eq(n,'Alice');eq(bar.petOwners['Pet-A'].expires,700)
    units.arenapet1=nil
    g,n=resolve(bar,'Pet-A','pet',4096,200);eq(g,'Owner-A');eq(n,'Alice')
    units.target='Owner-B';units.targetpet='Pet-A'
    g,n=resolve(bar,'Pet-A','pet',4096,210);eq(g,'Owner-B');eq(n,'Bob')
    units.targetpet=nil
    g=resolve(bar,'Pet-A','pet',4096,809);eq(g,'Owner-B')
    g=resolve(bar,'Pet-A','pet',4096,810);eq(g,'Pet-A');eq(bar.petOwners['Pet-A'],nil)
    for i=1,256 do bar.petOwners['Pet-'..i]={guid='Other',expires=1000} end
    units.arenapet1='Pet-New';g=resolve(bar,'Pet-New','pet',4096,820);eq(g,'Owner-A')
    eq(bar.petOwners['Pet-New'],nil)
    bar.petOwners['Pet-1'].expires=820
    g=resolve(bar,'Pet-New','pet',4096,821);eq(g,'Owner-A');eq(bar.petOwners['Pet-New'].guid,'Owner-A')
    eq(bar.petOwners['Pet-1'],nil)
end)

test('OmniBar shared Spell Lock accepts a third matching alias without restarting the cooldown',function()
    local addon={enemyRules={durationEvidence={},chargeTalents={},talents={},pvpTalents={},replacements={},artifacts={},priorityArtifact={},priorityAuras={},aliasPairs={[119910]=true},equivalent={},deathReset={}},
        cooldowns={[119910]={},[19647]={parent=119910},[132409]={parent=119910}},
        GetDuration=function() return 24 end,GetMaxCharges=function() return 1 end}
    aceSlice("OmniBar/EnemyState.lua","local addon, R = OmniBar, OmniBar.enemyRules","function E:Lockout(s,id,now)",
        "local OmniBar=...","",addon)
    local e=addon.enemyEngine;local bar={zone='arena'}
    local a,z=e:Get(bar,'ownerA',100),e:Get(bar,'ownerB',100)
    local c=e:Cast(a,119910,100,10,'target')
    local d,dup=e:Cast(a,19647,100.1,10,'target');eq(d,c);eq(dup,true)
    d,dup=e:Cast(a,132409,100.2,10,'target');eq(d,c);eq(dup,true)
    eq(c.finish,124);eq(c.spent,1);eq(a.corrections,0)
    d,dup=e:Cast(z,19647,100.2,10,'target');eq(dup,false);eq(d.spent,1)
    d,dup=e:Cast(a,19647,100.3,10,'other');eq(dup,false);eq(d.spent,1)
    d,dup=e:Cast(a,132409,125,11,'target');eq(dup,false);eq(d.finish,149)
end)

test('OmniBar released icon clears stale identity highlights tooltip and skin membership',function()
    local owner,tooltipHides,removed,hidden=nil,0,0,0
    local tooltip={IsOwned=function(self,i) return owner==i end,Hide=function() owner=nil;tooltipHides=tooltipHides+1 end}
    local detach=function(i) if i.MasqueGroup then i.MasqueGroup:RemoveButton(i);i.MasqueGroup=nil end end
    local reset,hide=aceSlice("OmniBar/OmniBar.lua","local function ResetReleasedIcon(icon)","RefreshArenaIdentity = function(bar)",
        "local GameTooltip,DetachMasque=...;local HideIcon","return ResetReleasedIcon,HideIcon",tooltip,detach)
    local function region() return {SetAlpha=function(self,v) self.alpha=v end,SetText=function(self,v) self.text=v end} end
    local i={active=true,testPreview=true,spellID=1,displaySpellID=2,class='MAGE',added=10,sourceGUID='G',sourceName='name',specID=63,lastEvent='CAST',lastEventAt=10,lastSpellID=2,duration=30,maxCharges=2,
        poolIndex=7,Name=region(),TargetTexture=region(),FocusTexture=region(),cooldown={},
        MasqueGroup={RemoveButton=function(self,button) removed=removed+1 end},
        Hide=function(self) hidden=hidden+1;eq(self.active,nil);eq(self.spellID,nil) end}
    owner=i;local other={};local bar={active={other,i}}
    hide(bar,i);eq(#bar.active,1);eq(bar.active[1],other)
    eq(i.class,nil);eq(i.sourceGUID,nil);eq(i.sourceName,nil);eq(i.displaySpellID,nil);eq(i.added,nil)
    eq(i.specID,nil);eq(i.lastSpellID,nil);eq(i.maxCharges,nil);eq(i.testPreview,nil)
    eq(i.TargetTexture.alpha,0);eq(i.FocusTexture.alpha,0);eq(i.Name.text,'')
    eq(i.poolIndex,7);eq(removed,1);eq(tooltipHides,1);eq(hidden,1)
    reset(i);eq(removed,1);eq(tooltipHides,1);eq(hidden,2)
end)

test('OmniBar starting an elapsed cooldown does not resurrect a ready or released icon',function()
    local start=aceSlice("OmniBar/OmniBar.lua","function OmniBar_StartCooldown(self, icon, start)","local function PlayGlow(bar, icon)",
        "","return OmniBar_StartCooldown")
    local bar={settings={swipeAlpha=.65}}
    local icon={active=true,duration=30,alpha=.45,SetAlpha=function(self,v) self.alpha=v end}
    local cd={SetSwipeColor=function(self,r,g,b,a) self.swipe=a end,Show=function(self) self.shows=(self.shows or 0)+1 end}
    icon.cooldown=cd
    cd.SetCooldown=function(self,t,d) eq(t,100);eq(d,30);self.finish=nil;icon.alpha=.45 end
    start(bar,icon,100);eq(cd.finish,nil);eq(icon.alpha,.45);eq(cd.shows,nil);eq(cd.swipe,.65)
    cd.SetCooldown=function(self,t,d) self.finish=nil;icon.active=nil;icon.alpha=0 end
    start(bar,icon,100);eq(icon.alpha,0);eq(cd.shows,nil)
    icon.active=true
    cd.SetCooldown=function(self,t,d) eq(self.finish,t+d) end
    start(bar,icon,200);eq(cd.finish,230);eq(icon.alpha,1);eq(cd.shows,1)
end)

test('OmniBar restoration batches layout and preserves caller ownership of the batch',function()
    local layouts,borders,adds,syncs,advances=0,0,0,0,0
    local added={}
    local engine={Advance=function(self,c,now) advances=advances+1;if c.finish and c.finish<=now then c.finish=nil end end}
    local function add(bar,id,guid,name,init,test,spec,event,shared,c,restoring)
        eq(bar.expiryBatch,true);eq(restoring,true);adds=adds+1;added[#added+1]=guid
        local icon={spellID=c.key,sourceGUID=guid,cooldown={finish=c.finish}}
        bar.active[#bar.active+1]=icon;return icon
    end
    local restore=aceSlice("OmniBar/OmniBar.lua","RestoreEnemyCooldowns = function(bar)","function OmniBar_ReconcileSpells(bar)",
        "local Engine,OmniBar_AddIcon,SyncEnemyCooldown,OmniBar_Position,OmniBar_UpdateBorders=...;local GetTime=function() return 100 end;local OmniBar_IsSpellEnabled=function(bar,id) return id~=4 end;local RestoreEnemyCooldowns",
        "return RestoreEnemyCooldowns",engine,add,function() syncs=syncs+1 end,function() layouts=layouts+1 end,function() borders=borders+1 end)
    local a={key=1,id=1,finish=150};local b={key=2,id=2,finish=180}
    local bar={settings={multiple=true},active={},enemyState={A={guid='A',spells={[1]=a,[3]={key=3,id=3,finish=99}}},B={guid='B',spells={[2]=b,[4]={key=4,id=4,finish=190}}}}}
    restore(bar);eq(adds,2);eq(syncs,2);eq(layouts,1);eq(borders,1);eq(added[1],'B');eq(added[2],'A');eq(bar.expiryBatch,nil);eq(advances,4)
    restore(bar);eq(adds,2);eq(layouts,1)
    bar.active={};bar.expiryBatch=true
    restore(bar);eq(adds,4);eq(layouts,1);eq(borders,1);eq(bar.expiryBatch,true)
    bar.active={};bar.expiryBatch=nil;bar.refreshingIcons=true
    restore(bar);eq(adds,6);eq(layouts,1);eq(bar.expiryBatch,nil)
end)

test('OmniBar expiry sweep keeps restoration in the same layout batch',function()
    local layouts,borders,finishes,restores,reads=0,0,0,0,0
    local now=100
    local engine={FinalizeGuardian=function() end}
    local bar={settings={},active={},restorePending=true}
    local icon={active=true,cooldown={finish=99}};bar.active[1]=icon
    local update=aceSlice("OmniBar/OmniBar.lua","function OmniBar_OnUpdate(self, elapsed)","local function HandleLog(",
        "local Engine,GetTime,OmniBar_CooldownFinish,RestoreEnemyCooldowns,OmniBar_Position,OmniBar_UpdateBorders=...",
        "return OmniBar_OnUpdate",engine,function() reads=reads+1;return now end,
        function(cd) eq(bar.expiryBatch,true);finishes=finishes+1;cd.finish=nil;bar.restorePending=true end,
        function(self) eq(self.expiryBatch,true);eq(self.restorePending,nil);restores=restores+1 end,
        function(self) eq(self.expiryBatch,nil);layouts=layouts+1 end,function() borders=borders+1 end)
    update(bar,.1);eq(reads,0);eq(layouts,0)
    update(bar,.15);eq(reads,1);eq(finishes,1);eq(restores,1);eq(layouts,1);eq(borders,1)
    update(bar,.25);eq(reads,2);eq(layouts,1);eq(restores,1)
    bar.active={};update(bar,.25);eq(reads,2)
    bar.restorePending=true;update(bar,.25);eq(reads,3);eq(restores,2);eq(layouts,2);eq(borders,2)
end)

test('OmniBar configuration refresh rejects obsolete canonical and shared-only records',function()
    local addon={enemyRules={durationEvidence={},chargeTalents={}},
        cooldowns={[1]={},[2]={parent=1},[3]={}},
        GetDuration=function() return 60 end,GetMaxCharges=function() return 1 end}
    assert(loadstring("local OmniBar=...\n"..read("OmniBar/EnemyState.lua")))(addon)
    local e=addon.enemyEngine;local s=e:Get({zone='arena'},'G',100)
    local c={key=1,id=2,spent=1,max=1,duration=60,finish=160}
    s.spells[1]=c;s.replacements[1]=2
    eq(e:Refresh(s,c,101),c);eq(c.finish,160)
    addon.cooldowns[2].parent=3
    eq(e:Refresh(s,c,102),nil);eq(s.spells[1],nil);eq(s.replacements[1],nil)
    local shared={key=3,id=3,spent=1,max=1,duration=30,finish=130,sharedOnly=true}
    s.spells[3]=shared;eq(e:Refresh(s,shared,103),shared);eq(shared.finish,130)
    addon.cooldowns[3]=nil
    eq(e:Refresh(s,shared,104),nil);eq(s.spells[3],nil)
    addon.cooldowns[2].parent=1;s.spells[1]=c;s.replacements[1]=2
    addon.cooldowns[1]=nil
    eq(e:Refresh(s,c,105),nil);eq(s.spells[1],nil);eq(s.replacements[1],nil)
end)

test('OmniBar ready replacement reconciliation accepts confirmed hints and rejects unrelated slots',function()
    local rules={replacements={[2]=true,[4]=true}}
    local cds={[1]={icon=101},[2]={parent=1,icon=102},[3]={icon=103},[4]={parent=3,icon=104}}
    local ready=aceSlice("OmniBar/OmniBar.lua","local function RefreshReadyReplacement(state,icon)","-- Model changes update only visible timers",
        "local Rules,cooldowns=...","return RefreshReadyReplacement",rules,cds)
    local state={replacements={[1]=2}}
    local icon={spellID=1,displaySpellID=1,lastSpellID=1,icon={SetTexture=function(self,v) self.texture=v end}}
    ready(state,icon);eq(icon.displaySpellID,2);eq(icon.lastSpellID,2);eq(icon.icon.texture,102)
    state.replacements[1]=4;ready(state,icon);eq(icon.displaySpellID,1);eq(icon.icon.texture,101)
    state.replacements[1]=2;ready(state,icon);eq(icon.displaySpellID,2)
    cds[2]=nil;ready(state,icon);eq(icon.displaySpellID,1)
    icon.displaySpellID=3;ready(state,icon);eq(icon.displaySpellID,3)
end)

test('sArena combat GUID routing prefers live slots and rejects ambiguous hidden identities',function()
    local live={}
    local mixin={}
    aceSlice("sArena/sArena.lua","function sArenaMixin:ResolveCombatOpponentGUIDs(asValues)","function sArenaMixin:OnEvent(event, ...)",
        "local sArenaMixin,UnitGUID=...","",mixin,function(u) return live[u] end)
    local function frame(guid)
        return {opponentGUID=guid,ResetOpponent=function(self) self.opponentGUID=nil;self.resets=(self.resets or 0)+1 end}
    end
    local a,b,c=frame('A'),frame('B'),frame('C')
    local parent=setmetatable({arena1=a,arena2=b,arena3=c},{__index=mixin})
    local g=parent:ResolveCombatOpponentGUIDs();eq(g[1],'A');eq(g[2],'B');eq(g[3],'C')
    live.arena2='A'
    g=parent:ResolveCombatOpponentGUIDs();eq(g[1],nil);eq(g[2],'A');eq(a.resets,1);eq(a.opponentGUID,nil)
    b.opponentGUID='A';live.arena2=nil
    g=parent:ResolveCombatOpponentGUIDs();eq(g[1],nil);eq(g[2],'A')
    c.opponentGUID='A'
    g=parent:ResolveCombatOpponentGUIDs();eq(g[2],nil);eq(g[3],nil)
    live.arena2='A';live.arena3='A'
    g=parent:ResolveCombatOpponentGUIDs();eq(g[2],'A');eq(g[3],nil)
end)

test('sArena opponent replacement clears prior state and preserves it on temporary invisibility',function()
    local mixin={}
    aceSlice("sArena/sArena.lua","function sArenaFrameMixin:ResetOpponent(guid)","function sArenaFrameMixin:UpdatePlayer(unitEvent)",
        "local sArenaFrameMixin=...","",mixin)
    local calls={}
    local f=setmetatable({opponentGUID='A',visibleAura={},visibleAuras={},specID=63,class='MAGE',currHp=30,wasDead=true,
        currentAuraSpellID=123,currentAuraDuration=8,currentAuraStartTime=100,testControlIndex=2,testControlGeneration=4,
        SpecIcon={Hide=function() end},Name={SetText=function(self,v) self.value=v end}},{__index=mixin})
    for _,method in ipairs({'ClearInterrupt','ResetCastBar','ResetDR','ResetTrinket','ResetRacial','UpdateClassIcon','SetMysteryPlayer'}) do
        f[method]=function(self) calls[method]=(calls[method] or 0)+1;if method=='UpdateClassIcon' then eq(self.currentAuraStartTime,0) end end
    end
    f:CheckOpponentGUID(nil);f:CheckOpponentGUID('A');eq(next(calls),nil);eq(f.currentAuraSpellID,123)
    f:CheckOpponentGUID('B');eq(f.opponentGUID,'B');eq(f.visibleAuras,nil);eq(f.currentAuraSpellID,nil)
    eq(f.specID,nil);eq(f.class,nil);eq(f.currHp,nil);eq(f.wasDead,nil);eq(f.testControlIndex,nil)
    eq(f.testControlGeneration,5);eq(f.Name.value,'')
    for _,n in pairs(calls) do eq(n,1) end
    f:CheckOpponentGUID('B');eq(calls.ResetDR,1)
    f:ResetOpponent();eq(f.opponentGUID,nil);eq(calls.ResetDR,2)
    f:CheckOpponentGUID('C');eq(f.opponentGUID,'C');eq(calls.ResetDR,2)
end)

test('sArena and BigDebuffs portrait ownership rejects mismatched live opponent identity',function()
    local guid='new'
    local visible=function() return true end
    local owner={unit='arena1',opponentGUID='old',ClassIcon={IsVisible=visible},IsVisible=visible,
        parent={db={}},IsPortraitControlSpell=function() return true end}
    local bd={active=true,updates=0,UNIT_AURA=function(self,u) eq(u,'arena1');self.updates=self.updates+1 end}
    local globals={sArenaEnemyFrame1=owner}
    local getOwner=aceSlice("BigDebuffs/BigDebuffs.lua","local function ArenaPortraitIdentityMatches(unit, owner)","function BigDebuffs:UNIT_AURA(unit)",
        "local BigDebuffs,_G,UnitGUID=...;local unitKeys={arena1='arena'};local anchors={sArena={units={arena1='sArenaEnemyFrame1'}}};local SafeFrame=function(f) return type(f)=='table' end",
        "return ArenaControlOwner",bd,globals,function() return guid end)
    eq(getOwner('arena1'),nil);bd:OnSArenaPortraitChanged('arena1',owner);eq(bd.updates,0)
    owner.opponentGUID='new';eq(getOwner('arena1'),owner)
    bd:OnSArenaPortraitChanged('arena1',owner);eq(bd.updates,1)
    owner.unit='arena2';eq(getOwner('arena1'),nil);bd:OnSArenaPortraitChanged('arena1',owner);eq(bd.updates,1)
    owner.unit='arena1';guid=nil;eq(getOwner('arena1'),owner)
    bd:OnSArenaPortraitChanged('arena1',owner);eq(bd.updates,2)
    bd:OnSArenaPortraitChanged('arena1',{});eq(bd.updates,2)
end)

test('sArena uses matching BigDebuffs interrupt duration only with confirmed live identity',function()
    portraitClock=2600;portraitExists=true;portraitAuras={};portraitTimers={}
    local enabled=true
    local bd={Spells={[2139]={type='interrupts',duration=6}},IsSArenaAuraIntegrationActive=function() return enabled end}
    local calls=0
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:GetSArenaInterruptDuration(unit, spellID, base)","function BigDebuffs:FindInterruptUnit(guid)",
        "local BigDebuffs,InterruptDuration,UnitGUID=...;local InterruptEventSpell=function(_,id) return id end",
        "",bd,function(unit,base) eq(unit,'arena1');calls=calls+1;return base*0.7 end,function(u) return u=='arena1' and portraitExists and portraitGUID end)
    BigDebuffs=bd
    local f=portraitFrame()
    f:FindInterrupt("SPELL_INTERRUPT",2139,800,"mage",4)
    near(f.currentInterruptDuration,4.2);near(f.currentInterruptExpirationTime,2604.2);eq(calls,1)
    f:ClearInterrupt();enabled=false
    f:FindInterrupt("SPELL_INTERRUPT",2139,801,"mage",4)
    near(f.currentInterruptDuration,6);eq(calls,1)
    f:ClearInterrupt();enabled=true;f.opponentGUID='old'
    f:FindInterrupt("SPELL_INTERRUPT",2139,802,"mage",4)
    near(f.currentInterruptDuration,6);eq(calls,1)
    f:ClearInterrupt();f.opponentGUID=portraitGUID;bd.Spells[2139].duration=5
    f:FindInterrupt("SPELL_INTERRUPT",2139,803,"mage",4)
    near(f.currentInterruptDuration,6);eq(calls,1)
    BigDebuffs=nil
end)

test('FrameSort sArena containers keep spacing and restoration bound to their original owner',function()
    local previous=sArena
    local locked=false
    local a={WoW={Frame={ContainerType={EnemyArena=1},LayoutType={Hard=1}},Events={},Api={InCombatLockdown=function() return locked end}},
        Providers={All={}},Language={LuaEx={SafeGet=function(_,v,keys) for _,k in ipairs(keys) do if type(v)~='table' then return end;v=v[k] end;return v end}},
        Logging={Log={Error=function() end,Bug=function() end}}}
    local function owner(gap,direction)
        local settings={spacing=gap,growthDirection=direction}
        return {db={profile={currentLayout='BlizzArena',layoutSettings={BlizzArena=settings}}},
            UpdateFrameSettings=function(self,s) eq(s,settings);self.restores=(self.restores or 0)+1 end}
    end
    local first,second=owner(12,3),owner(40,4)
    sArena=first;load('FrameSort/Providers/sArena.lua','FrameSort',a)
    local provider=a.Providers.sArena
    local old=provider:Containers()[1];old.PostSort()
    locked=true;eq(old.RestoreSort(),false);eq(first.restores,nil)
    locked=false;sArena=second
    local current=provider:Containers()[1]
    eq(old.Frame,first);eq(old.Spacing().Horizontal,12);eq(old.GrowthDirection(),3)
    eq(current.Frame,second);eq(current.Spacing().Horizontal,40);eq(current.GrowthDirection(),4)
    old.PostSort();eq(current.RestoreSort(),false)
    current.PostSort();eq(old.RestoreSort(),false);eq(second.restores,nil)
    eq(current.RestoreSort(),true);eq(second.restores,1);eq(first.restores,nil)
    eq(current.RestoreSort(),false)
    sArena=previous
end)

test('FrameSort sArena restore failures remain retryable and recursive restores are rejected',function()
    local previous=sArena
    local errors,attempts=0,0
    local settings={spacing=20,growthDirection=1}
    local a={WoW={Frame={ContainerType={EnemyArena=1},LayoutType={Hard=1}},Events={},Api={InCombatLockdown=function() return false end}},
        Providers={All={}},Language={LuaEx={SafeGet=function(_,v,keys) for _,k in ipairs(keys) do if type(v)~='table' then return end;v=v[k] end;return v end}},
        Logging={Log={Error=function() errors=errors+1 end,Bug=function() end}}}
    local container
    sArena={db={profile={currentLayout='BlizzArena',layoutSettings={BlizzArena=settings}}},
        UpdateFrameSettings=function(self,s) attempts=attempts+1;eq(s,settings);eq(container.RestoreSort(),false);if attempts==1 then error('injected restore failure') end end}
    load('FrameSort/Providers/sArena.lua','FrameSort',a)
    container=a.Providers.sArena:Containers()[1];container.PostSort()
    eq(container.RestoreSort(),false);eq(errors,1);eq(attempts,1)
    eq(container.RestoreSort(),true);eq(attempts,2);eq(container.RestoreSort(),false)
    sArena=previous
end)

test('sArena constructs all layout frames before shared geometry and portrait updates',function()
    local mixin={}
    local settings={castBar={},dr={},specIcon={},trinket={},racial={}}
    local db={profile={currentLayout='BlizzArena',layoutSettings={BlizzArena=settings},drCategories={Stun=false}}}
    local ready,applied,updates=0,0,0
    local layout={optionsTable={},Initialize=function(self,frame) assert(frame.reset);ready=ready+1 end}
    mixin.layouts={BlizzArena=layout}
    aceSlice("sArena/sArena.lua","function sArenaMixin:SetLayout(_, layout)","function sArenaMixin:SetupDrag(",
        "local sArenaMixin,db=...;local InCombatLockdown=function() return false end;local IsInInstance=function() return true,'arena' end;local IsolateOptions=function() end;local sArenaLegionLibStub=function() return {NotifyChange=function() end} end",
        "",mixin,db)
    local o=setmetatable({db=db,drCategories={'Stun'},optionsTable={args={layoutSettingsGroup={}}}}, {__index=mixin})
    function o:ValidateProfile() end
    for i=1,3 do
        o['arena'..i]={ResetLayout=function(self) self.reset=true end,
            ResetDRCategory=function() eq(ready,3);eq(applied,6) end,
            UpdatePlayer=function() eq(ready,3);eq(applied,6);updates=updates+1 end}
    end
    local methods={UpdateCastBarSettings='castBar',UpdateDRSettings='dr',UpdateSpecIconSettings='specIcon',
        UpdateTrinketSettings='trinket',UpdateRacialSettings='racial',UpdateFrameSettings=false}
    for method,key in pairs(methods) do
        o[method]=function(self,s)
            eq(ready,3);eq(updates,0);eq(s,key and settings[key] or settings)
            if method=='UpdateFrameSettings' then eq(applied,5) end
            applied=applied+1
        end
    end
    o:SetLayout(nil,'BlizzArena')
    eq(ready,3);eq(applied,6);eq(updates,3)
end)

test('sArena disabled portrait preview clears state and invalidates pending samples',function()
    local mixin={}
    local texCalls,updates=0,0
    aceSlice("sArena/Modules/Test.lua","local testControls","-- Representative level-110 mana user",
        "local sArenaFrameMixin,GetSpellTexture=...;local GetTime=function() return 100 end",
        "",mixin,function(id) texCalls=texCalls+1;return id end)
    local mode="off"
    local f=setmetatable({testControlIndex=2,testControlGeneration=4,currentAuraSpellID=853,
        currentAuraTexture=853,currentAuraSourceGUID="old",currentAuraDuration=6,currentAuraStartTime=90,
        GetEffectivePortraitAuraMode=function() return mode end,UpdateClassIcon=function() updates=updates+1 end},{__index=mixin})
    f:PlayTestControl(2,100)
    eq(f.testControlIndex,nil);eq(f.testControlGeneration,5);eq(f.currentAuraSpellID,nil)
    eq(f.currentAuraSourceGUID,nil);eq(f.currentAuraDuration,0);eq(texCalls,0);eq(updates,1)
    mode="cc";f:PlayTestControl(1,100)
    eq(f.testControlIndex,1);eq(f.currentAuraSpellID,118);eq(f.testControlGeneration,6)
    eq(f.currentAuraDuration,8);eq(texCalls,1);eq(updates,2)
end)

test('sArena restarting preview cancels queued dismissal outside combat only',function()
    local mixin={}
    local locked=true
    local zone="none"
    aceSlice("sArena/Modules/Test.lua","local testHealth","function sArenaMixin:HideTest()",
        "local sArenaMixin,InCombatLockdown,IsInInstance=...;local GetTime=function() return 100 end",
        "",mixin,function() return locked end,function() return true,zone end)
    local o=setmetatable({db={},pendingHideTest=true,testing=true},{__index=mixin})
    o:Test();eq(o.pendingHideTest,true)
    locked=false;zone="arena";o:Test();eq(o.pendingHideTest,true)
    zone="none";o:Test();eq(o.pendingHideTest,nil);eq(o.testing,true)
end)

test('sArena allocation-free GUID routing matches reference for every three-slot identity combination',function()
    local mixin,live={},{}
    aceSlice("sArena/sArena.lua","function sArenaMixin:ResolveCombatOpponentGUIDs(asValues)","function sArenaMixin:OnEvent(event, ...)",
        "local sArenaMixin,UnitGUID=...","",mixin,function(u) return live[u] end)
    local function frame(guid)
        return {opponentGUID=guid,ResetOpponent=function(self) self.opponentGUID=nil;self.resets=(self.resets or 0)+1 end}
    end
    local ids={false,'A','B','C'}
    local function reference(liveIDs,cachedIDs)
        local claimed,counts,result,resets={},{},{},{}
        for i=1,3 do local g=liveIDs[i];if g then claimed[g]=claimed[g] or i end end
        for i=1,3 do local g=cachedIDs[i];if not liveIDs[i] and g then
            if claimed[g] then resets[i]=true else counts[g]=(counts[g] or 0)+1 end
        end end
        for i=1,3 do
            local g=liveIDs[i];local cg=cachedIDs[i]
            if g and claimed[g]==i then result[i]=g
            elseif not g and cg and not resets[i] and counts[cg]==1 then result[i]=cg end
        end
        return result,resets
    end
    for code=0,4095 do
        local n=code
        local l,c={},{}
        for i=1,3 do l[i]=ids[n%4+1];n=math.floor(n/4) end
        for i=1,3 do c[i]=ids[n%4+1];n=math.floor(n/4) end
        local parent=setmetatable({}, {__index=mixin})
        for i=1,3 do live['arena'..i]=l[i] or nil;parent['arena'..i]=frame(c[i] or nil) end
        local expected,resets=reference(l,c)
        local a,b,c=parent:ResolveCombatOpponentGUIDs(true)
        eq(a,expected[1]);eq(b,expected[2]);eq(c,expected[3])
        for i=1,3 do eq(parent['arena'..i].resets,resets[i] and 1 or nil) end
    end
end)

test('ATT and BigDebuffs rebind FrameSort and ignore obsolete callbacks even when an API returns',function()
    local savedAPI,savedBD,savedRegistered,savedCallback,savedChanged,savedLock=FrameSortApi,BigDebuffs,A.frameSortRegistered,A.frameSortCallback,A.frameSortChanged,InCombatLockdown
    local refreshes,locked=0,false
    InCombatLockdown=function() return locked end
    BigDebuffs={active=true,UNIT_AURA_ALL_UNITS=function() refreshes=refreshes+1 end}
    slice('BigDebuffs/BigDebuffs.lua','function BigDebuffs:ConnectFrameSort()','function BigDebuffs:OnEnable()')
    local function provider()
        return {callbacks={},RegisterPostSortCallback=function(self,fn) self.callbacks[#self.callbacks+1]=fn end}
    end
    local first,second=provider(),provider()
    local function connect(s)
        FrameSortApi=s and {v3={Sorting=s}} or nil
        A.registerFrameSort();BigDebuffs:ConnectFrameSort()
    end
    local function fire(s)
        for _,fn in ipairs(s.callbacks) do fn() end
    end
    A.frameSortRegistered,A.frameSortCallback=nil,nil
    connect(first);connect(first);eq(#first.callbacks,2)
    A.frameSortChanged=false;fire(first);eq(A.frameSortChanged,true);eq(refreshes,1)
    connect(second);eq(#second.callbacks,2)
    A.frameSortChanged=false;fire(first);eq(A.frameSortChanged,false);eq(refreshes,1)
    locked=true;fire(second);eq(A.frameSortChanged,true);eq(refreshes,1);eq(BigDebuffs.pendingUnitFrameRefresh,true)
    locked=false;connect(first);eq(#first.callbacks,4)
    A.frameSortChanged=false;fire(second);eq(A.frameSortChanged,false);eq(refreshes,1)
    fire(first);eq(A.frameSortChanged,true);eq(refreshes,2)
    connect(nil);A.frameSortChanged=false;fire(first);eq(A.frameSortChanged,false);eq(refreshes,2)
    FrameSortApi,BigDebuffs,A.frameSortRegistered,A.frameSortCallback,A.frameSortChanged,InCombatLockdown=savedAPI,savedBD,savedRegistered,savedCallback,savedChanged,savedLock
end)

test('BigDebuffs retries FrameSort connection after the dependency publishes its API',function()
    local oldAPI=FrameSortApi
    local callbacks,queued={},{}
    local bd={active=true}
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:ConnectFrameSort()","function BigDebuffs:ConnectOmniCC()",
        "local BigDebuffs=...","",bd)
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:ArenaUILoaded(","function BigDebuffs:ArenaUpdate(",
        "local BigDebuffs,C_Timer=...;local InstallRaidHooks=function() end","",bd,{After=function(delay,fn) eq(delay,0);queued[#queued+1]=fn end})
    FrameSortApi=nil
    bd:ArenaUILoaded(nil,"FrameSort");bd:ArenaUILoaded(nil,"FrameSort")
    eq(#queued,1);eq(bd.frameSortConnected,nil)
    local provider={RegisterPostSortCallback=function(_,fn) callbacks[#callbacks+1]=fn end}
    FrameSortApi={v3={Sorting=provider}}
    queued[1]();eq(bd.frameSortConnected,true);eq(#callbacks,1);eq(bd.frameSortLoadPending,nil)
    bd:ArenaUILoaded(nil,"FrameSort");eq(#queued,2)
    queued[2]();eq(#callbacks,1)
    bd:ArenaUILoaded(nil,"FrameSort");bd.active=false;FrameSortApi=nil
    queued[3]();eq(bd.frameSortLoadPending,nil);eq(#callbacks,1)
    FrameSortApi=oldAPI
end)

test('FrameSort dispatches late sArena loads without waking unrelated modules',function()
    local previous=sArena
    local registered,sorts,hooks,errors={},0,0,0
    local frame={RegisterEvent=function(_,event) registered[event]=true end,SetScript=function(self,event,fn) self.handler=fn end}
    local function unused() error("unrelated event pipeline invoked") end
    local a={WoW={Api={CreateFrame=function() return frame end,hooksecurefunc=function(owner,key,fn)
            hooks=hooks+1;local original=owner[key];owner[key]=function(self,...) original(self,...);fn(self,...) end
        end},Frame={},WowEx={},Capabilities={HasSpecializations=function() return false end,HasEnemySpecSupport=function() return false end,HasPvPMatchState=function() return false end}},
        Modules={Sorting={SortedUnits={ProcessEvent=unused}},Inspector={CanRun=function() return false end},AutoLeader={},HidePlayer={}},
        Providers={All={}},Scheduling={Scheduler={ProcessEvent=unused}},Language={LuaEx={}},
        Logging={Log={Error=function() errors=errors+1 end,Bug=unused}}}
    load("FrameSort/WoW/Events.lua","FrameSort",a)
    load("FrameSort/Providers/sArena.lua","FrameSort",a)
    load("FrameSort/Modules/EventDispatcher.lua","FrameSort",a)
    local provider=a.Providers.sArena
    provider:RegisterRequestSortCallback(function(_,reason) sorts=sorts+1 end)
    sArena=nil;provider:Init()
    a.Modules.EventDispatcher:Init();eq(registered.ADDON_LOADED,true)
    frame.handler(frame,"ADDON_LOADED","Unrelated");eq(sorts,0)
    frame.handler(frame,"ADDON_LOADED","sArena");eq(sorts,0)
    sArena={UpdateFrameSettings=function() end}
    frame.handler(frame,"ADDON_LOADED","sArena");eq(sorts,1);eq(hooks,1)
    sArena:UpdateFrameSettings();eq(sorts,2)
    frame.handler(frame,"ADDON_LOADED","sArena");eq(hooks,1);eq(sorts,3)
    eq(errors,0);sArena=previous
end)

test('ATT dropdown private prefix leaves another MSA library and its frames untouched',function()
    local source=read("ATT/libs/MSA-ATTDropDownMenu.lua")
    local first=assert(source:find("function ATT_MSA_DropDownMenu_SetText(",1,true))
    local last=assert(source:find("function ATT_MSA_DropDownMenu_ClearAll(",first,true))
    local externalCalls,privateCalls=0,0
    local external=function() externalCalls=externalCalls+1 end
    local env=setmetatable({MSA_DropDownMenu_SetText=external,
        MSA_DropDownList1={owner="external"},
        ATT_MSA_DropDownList1={owner="ATT"}},{__index=_G})
    env._G=env
    local frame={GetName=function() return "ATTTestDropdown" end}
    env.ATTTestDropdownText={SetText=function(self,text) privateCalls=privateCalls+1;self.value=text end,GetText=function(self) return self.value end}
    setfenv(assert(loadstring(source:sub(first,last-1),"@ATT dropdown namespace")),env)()
    env.ATT_MSA_DropDownMenu_SetText(frame,"Mage")
    eq(env.ATT_MSA_DropDownMenu_GetText(frame),"Mage");eq(privateCalls,1);eq(externalCalls,0)
    eq(env.MSA_DropDownMenu_SetText,external);eq(env.MSA_DropDownList1.owner,"external")
    eq(env.ATT_MSA_DropDownList1.owner,"ATT")
    for _,path in ipairs({"ATT/libs/MSA-ATTDropDownMenu.lua","ATT/libs/LibATTSimpleOptions.lua","ATT/ATT.lua"}) do
        assert(not read(path):find("%f[%w_]MSA_"),"unprefixed MSA identifier in "..path)
    end
end)

test('five addon manifests and primary XML templates have distinct global names',function()
    local names={}
    local function claim(name,path)
        if name:sub(1,1)=="$" then return end
        assert(not names[name],name.." collides between "..tostring(names[name]).." and "..path)
        names[name]=path
    end
    for _,path in ipairs({"ATT/ATT.toc","BigDebuffs/BigDebuffs.toc","OmniBar/OmniBar.toc","FrameSort/FrameSort.toc","sArena/sArena.toc"}) do
        for row in read(path):gmatch("[^\r\n]+") do
            local list=row:match("^## SavedVariables[^:]*:%s*(.+)$")
            if list then for name in list:gmatch("[%w_]+") do claim(name,path) end end
        end
    end
    for _,path in ipairs({"ATT/libs/LibATTButtonFlash.xml","BigDebuffs/BigDebuffs.xml","OmniBar/OmniBar.xml","sArena/sArena.xml"}) do
        local source=read(path):gsub("<!%-%-.-%-%->","")
        for name in source:gmatch('<[%w]+[^>]- name="([^"]+)"') do claim(name,path) end
    end
end)

test('BigDebuffs interrupt packets match sArena aliases without merging independent sources or schools',function()
    local now=100
    local spells={}
    local ids={19647,119910,132409,115781,119911,171138,171139,171140,91802,106839,93985,231665}
    for _,id in ipairs(ids) do spells[id]={type="interrupts",duration=6} end
    local bd={active=true,Spells=spells,units={},db={profile={unitFrames={enabled=true},raidFrames={},nameplates={}}}}
    local tracked={}
    function bd:FindInterruptUnit() return "arena1" end
    function bd:TrackInterrupt(guid,id,duration,school)
        self.units[guid]=self.units[guid] or {locks={}}
        tracked[#tracked+1]={id=id,school=school,finish=now+duration}
    end
    local auraTime=aceSlice("BigDebuffs/BigDebuffs.lua","local function AuraTime(value)","-- Only known persistent totem auras.","","return AuraTime")
    aceSlice("BigDebuffs/BigDebuffs.lua","local interruptPacketAliases = {","function BigDebuffs:UNIT_AURA_ALL_UNITS(fromSort)",
        "local BigDebuffs,GetTime,AuraTime=...;local function InterruptDuration(_,base) return base end;local function InterruptEventSpell(_,id) if id==91807 then return 91802 elseif id==31935 then return 231665 end return id end",
        "",bd,function() return now end,auraTime)
    local function fire(stamp,id,source,school)
        bd:COMBAT_LOG_EVENT_UNFILTERED(nil,stamp,"SPELL_INTERRUPT",false,source,"source",0,0,"target","target",0,0,id,"spell",1,100,"interrupted",school)
    end
    fire(10,119910,"pet",4);now=100.2;fire(10,19647,"pet",4);fire(10,132409,"pet",4)
    eq(#tracked,1);eq(tracked[1].id,119910);near(tracked[1].finish,106)
    fire(10,19647,"other",4);fire(10,19647,"pet",16);fire(11,19647,"pet",4);eq(#tracked,4)
    fire(12,115781,nil,4);fire(12,119911,nil,4);eq(#tracked,6)
    fire(13,171139,"pet",4);fire(13,171140,"pet",4);fire(13,171138,"pet",4);eq(#tracked,7)
    fire(14,91807,"ghoul",4);fire(14,91802,"ghoul",4);eq(#tracked,8)
    fire(15,31935,"paladin",4);fire(15,231665,"paladin",4);eq(#tracked,9)
    fire(16,93985,"druid",4);fire(16,106839,"druid",4);eq(#tracked,10)
end)

test('ATT and BigDebuffs defer combat-exit refresh until lockdown really ends',function()
    local locked=true
    local att,state={},{}
    local anchors,skins,refreshes=0,0,0
    function att:ApplyAnchorSettings() assert(not locked);anchors=anchors+1 end
    function att:RefreshMasque() assert(not locked);skins=skins+1 end
    local bd={pendingRaidRefresh=true,pendingUnitFrameRefresh=true}
    function bd:Refresh()
        assert(not locked);eq(self.pendingRaidRefresh,nil);eq(self.pendingUnitFrameRefresh,nil)
        refreshes=refreshes+1
    end
    local function inCombat() return locked end
    aceSlice("ATT/ATT.lua","function ATT:PLAYER_REGEN_ENABLED()","function ATT:PLAYER_LOGIN()",
        "local ATT,A,InCombatLockdown=...","",att,state,inCombat)
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:PLAYER_REGEN_ENABLED()","local priorityDebuffSet",
        "local BigDebuffs,InCombatLockdown=...","",bd,inCombat)
    att:PLAYER_REGEN_ENABLED();bd:PLAYER_REGEN_ENABLED()
    eq(state.refreshSoon,nil);eq(anchors,0);eq(skins,0);eq(refreshes,0)
    eq(bd.pendingRaidRefresh,true);eq(bd.pendingUnitFrameRefresh,true)
    locked=false
    att:PLAYER_REGEN_ENABLED();bd:PLAYER_REGEN_ENABLED()
    eq(state.refreshSoon,true);eq(anchors,1);eq(skins,1);eq(refreshes,1)
    bd:PLAYER_REGEN_ENABLED();eq(refreshes,1)
end)

test('ATT and OmniBar reject invalid Masque groups and ignore callbacks from obsolete APIs',function()
    local current
    local callbacks={}
    local function provider(group)
        return {Group=function() return group end,Register=function(self,name,fn)
            callbacks[self]=callbacks[self] or {};callbacks[self][name]=fn
        end}
    end
    local function get() return current end
    local added,removed,attRefresh,omniRefresh=0,0,0,0
    local group={Buttons={},AddButton=function(self,icon) self.Buttons[icon]=true;added=added+1 end,
        RemoveButton=function(self,icon) self.Buttons[icon]=nil;removed=removed+1 end}
    local cd={GetFrameLevel=function() return 2 end}
    local icon={cd=cd,castFlash={SetFrameLevel=function() end},timerKey=1}
    local oi={active=true,spellID=123,GetNormalTexture=function() end}
    local att={ApplyIconTextureBorder=function() attRefresh=attRefresh+1 end}
    local omni={bars={{icons={oi}}}}
    local attach,skin=aceSlice("ATT/ATT.lua","local function masqueEnabled(icon)","local function CreateIcon(anchor)",
        "local ATT,getMasque,anchors=...","return attachMasque,masqueEnabled",att,get,{{icons={icon}}})
    local detach=aceSlice("OmniBar/OmniBar.lua","local function DetachMasque(icon)","local function StopGlow(icon)","","return DetachMasque")
    local apply,has=aceSlice("OmniBar/OmniBar.lua","local function HasMasqueSkin(icon)","local masqueDriver=CreateFrame",
        "local OmniBar,GetMasque,DetachMasque,cooldowns,OmniBar_ConfigureIcon=...",
        "return ApplyMasque,HasMasqueSkin",omni,get,detach,{[123]={name="Test"}},function() omniRefresh=omniRefresh+1 end)
    current=provider(true);eq(attach(icon),false);apply(oi,{name="Test"});eq(oi.MasqueGroup,nil)
    current=provider({Deleted=true,AddButton=function() error("deleted group used") end})
    eq(attach(icon),false);apply(oi,{name="Test"});eq(added,0)
    current={Group=function() error("group unavailable") end}
    eq(attach(icon),false);apply(oi,{name="Test"})
    oi.MasqueGroup=true;detach(oi);eq(oi.MasqueGroup,nil)
    current=provider(group);local first=current
    att:RefreshMasque();omni:RefreshMasque()
    eq(added,2);assert(skin(icon));assert(has(oi))
    att:RefreshMasque();omni:RefreshMasque();eq(added,2)
    callbacks[first]["Ability Team Tracker"]();callbacks[first].OmniBar()
    local a,o=attRefresh,omniRefresh
    current=provider(group);local second=current
    callbacks[first]["Ability Team Tracker"]();callbacks[first].OmniBar()
    eq(attRefresh,a);eq(omniRefresh,o)
    att:RefreshMasque();omni:RefreshMasque()
    a,o=attRefresh,omniRefresh
    callbacks[first]["Ability Team Tracker"]();callbacks[first].OmniBar()
    eq(attRefresh,a);eq(omniRefresh,o)
    callbacks[second]["Ability Team Tracker"]();callbacks[second].OmniBar()
    eq(attRefresh,a+1);eq(omniRefresh,o+1)
    eq(added,2);eq(removed,0)
end)

test('OmniBar shares one synchronous aura scan across active bars without sharing model state',function()
    local reads,clocks,names,gets=0,0,0,0
    local guid,visible,list="G",true,{1,2}
    local omni={bars={{settings={}},{settings={}},{settings={},disabled=true},{settings={},testing=true}}}
    local engine={}
    function engine:Get(bar,g,now,name)
        gets=gets+1
        bar.enemyState=bar.enemyState or {}
        bar.enemyState[g]=bar.enemyState[g] or {auras={}}
        return bar.enemyState[g]
    end
    function engine:HasAura(s,id) return s.auras[id]~=nil end
    function engine:Aura(s,id,active)
        s.auras[id]=active and true or nil
    end
    local rules={modeAuras={[1]=true},auraEvidence={[2]=true},priorityAuras={}}
    local dispatch=aceSlice("OmniBar/OmniBar.lua","local function ReadVisibleAuras(unit)","function OmniBar_OnEvent",
        "local OmniBar,Engine,Rules,UnitAura,GetTime,GetUnitName,UnitGUID,UnitIsVisible=...;local IsHostilePlayer=function() return true end;local SyncEnemyCooldown=function() end",
        "return DispatchVisibleAuras",omni,engine,rules,
        function(_,i) reads=reads+1;if list[i] then return "Aura",nil,nil,nil,nil,nil,30,nil,nil,nil,list[i] end end,
        function() clocks=clocks+1;return 10 end,function() names=names+1;return "Enemy" end,
        function() return guid end,function() return visible end)
    dispatch("target")
    eq(reads,3);eq(clocks,1);eq(names,1);eq(gets,2)
    local a,b=omni.bars[1].enemyState.G,omni.bars[2].enemyState.G
    assert(a~=b and a.visibleEvidence~=b.visibleEvidence)
    eq(a.auras[2],30);eq(b.auras[2],30)
    eq(omni.bars[3].enemyState,nil);eq(omni.bars[4].enemyState,nil)
    list={};visible=false;dispatch("target");eq(reads,4);eq(a.visibleEvidence[2],true)
    visible=true;dispatch("target");eq(reads,5);eq(a.auras[2],nil);eq(b.auras[2],nil)
    guid="G2";list={2};dispatch("focus");eq(reads,7)
    eq(omni.bars[1].enemyState.G2.auras[2],30);eq(a.auras[2],nil)
    omni.bars[1].disabled=true;omni.bars[2].testing=true
    dispatch("target");eq(reads,7)
end)

test('ATT status and options use the installed TOC version',function()
    local source=read("ATT/Spells/spell_lib_defaults.lua")
    local start=assert(source:find("A.name=addon",1,true))
    local ending=assert(source:find("A.TocVersion=70300; A.BLANK={}",start,true))
    local chunk=source:sub(start,ending+#"A.TocVersion=70300; A.BLANK={}"-1)
    local state={}
    local version=assert(read("ATT/ATT.toc"):match("## Version:%s*([^\r\n]+)"))
    local fn=assert(loadstring("local A,addon,GetAddOnMetadata=...\n"..chunk))
    fn(state,"ATT",function(name,key) eq(name,"ATT");eq(key,"Version");return version end)
    eq(state.version,version);eq(state.TocVersion,70300)
    fn(state,"ATT",function() return "" end);eq(state.version,"unknown")
    fn(state,"ATT",nil);eq(state.version,"unknown")
    local main=read("ATT/ATT.lua")
    assert(main:find('version:SetText("ATT "..A.version.." · Legion 7.3.5")',1,true))
    assert(main:find("print(A.version..",1,true))
end)

test('FrameSort secure arena layout and nine bindings agree for all ranks, visibility masks and growth directions',function()
    local src=read("FrameSort/Modules/Sorting/SecureArena.lua")
    local a=assert(src:find("local Run = [=[",1,true))
    local b=assert(src:find("]=]",a,true))
    local run=assert(loadstring("local self,newtable=...\n"..src:sub(a+#"local Run = [=[",b-1),"@SecureArena restricted layout"))
    local ranks={{1,2,3},{1,3,2},{2,1,3},{2,3,1},{3,1,2},{3,2,1}}
    local cases=0
    for _,rank in ipairs(ranks) do
        for mask=0,7 do
            for dir=1,4 do
                for cycle=0,1 do
                    local attrs={ArenaDynamicEnabled=true,ArenaDynamicDirection=dir,ArenaDynamicGap=10,
                        ArenaDynamicCycleCount=cycle,ArenaDynamicCycle1DAMAGER=true,ArenaDynamicCycle1=1,
                        ArenaDynamicRole1="DAMAGER",ArenaDynamicRole2="HEALER",ArenaDynamicRole3="DAMAGER"}
                    local refs,frames,buttons,parent={}, {}, {}, {}
                    refs.ArenaDynamicParent=parent
                    local function protected() return true,true end
                    local function region(i)
                        local f={unit="arena"..i,x=999,y=999,visible=math.floor(mask/2^(i-1))%2==1,points=1}
                        f.IsProtected=protected
                        function f:GetAttribute(k) if k=="unit" then return self.unit end end
                        function f:GetNumPoints() return self.points end
                        function f:GetWidth() return 100 end
                        function f:GetHeight() return 40 end
                        function f:GetEffectiveScale() return 1 end
                        function f:IsVisible() return self.visible end
                        function f:GetParent() return parent end
                        function f:GetPoint() return "CENTER",parent,"CENTER",self.x,self.y end
                        function f:ClearAllPoints() self.points=0 end
                        function f:SetPoint(point,relative,rp,x,y)
                            eq(point,"CENTER");eq(relative,"$parent");eq(rp,"CENTER")
                            self.x,self.y,self.points=x,y,1
                        end
                        return f
                    end
                    for i=1,3 do
                        attrs["ArenaDynamicRank"..rank[i]]=i
                        frames[i]=region(i);refs["ArenaDynamicFrame"..i]=frames[i]
                    end
                    for i=1,9 do
                        local btn={unit="stale",IsProtected=protected}
                        function btn:GetAttribute(k) eq(k,"unit");return self.unit end
                        function btn:SetAttribute(k,v) eq(k,"unit");self.unit=v end
                        buttons[i]=btn;refs["ArenaDynamicButton"..i]=btn
                    end
                    local journal,armed
                    local manager={GetAttribute=function(_,k) return attrs[k] end,GetFrameRef=function(_,k) return refs[k] end}
                    function manager:RunAttribute(name,side)
                        if name=="JournalBegin" then eq(side,"Enemy");journal={};armed=false
                        elseif name=="JournalAdd" then assert(not armed);journal[#journal+1]=FSJournalInput;return true
                        elseif name=="JournalArm" then armed=true
                        elseif name=="JournalVerify" then
                            assert(armed)
                            for _,entry in ipairs(journal) do
                                eq(entry.F.x,entry.NX);eq(entry.F.y,entry.NY);eq(entry.F.points,1)
                            end
                            return true
                        elseif name=="JournalCommit" then journal=nil;armed=false
                        else error("unexpected journal attribute "..name) end
                    end
                    local expected={}
                    for _,i in ipairs(rank) do if frames[i].visible then expected[#expected+1]=i end end
                    if cycle==1 then
                        local one,three
                        for i,n in ipairs(expected) do if n==1 then one=i elseif n==3 then three=i end end
                        if one and three then expected[one],expected[three]=expected[three],expected[one] end
                    end
                    eq(run(manager,function() return {} end),true)
                    for i=1,3 do
                        local n=expected[i]
                        eq(buttons[i].unit,n and "arena"..n or "none")
                        eq(buttons[i+3].unit,n and "arenapet"..n or "none")
                        eq(buttons[i+6].unit,n and "arena"..n or "none")
                    end
                    local full,seen={},{}
                    for _,i in ipairs(expected) do full[#full+1]=i;seen[i]=true end
                    for i=1,3 do if not seen[i] then full[#full+1]=i end end
                    for pos,i in ipairs(full) do
                        local slot=pos-1
                        if pos<=#expected and (dir==2 or dir==4) then slot=#expected-pos end
                        local offset=slot*((dir==3 or dir==4) and 110 or 50)*((dir==1 or dir==4) and -1 or 1)
                        eq(frames[i].x,(dir==3 or dir==4) and offset or 0)
                        eq(frames[i].y,(dir==1 or dir==2) and offset or 0)
                        eq(frames[i].unit,"arena"..i)
                    end
                    eq(run(manager,function() return {} end),false)
                    if cases==0 then
                        local original=frames[1].GetParent
                        frames[1].GetParent=function() return {} end
                        eq(run(manager,function() return {} end),false);eq(journal,nil)
                        frames[1].GetParent=original
                        local width=frames[1].GetWidth
                        frames[1].GetWidth=function() return 0/0 end
                        eq(run(manager,function() return {} end),false);eq(journal,nil)
                        frames[1].GetWidth=width
                        attrs.ArenaDynamicGap=math.huge
                        eq(run(manager,function() return {} end),false);eq(journal,nil)
                        attrs.ArenaDynamicGap=10
                        attrs.ArenaDynamicRank2=attrs.ArenaDynamicRank1
                        eq(run(manager,function() return {} end),false);eq(journal,nil)
                    end
                    cases=cases+1
                end
            end
        end
    end
    eq(cases,384)
    FSJournalInput=nil
end)

test('FrameSort raid position macros and target buttons ignore auxiliary target chains and pets',function()
    local friendly={"raid3","raid3target","raidpet3","raid1","raid3targettarget","raid2","raid5","raid4target","raid4","raidpet4"}
    local enemy={"arena2","arenapet2","arena1","arenapet1"}
    local buttons,macro={}, "FS"
    local captured
    local noop=function() end
    local wow={MAX_PARTY_MEMBERS=4,MAX_RAID_MEMBERS=40,UIParent={},InCombatLockdown=function() return false end,
        GetCVarBool=function() return false end,GetTimePreciseSec=function() return 1 end,
        issecretvalue=function() return false end,UnitIsUnit=function(a,b) return a==b end,
        CreateFrame=function(_,name)
            local b={attrs={},RegisterForClicks=noop}
            function b:SetAttribute(k,v) self.attrs[k]=v end
            function b:GetAttribute(k) return self.attrs[k] end
            buttons[name]=b;return b
        end,SecureHandlerSetFrameRef=noop,SecureHandlerWrapScript=noop,
        GetMacroInfo=function() return nil,nil,macro end,hooksecurefunc=noop}
    local create=wow.CreateFrame
    wow.CreateFrame=function(kind,name)
        if kind=="Frame" then return {SetScript=noop,RegisterEvent=noop} end
        return create(kind,name)
    end
    local a={WoW={Api=wow,Events={UPDATE_MACROS="UPDATE_MACROS"},WowEx={Role={Dps="DAMAGER"},UnitGroupRolesAssignedSafe=function(u)
        return u=="raid1" and "HEALER" or "DAMAGER"
    end},Capabilities={}},Collections={},Scheduling={},
        Modules={Sorting={SortedUnits={FriendlyUnits=function() return friendly end,ArenaUnits=function() return enemy end}},
            Macro={Parser={IsFrameSortMacro=function() return true end,
                GetNewBody=function(_,body,f,e) captured={table.concat(f,","),table.concat(e,",")};return body end,
                CombatDependencies=function() return true,false end}}},
        Logging={Log={Debug=noop,Error=noop}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/WoW/Unit.lua","FrameSort",a)
    load("FrameSort/Modules/Targeting.lua","FrameSort",a)
    load("FrameSort/Modules/Macro/Macro.lua","FrameSort",a)
    a.Modules.Macro.MaxMacros=1
    local function verify(expected,enemies)
        a.Modules.Targeting:Run();a.Modules.Macro:Run()
        eq(captured[1],table.concat(expected,","));eq(captured[2],table.concat(enemies,","))
        assert(a.Modules.Targeting:CheckPreparedOrder("Friendly",expected))
        assert(a.Modules.Targeting:CheckPreparedOrder("Enemy",enemies))
        for i=1,5 do
            local u=expected[i] or "none"
            eq(buttons["FSTarget"..i]:GetAttribute("unit"),u)
            eq(buttons["FSTargetPet"..i]:GetAttribute("unit"),a.WoW.Unit:PetFor(u))
        end
        eq(buttons.FSTargetBottom:GetAttribute("unit"),expected[#expected] or "none")
        eq(buttons.FSCycleNextFrame:GetAttribute("FSUnitsCount"),#expected)
    end
    verify({"raid3","raid1","raid2","raid5","raid4"},{"arena2","arena1"})
    friendly={"raid2target","raid2","raid1","raidpet2","raid1targettarget"}
    enemy={}
    verify({"raid2","raid1"},{})
    friendly={"raid1target","raid1targettarget","raidpet1"}
    verify({},{})
end)

test('FrameSort cyclic targeting refresh resets stale cursor only on ordered roster changes',function()
    local roster={"party2","player","party1"}
    local roles={party2="DAMAGER",player="HEALER",party1="DAMAGER"}
    local buttons,clicks={},{}
    local noop=function() end
    local wow={MAX_PARTY_MEMBERS=4,MAX_RAID_MEMBERS=40,UIParent={},
        InCombatLockdown=function() return false end,GetCVarBool=function() return false end,
        GetTimePreciseSec=function() return 1 end,UnitIsUnit=function(a,b) return a==b end,
        issecretvalue=function() return false end,
        CreateFrame=function(_,name)
            local b={attrs={},refs={},RegisterForClicks=noop}
            function b:SetAttribute(k,v) self.attrs[k]=v end
            function b:GetAttribute(k) return self.attrs[k] end
            function b:GetFrameRef(k) return self.refs[k] end
            function b:RunAttribute(k,...)
                local fn=assert(loadstring("local self=...;local args={select(2,...)};local function invoke(...)\n"..self.attrs[k].."\nend;return invoke(unpack(args))"))
                return fn(self,...)
            end
            buttons[name]=b;return b
        end,
        SecureHandlerSetFrameRef=function(b,k,v) b.refs[k]=v end,
        SecureHandlerWrapScript=function(b,event,control,body)
            eq(event,"OnClick")
            local fn=assert(loadstring("local self,min,max=...;\n"..body))
            clicks[b]=function() return fn(b,math.min,math.max) end
        end}
    local a={WoW={Api=wow,WowEx={Role={Dps="DAMAGER"},UnitGroupRolesAssignedSafe=function(u) return roles[u] end},Capabilities={}},
        Collections={},Modules={Sorting={SortedUnits={FriendlyUnits=function() return roster end,ArenaUnits=function() return {} end}}},
        Logging={Log={Debug=noop,Error=noop}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/WoW/Unit.lua","FrameSort",a)
    load("FrameSort/Modules/Targeting.lua","FrameSort",a)
    local m=a.Modules.Targeting
    local names={"FSTargetNextFrame","FSTargetPreviousFrame","FSCycleNextFrame","FSCyclePreviousFrame","FSCycleNextDpsFrame","FSCyclePreviousDpsFrame"}
    local function click(i,expected)
        local b=buttons[names[i]]
        clicks[b]()
        eq(b:GetAttribute("unit"),expected)
    end
    local function reset()
        for _,name in ipairs(names) do
            eq(buttons[name]:GetAttribute("FSIndex"),0)
            eq(buttons[name]:GetAttribute("unit"),"none")
        end
    end
    m:Init();reset()
    m:Run();reset()
    click(3,"party2");click(3,"player")
    m:Run();eq(buttons[names[3]]:GetAttribute("FSIndex"),2)
    click(3,"party1");click(3,"party2");click(4,"party1")
    click(1,"party1");click(2,"player")
    click(5,"party2");click(6,"party1")
    roster={"party1","player","party2"};m:Run();reset()
    click(1,"party1");click(2,"party1");click(4,"party2")
    roles.party1="HEALER";roles.party2="HEALER";m:Run();reset()
    for i=5,6 do
        local b=buttons[names[i]]
        eq(b:GetAttribute("FSUnit1"),nil);eq(b:GetAttribute("FSUnit2"),nil)
        b:SetAttribute("unit","stale");click(i,"none")
    end
    roster={"player"};m:Run();reset()
    eq(buttons[names[1]]:GetAttribute("FSUnit2"),nil)
    eq(buttons[names[1]]:GetAttribute("FSUnit3"),nil)
    for i=1,4 do click(i,"player") end
    roster={};m:Run();reset()
    for i=1,6 do
        local b=buttons[names[i]]
        eq(b:GetAttribute("FSUnitsCount"),0);eq(b:GetAttribute("FSUnit1"),nil)
        b:SetAttribute("unit","stale");click(i,"none")
    end
end)

test('FrameSort Cell raid headers and SUF party fallback track independent lifecycles',function()
    local a=providerFixture()
    local ev=a.WoW.Events
    ev.GROUP_ROSTER_UPDATE="roster";ev.PLAYER_ROLES_ASSIGNED="roles"
    ev.PLAYER_SPECIALIZATION_CHANGED="spec";ev.UNIT_PET="pet"
    ev.PLAYER_ENTERING_WORLD="world";ev.ARENA_PREP_OPPONENT_SPECIALIZATIONS="prep"
    local keys={"CellPartyFrameHeader","CellRaidFrameHeader0","SUFHeaderparty","SUFHeaderarena","ShadowUF"}
    local saved={}
    for _,key in ipairs(keys) do saved[key]=_G[key];_G[key]=nil end
    local function frame()
        return {hooks={},HookScript=function(self,event,fn) eq(event,"OnEvent");self.hooks[#self.hooks+1]=fn end}
    end
    local party,raid=frame(),frame()
    CellPartyFrameHeader,CellRaidFrameHeader0=party,raid
    load("FrameSort/Providers/Cell.lua","FrameSort",a)
    local cell=a.Providers.Cell
    local calls=0
    cell:RegisterRequestSortCallback(function() calls=calls+1 end)
    cell:Init();cell:Init()
    eq(#party.hooks,1);eq(#raid.hooks,1)
    raid.hooks[1](raid,"roster");eq(calls,1)
    cell:ProcessEvent("roster");eq(calls,1)
    local replacement=frame()
    CellRaidFrameHeader0=replacement;cell:ProcessEvent("roster")
    eq(calls,2);eq(#replacement.hooks,1)
    raid.hooks[1](raid,"roster");eq(calls,2)
    replacement.hooks[1](replacement,"roles");eq(calls,3)
    CellRaidFrameHeader0=nil;cell:ProcessEvent("roster");eq(calls,4)
    cell:ProcessEvent("roster");eq(calls,4)
    local failing={HookScript=function() error("unavailable") end}
    CellRaidFrameHeader0=failing;cell:ProcessEvent("roster");eq(calls,5)
    cell:ProcessEvent("roles");eq(calls,6)
    CellPartyFrameHeader=nil;CellRaidFrameHeader0=frame()
    cell:ProcessEvent("roster");eq(calls,7)
    cell:ProcessEvent("roster");eq(calls,7)
    CellRaidFrameHeader0.hooks[1](CellRaidFrameHeader0,"roster");eq(calls,8)
    SUFHeaderarena=frame()
    load("FrameSort/Providers/Suf.lua","FrameSort",a)
    local suf=a.Providers.Suf
    local sufCalls=0
    suf:RegisterRequestSortCallback(function() sufCalls=sufCalls+1 end)
    suf:Init()
    suf:ProcessEvent("roster");eq(sufCalls,1)
    suf:ProcessEvent("roles");eq(sufCalls,2)
    suf:ProcessEvent("opponent");eq(sufCalls,2)
    SUFHeaderparty=frame();suf:ProcessEvent("roster");eq(sufCalls,3)
    suf:ProcessEvent("roster");eq(sufCalls,3)
    SUFHeaderparty.hooks[1](SUFHeaderparty,"roster");eq(sufCalls,4)
    SUFHeaderparty=nil;suf:ProcessEvent("roster");eq(sufCalls,5)
    SUFHeaderparty=failing;suf:ProcessEvent("roles");eq(sufCalls,6)
    SUFHeaderarena=nil;suf:ProcessEvent("opponent");eq(sufCalls,7)
    for _,key in ipairs(keys) do _G[key]=saved[key] end
end)

test('FrameSort name list restoration preserves nil, foreign layout and disabled provider ownership',function()
    local a=providerFixture()
    local enabled,enemy,locked,sortGroup=true,true,false,false
    local disabled=false
    local names={player="Player",party1="Ally"}
    local function header(attrs)
        local f={attrs=attrs,writes=0}
        function f:GetAttribute(k) return self.attrs[k] end
        function f:SetAttribute(k,v)
            assert(not locked,"protected mutation")
            if self.fail==k then error("injected restore failure") end
            self.attrs[k]=v;self.writes=self.writes+1
        end
        function f:IsVisible() return true end
        function f:GetName() return "TestHeader" end
        return f
    end
    local frame=header({groupFilter="1,2",nameList="Original"})
    local p={}
    function p:Name() return "TestProvider" end
    function p:RestoreWhenDisabled() return disabled end
    function p:Containers() return {{Frame=frame,Type=2,LayoutType=3}} end
    a.Providers.EnabledNotSelfManaged=function() return disabled and {} or {p} end
    a.WoW.Frame.LayoutType.NameList=3
    a.WoW.Frame.IsForbidden=function(_,f) return f.forbidden end
    a.WoW.Unit={FriendlyUnits=function() return {"player","party1"} end,ArenaUnits=function() return {} end,
        IsRaidTarget=function() return false end,IsPet=function() return false end}
    a.WoW.Api.InCombatLockdown=function() return locked end
    a.WoW.Api.UnitExists=function() return true end
    a.WoW.Api.GetUnitName=function(u) return names[u] end
    a.WoW.Api.issecretvalue=function() return false end
    a.WoW.Api.GetTimePreciseSec=function() return 0 end
    a.WoW.SortGroupActive=function() return sortGroup end
    a.Logging.Log.Debug=function() end
    a.Modules.Sorting.Comparer.FriendlySortMode=function() return enabled end
    a.Modules.Sorting.Comparer.EnemySortMode=function() return enemy end
    a.Modules.Sorting.SortedUnits={Sort=function(_,units) return units end}
    a.Modules.Sorting.Secure={}
    load("FrameSort/Modules/Sorting/SecureNoCombat.lua","FrameSort",a)
    local m=a.Modules.Sorting.Secure.NoCombat
    eq(m:TrySort(),true);eq(frame.attrs.sortMethod,"NAMELIST");eq(frame.attrs.nameList,"Player,Ally")
    local writes=frame.writes;m:TrySort();eq(frame.writes,writes);eq(frame.attrs.FrameSortPreviousNameList,"Original")
    enabled=false;eq(m:TrySort(),true)
    eq(frame.attrs.sortMethod,nil);eq(frame.attrs.nameList,"Original");eq(frame.attrs.groupFilter,"1,2")
    eq(frame.attrs.FrameSortHasSorted,nil)
    enabled=true;m:TrySort()
    local old=frame;frame=header({sortMethod="NAME",groupFilter="3"})
    m:TrySort()
    disabled=true;locked=true;eq(m:TrySort(p),false);eq(old.attrs.sortMethod,"NAMELIST")
    locked=false;sortGroup=true;m:TrySort();eq(old.attrs.sortMethod,"NAMELIST")
    sortGroup=false;eq(m:TrySort(),true)
    eq(old.attrs.sortMethod,nil);eq(old.attrs.groupFilter,"1,2")
    eq(frame.attrs.sortMethod,"NAME");eq(frame.attrs.groupFilter,"3");eq(frame.attrs.nameList,nil)
    disabled=false;m:TrySort();frame.attrs.nameList="Foreign"
    disabled=true;eq(m:TrySort(p),false);eq(frame.attrs.nameList,"Foreign")
    eq(frame.attrs.FrameSortHasSorted,nil)
    disabled=false;frame=header({sortMethod="INDEX",nameList="Native"})
    m:TrySort();disabled=true;frame.fail="sortMethod"
    eq(m:TrySort(),false);eq(frame.attrs.nameList,"Native");eq(frame.attrs.FrameSortHasSorted,true)
    frame.fail=nil;eq(m:TrySort(),true);eq(frame.attrs.sortMethod,"INDEX");eq(frame.attrs.FrameSortHasSorted,nil)
    disabled=false;frame=header({sortMethod="INDEX",groupFilter="2",nameList="Initial"})
    frame.fail="sortMethod";eq(m:TrySort(),false);eq(frame.attrs.groupFilter,nil)
    frame.fail=nil;eq(m:TrySort(),true)
    disabled=true;eq(m:TrySort(),true);eq(frame.attrs.groupFilter,"2");eq(frame.attrs.sortMethod,"INDEX")
end)

test('FrameSort provider decorations restore native anchors and visibility without overwriting foreign layouts',function()
    local a=providerFixture()
    local locked,friend,enemy,sortGroup=false,true,true,false
    local errors=0
    a.Logging.Log.Error=function() errors=errors+1 end
    a.Logging.Log.Debug=function() end
    a.WoW.Api.InCombatLockdown=function() return locked end
    a.WoW.Api.GetTimePreciseSec=function() return 0 end
    a.WoW.SortGroupActive=function() return sortGroup end
    a.WoW.Frame.IsForbidden=function(_,f) return f.forbidden end
    a.WoW.Frame.GetFrameUnit=function(_,f) return f.unit end
    a.WoW.Unit={NormaliseUnit=function(_,u) return u end}
    a.Modules.Sorting.Comparer.DecimalSanity=2
    a.Modules.Sorting.Comparer.FriendlySortMode=function() return friend end
    a.Modules.Sorting.Comparer.EnemySortMode=function() return enemy end
    a.Modules.Sorting.SortedUnits={Sort=function(_,units) table.sort(units);return units end}
    a.Modules.Sorting.Secure={}
    a.Numerics.Math={Round=function(_,v) return v end}
    local root={}
    function root:IsVisible() return true end
    function root:GetName() return "Root" end
    local function frame(unit,points)
        local f={unit=unit,points=points,shown=true}
        function f:GetParent() return root end
        function f:GetName() return self.unit end
        function f:GetHeight() return 20 end
        function f:GetWidth() return 50 end
        function f:IsVisible() return self.shown end
        function f:IsShown() return self.shown end
        function f:Hide() assert(not locked);self.shown=false end
        function f:Show() assert(not locked);self.shown=true end
        function f:GetNumPoints() return #self.points end
        function f:GetPoint(i) return unpack(self.points[i]) end
        function f:ClearAllPoints() assert(not locked);self.points={} end
        function f:SetPoint(p,r,rp,x,y)
            assert(not locked)
            if self.failX==x then self.failX=nil;error("injected anchor failure") end
            self.points[#self.points+1]={p,r,rp,x,y}
        end
        return f
    end
    local first=frame("arena1",{{"CENTER",root,"CENTER",100,0}})
    local second=frame("arena2",{{"CENTER",root,"CENTER",200,0}})
    local border=frame("Border",{{"TOPLEFT",first,"TOPLEFT",10,11},{"BOTTOMRIGHT",second,"BOTTOMRIGHT",12,13},{"LEFT",root,"LEFT",14,15}})
    local title=frame("Title",{})
    local p={}
    function p:Name() return "Decorations" end
    local other={}
    local container={Frame=root,Type=1,LayoutType=1,Frames=function() return {first,second} end}
    function container:PostSort(layout)
        layout:ApplyDecorationAnchors(border,{
            TOPLEFT={"TOPLEFT",second,"TOPLEFT",-2,2},
            BOTTOMRIGHT={"BOTTOMRIGHT",first,"BOTTOMRIGHT",2,-3}})
        layout:HideDecoration(title)
    end
    function p:Containers() return {container} end
    a.Providers.EnabledNotSelfManaged=function() return {p} end
    load("FrameSort/Modules/Sorting/SecureNoCombat.lua","FrameSort",a)
    local m=a.Modules.Sorting.Secure.NoCombat
    eq(m:TrySort(),true);eq(title.shown,false);eq(border.points[1][2],second);eq(border.points[3][4],14)
    enemy=false;locked=true;eq(m:TrySort(),false);eq(title.shown,false)
    locked=false;eq(m:TrySort(other),false);eq(title.shown,false)
    border.failX=10;first.failX=100
    m:TrySort();eq(errors,3);eq(border.points[1][4],-2);eq(first.points[1][4],0);eq(title.shown,true)
    eq(m:TrySort(),true);eq(border.points[1][4],10);eq(border.points[2][4],12);eq(first.points[1][4],100)
    enemy=true;eq(m:TrySort(),true)
    border.points[1][4]=99;title:Show()
    enemy=false;m:TrySort();eq(border.points[1][4],99);eq(title.shown,true)
    enemy=true;m:TrySort();border.forbidden=true;enemy=false;m:TrySort()
    border.forbidden=false;eq(m:TrySort(),true);eq(border.points[1][4],99)

    -- Different providers (and sides) can share UIParent as their root.
    -- A friendly sort must not overwrite the enemy provider's journal.
    local f1=frame("party1",{{"CENTER",root,"CENTER",300,0}})
    local f2=frame("party2",{{"CENTER",root,"CENTER",400,0}})
    local p2={}
    function p2:Name() return "FriendlySharedRoot" end
    function p2:Containers() return {{Frame=root,Type=2,LayoutType=1,Frames=function() return {f1,f2} end}} end
    a.Providers.EnabledNotSelfManaged=function() return {p,p2} end
    enemy=true;friend=true;eq(m:TrySort(),true)
    eq(first.points[1][4],0);eq(f1.points[1][4],0)
    enemy=false;eq(m:TrySort(),true);eq(first.points[1][4],100);eq(f1.points[1][4],0)
    friend=false;eq(m:TrySort(),true);eq(f1.points[1][4],300);eq(f2.points[1][4],400)
end)

test('FrameSort zone rules and all player/group/reverse combinations preserve comparator contracts',function()
    local f=comparerFixture()
    local a=f.addon
    local inInstance,zone,size,sortGroup=false,"none",0,false
    a.WoW.SortGroupActive=function() return sortGroup end
    a.WoW.WowEx.IsInInstance=function() return inInstance,zone end
    a.WoW.WowEx.IsInstanceArena=function() return inInstance and zone=="arena" end
    a.WoW.WowEx.GroupMembersCount=function() return size end
    f.c.FriendlySortMode=f.originalFriendlySortMode
    f.c.EnemySortMode=f.originalEnemySortMode
    local cfg=f.config
    local cases={{false,"none",0,cfg.World},{true,"arena",2,cfg.Arena.Twos},
        {true,"arena",3,cfg.Arena.Default},{true,"arena",5,cfg.Arena.Default},
        {true,"party",5,cfg.Dungeon},{true,"scenario",3,cfg.Dungeon},
        {true,"raid",40,cfg.Raid},{true,"pvp",10,cfg.Raid}}
    local n=0
    for _,case in ipairs(cases) do
        inInstance,zone,size=case[1],case[2],case[3]
        local selected=case[4]
        selected.Enabled=false;eq(f.c:FriendlySortMode(),false);eq(f.c:SortFunction({"player"}),nil)
        selected.Enabled=true
        for _,player in ipairs({"None","Top","Middle","Bottom","Hidden"}) do
            for _,group in ipairs({"Group","Role","Alphabetical"}) do
                for _,reverse in ipairs({false,true}) do
                    selected.PlayerSortMode,selected.GroupSortMode,selected.Reverse=player,group,reverse
                    local enabled,p,g,r=f.c:FriendlySortMode()
                    eq(enabled,true);eq(p,player);eq(g,group);eq(r,reverse)
                    local roster={"party2","player","party1","party3"}
                    local compare=assert(f.c:SortFunction(roster))
                    strictOrder(compare,roster);table.sort(roster,compare)
                    if player=="Top" then eq(roster[1],"player") end
                    if player=="Bottom" then eq(roster[#roster],"player") end
                    if player=="Middle" then eq(roster[2],"player") end
                    n=n+1
                end
            end
        end
        sortGroup=true;eq(f.c:FriendlySortMode(),false);sortGroup=false
        cfg.EnemyArena.Enabled=true
        cfg.Method="Secure";eq(f.c:EnemySortMode(),zone=="arena")
        cfg.Method="Traditional";eq(f.c:EnemySortMode(),false)
        cfg.Method="Secure"
    end
    eq(n,240)
end)

test('FrameSort batch publishes only final layout and isolates failed provider requests',function()
    local function noop() end
    local p1,p2,bad={},{},{}
    local trace,errors,notices,invalidations,external,traditional={},0,0,0,0,0
    local pending,sortGroup,locked=false,false,false
    local a={WoW={Api={InCombatLockdown=function() return locked end},Capabilities={HasEditMode=function() return false end},
        Frame={InvalidatePass=function() invalidations=invalidations+1 end},SortGroupActive=function() return sortGroup end},
        Logging={Log={Debug=noop,Error=function() errors=errors+1 end}},Configuration={SortingMethod={Secure="Secure",Traditional="Traditional"}},
        Providers={RequestSelfManagedProvidersSort=function() external=external+1;return true end},
        DB={Options={Sorting={Method="Secure"}}},Modules={Sorting={
            Secure={TrySort=function(_,p) if p==bad then error("injected provider") end;trace[#trace+1]=p;return true end,
                InCombat={TakePendingNotification=function() local v=pending;pending=false;return v end}},
            Traditional={TrySort=function() traditional=traditional+1;return true end,Restore=function() return false end},
            Comparer={InvalidateUnitMetadata=noop},SortedUnits={InvalidateCache=noop}}}}
    load("FrameSort/Modules/Sorting/Sorting.lua","FrameSort",a)
    local m=a.Modules.Sorting
    m:RegisterPostSortCallback(function() notices=notices+1;eq(trace[1],p1);eq(trace[2],p2) end)
    eq(m:Run(nil,{p1,bad,p2,p1}),true)
    eq(#trace,2);eq(errors,1);eq(external,1);eq(notices,1);eq(invalidations,4)
    a.DB.Options.Sorting.Method="Traditional";eq(m:Run(nil,{p1,p2}),true)
    eq(traditional,1);eq(external,2);eq(notices,2)
    sortGroup=true;eq(m:Run(nil,{p1,p2}),false);eq(traditional,1);eq(external,2)
    pending=true;eq(m:Run(),true);eq(notices,3)
    locked=true;m:Run(nil,{p1,p2});eq(notices,3);eq(errors,2)
end)

test('FrameSort selected method takes effect only after reload and runtime consumers agree',function()
    local f=comparerFixture()
    local a=f.addon
    local m=a.Modules.Sorting
    local noop=function() end
    local secureInit,traditional,secure=0,0,0
    a.WoW.Api.InCombatLockdown=function() return false end
    a.WoW.Capabilities.HasEditMode=function() return false end
    a.WoW.WowEx.IsInstanceArena=function() return true end
    a.WoW.SortGroupActive=function() return false end
    a.WoW.Frame={InvalidatePass=noop}
    a.Providers={RequestSelfManagedProvidersSort=function() return false end}
    m.SortedUnits={InvalidateCache=noop}
    m.Secure={Init=function() secureInit=secureInit+1 end,TrySort=function() secure=secure+1;return false end,
        InCombat={TakePendingNotification=function() return false end}}
    m.Traditional={TrySort=function() traditional=traditional+1;return false end}
    f.c.EnemySortMode=f.originalEnemySortMode
    f.config.EnemyArena.Enabled=true
    load("FrameSort/Modules/Sorting/Sorting.lua","FrameSort",a)
    f.config.Method="Secure";m:Init();eq(secureInit,1)
    f.config.Method="Traditional";m:Init();eq(secureInit,1)
    eq(f.c:EnemySortMode(),true);m:Run();eq(secure,1);eq(traditional,0)
    -- A new initialization models the requested UI reload.
    a.ActiveSortingMethod=nil;m:Init();eq(a.ActiveSortingMethod,"Traditional")
    f.config.Method="Secure";eq(f.c:EnemySortMode(),false)
    m:Run();eq(traditional,1);eq(secure,1);eq(secureInit,1)
    a.ActiveSortingMethod=nil;m:Init();eq(secureInit,2);eq(f.c:EnemySortMode(),true)
end)

test('FrameSort API v2 and v3 spacing snapshots and provider enumeration isolate callers',function()
    local a,db=configurationFixture();a.DB=db;a.Api={}
    local good,bad,duplicate,unnamed={},{},{},{}
    function good:Name() return "Good" end
    function bad:Name() return "Broken" end
    function duplicate:Name() return "Good" end
    function unnamed:Name() error("bad name") end
    local frame={IsVisible=function() return true end}
    local errors=0
    a.Logging.Log.Error=function() errors=errors+1 end
    a.Providers={EnabledNotSelfManaged=function() return {bad,good,duplicate,unnamed} end}
    a.WoW.Frame={ContainerType={Party=1,Raid=2,EnemyArena=3},GetFrames=function(_,provider)
        if provider==bad then error("incompatible provider") end
        if provider==good then return {frame} end
        return {}
    end}
    a.WoW.Unit={}
    a.Modules.Sorting={Comparer={CompareTopLeftFuzzy=function() return false end},SortedUnits={}}
    a.Modules.Macro={Parser={}}
    for _,version in ipairs({"v2","v3"}) do
        load("FrameSort/Api/"..version..".lua","FrameSort",a)
        local api=a.Api[version]
        local spacing=api.Options:GetSpacing("Party")
        spacing.Horizontal=100;spacing.Vertical=200
        eq(db.Options.Spacing.Party.Horizontal,0);eq(db.Options.Spacing.Party.Vertical,0)
        local frames=api.Sorting:GetPartyFrames()
        eq(#frames.Good,1);eq(frames.Good[1],frame);eq(frames.Broken,nil)
    end
    eq(errors,4)
end)

test('FrameSort Traditional restores native comparator with retry and preserves foreign ownership',function()
    local locked,enabled=false,true
    local original=function() return false end
    local comparator=function() return true end
    local foreign=function() return false end
    local errors,writes=0,0
    local raid={flowSortFunc=original,IsVisible=function() return true end}
    local party={IsVisible=function() return true end}
    local function setter(frame,fn)
        assert(not locked)
        writes=writes+1
        if frame.fail then error("injected setter failure") end
        frame.flowSortFunc=fn
        if frame.failAfter then error("injected post-write failure") end
    end
    party.SetFlowSortFunction=setter
    local wow={CompactRaidFrameContainer=raid,CompactPartyFrame=party,CompactRaidFrameContainer_SetFlowSortFunction=setter,
        InCombatLockdown=function() return locked end,GetTimePreciseSec=function() return 0 end}
    local a={WoW={Api=wow,Frame={IsForbidden=function(_,f) return f.forbidden end}},
        Logging={Log={Debug=function() end,Error=function() errors=errors+1 end}},
        Modules={Sorting={Comparer={FriendlySortMode=function() return enabled end,SortFunction=function() return comparator end}}}}
    load("FrameSort/Modules/Sorting/Traditional.lua","FrameSort",a)
    local m=a.Modules.Sorting.Traditional
    eq(m:TrySort(),true);eq(raid.flowSortFunc,comparator);eq(party.flowSortFunc,nil);eq(writes,1)
    eq(m:TrySort(),false);eq(writes,1)
    locked=true;enabled=false;eq(m:TrySort(),false);eq(raid.flowSortFunc,comparator)
    locked=false;raid.forbidden=true;eq(m:TrySort(),false);raid.forbidden=false
    raid.fail=true;eq(m:TrySort(),false);eq(errors,1);eq(raid.flowSortFunc,comparator)
    raid.fail=false;eq(m:TrySort(),true);eq(raid.flowSortFunc,original)
    enabled=true;raid.failAfter=true;eq(m:TrySort(),true);eq(errors,2)
    enabled=false;eq(m:TrySort(),true);eq(raid.flowSortFunc,original);eq(errors,3)
    raid.failAfter=false;enabled=true;m:TrySort();raid.flowSortFunc=foreign
    enabled=false;eq(m:TrySort(),false);eq(raid.flowSortFunc,foreign)
    enabled=true;wow.CompactPartyFrame=raid;local before=writes;m:TrySort();eq(writes,before+1)
    enabled=false;m:TrySort();eq(raid.flowSortFunc,foreign)
end)

test('FrameSort late API providers initialize and subscribe once after combat',function()
    local function noop() end
    local locked=false
    local frame={SetScript=function(self,_,fn) self.update=fn end}
    local modules={Sorting={SortedUnits={Init=noop},Init=noop,Comparer={}},AutoLeader={Init=noop},HidePlayer={Init=noop},
        Targeting={Init=noop},Macro={Init=noop,Parser={}},Nameplates={Init=noop},Inspector={Init=noop,RegisterCallback=noop}}
    local a={Api={},Providers={All={}},Scheduling={},Modules=modules,Collections={},Configuration={},
        WoW={Api={CreateFrame=function() return frame end,InCombatLockdown=function() return locked end},
            Events={PLAYER_REGEN_ENABLED="peace",PLAYER_REGEN_DISABLED="combat",PLAYER_ENTERING_WORLD="world"},
            Capabilities={},Unit={},Frame={},SortGroupActive=function() return false end},
        Logging={Log={Debug=noop,Error=function(_,msg) error(msg) end,ErrorOnce=noop}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/Scheduling/Scheduler.lua","FrameSort",a)
    load("FrameSort/Providers/Provider.lua","FrameSort",a)
    load("FrameSort/Modules/Runner.lua","FrameSort",a)
    load("FrameSort/Api/v3.lua","FrameSort",a)
    local api=a.Api.v3.Sorting
    local init,attach,runs=0,0,0
    local p={Name=function() return "Late" end,Enabled=function() return true end,IsVisible=function() return true end}
    function p:RegisterRequestSortCallback(fn) assert(not locked);attach=attach+1;self.request=fn end
    function p:Init() assert(not locked);init=init+1;self.request(self,"init") end
    modules:Init();a.Providers:Init();a.Providers:Init()
    modules.Run=function(_,providers) runs=runs+1;if runs==1 then eq(providers,nil) else eq(providers[1],p) end end
    locked=true;eq(api:RegisterFrameProvider(p),true);eq(api:RegisterFrameProvider(p),true)
    eq(#a.Providers.All,1);eq(#a.Providers:Enabled(),0);eq(attach,0);eq(init,0);eq(frame.update,nil)
    a.Scheduling.Scheduler:ProcessEvent("peace");eq(init,0)
    locked=false;a.Scheduling.Scheduler:ProcessEvent("peace")
    eq(init,1);eq(attach,1);eq(#a.Providers:Enabled(),1)
    frame.update();eq(runs,1)
    eq(api:RegisterFrameProvider(p),true);eq(init,1);eq(attach,1)
    p.request(p,"roster");frame.update();eq(runs,2);eq(frame.update,nil)
    -- Disabled hooks must not schedule a new pass; explicit restoration still can.
    p.Enabled=function() return false end
    p.request(p,"disabled");eq(frame.update,nil)
    p.RestoreWhenDisabled=function() return true end
    p.request(p,"restore");frame.update();eq(runs,3)
    p.RestoreWhenDisabled=nil

    -- A failed subscription may have installed a callback before returning false.
    local broken={Name=function() return "Retry" end,Enabled=function() return true end,IsVisible=function() return true end}
    local callbacks,errors={},0
    a.Logging.Log.Error=function() errors=errors+1 end
    function broken:RegisterRequestSortCallback(fn)
        callbacks[#callbacks+1]=fn
        return #callbacks>1
    end
    modules.Run=function(_,providers) runs=runs+1;if providers then eq(providers[1],broken) end end
    eq(api:RegisterFrameProvider(broken),true);eq(errors,1)
    frame.update();eq(runs,4)
    callbacks[1](broken,"stale");eq(frame.update,nil)
    eq(modules:AttachProvider(broken),true);eq(modules:AttachProvider(broken),true);eq(#callbacks,2)
    callbacks[1](broken,"stale");eq(frame.update,nil)
    callbacks[2](p,"wrong caller");frame.update();eq(runs,5);eq(frame.update,nil)
end)

test('FrameSort disabled and broken providers cannot bypass full or targeted secure passes',function()
    local a=providerFixture()
    local reads,restores,errors=0,0,0
    local good={Name=function() return "Good" end}
    local disabled={Name=function() return "Disabled" end,Containers=function() error("disabled provider read") end}
    local broken={Name=function() return "Broken" end,Containers=function() error("broken containers") end}
    local managed={IsSelfManaged=true,Containers=function() error("self-managed provider read") end}
    local root={IsVisible=function() return false end,GetName=function() return "Root" end}
    function good:Containers()
        reads=reads+1
        return {false,{Frame=root,Type=1,RestoreSort=function() restores=restores+1;return true end}}
    end
    a.Providers.IsEnabled=function(_,p) return p~=disabled end
    a.Providers.EnabledNotSelfManaged=function() return {broken,disabled,managed,good} end
    a.WoW.Api.InCombatLockdown=function() return false end
    a.WoW.Api.GetTimePreciseSec=function() return 0 end
    a.WoW.SortGroupActive=function() return false end
    a.WoW.Frame.IsForbidden=function() return false end
    a.Modules.Sorting.Comparer.FriendlySortMode=function() return true end
    a.Modules.Sorting.Comparer.EnemySortMode=function() return false end
    a.Modules.Sorting.Secure={}
    a.Logging.Log.Debug=function() end
    a.Logging.Log.Error=function() errors=errors+1 end
    load("FrameSort/Modules/Sorting/SecureNoCombat.lua","FrameSort",a)
    local m=a.Modules.Sorting.Secure.NoCombat
    eq(m:TrySort(disabled),false);eq(m:TrySort(managed),false);eq(errors,0)
    eq(m:TrySort(),true);eq(reads,2);eq(restores,1);eq(errors,2)
end)

test('FrameSort secure snapshot rejects reparented frames nonfinite geometry and cyclic anchors before writes',function()
    local parent={}
    local refs={FriendlyParent=parent}
    local attrs={FriendlyCount=2,FriendlyWidth=100,FriendlyHeight=20,FriendlyScale=1}
    local calls=0
    local manager={GetFrameRef=function(_,k) return refs[k] end,GetAttribute=function(_,k) return attrs[k] end,
        RunAttribute=function(_,k) calls=calls+1;if k=="JournalAdd" then return false end end}
    local frames={}
    for i=1,2 do
        local token=i==1 and "player" or "party1"
        local f={parent=parent,x=0,y=i*30,w=100,h=20,scale=1}
        function f:IsProtected() return true,true end
        function f:IsVisible() return true end
        function f:GetParent() return self.parent end
        function f:GetNumPoints() return 1 end
        function f:GetRect() return self.x,self.y,self.w,self.h end
        function f:GetEffectiveScale() return self.scale end
        function f:GetAttribute(k) if k=="unit" then return token end end
        refs["FriendlyFrame"..i]=f;refs["FriendlyTarget"..i]=f;frames[i]=f
        attrs["FriendlyUnit"..i]=token;attrs["FriendlyPoint"..i]="TOPLEFT";attrs["FriendlyRelativePoint"..i]="TOPLEFT"
        attrs["FriendlyX"..i]=0;attrs["FriendlyY"..i]=i*30;attrs["FriendlyRelative"..i]="parent"
    end
    local env={self=manager,newtable=function() return {} end,strlower=string.lower,strfind=string.find,
        UnitExists=function() return true end,UnitHasVehicleUI=function() return false end}
    local run=secureSnippet("SortSnapshot",env)
    eq(run("Friendly"),false);eq(calls,3) -- reaches journal; injected add rejection
    calls=0
    frames[1].parent={};eq(run("Friendly"),false);eq(calls,0);frames[1].parent=parent
    for _,bad in ipairs({0/0,math.huge,-math.huge}) do
        frames[1].x=bad;eq(run("Friendly"),false);eq(calls,0);frames[1].x=0
        frames[1].scale=bad;eq(run("Friendly"),false);eq(calls,0);frames[1].scale=1
    end
    attrs.FriendlyRelative1=2;attrs.FriendlyRelative2=1
    eq(run("Friendly"),false);eq(calls,0)
    attrs.FriendlyRelative1="external";attrs.FriendlyRelative2="parent"
    local anchor={IsProtected=function() return true,true end,GetNumPoints=function() return 1 end}
    function anchor:GetPoint() return "TOPLEFT",self.relative end
    refs.FriendlyAnchor1=anchor;anchor.relative=frames[2]
    eq(run("Friendly"),false);eq(calls,0)
    anchor.relative=anchor;eq(run("Friendly"),false);eq(calls,0)
    anchor.relative=nil;eq(run("Friendly"),false);eq(calls,3)
end)

test('FrameSort dynamic handoff retains ownership until native or journal recovery succeeds',function()
    local attrs={DynamicMoved=true,DynamicEnabled=true}
    local root={}
    local hidden,attempts,errors=0,0,0
    local forbidden,fail=true,true
    local manager={SetAttribute=function(_,k,v) attrs[k]=v end,GetAttribute=function(_,k) return attrs[k] end}
    local provider,container={},{}
    local owner={AdoptDynamicAnchors=function(_,r,p,c)
        eq(r,root);eq(p,provider);eq(c,container);attempts=attempts+1
        if fail then return false end
        return true
    end}
    local addon={WoW={Frame={IsForbidden=function(_,f) return f==root and forbidden end}},
        Logging={Log={Error=function() errors=errors+1 end}}}
    local disarm,state=aceSlice("FrameSort/Modules/Sorting/SecureDynamic.lua","function M:Disarm()","-- Choose only a built-in provider",
        "local wow,manager,activeRoot,activeProvider,activeContainer,addon,sorting,headers=...;local M={};local activeNativeHeader=false;local active=2",
        "return M.Disarm,function() return activeRoot,active end",
        {InCombatLockdown=function() return false end},manager,root,provider,container,addon,
        {Secure={NoCombat=owner}},{{Hide=function() hidden=hidden+1 end}})
    eq(disarm(),false);eq(state(),root);eq(attempts,0);eq(attrs.DynamicMoved,true)
    forbidden=false;eq(disarm(),false);eq(state(),root);eq(attempts,1);eq(hidden,0)
    fail=false;eq(disarm(),true);eq(state(),nil);eq(attempts,2);eq(hidden,1);eq(attrs.DynamicMoved,false)
    eq(disarm(),true);eq(attempts,2);eq(errors,0)
end)

test('FrameSort secure manager blocks rearming after failed dynamic layout recovery',function()
    local attrs={DynamicMoved=true,FriendlyCount=2,EnemyCount=3,ArenaDynamicEnabled=true}
    local manager={GetAttribute=function(_,k) return attrs[k] end}
    local ready=false
    local calls=0
    local disarm=aceSlice("FrameSort/Modules/Sorting/SecureInCombat.lua","function M:Disarm()","function M:Prepare()",
        "local wow,manager,Set,sorting=...;local M={};local recoveryButtons={};local prepared={};local log={Error=function() end}",
        "return M.Disarm",{InCombatLockdown=function() return false end},manager,
        function(k,v) attrs[k]=v end,{Secure={Dynamic={Disarm=function() calls=calls+1;return ready end}}})
    eq(disarm(),false);eq(attrs.RecoveryBlocked,true);eq(attrs.FriendlyCount,2);eq(attrs.EnemyCount,3)
    ready=true;eq(disarm(),true);eq(attrs.RecoveryBlocked,false);eq(attrs.FriendlyCount,0);eq(attrs.EnemyCount,0)
    eq(attrs.ArenaDynamicEnabled,false);eq(calls,2)
end)

test('FrameSort visual provider reads isolate faults and arena cache cannot cross zone boundaries',function()
    local arena=true
    local errors,reads=0,0
    local blizzard,broken,good={},{},{}
    local function f(unit,rank)
        return {unit=unit,rank=rank,IsVisible=function() return true end}
    end
    local ally={f("party1",1),f("player",2),f("party1",3),f("party2",4)}
    local enemy={f("arena2",1),f("arena1",2)}
    local a={WoW={Api={},WowEx={IsInstanceArena=function() return arena end},
        Frame={RaidFrames=function(_,p) if p==blizzard then error("native read") end;return {} end,
            PartyFrames=function(_,p) if p==broken then error("provider read") end;return ally end,
            ArenaFrames=function(_,p) if p~=good then error("arena read") end;return enemy end,
            GetFrameUnit=function(_,frame) if frame==ally[4] then error("unit read") end;return frame.unit end},
        Unit={ArenaUnits=function() reads=reads+1;return {"arena1","arena2","arenapet1","arenapet2"} end,
            FriendlyUnits=function() return {"player"} end},Capabilities={},Events={PLAYER_ENTERING_WORLD="world"}},
        Providers={Blizzard=blizzard,EnabledNotSelfManaged=function() return {broken,good,blizzard} end},
        Collections={},Configuration={},Logging={Log={Error=function() errors=errors+1 end,Debug=function() end}},
        Modules={Inspector={},Sorting={Comparer={CompareTopLeftFuzzy=function(_,x,y) return x.rank<y.rank end,
            EnemySortMode=function() return false end}}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/Modules/Sorting/SortedFrames.lua","FrameSort",a)
    load("FrameSort/Modules/Sorting/SortedUnits.lua","FrameSort",a)
    local m=a.Modules.Sorting.SortedUnits
    eq(table.concat(m:FriendlyUnits(),","),"party1,player")
    eq(table.concat(m:ArenaUnits(),","),"arena2,arena1,arenapet1,arenapet2");eq(reads,1)
    eq(table.concat(m:ArenaUnits(),","),"arena2,arena1,arenapet1,arenapet2");eq(reads,1)
    arena=false;eq(#m:ArenaUnits(),0);eq(reads,1)
    arena=true;enemy={f("arena1",1),f("arena2",2)}
    eq(table.concat(m:ArenaUnits(),","),"arena1,arena2,arenapet1,arenapet2");eq(reads,2)
    m:ProcessEvent("world");eq(table.concat(m:ArenaUnits(),","),"arena1,arena2,arenapet1,arenapet2");eq(reads,3)
    assert(errors>=5)
end)

test('FrameSort late macro initialization retries event registration without duplicate edit hooks',function()
    local hooks,frames,registrations,reads,errors=0,0,0,0,0
    local locked,fail=true,true
    local eventFrame={SetScript=function() end,RegisterEvent=function()
        registrations=registrations+1;if fail then error("injected registration error") end
    end}
    local a={WoW={Api={InCombatLockdown=function() return locked end,GetTimePreciseSec=function() return 1 end,
        hooksecurefunc=function() hooks=hooks+1 end,CreateFrame=function() frames=frames+1;return eventFrame end,
        GetMacroInfo=function() reads=reads+1 end},Events={UPDATE_MACROS="UPDATE_MACROS"},
        Unit={IsPet=function() return false end,IsRaidTarget=function() return false end}},
        Collections={},Scheduling={Scheduler={}},Modules={Macro={Parser={}},Sorting={SortedUnits={
            FriendlyUnits=function() return {} end,ArenaUnits=function() return {} end}}},
        Logging={Log={Debug=function() end,Error=function() errors=errors+1 end}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/Modules/Macro/Macro.lua","FrameSort",a)
    local m=a.Modules.Macro;m.MaxMacros=1
    m:Run();eq(hooks,0);eq(reads,0);eq(m:IsReadyForCombat(),false)
    locked=false;m:Run();eq(hooks,1);eq(frames,1);eq(registrations,1);eq(reads,0);eq(m:IsReadyForCombat(),false)
    fail=false;m:Run();eq(hooks,1);eq(frames,1);eq(registrations,2);eq(reads,1);eq(m:IsReadyForCombat(),true)
    m:Run();eq(registrations,2);eq(reads,2);eq(errors,2)
end)

test('FrameSort Traditional releases only its comparator when SortGroup takes ownership',function()
    local active=false
    local native=function() return false end
    local comparator=function() return true end
    local foreign=function() return false end
    local frame={flowSortFunc=native,IsVisible=function() return true end}
    function frame:SetFlowSortFunction(fn) self.flowSortFunc=fn end
    local noop=function() end
    local a={WoW={Api={InCombatLockdown=function() return false end,GetTimePreciseSec=function() return 0 end,
        CompactPartyFrame=frame},Capabilities={HasEditMode=function() return false end},
        Frame={IsForbidden=function() return false end,InvalidatePass=noop},SortGroupActive=function() return active end},
        Logging={Log={Debug=noop,Error=noop}},Configuration={SortingMethod={Traditional="Traditional"}},
        DB={Options={Sorting={Method="Traditional"}}},Providers={RequestSelfManagedProvidersSort=function() return false end},
        Modules={Sorting={Comparer={FriendlySortMode=function() return not active end,SortFunction=function() return comparator end,
        InvalidateUnitMetadata=noop},SortedUnits={InvalidateCache=noop},Secure={InCombat={TakePendingNotification=function() return false end}}}}}
    load("FrameSort/Modules/Sorting/Traditional.lua","FrameSort",a)
    load("FrameSort/Modules/Sorting/Sorting.lua","FrameSort",a)
    local m=a.Modules.Sorting
    eq(m:Run(),true);eq(frame.flowSortFunc,comparator)
    active=true;eq(m:Run(),true);eq(frame.flowSortFunc,native)
    active=false;eq(m:Run(),true);frame.flowSortFunc=foreign
    active=true;eq(m:Run(),false);eq(frame.flowSortFunc,foreign)
end)

test('FrameSort public resolver agrees with position macros and pets in every API callback version',function()
    local friendly={"raid3","raid3target","raidpet3","raid1","raid3targettarget","raid2","raid5","raid4target","raid4","raidpet4"}
    local enemy={"arena2","arenapet2","arena1","arenapet1"}
    local noop=function() end
    local registered={}
    local a={Api={},WoW={Api={MAX_PARTY_MEMBERS=4,MAX_RAID_MEMBERS=40,issecretvalue=function() return false end,UnitIsUnit=function(x,y) return x==y end},
        WowEx={Role={Dps="DAMAGER"},UnitGroupRolesAssignedSafe=function() return "DAMAGER" end},Capabilities={HasRoleAssignments=function() return true end},
        Frame={}},Collections={},Configuration={},Providers={},Logging={Log={Error=noop,Debug=noop,Bug=noop}},
        Modules={Macro={},Inspector={},Sorting={Comparer={},SortedUnits={FriendlyUnits=function() return friendly end,ArenaUnits=function() return enemy end},
            RegisterPostSortCallback=function(_,fn) registered[#registered+1]=fn;return false end}}}
    load("FrameSort/Collections/Enumerable.lua","FrameSort",a)
    load("FrameSort/WoW/Unit.lua","FrameSort",a)
    load("FrameSort/Modules/Macro/Parser.lua","FrameSort",a)
    for _,v in ipairs({"v1","v2","v3"}) do
        load("FrameSort/Api/"..v..".lua","FrameSort",a)
        eq(a.Api[v].Sorting:RegisterPostSortCallback(noop),false)
    end
    eq(#registered,3)
    local api=a.Api.v3.Unit
    local parser=a.Modules.Macro.Parser
    local f={"raid3","raid1","raid2","raid5","raid4"}
    local e={"arena2","arena1"}
    for _,selector in ipairs({"F1","F2","F3","F5","F6","FP2","BF","BFM1","EF1","EF2","EF3","EFP2","F2TG","D2"}) do
        eq(api:ResolveVariable(selector),parser:UnitForSelector(selector,f,e))
    end
    eq(api:ResolveVariable("F2"),"raid1");eq(api:ResolveVariable("EF2"),"arena1")
    eq(#friendly,10);eq(#enemy,4)
    friendly={"raid1target","raidpet1"};enemy={"arenapet2"}
    eq(api:ResolveVariable("F1"),"none");eq(api:ResolveVariable("EF1"),"none")
end)

test('FrameSort ATT spec handoff invalidates pending and withdrawn shared specs without Inspect contention',function()
    local saved=ATT;ATT=nil
    local f=inspectorFixture()
    local value,pending=256,false
    ATT={GetFrameSortSpec=function() return value,pending end}
    f.needed=true;f.module:ProcessEvent("roster");f:tick()
    eq(f.cache.A.SpecId,256);eq(f.changes,1)
    value=nil;pending=true
    eq(f.module:FriendlyUnitSpec("party1"),nil)
    f.hooks.NotifyInspect("party1");f.module:ProcessEvent("ready","A")
    eq(f.module:FriendlyUnitSpec("party1"),nil)
    f:tick();eq(f.cache.A,nil);eq(f.changes,2);eq(#f.requests,0)
    pending=false;value=257
    f:tick();eq(f.cache.A.SpecId,257);eq(f.changes,3)
    value=nil
    eq(f.module:FriendlyUnitSpec("party1"),nil)
    f:tick();eq(f.cache.A,nil);eq(f.changes,4);eq(#f.requests,0)
    value=256;f:tick();eq(f.changes,5)
    value=nil;pending=true;f.module:ProcessEvent("spec","party1")
    eq(f.cache.A,nil);eq(f.changes,6);eq(#f.requests,0)
    ATT=saved
end)

test('BigDebuffs FrameSort callback rebinds automatic arena frames without moving manual anchors',function()
    local saved=FrameSortApi
    local locked=false
    local callback,trace=nil,{}
    local function record(s) trace[#trace+1]=s end
    local bd={active=true,lastShowInRaids=true,UnitFrames={party1={},arena1={},arena2={}},frames={},
        db={profile={unitFrames={arena={anchor="auto"}}}}}
    bd.UnitFrames.party1.id="party1";bd.UnitFrames.arena1.id="arena1";bd.UnitFrames.arena2.id="arena2"
    function bd:ShowInRaids() return true end
    function bd:AttachUnitFrame(unit) record("attach:"..unit) end
    function bd:UNIT_AURA(unit) record("aura:"..unit) end
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:ConnectFrameSort()","function BigDebuffs:ConnectOmniCC()",
        "local BigDebuffs,InCombatLockdown=...","",bd,function() return locked end)
    aceSlice("BigDebuffs/BigDebuffs.lua","function BigDebuffs:UNIT_AURA_ALL_UNITS(fromSort)","function BigDebuffs:OnDisable()",
        "local BigDebuffs,InCombatLockdown,HideUnitFrame=...;local WithAuraBatch=function(fn) fn() end;local units={'party1','arena1','arena2','arena3'};local unitKeys={party1='party',arena1='arena',arena2='arena',arena3='arena'}",
        "",bd,function() return locked end,function(frame) record("hide:"..frame.id) end)
    FrameSortApi={v3={Sorting={RegisterPostSortCallback=function(_,fn) callback=fn;return true end}}}
    bd:ConnectFrameSort();assert(callback)
    bd:UNIT_AURA_ALL_UNITS("GROUP_ROSTER_UPDATE")
    eq(table.concat(trace,","),"hide:party1,attach:party1,aura:party1,aura:arena1,aura:arena2,aura:arena3")
    trace={};callback()
    eq(table.concat(trace,","),"hide:party1,attach:party1,aura:party1,hide:arena1,attach:arena1,aura:arena1,hide:arena2,attach:arena2,aura:arena2,aura:arena3")
    trace={};bd.db.profile.unitFrames.arena.anchor="manual";callback()
    eq(table.concat(trace,","),"hide:party1,attach:party1,aura:party1,aura:arena1,aura:arena2,aura:arena3")
    locked=true;trace={};callback();eq(#trace,0);eq(bd.pendingUnitFrameRefresh,true)
    FrameSortApi=saved
end)

test('BigDebuffs arena anchor identity never equates different tokens with absent GUIDs',function()
    local guids={}
    local match=aceSlice("BigDebuffs/BigDebuffs.lua","local function AnchorMatches(","local function MatchGroupedFrame(",
        "local UnitGUID=...;local FrameUnit=function(frame) return frame and frame.unit end",
        "return AnchorMatches",function(unit) return guids[unit] end)
    eq(match({unit="arena1"},nil,"arena1"),true)
    eq(match({unit="arena2"},nil,"arena1"),false)
    guids.arena1="A";guids.arena2="B"
    eq(match({unit="arena2"},nil,"arena1"),false)
    guids.arena2="A";eq(match({unit="arena2"},nil,"arena1"),true)
    eq(match({},nil,"arena1"),true)
end)

test('FrameSort retains sArena layout ownership through deferred native writes and explicit restore rejection',function()
    local previous=sArena
    local locked,refuse=false,false
    local changes,restores=0,0
    local settings={spacing=20,growthDirection=1}
    local function hook(object,method,callback)
        local original=object[method]
        object[method]=function(self,...)
            local result=original(self,...);callback(self,...);return result
        end
    end
    local a={WoW={Frame={ContainerType={EnemyArena=1},LayoutType={Hard=1}},Events={},
        Api={InCombatLockdown=function() return locked end,hooksecurefunc=hook}},
        Providers={All={}},Language={LuaEx={SafeGet=function(_,v,keys) for _,k in ipairs(keys) do if type(v)~="table" then return end;v=v[k] end;return v end}},
        Logging={Log={Error=function() end,Bug=function() end}}}
    sArena={db={profile={currentLayout="BlizzArena",layoutSettings={BlizzArena=settings}}},
        UpdateFrameSettings=function(_,s) eq(s,settings);if locked or refuse then return false end;restores=restores+1;return true end}
    load("FrameSort/Providers/sArena.lua","FrameSort",a)
    local provider=a.Providers.sArena
    provider:RegisterRequestSortCallback(function() changes=changes+1 end)
    provider:Init()
    local c=provider:Containers()[1]
    c.PostSort();locked=true
    eq(sArena:UpdateFrameSettings(settings),false);eq(changes,1);eq(restores,0)
    eq(c.RestoreSort(),false)
    locked=false;refuse=true
    eq(c.RestoreSort(),false);eq(restores,0);eq(changes,1)
    refuse=false
    eq(c.RestoreSort(),true);eq(restores,1);eq(changes,1);eq(c.RestoreSort(),false)
    c.PostSort();eq(sArena:UpdateFrameSettings(settings),true);eq(changes,2)
    eq(c.RestoreSort(),false);eq(restores,2)
    sArena=previous
end)

test('sArena native frame settings report deferred and applied geometry for all four directions',function()
    local locked=true
    local queued,clears=0,0
    local parent={}
    local function region()
        local f={ClassIconCooldown={}}
        function f:ClearAllPoints() assert(not locked);clears=clears+1;self.point=nil end
        function f:SetPoint(...) assert(not locked);self.point={...} end
        function f:SetScale(value) assert(not locked);self.scale=value end
        return f
    end
    local mixin={}
    aceSlice("sArena/Config.lua","local function ApplySetting(","function sArenaMixin:UpdateCastBarSettings(",
        "local sArenaMixin,UIParent,InCombatLockdown=...","",mixin,parent,function() return locked end)
    local owner=setmetatable(region(),{__index=mixin})
    owner.arena1,owner.arena2,owner.arena3=region(),region(),region()
    function owner:QueueLayout() queued=queued+1 end
    local db={posX=10,posY=20,scale=1,spacing=15,growthDirection=1}
    eq(owner:UpdateFrameSettings(db,{"spacing"},25),false);eq(db.spacing,25);eq(queued,1);eq(clears,0)
    locked=false
    local points={{"TOP","BOTTOM",0,-25},{"BOTTOM","TOP",0,25},{"LEFT","RIGHT",25,0},{"RIGHT","LEFT",-25,0}}
    for dir,want in ipairs(points) do
        db.growthDirection=dir
        eq(owner:UpdateFrameSettings(db),true)
        eq(owner.arena1.point[2],owner)
        for i=2,3 do
            local p=owner["arena"..i].point
            eq(p[1],want[1]);eq(p[2],owner["arena"..(i-1)]);eq(p[3],want[2]);eq(p[4],want[3]);eq(p[5],want[4])
        end
    end
    eq(clears,16);eq(queued,1)
end)

test('FrameSort dynamic ownership preserves actual native anchor and original baseline across rounded writes',function()
    local attrs={}
    local parent={GetName=function() return "NativeHeader" end}
    local frame={GetAttribute=function(_,k) return attrs[k] end,SetAttribute=function(_,k,v) attrs[k]=v end}
    local manager={SetAttribute=function() end}
    local source=read("FrameSort/Modules/Sorting/SecureDynamic.lua")
    local first=assert(source:find("    -- Every moved frame uses a parent-relative slot;",1,true))
    local last=assert(source:find("    for _,p in ipairs(plans) do\n        if p.Move then p.Entry.Frame:ClearAllPoints()",first,true))
    local apply=assert(loadstring("local self,plans=...\n"..source:sub(first,last-1)))
    local entry={Frame=frame,Parent=parent,Point="CENTER",Rel="$parent",RelPoint="CENTER",DX=2,DY=3}
    local plan={Move=true,Entry=entry,NewPoint="BOTTOMRIGHT",NewX=100,NewY=40}
    apply(manager,{plan})
    eq(attrs.FSCombatOldPoint,"CENTER");eq(attrs.FSCombatOldX,2);eq(attrs.FSCombatAppliedPoint,"BOTTOMRIGHT")
    eq(attrs.FSCombatAppliedX,100);eq(attrs.FSCombatAppliedY,40)
    entry.Point="BOTTOMRIGHT";entry.RelPoint="BOTTOMLEFT";entry.DX=100.005;entry.DY=40
    plan.NewPoint="TOP";plan.NewX=50;plan.NewY=80
    apply(manager,{plan})
    eq(attrs.FSCombatOldPoint,"CENTER");eq(attrs.FSCombatOldX,2);eq(attrs.FSCombatAppliedPoint,"TOP")
    eq(attrs.FSCombatAppliedX,50);eq(attrs.FSCombatAppliedY,80)
    entry.Point="LEFT";entry.DX=9;entry.DY=10
    apply(manager,{plan})
    eq(attrs.FSCombatOldPoint,"LEFT");eq(attrs.FSCombatOldX,9)
end)

test('FrameSort failed dynamic preparation cannot fall through after unsuccessful cleanup',function()
    local attrs={}
    local cleaned,preparedSide=0,0
    local manager={}
    local dynamic={Prepare=function() return false end,Disarm=function() cleaned=cleaned+1;return false end}
    local sorting={Secure={Dynamic=dynamic}}
    local addon={ActiveSortingMethod="Secure",Configuration={SortingMethod={Secure="Secure"}},
        WoW={SortGroupActive=function() return false end},
        Modules={Macro={IsReadyForCombat=function() return true end},Targeting={}}}
    local prep=aceSlice("FrameSort/Modules/Sorting/SecureInCombat.lua","function M:Prepare()","function M:TakePendingNotification()",
        "local manager,addon,sorting,Set,sortedFrames,units,compare=...;local M={Disarm=function() return true end};local wow={InCombatLockdown=function() return false end};local recoveryButtons={};local prepared={Friendly=0,Enemy=0};local log={Error=function() end}",
        "return M.Prepare",manager,addon,sorting,function(k,v) attrs[k]=v end,
        {FriendlyFrames=function() return {} end},{FriendlyUnits=function() return {} end},
        {FriendlySortMode=function() preparedSide=preparedSide+1;return false end,EnemySortMode=function() preparedSide=preparedSide+1;return false end})
    eq(prep(),false);eq(cleaned,1);eq(preparedSide,0);eq(attrs.RecoveryBlocked,true)
end)

test('FrameSort invalidates all pass caches before continuing after internal container and provider errors',function()
    local a=providerFixture()
    local epoch,metadata,units,errors,reads=0,0,0,0,0
    local expected=0
    local frame={IsVisible=function() return true end,GetName=function() return "Visible" end}
    local good={Frame=frame,Type=a.WoW.Frame.ContainerType.Party,LayoutType=a.WoW.Frame.LayoutType.Hard,
        Frames=function()
            reads=reads+1
            eq(epoch,expected);eq(metadata,expected);eq(units,expected)
            return {}
        end}
    local bad={Frame=frame,Type=good.Type,LayoutType=good.LayoutType,
        Frames=function() expected=expected+1;error("partial container mutation") end}
    local first={Name=function() return "First" end,Containers=function() return {bad,good} end}
    local broken={Name=function() return "Broken" end,Containers=function() expected=expected+1;error("partial provider mutation") end}
    local last={Name=function() return "Last" end,Containers=function() return {good} end}
    a.Providers.EnabledNotSelfManaged=function() return {first,broken,last} end
    a.WoW.Api.InCombatLockdown=function() return false end
    a.WoW.Api.GetTimePreciseSec=function() return 0 end
    a.WoW.SortGroupActive=function() return false end
    a.WoW.Frame.IsForbidden=function() return false end
    a.WoW.Frame.InvalidatePass=function() epoch=epoch+1 end
    a.Modules.Sorting.Comparer.FriendlySortMode=function() return true end
    a.Modules.Sorting.Comparer.EnemySortMode=function() return true end
    a.Modules.Sorting.Comparer.InvalidateUnitMetadata=function() metadata=metadata+1 end
    a.Modules.Sorting.SortedUnits={InvalidateCache=function() units=units+1 end}
    a.Modules.Sorting.Secure={}
    a.Logging.Log.Debug=function() end
    a.Logging.Log.Error=function() errors=errors+1 end
    load("FrameSort/Modules/Sorting/SecureNoCombat.lua","FrameSort",a)
    local m=a.Modules.Sorting.Secure.NoCombat
    eq(m:TrySort(),false)
    eq(expected,2);eq(epoch,2);eq(metadata,2);eq(units,2);eq(errors,2);eq(reads,2)
    eq(m:TrySort(first),false)
    eq(expected,3);eq(epoch,3);eq(metadata,3);eq(units,3);eq(errors,3);eq(reads,3)
end)

test('FrameSort Runner defers nested API runs and releases both cache scopes after a failed pass',function()
    local function noop() end
    local frame={SetScript=function(self,_,fn) self.update=fn end}
    local passes,layouts,targets,prepares,errors=0,0,0,0,0
    local compareActive,frameActive=false,false
    local fail=false
    local modules={Sorting={SortedUnits={Init=noop,InvalidateCache=noop},Init=noop,
        Comparer={BeginPass=function() assert(not compareActive);compareActive=true;passes=passes+1 end,
            EndPass=function() compareActive=false;if fail then error("cleanup error") end end},
        Secure={InCombat={Disarm=function() return true end,Prepare=function() prepares=prepares+1 end}}},
        AutoLeader={Init=noop,Run=noop},HidePlayer={Init=noop,Run=noop},
        Targeting={Init=noop,Run=function() assert(compareActive and frameActive);targets=targets+1 end},
        Macro={Init=noop,Run=noop},Nameplates={Init=noop,Run=noop},Inspector={Init=noop,RegisterCallback=noop}}
    function modules.Sorting:Run(_,providers)
        assert(compareActive and frameActive)
        layouts=layouts+1
        if layouts==1 then
            for i=1,20 do modules:Run({{}}) end
            eq(passes,1);assert(frame.update)
        elseif layouts==2 then eq(providers,nil);error("injected layout error") end
    end
    local a={Providers={All={}},Scheduling={},Modules=modules,
        WoW={Api={CreateFrame=function() return frame end,InCombatLockdown=function() return false end,GetTimePreciseSec=function() return 0 end},
            Events={},Capabilities={},Unit={},Frame={BeginPass=function() assert(not frameActive);frameActive=true end,
                EndPass=function() frameActive=false end},SortGroupActive=function() return false end},
        Logging={Log={Debug=noop,Error=function() errors=errors+1 end}}}
    load("FrameSort/Scheduling/Scheduler.lua","FrameSort",a)
    load("FrameSort/Modules/Runner.lua","FrameSort",a)
    modules:Init();modules:Run()
    eq(passes,1);eq(layouts,1);eq(targets,1);eq(prepares,1)
    eq(compareActive,false);eq(frameActive,false)
    fail=true;frame.update()
    eq(passes,2);eq(layouts,2);eq(targets,1);eq(prepares,1);eq(errors,2)
    eq(compareActive,false);eq(frameActive,false);eq(frame.update,nil)
    fail=false;modules:Run()
    eq(passes,3);eq(layouts,3);eq(targets,2);eq(prepares,2);eq(errors,2)
end)

test('FrameSort Blizzard coalesces CVar bursts and rejects deferred events from a previous world',function()
    local queued,timers={},{}
    local notices,containerChanges=0,0
    local arena=true
    local a=providerFixture()
    a.WoW.Events.CVAR_UPDATE="cvar";a.WoW.Events.PLAYER_ENTERING_WORLD="world";a.WoW.Events.START_TIMER="timer"
    a.WoW.WowEx.IsInstanceArena=function() return arena end
    a.Scheduling.Scheduler={RunNextFrame=function(_,fn) queued[#queued+1]=fn end,
        RunAfter=function(_,delay,fn) timers[#timers+1]={delay=delay,fn=fn} end}
    load("FrameSort/Providers/Blizzard.lua","FrameSort",a)
    local p=a.Providers.Blizzard
    p:RegisterRequestSortCallback(function() notices=notices+1 end)
    p:RegisterContainersChangedCallback(function() containerChanges=containerChanges+1 end)
    for i=1,20 do p:ProcessEvent("cvar","raidOptionDisplayPets") end
    p:ProcessEvent("cvar","unrelated")
    eq(#queued,1);eq(notices,0)
    queued[1]();eq(notices,1)
    p:ProcessEvent("cvar","activeCUFProfile")
    eq(containerChanges,1);eq(#queued,2)
    p:ProcessEvent("timer",TIMER_TYPE_PVP or 1,30)
    eq(#timers,1);eq(timers[1].delay,30)
    p:ProcessEvent("world")
    p:ProcessEvent("cvar","raidOptionDisplayPets")
    eq(#queued,3)
    queued[2]();timers[1].fn();eq(notices,1)
    queued[3]();eq(notices,2)
    p:ProcessEvent("timer",TIMER_TYPE_PVP or 1,15)
    p:ProcessEvent("timer",TIMER_TYPE_PVP or 1,10)
    timers[2].fn();eq(notices,2)
    timers[3].fn();eq(notices,3)
    arena=false;p:ProcessEvent("timer",TIMER_TYPE_PVP or 1,10);eq(#timers,3)
end)

test('FrameSort inactive dynamic headers cannot trigger secure layout refresh',function()
    local source=read("FrameSort/Modules/Sorting/SecureDynamic.lua")
    local body=assert(source:match("local Initial = %[%=%[(.-)%]%=%]"))
    local attrs,writes={},0
    local manager={GetAttribute=function(_,k) return attrs[k] end,
        SetAttribute=function(_,k,v) eq(k,"state-framesort-run");eq(v,"dirty");writes=writes+1 end}
    local noop=function() end
    local h={attrs={},SetWidth=noop,SetHeight=noop,EnableMouse=noop}
    function h:SetAttribute(k,v) self.attrs[k]=v end
    function h:GetAttribute(k) return self.attrs[k] end
    assert(loadstring("local self,Manager=...\n"..body))(h,manager)
    local callback=assert(loadstring("local self=...\n"..h.attrs.refreshUnitChange))
    callback(h);eq(writes,0)
    attrs.DynamicEnabled=true;attrs.Busy=true;callback(h);eq(writes,0)
    attrs.Busy=false;callback(h);eq(writes,1)
    attrs.DynamicEnabled=false;callback(h);eq(writes,1)
end)

test('FrameSort incomplete modern namespaces preserve Legion options and addon enable-state fallbacks',function()
    local oldEnable,oldMenu=GetAddOnEnableState,MenuUtil
    local legacy,modern=0,0
    GetAddOnEnableState=function(character,name) eq(character,"Player");eq(name,"ATT");return 2 end
    MenuUtil={CreateRadioMenu=true}
    local api={CreateFrame=function() return {} end,C_AddOns={GetAddOnEnableState=true},
        Settings={RegisterCanvasLayoutCategory=function() modern=modern+1 end},
        InterfaceOptions_AddCategory=function() legacy=legacy+1 end,
        C_TooltipInfo={GetUnit=function() end},Enum={},
        EditModeManagerFrame={UseRaidStylePartyFrames=true,GetSettingValue=true},EventRegistry={}}
    local a={WoW={Api=api}}
    load("FrameSort/WoW/Shims.lua","FrameSort",a)
    load("FrameSort/WoW/Capabilities.lua","FrameSort",a)
    eq(api.GetAddOnEnableState("ATT","Player"),2)
    local cap=a.WoW.Capabilities
    eq(cap.HasModernDropdown(),false);eq(cap.HasC_TooltipInfo(),false);eq(cap.HasEditMode(),false)
    api.Enum.TooltipDataLineType={None=0};eq(cap.HasC_TooltipInfo(),true)
    local root,child={name="Root"},{name="Child"}
    local add,sub=aceSlice("FrameSort/Configuration/Options.lua","local function HasModernSettings()","function fsConfig:RegisterConfigurationChangedCallback(",
        "local wow=...;local fsLog={Critical=function() error('unexpected registration failure') end}",
        "return AddCategory,AddSubCategory",api)
    eq(add(root),root);sub(root,child);eq(legacy,2);eq(modern,0)
    api.Settings.RegisterCanvasLayoutCategory=function() modern=modern+1;return root end
    api.Settings.RegisterAddOnCategory=function(category) eq(category,root);modern=modern+1 end
    api.Settings.RegisterCanvasLayoutSubcategory=function(category,panel) eq(category,root);eq(panel,child);modern=modern+1 end
    api.Settings.OpenToCategory=function() end
    eq(add(root),root);sub(root,child);eq(legacy,2);eq(modern,3)
    GetAddOnEnableState,MenuUtil=oldEnable,oldMenu
end)

print('Integration contracts: '..count..' passed')
