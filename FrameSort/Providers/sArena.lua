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
local function LayoutSettings(owner)
    local layout = fsLuaEx:SafeGet(owner, { "db", "profile", "currentLayout" }) or "BlizzArena"
    return fsLuaEx:SafeGet(owner, { "db", "profile", "layoutSettings", layout })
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

function M:ProcessEvent(event, name)
    if event == events.ADDON_LOADED and name ~= "sArena" then return end
    if not M:Enabled() then
        return
    end

    M:Init()
    if event == events.ARENA_OPPONENT_UPDATE then
        RequestSort(event)
    elseif event == events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then
        RequestSort(event)
    elseif event == events.ADDON_LOADED then
        RequestSort("sArena loaded")
    end
end

function M:Containers()
    if not M:Enabled() then
        return {}
    end

    local owner = sArena
    if sortedOwner and sortedOwner ~= owner then sortedOwner = nil end
    ---@type FrameContainer
    local arena = {
        Frame = owner,
        Type = fsFrame.ContainerType.EnemyArena,
        LayoutType = fsFrame.LayoutType.Hard,
        AnchorPoint = "CENTER",
        Spacing = function()
            local settings = LayoutSettings(owner)
            local gap = settings and tonumber(settings.spacing) or 20
            return { Horizontal = gap, Vertical = gap }
        end,
        -- This port uses four growth directions and a center anchor.
        GrowthDirection = function()
            local settings = LayoutSettings(owner)
            return settings and tonumber(settings.growthDirection) or 1
        end,
        PostSort = function()
            if sArena == owner then sortedOwner = owner end
        end,
        RestoreSort = function()
            if sArena ~= owner or sortedOwner ~= owner then return false end
            local settings = LayoutSettings(owner)
            if not settings or type(owner.UpdateFrameSettings) ~= "function" then return false end
            if wow.InCombatLockdown() then return false end
            if restoring == owner then return false end
            local previousRestoring = restoring
            restoring = owner
            local ok, result = pcall(owner.UpdateFrameSettings, owner, settings)
            restoring = previousRestoring
            if not ok then fsLog:Error("sArena layout restore failed: %s", tostring(result)); return false end
            -- Older sArena variants return nil on success. An explicit false
            -- means the native layout was deferred or rejected, not restored.
            if result == false then return false end
            if sortedOwner == owner then sortedOwner = nil end
            return sArena == owner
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
        if restoring == owner or sArena ~= owner or hooks[owner] ~= record or owner.UpdateFrameSettings ~= record.method then return end
        -- Secure post-hooks also run when the original method only queued
        -- settings during combat. Keep our ownership until layout is applied.
        if wow.InCombatLockdown and wow.InCombatLockdown() then
            RequestSort("sArena layout queued")
            return
        end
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
