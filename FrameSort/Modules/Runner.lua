---@type string, Addon
local _, addon = ...
local fsProviders = addon.Providers
local fsScheduler = addon.Scheduling.Scheduler
local fsInspector = addon.Modules.Inspector
local fsCompare = addon.Modules.Sorting.Comparer
local fsUnit = addon.WoW.Unit
local fsFrame = addon.WoW.Frame
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local events = addon.WoW.Events
local M = addon.Modules
local timerFrame = nil
local run = false
local runAll = false
local passActive = false
---@type { [FrameProvider]: boolean }
local runProviders = {}
local runOrder = {}
local subscribedProviders = setmetatable({}, { __mode = "k" })

local function Run(forceRunAll)
    local ok, result = pcall(function()
        local all = runAll or forceRunAll
        local providers = nil

        runAll = false

        if not all then providers = runOrder end
        -- Clear both before callbacks so reentrant requests form a new batch.
        runProviders, runOrder = {}, {}

        M:Run(providers)
    end)

    if not ok then
        fsLog:Error("Runner - error: %s.", tostring(result))
    end
end

local function OnUpdate()
    -- Disarm before running: a request raised during the pass can arm the next frame.
    timerFrame:SetScript("OnUpdate", nil)
    if not run then return end
    run = false
    Run()
end

