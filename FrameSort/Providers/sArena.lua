---@type string, Addon
local _, addon = ...
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsLuaEx = addon.Language.LuaEx
local fsLog = addon.Logging.Log
local events = addon.WoW.Events
local M = {}
local sortCallbacks = {}
local wow = addon.WoW.Api
local restoring, sortedOwner
local hooks = setmetatable({}, { __mode = "k" })
local function LayoutSettings()
    local layout = fsLuaEx:SafeGet(sArena, { "db", "profile", "currentLayout" }) or "BlizzArena"
    return fsLuaEx:SafeGet(sArena, { "db", "profile", "layoutSettings", layout })
end

fsProviders.sArena = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("sArena sort callback failed: %s", tostring(err)) end
    end
end

function M:Name()
    return "sArena"
end

function M:Enabled()
    -- there are a few of variants of sArena
    -- e.g. "sArena Updated" and "sArena_Updated2_by_sammers"
    -- so instead of checking for enabled state just check if the container exists
    return type(sArena) == "table"
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("sArena:RegisterRequestSortCallback() - callback must be a function.")
        return
    end

    for _, existing in ipairs(sortCallbacks) do
        if existing == callback then return end
    end
    sortCallbacks[#sortCallbacks + 1] = callback
end

function M:RegisterContainersChangedCallback() end

function M:ProcessEvent(event)
    if not M:Enabled() then
        return
    end

    M:Init()
    if event == events.ARENA_OPPONENT_UPDATE then
        RequestSort(event)
    elseif event == events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then
        RequestSort(event)
    end
end

function M:Containers()
    if not M:Enabled() then
        return {}
    end

    ---@type FrameContainer
    local arena = {
        Frame = sArena,
        Type = fsFrame.ContainerType.EnemyArena,
        LayoutType = fsFrame.LayoutType.Hard,
        AnchorPoint = "CENTER",
        Spacing = function()
            local settings = LayoutSettings()
            local gap = settings and tonumber(settings.spacing) or 20
            return { Horizontal = gap, Vertical = gap }
        end,
        -- This port uses four growth directions and a center anchor.
        GrowthDirection = function()
            local settings = LayoutSettings()
            return settings and tonumber(settings.growthDirection) or 1
        end,
        PostSort = function() sortedOwner = sArena end,
        RestoreSort = function()
            if sortedOwner ~= sArena then return false end
            local settings = LayoutSettings()
            if not settings or type(sArena.UpdateFrameSettings) ~= "function" then return false end
            if wow.InCombatLockdown() then return false end
            restoring = true
            local ok, err = pcall(sArena.UpdateFrameSettings, sArena, settings)
            restoring = false
            if not ok then fsLog:Error("sArena layout restore failed: %s", tostring(err)); return false end
            sortedOwner = nil
            return true
        end,
    }

    return {
        arena,
    }
end

function M:Init()
    if not M:Enabled() or type(sArena.UpdateFrameSettings) ~= "function" then return end
    if type(wow.hooksecurefunc) ~= "function" then return end
    local owner = sArena
    local previous = hooks[owner]
    if previous and previous.method == owner.UpdateFrameSettings then return end
    local record = {}
    local ok, err = pcall(wow.hooksecurefunc, owner, "UpdateFrameSettings", function()
        if restoring or sArena ~= owner or hooks[owner] ~= record or owner.UpdateFrameSettings ~= record.method then return end
        sortedOwner = nil
        RequestSort("sArena layout changed")
    end)
    if not ok then
        fsLog:Error("sArena layout hook failed: %s", tostring(err))
        return
    end
    record.method = owner.UpdateFrameSettings
    hooks[owner] = record
end
