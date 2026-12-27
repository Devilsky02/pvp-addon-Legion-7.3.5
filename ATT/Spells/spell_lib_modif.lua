local addon, A = ...
function A.LoadLegionModifiers()
do
-- Модификаторы Legion: ID способности -> ID таланта/артефакта, величина.
-- Сокращение КД, множители и дополнительные заряды; неизвестные эффекты не угадываются.
local E = A

-- Empty compatibility tables required by the original OmniCD engine.
-- Legion spell haste shortens the recharge of Brewmaster brews as well as
-- Holy Paladin Holy Shock / Light of Dawn and Paladin Judgment.  Preserve
-- base durations; convert to dynamic recharge only when the icon is built.
-- The local player's actual cooldown is authoritative via GetSpellCharges /
-- GetSpellCooldown when supported by the client.
E.spell_cdmod_by_haste = {
    [115308] = true, [119582] = true,
    [20473] = 65, [85222] = 65, [20271] = 65,
    [17962] = 267, [17877] = 267, -- Legion 7.3.5: haste scales charge recovery
    [22842] = 104, -- Guardian Frenzied Regeneration: 24s base, hasted recharge
}
E.spell_cdmod_by_aura_mult = {}
E.spell_noreset_onencounterend = {}
E.talentNameToRankIDs = {}
E.spellcast_linked = {}
E.spellcast_merged_updateoncast = {}
-- Goblin Rocket Jump and Rocket Barrage share category 1252 (90 sec)
-- in both the Original and Extended Legion 26124 DB2.
E.spellcast_shared_cdstart = { [69041] = {69070, 90}, [69070] = {69041, 90},
    [265221] = {208683, 30},
    -- Human/Undead shared honor lockout: do not overwrite a longer active cooldown.
    [59752] = {208683, 30}, [7744] = {208683, 30}, [20594] = {208683, 30},
    [208683] = {59752, 30, 7744, 30, 265221, 30, 20594, 30},
} -- Fireblood shared PvP lockout; server behaviour still needs live confirmation.
E.spell_auraremoved_cdstart_preactive = {}
E.spell_auraapplied_processspell = {}
E.spell_dispel_cdstart = {}
E.selfLimitedMinMaxReducer = {}
-- Legion item inspection retains these original OmniCD lookup interfaces.
E.item_merged = {}
E.item_equip_bonus = {}
-- Explicit ItemEffect relation (26124): Seal of Necrofantasia. Use
-- the equipped item snapshot, not IsSpellKnown for an item-only passive.
E.LegionItemModifiers = { [208228] = 137041, [212216] = 137223, [234653] = 144275, [235039] = 144242, [235273] = 144274, [235605] = 144293, [248044] = 151788, [248074] = 151799, [248101] = 151811, [248102] = 151812, [248117] = 151822 }
-- Exact 26124 ItemSet/ItemSetSpell relations, same in both supplied DB2 profiles.
E.LegionSetModifiers = {
    [251774] = { spec=581, count=4, items={152118,152119,152120,152121,152122,152123} }, -- ItemSet 1329, DB2 26124
    [212017] = { spec=267, count=4, items={138311,138314,138317,138320,138323,138373} },
    [242261] = { spec=65, count=2, items={147157,147158,147159,147160,147161,147162} },
    [242279] = { spec=261, count=4, items={147169,147170,147171,147172,147173,147174} },
    [251843] = { spec=256, count=2, items={152154,152155,152156,152157,152158,152159} },
}
E.item_set_bonus = {}
E.sync_cooldowns = { ALL = {} }
E.sync_in_raid = {}
E.sync_reset = {}
-- Сокращение КД: ID способности -> {ID таланта/артефакта, секунды, ...}
E.spell_cdmod_talents = {
    [20608] = { 207357, 600 }, -- Слуга королевы: Перерождение (Исцеление)
    -- DRUID: passive PvE talent reducers, no independent icons.
    -- 197061 Каменная кора: Железная кора (102342), -30 сек.
    [102342] = { 197061, 30 },
    -- 197073 Внутренний покой: Спокойствие (740), -60 сек.
    [740] = { 197073, 60 },
    [18562] = { 200383, 3 }, -- Изобилие: Быстрое восстановление
    -- DEATHKNIGHT: Overpowered Rune Weapon (honor talent), both variants.
    [47568] = { 233394, 120 },
    [207127] = { 233394, 120 },
    -- DEMONHUNTER
    [179057] = { 206477, 20 }, -- Высвобожденная мощь (60 -> 40 сек.)
    [189110] = { 207550, 8 },
    [191427] = { 235893, 120, 201460,{20,40,60,75,90,100,110,120}},
    [198793] = { 203551, 10 },
    -- HUNTER
    [193526] = { 203129, 20, 190462,{10,20,30,38,45,52,58,63}},
    -- Artifact traits: ONLY timer reducers, 2/10 seconds per rank respectively.
    [195676] = { 187301, { perRank = 2 } }, -- Mage: Everywhere at Once
    [184662] = { 184778, { perRank = 10 } }, -- Paladin: Deflection
    -- MAGE
    [110959] = { 210476, 45 },
    -- MONK
    -- Legion Celerity: Roll only; Chi Torpedo is an alternative talent.
    [109132] = { 115173, 5 },
    -- Light Brewing: 21s brew recharge to 18s before haste.
    [115308] = { 196721, 3 },
    [119582] = { 196721, 3 },
    [115310] = { 238058, { perRank = 10 } },
    [116849] = { 202424, 90 },
    [137639] = { 238059, { 5, 10, 15, 20, 24, 28, 31, 34 } },
    [152173] = { 238059, { 5, 10, 15, 20, 24, 28, 31, 34 } },
    -- PALADIN
    [6940] = { 209285, 60 },
    [31850] = { 209220, { perRank = 10 } },
    -- PRIEST
    [33206] = { 197713, { perRank = 10 } },
    [8122] = { 196704, 30 },
    [34861] = { 196429, { 3, 6, 10, 13, 16, 20, 23, 26 } },
    [47788] = { 196602, 150 },
    -- ROGUE
    [2983] = { 192345, { 3, 6, 10, 13, 16, 20, 23, 26 }, 197256,10},
    [13750] = { 202907, { 10, 18, 25, 31, 37, 42, 46, 49 } },
    [79140] = { 192349, { 10, 20, 30, 38, 44, 48, 52, 56 } },
    -- SHAMAN
    [79206] = { 192088, 60 },
    -- WARLOCK
    [80240] = { 196410, 20 },
    [200546] = { 196410, 20 }, -- Wreak Havoc talent also affects Bane of Havoc,
    [104773] = { 211131, { perRank = 10 }, 215223, 30 },
    -- WARRIOR
    [1719] = { 200870, 10, 198765,15},
    [6544] = { 203230, { perRank = 2 }, 202163, 15 },
    [100] = { 103827, 3 },
    [18499] = { 206320, 15, 223662, 15 },
    [73325] = { 196611,45 }, -- RC11 26124 verified effect relation
    [33076] = { 197034,2 }, -- RC11 26124 verified effect relation
    [62618] = { 197590,60 }, -- RC11 26124 verified effect relation
    [1160] = { 199023,10 }, -- UWoW 2019-05-20 + supplied SpellEffect: -10000 ms
    [167105] = { 202612,8 }, -- RC11 26124 verified effect relation
    [51514] = { 204268,20 }, -- RC11 26124 verified effect relation
    [196932] = { 204268,10 }, -- RC11 26124 verified effect relation
    [51490] = { 204403,15 }, -- RC11 26124 verified effect relation
    [108199] = { 206970,30 }, -- RC11 26124 verified effect relation
    [1856] = { 212081,45, 197256,30 }, -- Flickering Shadows: independent of PvP talent -- RC11 26124 verified effect relation
    [19574] = { 212668,10 },
    [186257] = { 197343,60 }, -- Pathfinder: base 180, learned 120 -- RC11 26124 verified effect relation
    [212552] = { 212763,15 }, -- RC11 26124 verified effect relation
    [119996] = { 216255,5 }, -- RC11 26124 verified effect relation
    [194223] = { 233750,60 }, -- RC11 26124 verified effect relation
    [102560] = { 233750,60 }, -- RC11 26124 verified effect relation
    [97462] = { 235941,120 }, -- RC11 26124 verified effect relation
    [106898] = { 236148,60 }, -- RC11 26124 verified effect relation
    [31224] = { 192323,{3,6,10,13,16,20,23,26} }, -- RC11 26124 verified effect relation
    [47585] = { 193642,{perRank=10} }, -- RC11 26124 verified effect relation
    [46584] = { 194916,60 }, -- RC11 26124 verified effect relation
    [17962] = { 212017,3 }, -- RC11 26124 verified effect relation
    [17877] = { 212017,3 }, -- RC11 26124 verified effect relation
    [85222] = { 242261,2 }, -- RC11 26124 verified effect relation
    [212283] = { 242279,5 }, -- T20 four-piece: flat 5 sec (DB2 aura 453; UWoW restored fix 2025-12)
    [194509] = { 251843,3 }, -- RC11 26124 verified effect relation
}

