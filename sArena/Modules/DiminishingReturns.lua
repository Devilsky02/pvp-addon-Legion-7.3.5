sArenaMixin.drCategories = {
    "Stun",
    "Incapacitate",
    "Disorient",
    "Silence",
    "Root",
    "Disarm",
}

sArenaMixin.defaultSettings.profile.drCategories = {
    Stun = true,
    Incapacitate = true,
    Disorient = true,
    Silence = true,
    Root = true,
    Disarm = true,
}
sArenaMixin.defaultSettings.profile.drDynamicIcons = false

local drCategories = sArenaMixin.drCategories
local drList
local drTime = 18 -- Legion PvP reset window, measured from the end of control
local severityColor = {
    [1] = { 0, 1, 0, 1},
    [2] = { 1, 1, 0, 1},
    [3] = { 1, 0, 0, 1},
}

local drIcons = {
    Stun = 132298,
    Incapacitate = 136071,
    Disorient = 136183,
    Silence = 458230,
    Root = 136100,
    Disarm = 132343,
}

sArenaMixin.drIcons = drIcons
local GetTime = GetTime
local function SetDRCooldown(frame, now, duration)
    frame.drEnd = now + duration
    frame.Cooldown:SetCooldown(now, duration)
end

-- Cooldown completion, not visibility, determines the lifetime of DR.
function sArenaFrameMixin:FinishDR(frame)
    if not frame.drEnd then return end
    local now = GetTime()
    if now + 0.05 < frame.drEnd then return end
    frame.drEnd, frame.severity, frame.lastApplied, frame.confirmedAuras, frame.lastControlEnd = nil, 1, nil, nil, nil
    frame.lastDRSpell, frame.drPackets, frame.applicationStamps = nil, nil, nil
    if frame.activeAuras then wipe(frame.activeAuras) end
    frame:Hide()
    self:UpdateDRPositions()
end

