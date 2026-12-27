---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local events = addon.WoW.Events
local capabilities = addon.WoW.Capabilities
local fsLog = addon.Logging.Log
---@class Scheduler: IProcessEvents
local M = {}
addon.Scheduling.Scheduler = M

local enteringWorldOnceCallbacks = {}
local combatEndCallbacks = {}
local combatEndKeyedCallbacks = {}

local function Invoke(callback)
    local ok, err = pcall(callback)
    if not ok then fsLog:Error("Scheduled callback failed: %s", tostring(err)) end
end
local function OnCombatEnded()
    -- Do not consume protected work until lockdown has actually ended.
    if wow.InCombatLockdown() then return end
    local pending = combatEndCallbacks
    combatEndCallbacks = {}
    for i, callback in ipairs(pending) do
        if wow.InCombatLockdown() then
            -- Preserve FIFO order, including work queued by a callback.
            local queued = combatEndCallbacks
            combatEndCallbacks = {}
            for j = i, #pending do combatEndCallbacks[#combatEndCallbacks + 1] = pending[j] end
            for _, item in ipairs(queued) do combatEndCallbacks[#combatEndCallbacks + 1] = item end
            return
        end
        Invoke(callback)
    end

    -- Keep keyed entries live until execution so a newer request can replace
    -- or cancel a stale callback even while this batch is being drained.
    local keys = {}
    for key in pairs(combatEndKeyedCallbacks) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do
        if wow.InCombatLockdown() then return end
        local callback = combatEndKeyedCallbacks[key]
        combatEndKeyedCallbacks[key] = nil
        if callback then Invoke(callback) end
    end
end
local function OnEnteringWorld()
    local pending = enteringWorldOnceCallbacks
    enteringWorldOnceCallbacks = {}
    for _, callback in ipairs(pending) do Invoke(callback) end
end

local fallbackTimer, fallbackQueue
local function After(seconds, callback)
    if not callback then
        fsLog:Error("Scheduler:After() - callback must not be nil.")
        return
    end

    if not capabilities.HasC_Timer() then
        -- One reusable timer frame; callbacks may enqueue further work.
        if not fallbackTimer then
            fallbackQueue = {}
            fallbackTimer = wow.CreateFrame("Frame")
        end
        fallbackQueue[#fallbackQueue + 1] = { remaining = seconds, callback = callback }
        fallbackTimer:SetScript("OnUpdate", function(self, elapsed)
            local previous = fallbackQueue
            fallbackQueue = {}
            for _, item in ipairs(previous) do
                item.remaining = item.remaining - elapsed
                if item.remaining <= 0 then Invoke(item.callback)
                else fallbackQueue[#fallbackQueue + 1] = item end
            end
            if #fallbackQueue == 0 then self:SetScript("OnUpdate", nil); self:Hide() end
        end)
        fallbackTimer:Show()
        return
    end

    wow.C_Timer.After(seconds, function() Invoke(callback) end)
end

---Invokes the callback on the next frame.
---@param callback fun()
function M:RunNextFrame(callback)
    After(0, callback)
end

--- Invokes the callback after the specified number of seconds.
---@param callback fun()
---@param seconds number
function M:RunAfter(seconds, callback)
    After(seconds, callback)
end

---Invokes the callback once combat ends.
---@param key string? an optional key which will ensure only the latest callback provided with the same key will be executed.
---@param callback fun()
function M:RunWhenCombatEnds(callback, key)
    if not callback then
        fsLog:Error("Scheduler:RunWhenCombatEnds() - callback must not be nil.")
        return
    end

    if not wow.InCombatLockdown() then
        if key then combatEndKeyedCallbacks[key] = nil end
        Invoke(callback)
        return
    end

    if key then
        combatEndKeyedCallbacks[key] = callback
    else
        combatEndCallbacks[#combatEndCallbacks + 1] = callback
    end
end

function M:RunWhenEnteringWorldOnce(callback)
    if not callback then
        fsLog:Error("Scheduler:RunWhenEnteringWorldOnce() - callback must not be nil.")
        return
    end

    enteringWorldOnceCallbacks[#enteringWorldOnceCallbacks + 1] = callback
end

function M:ProcessEvent(event)
    if event == events.PLAYER_REGEN_ENABLED then
        OnCombatEnded()
    elseif event == events.PLAYER_ENTERING_WORLD then
        OnEnteringWorld()
    end
end
