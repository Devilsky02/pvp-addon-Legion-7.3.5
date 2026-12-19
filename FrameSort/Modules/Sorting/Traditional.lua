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
    if type(setter) ~= "function" then return false end
    local current = frame.flowSortFunc
    local previous = owned[frame]
    if not previous or current ~= previous.applied then
        owned[frame] = nil
        -- Do not acquire ownership before the native comparator is initialized.
        if type(current) ~= "function" then return false end
        previous = { original = current }
    end
    if current == comparator then return false end
    local ok, err = pcall(setter, frame, comparator)
    if frame.flowSortFunc == comparator then
        previous.applied = comparator
        owned[frame] = previous
    elseif frame.flowSortFunc ~= current then
        owned[frame] = nil
    end
    if not ok then fsLog:Error("Unable to apply traditional sorting: %s", tostring(err)) end
    return frame.flowSortFunc == comparator
end

function M:Restore()
    if wow.InCombatLockdown() then return false end
    local changed = false
    for frame, saved in pairs(owned) do
        if not fsFrame:IsForbidden(frame) then
            if frame.flowSortFunc ~= saved.applied then
                owned[frame] = nil
            else
                local setter = Setter(frame)
                if type(setter) == "function" then
                    local ok, err = pcall(setter, frame, saved.original)
                    if frame.flowSortFunc == saved.original then
                        owned[frame] = nil
                        changed = true
                    elseif frame.flowSortFunc ~= saved.applied then
                        owned[frame] = nil
                    end
                    if not ok then fsLog:Error("Unable to restore traditional sorting: %s", tostring(err)) end
                end
            end
        end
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

    local seen = {}
    for _, frame in pairs({wow.CompactRaidFrameContainer, wow.CompactPartyFrame}) do
        if frame and not seen[frame] and not fsFrame:IsForbidden(frame)
            and type(frame.IsVisible) == "function" and frame:IsVisible() then
            seen[frame] = true
            sorted = Apply(frame, sortFunction) or sorted
        end
    end

    local stop = wow.GetTimePreciseSec()
    fsLog:Debug("Traditional sort took %fms, result: %s.", (stop - start) * 1000, sorted and "sorted" or "not sorted")

    return sorted
end
