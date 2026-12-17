---@type string, Addon
local _, addon = ...
local fsConfig = addon.Configuration
local wow = addon.WoW.Api
local L = addon.Locale.Current
local M = {}
fsConfig.Panels.SortingMethod = M

function M:Build(parent)
    local verticalSpacing = fsConfig.VerticalSpacing
    local panel = wow.CreateFrame("Frame", nil, parent)
    panel.name = L["Sorting Method"]
    panel.parent = parent.name

    local secure = wow.CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    -- not sure why, but checkbox left seems to be off by about 4 units by default
    secure:SetPoint("TOPLEFT", panel, verticalSpacing - 4, -verticalSpacing + 4)
    secure.Text:SetText(L["Secure"] .. (wow.GetLocale() == "ruRU" and " (Legion)" or " (Legion)"))
    secure.Text:SetFontObject("GameFontNormalLarge")
    secure:SetChecked(addon.DB.Options.Sorting.Method == fsConfig.SortingMethod.Secure)

    local secureDescription = wow.GetLocale() == "ruRU" and "Legion: динамическая сортировка компактных рамок Blizzard, совместимых защищённых контейнеров и видимых противников sArena по доступным данным. Позиционные #FS-макросы ограничивают соответствующую сторону. Новые специализации и неподдерживаемые изменения обрабатываются после боя." or "Legion: dynamic Blizzard compact frames, compatible protected containers and visible sArena opponents using available data. Positional #FS macros restrict the affected side. New specialization data and unsupported changes are processed after combat."
    local anchor = fsConfig:MultilineTextBlock(secureDescription, panel, secure)

    local traditional = wow.CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    traditional:SetPoint("TOPLEFT", anchor, -4, -verticalSpacing * 2)
    traditional.Text:SetText(L["Traditional"])
    traditional.Text:SetFontObject("GameFontNormalLarge")
    traditional:SetChecked(addon.DB.Options.Sorting.Method == fsConfig.SortingMethod.Traditional)

    local traditionalDescription = L["SortingMethod_Traditional_Description"]
    anchor = fsConfig:MultilineTextBlock(traditionalDescription, panel, traditional)

    local reloadReminder = panel:CreateFontString(nil, "ARTWORK", "GameFontRed")
    reloadReminder:SetPoint("TOPLEFT", anchor, 0, -verticalSpacing * 2)
    reloadReminder:SetText(L["Please reload after changing these settings."])

    local reloadButton = wow.CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reloadButton:SetPoint("TOPLEFT", reloadReminder, 0, -verticalSpacing * 1.5)
    reloadButton:SetWidth(100)
    reloadButton:SetText(L["Reload"])
    reloadButton:SetScript("OnClick", function()
        if not wow.InCombatLockdown() then wow.ReloadUI() end
    end)
    reloadButton:SetShown(false)

    local function setSortingMethod(method)
        if method == fsConfig.SortingMethod.Secure then
            traditional:SetChecked(false)
        elseif method == fsConfig.SortingMethod.Traditional then
            secure:SetChecked(false)
        end

        addon.DB.Options.Sorting.Method = method
        reloadButton:SetShown(true)
    end

    secure:SetScript("OnClick", function()
        if not secure:GetChecked() then
            secure:SetChecked(true)
            return
        end

        setSortingMethod(fsConfig.SortingMethod.Secure)
    end)

    traditional:SetScript("OnClick", function()
        if not traditional:GetChecked() then
            traditional:SetChecked(true)
            return
        end

        setSortingMethod(fsConfig.SortingMethod.Traditional)
    end)

    return panel
end
