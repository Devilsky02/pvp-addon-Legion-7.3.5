---@type string, Addon
local _, addon = ...
local fsConfig = addon.Configuration
local fsLog = addon.Logging.Log
local fsInspector = addon.Modules.Inspector
local wow = addon.WoW.Api
local capabilities = addon.WoW.Capabilities
local callbacks = {}
local openMenu

fsConfig.VerticalSpacing = 12
fsConfig.HorizontalSpacing = 50
fsConfig.TextMaxWidth = 600
fsConfig.DiscordUrl = "https://discord.gg/bF3XkyuU3E"

-- A partial modern Settings namespace must not disable Legion's native
-- InterfaceOptions registration and navigation.
local function HasModernSettings()
    local settings=wow.Settings
    return type(settings)=="table" and type(settings.RegisterCanvasLayoutCategory)=="function"
        and type(settings.RegisterAddOnCategory)=="function"
        and type(settings.RegisterCanvasLayoutSubcategory)=="function"
        and type(settings.OpenToCategory)=="function"
end

local function AddCategory(panel)
    if HasModernSettings() then
        local category = wow.Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        wow.Settings.RegisterAddOnCategory(category)

        return category
    elseif type(wow.InterfaceOptions_AddCategory) == "function" then
        wow.InterfaceOptions_AddCategory(panel)

        return panel
    else
        fsLog:Critical("Unable to add options category.")
    end

    return nil
end

local function AddSubCategory(parentCategory, panel)
    if HasModernSettings() then
        assert(parentCategory)
        wow.Settings.RegisterCanvasLayoutSubcategory(parentCategory, panel, panel.name)
    elseif type(wow.InterfaceOptions_AddCategory) == "function" then
        wow.InterfaceOptions_AddCategory(panel)
    else
        fsLog:Critical("Unable to add options sub category.")
    end
end

function fsConfig:RegisterConfigurationChangedCallback(callback)
    if type(callback) ~= "function" then return end
    for _, existing in ipairs(callbacks) do if existing == callback then return end end
    callbacks[#callbacks + 1] = callback
end

function fsConfig:NotifyChanged()
    fsLog:Debug("Configuration has changed.")

    for _, callback in ipairs(callbacks) do
        local ok, err = pcall(callback)
        if not ok then
            fsLog:Error("Configuration changed callback failed: %s.", tostring(err) or "unknown")
        end
    end
end

---Shows a tooltip when the mouse hovers over the frame.
---@param frame table the frame to attach the tooltip to.
---@param title string the tooltip heading.
---@param description string the tooltip body.
function fsConfig:Tooltip(frame, title, description)
    frame:HookScript("OnEnter", function()
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(description, 1, 1, 1, true)
        GameTooltip:Show()
    end)

    frame:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return frame
end

function fsConfig:TextLine(line, parent, anchor, font, verticalSpacing)
    local fstring = parent:CreateFontString(nil, "ARTWORK", font or "GameFontWhite")
    fstring:SetSpacing(0)

    if anchor then
        fstring:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, verticalSpacing)
    end

    fstring:SetWidth(fsConfig.TextMaxWidth)
    fstring:SetJustifyH("LEFT")

    if line then
        fstring:SetText(line)
    end

    return fstring
end

function fsConfig:TextBlock(lines, parent, anchor)
    local textAnchor = anchor

    for i, line in ipairs(lines) do
        textAnchor = fsConfig:TextLine(line, parent, textAnchor, nil, i == 1 and -fsConfig.VerticalSpacing or -fsConfig.VerticalSpacing / 2)
    end

    return textAnchor
end

