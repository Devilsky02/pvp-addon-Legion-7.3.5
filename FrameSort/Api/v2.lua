---@type string, Addon
local _, addon = ...
local fsEnumerable = addon.Collections.Enumerable
local fsCompare = addon.Modules.Sorting.Comparer
local fsSort = addon.Modules.Sorting
local fsRun = addon.Modules
local fsConfig = addon.Configuration
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsSortedUnits = addon.Modules.Sorting.SortedUnits
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api

---@class ApiV2
local M = {
    Sorting = {},
    Options = {},
}
addon.Api.v2 = M

---@type PlayerSortMode[]
local playerSortModes = {
    "Top",
    "Middle",
    "Bottom",
    "Hidden",
    "None",
}
---@type GroupSortMode[]
local groupSortModes = {
    "Role",
    "Group",
    "Alphabetical",
}

local function VisualOrder(framesOrFunction)
    return fsEnumerable
        :From(framesOrFunction)
        :Where(function(x)
            return x:IsVisible()
        end)
        :OrderBy(function(x, y)
            return fsCompare:CompareTopLeftFuzzy(x, y)
        end)
        :ToTable()
end

---@param mode PlayerSortMode
local function ValidatePlayerSortMode(mode)
    if not fsEnumerable:From(playerSortModes):Any(function(x)
        return x == mode
    end) then
        error("Invalid player sort mode: " .. tostring(mode))
    end
end

---@param mode GroupSortMode
local function ValidateGroupSortMode(mode)
    if not fsEnumerable:From(groupSortModes):Any(function(x)
        return x == mode
    end) then
        error("Invalid group sort mode: " .. tostring(mode))
    end
end

---@param area Area
local function AreaOptions(area)
    local sorting = addon.DB.Options.Sorting

    if area == "Arena - 2v2" then
        return sorting.Arena.Twos
    elseif area == "Arena - 3v3" then
        return sorting.Arena.Default
    elseif area == "Arena - 5v5" then
        return sorting.Arena.Default
    elseif area == "Arena - Default" then
        return sorting.Arena.Default
    elseif area == "EnemyArena" then
        return sorting.EnemyArena
    elseif area == "Dungeon" then
        return sorting.Dungeon
    elseif area == "Raid" then
        return sorting.Raid
    elseif area == "World" then
        return sorting.World
    end

    error("Invalid sorting area: " .. tostring(area))
end

local function SpacingAreaOptions(area)
    local spacing = addon.DB.Options.Spacing

    if area == "EnemyArena" then
        return spacing.EnemyArena
    elseif area == "Party" then
        return spacing.Party
    elseif area == "Raid" then
        return spacing.Raid
    end

    error("Invalid spacing area: " .. tostring(area))
end

---@param containerType number
local function GetFrames(containerType)
    local frames = {}

    for _, provider in ipairs(fsProviders:EnabledNotSelfManaged()) do
        local ok, name, ordered = pcall(function()
            local providerName = provider:Name()
            if type(providerName) ~= "string" or providerName == "" then return nil end
            return providerName, VisualOrder(fsFrame:GetFrames(provider, containerType))
        end)
        if ok and name then
            -- Keep the first provider for a duplicate public key.
            if frames[name] == nil then frames[name] = ordered end
        elseif not ok then
            fsLog:Error("Frame provider API enumeration failed: %s", tostring(name))
        end
    end

    return frames
end

---Register a callback to invoke after sorting has been performed.
---@param callback function
function M.Sorting:RegisterPostSortCallback(callback)
    if type(callback) ~= "function" then
        error("Callback must be a function.")
        return
    end

    return fsSort:RegisterPostSortCallback(callback)
end

---Returns a collection of party frames ordered by their visual representation.
function M.Sorting:GetPartyFrames()
    return GetFrames(fsFrame.ContainerType.Party)
end

