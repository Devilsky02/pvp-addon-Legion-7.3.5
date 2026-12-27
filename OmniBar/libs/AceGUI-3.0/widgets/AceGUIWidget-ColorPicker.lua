--[[-----------------------------------------------------------------------------
ColorPicker Widget
-------------------------------------------------------------------------------]]
local Type, Version = "ColorPicker", 30
local AceGUI = OmniBarCompatLibStub and OmniBarCompatLibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

-- Lua APIs
local pairs = pairs

-- WoW APIs
local CreateFrame, UIParent = CreateFrame, UIParent

-- Unfortunately we have no way to realistically detect if a client uses inverted alpha
-- as no API will tell you. Wrath uses the old colorpicker, era uses the new one, both are inverted
local INVERTED_ALPHA = not WOW_PROJECT_ID or (WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE)

--[[-----------------------------------------------------------------------------
Support functions
-------------------------------------------------------------------------------]]
local function ColorCallback(self, r, g, b, a, confirmed)
	local changed = r ~= self.r or g ~= self.g or b ~= self.b or a ~= self.a
	if changed then self:SetColor(r, g, b, a) end
	if confirmed then
		self:Fire("OnValueConfirmed", r, g, b, a)
	elseif changed then
		self:Fire("OnValueChanged", r, g, b, a)
	end
end

local function ReleasePicker(self)
	local owns = self.pickerFunc and ColorPickerFrame.func == self.pickerFunc
	self.pickerToken, self.pickerFunc = nil, nil
	if owns then
		ColorPickerFrame.func, ColorPickerFrame.opacityFunc, ColorPickerFrame.cancelFunc = nil, nil, nil
		ColorPickerFrame:Hide()
	end
end

--[[-----------------------------------------------------------------------------
Scripts
-------------------------------------------------------------------------------]]
local function Control_OnEnter(frame)
	frame.obj:Fire("OnEnter")
end

local function Control_OnLeave(frame)
	frame.obj:Fire("OnLeave")
end

local function ColorSwatch_OnClick(frame)
	local self = frame.obj
	if self.disabled then return end
	ReleasePicker(self)
	ColorPickerFrame:Hide()
	ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	ColorPickerFrame:SetFrameLevel(frame:GetFrameLevel() + 10)
	ColorPickerFrame:SetClampedToScreen(true)

	local token = {}
	self.pickerToken = token
	local r0, g0, b0, a0 = self.r, self.g, self.b, self.a or 1
	local initializing = true
	local function active()
		return self.pickerToken == token and not self.disabled and not initializing
	end
	local function finish(r, g, b, a)
		-- Invalidate callbacks before Fire: AceConfigDialog may release/reuse us.
		ReleasePicker(self)
		ColorCallback(self, r, g, b, self.HasAlpha and a or 1, true)
	end
	if type(ColorPickerFrame.SetupColorPickerAndShow) == "function" then
		local function read()
			local r, g, b = ColorPickerFrame:GetColorRGB()
			local a = self.HasAlpha and ColorPickerFrame:GetColorAlpha() or 1
			if self.HasAlpha and INVERTED_ALPHA then a = 1 - a end
			return r, g, b, a
		end
		local function update(isAlpha)
			if not active() then return end
			local r, g, b, a = read()
			if ColorPickerFrame:IsVisible() then ColorCallback(self, r, g, b, a, false)
			elseif isAlpha then finish(r, g, b, a) end
		end
		ColorPickerFrame:SetupColorPickerAndShow({r = r0, g = g0, b = b0,
			hasOpacity = self.HasAlpha, opacity = INVERTED_ALPHA and (1 - a0) or a0,
			swatchFunc = function() update(false) end,
			opacityFunc = function() update(true) end,
			cancelFunc = function() if active() then finish(r0, g0, b0, a0) end end})
		initializing = false
		AceGUI:ClearFocus()
		return
	end

	local function colorFunc()
		if not active() or ColorPickerFrame.func ~= self.pickerFunc then return end
		-- On OK, the opacity callback is the final confirmation, even without alpha.
		if not ColorPickerFrame:IsVisible() then return end
		local r, g, b = ColorPickerFrame:GetColorRGB()
		ColorCallback(self, r, g, b, self.HasAlpha and (1 - OpacitySliderFrame:GetValue()) or 1, false)
	end
	self.pickerFunc = colorFunc
	ColorPickerFrame.func = colorFunc
	ColorPickerFrame.hasOpacity = self.HasAlpha
	ColorPickerFrame.opacityFunc = function()
		if not active() or ColorPickerFrame.func ~= colorFunc then return end
		local r, g, b = ColorPickerFrame:GetColorRGB()
		local a = self.HasAlpha and (1 - OpacitySliderFrame:GetValue()) or 1
		if ColorPickerFrame:IsVisible() then ColorCallback(self, r, g, b, a, false)
		else finish(r, g, b, a) end
	end
	ColorPickerFrame.cancelFunc = function()
		if not active() or ColorPickerFrame.func ~= colorFunc then return end
		finish(r0, g0, b0, a0)
	end
	if self.HasAlpha then ColorPickerFrame.opacity = 1 - a0 end
	ColorPickerFrame:SetColorRGB(r0, g0, b0)
	ColorPickerFrame:Show()
	initializing = false
	AceGUI:ClearFocus()
