---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local capabilities = addon.WoW.Capabilities
local fsCompare = addon.Modules.Sorting.Comparer
local fsConfig = addon.Configuration
local fsProviders = addon.Providers
local fsFrame = addon.WoW.Frame
local fsEnumerable = addon.Collections.Enumerable
local fsLog = addon.Logging.Log
local events = addon.WoW.Events
---@class HidePlayerModule: IInitialise, IProcessEvents
local M = {}
addon.Modules.HidePlayer = M

-- whether the player frame should currently be kept hidden
local hidePlayerActive = false
-- set when a re-hide was requested during combat and deferred until it ends
local pendingHide = false
local hooked = false

local hidden = setmetatable({}, { __mode = "k" })
local function Restore(frame)
    hidden[frame] = nil
    if fsFrame:IsForbidden(frame) then return end
    if frame.unit and type(CompactUnitFrame_UpdateVisible) == "function" then
        CompactUnitFrame_UpdateVisible(frame)
    else
        local unit = fsFrame:GetFrameUnit(frame)
        if unit and wow.UnitExists(unit) then frame:Show() end
    end
end

local function ShowHide(show)
    -- A hidden frame may no longer be enumerated by its provider after a zone change.
    for frame in pairs(hidden) do
        if fsFrame:IsForbidden(frame) then
            hidden[frame] = nil
        elseif show or not wow.UnitIsUnit(fsFrame:GetFrameUnit(frame) or "none", "player") then
            Restore(frame)
        end
    end
    if show then return end
    local blizzard = fsProviders.Blizzard
    local party = fsFrame:GetFrames(blizzard, fsFrame.ContainerType.Party, false)
    local raid = fsFrame:GetFrames(blizzard, fsFrame.ContainerType.Raid, false)
    local all = fsEnumerable:From(party):Concat(raid):ToTable()
    for _, frame in ipairs(all) do
        local unit = fsFrame:GetFrameUnit(frame)
        if unit and not fsFrame:IsForbidden(frame) and wow.UnitIsUnit(unit, "player") and frame:IsShown() then
            hidden[frame] = true
            frame:Hide()
        end
    end
end

-- Blizzard re-shows frames via CompactUnitFrame_UpdateVisible (vehicle, pet, level,
-- encounter end, mind control); re-hide to keep the player hidden, deferring in combat.
local function OnUpdateVisible(frame)
    if addon.WoW.SortGroupActive() or not hidePlayerActive then
        return
    end

    -- never hide while edit mode is open: edit mode re-shows the player frame,
    -- which re-fires CompactUnitFrame_UpdateVisible, which would hide it again,
    -- producing an infinite show/hide loop that crashes the client.
    -- the normal run cycle re-hides the player once edit mode exits.
    if capabilities.HasEditMode() and wow.EditModeManagerFrame and wow.EditModeManagerFrame.editModeActive then
        return
    end

    if not frame then
        return
    end

    -- CompactUnitFrame_UpdateVisible is shared with nameplates, which can be
    -- forbidden frames (e.g. ForbiddenNamePlate). Calling widget methods like
    -- IsShown on a forbidden frame from insecure code errors with "bad self",
    -- so skip them - HidePlayer only cares about party/raid frames anyway.
    if fsFrame:IsForbidden(frame) then
        return
    end

    local name = frame.GetName and frame:GetName()
    if not name or not (name:match("^CompactRaid") or name:match("^CompactParty")) then return end
    if not frame.unit or not frame:IsShown() then
        return
    end

    if not wow.UnitIsUnit(frame.unit, "player") then
        return
    end

    if wow.InCombatLockdown() then
        pendingHide = true
        return
    end

    hidden[frame] = true
    frame:Hide()
end

local function OnCombatEnd()
    -- A premature/duplicated regen event must not mutate protected frames.
    if wow.InCombatLockdown() or addon.WoW.SortGroupActive() then return end
    if capabilities.HasEditMode() and wow.EditModeManagerFrame and wow.EditModeManagerFrame.editModeActive then return end
    if not pendingHide then
        return
    end

    pendingHide = false

    -- The profile/provider may have changed while combat blocked the runner.
    -- Re-evaluate the current mode before modifying any frame.
    M:Run()
end

local function EnsureHooks()
    if hooked then
        return
    end

    if type(CompactUnitFrame_UpdateVisible) == "function" then
        wow.hooksecurefunc("CompactUnitFrame_UpdateVisible", OnUpdateVisible)
        hooked = true
    end
end

function M:ProcessEvent(event)
    if event == events.PLAYER_REGEN_ENABLED then
        OnCombatEnd()
    end
end

function M:Run()
    if addon.WoW.SortGroupActive() then return end
    EnsureHooks()
    if wow.InCombatLockdown() then
        fsLog:Error("Cannot run hide player module during combat.")
        return
    end

    if capabilities.HasEditMode() and wow.EditModeManagerFrame and wow.EditModeManagerFrame.editModeActive then
        fsLog:Debug("Not hiding player while edit mode active.")
        return
    end

    local blizzard = fsProviders.Blizzard
    local enabled, mode, _, _ = fsCompare:FriendlySortMode()

    if not enabled or not blizzard:Enabled() then
        hidePlayerActive = false
        ShowHide(true)
        return
    end

    local show = mode ~= fsConfig.PlayerSortMode.Hidden
    hidePlayerActive = not show
    pendingHide = false
    ShowHide(show)
end

function M:Init()
    if addon.WoW.SortGroupActive() then return end
    EnsureHooks()
    fsLog:Debug("Initialised the hide player module.")
end