---Returns a collection of raid frames ordered by their visual representation.
function M.Sorting:GetRaidFrames()
    return GetFrames(fsFrame.ContainerType.Raid)
end

---Returns a collection of enemy arena frames ordered by their visual representation.
function M.Sorting:GetArenaFrames()
    return GetFrames(fsFrame.ContainerType.EnemyArena)
end

---Returns party frames if there are any, otherwise raid frames.
function M.Sorting:GetFrames()
    local party = GetFrames(fsFrame.ContainerType.Party)

    for _, frames in pairs(party) do
        if #frames > 0 then
            return party
        end
    end

    return GetFrames(fsFrame.ContainerType.Raid)
end

---Returns a sorted array of friendly unit tokens.
function M.Sorting:GetFriendlyUnits()
    return wow.CopyTable(fsSortedUnits:FriendlyUnits())
end

---Returns a sorted array of enemy unit tokens.
function M.Sorting:GetEnemyUnits()
    return wow.CopyTable(fsSortedUnits:ArenaUnits())
end

---Gets the player sort mode.
---@param area Area
function M.Options:GetPlayerSortMode(area)
    local options = AreaOptions(area)
    return options.PlayerSortMode
end

---Sets the player sort mode.
---@param area Area
---@param mode PlayerSortMode
function M.Options:SetPlayerSortMode(area, mode)
    ValidatePlayerSortMode(mode)

    local options = AreaOptions(area)
    if area == "EnemyArena" then error("EnemyArena has no player sort mode.") end
    options.PlayerSortMode = mode

    fsConfig:NotifyChanged()
    fsRun:Run()
end

---Sets the group sort mode.
---@param area Area
---@param mode GroupSortMode
function M.Options:SetGroupSortMode(area, mode)
    ValidateGroupSortMode(mode)

    local options = AreaOptions(area)
    options.GroupSortMode = mode

    fsConfig:NotifyChanged()
    fsRun:Run()
end

---Gets the group sort mode.
---@param area Area
function M.Options:GetGroupSortMode(area)
    local options = AreaOptions(area)
    return options.GroupSortMode
end

---Gets the Enabled flag.
---@param area Area
function M.Options:GetEnabled(area)
    local options = AreaOptions(area)
    return options.Enabled
end

---Enables/disables sorting.
---@param area Area
---@param enabled boolean
function M.Options:SetEnabled(area, enabled)
    if type(enabled) ~= "boolean" then error("enabled must be boolean.") end
    local options = AreaOptions(area)
    options.Enabled = enabled

    fsConfig:NotifyChanged()

    fsRun:Run()
end

---Enables/disables reverse sorting.
---@param area Area
function M.Options:GetReverse(area)
    local options = AreaOptions(area)
    return options.Reverse
end

---Enables/disables reverse sorting.
---@param area Area
---@param reverse boolean
function M.Options:SetReverse(area, reverse)
    if type(reverse) ~= "boolean" then error("reverse must be boolean.") end
    local options = AreaOptions(area)
    options.Reverse = reverse

    fsConfig:NotifyChanged()
    fsRun:Run()
end

---Gets the current spacing values.
---@param area SpacingArea
function M.Options:GetSpacing(area)
    local options = SpacingAreaOptions(area)
    return { Horizontal = options.Horizontal, Vertical = options.Vertical }
end

---Adds/removes spacing.
---@param area SpacingArea
---@param horizontal number
---@param vertical number
function M.Options:SetSpacing(area, horizontal, vertical)
    if type(horizontal) ~= "number" or horizontal ~= horizontal or math.abs(horizontal) == math.huge
        or type(vertical) ~= "number" or vertical ~= vertical or math.abs(vertical) == math.huge then
        error("Spacing must be finite numbers.")
    end
    local options = SpacingAreaOptions(area)
    options.Horizontal = horizontal
    options.Vertical = vertical

    fsConfig:NotifyChanged()
    fsRun:Run()
end
