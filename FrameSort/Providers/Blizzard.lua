---@type string, Addon
local _, addon = ...
local fsFrame = addon.WoW.Frame
local fsProviders = addon.Providers
local fsScheduler = addon.Scheduling.Scheduler
local fsMath = addon.Numerics.Math
local fsLog = addon.Logging.Log
local fsConfig = addon.Configuration
local fsCompare = addon.Modules.Sorting.Comparer
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local events = addon.WoW.Events
local capabilities = addon.WoW.Capabilities
---@class BlizzardFrameProvider: FrameProvider, IProcessEvents
local M = {}
local layoutEventFrame = nil
local timerGeneration = 0
local pendingCvarSort
local sortCallbacks = {}
local containersChangedCallbacks = {}
local cvarsToUpdateContainer = {
    "HorizontalGroups",
    "KeepGroupsTogether",
    -- classic when changing between raid profiles
    "activeCUFProfile",
}
local cvarsPatternsToRunSort = {
    "raidOptionDisplay.*",
    "pvpOptionDisplay.*",
    "raidFrames.*",
    "pvpFrames.*",
    "activeCUFProfile",
}

fsProviders.Blizzard = M
table.insert(fsProviders.All, M)

local function RequestSort(reason)
    for _, callback in ipairs(sortCallbacks) do
        local ok, err = pcall(callback, M, reason)
        if not ok then fsLog:Error("Blizzard sort callback failed: %s", tostring(err)) end
    end
end

local function RequestUpdateContainers()
    for _, callback in ipairs(containersChangedCallbacks) do
        local ok, err = pcall(callback, M)
        if not ok then fsLog:Error("Blizzard containers callback failed: %s", tostring(err)) end
    end
end

local function OnLayoutsApplied()
    -- user or system changed their layout
    RequestUpdateContainers()
end

local function OnEditModeExited()
    RequestUpdateContainers()
    RequestSort("Edit mode exited")
end

local function OnRaidGroupLoaded()
    -- refresh group frame offsets once a group has been loaded
    RequestUpdateContainers()
end

local function OnRaidContainerSizeChanged()
    RequestUpdateContainers()

    if (addon.ActiveSortingMethod or addon.DB.Options.Sorting.Method) == fsConfig.SortingMethod.Secure then
        RequestSort("CompactRaidFrameContainer_OnSizeChanged hook")
    end
end

local function OnRaidLayoutFrames()
    if (addon.ActiveSortingMethod or addon.DB.Options.Sorting.Method) == fsConfig.SortingMethod.Secure then
        -- only fire if we are using secure mode, otherwise we can end up in an infinite loop
        -- i.e. in traditional: layout frames -> request sort -> setflowfunc -> layout frames -> repeat
        RequestSort("CompactRaidFrameContainer_LayoutFrames hook")
    end
end

local function OnPvpStateChanged()
    RequestSort("PvP match state changed")
end

local function OnCvarUpdate(name)
    if not name then
        fsLog:Error("OnCvarUpdate was called with a nil name.")
        return
    end

    name = tostring(name):lower()
    for _, cvar in ipairs(cvarsToUpdateContainer) do
        if name == cvar:lower() then
            RequestUpdateContainers()
            break
        end
    end

    for _, pattern in ipairs(cvarsPatternsToRunSort) do
        if string.match(name, pattern:lower()) then
            -- Wait for the client to apply settings, but schedule only one
            -- notification for a burst of CVar changes in the same frame.
            if not pendingCvarSort then
                local token = {}
                pendingCvarSort = token
                fsScheduler:RunNextFrame(function()
                    if pendingCvarSort ~= token then return end
                    pendingCvarSort = nil
                    RequestSort(string.format("CVar %s changed", name))
                end)
            end
            break
        end
    end
end