function fsConfig:MultilineTextBlock(text, parent, anchor)
    local lines = {}

    for str in string.gmatch(text, "([^\n]+)") do
        str = string.gsub(str, "\\n", "")
        lines[#lines + 1] = str
    end

    return fsConfig:TextBlock(lines, parent, anchor)
end

function fsConfig:Dropdown(parent, items, getValue, setSelected, getText)
    local dd = wow.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    dd:SetSize(160, 24)
    local menu = wow.CreateFrame("Frame", nil, dd)
    menu:SetFrameStrata("DIALOG")
    menu:SetPoint("TOPLEFT", dd, "BOTTOMLEFT", 0, -2)
    menu:SetSize(200, #items * 22 + 8)
    menu:SetBackdrop({bgFile = "Interface/Tooltips/UI-Tooltip-Background", edgeFile = "Interface/Tooltips/UI-Tooltip-Border", edgeSize = 12, insets = {left=3,right=3,top=3,bottom=3}})
    menu:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
    menu:EnableMouse(true)
    menu:Hide()
    local function label(value) return getText and getText(value) or tostring(value) end
    function dd:FrameSortRefresh() self:SetText(label(getValue()) .. "  v") end
    for index, item in ipairs(items) do
        local value = item
        local button = wow.CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
        button:SetSize(190, 22)
        button:SetPoint("TOPLEFT", menu, "TOPLEFT", 5, -4-(index-1)*22)
        button:SetText(label(value))
        button:SetScript("OnClick", function()
            menu:Hide()
            setSelected(value)
            dd:FrameSortRefresh()
        end)
    end
    menu:SetScript("OnHide", function() if openMenu == menu then openMenu = nil end end)
    dd:HookScript("OnHide", function() menu:Hide() end)
    dd:SetScript("OnClick", function()
        if menu:IsShown() then menu:Hide(); return end
        if openMenu then openMenu:Hide() end
        openMenu = menu
        menu:Show()
    end)
    dd:FrameSortRefresh()
    return dd
end

function fsConfig:SettingsSize()
    local settingsContainer = wow.SettingsPanel and wow.SettingsPanel.Container

    if settingsContainer then
        return settingsContainer:GetWidth(), settingsContainer:GetHeight()
    end

    if wow.InterfaceOptionsFramePanelContainer then
        return wow.InterfaceOptionsFramePanelContainer:GetWidth(), wow.InterfaceOptionsFramePanelContainer:GetHeight()
    end

    fsLog:Error("Unable to determine configuration panel width.")

    return 600, 600
end

function fsConfig:Init()
    local panel = wow.CreateFrame("ScrollFrame", nil, nil, "UIPanelScrollFrameTemplate")
    panel.name = "FrameSort"

    local main = wow.CreateFrame("Frame")
    local width, height = fsConfig:SettingsSize()

    main:SetWidth(width)
    main:SetHeight(height)

    panel:SetScrollChild(main)

    local category = AddCategory(panel)

    if not category then
        return
    end

    local panels = fsConfig.Panels
    panels.Sorting:Build(main)

    local specOrdering = panels.SpecOrdering:Build(panel)
    local specPriority = fsInspector:CanRun() and panels.SpecPriority:Build(panel)
    local sortingMethod = panels.SortingMethod:Build(panel)
    local autoLeader = capabilities.HasSoloShuffle() and panels.AutoLeader:Build(panel)
    local keybinding = panels.Keybinding:Build(panel)
    local macro = panels.Macro:Build(panel)
    local variables = panels.MacroVariables:Build(panel)
    local spacing = panels.Spacing:Build(panel)
    local nameplates = panels.Nameplates:Build(panel)
    local misc = panels.Miscellaneous:Build(panel)
    local addons = panels.Addons:Build(panel)
    local api = panels.Api:Build(panel)
    local health = panels.Health:Build(panel)
    local locale = panels.Locale:Build(panel)
    local discord = panels.Discord:Build(panel)
    local log = panels.Log:Build(panel)

    AddSubCategory(category, specOrdering)

    if specPriority then
        AddSubCategory(category, specPriority)
    end

    AddSubCategory(category, sortingMethod)

    if autoLeader then
        AddSubCategory(category, autoLeader)
    end

    AddSubCategory(category, keybinding)
    AddSubCategory(category, macro)
    AddSubCategory(category, variables)
    AddSubCategory(category, spacing)
    AddSubCategory(category, nameplates)
    AddSubCategory(category, misc)
    AddSubCategory(category, addons)
    AddSubCategory(category, health)
    AddSubCategory(category, api)
    AddSubCategory(category, discord)
    AddSubCategory(category, locale)
    AddSubCategory(category, log)

    SLASH_FRAMESORT1 = "/fs"
    SLASH_FRAMESORT2 = "/framesort"

    wow.SlashCmdList.FRAMESORT = function(msg)
        if msg == "status" then
            local att = _G.ATT and type(_G.ATT.GetFrameSortSpec) == "function"
            local friendly, enemy = addon.Modules.Sorting.Secure.InCombat:Status()
            local dynamic, reject = addon.Modules.Sorting.Secure.Dynamic:Status()
            print("FrameSort " .. (wow.GetAddOnMetadata("FrameSort", "Version") or "Legion UWoW") .. ": " .. (addon.Loaded and "loaded" or "not loaded") .. "; prepared secure slots=" .. friendly .. "/" .. enemy .. "; dynamic=" .. dynamic .. "; dynamic reject=" .. tostring(reject or "none") .. "; SortGroup=" .. tostring(addon.WoW.SortGroupActive()) .. "; ATT bridge=" .. tostring(not not att))
            return
        end
        if wow.InCombatLockdown() then fsLog:NotifyCombatLockdown(); return end
        if HasModernSettings() then
            assert(category)

            if not wow.InCombatLockdown() or capabilities.CanOpenOptionsDuringCombat() then
                wow.Settings.OpenToCategory(category:GetID())
            else
                fsLog:NotifyCombatLockdown()
            end
        elseif type(wow.InterfaceOptionsFrame_OpenToCategory) == "function" then
            -- workaround the classic bug where the first call opens the Game interface
            -- and a second call is required
            wow.InterfaceOptionsFrame_OpenToCategory(panel)
            wow.InterfaceOptionsFrame_OpenToCategory(panel)
        end
    end
end