function sArenaFrameMixin:FindDR(combatEvent, spellID, sourceGUID, timestamp)
    local profile = self.parent.db.profile
    local category = drList[spellID] or (spellID == 287712 and profile.uwowCustomRacials and "Stun")
    if not category or not profile.drCategories[category] then return end
    local frame = self[category]
    if not frame then return end
    local currTime = GetTime()
    if frame.drEnd and frame.drEnd <= currTime then self:FinishDR(frame) end
    local active = frame.activeAuras
    if not active then active = {}; frame.activeAuras = active end
    local key = tostring(spellID) .. ":" .. (sourceGUID or "?")
    local applying = combatEvent == "SPELL_AURA_APPLIED" or combatEvent == "SPELL_AURA_REFRESH"
    local removing = combatEvent == "SPELL_AURA_REMOVED" or combatEvent == "SPELL_AURA_BROKEN" or combatEvent == "SPELL_AURA_BROKEN_SPELL"
    if not applying and not removing then return end
    -- Ignore exact stamped duplicates, including packets interleaved with
    -- another cast or removal. Unstamped clients keep the legacy heuristic.
    if type(timestamp) == "number" and (applying or frame.drEnd) then
        local packets = frame.drPackets or {}; frame.drPackets = packets
        for i = #packets, 1, -1 do
            local p = packets[i]
            if currTime-p.at > 1 then table.remove(packets,i)
            elseif p.stamp == timestamp and p.key == key and p.event == combatEvent then return end
        end
        if #packets >= 32 then table.remove(packets,1) end
        packets[#packets+1] = {stamp=timestamp,key=key,event=combatEvent,at=currTime}
    end
    -- Remove only the matching aura; overlapping control must not shorten DR.
    if combatEvent == "SPELL_AURA_REMOVED" or combatEvent == "SPELL_AURA_BROKEN" or combatEvent == "SPELL_AURA_BROKEN_SPELL" then
        if not frame.drEnd then return end
        if not active[key] and combatEvent == "SPELL_AURA_REMOVED" and sourceGUID then
            -- A prior CLEU without a caster may be followed by a known caster.
            -- Do not delete an ambiguous overlapping aura.
            local prefix, unknown = tostring(spellID) .. ":", tostring(spellID) .. ":?"
            if active[unknown] then
                local unique = true
                for k in pairs(active) do
                    if k ~= unknown and k:sub(1, #prefix) == prefix then unique = false; break end
                end
                if unique then key = unknown end
            end
        end
        -- BROKEN events may carry the breaker rather than the original caster.
        if combatEvent ~= "SPELL_AURA_REMOVED" or not sourceGUID then
            local prefix, match = tostring(spellID) .. ":", nil
            for k in pairs(active) do
                if k:sub(1, #prefix) == prefix then
                    if match then match = nil; break end
                    match = k
                end
            end
            key = match
        end
        if not key or not active[key] then return end
        local appliedStamp = frame.applicationStamps and frame.applicationStamps[key]
        if type(timestamp) == "number" and appliedStamp and timestamp < appliedStamp then return end
        if frame.applicationStamps then frame.applicationStamps[key] = nil end
        local removedEnd = active[key]
        active[key] = nil
        if frame.confirmedAuras then frame.confirmedAuras[key] = nil end
        -- A late removal for a naturally expired aura must not restart the
        -- full reset window. Unknown duration uses the actual removal time.
        local ending = currTime
        if removedEnd and removedEnd < currTime and frame.lastApplied and removedEnd > (frame.lastApplied[key] or removedEnd) then
            ending = removedEnd
        end
        if frame.lastApplied then frame.lastApplied[key] = nil end
        frame.lastControlEnd = math.max(frame.lastControlEnd or 0, ending)
        ending = frame.lastControlEnd
        for _, expires in pairs(active) do ending = math.max(ending, expires) end
        local remaining = ending + drTime - currTime
        if remaining > 0 then SetDRCooldown(frame, currTime, remaining) else frame.drEnd = currTime; self:FinishDR(frame) end
        return
    end
    if combatEvent ~= "SPELL_AURA_APPLIED" and combatEvent ~= "SPELL_AURA_REFRESH" then return end
    if not self.unit then return end
    if not frame.drEnd then wipe(active); frame.severity = 1; frame.lastApplied = nil; frame.lastControlEnd = nil; frame.applicationStamps = nil end
    local appliedStamp = frame.applicationStamps and frame.applicationStamps[key]
    if active[key] and type(timestamp) == "number" and appliedStamp and timestamp <= appliedStamp then return end
    local auraRemaining, matches, fallback, exactMatches, exact = 0, 0, 0, 0, 0
    for i = 1, (UnitExists(self.unit) and 40 or 0) do
        local _, _, _, _, _, duration, expires, caster, _, _, auraSpellID = UnitAura(self.unit, i, "HARMFUL")
        if not auraSpellID then break end
        if auraSpellID == spellID then
            matches = matches + 1
            local guid = caster and UnitGUID(caster)
            local remaining = 0
            if type(expires) == "number" and expires > currTime and expires < math.huge then
                remaining = expires - currTime
            elseif (expires == nil or expires == 0) and type(duration) == "number" and duration > 0 and duration < math.huge then
                remaining = duration
            end
            if sourceGUID and guid == sourceGUID then
                exactMatches = exactMatches + 1
                exact = remaining
            elseif not sourceGUID or not guid then
                fallback = remaining
            end
        end
    end
    -- A positively identified caster wins over an earlier ambiguous aura.
    -- A duration without source attribution is usable only for a unique aura.
    if exactMatches == 1 then auraRemaining = exact
    elseif exactMatches == 0 and matches == 1 then auraRemaining = fallback end
    local previous = active[key]
    local last = frame.lastApplied and frame.lastApplied[key]
    if previous and previous <= currTime and combatEvent == "SPELL_AURA_APPLIED" and (not last or currTime - last > 0.1) then previous = nil end
    local severity = frame.severity or 1
    -- A genuine refresh is another application; suppress identical duplicate CLEU bursts.
    local stamped = type(timestamp) == "number"
    local newApplication = not previous or (combatEvent == "SPELL_AURA_REFRESH" and (stamped or not last or currTime - last > 0.1))
    if not stamped and previous and last and currTime - last <= 0.1 then newApplication = false end
    if newApplication then
        frame.lastApplied = frame.lastApplied or {}
        frame.lastApplied[key] = currTime
        frame.applicationStamps = frame.applicationStamps or {}
        frame.applicationStamps[key] = type(timestamp) == "number" and timestamp == timestamp and timestamp or nil
        -- A new application may reach CLEU before the replacement aura is visible.
        if frame.confirmedAuras then frame.confirmedAuras[key] = nil end
        frame.Border:SetVertexColor(unpack(severityColor[severity] or severityColor[1]))
        frame.severity = math.min(severity + 1, 3)
    end
    if not newApplication and previous and auraRemaining <= 0 then return end
    active[key] = auraRemaining > 0 and (currTime + auraRemaining) or math.max(previous or 0, currTime)
    -- The first CLEU application can arrive after UNIT_AURA. Its matching
    -- visible aura is already a confirmed observation; otherwise a subsequent
    -- disappearance without CLEU removal leaves a stale predicted end time.
    -- Do not confirm a refresh from the potentially still-visible old aura.
    if newApplication and not previous and auraRemaining > 0 then
        frame.confirmedAuras = frame.confirmedAuras or {}
        frame.confirmedAuras[key] = true
    end
    local remaining = math.max(0, (frame.lastControlEnd or 0) - currTime)
    for _, expires in pairs(active) do remaining = math.max(remaining, expires - currTime) end
    frame.lastDRSpell = spellID
    frame.Icon:SetTexture((profile.drDynamicIcons and GetSpellTexture(spellID)) or drIcons[category])
    SetDRCooldown(frame, currTime, drTime + remaining)
    frame:Show()
    self:UpdateDRPositions()
end

-- CLEU may arrive before UnitAura exposes the new aura. Reconcile only already
-- observed DR entries on UNIT_AURA; never count a second application here.
function sArenaFrameMixin:RefreshDRDurations()
    local now = GetTime()
    local hasActive
    for _, category in ipairs(drCategories) do
        local f = self[category]
        if f and f.drEnd and f.drEnd <= now then self:FinishDR(f) end
        if f and f.activeAuras and next(f.activeAuras) then hasActive = true end
    end
    if not hasActive or not UnitExists(self.unit) then return end
    local profile = self.parent.db.profile
    local changed, auraCounts, seen = {}, {}, {}
    -- A single synchronous snapshot preserves duplicate detection and source
    -- attribution without reading the harmful aura list twice.
    local snapshot, count = {}, 0
    for i = 1, 40 do
        local _, _, _, _, _, _, expires, caster, _, _, spellID = UnitAura(self.unit, i, "HARMFUL")
        if not spellID then break end
        local category = drList[spellID] or (spellID == 287712 and profile.uwowCustomRacials and "Stun")
        local frame = category and profile.drCategories[category] and self[category]
        if frame and frame.activeAuras then
            auraCounts[spellID] = (auraCounts[spellID] or 0) + 1
            snapshot[count+1], snapshot[count+2], snapshot[count+3], snapshot[count+4] = spellID, expires, caster, frame
            count = count + 4
        end
    end
    for i = 1, count, 4 do
        local spellID, expires, caster, frame = snapshot[i], snapshot[i+1], snapshot[i+2], snapshot[i+3]
        local active = frame.activeAuras
        if active then
            local guid = caster and UnitGUID(caster)
            local key = tostring(spellID) .. ":" .. (guid or "?")
            if guid and not active[key] and auraCounts[spellID] == 1 then
                local prefix, unknown = tostring(spellID) .. ":", tostring(spellID) .. ":?"
                if active[unknown] then
                    local unique = true
                    for k in pairs(active) do
                        if k ~= unknown and k:sub(1, #prefix) == prefix then unique = false; break end
                    end
                    if unique then
                        active[key] = active[unknown]; active[unknown] = nil
                        if frame.lastApplied then frame.lastApplied[key] = frame.lastApplied[unknown]; frame.lastApplied[unknown] = nil end
                        if frame.applicationStamps then frame.applicationStamps[key] = frame.applicationStamps[unknown]; frame.applicationStamps[unknown] = nil end
                    end
                end
            end
            -- Unknown caster: do not assign a duration to the wrong source.
            -- Ambiguous visible auras also cannot prove a confirmed aura vanished.
            if not guid then
                local prefix, match, count = tostring(spellID) .. ":", nil, 0
                for k in pairs(active) do
                    if k:sub(1, #prefix) == prefix then
                        match = k; count = count + 1
                    end
                end
                if count > 1 or (auraCounts[spellID] or 0) > 1 then
                    -- Multiple visible copies remain ambiguous even when only
                    -- one source has a combat-log record. An anonymous copy
                    -- must not overwrite a positively identified duration.
                    seen[frame] = seen[frame] or {}
                    for k in pairs(active) do
                        if k:sub(1, #prefix) == prefix then
                            -- Preserve prior confirmation only; do not promote
                            -- an unobserved caster to a confirmed one.
                            if frame.confirmedAuras and frame.confirmedAuras[k] then seen[frame][k] = true end
                        end
                    end
                    key = nil
                elseif count == 1 then key = match
                else key = nil end
            end
            if key and active[key] then
                seen[frame] = seen[frame] or {}
                seen[frame][key] = true
                if type(expires) == "number" and expires > now and expires < math.huge and active[key] ~= expires then
                    active[key] = expires
                    changed[frame] = true
                end
            end
        end
    end
    -- A previously confirmed aura that vanished before its expected expiration
    -- may have been dispelled without a matching combat-log removal.
    for _, category in ipairs(drCategories) do
        local frame = self[category]
        if frame and frame.activeAuras then
            for key, expires in pairs(frame.activeAuras) do
                if frame.confirmedAuras and frame.confirmedAuras[key] and not (seen[frame] and seen[frame][key]) then
                    frame.activeAuras[key] = nil
                    local ending = now
                    if expires < now and frame.lastApplied and expires > (frame.lastApplied[key] or expires) then ending = expires end
                    if frame.lastApplied then frame.lastApplied[key] = nil end
                    if frame.applicationStamps then frame.applicationStamps[key] = nil end
                    frame.lastControlEnd = math.max(frame.lastControlEnd or 0, ending)
                    changed[frame] = true
                end
            end
            frame.confirmedAuras = seen[frame]
        end
    end
    for frame in pairs(changed) do
        local ending = frame.lastControlEnd or now
        for _, expires in pairs(frame.activeAuras) do ending = math.max(ending, expires) end
        local remaining = drTime + ending - now
        if remaining > 0 then SetDRCooldown(frame, now, remaining) else frame.drEnd = now; self:FinishDR(frame) end
    end
end

function sArenaFrameMixin:UpdateDRPositions()
    local layoutdb = self.parent.layoutdb
    if not layoutdb or not layoutdb.dr then return end
    if InCombatLockdown() then
        for _, category in ipairs(drCategories) do
            local dr = self[category]
            if dr and dr.IsProtected and dr:IsProtected() then
                self.pendingDRPositions = true
                self:RegisterEvent("PLAYER_REGEN_ENABLED")
                return
            end
        end
    end
    self.pendingDRPositions = nil

    local previous
    local spacing = layoutdb.dr.spacing or 0
    local growthDirection = layoutdb.dr.growthDirection or 1
    -- Assign unique anchors to hidden icons as well. If protection prevents moving
    -- during combat, a newly shown icon still has a valid, non-overlapping slot.
    for pass = 1, 2 do
        for i = 1, #drCategories do
            local frame = self[drCategories[i]]
            if frame and ((pass == 1 and frame:IsShown()) or (pass == 2 and not frame:IsShown())) then
                frame:ClearAllPoints()
                if not previous then
                    frame:SetPoint("CENTER", self, "CENTER", layoutdb.dr.posX or 0, layoutdb.dr.posY or 0)
                elseif growthDirection == 4 then frame:SetPoint("RIGHT", previous, "LEFT", -spacing, 0)
                elseif growthDirection == 3 then frame:SetPoint("LEFT", previous, "RIGHT", spacing, 0)
                elseif growthDirection == 2 then frame:SetPoint("BOTTOM", previous, "TOP", 0, spacing)
                else frame:SetPoint("TOP", previous, "BOTTOM", 0, -spacing)
                end
                previous = frame
            end
        end
    end
end

function sArenaFrameMixin:ResetDRCategory(category, deferLayout)
    local frame = self[category]
    if frame and frame.Cooldown then
        frame.drEnd, frame.lastApplied, frame.confirmedAuras, frame.lastControlEnd = nil, nil, nil, nil
        frame.Cooldown:Clear()
        frame.severity = 1
        frame.lastDRSpell, frame.drPackets, frame.applicationStamps = nil, nil, nil
        if frame.activeAuras then wipe(frame.activeAuras) end
        frame:Hide()
        if not deferLayout then self:UpdateDRPositions() end
        return true
    end
end

function sArenaFrameMixin:ResetDR()
    local changed
    for i = 1, #drCategories do
        if self:ResetDRCategory(drCategories[i], true) then changed = true end
    end
    if changed then self:UpdateDRPositions() end
end

drList = {
    [204399] = "Stun", -- Earthfury
    [213688] = "Stun", -- Fel Cleave
    [236025] = "Incapacitate", -- Enraged Maim (Honor talent; incapacitate behavior)
    [213491] = "Stun", -- Demonic Trample stun aura
    [207167]  = "Disorient",       -- Blinding Sleet
    [207685]  = "Disorient",       -- Sigil of Misery
    [33786]   = "Disorient",       -- Cyclone
    [209753]  = "Disorient",       -- Cyclone (Honor talent)
    [31661]   = "Disorient",       -- Dragon's Breath
    [198909]  = "Disorient",       -- Song of Chi-ji
    [202274]  = "Disorient",       -- Incendiary Brew
    [105421]  = "Disorient",       -- Blinding Light
    [605]     = "Disorient",       -- Mind Control
    [8122]    = "Disorient",       -- Psychic Scream
    [226943]  = "Stun",       -- Mind Bomb
    [2094]    = "Disorient",       -- Blind
    [236748]  = "Disorient",       -- Intimidating Roar (Legion 7.1.5 hotfix)
    [118699]  = "Disorient",       -- Fear
    [5484]    = "Disorient",       -- Howl of Terror (Legion Affliction talent)
    [6358]    = "Disorient",       -- Seduction (Succubus)
    [115268]  = "Disorient",       -- Mesmerize (Shivarra)
    [5246]    = "Disorient",       -- Intimidating Shout
    -- Legacy ID 1513 absent in both UWoW 26124 DB2 profiles.
    -- Legacy ID 10326 absent in both UWoW 26124 DB2 profiles.

    [217832]  = "Incapacitate",    -- Imprison
    [221527]  = "Incapacitate",    -- Imprison (Honor talent)
    [99]      = "Incapacitate",    -- Incapacitating Roar
    [3355]    = "Incapacitate",    -- Freezing Trap
    [19386]   = "Incapacitate",    -- Wyvern Sting (Legion Hunter talent)
    [209790]  = "Incapacitate",    -- Freezing Arrow (Legion honor talent aura)
    [203337]  = "Incapacitate",    -- Freezing Trap (Honor talent)
    [212365]  = "Incapacitate",    -- Freezing Trap (Legion variant)
    [213691]  = "Incapacitate",    -- Scatter Shot
    [118]     = "Incapacitate",    -- Polymorph
    [28271]   = "Incapacitate",    -- Polymorph (Turtle)
    [28272]   = "Incapacitate",    -- Polymorph (Pig)
    [61025]   = "Incapacitate",    -- Polymorph (Snake)
    [61305]   = "Incapacitate",    -- Polymorph (Black Cat)
    [61780]   = "Incapacitate",    -- Polymorph (Turkey)
    [61721]   = "Incapacitate",    -- Polymorph (Rabbit)
    [126819]  = "Incapacitate",    -- Polymorph (Porcupine)
    [161353]  = "Incapacitate",    -- Polymorph (Polar Bear Cub)
    [161354]  = "Incapacitate",    -- Polymorph (Monkey)
    [161355]  = "Incapacitate",    -- Polymorph (Penguin)
    [161372]  = "Incapacitate",    -- Polymorph (Peacock)
    [82691]   = "Incapacitate",    -- Ring of Frost
    [115078]  = "Incapacitate",    -- Paralysis
    [20066]   = "Incapacitate",    -- Repentance
    [9484]    = "Incapacitate",    -- Shackle Undead
    [200196]  = "Incapacitate",    -- Holy Word: Chastise
    [1776]    = "Incapacitate",    -- Gouge
    [6770]    = "Incapacitate",    -- Sap
    [51514]   = "Incapacitate",    -- Hex
    [196942]  = "Incapacitate",    -- Hex (Voodoo Totem)
    [210873]  = "Incapacitate",    -- Hex (Raptor)
    [211004]  = "Incapacitate",    -- Hex (Spider)
    [211010]  = "Incapacitate",    -- Hex (Snake)
    [211015]  = "Incapacitate",    -- Hex (Cockroach)
    [197214]  = "Incapacitate",    -- Sundering
    [710]     = "Incapacitate",    -- Banish
    [6789]    = "Incapacitate",    -- Mortal Coil
    [107079]  = "Incapacitate",    -- Quaking Palm (Pandaren)
    [2637]    = "Incapacitate",    -- Hibernate

    [129597] = "Silence", -- Arcane Torrent (Legion)
    [25046] = "Silence", -- Arcane Torrent (Legion)
    [28730] = "Silence", -- Arcane Torrent (Legion)
    [50613] = "Silence", -- Arcane Torrent (Legion)
    [69179] = "Silence", -- Arcane Torrent (Legion)
    [80483] = "Silence", -- Arcane Torrent (Legion)
    [155145] = "Silence", -- Arcane Torrent (Legion)
    [202719] = "Silence", -- Arcane Torrent (Legion)
    [232633] = "Silence", -- Arcane Torrent (Legion)
    [47476]   = "Silence",         -- Strangulate
    [204490]  = "Silence",         -- Sigil of Silence
--  [78675]   = "Silence",         -- Solar Beam
    [202933]  = "Silence",         -- Spider Sting
    [233022]  = "Silence",         -- Spider Sting 2 (TODO: incorrect?)
    [217824]  = "Silence",         -- Shield of Virtue
    [15487]   = "Silence",         -- Silence
    [199683]  = "Silence",         -- Last Word (applied silence)
    [1330]    = "Silence",         -- Garrote
    [43523]   = "Silence",         -- Unstable Affliction Silence Effect (TODO: incorrect?)
    [196364]  = "Silence",         -- Unstable Affliction Silence Effect 2

    [210141]  = "Stun",            -- Zombie Explosion
    [108194]  = "Stun",            -- Asphyxiate (Unholy)
    [221562]  = "Stun",            -- Asphyxiate (Blood)
    [91800]   = "Stun",            -- Gnaw (Ghoul)
    [91797]   = "Stun",            -- Monstrous Blow (Mutated Ghoul)
    [179057]  = "Stun",            -- Chaos Nova
    [200166]  = "Stun",            -- Metamorphosis landing stun
    [207171]  = "Stun",            -- Winter is Coming
    [205630]  = "Stun",            -- Illidan's Grasp (Primary effect)
    [208618]  = "Stun",            -- Illidan's Grasp (Secondary effect)
    [211881]  = "Stun",            -- Fel Eruption
    [203123]  = "Stun",            -- Maim
    [163505]  = "Stun",            -- Rake (Prowl)
    [5211]    = "Stun",            -- Mighty Bash
    [202244]  = "Stun",            -- Overrun (Also a knockback)
    [24394]   = "Stun",            -- Intimidation
    [119381]  = "Stun",            -- Leg Sweep
    [120086]  = "Stun",            -- Fists of Fury (legacy Legion stun aura)
    [232055]  = "Stun",            -- Fists of Fury (7.1 stun aura)
    [202346]  = "Stun",            -- Double Barrel
    [853]     = "Stun",            -- Hammer of Justice
    [200200]  = "Stun",            -- Holy Word: Chastise Censure
    [1833]    = "Stun",            -- Cheap Shot
    [408]     = "Stun",            -- Kidney Shot
    [199804]  = "Stun",            -- Between the Eyes
    [118905]  = "Stun",            -- Static Charge (Capacitor Totem)
    [118345]  = "Stun",            -- Pulverize (Primal Earth Elemental)
    [204437]  = "Stun",            -- Lightning Lasso
    [89766]   = "Stun",            -- Axe Toss
    [171017]  = "Stun",            -- Meteor Strike (Infernal)
    [171018]  = "Stun",            -- Meteor Strike (Abyssal)
--  [22703]   = "Stun",            -- Infernal Awakening (doesn't seem to DR)
    [30283]   = "Stun",            -- Shadowfury
    [46968]   = "Stun",            -- Shockwave
    [132168]  = "Stun",            -- Shockwave (Protection)
    [132169]  = "Stun",            -- Storm Bolt
    [199085]  = "Stun",            -- Warpath
    [20549]   = "Stun",            -- War Stomp (Tauren)
    [255723]  = "Stun",            -- Bull Rush (Highmountain Tauren)

    [204085]  = "Root",            -- Deathchill (Chains of Ice)
    [233395]  = "Root",            -- Deathchill (Remorseless Winter)
    [339]     = "Root",            -- Entangling Roots
    [170855]  = "Root",            -- Entangling Roots (Nature's Grasp)
--  [45334]   = "Root",            -- Immobilized (Wild Charge) FIXME: only DRs with itself
    [102359]  = "Root",            -- Mass Entanglement
    [117526]  = "Stun",            -- Binding Shot
    [162480]  = "Root",            -- Steel Trap
--  [190927]  = "Root",            -- Harpoon FIXME: only DRs with itself
    [212638]  = "Root",            -- Tracker's Net
    [201158]  = "Root",            -- Super Sticky Tar
    [122]     = "Root",            -- Frost Nova
    [33395]   = "Root",            -- Freeze
    [228600]  = "Root",            -- Glacial Spike (applied root)
    [198121]  = "Root",            -- Frostbite
    [220107]  = "Root",            -- Frostbite (Water Elemental? needs testing)
    [233582]  = "Root",            -- Entrenched in Flame
    [116706]  = "Root",            -- Disable
    [64695]   = "Root",            -- Earthgrab (Totem effect)

    [207777]  = "Disarm",          -- Dismantle
    [233759]  = "Disarm",          -- Grapple Weapon
    [236077]  = "Disarm",          -- Disarm
    [236236]  = "Disarm",          -- Disarm (Prot)
    [209749]  = "Disarm",          -- Faerie Swarm (Balance)
}

sArenaMixin.drSpellList = drList
-- Missing portrait mappings inherit the priority of their category's representative.
local representative = { Stun=853, Incapacitate=118, Disorient=8122, Silence=15487, Root=339, Disarm=207777 }
for id, category in pairs(drList) do
    if not sArenaMixin.auraList[id] then
        sArenaMixin.auraList[id] = sArenaMixin.auraList[representative[category]] or 150
    end
end

-- Read-only union of aura, interrupt and DR IDs in the client.
SLASH_SARENALEGIONAUDIT1 = "/saaudit"
SlashCmdList.SARENALEGIONAUDIT = function()
    local ids, missing, total = {}, {}, 0
    for _, group in ipairs({sArenaMixin.auraList, sArenaMixin.interruptList, drList}) do
        for id in pairs(group) do ids[id] = true end
    end
    for id in pairs(sArenaMixin.trinketSpells or {}) do ids[id] = true end
    ids[287712] = true
    for id in pairs(sArenaMixin.racialSpells or {}) do ids[id] = true end
    for id in pairs(ids) do
        total = total + 1
        if not GetSpellInfo(id) then missing[#missing + 1] = id end
    end
    table.sort(missing)
    print("sArena audit: total=" .. total .. ", missing=" .. #missing)
    for first = 1, #missing, 20 do
        print("Missing IDs: " .. table.concat(missing, ", ", first, math.min(first + 19, #missing)))
    end
end
