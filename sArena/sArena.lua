sArenaMixin = {}
sArenaFrameMixin = {}

sArenaMixin.layouts = {}

sArenaMixin.defaultSettings = {
    profile = {
        currentLayout = "BlizzArena",
        classColors = true,
        uwowCustomRacials = true, -- Uwow-specific Haymaker; not standard Legion.
        showNames = true,
        portraitAuraMode = "auto", -- all / cc / off / auto
        statusText = {
            usePercentage = false,
            alwaysShow = true,
        },
        layoutSettings = {},
    },
}

local db
local auraList
local interruptList
local classIcons = {
    ["DRUID"] = 625999,
    ["HUNTER"] = 135495,
    ["MAGE"] = 135150,
    ["MONK"] = 626002,
    ["PALADIN"] = 626003,
    ["PRIEST"] = 626004,
    ["ROGUE"] = 626005,
    ["SHAMAN"] = 626006,
    ["WARLOCK"] = 626007,
    ["WARRIOR"] = 135328,
    ["DEATHKNIGHT"] = 135771,
    ["DEMONHUNTER"] = 1260827,
}
local emptyLayoutOptionsTable = {
    notice = {
        name = "The selected layout doesn't appear to have any settings.",
        type = "description",
    },
}
local blizzFrame
local FEIGN_DEATH = GetSpellInfo(5384)

