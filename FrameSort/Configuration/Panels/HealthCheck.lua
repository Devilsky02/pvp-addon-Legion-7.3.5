---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local fsHealth = addon.Health.HealthCheck
local fsConfig = addon.Configuration
local fsLog = addon.Logging.Log
local L = addon.Locale.Current
local M = {}
fsConfig.Panels.Health = M

function M:Build(parent)
    local gap = fsConfig.VerticalSpacing
    local panel = wow.CreateFrame("Frame", nil, parent)
    panel.name = L["Health Check"]
    panel.parent = parent.name

    local scroll = wow.CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", gap, -gap)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -gap - 24, gap)
    local content = wow.CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local function Text(font)
        local text = content:CreateFontString(nil, "ARTWORK", font)
        text:SetJustifyH("LEFT")
        text:SetJustifyV("TOP")
        text:SetWordWrap(true)
        return text
    end

    local title = Text("GameFontNormalLarge")
    title:SetText(L["Health Check"])
    local intro = Text("GameFontWhite")
    intro:SetText(L["Any known issues with configuration or conflicting addons will be shown below."])
    local helpTitle = Text("GameFontNormalLarge")
    helpTitle:SetText(L["Try this"])

    local lines, results = {}, {}
    local healthy = true

    local function Layout()
        local width = math.max(1, scroll:GetWidth() or 0)
        if width <= 1 then
            width = math.max(1, fsConfig:SettingsSize() - gap * 2 - 24)
        end
        content:SetWidth(width)

        local function Place(text, x, y, w)
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
            text:SetWidth(math.max(1, w))
            return math.max(1, text:GetStringHeight() or 0)
        end

        local y = Place(title, 0, 0, width) + gap
        y = y + Place(intro, 0, y, width) + gap

        -- Separate columns sized for the actual translated status labels.
        local statusWidth = 0
        for i = 1, #results do
            local status = lines[i].Result
            status:SetWidth(0)
            statusWidth = math.max(statusWidth, status:GetStringWidth() or 0)
        end
        statusWidth = math.min(math.ceil(statusWidth) + 4, math.floor(width / 3))
        local descriptionWidth = math.max(1, width - statusWidth - gap)

        for i = 1, #results do
            local line = lines[i]
            local h1 = Place(line.Description, 0, y, descriptionWidth)
            local h2 = Place(line.Result, width - statusWidth, y, statusWidth)
            y = y + math.max(h1, h2) + gap
        end

        helpTitle:SetShown(not healthy)
        if not healthy then
            y = y + gap
            y = y + Place(helpTitle, 0, y, width) + gap
        end
        for i, result in ipairs(results) do
            local help = lines[i].Help
            local show = result.Applicable and not result.Passed and result.Help and result.Help ~= ""
            help:SetShown(not not show)
            if show then
                y = y + Place(help, 0, y, width) + gap
            end
        end
        content:SetHeight(math.max(1, y))
        scroll:UpdateScrollChildRect()
    end

    panel:SetScript("OnShow", function()
        healthy, results = fsHealth:IsHealthy()
        if not healthy then
            fsLog:Error("Health check failed.")
        else
            fsLog:Debug("Health check passed successfully.")
        end

        while #lines < #results do
            local line = { Description = Text("GameFontWhite"), Result = Text("GameFontRed"), Help = Text("GameFontWhite") }
            line.Result:SetJustifyH("RIGHT")
            lines[#lines + 1] = line
        end
        for i, line in ipairs(lines) do
            local result = results[i]
            line.Description:SetShown(result ~= nil)
            line.Result:SetShown(result ~= nil)
            line.Help:Hide()
            if result then
                line.Description:SetText(result.Description .. "...")
                if result.Applicable then
                    line.Result:SetText(result.Passed and L["Passed!"] or L["Failed"])
                    line.Result:SetFontObject(result.Passed and "GameFontGreen" or "GameFontRed")
                else
                    line.Result:SetText(L["N/A"])
                    line.Result:SetFontObject("GameFontWhite")
                end
                line.Help:SetText(result.Help and (" - " .. result.Help .. ".") or "")
            end
        end
        Layout()
        scroll:SetVerticalScroll(0)
    end)
    scroll:SetScript("OnSizeChanged", Layout)
    return panel
end
