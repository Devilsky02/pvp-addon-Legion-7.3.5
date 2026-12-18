local GetTime = GetTime

-- Only one icon per opponent. Extra races are opt-in to preserve existing profiles.
local racialData = {
    Human = { id = 59752, cd = 120, sharedCD = 30, name = "Human" },
    Scourge = { id = 7744, cd = 120, sharedCD = 30, name = "Undead" },
    Gnome = { id = 20589, cd = 60, name = "Gnome" },
    Dwarf = { id = 20594, cd = 120, sharedCD = 30, name = "Dwarf" },
    NightElf = { id = 58984, cd = 120, name = "Night Elf" },
    Orc = { id = 20572, cd = 120, name = "Orc", aliases = {33697,33702} },
    Tauren = { id = 20549, cd = 90, name = "Tauren" },
    Troll = { id = 26297, cd = 180, name = "Troll" },
    BloodElf = { id = 28730, cd = 90, name = "Blood Elf", aliases = {25046,50613,69179,80483,129597,155145,202719,232633} },
    Draenei = { id = 59544, cd = 180, name = "Draenei", aliases = {28880,59542,59543,59545,59547,59548,121093} },
    Worgen = { id = 68992, cd = 120, name = "Worgen" },
    Goblin = { id = 69070, cd = 90, name = "Goblin", aliases = {69041} },
    Pandaren = { id = 107079, cd = 120, name = "Pandaren" },
    HighmountainTauren = { id = 255654, cd = 120, name = "Highmountain Tauren" },
    LightforgedDraenei = { id = 255647, cd = 150, name = "Lightforged Draenei" },
    VoidElf = { id = 256948, cd = 180, name = "Void Elf" },
    Nightborne = { id = 260364, cd = 180, name = "Nightborne" },
    DarkIronDwarf = { id = 265221, cd = 120, sharedCD = 30, name = "Dark Iron Dwarf" },
    KulTiran = { id = 287712, cd = 150, name = "KulTiran" },
    MagharOrc = { id = 274738, cd = 120, name = "MagharOrc" },
    ZandalariTroll = { id = 291944, cd = 150, name = "ZandalariTroll" },
    Vulpera = { id = 312411, cd = 90, name = "Vulpera" },
    Harronir = { id = 1237885, cd = 180, name = "Harronir" },
    Skyborne = { id = 1259686, cd = 90, name = "Skyborne" },

}
local racialSpells, racialCategories, racialDefaults = {}, {}, {}
local allied = { LightforgedDraenei=true, VoidElf=true, HighmountainTauren=true, Nightborne=true, DarkIronDwarf=true, KulTiran=true, MagharOrc=true, ZandalariTroll=true, Vulpera=true, Harronir=true, Skyborne=true }
local function RaceToken(unit)
    local _, token = UnitRace(unit)
    if token == "Haranir" then return "Harronir" end
    return token
end
for race, data in pairs(racialData) do
    racialSpells[data.id] = race
    for _, id in ipairs(data.aliases or {}) do racialSpells[id] = race end
    racialCategories[race] = data.name
    racialDefaults[race] = race == "Human" or allied[race] == true
end
sArenaMixin.defaultSettings.profile.racialCategories = racialDefaults
sArenaMixin.racialSpells = racialSpells
sArenaMixin.racialCategoryNames = racialCategories
function sArenaMixin:GetTestRacialSpell()
    local enabled = self.db.profile.racialCategories
    if enabled.Human then return racialData.Human.id end
    local chosen
    for race, data in pairs(racialData) do
        if enabled[race] and GetSpellInfo(data.id) and (not chosen or data.id < chosen) then chosen = data.id end
    end
    return chosen
end

local function GetRemainingCD(frame)
    if not frame or not frame.GetCooldownTimes then return 0 end
    local startTime, duration = frame:GetCooldownTimes()
    if not startTime or not duration then return 0 end
    return math.max(0, (startTime + duration) / 1000 - GetTime())
end

