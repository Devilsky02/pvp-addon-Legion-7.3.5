---@type string, Addon
local addonName, addon = ...
local wow = addon.WoW.Api
local events = addon.WoW.Events
local L = addon.Locale.Current
---@class Log
local M = {
    Level = {
        Debug = 1,
        Notify = 2,
        Warning = 3,
        Error = 4,
        Critical = 5,
        Bug = 6,
    },
}
addon.Logging.Log = M

local defaultMax = 5000
local started = wow.GetTimePreciseSec()
local warningsNotified = {}
local errorsNotified = {}
local bugsNotified = {}
local callbacks = {}

local levelText = {
    [M.Level.Debug] = "Debug",
    [M.Level.Notify] = "Notify",
    [M.Level.Warning] = "Warning",
    [M.Level.Error] = "Error",
    [M.Level.Critical] = "Critical",
    [M.Level.Bug] = "Bug",
}

local function LoggingEnabled()
    return addon.DB and addon.DB.Options and addon.DB.Options.Logging and addon.DB.Options.Logging.Enabled
end

local function NotifyCallbacks(msg, level, timestamp)
    for i = 1, #callbacks do
        local cb = callbacks[i]

        if cb then
            local ok, err = pcall(cb, msg, level, timestamp)

            if not ok then
                -- avoid infinite recursion: don't call Write() here
                print(("|cFFFF0000FrameSort - Log callback error: %s.|r"):format(err or "Unknown"))
            end
        end
    end
end

