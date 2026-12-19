---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local capabilities = addon.WoW.Capabilities
local fsLog = addon.Logging.Log
local fsConfig = addon.Configuration
local fsProviders = addon.Providers
local callbacks = {}
local M = addon.Modules.Sorting

---Calls the post sorting callbacks.
function M:NotifySorted()
    for _, callback in ipairs(callbacks) do
        local ok, err = pcall(callback)
        if not ok then
            fsLog:Error("NotifySorted callback failed: %s.", tostring(err))
        end
    end
end

---Register a callback to invoke after sorting has been performed.
---@param callback function
function M:RegisterPostSortCallback(callback)
    if type(callback) ~= "function" then
        fsLog:Error("Sorting:RegisterPostSortCallback() - callback must be a function.")
        return false
    end
    for _, existing in ipairs(callbacks) do
        if existing == callback then return true end
    end
    callbacks[#callbacks + 1] = callback
    return true
end

---Attempts to sort all frames.
---@return boolean sorted true if sorted, otherwise false.
---@param provider FrameProvider? optionally specify a single provider.
---@param providers FrameProvider[]? internal batch of requested providers.
function M:Run(provider, providers)
    if wow.InCombatLockdown() then
        fsLog:Error("Cannot run non-combat sorting module during combat.")
        return
    end

    if capabilities.HasEditMode() and wow.EditModeManagerFrame and wow.EditModeManagerFrame.editModeActive then
        fsLog:Debug("Not sorting while edit mode active.")
        return
    end

    local sorted = false
    local function Invalidate()
        -- Header sorting can synchronously change frame.unit.
        addon.WoW.Frame:InvalidatePass()
        M.Comparer:InvalidateUnitMetadata()
        M.SortedUnits:InvalidateCache()
    end
    local function SortOne(p)
        local ok, result = pcall(M.Secure.TrySort, M.Secure, p)
        if not ok then
            fsLog:Error("Provider sort failed: %s", tostring(result))
            -- A provider may have moved some frames before throwing.
            Invalidate()
            return
        end
        if result then sorted = true; Invalidate() end
    end

    if (addon.ActiveSortingMethod or addon.DB.Options.Sorting.Method) == fsConfig.SortingMethod.Traditional then
        local changed
        if addon.WoW.SortGroupActive() then
            -- Relinquish only our recorded native comparator, preserving a
            -- replacement already installed by the other layout owner.
            changed=M.Traditional:Restore()
        else
            changed=M.Traditional:TrySort()
        end
        if changed then sorted=true; Invalidate() end
    elseif (addon.ActiveSortingMethod or addon.DB.Options.Sorting.Method) == fsConfig.SortingMethod.Secure then
        if providers and #providers > 0 then
            local seen = {}
            for _, p in ipairs(providers) do
                if not seen[p] then seen[p] = true; SortOne(p) end
            end
        else
            SortOne(provider)
        end
    end

    if not addon.WoW.SortGroupActive() and fsProviders:RequestSelfManagedProvidersSort() then
        sorted = true
        Invalidate()
    end

    local pending = M.Secure.InCombat:TakePendingNotification()
    if pending then Invalidate() end
    -- Publish a single final notification, never the partial layout of a batch.
    if sorted or pending then M:NotifySorted() end
    return not not (sorted or pending)
end

---Initialises the module.
function M:Init()
    -- The settings panel explicitly requires reload for a method change.
    -- Keep every runtime consumer on the initialized method until then.
    if addon.ActiveSortingMethod then return end
    addon.ActiveSortingMethod = addon.DB.Options.Sorting.Method
    if addon.ActiveSortingMethod == fsConfig.SortingMethod.Secure then
        M.Secure:Init()
        fsLog:Debug("Initialised the secure sorting module.")
    else
        fsLog:Debug("Initialised the traditional sorting module.")
    end
end