local function OnTimer(timerType, timeSeconds)
    if timerType ~= (TIMER_TYPE_PVP or 1) or not wowEx.IsInstanceArena()
        or type(timeSeconds) ~= "number" or timeSeconds < 0 or timeSeconds ~= timeSeconds or timeSeconds == math.huge then return end
    timerGeneration = timerGeneration + 1
    local generation = timerGeneration
    fsScheduler:RunAfter(timeSeconds, function()
        if generation == timerGeneration and wowEx.IsInstanceArena() then RequestSort("Timer trigger") end
    end)
end

local function GetOffset(container)
    if container and container.title and type(container.title) == "table" and type(container.title.GetHeight) == "function" then
        return {
            X = 0,
            Y = -container.title:GetHeight(),
        }
    end

    return nil
end

function M:Name()
    return "Blizzard"
end

function M:Enabled()
    local frames = {
        wow.CompactPartyFrame,
        wow.CompactRaidFrameContainer,
        wow.CompactArenaFrame,
        wow.PartyFrame,
        _G.PartyMemberFrame1, _G.PartyMemberFrame2, _G.PartyMemberFrame3, _G.PartyMemberFrame4,
        _G.ArenaEnemyFrame1, _G.ArenaEnemyFrame2, _G.ArenaEnemyFrame3,
    }

    -- for some bizarre reason, when running in combination sArena + ElvUI + FrameSort
    -- either IsVisible or IsEventRegistered here returns a secret boolean and thus crashes with an error as you can't perform logic on secret values
    -- this shouldn't happen, as these methods should't return secret values
    -- the last theory was some sort of taint issue originating from sArena which moves and re-parents Blizzard's DR frames
    -- and I guess some sort of Blizzardism happens and we get taint and a secret boolean
    -- so to workaround this wrap the whole thing in a pcall
    -- note that it is possible to run ElvUI and still have Blizzard frames enabled
    for _, frame in pairs(frames) do
        -- An incompatible or forbidden frame must not mask other valid frames.
        local ok, result = pcall(function()
            return (type(frame.IsVisible) == "function" and frame:IsVisible())
                or (type(frame.IsEventRegistered) == "function" and frame:IsEventRegistered("GROUP_ROSTER_UPDATE"))
        end)
        if ok and result then return true end
    end
    return false
end

