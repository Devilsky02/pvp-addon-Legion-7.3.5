-- Preview actual tracked control spells through the same renderer as live auras.
local testControls = {
    {118, 8},     -- Polymorph
    {853, 6},     -- Hammer of Justice
    {51514, 8},   -- Hex
}

local testAll = {{118,8},{642,8},{853,6},{12042,10},{51514,8},{871,8}}
function sArenaFrameMixin:PlayTestControl(index, now)
    local mode = self:GetEffectivePortraitAuraMode()
    if mode == "off" then
        self.testControlIndex = nil
        self.testControlGeneration = (self.testControlGeneration or 0) + 1
        self.currentAuraSpellID, self.currentAuraTexture, self.currentAuraSourceGUID = nil, nil, nil
        self.currentAuraDuration, self.currentAuraStartTime = 0, 0
        self:UpdateClassIcon()
        return
    end
    local samples = mode == "all" and testAll or testControls
    index = (index - 1) % #samples + 1
    local spell, duration = samples[index][1], samples[index][2]
    self.testControlIndex = index
    self.testControlGeneration = (self.testControlGeneration or 0) + 1
    self.currentAuraSpellID = spell
    self.currentAuraTexture = GetSpellTexture(spell) or select(3, GetSpellInfo(spell)) or 134400
    self.currentAuraStartTime = now or GetTime()
    self.currentAuraDuration = duration
    self.currentAuraSourceGUID = nil
    self:UpdateClassIcon()
end

-- Representative level-110 mana user; preview values are not live unit data.
local testHealth, testPower = 4600000, 1100000

function sArenaMixin:Test()
    if InCombatLockdown() or select(2, IsInInstance()) == "arena" or not self.db then return end
    self.pendingHideTest = nil
    self.testing = true

    local currTime = GetTime()

    for i = 1,3 do
        local frame = self["arena"..i]
        if not frame then break end

        frame.visibleAura, frame.visibleAuras = nil, nil
        frame:ClearInterrupt()
        frame:ResetTrinket()
        frame:ResetRacial()
        frame:ResetDR()
        frame:ClearHealPrediction()
        frame.DeathIcon:Hide()
        frame:Show()

        frame.HealthBar:SetMinMaxValues(0, testHealth)
        frame.HealthBar:SetValue(testHealth)
        frame.currHp = nil

        frame.PowerBar:SetMinMaxValues(0, testPower)
        frame.PowerBar:SetValue(testPower)

        frame.currentClassIconTexture = nil
        frame.currentClassIconSpell, frame.currentClassIconDuration, frame.currentClassIconStartTime = nil, nil, nil
        frame.currentAuraSpellID, frame.currentAuraTexture, frame.currentAuraDuration, frame.currentAuraStartTime, frame.currentAuraSourceGUID = nil, nil, 0, 0, nil
        frame.ClassIconCooldown:Clear()
        frame.class = "MAGE"

        frame.SpecIcon:Show()

        frame.SpecIcon.Texture:SetTexture(135846)

        frame:PlayTestControl(i, currTime)

        frame.Name:SetText("arena"..i)
        frame.Name:SetShown(self.db.profile.showNames)

        frame.Trinket.Texture:SetTexture(1322720)
        frame.Trinket.Cooldown:SetCooldown(currTime, math.random(20, 60))

        local sample = self.GetTestRacialSpell and self:GetTestRacialSpell()
        if sample then
            frame.Racial.Texture:SetTexture(GetSpellTexture(sample) or 136129)
            frame.Racial.Cooldown:SetCooldown(currTime, math.random(20, 60))
        end

        local color = RAID_CLASS_COLORS["MAGE"]
        if ( self.db.profile.classColors ) then
            frame.HealthBar:SetStatusBarColor(color.r, color.g, color.b, 1)
        else
            frame.HealthBar:SetStatusBarColor(0, 1, 0, 1)
        end
        frame.PowerBar:SetStatusBarColor(0, 0, 1, 1)

        for n = 1, #self.drCategories do
            local drFrame = frame[self.drCategories[n]]
            if drFrame and self.db.profile.drCategories[self.drCategories[n]] then
                drFrame.Icon:SetTexture(self.drIcons[self.drCategories[n]] or 136071)
                local duration = math.random(5, 18)
                drFrame.drEnd = currTime + duration
                drFrame.Cooldown:SetCooldown(currTime, duration)
                drFrame:Show()

                if ( n == 1 ) then
                    drFrame.Border:SetVertexColor(1, 0, 0, 1)
                else
                    drFrame.Border:SetVertexColor(0, 1, 0, 1)
                end
            end
        end

        frame:UpdateDRPositions()
        frame:ResetCastBar()
        frame.CastBar:SetMinMaxValues(0, 100)
        frame.CastBar:SetValue(65)
        frame.CastBar:Show()
        frame.CastBar:SetAlpha(1)
        frame.CastBar.Icon:SetTexture(136071)
        frame.CastBar.Text:SetText("Polymorph")
        frame.CastBar:SetStatusBarColor(1, 0.7, 0, 1)

        frame.hideStatusText = false
        frame:SetStatusTextValues(testHealth, testHealth, testPower, testPower)
        frame:UpdateStatusTextVisible()
    end
end
function sArenaMixin:HideTest()
    if select(2, IsInInstance()) == "arena" or not self.testing then return end
    if InCombatLockdown() then
        self.pendingHideTest = true
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    self.pendingHideTest = nil
    self.testing = false
    for i = 1, 3 do
        local frame = self["arena"..i]
        if frame then frame:OnEvent("PLAYER_ENTERING_WORLD") end
    end
end
