--[[-----------------------------------------------------------------------------
Slider Widget
Graphical Slider, like, for Range values.
-------------------------------------------------------------------------------]]
local Type, Version = "Slider", 30
local AceGUI = OmniBarCompatLibStub and OmniBarCompatLibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

-- Lua APIs
local min, max, floor = math.min, math.max, math.floor
local tonumber, pairs = tonumber, pairs

-- WoW APIs
local PlaySound = PlaySound
local CreateFrame, UIParent = CreateFrame, UIParent

--[[-----------------------------------------------------------------------------
Support functions
-------------------------------------------------------------------------------]]
local function Finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function Clamp(self, value)
    if not Finite(value) then return nil end
    return max(self.min or 0, min(self.max or 100, value))
end

local function UpdateText(self)
	local value = self.value or 0
	if self.ispercent then
		self.editbox:SetText(("%s%%"):format(floor(value * 1000 + 0.5) / 10))
	else
		self.editbox:SetText(floor(value * 100 + 0.5) / 100)
	end
end

local function LayoutLabel(self, width)
    local label = self.label
    label:SetWidth(max(1, width or self.frame.width or 200))
    label:SetHeight(0)
    local labelHeight = max(16, math.ceil(label:GetStringHeight() or 0))
    label:SetHeight(labelHeight)
    self.alignoffset = labelHeight + 10
    self:SetHeight(labelHeight + 32)
end

local function UpdateLabels(self)
	local min_value, max_value = (self.min or 0), (self.max or 100)
	if self.ispercent then
		self.lowtext:SetFormattedText("%s%%", (min_value * 100))
		self.hightext:SetFormattedText("%s%%", (max_value * 100))
	else
		self.lowtext:SetText(min_value)
		self.hightext:SetText(max_value)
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

local function Frame_OnMouseDown(frame)
    local self = frame.obj
    if not self or self.disabled then return end
    self.slider:EnableMouseWheel(true)
    AceGUI:ClearFocus()
end

local function Slider_OnValueChanged(frame, newvalue)
    local self = frame.obj
    if frame.setup or not self or self.disabled then return end
    if newvalue == nil then newvalue = frame:GetValue() end
    newvalue = Clamp(self, newvalue)
    if newvalue == nil then return end
    -- Preserve both endpoints even when the range is not a multiple of step.
    local lo, hi = self.min or 0, self.max or 100
    if self.step and self.step > 0 and newvalue > lo and newvalue < hi then
        local rounded = floor((newvalue - lo) / self.step + 0.5) * self.step + lo
        newvalue = Clamp(self, rounded) or newvalue
    end
    local changed = newvalue ~= self.value
    self.value = newvalue
    UpdateText(self)
    if changed then self:Fire("OnValueChanged", newvalue) end
end

local function Slider_OnMouseUp(frame)
    local self = frame.obj
    if self and not self.disabled then self:Fire("OnMouseUp", self.value) end
end

local function Slider_OnMouseWheel(frame, v)
    local self = frame.obj
    if not self or self.disabled or not Finite(self.value) or v == 0 then return end
    local step = self.step and self.step > 0 and self.step or 1
    local value = Clamp(self, self.value + (v > 0 and step or -step))
    if value ~= nil then self.slider:SetValue(value) end
end

local function EditBox_OnEscapePressed(frame)
    local self = frame.obj
    if self then UpdateText(self) end
    frame:ClearFocus()
end

local function EditBox_OnEnterPressed(frame)
    local self = frame.obj
    if not self or self.disabled then return end
    local value = frame:GetText()
    if self.ispercent then
        value = tonumber((value:gsub('%%', '')))
        if value then value = value / 100 end
    else
        value = tonumber(value)
    end
    value = Clamp(self, value)
    if value == nil then UpdateText(self); return end
    local generation = self.sliderGeneration
    PlaySound(856)
    self.slider:SetValue(value)
    -- OnValueChanged can close/rebuild the options panel and recycle this widget.
    if self.sliderGeneration == generation and not self.disabled then
        UpdateText(self)
        self:Fire("OnMouseUp", self.value)
    end
end

local function EditBox_OnEnter(frame)
	frame:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
end

local function EditBox_OnLeave(frame)
	frame:SetBackdropBorderColor(0.3, 0.3, 0.3, 0.8)
end

