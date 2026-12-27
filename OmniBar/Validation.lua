local OmniBar = OmniBar
OmniBar.classOrder = {
    ["DEMONHUNTER"] = 1,
    ["DEATHKNIGHT"] = 2,
    ["PALADIN"] = 3,
    ["WARRIOR"] = 4,
    ["DRUID"] = 5,
    ["PRIEST"] = 6,
    ["WARLOCK"] = 7,
    ["SHAMAN"] = 8,
    ["HUNTER"] = 9,
    ["MAGE"] = 10,
    ["ROGUE"] = 11,
    ["MONK"] = 12,
    ["RACIAL"] = 13,
}
OmniBar.defaults = {
    size                 = 40,
    columns              = 8,
    padding              = 2,
    locked               = false,
    center               = false,
    border               = true,
    highlightTarget      = true,
    highlightFocus       = false,
    growUpward           = true,
    showUnused           = false,
    adaptive             = false,
    unusedAlpha          = 0.45,
    swipeAlpha           = 0.65,
    cooldownCount        = true,
    arena                = true,
    ratedBattleground    = true,
    battleground         = true,
    world                = true,
    scenario             = true,
    multiple             = true,
    glow                 = true,
    tooltips             = true,
    names                = false,
    maxIcons             = 500,
    align                = "CENTER",
}
local classes, defaults = OmniBar.classOrder, OmniBar.defaults
local points = { TOPLEFT=true, TOP=true, TOPRIGHT=true, LEFT=true, CENTER=true, RIGHT=true, BOTTOMLEFT=true, BOTTOM=true, BOTTOMRIGHT=true }
local strata = { BACKGROUND=true, LOW=true, MEDIUM=true, HIGH=true, DIALOG=true, FULLSCREEN=true, FULLSCREEN_DIALOG=true, TOOLTIP=true }
local function Number(value, fallback, lo, hi)
    if type(value) ~= "number" and type(value) ~= "string" then return fallback end
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return fallback end
    return math.max(lo, math.min(hi, value))
end

function OmniBar:CanUseBarKey(key)
    return type(key) == "string" and key:match("^OmniBar[1-9]%d*$") and
        (rawget(_G, key) == nil or (self.framesByKey and self.framesByKey[key] ~= nil and self.framesByKey[key] == rawget(_G, key)))
end

function OmniBar:NormalizePosition(settings)
    local p = type(settings.position) == "table" and settings.position or {}
    p.point = points[p.point] and p.point or "CENTER"
    p.relativePoint = points[p.relativePoint] and p.relativePoint or "CENTER"
    p.relativeTo = type(p.relativeTo) == "string" and p.relativeTo ~= "" and p.relativeTo or "UIParent"
    p.xOfs = Number(p.xOfs, 0, -100000, 100000)
    p.yOfs = Number(p.yOfs, 0, -100000, 100000)
    p.frameStrata = strata[p.frameStrata] and p.frameStrata or "MEDIUM"
    settings.position = p
    return p
end

function OmniBar:NormalizeBar(settings, name)
    if type(settings) ~= "table" then settings = {} end
    for k, v in pairs(defaults) do
        if type(v) == "boolean" and type(settings[k]) ~= "boolean" then settings[k] = v end
    end
    settings.name = type(settings.name) == "string" and settings.name or name or "OmniBar"
    settings.size = Number(settings.size, defaults.size, 1, 100)
    settings.columns = math.floor(Number(settings.columns, defaults.columns, 1, 100))
    settings.maxIcons = math.floor(Number(settings.maxIcons, defaults.maxIcons, 1, 500))
    settings.padding = Number(settings.padding, defaults.padding, 0, 100)
    settings.unusedAlpha = Number(settings.unusedAlpha, defaults.unusedAlpha, 0, 1)
    settings.swipeAlpha = Number(settings.swipeAlpha, defaults.swipeAlpha, 0, 1)
    if settings.align ~= "LEFT" and settings.align ~= "RIGHT" then settings.align = "CENTER" end
    if type(settings.noDefault) ~= "boolean" then settings.noDefault = nil end
    -- Netherwalk used to be a Blur alias. Preserve the user's old choice on migration.
    if settings.spell196555 == nil and type(settings.spell212800) == "boolean" then
        settings.spell196555 = settings.spell212800
    end
    -- Migrate the old item-ID checkbox to the actual spell ID.
    if settings.spell213664 == nil and type(settings.spell137648) == "boolean" then
        settings.spell213664 = settings.spell137648
    end
    -- Merge old independent checkboxes once; the replacement now shares one slot.
    if not settings.replacementMigration5 then
        for child, parent in pairs({ [205369] = 8122, [102543] = 106951 }) do
            local childKey, parentKey = "spell"..child, "spell"..parent
            if settings[childKey] == true then settings[parentKey] = true
            elseif settings[parentKey] == nil and settings[childKey] == false then settings[parentKey] = false end
        end
        settings.replacementMigration5 = true
    end
    if not settings.replacementMigration6 then
        for child, parent in pairs({ [102560] = 194223, [213691] = 186387 }) do
            local childKey, parentKey = "spell"..child, "spell"..parent
            if settings[childKey] == true then settings[parentKey] = true
            elseif settings[parentKey] == nil and settings[childKey] == false then settings[parentKey] = false end
        end
        settings.replacementMigration6 = true
    end
    self:NormalizePosition(settings)
    return settings
