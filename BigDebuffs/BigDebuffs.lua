
-- BigDebuffs by Jordon
local _, namespace = ...
local RoundSwipe = namespace.RoundSwipe
local UwowCompatLibStub = namespace.LibStub

BigDebuffs = UwowCompatLibStub("AceAddon-3.0"):NewAddon("BigDebuffs", "AceEvent-3.0", "AceHook-3.0")

-- Defaults
local defaults = {
	profile = {
		raidFrames = {
			iconHighlight = false,
			cooldownFont = "FRIZQT", cooldownFontSize = 10, cooldownFontEffect = "OUTLINE",
			showAllClassBuffs = false, inRaid = {hide = false, size = 5}, debuffs_offensive = 35,
			maxDebuffs = 1,
			anchor = "INNER",
			enabled = true,
			cooldownCount = true,
			hideBliz = true,
			redirectBliz = false,
			increaseBuffs = false,
			cc = 50,
			dispellable = {
				cc = 60,
				roots = 50,
			},
			interrupts = 55,
			roots = 40,
			warning = 40,
			default = 30,
			special = 30,
			pve = 50,
			warningList = {
				[212183] = true, -- Smoke Bomb
				[81261] = true, -- Solar Beam
				[233490] = true, -- Unstable Affliction
				[233496] = true,
				[233497] = true,
				[233498] = true,
				[233499] = true,
				[34914] = true, -- Vampiric Touch
			},
		},
		unitFrames = {
			cooldownFont = "FRIZQT", cooldownFontSize = 16, cooldownFontEffect = "OUTLINE",
			debuffs_offensive = true, buffs_speed_boost = true,
			enabled = true,
			cooldownCount = true,
			tooltips = true,
			player = {
				enabled = true,
				anchor = "auto", anchorPoint = "auto", relativePoint = "auto", x = 0, y = 0, matchFrameHeight = true,
				size = 50,
			},
			focus = {
				enabled = true,
				anchor = "auto", anchorPoint = "auto", relativePoint = "auto", x = 0, y = 0, matchFrameHeight = true,
				size = 50,
			},
			target = {
				enabled = true,
				anchor = "auto", anchorPoint = "auto", relativePoint = "auto", x = 0, y = 0, matchFrameHeight = true,
				size = 50,
			},
			pet = {
				enabled = true,
				anchor = "auto", anchorPoint = "auto", relativePoint = "auto", x = 0, y = 0, matchFrameHeight = true,
				size = 50,
			},
			party = {
				enabled = true,
				anchor = "auto", anchorPoint = "auto", relativePoint = "auto", x = 0, y = 0, matchFrameHeight = true,
				size = 50,
			},
			arena = {
				enabled = true,
				anchor = "auto", anchorPoint = "auto", relativePoint = "auto", x = 0, y = 0, matchFrameHeight = true,
				size = 50,
			},
			cc = true,
			interrupts = true,
			immunities = true,
			immunities_spells = true,
			buffs_defensive = true,
			buffs_offensive = true,
			buffs_other = true,
			roots = true,
		},
		nameplates = {
			dualLayout = false, iconHighlight = false,
			enabled = true, enemy = true, friendly = false, npc = true, tooltips = true,
			cooldownCount = true, cooldownFont = "FRIZQT", cooldownFontSize = 16, cooldownFontEffect = "OUTLINE",
			enemyAnchor = {anchor = "RIGHT", size = 40, x = 0, y = 0},
			friendlyAnchor = {friendlyAnchorEnabled = false, anchor = "RIGHT", size = 40, x = 0, y = 0},
			cc = true, interrupts = true, immunities = true, immunities_spells = true, buffs_defensive = true,
			buffs_offensive = true, buffs_other = true, roots = true, debuffs_offensive = true, buffs_speed_boost = true,
		},
		priority = {
			debuffs_offensive = 35, buffs_speed_boost = 10,
			immunities = 80,
			immunities_spells = 70,
			cc = 60,
			interrupts = 55,
			buffs_defensive = 50,
			buffs_offensive = 40,
			buffs_other = 30,
			roots = 20,
			special = 19,
		},
		spells = {},
	}
}

local _, data = ...
BigDebuffs.Spells = data.Spells
BigDebuffs.WarningDebuffs = data.WarningDebuffs
BigDebuffs.PriorityDebuffs = data.PriorityDebuffs

local specDispel = {
    [62] = {Curse = true}, [63] = {Curse = true}, [64] = {Curse = true},
	[65] = { -- Holy Paladin
		Magic = true,
		Poison = true,
		Disease = true,
	},
	[66] = { -- Protection Paladin
		Poison = true,
		Disease = true,
	},
	[70] = { -- Retribution Paladin
		Poison = true,
		Disease = true,
	},
	[102] = { -- Balance Druid
		Curse = true,
		Poison = true,
	},
	[103] = { -- Feral Druid
		Curse = true,
		Poison = true,
	},
	[104] = { -- Guardian Druid
		Curse = true,
		Poison = true,
	},
	[105] = { -- Restoration Druid
		Magic = true,
		Curse = true,
		Poison = true,
	},
	[256] = { -- Discipline Priest
		Magic = true,
		Disease = true,
	},
	[257] = { -- Holy Priest
		Magic = true,
		Disease = true,
	},
	[258] = { -- Shadow Priest (Purify Disease, not healer Purify)
		Disease = true,
	},
	[262] = { -- Elemental Shaman
		Curse = true,
	},
	[263] = { -- Enhancement Shaman
		Curse = true,
	},
	[264] = { -- Restoration Shaman
		Magic = true,
		Curse = true,
	},
	[268] = { -- Brewmaster Monk
		Poison = true,
		Disease = true,
	},
	[269] = { -- Windwalker Monk
		Poison = true,
		Disease = true,
	},
	[270] = { -- Mistweaver Monk
		Magic = true,
		Poison = true,
		Disease = true,
	},
	[577] = {
		Magic = function()
			return (IsPlayerSpell and IsPlayerSpell(205604)) or
				(IsSpellKnown and IsSpellKnown(205604)) or false
		end, -- Reverse Magic (only if the Honor Talent is learned)
	},
	[581] = {
		Magic = function()
			return (IsPlayerSpell and IsPlayerSpell(205604)) or
				(IsSpellKnown and IsSpellKnown(205604)) or false
		end, -- Reverse Magic (only if the Honor Talent is learned)
	},
}

-- Store interrupt spellId and start time
BigDebuffs.units = {}

local units = {
	"player",
	"pet",
	"target",
	"focus",
	"party1",
	"party2",
	"party3",
	"party4",
	"arena1",
	"arena2",
	"arena3",
	"arena4",
	"arena5",
}

local unitsWithRaid = {
	"player",
	"pet",
	"target",
	"focus",
	"party1",
	"party2",
	"party3",
	"party4",
	"arena1",
	"arena2",
	"arena3",
	"arena4",
	"arena5",
}

for i = 1, 40 do
	table.insert(unitsWithRaid, "raid" .. i)
end

local RawUnitDebuff, RawUnitBuff = UnitDebuff, UnitBuff
local unpack = unpack or table.unpack
local auraCache, auraDepth = {}, 0
local function BeginAuraBatch()
    if auraDepth == 0 then wipe(auraCache) end
    auraDepth = auraDepth + 1
end
local function EndAuraBatch()
    auraDepth = auraDepth - 1
    if auraDepth == 0 then wipe(auraCache) end
end
-- Always unwind the cache scope, even when a third-party frame or API fails.
local function WithAuraBatch(callback, ...)
    BeginAuraBatch()
    local ok, err = pcall(callback, ...)
    EndAuraBatch()
    if not ok then error(err, 0) end
end
local function CachedAura(reader, side, unit, index, filter, guid)
    if auraDepth == 0 or filter ~= nil then return reader(unit, index, filter) end
    guid = guid or UnitGUID(unit)
    if not guid then return reader(unit, index, filter) end
    local entry = auraCache[guid]
    if not entry then entry = {}; auraCache[guid] = entry end
    local list = entry[side]
    if not list then list = {}; entry[side] = list end
    if list.last and index >= list.last then return end
    local row = list[index]
    if not row then
        row = {reader(unit, index)}
        if not row[1] then list.last = index; return end
        list[index] = row
    end
    return unpack(row, 1, 18)
end
local function UnitDebuff(unit, index, filter, guid) return CachedAura(RawUnitDebuff, 1, unit, index, filter, guid) end
local function UnitBuff(unit, index, filter, guid) return CachedAura(RawUnitBuff, 2, unit, index, filter, guid) end

local unitKeys, unitSlots = {}, {}
for i = 1, #units do unitKeys[units[i]], unitSlots[units[i]] = (units[i]:gsub("%d", "")), i end
local anchorOrder = { "sArena", "GladiusEx", "ElvUI", "NDui", "Shadowed Unit Frames", "ZPerl", "bUnitFrames", "Blizzard" }
local function SafeFrame(frame)
	return (type(frame) == "table" or type(frame) == "userdata") and not (type(frame.IsForbidden) == "function" and frame:IsForbidden())
end
local function Finite(value, fallback, low, high)
	value = (type(value) == "number" or type(value) == "string") and tonumber(value) or nil
	if not value or value ~= value or value == math.huge or value == -math.huge then value = fallback end
	if value == nil then return end
	if low then value = math.max(low, value) end
	if high then value = math.min(high, value) end
	return value
end
-- Collect hook definitions during file loading; install once at initialization.
local pendingRaidHooks = {}
local function AuraTime(value)
	return type(value) == "number" and value == value and value >= 0 and value < math.huge
end
-- Only known persistent totem auras. No fallback for pulses, stuns or slows.
local totemAura = data.TotemAuras
local totemDuration = data.TotemSummonDurations
local totemSummons, totemAuraSources = {}, {}
-- Track only five persistent area auras. The receiving unit is not the caster.
-- A confirmed aura application from the actual totem GUID can supply a timer
-- even if UnitBuff has no caster token. Never infer a summon from an owner alone.
local function ForgetTotemSource(guid)
    for target, auras in pairs(totemAuraSources) do
        for id, sources in pairs(auras) do
            sources[guid] = nil
            if not next(sources) then auras[id] = nil end
        end
        if not next(auras) then totemAuraSources[target] = nil end
    end
end
local function TotemTime(id, duration, expires, caster, unit, now)
    now = now or GetTime()
    if AuraTime(duration) and duration > 0 and AuraTime(expires) and expires > now then return duration, expires, "aura" end
    local summon = totemAura[id]
    -- Do not resurrect an explicitly expired aura or guess an unknown caster.
    if not summon or (expires ~= nil and expires ~= 0) then return duration, expires end
    local guid = caster and UnitGUID(caster)
    local direct = guid and totemSummons[guid]
    if direct and direct.spell == summon and direct.expires > now then
        return direct.duration, direct.expires, "summon estimate (totem GUID)"
    end
    local targetGUID = unit and UnitGUID(unit)
    local auras = targetGUID and totemAuraSources[targetGUID]
    local sources = auras and auras[id]
    local match
    if sources then
        for source in pairs(sources) do
            local row = totemSummons[source]
            if row and row.spell == summon and row.expires > now and (not guid or guid == source or guid == row.owner) then
                if match then return duration, expires end
                match = row
            end
        end
    end
    if match then return match.duration, match.expires, "summon estimate (aura event)" end
    -- Target-specific combat-log evidence outranks an owner-wide totem slot.
    -- If the observed sources conflict with the caster, do not attach another
    -- summon from the same spell to an aura which may belong to someone else.
    if sources then return duration, expires end
    if guid and guid == UnitGUID("player") and type(GetTotemInfo) == "function" then
        local spellName = GetSpellInfo(summon)
        local foundStart, foundDuration, matches
        matches = 0
        for slot=1,4 do
            local have, name, start, length = GetTotemInfo(slot)
            if have and spellName and name == spellName and AuraTime(start) and start <= now and AuraTime(length) and length > 0 and start+length > now then
                matches = matches+1; foundStart, foundDuration = start, length
            end
        end
        if matches == 1 then return foundDuration, foundStart+foundDuration, "own totem" end
    end
    return duration, expires
end
-- Rare totem changes only; coalesce a refresh instead of adding per-frame polling.
local function RefreshTotemTimers(self, guid)
    local token = self.bdTotemRefresh
    if token then
        if not guid then token.all = true
        elseif not token.all then token.guids[guid] = true end
        return
    end
    token = {all = not guid, guids = {}}
    if guid then token.guids[guid] = true end
    self.bdTotemRefresh = token
    local function matches(unit)
        return token.all or token.guids[UnitGUID(unit)]
    end
    local function refresh()
        if self.bdTotemRefresh ~= token then return end
        self.bdTotemRefresh = nil
        if not self.active then return end
        WithAuraBatch(function()
            for unit in pairs(self.Nameplates) do
                if matches(unit) then self:UNIT_AURA_NAMEPLATE(unit) end
            end
            for i=1,#units do
                local unit = units[i]
                if matches(unit) then self:UNIT_AURA(unit) end
            end
            for frame in pairs(self.frames) do
                if SafeFrame(frame) and frame:IsVisible() and frame.displayedUnit and frame.buffFrames and CompactUnitFrame_UpdateBuffs and matches(frame.displayedUnit) then
                    CompactUnitFrame_UpdateBuffs(frame)
                end
            end
        end)
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, refresh) else refresh() end
end
local function ObserveTotem(self, event, source, dest, spell)
    if not dest then return end
    if event == "SPELL_AURA_APPLIED" or event == "SPELL_AURA_REFRESH" or event == "SPELL_AURA_REMOVED" then
        if not source or not totemAura[spell] then return end
        local auras = totemAuraSources[dest]
        local sources = auras and auras[spell]
        if event == "SPELL_AURA_REMOVED" then
            if not sources or not sources[source] then return end
            sources[source] = nil
            if not next(sources) then auras[spell] = nil end
            if not next(auras) then totemAuraSources[dest] = nil end
        else
            local row = totemSummons[source]
            if not row or row.spell ~= totemAura[spell] or row.expires <= GetTime() then return end
            if sources and sources[source] then return end
            if not auras then auras = {}; totemAuraSources[dest] = auras end
            if not sources then sources = {}; auras[spell] = sources end
            sources[source] = true
        end
        RefreshTotemTimers(self, dest)
        return
    end
    if event == "SPELL_SUMMON" and source and totemDuration[spell] then
        local now = GetTime()
        if totemSummons[dest] then return end -- a GUID identifies one summon, never restart it
        for guid,row in pairs(totemSummons) do if row.expires <= now then totemSummons[guid]=nil; ForgetTotemSource(guid) end end
        local duration = totemDuration[spell]
        local row = {owner=source, spell=spell, duration=duration, expires=now+duration}
        totemSummons[dest]=row
        RefreshTotemTimers(self)
        if C_Timer and C_Timer.After then C_Timer.After(duration, function()
            if totemSummons[dest] ~= row then return end
            totemSummons[dest]=nil; ForgetTotemSource(dest); RefreshTotemTimers(self)
        end) end
    elseif event == "UNIT_DIED" or event == "UNIT_DESTROYED" or event == "UNIT_DISSIPATES" or event == "SPELL_INSTAKILL" then
        totemAuraSources[dest] = nil
        if totemSummons[dest] then
            totemSummons[dest]=nil; ForgetTotemSource(dest); RefreshTotemTimers(self)
        end
    end
end
function BigDebuffs:TotemUpdate()
    if self.active and self.cleuRegistered then RefreshTotemTimers(self) end