local medallions = { [208683] = 120, [195710] = 180 }
local adaptation = { [195901] = true, [214027] = true, [195756] = true, [195845] = true, [195885] = true, [195895] = true }
sArenaMixin.trinketSpells = {}
for id in pairs(medallions) do sArenaMixin.trinketSpells[id] = true end
for id in pairs(adaptation) do sArenaMixin.trinketSpells[id] = true end
sArenaMixin.trinketSpells[196029] = true -- Relentless, passive; never start a cast-based cooldown.
function sArenaFrameMixin:NormalizeTrinketSpell(id)
    if id == 195710 and (adaptation[self.trinketObservedCast] or (self.Trinket and adaptation[self.Trinket.spellID])) then
        return 214027
    end
    return id
end
function sArenaFrameMixin:IsTrinketAlias(a, b)
    return a == b or not not ((adaptation[a] and adaptation[b]) or (a == 195710 and adaptation[b]) or (b == 195710 and adaptation[a]))
end
local function ExtendTrinket(self, duration)
    local trinket = self.Trinket
    if not trinket or not trinket.Cooldown then return end
    local now = GetTime()
    if duration > (self.trinketFallbackEnd or 0) - now then
        self.trinketFallbackStart, self.trinketFallbackEnd = now, now + duration
    end
    if duration > GetRemainingCD(trinket.Cooldown) then
        trinket.Cooldown:SetCooldown(now, duration)
    end
end

-- A medallion can be observed before UnitRace returns an arena opponent.
-- Reconcile from the original event time, never from the later UI refresh.
local function ApplyObservedTrinketToRacial(self, data)
    local start = self.trinketObservedAt
    if not data or not data.sharedCD or not start then return end
    local now = GetTime()
    local ending = start + data.sharedCD
    local current = math.max(self.racialEnd or 0, now + GetRemainingCD(self.Racial.Cooldown))
    if ending > now and ending > current then
        self.racialStart, self.racialEnd = start, ending
        if self.Racial.Texture:GetTexture() then self.Racial.Cooldown:SetCooldown(start, data.sharedCD) end
    end
end

function sArenaFrameMixin:FindRacial(event, spellID, isSource)
    -- 214027 is also the passive talent aura. Applying that aura at the
    -- start of a match is not proof that Adaptation has triggered.
    -- 195901 is the lockout aura used by the UWoW OmniBar reference.
    -- Do not mistake a passive talent aura (214027) for that lockout.
    if event == "SPELL_AURA_APPLIED" and spellID == 195901 then
        -- Destination already matched to this arena slot by the caller.
    elseif event ~= "SPELL_CAST_SUCCESS" or isSource == false then return end
    local race = racialSpells[spellID]
    local data = race and racialData[race]
    local now = GetTime()
    if data then
        if self.racialObservedRace == race and self.racialLastCastAt and now - self.racialLastCastAt < 0.1 then return end
        if not self.race then self.race = RaceToken(self.unit) or race end
        -- A different racial can be granted by a server/custom transform. Do not replace known identity.
        if self.race and racialData[self.race] and self.race ~= race then return end
        self.racialLastCastAt = now
        self.racialObservedRace = race
        self.racialEnd, self.racialStart = now + data.cd, now
        self.racialLastSpell = spellID
        local opts = self.parent and self.parent.db and self.parent.db.profile.racialCategories
        if (opts and opts[race]) or (not opts and self.Racial.Texture:GetTexture()) then
            self.Racial.Texture:SetTexture(GetSpellTexture(spellID) or GetSpellTexture(data.id))
            self.Racial.Cooldown:SetCooldown(now, data.cd)
        elseif opts then
            self.Racial.Texture:SetTexture(nil)
            self.Racial.Cooldown:Clear()
        end
        if data.sharedCD then
            -- Talent may not have been reported yet. Apply only after identification.
            self.pendingSharedEnd = now + data.sharedCD
            self:ApplyPendingSharedTrinket()
        end
    elseif medallions[spellID] or spellID == 214027 or spellID == 195901 then
        local trinket = self.Trinket
        local isAdaptation = spellID == 195901 or spellID == 214027
        local observed = self.trinketObservedCast
        local elapsed = now - (self.trinketObservedAt or -math.huge)
        -- Match OmniBar's conservative observation policy: a repeated
        -- Adaptation lockout aura is not another activation, and cannot
        -- replace a separately observed longer Gladiator's Medallion.
        if isAdaptation and elapsed >= 0 then
            if observed == 208683 and (self.trinketFallbackEnd or 0) > now + 60 then return end
            if adaptation[observed] and elapsed < 60 then return end
        end
        -- A lockout aura and its accompanying Honorable Medallion cast are
        -- one event. The aura is stronger evidence than an ambiguous cast ID.
        if isAdaptation and observed == 195710 and elapsed < 1 then
            self:SetTrinketSpell(214027)
            self.trinketObservedCast = spellID
            return
        end
        if observed and self:IsTrinketAlias(observed, spellID) and elapsed < 1 then return end
        if (isAdaptation or spellID == 195710) and adaptation[observed] and elapsed < 2 then return end
        if isAdaptation then
            if not adaptation[trinket.spellID] then self:SetTrinketSpell(214027) end
        elseif spellID == 208683 and trinket.spellID ~= spellID then
            self:SetTrinketSpell(spellID)
        elseif not trinket.spellID or trinket.spellID == 196029 then
            self:SetTrinketSpell(spellID)
        end
        -- 195710 may also be triggered by Adaptation; use 60s when identified.
        local duration = (isAdaptation or (spellID == 195710 and adaptation[trinket.spellID])) and 60 or medallions[spellID]
        self.trinketObservedCast, self.trinketObservedAt = spellID, now
        ExtendTrinket(self, duration)
        ApplyObservedTrinketToRacial(self, racialData[self.racialObservedRace or self.race or RaceToken(self.unit)])
    end
