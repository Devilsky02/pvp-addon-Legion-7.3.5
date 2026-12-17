---@type string, Addon
local _, addon = ...
local fsSorting = addon.Modules.Sorting
local fsConfig = addon.Configuration
local fsScheduler = addon.Scheduling.Scheduler
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local minSpacing = -1
local maxSpacing = 100
local systemChange = false
local L = addon.Locale.Current
local M = {}
fsConfig.Panels.Spacing = M

local function ConfigureSlider(slider, value)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minSpacing, maxSpacing)
    slider:SetValue(value)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetHeight(20)
    slider:SetWidth(400)

    local name = slider:GetName()
    local low = (name and _G[name .. "Low"]) or slider.Low or slider:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    local high = (name and _G[name .. "High"]) or slider.High or slider:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    if not (name and _G[name .. "Low"]) and not slider.Low then slider.Low=low;low:SetPoint("TOPLEFT",slider,"BOTTOMLEFT",0,0) end
    if not (name and _G[name .. "High"]) and not slider.High then slider.High=high;high:SetPoint("TOPRIGHT",slider,"BOTTOMRIGHT",0,0) end

    if low and high then
        low:SetText(minSpacing)
        high:SetText(maxSpacing)
    else
        fsLog:Bug("Unable to configure low/high slider values.")
    end
end

local function ConfigureEditBox(box, value)
    box:SetFontObject("GameFontWhite")
    box:SetSize(50, 20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(math.log10(maxSpacing) + 1)
    box:SetText(tostring(value))
    box:SetCursorPosition(0)
    box:SetJustifyH("CENTER")
    box:SetCursorPosition(0)
end

local function ApplySpacing()
    fsScheduler:RunWhenCombatEnds(function()
        fsSorting:Run()
    end, "ApplySpacingConfig")
end

local function SetValue(auto, slider, box)
    local value = tonumber(auto)

    if not value or value ~= value or value < minSpacing or value > maxSpacing then
        box:SetFontObject("GameFontRed")
        return nil
    end

    local text = tostring(value)
    box:SetFontObject("GameFontWhite")

    systemChange = true
    box:SetText(text)
    slider:SetValue(value)
    systemChange = false

    return value
end

local function BuildSpacingOptions(panel, parentAnchor, name, sliderPrefix, spacing, addX, addY, additionalTopSpacing)
    local verticalSpacing = fsConfig.VerticalSpacing
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", parentAnchor, "BOTTOMLEFT", 0, -(verticalSpacing + additionalTopSpacing))
    title:SetText(name)

    local anchor = title

    if addX then
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontWhite")
        label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -verticalSpacing)
        label:SetText(L["Horizontal"])

        local slider = wow.CreateFrame("Slider", "FrameSortSld" .. sliderPrefix .. "XSpacing", panel, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -verticalSpacing)
        ConfigureSlider(slider, spacing.Horizontal)

        local box = wow.CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        box:SetPoint("CENTER", slider, "CENTER", 0, 30)
        ConfigureEditBox(box, spacing.Horizontal)

        slider.EditBox = box

        slider:SetScript("OnValueChanged", function(_, sliderValue, userInput)
            if systemChange or (userInput ~= nil and not userInput) then
                -- wotlk private doesn't have the userInput flag for sliders, but it does for text boxes
                -- so check our own flag
                return
            end

            local value = SetValue(sliderValue, slider, box)
            if value and spacing.Horizontal ~= value then
                spacing.Horizontal = value
                fsConfig:NotifyChanged()
                ApplySpacing()
            end
        end)

        box:SetScript("OnTextChanged", function(_, userInput)
            if systemChange or not userInput then
                return
            end

            local value = SetValue(box:GetText(), slider, box)
            if value and spacing.Horizontal ~= value then
                spacing.Horizontal = value
                fsConfig:NotifyChanged()
                ApplySpacing()
            end
        end)

        anchor = slider
    end

    if addY then
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontWhite")
        label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -verticalSpacing)
        label:SetText(L["Vertical"])

        local slider = wow.CreateFrame("Slider", "FrameSortSld" .. sliderPrefix .. "YSpacing", panel, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -verticalSpacing)
        ConfigureSlider(slider, spacing.Vertical)

        local box = wow.CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        box:SetPoint("CENTER", slider, "CENTER", 0, 30)
        ConfigureEditBox(box, spacing.Vertical)

        slider.EditBox = box

        slider:SetScript("OnValueChanged", function(_, sliderValue, userInput)
            if systemChange or (userInput ~= nil and not userInput) then
                return
            end

            local value = SetValue(sliderValue, slider, box)
            if value and spacing.Vertical ~= value then
                spacing.Vertical = value
                fsConfig:NotifyChanged()
                ApplySpacing()
            end
        end)

        box:SetScript("OnTextChanged", function(_, userInput)
            if systemChange or not userInput then
                return
            end

            local value = SetValue(box:GetText(), slider, box)

            if value and spacing.Vertical ~= value then
                spacing.Vertical = value
                fsConfig:NotifyChanged()
                ApplySpacing()
            end
        end)

        anchor = slider
    end

    return anchor
end

local function RefreshValues()
    local spacing = addon.DB.Options.Spacing
    for _, area in ipairs({"Party", "Raid", "EnemyArena"}) do
        local x = _G["FrameSortSld" .. area .. "XSpacing"]
        local y = _G["FrameSortSld" .. area .. "YSpacing"]
        if x and x.EditBox then SetValue(spacing[area].Horizontal, x, x.EditBox) end
        if y and y.EditBox then SetValue(spacing[area].Vertical, y, y.EditBox) end
    end
end

function M:Build(parent)
    local verticalSpacing = fsConfig.VerticalSpacing
    local panel = wow.CreateFrame("Frame", nil, parent)
    panel.name = L["Spacing"]
    panel.parent = parent.name

    panel:SetScript("OnShow", RefreshValues)
    fsConfig:RegisterConfigurationChangedCallback(RefreshValues)

    local spacingTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    spacingTitle:SetPoint("TOPLEFT", panel, verticalSpacing, -verticalSpacing)
    spacingTitle:SetText(L["Spacing"])

    local lines = {
        L["Add some spacing between party, raid, and arena frames."],
        L["This only applies to Blizzard frames."],
    }

    local anchor = fsConfig:TextBlock(lines, panel, spacingTitle)
    local config = addon.DB.Options.Spacing

    -- Legion uses CompactRaidFrameContainer for raid-style parties, and the
    -- standard ArenaEnemyFrame buttons may be loaded only on entering arena.
    -- All three existing settings are applicable even before those frames exist.
    anchor = BuildSpacingOptions(panel, anchor, L["Party"], "Party", config.Party, true, true, 0)
    anchor = BuildSpacingOptions(panel, anchor, L["Raid"], "Raid", config.Raid, true, true, verticalSpacing)
    BuildSpacingOptions(panel, anchor, L["Enemy Arena"], "EnemyArena", config.EnemyArena, true, true, verticalSpacing)

    return panel
end
