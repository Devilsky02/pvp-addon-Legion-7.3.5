--[[ $Id: AceGUIWidget-DropDown.lua 1284 2022-09-25 09:15:30Z nevcairiel $ ]]--
local AceGUI = OmniBarCompatLibStub("AceGUI-3.0")

-- Lua APIs
local min, max, floor = math.min, math.max, math.floor
local select, pairs, ipairs, type, tostring = select, pairs, ipairs, type, tostring
local tsort = table.sort

-- WoW APIs
local PlaySound = PlaySound
local UIParent, CreateFrame = UIParent, CreateFrame
local _G = _G

local function fixlevels(parent,...)
	local i = 1
	local child = select(i, ...)
	while child do
		child:SetFrameLevel(parent:GetFrameLevel()+1)
		fixlevels(child, child:GetChildren())
		i = i + 1
		child = select(i, ...)
	end
end

local function fixstrata(strata, parent, ...)
	local i = 1
	local child = select(i, ...)
	parent:SetFrameStrata(strata)
	while child do
		fixstrata(strata, child, child:GetChildren())
		i = i + 1
		child = select(i, ...)
	end
end

do
	local widgetType = "Dropdown-Pullout"
	local widgetVersion = 8

	--[[ Static data ]]--

	local backdrop = {
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		edgeSize = 32,
		tileSize = 32,
		tile = true,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	}
	local sliderBackdrop  = {
		bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
		edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
		tile = true, tileSize = 8, edgeSize = 8,
		insets = { left = 3, right = 3, top = 3, bottom = 3 }
	}

	local defaultWidth = 200
	local defaultMaxHeight = 600

	--[[ UI Event Handlers ]]--

	-- HACK: This should be no part of the pullout, but there
	--       is no other 'clean' way to response to any item-OnEnter
	--       Used to close Submenus when an other item is entered
	local function OnEnter(item)
		local self = item.pullout
		for k, v in ipairs(self.items) do
			if v.CloseMenu and v ~= item then
				v:CloseMenu()
			end
		end
	end

	-- See the note in Constructor() for each scroll related function
	local function OnMouseWheel(this, value)
		this.obj:MoveScroll(value)
	end

	local function OnScrollValueChanged(this, value)
		if not this.obj.released then this.obj:SetScroll(value) end
	end

	local function OnSizeChanged(this)
		this.obj:FixScroll()
	end

	--[[ Exported methods ]]--

	-- exported
    local function Finite(value)
        return type(value) == "number" and value == value and math.abs(value) < math.huge
    end
    local function ScrollRange(self)
        local content, view = self.itemFrame:GetHeight(), self.scrollFrame:GetHeight()
        if not Finite(content) or not Finite(view) then return 0 end
        return max(0, content - view)
    end
    local function SetScroll(self, value)
        local status = self.scrollStatus
        local frame, child = self.scrollFrame, self.itemFrame
        local range = ScrollRange(self)
        value = Finite(value) and min(max(value, 0), 1000) or 0
        if range == 0 then value = 0 end
        local offset = floor(range * value / 1000 + 0.000001)
        child:ClearAllPoints()
        child:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, offset)
        child:SetPoint("TOPRIGHT", frame, "TOPRIGHT", self.slider:IsShown() and -12 or 0, offset)
        status.offset, status.scrollvalue = offset, value
    end
    local function MoveScroll(self, value)
        if self.released or not Finite(value) or value == 0 then return end
        local range = ScrollRange(self)
        if range == 0 then self:FixScroll(); return end
        local offset = self.scrollStatus.offset or 0
        local nextValue = min(max((offset + (value < 0 and 45 or -45)) / range * 1000, 0), 1000)
        self.slider:Show()
        self.slider:SetValue(nextValue)
        self:SetScroll(nextValue)
    end
    local function FixScroll(self)
        if self.released then return end
        local range = ScrollRange(self)
        local offset = self.scrollStatus.offset
        offset = Finite(offset) and offset or 0
        if range == 0 then self.slider:Hide() else self.slider:Show() end
        local value = range > 0 and min(max(offset / range * 1000, 0), 1000) or 0
        self.slider:SetValue(value)
        self:SetScroll(value)
    end

	-- exported, AceGUI callback
	local function OnAcquire(self)
        self.released = nil
        self.frame:SetParent(UIParent)
        self.maxHeight = defaultMaxHeight
        self.hideOnLeave = nil
        self.scrollStatus.offset, self.scrollStatus.scrollvalue = 0, 0
        self.slider:Hide()
        self.slider:SetValue(0)
        self:SetScroll(0)
    end

    -- exported, AceGUI callback
    local function OnRelease(self)
        self.released = true
        self:Clear()
        self.slider:Hide()
        self.slider:SetValue(0)
        self:SetScroll(0)
		self.frame:ClearAllPoints()
		self.frame:Hide()
	end

    local function LayoutItems(self, show)
        local height = 2
        for _, item in ipairs(self.items) do
            local f = item.frame
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", self.itemFrame, "TOPLEFT", 0, -height)
            f:SetPoint("RIGHT", self.itemFrame, "RIGHT")
            height = height + max(1, f:GetHeight() or 17) + 1
            if show then item:Show() end
        end
        height = height + 6
        self.itemFrame:SetHeight(height)
        self.frame:SetHeight(min(height + 34, self.maxHeight))
    end

    -- exported
    local function AddItem(self, item)
        self.items[#self.items + 1] = item
        item:SetPullout(self)
        item:SetOnEnter(OnEnter)
        LayoutItems(self, false)
    end

    -- exported
    local function Open(self, point, relFrame, relPoint, x, y)
        local frame = self.frame
        frame:ClearAllPoints()
        frame:SetPoint(point, relFrame, relPoint, x, y)
        LayoutItems(self, true)
        fixstrata("TOOLTIP", frame, frame:GetChildren())
        frame:Show()
        self:FixScroll()
        self:Fire("OnOpen")
    end

	-- exported
	local function Close(self)
		self.frame:Hide()
		self:Fire("OnClose")
	end

	-- exported
	local function Clear(self)
		local items = self.items
		for i, item in pairs(items) do
			AceGUI:Release(item)
			items[i] = nil
		end
	end

	-- exported
	local function IterateItems(self)
		return ipairs(self.items)
	end

	-- exported
	local function SetHideOnLeave(self, val)
		self.hideOnLeave = val
	end

	-- exported
	local function SetMaxHeight(self, height)
		self.maxHeight = height or defaultMaxHeight
        LayoutItems(self, false)
        self:FixScroll()
	end

	-- exported
	local function GetRightBorderWidth(self)
		return 6 + (self.slider:IsShown() and 12 or 0)
	end

	-- exported
	local function GetLeftBorderWidth(self)
		return 6
	end

	--[[ Constructor ]]--

	local function Constructor()
		local count = AceGUI:GetNextWidgetNum(widgetType)
		local frame = CreateFrame("Frame", "OmniBarCompat_AceGUI30Pullout"..count, UIParent)
		local self = {}
		self.count = count
		self.type = widgetType
		self.frame = frame
		frame.obj = self

		self.OnAcquire = OnAcquire
		self.OnRelease = OnRelease

		self.AddItem = AddItem
		self.Open    = Open
		self.Close   = Close
		self.Clear   = Clear
		self.IterateItems = IterateItems
		self.SetHideOnLeave = SetHideOnLeave

		self.SetScroll  = SetScroll
		self.MoveScroll = MoveScroll
		self.FixScroll  = FixScroll

		self.SetMaxHeight = SetMaxHeight
		self.GetRightBorderWidth = GetRightBorderWidth
		self.GetLeftBorderWidth = GetLeftBorderWidth

		self.items = {}

		self.scrollStatus = {
			scrollvalue = 0,
		}

		self.maxHeight = defaultMaxHeight

		frame:SetBackdrop(backdrop)
		frame:SetBackdropColor(0, 0, 0)
		frame:SetFrameStrata("FULLSCREEN_DIALOG")
		frame:SetClampedToScreen(true)
		frame:SetWidth(defaultWidth)
		frame:SetHeight(self.maxHeight)
		--frame:SetToplevel(true)

		-- NOTE: The whole scroll frame code is copied from the AceGUI-3.0 widget ScrollFrame
		local scrollFrame = CreateFrame("ScrollFrame", nil, frame)
		local itemFrame = CreateFrame("Frame", nil, scrollFrame)

		self.scrollFrame = scrollFrame
		self.itemFrame = itemFrame

		scrollFrame.obj = self
		itemFrame.obj = self

		local slider = CreateFrame("Slider", "OmniBarCompat_AceGUI30PulloutScrollbar"..count, scrollFrame)
		slider:SetOrientation("VERTICAL")
		slider:SetHitRectInsets(0, 0, -10, 0)
		slider:SetBackdrop(sliderBackdrop)
		slider:SetWidth(8)
		slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Vertical")
		slider:SetFrameStrata("FULLSCREEN_DIALOG")
		self.slider = slider
		slider.obj = self

		scrollFrame:SetScrollChild(itemFrame)
		scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -12)
		scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 12)
		scrollFrame:EnableMouseWheel(true)
		scrollFrame:SetScript("OnMouseWheel", OnMouseWheel)
		scrollFrame:SetScript("OnSizeChanged", OnSizeChanged)
		scrollFrame:SetToplevel(true)
		scrollFrame:SetFrameStrata("FULLSCREEN_DIALOG")

		itemFrame:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
		itemFrame:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", -12, 0)
		itemFrame:SetHeight(400)
		itemFrame:SetToplevel(true)
		itemFrame:SetFrameStrata("FULLSCREEN_DIALOG")

		slider:SetPoint("TOPLEFT", scrollFrame, "TOPRIGHT", -16, 0)
		slider:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMRIGHT", -16, 0)
		slider:SetScript("OnValueChanged", OnScrollValueChanged)
		slider:SetMinMaxValues(0, 1000)
		slider:SetValueStep(1)
		slider:SetValue(0)

		scrollFrame:Show()
		itemFrame:Show()
		slider:Hide()

		self:FixScroll()

		AceGUI:RegisterAsWidget(self)
		return self
	end

	AceGUI:RegisterWidgetType(widgetType, Constructor, widgetVersion)
