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
local hookedOwner, hookedMethod, hookToken
local sortCallbacks = {}

fsProviders.Gladdy = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("Gladdy sort callback failed: %s", tostring(err)) end
    end
end

local function OnUpdateFrame()
    RequestSort("UpdateFrame hook")
end

local function CurrentOwner()
    return addon.WoW.ExternalLibrary("Gladdy")
end

local function EnsureHook()
    local owner = CurrentOwner()
    if type(owner) ~= "table" or type(owner.UpdateFrame) ~= "function"
        or type(wow.hooksecurefunc) ~= "function" then
        hookedOwner, hookedMethod, hookToken = nil, nil, nil
        return false, false
    end
    if hookedOwner == owner and hookedMethod == owner.UpdateFrame then return true, false end
    local token = {}
    local ok, err = pcall(wow.hooksecurefunc, owner, "UpdateFrame", function()
        if hookToken == token and CurrentOwner() == owner and owner.UpdateFrame == hookedMethod and M:Enabled() then
            OnUpdateFrame()
        end
    end)
    if not ok then
        hookedOwner, hookedMethod, hookToken = nil, nil, nil
        fsLog:Error("Gladdy hook failed: %s", tostring(err))
        return false, false
    end
    hookedOwner, hookedMethod, hookToken = owner, owner.UpdateFrame, token
    return true, true
end

function M:Name()
    return "Gladdy"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("Gladdy")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("Gladdy:RegisterRequestSortCallback() - callback must be a function.")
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

    local function getFrames()
        local inInstance, instanceType = wowEx.IsInInstance()
        local isArena = inInstance and instanceType == "arena"
        local frames = {}
        local count = isArena and wowEx.ArenaOpponentsCount() or 5
        for i = 1, math.min(5, math.max(0, tonumber(count) or 0)) do
            local frame = _G["GladdyButtonFrame"..i]
            if frame then frames[#frames+1] = frame end
        end
        return frames
    end

    local charKey = wow.UnitName("player") .. " - " .. wow.GetRealmName()
    local profileKey = fsLuaEx:SafeGet(GladdyXZ, { "profileKeys", charKey })
    local profile = fsLuaEx:SafeGet(GladdyXZ, { "profiles", profileKey })

    if GladdyFrame then
        ---@type FrameContainer
        local arena = {
            Frame = GladdyFrame,
            Type = fsFrame.ContainerType.EnemyArena,
            LayoutType = fsFrame.LayoutType.Hard,
            Frames = getFrames,
            Spacing = function()
                local margin = fsLuaEx:SafeGet(profile, { "bottomMargin" }) or 95
                local highlightBorderSize = fsLuaEx:SafeGet(profile, { "highlightInset" }) and 0 or (tonumber(fsLuaEx:SafeGet(profile, { "highlightBorderSize" })) or 0) * 2
                local powerBarHeight = fsLuaEx:SafeGet(profile, { "powerBarEnabled" }) and ((tonumber(fsLuaEx:SafeGet(profile, { "powerBarHeight" })) or 0) + 1) or 0

                return {
                    Horizontal = 0,
                    Vertical = margin + highlightBorderSize + powerBarHeight,
                }
            end,
        }

        containers[#containers + 1] = arena
    end

    return containers
end

function M:Init()
    if M:Enabled() then EnsureHook() end
end