function M:RegisterRequestSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("Blizzard:RegisterRequestSortCallback() - callback must be a function.")
        return
    end

    for _, existing in ipairs(sortCallbacks) do
        if existing == callback then return end
    end
    sortCallbacks[#sortCallbacks + 1] = callback
end

function M:RegisterContainersChangedCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Bug("Blizzard:RegisterContainersChangedCallback() - callback must be a function.")
        return
    end

    for _, existing in ipairs(containersChangedCallbacks) do
        if existing == callback then return end
    end
    containersChangedCallbacks[#containersChangedCallbacks + 1] = callback
end

function M:Containers()
    local containers = {}

    if not M:Enabled() then
        return containers
    end

    -- Legion can have a CompactPartyFrame nested in the raid container.
    local compactParty = wow.CompactPartyFrame and wow.CompactPartyFrame ~= wow.CompactRaidFrameContainer
        and #fsFrame:ExtractUnitFrames(wow.CompactPartyFrame, true, true) > 0
    if compactParty then
        ---@type FrameContainer
        local party = {
            Frame = wow.CompactPartyFrame,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.Hard,
            VisibleOnly = true,
            SupportsSpacing = true,
            InCombatSortingRequired = false,
            IsGrouped = function()
                return false
            end,
            IsHorizontalLayout = function()
                if capabilities.HasEditMode() then
                    return wow.EditModeManagerFrame:GetSettingValueBool(
                        wow.Enum.EditModeSystem.UnitFrame,
                        wow.Enum.EditModeUnitFrameSystemIndices.Party,
                        wow.Enum.EditModeUnitFrameSetting.UseHorizontalGroups
                    )
                end

                return wow.CompactRaidFrameManager_GetSetting ~= nil and wowEx.BooleanSetting(wow.CompactRaidFrameManager_GetSetting("HorizontalGroups"))
            end,
            FramesOffset = function()
                return GetOffset(wow.CompactPartyFrame)
            end,
            PostSort = function(_, layout)
                if not layout then return end
                -- CompactPartyFrameBorderFrame is anchored to the original first/last party frame positions,
                -- so once we sort the frames around the border ends up misaligned
                local border = CompactPartyFrameBorderFrame
                if not border or not border.SetPoint then
                    return
                end

                if not border:IsVisible() then
                    return
                end

                -- unsure if re-anchoring the border is safe during combat lockdown, so skip to be safe
                if wow.InCombatLockdown() then
                    return
                end

                local frames = fsFrame:ExtractUnitFrames(wow.CompactPartyFrame, true, true)
                if #frames == 0 then
                    return
                end

                table.sort(frames, function(x, y)
                    return fsCompare:CompareTopLeftFuzzy(x, y)
                end)

                layout:ApplyDecorationAnchors(border, {
                    TOPLEFT = {"TOPLEFT", frames[1], "TOPLEFT", -2, 2},
                    BOTTOMRIGHT = {"BOTTOMRIGHT", frames[#frames], "BOTTOMRIGHT", 2, -3},
                })
            end,
        }

        containers[#containers + 1] = party
    end

    if wow.CompactRaidFrameContainer and (wow.IsInRaid() or not compactParty) then
        ---@type FrameContainer
        local raid = {
            Frame = wow.CompactRaidFrameContainer,
            Type = wow.IsInRaid() and fsFrame.ContainerType.Raid or fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.Hard,
            VisibleOnly = true,
            SupportsSpacing = true,
            InCombatSortingRequired = false,
            IsGrouped = function()
                if capabilities.HasEditMode() then
                    local raidGroupDisplayType = wow.EditModeManagerFrame:GetSettingValue(
                        wow.Enum.EditModeSystem.UnitFrame,
                        wow.Enum.EditModeUnitFrameSystemIndices.Raid,
                        wow.Enum.EditModeUnitFrameSetting.RaidGroupDisplayType
                    )
                    return raidGroupDisplayType == wow.Enum.RaidGroupDisplayType.SeparateGroupsVertical or raidGroupDisplayType == wow.Enum.RaidGroupDisplayType.SeparateGroupsHorizontal
                end

                return wow.CompactRaidFrameManager_GetSetting ~= nil and wowEx.BooleanSetting(wow.CompactRaidFrameManager_GetSetting("KeepGroupsTogether"))
            end,
            IsHorizontalLayout = function()
                if capabilities.HasEditMode() then
                    local displayType = wow.EditModeManagerFrame:GetSettingValue(
                        wow.Enum.EditModeSystem.UnitFrame,
                        wow.Enum.EditModeUnitFrameSystemIndices.Raid,
                        wow.Enum.EditModeUnitFrameSetting.RaidGroupDisplayType
                    )
                    return displayType == wow.Enum.RaidGroupDisplayType.SeparateGroupsHorizontal or displayType == wow.Enum.RaidGroupDisplayType.CombineGroupsHorizontal
                end

                return wow.CompactRaidFrameManager_GetSetting ~= nil and wowEx.BooleanSetting(wow.CompactRaidFrameManager_GetSetting("HorizontalGroups"))
            end,
            FramesOffset = function()
                return GetOffset(wow.CompactRaidFrameContainer)
            end,
            GroupFramesOffset = function()
                local groups = fsFrame:ExtractGroups(wow.CompactRaidFrameContainer)

                if #groups == 0 then
                    return nil
                end

                return GetOffset(groups[1])
            end,
        }

        raid.FramesPerLine = function()
            if wow.CompactRaidFrameContainer.flowMaxPerLine then
                return wow.CompactRaidFrameContainer.flowMaxPerLine
            end

            local horizontal = raid:IsHorizontalLayout()
            local frame = wow.CompactRaidFrameContainer
            local lineSize = horizontal and frame:GetWidth() or frame:GetHeight()

            local frameSize = nil
            local o = DefaultCompactUnitFrameSetupOptions
            local f1 = CompactRaidFrame1

            if o then
                -- classic and sod
                frameSize = horizontal and o.width or o.height
            elseif f1 then
                frameSize = tonumber(horizontal and f1:GetWidth() or f1:GetHeight())
            end

            if type(lineSize) == "number" and type(frameSize) == "number" and frameSize > 0 then
                -- round to nearest
                local framesPerLine = fsMath:Round(lineSize / frameSize)
                -- be at least 1
                framesPerLine = math.max(framesPerLine, 1)
                return framesPerLine
            end

            -- default to 5 if we for some reason we can't calculate it
            return 5
        end

        containers[#containers + 1] = raid
    end

    if wow.CompactArenaFrame then
        ---@type FrameContainer
        local arena = {
            Frame = wow.CompactArenaFrame,
            Frames = function()
                local count = wowEx.ArenaOpponentsCount()
                local frames = {}

                for i = 1, count do
                    local frame = _G["CompactArenaFrameMember" .. i]
                    frames[#frames + 1] = frame
                end

                for i = 1, count do
                    local frame = _G["CompactArenaFramePet" .. i]
                    frames[#frames + 1] = frame
                end

                return frames
            end,
            Type = fsFrame.ContainerType.EnemyArena,
            LayoutType = fsFrame.LayoutType.Hard,
            -- in the prep room, and for invisible units, they hide behind a "prep" frame
            -- so the arena frame becomes invisible and the prep frame overlays and anchors to the arena frame
            -- in this case we still want to sort the arena frames which has the benefit of sorting the prep frames too
            VisibleOnly = false,
            SupportsSpacing = true,
            InCombatSortingRequired = false,
            AnchorPoint = "TOPRIGHT",
            SubscribeToVisibility = true,
            FramesOffset = function()
                -- not sure when, but it seems GetWidth() and GetHeight() are sometimes returning secret values
                local ccRemoverWidth = CompactArenaFrameMember1 and CompactArenaFrameMember1.CcRemoverFrame and CompactArenaFrameMember1.CcRemoverFrame:GetWidth()
                local titleHeight = CompactArenaFrameTitle and CompactArenaFrameTitle:GetHeight()

                if not ccRemoverWidth or wow.issecretvalue(ccRemoverWidth) then
                    ccRemoverWidth = 27
                end

                if not titleHeight or wow.issecretvalue(titleHeight) then
                    titleHeight = 14
                end

                return {
                    -- add 2 for some spacing
                    X = -(ccRemoverWidth + 2),
                    Y = -titleHeight,
                }
            end,
            PostSort = function(_, layout)
                if not layout then return end
                -- this is anchored to CompactArenaFrameMember1 by default which can move around
                -- so just hide the title
                if not CompactArenaFrameTitle or not CompactArenaFrameTitle.Hide then
                    return
                end

                layout:HideDecoration(CompactArenaFrameTitle)
            end,
        }

        containers[#containers + 1] = arena
    end

    if wow.PartyFrame then
        ---@type FrameContainer
        local classicParty = {
            Frame = wow.PartyFrame,
            Type = fsFrame.ContainerType.Party,
            LayoutType = fsFrame.LayoutType.Hard,
            VisibleOnly = true,
            SupportsSpacing = true,
            InCombatSortingRequired = false,
            IsGrouped = function()
                return false
            end,
        }

        containers[#containers + 1] = classicParty
    end

    if not wow.CompactArenaFrame and _G.ArenaEnemyFrame1 and wowEx.IsInstanceArena() then
        local frames = {}
        for i=1,5 do
            local frame = _G["ArenaEnemyFrame" .. i]
            if frame and frame:IsVisible() then frames[#frames+1] = frame end
        end
        if #frames > 0 then
            containers[#containers+1] = { Frame = frames[1]:GetParent() or wow.UIParent,
                Frames = function() return frames end, Type = fsFrame.ContainerType.EnemyArena,
                LayoutType = fsFrame.LayoutType.Soft, VisibleOnly = true, SupportsSpacing = true }
        end
    end
    if not wow.PartyFrame and not compactParty and not (wow.CompactRaidFrameContainer and wow.CompactRaidFrameContainer:IsVisible()) and _G.PartyMemberFrame1 and not wow.IsInRaid() then
        local frames = {}
        for i = 1, 4 do
            local frame = _G["PartyMemberFrame" .. i]
            if frame and frame:IsVisible() then frames[#frames+1] = frame end
        end
        if #frames > 0 then
            containers[#containers+1] = {
                Frame = frames[1]:GetParent() or wow.UIParent,
                Frames = function() return frames end,
                Type = fsFrame.ContainerType.Party,
                LayoutType = fsFrame.LayoutType.Soft,
                VisibleOnly = true,
                SupportsSpacing = true,
            }
        end
    end
    return containers
end

function M:ProcessEvent(event, ...)
    if event == events.PLAYER_ENTERING_WORLD then
        timerGeneration = timerGeneration + 1
        pendingCvarSort = nil
    elseif event == events.GROUP_ROSTER_UPDATE then
        RequestSort(event)
    elseif event == events.PLAYER_ROLES_ASSIGNED then
        RequestSort(event)
    elseif event == events.PLAYER_SPECIALIZATION_CHANGED then
        RequestSort(event)
    elseif event == events.UNIT_PET then
        RequestSort(event)
    elseif event == events.ARENA_OPPONENT_UPDATE then
        RequestSort(event)
    elseif event == events.ARENA_PREP_OPPONENT_SPECIALIZATIONS then
        RequestSort(event)
    elseif event == events.CVAR_UPDATE then
        local name = select(1, ...)
        OnCvarUpdate(name)
    elseif event == events.START_TIMER then
        local timerType, seconds = select(1, ...)
        OnTimer(timerType, seconds)
    elseif event == events.PVP_MATCH_STATE_CHANGED then
        -- CompactArenaFrame listens and refreshes it's members on this event
        OnPvpStateChanged()
    elseif event == events.PLAYER_REGEN_ENABLED then
        RequestSort(event)
    end
end

function M:Init()
    if capabilities.HasEditMode() then
        wow.EventRegistry:RegisterCallback(events.EditModeExit, OnEditModeExited)

        fsScheduler:RunWhenEnteringWorldOnce(function()
            -- this event always fires when loading
            -- and we don't care about the first one
            -- so to avoid running modules multiple times on first load, delay the event registration
            layoutEventFrame = wow.CreateFrame("Frame")
            layoutEventFrame:SetScript("OnEvent", OnLayoutsApplied)
            layoutEventFrame:RegisterEvent(events.EDIT_MODE_LAYOUTS_UPDATED)
        end)
    end

    if CompactRaidGroup_OnLoad then
        -- TODO: I don't remember why this is here, is it needed?
        wow.hooksecurefunc("CompactRaidGroup_OnLoad", OnRaidGroupLoaded)
    end

    if CompactRaidFrameContainer_OnSizeChanged then
        -- classic uses the container size to determine frames per line
        -- and MoP needs it to re-sort on changing size
        wow.hooksecurefunc("CompactRaidFrameContainer_OnSizeChanged", OnRaidContainerSizeChanged)
    end

    if CompactRaidFrameContainer_LayoutFrames then
        -- MoP needs this to re-sort on changing raid settings
        wow.hooksecurefunc("CompactRaidFrameContainer_LayoutFrames", OnRaidLayoutFrames)
    end


end
