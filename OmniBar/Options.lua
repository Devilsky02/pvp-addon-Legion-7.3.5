local OmniBar = OmniBarCompatLibStub("AceAddon-3.0"):GetAddon("OmniBar")
local L = OmniBarCompatLibStub("AceLocale-3.0"):GetLocale("OmniBar")

local points = {
    TOPLEFT = L["Top Left"],
    TOP = L["Top"],
    TOPRIGHT = L["Top Right"],
    LEFT = L["Left"],
    CENTER = L["Center"],
    RIGHT = L["Right"],
    BOTTOMLEFT = L["Bottom Left"],
    BOTTOM = L["Bottom"],
    BOTTOMRIGHT = L["Bottom Right"],
}

local tooltip = CreateFrame("GameTooltip", "OmniBarTooltip", UIParent, "GameTooltipTemplate")
local function GetSpellTooltipText(spellID)
    if not GetSpellInfo(spellID) then return "" end
    tooltip:SetOwner(UIParent, "ANCHOR_NONE")
    tooltip:ClearLines()
    tooltip:SetSpellByID(spellID)
    local lines = tooltip:NumLines()
    local region = lines > 0 and _G["OmniBarTooltipTextLeft" .. lines]
    local line = region and region:GetText() or ""
    tooltip:Hide()
    return line
end

