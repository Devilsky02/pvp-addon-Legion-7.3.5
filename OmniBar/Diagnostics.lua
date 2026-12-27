local addon, cooldowns = OmniBar, OmniBar.cooldowns

SLASH_OmniBar1 = "/ob"
SLASH_OmniBar2 = "/omnibar"
SlashCmdList.OmniBar = function()
    if not addon.options then print("OmniBar: not initialized; check Lua errors."); return end
    InterfaceOptionsFrame_OpenToCategory("OmniBar")
    InterfaceOptionsFrame_OpenToCategory("OmniBar")
end

local function PrintIDs(label, ids)
    table.sort(ids,function(a,b) if type(a)==type(b) then return a<b end return tostring(a)<tostring(b) end)
    for i = 1, #ids, 20 do
        local chunk = {}
        for j = i, math.min(i+19, #ids) do chunk[#chunk+1] = tostring(ids[j]) end
        print(label .. table.concat(chunk, ", "))
    end
end

-- Read-only, opt-in local client audit. A missing ID does not imply that a custom
-- UWoW spell is invalid; never modify the database based on incomplete cache data.
SLASH_OMNIBARLEGIONAUDIT1 = "/obaudit"
SlashCmdList.OMNIBARLEGIONAUDIT = function()
    local missing, broken, invalid, diff, charges, specs, zero, malformed = {}, {}, {}, {}, {}, {}, {}, {}
    local total, aliases = 0, 0
    for id, record in pairs(cooldowns) do
        total=total+1
        if type(id)~="number" or type(record)~="table" then
            malformed[#malformed+1]=tostring(id)
        else
            local known=GetSpellInfo(id)
            if not known then missing[#missing+1]=id end
            local parent=record.parent
            if parent then
                aliases=aliases+1
                local p=cooldowns[parent]
                if parent==id or type(p)~="table" or p.parent or not p.duration then broken[#broken+1]=id end
            end
            local ok,duration=pcall(addon.GetDuration,addon,id)
            if not ok or not duration or duration~=duration or duration==math.huge then invalid[#invalid+1]=id end
            local class=record.class or (type(cooldowns[parent])=="table" and cooldowns[parent].class)
            if not addon.classOrder[class] then specs[#specs+1]=id end
            local badSpec,badCharge,badDuration=false,false,false
            local function validSpec(spec) return type(spec)=="number" and select(6,GetSpecializationInfoByID(spec))==class end
            if type(record.specID)=="table" then for _,spec in pairs(record.specID) do if not validSpec(spec) then badSpec=true end end end
            if type(record.duration)=="table" then for spec,d in pairs(record.duration) do if spec~="default" and not validSpec(spec) then badSpec=true end; if type(d)~="number" or d<=0 or d~=d or d==math.huge then badDuration=true end end end
            if record.charges~=nil and (type(record.charges)~="number" or record.charges<1 or record.charges>10 or record.charges%1~=0) then badCharge=true end
            if type(record.specCharges)=="table" then for spec,n in pairs(record.specCharges) do if not validSpec(spec) then badSpec=true end; if type(n)~="number" or n<1 or n>10 or n%1~=0 then badCharge=true end end end
            if badSpec then specs[#specs+1]=id end
            if badCharge then charges[#charges+1]=id end
            if badDuration then invalid[#invalid+1]=id end
            if known and ok and duration and (not parent or record.duration) and GetSpellBaseCooldown then
                local ms=GetSpellBaseCooldown(id)
                if type(ms)=="number" and ms>0 and math.abs(ms/1000-duration)>=1 then diff[#diff+1]=id
                elseif not ms or ms==0 then zero[#zero+1]=id end
            end
        end
    end
    print("OmniBar audit: total="..total..", aliases="..aliases..", missing="..#missing..", broken parents="..#broken..", invalid duration="..#invalid..", malformed="..#malformed)
    PrintIDs("Missing IDs: ",missing); PrintIDs("Broken parents: ",broken); PrintIDs("Invalid durations: ",invalid)
    PrintIDs("Malformed records: ",malformed); PrintIDs("Class/spec review: ",specs); PrintIDs("Invalid charges: ",charges)
    PrintIDs("CD review (spec/PvP/charges may differ): ",diff); PrintIDs("Zero/unknown base CD (review only): ",zero)

end

SLASH_OMNIBARSTATUS1 = "/obstatus"
SlashCmdList.OMNIBARSTATUS = function()
    local version = GetAddOnMetadata("OmniBar", "Version") or "?"
    local realm = GetRealmName and GetRealmName() or "?"
    local client,build=GetBuildInfo()
    print("Client="..tostring(client).." build="..tostring(build))
    print("OmniBar "..version.." | realm="..realm.." | running="..tostring(addon.running == true))
    for _, bar in ipairs(addon.bars or {}) do
        print(bar.key..": zone="..tostring(bar.zone)..", active="..#bar.active..", pool="..bar.numIcons..", disabled="..tostring(bar.disabled == true)..", test="..tostring(bar.testing == true))
    end
end

SLASH_OMNIBARTEST1 = "/obtest"
SlashCmdList.OMNIBARTEST = function() if addon.running then addon:Test() else print("OmniBar: not initialized") end end

-- Read-only snapshot of the player's current spellbook. Opponent talents and
-- server-side spell data are not accessible through these local APIs.
SLASH_OMNIBARSCAN1 = "/obscan"
SlashCmdList.OMNIBARSCAN = function()
    if not GetNumSpellTabs or not GetSpellTabInfo or not GetSpellBookItemInfo then
        print("OmniBar: spellbook API unavailable"); return
    end
    local out, seen = {}, {}
    local function scan(id)
        if type(id)~="number" or seen[id] then return end
        seen[id]=true
        local name=GetSpellInfo(id)
        if not name then return end
        local base=GetSpellBaseCooldown and GetSpellBaseCooldown(id) or 0
        local current, max, start, recharge
        if GetSpellCharges then current,max,start,recharge=GetSpellCharges(id) end
        if cooldowns[id] or (type(base)=="number" and base>1500) or (max and max>1) then
            out[#out+1]={id=id,name=name,base=base,max=max,recharge=recharge,current=current}
        end
    end
    for tab=1,GetNumSpellTabs() do
        local _,_,offset,num=GetSpellTabInfo(tab)
        if type(offset)=="number" and type(num)=="number" then
            for slot=offset+1,offset+num do
                local kind,id=GetSpellBookItemInfo(slot,BOOKTYPE_SPELL or "spell")
                if kind=="SPELL" then scan(id) end
            end
        end
    end
    table.sort(out,function(a,b) return a.id<b.id end)
    local spec=GetSpecialization and GetSpecialization()
    local specID=spec and GetSpecializationInfo and GetSpecializationInfo(spec)
    if type(OmniBarDBPlus2027)~="table" then OmniBarDBPlus2027={} end
    OmniBarDBPlus2027.lastLocalScan={realm=GetRealmName and GetRealmName(),spec=specID,spells=out}
    print("OmniBar scan: "..#out.." spells; saved in OmniBarDBPlus2027.lastLocalScan (after /reload)")
end

-- Per-enemy, read-only observation report. No saved opponent data and no hidden Inspect.
SLASH_OMNIBARENEMY1 = "/obenemy"
SlashCmdList.OMNIBARENEMY = function(msg)
    local target = UnitGUID and UnitGUID(msg=="focus" and "focus" or "target")
    local now=GetTime()
    local found=false
    for _,bar in ipairs(addon.bars or {}) do
        local state=target and bar.enemyState and bar.enemyState[target]
        if state then
            found=true
            local talents,artifacts,replacements,spells={},{},{},{}
            for id in pairs(state.talents) do talents[#talents+1]=id end
            for id in pairs(state.artifacts) do artifacts[#artifacts+1]=id end
            for base,id in pairs(state.replacements) do replacements[#replacements+1]=base.."->"..id end
            for id,c in pairs(state.spells) do
                local copy={finish=c.finish,spent=c.spent,duration=c.duration}
                addon.enemyEngine:Advance(copy,now)
                if copy.finish then spells[#spells+1]=id..":"..math.ceil(copy.finish-now).."s ("..copy.spent.."/"..c.max.." spent"..(c.uncertain and ", corrected" or "")..")" end
            end
            table.sort(replacements); table.sort(spells)
            print("OmniBar "..bar.key.." | "..(state.name or target).." | mode="..state.mode.." | spec="..tostring(state.spec or "unknown").." | corrections="..state.corrections)
            PrintIDs("Observed talents: ",talents); PrintIDs("Observed artifact spells/procs: ",artifacts)
            if #replacements>0 then print("Replacements: "..table.concat(replacements,", ")) end
            for _,line in ipairs(spells) do print(line) end
        end
    end
    if not found then print("OmniBar: no observed data for current hostile target/focus.") end
end
