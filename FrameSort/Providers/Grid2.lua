---@type string, Addon
local _, addon = ...
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsLuaEx = addon.Language.LuaEx
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local events = addon.WoW.Events
local M = {}
local hookedHeaders = setmetatable({}, { __mode = "k" })
local hookedOwners = setmetatable({}, { __mode = "k" })
local sortCallbacks = {}

fsProviders.Grid2 = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("Grid2 sort callback failed: %s", tostring(err)) end
    end
end

local function OnEvent(frame, event)
    if frame ~= Grid2LayoutHeader1 then return end
    if M:Enabled() then RequestSort(event) end
end

local function HookHeader(frame)
    if not frame or type(frame.HookScript) ~= "function" then return false, false end
    if hookedHeaders[frame] then return true, false end
    local ok, err = pcall(frame.HookScript, frame, "OnEvent", OnEvent)
    if not ok then
        fsLog:Error("Grid2 header hook failed: %s", tostring(err))
        return false, false
    end
    hookedHeaders[frame] = true
    return true, true
end

local function RefreshHeaders()
    local ready0, added0 = HookHeader(Grid2LayoutHeader1)
    return ready0, added0
end

function M:Name()
    return "Grid2"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("Grid2")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("Grid2:RegisterRequestSortCallback() - callback must be a function.")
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
    if event ~= events.GROUP_ROSTER_UPDATE and event ~= events.PLAYER_ROLES_ASSIGNED
        and event ~= events.PLAYER_SPECIALIZATION_CHANGED and event ~= events.UNIT_PET
        and event ~= events.PLAYER_ENTERING_WORLD then return end

    local ready, added = RefreshHeaders()
    -- A header created after initialization may have missed this event.
    if not ready or added or event == events.PLAYER_ENTERING_WORLD then RequestSort(event) end
end

function M:Containers()
    local containers = {}

    if not M:Enabled() then
        return containers
    end

    if Grid2LayoutHeader1 then
        ---@type FrameContainer
        local party = {
            Frame = Grid2LayoutHeader1,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.NameList,
            ShowUnit = function(_, unitId)
                local inInstance, instanceType = wowEx.IsInInstance()

                if not inInstance then
                    return true
                end

                if instanceType ~= "raid" then
                    -- ignore dungeons as the map/zone can change quite a lot inside and we'd end up hiding players
                    return true
                end

                local selectedLayout = fsLuaEx:SafeGet(Grid2, { "db", "profile", "raidSizeType" })
                local onlyShowUnitsInRaid = 3

                if selectedLayout ~= onlyShowUnitsInRaid then
                    return true
                end

                local mythicRaidDifficulty = 16
                local _, _, difficultyId = wow.GetInstanceInfo()

                if difficultyId ~= mythicRaidDifficulty then
                    return true
                end

                local unitIndex = tonumber(string.match(unitId, "^raid(%d+)$")) or (wow.UnitInRaid and wow.UnitInRaid(unitId))
                if type(unitIndex) ~= "number" then return false end
                local _, _, subgroup = wow.GetRaidRosterInfo(unitIndex)
                local include = type(subgroup) == "number" and subgroup >= 1 and subgroup <= 4

                return include
            end,
        }

        containers[#containers + 1] = party
    end

    return containers
end

function M:Init()
    if not M:Enabled() then return end
    RefreshHeaders()
    local owner = Grid2Layout
    if not owner or hookedOwners[owner] or type(owner.LoadLayout) ~= "function"
        or type(wow.hooksecurefunc) ~= "function" then return end
    local ok, err = pcall(wow.hooksecurefunc, owner, "LoadLayout", function()
        if Grid2Layout ~= owner or not M:Enabled() then return end
        local _, added = RefreshHeaders()
        if added then RequestSort("LoadLayout header changed") end
    end)
    if ok then hookedOwners[owner] = true
    else fsLog:Error("Grid2 lifecycle hook failed: %s", tostring(err)) end
end
