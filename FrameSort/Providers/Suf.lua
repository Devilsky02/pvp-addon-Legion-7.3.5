---@type string, Addon
local _, addon = ...
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local events = addon.WoW.Events
local M = {}
local sortCallbacks = {}
local hookedHeaders = setmetatable({}, { __mode = "k" })
local hookedOwners = setmetatable({}, { __mode = "k" })

fsProviders.Suf = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("Suf sort callback failed: %s", tostring(err)) end
    end
end

local function OnEvent(frame, event)
    if frame ~= SUFHeaderparty and frame ~= SUFHeaderarena then return end
    if M:Enabled() then RequestSort(event) end
end

local function HookHeader(frame)
    if not frame or type(frame.HookScript) ~= "function" then return false, false end
    if hookedHeaders[frame] then return true, false end
    local ok, err = pcall(frame.HookScript, frame, "OnEvent", OnEvent)
    if not ok then
        fsLog:Error("Suf header hook failed: %s", tostring(err))
        return false, false
    end
    hookedHeaders[frame] = true
    return true, true
end

local function RefreshHeaders()
    local ready0, added0 = HookHeader(SUFHeaderparty)
    local ready1, added1 = HookHeader(SUFHeaderarena)
    return ready0 or ready1, added0 or added1
end

function M:Name()
    return "Shadowed Unit Frames"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("ShadowedUnitFrames")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("SUF:RegisterRequestSortCallback() - callback must be a function.")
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
        and event ~= events.PLAYER_ENTERING_WORLD
        and event ~= events.ARENA_OPPONENT_UPDATE and event ~= events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then return end

    local ready, added = RefreshHeaders()
    if event == events.ARENA_OPPONENT_UPDATE or event == events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then
        ready = SUFHeaderarena and hookedHeaders[SUFHeaderarena]
    else
        -- An arena header cannot deliver party roster/role notifications.
        ready = SUFHeaderparty and hookedHeaders[SUFHeaderparty]
    end
    -- A header created after initialization may have missed this event.
    if not ready or added or event == events.PLAYER_ENTERING_WORLD then RequestSort(event) end
end

function M:Containers()
    local containers = {}

    if not M:Enabled() then
        return
    end

    if SUFHeaderparty then
        ---@type FrameContainer
        local party = {
            Frame = SUFHeaderparty,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.NameList,
        }

        containers[#containers + 1] = party
    end

    if SUFHeaderarena then
        ---@type FrameContainer
        local arena = {
            Frame = SUFHeaderarena,
            Type = fsFrame.ContainerType.EnemyArena,
            LayoutType = fsFrame.LayoutType.NameList,
        }

        containers[#containers + 1] = arena
    end

    return containers
end

function M:Init()
    if not M:Enabled() then return end
    RefreshHeaders()
    local owner = ShadowUF
    if not owner or hookedOwners[owner] or type(owner.OnInitialize) ~= "function"
        or type(wow.hooksecurefunc) ~= "function" then return end
    local ok, err = pcall(wow.hooksecurefunc, owner, "OnInitialize", function()
        if ShadowUF ~= owner or not M:Enabled() then return end
        local _, added = RefreshHeaders()
        if added then RequestSort("OnInitialize header changed") end
    end)
    if ok then hookedOwners[owner] = true
    else fsLog:Error("Suf lifecycle hook failed: %s", tostring(err)) end
end
