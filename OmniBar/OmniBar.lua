local OmniBar = OmniBar
local cooldowns = OmniBar.cooldowns

local order = OmniBar.classOrder
local RefreshArenaIdentity, ClearCooldown, HideIcon, StopTest
local function Snapshot(list) local result={} for i=1,#list do result[i]=list[i] end return result end
local function IsPlayerSource(flags)
    return bit.band(flags, COMBATLOG_OBJECT_REACTION_HOSTILE or 64) ~= 0 and
        (bit.band(flags, COMBATLOG_OBJECT_TYPE_PLAYER or 1024) ~= 0 or
        (bit.band(flags, COMBATLOG_OBJECT_CONTROL_PLAYER or 256) ~= 0 and
         bit.band(flags, (COMBATLOG_OBJECT_TYPE_PET or 4096) + (COMBATLOG_OBJECT_TYPE_GUARDIAN or 8192)) ~= 0))
end
-- These effects may be reported without a successful cast. Never start an
-- arbitrary spell timer from its damage/debuff/refresh aura.
local auraOnly = { [87023]=true, [87024]=true, [195901]=true }

local Engine, Rules = OmniBar.enemyEngine, OmniBar.enemyRules
local alternateCast = Rules.aliasPairs
local RestoreEnemyCooldowns
-- A completed cooldown must not advertise an unconfirmed replacement after a spec change.
local function RefreshReadyReplacement(state,icon)
    local display,key=icon.displaySpellID,icon.spellID
    if not display or (display~=key and not Rules.replacements[display]) then return end
    local desired=state.replacements[key]
    if not desired or not Rules.replacements[desired] or not cooldowns[desired] or cooldowns[desired].parent~=key then
        desired=key
    end
    if desired==display or not cooldowns[desired] then return end
    icon.displaySpellID,icon.lastSpellID=desired,desired
    icon.icon:SetTexture(cooldowns[desired].icon)
end
-- Model changes update only visible timers belonging to the same GUID.
local function SyncEnemyCooldown(bar, state, record, icon)
    if not record then return end
    Engine:Advance(record,GetTime())
    local function apply(candidate)
        if not candidate.active or candidate.spellID~=record.key or candidate.sourceGUID~=state.guid then return end
        if not record.finish then
            if candidate.cooldown.finish then OmniBar_CooldownFinish(candidate.cooldown,true) end
            if candidate.active and not candidate.cooldown.finish then RefreshReadyReplacement(state,candidate) end
            return
        end
        local display = state.replacements[record.key] or record.key
        -- Keep the actual observed replacement while its historical cast is cooling down.
        if not state.replacements[record.key] and cooldowns[record.id] and record.id~=record.key and
            (cooldowns[record.id].duration or Rules.replacements[record.id]) then display=record.id end
        if math.abs((candidate.cooldown.finish or 0)-record.finish)<0.0001 and candidate.duration==record.duration and candidate.lastSpellID==record.id and candidate.charges==(record.max>1 and record.spent or nil) and candidate.maxCharges==(record.max>1 and record.max or nil) and candidate.specID==(record.spec or state.spec) and candidate.displaySpellID==display and not not candidate.sharedLockout==not not record.sharedOnly then return end
        candidate.duration, candidate.specID = record.duration, record.spec or state.spec
        candidate.sharedLockout = record.sharedOnly or nil
        candidate.maxCharges = record.max>1 and record.max or nil
        candidate.charges = candidate.maxCharges and record.spent or nil
        candidate.Count:SetText(candidate.charges)
        candidate.lastSpellID = record.id
        candidate.displaySpellID=display
        candidate.icon:SetTexture((cooldowns[display] or cooldowns[record.key]).icon)
        OmniBar_StartCooldown(bar,candidate,record.finish-record.duration)
    end
    if icon then apply(icon); return end
    for _,candidate in ipairs(Snapshot(bar.active)) do
        if candidate.active and candidate.sourceGUID==state.guid and candidate.spellID==record.key then apply(candidate) end
    end
end

-- Defaults
local SETTINGS_VERSION = 4

local BASE_ICON_SIZE = 36

OmniBar.index = 1

OmniBar.bars = {}
OmniBar.framesByKey = {}

function OmniBar:OnEnable()
    local firstEnable = not self.db
    if firstEnable then
        self.db = OmniBarCompatLibStub("AceDB-3.0"):New("OmniBarDBPlus2027", { profile = { bars = {} } }, true)
    end
    local storage = self.db.sv
    local version = tonumber(storage.version)
    if not version or version ~= version or version < SETTINGS_VERSION then storage.version = SETTINGS_VERSION end
    if firstEnable then
        self:AddCustomSpells()
        self:SetupOptions()
        self.db.RegisterCallback(self, "OnProfileChanged", "RebuildBars")
        self.db.RegisterCallback(self, "OnProfileCopied", "RebuildBars")
        self.db.RegisterCallback(self, "OnProfileReset", "RebuildBars")
    end
    self.running = true
    self:RebuildBars()
    if self.RefreshMasque then self:RefreshMasque() end
end

function OmniBar:OnDisable()
    self.running = false
    for i = #self.bars, 1, -1 do self:Delete(self.bars[i].key, true) end
end

