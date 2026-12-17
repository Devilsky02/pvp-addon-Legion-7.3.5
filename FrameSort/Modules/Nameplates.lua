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
local ownedNames = setmetatable({}, { __mode = "k" })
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
    local text = (friendly and config.FriendlyFormat or config.EnemyFormat) or "$framenumber"
    local name = (wow.UnitName and wow.UnitName(unit)) or "unknown"

    local specText = nil
    if capabilities.HasSpecializations() and wow.GetSpecializationInfoByID then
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

-- Restore only text actually written by FrameSort. A recycled nameplate or an
-- independent nameplate addon may have changed the widget in the meantime.
local function RestoreName(frame)
    local saved = ownedNames[frame]
    if not saved then return end
    ownedNames[frame] = nil
    if frame.IsForbidden and frame:IsForbidden() then return end
    local unit = frame.unit
    if not unit or wow.UnitGUID(unit) ~= saved.guid then return end
    if saved.platynator then
        SetPlatynatorText(unit, nil)
    elseif frame.name and frame.name:GetText() == saved.applied then
        frame.name:SetText(saved.original)
    end
end

local function SetNameplateText(frame, unit, text)
    local guid = wow.UnitGUID(unit)
    if not guid then return end
    local previous = ownedNames[frame]
    if hasPlatynator then
        if SetPlatynatorText(unit, text) then
            ownedNames[frame] = { guid = guid, platynator = true, applied = text }
        end
    elseif frame.name and frame.name.GetText and frame.name.SetText then
        local current = frame.name:GetText()
        local original = current
        if previous and previous.guid == guid and current == previous.applied then
            original = previous.original
        end
        frame.name:SetText(text)
        ownedNames[frame] = { guid = guid, original = original, applied = text }
    end
end

local function OnUpdateName(frame)
    if wow.InCombatLockdown() or addon.WoW.SortGroupActive() then return end
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local unit = frame.unit
    if not unit or not unit:match("^nameplate%d+$") then return end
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

    if not wow.C_NamePlate or not wow.C_NamePlate.GetNamePlates then
        return
    end

    for _, plate in ipairs(wow.C_NamePlate.GetNamePlates()) do
        local unitFrame = not (plate.IsForbidden and plate:IsForbidden()) and plate.UnitFrame
        if unitFrame then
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

    if not nameplate then
        return
    end

    local unitFrame = nameplate.UnitFrame
    if unitFrame then
        OnUpdateName(unitFrame)
    end
end

function M:CanRun()
    return CompactUnitFrame_UpdateName ~= nil or (wow.C_NamePlate and wow.C_NamePlate.GetNamePlates) ~= nil
end

function M:Run()
    if addon.WoW.SortGroupActive() then return end
    if wow.InCombatLockdown() then return end
    local config = addon.DB.Options.Nameplates
    for frame in pairs(ownedNames) do
        if not frame.unit or (frame.IsForbidden and frame:IsForbidden()) then
            ownedNames[frame] = nil
        else
            local friendly = fsUnit:IsFriendlyUnit(frame.unit)
            if (friendly and not config.FriendlyEnabled) or (not friendly and not config.EnemyEnabled) then
                RestoreName(frame)
            end
        end
    end
    RefreshNameplates()
end

local function EnsureHooked()
    if hooked then return end
    hooked = true

    if CompactUnitFrame_UpdateName then
        wow.hooksecurefunc("CompactUnitFrame_UpdateName", OnUpdateName)
    end

    if hasPlatynator then
        eventsFrame = wow.CreateFrame("Frame")
        eventsFrame:RegisterEvent(events.NAME_PLATE_UNIT_ADDED)
        eventsFrame:SetScript("OnEvent", OnNameplateAdded)
    end
end

function M:Init()
    if addon.WoW.SortGroupActive() then return end
    if not M:CanRun() then
        fsLog:Warning("Nameplates module unable to run.")
        return
    end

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
