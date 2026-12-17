---@type string, Addon
local addonName, addon = ...
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local fsLog = addon.Logging.Log

function addon:InitDB()
    fsLog:Debug("Loading saved variables.")

    local defaults = addon.Configuration.DbDefaults
    local original = FrameSortDB
    local candidate = original
    if type(original) ~= "table" then
        candidate = wow.CopyTable(defaults)
    elseif type(original.Options) ~= "table" or original.Options.Version ~= defaults.Options.Version then
        -- Legacy migrations are destructive. Upgrade a copy so failure retains the original.
        candidate = wow.CopyTable(original)
    end
    local ok, success = pcall(addon.Configuration.Upgrader.UpgradeDb, addon.Configuration.Upgrader, candidate)
    if not ok or not success then
        if original ~= nil then FrameSortDBBackup = original end
        fsLog:Critical("Saved variables are incompatible; using defaults. Previous database retained in FrameSortDBBackup.")
        candidate = wow.CopyTable(defaults)
    elseif original ~= nil and type(original) ~= "table" then
        FrameSortDBBackup = original
    end

    FrameSortDB = candidate
    addon.DB = candidate
end

---Initialises the addon.
function addon:Init()
    fsLog:Init()
    fsLog:Debug("--- Initialising ---")

    addon:InitDB()
    fsLog:ClearBufferIfDisabled()
    addon.Locale:Init()

    local fsVersion = wow.GetAddOnMetadata(addonName, "Version")
    local expansionName, buildVersion = wowEx.ExpansionAndBuildInfo()
    fsLog:Debug("We are version %s running on %s build %s.", fsVersion, expansionName, buildVersion)

    addon.Configuration.Specs:Init()
    addon.Configuration:Init()
    addon.Modules:Init()
    addon.Providers:Init()
    addon.Api:Init()
    addon.Modules.EventDispatcher:Init()

    addon.Loaded = true
    fsLog:Debug("--- Initialisation finished ---")
end

---Listens for our to be loaded and then initialises it.
---@param name string the name of the addon being loaded.
local function OnLoadAddon(_, _, name)
    if name ~= addonName then
        return
    end

    addon:Init()
    addon.Loader:UnregisterEvent("ADDON_LOADED")
end

addon.Loader = wow.CreateFrame("Frame")
addon.Loader:SetScript("OnEvent", OnLoadAddon)
addon.Loader:RegisterEvent("ADDON_LOADED")

FrameSort = addon
