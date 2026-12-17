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
