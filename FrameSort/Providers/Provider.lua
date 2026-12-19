---@type string, Addon
local _, addon = ...
local fsEnumerable = addon.Collections.Enumerable
local fsLog = addon.Logging.Log
local fsScheduler = addon.Scheduling.Scheduler
local M = addon.Providers
local initialized = false
local pending = setmetatable({}, { __mode = "k" })
local initializedProviders = setmetatable({}, { __mode = "k" })

function M:SafeName(provider)
    if type(provider) ~= "table" then return "<invalid provider>" end
    if type(provider.Name) == "function" then
        local ok, name = pcall(provider.Name, provider)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return "<unnamed provider>"
end

local function ProviderEnabled(provider)
    if type(provider) ~= "table" or pending[provider] or type(provider.Enabled) ~= "function" then return false end
    local ok, value = pcall(provider.Enabled, provider)
    if not ok then fsLog:ErrorOnce("Provider %s enabled check failed: %s", M:SafeName(provider), tostring(value)); return false end
    return not not value
end

function M:IsEnabled(provider)
    return ProviderEnabled(provider)
end

function M:CanRequestSort(provider)
    if type(provider) ~= "table" or pending[provider] then return false end
    if ProviderEnabled(provider) then return true end
    -- Explicit opt-out integrations may need a final restoration pass.
    if type(provider.RestoreWhenDisabled) == "function" then
        local ok, restore = pcall(provider.RestoreWhenDisabled, provider)
        return ok and restore == true
    end
    return false
end

function M:Enabled()
    return fsEnumerable
        :From(self.All)
        :Where(function(provider)
            return ProviderEnabled(provider)
        end)
        :ToTable()
end

function M:EnabledNotSelfManaged()
    return fsEnumerable
        :From(self.All)
        :Where(function(provider)
            return not provider.IsSelfManaged and ProviderEnabled(provider)
        end)
        :ToTable()
end

function M:EnabledSelfManaged()
    return fsEnumerable
        :From(self.All)
        :Where(function(provider)
            return provider.IsSelfManaged and ProviderEnabled(provider)
        end)
        :ToTable()
end

local function InitializeProvider(provider)
    if initializedProviders[provider] then return end
    initializedProviders[provider] = true
    if type(provider.Init) ~= "function" then return end
    local ok, err = pcall(provider.Init, provider)
    if not ok then fsLog:Error("Provider %s initialization failed: %s", M:SafeName(provider), tostring(err)) end
end

local function ActivateProvider(provider)
    local runner = addon.Modules
    if runner and type(runner.AttachProvider) == "function" then runner:AttachProvider(provider) end
    InitializeProvider(provider)
    pending[provider] = nil
    if runner and type(runner.RequestProviderRefresh) == "function" then runner:RequestProviderRefresh() end
end

function M:RegisterFrameProvider(provider, isExternal)
    if type(provider) ~= "table" then
        fsLog:Error("Provider:RegisterFrameProvider() - provider must be a table.")
        return false
    end

    if type(provider.Enabled) ~= "function" then
        return false
    end

    if type(provider.Name) ~= "function" then
        return false
    end

    if type(provider.IsVisible) ~= "function" then
        return false
    end

    for _, existing in ipairs(self.All) do if existing == provider then return true end end

    provider.IsExternal = not not isExternal
    self.All[#self.All + 1] = provider

    -- API v3 may register after startup. Defer hooks and initialization in combat.
    if initialized then
        pending[provider] = true
        fsScheduler:RunWhenCombatEnds(function() ActivateProvider(provider) end)
    end

    fsLog:Debug("Frame provider '%s' was registered, external = %s, enabled = %s.", M:SafeName(provider), tostring(isExternal or false), tostring(ProviderEnabled(provider)))

    return true
end

function M:RequestSelfManagedProvidersSort()
    local selfManaged = fsEnumerable
        :From(self.All)
        :Where(function(provider)
            return provider.IsSelfManaged and ProviderEnabled(provider)
        end)
        :ToTable()

    local sorted = false

    for _, provider in ipairs(selfManaged) do
        fsLog:Debug("Requesting external provider '%s' to sort.", M:SafeName(provider))

        local ok, result = pcall(provider.Sort, provider)

        if not ok then
            fsLog:Error("External provider '%s' sort failed: %s.", M:SafeName(provider), tostring(result))
        else
            sorted = result or sorted
        end
    end

    return sorted
end

function M:Init()
    if initialized then return end
    initialized = true
    -- Snapshot startup registrations; new registrations have a separate path.
    local initial = {}
    for _, provider in ipairs(self.All) do initial[#initial + 1] = provider end
    for _, provider in ipairs(initial) do InitializeProvider(provider) end

    fsLog:Debug("Initialised the providers module.")

    fsScheduler:RunWhenEnteringWorldOnce(function()
        for _, provider in pairs(self.All) do
            if ProviderEnabled(provider) then
                fsLog:Debug("Detected the '%s' addon is enabled.", M:SafeName(provider))
            end
        end
    end)
end
