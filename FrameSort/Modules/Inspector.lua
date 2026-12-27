-- previously used LibGroupInSpecT but it hasn't been maintained and stopped working in Midnight
-- so we'll just make our own lightweight version instead
---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local events = addon.WoW.Events
local capabilities = addon.WoW.Capabilities
local fsUnit = addon.WoW.Unit
local fsLog = addon.Logging.Log
local fsSpec = addon.Configuration.Specs
local fsScheduler = addon.Scheduling.Scheduler
local priorityStack = {}
---@class InspectorModule : IInitialise, IProcessEvents
local M = {}
addon.Modules.Inspector = M

-- how often in seconds to run our main loop
local inspectInterval = 0.5

-- key = unit, value = { SpecId: number, LastAttempt: number, LastSeen: number }
local unitGuidToSpec = {}

-- the latest/current an inspection is happening for
local requestedUnit
local requestedGUID

-- the latest/current unit we've requested an inspection for
local currentInspectUnit

--- true if we requested this inspection
local isOurInspect

-- true if we need to run and update spec information
local needUpdate = true

-- true if the loop is already scheduled to prevent double-scheduling
local loopRunning = false
local loopDue, loopGeneration = nil, 0

-- true once Init() has successfully run
local initialized = false

-- when we started out last inspect
local inspectStarted

-- if no API response after X seconds, retry
local inspectTimeout = 10

-- if a cache entry has a spec id of 0 (i.e. no data), retry after X seconds
local cacheTimeout = 60

-- if a cache entry hasn't been updated in this amount of time, remove it
-- 3 days
local cacheExpiry = 60 * 60 * 24 * 3

local callbacks = {}
local EnsureCacheEntry
local function ATTActive()
    return _G.ATT and type(_G.ATT.GetFrameSortSpec) == "function"
end
local function SharedSpec(unit)
    local att = _G.ATT
    if not att or type(att.GetFrameSortSpec) ~= "function" then return nil end
    local ok, spec, pending = pcall(att.GetFrameSortSpec, att, unit)
    if ok and pending==true then return nil,true end
    if ok and type(spec) == "number" and spec > 0 and fsSpec:GetSpecInfo(spec) then return spec end
end
local function RefreshSharedSpecs()
    local changed = false
    for _, unit in ipairs(fsUnit:FriendlyUnits()) do
        if not fsUnit:IsPet(unit) and not fsUnit:IsRaidTarget(unit) then
            local spec,pending = SharedSpec(unit)
            if spec then
                local entry = EnsureCacheEntry(unit)
                if entry then
                    if entry.SpecId ~= spec then changed = true end
                    entry.SpecId, entry.LastSeen, entry.Shared = spec, wow.GetTimePreciseSec(), true
                end
            else
                local guid = wowEx.UnitGUIDSafe(unit)
                local entry = guid and not wow.issecretvalue(guid) and unitGuidToSpec[guid]
                if entry and (pending or entry.Shared) then
                    if entry.SpecId then changed = true end
                    unitGuidToSpec[guid] = nil
                end
            end
        end
    end
    return changed
end

local function OnSpecInformationChanged()
    for _, callback in ipairs(callbacks) do
        local ok, err = pcall(callback)
        if not ok then
            fsLog:Error("OnSpecInformationChanged callback failed: %s", tostring(err))
        end
    end
end

EnsureCacheEntry = function(unit)
    local guid = wowEx.UnitGUIDSafe(unit)

    -- this can happen sometimes if the unit is "mouseover", or a player name
    if not guid then
        return
    end

    if wow.issecretvalue(guid) then
        -- it'll be a secret value when this is an enemy unit
        return
    end

    if not unitGuidToSpec[guid] then
        local count = 0
        for _ in pairs(unitGuidToSpec) do count = count + 1 end
        if count >= 2048 then wow.wipe(unitGuidToSpec) end
    end
    local cacheEntry = unitGuidToSpec[guid] or {}
    unitGuidToSpec[guid] = cacheEntry

    return cacheEntry
