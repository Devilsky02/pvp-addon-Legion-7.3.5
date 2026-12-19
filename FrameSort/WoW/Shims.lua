-- luacheck: ignore 113
---@diagnostic disable: undefined-global
---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api

-- shims for older clients
local nextFrameId = 1

local function FrameShims(frame)
    -- classic
    if not frame.Text and frame.text then
        frame.Text = frame.text
    end

    if not frame.Text and frame.GetName then
        local name = frame:GetName()
        frame.Text = name and _G[name .. "Text"] or nil
    end

    frame.SetShown = frame.SetShown or function(self, show)
        if show then
            self:Show()
        else
            self:Hide()
        end
    end

    -- wotlk private
    frame.SetAttributeNoHandler = frame.SetAttributeNoHandler or function(self, ...)
        self:SetAttribute(...)
    end

    -- wotlk private
    frame.SetObeyStepOnDrag = frame.SetObeyStepOnDrag or function() end
end

local createFrame = wow.CreateFrame -- luaconv: captures the original before the shim below replaces it

wow.CreateFrame = function(frameType, name, parent, template, id)
    if not name and template == "UICheckButtonTemplate" then
        -- wotlk private requires name to not be nil
        name = "FrameSortLegionWidget" .. nextFrameId
        nextFrameId = nextFrameId + 1
    end

    -- wotlk private doesn't have this
    if template == "BackdropTemplate" and not BackdropTemplateMixin then
        template = nil
    end

    local frame = createFrame(frameType, name, parent, template, id)
    FrameShims(frame)
    if template == "UICheckButtonTemplate" and not frame.Text then
        frame.Text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        frame.Text:SetPoint("LEFT", frame, "RIGHT", 0, 0)
    end
    return frame
end

-- Legion's state driver can emulate only attributes in the state-* namespace.
-- Do not advertise a driver when the underlying secure API is absent.
if type(wow.RegisterAttributeDriver) ~= "function" and type(wow.RegisterStateDriver) == "function" then
    wow.RegisterAttributeDriver = function(frame, attribute, conditional)
        local state = type(attribute) == "string" and attribute:match("^state%-(.+)$")
        if not state then error("Unsupported attribute driver: " .. tostring(attribute), 2) end
        return wow.RegisterStateDriver(frame, state, conditional)
    end
end

if type(wow.UnregisterAttributeDriver) ~= "function" and type(wow.UnregisterStateDriver) == "function" then
    wow.UnregisterAttributeDriver = function(frame, attribute)
        local state = type(attribute) == "string" and attribute:match("^state%-(.+)$")
        if not state then error("Unsupported attribute driver: " .. tostring(attribute), 2) end
        return wow.UnregisterStateDriver(frame, state)
    end
end

-- for unit tests
wow.CopyTable = wow.CopyTable
    or function(t)
        if type(t) ~= "table" then
            return t
        end

        local out = {}
        for k, v in pairs(t) do
            out[k] = wow.CopyTable(v)
        end

        return out
    end

wow.wipe = wow.wipe or function(t)
    for k in pairs(t) do
        t[k] = nil
    end
    return t
end

wow.IsInGroup = wow.IsInGroup
    or function()
        if GetNumGroupMembers then
            return GetNumGroupMembers() > 0
        end

        if GetNumRaidMembers and GetNumRaidMembers() > 0 then
            return true
        end

        if GetNumPartyMembers and GetNumPartyMembers() > 0 then
            return true
        end

        return false
    end

wow.IsInRaid = wow.IsInRaid or function()
    if GetNumRaidMembers and GetNumRaidMembers() > 0 then
        return true
    end

    return false
end

wow.GetTimePreciseSec = wow.GetTimePreciseSec or function()
    return GetTime()
end

wow.issecretvalue = wow.issecretvalue or function()
    return false
end

wow.GetAddOnEnableState = function(name, character)
    -- in wotlk private 3.4.3 C_AddOns exists but C_AddOns.GetAddOnEnableState doesn't
    if type(wow.C_AddOns) == "table" and type(wow.C_AddOns.GetAddOnEnableState) == "function" then
        return wow.C_AddOns.GetAddOnEnableState(name, character)
    end

    if type(GetAddOnEnableState) == "function" then
        -- argument order is reversed
        return GetAddOnEnableState(character, name)
    end

    local getAddonInfo = type(wow.C_AddOns) == "table" and wow.C_AddOns.GetAddOnInfo
    if type(getAddonInfo) ~= "function" then getAddonInfo = GetAddOnInfo end

    if type(getAddonInfo) ~= "function" then
        return 0
    end

    local _, _, _, loadable, reason, _, _ = getAddonInfo(name)

    if loadable and not reason then
        return 1
    else
        return 0
    end
end
