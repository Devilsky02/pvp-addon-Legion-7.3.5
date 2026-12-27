-- helper to invert an array into a hashmap with indices as priorities
local function tInvert(t)
    local inverted = {}
    for i, v in ipairs(t) do
        if not inverted[v] then inverted[v] = i end
    end
    return inverted
end
sArenaMixin.interruptList = {
    [386071] = 6, -- Plus; only actual SPELL_INTERRUPT triggers FindInterrupt
    [1766] = 5,     -- Kick (Rogue)
    [2139] = 6,     -- Counterspell (Mage)
    [6552] = 4,     -- Pummel (Warrior)
    [19647] = 6,    -- Spell Lock (Warlock)
    [47528] = 3,    -- Mind Freeze (Death Knight)
    [57994] = 3,    -- Wind Shear (Shaman)
    [91802] = 2,    -- Shambling Rush (Death Knight, command/cast alias)
    [91807] = 2,    -- Shambling Rush: actual interrupt effect (DB2 SpellEffect 68, 2000 ms)
    [96231] = 4,    -- Rebuke (Paladin)
    [106839] = 4,   -- Skull Bash (Feral)
    [93985] = 4,    -- Skull Bash interrupt event alias (ATT / BigDebuffs Legion catalog)
    [115781] = 6,   -- Optical Blast (Warlock)
    [116705] = 4,   -- Spear Hand Strike (Monk)
    [132409] = 6,   -- Spell Lock (Warlock)
    [147362] = 3,   -- Countershot (Hunter)
    [171138] = 6,   -- Shadow Lock (Warlock)
    [183752] = 3,   -- Consume Magic (Demon Hunter)
    [187707] = 3,   -- Muzzle (Hunter)
    [212619] = 6,   -- Call Felhunter (Warlock)
    [119910] = 6,   -- Command Demon: Spell Lock
    [119911] = 6,   -- Command Demon: Optical Blast
    [171139] = 6,   -- Shadow Lock (Sacrifice)
    [171140] = 6,   -- Shadow Lock (Command Demon)
    [231665] = 3,   -- Avengers Shield (Paladin)
    [31935] = 3,    -- Avenger's Shield (base cast alias)
}

