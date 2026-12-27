--[[-----------------------------------------------------------------------------
ScrollFrame Container
Plain container that scrolls its content and doesn't grow in height.
-------------------------------------------------------------------------------]]
local Type, Version = "ScrollFrame", 29
local AceGUI = OmniBarCompatLibStub and OmniBarCompatLibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

-- Lua APIs
local pairs, assert, type = pairs, assert, type
local min, max, floor = math.min, math.max, math.floor

-- WoW APIs
local CreateFrame, UIParent = CreateFrame, UIParent

--[[-----------------------------------------------------------------------------
Support functions
-------------------------------------------------------------------------------]]
local function FixScrollOnUpdate(frame)
	frame:SetScript("OnUpdate", nil)
	frame.obj:FixScroll()
end

--[[-----------------------------------------------------------------------------
Scripts
-------------------------------------------------------------------------------]]
local function ScrollFrame_OnMouseWheel(frame, value)
	frame.obj:MoveScroll(value)
end

local function ScrollFrame_OnSizeChanged(frame)
    if frame.obj and not frame.obj.released then frame:SetScript("OnUpdate", FixScrollOnUpdate) end
end

local function ScrollBar_OnScrollValueChanged(frame, value)
	if frame.obj and not frame.obj.released then frame.obj:SetScroll(value) end
end

--[[-----------------------------------------------------------------------------
Methods
-------------------------------------------------------------------------------]]
local function Finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function ScrollRange(self)
    local content, view = self.content:GetHeight(), self.scrollframe:GetHeight()
    if not Finite(content) or not Finite(view) then return 0 end
    return max(0, content - view)
end

local methods = {
    ["OnAcquire"] = function(self)
        self.released = nil
        self.generation = (self.generation or 0) + 1
        self:SetScroll(0)
        self.scrollbar:SetValue(0)
        self.scrollframe:SetScript("OnUpdate", FixScrollOnUpdate)
    end,

    ["OnRelease"] = function(self)
        self.released = true
        self.status = nil
        self.updateLock = nil
        self.scrollframe:SetPoint("BOTTOMRIGHT")
        self.scrollbar:Hide()
        self.scrollBarShown = nil
        self:SetScroll(0)
        self.scrollbar:SetValue(0)
        self.scrollframe:SetScript("OnUpdate", nil)
        for k in pairs(self.localstatus) do self.localstatus[k] = nil end
        self.content.height, self.content.width, self.content.original_width = nil, nil, nil
    end,

    ["SetScroll"] = function(self, value)
        local status = self.status or self.localstatus
        local range = ScrollRange(self)
        value = Finite(value) and min(max(value, 0), 1000) or 0
        if range < 2 then value = 0 end
        local offset = floor(range * value / 1000 + 0.000001)
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", 0, offset)
        self.content:SetPoint("TOPRIGHT", 0, offset)
        status.offset = offset
        status.scrollvalue = value
    end,

    ["MoveScroll"] = function(self, value)
        if self.released or not self.scrollBarShown or not Finite(value) or value == 0 then return end
        local status = self.status or self.localstatus
        local range = ScrollRange(self)
        if range < 2 then return end
        local offset = Finite(status.offset) and status.offset or 0
        local delta = value < 0 and 45 or -45
        local nextValue = min(max((offset + delta) / range * 1000, 0), 1000)
        self.scrollbar:SetValue(nextValue)
        self:SetScroll(nextValue)
    end,

    ["FixScroll"] = function(self)
        if self.released or self.updateLock then return end
        self.updateLock = true
        local generation = self.generation
        local status = self.status or self.localstatus
        local offset = Finite(status.offset) and status.offset or 0
        local range = ScrollRange(self)
        local show = range >= 2
        if show ~= not not self.scrollBarShown then
            self.scrollBarShown = show or nil
            if show then
                self.scrollbar:Show()
                self.scrollframe:SetPoint("BOTTOMRIGHT", -20, 0)
            else
                self.scrollbar:Hide()
                self.scrollframe:SetPoint("BOTTOMRIGHT")
            end
            if self.content.original_width then
                self.content.width = max(0, self.content.original_width - (show and 20 or 0))
            end
            local ok, err = pcall(self.DoLayout, self)
            if not ok then self.updateLock = nil; error(err, 0) end
            if self.released or self.generation ~= generation then return end
            range = ScrollRange(self)
        end
        local value = range >= 2 and min(max(offset / range * 1000, 0), 1000) or 0
        self.scrollbar:SetValue(value)
        self:SetScroll(value)
        self.updateLock = nil
    end,

    ["LayoutFinished"] = function(self, width, height)
        if self.released then return end
        self.content:SetHeight((height or 0) + 20)
        local generation = self.generation
        self:FixScroll()
        if self.released or self.generation ~= generation then return end
        self.scrollframe:SetScript("OnUpdate", FixScrollOnUpdate)
    end,

	["SetStatusTable"] = function(self, status)
		assert(type(status) == "table")
		self.status = status
		if not status.scrollvalue then
			status.scrollvalue = 0
		end
	end,

	["OnWidthSet"] = function(self, width)
		local content = self.content
		content.width = max(0, width - (self.scrollBarShown and 20 or 0))
		content.original_width = width
	end,

	["OnHeightSet"] = function(self, height)
		local content = self.content
		content.height = height
	end
}
--[[-----------------------------------------------------------------------------
Constructor
-------------------------------------------------------------------------------]]
local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent)
	local num = AceGUI:GetNextWidgetNum(Type)

	local scrollframe = CreateFrame("ScrollFrame", nil, frame)
	scrollframe:SetPoint("TOPLEFT")
	scrollframe:SetPoint("BOTTOMRIGHT")
	scrollframe:EnableMouseWheel(true)
	scrollframe:SetScript("OnMouseWheel", ScrollFrame_OnMouseWheel)
	scrollframe:SetScript("OnSizeChanged", ScrollFrame_OnSizeChanged)

	local scrollbar = CreateFrame("Slider", ("OmniBarCompat_AceConfigDialogScrollFrame%dScrollBar"):format(num), scrollframe, "UIPanelScrollBarTemplate")
	scrollbar:SetPoint("TOPLEFT", scrollframe, "TOPRIGHT", 4, -16)
	scrollbar:SetPoint("BOTTOMLEFT", scrollframe, "BOTTOMRIGHT", 4, 16)
	scrollbar:SetMinMaxValues(0, 1000)
	scrollbar:SetValueStep(1)
	scrollbar:SetValue(0)
	scrollbar:SetWidth(16)
	scrollbar:Hide()
	-- set the script as the last step, so it doesn't fire yet
	scrollbar:SetScript("OnValueChanged", ScrollBar_OnScrollValueChanged)

	local scrollbg = scrollbar:CreateTexture(nil, "BACKGROUND")
	scrollbg:SetAllPoints(scrollbar)
	scrollbg:SetColorTexture(0, 0, 0, 0.4)

	--Container Support
	local content = CreateFrame("Frame", nil, scrollframe)
	content:SetPoint("TOPLEFT")
	content:SetPoint("TOPRIGHT")
	content:SetHeight(400)
	scrollframe:SetScrollChild(content)

	local widget = {
		localstatus = { scrollvalue = 0 },
		scrollframe = scrollframe,
		scrollbar   = scrollbar,
		content     = content,
		frame       = frame,
		type        = Type
	}
	for method, func in pairs(methods) do
		widget[method] = func
	end
	scrollframe.obj, scrollbar.obj = widget, widget

	return AceGUI:RegisterAsContainer(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