local function Integer(value, fallback, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value < minimum or value > maximum then return fallback end
    return math.floor(value)
end

local function LogPush(db, entry)
    local fallbackMax = Integer(addon.Configuration.DbDefaults.Log.Max, defaultMax, 1, defaultMax)
    local max = Integer(db.Max, fallbackMax, 1, defaultMax)
    local head = Integer(db.Head, nil, 1, max)
    local size = Integer(db.Size, nil, 0, max)
    if type(db.Buffer) ~= "table" or not head or not size or tonumber(db.Max) ~= max then
        db.Buffer, head, size = {}, 1, 0
    end
    db.Max, db.Head, db.Size = max, head, size

    local buf = db.Buffer
    buf[db.Head] = entry
    db.Head = (db.Head % max) + 1
    db.Size = math.min(db.Size + 1, max)
end

local function Write(msg, level)
    local ts = wow.GetTimePreciseSec() - started

    if LoggingEnabled() then
        NotifyCallbacks(msg, level, ts)

        if type(addon.DB.Log) ~= "table" then
            addon.DB.Log = wow.CopyTable(addon.Configuration.DbDefaults.Log)
        end

        local entry = {
            Message = msg,
            Level = level,
            Timestamp = ts,
        }

        LogPush(addon.DB.Log, entry)
    end

    if level == M.Level.Notify then
        print(string.format("FrameSort - %s", msg))
    elseif level == M.Level.Critical or level == M.Level.Bug then
        print(string.format("|cFFFF0000FrameSort - %s|r", msg))
    end
end

local function OnAddonError(_, eventName, errorAddon, error)
    if errorAddon ~= addonName then
        return
    end

    if not error then
        return
    end

    local errorText = ("%s: %s"):format(eventName or "Unknown", tostring(error))

    Write(errorText, M.Level.Error)
end

---Iterates over the database log entries and invokes the callback for each log entry.
---@param fn function()
function M:IterateLog(fn)
    if not addon.DB then
        return
    end

    if type(fn) ~= "function" or type(addon.DB.Log) ~= "table" then return end
    local db = addon.DB.Log
    local buffer = db.Buffer
    local max = Integer(db.Max, nil, 1, defaultMax)
    if type(buffer) ~= "table" or not max then return end
    local count = Integer(db.Size, nil, 0, max)
    local head = Integer(db.Head, nil, 1, max)
    if not count or not head or count == 0 then return end

    -- Oldest entry is count steps behind the current head
    local firstIndex = head - count

    if firstIndex <= 0 then
        firstIndex = firstIndex + max
    end

    for offset = 0, count - 1 do
        local index = firstIndex + offset
        if index > max then
            index = index - max
        end

        local entry = buffer[index]

        if type(entry) == "table" and type(entry.Message) == "string"
            and type(entry.Level) == "number" and levelText[entry.Level]
            and type(entry.Timestamp) == "number" and entry.Timestamp == entry.Timestamp
            and entry.Timestamp > -math.huge and entry.Timestamp < math.huge then
            fn(entry)
        end
    end
end

---Returns a text representation of the log level.
function M:LevelText(level)
    return levelText[level] or "Unknown"
end

---Returns true if logging is currently enabled.
function M:IsEnabled()
    return LoggingEnabled() == true
end

---Logs a debug message.
---@param msg string
function M:Debug(msg, ...)
    if not LoggingEnabled() then return end
    local formatted = string.format(msg, ...)
    Write(formatted, M.Level.Debug)
end

---Logs and prints a notification message.
---@param msg string
function M:Notify(msg, ...)
    local formatted = string.format(msg, ...)
    Write(formatted, M.Level.Notify)
end

---Logs and prints the combat lockdown notification message.
function M:NotifyCombatLockdown()
    self:Notify(L["Can't do that during combat."])
end

---Logs a warning message.
---@param msg string
function M:Warning(msg, ...)
    if not LoggingEnabled() then return end
    local formatted = string.format(msg, ...)
    Write(formatted, M.Level.Warning)
end

---Logs a warning message if one hasn't already been logged with the same message.
---@param msg string
function M:WarnOnce(msg, ...)
    if not LoggingEnabled() then return end
    local formatted = string.format(msg, ...)

    if warningsNotified[formatted] then
        return
    end

    local n = 0
    for _ in pairs(warningsNotified) do n = n + 1 end
    if n >= 512 then wow.wipe(warningsNotified) end
    warningsNotified[formatted] = true

    Write(formatted, M.Level.Warning)
end

---Logs an error message if one hasn't already been logged with the same message.
---@param msg string
function M:ErrorOnce(msg, ...)
    if not LoggingEnabled() then return end
    local formatted = string.format(msg, ...)

    if errorsNotified[formatted] then
        return
    end

    local n = 0
    for _ in pairs(errorsNotified) do n = n + 1 end
    if n >= 512 then wow.wipe(errorsNotified) end
    errorsNotified[formatted] = true

    Write(formatted, M.Level.Error)
end

---Logs an error message.
---@param msg string
function M:Error(msg, ...)
    if not LoggingEnabled() then return end
    local formatted = string.format(msg, ...)
    Write(formatted, M.Level.Error)
end

---Logs and prints a critical error message.
---@param msg string
function M:Critical(msg, ...)
    local formatted = string.format(msg, ...)
    Write(formatted, M.Level.Critical)
end

---Logs and prints a critical error bug message.
---@param msg string
function M:Bug(msg, ...)
    local formatted = string.format(msg, ...)

    if bugsNotified[formatted] then
        return
    end

    local n = 0
    for _ in pairs(bugsNotified) do n = n + 1 end
    if n >= 512 then wow.wipe(bugsNotified) end
    bugsNotified[formatted] = true

    Write(formatted .. " Please notify the developer about this.", M.Level.Bug)
end

---Logs a message.
---@param msg string
function M:Log(msg, level, ...)
    local chatLevel = level == M.Level.Notify or level == M.Level.Critical or level == M.Level.Bug
    if not chatLevel and not LoggingEnabled() then return end
    local formatted = string.format(msg, ...)
    Write(formatted, level)
end

---Adds a callback to be invoked whenever a log entry is added.
---@param callback function
function M:AddLogCallback(callback)
    if type(callback) ~= "function" then return end
    for _, existing in ipairs(callbacks) do if existing == callback then return end end
    callbacks[#callbacks + 1] = callback
end

function M:ClearBufferIfDisabled()
    if LoggingEnabled() then
        return
    end

    if not addon.DB then return end
    if type(addon.DB.Log) ~= "table" then addon.DB.Log = wow.CopyTable(addon.Configuration.DbDefaults.Log) end
    if addon.DB.Log then
        addon.DB.Log.Buffer = {}
        addon.DB.Log.Head = 1
        addon.DB.Log.Size = 0
    end
end

function M:Init()
    local frame = wow.CreateFrame("Frame")
    frame:SetScript("OnEvent", OnAddonError)
    frame:RegisterEvent(events.ADDON_ACTION_BLOCKED)
    frame:RegisterEvent(events.ADDON_ACTION_FORBIDDEN)
end