end

function OmniBar:CopyCooldown(record)
    if type(record) ~= "table" then return {} end
    local copy = {}
    for _, k in ipairs({ "class", "charges", "parent", "name", "icon", "default", "custom" }) do copy[k] = record[k] end
    if type(record.duration) == "number" then
        copy.duration = { default = record.duration }
    elseif type(record.duration) == "table" then
        copy.duration = {}
        for k,v in pairs(record.duration) do copy.duration[k] = v end
    end
    if type(record.specCharges) == "table" then
        copy.specCharges = {}
        for k, v in pairs(record.specCharges) do
            if type(k) == "number" and k > 0 and k % 1 == 0 and type(v) == "number" and v >= 1 and v <= 10 and v % 1 == 0 then copy.specCharges[k] = v end
        end
    end
    if type(record.specID) == "table" then
        copy.specID = {}
        for i, v in ipairs(record.specID) do copy.specID[i] = v end
    end
    return copy
end

local base, overrides = {}, {}
for id, record in pairs(OmniBar.cooldowns) do
    local name, _, icon = GetSpellInfo(id)
    record.name, record.icon = name or ("Spell " .. id), icon or 134400
    base[id] = OmniBar:CopyCooldown(record)
end

function OmniBar:GetDuration(id, spec)
    local record = self.cooldowns[id]
    if not record then return end
    local d = record.duration or (record.parent and self.cooldowns[record.parent] and self.cooldowns[record.parent].duration)
    if type(d) == "table" then d = d[spec] or d.default end
    return type(d) == "number" and d > 0 and d < math.huge and d or nil
end

-- Explicit replacement durations do not inherit parent charges (e.g. Serenity).
function OmniBar:GetMaxCharges(id, spec)
    local r = self.cooldowns[id]
    if not r then return end
    local function get(v)
        return v and ((v.specCharges and v.specCharges[spec]) or v.charges)
    end
    local n = get(r)
    if n == nil and not r.duration and r.parent then n = get(self.cooldowns[r.parent]) end
    if type(n) == "number" and n > 1 and n <= 10 and n % 1 == 0 then return n end
end

function OmniBar:AddCustomSpells()
    if type(OmniBarDBPlus2027) ~= "table" then OmniBarDBPlus2027 = {} end
    if type(OmniBarDBPlus2027.cooldowns) ~= "table" then OmniBarDBPlus2027.cooldowns = {} end
    for id in pairs(overrides) do
        self.cooldowns[id] = base[id] and self:CopyCooldown(base[id]) or nil
    end
    wipe(overrides)
    for id, value in pairs(OmniBarDBPlus2027.cooldowns) do
        if type(id) ~= "number" or id ~= id or id < 1 or id > 2147483647 or id % 1 ~= 0 or type(value) ~= "table" then
            OmniBarDBPlus2027.cooldowns[id] = nil
        else
            local original = base[id]
            local parent = original and original.parent and base[original.parent]
            local reference = parent or original
            local copy = self:CopyCooldown(value)
            copy.parent = original and original.parent or nil -- canonical slot remains shared
            copy.class = parent and parent.class or (classes[copy.class] and copy.class) or (reference and reference.class) or "DEATHKNIGHT"
            copy.custom = original == nil or nil
            copy.default = reference and reference.default or nil
            local referenceDuration = original and original.duration or (reference and reference.duration)
            local fallback = type(referenceDuration)=="table" and referenceDuration.default or (type(referenceDuration)=="number" and referenceDuration or 30)
            local d = copy.duration or {}
            local normalized = { default = Number(d.default, fallback, 1, 86400) }
            for k, v in pairs(d) do
                if type(k) == "number" and k > 0 and k % 1 == 0 then normalized[k] = Number(v, nil, 1, 86400) end
            end
            copy.duration = normalized
            copy.charges = Number(copy.charges, nil, 1, 10)
            if copy.charges then copy.charges = math.floor(copy.charges); if copy.charges == 1 then copy.charges = nil end end
            if copy.specID then
                local seen, specs = {}, {}
                for _, spec in ipairs(copy.specID) do
                    if type(spec) == "number" and spec > 0 and spec % 1 == 0 and select(6, GetSpecializationInfoByID(spec)) == copy.class and not seen[spec] then
                        seen[spec] = true; specs[#specs+1] = spec
                    end
                end
                copy.specID = specs
            end
            if copy.specCharges then
                for spec in pairs(copy.specCharges) do if select(6, GetSpecializationInfoByID(spec)) ~= copy.class then copy.specCharges[spec] = nil end end
            end
            for spec in pairs(copy.duration) do if type(spec)=="number" and select(6, GetSpecializationInfoByID(spec)) ~= copy.class then copy.duration[spec]=nil end end
            local name, _, icon = GetSpellInfo(id)
            copy.name, copy.icon = name or ("Spell " .. id), icon or 134400
            -- Keep saved editor values separate from the runtime and immutable defaults.
            OmniBarDBPlus2027.cooldowns[id] = copy
            self.cooldowns[id] = self:CopyCooldown(copy)
            overrides[id] = true
        end
    end
end
