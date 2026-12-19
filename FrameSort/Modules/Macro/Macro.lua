---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local events = addon.WoW.Events
local fsScheduler = addon.Scheduling.Scheduler
local fsMacroParser = addon.Modules.Macro.Parser
local fsLog = addon.Logging.Log
local fsUnit = addon.WoW.Unit
local fsSortedUnits = addon.Modules.Sorting.SortedUnits
local fsEnumerable = addon.Collections.Enumerable
local isSelfEditingMacro = false
local readyForCombat = false
local hasFsMacros = false
local friendlyMacros, enemyMacros = false, false
local eventFrame = nil
local editHookInstalled = false
local eventsInstalled = false
local rescanQueued = false
---@type table<number, boolean>
local isFsMacroCache = {}
---@class MacroModule: IInitialise
local M = addon.Modules.Macro
-- wow has 150 macro slots according to https://warcraft.wiki.gg/wiki/API_GetMacroInfo
M.MaxMacros = (MAX_ACCOUNT_MACROS or 120) + (MAX_CHARACTER_MACROS or 18)

-- Position selectors address group members, not their pets or auxiliary
-- main-tank/assist target chains. Keep the visual order of actual members.
local function FilterPlayerFrames(units)
    return fsEnumerable
        :From(units)
        :Where(function(x)
            return not fsUnit:IsPet(x) and not fsUnit:IsRaidTarget(x)
        end)
        :ToTable()
end

---@return boolean updated, boolean isFrameSortMacro, number newId
local function Rewrite(id, friendlyUnits, enemyUnits)
    local _, _, body = wow.GetMacroInfo(id)

    if not body or not fsMacroParser:IsFrameSortMacro(body) then
        return false, false, id, true
    end

    local newBody = fsMacroParser:GetNewBody(body, friendlyUnits, enemyUnits)

    if not newBody then return false, true, id, false end
    if body == newBody then return false, true, id, true end

    if #newBody > 255 then return false, true, id, false end
    isSelfEditingMacro = true
    local ok, newId = pcall(wow.EditMacro, id, nil, nil, newBody)
    isSelfEditingMacro = false
    if not ok or type(newId) ~= "number" or newId < 1 or newId > M.MaxMacros or newId % 1 ~= 0 then return false, true, id, false end
    local _, _, actual = wow.GetMacroInfo(newId)
    return true, true, newId, actual == newBody
end

local function UpdateMacro(id, friendlyUnits, enemyUnits, bypassCache)
    -- if we've already inspected this macro and it's not a framesort macro
    -- then skip attempting to re-process it
    local shouldInspect = bypassCache or isFsMacroCache[id] == nil or isFsMacroCache[id]

    if not shouldInspect then
        return false, true
    end

    friendlyUnits = friendlyUnits or FilterPlayerFrames(fsSortedUnits:FriendlyUnits())
    enemyUnits = enemyUnits or FilterPlayerFrames(fsSortedUnits:ArenaUnits())

    local updated, isFsMacro, newId, ready = Rewrite(id, friendlyUnits, enemyUnits)
    isFsMacroCache[newId] = isFsMacro

    if id ~= newId then
        -- invalidate the cache if the id changed
        -- I believe the id only changes when the name or icon is updated which we don't touch
        -- but maybe that changes in the future, who knows
        isFsMacroCache = {}
    end

    return updated, ready, isFsMacro, newId
end

local function ScanMacros()
    readyForCombat = false
    local allReady = true
    local foundFS = false
    local foundFriendly, foundEnemy = false, false
    local start = wow.GetTimePreciseSec()
    local friendlyUnits = FilterPlayerFrames(fsSortedUnits:FriendlyUnits())
    local enemyUnits = FilterPlayerFrames(fsSortedUnits:ArenaUnits())
    local updatedCount = 0

    for id = 1, M.MaxMacros do
        local updated, ready, isFS, newId = UpdateMacro(id, friendlyUnits, enemyUnits, true)
        if isFS then
            foundFS = true
            local _, _, body = wow.GetMacroInfo(newId or id)
            local f, e = fsMacroParser:CombatDependencies(body)
            foundFriendly, foundEnemy = foundFriendly or f, foundEnemy or e
        end
        if not ready then allReady = false end

        if updated then
            updatedCount = updatedCount + 1
        end
    end

    hasFsMacros = foundFS
    friendlyMacros, enemyMacros = foundFriendly, foundEnemy
    readyForCombat = allReady
    local stop = wow.GetTimePreciseSec()
    fsLog:Debug("Update macros took %fms, %d updated.", (stop - start) * 1000, updatedCount)
end

local function QueueRescan()
    isFsMacroCache = {}
    readyForCombat = false
    addon.Modules.Sorting.Secure.InCombat:Disarm()
    if rescanQueued then return end
    rescanQueued = true
    -- Macro indices may shift before deferred work runs. Recompute against
    -- the current complete list and restore secure readiness in runner order.
    fsScheduler:RunNextFrame(function()
        rescanQueued = false
        addon.Modules:Run()
    end)
end

local function OnEditMacro()
    if not isSelfEditingMacro then QueueRescan() end
end

local function OnUpdateMacros()
    if not isSelfEditingMacro then QueueRescan() end
end

function M:AllowsDynamicCombat(side)
    if side == "Friendly" then return readyForCombat and not friendlyMacros end
    if side == "Enemy" then return readyForCombat and not enemyMacros end
    return readyForCombat and not hasFsMacros
end

function M:IsReadyForCombat()
    return readyForCombat
end

function M:Run()
    if wow.InCombatLockdown() then
        fsLog:Error("Cannot run macro module during combat.")
        return
    end

    readyForCombat = false
    if not self:Init() then return end
    ScanMacros()
end

function M:Init()
    if eventsInstalled then return true end
    if wow.InCombatLockdown and wow.InCombatLockdown() then return false end
    isFsMacroCache = {}
    -- Runner can skip initialization when SortGroup owns friendly sorting.
    -- Install the listeners when our first actual macro pass becomes possible.
    local ok,err=pcall(function()
        if not editHookInstalled then
            wow.hooksecurefunc("EditMacro", OnEditMacro)
            editHookInstalled=true
        end
        if not eventFrame then eventFrame=wow.CreateFrame("Frame") end
        eventFrame:SetScript("OnEvent", OnUpdateMacros)
        eventFrame:RegisterEvent(events.UPDATE_MACROS)
    end)
    if not ok then
        fsLog:Error("Macro initialization failed: %s",tostring(err))
        return false
    end
    eventsInstalled=true
    fsLog:Debug("Initialised the macro module.")
    return true
end