end

function sArenaFrameMixin:CorrectAdaptationFallback(spellID)
    if adaptation[spellID] and (self.trinketObservedCast == 195710 or adaptation[self.trinketObservedCast]) and self.trinketObservedAt then
        local ending = self.trinketObservedAt + 60
        -- Only correct timing samples associated with this observed proc.
        -- A later racial shared lockout is an independent timing source.
        if self.trinketApiEnd and self.trinketApiEnd > ending and self.trinketApiStart
            and math.abs(self.trinketApiStart - self.trinketObservedAt) <= 2 then
            self.trinketApiStart, self.trinketApiEnd = self.trinketObservedAt, ending
        end
        if self.trinketFallbackEnd and self.trinketFallbackEnd > ending
            and self.trinketFallbackStart == self.trinketObservedAt then
            self.trinketFallbackStart, self.trinketFallbackEnd = self.trinketObservedAt, ending
            if ending > GetTime() then self.Trinket.Cooldown:SetCooldown(self.trinketObservedAt, 60)
            else self.Trinket.Cooldown:Clear() end
        end
    end
end

function sArenaFrameMixin:ApplyPendingSharedTrinket()
    local id = self.Trinket.spellID
    local remaining = (self.pendingSharedEnd or 0) - GetTime()
    if remaining > 0 and (medallions[id] or adaptation[id]) then ExtendTrinket(self, remaining) end
    if id or remaining <= 0 then self.pendingSharedEnd = nil end
end

function sArenaFrameMixin:UpdateRacial()
    if not self.race then self.race = RaceToken(self.unit) end
    local race = self.racialObservedRace or self.race
    ApplyObservedTrinketToRacial(self, racialData[race])
    local enabled = race and self.parent and self.parent.db and self.parent.db.profile.racialCategories[race]
    local data = enabled and racialData[race]
    self.Racial.Texture:SetTexture(data and (GetSpellTexture(self.racialLastSpell or data.id) or GetSpellTexture(data.id)) or nil)
    if data and self.Racial.Texture:GetTexture() and (self.racialEnd or 0) > GetTime() then
        self.Racial.Cooldown:SetCooldown(self.racialStart, self.racialEnd - self.racialStart)
    else
        self.Racial.Cooldown:Clear()
    end
end

function sArenaFrameMixin:ResetRacial()
    self.pendingSharedEnd = nil
    self.racialLastCastAt = nil
    self.race, self.racialEnd, self.racialStart, self.racialLastSpell, self.racialObservedRace = nil, nil, nil, nil, nil
    self.Racial.Texture:SetTexture(nil)
    self.Racial.Cooldown:Clear()
end