-- Multiplicative cooldown modifiers: spellID -> {modifier ID, multiplier, ...}
E.spell_cdmod_talents_mult = {
    [193786] = { 246035, 0.85 }, -- Boulderfist: SpellEffect 374522, charge category 1634 (optional ability).
    [204596] = { 209281, 0.8, 211489,0.75}, -- Quickened Sigils
    [207684] = { 209281, 0.8, 211489,0.75},
    [202137] = { 209281, 0.8, 211489,0.75},
    [202138] = { 209281, 0.8, 211489,0.75},
    -- Guardian talent: 33% cooldown reduction.
    [22812] = { 203965, 0.67, 200402, { perRank = 0.03 } }, -- Endless Spring, DB2; 4 ranks explain live 79.2s
    [61336] = { 203965, 0.67, 208228, 0.70 }, -- Plus 137041; equipment gating in PlusRules
    -- PALADIN: Unbreakable Spirit (114154), Holy talent: Divine Shield,
    -- Divine Protection and Lay on Hands recharge 30% faster only when
    -- the talent is actually chosen (do not create a passive icon).
    [1022] = { 200298, {0.95,0.90,0.85,0.80,0.75,0.70,0.65,0.60}, 186944, {0.90,0.80,0.70,0.60,0.50,0.40,0.30,0.20}, 216853, 0.67 },
    [204018] = { 216853, 0.67 }, -- Blessing of Spellwarding replacement, Protection PvP talent
    [1044] = { 200298, {0.95,0.90,0.85,0.80,0.75,0.70,0.65,0.60} },
    [6940] = { 200298, {0.95,0.90,0.85,0.80,0.75,0.70,0.65,0.60}, 216853, 0.67 },
    [642] = { 114154, 0.7, 213313,0.8},
    [498] = { 114154, 0.7 },
    [633] = { 114154, 0.7, 200326,{0.9091,0.83333,0.7693,0.7143,0.66667,0.625,0.588,0.555}},
    -- PRIEST: Fleeting Embrace (Legion PvP talent). Only active when PvP
    -- talents can be used; GroupInfo:IsTalentForPvpStatus enforces this.
    [15286] = { 199388, 0.5 },
    -- DEATHKNIGHT
    [49028] = { 233412, 0.5 },
    [47568] = { 212216, 0.9 },
    [207127] = { 212216, 0.9 },
    -- HUNTER
    [186257] = { 225092, 0.8, 203235, 0.5 },
    [186265] = { 225092, 0.8 },
    [186289] = { 225092, 0.8 },
    [186387] = { 190567, { perRank = 0.05 } },
    [213691] = { 190567, { perRank = 0.05 } }, -- Gust of Wind affects Scatter Shot replacement
    [187698] = { 203752, 0.8 },
    [187650] = { 203752, 0.8 },
    [191433] = { 203752, 0.8 },
    [236776] = { 203752, 0.8 }, -- DB2 effect 203752 class mask: High Explosive Trap
    [162488] = { 203752, 0.8 },
    [235450] = { 235463, 0 },
    [194277] = { 203752, 0.8 },
    -- WARRIOR
    [227847] = { 236308, 0.67 },
    [152277] = { 236308, 0.67 }, -- Storm of Destruction affects Ravager as well
    [115203] = { 202107,0.5 }, -- RC11 26124 verified effect relation
    [115176] = { 202200,0.5 }, -- RC11 26124 verified effect relation
    [115181] = { 202272,2 }, -- RC11 26124 verified effect relation
    [106898] = { 204012,0.5 }, -- RC11 26124 verified effect relation
    [190784] = { 204139,0.5 }, -- RC11 26124 verified effect relation
    [527] = { 213654,0 }, -- RC11 26124 verified effect relation
    [213634] = { 213654,0 }, -- RC11 26124 verified effect relation
    [213652] = { 234653,0.9 }, -- RC11 26124 verified effect relation
    [184092] = { 234653,0.9 }, -- RC11 26124 verified effect relation
    [102342] = { 235039,0.8 }, -- RC11 26124 verified effect relation
    [190778] = { 235605,0.5 }, -- RC11 26124 verified effect relation
    [205320] = { 248101,0.8 }, -- RC11 26124 verified effect relation
    [209202] = { 248102,0.75 }, -- RC11 26124 verified effect relation
}

