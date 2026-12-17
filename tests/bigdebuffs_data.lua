-- Execute the actual Legion catalog and filtering functions with the addon defaults.
-- These checks are structural and behavioral; they do not certify server aura IDs.
local root=arg[1] or "."
local data={}
assert(loadfile(root.."/BigDebuffs/Data/Spells.lua"))("BigDebuffs",data)
local f=assert(io.open(root.."/BigDebuffs/BigDebuffs.lua","rb"))
local source=f:read("*a"); f:close()
local function slice(first,last,prefix,suffix)
    local a=assert(source:find(first,1,true),first)
    local b=assert(source:find(last,a+#first,true),last)
    return assert(loadstring((prefix or "").."\n"..source:sub(a,b-1).."\n"..(suffix or ""),"@BigDebuffs/contracts"))()
end
local defaults=slice("local defaults = {","local _, data = ...",nil,"return defaults")
local profile=defaults.profile
BigDebuffs={Spells=data.Spells,db={profile=profile}}
local B=BigDebuffs
slice("local aliasRoots = {}","-- Copy this function to check for testing mode")
slice("function BigDebuffs:GetNameplatesPriority(id)","local function ReleaseSecondPlate(frame)","local function IsNonAura(id) local s=BigDebuffs.Spells[id]; return s and s.notAura end")
local function eq(a,b) assert(a==b,tostring(a).." ~= "..tostring(b)) end
local count,aliases,passives=0,0,0
local categoryCounts={}
for id,record in pairs(data.Spells) do
    count=count+1
    assert(type(id)=="number" and id>0 and id%1==0)
    assert(type(record)=="table" and type(record.type)=="string")
    assert(type(profile.priority[record.type])=="number","unknown category "..id)
    categoryCounts[record.type]=(categoryCounts[record.type] or 0)+1
    local cursor,seen=id,{}
    while data.Spells[cursor].parent do
        assert(not seen[cursor],"alias cycle "..id)
        seen[cursor]=true
        cursor=data.Spells[cursor].parent
        assert(data.Spells[cursor],"missing parent "..id)
    end
    if record.parent then aliases=aliases+1; eq(record.type,data.Spells[cursor].type) end
    local resolved,canonical,custom=B:ResolveSpell(id)
    eq(resolved,cursor); eq(canonical,data.Spells[cursor]); eq(custom,nil)
    if record.type=="interrupts" then
        assert(type(record.duration)=="number" and record.duration>0 and record.duration<=10,"invalid interrupt duration "..id)
    end
    if record.notAura then
        passives=passives+1
        eq(B:GetAuraPriority(id,true),nil)
        eq(B:GetNameplatesPriority(id),nil)
        eq(B:GetDebuffSize(id,true,"party"),nil)
        eq(B:GetDebuffPriority(id),0)
    else
        local p=profile.priority[canonical.type]
        local unit=profile.unitFrames[canonical.type] and not canonical.nounitFrames
        local plate=profile.nameplates[canonical.type] and not canonical.nonameplates and not canonical.arenaOnly
        eq(B:GetAuraPriority(id,true),unit and p or nil)
        eq(B:GetNameplatesPriority(id),plate and p or nil)
        eq(B:GetDebuffPriority(id),p)
        profile.spells[cursor]={unitFrames=0,nameplates=0,raidFrames=0}
        eq(B:GetAuraPriority(id,true),nil)
        eq(B:GetNameplatesPriority(id),nil)
        eq(B:GetDebuffSize(id,false,"arena"),nil)
        profile.spells[cursor]=nil
    end
end
assert(count>0 and aliases>0 and passives>0)
print(("PASS catalog: %d spells, %d aliases, %d non-aura entries"):format(count,aliases,passives))
local categories={}
for k,v in pairs(categoryCounts) do categories[#categories+1]=k.."="..v end
table.sort(categories);print(table.concat(categories,", "))
-- Parent overrides must reach a real applied aura but never turn the
-- passive/settings root itself into a visible buff.
local rootID,childID=207289,207290
assert(data.Spells[rootID].notAura and data.Spells[childID].parent==rootID)
profile.spells[rootID]={priority=99,unitFrames=1,nameplates=1}
eq(B:GetAuraPriority(rootID,true),nil)
eq(B:GetAuraPriority(childID,true),99)
eq(B:GetNameplatesPriority(childID),99)
profile.spells[rootID]=nil
local hidden=197690
eq(B:GetAuraPriority(hidden,true),nil)
eq(B:GetNameplatesPriority(hidden),nil)
profile.spells[hidden]={unitFrames=1,nameplates=1}
eq(B:GetAuraPriority(hidden,true),profile.priority[data.Spells[hidden].type])
eq(B:GetNameplatesPriority(hidden),profile.priority[data.Spells[hidden].type])
profile.spells[hidden]=nil
-- A parent override must apply to every version of Cyclone.
local cyclone=209753
profile.spells[cyclone]={priority=97,size=77}
for _,id in ipairs({209753,33786,113506}) do
    eq(B:GetAuraPriority(id,true),97);eq(B:GetNameplatesPriority(id),97)
    eq(B:GetDebuffSize(id,false,"arena"),77)
end
profile.spells[cyclone]=nil
eq(B:GetDebuffSize(999999,true,"party"),profile.raidFrames.pve)
eq(B:GetDebuffSize(999999,false,"party"),nil)
eq(B:GetDebuffSize(999999,true,"arena"),nil)
print("PASS canonical overrides, passive roots, opt-in auras and PvE fallback")
-- Keep warning/priority lists separate: some entries intentionally have no big aura.
for _,list in ipairs({data.WarningDebuffs,data.PriorityDebuffs}) do
    local seen={}
    for _,id in ipairs(list) do
        assert(type(id)=="number" and id>0 and id%1==0 and not seen[id],"invalid or duplicate warning "..tostring(id))
        seen[id]=true
    end
end
for aura,summon in pairs(data.TotemAuras) do
    assert(data.Spells[aura] and not data.Spells[aura].notAura)
    assert(type(data.TotemSummonDurations[summon])=="number" and data.TotemSummonDurations[summon]>0)
end
print("PASS warning/priority lists and totem aura-to-summon links")

-- Totem fallback is an estimate, never a replacement for a real aura timer.
-- Run the actual source tracker and resolver without frames or game API.
local clock=100
GetTime=function() return clock end
local guids={player="owner",target="recipient",totem="t1",other="otherOwner"}
UnitGUID=function(unit) return guids[unit] end
GetSpellInfo=function(id) return tostring(id) end
GetTotemInfo=function(slot)
    if slot==1 then return true,"98008",99,6 end
    return false
end
local first=assert(source:find("local function AuraTime(value)",1,true))
local refresh=assert(source:find("local function RefreshTotemTimers(self)",first,true))
local observe=assert(source:find("local function ObserveTotem(self,",refresh,true))
local last=assert(source:find("function BigDebuffs:TotemUpdate()",observe,true))
local timer,record=assert(loadstring("local data=...\n"..source:sub(first,refresh-1).."\nlocal function RefreshTotemTimers() end\n"..source:sub(observe,last-1).."\nreturn TotemTime,ObserveTotem","@BigDebuffs/totems"))(data)
local function checkTimer(id,d,e,caster,unit,expectedD,expectedE,expectedSource)
    local actualD,actualE,actualSource=timer(id,d,e,caster,unit)
    eq(actualD,expectedD);eq(actualE,expectedE);eq(actualSource,expectedSource)
end
local owner={}
checkTimer(98007,4,103,"player","target",4,103,"aura")
checkTimer(98007,4,99,"player","target",4,99,nil)
checkTimer(98007,0,0,"player","target",6,105,"own totem")
checkTimer(98007,0,0,nil,"target",0,0,nil)
record(owner,"SPELL_SUMMON","owner","t1",98008)
record(owner,"SPELL_AURA_APPLIED","t1","recipient",98007)
clock=101
-- Target-specific summon started at 100, unlike the owner slot.
checkTimer(98007,0,0,"player","target",6,106,"summon estimate (aura event)")
checkTimer(98007,0,0,"totem","target",6,106,"summon estimate (totem GUID)")
record(owner,"SPELL_SUMMON","otherOwner","t2",98008)
record(owner,"SPELL_AURA_APPLIED","t2","recipient",98007)
checkTimer(98007,0,0,nil,"target",0,0,nil)
checkTimer(98007,0,0,"player","target",6,106,"summon estimate (aura event)")
record(owner,"SPELL_AURA_REMOVED","t1","recipient",98007)
-- Remaining source belongs to someone else; do not substitute own slot.
checkTimer(98007,0,0,"player","target",0,0,nil)
checkTimer(98007,0,0,nil,"target",6,107,"summon estimate (aura event)")
record(owner,"UNIT_DESTROYED",nil,"t2")
checkTimer(98007,0,0,nil,"target",0,0,nil)
clock=107
checkTimer(98007,0,0,"totem","target",0,0,nil)
checkTimer(999999,0,0,"player","target",0,0,nil)
print("PASS totem timer precedence, target ownership, ambiguity, expiry and destruction")

