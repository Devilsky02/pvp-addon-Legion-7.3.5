---@type string, Addon
local _, addon = ...
local fsProviders = addon.Providers
local fsEnumerable = addon.Collections.Enumerable
local fsCompare = addon.Modules.Sorting.Comparer
local fsFrame = addon.WoW.Frame
local wowEx = addon.WoW.WowEx
local fsLog = addon.Logging.Log

---@class SortedFrames
local M = {}
addon.Modules.Sorting.SortedFrames = M

local function VisualOrder(frames)
    return fsEnumerable
        :From(frames)
        :Where(function(x)
            return x.IsVisible and x:IsVisible()
        end)
        :OrderBy(function(x, y)
            return fsCompare:CompareTopLeftFuzzy(x, y)
        end)
        :ToTable()
end

-- Isolate provider reads, including geometry comparison, and retain priority.
local function ReadProvider(provider, arena, sort)
    local ok, frames = pcall(function()
        local list
        if arena then
            list=fsFrame:ArenaFrames(provider,true)
        else
            list=fsFrame:RaidFrames(provider,true)
            if not list or #list==0 then list=fsFrame:PartyFrames(provider,true) end
        end
        if not list or #list==0 then return nil end
        if sort then list=VisualOrder(list) end
        if #list>0 then return list end
    end)
    if not ok then
        fsLog:Error("Visual frame provider read failed: %s", tostring(frames))
        return nil
    end
    return frames
end

local function Frames(arena, sort)
    local blizzard=fsProviders.Blizzard
    local providers=fsProviders:EnabledNotSelfManaged() or {}
    for _,provider in ipairs(providers) do
        if provider==blizzard then
            local frames=ReadProvider(provider,arena,sort)
            if frames then return frames end
            break
        end
    end
    for _,provider in ipairs(providers) do
        if provider~=blizzard then
            local frames=ReadProvider(provider,arena,sort)
            if frames then return frames end
        end
    end
    return {}
end

---Returns friendly frames in visual order by default, preferring Blizzard.
function M:FriendlyFrames(sort)
    if sort==nil then sort=true end
    return Frames(false,sort)
end

---Returns arena frames in visual order, never outside an arena.
function M:ArenaFrames()
    if not wowEx.IsInstanceArena() then return {} end
    return Frames(true,true)
end