-- Additional charges: spellID -> {talent ID, number of extra charges, ...}
E.spell_chmod_talents = {
    [61336] = { 208228, 1 }, -- DB2 effect aura 411, category 1469; native charge count takes precedence
    [185123] = { 203556, 1 }, -- Master of the Glaive: SpellEffect 314363, charge category 1612.
    -- DEATHKNIGHT
    [49576] = { 202727, 1 },
    [47568] = { 212216, 1 },
    [207127] = { 212216, 1 },
    -- DRUID
    [22842] = { 238085, 1 },
    [18562] = { 200383, 1 },
    -- WARRIOR
    [100] = { 103827, 1 },
    [6544] = { 199148, 2 },
    -- MAGE
    [122] = { 205036, 1 },
    -- MONK
    [109132] = { 115173, 1 }, -- Celerity: Roll
    [115308] = { 196721, 1 }, -- Light Brewing
    [119582] = { 196721, 1 }, -- Light Brewing
    -- PALADIN
    [190784] = { 230332, 1 },
    [1022] = { 199454, 1 },
    [1044] = { 199454, 1 },
    [6940] = { 199454, 1 },
    -- PRIEST
    [527] = { 196162, 1 }, -- Higher Purification: maximum 2, not 3
    [213634] = { 196162, 1 }, -- shared charge category 1509 (Purify Disease)
    [2050] = { 235587, 1 },
    -- ROGUE
    [185313] = { 238104, 1 }, -- Enveloping Shadows: Shadow Dance gains one charge
    -- SHAMAN
    [5394] = { 108283, 1 },
    [12294] = { 202593,1 }, -- RC11 26124 verified effect relation
    [20271] = { 204023,1 }, -- RC11 26124 verified effect relation
    [213652] = { 234653,1 }, -- RC11 26124 verified effect relation
    [184092] = { 234653,1 }, -- RC11 26124 verified effect relation
    [12051] = { 235273,1 }, -- RC11 26124 verified effect relation
    [121253] = { 248044,1 }, -- RC11 26124 verified effect relation
    [203720] = { 248074,1 }, -- RC11 26124 verified effect relation
    [218256] = { 248074,1 }, -- RC11 26124 verified effect relation
    [2565] = { 248117,1 }, -- RC11 26124 verified effect relation
    [23920] = { 248117,1 }, -- RC11 26124 verified effect relation
    [17962] = { 212017,1 }, -- RC11 26124 verified effect relation
    [17877] = { 212017,1 }, -- RC11 26124 verified effect relation
}

-- Conditional cooldown resets
E.spellcast_cdreset = {
    -- MAGE
    [122] = { 206431, 120 },
}

-- Confirmed reductions triggered by casts
E.spellcast_cdr = {
    -- HUNTER
    [120679] = { 253, 1, 12, 19574, false },
    [217200] = { 253, 1, 12, 19574, false }, -- Dire Frenzy replaces Dire Beast; same 26124 Bestial Wrath reduction
}

-- Aliases / multiple cast IDs for the same tracked ability
E.spellcast_merged = {
    -- OTHER: trigger or target is not a standalone tracked spell
    [11327] = 1856,
    [115356] = 17364, -- Windstrike replaces Stormstrike during Ascendance
    [16979] = 102401,
    [25046] = 28730,
    [28880] = 59544,
    [33697] = 20572,
    [33702] = 20572,
    [49376] = 102401,
    [50613] = 28730,
    [59542] = 59544,
    [59543] = 59544,
    [59545] = 59544,
    [59547] = 59544,
    [59548] = 59544,
    [69179] = 28730,
    [77761] = 106898,
    [77764] = 106898,
    [80483] = 28730,
    [91800] = 47481,
    [91838] = 47484,
    [93985] = 106839,
    [102383] = 102401,
    [102416] = 102401,
    [102417] = 102401,
    [110960] = 110959,
    [111859] = 108501,
    [111895] = 108501,
    [111896] = 108501,
    [111897] = 108501,
    [111898] = 108501,
    [119910] = 19647,
    [119911] = 115781,
    [120954] = 115203,
    [121093] = 59544,
    [129597] = 28730,
    [132409] = 19647,
    [155145] = 28730,
    [202719] = 28730,
    [232633] = 28730,
    -- 162264 is the transformation aura, including the Demonic proc.
    -- Only the manual 191427 cast starts the long cooldown.
    [212801] = 195676,
    [202768] = 202767,
    [202771] = 202767,
    [203819] = 203720,
    [207744] = 204021,
    [212800] = 198589,
}

