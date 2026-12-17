---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local capabilities = addon.WoW.Capabilities
local fsLog = addon.Logging.Log
local fsSortedUnits = addon.Modules.Sorting.SortedUnits
local fsUnit = addon.WoW.Unit
local fsInspector = addon.Modules.Inspector
local fsConfig = addon.Configuration
local events = addon.WoW.Events
local hasPlatynator = wowEx.IsAddOnEnabled("Platynator")
local eventsFrame
local hooked = false
local initialised = false
local fsFrame = addon.WoW.Frame
local ownedNames = setmetatable({}, { __mode = "k" })
local plateUnits = setmetatable({}, { __mode = "k" })
---@class NameplatesModule : IInitialise
local M = {}
addon.Modules.Nameplates = M

local function SetPlatynatorText(nameplateUnit, text)
    if type(Platynator) ~= "table" or type(Platynator.API) ~= "table" or type(Platynator.API.SetUnitTextOverride) ~= "function" then
        return false
    end

    Platynator.API.SetUnitTextOverride(nameplateUnit, text, nil)
    return true
end

local function FrameText(unit, friendly, frameNumber)
    local config = addon.DB.Options.Nameplates
    local text = friendly and config.FriendlyFormat or config.EnemyFormat
    if type(text) ~= "string" then text = "$framenumber" end
    local name = text:lower():find("$name", 1, true) and wow.UnitName and wow.UnitName(unit) or "unknown"

    local specText = nil
    if text:lower():find("$spec", 1, true) and capabilities.HasSpecializations() and type(wow.GetSpecializationInfoByID) == "function" then
        local specId
        if friendly then specId = fsInspector:FriendlyUnitSpec(unit)
        else specId = fsInspector:EnemyUnitSpec(unit) end
        if specId then
            local _, specName = wow.GetSpecializationInfoByID(specId)
            specText = specName
        end
    end

    local vars = {
        framenumber = tostring(frameNumber),
        unit = unit,
        name = name,
        spec = specText or "unknown",
    }

    -- case-insensitive replacement while preserving original text casing
    text = text:gsub("%$(%a+)", function(key)
        local value = vars[key:lower()]
        return value ~= nil and value or "$" .. key
    end)

    return text
end

-- Some Legion nameplate providers expose the token only on the outer
-- nameplate. Accept an event token only while the API still maps it to
-- this exact UnitFrame; never reuse a stale association after recycling.
local function NameplateUnit(frame)
    local unit = frame.unit
    if type(unit) == "string" and unit:match("^nameplate%d+$") then return unit end
    unit = plateUnits[frame]
    if unit and wow.C_NamePlate and type(wow.C_NamePlate.GetNamePlateForUnit) == "function" then
        local plate = wow.C_NamePlate.GetNamePlateForUnit(unit)
        if plate and not fsFrame:IsForbidden(plate) and plate.UnitFrame == frame then return unit end
    end
    plateUnits[frame] = nil
end

-- Restore only text actually written by FrameSort. A recycled nameplate or an
-- independent nameplate addon may have changed the widget in the meantime.
local function RestoreName(frame)
    local saved = ownedNames[frame]
    if not saved then return end
    ownedNames[frame] = nil
    if fsFrame:IsForbidden(frame) then return end
    local unit = NameplateUnit(frame)
    if not unit or wowEx.UnitGUIDSafe(unit) ~= saved.guid then return end
    if saved.platynator then
        SetPlatynatorText(unit, nil)
    elseif frame.name and type(frame.name.GetText) == "function" and type(frame.name.SetText) == "function"
        and frame.name:GetText() == saved.applied then
        frame.name:SetText(saved.original)
    end
end

local function SetNameplateText(frame, unit, text)
    local guid = wowEx.UnitGUIDSafe(unit)
    if not guid then return end
    local previous = ownedNames[frame]
    if hasPlatynator then
        if previous and previous.guid == guid and previous.platynator and previous.applied == text then return end
        if SetPlatynatorText(unit, text) then
            ownedNames[frame] = { guid = guid, platynator = true, applied = text }
        end
    elseif frame.name and frame.name.GetText and frame.name.SetText then
        local current = frame.name:GetText()
        local original = current
        if previous and previous.guid == guid and current == previous.applied then
            original = previous.original
        end
        if current == text then return end
        frame.name:SetText(text)
        ownedNames[frame] = { guid = guid, original = original, applied = text }
    end
end

