local function getLayoutTable()
    local t = {}

    for k, _ in pairs(sArenaMixin.layouts) do
        t[k] = sArenaMixin.layouts[k].name and sArenaMixin.layouts[k].name or k
    end

    return t
end

local function validateCombat()
    if ( InCombatLockdown() ) then
        return "Must leave combat first."
    end

    return true
end

local exclamation = "|TInterface\\OptionsFrame\\UI-OptionsFrame-NewFeatureIcon:0:0:0:-1|t"

local growthValues = { "Down", "Up", "Right", "Left" }
local drCategories = {
    ["Stun"] = "Stuns",
    ["Incapacitate"] = "Incapacitates",
    ["Disorient"] = "Disorients",
    ["Silence"] = "Silences",
    ["Root"] = "Roots",
    ["Disarm"] = "Disarms",
}
local racialCategories = {
    ["Human"] = "Human",
    ["Scourge"] = "Undead",
}

function sArenaMixin:GetLayoutOptionsTable(layoutName)
    local optionsTable = {
        arenaFrames = {
            order = 1,
            name = "Arena Frames",
            type = "group",
            get = function(info) return info.handler.db.profile.layoutSettings[layoutName][info[#info]] end,
            set = function(info, val) self:UpdateFrameSettings(info.handler.db.profile.layoutSettings[layoutName], info, val) end,
            args = {
                positioning = {
                    order = 1,
                    name = "Positioning",
                    type = "group",
                    inline = true,
                    args = {
                        posX = {
                            order = 1,
                            name = "Horizontal",
                            type = "range",
                            min = -1000,
                            max = 1000,
                            step = 0.1,
                            bigStep = 1,
                        },
                        posY = {
                            order = 2,
                            name = "Vertical",
                            type = "range",
                            min = -1000,
                            max = 1000,
                            step = 0.1,
                            bigStep = 1,
                        },
                        spacing = {
                            order = 3,
                            name = "Spacing",
                            desc = "Spacing between each arena frame",
                            type = "range",
                            min = 0,
                            max = 100,
                            step = 1,
                        },
                        growthDirection = {
                            order = 4,
                            name = "Growth Direction",
                            type = "select",
                            style = "radio",
                            values = growthValues,
                        },
                    },
                },
                sizing = {
                    order = 2,
                    name = "Sizing",
                    type = "group",
                    inline = true,
                    args = {
                        scale = {
                            order = 1,
                            name = "Scale",
                            type = "range",
                            min = 0.1,
                            max = 5.0,
                            softMin = 0.5,
                            softMax = 3.0,
                            step = 0.01,
                            bigStep = 0.1,
                            isPercent = true,
                        },
                        classIconFontSize = {
                            order = 2,
                            name = "Class Icon CD Font Size",
                            desc = "Only works with Blizzard cooldown count (not OmniCC)",
                            type = "range",
                            min = 2,
                            max = 48,
                            softMin = 4,
                            softMax = 32,
                            step = 1,
                        },
                    },
                },
            },
        },
        specIcon = {
            order = 2,
            name = "Spec Icons",
            type = "group",
            get = function(info) return info.handler.db.profile.layoutSettings[layoutName].specIcon[info[#info]] end,
            set = function(info, val) self:UpdateSpecIconSettings(info.handler.db.profile.layoutSettings[layoutName].specIcon, info, val) end,
            args = {
                positioning = {
                    order = 1,
                    name = "Positioning",
                    type = "group",
                    inline = true,
                    args = {
                        posX = {
                            order = 1,
                            name = "Horizontal",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                        posY = {
                            order = 2,
                            name = "Vertical",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                    },
                },
                sizing = {
                    order = 2,
                    name = "Sizing",
                    type = "group",
                    inline = true,
                    args = {
                        scale = {
                            order = 1,
                            name = "Scale",
                            type = "range",
                            min = 0.1,
                            max = 5.0,
                            softMin = 0.5,
                            softMax = 3.0,
                            step = 0.01,
                            bigStep = 0.1,
                            isPercent = true,
                        },
                    },
                },
            },
        },
        trinket = {
            order = 3,
            name = "Trinkets",
            type = "group",
            get = function(info) return info.handler.db.profile.layoutSettings[layoutName].trinket[info[#info]] end,
            set = function(info, val) self:UpdateTrinketSettings(info.handler.db.profile.layoutSettings[layoutName].trinket, info, val) end,
            args = {
                positioning = {
                    order = 1,
                    name = "Positioning",
                    type = "group",
                    inline = true,
                    args = {
                        posX = {
                            order = 1,
                            name = "Horizontal",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                        posY = {
                            order = 2,
                            name = "Vertical",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                    },
                },
                sizing = {
                    order = 2,
                    name = "Sizing",
                    type = "group",
                    inline = true,
                    args = {
                        scale = {
                            order = 1,
                            name = "Scale",
                            type = "range",
                            min = 0.1,
                            max = 5.0,
                            softMin = 0.5,
                            softMax = 3.0,
                            step = 0.01,
                            bigStep = 0.1,
                            isPercent = true,
                        },
                        fontSize = {
                            order = 3,
                            name = "Font Size",
                            desc = "Only works with Blizzard cooldown count (not OmniCC)",
                            type = "range",
                            min = 2,
                            max = 48,
                            softMin = 4,
                            softMax = 32,
                            step = 1,
                        },
                    },
                },
            },
        },
        racial = {
            order = 4,
            name = "Racials",
            type = "group",
            get = function(info) return info.handler.db.profile.layoutSettings[layoutName].racial[info[#info]] end,
            set = function(info, val) self:UpdateRacialSettings(info.handler.db.profile.layoutSettings[layoutName].racial, info, val) end,
            args = {
                positioning = {
                    order = 1,
                    name = "Positioning",
                    type = "group",
                    inline = true,
                    args = {
                        posX = {
                            order = 1,
                            name = "Horizontal",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                        posY = {
                            order = 2,
                            name = "Vertical",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                    },
                },
                sizing = {
                    order = 2,
                    name = "Sizing",
                    type = "group",
                    inline = true,
                    args = {
                        scale = {
                            order = 1,
                            name = "Scale",
                            type = "range",
                            min = 0.1,
                            max = 5.0,
                            softMin = 0.5,
                            softMax = 3.0,
                            step = 0.01,
                            bigStep = 0.1,
                            isPercent = true,
                        },
                        fontSize = {
                            order = 3,
                            name = "Font Size",
                            desc = "Only works with Blizzard cooldown count (not OmniCC)",
                            type = "range",
                            min = 2,
                            max = 48,
                            softMin = 4,
                            softMax = 32,
                            step = 1,
                        },
                    },
                },
            },
        },
        castBar = {
            order = 5,
            name = "Cast Bars",
            type = "group",
            get = function(info) return info.handler.db.profile.layoutSettings[layoutName].castBar[info[#info]] end,
            set = function(info, val) self:UpdateCastBarSettings(info.handler.db.profile.layoutSettings[layoutName].castBar, info, val) end,
            args = {
                positioning = {
                    order = 1,
                    name = "Positioning",
                    type = "group",
                    inline = true,
                    args = {
                        posX = {
                            order = 1,
                            name = "Horizontal",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                        posY = {
                            order = 2,
                            name = "Vertical",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                    },
                },
                sizing = {
                    order = 2,
                    name = "Sizing",
                    type = "group",
                    inline = true,
                    args = {
                        scale = {
                            order = 1,
                            name = "Scale",
                            type = "range",
                            min = 0.1,
                            max = 5.0,
                            softMin = 0.5,
                            softMax = 3.0,
                            step = 0.01,
                            bigStep = 0.1,
                            isPercent = true,
                        },
                        width = {
                            order = 2,
                            name = "Width",
                            type = "range",
                            min = 10,
                            max = 400,
                            step = 1,
                        },
                    },
                },
            },
        },
        dr = {
            order = 6,
            name = "Diminishing Returns",
            type = "group",
            get = function(info) return info.handler.db.profile.layoutSettings[layoutName].dr[info[#info]] end,
            set = function(info, val) self:UpdateDRSettings(info.handler.db.profile.layoutSettings[layoutName].dr, info, val) end,
            args = {
                positioning = {
                    order = 1,
                    name = "Positioning",
                    type = "group",
                    inline = true,
                    args = {
                        posX = {
                            order = 1,
                            name = "Horizontal",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                        posY = {
                            order = 2,
                            name = "Vertical",
                            type = "range",
                            min = -500,
                            max = 500,
                            softMin = -200,
                            softMax = 200,
                            step = 0.1,
                            bigStep = 1,
                        },
                        spacing = {
                            order = 3,
                            name = "Spacing",
                            type = "range",
                            min = 0,
                            max = 32,
                            softMin = 0,
                            softMax = 32,
                            step = 1,
                        },
                        growthDirection = {
                            order = 4,
                            name = "Growth Direction",
                            type = "select",
                            style = "radio",
                            values = growthValues,
                        },
                    },
                },
                sizing = {
                    order = 2,
                    name = "Sizing",
                    type = "group",
                    inline = true,
                    args = {
                        size = {
                            order = 1,
                            name = "Size",
                            type = "range",
                            min = 2,
                            max = 128,
                            softMin = 8,
                            softMax = 64,
                            step = 1,
                        },
                        borderSize = {
                            order = 2,
                            name = "Border Size",
                            type = "range",
                            min = 0,
                            max = 24,
                            softMin = 1,
                            softMax = 16,
                            step = 0.1,
                            bigStep = 1,
                        },
                        fontSize = {
                            order = 3,
                            name = "Font Size",
                            desc = "Only works with Blizzard cooldown count (not OmniCC)",
                            type = "range",
                            min = 2,
                            max = 48,
                            softMin = 4,
                            softMax = 32,
                            step = 1,
                        },
                    },
                },
            },
        },
    }

    return optionsTable
end

-- Persist changes before scheduling a protected layout update.
local function ApplySetting(self, db, info, val)
    if info and val ~= nil then db[info[#info]] = val end
    if InCombatLockdown() then self:QueueLayout(); return false end
    return true
end

function sArenaMixin:UpdateFrameSettings(db, info, val)
    if not ApplySetting(self, db, info, val) then return false end

    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "CENTER", db.posX, db.posY)
    self:SetScale(db.scale)

    local growthDirection = db.growthDirection
    local spacing = db.spacing

    for i = 1, 3 do
        local text = self["arena"..i].ClassIconCooldown.Text
        if text then
            text:SetFont(text.fontFile or "Fonts\\FRIZQT__.TTF", db.classIconFontSize, "OUTLINE")
        end
    end

    for i = 1, 3 do self["arena"..i]:ClearAllPoints() end
    self.arena1:SetPoint("CENTER", self, "CENTER", 0, 0)
    for i = 2, 3 do
        local frame = self["arena"..i]
        local prevFrame = self["arena"..i-1]
        if ( growthDirection == 1 ) then frame:SetPoint("TOP", prevFrame, "BOTTOM", 0, -spacing)
        elseif ( growthDirection == 2 ) then frame:SetPoint("BOTTOM", prevFrame, "TOP", 0, spacing)
        elseif ( growthDirection == 3 ) then frame:SetPoint("LEFT", prevFrame, "RIGHT", spacing, 0)
        elseif ( growthDirection == 4 ) then frame:SetPoint("RIGHT", prevFrame, "LEFT", -spacing, 0)
        end
    end
    return true
end

function sArenaMixin:UpdateCastBarSettings(db, info, val)
    if not ApplySetting(self, db, info, val) then return end

    for i = 1, 3 do
        local frame = self["arena"..i]

        frame.CastBar:ClearAllPoints()
        frame.CastBar:SetPoint("CENTER", frame, "CENTER", db.posX, db.posY)
        frame.CastBar:SetScale(db.scale)
        frame.CastBar:SetWidth(db.width)
    end
end

function sArenaMixin:UpdateDRSettings(db, info, val)
    if not ApplySetting(self, db, info, val) then return end
    local categories = self.drCategories

    for i = 1, 3 do
        local frame = self["arena"..i]
        frame:UpdateDRPositions()

        for n = 1, #categories do
            local dr = frame[categories[n]]

            dr:SetSize(db.size, db.size)
            dr.Border:ClearAllPoints()
            dr.Border:SetPoint("TOPLEFT", dr, "TOPLEFT", -db.borderSize, db.borderSize)
            dr.Border:SetPoint("BOTTOMRIGHT", dr, "BOTTOMRIGHT", db.borderSize, -db.borderSize)

            local text = dr.Cooldown.Text
            if text then
                text:SetFont(text.fontFile or "Fonts\\FRIZQT__.TTF", db.fontSize, "OUTLINE")
            end
        end
    end
end

function sArenaMixin:UpdateSpecIconSettings(db, info, val)
    if not ApplySetting(self, db, info, val) then return end

    for i = 1, 3 do
        local frame = self["arena"..i]

        frame.SpecIcon:ClearAllPoints()
        frame.SpecIcon:SetPoint("CENTER", frame, "CENTER", db.posX, db.posY)
        frame.SpecIcon:SetScale(db.scale)
    end
end

function sArenaMixin:UpdateTrinketSettings(db, info, val)
    if not ApplySetting(self, db, info, val) then return end

    for i = 1, 3 do
        local frame = self["arena"..i]

        frame.Trinket:ClearAllPoints()
        frame.Trinket:SetPoint("CENTER", frame, "CENTER", db.posX, db.posY)
        frame.Trinket:SetScale(db.scale)

        local text = self["arena"..i].Trinket.Cooldown.Text
        if text then
            text:SetFont(text.fontFile or "Fonts\\FRIZQT__.TTF", db.fontSize, "OUTLINE")
        end
    end
end

function sArenaMixin:UpdateRacialSettings(db, info, val)
    if not ApplySetting(self, db, info, val) then return end

    for i = 1, 3 do
        local frame = self["arena"..i]

        frame.Racial:ClearAllPoints()
        frame.Racial:SetPoint("CENTER", frame, "CENTER", db.posX, db.posY)
        frame.Racial:SetScale(db.scale)

        local text = self["arena"..i].Racial.Cooldown.Text
        if text then
            text:SetFont(text.fontFile or "Fonts\\FRIZQT__.TTF", db.fontSize, "OUTLINE")
        end
    end
end

sArenaMixin.optionsTable = {
    type = "group",
    childGroups = "tab",
    validate = validateCombat,
    args = {
        setLayout = {
            order = 1,
            name = "Layout",
            type = "select",
            style = "radio",
            get = function(info) return info.handler.db.profile.currentLayout end,
            set = "SetLayout",
            values = getLayoutTable,
        },
        test = {
            order = 2,
            name = "Test",
            type = "execute",
            func = "Test",
            width = "half",
        },
        hide = {
            order = 3,
            name = "Hide",
            type = "execute",
            func = "HideTest",
            width = "half",
        },
        dragNotice = {
    order = 4,
    name = "     " .. exclamation .. " Ctrl+shift+click to drag stuff",
    type = "description",
    fontSize = "medium",
    width = "full",  -- было 1.5
},
        layoutSettingsGroup = {
            order = 5,
            name = "Layout Settings",
            desc = "These settings apply only to the selected layout",
            type = "group",
            args = {},
        },
        globalSettingsGroup = {
            order = 6,
            name = "Global Settings",
            desc = "These settings apply to all layouts",
            type = "group",
            childGroups = "tree",
            args = {
                framesGroup = {
                    order = 1,
                    name = "Arena Frames",
                    type = "group",
                    args = {
                        portraitAuraMode = {
                            order = 4,
                            name = GetLocale() == "ruRU" and "Эффекты на портрете" or "Portrait aura mode",
                            desc = GetLocale() == "ruRU" and "Авто: sArena показывает контроль, BigDebuffs — остальные эффекты. Без BigDebuffs отображаются все эффекты." or "Auto: sArena shows CC, BigDebuffs shows other effects. Without BigDebuffs all effects are shown.",
                            type = "select", width = "full",
                            values = GetLocale() == "ruRU" and {
                                all = "Все эффекты", cc = "Только контроль", off = "Отключить эффекты на портрете", auto = "Автоматическая совместимость с BigDebuffs",
                            } or {all = "All effects", cc = "CC only", off = "Disable portrait auras", auto = "Automatic BigDebuffs compatibility"},
                            sorting = {"all", "cc", "off", "auto"},
                            get = function(info) return info.handler.db.profile.portraitAuraMode end,
                            set = function(info, val) info.handler:SetPortraitAuraMode(val) end,
                        },
                        statusText = {
                            order = 5,
                            name = "Status Text",
                            type = "group",
                            inline = true,
                            args = {
                                alwaysShow = {
                                    order = 1,
                                    name = "Always Show",
                                    desc = "If disabled, text only shows on mouseover",
                                    type = "toggle",
                                    get = function(info) return info.handler.db.profile.statusText.alwaysShow end,
                                    set = function(info, val)
                                        info.handler.db.profile.statusText.alwaysShow = val
                                        for i = 1, 3 do info.handler["arena"..i]:UpdateStatusTextVisible()
                                        end
                                    end,
                                },
                                usePercentage = {
                                    order = 2,
                                    name = "Use Percentage",
                                    type = "toggle",
                                    get = function(info) return info.handler.db.profile.statusText.usePercentage end,
                                    set =   function(info, val)
                                                info.handler.db.profile.statusText.usePercentage = val

                                                local _, instanceType = IsInInstance()
                                                if ( instanceType ~= "arena" and info.handler.testing ) then
                                                    info.handler:Test()
                                                else
                                                    for i = 1, 3 do
                                                        info.handler["arena"..i]:SetStatusText()
                                                    end
                                                end
                                            end,
                                },
                            },
                        },
                        misc = {
                            order = 6,
                            name = "Miscellaneous",
                            type = "group",
                            inline = true,
                            args = {
                                classColors = {
                                    order = 1,
                                    name = "Use Class Colors",
                                    desc = "When disabled, health bars will be green",
                                    type = "toggle",
                                    get = function(info) return info.handler.db.profile.classColors end,
                                    set = function(info, val)
                                        info.handler.db.profile.classColors = val
                                        if info.handler.testing then info.handler:Test() else
                                            for i = 1, 3 do info.handler["arena"..i]:UpdatePlayer() end
                                        end
                                    end,
                                },
                                uwowCustomRacials = {
                                    order = 3, name = "Uwow custom racial (Haymaker)", type = "toggle",
                                    get = function(info) return info.handler.db.profile.uwowCustomRacials end,
                                    set = function(info, val)
                                        local owner = info.handler
                                        owner.db.profile.uwowCustomRacials = val
                                        if owner.testing then owner:Test(); return end
                                        for i = 1, 3 do
                                            local frame = owner["arena"..i]
                                            if frame then
                                                if not val and frame.currentAuraSpellID == 287712 then
                                                    frame.currentAuraSpellID, frame.currentAuraTexture, frame.currentAuraDuration, frame.currentAuraSourceGUID = nil, nil, 0, nil
                                                end
                                                if not val and frame.visibleAura and frame.visibleAura.id == 287712 then frame.visibleAura = nil end
                                                frame:FindAura()
                                            end
                                        end
                                    end,
                                },
                                showNames = {
                                    order = 2,
                                    name = "Show Names",
                                    type = "toggle",
                                    get = function(info) return info.handler.db.profile.showNames end,
                                    set = function(info, val) info.handler.db.profile.showNames = val for i = 1, 3 do info.handler["arena"..i].Name:SetShown(val) end end,
                                },
                            },
                        },
                    },
                },
                drGroup = {
                    order = 2,
                    name = "Diminishing Returns",
                    type = "group",
                    args = {
                        categories = {
                            order = 1,
                            name = "Categories",
                            type = "multiselect",
                            get = function(info, key) return info.handler.db.profile.drCategories[key] end,
                            set = function(info, key, val)
                                info.handler.db.profile.drCategories[key] = val
                                if info.handler.testing then
                                    info.handler:Test()
                                elseif not val then
                                    for i = 1, 3 do info.handler["arena"..i]:ResetDRCategory(key) end
                                end
                            end,
                            values = drCategories,
                        },
                        dynamicIcons = {
                            order = 2,
                            name = "Dynamic Icons",
                            desc = "DR icons will show which spell triggered the DR",
                            type = "toggle",
                            get = function(info) return info.handler.db.profile.drDynamicIcons end,
                            set = function(info, val)
                                info.handler.db.profile.drDynamicIcons = val
                                if info.handler.testing then info.handler:Test() else
                                    for i = 1, 3 do
                                        local frame = info.handler["arena"..i]
                                        for _, category in ipairs(info.handler.drCategories) do
                                            local dr = frame[category]
                                            if dr.drEnd then dr.Icon:SetTexture((val and dr.lastDRSpell and GetSpellTexture(dr.lastDRSpell)) or info.handler.drIcons[category]) end
                                        end
                                    end
                                end
                            end,
                        },
                    },
                },
                racialGroup = {
                    order = 3,
                    name = "Racials",
                    type = "group",
                    args = {
                        categories = {
                            order = 1,
                            name = "Categories",
                            type = "multiselect",
                            get = function(info, key) return info.handler.db.profile.racialCategories[key] end,
                            set = function(info, key, val)
                                info.handler.db.profile.racialCategories[key] = val
                                if info.handler.testing then info.handler:Test() else
                                    for i = 1, 3 do info.handler["arena"..i]:UpdateRacial() end
                                end
                            end,
                            values = function() return sArenaMixin.racialCategoryNames or racialCategories end,
                        },
                    },
                },
            },
        },
    },
}