--[[-----------------------------------------------------------------------------
Methods
-------------------------------------------------------------------------------]]
local methods = {
	["OnAcquire"] = function(self)
        self.sliderGeneration = (self.sliderGeneration or 0) + 1
		self:SetWidth(200)
		self:SetLabel("")
		self:SetDisabled(false)
		self:SetIsPercent(nil)
		self:SetSliderValues(0,100,1)
		self:SetValue(0)
		self.slider:EnableMouseWheel(false)
	end,

	["OnRelease"] = function(self)
        self.sliderGeneration = (self.sliderGeneration or 0) + 1
        self.slider:EnableMouseWheel(false)
        self.editbox:ClearFocus()
    end,

	["SetDisabled"] = function(self, disabled)
		self.disabled = disabled
		if disabled then
			self.slider:EnableMouse(false)
            self.slider:EnableMouseWheel(false)
			self.label:SetTextColor(.5, .5, .5)
			self.hightext:SetTextColor(.5, .5, .5)
			self.lowtext:SetTextColor(.5, .5, .5)
			--self.valuetext:SetTextColor(.5, .5, .5)
			self.editbox:SetTextColor(.5, .5, .5)
			self.editbox:EnableMouse(false)
			self.editbox:ClearFocus()
		else
			self.slider:EnableMouse(true)
			self.label:SetTextColor(1, .82, 0)
			self.hightext:SetTextColor(1, 1, 1)
			self.lowtext:SetTextColor(1, 1, 1)
			--self.valuetext:SetTextColor(1, 1, 1)
			self.editbox:SetTextColor(1, 1, 1)
			self.editbox:EnableMouse(true)
		end
	end,

	["SetValue"] = function(self, value)
        value = Clamp(self, value)
        if value == nil then return end
        self.slider.setup = true
        self.slider:SetValue(value)
        self.slider.setup = nil
        self.value = value
        UpdateText(self)
    end,

    ["GetValue"] = function(self)
		return self.value
	end,

	["OnWidthSet"] = function(self, width)
		LayoutLabel(self, width)
	end,

	["SetLabel"] = function(self, text)
		self.label:SetText(text)
		LayoutLabel(self)
	end,

	["SetSliderValues"] = function(self, min_value, max_value, step)
        min_value = Finite(min_value) and min_value or 0
        max_value = Finite(max_value) and max_value or 100
        if max_value < min_value then min_value, max_value = max_value, min_value end
        step = Finite(step) and step >= 0 and step or 1
        local frame = self.slider
        frame.setup = true
        self.min, self.max, self.step = min_value, max_value, step
        frame:SetMinMaxValues(min_value, max_value)
        frame:SetValueStep(step)
        self.value = Clamp(self, self.value) or min_value
        frame:SetValue(self.value)
        frame.setup = nil
        UpdateLabels(self)
        UpdateText(self)
    end,

    ["SetIsPercent"] = function(self, value)
		self.ispercent = value
		UpdateLabels(self)
		UpdateText(self)
	end
}

--[[-----------------------------------------------------------------------------
Constructor
-------------------------------------------------------------------------------]]
local SliderBackdrop  = {
	bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
	edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
	tile = true, tileSize = 8, edgeSize = 8,
	insets = { left = 3, right = 3, top = 6, bottom = 6 }
}

local ManualBackdrop = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\ChatFrame\\ChatFrameBackground",
	tile = true, edgeSize = 1, tileSize = 5,
}

local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent)

	frame:EnableMouse(true)
	frame:SetScript("OnMouseDown", Frame_OnMouseDown)

	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT")
	label:SetJustifyH("LEFT")
	label:SetJustifyV("TOP")
	label:SetWordWrap(true)
	label:SetNonSpaceWrap(true)

	local slider = CreateFrame("Slider", nil, frame)
	slider:SetOrientation("HORIZONTAL")
	slider:SetHeight(15)
	slider:SetHitRectInsets(0, 0, -10, 0)
	slider:SetBackdrop(SliderBackdrop)
	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	slider:SetPoint("TOP", label, "BOTTOM", 0, -2)
	slider:SetPoint("LEFT", 3, 0)
	slider:SetPoint("RIGHT", -3, 0)
	slider:SetValue(0)
	slider:SetScript("OnValueChanged",Slider_OnValueChanged)
	slider:SetScript("OnEnter", Control_OnEnter)
	slider:SetScript("OnLeave", Control_OnLeave)
	slider:SetScript("OnMouseUp", Slider_OnMouseUp)
	slider:SetScript("OnMouseWheel", Slider_OnMouseWheel)

	local lowtext = slider:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	lowtext:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 2, 3)

	local hightext = slider:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hightext:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", -2, 3)

	local editbox = CreateFrame("EditBox", nil, frame)
	editbox:SetAutoFocus(false)
	editbox:SetFontObject(GameFontHighlightSmall)
	editbox:SetPoint("TOP", slider, "BOTTOM")
	editbox:SetHeight(14)
	editbox:SetWidth(70)
	editbox:SetJustifyH("CENTER")
	editbox:EnableMouse(true)
	editbox:SetBackdrop(ManualBackdrop)
	editbox:SetBackdropColor(0, 0, 0, 0.5)
	editbox:SetBackdropBorderColor(0.3, 0.3, 0.30, 0.80)
	editbox:SetScript("OnEnter", EditBox_OnEnter)
	editbox:SetScript("OnLeave", EditBox_OnLeave)
	editbox:SetScript("OnEnterPressed", EditBox_OnEnterPressed)
	editbox:SetScript("OnEscapePressed", EditBox_OnEscapePressed)

	local widget = {
		label       = label,
		slider      = slider,
		lowtext     = lowtext,
		hightext    = hightext,
		editbox     = editbox,
		alignoffset = 26,
		frame       = frame,
		type        = Type
	}
	for method, func in pairs(methods) do
		widget[method] = func
	end
	slider.obj, editbox.obj = widget, widget

	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type,Constructor,Version)