local function OnUpdateName(frame)
    if wow.InCombatLockdown() or addon.WoW.SortGroupActive() then return end
    if not frame or fsFrame:IsForbidden(frame) then return end
    local unit = NameplateUnit(frame)
    if not unit then return end
    local config = addon.DB.Options.Nameplates
    local friendly = fsUnit:IsFriendlyUnit(unit)
    local enabled = (friendly and config.FriendlyEnabled) or (not friendly and config.EnemyEnabled)
    if not enabled or not wow.UnitIsPlayer(unit) then
        RestoreName(frame)
        return
    end
    local number, resolvedUnit = fsSortedUnits:FrameNumberForUnit(unit)
    if not number or not resolvedUnit then
        RestoreName(frame)
        return
    end
    SetNameplateText(frame, unit, FrameText(resolvedUnit, friendly, number))
end

local function RefreshNameplates()
    local config = addon.DB.Options.Nameplates
    if not config.FriendlyEnabled and not config.EnemyEnabled then
        return
    end

    if not wow.C_NamePlate or type(wow.C_NamePlate.GetNamePlates) ~= "function" then
        return
    end

    for _, plate in ipairs(wow.C_NamePlate.GetNamePlates() or {}) do
        local unitFrame = not fsFrame:IsForbidden(plate) and plate.UnitFrame
        if unitFrame then
            local token = plate.namePlateUnitToken or plate.unitToken
            if type(token) == "string" and token:match("^nameplate%d+$") then
                plateUnits[unitFrame] = token
            end
            OnUpdateName(unitFrame)
        end
    end
end

local function OnNameplateAdded(_, event, unit)
    local config = addon.DB.Options.Nameplates
    if not config.FriendlyEnabled and not config.EnemyEnabled then
        return
    end

    local nameplate = unit and wow.C_NamePlate and wow.C_NamePlate.GetNamePlateForUnit and wow.C_NamePlate.GetNamePlateForUnit(unit)

    if not nameplate or fsFrame:IsForbidden(nameplate) then
        return
    end

    local unitFrame = nameplate.UnitFrame
    if unitFrame and type(unit) == "string" and unit:match("^nameplate%d+$") then
        plateUnits[unitFrame] = unit
        OnUpdateName(unitFrame)
    end
end

function M:CanRun()
    return type(CompactUnitFrame_UpdateName) == "function"
        or (wow.C_NamePlate and (type(wow.C_NamePlate.GetNamePlates) == "function"
            or type(wow.C_NamePlate.GetNamePlateForUnit) == "function")) == true
end

function M:Run()
    if addon.WoW.SortGroupActive() then return end
    if wow.InCombatLockdown() then return end
    local config = addon.DB.Options.Nameplates
    for frame in pairs(ownedNames) do
        local unit = not fsFrame:IsForbidden(frame) and NameplateUnit(frame)
        if not unit then
            ownedNames[frame] = nil
        else
            local friendly = fsUnit:IsFriendlyUnit(unit)
            if (friendly and not config.FriendlyEnabled) or (not friendly and not config.EnemyEnabled) then
                RestoreName(frame)
            end
        end
    end
    RefreshNameplates()
end

local function EnsureHooked()
    if not hooked and type(CompactUnitFrame_UpdateName) == "function" and type(wow.hooksecurefunc) == "function" then
        local ok, err = pcall(wow.hooksecurefunc, "CompactUnitFrame_UpdateName", OnUpdateName)
        hooked = ok
        if not ok then fsLog:ErrorOnce("Nameplate hook failed: %s", tostring(err)) end
    end

    -- A legacy client may not have the compact-frame name hook. The add event
    -- also covers nameplate providers which do not invoke that function.
    if not eventsFrame and wow.C_NamePlate and type(wow.C_NamePlate.GetNamePlateForUnit) == "function" then
        local frame = wow.CreateFrame("Frame")
        local ok, err = pcall(frame.RegisterEvent, frame, events.NAME_PLATE_UNIT_ADDED)
        if ok then
            frame:SetScript("OnEvent", OnNameplateAdded)
            eventsFrame = frame
        else
            fsLog:ErrorOnce("Nameplate event registration failed: %s", tostring(err))
        end
    end
end

function M:Init()
    if initialised or addon.WoW.SortGroupActive() then return end
    if not M:CanRun() then
        fsLog:Warning("Nameplates module unable to run.")
        return
    end

    initialised = true
    local config = addon.DB.Options.Nameplates
    if config.FriendlyEnabled or config.EnemyEnabled then
        EnsureHooked()
    end

    fsConfig:RegisterConfigurationChangedCallback(function()
        local cfg = addon.DB.Options.Nameplates
        if cfg.FriendlyEnabled or cfg.EnemyEnabled then
            EnsureHooked()
        end
    end)

    fsLog:Debug("Initialised the nameplates module.")
end