end

local function Inspect(unit)
    local _,pending=SharedSpec(unit)
    local specId
    if not pending then specId=wowEx.GetInspectSpecializationSafe(unit) end

    if specId and fsSpec:GetSpecInfo(specId) then
        local cacheEntry = EnsureCacheEntry(unit)

        if not cacheEntry then
            requestedUnit, requestedGUID, currentInspectUnit, inspectStarted, isOurInspect = nil, nil, nil, nil, false
            return
        end

        -- the spec id may be 0, in which case we'll use the previous value (if one exists)
        local before = cacheEntry.SpecId
        cacheEntry.SpecId = specId
        cacheEntry.Shared = nil
        cacheEntry.LastSeen = wow.GetTimePreciseSec()
        local after = cacheEntry.SpecId

        if before ~= after then
            fsLog:Debug("Found spec information for unit '%s' spec id %s.", unit, specId)
            OnSpecInformationChanged()
        end
    else
        fsLog:Debug("Failed to determine spec for unit '%s'.", unit)
    end

    -- Both our own and externally observed requests have completed.
    -- Do not clear the shared client inspection buffer on this event.
    requestedUnit, requestedGUID, currentInspectUnit, inspectStarted, isOurInspect = nil, nil, nil, nil, false
end

local function GetNextTarget()
    -- last in first out
    while #priorityStack > 0 do
        local unit = priorityStack[#priorityStack]
        priorityStack[#priorityStack] = nil

        -- these will mostly be nameplate units from minimarkers
        -- which are temporal units, so don't log if they no longer exist
        if wow.UnitExists(unit) then
            local guid = wowEx.UnitGUIDSafe(unit)

            if guid and not wow.issecretvalue(guid) and wow.CanInspect(unit) and wow.UnitIsConnected(unit) then
                return unit
            end
        end
    end

    local units = fsUnit:FriendlyUnits()

    -- first attempt to find someone we don't have any information for
    for _, unit in ipairs(units) do
        if not fsUnit:IsRaidTarget(unit) and not fsUnit:IsPet(unit) then
            local guid = wowEx.UnitGUIDSafe(unit)

            if not guid then
                fsLog:Warning("Unable to request spec information for unit '%s' because their GUID is nil.", unit)
            -- this shouldn't be possible, but it does happen for some reason
            elseif not wow.issecretvalue(guid) then
                local cacheEntry = unitGuidToSpec[guid]

                if not wow.UnitIsUnit(unit, "player") and not cacheEntry and wow.CanInspect(unit) and wow.UnitIsConnected(unit) then
                    return unit
                end
            else
                fsLog:Warning("Unable to request spec information for unit '%s' because their GUID is a secret.", unit)
            end
        end
    end

    -- now attempt to find someone we have stale information for
    local retryAfter
    local now = wow.GetTimePreciseSec()
    for _, unit in ipairs(units) do
        if not fsUnit:IsRaidTarget(unit) and not fsUnit:IsPet(unit) then
            local guid = wowEx.UnitGUIDSafe(unit)

            if not guid then
                fsLog:Warning("Unable to request spec information for unit '%s' because their GUID is nil.", unit)
            -- this shouldn't be possible, but it does happen for some reason
            elseif not wow.issecretvalue(guid) then
                local cacheEntry = unitGuidToSpec[guid]

                if
                    cacheEntry
                    and (not cacheEntry.SpecId or cacheEntry.SpecId == 0)
                    and not wow.UnitIsUnit(unit, "player")
                    and wow.CanInspect(unit)
                    and wow.UnitIsConnected(unit)
                then
                    local remaining = cacheEntry.LastAttempt and (cacheTimeout - (now - cacheEntry.LastAttempt)) or 0
                    if remaining <= 0 then return unit end
                    retryAfter = math.min(retryAfter or remaining, remaining)
                end
            else
                fsLog:Warning("Unable to request spec information for unit '%s' because their GUID is a secret.", unit)
            end
        end
    end

    return nil, retryAfter
end

local function InspectNext()
    if ATTActive() then return false end
    local unit, retryAfter = GetNextTarget()

    if not unit then
        requestedUnit, requestedGUID, currentInspectUnit, inspectStarted, isOurInspect = nil, nil, nil, nil, false
        return false, retryAfter
    end

    -- create a cache entry for this unit so we don't attempt this unit again in the next iteration
    local cacheEntry = EnsureCacheEntry(unit)

    if not cacheEntry then
        -- return true to try another unit next run
        return true
    end

    cacheEntry.LastAttempt = wow.GetTimePreciseSec()

    -- Use the live global so post-hooks installed by other addons observe it.
    local guid = wowEx.UnitGUIDSafe(unit)
    if not guid or wow.issecretvalue(guid) then return true end
    local ok = pcall(_G.NotifyInspect, unit)
    if not ok then return true end
    isOurInspect = true

    inspectStarted = wow.GetTimePreciseSec()
    requestedUnit = unit
    requestedGUID = guid
    currentInspectUnit = unit

    fsLog:Debug("Requesting inspection for unit '%s'.", unit)

    return true
end

local RunLoop -- luaconv: forward declaration for the mutually recursive loop below

local function ScheduleLoop(delay)
    if not initialized then return end
    delay = math.max(inspectInterval, delay or inspectInterval)
    local due = wow.GetTimePreciseSec() + delay
    if loopRunning and loopDue and loopDue <= due then return end
    -- An external roster/spec event may advance a delayed retry. Older
    -- timer callbacks become inert, rather than running a second loop.
    loopRunning, loopDue = true, due
    loopGeneration = loopGeneration + 1
    local generation = loopGeneration
    fsScheduler:RunAfter(delay, function()
        if generation == loopGeneration then RunLoop() end
    end)
end

local function InvalidateEntry(unit)
    -- could flag it as stale, but might as well just remove it entirely
    local guid = wowEx.UnitGUIDSafe(unit)

    if not guid then
        return
    end

    if wow.issecretvalue(guid) then
        return
    end

    local hadSpec=unitGuidToSpec[guid] and unitGuidToSpec[guid].SpecId
    unitGuidToSpec[guid] = nil
    if hadSpec then OnSpecInformationChanged() end

    needUpdate = true

    if M:IsNeeded() then
        ScheduleLoop()
    end
end

local function OnClearInspect()
    -- someone finished with their inspection
    -- set unitInspecting to nil so we can queue ours up next
    requestedUnit, requestedGUID, currentInspectUnit, inspectStarted, isOurInspect = nil, nil, nil, nil, false
end

local function OnNotifyInspect(unit)
    if currentInspectUnit and unit ~= currentInspectUnit then
        fsLog:Debug("Someone else has overridden our inspect player request.")
        currentInspectUnit = nil
    end

    -- override the inspected unit so we get it's information
    requestedUnit = unit
    requestedGUID = wowEx.UnitGUIDSafe(unit)
    inspectStarted = wow.GetTimePreciseSec()
    isOurInspect = false
end

local function PurgeOldEntries()
    local now = wow.GetTimePreciseSec()
    local toRemove = {}

    -- to keep the saved variable size down
    -- remove any old entries we don't care about anymore
    for guid, entry in pairs(unitGuidToSpec) do
        if not entry or type(entry) ~= "table" or not entry.LastSeen or (now - entry.LastSeen) > cacheExpiry then
            toRemove[#toRemove + 1] = guid
        end
    end

    for _, guid in ipairs(toRemove) do
        fsLog:Debug("Purging expired cache entry for unit: %s", guid)
        unitGuidToSpec[guid] = nil
    end
end

local function BgSpecFromGuid(unit, guid)
    local cacheEntry = unitGuidToSpec[guid]

    if cacheEntry and cacheEntry.SpecId and cacheEntry.SpecId > 0 then
        return cacheEntry.SpecId
    end

    if not capabilities.HasC_PvP() or not wow.C_PvP or type(wow.C_PvP.GetScoreInfoByPlayerGuid) ~= "function" then
        return nil
    end

    local info = wow.C_PvP.GetScoreInfoByPlayerGuid(guid)

    if type(info) ~= "table" then
        return nil
    end

    if type(info.classToken) ~= "string" or type(info.talentSpec) ~= "string" then
        return nil
    end

    local specId = fsSpec:SpecIdFromName(info.classToken, info.talentSpec)

    if not specId then
        return nil
    end

    cacheEntry = EnsureCacheEntry(unit)

    if not cacheEntry then
        return specId
    end

    cacheEntry.SpecId = specId
    cacheEntry.LastSeen = wow.GetTimePreciseSec()

    return specId
end

local function BgSpec(unit)
    local guid = wowEx.UnitGUIDSafe(unit)

    if guid then
        if wow.issecretvalue(guid) then
            fsLog:Warning("Encountered secret guid for unit '%s'.", unit)
            return nil
        end

        local spec = BgSpecFromGuid(unit, guid)
        if spec then return spec end
        -- Legion has no GUID-indexed PvP scoreboard API. Match full realm-qualified names.
        local name = wow.GetUnitName and wow.GetUnitName(unit, true)
        if not name then return nil end
        unit = name
    end

    -- we might be dealing with a unit name token
    if not wow.GetNumBattlefieldScores or not wow.GetBattlefieldScore then return nil end
    local count = wow.GetNumBattlefieldScores() or 0

    for i = 1, count do
        local name, _, _, _, _, _, _, _, classToken, _, _, _, _, _, _, talentSpec = wow.GetBattlefieldScore(i)

        if name == unit then
            local specId = fsSpec:SpecIdFromName(classToken, talentSpec)
            return specId
        end
    end

    return nil
end

local function SpecFromTooltip(unit)
    if not capabilities.HasC_TooltipInfo() then
        return nil
    end

    local tooltipData = wow.C_TooltipInfo.GetUnit(unit)

    if type(tooltipData) == "table" and type(tooltipData.lines) == "table" then
        for _, line in ipairs(tooltipData.lines) do
            if type(line) == "table" and line.type == wow.Enum.TooltipDataLineType.None and type(line.leftText) == "string" then
                if not wow.issecretvalue(line.leftText) then
                    local specId = fsSpec:SpecIdFromTooltip(line.leftText)

                    if specId then
                        return specId
                    end
                end
            end
        end
    end
end

RunLoop = function()
    loopRunning, loopDue = false, nil

    if ATTActive() then
        if RefreshSharedSpecs() then OnSpecInformationChanged() end
        if wow.IsInGroup() and M:IsNeeded() then ScheduleLoop() end
        return
    end
    if requestedUnit and (not requestedGUID or wowEx.UnitGUIDSafe(requestedUnit) ~= requestedGUID) then
        OnClearInspect()
    end
    local timeSinceLastInspect = inspectStarted and (wow.GetTimePreciseSec() - inspectStarted) or inspectTimeout

    -- if we've requested an inspection and we're still within the timeout period, keep waiting
    if requestedUnit ~= nil and timeSinceLastInspect < inspectTimeout then
        ScheduleLoop()
        return
    end

    -- timeout occurred - reset state
    if requestedUnit ~= nil and timeSinceLastInspect >= inspectTimeout then
        if isOurInspect then
            fsLog:Debug("Inspect timeout for unit '%s'.", requestedUnit)
            -- The shared inspection buffer may now belong to another addon.
        end

        OnClearInspect()
    end

    if not needUpdate or not M:IsNeeded() then
        return
    end
    if wow.InCombatLockdown() or (InspectFrame and InspectFrame:IsShown()) then
        ScheduleLoop()
        return
    end

    local retryAfter
    needUpdate, retryAfter = InspectNext()

    if needUpdate or requestedUnit ~= nil then
        ScheduleLoop()
    elseif retryAfter then
        -- No currently eligible target, but an unresolved connected group
        -- member will become eligible again when its retry window expires.
        needUpdate = true
        ScheduleLoop(retryAfter)
    end
end

function M:ProcessEvent(event, ...)
    if event == events.INSPECT_READY then
        if requestedUnit and requestedGUID and select(1, ...) == requestedGUID
            and wowEx.UnitGUIDSafe(requestedUnit) == requestedGUID then
            Inspect(requestedUnit)
        end
        if ATTActive() and M:IsNeeded() then ScheduleLoop() end
    elseif event == events.GROUP_ROSTER_UPDATE then
        needUpdate = true
        if M:IsNeeded() then
            ScheduleLoop()
        end
    elseif event == events.PLAYER_SPECIALIZATION_CHANGED then
        local unit = select(1, ...)
        InvalidateEntry(unit)
    elseif event == events.PLAYER_ENTERING_WORLD then
        priorityStack = {}
        OnClearInspect()
        needUpdate = true
        if M:IsNeeded() then ScheduleLoop() end
    end
end

---Returns the spec id of a friendly player unit.
---@param unit string
---@return number|nil
function M:FriendlyUnitSpec(unit)
    if not unit then
        fsLog:Error("Inspector:FriendlyUnitSpec() - unit must not be nil.")
        return nil
    end

    -- Exclude auxiliary tokens before UnitIsUnit: a main tank's target
    -- can be the player but is still not a group member.
    if fsUnit:IsPet(unit) or fsUnit:IsRaidTarget(unit) then
        return nil
    end

    if (unit == "player" or wow.UnitIsUnit("player", unit)) and wow.GetSpecialization and wow.GetSpecializationInfo then
        local index = wow.GetSpecialization()
        local id = index and wow.GetSpecializationInfo(index)
        return id
    end

    local guid = wowEx.UnitGUIDSafe(unit)

    if not guid then
        fsLog:Warning("Encountered nil guid for unit '%s'.", unit)
        return nil
    end

    if wow.issecretvalue(guid) then
        fsLog:Warning("Encountered secret guid for unit '%s'.", unit)
        return nil
    end

    local shared,pending = SharedSpec(unit)
    if shared then return shared end
    local cacheEntry = unitGuidToSpec[guid]
    if ATTActive() then
        if pending or (cacheEntry and cacheEntry.Shared) then return nil end
        return cacheEntry and cacheEntry.SpecId or nil
    end

    if not cacheEntry then
        local specId = SpecFromTooltip(unit)

        if specId then
            fsLog:Debug("Found spec information from tooltip for unit '%s' spec id %s.", unit, specId)

            cacheEntry = EnsureCacheEntry(unit)

            if not cacheEntry then
                return nil
            end

            cacheEntry.SpecId = specId
            cacheEntry.LastSeen = wow.GetTimePreciseSec()

            -- purposively not calling OnSpecInformationChanged() here
            -- because we might run into loop issues
            -- where someone calls FriendlyUnitSpec(unit) -> OnSpecInformationChanged() -> FriendlyUnitSpec() -> OnSpecInformationChanged() -> etc.
            return specId
        end

        -- queue this unit for inspection
        local queued = false
        for _, candidate in ipairs(priorityStack) do if candidate == unit then queued = true; break end end
        if not queued and #priorityStack < 100 then priorityStack[#priorityStack + 1] = unit end
        needUpdate = true
        ScheduleLoop()
        return nil
    end

    if not cacheEntry.SpecId and (not cacheEntry.LastAttempt or wow.GetTimePreciseSec() - cacheEntry.LastAttempt > cacheTimeout) then
        needUpdate = true
        ScheduleLoop()
    end
    return cacheEntry.SpecId
end

---Returns the spec id of an enemy unit.
---@param unit string
---@return number|nil
function M:EnemyUnitSpec(unit)
    if not unit then
        fsLog:Error("Inspector:EnemyUnitSpec() - unit must not be nil.")
        return nil
    end

    if fsUnit:IsPet(unit) then
        -- pets don't have a spec
        return nil
    end

    if wowEx.IsInstanceArena() then
        -- convert nameplate units into arena units
        unit = fsUnit:ResolveUnit(unit)
        local unitNumber = tonumber(string.match(unit, "^arena(%d+)$"))
        local specId = unitNumber and wowEx.GetArenaOpponentSpecSafe(unitNumber)

        if specId then
            return specId
        end
    end

    if wowEx.IsInstanceBattleground() then
        local specId = BgSpec(unit)
        return specId
    end

    return nil
end

---Manually adds a spec id entry.
---@param unit string
---@param specId number
function M:Add(unit, specId)
    if not unit then
        fsLog:Error("Inspector:Add() - unit must not be nil.")
        return
    end

    if type(specId) ~= "number" or not fsSpec:GetSpecInfo(specId) then
        fsLog:Error("Inspector:Add() - invalid specialization ID.")
        return
    end

    local cacheEntry = EnsureCacheEntry(unit)

    if not cacheEntry then
        return
    end

    cacheEntry.SpecId = specId
    cacheEntry.LastSeen = wow.GetTimePreciseSec()
end

function M:PurgeCache()
    local db = addon.DB
    db.SpecCache = {}
    unitGuidToSpec = db.SpecCache

    OnSpecInformationChanged()
end

---Registers a callback to be invoked when spec information has changed.
---@param callback function
function M:RegisterCallback(callback)
    if not callback then
        fsLog:ErrorOnce("Inspector:RegisterCallback() - callback must not be nil.")
        return
    end

    callbacks[#callbacks + 1] = callback
end

function M:CanRun()
    return type(wow.CanInspect) == "function" and type(wow.NotifyInspect) == "function"
        and type(wow.ClearInspectPlayer) == "function" and type(wow.GetInspectSpecialization) == "function"
        and capabilities.HasSpecializations()
end

---Returns true if any active configuration requires friendly spec data from the inspection loop.
---Enemy specs are obtained synchronously via game APIs and do not need the loop.
function M:IsNeeded()
    local sorting = addon.DB.Options.Sorting
    local role = addon.Configuration.GroupSortMode.Role

    if addon.WoW.SortGroupActive() then return false end
    if (sorting.Arena.Twos.Enabled and sorting.Arena.Twos.GroupSortMode == role)
    or (sorting.Arena.Default.Enabled and sorting.Arena.Default.GroupSortMode == role)
    or (sorting.Dungeon.Enabled and sorting.Dungeon.GroupSortMode == role)
    or (sorting.World.Enabled and sorting.World.GroupSortMode == role)
    or (sorting.Raid.Enabled and sorting.Raid.GroupSortMode == role) then
        return true
    end

    local nameplates = addon.DB.Options.Nameplates
    if nameplates.FriendlyEnabled and nameplates.FriendlyFormat and nameplates.FriendlyFormat:find("$spec", 1, true) then
        return true
    end

    return false
end

function M:Init()
    if addon.WoW.SortGroupActive() or not M:CanRun() then
        fsLog:Debug("Inspector module not loading because this wow client doesn't have specializations.")
        return
    end

    -- persist cache as a saved variable
    local db = addon.DB
    -- uptime-based timestamps are not comparable across client sessions.
    db.SpecCache = {}
    unitGuidToSpec = db.SpecCache

    PurgeOldEntries()

    -- hook it so we gain the benefit inspection results from other callers
    wow.hooksecurefunc("NotifyInspect", OnNotifyInspect)
    wow.hooksecurefunc("ClearInspectPlayer", OnClearInspect)

    initialized = true

    if M:IsNeeded() then
        RunLoop()
    end

    fsLog:Debug("Initialised the spec inspector module.")
end