end

--[[-----------------------------------------------------------------------------
Methods
-------------------------------------------------------------------------------]]
local function LayoutLabel(self, width)
    local label = self.text
    label:SetWidth(math.max(1, (width or self.frame.width or 200) - 23))
    label:SetHeight(0)
    local height = math.max(18, math.ceil(label:GetStringHeight() or 0))
    label:SetHeight(height)
    self:SetHeight(math.max(24, height + 6))
end

local methods = {
	["OnAcquire"] = function(self)
		self:SetHeight(24)
		self:SetWidth(200)
		self:SetHasAlpha(false)
		self:SetColor(0, 0, 0, 1)
		self:SetDisabled(nil)
		self:SetLabel(nil)
	end,

	["OnRelease"] = ReleasePicker,

	["OnWidthSet"] = function(self, width)
        LayoutLabel(self, width)
	end,

	["SetLabel"] = function(self, text)
		self.text:SetText(text or "")
        LayoutLabel(self)
	end,

	["SetColor"] = function(self, r, g, b, a)
		self.r = r
		self.g = g
		self.b = b
		self.a = a or 1
		self.colorSwatch:SetVertexColor(r, g, b, a)
	end,

	["SetHasAlpha"] = function(self, HasAlpha)
		self.HasAlpha = HasAlpha
	end,

	["SetDisabled"] = function(self, disabled)
		self.disabled = disabled
		if self.disabled then
			self.frame:Disable()
			self.text:SetTextColor(0.5, 0.5, 0.5)
		else
			self.frame:Enable()
			self.text:SetTextColor(1, 1, 1)
		end
	end
}

--[[-----------------------------------------------------------------------------
Constructor
-------------------------------------------------------------------------------]]
local function Constructor()
	local frame = CreateFrame("Button", nil, UIParent)
	frame:Hide()

	frame:EnableMouse(true)
	frame:SetScript("OnEnter", Control_OnEnter)
	frame:SetScript("OnLeave", Control_OnLeave)
	frame:SetScript("OnClick", ColorSwatch_OnClick)

	local colorSwatch = frame:CreateTexture(nil, "OVERLAY")
	colorSwatch:SetWidth(19)
	colorSwatch:SetHeight(19)
	colorSwatch:SetTexture(130939) -- Interface\\ChatFrame\\ChatFrameColorSwatch
	colorSwatch:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -2)

	local texture = frame:CreateTexture(nil, "BACKGROUND")
	colorSwatch.background = texture
	texture:SetWidth(16)
	texture:SetHeight(16)
	texture:SetColorTexture(1, 1, 1)
	texture:SetPoint("CENTER", colorSwatch)
	texture:Show()

	local checkers = frame:CreateTexture(nil, "BACKGROUND")
	colorSwatch.checkers = checkers
	checkers:SetWidth(14)
	checkers:SetHeight(14)
	checkers:SetTexture(188523) -- Tileset\\Generic\\Checkers
	checkers:SetTexCoord(.25, 0, 0.5, .25)
	checkers:SetDesaturated(true)
	checkers:SetVertexColor(1, 1, 1, 0.75)
	checkers:SetPoint("CENTER", colorSwatch)
	checkers:Show()

	local text = frame:CreateFontString(nil,"OVERLAY","GameFontHighlight")
	text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetWordWrap(true)
    text:SetNonSpaceWrap(true)
	text:SetTextColor(1, 1, 1)
	text:SetPoint("TOPLEFT", frame, "TOPLEFT", 21, -3)

	--local highlight = frame:CreateTexture(nil, "HIGHLIGHT")
	--highlight:SetTexture(136810) -- Interface\\QuestFrame\\UI-QuestTitleHighlight
	--highlight:SetBlendMode("ADD")
	--highlight:SetAllPoints(frame)

	local widget = {
		colorSwatch = colorSwatch,
		text        = text,
		frame       = frame,
		type        = Type
	}
	for method, func in pairs(methods) do
		widget[method] = func
	end

	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
