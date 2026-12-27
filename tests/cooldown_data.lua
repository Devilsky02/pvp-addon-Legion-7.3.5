-- Compare actual addon data/model code. No client DB2 or client source required.
local root=arg[1] or "."
local function load(path,...) return assert(loadfile(root.."/"..path))(...) end
GetLocale=function() return "ruRU" end
GetSpellInfo=function(id) return tostring(id),nil,134400 end
OmniBarCompatLibStub=function() return {NewAddon=function() return {} end} end
local A={}
for _,name in ipairs({"defaults","modif","import"}) do
    load("ATT/Spells/spell_lib_"..name..".lua","ATT",A)
end
load("OmniBar/Data/Spells.lua")
load("OmniBar/Validation.lua")
load("OmniBar/Data/EnemyRules.lua")
local O=OmniBar
local seen,entries,shared,compared,exceptions={},{},0,0,0
-- Documented discrepancy: historical OmniBar data intentionally retained 10s;
-- ATT and client charge category 672 use 12s before modifiers. Do not infer
-- enemy haste, equipment, or realm-side changes from these two values.
local known={[17962]=true,[17877]=true}
for class,list in pairs(A.spell_db) do
    for _,e in ipairs(list) do
        local id=e.spellID
        assert(type(id)=="number" and id>0 and id%1==0)
        assert(not seen[id],"duplicate ATT ID "..id)
        assert(e.class==class,"ATT class mismatch "..id)
        seen[id]=true; entries[#entries+1]=id
        local r=O.cooldowns[id]
        if r then shared=shared+1 end
        if r and A.specs[class] then
            local canonical=r.parent and O.cooldowns[r.parent] or r
            assert(canonical,"missing canonical "..id)
            for _,spec in ipairs(A.specs[class]) do
                local inSpec=not canonical.specID
                for _,s in ipairs(canonical.specID or {}) do if s==spec then inSpec=true end end
                if inSpec and A.specMatches(e,{class=class,spec=spec}) then
                    local cd,n=A.model({spec=spec,talents={},ranks={},pvp=true},e)
                    local ob,oc=O:GetDuration(id,spec),O:GetMaxCharges(id,spec) or 1
                    compared=compared+1
                    assert(n==oc,"base charge mismatch "..id.." spec "..spec)
                    if cd~=ob then
                        assert(known[id] and spec==267 and cd==12 and ob==10,
                            "unreviewed base cooldown mismatch "..id.." spec "..spec)
                        exceptions=exceptions+1
                        print("REVIEWED EXCEPTION "..id.." spec "..spec..": ATT 12s / OmniBar 10s")
                    end
                end
            end
        end
    end
end
local total,aliases=0,0
for id,r in pairs(O.cooldowns) do
    total=total+1
    assert(type(id)=="number" and id>0 and id%1==0)
    if r.parent then
        aliases=aliases+1
        assert(O.cooldowns[r.parent] and not O.cooldowns[r.parent].parent,"invalid canonical link "..id)
    end
end
assert(compared>0 and shared>0,"empty comparison")
print(("ATT %d, OmniBar %d (%d aliases), shared %d, model comparisons %d, reviewed exceptions %d"):format(#entries,total,aliases,shared,compared,exceptions))
local med=A.index[208683]
for _,v in ipairs({{208683,120},{214027,60},{196029,0},{195710,180}}) do
    local id,expected=v[1],v[2]
    local m={class="MAGE",spec=64,talents={},ranks={},pvp=true,pvpInstance=true}
    if id==195710 then m.medallionFallback=id else m.talents[id]=true end
    assert(A.medallionKind(m)==id,"medallion variant "..id)
    assert(A.model(m,med)==expected,"medallion duration "..id)
    m.pvp=false
    assert(A.medallionKind(m)==nil,"medallion leaked into PvE")
end
assert(O:GetDuration(208683)==120 and O:GetDuration(195710)==180 and O:GetDuration(195901)==60)
assert(O.cooldowns[195710].parent==208683 and O.cooldowns[195901].parent==208683)
assert(not O.cooldowns[196029],"passive Relentless must not start a cooldown")
print("PASS medallion variants, passive handling and canonical slot")
for _,id in ipairs({17962,17877}) do
    local m={class="WARLOCK",spec=267,talents={[212017]=true},ranks={},pvp=true,pvpInstance=false}
    local d,n=A.model(m,A.index[id])
    assert(d==10 and n==3,"T19 bonus model "..id)
    m.pvpInstance=true
    d,n=A.model(m,A.index[id])
    assert(d==12 and n==2,"T19 bonus must not leak into instanced PvP "..id)
end
print("PASS ATT equipment bonus disabled in instanced PvP")
print("Data contracts passed; these are cross-model invariants, not server validation.")

-- Exercise the actual reduction dispatcher in ATT and the enemy model with
-- the real rule tables. Use synthetic starting timers to isolate the rules.
local f=assert(io.open(root.."/ATT/ATT.lua","rb"))
local source=f:read("*a");f:close()
local first=assert(source:find("local function reductions(m,id,t)",1,true))
local last=assert(source:find("function A.medallionEvent",first,true))
local prefix=[[
local A, red = ...
local function selected(m,id) return m.talents[id] == true end
]]
local attReductions=assert(loadstring(prefix..source:sub(first,last-1).."\nreturn reductions","@ATT/reductions"))(A,function(m,id,seconds) m.result[id]=(m.result[id] or 0)+seconds end)
load("OmniBar/EnemyState.lua")
local E=O.enemyEngine
local function checkReduction(spec,pvp,trigger,talent,targets)
    local m={spec=spec,pvp=pvp,talents=talent and {[talent]=true} or {},result={},auras={}}
    attReductions(m,trigger,100)
    local s=E:Get({zone=pvp and "arena" or "party"},"test",100)
    s.spec=spec
    if talent then E:Aura(s,talent,true,100) end
    for id in pairs(targets) do s.spells[id]={key=id,id=id,spent=1,max=1,duration=100,finish=200} end
    E:Effects(s,trigger,100,function() end,100,"target")
    for id,expected in pairs(targets) do
        assert((m.result[id] or 0)==expected,"ATT reduction "..id.." spec "..spec)
        assert(200-s.spells[id].finish==expected,"OmniBar reduction "..id.." spec "..spec)
    end
end
-- UWoW archive, May 2019: the 5-second PvP variant is Protection only.
checkReduction(66,true,20271,198054,{[853]=5})
checkReduction(66,false,20271,198054,{[853]=10})
checkReduction(65,true,20271,198054,{[853]=10})
checkReduction(66,true,20271,nil,{[853]=0})
print("PASS Judgment / Hammer of Justice specialization and PvP conditions")
-- UWoW archive, January 2017: Black Ox Brew benefits from both attacks.
checkReduction(268,true,121253,nil,{[115399]=4})
checkReduction(268,true,100780,nil,{[115399]=1})
print("PASS Black Ox Brew reduction triggers in both addons")

-- The Shimmer form must track Displacement itself as well as its charge refund.
assert(O.cooldowns[212801] and O.cooldowns[212801].parent==195676)
assert(O:GetDuration(212801,62)==O:GetDuration(195676,62))
local function castAndEffects(s,id,now,stamp)
    local c,duplicate=E:Cast(s,id,now,stamp,s.guid,s.spec)
    if not duplicate then E:Effects(s,id,now,function() end,stamp,s.guid) end
    return c,duplicate
end
for _,order in ipairs({{195676,212801},{212801,195676}}) do
    local s=E:Get({zone="arena"},"mage",100)
    s.spec=62
    local blink=assert(E:Cast(s,212653,100,1,"mage",62))
    E:Cast(s,212653,101,2,"mage",62)
    assert(blink.spent==2)
    local disp=assert(castAndEffects(s,order[1],102,3))
    assert(s.spells[195676]==disp and disp.finish==132 and blink.spent==1)
    local again,duplicate=castAndEffects(s,order[2],102,3)
    assert(again==disp and duplicate==true and blink.spent==1)
end
print("PASS Displacement tracks both variants and refunds only one Shimmer charge per paired packet")
-- Demon Reborn: manual Metamorphosis only, with observed talent evidence.
for _,talented in ipairs({false,true}) do
    local s=E:Get({zone="arena"},"dh",100)
    s.spec=577
    for _,id in ipairs({198013,179057,212800,196555}) do
        s.spells[id]={key=id,id=id,spent=1,max=1,duration=60,finish=160}
    end
    if talented then E:Aura(s,193897,true,100) end
    E:Effects(s,162264,101,function() end,1,"dh")
    for _,id in ipairs({198013,179057,212800}) do assert(s.spells[id].finish==160) end
    E:Effects(s,191427,102,function() end,2,"dh")
    for _,id in ipairs({198013,179057,212800}) do
        if talented then assert(s.spells[id].finish==nil and s.spells[id].spent==0)
        else assert(s.spells[id].finish==160) end
    end
    assert(s.spells[196555].finish==160)
end
print("PASS Demon Reborn resets Eye Beam, Chaos Nova and Blur only on manual Metamorphosis with talent evidence")

-- Verify existing rank-policy contracts rather than invent new values.
local m={class="MAGE",spec=62,talents={},ranks={[187301]={base=3,total=5}},pvp=false}
assert(A.modifierRank(m,187301)==5)
assert(A.model(m,A.index[195676])==20)
m.pvp=true;m.pvpInstance=true
assert(A.modifierRank(m,187301)==3)
assert(A.model(m,A.index[195676])==24)
m.ranks[187301]={base=5,total=3}
assert(A.modifierRank(m,187301)==nil)
m.ranks[187301]={base=3,total=9}
assert(A.modifierRank(m,187301)==nil)
m.ranks[187301]={base=3,total=5};m.spec=63
assert(A.modifierRank(m,187301)==nil)
m.spec=62;m.ranks={};m.talents[187301]=true
assert(A.modifierRank(m,187301)==nil)
print("PASS ranked artifact evidence: purchased vs effective rank, invalid and foreign-spec ranks")
for _,pvpInstance in ipairs({false,true}) do
    for id,set in pairs(A.LegionSetModifiers) do
        local member={spec=set.spec,talents={[id]=true},pvp=pvpInstance,pvpInstance=pvpInstance}
        assert(not not A.selected(member,id)==not pvpInstance)
        member.spec=999
        assert(A.selected(member,id)==nil)
    end
end
print("PASS equipment set metadata is restricted to its specialization and non-instanced PvP context")

-- Reproduce stale IsSpellKnown evidence after replacing the artifact,
-- including when the client cannot yet supply the new item's link.
local weapon=127829
local link="artifact-link"
GetInventoryItemID=function(unit,slot) if slot==16 then return weapon end end
GetInventoryItemLink=function(unit,slot) if slot==16 then return link end end
UnitName=function() return "Tester","Realm" end
UnitClass=function() return "Demon Hunter","DEMONHUNTER" end
local saved={legionScan={legionRankSnapshots={}}}
A:LegionBindScanDB(saved)
local capture={complete=true,powerCount=1,itemID=127829,powers={{spellID=201468,rank=1,bonusRanks=0}}}
local ranks,status=A:LegionArtifactRankSnapshot(577,capture)
assert(status=="liveArtifactUI" and ranks[201468].base==1)
local cached=A:LegionArtifactRankSnapshot(577)
assert(cached and cached[201468].total==1)
weapon=999999;link=nil
local rejected,reason=A:LegionArtifactRankSnapshot(577)
assert(reason=="noMatchingArtifact" and next(rejected)==nil)
assert(next(saved.legionScan.legionRankSnapshots)==nil)

-- Exercise the real talent reader with a stale spellbook passive.
local a=assert(source:find("function A.readTalents(m,remote)",1,true))
local b=assert(source:find("function A.requestLocalRefresh()",a,true))
assert(loadstring("local A = ...\n"..source:sub(a,b-1),"@ATT/readTalents"))(A)
A.call=function(fn,...) if type(fn)=="function" then return fn(...) end end
A.known=function(id) return id==201468 end
A.LegionReadSelectedPvp=function() return {},false,{},{} end
A.commitTalents=function(member,selected) member.talents=selected end
local dh={unit="player",class="DEMONHUNTER",spec=577,talents={},ranks={[201468]={base=1,total=1}},states={},pvp=true,pvpInstance=true}
A.readTalents(dh,false)
assert(dh.ranks[201468]==nil and dh.talents[201468]==nil)
weapon=127829;link="artifact-link"
A.readTalents(dh,false)
assert(dh.talents[201468]==true,"matching artifact should retain non-ranked fallback")
print("PASS stale artifact spellbook evidence cannot override confirmed incompatible equipment")

-- Context evidence is independent from the PvP flag and existing timers.
for _,id in ipairs({228696,134735,197912}) do
    local s=E:Get({zone="none"},"world",100)
    assert(s.mode=="unknown")
    E:Aura(s,id,true,100)
    assert(s.mode=="pvp")
    E:Aura(s,id,false,101)
    assert(s.mode=="unknown")
end
local s=E:Get({zone="none"},"world",100)
s.spec=63
s.spells[190319]={key=190319,id=190319,spent=1,max=1,duration=120,finish=220}
E:Aura(s,197912,true,100)
E:Aura(s,134735,true,100)
E:Aura(s,203283,true,100)
E:Aura(s,155148,true,100)
E:Effects(s,133,101,function() end,1,"target")
assert(s.spells[190319].finish==215)
E:Aura(s,197912,false,102)
assert(s.mode=="pvp" and E:HasAura(s,203283,102))
E:Aura(s,134735,false,103)
assert(s.mode=="unknown" and not E:HasAura(s,203283,103))
assert(E:HasAura(s,155148,103),"normal talent must remain")
assert(s.spells[190319].finish==215,"context change must preserve cooldown")
E:Aura(s,197912,true,104)
E:Effects(s,133,105,function() end,2,"target")
assert(s.spells[190319].finish==215,"old honor talent evidence must not reactivate")
E:Aura(s,203283,true,106)
E:Effects(s,133,107,function() end,3,"target")
assert(s.spells[190319].finish==210)
local arena=E:Get({zone="arena"},"arena",100)
E:Aura(arena,197912,true,100)
E:Aura(arena,203283,true,100)
E:Aura(arena,197912,false,101)
assert(arena.mode=="pvp" and E:HasAura(arena,203283,101))
print("PASS world PvP aura transitions and honor-talent evidence isolation")
local x=assert(source:find("local function pvpInstance()",1,true))
local y=assert(source:find("local function playerSpec()",x,true))
assert(loadstring("local A = ...\nlocal function now() return GetTime() end\n"..source:sub(x,y-1),"@ATT/context"))(A)
local instance="none"
IsInInstance=function() return instance~="none",instance end
for _,id in ipairs({228696,134735,197912}) do
    UnitBuff=function(unit,i) if i==1 then return "PvP",nil,nil,nil,nil,nil,nil,nil,nil,nil,id end end
    local member={unit="player",localPlayer=true,states={},observed={}}
    A.context(member)
    assert(member.pvp and not member.pvpInstance)
    UnitBuff=function() end
    A.context(member)
    assert(not member.pvp)
end
instance="arena"
local member={unit="player",localPlayer=true,states={},observed={}}
A.context(member)
assert(member.pvp and member.pvpInstance)
print("PASS ATT recognizes all three context auras without treating world PvP as instanced PvP")

-- Compare all primary racial slots using the actual sArena module, not a
-- handwritten duplicate of its cooldown table.
GetTime=function() return 1000 end
GetSpellTexture=function(id) return id end
UnitRace=function() return nil,nil end
sArenaMixin={defaultSettings={profile={}}}
sArenaFrameMixin={}
load("sArena/Modules/Racials.lua")
local races,roots,variants={},{},0
for id,race in pairs(sArenaMixin.racialSpells) do
    local canonical=O.cooldowns[id]
    assert(canonical,"missing OmniBar racial "..id)
    local rootID=canonical.parent or id
    local entry=A.index[rootID]
    assert(entry and entry.class=="RACIAL","missing ATT racial "..rootID)
    local duration=O:GetDuration(id)
    assert(entry.duration==duration,"ATT/OmniBar racial duration "..id)
    local f=setmetatable({unit="arena1",parent={db={profile={racialCategories={[race]=true}}}},
        Racial={Texture={SetTexture=function() end},Cooldown={SetCooldown=function(self,start,cd) self.cd=cd end}}},
        {__index=sArenaFrameMixin})
    f.ApplyPendingSharedTrinket=function() end
    f:FindRacial("SPELL_CAST_SUCCESS",id,true)
    assert(f.racialEnd==1000+duration,"sArena racial duration "..id)
    assert(f.racialObservedRace==race,"sArena race "..id)
    assert(f.Racial.Cooldown.cd==duration)
    if races[race] then assert(races[race]==rootID,"inconsistent racial alias "..id) end
    races[race]=rootID;roots[rootID]=true;variants=variants+1
end
local raceCount=0
for _ in pairs(races) do raceCount=raceCount+1 end
assert(raceCount==24 and variants==42)
assert(A.index[69041] and A.index[69070])
assert(A.spellcast_shared_cdstart[69041][1]==69070 and A.spellcast_shared_cdstart[69041][2]==90)
assert(A.spellcast_shared_cdstart[69070][1]==69041 and A.spellcast_shared_cdstart[69070][2]==90)
assert(O.cooldowns[69041].parent==69070)
assert(A.index[20577] and O.cooldowns[20577] and not sArenaMixin.racialSpells[20577])
print(("PASS %d racial slots / %d cast IDs across ATT, OmniBar and sArena; Goblin shared pair; sArena single-slot Cannibalize exclusion"):format(raceCount,variants))

