---@type string, Addon
local _, addon = ...
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsEnumerable = addon.Collections.Enumerable
local fsCompare = addon.Modules.Sorting.Comparer
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local events = addon.WoW.Events
local M = {}
local hookedOwner, hookedMethod, hookToken
local sortCallbacks = {}

fsProviders.GladiusEx = M
table.insert(fsProviders.All, M)

local function CalculateSpace(container)
    local frames = fsEnumerable
        :From(fsFrame:ExtractUnitFrames(container))
        :OrderBy(function(x, y)
            return fsCompare:CompareTopLeftFuzzy(x, y)
        end)
        :ToTable()

    if #frames <= 1 then
        return {
            Horizontal = 0,
            Vertical = 0,
        }
    end

    local first = frames[1]
    local second = frames[2]
    local bottom, top = first:GetBottom(), second:GetTop()
    local vertical = type(bottom) == "number" and type(top) == "number" and bottom - top or 0

    return {
        Horizontal = 0,
        Vertical = vertical,
    }
end

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("GladiusEx sort callback failed: %s", tostring(err)) end
    end
end

local function OnUpdateFrames()
    RequestSort("UpdateFrames hook")
end

local function CurrentOwner()
    return GladiusEx
end

local function EnsureHook()
    local owner = CurrentOwner()
    if type(owner) ~= "table" or type(owner.UpdateFrames) ~= "function"
        or type(wow.hooksecurefunc) ~= "function" then
        hookedOwner, hookedMethod, hookToken = nil, nil, nil
        return false, false
    end
    if hookedOwner == owner and hookedMethod == owner.UpdateFrames then return true, false end
    local token = {}
    local ok, err = pcall(wow.hooksecurefunc, owner, "UpdateFrames", function()
        if hookToken == token and CurrentOwner() == owner and owner.UpdateFrames == hookedMethod and M:Enabled() then
            OnUpdateFrames()
        end
    end)
    if not ok then
        hookedOwner, hookedMethod, hookToken = nil, nil, nil
        fsLog:Error("GladiusEx hook failed: %s", tostring(err))
        return false, false
    end
    hookedOwner, hookedMethod, hookToken = owner, owner.UpdateFrames, token
    return true, true
end

function M:Name()
    return "GladiusEx"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("GladiusEx")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("GladiusEx:RegisterRequestSortCallback() - callback must be a function.")
        return
    end

    for _, existing in ipairs(sortCallbacks) do
        if existing == callback then return end
    end
    sortCallbacks[#sortCallbacks + 1] = callback
end

function M:RegisterContainersChangedCallback() end

function M:ProcessEvent(event)
    if not M:Enabled() then return end
    if event ~= events.PLAYER_ENTERING_WORLD and event ~= events.ARENA_OPPONENT_UPDATE
        and event ~= events.ARENA_PREP_OPPONENT_SPECIALIZATIONS
        and event ~= events.GROUP_ROSTER_UPDATE
        and event ~= events.PLAYER_ROLES_ASSIGNED
        and event ~= events.PLAYER_SPECIALIZATION_CHANGED
        and event ~= events.UNIT_PET then return end
    local ready, added = EnsureHook()
    if not ready or added or event == events.PLAYER_ENTERING_WORLD then RequestSort(event) end
end

function M:Containers()
    local containers = {}

    if not M:Enabled() then
        return containers
    end

    if GladiusExPartyFrame then
        ---@type FrameContainer
        local party = {
            Frame = GladiusExPartyFrame,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.Soft,
            Spacing = function()
                return CalculateSpace(GladiusExPartyFrame)
            end,
        }

        containers[#containers + 1] = party
    end

    if GladiusExArenaFrame then
        ---@type FrameContainer
        local arena = {
            Frame = GladiusExArenaFrame,
            Type = fsFrame.ContainerType.EnemyArena,
            LayoutType = fsFrame.LayoutType.Soft,
            Spacing = function()
                return CalculateSpace(GladiusExArenaFrame)
            end,
        }

        containers[#containers + 1] = arena
    end

    return containers
end

function M:Init()
    if M:Enabled() then EnsureHook() end
end