-- Legion has no native texture pool. Reuse textures between layout switches.
local function CreateTexturePool(parent, layer, sublevel, resetFunc)
    local pool = { parent = parent, active = {}, free = {} }

    function pool:Acquire()
        local tex = table.remove(self.free)
        if not tex then
            tex = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or 0)
        end
        self.active[#self.active + 1] = tex
        return tex
    end

    function pool:ReleaseAll()
        for _, tex in ipairs(self.active) do
            if resetFunc then
                resetFunc(self, tex)
            else
                tex:SetParent(self.parent)
                tex:SetTexture(nil)
                tex:Hide()
                tex:ClearAllPoints()
            end
            self.free[#self.free + 1] = tex
        end
        wipe(self.active)
    end
    return pool
end

-- make local vars of globals that are used with high frequency
-- In patch 7.3.5 COMBAT_LOG_EVENT_UNFILTERED still carries event arguments.
local UnitGUID = UnitGUID
local GetTime = GetTime
local After = C_Timer.After
local NewTimer = C_Timer.NewTimer
local UnitAura = UnitAura
local UnitHealthMax = UnitHealthMax
local UnitHealth = UnitHealth
local UnitPowerMax = UnitPowerMax
local UnitPower = UnitPower
local UnitPowerType = UnitPowerType
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local ceil = math.ceil
local floor = math.floor
local AbbreviateLargeNumbers = AbbreviateLargeNumbers or tostring
local UnitFrameHealPredictionBars_Update = UnitFrameHealPredictionBars_Update

-- Replacement for AuraUtil.FindAuraByName (not available in Legion)
local function FindAuraByName(name, unit, filter)
    if not unit or not name then return nil end
    for i = 1, 40 do
        local auraName = UnitAura(unit, i, filter)
        if not auraName then break end
        if auraName == name then
            return auraName
        end
    end
    return nil
end

-- Keep the original anchors, including other addons' out-of-combat customizations.
local hiddenFrames = {}
local function ReadBlizzAnchors(frame)
    local points = {}
    for n = 1, frame:GetNumPoints() do
        local point = {frame:GetPoint(n)}
        if not point[1] then return nil end
        points[n] = point
    end
    return points
end
local function CanMoveBlizzFrame(frame)
    return not InCombatLockdown() and (not frame.IsForbidden or not frame:IsForbidden())
end
-- Snapshot and compare geometry so a partially failed native write can be
-- recovered without replacing a third party's later changes.
local function ReadBlizzGeometry(frame)
    if not CanMoveBlizzFrame(frame) then return nil end
    local ok, parent, points = pcall(function()
        return frame:GetParent(), ReadBlizzAnchors(frame)
    end)
    if not ok or not points then return nil end
    return {parent = parent, points = points}
end
local function SameBlizzGeometry(a, b)
    if not a or not b or a.parent ~= b.parent or #a.points ~= #b.points then return false end
    for i, point in ipairs(a.points) do
        local other = b.points[i]
        if point[1] ~= other[1] or point[2] ~= other[2] or point[3] ~= other[3]
            or math.abs((point[4] or 0) - (other[4] or 0)) > 0.01
            or math.abs((point[5] or 0) - (other[5] or 0)) > 0.01 then return false end
    end
    return true
end
local function WriteBlizzGeometry(frame, geometry, preserveAnchors)
    if not CanMoveBlizzFrame(frame) then return false end
    local ok = pcall(function()
        if not preserveAnchors then frame:ClearAllPoints() end
        frame:SetParent(geometry.parent)
        if not preserveAnchors then
            for _, point in ipairs(geometry.points) do frame:SetPoint(unpack(point, 1, 5)) end
        end
    end)
    return ok and SameBlizzGeometry(ReadBlizzGeometry(frame), geometry)
end
local function ChangeBlizzGeometry(frame, saved, before, target, wasHidden, preserveAnchors)
    if WriteBlizzGeometry(frame, target, preserveAnchors) then return true end
    -- Keep the original snapshot until recovery succeeds. A later retry is
    -- allowed only if the frame still has the geometry our failed write left.
    local partial = ReadBlizzGeometry(frame)
    if SameBlizzGeometry(partial, before) then return false end
    if partial and WriteBlizzGeometry(frame, before, false) then return false end
    saved.repair = {before = before, expected = ReadBlizzGeometry(frame), wasHidden = wasHidden}
    hiddenFrames[frame] = saved
    return false
end
local function UpdateBlizzVisibility(instanceType)
    if InCombatLockdown() then return false end
    if not IsAddOnLoaded("Blizzard_ArenaUI") then return true end
    local hide = instanceType == "arena" and not IsAddOnLoaded("ElvUI")
    local complete = true
    if hide and not blizzFrame then
        blizzFrame = CreateFrame("Frame", nil, UIParent)
        blizzFrame:Hide()
    end
    -- First reconcile incomplete changes from an earlier pass.
    local blocked = {}
    for frame, saved in pairs(hiddenFrames) do
        local repair = saved.repair
        if repair then
            local actual = ReadBlizzGeometry(frame)
            if SameBlizzGeometry(actual, repair.before) then
                saved.repair = nil
                if not repair.wasHidden then hiddenFrames[frame] = nil end
            elseif not actual or not repair.expected then
                complete = false; blocked[frame] = true
            elseif not SameBlizzGeometry(actual, repair.expected) then
                -- Another owner changed the geometry. Do not overwrite it.
                saved.repair = nil
                if actual.parent ~= blizzFrame then hiddenFrames[frame] = nil end
                blocked[frame] = true; complete = false
            elseif WriteBlizzGeometry(frame, repair.before, false) then
                saved.repair = nil
                if not repair.wasHidden then hiddenFrames[frame] = nil end
            else
                repair.expected = ReadBlizzGeometry(frame)
                complete = false; blocked[frame] = true
            end
        end
    end
    if hide then
        for _, prefix in ipairs({"ArenaEnemyFrame", "ArenaPrepFrame"}) do
            for i = 1, 3 do
                local frame = _G[prefix..i]
                if frame and not hiddenFrames[frame] and not blocked[frame] then
                    local saved = ReadBlizzGeometry(frame)
                    if not saved then
                        complete = false
                    else
                        local target = {parent = blizzFrame, points = {{"CENTER", blizzFrame, "CENTER", 0, 0}}}
                        if ChangeBlizzGeometry(frame, saved, saved, target, false, false) then
                            hiddenFrames[frame] = saved
                        else
                            complete = false
                        end
                    end
                end
            end
        end
    else
        for frame, saved in pairs(hiddenFrames) do
            if blocked[frame] or saved.repair then
                complete = false
            else
                local current = ReadBlizzGeometry(frame)
                if not current then
                    complete = false
                elseif current.parent ~= blizzFrame then
                    hiddenFrames[frame] = nil -- another owner already moved it
                else
                    local own = {parent = blizzFrame, points = {{"CENTER", blizzFrame, "CENTER", 0, 0}}}
                    local ownsAnchors = SameBlizzGeometry(current, own)
                    local target = {parent = saved.parent, points = ownsAnchors and saved.points or current.points}
                    if ChangeBlizzGeometry(frame, saved, current, target, true, not ownsAnchors) then
                        hiddenFrames[frame] = nil
                    else
                        complete = false
                    end
                end
            end
        end
    end
    return complete
end

-- Parent Frame

function sArenaMixin:OnLoad()
    auraList = self.auraList
    interruptList = self.interruptList

    self:RegisterEvent("PLAYER_LOGIN")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("ADDON_LOADED")
end

-- Snapshot live GUIDs before considering cached identities. A visible slot
-- takes precedence over a hidden slot's stale identity; ambiguous cached
-- identities are never used to dispatch a combat packet twice.
function sArenaMixin:ResolveCombatOpponentGUIDs(asValues)
    -- Legion has three opponent frames. Snapshot their GUIDs using locals;
    -- no scratch tables shared between callbacks or allocated per CLEU.
    local a,b,c=UnitGUID("arena1"),UnitGUID("arena2"),UnitGUID("arena3")
    local fa,fb,fc=self.arena1,self.arena2,self.arena3
    local ca=not a and fa and fa.opponentGUID or nil
    local cb=not b and fb and fb.opponentGUID or nil
    local cc=not c and fc and fc.opponentGUID or nil
    if ca and (ca==a or ca==b or ca==c) then fa:ResetOpponent();ca=nil end
    if cb and (cb==a or cb==b or cb==c) then fb:ResetOpponent();cb=nil end
    if cc and (cc==a or cc==b or cc==c) then fc:ResetOpponent();cc=nil end

    local first=a or (ca and ca~=cb and ca~=cc and ca) or nil
    local second=(b and b~=a and b) or (not b and cb and cb~=ca and cb~=cc and cb) or nil
    local third=(c and c~=a and c~=b and c) or (not c and cc and cc~=ca and cc~=cb and cc) or nil
    if asValues then return first,second,third end
    -- Preserve the table result for other callers and diagnostics.
    return {first,second,third}
end

function sArenaMixin:OnEvent(event, ...)
    if ( event == "PLAYER_REGEN_ENABLED" ) then
        if InCombatLockdown() then return end
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if self:PrepareSecureVisibility() == false then self:RegisterEvent("PLAYER_REGEN_ENABLED") end
        if not UpdateBlizzVisibility(select(2, IsInInstance())) then self:RegisterEvent("PLAYER_REGEN_ENABLED") end
        if self.dragging then
            local moving = self.dragging
            self.dragging = nil
            if moving.isMoving then moving:StopMovingOrSizing(); moving.isMoving = false end
            if self.layoutdb and not self.pendingLayout then self.pendingLayout = db.profile.currentLayout end
        end
        if self.pendingHideTest then
            self.pendingHideTest = nil
            self:HideTest()
        end
        if self.pendingLayout then
            local layout = self.pendingLayout
            self.pendingLayout = nil
            self:SetLayout(nil, layout)
        end
        if self.pendingMouse ~= nil then
            local state = self.pendingMouse
            self.pendingMouse = nil
            self:SetMouseState(state)
        end
    elseif ( event == "ADDON_LOADED" ) then
        local name = ...
        if name == "Blizzard_ArenaUI" or name == "ElvUI" then
            if InCombatLockdown() then self:RegisterEvent("PLAYER_REGEN_ENABLED") end
            if not UpdateBlizzVisibility(select(2, IsInInstance())) then self:RegisterEvent("PLAYER_REGEN_ENABLED") end
            -- ElvUI can load after Blizzard_ArenaUI; reconcile rather than freezing the first choice.
        end
    elseif ( event == "PLAYER_LOGIN" ) then
        self:Initialize()
        self:UnregisterEvent("PLAYER_LOGIN")
    elseif ( event == "PLAYER_ENTERING_WORLD" ) then
        local _, instanceType = IsInInstance()
        self.testing = false
        self.pendingHideTest = nil
        local prepared = self:PrepareSecureVisibility()
        if prepared == false or InCombatLockdown() then self:RegisterEvent("PLAYER_REGEN_ENABLED") end
        if not UpdateBlizzVisibility(instanceType) then self:RegisterEvent("PLAYER_REGEN_ENABLED") end
        self:SetMouseState(instanceType ~= "arena")

        if ( instanceType == "arena" ) then
            self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
        else
            self:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
        end
    elseif ( event == "COMBAT_LOG_EVENT_UNFILTERED" ) then
        -- 7.3.5 supplies the payload via ...; CombatLogGetCurrentEventInfo is 8.0+.
        if not db or select(2, IsInInstance()) ~= "arena" then return end
        local timestamp, combatEvent, _, sourceGUID, _, _, _, destGUID, _, _, _, spellID, _, _, _, _, extraSchool = ...
        if type(combatEvent) ~= "string" or type(spellID) ~= "number" then return end
        if combatEvent ~= "SPELL_CAST_SUCCESS" and combatEvent ~= "SPELL_INTERRUPT" and not combatEvent:find("^SPELL_AURA_") then return end

        local first,second,third=self:ResolveCombatOpponentGUIDs(true)
        for i = 1, 3 do
            local arenaFrame = self["arena"..i]
            local guid = (i==1 and first) or (i==2 and second) or (i==3 and third)
            if arenaFrame and guid and (sourceGUID == guid or destGUID == guid) then
                arenaFrame:CheckOpponentGUID(guid)
                if (sourceGUID == guid and combatEvent == "SPELL_CAST_SUCCESS") or
                   (destGUID == guid and spellID == 195901 and combatEvent == "SPELL_AURA_APPLIED") then
                    arenaFrame:FindRacial(combatEvent, spellID, sourceGUID == guid)
                end
                if destGUID == guid then
                    arenaFrame:FindInterrupt(combatEvent, spellID, timestamp, sourceGUID, extraSchool)
                    -- FindDR filters by spell IDs; BROKEN_SPELL has a different payload shape.
                    if combatEvent:find("^SPELL_AURA_") then
                        arenaFrame:FindDR(combatEvent, spellID, sourceGUID, timestamp)
                        arenaFrame:HandleAuraRemoval(combatEvent, spellID, sourceGUID)
                    end
                end
            end
        end
    end
end

local function ChatCommand(input)
    if not input or input:match("^%s*$") then
        sArenaLegionLibStub("AceConfigDialog-3.0"):Open("sArena")
    else
        sArenaLegionLibStub("AceConfigCmd-3.0"):HandleCommand("sarena", "sArena", input)
    end
end

-- Avoid shared AceGUI dropdowns entirely, including AceDB profile selectors.
local function IsolateOptions(group)
    if group.type == "select" then
        group.style = "radio"
        group.dialogControl = nil
        group.control = nil
    elseif group.type == "multiselect" then
        group.dialogControl = nil
        group.control = nil
    end
    if group.childGroups == "select" then group.childGroups = "tree" end
    if group.args then
        for _, option in pairs(group.args) do
            if type(option) == "table" then IsolateOptions(option) end
        end
    end
end

function sArenaMixin:QueueLayout(layout)
    -- A setting-only refresh must not replace an explicitly queued layout.
    self.pendingLayout = layout or self.pendingLayout or (db and db.profile.currentLayout) or "BlizzArena"
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
end

function sArenaMixin:Initialize()
    if ( db ) then return end

    -- AceDB retains malformed saved storage in its recovery journal.
    self.db = sArenaLegionLibStub("AceDB-3.0"):New("sArena3DBPlus2027", self.defaultSettings, true)
    db = self.db
    self:ValidateProfile(db.profile)
    auraList = self.auraList or {}
    interruptList = self.interruptList or {}

    db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
    db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
    db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")
    self.optionsTable.handler = self
    self.optionsTable.args.profile = sArenaLegionLibStub("AceDBOptions-3.0"):GetOptionsTable(db)
    IsolateOptions(self.optionsTable)
    sArenaLegionLibStub("AceConfig-3.0"):RegisterOptionsTable("sArena", self.optionsTable)
    sArenaLegionLibStub("AceConfigDialog-3.0"):AddToBlizOptions("sArena")
    sArenaLegionLibStub("AceConfigDialog-3.0"):SetDefaultSize("sArena", 700, 620)
    sArenaLegionLibStub("AceConsole-3.0"):RegisterChatCommand("sarena", ChatCommand)

    self:SetLayout(nil, db.profile.currentLayout)
    for i = 1, 3 do self["arena"..i]:UpdateVisible() end
end

function sArenaMixin:RefreshConfig()
    self:SetLayout(nil, db.profile.currentLayout)
    self:RefreshPortraitModes()
end

function sArenaFrameMixin:GetPortraitAuraMode()
    local profile = self.parent and self.parent.db and self.parent.db.profile
    local mode = profile and profile.portraitAuraMode
    if mode == "all" or mode == "cc" or mode == "off" then return mode end
    return "auto"
end

function sArenaFrameMixin:GetEffectivePortraitAuraMode()
    local mode = self:GetPortraitAuraMode()
    if mode ~= "auto" then return mode end
    local bd = BigDebuffs
    if bd and type(bd.IsSArenaAuraIntegrationActive) == "function" and bd:IsSArenaAuraIntegrationActive() then
        return "cc"
    end
    return "all"
end

-- A displayed aura is not evidence of a selected enemy talent.
local function PlusIceBlockDefensive(unit)
 local same=unit and UnitIsUnit and UnitIsUnit(unit,"player")
 if (same==true or same==1) and GetTalentInfo and GetActiveSpecGroup then
  local group=GetActiveSpecGroup() or 1
  for tier=1,7 do for col=1,3 do
   local _,_,_,chosen,_,spellID=GetTalentInfo(tier,col,group)
   if spellID==414658 and (chosen==false or chosen==0) then return false end
   if spellID==414658 and (chosen==true or chosen==1) then return true end
  end end
 end
 return true -- unresolved: display as generic protection, not guaranteed immunity
end
function sArenaFrameMixin:GetPortraitAuraPriority(id, mode)
    local profile = self.parent.db.profile
    if id == 287712 and not profile.uwowCustomRacials then return end
    if mode == "off" then return end
    if id == 287712 then return 1 end
    if mode == "cc" then
        if self:IsPortraitControlSpell(id) then return sArenaMixin.controlAuraList[id] end
        return
    end
    if id==45438 and PlusIceBlockDefensive(self.unit) then return auraList[871] end
    return auraList[id]
end

function sArenaMixin:RefreshPortraitModes()
    if not self.db then return end
    for i = 1, 3 do
        local f = self["arena"..i]
        if f then
            if self.testing and select(2, IsInInstance()) ~= "arena" then
                f:PlayTestControl(f.testControlIndex or i, GetTime())
            else
                f:FindAura()
            end
        end
    end
end

function sArenaMixin:SetPortraitAuraMode(mode)
    if not self.db then return end
    if mode ~= "all" and mode ~= "cc" and mode ~= "off" and mode ~= "auto" then return end
    self.db.profile.portraitAuraMode = mode
    self:RefreshPortraitModes()
end

function sArenaMixin:SetLayout(_, layout)
    self:ValidateProfile(db.profile)
    layout = type(layout) == "string" and sArenaMixin.layouts[layout] and layout or "BlizzArena"
    if InCombatLockdown() then self:QueueLayout(layout); return end
    self.pendingLayout = nil
    db.profile.currentLayout = layout
    self.layoutdb = self.db.profile.layoutSettings[layout]

    -- Construct every frame before applying shared geometry or notifying
    -- FrameSort/BigDebuffs through the normal layout and portrait paths.
    for i = 1, 3 do
        local frame = self["arena"..i]
        if frame then
            frame:ResetLayout()
            self.layouts[layout]:Initialize(frame)
        end
    end

    local settings = self.layoutdb
    self:UpdateCastBarSettings(settings.castBar)
    self:UpdateDRSettings(settings.dr)
    self:UpdateSpecIconSettings(settings.specIcon)
    self:UpdateTrinketSettings(settings.trinket)
    self:UpdateRacialSettings(settings.racial)
    self:UpdateFrameSettings(settings)

    for i = 1, 3 do
        local frame = self["arena"..i]
        if frame then
            for _, category in ipairs(self.drCategories) do
                if not db.profile.drCategories[category] then frame:ResetDRCategory(category) end
            end
            frame:UpdatePlayer()
        end
    end

    self.optionsTable.args.layoutSettingsGroup.args = self.layouts[layout].optionsTable and self.layouts[layout].optionsTable or emptyLayoutOptionsTable
    IsolateOptions(self.optionsTable.args.layoutSettingsGroup)
    sArenaLegionLibStub("AceConfigRegistry-3.0"):NotifyChange("sArena")

    local _, instanceType = IsInInstance()
    if ( instanceType ~= "arena" and self.testing ) then
        self:Test()
    end
end

function sArenaMixin:SetupDrag(frameToClick, frameToMove, settingsTable, updateMethod)
    if not frameToClick or not frameToMove then return end

    frameToClick:HookScript("OnMouseDown", function()
        if ( InCombatLockdown() ) then return end

        if ( IsShiftKeyDown() and IsControlKeyDown() and not frameToMove.isMoving and not self.dragging ) then
            frameToMove:StartMoving()
            frameToMove.isMoving = true
            self.dragging = frameToMove
            self:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
    end)

    frameToClick:HookScript("OnMouseUp", function()
        if ( InCombatLockdown() ) then return end

        if ( frameToMove.isMoving ) then
            frameToMove:StopMovingOrSizing()
            frameToMove.isMoving = false
            if self.dragging == frameToMove then self.dragging = nil end

            local settings = db.profile.layoutSettings[db.profile.currentLayout]

            if ( settingsTable ) then
                settings = settings[settingsTable]
            end

            if not settings then return end

            local parentX, parentY = frameToMove:GetParent():GetCenter()
            local frameX, frameY = frameToMove:GetCenter()
            local scale = frameToMove:GetScale()
            if frameToMove.GetEffectiveScale and frameToMove:GetParent().GetEffectiveScale then
                local parentScale = frameToMove:GetParent():GetEffectiveScale()
                if parentScale and parentScale > 0 then scale = frameToMove:GetEffectiveScale() / parentScale end
            end
            if not parentX or not parentY or not frameX or not frameY or not scale or scale == 0 then return end

            frameX = frameX - parentX / scale
            frameY = frameY - parentY / scale

            -- round to 1 decimal place
            frameX = floor(frameX * 10 + 0.5 ) / 10
            frameY = floor(frameY * 10 + 0.5 ) / 10

            settings.posX, settings.posY = frameX, frameY
            if updateMethod and self[updateMethod] then
                self[updateMethod](self, settings)
            end
            sArenaLegionLibStub("AceConfigRegistry-3.0"):NotifyChange("sArena")
        end
    end)
end

function sArenaMixin:SetMouseState(state)
    if InCombatLockdown() then
        self.pendingMouse = state
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    self.pendingMouse = nil
    for i = 1, 3 do
        local frame = self["arena"..i]
        if frame then
            frame.CastBar:EnableMouse(state)
            frame.Stun:EnableMouse(state)
            frame.SpecIcon:EnableMouse(state)
            frame.Trinket:EnableMouse(state)
            frame.Racial:EnableMouse(state)
        end
    end
end

-- Arena Frames

local function ResetTexture(texturePool, t)
    if ( texturePool ) then
        t:SetParent(texturePool.parent)
    end

    t:SetTexture(nil)
    t:SetColorTexture(0, 0, 0, 0)
    t:SetVertexColor(1, 1, 1, 1)
    t:SetDesaturated(false)
    t:SetTexCoord(0, 1, 0, 1)
    t:ClearAllPoints()
    t:SetSize(0, 0)
    t:Hide()
end

function sArenaFrameMixin:OnLoad()
    local unit = "arena"..self:GetID()
    self.parent = self:GetParent()

    -- ФИКС: устанавливаем шрифты сразу в OnLoad, чтобы избежать ошибки
    -- "Font not set" при раннем вызове SetText из SetStatusText/SetMysteryPlayer
    local defaultFont = "Fonts\\FRIZQT__.TTF"
    self.Name:SetFont(defaultFont, 10, "OUTLINE")
    self.HealthText:SetFont(defaultFont, 10, "OUTLINE")
    self.PowerText:SetFont(defaultFont, 10, "OUTLINE")

    self:RegisterEvent("PLAYER_LOGIN")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("UNIT_NAME_UPDATE")
    self:RegisterEvent("ARENA_PREP_OPPONENT_SPECIALIZATIONS")
    self:RegisterEvent("ARENA_OPPONENT_UPDATE")
    self:RegisterEvent("ARENA_COOLDOWNS_UPDATE")
    self:RegisterEvent("ARENA_CROWD_CONTROL_SPELL_UPDATE")
    self:RegisterUnitEvent("UNIT_HEALTH", unit)
    self:RegisterUnitEvent("UNIT_MAXHEALTH", unit)
    self:RegisterUnitEvent("UNIT_POWER", unit)
    self:RegisterUnitEvent("UNIT_MAXPOWER", unit)
    self:RegisterUnitEvent("UNIT_DISPLAYPOWER", unit)
    self:RegisterUnitEvent("UNIT_AURA", unit)
    self:RegisterUnitEvent("UNIT_HEAL_PREDICTION", unit)
    self:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED", unit)
    self:RegisterUnitEvent("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", unit)

    self:RegisterForClicks("AnyUp")
    self:SetAttribute("*type1", "target")
    self:SetAttribute("*type2", "focus")
    self:SetAttribute("unit", unit)
    self.unit = unit

    CastingBarFrame_SetUnit(self.CastBar, unit, false, true)

    self.healthbar = self.HealthBar

    self.myHealPredictionBar:ClearAllPoints()
    self.otherHealPredictionBar:ClearAllPoints()
    self.totalAbsorbBar:ClearAllPoints()
    self.overAbsorbGlow:ClearAllPoints()
    self.healAbsorbBar:ClearAllPoints()
    self.overHealAbsorbGlow:ClearAllPoints()
    self.healAbsorbBarLeftShadow:ClearAllPoints()
    self.healAbsorbBarRightShadow:ClearAllPoints()

    self.totalAbsorbBar.overlay = self.totalAbsorbBarOverlay
    self.totalAbsorbBarOverlay:SetAllPoints(self.totalAbsorbBar)
    self.totalAbsorbBarOverlay.tileSize = 32

    self.overAbsorbGlow:SetPoint("TOPLEFT", self.healthbar, "TOPRIGHT", -7, 0)
    self.overAbsorbGlow:SetPoint("BOTTOMLEFT", self.healthbar, "BOTTOMRIGHT", -7, 0)

    self.healAbsorbBar:SetTexture("Interface\\RaidFrame\\Absorb-Fill", true, true)

    self.overHealAbsorbGlow:SetPoint("BOTTOMRIGHT", self.healthbar, "BOTTOMLEFT", 7, 0)
    self.overHealAbsorbGlow:SetPoint("TOPRIGHT", self.healthbar, "TOPLEFT", 7, 0)

    self.TexturePool = CreateTexturePool(self, "ARTWORK", nil, ResetTexture)
end

function sArenaFrameMixin:ResetCastBar()
    local bar = self.CastBar
    bar.casting, bar.channeling, bar.fadeOut, bar.flash = nil, nil, nil, nil
    bar.holdTime = 0
    bar.Spark:Hide()
    bar.Flash:Hide()
    bar.BorderShield:Hide()
    bar.Icon:Show()
    bar:Hide()
end

function sArenaFrameMixin:OnEvent(event, eventUnit, arg1)
    local unit = self.unit

    if ( eventUnit and eventUnit == unit ) then
        if not db or select(2, IsInInstance()) ~= "arena" then return end
        if event ~= "ARENA_OPPONENT_UPDATE" then self:CheckOpponentGUID(UnitGUID(unit)) end
        if not UnitExists(unit) and (event:find("^UNIT_") and event ~= "UNIT_AURA") then return end
        if ( event == "UNIT_NAME_UPDATE" ) then
            self.Name:SetText(GetUnitName(unit))
        elseif ( event == "ARENA_OPPONENT_UPDATE" ) then
            self:UpdatePlayer(arg1)
            self:UpdateVisible()
        elseif ( event == "ARENA_COOLDOWNS_UPDATE" ) then
            self:UpdateTrinket()
        elseif ( event == "ARENA_CROWD_CONTROL_SPELL_UPDATE" ) then
            -- The Legion client treats this event as the authoritative talent/texture
            -- update. The separate ARENA_COOLDOWNS_UPDATE supplies timing data.
            -- Querying the previous API snapshot here can undo the new selection.
            if type(arg1) == "number" and arg1 > 0 and arg1 < math.huge and arg1 % 1 == 0 then
                self:SetTrinketSpell(arg1)
                self.trinketEventSpell, self.trinketEventAt = arg1, GetTime()
            else
                self:UpdateTrinket()
            end
        elseif ( event == "UNIT_AURA" ) then
            self:RefreshDRDurations()
            self:FindAura()
        elseif ( event == "UNIT_HEALTH" ) then
            self:SetLifeState()
            self:SetStatusText()
            local currHp = UnitHealth(unit)
            if ( currHp ~= self.currHp ) then
                self.HealthBar:SetValue(currHp)
                UnitFrameHealPredictionBars_Update(self)
                self.currHp = currHp
            end
        elseif ( event == "UNIT_MAXHEALTH" ) then
            local maxHealth = UnitHealthMax(unit)
            self.HealthBar:SetMinMaxValues(0, maxHealth)
            self.HealthBar:SetValue(UnitHealth(unit))
            self:SetStatusText()
            if maxHealth > 0 then UnitFrameHealPredictionBars_Update(self) else self:ClearHealPrediction() end
        elseif ( event == "UNIT_POWER" ) then
            self:SetStatusText()
            self.PowerBar:SetValue(UnitPower(unit))
        elseif ( event == "UNIT_MAXPOWER" ) then
            self.PowerBar:SetMinMaxValues(0, UnitPowerMax(unit))
            self.PowerBar:SetValue(UnitPower(unit))
            self:SetStatusText()
        elseif ( event == "UNIT_DISPLAYPOWER" ) then
            local _, powerType = UnitPowerType(unit)
            self:SetPowerType(powerType)
            self.PowerBar:SetMinMaxValues(0, UnitPowerMax(unit))
            self.PowerBar:SetValue(UnitPower(unit))
            self:SetStatusText()
        elseif ( event == "UNIT_HEAL_PREDICTION" or event == "UNIT_ABSORB_AMOUNT_CHANGED" ) then
            UnitFrameHealPredictionBars_Update(self)
        elseif ( event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" ) then
            UnitFrameHealPredictionBars_Update(self)
        end
    elseif ( event == "ARENA_COOLDOWNS_UPDATE" ) and not eventUnit then
        if db and select(2, IsInInstance()) == "arena" then
            self:CheckOpponentGUID(UnitGUID(unit))
            self:UpdateTrinket()
        end
    elseif ( event == "PLAYER_LOGIN" ) then
        self:UnregisterEvent("PLAYER_LOGIN")

        if ( not db ) then
            self.parent:Initialize()
        end

        self:Initialize()
    elseif ( event == "PLAYER_ENTERING_WORLD" ) then
        if not db then return end
        self.Name:SetText("")
        self:ResetCastBar()
        self.specID, self.specTexture = nil, nil
        self.class = nil
        self.testControlIndex = nil
        self.testControlGeneration = (self.testControlGeneration or 0) + 1
        self.currentClassIconTexture = nil
        self.currentClassIconStartTime = 0
        self.currentClassIconDuration, self.currentClassIconSpell = nil, nil
        self.currentAuraSpellID, self.currentAuraTexture, self.currentAuraDuration, self.currentAuraStartTime, self.currentAuraSourceGUID = nil, nil, 0, 0, nil
        self.ClassIconCooldown:Clear()
        self:ClearInterrupt()
        self.visibleAura, self.visibleAuras = nil, nil
        self.opponentGUID = nil
        self.wasDead = nil
        self.currHp = nil
        self:ResetTrinket()
        self:ResetRacial()
        self:ResetDR()
        self:UpdateVisible()
        self:UpdatePlayer()
        if UnitExists(unit) then UnitFrameHealPredictionBars_Update(self) else self:ClearHealPrediction() end
    elseif ( event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" ) then
        if not db then return end
        self:UpdateVisible()
        self:UpdatePlayer()
    elseif ( event == "PLAYER_REGEN_ENABLED" ) then
        if InCombatLockdown() then return end
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        self:UpdateVisible()
        if self.pendingDRPositions then self:UpdateDRPositions() end
    end
end

function sArenaFrameMixin:Initialize()
    if self.initialized then return end
    self.initialized = true
    if select(2, IsInInstance()) == "arena" then self:UpdatePlayer() else self:SetMysteryPlayer() end
    self.parent:SetupDrag(self, self.parent, nil, "UpdateFrameSettings")
    self.parent:SetupDrag(self.CastBar, self.CastBar, "castBar", "UpdateCastBarSettings")
    self.parent:SetupDrag(self.Stun, self.Stun, "dr", "UpdateDRSettings")
    self.parent:SetupDrag(self.SpecIcon, self.SpecIcon, "specIcon", "UpdateSpecIconSettings")
    self.parent:SetupDrag(self.Trinket, self.Trinket, "trinket", "UpdateTrinketSettings")
    self.parent:SetupDrag(self.Racial, self.Racial, "racial", "UpdateRacialSettings")
end

function sArenaFrameMixin:OnEnter()
    UnitFrame_OnEnter(self)

    if db then self:UpdateStatusTextVisible() end
end

function sArenaFrameMixin:OnLeave()
    UnitFrame_OnLeave(self)

    if db then self:UpdateStatusTextVisible() end
end

function sArenaFrameMixin:UpdateVisible()
    if ( InCombatLockdown() ) then
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end

    local _, instanceType = IsInInstance()
    local id = self:GetID()
    if ( self.parent.testing and instanceType ~= "arena" ) or
       ( instanceType == "arena" and ( UnitGUID(self.unit) or GetNumArenaOpponentSpecs() >= id or GetNumArenaOpponents() >= id ) ) then
        self:Show()
        if not self.parent.testing then self:RefreshDRDurations() end
    else
        self:Hide()
    end
end

-- Reconcile before consuming either a unit event or a combat-log event.
-- A new opponent can cast before ARENA_OPPONENT_UPDATE is delivered.
function sArenaFrameMixin:ResetOpponent(guid)
    self.opponentGUID=guid
    self:ClearInterrupt()
    self:ResetCastBar()
    self.visibleAura,self.visibleAuras=nil,nil
    self:ResetDR()
    self:ResetTrinket()
    self:ResetRacial()
    self.specID,self.specTexture,self.class=nil,nil,nil
    self.wasDead,self.currHp=nil,nil
    self.testControlIndex=nil
    self.testControlGeneration=(self.testControlGeneration or 0)+1
    self.currentClassIconTexture=nil
    self.currentAuraSpellID,self.currentAuraTexture,self.currentAuraSourceGUID=nil,nil,nil
    self.currentAuraDuration,self.currentAuraStartTime=0,0
    self:UpdateClassIcon()
    self:SetMysteryPlayer()
    self.SpecIcon:Hide()
    self.Name:SetText("")
end

function sArenaFrameMixin:CheckOpponentGUID(guid)
    if guid and self.opponentGUID ~= guid then
        if self.opponentGUID then self:ResetOpponent(guid)
        else self.opponentGUID=guid end
    end
end

function sArenaFrameMixin:UpdatePlayer(unitEvent)
    local unit = self.unit
    if select(2, IsInInstance()) ~= "arena" then
        self.visibleAura, self.visibleAuras = nil, nil
        self:SetMysteryPlayer()
        self:GetClassAndSpec()
        self.currentAuraSpellID, self.currentAuraTexture, self.currentAuraDuration, self.currentAuraSourceGUID = nil, nil, 0, nil
        self:UpdateClassIcon()
        return
    end
    if ( unitEvent == "cleared" ) then
        self:ResetOpponent()
        return
    end
    self:CheckOpponentGUID(UnitGUID(unit))
    self:GetClassAndSpec()
    self:FindAura()
    if ( unitEvent == "unseen" or not UnitExists(unit) ) then
        self:SetMysteryPlayer()
        return
    end

    if C_PvP and C_PvP.RequestCrowdControlSpell then
        C_PvP.RequestCrowdControlSpell(unit)
    elseif RequestArenaUnitCrowdControlSpell then
        RequestArenaUnitCrowdControlSpell(unit)
    end
    self:UpdateTrinket()

    self:UpdateRacial()

    if ( unitEvent == "seen" ) then
        self.parent:SetMouseState(false)
    end

    self.hideStatusText = false

    self.Name:SetText(GetUnitName(unit))
    self.Name:SetShown(db.profile.showNames)

    self:UpdateStatusTextVisible()
    self:SetStatusText()

    self:OnEvent("UNIT_MAXHEALTH", unit)
    self:OnEvent("UNIT_HEALTH", unit)
    self:OnEvent("UNIT_MAXPOWER", unit)
    self:OnEvent("UNIT_POWER", unit)
    self:OnEvent("UNIT_DISPLAYPOWER", unit)

    local color = RAID_CLASS_COLORS[select(2, UnitClass(unit))]

    if ( color and db.profile.classColors ) then
        self.HealthBar:SetStatusBarColor(color.r, color.g, color.b, 1.0)
    else
        self.HealthBar:SetStatusBarColor(0, 1.0, 0, 1.0)
    end
end

function sArenaFrameMixin:ClearHealPrediction()
    for _, key in ipairs({"myHealPredictionBar", "otherHealPredictionBar", "totalAbsorbBar", "overAbsorbGlow", "healAbsorbBar", "overHealAbsorbGlow", "healAbsorbBarLeftShadow", "healAbsorbBarRightShadow"}) do
        if self[key] then self[key]:Hide() end
    end
end

function sArenaFrameMixin:SetMysteryPlayer()
    self:ClearHealPrediction()
    self.currHp = nil
    local f = self.HealthBar
    f:SetMinMaxValues(0,100)
    f:SetValue(100)
    f:SetStatusBarColor(0.5, 0.5, 0.5)

    f = self.PowerBar
    f:SetMinMaxValues(0,100)
    f:SetValue(100)
    f:SetStatusBarColor(0.5, 0.5, 0.5)

    self.hideStatusText = true
    self:SetStatusText()
    self:UpdateStatusTextVisible()

    self.DeathIcon:Hide()
end

function sArenaFrameMixin:GetClassAndSpec()
    if select(2, IsInInstance()) ~= "arena" then
        self.specID, self.specTexture, self.class = nil, nil, nil
        self.SpecIcon:Hide()
        return
    end
    local id = self:GetID()
    if GetNumArenaOpponentSpecs() >= id then
        local specID, gender = GetArenaOpponentSpec(id)
        if specID and specID > 0 and (self.specID ~= specID or not self.specTexture) then
            local _, _, _, icon, _, class = GetSpecializationInfoByID(specID, gender)
            self.specID, self.specTexture = specID, icon
            self.class = class or self.class
            self.SpecIcon.Texture:SetTexture(icon)
        end
    end
    if UnitExists(self.unit) then
        self.class = select(2, UnitClass(self.unit)) or self.class
    end
    if self.specTexture then self.SpecIcon.Texture:SetTexture(self.specTexture) end
    self.SpecIcon:SetShown(self.specTexture ~= nil)
end

function sArenaFrameMixin:FinishClassIconCooldown()
    if not self.parent or not self.parent.db or not self.currentAuraSpellID then return end
    local ending = (self.currentAuraStartTime or 0) + (self.currentAuraDuration or 0)
    local now = GetTime()
    if (self.currentAuraDuration or 0) <= 0 or ending > now then return end
    if self.parent.testing then
        if self.parent.pendingHideTest then return end
        if select(2, IsInInstance()) ~= "arena" and self.testControlIndex then
            local nextIndex = self.testControlIndex + 1
            local bd = BigDebuffs
            if self:GetPortraitAuraMode() == "auto" and self:GetEffectivePortraitAuraMode() == "cc" and bd and bd.test then
                -- With both previews enabled, give BigDebuffs three seconds to
                -- demonstrate a buff on the shared portrait between controls.
                self.testControlGeneration = (self.testControlGeneration or 0) + 1
                local generation = self.testControlGeneration
                self.currentAuraSpellID, self.currentAuraTexture = nil, nil
                self.currentAuraDuration, self.currentAuraStartTime = 0, 0
                self:UpdateClassIcon()
                After(3, function()
                    if self.testControlGeneration == generation and self.parent.testing and
                        not self.parent.pendingHideTest and self:GetEffectivePortraitAuraMode() ~= "off" and
                        select(2, IsInInstance()) ~= "arena" then
                        self:PlayTestControl(nextIndex, GetTime())
                    end
                end)
            else
                self:PlayTestControl(nextIndex, now)
            end
        end
        return
    end
    self:FindAura()
end

function sArenaFrameMixin:UpdateClassIcon()
    if self:GetPortraitAuraMode() == "off" then
        self.currentAuraSpellID, self.currentAuraTexture, self.currentAuraSourceGUID = nil, nil, nil
        self.currentAuraDuration, self.currentAuraStartTime = 0, 0
    end
    if self.currentAuraSpellID and self.currentAuraDuration and self.currentAuraDuration > 0 and
       (self.currentClassIconStartTime ~= self.currentAuraStartTime or self.currentClassIconDuration ~= self.currentAuraDuration or self.currentClassIconSpell ~= self.currentAuraSpellID) then
        -- Commit before invoking native cooldown methods: their callbacks
        -- can synchronously rescan or clear the selected portrait aura.
        self.currentClassIconStartTime = self.currentAuraStartTime
        self.currentClassIconDuration = self.currentAuraDuration
        self.currentClassIconSpell = self.currentAuraSpellID
        self.ClassIconCooldown:SetCooldown(self.currentClassIconStartTime, self.currentClassIconDuration)
    elseif (not self.currentAuraSpellID or not self.currentAuraDuration or self.currentAuraDuration <= 0) and self.currentClassIconSpell then
        self.currentClassIconStartTime = 0
        self.currentClassIconDuration, self.currentClassIconSpell = nil, nil
        self.ClassIconCooldown:Clear()
    end

    local texture = (self.currentAuraSpellID and self.currentAuraTexture) or classIcons[self.class] or 134400

    if self.currentClassIconTexture ~= texture then
        self.currentClassIconTexture = texture
        self.ClassIcon:SetTexture(texture)
    end

    -- Notify BigDebuffs after sArena has committed its own portrait state.
    -- This also covers CLEU lockouts, expiry, test transitions and event ordering.
    local id = self.currentAuraSpellID
    local bd = BigDebuffs
    if bd and type(bd.OnSArenaPortraitChanged) == "function" then
        bd:OnSArenaPortraitChanged(self.unit, self, id)
    end
end

function sArenaFrameMixin:SetTrinketSpell(spellID)
    if type(spellID) ~= "number" or spellID <= 0 or spellID >= math.huge or spellID % 1 ~= 0 then return end
    local trinket = self.Trinket
    if trinket.spellID ~= spellID then
        -- An initial API identification must not discard a just-observed cast.
        if trinket.spellID and not (self.IsTrinketAlias and self:IsTrinketAlias(trinket.spellID, spellID)) then
            self.trinketFallbackStart, self.trinketFallbackEnd = nil, nil
            self.trinketApiStart, self.trinketApiEnd = nil, nil
            self.trinketObservedCast, self.trinketObservedAt = nil, nil
            trinket.Cooldown:Clear()
        end
        trinket.spellID = spellID
    end
    local texture, original = GetSpellTexture(spellID)
    trinket.Texture:SetTexture(original or texture)
    if self.CorrectAdaptationFallback then self:CorrectAdaptationFallback(spellID) end
    if self.ApplyPendingSharedTrinket then self:ApplyPendingSharedTrinket() end
end

function sArenaFrameMixin:UpdateTrinket()
    local spellID, startTime, duration
    -- C_PvP arena API was introduced in 7.2.0. Prefer it on 7.3.5.
    if C_PvP and C_PvP.GetArenaCrowdControlInfo then
        spellID, startTime, duration = C_PvP.GetArenaCrowdControlInfo(self.unit)
        -- Legion ArenaEnemyFrame_UpdateCrowdControl converts milliseconds to seconds.
        if type(startTime) == "number" then startTime = startTime / 1000 end
        if type(duration) == "number" then duration = duration / 1000 end
    end
    if (type(spellID) ~= "number" or spellID <= 0) and GetArenaUnitCrowdControlSpell then
        spellID, startTime, duration = GetArenaUnitCrowdControlSpell(self.unit)
    end
    local trinket = self.Trinket
    spellID = self:NormalizeTrinketSpell(spellID)
    local now = GetTime()
    if self.trinketObservedCast and now - (self.trinketObservedAt or 0) < 2 and spellID
        and not self:IsTrinketAlias(spellID, self.trinketObservedCast) then
        spellID, startTime, duration = nil, nil, nil
    end
    if self.trinketEventSpell and now - (self.trinketEventAt or 0) < 2 and spellID ~= self.trinketEventSpell
        and not (self.IsTrinketAlias and self:IsTrinketAlias(spellID, self.trinketEventSpell)) then
        spellID, startTime, duration = nil, nil, nil
    end
    if type(spellID) == "number" and spellID > 0 and spellID < math.huge and spellID % 1 == 0 then
        self:SetTrinketSpell(spellID)
    else
        -- Missing identification is not a valid timing sample.
        startTime, duration = nil, nil
    end
    if type(startTime) == "number" and startTime >= 0 and startTime <= now + 1 and type(duration) == "number" and duration >= 0 and duration < math.huge then
        if duration > 0 and startTime + duration > now then
            self.trinketApiStart, self.trinketApiEnd = startTime, startTime + duration
        else
            self.trinketApiStart, self.trinketApiEnd = nil, nil
        end
    end
    if trinket.spellID == 196029 then
        self.trinketApiStart, self.trinketApiEnd = nil, nil
        self.trinketFallbackStart, self.trinketFallbackEnd = nil, nil
        trinket.Cooldown:Clear()
        return
    end
    if self.CorrectAdaptationFallback and trinket.spellID then self:CorrectAdaptationFallback(trinket.spellID) end
    if (self.trinketFallbackEnd or 0) <= now then self.trinketFallbackStart, self.trinketFallbackEnd = nil, nil end
    if (self.trinketApiEnd or 0) <= now then self.trinketApiStart, self.trinketApiEnd = nil, nil end
    local ending, starting = self.trinketFallbackEnd, self.trinketFallbackStart
    if (self.trinketApiEnd or 0) > (ending or 0) then ending, starting = self.trinketApiEnd, self.trinketApiStart end
    if ending and starting then trinket.Cooldown:SetCooldown(starting, ending - starting)
    else trinket.Cooldown:Clear() end
end

function sArenaFrameMixin:ResetTrinket()
    self.trinketEventSpell, self.trinketEventAt = nil, nil
    self.trinketObservedCast, self.trinketObservedAt = nil, nil
    self.trinketFallbackStart, self.trinketFallbackEnd = nil, nil
    self.trinketApiStart, self.trinketApiEnd = nil, nil
    self.Trinket.spellID = nil
    self.Trinket.Texture:SetTexture(nil)
    self.Trinket.Cooldown:Clear()
end

local function ResetStatusBar(f)
    f:SetStatusBarTexture(nil)
    f:ClearAllPoints()
    f:SetSize(0, 0)
    f:SetScale(1)
end

local function ResetFontString(f)
    f:SetDrawLayer("OVERLAY", 1)
    f:SetJustifyH("CENTER")
    f:SetJustifyV("MIDDLE")
    f:SetTextColor(1, 0.82, 0, 1)
    f:SetShadowColor(0, 0, 0, 1)
    f:SetShadowOffset(1, -1)
    f:ClearAllPoints()
    f:Hide()
end

function sArenaFrameMixin:ResetLayout()
    self.currentClassIconTexture = nil
    self.currentClassIconStartTime = 0
    self.currentClassIconDuration, self.currentClassIconSpell = nil, nil
    self.ClassIconCooldown:Clear()
    self.ClassIconMask:ClearAllPoints()

    ResetTexture(nil, self.ClassIcon)
    ResetStatusBar(self.HealthBar)
    ResetStatusBar(self.PowerBar)
    ResetStatusBar(self.CastBar)
    self.CastBar:SetHeight(16)
    if self.classMaskAttached then
        self.ClassIcon:RemoveMaskTexture(self.ClassIconMask)
        self.classMaskAttached = nil
    end

    self.ClassIconCooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8")
    if self.ClassIconCooldown.SetUseCircularEdge then self.ClassIconCooldown:SetUseCircularEdge(false) end

    local f = self.Trinket
    f:ClearAllPoints()
    f:SetSize(0, 0)
    f.Texture:SetTexCoord(0, 1, 0, 1)

    f = self.Racial
    f:ClearAllPoints()
    f:SetSize(0, 0)
    f.Texture:SetTexCoord(0, 1, 0, 1)

    f = self.SpecIcon
    f:ClearAllPoints()
    f:SetSize(0, 0)
    f:SetScale(1)
    if self.specMaskAttached then
        f.Texture:RemoveMaskTexture(f.Mask)
        self.specMaskAttached = nil
    end
    f.Texture:SetTexCoord(0, 1, 0, 1)

    -- Исправление: устанавливаем шрифт напрямую через SetFont, чтобы избежать ошибки "Font not set"
    local fontPath = "Fonts\\FRIZQT__.TTF"
    local fontSize = 10

    f = self.Name
    ResetFontString(f)
    f:SetDrawLayer("ARTWORK", 2)
    f:SetFont(fontPath, fontSize, "OUTLINE")

    f = self.HealthText
    ResetFontString(f)
    f:SetDrawLayer("ARTWORK", 2)
    f:SetFont(fontPath, fontSize, "OUTLINE")
    f:SetTextColor(1, 1, 1, 1)

    f = self.PowerText
    ResetFontString(f)
    f:SetDrawLayer("ARTWORK", 2)
    f:SetFont(fontPath, fontSize, "OUTLINE")
    f:SetTextColor(1, 1, 1, 1)

    f = self.CastBar
    f.Icon:SetTexCoord(0, 1, 0, 1)

    self.TexturePool:ReleaseAll()
end

function sArenaFrameMixin:SetPowerType(powerType)
    local color = PowerBarColor[powerType]
    if color then
        self.PowerBar:SetStatusBarColor(color.r, color.g, color.b)
    end
end

-- A hidden opponent can still emit CLEU removals. Do not keep a known
-- removed portrait until its old expiration time. For a visible unit,
-- UNIT_AURA is authoritative (CLEU may precede the updated aura list).
function sArenaFrameMixin:HandleAuraRemoval(event, spellID, sourceGUID)
    if event ~= "SPELL_AURA_REMOVED" and event ~= "SPELL_AURA_BROKEN" and event ~= "SPELL_AURA_BROKEN_SPELL" then return end
    if UnitExists(self.unit) then return end
    local auras = self.visibleAuras
    if not auras then return end
    local match, count, exact, exactCount = nil, 0, nil, 0
    for i, a in ipairs(auras) do
        if a.id == spellID then
            match, count = i, count + 1
            if sourceGUID and a.source == sourceGUID then
                exact, exactCount = i, exactCount + 1
            end
        end
    end
    -- Removal identifies the caster when available; a broken-aura event
    -- may instead identify the breaker. Never guess between overlapping auras.
    local index
    if event == "SPELL_AURA_REMOVED" and sourceGUID then
        if exactCount == 1 then index = exact
        elseif exactCount == 0 and count == 1 and not auras[match].source then index = match end
    elseif count == 1 then index = match end
    if index then table.remove(auras, index); self:FindAura() end
end

function sArenaFrameMixin:FindAura()
    local unit, now = self.unit, GetTime()
    local exists = UnitExists(unit)
    local mode = self:GetEffectivePortraitAuraMode()
    local auras = self.visibleAuras or {}
    if exists then
        auras = {}
        for side = 1, 2 do
            local filter = side == 1 and "HELPFUL" or "HARMFUL"
            for n = 1, 40 do
                local name, _, texture, _, _, duration, expiration, caster, _, _, id = UnitAura(unit, n, filter)
                if not name then break end
                local priority = id and id~=386071 and (auraList[id] or (id == 287712 and 1))
                if priority and texture then
                    duration, expiration = tonumber(duration) or 0, tonumber(expiration) or 0
                    if duration ~= duration or duration < 0 or duration == math.huge then duration = 0 end
                    if expiration ~= expiration or expiration < 0 or expiration == math.huge then expiration = -1 end
                    if expiration == 0 then duration = 0 elseif expiration > now and duration <= 0 then duration = expiration - now end
                    if expiration > 0 and duration > expiration then duration = expiration end
                    if expiration == 0 or expiration > now then
                        auras[#auras+1] = {id=id, texture=texture, priority=priority, duration=duration, expiration=expiration, source=caster and UnitGUID(caster)}
                    end
                end
            end
        end
    end
    local best
    for i = #auras, 1, -1 do
        local a = auras[i]
        if (a.expiration <= now and not (exists and a.expiration == 0)) then
            table.remove(auras, i)
        else
            local priority = self:GetPortraitAuraPriority(a.id, mode)
            if priority then
                a.priority = priority
                if not best or priority <= best.priority then best = a end
            end
        end
    end
    self.visibleAuras, self.visibleAura = auras, best
    if self.currentInterruptSpellID and (self.currentInterruptExpirationTime or 0) <= now then self:ClearInterrupt(true) end
    if self.currentInterruptSpellID and mode ~= "off" then
        local id = self.currentInterruptSpellID
        local priority = self:GetPortraitAuraPriority(id, mode) or math.huge
        if not best or priority < best.priority then
            best = {id=id, texture=self.currentInterruptTexture or GetSpellTexture(id) or 134400,
                priority=priority, duration=self.currentInterruptDuration, expiration=self.currentInterruptExpirationTime}
        end
    end
    self.currentAuraSpellID = best and best.id
    self.currentAuraTexture = best and best.texture
    self.currentAuraSourceGUID = best and best.source
    self.currentAuraDuration = best and best.duration or 0
    self.currentAuraStartTime = best and math.max(0, best.expiration - best.duration) or 0
    self:UpdateClassIcon()
end

function sArenaFrameMixin:ClearInterrupt(keepPackets)
    if not keepPackets then self.interruptPackets = nil end
    if self.interruptTimer then
        self.interruptTimer:Cancel()
        self.interruptTimer = nil
    end
    self.interruptToken = (self.interruptToken or 0) + 1
    self.currentInterruptSpellID = nil
    self.currentInterruptDuration = 0
    self.currentInterruptExpirationTime = 0
    self.currentInterruptTexture = nil
end

-- Command/cast aliases of the same Legion interrupt. Keep the original
-- spell ID for the portrait; normalize only the combat packet identity.
local interruptAliases = {
    [91807]=91802, [93985]=106839, [231665]=31935,
    [119910]=19647, [132409]=19647,
    [119911]=115781, [171139]=171138, [171140]=171138,
}
function sArenaFrameMixin:FindInterrupt(event, spellID, timestamp, sourceGUID, school)
    local interruptDuration = interruptList[spellID]
    if not interruptDuration or event ~= "SPELL_INTERRUPT" then return end
    local now = GetTime()
    -- Record even a shorter lockout which does not replace the portrait.
    -- Otherwise its duplicate could later displace the original timer.
    if type(timestamp) == "number" then
        local packetID = sourceGUID and (interruptAliases[spellID] or spellID) or spellID
        local packets = self.interruptPackets or {}; self.interruptPackets = packets
        for i = #packets, 1, -1 do
            local p = packets[i]
            if now-p.at > 1 then table.remove(packets, i)
            elseif p.stamp == timestamp and p.id == packetID and p.source == sourceGUID and p.school == school then return end
        end
        if #packets >= 32 then table.remove(packets, 1) end
        packets[#packets+1] = {stamp=timestamp,id=packetID,source=sourceGUID,school=school,at=now}
    end
    -- Match the existing BigDebuffs duration policy when integration and
    -- a live opponent identity are available. Standalone tracking is unchanged.
    local bd, guid = BigDebuffs, UnitGUID(self.unit)
    if guid and (not self.opponentGUID or self.opponentGUID == guid) and
        bd and type(bd.GetSArenaInterruptDuration) == "function" then
        local adjusted = bd:GetSArenaInterruptDuration(self.unit, spellID, interruptDuration)
        if type(adjusted) == "number" and adjusted > 0 and adjusted <= interruptDuration then
            interruptDuration = adjusted
        end
    end
    -- With one portrait, show the longest remaining lockout rather than truncating it.
    if (self.currentInterruptExpirationTime or 0) > now + interruptDuration then return end
    self:ClearInterrupt(true)
    self.currentInterruptSpellID = spellID
    self.currentInterruptDuration = interruptDuration
    self.currentInterruptExpirationTime = now + interruptDuration
    self.currentInterruptTexture = GetSpellTexture(spellID)
    local token = self.interruptToken
    guid = guid or self.opponentGUID
    self:FindAura()
    local function expire()
        if self.interruptToken ~= token then return end
        self.interruptTimer = nil
        -- Expiration is not an identity reset: retain the bounded CLEU history.
        self:ClearInterrupt(true)
        if guid == (UnitGUID(self.unit) or self.opponentGUID) then self:FindAura() end
    end
    if NewTimer then
        self.interruptTimer = NewTimer(interruptDuration, expire)
    else
        After(interruptDuration, expire)
    end
end

function sArenaFrameMixin:SetLifeState()
    local unit = self.unit
    if not unit or not UnitExists(unit) then return end

    local isDead = UnitIsDeadOrGhost(unit) and not FindAuraByName(FEIGN_DEATH, unit, "HELPFUL")

    self.DeathIcon:SetShown(not not isDead)
    self.hideStatusText = isDead
    self:UpdateStatusTextVisible()
    if isDead and not self.wasDead then
        self.visibleAura, self.visibleAuras = nil, nil
        self:ClearInterrupt()
        self:ResetDR()
        self:FindAura()
    end
    self.wasDead = isDead
end

function sArenaFrameMixin:SetStatusText(unit)
    -- Страховка: если по какой-то причине шрифт сброшен
    if not self.HealthText:GetFont() then
        self.HealthText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    end
    if not self.PowerText:GetFont() then
        self.PowerText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    end

    if ( self.hideStatusText ) then
        self.HealthText:SetText("")
        self.PowerText:SetText("")
        return
    end

    if ( not unit ) then
        unit = self.unit
    end

    if not unit or not UnitExists(unit) then
        self.HealthText:SetText("")
        self.PowerText:SetText("")
        return
    end

    self:SetStatusTextValues(UnitHealth(unit), UnitHealthMax(unit), UnitPower(unit), UnitPowerMax(unit))
end

-- Use the same number formatting for live opponents and the test preview.
function sArenaFrameMixin:SetStatusTextValues(hp, hpMax, pp, ppMax)
    -- Energy/rage classes can have zero max power temporarily; keep HP visible.
    if ( db.profile.statusText.usePercentage ) then
        self.HealthText:SetText(hpMax > 0 and (ceil((hp / hpMax) * 100) .. "%") or "")
        self.PowerText:SetText(ppMax > 0 and (ceil((pp / ppMax) * 100) .. "%") or "")
    else
        self.HealthText:SetText(hpMax > 0 and AbbreviateLargeNumbers(hp) or "")
        self.PowerText:SetText(ppMax > 0 and AbbreviateLargeNumbers(pp) or "")
    end
end

function sArenaFrameMixin:UpdateStatusTextVisible()
    local show = not self.hideStatusText and (db.profile.statusText.alwaysShow or self:IsMouseOver())
    self.HealthText:SetShown(show)
    self.PowerText:SetShown(show)
end

