--[[-----------------------------------------------------------------------------
Button Widget
Graphical Button.
-------------------------------------------------------------------------------]]
local Type, Version = "Button", 25
local AceGUI = OmniBarCompatLibStub and OmniBarCompatLibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

-- Lua APIs
local pairs = pairs

-- WoW APIs
local _G = _G
local PlaySound, CreateFrame, UIParent = PlaySound, CreateFrame, UIParent

--[[-----------------------------------------------------------------------------
Scripts
-------------------------------------------------------------------------------]]
local function Button_OnClick(frame, ...)
	AceGUI:ClearFocus()
	PlaySound(852) -- SOUNDKIT.IG_MAINMENU_OPTION
	frame.obj:Fire("OnClick", ...)
end

local function Control_OnEnter(frame)
	frame.obj:Fire("OnEnter")
end

local function Control_OnLeave(frame)
	frame.obj:Fire("OnLeave")
end

--[[-----------------------------------------------------------------------------
Methods
-------------------------------------------------------------------------------]]
local function LayoutText(self, width)
    local text = self.text
    text:SetWidth(math.max(1, (width or self.frame.width or 200) - 30))
    text:SetHeight(0)
    local height = math.max(16, math.ceil(text:GetStringHeight() or 0))
    text:SetHeight(height)
    self:SetHeight(math.max(24, height + 8))
end

local function FitAutoWidth(self)
    self.text:SetWidth(0)
    self.text:SetHeight(0)
    self:SetWidth(math.max(30, math.ceil(self.text:GetStringWidth() or 0) + 30))
end

local methods = {
	["OnAcquire"] = function(self)
		-- restore default values
		self:SetAutoWidth(false)
		self:SetText()
		self:SetWidth(200)
		self:SetDisabled(false)
	end,

	-- ["OnRelease"] = nil,

	["OnWidthSet"] = function(self, width)
        LayoutText(self, width)
	end,

	["SetText"] = function(self, text)
		self.text:SetText(text or "")
		if self.autoWidth then FitAutoWidth(self) else LayoutText(self) end
	end,

	["SetAutoWidth"] = function(self, autoWidth)
		self.autoWidth = autoWidth
		if self.autoWidth then FitAutoWidth(self) end
	end,

	["SetDisabled"] = function(self, disabled)
		self.disabled = disabled
		if disabled then
			self.frame:Disable()
		else
			self.frame:Enable()
		end
	end
}

--[[-----------------------------------------------------------------------------
Constructor
-------------------------------------------------------------------------------]]
local function Constructor()
	local name = "OmniBarCompat_AceGUI30Button" .. AceGUI:GetNextWidgetNum(Type)
	local frame = CreateFrame("Button", name, UIParent, "UIPanelButtonTemplate")
	frame:Hide()

	frame:EnableMouse(true)
	frame:SetScript("OnClick", Button_OnClick)
	frame:SetScript("OnEnter", Control_OnEnter)
	frame:SetScript("OnLeave", Control_OnLeave)

	local text = frame:GetFontString()
	text:ClearAllPoints()
	text:SetPoint("CENTER", frame, "CENTER", 0, 0)
	text:SetJustifyV("MIDDLE")
    text:SetJustifyH("CENTER")
    text:SetWordWrap(true)
    text:SetNonSpaceWrap(true)

	local widget = {
		text  = text,
		frame = frame,
		type  = Type
	}
	for method, func in pairs(methods) do
		widget[method] = func
	end

	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