end
local function HookIfAvailable(name, callback)
	pendingRaidHooks[#pendingRaidHooks + 1] = { name, callback }
end
local function InstallRaidHooks()
	for i = 1, #pendingRaidHooks do
		local entry = pendingRaidHooks[i]
		if not entry.installed and type(_G[entry[1]]) == "function" and type(hooksecurefunc) == "function" then
			hooksecurefunc(entry[1], entry[2])
			entry.installed = true
		end
	end
end
local function TooltipSafe()
	return SafeFrame(GameTooltip)
end
local function SweepyBoopSuppresses(unit, plate)
    local peer = _G.SweepyBoop
    if not peer or type(peer.IsNameplateSuppressedForBigDebuffs) ~= "function" then return false end
    local ok, result = pcall(peer.IsNameplateSuppressedForBigDebuffs, peer, unit, plate)
    return ok and not not result or false
end

local fonts = {FRIZQT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", ARIALN = "Fonts\\ARIALN.TTF", MORPHEUS = "Fonts\\MORPHEUS.TTF", SKURRI = "Fonts\\SKURRI.TTF"}
local function ApplyCountdownFont(config, ...)
	local effect = config.cooldownFontEffect
	if effect ~= "OUTLINE" and effect ~= "THICKOUTLINE" then effect = "" end
	local font, size = fonts[config.cooldownFont] or fonts.FRIZQT, Finite(config.cooldownFontSize, 16, 6, 48)
	for i = 1, select("#", ...) do
		local region = select(i, ...)
		if region and region.GetObjectType and region:GetObjectType() == "FontString" and region.SetFont then
			region:SetFont(font, size, effect)
		end
	end
end
local function SetCountdown(cooldown, config)
	if not cooldown or not config then return end
    cooldown.bdOwnedCooldown = true
	local enabled = config.cooldownCount
    cooldown.bdCountdownEnabled, cooldown.bdCountdownFont, cooldown.bdCountdownSize, cooldown.bdCountdownEffect = enabled, config.cooldownFont, config.cooldownFontSize, config.cooldownFontEffect
	if cooldown.SetHideCountdownNumbers then cooldown:SetHideCountdownNumbers(not enabled) end
	cooldown.noCooldownCount = not enabled
	if cooldown.GetRegions then ApplyCountdownFont(config, cooldown:GetRegions()) end
end
local function CountdownChanged(cooldown, config)
    return cooldown.bdCountdownEnabled ~= config.cooldownCount or cooldown.bdCountdownFont ~= config.cooldownFont or
        cooldown.bdCountdownSize ~= config.cooldownFontSize or cooldown.bdCountdownEffect ~= config.cooldownFontEffect
end
local opposite = {TOP="BOTTOM", BOTTOM="TOP", LEFT="RIGHT", RIGHT="LEFT", CENTER="CENTER", TOPLEFT="TOPRIGHT", TOPRIGHT="TOPLEFT", BOTTOMLEFT="BOTTOMRIGHT", BOTTOMRIGHT="BOTTOMLEFT"}
local function PlaceIcon(frame, anchor, point, relative, x, y, size)
	point = opposite[point] and point or "RIGHT"
	frame:ClearAllPoints()
	frame:SetPoint(opposite[relative] and relative or opposite[point], anchor, point, tonumber(x) or 0, tonumber(y) or 0)
	frame:SetSize(size, size)
end
local function PreviewPosition(frame, unit)
	local i = (unitSlots[unit] or 1) - 1
	frame:SetPoint("CENTER", UIParent, "CENTER", (i % 5 - 2) * 85, 150 - math.floor(i / 5) * 85)
end
local highlightArt = "Interface\\AddOns\\BigDebuffs\\Art\\BigDebuffsAuraHighlight"
local function HideIconHighlight(frame)
	if frame.bdHighlightGlow then frame.bdHighlightGlow:Hide() end
	if frame.bdHighlightBorder then frame.bdHighlightBorder:Hide() end
end
local function SetIconHighlight(frame, enabled, id, isBuff)
	if not enabled then HideIconHighlight(frame) return end
	if not SafeFrame(frame) or not frame.CreateTexture then return end
	if not frame.bdHighlightGlow then
		-- Only BigDebuffs-owned, non-secure icons are passed to this helper.
		local glow = frame:CreateTexture(nil, "OVERLAY", nil, 1)
		glow:SetTexture(highlightArt .. "Glow")
		glow:SetBlendMode("ADD")
		frame.bdHighlightGlow = glow
		local border = frame:CreateTexture(nil, "OVERLAY", nil, 2)
		border:SetTexture(highlightArt .. "Border")
		border:SetBlendMode("ADD")
		frame.bdHighlightBorder = border
	end
	local padding = math.max(2, math.min(14, (frame:GetWidth() or 32) * 7 / 32))
	if frame.bdHighlightPadding ~= padding then
		frame.bdHighlightPadding = padding
		local glow, border = frame.bdHighlightGlow, frame.bdHighlightBorder
		glow:ClearAllPoints()
		glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -padding, padding)
		glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", padding, -padding)
		border:ClearAllPoints()
		border:SetPoint("TOPLEFT", frame, "TOPLEFT", -padding, padding)
		border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", padding, -padding)
	end
	local _, spell = BigDebuffs:ResolveSpell(id)
	local kind = spell and spell.type
	local r, g, b = 1, 0.48, 0
	if isBuff then
		if kind == "buffs_defensive" or kind == "immunities" or kind == "immunities_spells" then
			r, g, b = 0.2, 0.65, 1
		else
			r, g, b = 0, 1, 0
		end
	end
	if frame.bdHighlightR ~= r or frame.bdHighlightG ~= g or frame.bdHighlightB ~= b then
		frame.bdHighlightR, frame.bdHighlightG, frame.bdHighlightB = r, g, b
		frame.bdHighlightGlow:SetVertexColor(r, g, b, 0.9)
		frame.bdHighlightBorder:SetVertexColor(r, g, b, 1)
	end
	frame.bdHighlightGlow:Show()
	-- Do not put a square border over a Blizzard circular party portrait.
	if frame.blizzard then frame.bdHighlightBorder:Hide() else frame.bdHighlightBorder:Show() end
end
-- sArena owns the underlying cooldown state and its OnCooldownDone handler.
-- Only suppress its visual layer while BigDebuffs replaces the same ClassIcon.
-- Never Hide, Clear, SetCooldown, or change countdown options on a foreign timer.
local function RestoreArenaPortraitCooldown(frame)
    local cooldown, alpha = frame.bdSuppressedArenaCooldown, frame.bdArenaCooldownAlpha
    frame.bdSuppressedArenaCooldown, frame.bdArenaCooldownAlpha = nil, nil
    if SafeFrame(cooldown) and type(cooldown.GetAlpha) == "function" and type(cooldown.SetAlpha) == "function" and alpha ~= nil then
        if cooldown:GetAlpha() == 0 then cooldown:SetAlpha(alpha) end
    end
end
local function SyncArenaPortraitCooldown(frame)
    local owner = frame.bdFittedPortrait and frame.bdArenaPortrait and frame.parent
    local cooldown = SafeFrame(owner) and frame.anchor == owner.ClassIcon and owner.ClassIconCooldown
    if cooldown and frame.currentGUID and owner.opponentGUID and frame.currentGUID ~= owner.opponentGUID then
        RestoreArenaPortraitCooldown(frame)
        return
    end
    if not frame.current or not frame:IsVisible() or not SafeFrame(cooldown) or
        type(cooldown.GetAlpha) ~= "function" or type(cooldown.SetAlpha) ~= "function" then
        RestoreArenaPortraitCooldown(frame)
        return
    end
    if frame.bdSuppressedArenaCooldown ~= cooldown then
        RestoreArenaPortraitCooldown(frame)
        frame.bdSuppressedArenaCooldown, frame.bdArenaCooldownAlpha = cooldown, cooldown:GetAlpha()
    end
    local alpha = cooldown:GetAlpha()
    if alpha ~= 0 then
        -- sArena or its layout may update the desired opacity while suppressed.
        -- Restore the latest observed value, not the old layout's opacity.
        frame.bdArenaCooldownAlpha = alpha
        cooldown:SetAlpha(0)
    end
end
local tooltipFrames = setmetatable({}, {__mode = "k"})
local function RemoveTooltipPolling(frame)
    if frame then tooltipFrames[frame] = nil end
    local driver = BigDebuffs.tooltipDriver
    if driver and not next(tooltipFrames) then
        driver.elapsed = 0
        if driver:IsShown() then driver:Hide() end
    end
end
local function HideUnitFrame(frame)
    RemoveTooltipPolling(frame)
	if not SafeFrame(frame) then return end
    RestoreArenaPortraitCooldown(frame)
    if RoundSwipe then RoundSwipe.Stop(frame) end
    if frame.bdPortraitArt then frame.bdPortraitArt:Hide() end
	HideIconHighlight(frame)
	if frame.bdMoving then frame.bdMoving = nil if frame.StopMovingOrSizing then frame:StopMovingOrSizing() end end
	if TooltipSafe() and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
	frame:Hide()
	frame:SetScript("OnUpdate", nil)
	frame.current, frame.tooltipHover, frame.auraID, frame.currentGUID = nil, nil, nil, nil
	frame.interrupt, frame.buff, frame.bdTestAura = nil, nil, nil
	frame.cdExpires, frame.cdDuration, frame.tooltipElapsed = nil, nil, nil
    frame:SetID(0)
	frame.cooldown:Hide()
end

local function FrameUnit(frame)
    if not SafeFrame(frame) then return end
    local token = frame.unit or frame.displayedUnit
    if frame.GetAttribute then token = frame:GetAttribute("unit") or token end
    return type(token) == "string" and token or nil
end
local function AnchorMatches(anchor, parent, unit)
    local token = FrameUnit(parent) or FrameUnit(anchor) or (anchor.GetParent and FrameUnit(anchor:GetParent()))
    if not token or token == unit then return true end
    -- Arena preparation may expose two different unit tokens without GUIDs.
    -- Two absent GUIDs are not evidence that these tokens identify one unit.
    local guid = UnitGUID(unit)
    return guid ~= nil and UnitGUID(token) == guid
end
local function MatchGroupedFrame(prefix, unit)
	local guid = UnitGUID(unit)
	if not guid then return end
	for i = 1, 5 do
		local f = _G[prefix .. i]
		local token = FrameUnit(f)
        if SafeFrame(f) and f:IsVisible() and token and UnitGUID(token) == guid then return f end
	end
end
local GetAnchor = {
    sArena = function(anchor)
        local owner = _G[anchor]
        if not SafeFrame(owner) then return end
        local portrait = owner.ClassIcon
        if SafeFrame(portrait) and (not portrait.IsShown or portrait:IsShown()) then
            return portrait, owner
        end
        return owner, owner, true
    end,
	ElvUIFrames = function(anchor, unit)
		if unit:match("^party") then return MatchGroupedFrame("ElvUF_PartyGroup1UnitButton", unit) end
		if unit:match("^arena") then return MatchGroupedFrame("ElvUF_Arena", unit) end
		return _G[anchor]
	end,
	NDuiFrames = function(anchor, unit)
		if not NDui then return end
		if unit:match("^party") then return MatchGroupedFrame("oUF_PartyGroup1UnitButton", unit) end
		if unit:match("^arena") then return MatchGroupedFrame("oUF_Arena", unit) end
		return _G[anchor]
	end,
	ShadowedUnitFrames = function(anchor, unit)
		local frame
        if unit:match("^party") then frame = MatchGroupedFrame("SUFHeaderpartyUnitButton", unit) else frame = _G[anchor] end
		if not SafeFrame(frame) then return end
		if SafeFrame(frame.portrait) and frame.portrait:IsVisible() then
			return frame.portrait, frame
		else
			return frame, frame, true
		end
	end,
	ZPerl = function(anchor)
		local frame = _G[anchor]
		if not SafeFrame(frame) then return end
		if frame:IsShown() then
			return frame, frame
		else
			frame = frame:GetParent()
			return frame, frame, true
		end
	end,
}

local anchors = {
	["sArena"] = {func = GetAnchor.sArena, alignLeft = true, units = {
		arena1 = "sArenaEnemyFrame1", arena2 = "sArenaEnemyFrame2", arena3 = "sArenaEnemyFrame3", arena4 = "sArenaEnemyFrame4", arena5 = "sArenaEnemyFrame5"}},
	["GladiusEx"] = {noPortrait = true, alignLeft = true, units = {
		arena1 = "GladiusExButtonFramearena1", arena2 = "GladiusExButtonFramearena2", arena3 = "GladiusExButtonFramearena3", arena4 = "GladiusExButtonFramearena4", arena5 = "GladiusExButtonFramearena5",
		party1 = "GladiusExButtonFrameparty1", party2 = "GladiusExButtonFrameparty2", party3 = "GladiusExButtonFrameparty3", party4 = "GladiusExButtonFrameparty4"}},
	["NDui"] = {func = GetAnchor.NDuiFrames, noPortrait = true, units = {
		player="oUF_Player", pet="oUF_Pet", target="oUF_Target", focus="oUF_Focus", party1="oUF_PartyGroup1UnitButton1", party2="oUF_PartyGroup1UnitButton2", party3="oUF_PartyGroup1UnitButton3", party4="oUF_PartyGroup1UnitButton4", arena1="oUF_Arena1", arena2="oUF_Arena2", arena3="oUF_Arena3", arena4="oUF_Arena4", arena5="oUF_Arena5"}},
	["ElvUI"] = {
		func = GetAnchor.ElvUIFrames,
		noPortrait = true,
		units = {
			player = "ElvUF_Player",
			pet = "ElvUF_Pet",
			target = "ElvUF_Target",
			focus = "ElvUF_Focus",
			party1 = "ElvUF_PartyGroup1UnitButton1",
			party2 = "ElvUF_PartyGroup1UnitButton2",
			party3 = "ElvUF_PartyGroup1UnitButton3",
			party4 = "ElvUF_PartyGroup1UnitButton4",
			arena1="ElvUF_Arena1", arena2="ElvUF_Arena2", arena3="ElvUF_Arena3", arena4="ElvUF_Arena4", arena5="ElvUF_Arena5",
		},
	},
	["bUnitFrames"] = {
		noPortrait = true,
		alignLeft = true,
		units = {
			player = "bplayerUnitFrame",
			pet = "bpetUnitFrame",
			target = "btargetUnitFrame",
			focus = "bfocusUnitFrame",
			arena1 = "barena1UnitFrame",
			arena2 = "barena2UnitFrame",
			arena3 = "barena3UnitFrame",
			arena4 = "barena4UnitFrame",
		},
	},
	["Shadowed Unit Frames"] = {
		func = GetAnchor.ShadowedUnitFrames,
		units = {
			player = "SUFUnitplayer",
			pet = "SUFUnitpet",
			target = "SUFUnittarget",
			focus = "SUFUnitfocus",
			party1 = "SUFHeaderpartyUnitButton1",
			party2 = "SUFHeaderpartyUnitButton2",
			party3 = "SUFHeaderpartyUnitButton3",
			party4 = "SUFHeaderpartyUnitButton4",
		},
	},
	["ZPerl"] = {
		func = GetAnchor.ZPerl,
		units = {
			player = "XPerl_PlayerportraitFrame",
			pet = "XPerl_Player_PetportraitFrame",
			target = "XPerl_TargetportraitFrame",
			focus = "XPerl_FocusportraitFrame",
			party1 = "XPerl_party1portraitFrame",
			party2 = "XPerl_party2portraitFrame",
			party3 = "XPerl_party3portraitFrame",
			party4 = "XPerl_party4portraitFrame",
		},
	},
	["Blizzard"] = {
		units = {
			player = "PlayerPortrait",
			pet = "PetPortrait",
			target = "TargetFramePortrait",
			focus = "FocusFramePortrait",
			party1 = "PartyMemberFrame1Portrait",
			party2 = "PartyMemberFrame2Portrait",
			party3 = "PartyMemberFrame3Portrait",
			party4 = "PartyMemberFrame4Portrait",
			arena1 = "ArenaEnemyFrame1ClassPortrait",
			arena2 = "ArenaEnemyFrame2ClassPortrait",
			arena3 = "ArenaEnemyFrame3ClassPortrait",
			arena4 = "ArenaEnemyFrame4ClassPortrait",
			arena5 = "ArenaEnemyFrame5ClassPortrait",
		},
	},
}

-- Apply legacy-data migration on profile swaps as well as initial load.
local function RepairDefaults(target, template)
	for key, default in pairs(template) do
		local value = target[key]
		if type(default) == "table" then
			if type(value) ~= "table" then value = {} target[key] = value end
			RepairDefaults(value, default)
		elseif type(default) == "number" then
			if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then target[key] = Finite(value, default) end
		elseif type(value) ~= type(default) then
			target[key] = default
		end
	end
end
function BigDebuffs:NormalizeProfile()
	local profile = self.db.profile
	profile.transferred = nil
	local raid = profile.raidFrames
	if type(raid) == "table" and type(raid.dispellable) == "number" then
		raid.dispellable = {cc = raid.dispellable, roots = raid.roots}
	end
	if type(profile.unitFrames) == "table" then
		for _, key in ipairs({"player", "target", "focus", "pet", "party", "arena"}) do
			local old = profile.unitFrames[key]
			if type(old) == "boolean" then profile.unitFrames[key] = {enabled = old, anchor = "auto"} end
		end
	end
	RepairDefaults(profile, defaults.profile)
	raid = profile.raidFrames
	if raid.anchor ~= "INNER" and raid.anchor ~= "LEFT" and raid.anchor ~= "RIGHT" and raid.anchor ~= "TOP" and raid.anchor ~= "BOTTOM" then raid.anchor = "INNER" end
	raid.maxDebuffs = math.floor(Finite(raid.maxDebuffs, 1, 1, 20))
	for _, config in ipairs({raid, profile.unitFrames, profile.nameplates}) do
		config.cooldownFontSize = Finite(config.cooldownFontSize, 16, 6, 48)
		if not fonts[config.cooldownFont] then config.cooldownFont = "FRIZQT" end
		if config.cooldownFontEffect ~= "OUTLINE" and config.cooldownFontEffect ~= "THICKOUTLINE" and config.cooldownFontEffect ~= "NONE" and config.cooldownFontEffect ~= "" then config.cooldownFontEffect = "OUTLINE" end
	end
	for id, enabled in pairs(raid.warningList) do
		if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 or type(enabled) ~= "boolean" then raid.warningList[id] = nil end
	end
	raid.inRaid.size = Finite(raid.inRaid.size, 5, 1, 40)
	for _, key in ipairs({"cc", "roots", "interrupts", "warning", "default", "special", "pve", "debuffs_offensive"}) do raid[key] = Finite(raid[key], defaults.profile.raidFrames[key], 0, 100) end
	for key, default in pairs(defaults.profile.raidFrames.dispellable) do raid.dispellable[key] = Finite(raid.dispellable[key], default, 0, 100) end
	for key, default in pairs(defaults.profile.priority) do profile.priority[key] = Finite(profile.priority[key], default, 1, 100) end
	for _, key in ipairs({"player", "target", "focus", "pet", "party", "arena"}) do
		local cfg = profile.unitFrames[key]
		if cfg.anchor ~= "manual" then cfg.anchor = "auto" end
		if cfg.anchorPoint ~= "auto" and not opposite[cfg.anchorPoint] then cfg.anchorPoint = "auto" end
		if cfg.relativePoint ~= "auto" and not opposite[cfg.relativePoint] then cfg.relativePoint = "auto" end
		cfg.size = Finite(cfg.size, 50, 8, 512)
		cfg.x, cfg.y = Finite(cfg.x, 0, -150, 150), Finite(cfg.y, 0, -150, 150)
	end
	for _, key in ipairs({"enemyAnchor", "friendlyAnchor"}) do
		local cfg = profile.nameplates[key]
		if not opposite[cfg.anchor] then cfg.anchor = "RIGHT" end
		cfg.size = Finite(cfg.size, 40, 8, 128)
		cfg.x, cfg.y = Finite(cfg.x, 0, -150, 150), Finite(cfg.y, 0, -150, 150)
	end
	for _, unit in ipairs(units) do
		local cfg = profile.unitFrames[unit]
		if cfg ~= nil then
			if type(cfg) ~= "table" then profile.unitFrames[unit] = nil
			elseif cfg.position ~= nil then
				local pos = cfg.position
				if type(pos) ~= "table" or not opposite[pos[1]] or not Finite(pos[4], nil) or not Finite(pos[5], nil) then
					cfg.position = nil
				else
					pos[2] = "UIParent"
					if not opposite[pos[3]] then pos[3] = pos[1] end
					pos[4], pos[5] = Finite(pos[4], 0), Finite(pos[5], 0)
				end
			end
		end
	end
	for id, cfg in pairs(profile.spells) do
		if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 or type(cfg) ~= "table" then profile.spells[id] = nil
		else
			if cfg.priority ~= nil then cfg.priority = Finite(cfg.priority, nil, 1, 100) end
			if cfg.size ~= nil then cfg.size = Finite(cfg.size, nil, 0, 100) end
			-- A stored override without the flag is a legacy profile, not a disabled override.
			if cfg.customPriority == false then cfg.priority = nil end
			if cfg.customSize == false then cfg.size = nil end
			cfg.customPriority = (cfg.priority ~= nil or cfg.customPriority == true) and true or nil
			cfg.customSize = (cfg.size ~= nil or cfg.customSize == true) and true or nil
			for _, key in ipairs({"unitFrames", "raidFrames", "nameplates"}) do
				local v = cfg[key]
				if v ~= 0 and v ~= 1 then cfg[key] = nil end
			end
			if not next(cfg) then profile.spells[id] = nil end
		end
	end
end

function BigDebuffs:OnInitialize()

	-- Let AceDB preserve malformed saved sections before repairing them.
	self.db = UwowCompatLibStub("AceDB-3.0"):New("BigDebuffsDBPlus2027", defaults, true)
	local storage = self.db.sv
	storage.bdDiagnosticMode = nil
	for _, profile in pairs(storage.profiles or {}) do profile.transferred = nil end
	self:NormalizeProfile()


	self.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
	self.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
	self.db.RegisterCallback(self, "OnProfileReset", "Refresh")
	self.frames = setmetatable({}, { __mode = "k" })
	self.UnitFrames = {}
	self.Nameplates, self.nameplatePool, self.nameplateTokens, self.plateRetries = {}, {}, {}, {}
	InstallRaidHooks()
	self:SetupOptions()

end

local function HideExtraBuffs(frame)
	if not SafeFrame(frame) or not frame.bdExtraBuffs then return end
	for i = 4, 6 do if frame.bdExtraBuffs[i] then frame.bdExtraBuffs[i]:Hide() end end
end

local function HideBigDebuffs(frame)
	if not SafeFrame(frame) or not frame.BigDebuffs then return end
	for i = 1, #frame.BigDebuffs do
		HideIconHighlight(frame.BigDebuffs[i])
		frame.BigDebuffs[i]:Hide()
	end
end

function BigDebuffs:IsSArenaAuraIntegrationActive()
    local u = self.db and self.db.profile and self.db.profile.unitFrames
    return not not (self.active and u and u.enabled and u.arena and u.arena.enabled)
end

function BigDebuffs:RefreshSArenaAuraModes()
    local owner = _G.sArenaEnemyFrame1 and _G.sArenaEnemyFrame1.parent
    if owner and owner.db and type(owner.RefreshPortraitModes) == "function" then owner:RefreshPortraitModes() end
end

function BigDebuffs:RefreshPriorities()
    if not self.active then return end
    self:NormalizeProfile()
    WithAuraBatch(function()
        for i = 1, #units do self:UNIT_AURA(units[i]) end
        for unit in pairs(self.Nameplates) do self:UNIT_AURA_NAMEPLATE(unit) end
        for frame in pairs(self.frames) do
            if SafeFrame(frame) and frame:IsVisible() and frame.BigDebuffs and frame.optionTable and frame.debuffFrames then
                if type(CompactUnitFrame_UpdateDebuffs) == "function" then CompactUnitFrame_UpdateDebuffs(frame) else self:ShowBigDebuffs(frame) end
                if frame.buffFrames and CompactUnitFrame_UpdateBuffs then CompactUnitFrame_UpdateBuffs(frame) end
            end
        end
    end)
end
function BigDebuffs:Refresh()
	self:NormalizeProfile()
	if not self.active then return end
	self:UpdateCombatLogRegistration()
	local inCombat = InCombatLockdown()
	for frame in pairs(self.frames) do
		if SafeFrame(frame) then
			if inCombat then
				self.pendingRaidRefresh = true
				if frame.BigDebuffs then
					for _, button in ipairs(frame.BigDebuffs) do
						if not self.db.profile.raidFrames.iconHighlight then HideIconHighlight(button)
						elseif button:IsShown() and button.bdSpellID then SetIconHighlight(button, true, button.bdSpellID, false) end
					end
				end
			else
				self:AddBigDebuffs(frame)
			end
			if not inCombat and type(CompactUnitFrame_UpdateDebuffs) == "function" and frame:IsVisible() and frame.optionTable and frame.debuffFrames then
				CompactUnitFrame_UpdateDebuffs(frame)
				if not inCombat and frame.buffFrames and CompactUnitFrame_UpdateBuffs then CompactUnitFrame_UpdateBuffs(frame) end
			end
			if not self:ShowInRaids() or not self.db.profile.raidFrames.enabled then HideBigDebuffs(frame) HideExtraBuffs(frame)
            elseif inCombat and frame.BigDebuffs then self:ShowBigDebuffs(frame) end
            if not (self.db.profile.raidFrames.increaseBuffs or self.db.profile.raidFrames.showAllClassBuffs) then HideExtraBuffs(frame) end
		end
	end
	for i = 1, #units do
		local unit = units[i]
		local frame = self.UnitFrames[unit]
		if frame then HideUnitFrame(frame) end
		if inCombat then self.pendingUnitFrameRefresh = true else self:AttachUnitFrame(unit) end
		self:UNIT_AURA(unit)
	end
	self.lastShowInRaids = self:ShowInRaids()
	self:RefreshNameplates()
    self:RefreshSArenaAuraModes()
end

-- Draw portrait art in the actual portrait owner's layer stack, beneath its
-- decorative frame texture. A raised Button cannot interleave its artwork with
-- the owner's border (notably the player level badge and sArena layout art).
local function ConfigurePortraitArt(frame)
    if frame.bdPortraitArt then frame.bdPortraitArt:Hide() end
    frame.bdPortraitArt, frame.bdPortraitArtState = nil, nil
    frame.bdPortraitStyle = nil
    frame.icon:Show()
    if not frame.bdPortraitRound or not frame.anchor or frame.bdAdaptLayer then return end
    local owner = frame.anchor:GetParent()
    if not SafeFrame(owner) or not owner.CreateTexture then return end
    frame.bdPortraitArtCache = frame.bdPortraitArtCache or {}
    local state = frame.bdPortraitArtCache[owner]
    local layer, sub = frame.bdArenaPortrait and "BORDER" or "ARTWORK", 0
    if frame.anchor.GetDrawLayer then
        local l, n = frame.anchor:GetDrawLayer()
        if type(l) == "string" then layer, sub = l, tonumber(n) or 0 end
    end
    -- sArena ClassIcon uses BORDER/1 and its layout frame uses ARTWORK/2.
    -- For Blizzard keep the icon just above the original portrait region.
    local iconSub, swipeSub = math.min(7, sub+1), math.min(7, sub+2)
    if not state then
        local art = owner:CreateTexture(nil, layer, nil, iconSub)
        if not art then return end
        art:Hide()
        state = {art=art, owner=owner}
        if type(owner.CreateMaskTexture) == "function" and type(art.AddMaskTexture) == "function" then
            local mask = owner:CreateMaskTexture(nil, layer)
            if mask then
                mask:SetAllPoints(art)
                mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                art:AddMaskTexture(mask)
                state.mask = mask
            end
        end
        frame.bdPortraitArtCache[owner] = state
    end
    state.layer, state.iconSub, state.swipeSub = layer, iconSub, swipeSub
    local art = state.art
    art:ClearAllPoints(); art:SetAllPoints(frame.anchor)
    art:SetDrawLayer(layer, iconSub)
    frame.bdPortraitArt, frame.bdPortraitArtState = art, state
    frame.icon:Hide()
end

function BigDebuffs:AttachUnitFrame(unit)
	if InCombatLockdown() then self.pendingUnitFrameRefresh = true return end
	if not self.active or not unitKeys[unit] then return end

	local frame = self.UnitFrames[unit]
	local config = self.db.profile.unitFrames[unitKeys[unit]]
	if not config then return end
	if not frame and unitKeys[unit] == "arena" and config.anchor == "auto" and not UnitGUID(unit) then
		local hasAnchor
		for _, key in ipairs(anchorOrder) do
			local name = anchors[key].units[unit]
			if name and SafeFrame(_G[name]) then hasAnchor = true break end
		end
		if not hasAnchor then return end
	end
	local frameName = "BigDebuffs" .. unit .. "UnitFrame"

	if not frame then
		frame = CreateFrame("Button", frameName, UIParent, "BigDebuffsUnitFrameTemplate")
		self.UnitFrames[unit] = frame
		frame:SetScript("OnEvent", function() self:UNIT_AURA(unit) end)
		frame.icon:SetDrawLayer("ARTWORK")
        frame:HookScript("OnHide", function(f)
            RestoreArenaPortraitCooldown(f)
            if f.bdPortraitArt then f.bdPortraitArt:Hide() end
            if RoundSwipe then RoundSwipe.Stop(f) end
        end)
        frame:HookScript("OnShow", function(f)
            SyncArenaPortraitCooldown(f)
            if f.bdPortraitArt and f.current then f.bdPortraitArt:Show() end
            if RoundSwipe and f.roundPortrait then RoundSwipe.Update(f) end
        end)
		frame:RegisterForDrag("LeftButton")
		frame:SetMovable(true)
		frame.unit = unit
	end

	-- Disabled mouse interaction lets clicks reach the underlying unit frame;
	-- tooltip hover detection is handled only on visible icons.
	frame:EnableMouse(false)
	frame:UnregisterEvent("UNIT_AURA") -- central GUID dispatcher
	SetCountdown(frame.cooldown, self.db.profile.unitFrames)
	if frame.cooldown.SetSwipeColor then frame.cooldown:SetSwipeColor(0, 0, 0, 0.6) end
	frame:SetScript("OnUpdate", nil)

    RestoreArenaPortraitCooldown(frame)
	frame.anchor = nil
	frame.parent = nil
	frame.noPortrait = nil
	frame.alignLeft = nil
	frame.blizzard = nil
    frame.bdArenaPortrait = nil
    frame.bdAdaptLayer = nil
    frame.bdPortraitRound = nil
    frame.bdFittedPortrait = nil

	if config.anchor == "auto" then
		-- Find a frame to attach to
		for _, k in ipairs(anchorOrder) do
			local v = anchors[k]
			local anchor, parent, noPortrait
			if v.units[unit] then
				if v.func then
                    local ok
					ok, anchor, parent, noPortrait = pcall(v.func, v.units[unit], unit)
                    if not ok then anchor, parent, noPortrait = nil, nil, nil end
				else
					anchor = _G[v.units[unit]]
				end

				if SafeFrame(anchor) and (not parent or SafeFrame(parent)) and (not anchor.GetParent or SafeFrame(anchor:GetParent())) and (k == "Blizzard" or not anchor.IsVisible or anchor:IsVisible()) then
					if not parent and not anchor.GetFrameLevel and anchor.GetParent then parent = anchor:GetParent() end
					if (not parent or parent.GetFrameLevel) and AnchorMatches(anchor, parent, unit) then
					frame.anchor, frame.parent, frame.noPortrait = anchor, parent, noPortrait
					if v.noPortrait then frame.noPortrait = true end
					frame.alignLeft = v.alignLeft
					frame.blizzard = k == "Blizzard"
                    frame.bdArenaPortrait = k == "sArena" and parent and anchor == parent.ClassIcon or nil
					break
					end
				end
			end		
		end
	end

	frame.bdPreviewFallback = nil
	frame.bdMissingAnchor = config.anchor == "auto" and not frame.anchor
	-- Do not replace absent automatic unit frames with floating fake icons.
	-- Hidden Blizzard portraits remain attached so they can appear when the unit returns.
	local customPlacement = (config.anchorPoint and config.anchorPoint ~= "auto" or config.matchFrameHeight == false or (tonumber(config.x) or 0) ~= 0 or (tonumber(config.y) or 0) ~= 0 or (config.relativePoint and config.relativePoint ~= "auto"))
	if frame.blizzard and customPlacement then
		frame.parent = frame.anchor:GetParent() -- portrait is a Texture, not a Frame parent
		frame.blizzard = false
		frame.bdCustomPortrait = true
	else
		frame.bdCustomPortrait = nil
	end
	    -- A fitted portrait uses the owner's existing decorative border, not UI-Quickslot2.
    -- sArena has both masked (Blizzard-style) and unmasked (Xaryu) layouts.
    frame.bdFittedPortrait = not not (frame.anchor and not customPlacement and (frame.blizzard or frame.bdArenaPortrait))
    frame.bdPortraitRound = not not (frame.bdFittedPortrait and (frame.blizzard or (frame.bdArenaPortrait and frame.parent.classMaskAttached)))
    local border = frame.NormalTexture or (frame.GetNormalTexture and frame:GetNormalTexture())
    if border then
        -- Alpha rather than Hide: the Button state machinery can re-show a NormalTexture.
        if frame.bdNormalAlpha == nil then frame.bdNormalAlpha = border.GetAlpha and border:GetAlpha() or 1 end
        border:SetAlpha(frame.bdFittedPortrait and 0 or frame.bdNormalAlpha)
    end
	if not frame.blizzard and frame.cooldown.SetSwipeTexture then frame.cooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8") end
	if frame.anchor then
		if frame.blizzard then
			-- Blizzard Frame
			frame:SetParent(frame.anchor:GetParent())
			local owner = frame.anchor:GetParent()
            -- Original BigDebuffs uses the owner's level, not owner+10.
            local strata, level = owner:GetFrameStrata(), owner:GetFrameLevel()
            local layer = Adapt and Adapt.portraits and Adapt.portraits[frame.anchor] and Adapt.portraits[frame.anchor].modelLayer
            -- A separate 3D model cannot be covered by the owner's texture.
            -- Preserve RC24's fallback for Adapt, without moving its model.
            if SafeFrame(layer) and layer.GetFrameStrata and layer.GetFrameLevel then
                frame.bdAdaptLayer = layer
                local order = {BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
                local ls = layer:GetFrameStrata()
                if (order[ls] or 0) > (order[strata] or 0) then strata = ls end
                level = level + 10
                if ls == strata then level = math.max(level, layer:GetFrameLevel()+2) end
            end
            frame:SetFrameStrata(strata)
            frame:SetFrameLevel(level)
            frame.cooldown:SetFrameLevel(level + (frame.bdAdaptLayer and 2 or 0))
		else
			frame:SetParent(frame.parent and frame.parent or frame.anchor)
            frame:SetFrameStrata(frame:GetParent():GetFrameStrata())
            local level = frame:GetParent():GetFrameLevel() + (frame.bdPortraitRound and 0 or 5)
            local nativeCooldown = frame.bdArenaPortrait and frame.parent.ClassIconCooldown
            -- Only the transparent countdown frame needs to sit above sArena's
            -- countdown; the actual portrait artwork stays in the owner layer.
            if not frame.bdPortraitRound and SafeFrame(nativeCooldown) and nativeCooldown.GetFrameLevel then
                level = math.max(level, nativeCooldown:GetFrameLevel()+2)
            end
            frame:SetFrameLevel(level)
            local timerLevel = level + 1
            if SafeFrame(nativeCooldown) and nativeCooldown.GetFrameLevel then timerLevel = math.max(timerLevel, nativeCooldown:GetFrameLevel() + 1) end
            frame.cooldown:SetFrameLevel(timerLevel)
		end

		frame:ClearAllPoints()

		if frame.noPortrait or frame.bdCustomPortrait or config.anchorPoint ~= "auto" or config.matchFrameHeight == false or (tonumber(config.x) or 0) ~= 0 or (tonumber(config.y) or 0) ~= 0 or (config.relativePoint and config.relativePoint ~= "auto") then
			local point = config.anchorPoint
			if point == "auto" or not point then point = frame.noPortrait and (frame.alignLeft and "LEFT" or "RIGHT") or "CENTER" end
			local size = config.matchFrameHeight ~= false and frame.anchor:GetHeight() or config.size
			if not size or size < 1 then size = config.size end
			PlaceIcon(frame, frame.anchor, point, config.relativePoint, config.x, config.y, math.max(8, tonumber(size) or 50))
		else
			frame:SetAllPoints(frame.anchor)
		end
	else
		-- Manual
		frame:SetParent(UIParent)
        frame:SetFrameStrata(UIParent:GetFrameStrata())
		frame:ClearAllPoints()

		if not self.db.profile.unitFrames[unit] then self.db.profile.unitFrames[unit] = {} end

		local position = self.db.profile.unitFrames[unit].position
		if frame.bdPreviewFallback then
			PreviewPosition(frame, unit)
		elseif type(position) == "table" and position[1] == "CENTER" and position[3] == "CENTER" and Finite(position[4], nil) and Finite(position[5], nil) then
			-- New positions are saved relative to UIParent, no frame userdata in SavedVariables.
			frame:SetPoint("CENTER", UIParent, "CENTER", Finite(position[4], 0), Finite(position[5], 0))
		elseif type(position) == "table" and opposite[position[1]] then
			-- Convert legacy positions, which may contain non-persistable frame references.
			frame:SetPoint(position[1], UIParent, opposite[position[3]] and position[3] or position[1], Finite(position[4], 0), Finite(position[5], 0))
		else
			-- No saved position, anchor to the blizzard position
			local relativeFrame = _G[anchors.Blizzard.units[unit]]
			if SafeFrame(relativeFrame) and (not relativeFrame.IsVisible or relativeFrame:IsVisible()) then
				frame:SetPoint("CENTER", relativeFrame, "CENTER")
			else PreviewPosition(frame, unit) end
		end
		
		frame:SetSize(config.size or 50, config.size or 50)
		frame:SetFrameLevel(UIParent:GetFrameLevel() + 10)
		frame.cooldown:SetFrameLevel(frame:GetFrameLevel() + 1)
	end
	frame:EnableMouse(not not (self.test and config.anchor == "manual"))

	frame.cooldown:ClearAllPoints()
	frame.cooldown:SetAllPoints(frame)
    frame.cooldown:SetFrameStrata(frame:GetFrameStrata())
    ConfigurePortraitArt(frame)
    if RoundSwipe then RoundSwipe.SetMode(frame, frame.bdPortraitRound) end
    SyncArenaPortraitCooldown(frame)
	local label = _G[frameName .. "Name"]
	if label then label:SetText(self.test and config.anchor == "manual" and unit or "") end
end

function BigDebuffs:SaveUnitFramePosition(frame)
	if InCombatLockdown() or not self.test or not frame or not unitKeys[frame.unit] or frame.anchor or frame.bdPreviewFallback or self.db.profile.unitFrames[unitKeys[frame.unit]].anchor ~= "manual" then return end
	local x, y = frame:GetCenter()
	local ux, uy = UIParent:GetCenter()
	if not (x and y and ux and uy) then return end
	self.db.profile.unitFrames[frame.unit] = self.db.profile.unitFrames[frame.unit] or {}
	self.db.profile.unitFrames[frame.unit].position = { "CENTER", "UIParent", "CENTER", x - ux, y - uy }
end

-- Mouse input is disabled on attached icons so unit-frame clicks pass through.
-- MouseIsOver still detects hover over a mouse-disabled region on this client.
local function SetTooltipPolling(frame, enabled)
    if not enabled then RemoveTooltipPolling(frame); return end
    tooltipFrames[frame] = true
    local driver = BigDebuffs.tooltipDriver
    if not driver then
        driver = CreateFrame("Frame")
        BigDebuffs.tooltipDriver = driver
        driver:SetScript("OnUpdate", function(self, elapsed)
            self.elapsed = (self.elapsed or 0) + elapsed
            if self.elapsed < 0.10 then return end
            self.elapsed = 0
            for icon in pairs(tooltipFrames) do
                if SafeFrame(icon) and icon:IsShown() then
                    if not icon.IsVisible or icon:IsVisible() or icon.tooltipHover then BigDebuffs:UpdateUnitTooltip(icon) end
                else tooltipFrames[icon] = nil end
            end
            if not next(tooltipFrames) then RemoveTooltipPolling() end
        end)
    end
    if not driver:IsShown() then driver.elapsed = 0; driver:Show() end
end

function BigDebuffs:UpdateUnitTooltip(frame, force)
	local hovering
	if MouseIsOver then hovering = MouseIsOver(frame) elseif frame.IsMouseOver then hovering = frame:IsMouseOver() end
	if not TooltipSafe() then frame.tooltipHover = nil return end
    if not hovering and not frame.tooltipHover and not GameTooltip:IsOwned(frame) then return end
	if not self.db or not (frame.bdNameplate and self.db.profile.nameplates.tooltips or not frame.bdNameplate and self.db.profile.unitFrames.tooltips) or not frame:IsShown() or (frame.IsVisible and not frame:IsVisible())
        or (frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() <= 0)
        or (frame.bdNameplate and SweepyBoopSuppresses(frame.unit, frame.plate)) or not hovering then
		frame.tooltipHover = nil
		if TooltipSafe() and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
		return
	end
    -- A recycled token can change while the cursor stays over the same icon.
    if not frame.bdTestAura then
        local guid = frame.unit and UnitGUID(frame.unit)
        if not guid or (frame.currentGUID and guid ~= frame.currentGUID) then
            frame.tooltipHover = nil
            if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
            return
        end
    end
    -- The aura slot can change before the batched UNIT_AURA redraw arrives.
    -- Validate it even while an existing tooltip is owned by this frame.
    local id, index
    if frame.interrupt or frame.bdTestAura then
        id = frame.interrupt or frame.auraID
    else
        index = frame:GetID()
        local read = frame.buff and RawUnitBuff or RawUnitDebuff
        if frame.auraID and select(11, read(frame.unit, index)) == frame.auraID then
            id = frame.auraID
        end
    end
    if not id then
        frame.tooltipHover = nil
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        return
    end
    -- Reopen only if the tooltip was taken by another owner or the displayed aura changed.
    if frame.tooltipHover and GameTooltip:IsOwned(frame) and not force then return end
    frame.tooltipHover = true
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    if frame.interrupt or frame.bdTestAura then
        GameTooltip:SetSpellByID(id)
    elseif frame.buff then
        GameTooltip:SetUnitBuff(frame.unit, index)
    else
        GameTooltip:SetUnitDebuff(frame.unit, index)
    end
	GameTooltip:Show()
end

local TEST_PERIOD = 18
local TestDebuffs, TestIcons = {}, {}
local testSamples = {
	{8122, "Magic"}, {408}, {339, "Magic"}, {1766}, {45438, nil, true},
	{48707, nil, true}, {22812, nil, true}, {31884, nil, true}, {18499, nil, true},
	{1850, nil, true}, {206649, "Magic"}, {118, "Magic"}, {233490, "Magic"},
    {8178, nil, true}, {98007, nil, true}, {208963, nil, true}, {201633, nil, true}, {207498, nil, true}, {208997},
}
local function LoadTestSamples()
	wipe(TestDebuffs) wipe(TestIcons)
	for _, sample in ipairs(testSamples) do
		local id = sample[1]
		local name, _, texture = GetSpellInfo(id)
		texture = GetSpellTexture(id) or texture
		if name and texture then
			local row = {id, texture, sample[2], name, sample[3]}
			TestIcons[#TestIcons+1] = row
			if not row[5] then TestDebuffs[#TestDebuffs+1] = row end
		end
	end
end
local function UnitDebuffTest(unit, index)
	local row = TestDebuffs[index]
	if not row then return end
	return row[4], nil, row[2], 0, row[3], TEST_PERIOD, BigDebuffs.testExpires, nil, nil, nil, row[1]
end
function BigDebuffs:StopTest()
	self.test, self.testExpires, self.testStarted = nil, nil, nil
	for _, frame in pairs(self.UnitFrames or {}) do
		frame:EnableMouse(false)
		if frame.bdTestAura then HideUnitFrame(frame) end
		local label = _G[frame:GetName() .. "Name"]
		if label then label:SetText("") end
	end
	for _, frame in pairs(self.Nameplates or {}) do
		if frame.bdTestAura then HideUnitFrame(frame) end
		if frame.bdSecond and frame.bdSecond.bdTestAura then HideUnitFrame(frame.bdSecond) end
	end
	for frame in pairs(self.frames or {}) do
		if SafeFrame(frame) and frame.BigDebuffs then
			for _, button in ipairs(frame.BigDebuffs) do
				if button.bdTestAura then
					button.bdTestAura = nil
					HideIconHighlight(button)
					button:Hide()
				end
			end
		end
	end
	if self.testDriver then self.testDriver:Hide() end
	wipe(TestDebuffs)
	wipe(TestIcons)
end
function BigDebuffs:Test()
	if not self.active then return end
	if InCombatLockdown() then print("BigDebuffs: test mode can only be changed out of combat.") return end
	self.test = not self.test
	if self.test then
		LoadTestSamples()
		self.testStarted = GetTime()
		self.testExpires = self.testStarted + TEST_PERIOD
		if not self.testDriver then
			self.testDriver = CreateFrame("Frame", nil, UIParent)
			self.testDriver:SetScript("OnUpdate", function(driver, elapsed)
				driver.elapsed = (driver.elapsed or 0) + elapsed
				if driver.elapsed < 0.2 then return end
				driver.elapsed = 0
				if not self.test then driver:Hide() return end
				local now = GetTime()
				for _, unit in ipairs(units) do
					local f = self.UnitFrames[unit]
					if f and f.bdTestAura and f.cdExpires and now >= f.cdExpires then self:UNIT_AURA(unit) end
				end
				for unit, f in pairs(self.Nameplates) do
					local second = f.bdSecond
					if (f.bdTestAura and f.cdExpires and now >= f.cdExpires) or
						(second and second.bdTestAura and second.cdExpires and now >= second.cdExpires) then self:UNIT_AURA_NAMEPLATE(unit) end
				end
				if now >= self.testExpires then
					self.testExpires = now + TEST_PERIOD
					for frame in pairs(self.frames) do if SafeFrame(frame) and frame:IsVisible() then self:ShowBigDebuffs(frame) end end
				end
			end)
		end
		self.testDriver:Show()
	else
		self:StopTest()
	end
	self:Refresh()
end

-- CLEU is a high-frequency event. Filter it at the native frame boundary,
-- before forwarding anything to the core; no AceEvent dispatcher for CLEU.
-- Some interrupting spells also have a separately displayed aura. Normalize
-- only combat-log interrupt/miss IDs; never normalize UnitDebuff spell IDs.
local function InterruptEventSpell(event, id)
    if event == "SPELL_INTERRUPT" or event == "SPELL_MISSED" then
        if id == 91807 then return 91802 end -- direct interrupt and root of Shambling Rush
        if id == 31935 then return 231665 end -- Avenger's Shield: separate silence entry
    end
    return id
end
local function CombatLogOnEvent(frame, event, timestamp, subevent, ...)
	local bd = BigDebuffs
    if subevent == "SPELL_AURA_APPLIED" or subevent == "SPELL_AURA_REFRESH" or subevent == "SPELL_AURA_REMOVED" then
        local spell = select(10, ...)
        if totemAura[spell] and select(13, ...) == "BUFF" then
            ObserveTotem(bd, subevent, select(2, ...), select(6, ...), spell)
        end
        return
    end
	if subevent == "SPELL_SUMMON" then
        local spell = select(10, ...)
        if totemDuration[spell] then ObserveTotem(bd, subevent, select(2, ...), select(6, ...), spell) end
        return
    end
    if subevent == "UNIT_DIED" or subevent == "UNIT_DESTROYED" or subevent == "UNIT_DISSIPATES" or subevent == "SPELL_INSTAKILL" then
        ObserveTotem(bd, subevent, nil, select(6, ...))
    end
    if subevent ~= "SPELL_INTERRUPT" and subevent ~= "SPELL_CAST_SUCCESS" and subevent ~= "SPELL_MISSED" and subevent ~= "UNIT_DIED" and subevent ~= "UNIT_DESTROYED" and subevent ~= "UNIT_DISSIPATES" and subevent ~= "SPELL_INSTAKILL" then return end
	if subevent == "SPELL_INTERRUPT" or subevent == "SPELL_CAST_SUCCESS" or subevent == "SPELL_MISSED" then
        local guid = select(6, ...)
        if not guid then return end
        -- Cast/miss packets only contribute to the channel fallback.
        -- Confirmed interrupts must still be tracked for unrepresented GUIDs.
        if subevent ~= "SPELL_INTERRUPT" and not (bd.channelEvidence and bd.channelEvidence[guid]) then return end
		local spellID = select(10, ...)
		spellID = InterruptEventSpell(subevent, spellID)
		local spell = bd.Spells[spellID]
		if not spell or spell.type ~= "interrupts" then return end
	else
		local guid = select(6, ...)
		if not guid then return end
		if not bd.units[guid] and not (bd.channelEvidence and bd.channelEvidence[guid]) and not (bd.recentInterrupt and bd.recentInterrupt[guid]) then return end
	end
	bd:COMBAT_LOG_EVENT_UNFILTERED(event, timestamp, subevent, ...)
end
local function ClearCombatState(self)
    wipe(totemSummons)
    wipe(totemAuraSources)
    self.bdTotemRefresh = nil
    wipe(self.units)
    self.channelEvidence, self.recentInterrupt, self.interruptPacketsByGUID = {}, {}, {}
    self.pendingAuraGUIDs = nil
    if self.interruptDriver then
        self.interruptDriver.nextExpiry, self.interruptDriver.elapsed = nil, 0
        self.interruptDriver:Hide()
    end
end
function BigDebuffs:UpdateCombatLogRegistration()
	local p = self.db.profile
	local needed = self.active and (p.unitFrames.enabled or p.nameplates.enabled or p.raidFrames.enabled)
	if needed then
		if not self.cleuFrame then
			self.cleuFrame = CreateFrame("Frame")
			self.cleuFrame:SetScript("OnEvent", CombatLogOnEvent)
		end
		if not self.cleuRegistered then self.cleuFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED"); self.cleuRegistered = true end
    else
        if self.cleuRegistered then
            self.cleuFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
            self.cleuRegistered = nil
        end
        ClearCombatState(self)
    end
end
function BigDebuffs:ConnectFrameSort()
    local api = _G.FrameSortApi
    if type(api) == "table" then
        for _, key in ipairs({"v3", "v2", "v1"}) do
            local version = api[key]
            local sorting = type(version) == "table" and version.Sorting
            if type(sorting) == "table" and type(sorting.RegisterPostSortCallback) == "function" then
                if self.frameSortConnected and self.frameSortSorting == sorting then return end
                local callback
                callback = function()
                    if not self.active or self.frameSortSorting ~= sorting or self.frameSortCallback ~= callback then return end
                    if InCombatLockdown() then self.pendingUnitFrameRefresh = true; return end
                    self:UNIT_AURA_ALL_UNITS(true)
                end
                local ok, result = pcall(sorting.RegisterPostSortCallback, sorting, callback)
                if ok and result ~= false then
                    self.frameSortConnected, self.frameSortSorting, self.frameSortCallback = true, sorting, callback
                    return
                end
            end
        end
    end
    self.frameSortConnected, self.frameSortSorting, self.frameSortCallback = nil, nil, nil
end
function BigDebuffs:ConnectOmniCC()
    local addon = OmniCC
    if not self.active or not addon or type(addon.TriggerEffect) ~= "function" or self:IsHooked(addon, "TriggerEffect") then return end
    self:RawHook(addon, "TriggerEffect", function(object, cooldown, ...)
        if self.active and cooldown and cooldown.bdOwnedCooldown then return end
        return self.hooks[addon].TriggerEffect(object, cooldown, ...)
    end, true)
end
function BigDebuffs:OnEnable()

	self.active = true
    InstallRaidHooks()
	self:RegisterEvent("GROUP_ROSTER_UPDATE", "UNIT_AURA_ALL_UNITS")
    self:RegisterEvent("UNIT_AURA", "AuraEvent")
    self:RegisterEvent("PLAYER_TOTEM_UPDATE", "TotemUpdate")
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", "ChannelStarted")
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", "ChannelStarted")
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", "ChannelStopped")
    self:RegisterEvent("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "ChannelNotInterruptible")
    self:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED", "ChannelInterrupted")
    self:RegisterEvent("PLAYER_PVP_TALENT_UPDATE", "PLAYER_TALENT_UPDATE")
	self:RegisterEvent("UNIT_CONNECTION", "UnitStatusChanged")
	if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		self:RegisterEvent("NAME_PLATE_UNIT_ADDED")
		self:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
		self:RegisterEvent("UNIT_FACTION", "NameplateFactionChanged")
	end
	self:RegisterEvent("ARENA_OPPONENT_UPDATE", "ArenaUpdate")
	self:RegisterEvent("ADDON_LOADED", "ArenaUILoaded")
	self:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE")
	self:RegisterEvent("PLAYER_TALENT_UPDATE")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_FOCUS_CHANGED")
	self:RegisterEvent("PLAYER_TARGET_CHANGED")
	self:RegisterEvent("UNIT_PET")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:PLAYER_TALENT_UPDATE()

	-- Prevent finish animations only on our own cooldowns; keep the numbers.
    self:ConnectOmniCC()

	self:ConnectFrameSort()
	self:Refresh()

end

function BigDebuffs:PLAYER_ENTERING_WORLD()
    ClearCombatState(self)
	self:ConnectFrameSort()
	self:StopTest()
	for unit in pairs(self.Nameplates) do self:DetachNameplate(unit) end
	wipe(self.nameplateTokens)
	self:ClearPlateRetries()
	self:Refresh()

end

function BigDebuffs:ArenaUILoaded(_, addon)
	InstallRaidHooks()
    if addon == "FrameSort" then
        if not self.active then return end
        self:ConnectFrameSort()
        -- FrameSort publishes its API in its own ADDON_LOADED handler.
        -- The order of handlers is not guaranteed; retry after this dispatch.
        if C_Timer and type(C_Timer.After) == "function" and not self.frameSortLoadPending then
            self.frameSortLoadPending = true
            C_Timer.After(0, function()
                self.frameSortLoadPending = nil
                if self.active then self:ConnectFrameSort() end
            end)
        end
        return
    end
	if not self.active then return end
    if addon == "OmniCC" then self:ConnectOmniCC(); return end
    if addon == "Blizzard_CompactRaidFrames" or addon == "ElvUI" or addon == "ShadowedUnitFrames" or addon == "NDui" or addon == "ZPerl" or addon == "GladiusEx" or addon == "bUnitFrames" then
        if InCombatLockdown() then self.pendingUnitFrameRefresh = true; self.pendingRaidRefresh = true else self:Refresh() end
        return
    end
    if addon ~= "Blizzard_ArenaUI" and addon ~= "sArena" then return end
	if InCombatLockdown() then self.pendingUnitFrameRefresh = true return end
	for i = 1, 5 do
		local unit = "arena" .. i
		self:AttachUnitFrame(unit)
		self:UNIT_AURA(unit)
	end
end

function BigDebuffs:ArenaUpdate(_, unit)
	if unitKeys[unit] then if not InCombatLockdown() then HideUnitFrame(self.UnitFrames[unit]) end self:AttachUnitFrame(unit) self:UNIT_AURA(unit) end
end

function BigDebuffs:UnitStatusChanged(_, unit)
	local guid = type(unit) == "string" and UnitGUID(unit)
	if guid then self:UpdateGUID(guid) end
end

-- Coalesce all UNIT_AURA aliases for one UI tick. Read the API only at
-- dispatch, not at queue time; a recycled token cannot expose an old aura.
function BigDebuffs:FlushAuraEvents(queue)
    if self.pendingAuraGUIDs ~= queue then return end
    self.pendingAuraGUIDs = nil
    if not self.active then return end
    WithAuraBatch(function()
        for unit in pairs(self.Nameplates) do
            local guid = UnitGUID(unit)
            if guid and queue[guid] then self:UNIT_AURA_NAMEPLATE(unit) end
        end
        for i = 1, #units do
            local unit = units[i]
            local guid = UnitGUID(unit)
            if guid and queue[guid] then self:UNIT_AURA(unit) end
        end
        for frame in pairs(self.frames) do
            if SafeFrame(frame) and frame.BigDebuffs and frame:IsVisible() and frame.displayedUnit and frame.optionTable and frame.debuffFrames then
                local guid = UnitGUID(frame.displayedUnit)
                local tokens = guid and queue[guid]
                if tokens and not tokens[frame.displayedUnit] and not tokens[frame.unit or ""] and type(CompactUnitFrame_UpdateDebuffs) == "function" then
                    CompactUnitFrame_UpdateDebuffs(frame)
                    if frame.buffFrames and CompactUnitFrame_UpdateBuffs then CompactUnitFrame_UpdateBuffs(frame) end
                end
            end
        end
    end)
end
function BigDebuffs:AuraEvent(_, unit)
    if not self.active or type(unit) ~= "string" then return end
    if not unitKeys[unit] and not self.Nameplates[unit] and not unit:match("^raid%d+$") and not self.nameplateTokens[unit] then return end
    local guid = UnitGUID(unit)
    if not guid then
        if unitKeys[unit] then self:UNIT_AURA(unit)
        elseif self.Nameplates[unit] then self:UNIT_AURA_NAMEPLATE(unit) end
        return
    end
    local queue = self.pendingAuraGUIDs
    if queue then
        local tokens = queue[guid] or {}; queue[guid] = tokens; tokens[unit] = true; return
    end
    queue = {[guid]={[unit]=true}}; self.pendingAuraGUIDs = queue
    if C_Timer and C_Timer.After then C_Timer.After(0, function() self:FlushAuraEvents(queue) end)
    else self:FlushAuraEvents(queue) end
end
function BigDebuffs:UpdateGUID(guid, skipRaid)
    if not guid or not self.active then return end
    WithAuraBatch(function()
    	for unit in pairs(self.Nameplates) do if UnitGUID(unit) == guid then self:UNIT_AURA_NAMEPLATE(unit) end end
    	for i = 1, #units do
    		local unit = units[i]
    		if UnitGUID(unit) == guid then self:UNIT_AURA(unit) end
    	end
    	if not skipRaid then for frame in pairs(self.frames) do
    		if type(CompactUnitFrame_UpdateDebuffs) == "function" and SafeFrame(frame) and frame.BigDebuffs and frame:IsVisible() and frame.displayedUnit and frame.optionTable and frame.debuffFrames and UnitGUID(frame.displayedUnit) == guid then
    			CompactUnitFrame_UpdateDebuffs(frame)
    		end
    	end end
    end)
end

-- Keep individual school lockouts. A later, shorter interrupt on a different
-- school must not erase an existing longer lockout. The public record remains
-- the longest active interrupt for existing unit/raid/nameplate renderers.
local function SelectInterrupt(data, now)
    local best, removed, earliest
    for school, lock in pairs(data.locks) do
        if lock.expires <= now then
            data.locks[school] = nil
            removed = true
        else
            if not earliest or lock.expires < earliest then earliest = lock.expires end
            if not best or lock.expires > best.expires or (lock.expires == best.expires and lock.spellId < best.spellId) then best = lock end
        end
    end
    if best then
        local changed = data.expires ~= best.expires or data.spellId ~= best.spellId or data.duration ~= best.duration
        data.expires, data.spellId, data.duration = best.expires, best.spellId, best.duration
        return true, changed or removed, earliest
    end
end
function BigDebuffs:ExpireInterrupts(now)
    local earliest, changedGUIDs
    for guid, data in pairs(self.units) do
        local active, changed, deadline = SelectInterrupt(data, now)
        if not active then self.units[guid] = nil end
        if not active or changed then
            changedGUIDs = changedGUIDs or {}
            changedGUIDs[#changedGUIDs+1] = guid
        end
        if deadline and (not earliest or deadline < earliest) then earliest = deadline end
    end
    local driver = self.interruptDriver
    if driver then
        driver.nextExpiry = earliest
        if not earliest then driver:Hide() end
    end
    -- Publish the new deadline before render callbacks, which may reenter tracking.
    if changedGUIDs then
        for i = 1, #changedGUIDs do self:UpdateGUID(changedGUIDs[i]) end
    end
end

function BigDebuffs:TrackInterrupt(guid, spellId, duration, school, started)
	if not self.active or type(guid) ~= "string" or guid == "" or not self.Spells[spellId] or self.Spells[spellId].type ~= "interrupts" or type(duration) ~= "number" or duration ~= duration or duration <= 0 or duration > 60 then return end
	if not self.interruptDriver then
		local driver = CreateFrame("Frame")
		self.interruptDriver = driver
        driver:Hide()
		driver:SetScript("OnUpdate", function(frame, elapsed)
			frame.elapsed = (frame.elapsed or 0) + elapsed
			if frame.elapsed >= 0.10 then
				frame.elapsed = 0
                local now = GetTime()
                if not frame.nextExpiry or now >= frame.nextExpiry then
                    self:ExpireInterrupts(now)
                end
			end
		end)
	end
	local now = GetTime()
	started = Finite(started, now, 0, now)
	local expires = started + duration
	if expires <= now then
		if not next(self.units) then self.interruptDriver:Hide() end
		return
	end
	school = math.floor(Finite(school, 0, 0, 127))
	local data = self.units[guid] or {locks = {}}
	self.units[guid] = data
	local function addLock(mask)
		local previous = data.locks[mask]
		if not previous or previous.expires <= expires then
			data.locks[mask] = {expires = expires, duration = duration, spellId = spellId}
		end
	end
	if school == 0 then addLock(0) else
		local mask = 1
		for i = 1, 7 do
			if math.floor(school / mask) % 2 == 1 then addLock(mask) end
			mask = mask * 2
		end
	end
	local _, _, deadline = SelectInterrupt(data, now)
    local driver = self.interruptDriver
    if not driver:IsShown() then
        driver.elapsed = 0
        driver.nextExpiry = deadline
    elseif deadline and (not driver.nextExpiry or deadline < driver.nextExpiry) then
        driver.nextExpiry = deadline
    end
    driver:Show()
	self:UpdateGUID(guid)
end

-- Each display can filter/prioritize different interrupt spells. Do not let a
-- hidden longer school lock suppress a visible shorter one.
function BigDebuffs:GetVisibleInterrupt(guid, priorityFor, raid)
    local data = guid and self.units[guid]
    if not data then return end
    local best, bestPriority, bestSize
    local now = GetTime()
    for _, lock in pairs(data.locks) do
        if lock.expires > now then
            local size = not raid or self:GetDebuffSize(lock.spellId, false)
            local priority = priorityFor(self, lock.spellId)
            if size and priority ~= nil and GetSpellTexture(lock.spellId) and
                (not best or priority > bestPriority or (priority == bestPriority and (lock.expires > best.expires or (lock.expires == best.expires and lock.spellId < best.spellId)))) then
                best, bestPriority, bestSize = lock, priority, size
            end
        end
    end
    return best, bestPriority, bestSize
end
local reductionBuffIDs = {[221404]=true,[221677]=true,[221705]=true,[221660]=true}
local function InterruptDuration(unit, base)
    if not unit then return base end
    local now = GetTime()
    -- A newly triggered concentration buff must not shorten the interrupt that triggered it.
    for i = 1, 40 do
        local name, _, _, _, _, duration, expires, _, _, _, id = RawUnitBuff(unit, i)
        if not name then break end
        if reductionBuffIDs[id] then
            -- Casting Circle is an area aura with unlimited SpellDuration (-1).
            -- It is not triggered by an interrupt, unlike the concentration buffs.
            if id == 221705 and (expires == 0 or (AuraTime(expires) and expires > now)) then
                return base * 0.3
            end
            if AuraTime(duration) and duration > 0 and AuraTime(expires) and expires > now and expires - duration < now - 0.15 then
                return base * 0.3
            end
        end
    end
    -- Preserve the legacy Legion specialization estimate when identity is known.
    local _, class = UnitClass(unit)
    local spec
    if UnitIsUnit(unit, "player") and GetSpecialization then
        local index = GetSpecialization(); spec = index and GetSpecializationInfo(index)
    elseif GetArenaOpponentSpec then
        local guid = UnitGUID(unit)
        for i = 1, 5 do if guid and UnitGUID("arena"..i) == guid then spec = GetArenaOpponentSpec(i); break end end
    end
    if class == "WARLOCK" or spec == 258 or spec == 264 then return base * 0.7 end
    return base
end
-- Optional sArena bridge: use the same existing duration policy on a
-- positively identified arena unit, without exposing or mutating lockout state.
function BigDebuffs:GetSArenaInterruptDuration(unit, spellID, base)
    if not self:IsSArenaAuraIntegrationActive() or not UnitGUID(unit) then return end
    local id = InterruptEventSpell("SPELL_INTERRUPT", spellID)
    local spell = self.Spells and self.Spells[id]
    if not spell or spell.type ~= "interrupts" or spell.duration ~= base then return end
    return InterruptDuration(unit, base)
end

function BigDebuffs:FindInterruptUnit(guid)
    if not guid then return end
    for i = 1, #unitsWithRaid do
        local unit = unitsWithRaid[i]; if UnitGUID(unit) == guid then return unit end
    end
    for unit in pairs(self.nameplateTokens or {}) do if UnitGUID(unit) == guid then return unit end end
end
-- Conservative fallback: observed interruptible channel + interrupted event +
-- a unique matching interrupt cast. Never infer a school from the kick itself.
local function Evidence(self, guid)
    self.channelEvidence = self.channelEvidence or {}
    local now = GetTime()
    for key, value in pairs(self.channelEvidence) do
        if (value.ends or 0) < now - 1 and (value.stopped or 0) < now - 1 and (value.castAt or 0) < now - 1 then self.channelEvidence[key] = nil end
    end
    local row = self.channelEvidence[guid]
    if not row then row = {}; self.channelEvidence[guid] = row end
    return row
end
function BigDebuffs:ChannelStarted(_, unit)
    if not self.active or not UnitChannelInfo then return end
    local guid = UnitGUID(unit)
    if not guid or not self:FindInterruptUnit(guid) then return end
    local name, _, _, a, b, c, d, e = UnitChannelInfo(unit)
    local startMS, endMS, notInterruptible
    if type(c) == "number" then startMS, endMS, notInterruptible = b, c, e
    else startMS, endMS, notInterruptible = a, b, d end
    -- Original Legion tuple includes rank; some modified clients omit it.
    if not name or notInterruptible ~= false or not AuraTime(startMS) or not AuraTime(endMS) or endMS <= startMS then
        if self.channelEvidence then self.channelEvidence[guid] = nil end
        return
    end
    local row = Evidence(self, guid)
    if row.start ~= startMS then
        row = {start=startMS}; self.channelEvidence[guid] = row
    end
    row.ends = endMS / 1000
end
function BigDebuffs:ChannelNotInterruptible(_, unit)
    local guid = UnitGUID(unit)
    if guid and self.channelEvidence then self.channelEvidence[guid] = nil end
end
function BigDebuffs:ChannelStopped(_, unit)
    local guid = UnitGUID(unit)
    local row = guid and self.channelEvidence and self.channelEvidence[guid]
    if row then row.stopped = row.stopped or GetTime() end
end
function BigDebuffs:TryChannelFallback(guid, row)
    if row.queued or not row.interrupted or not row.castAt or not row.ends or row.ambiguous then return end
    if math.abs(row.interrupted-row.castAt) > 0.20 or row.ends <= row.interrupted + 0.15 then return end
    if not C_Timer or not C_Timer.After then return end
    row.queued = true
    C_Timer.After(0.25, function()
        if not self.active or not self.cleuRegistered or not self.channelEvidence or self.channelEvidence[guid] ~= row or row.ambiguous then return end
        local confirmed = self.recentInterrupt and self.recentInterrupt[guid]
        if confirmed and math.abs(confirmed-row.castAt) < 0.6 then return end
        -- Evidence may have changed since the callback was queued.
        if not row.castAt or not row.interrupted or not row.ends or math.abs(row.interrupted-row.castAt) > 0.20 or row.ends <= row.interrupted + 0.15 then return end
        if not row.stopped or math.abs(row.stopped-row.interrupted) > 0.25 then return end
        local spell = self.Spells[row.spellId]
        if spell and spell.duration then
            local duration = row.duration or spell.duration
            local elapsed = GetTime()-row.castAt
            if duration > elapsed then row.fallback = true; self:TrackInterrupt(guid, row.spellId, duration, 0, row.castAt) end
        end
    end)
end
function BigDebuffs:ChannelInterrupted(_, unit)
    local guid = UnitGUID(unit)
    local row = guid and self.channelEvidence and self.channelEvidence[guid]
    if not row or not row.ends then return end
    row.interrupted = row.interrupted or GetTime()
    self:TryChannelFallback(guid, row)
end
-- Same packet aliases as sArena; do not change the actual display spell
-- or combine casts from different sources or interrupted schools.
local interruptPacketAliases = {
    [91807]=91802, [93985]=106839, [231665]=31935,
    [119910]=19647, [132409]=19647,
    [119911]=115781, [171139]=171138, [171140]=171138,
}
function BigDebuffs:COMBAT_LOG_EVENT_UNFILTERED(_, timestamp, event, ...)
    if not self.active or (not self.db.profile.unitFrames.enabled and not self.db.profile.raidFrames.enabled and not self.db.profile.nameplates.enabled) then return end
    local _, sourceGUID, _,_,_, destGUID, _,_,_, spellId, _, _, _, _, extraSchool = ...
    if event == "UNIT_DIED" or event == "UNIT_DESTROYED" or event == "UNIT_DISSIPATES" or event == "SPELL_INSTAKILL" then
        if destGUID then
            self.units[destGUID] = nil
            if self.channelEvidence then self.channelEvidence[destGUID] = nil end
            if self.recentInterrupt then self.recentInterrupt[destGUID] = nil end
            if self.interruptPacketsByGUID then self.interruptPacketsByGUID[destGUID] = nil end
            self:UpdateGUID(destGUID)
            if not next(self.units) and self.interruptDriver then self.interruptDriver:Hide() end
        end
        return
    end
    if spellId==386071 and event~="SPELL_INTERRUPT" then return end
    local rawSpellId = spellId
    spellId = InterruptEventSpell(event, spellId)
    local spell = spellId and self.Spells[spellId]
    if not destGUID or not spell or spell.type ~= "interrupts" or not spell.duration then return end
    local row = self.channelEvidence and self.channelEvidence[destGUID]
    if (event == "SPELL_MISSED" or event == "SPELL_CAST_SUCCESS") and not row then return end
    local now = GetTime()
    if event == "SPELL_MISSED" then
        if row then
            row.missAt, row.missSource, row.missSpell = now, sourceGUID, spellId
            if row.source == sourceGUID and row.spellId == spellId then row.ambiguous = true end
        end
        return
    end
    if event == "SPELL_CAST_SUCCESS" then
        if not row.ends or row.ends <= now + 0.15 then return end
        if row.castAt and now-row.castAt < 0.3 then
            -- Preserve the first receipt of an exact stamped cast; any other
            -- competing cast makes the fallback attribution ambiguous.
            if type(timestamp) == "number" and row.castStamp == timestamp and row.source == sourceGUID and row.spellId == spellId then return end
            row.ambiguous = true; return
        end
        if row.missAt and math.abs(now-row.missAt) < 0.3 and row.missSource == sourceGUID and row.missSpell == spellId then row.ambiguous = true; return end
        row.castAt, row.source, row.spellId, row.castStamp = now, sourceGUID, spellId, timestamp
        row.duration = InterruptDuration(self:FindInterruptUnit(destGUID), spell.duration)
        self:TryChannelFallback(destGUID, row)
        return
    end
    if event ~= "SPELL_INTERRUPT" then return end
    self.recentInterrupt = self.recentInterrupt or {}
    self.interruptPacketsByGUID = self.interruptPacketsByGUID or {}
    local history = self.interruptPacketsByGUID
    -- Reject exact duplicates before walking the entire history. The same
    -- per-target one-second window applies, including the exact boundary.
    local eventKey, packets
    if AuraTime(timestamp) then
        local packetID = sourceGUID and (interruptPacketAliases[rawSpellId] or rawSpellId) or rawSpellId
        eventKey = tostring(sourceGUID)..":"..packetID..":"..tostring(extraSchool)
        packets = history[destGUID]
        if packets then
            for i = #packets, 1, -1 do
                local packet = packets[i]
                if now-packet.at <= 1 and packet.stamp == timestamp and packet.key == eventKey then return end
            end
        end
    end
    local count, oldestGUID, oldestAt = 0
    for guid, at in pairs(self.recentInterrupt) do
        if now-at > 2 then
            self.recentInterrupt[guid], history[guid] = nil, nil
        elseif history[guid] then
            count = count + 1
            if not oldestAt or at < oldestAt then oldestGUID, oldestAt = guid, at end
        end
    end
    local data = self.units[destGUID]
    -- Keep packet identity independent of the visible lockout lifetime. A
    -- shortened interrupt may expire before the one-second dedup window.
    -- Publish history before TrackInterrupt invokes the render callbacks.
    if eventKey then
        packets = history[destGUID]
        if not packets then
            -- Bound idle retention without a permanent cleanup timer.
            if count >= 256 and oldestGUID then history[oldestGUID] = nil end
            packets = {}; history[destGUID] = packets
        end
        for i = #packets, 1, -1 do
            local packet = packets[i]
            if now-packet.at > 1 then table.remove(packets, i) end
        end
        if #packets >= 32 then table.remove(packets, 1) end
        packets[#packets+1] = {stamp=timestamp, key=eventKey, at=now}
    end
    self.recentInterrupt[destGUID] = now
    if row then
        row.ambiguous = true
        if row.fallback and data and data.locks[0] and data.locks[0].spellId == row.spellId and row.castAt and math.abs(now-row.castAt) < 1 then data.locks[0] = nil end
    end
    -- Even an unrepresented target retains its confirmed lockout by GUID.
    self:TrackInterrupt(destGUID, spellId, InterruptDuration(self:FindInterruptUnit(destGUID), spell.duration), extraSchool)
end

function BigDebuffs:UNIT_AURA_ALL_UNITS(fromSort)
	if not self.active then return end
	local show = self:ShowInRaids()
	if self.lastShowInRaids ~= show then self.lastShowInRaids = show self:Refresh() return end
    WithAuraBatch(function()
    	for i = 1, #units do
    		local unit = units[i]
            if unitKeys[unit] == "party" then
                if not InCombatLockdown() then HideUnitFrame(self.UnitFrames[unit]) end
                self:AttachUnitFrame(unit)
            elseif fromSort == true and unitKeys[unit] == "arena" and self.UnitFrames[unit] then
                local config = self.db.profile.unitFrames.arena
                if config and config.anchor == "auto" then
                    if InCombatLockdown() then self.pendingUnitFrameRefresh = true
                    else
                        HideUnitFrame(self.UnitFrames[unit])
                        self:AttachUnitFrame(unit)
                    end
                end
            end
    		self:UNIT_AURA(unit)
    	end
    	for frame in pairs(self.frames) do
    		if type(CompactUnitFrame_UpdateDebuffs) == "function" and SafeFrame(frame) and frame:IsVisible() and frame.optionTable and frame.debuffFrames then
    			CompactUnitFrame_UpdateDebuffs(frame)
    		end
    	end
    end)
end

function BigDebuffs:OnDisable()
	self.active = false
    wipe(tooltipFrames)
    if self.tooltipDriver then self.tooltipDriver:Hide() end
	self:UpdateCombatLogRegistration()
	self.pendingRaidRefresh, self.pendingUnitFrameRefresh = nil, nil
	self:StopTest()
	wipe(self.nameplateTokens)
	self:ClearPlateRetries()
	for unit in pairs(self.Nameplates) do self:DetachNameplate(unit) end
	for _, frame in pairs(self.UnitFrames) do
		frame:UnregisterEvent("UNIT_AURA")
		frame:EnableMouse(false)
		frame:SetScript("OnUpdate", nil)
		HideUnitFrame(frame)
	end
	for frame in pairs(self.frames) do
		if SafeFrame(frame) then
			HideBigDebuffs(frame)
			HideExtraBuffs(frame)
			if type(CompactUnitFrame_UpdateDebuffs) == "function" and frame:IsVisible() and frame.optionTable and frame.debuffFrames then CompactUnitFrame_UpdateDebuffs(frame) end
		end
	end
    self:RefreshSArenaAuraModes()
end

local MAX_BUFFS = 6

function BigDebuffs:ShowInRaids()
	local config = self.db.profile.raidFrames.inRaid
	return not (config.hide and IsInRaid and IsInRaid() and GetNumGroupMembers() > (tonumber(config.size) or 5))
end

function BigDebuffs:AddBigDebuffs(frame)
	if not self.active or not SafeFrame(frame) or not frame.displayedUnit or not frame.optionTable or not frame.debuffFrames or type(CompactUnitFrame_UpdateDebuffs) ~= "function" then return end
	if not frame.bdPreview then self.frames[frame] = true end
	if not UnitIsPlayer(frame.displayedUnit) then
		HideBigDebuffs(frame)
		HideExtraBuffs(frame)
		return
	end
	if InCombatLockdown() and not frame.bdPreview then
		self.pendingRaidRefresh = true
		return
	end
	local raid = self.db.profile.raidFrames
	if not raid.enabled or not self:ShowInRaids() then
		HideBigDebuffs(frame)
		HideExtraBuffs(frame)
		frame.bdLayoutAnchor = nil
		return
	end

	local frameName = frame:GetName()
	if not frameName then return end

	local buffPrefix = frameName .. "Buff"
	local baseBuff = _G[buffPrefix .. 3]
	if (raid.increaseBuffs or raid.showAllClassBuffs) and frame.maxBuffs == 3 and frame.buffFrames and _G[buffPrefix .. 1] and _G[buffPrefix .. 2] and _G[buffPrefix .. 3] then
		frame.bdExtraBuffs = frame.bdExtraBuffs or {}
		for i = 4, MAX_BUFFS do
			local buffFrame = frame.bdExtraBuffs[i] or CreateFrame("Button", frameName .. "BigDebuffsExtraBuff" .. i, frame, "BigDebuffsExtraBuffTemplate")
			buffFrame:ClearAllPoints()
			buffFrame:SetSize(baseBuff:GetWidth(), baseBuff:GetHeight())
			buffFrame.cooldown:ClearAllPoints()
			buffFrame.cooldown:SetAllPoints(buffFrame)
            buffFrame.cooldown.bdOwnedCooldown = true
			if (i - 1) % 3 == 0 then
				buffFrame:SetPoint("BOTTOMRIGHT", _G[buffPrefix .. i - 3], "TOPRIGHT")
			else
				buffFrame:SetPoint("BOTTOMRIGHT", frame.bdExtraBuffs[i - 1], "BOTTOMLEFT")
			end
			frame.bdExtraBuffs[i] = buffFrame
		end
	else
		HideExtraBuffs(frame)
	end

	frame.BigDebuffs = frame.BigDebuffs or {}
	local max = raid.maxDebuffs + 1 -- warning icon
	if not frame.debuffFrames[1] then return end
	for i = 1, max do
		local big = frame.BigDebuffs[i] or CreateFrame("Button", frameName .. "BigDebuffsRaid" .. i, frame, "BigDebuffsRaidDebuffTemplate")
		frame.BigDebuffs[i] = big
		big:ClearAllPoints()
		big:SetFrameLevel(frame:GetFrameLevel() + 5)
		big.cooldown:SetFrameLevel(big:GetFrameLevel() + 1)
		big.cooldown:ClearAllPoints()
		big.cooldown:SetAllPoints(big)
		local anchor = self.db.profile.raidFrames.anchor
		if i > 1 then
			if anchor == "LEFT" then
				big:SetPoint("BOTTOMRIGHT", frame.BigDebuffs[i-1], "BOTTOMLEFT")
			elseif anchor == "BOTTOM" then
				big:SetPoint("TOPLEFT", frame.BigDebuffs[i-1], "TOPRIGHT")
			else
				big:SetPoint("BOTTOMLEFT", frame.BigDebuffs[i-1], "BOTTOMRIGHT")
			end
		elseif anchor == "LEFT" then
			big:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 1)
		elseif anchor == "RIGHT" then
			big:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 1)
		elseif anchor == "TOP" then
			big:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 1)
		elseif anchor == "BOTTOM" then
			big:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -1)
		else
			big:SetPoint("BOTTOMLEFT", frame.debuffFrames[1], "BOTTOMLEFT")
		end
		SetCountdown(big.cooldown, raid)
		if big.cooldown.SetDrawEdge then big.cooldown:SetDrawEdge(false) end
		if big.cooldown.SetSwipeTexture then big.cooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8") end
		if big.cooldown.SetSwipeColor then big.cooldown:SetSwipeColor(0, 0, 0, 0.7) end
		if not big.bdTooltip then
			big.bdTooltip = true
			big:SetScript("OnEnter", function(button)
				if not TooltipSafe() or not button.bdSpellID then return end
				GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
				if button.bdInterrupt or BigDebuffs.test then
					if button.bdSpellID then GameTooltip:SetSpellByID(button.bdSpellID) end
				else
					local unit = button:GetParent().displayedUnit
					if not unit or UnitGUID(unit) ~= button.bdGUID or select(11, UnitDebuff(unit, button:GetID(), button.filter)) ~= button.bdSpellID then
						GameTooltip:Hide()
						return
					end
					GameTooltip:SetUnitDebuff(unit, button:GetID(), button.filter)
				end
				GameTooltip:Show()
			end)
			big:SetScript("OnLeave", function(button) if TooltipSafe() and GameTooltip:IsOwned(button) then GameTooltip:Hide() end end)
			big:SetScript("OnHide", function(button) HideIconHighlight(button) if TooltipSafe() and GameTooltip:IsOwned(button) then GameTooltip:Hide() end end)
		end
		big:Hide()
	end
	for i = max + 1, #frame.BigDebuffs do
		frame.BigDebuffs[i]:Hide()
	end
	frame.bdLayoutAnchor = raid.anchor
	frame.bdLayoutMax = raid.maxDebuffs
	frame.bdLayoutBuffs = raid.increaseBuffs or raid.showAllClassBuffs
	frame.bdLayoutCountdown = raid.cooldownCount
	frame.bdBuffWidth = baseBuff and baseBuff:GetWidth()
	frame.bdBuffHeight = baseBuff and baseBuff:GetHeight()
	self:ShowBigDebuffs(frame)
    if frame.bdExtraBuffs and (raid.increaseBuffs or raid.showAllClassBuffs) and CompactUnitFrame_UpdateBuffs then CompactUnitFrame_UpdateBuffs(frame) end
	return true
end

HookIfAvailable("CompactUnitFrame_UpdateAll", function(frame)
	if not BigDebuffs.active or not SafeFrame(frame) then return end
	local name = frame:GetName()
	if not name or not name:match("^Compact") or not frame.optionTable or not frame.debuffFrames then return end
	if not frame.displayedUnit then HideBigDebuffs(frame) HideExtraBuffs(frame) return end
	BigDebuffs.frames[frame] = true
	local raid = BigDebuffs.db.profile.raidFrames
	if not raid.enabled or not BigDebuffs:ShowInRaids() then HideBigDebuffs(frame) HideExtraBuffs(frame) return end
	if not UnitIsPlayer(frame.displayedUnit) then HideBigDebuffs(frame) HideExtraBuffs(frame) return end
	local baseBuff = (raid.increaseBuffs or raid.showAllClassBuffs) and _G[name .. "Buff3"]
	local resized = baseBuff and (frame.bdBuffWidth ~= baseBuff:GetWidth() or frame.bdBuffHeight ~= baseBuff:GetHeight())
	if not frame.BigDebuffs or resized or frame.bdLayoutAnchor ~= raid.anchor or
		frame.bdLayoutMax ~= raid.maxDebuffs or frame.bdLayoutBuffs ~= (raid.increaseBuffs or raid.showAllClassBuffs) or frame.bdLayoutCountdown ~= raid.cooldownCount then
		BigDebuffs:AddBigDebuffs(frame)
	end
end)

function BigDebuffs:PLAYER_TALENT_UPDATE()
	local specIndex = GetSpecialization()
	local specID = specIndex and GetSpecializationInfo(specIndex)
	self.specDispel = specID and specDispel[specID] or nil
    if self.active and self.frames then
        for frame in pairs(self.frames) do
            if SafeFrame(frame) and frame:IsVisible() and frame.BigDebuffs and frame.optionTable and frame.debuffFrames then
                if type(CompactUnitFrame_UpdateDebuffs) == "function" then CompactUnitFrame_UpdateDebuffs(frame) else self:ShowBigDebuffs(frame) end
                if frame.buffFrames and CompactUnitFrame_UpdateBuffs then CompactUnitFrame_UpdateBuffs(frame) end
            end
        end
    end
end

function BigDebuffs:PLAYER_REGEN_DISABLED()
	if not self.test then return end
	self:StopTest()
	self:Refresh()
	-- Refresh native auras (no layout edits); stale preview icons must not mask real auras.
	for frame in pairs(self.frames) do
		if type(CompactUnitFrame_UpdateDebuffs) == "function" and SafeFrame(frame) and frame:IsVisible() and frame.optionTable and frame.debuffFrames then
			CompactUnitFrame_UpdateDebuffs(frame)
		end
	end
end
function BigDebuffs:PLAYER_REGEN_ENABLED()
    -- Preserve deferred layout work until the client actually unlocks.
    if InCombatLockdown() then return end
	if self.pendingRaidRefresh or self.pendingUnitFrameRefresh then
		self.pendingRaidRefresh = nil
		self.pendingUnitFrameRefresh = nil
		self:Refresh()
	end
end

local priorityDebuffSet = {}
for i = 1, #BigDebuffs.PriorityDebuffs do
	priorityDebuffSet[BigDebuffs.PriorityDebuffs[i]] = true
end

local function IsPriorityDebuff(id)
	return priorityDebuffSet[id] or false
end

HookIfAvailable("CompactUnitFrame_HideAllDebuffs", HideBigDebuffs)
HookIfAvailable("CompactUnitFrame_HideAllBuffs", HideExtraBuffs)

local function KnowsSpell(id, pet)
    -- Spellbook access is cheap relative to caching stale pet/temporary spells;
    -- keep these checks live, especially after a demon is summoned or dismissed.
    if pet then return not not (IsSpellKnown and IsSpellKnown(id, true)) end
    return not not ((IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)))
end
function BigDebuffs:IsDispellable(dispelType, unit)
    if not dispelType then return false end
    local selfUnit = unit and UnitIsUnit(unit, "player")
    if unit and not selfUnit and UnitCanAssist and not UnitCanAssist("player", unit) then return false end
    local rule = self.specDispel and self.specDispel[dispelType]
    if type(rule) == "function" then rule = rule() end
    if rule and (self.specDispel ~= specDispel[577] and self.specDispel ~= specDispel[581] or selfUnit) then return true end
    -- Reverse Magic is proximity limited; do not claim remote ally dispels.
    if dispelType == "Magic" and (KnowsSpell(89808, true) or KnowsSpell(119905) or KnowsSpell(32375)) then return true end
    if not selfUnit then return false end
    if (dispelType == "Magic" or dispelType == "Curse" or dispelType == "Poison" or dispelType == "Disease") and KnowsSpell(20594) then return true end
    if dispelType == "Magic" and KnowsSpell(31224) then return true end
    return false
end

-- Resolve a displayed aura variant to the parent spell used for options and priority.
-- Invalid/missing parent IDs must never crash live UNIT_AURA events.
local aliasRoots = {}
-- Some catalog entries are settings roots or non-aura effects. The flag is
-- checked on the actual ID, not the resolved root, so valid children still render.
local function IsNonAura(id)
    local spell = BigDebuffs.Spells[id]
    return spell and spell.notAura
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
local plusIceBlock={type="buffs_defensive"}
function BigDebuffs:ResolveSpell(id, unit)
    local actual = self.Spells[id]
    if not actual then return end
    local root = aliasRoots[id]
    if not root then
        local seen, cursor = {}, id
        while self.Spells[cursor].parent do
            if seen[cursor] then cursor = id; break end
            seen[cursor] = true
            local parent = self.Spells[cursor].parent
            if not self.Spells[parent] then cursor = id; break end
            cursor = parent
        end
        root = cursor
        aliasRoots[id] = root
    end
    local spell = self.Spells[root]
    if root==45438 and PlusIceBlockDefensive(unit) then spell=plusIceBlock end
    local custom = self.db.profile.spells[root]
    return root, spell, type(custom) == "table" and custom or nil
end

function BigDebuffs:GetDebuffSize(id, dispellable, instanceType, resolvedSpell, resolvedCustom)
	if IsNonAura(id) then return end
	local spell, custom = resolvedSpell, resolvedCustom
	if not spell then local _, record, override = self:ResolveSpell(id); spell, custom = record, override end
	local raid = self.db.profile.raidFrames
	if spell and spell.arenaOnly then return end
	if not spell then
		-- PvE: ordinary dispellable auras are important even if not catalogued.
		if dispellable and not instanceType then local _, kind = IsInInstance() instanceType = kind end
		if dispellable and (instanceType == "raid" or instanceType == "party") and raid.pve > 0 then
			return raid.pve
		end
		return
	end

	local category = spell.type
	if not category or not raid[category] then return end
	if custom and custom.raidFrames == 0 then return end
	if spell.noraidFrames and not (custom and custom.raidFrames == 1) then return end
	if custom and custom.size ~= nil then
		return custom.size > 0 and custom.size or nil
	end

	if dispellable and not instanceType then local _, kind = IsInInstance() instanceType = kind end
	if dispellable and (instanceType == "raid" or instanceType == "party") and raid.pve > 0 then
		return raid.pve
	end
	local dispellableSize = raid.dispellable[category]
	if dispellable and dispellableSize and dispellableSize > 0 then return dispellableSize end
	if raid[category] > 0 then return raid[category] end
end

function BigDebuffs:GetDebuffPriority(id)
	if IsNonAura(id) then return 0 end
	local _, spell, custom = self:ResolveSpell(id)
	if not spell then return 0 end
	return (custom and custom.priority) or self.db.profile.priority[spell.type] or 0
end

function BigDebuffs:GetAuraPriority(id, arena, unit)
	if IsNonAura(id) then return end
	local _, spell, custom = self:ResolveSpell(id, unit)
	if not spell or (spell.arenaOnly and not arena) or not self.db.profile.unitFrames[spell.type] then return end
	if custom and custom.unitFrames == 0 then return end
	if spell.nounitFrames and not (custom and custom.unitFrames == 1) then return end
	return (custom and custom.priority) or self.db.profile.priority[spell.type] or 0
end

-- Copy this function to check for testing mode
local function CompactUnitFrame_UtilSetDebuff(debuffFrame, unit, index, filter, isBossAura, isBossBuff, test, selectedInterrupt, guid, now)
	local UnitDebuff = test and UnitDebuffTest or UnitDebuff
    guid, now = guid or UnitGUID(unit), now or GetTime()
	-- make sure you are using the correct index here!
	--isBossAura says make this look large.
	--isBossBuff looks in HELPFULL auras otherwise it looks in HARMFULL ones
	local name, rank, icon, count, debuffType, duration, expirationTime, unitCaster, canStealOrPurge, shouldConsolidate, spellId;

	if index == -1 then
		-- it's an interrupt
		local spell = selectedInterrupt or BigDebuffs.units[guid]
		if not spell or not AuraTime(spell.expires) or spell.expires <= now then debuffFrame:Hide() return end
		spellId = spell.spellId
		icon = GetSpellTexture(spellId)
		count = 1
		duration = spell.duration or BigDebuffs.Spells[spellId].duration
		expirationTime = spell.expires
	else
		if (isBossBuff) then
			name, rank, icon, count, debuffType, duration, expirationTime, unitCaster, canStealOrPurge, shouldConsolidate, spellId = UnitBuff(unit, index, filter, guid);
		else
			name, rank, icon, count, debuffType, duration, expirationTime, unitCaster, canStealOrPurge, shouldConsolidate, spellId = UnitDebuff(unit, index, filter, guid);
		end
	end

	if not icon or not debuffFrame.icon or not debuffFrame.cooldown or not debuffFrame.count or not debuffFrame.border then debuffFrame:Hide() return end
	debuffFrame.filter = filter;
	if debuffFrame.bdTooltip then
		if TooltipSafe() and GameTooltip:IsOwned(debuffFrame) and (debuffFrame.bdSpellID ~= spellId or debuffFrame.bdGUID ~= guid or debuffFrame:GetID() ~= index) then GameTooltip:Hide() end
        debuffFrame.bdSpellID, debuffFrame.bdInterrupt, debuffFrame.bdGUID = spellId, index == -1, guid
		debuffFrame.bdTestAura = test and true or nil
	end
	if not debuffFrame.bdTooltip or debuffFrame.bdLastTexture ~= icon then
        debuffFrame.icon:SetTexture(icon); debuffFrame.bdLastTexture = icon
    end
	if debuffFrame.bdTooltip and debuffFrame.icon.SetTexCoord then debuffFrame.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
	if ( (count or 0) > 1 ) then
		local countText = count;
		if ( count >= 10 ) then
			countText = BUFF_STACKS_OVERFLOW or "9+";
		end
		debuffFrame.count:Show();
		debuffFrame.count:SetText(countText);
	else
		debuffFrame.count:Hide();
	end
	debuffFrame:SetID(index);
	if AuraTime(expirationTime) and expirationTime > now and AuraTime(duration) and duration > 0 then
		local startTime = expirationTime - duration;
		if not debuffFrame.bdTooltip or debuffFrame.bdExpires ~= expirationTime or debuffFrame.bdDuration ~= duration or debuffFrame.bdCooldownSpell ~= spellId or debuffFrame.bdCooldownGUID ~= guid then
			debuffFrame.cooldown:SetCooldown(startTime, duration);
			if debuffFrame.bdTooltip then
				SetCountdown(debuffFrame.cooldown, BigDebuffs.db.profile.raidFrames)
				debuffFrame.bdExpires, debuffFrame.bdDuration = expirationTime, duration
                debuffFrame.bdCooldownSpell, debuffFrame.bdCooldownGUID = spellId, guid
			end
		end
		if debuffFrame.bdTooltip and CountdownChanged(debuffFrame.cooldown, BigDebuffs.db.profile.raidFrames) then
            SetCountdown(debuffFrame.cooldown, BigDebuffs.db.profile.raidFrames)
        end
        debuffFrame.cooldown:Show();
	else
		debuffFrame.cooldown:Hide();
		if debuffFrame.bdTooltip then debuffFrame.bdExpires, debuffFrame.bdDuration = nil, nil end
	end

	local color = DebuffTypeColor and (DebuffTypeColor[debuffType] or DebuffTypeColor["none"]);
	if color then debuffFrame.border:SetVertexColor(color.r, color.g, color.b) end

	debuffFrame.isBossBuff = isBossBuff;
	if ( isBossAura ) then
		debuffFrame:SetSize(debuffFrame.baseSize + BOSS_DEBUFF_SIZE_INCREASE, debuffFrame.baseSize + BOSS_DEBUFF_SIZE_INCREASE);
	else
		debuffFrame:SetSize(debuffFrame.baseSize, debuffFrame.baseSize);
	end

	if debuffFrame.bdTooltip then
		SetIconHighlight(debuffFrame, BigDebuffs.db.profile.raidFrames.iconHighlight, spellId, false)
	end
	debuffFrame:Show();
end

local warningRanks = {}
for i = 1, #BigDebuffs.WarningDebuffs do warningRanks[BigDebuffs.WarningDebuffs[i]] = i end
local function SortDebuffs(a, b)
	if a[4] ~= b[4] then return a[4] > b[4] end
	if a[2] ~= b[2] then return a[2] > b[2] end
	if a[3] ~= b[3] then return a[3] < b[3] end
	return a[1] < b[1]
end
local function AddCandidate(list, pool, index, size, duration, priority)
	local n = #list + 1
	local entry = pool[n]
	if not entry then entry = {} pool[n] = entry end
	entry[1], entry[2], entry[3], entry[4] = index, size, duration, priority
	list[n] = entry
end
function BigDebuffs:ShowBigDebuffs(frame)
    if not self.active or not SafeFrame(frame) then return end
    WithAuraBatch(self.RenderRaidDebuffs, self, frame)
end

function BigDebuffs:RenderRaidDebuffs(frame)
	if not self.active or not SafeFrame(frame) then return end
	local raid = self.db.profile.raidFrames
	if not raid.enabled or not self:ShowInRaids() or not frame.debuffFrames or not frame.BigDebuffs or not frame.displayedUnit or
		not UnitIsPlayer(frame.displayedUnit) or not frame.optionTable or not frame.optionTable.displayDebuffs then
		HideBigDebuffs(frame)
		return
	end
	local UnitDebuff = self.test and UnitDebuffTest or UnitDebuff
	local unit = frame.displayedUnit
    local guid = UnitGUID(unit)
	if not self.test and (not guid or (UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)) or
		(UnitIsConnected and not UnitIsConnected(unit))) then HideBigDebuffs(frame) return end
	local list = frame.bdCandidates
	if not list then list = {} frame.bdCandidates = list frame.bdCandidatePool = {} end
	wipe(list)
	local pool = frame.bdCandidatePool
	local big, warning, warningOrder
	local now = GetTime()
	local _, instanceType = IsInInstance()
	local redirect = raid.redirectBliz or (raid.anchor == "INNER" and not raid.hideBliz)
	for i = 1, 40 do
		local name,_,texture,_, dispelType, _, expires, caster, _,_, id = UnitDebuff(unit, i, nil, guid)
		if not name then break end
		if id and id~=386071 and texture and (expires == nil or (AuraTime(expires) and (expires == 0 or expires > now))) and
			(self.test or not CompactUnitFrame_UtilIsBossAura or not CompactUnitFrame_UtilIsBossAura(unit, i, nil, false)) then
			local friendlySmokeBomb = id == 212183 and caster and (UnitReaction("player", caster) or 0) > 4
			local dispellable = self:IsDispellable(dispelType, unit)
			local _, record, custom = self:ResolveSpell(id)
			local size = self:GetDebuffSize(id, dispellable, instanceType, record, custom)
            local excluded = IsNonAura(id) or (custom and (custom.raidFrames == 0 or custom.size == 0)) or (record and (record.arenaOnly or (record.noraidFrames and not (custom and custom.raidFrames == 1))))
            if size and not friendlySmokeBomb then
				big = true
				AddCandidate(list, pool, i, size, expires and expires > 0 and expires - now or math.huge, (custom and custom.priority) or (record and self.db.profile.priority[record.type]) or 0)
            elseif IsPriorityDebuff(id) and not excluded and not friendlySmokeBomb and raid.default > 0 then
                -- Preserve author's priority-only effects even when native icons are hidden.
                -- For an external layout leave a visible native copy alone.
                local nativeShown
                if not raid.hideBliz and not redirect then
                    for _, button in ipairs(frame.debuffFrames) do
                        local index = button.GetID and button:GetID()
                        if button:IsShown() and index and index > 0 and select(11, UnitDebuff(unit, index, button.filter, guid)) == id then
                            nativeShown = true; break
                        end
                    end
                end
                if not nativeShown then AddCandidate(list, pool, i, raid.default, 0, 1) end
			elseif redirect and not excluded and not friendlySmokeBomb and raid.default > 0 and
				(not frame.optionTable.displayOnlyDispellableDebuffs or dispellable) and
				(self.test or ((IsPriorityDebuff(id) or (CompactUnitFrame_UtilShouldDisplayDebuff and CompactUnitFrame_UtilShouldDisplayDebuff(unit, i, nil))) and (not CompactUnitFrame_UtilIsBossAura or not CompactUnitFrame_UtilIsBossAura(unit, i, nil, false)))) then
				AddCandidate(list, pool, i, raid.default, 0, IsPriorityDebuff(id) and 1 or 0)
			end
			local rank = warningRanks[id]
			if rank and raid.warningList[id] and not excluded and not friendlySmokeBomb and (not warningOrder or rank < warningOrder) then
				warningOrder, warning = rank, i
			end
		end
	end
	local interrupt, interruptPriority, interruptSize
    if not self.test then interrupt, interruptPriority, interruptSize = self:GetVisibleInterrupt(guid, self.GetDebuffPriority, true) end
    if interrupt then big = true; AddCandidate(list, pool, -1, interruptSize, 0, interruptPriority) end
	local warningSize
	if big and warning and raid.warning > 0 then
		warningSize = raid.warning
		for i = 1, #list do
			if list[i][1] == warning then
				if #list == 1 then warningSize = nil else table.remove(list, i) end
				break
			end
		end
	end
	local index = 1
	local max = math.min(raid.maxDebuffs, math.max(0, #frame.BigDebuffs - 1))
	if max > 0 and (#list > 0 or warningSize) then
		table.sort(list, SortDebuffs)
        if raid.hideBliz or raid.anchor == "INNER" or raid.redirectBliz then
            -- With redirect only, never discard native auras that did not fit the custom limit.
            local shown = frame.bdShownAuraIDs or {}; frame.bdShownAuraIDs = shown; wipe(shown)
            for i = 1, math.min(#list, max) do
                local auraIndex = list[i][1]
                if auraIndex > 0 then
                    local id = select(11, UnitDebuff(unit, auraIndex, nil, guid))
                    if id then shown[id] = (shown[id] or 0) + 1 end
                end
            end
            if warningSize then local id = select(11, UnitDebuff(unit, warning, nil, guid)); if id then shown[id] = (shown[id] or 0) + 1 end end
            for i = 1, #frame.debuffFrames do
                local native = frame.debuffFrames[i]
                local index = native.GetID and native:GetID()
                if self.test then native:Hide()
                elseif native:IsShown() and index and index > 0 and not native.isBossBuff and
                    (not CompactUnitFrame_UtilIsBossAura or not CompactUnitFrame_UtilIsBossAura(unit, index, native.filter, false)) then
                    local id = select(11, UnitDebuff(unit, index, native.filter, guid))
                    if raid.hideBliz or (id and shown[id] and shown[id] > 0) then
                        native:Hide()
                        if id and shown[id] then shown[id] = shown[id] - 1 end
                    end
                end
            end
        end
		local height = frame:GetHeight() * 0.01
		for i = 1, math.min(#list, max) do
			local entry, button = list[i], frame.BigDebuffs[index]
			button.baseSize = height * entry[2]
			CompactUnitFrame_UtilSetDebuff(button, unit, entry[1], nil, false, false, self.test, interrupt, guid, now)
			index = index + 1
		end
		if warningSize and frame.BigDebuffs[index] then
			local button = frame.BigDebuffs[index]
			button.baseSize = height * warningSize
			CompactUnitFrame_UtilSetDebuff(button, unit, warning, nil, false, false, self.test, nil, guid, now)
			index = index + 1
		end
	end
	for i = index, #frame.BigDebuffs do HideIconHighlight(frame.BigDebuffs[i]); frame.BigDebuffs[i]:Hide() end
end

-- Blizzard already renders its own auras. Only update BigDebuffs-owned buttons in the post-hook.
HookIfAvailable("CompactUnitFrame_UpdateDebuffs", function(frame)
	if not BigDebuffs.active or not SafeFrame(frame) then return end
	if not BigDebuffs.frames[frame] then return end
	BigDebuffs:ShowBigDebuffs(frame)
end)

function BigDebuffs:IsPriorityBigDebuff(id)
	local _, spell = self:ResolveSpell(id)
	return spell and spell.priority
end

-- sArena owns CC on arena portraits. Fall back to the original BigDebuffs
-- behavior when sArena is not installed/initialized or is not displaying this unit.
local function ArenaPortraitIdentityMatches(unit, owner)
    if owner.unit and owner.unit ~= unit then return false end
    local guid = UnitGUID(unit)
    return not guid or not owner.opponentGUID or guid == owner.opponentGUID
end
local function ArenaControlOwner(unit)
    if unitKeys[unit] ~= "arena" then return end
    local owner = _G[anchors.sArena.units[unit]]
    if SafeFrame(owner) and SafeFrame(owner.ClassIcon) and owner:IsVisible() and
        owner.ClassIcon:IsVisible() and owner.parent and owner.parent.db and
        type(owner.IsPortraitControlSpell) == "function" and ArenaPortraitIdentityMatches(unit, owner) then return owner end
end
local function ArenaControlActive(owner)
    local id = owner and owner.currentAuraSpellID
    if not id or not owner:IsPortraitControlSpell(id) then return false end
    local duration = owner.currentAuraDuration or 0
    return duration == 0 or (owner.currentAuraStartTime or 0) + duration > GetTime()
end
function BigDebuffs:OnSArenaPortraitChanged(unit, owner)
    if not self.active or not unit or unitKeys[unit] ~= "arena" or
        not owner or owner ~= _G[anchors.sArena.units[unit]] or
        not ArenaPortraitIdentityMatches(unit, owner) then return end
    self:UNIT_AURA(unit)
end

function BigDebuffs:UNIT_AURA(unit)
	if not self.active or not unitKeys[unit] then return end
	local config = self.db.profile.unitFrames[unitKeys[unit]]
	if not self.db.profile.unitFrames.enabled or not config or not config.enabled then
		HideUnitFrame(self.UnitFrames[unit])
		return
	end

	if not self.UnitFrames[unit] then self:AttachUnitFrame(unit) end

	local frame = self.UnitFrames[unit]
	if not frame then return end
    -- sArena can enter its test mode or change layout after BigDebuffs has attached.
    -- Reuse the existing event path; never change anchor geometry in combat.
    if config.anchor == "auto" and unitKeys[unit] == "arena" and not InCombatLockdown() then
        local name = anchors.sArena.units[unit]
        local portrait, owner, noPortrait = GetAnchor.sArena(name)
        if SafeFrame(portrait) and (not portrait.IsVisible or portrait:IsVisible()) and AnchorMatches(portrait, owner, unit) then
            local round = not not (owner and owner.classMaskAttached)
            if frame.anchor ~= portrait or (not noPortrait and frame.bdFittedPortrait and frame.bdPortraitRound ~= round) then
                self:AttachUnitFrame(unit)
            end
        end
    end
	local stale = frame.bdMissingAnchor or (frame.anchor and (not SafeFrame(frame.anchor) or
        (config.anchor == "auto" and not AnchorMatches(frame.anchor, frame.parent, unit))))
    if stale or (config.anchor == "auto" and frame.anchor and frame.anchor.IsVisible and not frame.anchor:IsVisible()) then
        if not InCombatLockdown() and UnitGUID(unit) then self:AttachUnitFrame(unit) end
        if frame.bdMissingAnchor or (frame.anchor and (not SafeFrame(frame.anchor) or
            (config.anchor == "auto" and not AnchorMatches(frame.anchor, frame.parent, unit)))) then
            self.pendingUnitFrameRefresh = true; HideUnitFrame(frame) return
        end
    end
	if not self.test and not UnitGUID(unit) then HideUnitFrame(frame) return end
	if config.anchor == "auto" and ((not self.test and not UnitGUID(unit)) or not frame.anchor or (frame.anchor.IsVisible and not frame.anchor:IsVisible())) then
		HideUnitFrame(frame) return
	end
    local owner = ArenaControlOwner(unit)
    if owner then
        local mode = type(owner.GetPortraitAuraMode) == "function" and owner:GetPortraitAuraMode() or "auto"
        local shared = frame.bdFittedPortrait and frame.bdArenaPortrait and frame.parent == owner
        -- Explicit modes give sArena exclusive use of its portrait. Separate BigDebuffs icons remain independent.
        if shared and (mode == "all" or mode == "cc" or (mode == "auto" and ArenaControlActive(owner))) then
            HideUnitFrame(frame)
            return
        end
        self:UpdateAuraIcon(unit, frame, self.db.profile.unitFrames, function(addon, id)
            -- No active sArena control owns this portrait here. Allow the
            -- normal BigDebuffs fallback (including confirmed channel lockouts).
            return addon:GetAuraPriority(id, true, unit)
        end)
    else
        local _, kind = IsInInstance()
        local arena = kind == "arena"
        self:UpdateAuraIcon(unit, frame, self.db.profile.unitFrames, function(addon, id)
            return addon:GetAuraPriority(id, arena, unit)
        end)
    end
end

function BigDebuffs:UpdateAuraIcon(unit, frame, config, priorityFor, auraSide)
    WithAuraBatch(self.RenderAuraIcon, self, unit, frame, config, priorityFor, auraSide)
end
-- v6.4 portrait selection: category priority first, then author-marked effects,
-- no-duration effects and longer remaining time, in aura scan order.
local function PreferAura(icon, p, priority, preferred, expires, oldExpires)
    if not icon or p > priority then return true end
    if p < priority then return false end
    return preferred or expires == 0 or expires > (oldExpires or 0)
end
function BigDebuffs:RenderAuraIcon(unit, frame, config, priorityFor, auraSide)
	local guid = UnitGUID(unit)
	local testing = self.test and (not frame.bdNameplate or (guid and guid == UnitGUID("target")))
	if not testing and (not guid or (UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)) or
		(UnitIsPlayer(unit) and UnitIsConnected and not UnitIsConnected(unit))) then HideUnitFrame(frame) return end

	local now = GetTime()
	local left, priority, duration, expires, icon, debuff, buff, interrupt, auraID = 0, 0
	    local selectedCaster

	if testing then
		local slot = unitSlots[unit] or tonumber(unit:match("%d+$")) or 1
		local n = #TestIcons
		if n == 0 then HideUnitFrame(frame) return end
		local period = 8 + (slot % 6) * 2
		local cycle = math.floor(math.max(0, now - self.testStarted) / period)
		for offset = 0, n - 1 do
			local row = TestIcons[(slot + cycle + offset - 1) % n + 1]
			if (not auraSide or (auraSide == "buff" and row[5]) or (auraSide == "debuff" and not row[5])) and priorityFor(self, row[1], unit) ~= nil then
				auraID, icon, buff, debuff, duration, expires = row[1], row[2], row[5], 1, period, self.testStarted + (cycle + 1) * period
				break
			end
		end
	else
	local scanDebuffs, scanBuffs = auraSide ~= "buff", auraSide ~= "debuff"
	for i = 1, 40 do
		-- In dual mode each list is read only by its own icon.
		if scanDebuffs then
		-- Check debuffs
		local name, _, n, _, _, d, e, caster, _, _, id = UnitDebuff(unit, i, nil, guid)
		if not name then scanDebuffs = false end
		if name and id then
			if id~=386071 and self.Spells[id] then
				local friendlySmokeBomb = id == 212183 and caster and (UnitReaction("player", caster) or 0) > 4
				local p = priorityFor(self, id, unit)
				if p and p >= priority and n and not friendlySmokeBomb and (e == nil or (AuraTime(e) and (e == 0 or e > now))) then
					e = e or 0
					local preferred = not not self:IsPriorityBigDebuff(id)
					if PreferAura(icon, p, priority, preferred, e, expires) then
						left = e - now
						duration = d
						debuff = i
						auraID = id
						priority = p
						expires = e
						icon = n
						buff = nil
						interrupt = nil
					end
				end
			end
		end

		end
		if scanBuffs then
		-- Check buffs
		local name, _, n, _, _, d, e, caster, _, _, id = UnitBuff(unit, i, nil, guid)
		if not name then scanBuffs = false end
		if name and id and id ~= 212365 then
			if id~=386071 and self.Spells[id] then
				local p = priorityFor(self, id, unit)
				if p and p >= priority and n and (e == nil or (AuraTime(e) and (e == 0 or e > now))) then
					e = e or 0
					local preferred = not not self:IsPriorityBigDebuff(id)
					if PreferAura(icon, p, priority, preferred, e, expires) then
						left = e - now
						duration = d
						debuff = i
						auraID = id
						priority = p
						expires = e
						icon = n
						buff = true
                        selectedCaster = caster
						interrupt = nil
					end
				end
			end
		end
		end
		if not scanDebuffs and not scanBuffs then break end
	end

	-- Check for interrupt
	local spell, p
    if auraSide ~= "buff" then spell, p = self:GetVisibleInterrupt(guid, priorityFor) end
    if spell then
        local spellId = spell.spellId
		local texture = GetSpellTexture(spellId)
		if p and texture and (not icon or p >= priority) then
			priority = p
			left = spell.expires - now
			duration = spell.duration
			debuff = spellId
			auraID = spellId
			expires = spell.expires
			icon = texture
			buff = nil
			interrupt = spellId
		end		
	end
	end -- live aura scan

	if debuff and icon then
        if buff and not testing then duration, expires = TotemTime(auraID, duration, expires, selectedCaster, unit, now) end
		local tooltipChanged = (frame.current ~= icon or frame.buff ~= buff or
			frame.interrupt ~= interrupt or frame:GetID() ~= debuff or frame.auraID ~= auraID or frame.currentGUID ~= guid)
		local hasCooldown = AuraTime(duration) and duration > 0 and AuraTime(expires) and expires > now
		if not hasCooldown then duration = 0 end

        if frame.current ~= icon or frame.bdPortraitStyle ~= not not frame.bdPortraitRound then
            frame.bdPortraitStyle = not not frame.bdPortraitRound
            local art = frame.bdPortraitArt or frame.icon
            art:SetTexCoord(0, 1, 0, 1)
            if frame.bdPortraitRound then
                if frame.bdPortraitArtState and frame.bdPortraitArtState.mask then
                    art:SetTexture(icon)
                else
                    SetPortraitToTexture(art, icon)
                end
            else
                art:SetTexture(icon)
            end
        end
        if frame.bdPortraitArt then frame.icon:Hide(); frame.bdPortraitArt:Show() end

		if hasCooldown then
			if frame.cdExpires ~= expires or frame.cdDuration ~= duration or frame.currentGUID ~= guid or frame.auraID ~= auraID then
				frame.cooldown:SetCooldown(expires - duration, duration)
				SetCountdown(frame.cooldown, config)
				frame.cdExpires, frame.cdDuration = expires, duration
			end
			if CountdownChanged(frame.cooldown, config) then SetCountdown(frame.cooldown, config) end
            frame.cooldown:Show()
		else
			frame.cooldown:Hide()
			frame.cdExpires, frame.cdDuration = nil, nil
		end
		local highlight = frame.bdNameplate and config.iconHighlight or
			(not frame.bdNameplate and unitKeys[unit] == "party" and self.db.profile.raidFrames.iconHighlight)
		SetIconHighlight(frame, highlight, auraID, buff)
		frame:SetID(debuff)
		frame.buff, frame.interrupt, frame.current = buff, interrupt, icon
		frame.auraID, frame.currentGUID, frame.bdTestAura = auraID, guid, testing and true or nil
		frame:Show()
        SyncArenaPortraitCooldown(frame)
		if RoundSwipe and frame.roundPortrait then
			if hasCooldown then RoundSwipe.Update(frame) else RoundSwipe.Stop(frame) end
		end
		if not config.tooltips and TooltipSafe() and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        SetTooltipPolling(frame, config.tooltips)

		if tooltipChanged and TooltipSafe() and GameTooltip:IsOwned(frame) then
			GameTooltip:Hide()
			self:UpdateUnitTooltip(frame, true)
		end
	else
		HideUnitFrame(frame)
	end
end

function BigDebuffs:UpdateChangedUnit(unit)
	local frame = self.UnitFrames[unit]
	if frame and not InCombatLockdown() and (frame.bdMissingAnchor or frame.bdPreviewFallback or self.test) then
		HideUnitFrame(frame)
		self:AttachUnitFrame(unit)
	end
	self:UNIT_AURA(unit)
end
function BigDebuffs:PLAYER_FOCUS_CHANGED()
	self:UpdateChangedUnit("focus")
end
function BigDebuffs:PLAYER_TARGET_CHANGED()
	self:UpdateChangedUnit("target")
	if self.test then
		local guid = UnitGUID("target")
		for unit, f in pairs(self.Nameplates) do
			if f.bdTestAura or (f.bdSecond and f.bdSecond.bdTestAura) or (guid and UnitGUID(unit) == guid) then self:UNIT_AURA_NAMEPLATE(unit) end
		end
	end
end
function BigDebuffs:UNIT_PET(_, unit)
	if unit == "player" then self:UpdateChangedUnit("pet") end
end

-- Show extra buffs
-- Leave native frame.maxBuffs untouched; fill only the three owned extra slots.
HookIfAvailable("CompactUnitFrame_UpdateBuffs", function(frame)
	if not BigDebuffs.active or not SafeFrame(frame) then return end
	if type(CompactUnitFrame_UtilShouldDisplayBuff) ~= "function" or type(CompactUnitFrame_UtilIsBossAura) ~= "function" or type(CompactUnitFrame_UtilSetBuff) ~= "function" then HideExtraBuffs(frame) return end
	if not frame.displayedUnit or not UnitIsPlayer(frame.displayedUnit) then
		HideExtraBuffs(frame)
		return
	end	
	
    local raid = BigDebuffs.db.profile.raidFrames
    if not raid.enabled or not BigDebuffs:ShowInRaids() or not (raid.increaseBuffs or raid.showAllClassBuffs) or
        not frame.buffFrames or not frame.bdExtraBuffs or not frame.optionTable or frame.maxBuffs ~= 3 or not frame.optionTable.displayBuffs then
        HideExtraBuffs(frame) return
    end
    local unit = frame.displayedUnit
    local guid = UnitGUID(unit)
    if not guid or (UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)) or (UnitIsConnected and not UnitIsConnected(unit)) then HideExtraBuffs(frame) return end
    local now = GetTime()
    local candidates = frame.bdBuffCandidates or {}; frame.bdBuffCandidates = candidates; wipe(candidates)
    local pool = frame.bdBuffCandidatePool or {}; frame.bdBuffCandidatePool = pool
    local nativeCount = 0
    local visibilityContext, visibilityCache
    -- Reconstruct the native three slots using the same Blizzard predicates.
    -- Index is unique within the helpful list, unlike a spell ID with multiple casters.
    for i = 1, 40 do
        local name, _, texture, _, _, duration, expires, caster, _, _, id, canApply = UnitBuff(unit, i, nil, guid)
        if not name then break end
        local boss = CompactUnitFrame_UtilIsBossAura(unit, i, nil, true)
        if not boss then
            local normal = CompactUnitFrame_UtilShouldDisplayBuff(unit, i, nil)
            if normal and nativeCount < 3 then
                nativeCount = nativeCount + 1
            elseif id~=386071 and texture and (expires == nil or (AuraTime(expires) and (expires == 0 or expires > now))) then
                local _, record, custom = BigDebuffs:ResolveSpell(id, unit)
                local allowed = not IsNonAura(id) and not (custom and custom.raidFrames == 0) and not (record and record.noraidFrames and not (custom and custom.raidFrames == 1))
                local priority
                if raid.showAllClassBuffs and record and allowed and not record.arenaOnly then
                    priority = (custom and custom.priority) or BigDebuffs.db.profile.priority[record.type] or 0
                elseif normal and raid.increaseBuffs and allowed then
                    priority = 0
                elseif raid.showAllClassBuffs and allowed and id and canApply and SpellGetVisibilityInfo and SpellIsSelfBuff and UnitAffectingCombat then
                    if not visibilityCache then
                        visibilityCache = frame.bdBuffVisibilityCache or {}
                        frame.bdBuffVisibilityCache = visibilityCache
                        wipe(visibilityCache)
                        visibilityContext = UnitAffectingCombat("player") and "RAID_INCOMBAT" or "RAID_OUTOFCOMBAT"
                    end
                    local visible = visibilityCache[id]
                    if visible == nil then
                        local customVis, mine, spec = SpellGetVisibilityInfo(id, visibilityContext)
                        visible = not not ((customVis and (spec or mine)) or (not customVis and not SpellIsSelfBuff(id)))
                        visibilityCache[id] = visible
                    end
                    if visible then priority = -1 end
                end
                if priority ~= nil then
                    local slot = #candidates + 1
                    local row = pool[slot] or {}; pool[slot] = row
                    row[1], row[2], row[3], row[4], row[5], row[6], row[7] = i, priority, expires or 0, duration, expires, caster, id
                    candidates[slot] = row
                end
            end
        end
    end
    table.sort(candidates, function(a,b)
        if a[2] ~= b[2] then return a[2] > b[2] end
        if a[3] ~= b[3] then return a[3] > b[3] end
        return a[1] < b[1]
    end)
    for slot = 4, MAX_BUFFS do
        local button, row = frame.bdExtraBuffs[slot], candidates[slot-3]
        if button then
            if row then
                CompactUnitFrame_UtilSetBuff(button, unit, row[1], nil)
                local d, e, caster, id = row[4], row[5], row[6], row[7]
                if button.cooldown then
                    d,e = TotemTime(id,d,e,caster,unit,now)
                    if AuraTime(d) and d>0 and AuraTime(e) and e>now then
                        button.cooldown:SetCooldown(e-d,d); SetCountdown(button.cooldown,raid); button.cooldown:Show()
                    else button.cooldown:Hide() end
                end
            else button:Hide() end
        end
    end
end)


-- Legion nameplates: use the original BigDebuffs anchor detection logic so
-- icons keep the same placement and visual behavior as upstream 9.2.7, while
-- still using our owned pooled frames and Legion-safe refresh rules.
local GetNameplateAnchor = {
	ElvUINameplates = function(frame)
		if SafeFrame(frame.unitFrame) and SafeFrame(frame.unitFrame.Health) and frame.unitFrame.Health.IsShown and frame.unitFrame.Health:IsShown() then
			return frame.unitFrame.Health, frame.unitFrame
		elseif SafeFrame(frame.unitFrame) then
			return frame.unitFrame, frame.unitFrame
		end
	end,
	KuiNameplate = function(frame)
		if SafeFrame(frame.kui) and SafeFrame(frame.kui.HealthBar) and frame.kui.HealthBar.IsShown and frame.kui.HealthBar:IsShown() then
			return frame.kui.HealthBar, frame.kui
		elseif SafeFrame(frame.kui) and SafeFrame(frame.kui.NameText) and frame.kui.NameText.IsShown and frame.kui.NameText:IsShown() then
			return frame.kui.NameText, frame.kui
		elseif SafeFrame(frame.kui) then
			return frame.kui, frame.kui
		end
	end,
	Plater = function(frame)
		if SafeFrame(frame.unitFrame) and SafeFrame(frame.unitFrame.healthBar) and frame.unitFrame.healthBar.IsShown and frame.unitFrame.healthBar:IsShown() then
			return frame.unitFrame.healthBar, frame.unitFrame
		elseif SafeFrame(frame.unitFrame) and SafeFrame(frame.unitFrame.ActorNameSpecial) and frame.unitFrame.ActorNameSpecial.IsShown and frame.unitFrame.ActorNameSpecial:IsShown() then
			return frame.unitFrame.ActorNameSpecial, frame.unitFrame
		elseif SafeFrame(frame.unitFrame) then
			return frame.unitFrame, frame.unitFrame
		end
	end,
	NeatPlates = function(frame)
		if SafeFrame(frame.carrier) and SafeFrame(frame.extended) and frame.extended.bars and frame.carrier.IsShown and frame.carrier:IsShown() then
			return frame.extended.bars.healthbar, frame.extended
		end
	end,
	ThreatPlates = function(frame)
		local tp_frame = frame.TPFrame
		if SafeFrame(tp_frame) then
			local visual = tp_frame.visual
			if visual and SafeFrame(visual.healthbar) and visual.healthbar.IsShown and visual.healthbar:IsShown() then
				return visual.healthbar, tp_frame
			elseif visual and SafeFrame(visual.name) and visual.name.IsShown and visual.name:IsShown() then
				return visual.name, tp_frame
			else
				return tp_frame, tp_frame
			end
		end
	end,
	TidyPlates = function(frame)
		if SafeFrame(frame.carrier) and SafeFrame(frame.extended) and frame.extended.bars and frame.carrier.IsShown and frame.carrier:IsShown() then
			return frame.extended.bars.healthbar, frame.extended
		end
	end,
	oUF = function(frame)
		if SafeFrame(frame.unitFrame) and frame.unitFrame.Health then
			return frame.unitFrame.Health, frame.unitFrame
		end
	end,
	Blizzard = function(frame)
		if SafeFrame(frame.UnitFrame) and SafeFrame(frame.UnitFrame.healthBar) and frame.UnitFrame.healthBar.IsShown and frame.UnitFrame.healthBar:IsShown() then
			return frame.UnitFrame.healthBar, frame.UnitFrame
		elseif SafeFrame(frame.UnitFrame) and SafeFrame(frame.UnitFrame.name) and frame.UnitFrame.name.IsShown and frame.UnitFrame.name:IsShown() then
			return frame.UnitFrame.name, frame.UnitFrame
		elseif SafeFrame(frame.UnitFrame) then
			return frame.UnitFrame, frame.UnitFrame
		end
	end,
}
local nameplatesAnchors = {
	[1] = {
		used = function() return ElvUI and ElvUI[1] and ElvUI[1].NamePlates and ElvUI[1].NamePlates.Initialized end,
		func = GetNameplateAnchor.ElvUINameplates,
	},
	[2] = {
		used = function() return NDui and NDui[2] and NDui[2].db and NDui[2].db.Nameplate and NDui[2].db.Nameplate.Enable end,
		func = GetNameplateAnchor.ElvUINameplates,
	},
	[3] = { used = function() return KuiNameplates ~= nil end, func = GetNameplateAnchor.KuiNameplate },
	[4] = { used = function() return Plater ~= nil end, func = GetNameplateAnchor.Plater },
	[5] = { used = function() return NeatPlates ~= nil end, func = GetNameplateAnchor.NeatPlates },
	[6] = { used = function() return TidyPlatesThreat ~= nil end, func = GetNameplateAnchor.ThreatPlates },
	[7] = { used = function() return TidyPlates ~= nil end, func = GetNameplateAnchor.TidyPlates },
	[8] = { used = function() return _G.oUF_NamePlateDriver ~= nil end, func = GetNameplateAnchor.oUF },
	[9] = { used = function(frame) return frame and frame.UnitFrame ~= nil end, func = GetNameplateAnchor.Blizzard },
}
local function ResolvePlateAnchor(plate)
	if not SafeFrame(plate) then return end
	for _, entry in ipairs(nameplatesAnchors) do
        local usedOK, used = pcall(entry.used, plate)
		if usedOK and used then
			local ok, anchor, parent = pcall(entry.func, plate)
			if ok and SafeFrame(anchor) and SafeFrame(parent) and parent.GetFrameLevel and anchor.GetHeight then
				-- ncClassPlates hides the native friendly UnitFrame with alpha=0.
				-- Keep the original anchor, but inherit visibility/alpha from the actual
				-- plate instead of that hidden subtree. Never ignore the plate's alpha.
				local unit = plate.namePlateUnitToken or (plate.UnitFrame and SafeFrame(plate.UnitFrame) and plate.UnitFrame.unit)
				if parent == plate.UnitFrame and IsAddOnLoaded("ncClassPlates") and unit
					and UnitIsPlayer(unit) and UnitIsFriend("player", unit) and not UnitIsUnit("player", unit) then
					return anchor, plate
				end
				return anchor, parent
			end
		end
	end
	-- Some Legion nameplate implementations expose no UnitFrame. Only use
	-- the actual plate, never an unrelated frame.
	if not plate.UnitFrame and not plate.unitFrame and not plate.kui and not plate.TPFrame and not plate.extended and plate.GetFrameLevel and plate.GetHeight then return plate, plate end
end
function BigDebuffs:GetNameplatesPriority(id, unit)
	if IsNonAura(id) then return end
	local _, spell, custom = self:ResolveSpell(id, unit)
	if not spell or spell.arenaOnly or not self.db.profile.nameplates[spell.type] then return end
	if custom and custom.nameplates == 0 then return end
	if spell.nonameplates and not (custom and custom.nameplates == 1) then return end
	return (custom and custom.priority) or self.db.profile.priority[spell.type] or 0
end
local function ReleaseSecondPlate(frame)
	local second = frame.bdSecond
	if not second then return end
	HideUnitFrame(second)
	second.unit, second.anchor, second.parent, second.plate = nil, nil, nil, nil
	second:ClearAllPoints()
	if second:GetParent() ~= UIParent then second:SetParent(UIParent) end
end
local function ConfigurePlateIcon(frame, anchor, parent, point, x, y, size, config)
	if frame:GetParent() ~= parent then frame:SetParent(parent) end
	frame:SetFrameLevel(math.max(parent:GetFrameLevel(), anchor.GetFrameLevel and anchor:GetFrameLevel() or 0) + 5)
	frame.cooldown:SetFrameLevel(frame:GetFrameLevel() + 1)
	PlaceIcon(frame, anchor, point, "auto", x, y, size)
	SetCountdown(frame.cooldown, config)
	if frame.cooldown.SetDrawEdge then frame.cooldown:SetDrawEdge(false) end
	if frame.cooldown.SetDrawBling then frame.cooldown:SetDrawBling(false) end
	if frame.cooldown.SetSwipeColor then frame.cooldown:SetSwipeColor(0, 0, 0, 0.6) end
end
function BigDebuffs:DetachNameplate(unit)
	local frame = self.Nameplates[unit]
	if not frame then return end
	self.Nameplates[unit] = nil
	frame:UnregisterEvent("UNIT_AURA")
	ReleaseSecondPlate(frame)
	HideUnitFrame(frame)
	frame.unit, frame.anchor, frame.plate, frame.parent = nil, nil, nil, nil
    frame.bdPlateGUID, frame.bdPlateHostile, frame.bdPlateDual = nil, nil, nil
	frame:ClearAllPoints()
	frame:SetParent(UIParent)
	self.nameplatePool[#self.nameplatePool + 1] = frame
end
function BigDebuffs:NameplateFactionChanged(_, unit)
	if self.nameplateTokens[unit] then self:NAME_PLATE_UNIT_ADDED(nil, unit) end
end
function BigDebuffs:ClearPlateRetries()
    self.plateRetryGeneration = (self.plateRetryGeneration or 0) + 1
	if self.plateRetries then wipe(self.plateRetries) end
	if self.plateRetryDriver then self.plateRetryDriver:Hide() end
end
function BigDebuffs:CancelPlateRetry(unit)
	if self.plateRetries then
		self.plateRetries[unit] = nil
		if not next(self.plateRetries) and self.plateRetryDriver then self.plateRetryDriver:Hide() end
	end
end
function BigDebuffs:QueuePlateRetry(unit, remaining)
	if not self.active or not self.nameplateTokens[unit] then return end
	if remaining and remaining <= 0 then self:CancelPlateRetry(unit) return end
	self.plateRetries = self.plateRetries or {}
	self.plateRetries[unit] = remaining or self.plateRetries[unit] or 8
	if not self.plateRetryDriver then
		local driver = CreateFrame("Frame", nil, UIParent)
		self.plateRetryDriver = driver
		driver:Hide()
		driver:SetScript("OnUpdate", function(f, elapsed)
			f.elapsed = (f.elapsed or 0) + elapsed
			if f.elapsed < 0.25 then return end
			f.elapsed = 0
			if not self.active then self:ClearPlateRetries() return end
            -- Snapshot keys: the native update can cancel or enqueue another retry.
            local batch, generation = {}, self.plateRetryGeneration
            for token, attempts in pairs(self.plateRetries) do batch[#batch+1] = {token, attempts} end
            for _, item in ipairs(batch) do
                if not self.active or self.plateRetryGeneration ~= generation then break end
                local token, attempts = item[1], item[2]
                if self.plateRetries[token] == attempts then
                    if not self.nameplateTokens[token] or attempts <= 0 then self:CancelPlateRetry(token)
                    else
                        local remaining = attempts - 1
                        self.plateRetries[token] = remaining
                        local ok, err = pcall(self.NAME_PLATE_UNIT_ADDED, self, nil, token, remaining)
                        if not ok then
                            -- A failed native update still spends its attempt. Respect cancellation/reset.
                            if self.active and self.plateRetryGeneration == generation and self.nameplateTokens[token] then
                                if self.plateRetries[token] == remaining or self.plateRetries[token] == nil then
                                    if remaining > 0 then self.plateRetries[token] = remaining else self:CancelPlateRetry(token) end
                                end
                            end
                            if type(geterrorhandler) == "function" then
                                local got, handler = pcall(geterrorhandler)
                                if got and type(handler) == "function" then pcall(handler, err) end
                            end
                        end
                    end
                end
            end
			if self.active and next(self.plateRetries) then f:Show() else f:Hide() end
		end)
	end
	self.plateRetryDriver:Show()
end
function BigDebuffs:NAME_PLATE_UNIT_REMOVED(_, unit)
	if not unit then return end
	self:CancelPlateRetry(unit)
	self.nameplateTokens[unit] = nil
	self:DetachNameplate(unit)
end
function BigDebuffs:NAME_PLATE_UNIT_ADDED(_, unit, retryRemaining)
	if not self.active or type(unit) ~= "string" or not unit:match("^nameplate%d+$") or not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return end
	self.nameplateTokens[unit] = true
	local config = self.db.profile.nameplates
	local hostile = UnitCanAttack("player", unit)
	local _, instance = IsInInstance()
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
    local guid = UnitGUID(unit)
	if config.enabled and not guid then
        self:DetachNameplate(unit)
        self:QueuePlateRetry(unit, retryRemaining)
        return
    end
    if not config.enabled or UnitIsUnit("player", unit) or
		(hostile and not config.enemy) or (not hostile and (not config.friendly or instance == "party" or instance == "raid")) or
		(not UnitIsPlayer(unit) and not config.npc) then
		self:CancelPlateRetry(unit)
		self:DetachNameplate(unit)
		return
	end
	if plate and not SafeFrame(plate) then self:CancelPlateRetry(unit) self:DetachNameplate(unit) return end
	local anchor, parent = ResolvePlateAnchor(plate)
	if not SafeFrame(anchor) or not SafeFrame(parent) then
		self:DetachNameplate(unit)
		self:QueuePlateRetry(unit, retryRemaining)
		return
	end
	self:CancelPlateRetry(unit)
	local frame = self.Nameplates[unit]
	if not frame then
		frame = table.remove(self.nameplatePool)
		if not frame then
			self.nameplateSerial = (self.nameplateSerial or 0) + 1
			frame = CreateFrame("Button", "BigDebuffsNameplate" .. self.nameplateSerial, UIParent, "BigDebuffsNameplateTemplate")
			frame.bdNameplate = true
			frame:EnableMouse(false)
			frame:SetScript("OnEvent", function(f)
				if f.unit then self:UNIT_AURA_NAMEPLATE(f.unit) end
			end)
		end
		self.Nameplates[unit] = frame
	end
	if (frame.bdPlateGUID and frame.bdPlateGUID ~= guid) or (frame.currentGUID and frame.currentGUID ~= guid) then
        HideUnitFrame(frame)
        if frame.bdSecond then HideUnitFrame(frame.bdSecond) end
    end
    frame.bdPlateGUID, frame.bdPlateHostile, frame.bdPlateDual = guid, not not hostile, not not config.dualLayout
	frame.unit, frame.anchor, frame.plate, frame.parent = unit, anchor, plate, (parent or plate)
	local layout = not hostile and config.friendlyAnchor.friendlyAnchorEnabled and config.friendlyAnchor or config.enemyAnchor
	local size = math.max(8, tonumber(layout.size) or 40)
	local x, y = tonumber(layout.x) or 0, tonumber(layout.y) or 0
	ConfigurePlateIcon(frame, anchor, frame.parent, config.dualLayout and "RIGHT" or layout.anchor, x, y, size, config)
	if config.dualLayout then
		local second = frame.bdSecond
		if not second then
			second = CreateFrame("Button", frame:GetName() .. "Buff", UIParent, "BigDebuffsNameplateTemplate")
			second.bdNameplate = true
			second:EnableMouse(false)
			frame.bdSecond = second
		end
		if second.currentGUID and second.currentGUID ~= guid then HideUnitFrame(second) end
		second.unit, second.anchor, second.parent, second.plate = unit, anchor, frame.parent, plate
		ConfigurePlateIcon(second, anchor, frame.parent, "LEFT", -x, y, size, config)
	else
		ReleaseSecondPlate(frame)
	end
	frame:UnregisterEvent("UNIT_AURA") -- central GUID dispatcher
    WithAuraBatch(self.UNIT_AURA_NAMEPLATE, self, unit, true)
end
-- Optional notification from SweepyBoop; never allocate/reparent on its callback.
function BigDebuffs:OnSweepyBoopVisibilityChanged(unit, plate)
    local frame = self.Nameplates and self.Nameplates[unit]
    if not self.active or not frame or frame.plate ~= plate then return end
    if SweepyBoopSuppresses(unit, plate) then
        HideUnitFrame(frame)
        if frame.bdSecond then HideUnitFrame(frame.bdSecond) end
    else
        self:UNIT_AURA_NAMEPLATE(unit)
    end
end
function BigDebuffs:UNIT_AURA_NAMEPLATE(unit, attached)
	local frame = self.Nameplates[unit]
	if not frame then return end
	local guid = UnitGUID(unit)
	if not self.active or not self.db.profile.nameplates.enabled or not guid then
		if not guid and self.active and self.db.profile.nameplates.enabled and self.nameplateTokens[unit] then
            self:DetachNameplate(unit)
            self:QueuePlateRetry(unit)
        else self:CancelPlateRetry(unit) self:DetachNameplate(unit) end
		return
	end
	if not attached then
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
		local anchor, parent = ResolvePlateAnchor(plate)
		if not anchor then
			self:NAME_PLATE_UNIT_ADDED(nil, unit)
			return
		end
		if plate ~= frame.plate or anchor ~= frame.anchor or parent ~= frame.parent then
			self:NAME_PLATE_UNIT_ADDED(nil, unit) return
		end
	end
	if not SafeFrame(frame.plate) or not SafeFrame(frame.anchor) or not SafeFrame(frame.parent) then self:DetachNameplate(unit) return end
	local config = self.db.profile.nameplates
	local hostile = UnitCanAttack("player", unit)
	local _, instance = IsInInstance()
	if (hostile and not config.enemy) or (not hostile and (not config.friendly or instance == "party" or instance == "raid"))
		or (not UnitIsPlayer(unit) and not config.npc) or UnitIsUnit("player", unit) then
		self:DetachNameplate(unit)
		return
	end
    -- Binding identity is independent of the displayed aura. A recycled
    -- token may retain the very same physical plate and anchor.
    if not attached and (frame.bdPlateGUID ~= guid or frame.bdPlateHostile ~= not not hostile or frame.bdPlateDual ~= not not config.dualLayout) then
        self:NAME_PLATE_UNIT_ADDED(nil, unit)
        return
    end
    if SweepyBoopSuppresses(unit, frame.plate) then
        HideUnitFrame(frame)
        if frame.bdSecond then HideUnitFrame(frame.bdSecond) end
        return
    end
	if config.dualLayout then
		if not frame.bdSecond or frame.bdSecond.unit ~= unit then self:NAME_PLATE_UNIT_ADDED(nil, unit) return end
        WithAuraBatch(function()
    		self:UpdateAuraIcon(unit, frame, config, self.GetNameplatesPriority, "debuff")
    		self:UpdateAuraIcon(unit, frame.bdSecond, config, self.GetNameplatesPriority, "buff")
        end)
	else
		if frame.bdSecond and frame.bdSecond.unit then ReleaseSecondPlate(frame) end
		self:UpdateAuraIcon(unit, frame, config, self.GetNameplatesPriority)
	end
end
function BigDebuffs:RefreshNameplates()
    if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return end
    local enabled = self.active and self.db.profile.nameplates.enabled
    local discovered = {}
    for i = 1, 40 do
        local unit = "nameplate" .. i
        if UnitGUID(unit) then self.nameplateTokens[unit] = true end
    end
    if C_NamePlate.GetNamePlates then
        for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
            if SafeFrame(plate) then
                local unit = plate.namePlateUnitToken or (SafeFrame(plate.UnitFrame) and plate.UnitFrame.unit)
                if type(unit) == "string" and unit:match("^nameplate%d+$") then
                    self.nameplateTokens[unit] = true
                    discovered[unit] = true
                end
            end
        end
    end
    for unit in pairs(self.nameplateTokens) do
        if UnitGUID(unit) then
            if self.active then self:NAME_PLATE_UNIT_ADDED(nil, unit) end
        elseif enabled and self.plateRetries and self.plateRetries[unit] then
            -- GUIDs may not be available yet. Leave the original bounded retry
            -- running rather than cancelling it or restarting its budget.
        elseif enabled and discovered[unit] then
            self:NAME_PLATE_UNIT_ADDED(nil, unit)
        else
            self:NAME_PLATE_UNIT_REMOVED(nil, unit)
        end
    end
end

SLASH_BigDebuffs1 = "/bd"
SLASH_BigDebuffs2 = "/bigdebuffs"
SlashCmdList.BigDebuffs = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if not BigDebuffs.db then return end
    if msg == "test" then BigDebuffs:Test() return end
	if msg == "config" then
		if not BigDebuffs.db then return end
		local dialog = UwowCompatLibStub("AceConfigDialog-3.0")
		dialog:Open("BigDebuffs")
		return
	end
    if msg == "audit" then
        local known, missing, total, tracked, additional = 0, {}, 0, 0, 0
        local ids = {}
        for id in pairs(BigDebuffs.Spells) do ids[id] = true; tracked = tracked + 1 end
        for _, list in ipairs({BigDebuffs.WarningDebuffs, BigDebuffs.PriorityDebuffs}) do
            for _, id in ipairs(list) do if not ids[id] then ids[id] = true; additional = additional + 1 end end
        end
        for id in pairs(ids) do
            total = total + 1
            if GetSpellInfo(id) then known = known + 1 else missing[#missing + 1] = id end
        end
        table.sort(missing)
        print(string.format("BigDebuffs spell audit: total=%d tracked=%d additional warning/priority=%d known=%d unavailable=%d", total, tracked, additional, known, #missing))
        for i = 1, #missing, 12 do
            local row = {}
            for j = i, math.min(i + 11, #missing) do row[#row + 1] = tostring(missing[j]) end
            print("BigDebuffs unavailable IDs: " .. table.concat(row, ", "))
        end
        return
    end
    if msg == "auras" or msg == "auras player" or msg == "auras focus" or msg == "auras target" then
        local unit = msg:match("^auras (%a+)$") or "target"
        local addon = BigDebuffs
        if not UnitGUID(unit) then print("BigDebuffs: no unit " .. unit) return end
        local profile = addon.db.profile
        local _, instance = IsInInstance()
        local arena = instance == "arena"
        print("BigDebuffs aura audit: " .. unit .. " / " .. tostring(UnitName(unit)) .. " / " .. tostring(instance))
        local function value(v) return v == nil and "off" or tostring(v) end
        local shown = addon.UnitFrames[unit]
        for _, pair in ipairs({{"BUFF", RawUnitBuff}, {"DEBUFF", RawUnitDebuff}}) do
            for i=1,40 do
                local name, _, _, _, _, duration, expires, caster, _, _, id = pair[2](unit,i)
                if not name then break end
                local root, record, custom = addon:ResolveSpell(id)
                if pair[1] == "BUFF" and totemAura[id] then
                    local d,e,source = TotemTime(id,duration,expires,caster,unit)
                    print(string.format("Totem timer %s: raw duration=%s raw expires=%s caster=%s timer=%s remaining=%s", tostring(id),tostring(duration),tostring(expires),tostring(caster),source or "unavailable",source and string.format("%.1f",e-GetTime()) or "?"))
                end
                local unitConfig = profile.unitFrames[unitKeys[unit] or unit]
                local up = profile.unitFrames.enabled and unitConfig and unitConfig.enabled and addon:GetAuraPriority(id, arena, unit) or nil
                local np = profile.nameplates.enabled and ((UnitCanAttack("player",unit) and profile.nameplates.enemy) or (not UnitCanAttack("player",unit) and profile.nameplates.friendly and instance ~= "party" and instance ~= "raid")) and (UnitIsPlayer(unit) or profile.nameplates.npc) and not UnitIsUnit("player",unit) and addon:GetNameplatesPriority(id, unit) or nil
                local reason = not record and "unlisted" or ((expires and expires > 0 and expires <= GetTime()) and "expired" or "eligible by spell filter")
                print(string.format("%s %s %s root=%s type=%s unit=%s plate=%s raidDebuffSize=%s duration=%s %s%s", pair[1], tostring(id), name, tostring(root), record and record.type or "?", value(up), value(np), value(addon:GetDebuffSize(id,false,instance)), tostring(duration), reason, shown and shown.auraID == id and " [shown]" or ""))
            end
        end
        return
    end
	if msg == "status" then
		local raid, interrupts, plates = 0, 0, 0
		for _ in pairs(BigDebuffs.Nameplates or {}) do plates = plates + 1 end
		for _ in pairs(BigDebuffs.frames or {}) do raid = raid + 1 end
		for _ in pairs(BigDebuffs.units) do interrupts = interrupts + 1 end
		if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage() end
		local memory = GetAddOnMemoryUsage and GetAddOnMemoryUsage("BigDebuffs") or 0
		print(string.format("BigDebuffs %s | Lua: %.1f KB | raid frames: %d | active interrupts: %d | nameplates: %d | pool: %d", GetAddOnMetadata("BigDebuffs", "Version") or "v7.9-7.3.5-UWoW-RC33", memory, raid, interrupts, plates, #(BigDebuffs.nameplatePool or {})))
		return
	end
	InterfaceOptionsFrame_OpenToCategory("BigDebuffs")
	InterfaceOptionsFrame_OpenToCategory("BigDebuffs")
end

