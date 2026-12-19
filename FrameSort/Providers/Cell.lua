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
local sortCallbacks = {}
local previousPartyHeader, previousRaidHeader

fsProviders.Cell = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("Cell sort callback failed: %s", tostring(err)) end
    end
end

local function OnHook(frame, event)
    if frame ~= CellPartyFrameHeader and frame ~= CellRaidFrameHeader0 then return end
    if M:Enabled() then RequestSort(event) end
end

local function HookHeader(frame)
    if not frame or type(frame.HookScript) ~= "function" then return false, false end
    if hookedHeaders[frame] then return true, false end
    local ok, err = pcall(frame.HookScript, frame, "OnEvent", OnHook)
    if not ok then
        fsLog:Error("Cell header hook failed: %s", tostring(err))
        return false, false
    end
    hookedHeaders[frame] = true
    return true, true
end

local function RefreshHeaders()
    local party, raid = CellPartyFrameHeader, CellRaidFrameHeader0
    local changed = party ~= previousPartyHeader or raid ~= previousRaidHeader
    previousPartyHeader, previousRaidHeader = party, raid
    local partyReady, partyAdded = HookHeader(party)
    local raidReady, raidAdded = HookHeader(raid)
    -- An existing but unhookable header needs the normal event fallback,
    -- even when the other header was hooked successfully.
    local ready = (party or raid) and (not party or partyReady) and (not raid or raidReady)
    return ready, changed or partyAdded or raidAdded
end

function M:Name()
    return "Cell"
end

function M:Enabled()
    return wowEx.IsAddOnEnabled("Cell")
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("Cell:RegisterRequestSortCallback() - callback must be a function.")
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

    if CellPartyFrameHeader then
        ---@type FrameContainer
        local party = {
            Frame = CellPartyFrameHeader,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.NameList,
        }

        containers[#containers + 1] = party
    end

    if CellRaidFrameHeader0 then
        ---@type FrameContainer
        local raid = {
            Frame = CellRaidFrameHeader0,
            Type = fsFrame.ContainerType.Raid,
            LayoutType = fsFrame.LayoutType.NameList,
            ShowUnit = function(_, unitId)
                local selectedLayout = fsLuaEx:SafeGet(Cell, { "vars", "currentLayout" }) or "default"
                local groupSettings = fsLuaEx:SafeGet(CellDB, { "layouts", selectedLayout, "groupFilter" })
                local anyHidden = false

                if not groupSettings then
                    return true
                end

                -- check if any groups should be hidden
                for _, value in ipairs(groupSettings) do
                    anyHidden = anyHidden or not value

                    if anyHidden then
                        break
                    end
                end

                if not anyHidden then
                    return true
                end

                local unitGroup = nil
                for i = 1, wow.MAX_RAID_MEMBERS do
                    local name, _, subgroup, _ = wow.GetRaidRosterInfo(i)

                    if name == wow.GetUnitName(unitId, true) then
                        unitGroup = subgroup
                        break
                    end
                end

                if not unitGroup then
                    return true
                end

                return groupSettings[unitGroup]
            end,
        }

        containers[#containers + 1] = raid
    end

    return containers
end

function M:Init()
    if not M:Enabled() then return end
    RefreshHeaders()
end