end

do
	local widgetType = "Dropdown"
	local widgetVersion = 43

	--[[ Static data ]]--

	--[[ UI event handler ]]--

	local function Control_OnEnter(this)
		this.obj.button:LockHighlight()
		this.obj:Fire("OnEnter")
	end

	local function Control_OnLeave(this)
		this.obj.button:UnlockHighlight()
		this.obj:Fire("OnLeave")
	end

	local function Dropdown_OnHide(this)
		local self = this.obj
		if self.open then
			self.pullout:Close()
		end
	end

	local function Active(self, generation, pullout)
        return self and not self.released and not self.isQueuedForRelease and not self.disabled and self.pullout
            and (generation == nil or self.generation == generation) and (pullout == nil or self.pullout == pullout)
    end

    local function Dropdown_TogglePullout(this)
        local self = this.obj
        if not Active(self) then return end
        local generation, pullout = self.generation, self.pullout
        if self.open then
            self.open = nil
            pullout:Close()
            if Active(self, generation, pullout) and not self.open and AceGUI.FocusedWidget == self then AceGUI:ClearFocus() end
        else
            self.open = true
            pullout:SetWidth(self.pulloutWidth or self.frame:GetWidth())
            pullout:Open("TOPLEFT", self.frame, "BOTTOMLEFT", 0, self.label:IsShown() and -2 or 0)
            if Active(self, generation, pullout) and self.open then AceGUI:SetFocus(self) end
        end
    end

	local function OnPulloutOpen(this)
		local self = this.userdata.obj
        if not Active(self, nil, this) then return end
		local value = self.value

		if not self.multiselect then
			for i, item in this:IterateItems() do
				if item.SetValue then item:SetValue(item.userdata.value == value) end
			end
		end

		self.open = true
		self:Fire("OnOpened")
	end

	local function OnPulloutClose(this)
		local self = this.userdata.obj
        if not self or self.pullout ~= this then return end
		self.open = nil
        if not self.released and not self.isQueuedForRelease then self:Fire("OnClosed") end
	end

	local function ShowMultiText(self)
		local text
		for i, widget in self.pullout:IterateItems() do
			if widget.type == "Dropdown-Item-Toggle" then
				if widget:GetValue() then
					if text then
						text = text..", "..widget:GetText()
					else
						text = widget:GetText()
					end
				end
			end
		end
		self:SetText(text)
	end

	local function OnItemValueChanged(this, event, checked)
        local self = this.userdata.obj
        if not Active(self) or this.pullout ~= self.pullout or this.disabled then return end
        local generation, pullout, value = self.generation, self.pullout, this.userdata.value
        if self.multiselect then
            self:Fire("OnValueChanged", value, checked)
            if Active(self, generation, pullout) and self.multiselect then ShowMultiText(self) end
        else
            if checked then
                self:SetValue(value)
                self:Fire("OnValueChanged", value)
            else
                this:SetValue(true)
            end
            if Active(self, generation, pullout) and self.open then pullout:Close() end
        end
    end

	--[[ Exported methods ]]--

	-- exported, AceGUI callback
	local function OnAcquire(self)
        self.released = nil
        self.generation = (self.generation or 0) + 1
        self.list = {}
		local pullout = AceGUI:Create("Dropdown-Pullout")
		self.pullout = pullout
		pullout.userdata.obj = self
		pullout:SetCallback("OnClose", OnPulloutClose)
		pullout:SetCallback("OnOpen", OnPulloutOpen)
		self.pullout.frame:SetFrameLevel(self.frame:GetFrameLevel() + 1)
		fixlevels(self.pullout.frame, self.pullout.frame:GetChildren())

		self:SetHeight(44)
		self:SetWidth(200)
		self:SetLabel()
		self:SetPulloutWidth(nil)
		self.list = {}
	end

	-- exported, AceGUI callback
	local function OnRelease(self)
        self.released = true
		if self.open then
			self.pullout:Close()
		end
		AceGUI:Release(self.pullout)
		self.pullout = nil

		self:SetText("")
		self:SetDisabled(false)
		self:SetMultiselect(false)

		self.value = nil
		self.list = nil
		self.open = nil
		self.hasClose = nil

		self.frame:ClearAllPoints()
		self.frame:Hide()
	end

	-- exported
	local function SetDisabled(self, disabled)
		self.disabled = disabled
		if disabled then
			self.text:SetTextColor(0.5,0.5,0.5)
			self.button:Disable()
			self.button_cover:Disable()
			self.label:SetTextColor(0.5,0.5,0.5)
		else
			self.button:Enable()
			self.button_cover:Enable()
			self.label:SetTextColor(1,.82,0)
			self.text:SetTextColor(1,1,1)
		end
        if disabled and self.open and self.pullout then self.pullout:Close() end
	end

	-- exported
	local function ClearFocus(self)
		if self.open then
			self.pullout:Close()
		end
	end

	-- exported
    local function LayoutDropdown(self, width)
        width = max(1, width or self.frame.width or self.frame:GetWidth() or 200)
        local label = self.label
        local text = self.text
        local labelHeight = 0
        if label:GetText() and label:GetText() ~= "" then
            label:Show()
            label:SetWidth(width)
            label:SetHeight(0)
            labelHeight = max(16, math.ceil(label:GetStringHeight() or 0))
            label:SetHeight(labelHeight)
        else
            label:Hide()
        end
        text:SetWidth(max(1, width - 34))
        text:SetHeight(0)
        local valueHeight = max(14, math.ceil(text:GetStringHeight() or 0))
        text:SetHeight(valueHeight)
        local boxHeight = max(26, valueHeight + 10)
        local offset = labelHeight > 0 and labelHeight + 2 or 0
        self.dropdown:SetPoint("TOPLEFT",self.frame,"TOPLEFT",0,-offset)
        self:SetHeight(offset + boxHeight)
        self.alignoffset = (labelHeight > 0 and labelHeight + 10 or 12) + math.floor((boxHeight - 26)/2)
    end

    local function SetText(self, text)
        self.text:SetText(text or "")
        LayoutDropdown(self)
    end

    -- exported
    local function SetLabel(self, text, width)
        self.label:SetText(text or "")
        LayoutDropdown(self, width)
    end

    local function OnWidthSet(self, width)
        LayoutDropdown(self, width)
    end

	-- exported
	local function SetValue(self, value)
		self:SetText(self.list[value] or "")
		self.value = value
	end

	-- exported
	local function GetValue(self)
		return self.value
	end

	-- exported
	local function SetItemValue(self, item, value)
		if not self.multiselect then return end
		for i, widget in self.pullout:IterateItems() do
			if widget.userdata.value == item then
				if widget.SetValue then
					widget:SetValue(value)
				end
			end
		end
		ShowMultiText(self)
	end

	-- exported
	local function SetItemDisabled(self, item, disabled)
		for i, widget in self.pullout:IterateItems() do
			if widget.userdata.value == item then
				widget:SetDisabled(disabled)
			end
		end
	end

	local function AddListItem(self, value, text, itemType)
		if not itemType then itemType = "Dropdown-Item-Toggle" end
		local exists = AceGUI:GetWidgetVersion(itemType)
		if not exists then error(("The given item type, %q, does not exist within AceGUI-3.0"):format(tostring(itemType)), 2) end

		local item = AceGUI:Create(itemType)
		item:SetText(text)
		item.userdata.obj = self
		item.userdata.value = value
		item:SetCallback("OnValueChanged", OnItemValueChanged)
		self.pullout:AddItem(item)
	end

	local function AddCloseButton(self)
		if not self.hasClose then
			local close = AceGUI:Create("Dropdown-Item-Execute")
			close:SetText(CLOSE)
			self.pullout:AddItem(close)
			self.hasClose = true
		end
	end

	-- exported
	local sortlist = {}
	local function sortTbl(x,y)
		local num1, num2 = tonumber(x), tonumber(y)
		if num1 and num2 then -- numeric comparison, either two numbers or numeric strings
			return num1 < num2
		else -- compare everything else tostring'ed
			return tostring(x) < tostring(y)
		end
	end
	local function SetList(self, list, order, itemType)
		self.list = list or {}
		self.pullout:Clear()
		self.hasClose = nil
		if not list then return end

		if type(order) ~= "table" then
			for v in pairs(list) do
				sortlist[#sortlist + 1] = v
			end
			tsort(sortlist, sortTbl)

			for i, key in ipairs(sortlist) do
				AddListItem(self, key, list[key], itemType)
				sortlist[i] = nil
			end
		else
			for i, key in ipairs(order) do
				AddListItem(self, key, list[key], itemType)
			end
		end
		if self.multiselect then
			ShowMultiText(self)
			AddCloseButton(self)
		end
	end

	-- exported
	local function AddItem(self, value, text, itemType)
		self.list[value] = text
		AddListItem(self, value, text, itemType)
	end

	-- exported
	local function SetMultiselect(self, multi)
		self.multiselect = multi
		if multi then
			ShowMultiText(self)
			AddCloseButton(self)
		end
	end

	-- exported
	local function GetMultiselect(self)
		return self.multiselect
	end

	local function SetPulloutWidth(self, width)
		self.pulloutWidth = width
	end

	--[[ Constructor ]]--

	local function Constructor()
		local count = AceGUI:GetNextWidgetNum(widgetType)
		local frame = CreateFrame("Frame", nil, UIParent)
		local dropdown = CreateFrame("Frame", nil, frame)
        -- Bounded Legion backdrop. The old 64px texture slices protruded
        -- outside this 26px control and overlapped the caption/adjacent row.
        dropdown:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false, edgeSize = 10,
            insets = {left=2,right=2,top=2,bottom=2},
        })
        dropdown:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
        dropdown:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)
        dropdown.Button = CreateFrame("Button", nil, dropdown)
        dropdown.Button:SetSize(20,20); dropdown.Button:SetPoint("RIGHT", dropdown, "RIGHT", -3, 0)
        dropdown.Button:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
        dropdown.Button:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
        dropdown.Button:SetDisabledTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Disabled")
        dropdown.Button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        dropdown.Text = dropdown:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dropdown.Text:SetJustifyH("LEFT")
        dropdown.Text:SetWordWrap(true)
        dropdown.Text:SetNonSpaceWrap(true)
        dropdown.Text:SetJustifyV("MIDDLE")

		local self = {}
		self.type = widgetType
		self.frame = frame
		self.dropdown = dropdown
		self.count = count
		frame.obj = self
		dropdown.obj = self

		self.OnRelease   = OnRelease
		self.OnAcquire   = OnAcquire

		self.ClearFocus  = ClearFocus

		self.SetText     = SetText
		self.SetValue    = SetValue
		self.GetValue    = GetValue
		self.SetList     = SetList
		self.SetLabel    = SetLabel
        self.OnWidthSet  = OnWidthSet
		self.SetDisabled = SetDisabled
		self.AddItem     = AddItem
		self.SetMultiselect = SetMultiselect
		self.GetMultiselect = GetMultiselect
		self.SetItemValue = SetItemValue
		self.SetItemDisabled = SetItemDisabled
		self.SetPulloutWidth = SetPulloutWidth

		self.alignoffset = 26

		frame:SetScript("OnHide",Dropdown_OnHide)

		dropdown:ClearAllPoints()
		dropdown:SetPoint("TOPLEFT",frame,"TOPLEFT",0,0)
		dropdown:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",0,0)
		dropdown:SetScript("OnHide", nil)

		local button = dropdown.Button
		self.button = button
		button.obj = self
		button:SetScript("OnEnter",Control_OnEnter)
		button:SetScript("OnLeave",Control_OnLeave)
		button:SetScript("OnClick",Dropdown_TogglePullout)

		local button_cover = CreateFrame("BUTTON",nil,self.frame)
		self.button_cover = button_cover
		button_cover.obj = self
		button_cover:SetPoint("TOPLEFT",dropdown,"TOPLEFT",2,-2)
		button_cover:SetPoint("BOTTOMRIGHT",dropdown,"BOTTOMRIGHT",-25,2)
		button_cover:SetScript("OnEnter",Control_OnEnter)
		button_cover:SetScript("OnLeave",Control_OnLeave)
		button_cover:SetScript("OnClick",Dropdown_TogglePullout)

		local text = dropdown.Text
		self.text = text
		text.obj = self
		text:ClearAllPoints()
		text:SetPoint("LEFT", dropdown, "LEFT", 8, 0)

		local label = frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
		label:SetPoint("TOPLEFT",frame,"TOPLEFT",0,0)
		label:SetJustifyH("LEFT")
        label:SetJustifyV("TOP")
        label:SetWordWrap(true)
        label:SetNonSpaceWrap(true)
		label:Hide()
		self.label = label

		AceGUI:RegisterAsWidget(self)
		return self
	end

	AceGUI:RegisterWidgetType(widgetType, Constructor, widgetVersion)
end