local function IsSpellEnabled(info)
    local bar = OmniBar.framesByKey[info[2]]
    local option = info[#info]
    local spellID = type(option) == "string" and tonumber(option:match("^spell(%d+)$"))
    return not not OmniBar_IsSpellEnabled(bar, spellID)
end

StaticPopupDialogs["OMNIBAR_DELETE"] = {
    text = DELETE.." \"%s\"",
    button1 = YES,
    button2 = NO,
    OnAccept = function(self, data)
        if type(data) ~= "table" or not OmniBar.running then return end
        local bar = OmniBar.framesByKey[data.key]
        if bar and bar.settings == data.settings and OmniBar.db.profile == data.profile then
            OmniBar:Delete(data.key)
        end
    end,
    timeout = 0,
    whileDead = true,
}

function OmniBar:ToggleLock(button)
    local key = button and button.arg
    local bar = key and self.framesByKey[key]
    local option = key and self.options.args.bars.args[key]
    if not bar or not bar.settings or not option then return end
    bar.settings.locked = not bar.settings.locked
    OmniBar_Position(bar)
    option.args.lock.name = bar.settings.locked and L["Unlock"] or L["Lock"]
end

local function GetSpells()
    local spells = {
        uncheck = {
            name = L["Uncheck All"],
            type = "execute",
            func = function(info)
                local key = info[#info-2]
                for option,_ in pairs(OmniBar.db.profile.bars[key]) do
                    if type(option) == "string" and option:match("^spell") then
                        OmniBar.db.profile.bars[key][option] = false
                    end
                end
                OmniBar.db.profile.bars[key].noDefault = true
                OmniBar_ApplySettings(OmniBar.framesByKey[key])
            end,
            order = 1,
        },
        check = {
            name = L["Check Default Spells"],
            type = "execute",
            func = function(info)
                local key = info[#info-2]
                OmniBar.db.profile.bars[key].noDefault = nil
                for spellID, spell in pairs(OmniBar.cooldowns) do
                    if spell.default then
                        OmniBar.db.profile.bars[key]["spell"..spellID] = nil
                    end
                end
                OmniBar_ApplySettings(OmniBar.framesByKey[key])
            end,
            order = 2,
        },
    }
    local ru = GetLocale() == "ruRU"
    local function preset(mode, title, desc, order)
        return {
            type="execute", name=title, desc=desc, order=order,
            confirm=mode=="tactical", confirmText=ru and "Заменить набор стандартных заклинаний этой панели? Можно восстановить его." or "Replace this bar's built-in selection? You can restore it.",
            func=function(info)
                local key=info[2]
                local bar=OmniBar.framesByKey[key]
                if not bar or not bar.settings or InCombatLockdown() then return end
                if OmniBar:ApplyPvPSelection(bar.settings,mode) then
                    OmniBar_ApplySettings(bar)
                    OmniBarCompatLibStub("AceConfigRegistry-3.0"):NotifyChange("OmniBar")
                end
            end,
            disabled=function(info)
                local bar=OmniBar.framesByKey[info[2]]
                return InCombatLockdown() or not bar or not bar.settings or (mode=="restore" and type(bar.settings.pvpSelectionBackup)~="table")
            end,
        }
    end
    spells.pvpTactical=preset("tactical",ru and "PvP: тактический набор" or "PvP: tactical selection",ru and "Важные КД, контроль, сейвы, мобильность. Пользовательские заклинания не изменяются." or "Key cooldowns, control, defensives, mobility. Custom spells are unchanged.",3)
    spells.pvpClean=preset("clean",ru and "PvP: убрать ротацию" or "PvP: hide rotation",ru and "Отключить второстепенные и ротационные иконки, сохранив движок и другие настройки." or "Hide optional rotation icons without changing the engine or other settings.",4)
    spells.pvpRestore=preset("restore",ru and "PvP: вернуть набор" or "PvP: restore selection",ru and "Восстановить значения, изменённые пресетами." or "Restore values changed by presets.",5)
    for _, class in ipairs(CLASS_SORT_ORDER) do
        spells[class] = {
            name = LOCALIZED_CLASS_NAMES_MALE[class] or class,
            type = "group", args = {},
            icon = "Interface\\Icons\\ClassIcon_" .. class,
        }
    end
    spells.RACIAL = { name = GetLocale() == "ruRU" and "Расовые способности" or "Racials", type = "group", args = {}, icon = 136120 }
    for id, spell in pairs(OmniBar.cooldowns) do
        local group = spell.class and spells[spell.class]
        if group and not spell.parent then
            local spellID = id
            local text = spell.name or ("Spell " .. spellID)
            local icon = spell.icon or 134400
            group.args["spell" .. spellID] = {
                type = "toggle", get = IsSpellEnabled, width = "full", arg = spellID,
                desc = function()
                    return GetSpellTooltipText(spellID) ..
                        (OmniBar.pvpOptionalRotation[spellID] and (GetLocale()=="ruRU" and "\n|cffaaaaaaРотация / по желанию (движок сохранён)|r" or "\n|cffaaaaaaRotation / optional (engine retained)|r") or "") ..
                        "\n\n|cffffd700 " .. L["Spell ID"] .. "|r " .. spellID ..
                        "\n\n|cffffd700 " .. L["Cooldown"] .. "|r " .. SecondsToTime(OmniBar:GetDuration(spellID) or 0)
                end,
                name = function()
                    return format("|T%s:20|t %s", GetSpellTexture(spellID) or icon, GetSpellInfo(spellID) or text)
                end,
            }
        end
    end
    return spells
end

function OmniBar:AddBarToOptions(key, refresh)
    self.options.args.bars.args[key] = {
        name = self.db.profile.bars[key].name,
        type = "group",
        order = self.index + 1,
        childGroups = "tab",
        get = function(info)
            local settings = self.db.profile.bars[key]
            return settings and settings[info[#info]]
        end,
        set = function(info, state)
            local settings = self.db.profile.bars[key]
            if not settings then return end
            local option = info[#info]
            settings[option] = state
            if option=="multiple" then OmniBar_ApplySettings(self.framesByKey[key]) else self:Refresh() end
        end,
        args = {
            settings = {
                name = L["Settings"],
                type = "group",
                order = 10,
                args = {
                    name = {
                        name = L["Name"],
                        desc = L["Set the name of the bar"],
                        type = "input",
                        width = "double",
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            self.options.args.bars.args[key].name = state
                            local f = self.framesByKey[key].anchor.text
                            f:SetText(state)
                            local width = f:GetWidth() + 28
                            self.framesByKey[key].anchor:SetSize(width, 30)
                            self:Refresh()
                        end,
                        order = 1,
                    },
                    lb1 = {
                        name = "",
                        type = "description",
                        order = 2,
                    },
                    center = {
                        name = L["Center Lock"],
                        desc = L["Keep the bar centered horizontally"],
                        width = "normal",
                        type = "toggle",
                        order = 3,
                    },
                    showUnused = {
                        name = L["Show Unused Icons"],
                        desc = L["Icons will always remain visible"],
                        width = "normal",
                        type = "toggle",
                        order = 4,
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_ApplySettings(self.framesByKey[key])
                        end,
                    },
                    adaptive = {
                        name = L["As Enemies Appear"],
                        desc = L["Only show unused icons for arena opponents or enemies you target while in combat"],
                        disabled = function()
                            return not self.db.profile.bars[key].showUnused
                        end,
                        width = "normal",
                        type = "toggle",
                        order = 5,
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_ApplySettings(self.framesByKey[key])
                        end,
                    },
                    growUpward = {
                        name = L["Grow Rows Upward"],
                        desc = L["Toggle the grow direction of the icons"],
                        width = "normal",
                        type = "toggle",
                        order = 6,
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_Position(OmniBar.framesByKey[key])
                        end,
                    },
                    cooldownCount = {
                        name = L["Countdown Count"],
                        desc = L["Allow Blizzard and other addons to display countdown text on the icons"],
                        width = "normal",
                        type = "toggle",
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_ApplySettings(self.framesByKey[key])
                        end,
                        order = 7,
                    },
                    border = {
                        name = L["Show Border"],
                        desc = L["Draw a border around the icons"],
                        width = "normal",
                        type = "toggle",
                        order = 8,
                    },
                    highlightTarget = {
                        name = L["Highlight Target"],
                        desc = L["Draw a border around your target"],
                        width = "normal",
                        type = "toggle",
                        order = 9,
                    },
                    highlightFocus = {
                        name = L["Highlight Focus"],
                        desc = L["Draw a border around your focus"],
                        width = "normal",
                        type = "toggle",
                        order = 10,
                    },
                    names = {
                        name = L["Show Names"],
                        desc = L["Show the player name of the spell"],
                        width = "normal",
                        type = "toggle",
                        order = 11,
                    },
                    multiple = {
                        name = L["Track Multiple Players"],
                        desc = L["If another player is detected using the same ability, a duplicate icon will be created and tracked separately"],
                        width = "normal",
                        type = "toggle",
                        order = 16,
                    },
                    glow = {
                        name = L["Glow Icons"],
                        desc = L["Display a glow animation around an icon when it is activated"],
                        width = "normal",
                        type = "toggle",
                        order = 17,
                    },
                    tooltips = {
                        name = L["Show Tooltips"],
                        desc = L["Show spell information when mousing over the icons (the bar must be unlocked)"],
                        width = "normal",
                        type = "toggle",
                        order = 18,
                    },
                    lb2 = {
                        name = "",
                        type = "description",
                        order = 19,
                    },
                    align = {
                        name = L["Alignment"],
                        desc = L["Set the alignment of the icons to the anchor"],
                        type = "select",
                        values = {
                            CENTER = L["Center"],
                            LEFT = L["Left"],
                            RIGHT = L["Right"],
                        },
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_ApplySettings(self.framesByKey[key])
                        end,
                        order = 20,
                    },
                    lb5 = {
                        name = "",
                        type = "description",
                        order = 21,
                    },
                    size = {
                        name = L["Size"],
                        desc = L["Set the size of the icons"],
                        type = "range",
                        min = 1,
                        max = 100,
                        step = 1,
                        order = 100,
                        width = "double",
                    },
                    sizeDesc = {
                        name = L["Set the size of the icons"] .. "\n",
                        type = "description",
                        order = 101,
                    },
                    columns = {
                        name = L["Columns"],
                        desc = L["Set the maximum icons per row"],
                        type = "range",
                        min = 1,
                        max = 100,
                        step = 1,
                        order = 102,
                        width = "double",
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_Position(OmniBar.framesByKey[key])
                        end,
                    },
                    columnsDesc = {
                        name = L["Set the maximum icons per row"] .. "\n",
                        type = "description",
                        order = 103,
                    },
                    maxIcons = {
                        name = L["Icon Limit"],
                        desc = L["Set the maximum number of icons displayed on the bar"],
                        type = "range",
                        min = 1,
                        max = 500,
                        step = 1,
                        order = 104,
                        width = "double",
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_ApplySettings(self.framesByKey[key])
                        end,
                    },
                    maxIconsDesc = {
                        name = L["Set the maximum number of icons displayed on the bar"] .. "\n",
                        type = "description",
                        order = 105,
                    },
                    padding = {
                        name = L["Padding"],
                        desc = L["Set the space between icons"],
                        type = "range",
                        min = 0,
                        max = 100,
                        step = 1,
                        order = 106,
                        width = "double",
                        set = function(info, state)
                            local option = info[#info]
                            self.db.profile.bars[key][option] = state
                            OmniBar_Position(OmniBar.framesByKey[key])
                        end,
                    },
                    paddingDesc = {
                        name = L["Set the space between icons"] .. "\n",
                        type = "description",
                        order = 107,
                    },
                    unusedAlpha = {
                        name = L["Unused Icon Transparency"],
                        desc = L["Set the transparency of unused icons"],
                        isPercent = true,
                        type = "range",
                        min = 0,
                        max = 1,
                        step = 0.01,
                        order = 108,
                        width = "double",
                    },
                    unusedAlphaDesc = {
                        name = L["Set the transparency of unused icons"] .. "\n",
                        type = "description",
                        order = 109,
                    },
                    swipeAlpha = {
                        name = L["Swipe Transparency"],
                        desc = L["Set the transparency of the swipe animation"],
                        isPercent = true,
                        type = "range",
                        min = 0,
                        max = 1,
                        step = 0.01,
                        order = 110,
                        width = "double",
                    },
                    swipeAlphaDesc = {
                        name = L["Set the transparency of the swipe animation"] .. "\n",
                        type = "description",
                        order = 111,
                    },

                },
            },
            position = {
                name = L["Position"],
                type = "group",
                order = 11,
                get = function(info)
                    local option = info[#info]
                    return self.db.profile.bars[key].position[option]
                end,
                set = function(info, state)
                    local option = info[#info]
                    local set = {}
                    set[option] = state
                    OmniBar_SavePosition(OmniBar.framesByKey[key], set)
                    OmniBar_LoadPosition(OmniBar.framesByKey[key])
                end,
                args = {
                    reset = {
                        name = L["Reset"],
                        desc = L["Reset the position of the bar"],
                        type = "execute",
                        func = function()
                            OmniBar_SavePosition(OmniBar.framesByKey[key], {
                                point = "CENTER",
                                relativeTo = "UIParent",
                                relativePoint = "CENTER",
                                xOfs = 0,
                                yOfs = 0,
                                frameStrata = "MEDIUM",
                            })
                            OmniBar_LoadPosition(OmniBar.framesByKey[key])
                        end,
                        order = 1,
                    },
                    lb3 = {
                        name = "",
                        type = "description",
                        order = 2,
                    },
                    point = {
                        name = L["Point"],
                        desc = L["Set the point of the bar that will anchor"],
                        type = "select",
                        values = points,
                        order = 3,
                    },
                    lb4 = {
                        name = "",
                        type = "description",
                        order = 4,
                    },
                    relativeTo = {
                        type = "input",
                        width = "double",
                        name = L["Relative To"],
                        desc = L["Set the name of the frame the bar will attach to"],
                        order = 5,
                    },
                    relativePoint = {
                        name = L["Relative Point"],
                        desc = L["Set the point of the frame to attach the bar"],
                        type = "select",
                        values = points,
                        order = 7,
                    },
                    lb6 = {
                        name = "",
                        type = "description",
                        order = 8,
                    },
                    xOfs = {
                        type = "range",
                        name = L["X"],
                        desc = L["Set the X offset of the bar"],
                        min = -2560,
                        max = 2560,
                        bigStep = 4,
                        order = 9,
                    },
                    yOfs = {
                        type = "range",
                        name = L["Y"],
                        desc = L["Set the Y offset of the bar"],
                        min = -1600,
                        max = 1600,
                        bigStep = 5,
                        order = 10,
                    },
                    lb7 = {
                        name = "",
                        type = "description",
                        order = 11,
                    },
                    frameStrata = {
                        name = L["Frame Strata"],
                        desc = L["Set the strata of the bar"],
                        type = "select",
                        values = {
                            BACKGROUND = L["Background"],
                            LOW = L["Low"],
                            MEDIUM = L["Medium"],
                            HIGH = L["High"],
                            DIALOG = L["Dialog"],
                            FULLSCREEN = L["Fullscreen"],
                            FULLSCREEN_DIALOG = L["Fullscreen Dialog"],
                            TOOLTIP = L["Tooltip"],
                        },
                        order = 12,
                    },
                },
            },
            visibility = {
                name = L["Visibility"],
                type = "group",
                set = function(info, state)
                    local option = info[#info]
                    self.db.profile.bars[key][option] = state
                    OmniBar_ApplySettings(OmniBar.framesByKey[key])
                end,
                order = 12,
                args = {
                    arena = {
                        name = L["Show in Arena"],
                        desc = L["Show the icons in arena"],
                        width = "double",
                        type = "toggle",
                        order = 11,
                    },
                    ratedBattleground = {
                        name = L["Show in Rated Battlegrounds"],
                        desc = L["Show the icons in rated battlegrounds"],
                        width = "double",
                        type = "toggle",
                        order = 12,
                    },
                    battleground = {
                        name = L["Show in Battlegrounds"],
                        desc = L["Show the icons in battlegrounds"],
                        width = "double",
                        type = "toggle",
                        order = 13,
                    },
                    scenario = {
                        name = L["Show in Scenarios"],
                        desc = L["Show the icons in scenarios"],
                        width = "double",
                        type = "toggle",
                        order = 14,
                    },
                    world = {
                        name = L["Show in World"],
                        desc = L["Show the icons in the world"],
                        width = "double",
                        type = "toggle",
                        order = 15,
                    },
                },
            },
            spells = {
                name = L["Spells"],
                type = "group",
                order = 13,
                arg = key,
                args = GetSpells(),
                set = function(info, state)
                    local option = info[#info]
                    self.db.profile.bars[key][option] = state
                    OmniBar_ApplySettings(self.framesByKey[key])
                end,
            },
            lock = {
                type = "execute",
                name = self.db.profile.bars[key].locked and L["Unlock"] or L["Lock"],
                desc = L["Lock the bar to prevent dragging"],
                arg = key,
                func = "ToggleLock",
                handler = OmniBar,
                order = 1,
            },
            delete = {
                type = "execute",
                name = L["Delete"],
                desc = L["Delete the bar"],
                func = function()
                    local bar = self.framesByKey[key]
                    if not bar or not bar.settings then return end
                    StaticPopup_Show("OMNIBAR_DELETE", bar.settings.name, nil,
                        {key=key, settings=bar.settings, profile=self.db.profile})
                end,
                arg = key,
                order = 2,
            },
        },
    }
    if refresh then OmniBarCompatLibStub("AceConfigRegistry-3.0"):NotifyChange("OmniBar") end
end

local specIDs = {
    62, 63, 64, 65, 66, 70, 71, 72, 73, 102, 103, 104, 105,
    250, 251, 252, 253, 254, 255, 256, 257, 258, 259, 260,
    261, 262, 263, 264, 265, 266, 267, 268, 269, 270, 577, 581
}

local classesWithIcons = { RACIAL = GetLocale() == "ruRU" and "Расовые способности" or "Racials" }
for i = 1, #CLASS_SORT_ORDER do
    local class = CLASS_SORT_ORDER[i]
    classesWithIcons[class] = format("|T%s:20|t %s", "Interface\\Icons\\ClassIcon_"..class, (LOCALIZED_CLASS_NAMES_MALE[class] or class))
end

-- AceConfig may keep a widget callback alive while its option tree is rebuilt.
-- Resolve records at invocation time; never index a deleted custom spell.
local function CustomRecord(info, offset)
    local key = info[#info - (offset or 1)]
    local id = type(key) == "string" and tonumber(key:match("^spell(%d+)$"))
    local records = OmniBarDBPlus2027 and OmniBarDBPlus2027.cooldowns
    return id and records and records[id], id
end

local customSpellInfo = {
    spellId = {
        order = 1, type = "description",
        name = function(info)
            local _, id = CustomRecord(info)
            return "|cffffd700 "..L["Spell ID"].."|r "..tostring(id or "?").."\n"
        end,
    },
    delete = {
        type = "execute", name = L["Delete"], desc = L["Delete the cooldown"], order = 2,
        func = function(info)
            local record, id = CustomRecord(info)
            if not record then return end
            OmniBarDBPlus2027.cooldowns[id] = nil
            OmniBar:RefreshSpellConfiguration()
        end,
    },
    lb = { name = "", type = "header", order = 3 },
    duration = {
        name = L["Duration"], width = "double", desc = L["Set the duration of the cooldown"],
        type = "range", min = 1, max = 86400, step = 1, order = 4,
        set = function(info, state)
            local record = CustomRecord(info)
            if not record then return end
            record.duration.default = state
            OmniBar:RefreshSpellConfiguration()
        end,
        get = function(info)
            local record = CustomRecord(info)
            return record and record.duration.default or 30
        end,
    },
    charges = {
        order = 6, type = "range", min = 1, max = 10, step = 1,
        name = L["Charges"], desc = L["Set the charges of the cooldown"],
        set = function(info, state)
            local record = CustomRecord(info)
            if not record then return end
            record.charges = state ~= 1 and state or nil
            record.specCharges = nil
            OmniBar:RefreshSpellConfiguration()
        end,
        get = function(info)
            local record = CustomRecord(info)
            return record and record.charges or 1
        end,
    },
    class = {
        name = L["Class"], desc = L["Set the class of the cooldown"],
        type = "select", values = classesWithIcons, order = 5,
        set = function(info, state)
            local record = CustomRecord(info)
            if not record or not OmniBar.classOrder[state] or record.class == state then return end
            record.specID, record.specCharges = nil, nil
            record.duration = { default = record.duration.default }
            record.class = state
            OmniBar:RefreshSpellConfiguration()
        end,
    },
}

local customSpells = {
    spellId = {
        name = L["Spell ID"], type = "input",
        set = function(info, state)
            if type(state) ~= "string" and type(state) ~= "number" then return end
            local id = tonumber(state)
            if not id or id ~= id or id < 1 or id > 2147483647 or id % 1 ~= 0 then return end
            if OmniBarDBPlus2027.cooldowns[id] or not GetSpellInfo(id) then return end
            local record = OmniBar.cooldowns[id]
            local copy
            if record and record.parent then
                copy = OmniBar:CopyCooldown(OmniBar.cooldowns[record.parent])
                local child = OmniBar:CopyCooldown(record)
                if child.duration then
                    copy.duration, copy.charges, copy.specCharges = child.duration, child.charges, child.specCharges
                elseif child.charges or child.specCharges then
                    copy.charges, copy.specCharges = child.charges, child.specCharges
                end
                if child.specID then copy.specID = child.specID end
            elseif record then
                copy = OmniBar:CopyCooldown(record)
            else
                copy = { custom = true, duration = { default = 30 }, class = "DEATHKNIGHT" }
            end
            OmniBarDBPlus2027.cooldowns[id] = copy
            OmniBar:RefreshSpellConfiguration()
        end,
        get = function() return "" end,
    },
}

for _, specID in ipairs(specIDs) do
    local _, name, _, icon = GetSpecializationInfoByID(specID)
    local class = select(6, GetSpecializationInfoByID(specID))
    customSpellInfo["spec"..specID] = {
        name = format("|T%s:20|t %s", icon or 134400, name or tostring(specID)),
        hidden = function(info)
            local record = CustomRecord(info)
            return not record or record.class ~= class
        end,
        desc = "", type = "group",
        args = {
            enabled = {
                name = L["Enabled"], desc = L["Enable the cooldown for this specialization"],
                type = "toggle", order = 1,
                get = function(info)
                    local record = CustomRecord(info, 2)
                    if not record or record.class ~= class then return false end
                    if not record.specID then return true end
                    for _, id in ipairs(record.specID) do if id == specID then return true end end
                    return false
                end,
                set = function(info, state)
                    local record = CustomRecord(info, 2)
                    if not record or record.class ~= class then return end
                    if not record.specID then
                        record.specID = {}
                        for _, id in ipairs(specIDs) do
                            if record.class == select(6, GetSpecializationInfoByID(id)) then
                                record.specID[#record.specID+1] = id
                            end
                        end
                    end
                    for i = #record.specID, 1, -1 do
                        if record.specID[i] == specID then
                            if state then return end
                            table.remove(record.specID, i)
                        end
                    end
                    if state then record.specID[#record.specID+1] = specID end
                    OmniBar:RefreshSpellConfiguration()
                end,
            },
            duration = {
                name = L["Duration"], desc = L["Set the duration of the cooldown"],
                type = "range", min = 1, max = 86400, step = 1, order = 2,
                set = function(info, state)
                    local record = CustomRecord(info, 2)
                    if not record or record.class ~= class then return end
                    record.duration[specID] = state ~= record.duration.default and state or nil
                    OmniBar:RefreshSpellConfiguration()
                end,
                get = function(info)
                    local record = CustomRecord(info, 2)
                    return record and (record.duration[specID] or record.duration.default) or 30
                end,
            },
        },
    }
end

function OmniBar:RefreshSpellConfiguration()
    self:AddCustomSpells(); self:RefreshCustomSpellOptions()
    for _,bar in ipairs(self.bars) do
        if self.options and self.options.args.bars.args[bar.key] then self.options.args.bars.args[bar.key].args.spells.args=GetSpells() end
        OmniBar_ReconcileSpells(bar)
        OmniBar_ApplySettings(bar)
    end
    OmniBarCompatLibStub("AceConfigRegistry-3.0"):NotifyChange("OmniBar")
end

function OmniBar:RefreshCustomSpellOptions()
    for key in pairs(customSpells) do
        if key ~= "spellId" then customSpells[key] = nil end
    end
    for spellID in pairs(OmniBarDBPlus2027.cooldowns) do
        customSpells["spell" .. spellID] = {
            name = GetSpellInfo(spellID) or ("Spell " .. spellID),
            type = "group", childGroups = "tab", args = customSpellInfo,
            icon = GetSpellTexture(spellID) or 134400,
        }
    end
end

function OmniBar:SetupOptions()
    self:RefreshCustomSpellOptions()

    self.options = {
        name = "OmniBar",
        descStyle = "inline",
        type = "group",
        plugins = {
            profiles = { profiles = OmniBarCompatLibStub("AceDBOptions-3.0"):GetOptionsTable(self.db) }
        },
        childGroups = "tab",
        args = {
            vers = {
                order = 1,
                type = "description",
                name = "|cffffd700"..L["Version"].."|r "..(GetAddOnMetadata("OmniBar", "Version") or "?").."\n",
                cmdHidden = true
            },
            desc = {
                order = 2,
                type = "description",
                name = "|cffffd700 "..L["Author"].."|r Jordon\n",
                cmdHidden = true
            },
            test = {
                type = "execute",
                name = L["Test"],
                desc = L["Activate the icons for testing"],
                order = 3,
                func = "Test",
                handler = OmniBar,
            },

            bars = {
                name = L["Bars"],
                type = "group",
                order = 10,
                childGroups = "tab",
                args = {
                    add = {
                        type = "execute",
                        name = L["Create Bar"],
                        desc = L["Create a new bar"],
                        order = 1,
                        func = "Create",
                        handler = OmniBar,
                    },
                },
            },

            customSpells = {
                name = L["Custom Spells"],
                type = "group",
                order = 20,
                args = customSpells,
                get = function(info)
                    local record = CustomRecord(info)
                    return record and record[info[#info]]
                end,
            },

        },
    }

    local LibDualSpec = OmniBarCompatLibStub('LibDualSpec-1.0')
    LibDualSpec:EnhanceDatabase(self.db, "OmniBarDBPlus2027")
    LibDualSpec:EnhanceOptions(self.options.plugins.profiles.profiles, self.db)

    OmniBarCompatLibStub("AceConfig-3.0"):RegisterOptionsTable("OmniBar", self.options)
    OmniBarCompatLibStub("AceConfigDialog-3.0"):AddToBlizOptions("OmniBar", "OmniBar")
end
