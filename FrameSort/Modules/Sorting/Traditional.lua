---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local fsCompare = addon.Modules.Sorting.Comparer
local fsFrame = addon.WoW.Frame
local fsLog = addon.Logging.Log
---@class TraditionalSorter
local M = {}
addon.Modules.Sorting.Traditional = M
local owned = setmetatable({}, { __mode = "k" })

local function Setter(frame)
    if type(frame.SetFlowSortFunction) == "function" then return frame.SetFlowSortFunction end
    if frame == wow.CompactRaidFrameContainer then return wow.CompactRaidFrameContainer_SetFlowSortFunction end
end

local function Apply(frame, comparator)
    local setter = Setter(frame)
    if not setter then return false end
    local previous = owned[frame]
    if not previous or frame.flowSortFunc ~= previous.applied then
        previous = { original = frame.flowSortFunc }
    end
    setter(frame, comparator)
    previous.applied = comparator
    owned[frame] = previous
    return true
end

function M:Restore()
    if wow.InCombatLockdown() then return false end
    local changed = false
    for frame, saved in pairs(owned) do
        if not fsFrame:IsForbidden(frame) and frame.flowSortFunc == saved.applied then
            local setter = Setter(frame)
            if setter and type(saved.original) == "function" then
                setter(frame, saved.original)
                changed = true
            end
        end
        owned[frame] = nil
    end
    return changed
end

---Attempts to sort Blizzard party frames.
---@return boolean sorted true if sorted, otherwise false.
function M:TrySort()
    local friendlyEnabled, _, _, _ = fsCompare:FriendlySortMode()

    if wow.InCombatLockdown() then return false end
    if not friendlyEnabled then return M:Restore() end

    local start = wow.GetTimePreciseSec()
    local sorted = false
    local sortFunction = fsCompare:SortFunction()

    if sortFunction == nil then
        return false
    end

    for _, frame in pairs({wow.CompactRaidFrameContainer, wow.CompactPartyFrame}) do
        if not fsFrame:IsForbidden(frame) and frame:IsVisible() then
            sorted = Apply(frame, sortFunction) or sorted
        end
    end

    local stop = wow.GetTimePreciseSec()
    fsLog:Debug("Traditional sort took %fms, result: %s.", (stop - start) * 1000, sorted and "sorted" or "not sorted")

    return sorted
end
