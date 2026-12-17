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
slice('BigDebuffs/BigDebuffs.lua','function BigDebuffs:OnSArenaPortraitChanged(unit, owner)','function BigDebuffs:UNIT_AURA(unit)','local unitKeys, anchors = ...',unitKeys,anchors)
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
print('Integration contracts: '..count..' passed')
