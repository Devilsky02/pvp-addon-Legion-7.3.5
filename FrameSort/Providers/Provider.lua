---@type string, Addon
local _, addon = ...
local fsEnumerable = addon.Collections.Enumerable
local fsLog = addon.Logging.Log
local fsScheduler = addon.Scheduling.Scheduler
local M = addon.Providers

function M:SafeName(provider)
    if type(provider) ~= "table" then return "<invalid provider>" end
    if type(provider.Name) == "function" then
        local ok, name = pcall(provider.Name, provider)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return "<unnamed provider>"
end

local function ProviderEnabled(provider)
    if type(provider) ~= "table" or type(provider.Enabled) ~= "function" then return false end
    local ok, value = pcall(provider.Enabled, provider)
    if not ok then fsLog:ErrorOnce("Provider %s enabled check failed: %s", M:SafeName(provider), tostring(value)); return false end
    return not not value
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
    for _, provider in pairs(self.All) do
        local ok, err = pcall(provider.Init, provider)
        if not ok then
            fsLog:Error("Provider %s initialization failed: %s", M:SafeName(provider), tostring(err))
        end
    end

    fsLog:Debug("Initialised the providers module.")

    fsScheduler:RunWhenEnteringWorldOnce(function()
        for _, provider in pairs(self.All) do
            if ProviderEnabled(provider) then
                fsLog:Debug("Detected the '%s' addon is enabled.", M:SafeName(provider))
            end
        end
    end)
end
