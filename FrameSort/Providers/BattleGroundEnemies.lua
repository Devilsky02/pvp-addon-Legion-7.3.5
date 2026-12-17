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
local hooks = {}
local sortCallbacks = {}

fsProviders.BattleGroundEnemies = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("BattleGroundEnemies sort callback failed: %s", tostring(err)) end
    end
end

local function OnUpdateArenaPlayers()
    local target = BattleGroundEnemies and BattleGroundEnemies.Enemies

    if not target or type(target.IsVisible) ~= "function" or not target:IsVisible() then
        return
    end

    RequestSort("UpdateArenaPlayers hook")
end

local function OnGroupRosterUpdate()
    local target = BattleGroundEnemies and BattleGroundEnemies.Allies

    if not target or type(target.IsVisible) ~= "function" or not target:IsVisible() then
        return
    end

    RequestSort("GROUP_ROSTER_UPDATE hook")
end

local function EnsureHook(method, callback)
    local owner = BattleGroundEnemies
    local old = hooks[method]
    if type(owner) ~= "table" or type(owner[method]) ~= "function"
        or type(wow.hooksecurefunc) ~= "function" then
        hooks[method] = nil
        return false, false
    end
    if old and old.owner == owner and old.method == owner[method] then return true, false end
    local state = { owner = owner }
    local ok, err = pcall(wow.hooksecurefunc, owner, method, function()
        if hooks[method] == state and BattleGroundEnemies == owner and owner[method] == state.method and M:Enabled() then
            callback()
        end
    end)
    if not ok then
        hooks[method] = nil
        fsLog:Error("BattleGroundEnemies %s hook failed: %s", method, tostring(err))
        return false, false
    end
    state.method = owner[method]
    hooks[method] = state
    return true, true
end

function M:Name()
    return "BattleGroundEnemies"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("BattleGroundEnemies")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("BattleGroundEnemies:RegisterRequestSortCallback() - callback must be a function.")
        return
    end

    for _, existing in ipairs(sortCallbacks) do
        if existing == callback then return end
    end
    sortCallbacks[#sortCallbacks + 1] = callback
end

function M:RegisterContainersChangedCallback() end

function M:Containers()
    local containers = {}

    if not M:Enabled() then
        return containers
    end

    if not BattleGroundEnemies then
        return containers
    end

    local arenaFrame = BattleGroundEnemies.Enemies
    local allyFrame = BattleGroundEnemies.Allies
    local charKey = wow.UnitName("player") .. " - " .. wow.GetRealmName()
    local profileKey = fsLuaEx:SafeGet(BattleGroundEnemiesDB, { "profileKeys", charKey })
    local profile = fsLuaEx:SafeGet(BattleGroundEnemiesDB, { "profiles", profileKey })

    if allyFrame then
        local configs = fsLuaEx:SafeGet(profile, { "Allies", "playerCountConfigs" })
        local arenaConfig = configs and configs[1]
        local verticalSpacing = arenaConfig and arenaConfig.BarVerticalSpacing

        containers[#containers + 1] = {
            Frame = allyFrame,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.Hard,
            AnchorPoint = "TOPLEFT",
            Spacing = function()
                return {
                    Horizontal = 0,
                    Vertical = verticalSpacing or 40,
                }
            end,
            EnableInBattlegrounds = false,
        }
    end

    if arenaFrame then
        local configs = fsLuaEx:SafeGet(profile, { "Enemies", "playerCountConfigs" })
        local arenaConfig = configs and configs[1]
        local verticalSpacing = arenaConfig and arenaConfig.BarVerticalSpacing

        containers[#containers + 1] = {
            Frame = arenaFrame,
            Type = fsFrame.ContainerType.EnemyArena,
            LayoutType = fsFrame.LayoutType.Hard,
            AnchorPoint = "TOPLEFT",
            Spacing = function()
                return {
                    Horizontal = 0,
                    Vertical = verticalSpacing or 40,
                }
            end,
            EnableInBattlegrounds = false,
        }
    end

    return containers
end

function M:ProcessEvent(event, ...)
    if not M:Enabled() then return end
    if event == events.PLAYER_ENTERING_WORLD then
        EnsureHook("UpdateArenaPlayers", OnUpdateArenaPlayers)
        EnsureHook("GROUP_ROSTER_UPDATE", OnGroupRosterUpdate)
        RequestSort(event)
    elseif event == events.GROUP_ROSTER_UPDATE then
        local ready, added = EnsureHook("GROUP_ROSTER_UPDATE", OnGroupRosterUpdate)
        if not ready or added then RequestSort(event) end
    elseif event == events.ARENA_OPPONENT_UPDATE or event == events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then
        local ready, added = EnsureHook("UpdateArenaPlayers", OnUpdateArenaPlayers)
        if not ready or added then RequestSort(event) end
    end
end

function M:Init()
    if not M:Enabled() then return end
    EnsureHook("UpdateArenaPlayers", OnUpdateArenaPlayers)
    EnsureHook("GROUP_ROSTER_UPDATE", OnGroupRosterUpdate)
end