local function ScheduleSort(provider)
    if provider then
        if not runProviders[provider] then
            runProviders[provider] = true
            runOrder[#runOrder + 1] = provider
        end
    else
        runAll = true
    end

    if run then return end
    run = true

    assert(timerFrame)
    timerFrame:SetScript("OnUpdate", OnUpdate)
end

local function OnProviderRequestedSort(provider, reason)
    if type(fsProviders.CanRequestSort) == "function" and not fsProviders:CanRequestSort(provider) then return end
    local name = "nil"
    if provider then
        local ok, value = pcall(function() return provider:Name() end)
        name = ok and type(value) == "string" and value or "<unnamed provider>"
    end
    fsLog:Debug("Provider '%s' requested sort due to '%s'.", name, reason or "nil")

    ScheduleSort(provider)
end

local function OnEnteringWorld()
    fsLog:Debug("Scheduling sort after loading screen.")

    ScheduleSort()
end

local function OnEnteringCombat()
    if not run then
        return
    end

    run = false
    timerFrame:SetScript("OnUpdate", nil)

    -- we are entering combat, last chance to run a sort if one was scheduled
    -- there is a scenario with Gladius where an enemy stealthy comes out of stealth
    -- at the same time as the play enters combat, e.g. a rogue cheapshot on you
    -- at this time an ARENA_OPPONENT_UPDATE is sent with "seen" parameter
    -- which triggers gladius to reposition it's frames
    -- by default we would then schedule a sort to occur, but I think it's too late
    -- as OnUpdate may have already ran this frame, and the next frame we are in lockdown
    -- this is all conjecture, need to confirm what order of events this happens in
    -- and whether this is actually needed or not
    -- TODO: is this required, or will OnUpdate run anyway?
    fsLog:Debug("Running sort just before combat starts.")
    Run(true)
end

local function OnInspectorInfo()
    -- technically it's beneficial if we know at least 2 specs then perform a sort
    -- but from a practical standpoint it's probably better for performance to wait until we have quorum
    -- and it might help reduce frame flicker as it reduces sorting noise
    local units = fsUnit:FriendlyUnits()

    if #units == 0 then
        return
    end

    local knownSpecs, nonPets = 0, 0

    for i = 1, #units do
        local unit = units[i]
        -- Main tank/assist target chains are auxiliary frames, not roster
        -- members, and their specs must not affect the inspection quorum.
        if not fsUnit:IsPet(unit) and not fsUnit:IsRaidTarget(unit) then
            nonPets = nonPets + 1
            if fsInspector:FriendlyUnitSpec(unit) then
                knownSpecs = knownSpecs + 1
            end
        end
    end

    -- re-sort every 5th spec known
    local everyNth = 5
    local shouldSort = knownSpecs > 0 and (nonPets <= 5 or knownSpecs == nonPets or knownSpecs % everyNth == 0)

    if not shouldSort then
        return
    end

    fsLog:Debug("Scheduling sort as we have spec quorum of %d/%d.", knownSpecs, nonPets)
    ScheduleSort()
end

function M:ProcessEvent(event)
    if event == events.PLAYER_REGEN_DISABLED then
        OnEnteringCombat()
    elseif event == events.PLAYER_REGEN_ENABLED then
        ScheduleSort()
    elseif event == events.PLAYER_ENTERING_WORLD then
        OnEnteringWorld()
    end
end

local function RunModules(providers)
    local combatSort = addon.Modules.Sorting.Secure.InCombat
    if combatSort:Disarm() == false then return end
    -- run auto promotion first
    addon.Modules.AutoLeader:Run()

    -- run hide player next as it may impact the rest
    addon.Modules.HidePlayer:Run()

    -- now sort as it affects targeting and macros
    if providers and #providers > 0 then
        addon.Modules.Sorting:Run(nil, providers)
    else
        addon.Modules.Sorting:Run()
    end

    if not addon.WoW.SortGroupActive() then
        addon.Modules.Targeting:Run()
        addon.Modules.Macro:Run()
        addon.Modules.Nameplates:Run()
        combatSort:Prepare()
    end
end

function M:Run(providers)
    -- Public API calls can arrive synchronously from post-sort callbacks.
    -- Do not nest a pass: its BeginPass/EndPass would destroy our cache scope.
    if passActive then
        ScheduleSort()
        return
    end
    if wow.InCombatLockdown() then
        -- The dispatcher drains the scheduler before processing provider,
        -- inspector and hide-player events. Do not sort that intermediate
        -- layout and then sort again on the next frame. Coalesce a full
        -- refresh with the normal PLAYER_REGEN_ENABLED request instead.
        fsScheduler:RunWhenCombatEnds(function()
            ScheduleSort()
        end, "Runner")
        return
    end
    fsScheduler:RunWhenCombatEnds(function()
        local start = wow.GetTimePreciseSec()
        fsLog:Debug("--- Starting run ---")

        passActive = true
        -- A layout pass may follow a Blizzard frame reallocation without a roster event.
        -- Include setup in the protected scope, and attempt both cleanup paths
        -- independently so a failing module cannot leave the runner busy.
        local ok, err = pcall(function()
            addon.Modules.Sorting.SortedUnits:InvalidateCache()
            fsCompare:BeginPass()
            fsFrame:BeginPass()
            RunModules(providers)
        end)

        local compareOK, compareError = pcall(fsCompare.EndPass, fsCompare)
        local frameOK, frameError = pcall(fsFrame.EndPass, fsFrame)
        passActive = false

        if not ok then
            fsLog:Error("Run failed: %s.", tostring(err))
        end
        if not compareOK then fsLog:Error("Comparer cleanup failed: %s", tostring(compareError)) end
        if not frameOK then fsLog:Error("Frame cleanup failed: %s", tostring(frameError)) end

        local stop = wow.GetTimePreciseSec()
        fsLog:Debug("Run time took %fms.", (stop - start) * 1000)
        fsLog:Debug("--- Finished run ---")
    end, "Runner")
end

-- Used for both built-in and API-registered providers.
function M:AttachProvider(provider)
    if not timerFrame or type(provider) ~= "table" then return false end
    if subscribedProviders[provider] then return true end
    if type(provider.RegisterRequestSortCallback) ~= "function" then return true end
    local token = {}
    subscribedProviders[provider] = token
    local function OnRequest(_, reason)
        -- Ignore callbacks retained after a failed registration.
        if subscribedProviders[provider] == token then OnProviderRequestedSort(provider, reason) end
    end
    local ok, result = pcall(provider.RegisterRequestSortCallback, provider, OnRequest)
    if not ok or result == false then
        subscribedProviders[provider] = nil
        fsLog:Error("Provider sort callback registration failed: %s", tostring(result))
        return false
    end
    return true
end

function M:RequestProviderRefresh()
    if timerFrame then ScheduleSort() end
end

---Initialises all modules.
function M:Init()
    if timerFrame then return end
    timerFrame = wow.CreateFrame("Frame")
    addon.Modules.Sorting.SortedUnits:Init()
    addon.Modules.AutoLeader:Init()
    addon.Modules.HidePlayer:Init()
    addon.Modules.Sorting:Init()
    if not addon.WoW.SortGroupActive() then
        addon.Modules.Targeting:Init()
        addon.Modules.Macro:Init()
    end
    addon.Modules.Inspector:Init()

    addon.Modules.Nameplates:Init()

    for _, provider in ipairs(fsProviders.All) do M:AttachProvider(provider) end

    fsInspector:RegisterCallback(OnInspectorInfo)
end
