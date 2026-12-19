---@type string, Addon
local _, addon = ...
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsCompare = addon.Modules.Sorting.Comparer
local fsLuaEx = addon.Language.LuaEx
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local events = addon.WoW.Events
local M = {}
local hookedOwner, hookedMethod, hookToken
local sortCallbacks = {}

fsProviders.Gladius = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("Gladius sort callback failed: %s", tostring(err)) end
    end
end

local function OnUpdateUnit()
    RequestSort("UpdateUnit hook")
end

local function CurrentOwner()
    return Gladius
end

local function EnsureHook()
    local owner = CurrentOwner()
    if type(owner) ~= "table" or type(owner.UpdateUnit) ~= "function"
        or type(wow.hooksecurefunc) ~= "function" then
        hookedOwner, hookedMethod, hookToken = nil, nil, nil
        return false, false
    end
    if hookedOwner == owner and hookedMethod == owner.UpdateUnit then return true, false end
    local token = {}
    local ok, err = pcall(wow.hooksecurefunc, owner, "UpdateUnit", function()
        if hookToken == token and CurrentOwner() == owner and owner.UpdateUnit == hookedMethod and M:Enabled() then
            OnUpdateUnit()
        end
    end)
    if not ok then
        hookedOwner, hookedMethod, hookToken = nil, nil, nil
        fsLog:Error("Gladius hook failed: %s", tostring(err))
        return false, false
    end
    hookedOwner, hookedMethod, hookToken = owner, owner.UpdateUnit, token
    return true, true
end

function M:Name()
    return "Gladius"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("Gladius")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("Gladius:RegisterRequestSortCallback() - callback must be a function.")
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
        and event ~= events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then return end
    local ready, added = EnsureHook()
    if not ready or added or event == events.PLAYER_ENTERING_WORLD then RequestSort(event) end
end

function M:Containers()
    local containers = {}

    if not M:Enabled() then
        return containers
    end

    if not Gladius then
        return containers
    end

    local function getFrames()
        -- in test mode, get the number of frames shown
        local isTest = fsLuaEx:SafeGet(Gladius, { "test" })
        local testCount = fsLuaEx:SafeGet(Gladius, { "testCount" })
        local count = isTest and testCount or wowEx.ArenaOpponentsCount()

        local frames = {}
        for i = 1, math.min(5, math.max(0, tonumber(count) or 0)) do
            local frame = _G["GladiusButtonFramearena"..i]
            if frame then frames[#frames+1] = frame end
        end
        return frames
    end

    local charKey = wow.UnitName("player") .. " - " .. wow.GetRealmName()
    local profileKey = fsLuaEx:SafeGet(Gladius2DB, { "profileKeys", charKey })
    local profile = fsLuaEx:SafeGet(Gladius2DB, { "profiles", profileKey })

    ---@type FrameContainer
    local arena = {
        Frame = wow.UIParent,
        Type = fsFrame.ContainerType.EnemyArena,
        LayoutType = fsFrame.LayoutType.Hard,
        AnchorPoint = "BOTTOMLEFT",
        VisibleOnly = false,
        Frames = getFrames,
        FramesOffset = function()
            local arena1 = fsLuaEx:SafeGet(Gladius, { "buttons", "arena1" })

            -- refer to Gladius.lua:581
            local scale = arena1 and arena1:GetEffectiveScale() or 1
            if type(scale) ~= "number" or scale <= 0 or scale ~= scale then scale = 1 end
            local x = (fsLuaEx:SafeGet(Gladius, { "db", "x", "arena1" }) or 0) / scale
            local y = (fsLuaEx:SafeGet(Gladius, { "db", "y", "arena1" }) or 0) / scale

            y = y - (arena1 and arena1:GetHeight() or 0)

            return { X = x, Y = y }
        end,
        Spacing = function()
            return {
                Horizontal = 0,
                Vertical = fsLuaEx:SafeGet(profile, { "bottomMargin" }) or 20,
            }
        end,
        PostSort = function(_, layout)
            if not layout or not GladiusButtonBackground then
                return
            end

            local frames = getFrames()

            if #frames == 0 then
                return
            end

            table.sort(frames, function(x, y)
                return fsCompare:CompareTopLeftFuzzy(x, y)
            end)

            local topFrame = frames[1]
            local left, _ = topFrame:GetHitRectInsets()

            -- refer to Gladius.lua:632
            local padding = fsLuaEx:SafeGet(Gladius, { "db", "backgroundPadding" }) or 0
            layout:ApplyDecorationAnchors(GladiusButtonBackground, {
                TOPLEFT = {"TOPLEFT", topFrame, "TOPLEFT", -padding + left, padding},
            })
        end,
    }

    containers[#containers + 1] = arena

    return containers
end

function M:Init()
    if M:Enabled() then EnsureHook() end
end
