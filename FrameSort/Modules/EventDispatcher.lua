---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local events = addon.WoW.Events
local wowEx = addon.WoW.WowEx
local capabilities = addon.WoW.Capabilities
local fsSortedUnits = addon.Modules.Sorting.SortedUnits
local fsRunner = addon.Modules
local fsProviders = addon.Providers
local fsInspector = addon.Modules.Inspector
local fsAutoLeader = addon.Modules.AutoLeader
local fsHidePlayer = addon.Modules.HidePlayer
local fsScheduler = addon.Scheduling.Scheduler
local fsLog = addon.Logging.Log
local eventsFrame = nil

-- the reason for this class is so we can guarantee the order events are processed in
---@class EventDispatcher : IInitialise
local M = {}
addon.Modules.EventDispatcher = M

-- Events that can only move frames which exist in an arena. Every provider answers the opponent
-- events by asking for a sort, and battlegrounds fire them in bursts of one per opponent slot.
--
-- A pet is the same story when its owner is nobody the group frames show: blizzard's raid
-- container leaves the frames where they are, so there is nothing to re-sort.
local function OnlyMattersInArena(event, ...)
    if event == events.ARENA_OPPONENT_UPDATE or event == events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then
        return true
    end

    if event ~= events.UNIT_PET then
        return false
    end

    local owner = select(1, ...)

    -- an owner we can't read is treated as ours, so a sort is never skipped on a guess
    if type(owner) ~= "string" then
        return false
    end

    -- Copied from CompactRaidFrameContainerMixin:OnEvent in Blizzard_CompactRaidFrameContainer.lua:
    --     if unit == "player" or strsub(unit, 1, 4) == "raid" or strsub(unit, 1, 5) == "party" then
    -- Their prefixes, so we never skip a pet they act on. Asking whether the owner is friendly
    -- would be wrong: mind control makes a raid member hostile without moving their frame.
    return not (owner == "player" or string.sub(owner, 1, 4) == "raid" or string.sub(owner, 1, 5) == "party")
end

local function OnEvent(_, event, ...)
    -- Only sArena needs this late-load notification. Do not run the normal
    -- roster/inspection/sorting pipeline for every unrelated addon load.
    if event == events.ADDON_LOADED then
        if (...) == "sArena" then
            local provider = fsProviders.sArena
            if provider and type(provider.ProcessEvent) == "function" then
                local ok, err = pcall(provider.ProcessEvent, provider, event, ...)
                if not ok then fsLog:Error("sArena late-load event failed: %s", tostring(err)) end
            end
        end
        return
    end
    if fsLog:IsEnabled() then
        local args = { ... }

        local argc = select("#", ...)
        if argc > 0 then
            for i = 1, argc do
                args[i] = tostring(args[i])
            end

            local argsString = table.concat(args, ", ")
            fsLog:Debug("Event: %s %s.", event, argsString)
        else
            fsLog:Debug("Event: %s.", event)
        end
    end

    -- World-entry callbacks may read unit data synchronously. Clear the previous
    -- world's cache before running them; retain the established order otherwise.
    if event == events.PLAYER_ENTERING_WORLD then
        fsSortedUnits:ProcessEvent(event, ...)
        fsScheduler:ProcessEvent(event)
    else
        fsScheduler:ProcessEvent(event)
        fsSortedUnits:ProcessEvent(event, ...)
    end

    -- now pass to providers, unless they could only be interested in an arena we're not in
    if not OnlyMattersInArena(event, ...) or wowEx.IsInstanceArena() then
        local providers = fsProviders:EnabledNotSelfManaged()

        for _, provider in ipairs(providers) do
            if provider.ProcessEvent then
                local ok, err = pcall(provider.ProcessEvent, provider, event, ...)
                if not ok then
                    local named, name = pcall(function() return provider:Name() end)
                    fsLog:Error("Provider %s event %s failed: %s", named and type(name) == "string" and name or "<unnamed provider>", event, tostring(err))
                end
            end
        end
    end

    -- now the inspector
    if fsInspector:CanRun() then fsInspector:ProcessEvent(event, ...) end

    -- now the auto leader
    fsAutoLeader:ProcessEvent(event)

    -- now the hide player module
    fsHidePlayer:ProcessEvent(event)

    -- lastly pass to runner
    fsRunner:ProcessEvent(event, ...)
end

local function RegisterOptional(frame, event)
    local ok, err = pcall(frame.RegisterEvent, frame, event)
    if not ok then fsLog:ErrorOnce("Optional event %s unavailable: %s", tostring(event), tostring(err)) end
end

function M:Init()
    if eventsFrame then return end
    local frame = wow.CreateFrame("Frame")
    frame:SetScript("OnEvent", OnEvent)

    -- loading screen and late sArena dependency
    frame:RegisterEvent(events.PLAYER_ENTERING_WORLD)
    frame:RegisterEvent(events.ADDON_LOADED)

    -- friendly unit change events
    frame:RegisterEvent(events.GROUP_ROSTER_UPDATE)
    frame:RegisterEvent(events.PLAYER_ROLES_ASSIGNED)

    if capabilities.HasSpecializations() then
        RegisterOptional(frame, events.PLAYER_SPECIALIZATION_CHANGED)
    end

    -- arena unit change events
    frame:RegisterEvent(events.ARENA_OPPONENT_UPDATE)
    RegisterOptional(frame, events.START_TIMER)

    if capabilities.HasSpecializations() and capabilities.HasEnemySpecSupport() then
        RegisterOptional(frame, events.ARENA_PREP_OPPONENT_SPECIALIZATIONS)
    end

    -- friendly/enemy pet unit events
    frame:RegisterEvent(events.UNIT_PET)

    -- cvars changed
    frame:RegisterEvent(events.CVAR_UPDATE)

    -- combat events
    frame:RegisterEvent(events.PLAYER_REGEN_ENABLED)
    frame:RegisterEvent(events.PLAYER_REGEN_DISABLED)

    -- arena events
    if capabilities.HasPvPMatchState() then
        RegisterOptional(frame, events.PVP_MATCH_STATE_CHANGED)
    end

    -- inspection
    if fsInspector:CanRun() then
        RegisterOptional(frame, events.INSPECT_READY)
    end
    eventsFrame = frame
end