-- Shared Brewmaster recharge: using one brew updates the other one as well.
E.LegionSharedChargeGroups = {
    [119582] = 115308,
}
for spellID, sibling in pairs(E.LegionSharedChargeGroups) do
    -- E.hash_spelldb is created later in initialization. Read the native
    -- spell database, and keep the configured base only as a fallback for
    -- unrelated shared-CD callers; Legion brew casts use each icon's own
    -- talent- and haste-adjusted duration in GroupInfo:ProcessSpell().
    local duration = 21
    for _, entry in ipairs(E.spell_db.MONK or {}) do
        if entry.spellID == spellID and type(entry.duration) == "number" then
            duration = entry.duration
            break
        end
    end
    E.spellcast_shared_cdstart[spellID] = { sibling, duration }
    E.spellcast_shared_cdstart[sibling] = { spellID, duration }
end

-- Real cooldown synchronization (Legion 7.3.5): include every player-castable
-- tracked class ability, plus racials.  The active spell set is then narrowed
-- by the player's specialization, learned talents, and actual bar icons inside
-- CM:AssignSpellIDsToCooldownSyncIDs().  Pet cooldowns remain CLEU-based.
-- Cauterize (86949) is passive: the proc/lockout aura, not a ready
-- GetSpellCooldown sample, starts its internal cooldown.
-- Do NOT include item spells: GetSpellCooldown(spellID) does not convey the
-- cooldown of the equipped item slot for many Legion trinkets.
for class, entries in pairs(E.spell_db) do
    if class == "RACIAL" or (class ~= "PVPTRINKET" and class ~= "TRINKET") then
        local ids = class == "RACIAL" and E.sync_cooldowns.ALL or {}
        if class ~= "RACIAL" then E.sync_cooldowns[class] = ids end
        for _, spell in ipairs(entries) do
            if not spell.pet and spell.spellID and spell.duration and spell.spellID ~= 86949 and spell.spellID ~= 20608 then
                ids[spell.spellID] = { false }
                E.sync_in_raid[spell.spellID] = true
            end
        end
    end
end

-- The Legion honor medallion is cast as a SPELL rather than activated
-- from an item slot; it can therefore use native cooldown synchronization.
E.sync_cooldowns.ALL[208683] = { false }
E.sync_in_raid[208683] = true

-- Exactly known honor passives for servers that omit selected-talent API.
-- Never infer PvP talent choices from class or specialization alone.
E.LegionPvpPassiveSpellIDs = { [203283]=true, [248443]=true, [199454]=true, [216853]=true, [199148]=true, [202727]=true, [199388]=true, [196162]=true, [235587]=true, [202424]=true, [236308]=true, [203235]=true, [202428]=true, [235893]=true, [203129]=true, [196602]=true, [210476]=true, [233412]=true, [233394]=true, [196611]=true, [197590]=true, [198765]=true, [199023]=true, [202107]=true, [202200]=true, [202272]=true, [204268]=true, [204269]=true, [204403]=true, [211489]=true, [212081]=true, [212668]=true, [213654]=true, [216255]=true, [233750]=true, [235941]=true, [236148]=true } -- confirmed honor passives

-- These passive artifact traits are not talent-row choices.  Inspect.lua
-- advertises them only when the client reports them learned/known.
-- Event-driven modifiers (not independent cooldown icons). Static rules above
-- and these consumers define the working artifact allowlist.
E.LegionAdditionalArtifactTraits = { 201468, 200872, 202918, 203754, 203749, 195345,
    191512, 195266, 215773, 238079, 238138 }