sArenaMixin.auraList = tInvert({
    -- Control only: stuns, incapacitate, disorient, silence, disarm, roots, interrupts.
    -- CCs
    213491, -- Demonic Trample stun aura
    226943, -- Mind Bomb (Legion stun)
    117526, -- Binding Shot (Legion stun)
    5211, -- Mighty Bash (Stun)
    108194, -- Asphyxiate (Unholy) (Stun)
    221562, -- Asphyxiate (Blood) (Stun)
    91797, -- Monstrous Blow (Mutated Ghoul) (Stun)
    210141, -- Zombie Explosion (Stun)
    199804, -- Between the Eyes (Stun)
    118905, -- Static Charge (Stun)
    1833, -- Cheap Shot (Stun)
    853, -- Hammer of Justice (Stun)
    179057, -- Chaos Nova (Stun)
    132169, -- Storm Bolt (Stun)
    408, -- Kidney Shot (Stun)
    163505, -- Rake (Stun)
    119381, -- Leg Sweep (Stun)
    89766, -- Axe Toss (Stun)
    30283, -- Shadowfury (Stun)
    24394, -- Intimidation (Stun)
    211881, -- Fel Eruption (Stun)
    91800, -- Gnaw (Stun)
    205630, -- Illidan's Grasp (Stun)
    208618, -- Illidan's Grasp (Stun)
    203123, -- Maim (Stun)
    202244, -- Overrun
    200200, -- Holy Word: Chastise, Censure Talent (Stun)
    22703, -- Infernal Awakening (Stun)
    132168, -- Shockwave (Stun)
    20549, -- War Stomp (Stun)
    199085, -- Warpath (Stun)
    204437, -- Lightning Lasso (Stun)
    255723, -- Bull Rush (Stun)
    202346, -- Double Barrel (Stun)
    213688, -- Fel Cleave (Stun)
    204399, -- Earthfury (Stun)
    118345, -- Pulverize (Stun)
    171017, -- Meteor Strike (Infernal) (Stun)
    171018, -- Meteor Strike (Abyssal) (Stun)
    46968, -- Shockwave
    33786, -- Cyclone (Disorient)
    209753, -- Cyclone (Honor talent; matches DR table)
    5246, -- Intimidating Shout (Disorient)
    8122, -- Psychic Scream (Disorient)
    2094, -- Blind (Disorient)
    199743, -- Parley (display only; DR not inferred from replacement)
    605, -- Mind Control (Disorient)
    105421, -- Blinding Light (Disorient)
    207167, -- Blinding Sleet (Disorient)
    31661, -- Dragon's Breath (Disorient)
    207685, -- Sigil of Misery (Disorient)
    198909, -- Song of Chi-ji (Disorient)
    202274, -- Incendiary Brew (Disorient)
    118699, -- Fear (Disorient)
    6358, -- Seduction (Disorient)
    115268, -- Mesmerize (Shivarra) (Disorient)
    87204, -- Sin and Punishment (Disorient)
    236748, -- Intimidating Roar (Disorient)
    2637, -- Hibernate (Incapacitate; existing DR mapping)
    51514, -- Hex (Incapacitate)
    211004, -- Hex: Spider (Incapacitate)
    210873, -- Hex: Raptor (Incapacitate)
    211015, -- Hex: Cockroach (Incapacitate)
    211010, -- Hex: Snake (Incapacitate)
    196942, -- Hex: Voodoo Totem (Incapacitate)
    118, -- Polymorph (Incapacitate)
    61305, -- Polymorph: Black Cat (Incapacitate)
    28272, -- Polymorph: Pig (Incapacitate)
    61721, -- Polymorph: Rabbit (Incapacitate)
    61780, -- Polymorph: Turkey (Incapacitate)
    28271, -- Polymorph: Turtle (Incapacitate)
    161353, -- Polymorph: Polar Bear Cub (Incapacitate)
    126819, -- Polymorph: Porcupine (Incapacitate)
    161354, -- Polymorph: Monkey (Incapacitate)
    161355, -- Polymorph: Penguin (Incapacitate)
    161372, -- Polymorph: Peacock (Incapacitate)
    3355, -- Freezing Trap (Incapacitate)
    203337, -- Freezing Trap, Diamond Ice Honor Talent (Incapacitate)
    115078, -- Paralysis (Incapacitate)
    213691, -- Scatter Shot (Incapacitate)
    6770, -- Sap (Incapacitate)
    20066, -- Repentance (Incapacitate)
    200196, -- Holy Word: Chastise (Incapacitate)
    221527, -- Imprison, Detainment Honor Talent (Incapacitate)
    217832, -- Imprison (Incapacitate)
    99, -- Incapacitating Roar (Incapacitate)
    82691, -- Ring of Frost (Incapacitate)
    1776, -- Gouge (Incapacitate)
    107079, -- Quaking Palm (Incapacitate)
    236025, -- Enraged Maim (Incapacitate)
    197214, -- Sundering (Incapacitate)
    9484, -- Shackle Undead (Incapacitate)
    710, -- Banish (Incapacitate)
    6789, -- Mortal Coil (Incapacitate)
    64058, -- Psychic Horror disarm (display only; no new DR category)
    -- Interrupts
    1766, -- Kick (Rogue)
    2139, -- Counterspell (Mage)
    386071, -- Plus interrupt
    6552, -- Pummel (Warrior)
    19647, -- Spell Lock (Warlock)
    47528, -- Mind Freeze (Death Knight)
    57994, -- Wind Shear (Shaman)
    91802, -- Shambling Rush (Death Knight)
    96231, -- Rebuke (Paladin)
    106839, -- Skull Bash (Feral)
    115781, -- Optical Blast (Warlock)
    116705, -- Spear Hand Strike (Monk)
    132409, -- Spell Lock (Warlock)
    147362, -- Countershot (Hunter)
    171138, -- Shadow Lock (Warlock)
    183752, -- Consume Magic (Demon Hunter)
    187707, -- Muzzle (Hunter)
    212619, -- Call Felhunter (Warlock)
    231665, -- Avengers Shield (Paladin)
    -- Silences
    129597, -- Arcane Torrent (Legion silence)
    25046, -- Arcane Torrent (Legion silence)
    28730, -- Arcane Torrent (Legion silence)
    50613, -- Arcane Torrent (Legion silence)
    69179, -- Arcane Torrent (Legion silence)
    80483, -- Arcane Torrent (Legion silence)
    155145, -- Arcane Torrent (Legion silence)
    202719, -- Arcane Torrent (Legion silence)
    232633, -- Arcane Torrent (Legion silence)
    81261, -- Solar Beam
    202933, -- Spider Sting
    233022, -- Spider Sting 2
    1330, -- Garrote
    15487, -- Silence
    199683, -- Last Word
    47476, -- Strangulate
    31935, -- Avenger's Shield
    204490, -- Sigil of Silence
    217824, -- Shield of Virtue
    43523, -- Unstable Affliction Silence 1
    196364, -- Unstable Affliction Silence 2
    -- Disarms
    236077, -- Disarm
    236236, -- Disarm (Protection)
    209749, -- Faerie Swarm (Disarm)
    233759, -- Grapple Weapon
    207777, -- Dismantle
    -- Roots
    339, -- Entangling Roots
    170855, -- Entangling Roots (Nature's Grasp)
    201589, -- Entangling Roots (Tree of Life)
    235963, -- Entangling Roots (Feral honor talent)
    122, -- Frost Nova
    102359, -- Mass Entanglement
    64695, -- Earthgrab
    200108, -- Ranger's Net
    212638, -- Tracker's Net
    162480, -- Steel Trap
    204085, -- Deathchill
    233395, -- Frozen Center
    233582, -- Entrenched in Flame
    201158, -- Super Sticky Tar
    33395, -- Freeze
    228600, -- Glacial Spike
    116706, -- Disable
    45334, -- Immobilized
    53148, -- Charge (Hunter Pet)
    190927, -- Harpoon
    136634, -- Narrow Escape (unused?)
    198121, -- Frostbite
    207171, -- Winter is Coming
    -- Additional control aura variants from the existing BigDebuffs Legion catalog.
    5484, -- cc
    19386, -- cc
    19577, -- cc
    22570, -- cc
    61025, -- cc
    64044, -- cc
    77505, -- cc
    91807, -- roots
    96294, -- roots
    105771, -- roots
    115750, -- cc
    119910, -- interrupts
    119911, -- interrupts
    120086, -- cc
    130616, -- cc
    157997, -- roots
    171139, -- interrupts
    171140, -- interrupts
    187219, -- cc
    196932, -- cc
    196958, -- cc
    198653, -- cc
    199042, -- roots
    199512, -- cc
    200166, -- cc
    203126, -- cc
    204080, -- roots
    205290, -- cc
    206961, -- cc
    207165, -- cc
    209790, -- cc
    212331, -- roots
    212332, -- cc
    212337, -- cc
    212353, -- roots
    212365, -- cc
    212540, -- roots
    213427, -- cc
    220107, -- roots
    221792, -- cc
    224729, -- cc
    232055, -- cc
    238559, -- cc
})

-- Cast aliases must retain the same portrait priority as the primary interrupt.
for id, primary in pairs({[119910]=19647,[119911]=115781,[171139]=171138,[171140]=171138,[31935]=231665,[93985]=106839}) do
    sArenaMixin.auraList[id] = sArenaMixin.auraList[primary]
end
-- These aura variants already have a Legion DR mapping.
for id, primary in pairs({[61025]=118,[220107]=198121}) do
    sArenaMixin.auraList[id] = sArenaMixin.auraList[primary]
end

-- Retain Iterative14 CC categories independently of the full portrait catalog.
sArenaMixin.controlAuraList = sArenaMixin.auraList
sArenaMixin.fullAuraList = tInvert({
    213491, -- Demonic Trample stun aura
    -- Higher up = higher priority

    -- CCs
    226943, -- Mind Bomb (Legion stun)
    117526, -- Binding Shot (Legion stun)
    5211,   -- Mighty Bash (Stun)
    108194, -- Asphyxiate (Unholy) (Stun)
    221562, -- Asphyxiate (Blood) (Stun)
    91797,  -- Monstrous Blow (Mutated Ghoul) (Stun)
    210141, -- Zombie Explosion (Stun)
    199804, -- Between the Eyes (Stun)
    118905, -- Static Charge (Stun)
    1833,   -- Cheap Shot (Stun)
    853,    -- Hammer of Justice (Stun)
    179057, -- Chaos Nova (Stun)
    132169, -- Storm Bolt (Stun)
    408,    -- Kidney Shot (Stun)
    163505, -- Rake (Stun)
    119381, -- Leg Sweep (Stun)
    89766,  -- Axe Toss (Stun)
    30283,  -- Shadowfury (Stun)
    24394,  -- Intimidation (Stun)
    211881, -- Fel Eruption (Stun)
    91800,  -- Gnaw (Stun)
    205630, -- Illidan's Grasp (Stun)
    208618, -- Illidan's Grasp (Stun)
    203123, -- Maim (Stun)
    202244, -- Overrun
    200200, -- Holy Word: Chastise, Censure Talent (Stun)
    22703,  -- Infernal Awakening (Stun)
    132168, -- Shockwave (Stun)
    20549,  -- War Stomp (Stun)
    199085, -- Warpath (Stun)
    204437, -- Lightning Lasso (Stun)
    255723, -- Bull Rush (Stun)
    202346, -- Double Barrel (Stun)
    213688, -- Fel Cleave (Stun)
    204399, -- Earthfury (Stun)
    118345, -- Pulverize (Stun)
    171017, -- Meteor Strike (Infernal) (Stun)
    171018, -- Meteor Strike (Abyssal) (Stun)
    46968,  -- Shockwave


    33786,  -- Cyclone (Disorient)
    209753, -- Cyclone (Honor talent; matches DR table)
    5246,   -- Intimidating Shout (Disorient)
    8122,   -- Psychic Scream (Disorient)
    2094,   -- Blind (Disorient)
    199743, -- Parley (display only; DR not inferred from replacement)
    605,    -- Mind Control (Disorient)
    105421, -- Blinding Light (Disorient)
    207167, -- Blinding Sleet (Disorient)
    31661,  -- Dragon's Breath (Disorient)
    207685, -- Sigil of Misery (Disorient)
    198909, -- Song of Chi-ji (Disorient)
    202274, -- Incendiary Brew (Disorient)
    118699, -- Fear (Disorient)
    -- Legacy ID 1513 absent in both UWoW 26124 DB2 profiles.
    -- Legacy ID 10326 absent in both UWoW 26124 DB2 profiles.
    6358,   -- Seduction (Disorient)
    115268, -- Mesmerize (Shivarra) (Disorient)
    87204,  -- Sin and Punishment (Disorient)
    236748, -- Intimidating Roar (Disorient)

    2637,   -- Hibernate (Incapacitate; existing DR mapping)
    51514,  -- Hex (Incapacitate)
    211004, -- Hex: Spider (Incapacitate)
    210873, -- Hex: Raptor (Incapacitate)
    211015, -- Hex: Cockroach (Incapacitate)
    211010, -- Hex: Snake (Incapacitate)
    196942, -- Hex: Voodoo Totem (Incapacitate)
    118,    -- Polymorph (Incapacitate)
    61305,  -- Polymorph: Black Cat (Incapacitate)
    28272,  -- Polymorph: Pig (Incapacitate)
    61721,  -- Polymorph: Rabbit (Incapacitate)
    61780,  -- Polymorph: Turkey (Incapacitate)
    28271,  -- Polymorph: Turtle (Incapacitate)
    161353, -- Polymorph: Polar Bear Cub (Incapacitate)
    126819, -- Polymorph: Porcupine (Incapacitate)
    161354, -- Polymorph: Monkey (Incapacitate)
    161355, -- Polymorph: Penguin (Incapacitate)
    161372, -- Polymorph: Peacock (Incapacitate)
    3355,   -- Freezing Trap (Incapacitate)
    203337, -- Freezing Trap, Diamond Ice Honor Talent (Incapacitate)
    115078, -- Paralysis (Incapacitate)
    213691, -- Scatter Shot (Incapacitate)
    6770,   -- Sap (Incapacitate)
    20066,  -- Repentance (Incapacitate)
    200196, -- Holy Word: Chastise (Incapacitate)
    221527, -- Imprison, Detainment Honor Talent (Incapacitate)
    217832, -- Imprison (Incapacitate)
    99,     -- Incapacitating Roar (Incapacitate)
    82691,  -- Ring of Frost (Incapacitate)
    1776,   -- Gouge (Incapacitate)
    107079, -- Quaking Palm (Incapacitate)
    236025, -- Enraged Maim (Incapacitate)
    197214, -- Sundering (Incapacitate)
    9484,   -- Shackle Undead (Incapacitate)
    710,    -- Banish (Incapacitate)
    6789,   -- Mortal Coil (Incapacitate)

    64058,  -- Psychic Horror disarm (display only; no new DR category)

    -- Immunities
    642,    -- Divine Shield
    186265, -- Aspect of the Turtle
    45438,  -- Ice Block
    196555, -- Demon Hunter: Netherwalk
    47585,  -- Priest: Dispersion
    1022,   -- Blessing of Protection
    204018, -- Blessing of Spellwarding
    216113, -- Way of the Crane
    31224,  -- Cloak of Shadows
    212182, -- Smoke Bomb
    212183, -- Smoke Bomb
    8178,   -- Grounding Totem Effect
    199448, -- Blessing of Sacrifice
    236321, -- War Banner

    -- Interrupts
    1766,   -- Kick (Rogue)
    2139,   -- Counterspell (Mage)
    386071, -- Plus interrupt
    6552,   -- Pummel (Warrior)
    19647,  -- Spell Lock (Warlock)
    47528,  -- Mind Freeze (Death Knight)
    57994,  -- Wind Shear (Shaman)
    91802,  -- Shambling Rush (Death Knight)
    96231,  -- Rebuke (Paladin)
    106839, -- Skull Bash (Feral)
    115781, -- Optical Blast (Warlock)
    116705, -- Spear Hand Strike (Monk)
    132409, -- Spell Lock (Warlock)
    147362, -- Countershot (Hunter)
    171138, -- Shadow Lock (Warlock)
    183752, -- Consume Magic (Demon Hunter)
    187707, -- Muzzle (Hunter)
    212619, -- Call Felhunter (Warlock)
    231665, -- Avengers Shield (Paladin)

    -- Anti CCs
    23920,  -- Spell Reflection
    213610, -- Priest: Holy Ward
    213602, -- Priest: Greater Fade
    212295, -- Warlock: Nether Ward
    48707,  -- Death Knight: Anti-Magic Shell
    5384,   -- Hunter: Feign Death

    -- Silences
    129597, -- Arcane Torrent (Legion silence)
    25046, -- Arcane Torrent (Legion silence)
    28730, -- Arcane Torrent (Legion silence)
    50613, -- Arcane Torrent (Legion silence)
    69179, -- Arcane Torrent (Legion silence)
    80483, -- Arcane Torrent (Legion silence)
    155145, -- Arcane Torrent (Legion silence)
    202719, -- Arcane Torrent (Legion silence)
    232633, -- Arcane Torrent (Legion silence)
    81261,  -- Solar Beam
    202933, -- Spider Sting
    233022, -- Spider Sting 2
    1330,   -- Garrote
    15487,  -- Silence
    199683, -- Last Word
    47476,  -- Strangulate
    31935,  -- Avenger's Shield
    204490, -- Sigil of Silence
    217824, -- Shield of Virtue
    43523,  -- Unstable Affliction Silence 1
    196364, -- Unstable Affliction Silence 2


    -- Disarms
    236077, -- Disarm
    236236, -- Disarm (Protection)
    209749, -- Faerie Swarm (Disarm)
    233759, -- Grapple Weapon
    207777, -- Dismantle

    -- Roots
    339,    -- Entangling Roots
    170855, -- Entangling Roots (Nature's Grasp)
    201589, -- Entangling Roots (Tree of Life)
    235963, -- Entangling Roots (Feral honor talent)
    122,    -- Frost Nova
    102359, -- Mass Entanglement
    64695,  -- Earthgrab
    200108, -- Ranger's Net
    212638, -- Tracker's Net
    162480, -- Steel Trap
    204085, -- Deathchill
    233395, -- Frozen Center
    233582, -- Entrenched in Flame
    201158, -- Super Sticky Tar
    33395,  -- Freeze
    228600, -- Glacial Spike
    116706, -- Disable
    45334,  -- Immobilized
    53148,  -- Charge (Hunter Pet)
    190927, -- Harpoon
    136634, -- Narrow Escape (unused?)
    198121, -- Frostbite
    207171, -- Winter is Coming

    -- Offensive Buffs
    51271,  -- Death Knight: Pillar of Frost
    -- 47568,  -- Death Knight: Empower Rune Weapon
    207289, -- Death Knight: Unholy Frenzy (Legion ID; retail renamed)
    162264, -- Demon Hunter: Metamorphosis
    194223, -- Druid: Celestial Alignment
    102560, -- Druid: Incarnation: Chosen of Elune
    102543, -- Druid: Incarnation: King of the Jungle
    19574,  -- Hunter: Bestial Wrath
    193526, -- Hunter: Trueshot
    12042,  -- Mage: Arcane Power
    190319, -- Mage: Combustion
    198144, -- Mage: Ice Form
    -- 12472,  -- Mage: Icy Veins
    80353,  -- Mage: Time Warp
    152173, -- Monk: Serenity
    137639, -- Monk: Storm, Earth, and Fire
    31884,  -- Paladin: Avenging Wrath (Retribution)
    152262, -- Paladin: Seraphim
    231895, -- Paladin: Crusade
    197871, -- Priest: Dark Archangel
    -- 10060,  -- Priest: Power Infusion
    194249, -- Priest: Voidform
    13750,  -- Rogue: Adrenaline Rush
    121471, -- Rogue: Shadow Blades
    114050, -- Shaman: Ascendance (Elemental)
    114051, -- Shaman: Ascendance (Enhancement)
    2825,   -- Shaman: Bloodlust
    204361, -- Shaman: Bloodlust (Honor Talent)
    32182,  -- Shaman: Heroism
    204362, -- Shaman: Heroism (Honor Talent)
    191634, -- Shaman: Stormkeeper
    204366, -- Shaman: Thundercharge
    107574, -- Warrior: Avatar
    227847, -- Warrior: Bladestorm (Arms)
    1719,   -- Warrior: Recklessness

    -- Defensive Buffs
    48792,  -- Death Knight: Icebound Fortitude
    49039,  -- Death Knight: Lichborne
    145629, -- Death Knight: Anti-Magic Zone
    81256,  -- Death Knight: Dancing Rune Weapon
    55233,  -- Death Knight: Vampiric Blood
    212800, -- Demon Hunter: Blur
    188499, -- Demon Hunter: Blade Dance
    209426, -- Demon Hunter: Darkness
    102342, -- Druid: Ironbark
    22812,  -- Druid: Barkskin
    61336,  -- Druid: Survival Instincts
    117679, -- Druid: Incarnation: Tree of Life
    236696, -- Druid: Thorns
    53480,  -- Hunter: Roar of Sacrifice
    198111, -- Mage: Temporal Shield
    125174, -- Monk: Touch of Karma
    116849, -- Monk: Life Cocoon
    120954, -- Monk: Fortifying Brew
    122783, -- Monk: Diffuse Magic
    228050, -- Paladin: Guardian of the Forgotten Queen
    86659,  -- Paladin: Guardian of Ancient Kings
    210256, -- Paladin: Blessing of Sanctuary
    6940,   -- Paladin: Blessing of Sacrifice
    184662, -- Paladin: Shield of Vengeance
    31850,  -- Paladin: Ardent Defender
    210294, -- Paladin: Divine Favor
    216331, -- Paladin: Avenging Crusader
    31842,  -- Paladin: Avenging Wrath (Holy)
    205191, -- Paladin: Eye for an Eye
    498,    -- Paladin: Divine Protection
    47788,  -- Priest: Guardian Spirit
    33206,  -- Priest: Pain Suppression
    232707, -- Priest: Ray of Hope
    81782,  -- Priest: Power Word: Barrier
    15286,  -- Priest: Vampiric Embrace
    19236,  -- Priest: Desperate Prayer
    197862, -- Priest: Archangel
    47536,  -- Priest: Rapture
    207736, -- Rogue: Shadowy Duel
    5277,   -- Rogue: Evasion
    199754, -- Rogue: Riposte
    108271, -- Shaman: Astral Shift
    114052, -- Shaman: Ascendance (Restoration)
    104773, -- Warlock: Unending Resolve
    108416, -- Warlock: Dark Pact
    118038, -- Warrior: Die by the Sword
    12975,  -- Warrior: Last Stand
    871,    -- Warrior: Shield Wall
    213871, -- Warrior: Bodyguard
    -- Defensive Stance is persistent; never replace the class portrait with it.

    -- Refreshments
    167152, -- Mage Food

    -- Miscellaneous
    199450, -- Ultimate Sacrifice
    188501, -- Spectral Sight
    1044,   -- Blessing of Freedom
    41425,  -- Hypothermia
    66,     -- Invisibility fade effect
    96243,  -- Invisibility invis effect?
    110960, -- Greater Invisibility
    198158, -- Mass Invisibility

})

-- Allied-race buffs, lower priority than CC already in the list.
local maxPriority = 0
for _, v in pairs(sArenaMixin.fullAuraList) do if v > maxPriority then maxPriority = v end end
for i, id in ipairs({265226,274739,274740,274741,274742,291944,317829}) do
    if not sArenaMixin.fullAuraList[id] then sArenaMixin.fullAuraList[id] = maxPriority+i end
end

-- Cast aliases must retain the same portrait priority as the primary interrupt.
for id, primary in pairs({[119910]=19647,[119911]=115781,[171139]=171138,[171140]=171138,[31935]=231665,[93985]=106839}) do
    sArenaMixin.fullAuraList[id] = sArenaMixin.fullAuraList[primary]
end
-- These aura variants already have a Legion DR mapping.
for id, primary in pairs({[61025]=118,[220107]=198121}) do
    sArenaMixin.fullAuraList[id] = sArenaMixin.fullAuraList[primary]
end

-- Preserve original full-list priority and add the Legion control variants introduced in Iterative14.
local ordered = {}
for id, priority in pairs(sArenaMixin.controlAuraList) do
    if not sArenaMixin.fullAuraList[id] then ordered[#ordered+1] = {id, priority} end
end
table.sort(ordered, function(a,b) return a[2] < b[2] or (a[2] == b[2] and a[1] < b[1]) end)
-- Insert new control variants before the original non-control effects, without changing their original ordering.
local full = sArenaMixin.fullAuraList
local boundary = full[642] or 100
for id, priority in pairs(full) do if priority >= boundary then full[id] = priority + #ordered end end
for i, entry in ipairs(ordered) do full[entry[1]] = boundary+i-1 end
sArenaMixin.auraList = full

-- Public read-only classification for BigDebuffs arena integration.
function sArenaFrameMixin:IsPortraitControlSpell(id)
    if id == 287712 then return true end
    return id ~= 212183 and sArenaMixin.controlAuraList[id] ~= nil
end