function OmniBar:RebuildBars()
    if not self.running then return end
    self:AddCustomSpells()
    self:RefreshCustomSpellOptions()
    local bars = self.db.profile.bars
    if type(bars) ~= "table" then bars = {}; self.db.profile.bars = bars end
    for i = #self.bars, 1, -1 do self:Delete(self.bars[i].key, true) end
    self.index = 1
    local keys = {}
    for key in pairs(bars) do if self:CanUseBarKey(key) then keys[#keys+1] = key end end
    table.sort(keys, function(a, b) return #a == #b and a < b or #a < #b end)
    for _, key in ipairs(keys) do
        if self:CanUseBarKey(key) then
            self:Initialize(key)
            self:AddBarToOptions(key)
            self.index = self.index + 1
        end
    end
    if #self.bars == 0 then self:Create() end
    self:Refresh(true)
    OmniBarCompatLibStub("AceConfigRegistry-3.0"):NotifyChange("OmniBar")
end

function OmniBar:Delete(key, keepProfile)
    if not self.db or type(key) ~= "string" then return end
    local bar = self.framesByKey[key]
    if bar and bar.settings then
        if bar.omniMoving then bar:StopMovingOrSizing(); bar.omniMoving=nil end
        bar:UnregisterAllEvents()
        if bar.testing then StopTest(bar) end
        bar.disabled = true
        bar.testing = nil
        OmniBar_RefreshIcons(bar)
        wipe(bar.specs)
        wipe(bar.detected)
        if bar.arenaGUIDs then wipe(bar.arenaGUIDs) end
        if bar.observedRacials then wipe(bar.observedRacials) end
        if bar.adaptationSeen then wipe(bar.adaptationSeen) end
        Engine:Clear(bar)
        bar.castPackets, bar.castPacketAt = nil, nil
        if bar.petOwners then wipe(bar.petOwners) end
        for i = #self.bars, 1, -1 do
            if self.bars[i] == bar then table.remove(self.bars, i) end
        end
        bar:Hide()
        bar.settings = nil -- inactive named frames must not retain deleted profile tables
    end
    if not keepProfile then self.db.profile.bars[key] = nil end
    if self.options then self.options.args.bars.args[key] = nil end
    if not keepProfile then OmniBarCompatLibStub("AceConfigRegistry-3.0"):NotifyChange("OmniBar") end
end

function OmniBar:Initialize(key, name)
    if not self:CanUseBarKey(key) then return end
    if self.framesByKey[key] and self.framesByKey[key].settings then return self.framesByKey[key] end
    local settings = self:NormalizeBar(self.db.profile.bars[key], name or key)
    self.db.profile.bars[key] = settings
    local f = self.framesByKey[key]
    if not f then
        f = CreateFrame("Frame", key, UIParent, "OmniBarTemplate")
        self.framesByKey[key] = f
        f.icons, f.active, f.detected, f.specs = {}, {}, {}, {}
        f.numIcons = 0
    end
    f.settings, f.key, f.cooldowns = settings, key, cooldowns
    f.BASE_ICON_SIZE = BASE_ICON_SIZE
    f.disabled, f.zone, f.lastAdaptive, f.expiryElapsed = nil, nil, nil, 0
    f:Show()
    f.anchor.text:SetText(settings.name)
    -- Bars own unprotected, lazy-created icon frames; their pools survive profile switches.
    OmniBar_LoadPosition(f)
    f.container:SetScale(settings.size / BASE_ICON_SIZE)
    OmniBar_Center(f)
    f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_FOCUS_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    -- UNIT_AURA is dispatched centrally to share one synchronous snapshot.
    f:RegisterEvent("ARENA_OPPONENT_UPDATE")
    f:RegisterEvent("ARENA_PREP_OPPONENT_SPECIALIZATIONS")
    f:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    f:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
    table.insert(self.bars, f)
    return f
end

function OmniBar:Create()
    if not self.running then return end
    -- WoW frames cannot be destroyed: reuse the first free name instead of
    -- creating an endless sequence of globally named frames after deletion.
    local index = 1
    while self.db.profile.bars["OmniBar"..index] or not self:CanUseBarKey("OmniBar"..index) do index = index + 1 end
    local key = "OmniBar"..index
    self.index = math.max(self.index, index + 1)
    local bar = self:Initialize(key, index == 1 and "OmniBar" or "OmniBar "..index)
    if not bar then return end
    OmniBar_SetZone(bar, true)
    self:AddBarToOptions(key, true)
    
end

function OmniBar:Refresh(full)
    for _, f in ipairs(self.bars) do
        f.container:SetScale(f.settings.size / BASE_ICON_SIZE)
        if full then
            OmniBar_ApplySettings(f)
        else
            OmniBar_LoadPosition(f)
            OmniBar_UpdateIcons(f)
            OmniBar_Center(f)
            OmniBar_Position(f)
            OmniBar_UpdateBorders(f)
        end
    end
end

-- create a lookup table to translate spec names into IDs
local specNames = {}
for classID = 1, (MAX_CLASSES or 12) do
    local _, classToken = (GetClassInfoByID or GetClassInfo)(classID)
    if classToken then
        specNames[classToken] = {}
        for i = 1, (GetNumSpecializationsForClassID(classID) or 0) do
            local id, name = GetSpecializationInfoForClassID(classID, i)
            if name and id then specNames[classToken][name] = id end
        end
    end
end

local function IsHostilePlayer(unit)
    if not unit then return end
    local reaction = UnitReaction("player", unit)
    if not reaction then return end -- out of range
    return UnitIsPlayer(unit) and reaction < 4 and not (UnitIsPossessed and UnitIsPossessed(unit))
end

function OmniBar_ShowAnchor(self)
    if self.disabled or self.settings.locked or #self.active > 0 then
        self.anchor:Hide()
    else
        local width = self.anchor.text:GetWidth() + 29
        self.anchor:SetSize(width, 30)
        self.anchor:Show()
    end
end

function OmniBar_CreateIcon(self)
    if self.numIcons >= self.settings.maxIcons + (self.testLive and #self.testLive or 0) then return end
    local index = self.numIcons + 1
    local key = self:GetName() .. "Icon" .. index
    local suffix=0
    while rawget(_G, key) ~= nil do suffix=suffix+1; key=self:GetName() .. "Icon" .. index .. "_" .. suffix end
    local f = CreateFrame("CheckButton", key, self.container, "OmniBarButtonTemplate")
    self.numIcons = index
    self.icons[index] = f
    f.poolIndex = index
    OmniBar_ConfigureIcon(self, f)
    return f
end

local function SpellBelongsToSpec(spellID, specID)
    local specs = cooldowns[spellID] and cooldowns[spellID].specID
    if not specs then return true end
    if #specs == 0 then return false end
    if not specID or specID == 0 then return true end
    for i = 1, #specs do
        if specs[i] == specID then return true end
    end
    return false
end

local function EnabledSpellIDs(bar, class, specID)
    local ids = {}
    for id, spell in pairs(cooldowns) do
        if not spell.parent and (not class or spell.class == class) and
            OmniBar_IsSpellEnabled(bar, id) and SpellBelongsToSpec(id, specID) then ids[#ids+1] = id end
    end
    table.sort(ids, function(a,b)
        local ca, cb = order[cooldowns[a].class] or 99, order[cooldowns[b].class] or 99
        if ca ~= cb then return ca < cb end
        return a < b
    end)
    return ids
end

function OmniBar_AddIconsByClass(self, class, sourceGUID, specID)
    local wasRefreshing = self.refreshingIcons
    self.refreshingIcons = true
    for _, spellID in ipairs(EnabledSpellIDs(self, class, specID)) do
        OmniBar_AddIcon(self, spellID, sourceGUID, nil, true, nil, specID)
    end
    self.refreshingIcons = wasRefreshing
    if not wasRefreshing then OmniBar_Position(self); OmniBar_UpdateBorders(self) end
end

local function ArenaSlot(guid)
    if type(guid) == "number" and guid >= 1 and guid <= 5 and guid % 1 == 0 then return guid end
    if type(guid) == "string" and guid:match("^[1-5]$") then return tonumber(guid) end
end

local function IconIsSource(iconGUID, guid)
    if not iconGUID or not guid then return false end
    if iconGUID == guid then return true end
    local slot, other = ArenaSlot(iconGUID), ArenaSlot(guid)
    if slot and other then return slot == other end
    if slot then return UnitGUID("arena" .. slot) == guid end
    if other then return UnitGUID("arena" .. other) == iconGUID end
    return false
end

-- Shared honor lockout, only for an observed racial or an identified opponent race.
-- Never infer all three racial abilities on an unknown opponent.
local function ResolvePetOwner(bar, guid, name, flags, now)
    if bit.band(flags, (COMBATLOG_OBJECT_TYPE_PET or 4096) + (COMBATLOG_OBJECT_TYPE_GUARDIAN or 8192)) == 0 and not guid:match("^Pet%-") then return guid, name end
    local function RememberOwner(owner,unit)
        local ownerName=GetUnitName(unit,true) or name
        local owners=bar.petOwners or {}; bar.petOwners=owners
        if not owners[guid] then
            local n=0
            for k,v in pairs(owners) do
                if v.expires<=now then owners[k]=nil else n=n+1 end
            end
            if n>=256 then return owner,ownerName end
        end
        owners[guid]={guid=owner,name=ownerName,expires=now+600}
        return owner,ownerName
    end
    for i = 1, 5 do
        if UnitGUID("arenapet"..i) == guid then
            local unit = "arena"..i
            local owner = UnitGUID(unit)
            if owner and UnitIsPlayer(unit) then return RememberOwner(owner,unit) end
        end
    end
    for _, unit in ipairs({"target", "focus", "mouseover"}) do
        if UnitGUID(unit.."pet") == guid then
            local owner = UnitGUID(unit)
            if owner and UnitIsPlayer(unit) then return RememberOwner(owner,unit) end
        end
    end
    local record = bar.petOwners and bar.petOwners[guid]
    if record and record.expires > now then return record.guid, record.name or name end
    if record then bar.petOwners[guid] = nil end
    return guid, name -- not enough information to identify an owner
end

local sharedRacialID = { [59752] = true, [7744] = true, [265221] = true, [20594] = true }
local racialByRace = { Human = 59752, Scourge = 7744, Undead = 7744, Dwarf = 20594, DarkIronDwarf = 265221 }
local raceUnits = { "target", "focus", "mouseover", "arena1", "arena2", "arena3", "arena4", "arena5" }
local function SharedRacialForGUID(bar, guid)
    local observed = bar.observedRacials and bar.observedRacials[guid]
    if sharedRacialID[observed] then return observed, true end
    -- A non-shared racial (e.g. Cannibalize) does not disprove a shared racial.
    -- Prefer an available race token over that incomplete cast history.
    if UnitRace and guid then
        for _, unit in ipairs(raceUnits) do
            if UnitGUID(unit) == guid and UnitIsPlayer(unit) then
                local _, race = UnitRace(unit)
                if race then return racialByRace[race], true end
            end
        end
    end
    return nil, observed ~= nil
end
local function ApplySharedLockout(bar, id, guid, name)
    if not id or not cooldowns[id] then return end
    local now=GetTime()
    local state=Engine:Get(bar,guid,now,name); if not state then return end
    local record=Engine:Lockout(state,id,now)
    local icon=OmniBar_AddIcon(bar,record.id,guid,name,nil,nil,state.spec,nil,nil,record,true)
    if icon then SyncEnemyCooldown(bar,state,record,icon) end
end

function OmniBar_UpdateBorders(self)
    if #self.active == 0 then return end
    -- One unit snapshot per update, rather than querying both units per icon.
    local focusGUID = self.settings.highlightFocus and UnitGUID("focus")
    local targetGUID = self.settings.highlightTarget and UnitGUID("target")
    local focusClass = self.settings.highlightFocus and IsHostilePlayer("focus") and select(2, UnitClass("focus"))
    local targetClass = self.settings.highlightTarget and IsHostilePlayer("target") and select(2, UnitClass("target"))
    local arenaGUIDs = {}
    for i = 1, #self.active do
        local icon = self.active[i]
        local guid = icon.sourceGUID
        local focus, target
        if guid then
            if ArenaSlot(guid) then
                local index = tostring(guid)
                if arenaGUIDs[index] == nil then arenaGUIDs[index] = UnitGUID("arena"..index) or false end
                guid = arenaGUIDs[index]
            end
            focus = focusGUID and guid == focusGUID
            target = targetGUID and guid == targetGUID
        else
            focus = focusClass and focusClass == icon.class
            target = targetClass and targetClass == icon.class
        end
        icon.FocusTexture:SetAlpha(focus and not target and 1 or 0)
        icon.TargetTexture:SetAlpha(target and 1 or 0)
        icon:SetAlpha(self.settings.unusedAlpha and not icon.cooldown.finish and not (focus or target) and self.settings.unusedAlpha or 1)
    end
end

local function ReconcileKnownSpec(bar, icon, spec)
    if bar.testing or not spec or spec <= 0 or icon.sharedLockout then return end
    local guid=icon.sourceGUID
    local slot=ArenaSlot(guid); if slot then guid=UnitGUID("arena"..slot) end
    local state=bar.enemyState and bar.enemyState[guid]
    if state then
        Engine:SetSpec(state,spec,GetTime())
        if not icon.cooldown.finish then RefreshReadyReplacement(state,icon); return end
        local record=state.spells[icon.spellID]
        if record then icon.sourceGUID=state.guid; SyncEnemyCooldown(bar,state,record,icon); return end
    end
    if not icon.cooldown.finish or icon.specID then return end
    local id = icon.lastSpellID or icon.displaySpellID or icon.spellID
    local duration = OmniBar:GetDuration(id, spec)
    if not duration then return end
    local finish = icon.cooldown.finish + duration - icon.duration
    icon.specID, icon.duration = spec, duration
    local maxCharges = OmniBar:GetMaxCharges(id, spec)
    icon.maxCharges = maxCharges
    icon.charges = maxCharges and math.min(icon.charges or 1, maxCharges) or nil
    icon.Count:SetText(icon.charges)
    icon.cooldown.finish = finish
    if finish <= GetTime() then OmniBar_CooldownFinish(icon.cooldown)
    else OmniBar_StartCooldown(bar, icon, finish - duration) end
end

function OmniBar_UpdateArenaSpecs(self)
    if self.zone ~= "arena" then return end
    for i = 1, 5 do
        local specID = GetArenaOpponentSpec(i)
        if specID and specID > 0 then
            local name = GetUnitName("arena"..i, true)
            if name then self.specs[name] = specID end
            local guid = UnitGUID("arena"..i)
            local state=guid and self.enemyState and self.enemyState[guid]
            if state then Engine:SetSpec(state,specID,GetTime()) end
            for _, icon in ipairs(Snapshot(self.active)) do
                if icon.active and IconIsSource(icon.sourceGUID, guid or i) then ReconcileKnownSpec(self, icon, specID) end
            end
        end
    end
end

function OmniBar_SetZone(self, refresh)
    if not self.settings then return end
    local _, zone = IsInInstance()
    if self.testing then
        if not refresh and zone == self.zone then return end
        StopTest(self)
    end
    local disabled, oldZone = self.disabled, self.zone

    self.zone = zone
    local rated = zone == "pvp" and IsRatedBattleground and IsRatedBattleground()
    self.disabled = (zone == "arena" and not self.settings.arena) or
        (rated and not self.settings.ratedBattleground) or
        (zone == "pvp" and not self.settings.battleground and not rated) or
        (zone == "scenario" and not self.settings.scenario) or
        (zone ~= "arena" and zone ~= "pvp" and zone ~= "scenario" and not self.settings.world)

    self.disabled = not not self.disabled
    if refresh or oldZone ~= zone or disabled ~= self.disabled then
        if self.omniMoving then self:StopMovingOrSizing(); self.omniMoving=nil end
        self.testing = nil
        self.lastAdaptive = self.settings.adaptive
        OmniBar_LoadPosition(self)
        Engine:Clear(self)
        self.restorePending=nil
        OmniBar_RefreshIcons(self)
        OmniBar_UpdateIcons(self)
        OmniBar_ShowAnchor(self)
        wipe(self.detected)
        wipe(self.specs)
        self.observedRacials = {}
        self.arenaGUIDs = {}
        self.adaptationSeen = {}
        self.castPackets, self.castPacketAt = nil, nil
        self.petOwners = {}
        if not self.disabled then
            if zone == "arena" then OmniBar_OnEvent(self, "ARENA_OPPONENT_UPDATE")
            elseif self.settings.showUnused and self.settings.adaptive then
                OmniBar_OnEvent(self, "PLAYER_TARGET_CHANGED")
                OmniBar_OnEvent(self, "PLAYER_FOCUS_CHANGED")
            end
        end
    end
    
end

-- Apply option changes without wiping the observed fight history of all bars.
function OmniBar_ApplySettings(bar)
    if not bar or not bar.settings then return end
    if bar.testing then StopTest(bar) end
    local oldZone, oldDisabled = bar.zone, bar.disabled
    OmniBar_SetZone(bar)
    if bar.disabled or oldZone ~= bar.zone or oldDisabled ~= bar.disabled then return end
    bar.refreshingIcons = true
    local modeChanged=bar.lastAdaptive ~= bar.settings.adaptive
    bar.lastAdaptive=bar.settings.adaptive
    local preferred={}
    if not bar.settings.multiple and bar.zone~="arena" then
        for _,icon in ipairs(bar.active) do
            local current=preferred[icon.spellID]
            if not current or (icon.cooldown.finish or 0)>(current.cooldown.finish or 0) then preferred[icon.spellID]=icon end
        end
    end
    for i = #bar.active, 1, -1 do
        local icon = bar.active[i]
        if not OmniBar_IsSpellEnabled(bar, icon.spellID) or
           (not icon.cooldown.finish and (not bar.settings.showUnused or modeChanged)) or
           (preferred[icon.spellID] and preferred[icon.spellID]~=icon) then
            ClearCooldown(icon); HideIcon(bar, icon)
        end
    end
    -- Trim only if the user explicitly reduces the icon limit. Prefer active timers.
    while #bar.active > bar.settings.maxIcons do
        local icon = bar.active[#bar.active]
        for i = #bar.active, 1, -1 do
            if not bar.active[i].cooldown.finish then icon = bar.active[i]; break end
        end
        ClearCooldown(icon); HideIcon(bar, icon)
    end
    if bar.settings.showUnused and not bar.settings.adaptive then
        for _, id in ipairs(EnabledSpellIDs(bar)) do OmniBar_AddIcon(bar, id, nil, nil, true) end
    elseif bar.settings.showUnused and bar.settings.adaptive then
        wipe(bar.detected)
        if bar.zone == "arena" then OmniBar_OnEvent(bar, "ARENA_OPPONENT_UPDATE")
        else OmniBar_OnEvent(bar, "PLAYER_TARGET_CHANGED"); OmniBar_OnEvent(bar, "PLAYER_FOCUS_CHANGED") end
    end
    RestoreEnemyCooldowns(bar)
    bar.refreshingIcons = nil
    OmniBar_LoadPosition(bar); OmniBar_UpdateIcons(bar); OmniBar_Center(bar)
    OmniBar_Position(bar); OmniBar_UpdateBorders(bar)
end

function OmniBar_OnUpdate(self, elapsed)
    if not self.settings or self.disabled or self.refreshingIcons or (#self.active == 0 and not self.restorePending and not self.guardianPending) then return end
    self.expiryElapsed = (self.expiryElapsed or 0) + elapsed
    if self.expiryElapsed < 0.25 then return end
    self.expiryElapsed = 0
    local now = GetTime()
    if not self.testing then Engine:FinalizeGuardian(self,now,function(state,record) SyncEnemyCooldown(self,state,record) end) end
    -- Finish callbacks may be missed while a cooldown frame is hidden by the client.
    local wasTesting = self.testing
    local list
    for _,icon in ipairs(self.active) do
        if icon.cooldown.finish and icon.cooldown.finish<=now then list=list or {}; list[#list+1]=icon end
    end
    if not list and not self.restorePending then return end
    self.expiryBatch = true
    for i = list and #list or 0, 1, -1 do
        if self.testing ~= wasTesting then break end
        local icon = list[i]
        if icon and icon.active and icon.cooldown.finish and icon.cooldown.finish <= now then
            OmniBar_CooldownFinish(icon.cooldown)
        end
    end
    self.restorePending = nil
    if not self.testing then RestoreEnemyCooldowns(self) end
    self.expiryBatch = nil
    OmniBar_Position(self); OmniBar_UpdateBorders(self)
end

local function HandleLog(self, timestamp, event, _, sourceGUID, sourceName, sourceFlags, _, destGUID, destName, destFlags, _, spellID, spellName, spellSchool, a,b,c,d,e,f,critical)
        if type(event) ~= "string" or (self.disabled and not self.testing) then return end
        -- Swing payload begins at slot 12, with isOffHand at slot 21 for SWING_DAMAGE.
        -- Handle only tracked hostile players; do not create state for unrelated melee attacks.
        if event=="SWING_MISSED" or event=="SWING_DAMAGE" then
            if self.testing or self.disabled then return end
            local guid,flags=sourceGUID,sourceFlags
            if event=="SWING_MISSED" then guid,flags=destGUID,destFlags end
            if type(guid)=="string" and type(flags)=="number" and IsPlayerSource(flags) and bit.band(flags,COMBATLOG_OBJECT_TYPE_PLAYER or 1024)~=0 then
                local state=self.enemyState and self.enemyState[guid]
                if state and state.spec==268 then
                    Engine:PlusBrewSwing(state,event,sourceGUID,destGUID,spellID,critical,GetTime(),timestamp,function(record) SyncEnemyCooldown(self,state,record) end)
                end
            end
            return
        end
        -- Only Guardian Spirit dispels are consumed by the cooldown model.
        if (event == "SPELL_DISPEL" or event == "SPELL_STOLEN") and a ~= Rules.guardian then return end
        if not Engine:Relevant(event,spellID) then return end
        local now
        -- A pet may be out of range of arena/target unit tokens. Remember only
        -- actual hostile player summons; never guess ownership from pet names.
        if event == "SPELL_SUMMON" then
            if type(sourceGUID)=="string" and type(sourceFlags)=="number" and IsPlayerSource(sourceFlags) and bit.band(sourceFlags, COMBATLOG_OBJECT_TYPE_PLAYER or 1024)~=0 and type(destGUID)=="string" and type(destFlags)=="number" and bit.band(destFlags,(COMBATLOG_OBJECT_TYPE_PET or 4096)+(COMBATLOG_OBJECT_TYPE_GUARDIAN or 8192))~=0 then
                local now, n = GetTime(), 0
                local owners = self.petOwners or {}; self.petOwners = owners
                for k,v in pairs(owners) do if v.expires<=now then owners[k]=nil else n=n+1 end end
                if n<256 or owners[destGUID] then owners[destGUID]={guid=sourceGUID,name=sourceName,expires=now+600} end
            end
            return
        end
        if (event=="UNIT_DIED" or event=="UNIT_DESTROYED") and self.petOwners and destGUID then self.petOwners[destGUID]=nil end
        if event == "SPELL_CAST_SUCCESS" and type(timestamp)=="number" and timestamp==timestamp and type(spellID)=="number" and type(sourceGUID)=="string" and type(sourceFlags)=="number" and IsPlayerSource(sourceFlags) then
            now = GetTime()
            local seen = self.castPackets
            if not seen then seen = {}; self.castPackets = seen end
            if not self.castPacketAt or now - self.castPacketAt >= 0.25 or now < self.castPacketAt then
                wipe(seen); self.castPacketAt = now
            end
            local key = tostring(timestamp)..":"..sourceGUID..":"..spellID..":"..tostring(destGUID)
            if seen[key] then return end
            seen[key] = true
        end
        if (event=='SPELL_HEAL' and spellID==Rules.guardianHeal) or ((event=='SPELL_DISPEL' or event=='SPELL_STOLEN') and a==Rules.guardian) then
            Engine:CancelGuardian(self,destGUID,timestamp)
        end
        if event=='SPELL_DISPEL' or event=='SPELL_STOLEN' or (event=='SPELL_HEAL' and spellID==Rules.guardianHeal) then return end
        if self.testing then
            -- Relevant hostile events restore the actual icons before model changes.
            local hostile = type(sourceFlags)=="number" and IsPlayerSource(sourceFlags)
            local hostileDest = type(destFlags)=="number" and IsPlayerSource(destFlags)
            local death = event=="UNIT_DIED" or event=="UNIT_DESTROYED"
            local watched=death and self.enemyDeathTargets and self.enemyDeathTargets[destGUID]
            if watched or (not death and (hostile or hostileDest)) then StopTest(self) else return end
        end
        if self.disabled then return end
        now=now or GetTime()
        if event=="UNIT_DIED" or event=="UNIT_DESTROYED" then
            if type(destGUID)=="string" and destGUID~="" then
                Engine:Death(self,destGUID,now,function(state,record) SyncEnemyCooldown(self,state,record) end,timestamp)
            end
            return
        end
        if spellID==Rules.vulnerable or spellID==Rules.guardian then
            if event=='SPELL_AURA_APPLIED' or event=='SPELL_AURA_REFRESH' or event=='SPELL_AURA_REMOVED' then
                if type(sourceFlags)=='number' and IsPlayerSource(sourceFlags) and type(sourceGUID)=='string' and type(destGUID)=='string' then
                    local state=self.enemyState and self.enemyState[sourceGUID]
                    if state then Engine:TargetAura(self,state,spellID,destGUID,event~='SPELL_AURA_REMOVED',now,timestamp) end
                end
                return
            end
        end
        if event=='SPELL_INTERRUPT' then
            if type(sourceFlags)=='number' and IsPlayerSource(sourceFlags) and type(sourceGUID)=='string' then
                local state=self.enemyState and self.enemyState[sourceGUID]
                if state then Engine:Interrupt(state,spellID,destGUID,now,function(record) SyncEnemyCooldown(self,state,record) end) end
            end
            return
        end
        -- Auras are attributed to their holder, not to the attacker or aura caster.
        if Rules.modeAuras[spellID] or Rules.auraEvidence[spellID] then
            if event=="SPELL_AURA_APPLIED" or event=="SPELL_AURA_REFRESH" or event=="SPELL_AURA_REMOVED" then
                if type(destGUID)=="string" and type(destFlags)=="number" and IsPlayerSource(destFlags) and bit.band(destFlags,COMBATLOG_OBJECT_TYPE_PLAYER or 1024)~=0 and (not Rules.priorityAuras[spellID] or sourceGUID==destGUID) then
                    local state=Engine:Get(self,destGUID,now,destName)
                    if state then Engine:Aura(state,spellID,event~="SPELL_AURA_REMOVED",now,function(changed) SyncEnemyCooldown(self,state,changed) end) end
                end
                return
            end
        end
        if event=="SPELL_DAMAGE" or event=="SPELL_HEAL" then
            if type(sourceGUID)=="string" and type(sourceFlags)=="number" and IsPlayerSource(sourceFlags) and bit.band(sourceFlags,COMBATLOG_OBJECT_TYPE_PLAYER or 1024)~=0 then
                local state=self.enemyState and self.enemyState[sourceGUID]
                if state then
                    local notify=function(record) SyncEnemyCooldown(self,state,record) end
                    if event=="SPELL_DAMAGE" then Engine:Proc(state,spellID,now,notify,critical,timestamp,destGUID)
                    elseif sourceGUID==destGUID then Engine:Heal(state,spellID,now,notify,timestamp,destGUID) end
                end
            end
            return
        end
        if event == "SPELL_AURA_APPLIED" and (spellID == 87023 or spellID == 87024 or spellID == 195901) then
            sourceGUID, sourceName, sourceFlags = destGUID, destName, destFlags
        end
        if self.disabled or type(sourceGUID) ~= "string" or sourceGUID == "" or type(sourceFlags) ~= "number" then return end
        if (event == "SPELL_CAST_SUCCESS" or (event == "SPELL_AURA_APPLIED" and auraOnly[spellID])) and IsPlayerSource(sourceFlags) then
            -- Demonic can grant the same aura without casting Metamorphosis.
            if spellID == 162264 or spellID == 86949 or (auraOnly[spellID] and event ~= "SPELL_AURA_APPLIED") then return end
            sourceGUID, sourceName = ResolvePetOwner(self, sourceGUID, sourceName, sourceFlags, now)
            local state=Engine:Get(self,sourceGUID,now,sourceName)
            if not state then return end
            local specID
            if self.zone=="arena" then
                for i=1,5 do if UnitGUID("arena"..i)==sourceGUID then specID=GetArenaOpponentSpec(i); break end end
            elseif sourceName then specID=self.specs[sourceName] end
            if type(specID)=="number" and specID>0 then
                if state.spec~=specID then
                    Engine:SetSpec(state,specID,now)
                    for _,candidate in ipairs(Snapshot(self.active)) do
                        if candidate.active and candidate.sourceGUID==state.guid then SyncEnemyCooldown(self,state,state.spells[candidate.spellID],candidate) end
                    end
                end
            else specID=nil end
            if spellID == 195901 or spellID == 195710 then
                local adaptation = self.adaptationSeen or {}; self.adaptationSeen = adaptation
                local prior = adaptation[sourceGUID]
                -- A repeated proc aura is not a new use; a separately observed manual
                -- medallion must not be suppressed for an entire minute.
                if prior and now-prior < (spellID==195901 and 60 or 1) then return end
                if spellID == 195901 then
                    local count = 0; for _ in pairs(adaptation) do count = count + 1 end
                    if count >= 128 and not prior then wipe(adaptation) end
                    adaptation[sourceGUID] = now
                end
            end
            local record, duplicate
            if event=="SPELL_AURA_APPLIED" then
                Engine:Evidence(state,spellID,now)
                if spellID==87023 or spellID==87024 then record,duplicate=Engine:ProcCooldown(state,spellID,now)
                elseif spellID==195901 then record,duplicate=Engine:Cast(state,spellID,now,timestamp,destGUID,specID) end
            end
            if event=="SPELL_CAST_SUCCESS" then
                record,duplicate=Engine:Cast(state,spellID,now,timestamp,destGUID,specID)
                if spellID==235963 and not record then return end
                if not duplicate then
                    Engine:Evidence(state,spellID,now)
                    Engine:Effects(state,spellID,now,function(changed) SyncEnemyCooldown(self,state,changed) end,timestamp,destGUID)
                end
            end
            if duplicate then SyncEnemyCooldown(self,state,record); return end
            if cooldowns[spellID] and (cooldowns[spellID].class ~= "RACIAL" or event == "SPELL_CAST_SUCCESS" or spellID == 195901) and spellID ~= 86949 then
                local packet=event; if record then packet=nil end
                local icon=OmniBar_AddIcon(self, record and record.id or spellID, sourceGUID, sourceName, nil, nil, state.spec or specID, packet, nil, record)
                if icon and record then icon.sourceGUID=state.guid; SyncEnemyCooldown(self,state,record,icon) end
            end
            if event == "SPELL_CAST_SUCCESS" then
                local canonical = cooldowns[spellID] and (cooldowns[spellID].parent or spellID)
                if canonical ~= 208683 and canonical and cooldowns[canonical].class == "RACIAL" then
                    local observed = self.observedRacials or {}; self.observedRacials = observed
                    if not observed[sourceGUID] then
                        local n = 0; for _ in pairs(observed) do n = n + 1 end
                        if n >= 128 then wipe(observed) end
                    end
                    if sharedRacialID[canonical] or not observed[sourceGUID] then observed[sourceGUID] = canonical end
                end
                if sharedRacialID[canonical] then
                    ApplySharedLockout(self, 208683, sourceGUID, sourceName)
                elseif canonical == 208683 then
                    local racial, observed = SharedRacialForGUID(self, sourceGUID)
                    if not racial and not observed then
                        for _, icon in ipairs(self.active) do
                            if sharedRacialID[icon.spellID] and IconIsSource(icon.sourceGUID, sourceGUID) then racial = icon.spellID; break end
                        end
                    end
                    ApplySharedLockout(self, racial, sourceGUID, sourceName)
                end
            elseif spellID == 195901 then
                local racial = SharedRacialForGUID(self, sourceGUID)
                ApplySharedLockout(self, racial, sourceGUID, sourceName)
            end
        end
end

-- Read the Legion aura list once per UNIT_AURA dispatch, regardless of the
-- number of bars. Never keep a snapshot across separate events.
local function ReadVisibleAuras(unit)
    if type(unit)~="string" or not UnitAura then return end
    if unit~="target" and unit~="focus" and not unit:match("^arena[1-5]$") then return end
    if not IsHostilePlayer(unit) then return end
    local guid=UnitGUID(unit); if not guid then return end
    local snapshot={guid=guid,now=GetTime(),count=0,visible=UnitIsVisible and UnitIsVisible(unit)}
    for i=1,40 do
        local name,_,_,_,_,_,expiration,caster,_,_,id=UnitAura(unit,i,"HELPFUL")
        if not name then break end
        if Rules.modeAuras[id] or (Rules.auraEvidence[id] and (not Rules.priorityAuras[id] or (caster and UnitGUID(caster)==guid))) then
            local n=snapshot.count
            snapshot[n+1],snapshot[n+2]=id,expiration
            snapshot.count=n+2
        end
    end
    if snapshot.count>0 then snapshot.name=GetUnitName(unit,true) end
    return snapshot
end

local function ObserveVisibleAuras(bar,unit,snapshot)
    snapshot=snapshot or ReadVisibleAuras(unit)
    if not snapshot then return end
    local guid,now=snapshot.guid,snapshot.now
    local state=bar.enemyState and bar.enemyState[guid]
    if snapshot.count==0 and not state then return end
    local visibleMode,visibleEvidence={},{}
    local notify
    if snapshot.count>0 then
        state=Engine:Get(bar,guid,now,snapshot.name)
        if not state then return end
        for i=1,snapshot.count,2 do
            local id,expiration=snapshot[i],snapshot[i+1]
            if Rules.modeAuras[id] then visibleMode[id]=true else visibleEvidence[id]=true end
            if Rules.modeAuras[id] or not Engine:HasAura(state,id,now) then
                notify=notify or function(changed) SyncEnemyCooldown(bar,state,changed) end
                Engine:Aura(state,id,true,now,notify)
            end
            if Rules.auraEvidence[id] and type(expiration)=="number" and expiration>now then state.auras[id]=expiration end
        end
    end
    -- A visible empty list is authoritative; an invisible unit is not.
    if snapshot.visible then
        for id in pairs(state.visibleMode or {}) do
            if not visibleMode[id] then Engine:Aura(state,id,false,now) end
        end
        state.visibleMode=visibleMode
        for id in pairs(state.visibleEvidence or {}) do
            if not visibleEvidence[id] then
                notify=notify or function(changed) SyncEnemyCooldown(bar,state,changed) end
                Engine:Aura(state,id,false,now,notify)
            end
        end
        state.visibleEvidence=visibleEvidence
    end
end

local function DispatchVisibleAuras(unit)
    local snapshot
    for _,bar in ipairs(OmniBar.bars) do
        if bar.settings and not bar.disabled and not bar.testing then
            if not snapshot then
                snapshot=ReadVisibleAuras(unit)
                if not snapshot then return end
            end
            ObserveVisibleAuras(bar,unit,snapshot)
        end
    end
end

function OmniBar_OnEvent(self, event, ...)
    if not self.settings then return end
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        if select("#", ...) > 0 then HandleLog(self, ...)
        elseif type(CombatLogGetCurrentEventInfo) == "function" then HandleLog(self, CombatLogGetCurrentEventInfo()) end

    elseif event == "UNIT_AURA" then
        if not self.disabled and not self.testing then ObserveVisibleAuras(self,...) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        OmniBar_SetZone(self, true)
        
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        OmniBar_SetZone(self)

    elseif event == "UPDATE_BATTLEFIELD_STATUS" then -- IsRatedBattleground() doesn't return valid response until this event
        OmniBar_SetZone(self)

    elseif event == "UPDATE_BATTLEFIELD_SCORE" then
        if self.disabled or self.zone ~= "pvp" then return end
        -- Scoreboard snapshot replaces previous names, rather than accumulating them.
        wipe(self.specs)
        for i = 1, GetNumBattlefieldScores() do
            local name, _,_,_,_,_,_,_, classToken, _,_,_,_,_,_, talentSpec = GetBattlefieldScore(i)
            if name and specNames[classToken] and specNames[classToken][talentSpec] then
                self.specs[name] = specNames[classToken][talentSpec]
            end
        end
        for _,state in pairs(self.enemyState or {}) do
            local spec=state.name and self.specs[state.name]
            if spec then Engine:SetSpec(state,spec,GetTime()) end
        end
        for _, icon in ipairs(Snapshot(self.active)) do
            if icon.active and icon.sourceName then ReconcileKnownSpec(self, icon, self.specs[icon.sourceName]) end
        end

    elseif event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" or event == "ARENA_OPPONENT_UPDATE" then
        if self.zone ~= "arena" then return end
        if self.testing then StopTest(self) end
        if self.disabled then return end
        RefreshArenaIdentity(self)
        OmniBar_UpdateArenaSpecs(self)
        if not self.settings.adaptive then return end
        for i = 1, 5 do
            local specID = GetArenaOpponentSpec(i)
            if specID and specID > 0 then
                -- only add icons if show unused is checked
                if not self.settings.showUnused then return end
                if self.detected[i] ~= specID then
                    local class = select(6, GetSpecializationInfoByID(specID))
                    if class then
                        OmniBar_AddIconsByClass(self, class, i, specID)
                        self.detected[i] = specID
                    end
                end
            end
        end

    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" or event == "PLAYER_REGEN_DISABLED" then
        if self.testing and event == "PLAYER_REGEN_DISABLED" then StopTest(self) end
        if self.disabled or self.testing then return end

        -- update icon borders
        if event=="PLAYER_FOCUS_CHANGED" then ObserveVisibleAuras(self,"focus") else ObserveVisibleAuras(self,"target") end
        OmniBar_UpdateBorders(self)

        -- we don't need to add in arena
        if self.zone == "arena" then return end

        -- only add icons if show adaptive is checked
        if not self.settings.showUnused or not self.settings.adaptive then return end

        local unit = event == "PLAYER_FOCUS_CHANGED" and "focus" or "target"
        if IsHostilePlayer(unit) then
            local _, class = UnitClass(unit)
            if class then
                -- Outside arenas these icons are class-based, not GUID-based.
                if self.detected[class] then return end
                self.detected[class] = true
                OmniBar_AddIconsByClass(self, class)
            end
        end
    end
end

function OmniBar_SavePosition(self, set)
    local point, relativeTo, relativePoint, xOfs, yOfs = self:GetPoint()
    local frameStrata = self:GetFrameStrata()
    relativeTo = relativeTo and relativeTo:GetName() or "UIParent"
    if set then
        if set.point then point = set.point end
        if set.relativeTo then relativeTo = set.relativeTo end
        if set.relativePoint then relativePoint = set.relativePoint end
        if set.xOfs then xOfs = set.xOfs end
        if set.yOfs then yOfs = set.yOfs end
        if set.frameStrata then frameStrata = set.frameStrata end
    end

    if not self.settings.position then
        self.settings.position = {}
    end
    self.settings.position.point = point
    self.settings.position.relativeTo = relativeTo
    self.settings.position.relativePoint = relativePoint
    self.settings.position.xOfs = xOfs
    self.settings.position.yOfs = yOfs
    self.settings.position.frameStrata = frameStrata
    OmniBar:NormalizePosition(self.settings)
end

function OmniBar_LoadPosition(self)
    local pos = OmniBar:NormalizePosition(self.settings)
    local target = _G[pos.relativeTo]
    if (type(target) ~= "table" and type(target) ~= "userdata") or type(target.GetObjectType) ~= "function" then target = UIParent end
    local ancestor, seen = target, {}
    while ancestor do
        if ancestor == self or seen[ancestor] then target = UIParent; break end
        seen[ancestor] = true
        ancestor = ancestor.GetParent and ancestor:GetParent()
    end
    self:ClearAllPoints()
    -- A manually entered frame may create an indirect anchor cycle.
    if not pcall(self.SetPoint, self, pos.point, target, pos.relativePoint, pos.xOfs, pos.yOfs) then
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    self:SetFrameStrata(pos.frameStrata)
end

function OmniBar_IsSpellEnabled(self, spellID)
    if not self or not self.settings or not spellID or not cooldowns[spellID] then return end
    -- Check for an explicit rule
    local key = "spell"..spellID
    if type(self.settings[key]) == "boolean" then
        if self.settings[key] then
            return true
        end
    elseif not self.settings.noDefault and cooldowns[spellID].default then
        -- Not user-set, but a default cooldown
        return true
    end
end

function OmniBar_Center(self)
    local parentWidth = UIParent:GetWidth()
    local clamp = self.settings.center and (1 - parentWidth)/2 or 0
    self:SetClampRectInsets(clamp, -clamp, 0, 0)
    clamp = self.settings.center and (self.anchor:GetWidth() - parentWidth)/2 or 0
    self.anchor:SetClampRectInsets(clamp, -clamp, 0, 0)
end

local function DetachMasque(icon)
    local group = icon.MasqueGroup
    if type(group)=="table" and type(group.RemoveButton)=="function" then
        group:RemoveButton(icon)
    end
    icon.MasqueGroup = nil
end

local function StopGlow(icon)
    icon.flashAnim:Stop()
    icon.newitemglowAnim:Stop()
    icon.flash:SetAlpha(0)
    icon.NewItemTexture:SetAlpha(0)
end

ClearCooldown = function(icon)
    icon.resetTarget,icon.resetUntil=nil,nil
    icon.sharedLockout=nil
    icon.cooldown.finish = nil -- clear before SetCooldown/Hide can invoke scripts
    icon.charges = nil
    icon.Count:SetText(nil)
    icon.cooldown:SetCooldown(0, 0)
    icon.cooldown:Hide()
    StopGlow(icon)
end

local function ResetReleasedIcon(icon)
    icon.active,icon.testPreview=nil,nil
    if GameTooltip.IsOwned and GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
    DetachMasque(icon)
    icon.sourceGUID, icon.specID, icon.lastEvent, icon.lastEventAt, icon.lastSpellID = nil, nil, nil, nil, nil
    icon.displaySpellID, icon.duration, icon.maxCharges, icon.sourceName = nil, nil, nil, nil
    icon.spellID,icon.class,icon.added=nil,nil,nil
    icon.Name:SetText("")
    icon.TargetTexture:SetAlpha(0)
    icon.FocusTexture:SetAlpha(0)
    icon:Hide()
end

HideIcon = function(bar, icon)
    for i = #bar.active, 1, -1 do
        if bar.active[i] == icon then table.remove(bar.active, i); break end
    end
    ResetReleasedIcon(icon)
end

RefreshArenaIdentity = function(bar)
    local slots = bar.arenaGUIDs or {}; bar.arenaGUIDs = slots
    local changed = false
    local current, present = {}, {}
    for slot = 1, 5 do
        local guid = UnitGUID("arena"..slot)
        current[slot] = guid
        if guid then present[guid] = true end
    end
    -- Convert preparation placeholders to stable identities before a slot can move.
    for _, icon in ipairs(bar.active) do
        local slot = ArenaSlot(icon.sourceGUID)
        if slot and (slots[slot] or current[slot]) then
            icon.sourceGUID = slots[slot] or current[slot]
        end
    end
    for slot = 1, 5 do
        local guid = current[slot]
        local old = slots[slot]
        local spec = GetArenaOpponentSpec(slot)
        if guid and old and guid ~= old then
            for i = #bar.active, 1, -1 do
                local icon = bar.active[i]
                if (icon.sourceGUID == old and not present[old]) or ArenaSlot(icon.sourceGUID) == slot then
                    ClearCooldown(icon); HideIcon(bar, icon); changed = true
                end
            end
            if not present[old] then
                Engine:Forget(bar,old)
                if bar.observedRacials then bar.observedRacials[old] = nil end
                if bar.adaptationSeen then bar.adaptationSeen[old] = nil end
            end
            wipe(bar.specs)
            bar.detected[slot] = nil
        elseif spec and spec > 0 and bar.detected[slot] and bar.detected[slot] ~= spec then
            for i = #bar.active, 1, -1 do
                local icon = bar.active[i]
                if not icon.cooldown.finish and (ArenaSlot(icon.sourceGUID) == slot or (guid and icon.sourceGUID == guid)) then
                    ClearCooldown(icon); HideIcon(bar, icon); changed = true
                end
            end
            bar.detected[slot] = nil
        end
        if guid then slots[slot] = guid end
    end
    if changed then OmniBar_Position(bar); OmniBar_UpdateBorders(bar) end
end

function OmniBar_CooldownFinish(self, force)
    local icon = self:GetParent()
    local bar = icon:GetParent():GetParent()
    if bar.refreshingIcons or not icon.active or not self.finish or (bar.testing and not icon.testPreview) then return end
    force = force == true
    local now, finish = GetTime(), self.finish
    -- Early native finish callbacks must not grant a charge before its deadline.
    -- The periodic expiry sweep handles a callback that arrives too soon.
    if not force and now < finish then return end
    -- Model-owned cooldowns have one authoritative recharge clock. The legacy
    -- counter remains only for racials/shared lockouts and test previews.
    local state = not bar.testing and bar.enemyState and bar.enemyState[icon.sourceGUID]
    local record = state and state.spells[icon.spellID]
    if record and not force then
        Engine:Advance(record,now)
        if record.finish then
            if record.finish>now and finish<=now then SyncEnemyCooldown(bar,state,record,icon) end
            return
        end
        force=true -- model already recovered every elapsed charge
    end
    if not force and icon.charges and icon.charges > 1 then
        -- Advance from the original expiry, not from a delayed callback.
        local elapsed = math.max(1, math.floor((now - finish) / icon.duration) + 1)
        icon.charges = icon.charges - elapsed
        if icon.charges > 0 then
            icon.Count:SetText(icon.charges)
            OmniBar_StartCooldown(bar, icon, finish + (elapsed - 1) * icon.duration)
            return
        end
    end
    ClearCooldown(icon)
    if not bar.testing then bar.restorePending=true end
    if bar.testing or not bar.settings.showUnused then HideIcon(bar, icon) else
        icon:SetAlpha(bar.settings.unusedAlpha)
        if state then RefreshReadyReplacement(state,icon) end
        if bar.zone ~= "arena" and not bar.settings.multiple then icon.sourceGUID = nil end
    end
    if bar.testing and #bar.active == 0 then
        StopTest(bar)
        return
    end
    if not bar.expiryBatch then OmniBar_Position(bar); OmniBar_UpdateBorders(bar) end
end

function OmniBar_RefreshIcons(self)
    self.refreshingIcons = true
    for i = 1, self.numIcons do
        local icon = self.icons[i]
        icon.active = nil
        ClearCooldown(icon)
        ResetReleasedIcon(icon)
    end
    wipe(self.active)
    if not self.disabled and not self.testing and self.settings.showUnused and not self.settings.adaptive then
        for _, id in ipairs(EnabledSpellIDs(self)) do OmniBar_AddIcon(self, id, nil, nil, true) end
    end
    self.refreshingIcons = nil
    OmniBar_Position(self)
    OmniBar_UpdateBorders(self)
end

function OmniBar_StartCooldown(self, icon, start)
    icon.cooldown.finish = start + icon.duration
    icon.cooldown:SetSwipeColor(0, 0, 0, self.settings.swipeAlpha)
    icon.cooldown:SetCooldown(start, icon.duration)
    -- SetCooldown may synchronously finish an elapsed timer. Do not
    -- undo the ready/hidden state established by its completion callback.
    if icon.cooldown.finish then
        icon:SetAlpha(1)
        icon.cooldown:Show()
    end
end

local function PlayGlow(bar, icon)
    if bar.settings.glow then
        icon.flashAnim:Play()
        icon.newitemglowAnim:Play()
    end
end

local function GetMasque()
    for _, key in ipairs({"UwowCompatLibStub", "LibStub", "OmniBarCompatLibStub"}) do
        local stub = _G[key]
        if type(stub) == "table" and type(stub.GetLibrary) == "function" then
            local ok, api = pcall(stub.GetLibrary, stub, "Masque", true)
            if ok and type(api) == "table" and type(api.Group) == "function" then return api end
        end
    end
end
local function HasMasqueSkin(icon)
    local g=icon.MasqueGroup
    return type(g)=="table" and not g.Deleted and not (type(g.db)=="table" and g.db.Disabled)
end
local function ApplyMasque(icon, spell)
    local masque = GetMasque()
    local ok, group
    if masque then ok, group = pcall(masque.Group, masque, "OmniBar", spell.name) end
    if not ok or type(group)~="table" or group.Deleted or type(group.AddButton)~="function" then
        DetachMasque(icon)
        return
    end
    if group == icon.MasqueGroup and (type(group.Buttons)~="table" or group.Buttons[icon]) then return end
    DetachMasque(icon)
    group:AddButton(icon, {
        FloatingBG = false, Icon = icon.icon, Cooldown = icon.cooldown,
        Flash = false, Pushed = false, Normal = icon:GetNormalTexture(),
        Disabled = false, Checked = false, Border = false,
        AutoCastable = false, Highlight = false, Hotkey = false,
        Count = false, Name = false, Duration = false, HotKey = false, AutoCast = false,
        Shine = false, PreserveCooldownColor = true, RestoreHost = true, HostIconLayer = "BACKGROUND",
    })
    icon.MasqueGroup = group
end
function OmniBar:RefreshMasque()
    local api=GetMasque()
    if not api then return end
    if self.masqueAPI ~= api and type(api.Register)=="function" then
        api:Register("OmniBar", function()
            if self.masqueAPI ~= api or GetMasque() ~= api then return end
            for _,bar in ipairs(self.bars) do for _,icon in ipairs(bar.icons) do
                if icon.MasqueGroup then OmniBar_ConfigureIcon(bar,icon) end
            end end
        end)
        self.masqueAPI=api
    end
    for _,bar in ipairs(self.bars) do for _,icon in ipairs(bar.icons) do
        if icon.active and cooldowns[icon.spellID] then
            ApplyMasque(icon,cooldowns[icon.spellID]); OmniBar_ConfigureIcon(bar,icon)
        end
    end end
end
local masqueDriver=CreateFrame("Frame")
masqueDriver:RegisterEvent("ADDON_LOADED")
masqueDriver:RegisterEvent("PLAYER_LOGIN")
masqueDriver:RegisterEvent("UNIT_AURA")
masqueDriver:SetScript("OnEvent",function(_,event,name)
    if event=="UNIT_AURA" then
        if OmniBar.running then DispatchVisibleAuras(name) end
        return
    end
    if event=="PLAYER_LOGIN" or name=="Masque" or name=="Masque_Caith" then
        C_Timer.After(0,function() if OmniBar.running then OmniBar:RefreshMasque() end end)
    end
end)

function OmniBar_AddIcon(self, spellID, sourceGUID, sourceName, init, test, specID, combatEvent, sharedDuration, model, restoring)
    if not self or not self.settings or self.disabled then return end
    local original = cooldowns[spellID]
    if not original then return end
    if init and sourceGUID then
        local slot=ArenaSlot(sourceGUID)
        local guid=slot and UnitGUID("arena"..slot) or sourceGUID
        local state=self.enemyState and self.enemyState[guid]
        local replacement=state and state.replacements[original.parent or spellID]
        if replacement and cooldowns[replacement] then spellID=replacement; original=cooldowns[replacement] end
    end
    local originalSpellID = spellID
    spellID = original.parent or spellID
    local spell = cooldowns[spellID]
    if not spell or not OmniBar_IsSpellEnabled(self, spellID) then return end
    local slot = ArenaSlot(sourceGUID)
    if self.zone == "arena" then
        if not slot and sourceGUID then
            for i = 1, 5 do if UnitGUID("arena"..i) == sourceGUID then slot = i; break end end
        end
        local actual = slot and GetArenaOpponentSpec(slot)
        if actual and actual > 0 then specID = actual end
    end
    if not specID or specID == 0 then specID = sourceName and self.specs[sourceName] end
    specID = type(specID) == "number" and specID > 0 and specID or nil
    -- New Plus talent is not a baseline ability: no speculative ready icon.
    -- The engine also rejects incompatible observed casts, but the UI has a fallback path.
    if originalSpellID==108839 and specID==64 then return end
    if originalSpellID==414660 and ((specID and specID~=64) or (init and not test and not model)) then return end
    local function allowed(spec)
        local custom = OmniBarDBPlus2027 and OmniBarDBPlus2027.cooldowns
        return not custom or ((not custom[originalSpellID] or SpellBelongsToSpec(originalSpellID, spec)) and
            (not custom[spellID] or SpellBelongsToSpec(spellID, spec)))
    end
    if not allowed(specID) then return end
    local icon, duplicate, ready, lastDuplicate
    for _, candidate in ipairs(self.active) do
        if candidate.spellID == spellID then
            duplicate = true
            lastDuplicate = candidate
            if not candidate.cooldown.finish then ready = candidate end
            if (init and not sourceGUID) or IconIsSource(candidate.sourceGUID, sourceGUID) or
                (not candidate.sourceGUID and not (init and self.zone == "arena" and sourceGUID)) then
                icon = candidate; break
            end
        end
    end
    local single = not self.settings.multiple and self.zone ~= "arena"
    if not icon and not init and single then
        icon = ready or lastDuplicate
        -- In single-icon mode the original UI shows one spell across enemies.
        -- Do not replace a longer known cooldown with a shorter one on restoration.
        if restoring and icon and icon.cooldown.finish and model and icon.cooldown.finish>=model.finish then return end
    end
    -- Validate the inherited spec and duration before consuming a slot or changing a live timer.
    specID = specID or (icon and icon.active and IconIsSource(icon.sourceGUID, sourceGUID) and icon.specID) or nil
    if not allowed(specID) then return end
    local duration = sharedDuration or (model and model.duration) or (test and math.random(5, 30)) or OmniBar:GetDuration(originalSpellID, specID)
    if not duration then return end
    if init and icon then return icon end
    local now = GetTime()
    if sharedDuration and icon and icon.cooldown.finish and icon.cooldown.finish >= now + duration then return icon end
    -- A late specialization snapshot can change recharge length. Apply it before
    -- checking expiry; never turn an already recovered charge into a second spend.
    if not model and not init and not sharedDuration and icon and icon.cooldown.finish and icon.charges and
        IconIsSource(icon.sourceGUID, sourceGUID) and icon.specID ~= specID and specID and
        OmniBar:GetMaxCharges(originalSpellID, specID) and duration ~= icon.duration then
        local start = icon.cooldown.finish - icon.duration
        icon.duration, icon.specID = duration, specID
        icon.maxCharges = OmniBar:GetMaxCharges(originalSpellID, specID)
        icon.charges = math.min(icon.charges, icon.maxCharges)
        icon.cooldown.finish = start + duration
        if icon.cooldown.finish > now then OmniBar_StartCooldown(self, icon, start) end
    end
    if not model and icon and icon.active and icon.cooldown.finish and icon.cooldown.finish <= now then
        local preview = self.testing
        OmniBar_CooldownFinish(icon.cooldown)
        if preview ~= self.testing then return end
        if not icon.active then icon = nil; duplicate = nil end
    end
    if not icon then
        if single and duplicate then return end
        -- Never discard a running cooldown to make room for a ready placeholder.
        -- Real casts may replace an unused icon when the bar is at its configured limit.
        if #self.active >= self.settings.maxIcons then
            if init or test then return end
            for i = #self.active, 1, -1 do
                local candidate = self.active[i]
                if not candidate.cooldown.finish then
                    ClearCooldown(candidate); HideIcon(self, candidate); break
                end
            end
            if #self.active >= self.settings.maxIcons then return end
        end
        for _, candidate in ipairs(self.icons) do
            if not candidate.active then icon = candidate; break end
        end
        icon = icon or OmniBar_CreateIcon(self)
        if not icon then return end
    end
    if model and icon.active and IconIsSource(icon.sourceGUID,sourceGUID) then
        icon.sourceGUID=sourceGUID; icon.sourceName=sourceName or icon.sourceName
        icon.Name:SetText(self.settings.names and (icon.sourceName or "") or "")
        if not restoring then PlayGlow(self,icon) end
        return icon -- model is applied by SyncEnemyCooldown
    end
    if not model and spellID == 86949 and icon.cooldown.finish and IconIsSource(icon.sourceGUID, sourceGUID) then return icon end
    if not model and spellID == 208683 and icon.cooldown.finish and IconIsSource(icon.sourceGUID, sourceGUID) then
        if originalSpellID == 195901 then
            if icon.lastSpellID == 195901 then return icon end
            if icon.lastSpellID == 208683 and icon.cooldown.finish > now + 60 then return icon end
        elseif originalSpellID == 195710 and icon.lastSpellID == 195901 and now - (icon.lastEventAt or 0) < 1 then
            return icon
        end
    end
    -- A cast and its aura often arrive consecutively; do not consume two charges.
    if combatEvent and originalSpellID ~= 195901 and icon.cooldown.finish and IconIsSource(icon.sourceGUID, sourceGUID) then
        if combatEvent == "SPELL_AURA_APPLIED" or
            (icon.lastEvent == "SPELL_AURA_APPLIED" and icon.lastEventAt and now - icon.lastEventAt < 0.5) then
            if combatEvent == "SPELL_CAST_SUCCESS" then
                icon.lastEvent, icon.lastEventAt = combatEvent, now
            end
            return icon
        end
    end
    local maxCharges
    if model then if model.max>1 then maxCharges=model.max end
    else maxCharges=OmniBar:GetMaxCharges(originalSpellID, specID) end

    -- Some Legion casts produce both the original and replacement ID. Collapse only
    -- a near-simultaneous pair of distinct IDs, not repeated real casts of one ID.
    if not init and combatEvent == "SPELL_CAST_SUCCESS" and icon.cooldown.finish and
        IconIsSource(icon.sourceGUID, sourceGUID) and icon.lastEvent == "SPELL_CAST_SUCCESS" and
        icon.lastEventAt and now >= icon.lastEventAt and now - icon.lastEventAt < 0.35 and icon.lastSpellID ~= originalSpellID and
        alternateCast[spellID] then
        if original.parent and original.duration then
            local duration = OmniBar:GetDuration(originalSpellID, specID)
            local oldStart = icon.cooldown.finish - icon.duration
            if duration then icon.duration = duration; OmniBar_StartCooldown(self, icon, oldStart) end
            icon.maxCharges = maxCharges
            icon.charges = maxCharges and (icon.charges or 1) or nil
            icon.displaySpellID = originalSpellID
            icon.Count:SetText(icon.charges)
            icon.icon:SetTexture(original.icon)
        end
        icon.specID = specID
        if sourceName then icon.sourceName=sourceName; if self.settings.names then icon.Name:SetText(sourceName) end end
        if type(sourceGUID)=="string" and not ArenaSlot(sourceGUID) then icon.sourceGUID=sourceGUID end
        icon.lastEventAt = nil -- pair consumed; a subsequent legitimate cast is not swallowed
        if original.parent or not cooldowns[icon.lastSpellID] then icon.lastSpellID=originalSpellID end
        return icon
    end
    local existing = not model and icon.cooldown.finish and icon.charges and maxCharges and IconIsSource(icon.sourceGUID, sourceGUID) and not sharedDuration
    if existing and not init then
        icon.maxCharges = maxCharges
        icon.specID = specID
        if duration ~= icon.duration then
            local start = icon.cooldown.finish - icon.duration
            icon.duration = duration
            OmniBar_StartCooldown(self, icon, start)
        end
        if type(sourceGUID) == "string" and not ArenaSlot(sourceGUID) then icon.sourceGUID = sourceGUID end
        if sourceName then icon.sourceName = sourceName; if self.settings.names then icon.Name:SetText(sourceName) end end
        icon.charges = math.min(icon.charges + 1, maxCharges)
        icon.Count:SetText(icon.charges)
        icon.lastEvent, icon.lastEventAt, icon.lastSpellID = combatEvent, now, originalSpellID
        PlayGlow(self, icon)
        return icon
    end
    -- Clear the tooltip when a reused frame is assigned to another cast.
    if GameTooltip.IsOwned and GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
    -- Clear previous timer state on reassignment (including per-cast proc dedup).
    if icon.cooldown.finish then ClearCooldown(icon) end
    icon.resetTarget,icon.resetUntil=nil,nil
    icon.testPreview = test and true or nil
    icon.specID = specID
    icon.class, icon.sourceGUID, icon.spellID = spell.class, sourceGUID, spellID
    icon.added = model and model.lastAt or now
    icon.lastEvent, icon.lastEventAt, icon.lastSpellID = combatEvent, now, originalSpellID
    icon.displaySpellID = original.parent and (original.duration or Rules.replacements[originalSpellID] or originalSpellID == 108194) and originalSpellID or spellID
    icon.icon:SetTexture((cooldowns[icon.displaySpellID] or spell).icon)
    icon.sourceName = sourceName
    local name = sourceName
    if not name and type(sourceGUID) == "string" and sourceGUID:match("^Player%-") then
        name = select(6, GetPlayerInfoByGUID(sourceGUID))
    end
    icon.sourceName = icon.sourceName or name
    icon.Name:SetText(self.settings.names and (test and "Name" or name or "") or "")
    icon.sharedLockout=sharedDuration and true or nil
    icon.duration = duration
    icon.maxCharges = maxCharges
    icon.charges = not init and maxCharges and 1 or nil
    icon.Count:SetText(icon.charges)
    ApplyMasque(icon, spell)
    OmniBar_ConfigureIcon(self,icon)
    if not icon.active then
        icon.active = true
        self.active[#self.active + 1] = icon
        icon:Show()
    end
    if not init then
        if not model then OmniBar_StartCooldown(self, icon, now) end
        if not sharedDuration and not restoring then PlayGlow(self, icon) end
    else
        icon:SetAlpha(self.settings.unusedAlpha)
    end
    if not self.refreshingIcons and not self.expiryBatch then OmniBar_Position(self); OmniBar_UpdateBorders(self) end
    return icon
end

RestoreEnemyCooldowns = function(bar)
    if bar.disabled or bar.testing then return end
    local now=GetTime()
    local candidates, shown, single = {}, {}, not bar.settings.multiple and bar.zone~="arena"
    for _,icon in ipairs(bar.active) do
        if icon.cooldown.finish then shown[(single and "*" or tostring(icon.sourceGUID))..":"..icon.spellID]=true end
    end
    for guid,state in pairs(bar.enemyState or {}) do
        for id,c in pairs(state.spells) do
            Engine:Advance(c,now)
            if c.finish and OmniBar_IsSpellEnabled(bar,id) then
                local key=(single and "*" or guid)..":"..id
                if not shown[key] then candidates[#candidates+1]={state=state,record=c,key=key} end
            end
        end
    end
    if #candidates==0 then return end
    table.sort(candidates,function(a,b) return a.record.finish>b.record.finish end)
    -- Restore several timers without sorting and reanchoring the whole bar
    -- for each individual frame. Preserve the caller's existing batch.
    local wasBatch,changed=bar.expiryBatch,false
    bar.expiryBatch=true
    for _,item in ipairs(candidates) do
        if not shown[item.key] then
            local c,state=item.record,item.state
            local icon=OmniBar_AddIcon(bar,c.id,state.guid,state.name,nil,nil,state.spec,nil,nil,c,true)
            if icon then
                SyncEnemyCooldown(bar,state,c,icon); shown[item.key]=true; changed=true
            end
        end
    end
    bar.expiryBatch=wasBatch
    if changed and not wasBatch and not bar.refreshingIcons then
        OmniBar_Position(bar); OmniBar_UpdateBorders(bar)
    end
end

function OmniBar_ReconcileSpells(bar)
    if bar.testing then StopTest(bar) end
    local now=GetTime()
    for _,state in pairs(bar.enemyState or {}) do
        for _,c in pairs(state.spells) do Engine:Refresh(state,c,now) end
        for key,id in pairs(state.replacements) do if not cooldowns[id] or (cooldowns[id].parent or id)~=key then state.replacements[key]=nil end end
    end
    for _,icon in ipairs(Snapshot(bar.active)) do
        local id=icon.lastSpellID or icon.displaySpellID or icon.spellID
        local record=cooldowns[id]
        local canonical=record and (record.parent or id)
        if not canonical or canonical~=icon.spellID or not OmniBar_IsSpellEnabled(bar,canonical) or
            (OmniBarDBPlus2027.cooldowns[canonical] and not SpellBelongsToSpec(canonical,icon.specID)) or
            (OmniBarDBPlus2027.cooldowns[id] and not SpellBelongsToSpec(id,icon.specID)) then
            ClearCooldown(icon); HideIcon(bar,icon)
        else
            icon.class = cooldowns[canonical].class
            local state=bar.enemyState and bar.enemyState[icon.sourceGUID]
            local model=state and state.spells[canonical]
            if model then SyncEnemyCooldown(bar,state,model,icon) else
            local duration=OmniBar:GetDuration(id,icon.specID)
            local charges=OmniBar:GetMaxCharges(id,icon.specID)
            if icon.cooldown.finish and not icon.sharedLockout and duration and icon.duration and duration~=icon.duration then
                local start=icon.cooldown.finish-icon.duration
                icon.duration=duration
                OmniBar_StartCooldown(bar,icon,start)
            end
            if not icon.sharedLockout and charges~=icon.maxCharges then
                icon.maxCharges=charges
                icon.charges=icon.cooldown.finish and charges and math.min(icon.charges or 1,charges) or nil
                icon.Count:SetText(icon.charges)
            end
            if icon.cooldown.finish and icon.cooldown.finish<=now then OmniBar_CooldownFinish(icon.cooldown) end
            end
        end
    end
    RestoreEnemyCooldowns(bar)
end

function OmniBar_ConfigureIcon(self, icon)
    if icon.active then
        local name=icon.sourceName
        if self.settings.names and not name and type(icon.sourceGUID)=="string" and icon.sourceGUID:match("^Player%-") then name=select(6,GetPlayerInfoByGUID(icon.sourceGUID)) end
        icon.Name:SetText(self.settings.names and (icon.testPreview and "Name" or name or "") or "")
    end
    if not self.settings.glow then StopGlow(icon) end
    if icon.active and not icon.cooldown.finish then icon:SetAlpha(self.settings.unusedAlpha) end
    if icon.cooldown.SetHideCountdownNumbers then icon.cooldown:SetHideCountdownNumbers(not self.settings.cooldownCount) end
    icon.cooldown.noCooldownCount = not self.settings.cooldownCount
    icon.cooldown:SetSwipeColor(0, 0, 0, self.settings.swipeAlpha)
    if HasMasqueSkin(icon) then return end
    if self.settings.border then
        icon.icon:SetTexCoord(0, 1, 0, 1)
    else
        icon.icon:SetTexCoord(0.07, 0.9, 0.07, 0.9)
    end
end

function OmniBar_UpdateIcons(self)
    local groups = {}
    for _, icon in ipairs(self.icons) do
        OmniBar_ConfigureIcon(self, icon)
        if icon.MasqueGroup then groups[icon.MasqueGroup] = true end
    end
    for group in pairs(groups) do group:ReSkin() end
end

-- Preview is a separate active list. Real icons remain reserved in the pool;
-- their original absolute expiry and source identity are never overwritten.
StopTest = function(self)
    if not self.testing then return end
    self.refreshingIcons = true
    for i = #self.active, 1, -1 do
        local icon = self.active[i]
        ClearCooldown(icon); HideIcon(self, icon)
    end
    self.active = self.testLive or {}
    self.disabled = self.testDisabled
    self.testLive, self.testDisabled, self.testing = nil, nil, nil
    self.refreshingIcons = nil
    local now = GetTime()
    local snapshot = Snapshot(self.active)
    local wasBatch = self.expiryBatch
    self.expiryBatch = true
    for i = #snapshot, 1, -1 do
        local icon = snapshot[i]
        if icon.cooldown.finish and icon.cooldown.finish <= now then OmniBar_CooldownFinish(icon.cooldown) end
        if icon.active then icon:Show() end
    end
    self.expiryBatch = wasBatch
    if not wasBatch then OmniBar_Position(self); OmniBar_UpdateBorders(self) end
end

function OmniBar_Test(self, enable)
    if enable == nil then enable = not self.testing end
    if not enable then StopTest(self); return end
    if self.testing or not self.settings then return end
    self.testLive, self.testDisabled = self.active, self.disabled
    self.testing, self.disabled = true, false
    self.active = {}
    self.refreshingIcons = true
    for _, icon in ipairs(self.testLive) do
        if GameTooltip.IsOwned and GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
        StopGlow(icon)
        icon:Hide()
    end
    for _, id in ipairs(EnabledSpellIDs(self)) do
        if #self.active >= self.settings.maxIcons then break end
        OmniBar_AddIcon(self, id, nil, nil, nil, true)
    end
    self.refreshingIcons = nil
    if #self.active == 0 then StopTest(self); return end
    OmniBar_Position(self); OmniBar_UpdateBorders(self)
end

local function CompareByClass(a, b)
    local x, y = order[a.class] or 99, order[b.class] or 99
    if x ~= y then return x < y end
    local ga, gb = tostring(a.sourceGUID or ""), tostring(b.sourceGUID or "")
    if ga ~= gb then return ga < gb end
    if a.spellID ~= b.spellID then return a.spellID < b.spellID end
    return a.poolIndex < b.poolIndex
end

local function CompareByTime(a, b)
    if a.added ~= b.added then return a.added < b.added end
    if a.spellID ~= b.spellID then return a.spellID < b.spellID end
    return a.poolIndex < b.poolIndex
end

function OmniBar_Position(self)
    if not self or not self.settings then return end
    if self.settings.locked and self.omniMoving then self:StopMovingOrSizing(); self.omniMoving=nil; OmniBar_SavePosition(self) end
    local numActive = #self.active
    if numActive == 0 then
        -- Show the anchor if needed
        OmniBar_ShowAnchor(self)
        return
    end

    table.sort(self.active, self.settings.showUnused and CompareByClass or CompareByTime)

    local count, rows = 0, 1
    local grow = self.settings.growUpward and 1 or -1
    local padding = self.settings.padding and self.settings.padding or 0
    local columns = self.settings.columns and self.settings.columns > 0 and self.settings.columns < numActive and
        self.settings.columns or numActive
    for i = 1, numActive do
        if self.settings.locked then
            self.active[i]:EnableMouse(false)
        else
            self.active[i]:EnableMouse(true)
        end
        self.active[i]:ClearAllPoints()
        if i > 1 then
            count = count + 1
            if count >= columns then
                if self.settings.align == "CENTER" then
                    self.active[i]:SetPoint("CENTER", self.anchor, "CENTER", (-BASE_ICON_SIZE-padding)*(math.min(columns,numActive-i+1)-1)/2, (BASE_ICON_SIZE+padding)*rows*grow)
                else
                    self.active[i]:SetPoint(self.settings.align, self.anchor, self.settings.align, 0, (BASE_ICON_SIZE+padding)*rows*grow)
                end
                
                count = 0
                rows = rows + 1
            else
                if self.settings.align == "RIGHT" then
                    self.active[i]:SetPoint("TOPRIGHT", self.active[i-1], "TOPLEFT", -1 * padding, 0)
                else
                    self.active[i]:SetPoint("TOPLEFT", self.active[i-1], "TOPRIGHT", padding, 0)
                end
            end
            
        else
            if self.settings.align == "CENTER" then
                self.active[i]:SetPoint("CENTER", self.anchor, "CENTER", (-BASE_ICON_SIZE-padding)*(columns-1)/2, 0)
            else
                self.active[i]:SetPoint(self.settings.align, self.anchor, self.settings.align, 0, 0)
            end
        end
    end
    OmniBar_ShowAnchor(self)
end

function OmniBar:Test()
    local enable = true
    for _, bar in ipairs(self.bars) do if bar.testing then enable = false; break end end
    for _, bar in ipairs(self.bars) do OmniBar_Test(bar, enable) end
end
