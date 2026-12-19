---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local fsUnit = addon.WoW.Unit
local fsSortedUnits = addon.Modules.Sorting.SortedUnits
local fsSortedFrames = addon.Modules.Sorting.SortedFrames
local fsEnumerable = addon.Collections.Enumerable
local fsCompare = addon.Modules.Sorting.Comparer
local fsFrame = addon.WoW.Frame
local fsLog = addon.Logging.Log
local targetFrames = {}
local targetReverseFrames = {}
local targetPetFrames = {}
local targetEnemyFrames = {}
local targetEnemyPetFrames = {}
local focusEnemyFrames = {}
local targetBottomFrame = nil
local targetNextFrame = nil
local targetPreviousFrame = nil
local cycleNextFrame = nil
local cyclePreviousFrame = nil
local cycleNextDpsFrame = nil
local cyclePreviousDpsFrame = nil
local initialized = false

---@class TargetingModule: IInitialise
local M = {}
addon.Modules.Targeting = M

local function FriendlyUnits()
    return fsSortedUnits:FriendlyUnits()
end

local function UpdateAdjacentTargets(friendlyUnits)
    assert(cycleNextFrame)
    assert(cyclePreviousFrame)
    assert(targetNextFrame)
    assert(targetPreviousFrame)
    assert(cycleNextDpsFrame)
    assert(cyclePreviousDpsFrame)

    local dpsUnits = fsEnumerable
        :From(friendlyUnits)
        :Where(function(unit)
            return wowEx.UnitGroupRolesAssignedSafe(unit) == wowEx.Role.Dps
        end)
        :ToTable()

    -- Match the restricted dynamic sorter: invalidate the shared cursor
    -- only when either ordered list changes, not on every runner pass.
    local buttons = {targetNextFrame, targetPreviousFrame, cycleNextFrame,
        cyclePreviousFrame, cycleNextDpsFrame, cyclePreviousDpsFrame}
    local changed = false
    for i, button in ipairs(buttons) do
        local list = i >= 5 and dpsUnits or friendlyUnits
        local old = button:GetAttribute("FSUnitsCount") or 0
        local differs = old ~= #list
        for j, unit in ipairs(list) do
            local key = "FSUnit" .. j
            if button:GetAttribute(key) ~= unit then
                button:SetAttribute(key, unit)
                differs = true
            end
        end
        for j = #list + 1, math.min(old, 40) do
            button:SetAttribute("FSUnit" .. j, nil)
        end
        if differs then
            button:SetAttribute("FSUnitsCount", #list)
            changed = true
        end
    end
    if changed then
        for _, button in ipairs(buttons) do
            button:SetAttribute("FSIndex", 0)
            button:SetAttribute("unit", "none")
        end
    end
end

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

local function UpdateTargets()
    local updatedCount = 0
    local start = wow.GetTimePreciseSec()
    local friendlyUnits = FilterPlayerFrames(FriendlyUnits())

    -- if units has less than 5 items it's still fine as units[i] will just be nil
    for i, btn in ipairs(targetFrames) do
        local new = friendlyUnits[i] or "none"
        local current = btn:GetAttribute("unit")

        if current ~= new then
            btn:SetAttribute("unit", new)
            updatedCount = updatedCount + 1
        end
    end

    for i, btn in ipairs(targetPetFrames) do
        local new = fsUnit:PetFor(friendlyUnits[i] or "none")
        local current = btn:GetAttribute("unit")

        if current ~= new then
            btn:SetAttribute("unit", new)
            updatedCount = updatedCount + 1
        end
    end

    assert(targetBottomFrame)

    local bottomCurrentUnit = targetBottomFrame:GetAttribute("unit")
    local bottomNewUnit = friendlyUnits[#friendlyUnits] or "none"

    if bottomCurrentUnit ~= bottomNewUnit then
        targetBottomFrame:SetAttribute("unit", bottomNewUnit)
        updatedCount = updatedCount + 1
    end

    for i, btn in ipairs(targetReverseFrames) do
        local new = friendlyUnits[#friendlyUnits - i] or "none"
        local current = btn:GetAttribute("unit")

        if current ~= new then
            btn:SetAttribute("unit", new)
            updatedCount = updatedCount + 1
        end
    end

    local enemyUnits = FilterPlayerFrames(fsSortedUnits:ArenaUnits())

    for i, btn in ipairs(targetEnemyFrames) do
        local new = enemyUnits[i] or "none"
        local current = btn:GetAttribute("unit")

        if current ~= new then
            btn:SetAttribute("unit", new)
            updatedCount = updatedCount + 1
        end
    end

    for i, btn in ipairs(targetEnemyPetFrames) do
        local new = fsUnit:PetFor(enemyUnits[i] or "none", true)
        local current = btn:GetAttribute("unit")

        if current ~= new then
            btn:SetAttribute("unit", new)
            updatedCount = updatedCount + 1
        end
    end

    for i, btn in ipairs(focusEnemyFrames) do
        local new = enemyUnits[i] or "none"
        local current = btn:GetAttribute("unit")

        if current ~= new then
            btn:SetAttribute("unit", new)
            updatedCount = updatedCount + 1
        end
    end

    UpdateAdjacentTargets(friendlyUnits)

    local stop = wow.GetTimePreciseSec()
    fsLog:Debug("Update targets took %fms, %d updated.", (stop - start) * 1000, updatedCount)
end

local function InitAdjacentTargeting()
    targetNextFrame = wow.CreateFrame("Button", "FSTargetNextFrame", wow.UIParent, "SecureActionButtonTemplate")
    targetPreviousFrame = wow.CreateFrame("Button", "FSTargetPreviousFrame", wow.UIParent, "SecureActionButtonTemplate")
    cycleNextFrame = wow.CreateFrame("Button", "FSCycleNextFrame", wow.UIParent, "SecureActionButtonTemplate")
    cyclePreviousFrame = wow.CreateFrame("Button", "FSCyclePreviousFrame", wow.UIParent, "SecureActionButtonTemplate")
    cycleNextDpsFrame = wow.CreateFrame("Button", "FSCycleNextDpsFrame", wow.UIParent, "SecureActionButtonTemplate")
    cyclePreviousDpsFrame = wow.CreateFrame("Button", "FSCyclePreviousDpsFrame", wow.UIParent, "SecureActionButtonTemplate")

    local buttons = {
        targetNextFrame,
        targetPreviousFrame,
        cycleNextFrame,
        cyclePreviousFrame,
        cycleNextDpsFrame,
        cyclePreviousDpsFrame,
    }

    local downOrUp = wow.GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp"

    for _, button in ipairs(buttons) do
        button:SetAttribute("type", "target")
        button:RegisterForClicks(downOrUp)
        button:SetAttribute("unit", "none")
        button:SetAttribute("FSUnitsCount", 0)
        button:SetAttribute("FSIndex", 0)
        button:SetAttribute("RelatedButtonsCount", #buttons)

        for j, otherButton in ipairs(buttons) do
            wow.SecureHandlerSetFrameRef(button, "RelatedButton" .. j, otherButton)
        end
    end

    local setIndex = [[
        local index = ...
        local count = self:GetAttribute("RelatedButtonsCount")

        for i = 1, count do
            local button = self:GetFrameRef("RelatedButton" .. i)

            button:SetAttribute("FSIndex", index)
        end
    ]]

    for _, button in ipairs(buttons) do
        button:SetAttribute("SetIndex", setIndex)
    end

    wow.SecureHandlerWrapScript(
        cycleNextFrame,
        "OnClick",
        cycleNextFrame,
        [[
            local maxUnits = self:GetAttribute("FSUnitsCount") or 0

            if maxUnits == 0 then
                self:SetAttribute("unit", "none")
                return
            end

            local index = (self:GetAttribute("FSIndex") or 0) + 1

            -- if we've reached the end, then start from the beginning
            if index > maxUnits then
                index = 1
            end

            self:RunAttribute("SetIndex", index)

            local unit = self:GetAttribute("FSUnit" .. index) or "none"
            self:SetAttribute("unit", unit)
        ]]
    )

    wow.SecureHandlerWrapScript(
        cyclePreviousFrame,
        "OnClick",
        cyclePreviousFrame,
        [[
            local maxUnits = self:GetAttribute("FSUnitsCount") or 0

            if maxUnits == 0 then
                self:SetAttribute("unit", "none")
                return
            end

            local index = (self:GetAttribute("FSIndex") or 0) - 1

            if index <= 0 or index > maxUnits then
                index = maxUnits
            end

            self:RunAttribute("SetIndex", index)

            local unit = self:GetAttribute("FSUnit" .. index) or "none"
            self:SetAttribute("unit", unit)
        ]]
    )

    wow.SecureHandlerWrapScript(
        targetNextFrame,
        "OnClick",
        targetNextFrame,
        [[
            local maxUnits = self:GetAttribute("FSUnitsCount") or 0

            if maxUnits == 0 then
                self:SetAttribute("unit", "none")
                return
            end

            local index = min((self:GetAttribute("FSIndex") or 0) + 1, maxUnits)

            self:RunAttribute("SetIndex", index)

            local unit = self:GetAttribute("FSUnit" .. index) or "none"
            self:SetAttribute("unit", unit)
        ]]
    )

    wow.SecureHandlerWrapScript(
        targetPreviousFrame,
        "OnClick",
        targetPreviousFrame,
        [[
            local maxUnits = self:GetAttribute("FSUnitsCount") or 0

            if maxUnits == 0 then
                self:SetAttribute("unit", "none")
                return
            end

            local index = min(max((self:GetAttribute("FSIndex") or 0) - 1, 1), maxUnits)

            self:RunAttribute("SetIndex", index)

            local unit = self:GetAttribute("FSUnit" .. index) or "none"
            self:SetAttribute("unit", unit)
        ]]
    )

    wow.SecureHandlerWrapScript(
        cycleNextDpsFrame,
        "OnClick",
        cycleNextDpsFrame,
        [[
            local maxUnits = self:GetAttribute("FSUnitsCount") or 0

            if maxUnits == 0 then
                self:SetAttribute("unit", "none")
                return
            end

            local index = (self:GetAttribute("FSIndex") or 0) + 1

            -- if we've reached the end, then start from the beginning
            if index > maxUnits then
                index = 1
            end

            self:RunAttribute("SetIndex", index)

            local unit = self:GetAttribute("FSUnit" .. index) or "none"
            self:SetAttribute("unit", unit)
        ]]
    )

    wow.SecureHandlerWrapScript(
        cyclePreviousDpsFrame,
        "OnClick",
        cyclePreviousDpsFrame,
        [[
            local maxUnits = self:GetAttribute("FSUnitsCount") or 0

            if maxUnits == 0 then
                self:SetAttribute("unit", "none")
                return
            end

            local index = (self:GetAttribute("FSIndex") or 0) - 1

            if index <= 0 or index > maxUnits then
                index = maxUnits
            end

            self:RunAttribute("SetIndex", index)

            local unit = self:GetAttribute("FSUnit" .. index) or "none"
            self:SetAttribute("unit", unit)
        ]]
    )
end

-- Verify the existing secure action attributes before arming a frozen layout.
function M:CheckPreparedOrder(side, expected)
    local function check(button, attr, value)
        return button and button:GetAttribute(attr) == value
    end
    local function checkArray(buttons, n, value)
        if #buttons ~= n then return false end
        for i, button in ipairs(buttons) do
            if not check(button, "unit", value(i)) then return false end
        end
        return true
    end
    local function at(i) return expected[i] or "none" end
    if side == "Enemy" then
        if not checkArray(targetEnemyFrames, 3, at) or
           not checkArray(focusEnemyFrames, 3, at) or
           not checkArray(targetEnemyPetFrames, 3, function(i) return fsUnit:PetFor(at(i), true) end) then return nil end
        return targetEnemyFrames
    elseif side ~= "Friendly" then return nil end
    if not checkArray(targetFrames, 5, at) or
       not checkArray(targetPetFrames, 5, function(i) return fsUnit:PetFor(at(i)) end) or
       not checkArray(targetReverseFrames, 4, function(i) return at(#expected-i) end) or
       not check(targetBottomFrame, "unit", at(#expected)) then return nil end
    local dps = {}
    for _, unit in ipairs(expected) do
        if wowEx.UnitGroupRolesAssignedSafe(unit) == wowEx.Role.Dps then dps[#dps+1] = unit end
    end
    local function checkCycle(button, list)
        if not check(button, "FSUnitsCount", #list) then return false end
        for i, unit in ipairs(list) do
            if not check(button, "FSUnit" .. i, unit) then return false end
        end
        return true
    end
    if not checkCycle(targetNextFrame, expected) or not checkCycle(targetPreviousFrame, expected) or
       not checkCycle(cycleNextFrame, expected) or not checkCycle(cyclePreviousFrame, expected) or
       not checkCycle(cycleNextDpsFrame, dps) or not checkCycle(cyclePreviousDpsFrame, dps) then return nil end
    return targetFrames
end

function M:CombatEnemyButtons()
    local result = {}
    for _,list in ipairs({targetEnemyFrames,targetEnemyPetFrames,focusEnemyFrames}) do
        for _,button in ipairs(list) do result[#result+1]=button end
    end
    return result
end

function M:CombatButtons()
    local result = {}
    for _,list in ipairs({targetFrames,targetPetFrames,targetReverseFrames}) do
        for _,button in ipairs(list) do result[#result+1]=button end
    end
    for _,button in ipairs({targetBottomFrame,targetNextFrame,targetPreviousFrame,cycleNextFrame,cyclePreviousFrame,cycleNextDpsFrame,cyclePreviousDpsFrame}) do
        result[#result+1]=button
    end
    return result
end

function M:Run()
    if wow.InCombatLockdown() then
        fsLog:Error("Cannot run targeting module during combat.")
        return
    end

    if not initialized and not self:Init() then return end
    UpdateTargets()
end

function M:Init()
    if initialized then return true end
    if wow.InCombatLockdown() then return false end
    local targetFriendlyCount = 5
    local reverseFriendlyCount = 4
    local targetEnemyCount = 3
    local downOrUp = wow.GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp"

    if #targetFrames > 0 then
        targetFrames = {}
    end

    if #targetEnemyFrames > 0 then
        targetEnemyFrames = {}
    end

    if #targetReverseFrames > 0 then
        targetReverseFrames = {}
    end

    for i = 1, targetFriendlyCount do
        local button = wow.CreateFrame("Button", "FSTarget" .. i, wow.UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks(downOrUp)
        button:SetAttribute("type", "target")
        button:SetAttribute("unit", "none")

        -- pet
        local pet = wow.CreateFrame("Button", "FSTargetPet" .. i, wow.UIParent, "SecureActionButtonTemplate")
        pet:RegisterForClicks(downOrUp)
        pet:SetAttribute("type", "target")
        pet:SetAttribute("unit", "none")

        targetFrames[i] = button
        targetPetFrames[i] = pet
    end

    for i = 1, reverseFriendlyCount do
        -- reverse
        local reverse = wow.CreateFrame("Button", "FSTargetBottomMinus" .. i, wow.UIParent, "SecureActionButtonTemplate")
        reverse:RegisterForClicks(downOrUp)
        reverse:SetAttribute("type", "target")
        reverse:SetAttribute("unit", "none")

        targetReverseFrames[i] = reverse
    end

    for i = 1, targetEnemyCount do
        local target = wow.CreateFrame("Button", "FSTargetEnemy" .. i, wow.UIParent, "SecureActionButtonTemplate")
        target:RegisterForClicks(downOrUp)
        target:SetAttribute("type", "target")
        target:SetAttribute("unit", "none")

        local focus = wow.CreateFrame("Button", "FSFocusEnemy" .. i, wow.UIParent, "SecureActionButtonTemplate")
        focus:RegisterForClicks(downOrUp)
        focus:SetAttribute("type", "focus")
        focus:SetAttribute("unit", "none")

        local pet = wow.CreateFrame("Button", "FSTargetEnemyPet" .. i, wow.UIParent, "SecureActionButtonTemplate")
        pet:RegisterForClicks(downOrUp)
        pet:SetAttribute("type", "target")
        pet:SetAttribute("unit", "none")

        targetEnemyFrames[i] = target
        targetEnemyPetFrames[i] = pet
        focusEnemyFrames[i] = focus
    end

    -- target bottom
    targetBottomFrame = wow.CreateFrame("Button", "FSTargetBottom", wow.UIParent, "SecureActionButtonTemplate")
    targetBottomFrame:RegisterForClicks(downOrUp)
    targetBottomFrame:SetAttribute("type", "target")
    targetBottomFrame:SetAttribute("unit", "none")

    InitAdjacentTargeting()
    initialized = true
    fsLog:Debug("Initialised the targeting module.")
    return true
end
