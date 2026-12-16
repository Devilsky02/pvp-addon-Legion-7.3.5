-- BigDebuffs Locale
-- https://wow.curseforge.com/projects/bigdebuffs/localization

local _, ns = ...
local required = {"AceAddon-3.0", "AceEvent-3.0", "AceHook-3.0", "AceDB-3.0", "AceDBOptions-3.0", "AceLocale-3.0", "AceConfig-3.0", "AceConfigDialog-3.0", "AceGUI-3.0"}
local function CompleteRegistry(stub)
    if not stub then return false end
    for _, major in ipairs(required) do
        local ok, lib = pcall(function() return stub(major, true) end)
        if not ok or not lib then return false end
    end
    return true
end
if CompleteRegistry(_G.UwowCompatLibStub) then
    ns.LibStub = _G.UwowCompatLibStub
elseif CompleteRegistry(_G.LibStub) then
    ns.LibStub = _G.LibStub
else
    error("BigDebuffs: compatible Ace3 libraries (including AceHook) required in BigDebuffs/libs or a loaded Ace3 addon.")
end
local UwowCompatLibStub = ns.LibStub
local L = UwowCompatLibStub("AceLocale-3.0"):NewLocale("BigDebuffs", "enUS", true)

L["Allow Blizzard and other addons to display countdown text on the icons"] = true
L["Anchor"] = true
L["Anchor to attach the BigDebuffs frames"] = true
L["Arena Frames"] = true
L["Author"] = true
L["Automatic"] = true
L["buffs_defensive"] = "Defensive Buffs"
L["buffs_offensive"] = "Offensive Buffs"
L["buffs_other"] = "Other Buffs"
L["cc"] = "Crowd Control"
L["Cooldown Count"] = true
L["Custom Priority"] = true
L["Custom Size"] = true
L["Dispellable CC"] = true
L["Dispellable PvE"] = true
L["Dispellable Roots"] = true
L["Enable BigDebuffs on raid frames"] = true
L["Enable BigDebuffs on the arena frames"] = true
L["Enable BigDebuffs on the focus frame"] = true
L["Enable BigDebuffs on the party frames"] = true
L["Enable BigDebuffs on the pet frame"] = true
L["Enable BigDebuffs on the player frame"] = true
L["Enable BigDebuffs on the target frame"] = true
L["Enable BigDebuffs on unit frames"] = true
L["Enabled"] = true
L["Focus Frame"] = true
L["Frames"] = true
L["Hide Other Debuffs"] = true
L["Hides other debuffs when BigDebuffs are displayed"] = true
L["Higher priority spells will take precedence regardless of duration"] = true
L["immunities"] = "Immunities"
L["immunities_spells"] = "Spell Immunities"
L["Increase Maximum Buffs"] = true
L["INNER"] = true
L["interrupts"] = "Interrupts"
L["LEFT"] = true
L["Manual"] = true
L["Max Debuffs"] = true
L["Other CC"] = true
L["Other Debuffs"] = true
L["Other Roots"] = true
L["Party Frames"] = true
L["Pet Frame"] = true
L["Player Frame"] = true
L["Priority"] = true
L["Raid Frames"] = true
L["Redirect Other Debuffs"] = true
L["Redirects other debuffs to the BigDebuffs anchor"] = true
L["RIGHT"] = true
L["roots"] = "Roots"
L["Set the custom size of this spell"] = true
L["Set the maximum number of debuffs displayed"] = true
L["Set the size of crowd control debuffs"] = true
L["Set the size of dispellable crowd control debuffs"] = true
L["Set the size of dispellable PvE debuffs"] = true
L["Set the size of dispellable roots"] = true
L["Set the size of interrupts"] = true
L["Set the size of other debuffs"] = true
L["Set the size of roots"] = true
L["Set the size of the frame"] = true
L["Set the size of warning debuffs"] = true
L["Sets the maximum buffs to 6"] = true
L["Show Crowd Control on the unit frames"] = true
L["Show Defensive Buffs on the unit frames"] = true
L["Show Immunities on the unit frames"] = true
L["Show Interrupts on the unit frames"] = true
L["Show Offensive Buffs on the unit frames"] = true
L["Show Other Buffs on the unit frames"] = true
L["Show Roots on the unit frames"] = true
L["Show Spell Immunities on the unit frames"] = true
L["Show spell information when mousing over the icon"] = true
L["Show this debuff if present while BigDebuffs are displayed"] = true
L["Show this spell on the raid frames"] = true
L["Show this spell on the unit frames"] = true
L["Show Tooltips"] = true
L["Size"] = true
L["special"] = "Special"
L["Spell ID"] = true
L["Spells"] = true
L["Target Frame"] = true
L["Toggle Test Mode"] = true
L["Unit Frames"] = true
L["Version"] = true
L["Visibility"] = true
L["Warning Debuffs"] = true

-- Legion 7.0 backport options
L["Nameplates"] = true
L["Timer text"] = true
L["Font"] = true
L["Font size"] = true
L["Font outline"] = true
L["None"] = true
L["Outline"] = true
L["Thick outline"] = true
L["Offset X"] = true
L["Offset Y"] = true
L["Anchor point"] = true
L["Relative point"] = true
L["Match frame height"] = true
L["TOP"] = true
L["BOTTOM"] = true
L["CENTER"] = true
L["TOPLEFT"] = true
L["TOPRIGHT"] = true
L["BOTTOMLEFT"] = true
L["BOTTOMRIGHT"] = true
L["Show additional class buffs"] = true
L["Large raids"] = true
L["Hide in large raids"] = true
L["Group size threshold"] = true
L["Enemy nameplates"] = true
L["Friendly nameplates"] = true
L["NPC nameplates"] = true
L["Enemy layout"] = true
L["Friendly layout"] = true
L["Separate friendly layout"] = true
L["debuffs_offensive"] = true
L["buffs_speed_boost"] = true

L["Raid preview"] = true
L["Nameplate preview"] = true

L["General settings"] = true

-- Native optional icon presentation
L["Icon highlight"] = true
L["Highlight BigDebuffs icons on raid and party frames"] = true
L["Dual nameplate layout"] = true
L["Show debuffs and interrupts on the right and buffs on the left"] = true
L["Highlight nameplate icons in either layout"] = true

L["Tracked helpful auras use the three extra raid buff slots; highest priority first."] = true