-- Build the working modifier index once, rather than traversing all cooldown rules on each Inspect.
E.LegionModifierIDSet, E.LegionModifierIDs = {}, {}
local function addModifier(id)
    if type(id)=="number" and not E.LegionModifierIDSet[id] then
        E.LegionModifierIDSet[id]=true
        E.LegionModifierIDs[#E.LegionModifierIDs+1]=id
    end
end
for _,rulesByAbility in ipairs({E.spell_cdmod_talents,E.spell_cdmod_talents_mult,E.spell_chmod_talents}) do
    for _,rules in pairs(rulesByAbility) do for i=1,#rules,2 do addModifier(rules[i]) end end
end
for _,id in ipairs(E.LegionAdditionalArtifactTraits) do addModifier(id) end
-- PvP priority event consumers, not independent icons.
for _,id in ipairs({155148,203283,207126,204074,234299,200209,248443,198943,218612,251774}) do addModifier(id) end
table.sort(E.LegionModifierIDs)
-- Rank-dependent passives: unknown ranks must not be assumed fully learned.
E.LegionRankedArtifactTraits = { [195266]=true, [200298]=true, [186944]=true, [200402]=true, [187301]=true, [184778]=true, [238058]=true, [238059]=true, [197713]=true, [203749]=true, [203230]=true, [211131]=true, [190567]=true, [192349]=true, [192345]=true, [202907]=true, [195345]=true, [196429]=true, [209220]=true, [190462]=true, [192323]=true, [193642]=true, [200326]=true, [201460]=true }

-- Finalize OmniCD native caches, icons and cast-event filters.

end
do
-- Legion artifact weapons and CD-relevant traits from 36 specialization snapshots.
-- Full diagnostic catalogue is retained outside the runtime; no passive icon is inferred.
-- Includes explicitly referenced engine IDs and known unresolved mechanics.
local E = A
E.LegionArtifactWeapons = {
    [62]={127857},
    [63]={128820,133959},
    [64]={128862},
    [65]={128823},
    [66]={128866,128867},
    [70]={120978},
    [71]={128910},
    [72]={128908,134553},
    [73]={128289,128288},
    [102]={128858},
    [103]={128860,128859},
    [104]={128821,128822},
    [105]={128306},
    [250]={128402},
    [251]={128292,128293},
    [252]={128403},
    [253]={128861},
    [254]={128826},
    [255]={128808},
    [256]={128868},
    [257]={128825},
    [258]={128827,133958},
    [259]={128870,128869},
    [260]={128872,134552},
    [261]={128476,128479},
    [262]={128935,128936},
    [263]={128819,128873},
    [264]={128911,128934},
    [265]={128942},
    [266]={128943,137246},
    [267]={128941},
    [268]={128938},
    [269]={128940,133948},
    [270]={128937},
    [577]={127829,127830},
    [581]={128832,128831},
}
E.LegionArtifactTraitSpecs = {
    [62]={[187301]=true,[224968]=true},
    [63]={[194466]=true,[215773]=true},
    [64]={[195345]=true,[214634]=true},
    [65]={[200298]=true,[200326]=true,[200652]=true},
    [66]={[209202]=true,[209220]=true,[209285]=true},
    [70]={[184778]=true,[186944]=true,[205273]=true},
    [71]={[209577]=true},
    [72]={[200870]=true,[200872]=true,[205545]=true},
    [73]={[203230]=true,[203524]=true},
    [102]={[202767]=true,[202918]=true},
    [103]={[210722]=true},
    [104]={[200402]=true,[200851]=true,[238085]=true},
    [105]={[208253]=true},
    [250]={[205223]=true},
    [251]={[190778]=true,[238079]=true},
    [252]={[220143]=true},
    [253]={[197343]=true,[207068]=true},
    [254]={[190462]=true,[190567]=true,[204147]=true},
    [255]={[203415]=true,[203749]=true,[203752]=true,[203754]=true,[225092]=true},
    [256]={[197713]=true,[207946]=true},
    [257]={[196429]=true,[208065]=true},
    [258]={[193642]=true,[205065]=true},
    [259]={[192323]=true,[192345]=true,[192349]=true,[192759]=true,[238138]=true},
    [260]={[202665]=true,[202907]=true},
    [261]={[197256]=true,[209782]=true},
    [262]={[191512]=true,[205495]=true},
    [263]={[204945]=true},
    [264]={[207357]=true,[207778]=true},
    [265]={},
    [266]={[211131]=true,[211714]=true},
    [267]={[196586]=true,[215223]=true},
    [268]={[214326]=true},
    [269]={[195266]=true,[205320]=true,[238059]=true},
    [270]={[238058]=true},
    [577]={[201460]=true,[201467]=true,[201468]=true},
    [581]={[207407]=true},
}
E.LegionArtifactTraitIDs = {}
for _,ids in pairs(E.LegionArtifactTraitSpecs) do for id in pairs(ids) do E.LegionArtifactTraitIDs[id]=true end end
-- Max effective ranks from the supplied ArtifactPowerRank / ArtifactPower / Artifact DB2.
-- This is the highest defined rank, not MaxPurchasableRank (relics add ranks).
E.LegionArtifactRankLimits = {
    [184778]=8, [186944]=8, [187301]=8, [190462]=8, [190567]=8, [190778]=1, [191512]=1, [192323]=8,
    [192345]=8, [192349]=8, [192759]=1, [193642]=8, [194466]=1, [195266]=8, [195345]=8, [196429]=8,
    [196586]=1, [197256]=1, [197343]=1, [197713]=8, [200298]=8, [200326]=8, [200402]=8, [200652]=1,
    [200851]=1, [200870]=1, [200872]=1, [201460]=8, [201467]=1, [201468]=1, [202665]=1, [202767]=1,
    [202907]=8, [202918]=1, [203230]=8, [203415]=1, [203524]=1, [203749]=8, [203752]=1, [203754]=1,
    [204147]=1, [204945]=1, [205065]=1, [205223]=1, [205273]=1, [205320]=1, [205495]=1, [205545]=1,
    [207068]=1, [207357]=1, [207407]=1, [207778]=1, [207946]=1, [208065]=1, [208253]=1, [209202]=1,
    [209220]=8, [209285]=1, [209577]=1, [209782]=1, [210722]=1, [211131]=8, [211714]=1, [214326]=1,
    [214634]=1, [215223]=1, [215773]=1, [220143]=1, [224968]=1, [225092]=1, [238058]=8, [238059]=8,
    [238079]=1, [238085]=1, [238138]=1,
}
function E:LegionValidArtifactRank(spec,id,base,total)
    local scope=self.LegionArtifactTraitSpecs[spec]
    local cap=self.LegionArtifactRankLimits[id]
    return scope and scope[id] and cap and type(base)=="number" and type(total)=="number"
        and base>=0 and base%1==0 and total%1==0 and base<=total and total<=cap
end


end
do
-- Legion artifact rank snapshots; read-only, never open protected UI.
local E = A
local function rankOK(n) return type(n)=="number" and n>=0 and n<=100 and n==math.floor(n) end
-- Legion's currentRank is the effective rank (including bonusRanks).
-- Some custom clients expose different layouts. Reject inconsistent pairs.
function E:LegionDecodeArtifactRank(currentRank, bonusRanks)
    if not rankOK(currentRank) then return nil end
    if not rankOK(bonusRanks) or bonusRanks>currentRank then return nil end
    return currentRank-bonusRanks,currentRank
end
function E:LegionArtifactEquipmentStatus(specID)
    local expected=self.LegionArtifactWeapons and self.LegionArtifactWeapons[specID]
    if not expected or not GetInventoryItemID then return nil end
    local main=GetInventoryItemID("player",16)
    if not main then return nil end -- slot may be temporarily unavailable during login
    for _,id in ipairs(expected) do if main==id then return true end end
    return false
end
local function fingerprint()
    if not GetInventoryItemLink then return nil end
    local main=GetInventoryItemLink("player",16)
    if not main then return nil end
    return main.."|"..(GetInventoryItemLink("player",17) or "")
end
local function profileKey(specID)
    if not UnitName or not UnitClass then return nil end
    local name,realm=UnitName("player")
    if not realm or realm=="" then realm=GetRealmName and GetRealmName() end
    local _,class=UnitClass("player")
    if not name or not realm or not class then return nil end
    return class..":"..realm..":"..name..":"..tostring(specID)
end
-- The persisted scan table belongs to this addon instance, not the global namespace.
function E:LegionBindScanDB(saved)
    if type(saved.legionScan)~="table" then saved.legionScan={} end
    self.legionScanDB=saved.legionScan
end
function E:LegionInvalidateArtifactSnapshot(specID)
    local db=self.legionScanDB
    local key=profileKey(specID)
    if key and type(db)=="table" and type(db.legionRankSnapshots)=="table" then
        db.legionRankSnapshots[key]=nil
    end
end
-- One API reader for the working cache and the explicitly requested full scan.
-- Only the diagnostic mode resolves names/icons or keeps non-CD powers.
local function validID(n) return type(n)=="number" and n>0 and n<100000000 and n%1==0 end
function E:LegionReadArtifact(diagnostic, specID)
    local frame,api=_G.ArtifactFrame,C_ArtifactUI
    if type(api)~="table" or type(api.GetPowers)~="function" or type(api.GetPowerInfo)~="function" then
        return nil,"artifact API unavailable"
    end
    if not frame or type(frame.IsShown)~="function" or not frame:IsShown() then
        return nil,"open the ARTIFACT TRAITS window first (Shift+right-click artifact weapon)"
    end
    local ok,powers=pcall(api.GetPowers)
    if not ok or type(powers)~="table" or #powers==0 then return nil,"artifact UI has no powers" end
    local item,alt,name,texture,ap,points
    if type(api.GetArtifactInfo)=="function" then
        local success
        success,item,alt,name,texture,ap,points=pcall(api.GetArtifactInfo)
        if not success then item,alt=nil,nil end
    end
    local capture={itemID=validID(item) and item or nil,altItemID=validID(alt) and alt or nil,
        name=type(name)=="string" and name or nil,icon=texture,artifactPower=type(ap)=="number" and ap or nil,
        purchasedRanks=type(points)=="number" and points or nil,powers={},powerCount=0,investedCount=0,
        complete=true,capturedAt=type(time)=="function" and time() or 0,
        source="opened_artifact_window",completeness="ranks_only_not_cooldown_effects"}
    local keep=not diagnostic and self.LegionArtifactTraitSpecs[specID]
    -- GetPowers is documented as an array. A sparse/duplicate response cannot
    -- establish a complete snapshot; do not overwrite a known-good cache.
    local slots,highest,seen=0,0,{}
    for k,powerID in pairs(powers) do
        if not validID(k) or not validID(powerID) then capture.complete=false
        else
            slots=slots+1;highest=math.max(highest,k)
            if seen[powerID] then capture.complete=false end
            seen[powerID]=true
        end
    end
    if slots~=highest then capture.complete=false end
    for _,powerID in ipairs(powers) do
        local success,a,b,c,d,e=pcall(api.GetPowerInfo,powerID)
        if success and validID(powerID) then
            local id,cost,rank,maxRank,bonus
            if type(a)=="table" then id,cost,rank,maxRank,bonus=a.spellID,a.cost,a.currentRank,a.maxRank,a.bonusRanks
            else id,cost,rank,maxRank,bonus=a,b,c,d,e end
            if validID(id) and rankOK(rank) then
                capture.powerCount=capture.powerCount+1
                if rank>0 then capture.investedCount=capture.investedCount+1 end
                if diagnostic or keep and keep[id] and self.LegionModifierIDSet[id] then
                    local entry={powerID=powerID,spellID=id,rank=rank,maxRank=type(maxRank)=="number" and maxRank or nil,
                        bonusRanks=type(bonus)=="number" and bonus or nil,cost=type(cost)=="number" and cost or nil}
                    if diagnostic and GetSpellInfo then local success,spellName,_,icon=pcall(GetSpellInfo,id);if success then entry.name,entry.icon=spellName,icon end end
                    capture.powers[powerID]=entry
                    if not diagnostic and self:LegionDecodeArtifactRank(rank,bonus)==nil then capture.complete=false end
                end
            else capture.complete=false end
        else capture.complete=false end
    end
    if capture.powerCount==0 then return nil,"artifact API returned no valid trait ranks" end
    return capture
end

function E:LegionArtifactRankSnapshot(specID,capture)
    local equipped=GetInventoryItemID and GetInventoryItemID("player",16)
    local link,key=fingerprint(),profileKey(specID)
    local keep=self.LegionArtifactTraitSpecs[specID]
    -- A known non-artifact weapon is negative evidence even if its item
    -- link is temporarily unavailable. Do not allow a stale spellbook
    -- passive to override the equipment check.
    if self:LegionArtifactEquipmentStatus(specID)==false then
        self:LegionInvalidateArtifactSnapshot(specID)
        return {},"noMatchingArtifact"
    end
    if not equipped or not link or not key or not keep then return nil end
    if type(capture)~="table" then capture=self:LegionReadArtifact(false,specID) end
    if type(capture)=="table" and capture.complete==true and validID(capture.powerCount) and type(capture.powers)=="table" and (capture.itemID==equipped or capture.altItemID==equipped) then
        local snapshot,consistent={},true
        for _,entry in pairs(capture.powers) do
            if type(entry)~="table" then consistent=false;break end
            local id=entry.spellID
            if keep[id] and self.LegionModifierIDSet[id] then
                local base,total=self:LegionDecodeArtifactRank(entry.rank,entry.bonusRanks)
                if not self:LegionValidArtifactRank(specID,id,base,total) or snapshot[id] and (snapshot[id].base~=base or snapshot[id].total~=total) then
                    consistent=false;break
                end
                snapshot[id]={base=base,total=total}
            end
        end
        if consistent then
            local db=self.legionScanDB
            if type(db)=="table" then
                if type(db.legionRankSnapshots)~="table" then db.legionRankSnapshots={} end
                db.legionRankSnapshots[key]={schema=2,link=link,ranks=snapshot}
            end
            return snapshot,"liveArtifactUI"
        end
    end
    local db=self.legionScanDB
    local cached=type(db)=="table" and type(db.legionRankSnapshots)=="table" and db.legionRankSnapshots[key]
    if type(cached)=="table" and cached.schema==2 and cached.link==link and type(cached.ranks)=="table" then
        -- Migrate the old cache in place; historical diagnostic scans stay intact.
        local ranks=cached.ranks
        for id, trait in pairs(ranks) do
            if not keep[id] or not self.LegionModifierIDSet[id] then ranks[id]=nil
            elseif type(trait)~="table" or not self:LegionValidArtifactRank(specID,id,trait.base,trait.total) then
                db.legionRankSnapshots[key]=nil;return nil
            end
        end
        return ranks,"sameWeaponSnapshot"
    end
end

-- Two metadata values travel through the existing ^M key/value section.
-- Legacy clients safely ignore the named keys. They receive purchased rank
-- in ^T, not a relic-inflated rank that would leak into PvP.
function E:LegionEffectiveArtifactRank(talents,spellID,instancedPvP)
    if type(talents)~="table" then return nil,false end
    local base,total=talents["LA_BASE_"..spellID],talents["LA_TOTAL_"..spellID]
    if rankOK(base) and rankOK(total) and total>=base then
        local rank=instancedPvP and base or total
        return rank>0 and rank or false,true
    end
    return nil,false
end

end
do
-- Legion 7.3.5 selected-honor-talent helpers.
-- This module is data-driven for all 12 playable classes. It does not
-- mistake an unselected honor-talent grid entry for a selected spell.
local E = A
if E.TocVersion < 70000 or E.TocVersion >= 80000 then return end

local type, pairs, tostring = type, pairs, tostring
-- Explicit live-audit exclusions must not be reintroduced by automatic discovery.
local excluded = { [91797]=true, [206940]=true, [44425]=true, [108853]=true, [201152]=true, [203135]=true, [140118]=true }
E.LegionExcludedAutomaticSpells = excluded
E.LegionPvpStats = E.LegionPvpStats or {seen={}, added={}, missing={}}

-- A selected honor talent can replace an existing class spell without
-- changing its icon texture. Keep one cooldown icon, not both variants.
-- Only verified Legion replacements go in this table.
E.LegionPvpReplacements = {
    PRIEST = { [586] = 213602 }, -- Fade -> Greater Fade
    DRUID = { [22570] = 236026 }, -- Maim -> Enraged Maim (Feral)
    MAGE = { [12472] = 198144 }, -- Icy Veins -> Ice Form (Frost PvP)
    SHAMAN = { [108271] = 210918 }, -- Astral Shift -> Ethereal Form
    WARRIOR = { [355] = 205800, [23920] = 213915 }, -- Taunt -> Oppressor
    HUNTER = { [34477] = 248518, [186387] = 213691 }, -- Misdirection -> Interlope
    PALADIN = { [62124] = 207028, [31842] = 216331, [86659] = 228049, [213644] = 236186 },
    DEATHKNIGHT = { [56222] = 207018 },
    WARLOCK = { [80240] = 200546 },
}
-- Index verified PvP replacements as well as explicitly marked entries.
local pvpReplacementIDs = {}
for _, replacements in pairs(E.LegionPvpReplacements) do
    for _, id in pairs(replacements) do pvpReplacementIDs[id] = true end
end
function E:LegionIsPvpSpell(id)
    local entry = self.hash_spelldb and self.hash_spelldb[id]
    return pvpReplacementIDs[id] or (entry and (entry.legionScanned == 'PVP' or entry.legionPvpDynamic)) or false
end
-- Talent selections use true for ordinary talent rows and 'PVP' for honor talents.
E.LegionPveReplacements = {
    MAGE = { [1953] = 212653, [31687] = 205024 }, -- Lonely Winter disables Water Elemental; passive has no icon
    DRUID = { [106951] = 102543, [194223] = 102560, [99] = 236748 },
    PRIEST = { [8122] = 205369, [34433] = { [256] = 123040, [258] = 200174 } },
    MONK = { [137639] = 152173, [109132] = 115008 },
    HUNTER = { [187698] = 194277, [187650] = 162488, [120679] = 217200 },
    DEATHKNIGHT = { [49206] = 207349, [47568] = 207127, [43265] = 152280 },
    ROGUE = { [2094] = 199743 },
    WARLOCK = { [17962] = 17877 },
    PALADIN = { [1022] = 204018, [31884] = 231895, [184092] = 213652 },
    SHAMAN = { [51514] = 196932, [198067] = 192249 },
    WARRIOR = { [227847] = 152277 },
}
function E:LegionChosenAbilityReplacement(class, baseSpellID, talents, spec, pvpActive)
    if type(talents) ~= 'table' then return nil end
    local pvp = self.LegionPvpReplacements[class]
    local pvpID = pvp and pvp[baseSpellID]
    if pvpActive and pvpID and talents[pvpID] == 'PVP' then return pvpID end
    local pve = self.LegionPveReplacements[class]
    local pveID = pve and pve[baseSpellID]
    if type(pveID) == 'table' then pveID = pveID[spec] end
    local selected = pveID and talents[pveID]
    if selected == true or type(selected) == 'number' and selected > 0 then return pveID end
end

-- Some Legion/private servers expose selected IDs with a different
-- return convention. This decoder accepts (talentID) and (isFree, talentID),
-- but never treats a boolean or an arbitrary column as a talentID.
local function validID(id)
    return type(id) == 'number' and id > 0 and id <= 2147483647 and id % 1 == 0
end
function E:LegionSelectedPvpTalentID(first, second)
    if validID(first) then return first end
    -- Legion's native return is (isRowFree, selectedTalentID).
    -- A free row is not a selection, even if a stale ID is returned.
    if first == false or first == nil then
        if validID(second) then return second end
    end
end

-- Native API takes only row; try fork-specific signature only on failure.
function E:LegionReadPvpRow(row, group)
    if type(GetPvpTalentRowSelectionInfo) ~= 'function' then return end
    local ok, first, second = pcall(GetPvpTalentRowSelectionInfo, row)
    if not ok or (first == nil and second == nil) then
        ok, first, second = pcall(GetPvpTalentRowSelectionInfo, row, group, false, 'player')
    end
    if ok then return self:LegionSelectedPvpTalentID(first, second) end
end

-- The original Legion honor grid is authoritative. GetPvpTalentInfo was
-- removed in 8.0, so slot-based APIs alone miss selections on 7.3.5.
function E:LegionReadPvpGrid(group, isInspect, unit)
    local selected, readable, readRows = {}, false, {}
    if type(GetPvpTalentInfo) ~= 'function' then return selected, readable, readRows end
    for row=1,6 do
        local readCells=0
        for col=1,3 do
            local ok, id, name, texture, chosen, _, spellID = pcall(GetPvpTalentInfo, row, col, group, isInspect, unit)
            if ok and validID(id) and validID(spellID) and chosen~=nil then
                readable = true;readCells=readCells+1
                if chosen == true or chosen == 1 then
                    selected[spellID] = {talentID=id, spellID=spellID, name=name, texture=texture, selected=true, row=row, column=col}
                    readRows[row]=true;break -- only one honor talent per native row
                end
            end
        end
        if readCells==3 then readRows[row]=true end
    end
    return selected, readable, readRows
end

-- Read each native honor row independently. The grid has priority; a
-- partial grid must not suppress evidence from the other rows. Fork slot
-- APIs have different slot numbering, so use the talent's reported row
-- whenever possible. Never merge contradictory talents into a known row.
function E:LegionReadSelectedPvp(group, isInspect, unit, specAPI)
    local grid, readable, covered = self:LegionReadPvpGrid(group, isInspect, unit)
    local selected, selectedIDs, candidateIDs = {}, {}, {}
    local count = 0
    for spellID, entry in pairs(grid) do
        selected[spellID], selectedIDs[entry.talentID] = true, true
        covered[entry.row] = true; count = count + 1
    end
    local function add(id, rowHint)
        if not validID(id) or selectedIDs[id] or candidateIDs[id] then return end
        candidateIDs[id] = true
        if type(GetPvpTalentInfoByID) ~= 'function' then return end
        local ok, returned, _, _, chosen, _, spellID, _, row = pcall(GetPvpTalentInfoByID,id,group,isInspect,unit)
        if not ok or returned ~= id or not validID(spellID) or not (chosen == true or chosen == 1) then return end
        if not (type(row)=='number' and row>=1 and row<=6 and row%1==0) then row=rowHint end
        if row and covered[row] then return end
        -- A rowless fallback is safe only if no native grid selections exist.
        -- Otherwise it could reintroduce a stale alternate talent in a known row.
        if not row and readable then return end
        if count >= 6 then return end
        if row then covered[row]=true end
        if not selected[spellID] then count=count+1 end
        selected[spellID], selectedIDs[id]=true,true
    end
    if not isInspect then
        for row=1,6 do
            if not covered[row] then add(self:LegionReadPvpRow(row,group),row) end
        end
    end
    if count < 6 and type(specAPI)=='table' then
        if isInspect and type(specAPI.GetInspectSelectedPvpTalent)=='function' then
            for slot=1,6 do
                local ok,first,second=pcall(specAPI.GetInspectSelectedPvpTalent,unit,slot)
                if ok then add(self:LegionSelectedPvpTalentID(first,second)) end
            end
        elseif not isInspect then
            if type(specAPI.GetPvpTalentSlotInfo)=='function' then
                for slot=1,6 do
                    local ok,data=pcall(specAPI.GetPvpTalentSlotInfo,slot)
                    if ok and type(data)=='table' then add(data.selectedTalentID) end
                end
            end
            if type(specAPI.GetAllSelectedPvpTalentIDs)=='function' then
                local ok,ids=pcall(specAPI.GetAllSelectedPvpTalentIDs)
                if ok and type(ids)=='table' then
                    for _,id in ipairs(ids) do add(id) end
                end
            end
        end
    end
    if not isInspect and count < 6 and type(GetPvpTalentInfoBySpecialization)=='function' then
        local index=GetSpecialization and GetSpecialization()
        if type(index)=='number' and index>0 then
            for row=1,6 do
                if not covered[row] and count<6 then
                    for col=1,3 do
                        local ok,id,_,_,chosen,_,spellID=pcall(GetPvpTalentInfoBySpecialization,index,row,col)
                        if ok and (chosen==true or chosen==1) and validID(spellID) then
                            if not selected[spellID] then count=count+1 end
                            selected[spellID],covered[row]=true,true
                            if validID(id) then selectedIDs[id]=true end
                            break
                        end
                    end
                end
            end
        end
    end
    return selected, readable, selectedIDs, covered
end


end
end
