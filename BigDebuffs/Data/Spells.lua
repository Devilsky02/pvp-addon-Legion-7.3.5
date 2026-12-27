-- BigDebuffs by Jordon; Legion aura data.
local _, data = ...
-- Show one of these when a big debuff is displayed
data.WarningDebuffs = {
	212183, -- Smoke Bomb
	81261, -- Solar Beam
	233490, -- Unstable Affliction
	233496, -- Unstable Affliction
	233497, -- Unstable Affliction
	233498, -- Unstable Affliction
	233499, -- Unstable Affliction
	34914, -- Vampiric Touch
}

data.Spells = {

	-- Interrupts

	[1766] = { type = "interrupts", duration = 5 }, -- Kick (Rogue)
	[2139] = { type = "interrupts", duration = 6 }, -- Counterspell (Mage)
	[386071] = { type = "interrupts", duration = 6 }, -- Plus: observed interrupt only
	[6552] = { type = "interrupts", duration = 4 }, -- Pummel (Warrior)
	[19647] = { type = "interrupts", duration = 6 }, -- Spell Lock (Warlock)
	[47528] = { type = "interrupts", duration = 3 }, -- Mind Freeze (Death Knight)
	[57994] = { type = "interrupts", duration = 3 }, -- Wind Shear (Shaman)
	[91802] = { type = "interrupts", duration = 2 }, -- Shambling Rush (Death Knight)
	[96231] = { type = "interrupts", duration = 4 }, -- Rebuke (Paladin)
	[106839] = { type = "interrupts", duration = 4 }, -- Skull Bash (Feral)
	[115781] = { type = "interrupts", duration = 6 }, -- Optical Blast (Warlock)
	[116705] = { type = "interrupts", duration = 4 }, -- Spear Hand Strike (Monk)
	[132409] = { type = "interrupts", duration = 6 }, -- Spell Lock (Warlock)
	[147362] = { type = "interrupts", duration = 3 }, -- Countershot (Hunter)
	[171138] = { type = "interrupts", duration = 6 }, -- Shadow Lock (Warlock)
	[183752] = { type = "interrupts", duration = 3 }, -- Consume Magic (Demon Hunter)
	[187707] = { type = "interrupts", duration = 3 }, -- Muzzle (Hunter)
	[212619] = { type = "interrupts", duration = 6 }, -- Call Felhunter (Warlock)
	[231665] = { type = "interrupts", duration = 3 }, -- Avengers Shield (Paladin)

	-- Death Knight

	[47476] = { type = "cc" }, -- Strangulate 
	[48707] = { type = "immunities_spells" }, -- Anti-Magic Shell
	[48792] = { type = "buffs_defensive" }, -- Icebound Fortitude
	[49028] = { type = "buffs_offensive" }, -- Dancing Rune Weapon
	[51271] = { type = "buffs_offensive" }, -- Pillar of Frost
	[55233] = { type = "buffs_defensive" }, -- Vampiric Blood
	[77606] = { type = "buffs_other" }, -- Dark Simulacrum
	[91797] = { type = "cc" }, -- Monstrous Blow
	[91800] = { type = "cc" }, -- Gnaw
	[108194] = { type = "cc" }, -- Asphyxiate
		[221562] = { type = "cc", parent = 108194 }, -- Asphyxiate (Blood)
	[152279] = { type = "buffs_offensive" }, -- Breath of Sindragosa
	[194679] = { type = "buffs_defensive" }, -- Rune Tap
	[194844] = { type = "buffs_defensive" }, -- Bonestorm
	[204080] = { type = "roots" }, -- Frostbite
	[206977] = { type = "buffs_defensive" }, -- Blood Mirror
	[207127] = { type = "buffs_offensive" }, -- Hungering Rune Weapon
	[207167] = { type = "cc" }, -- Blinding Sleet
	[207171] = { type = "cc" }, -- Winter is Coming
	[207256] = { type = "buffs_offensive" }, -- Obliteration
	[207319] = { type = "buffs_defensive" }, -- Corpse Shield
	[212332] = { type = "cc" }, -- Smash
		[212337] = { type = "cc", parent = 212332 }, -- Powerful Smash
	[212552] = { type = "buffs_defensive" }, -- Wraith Walk (author defensive priority)
	[219809] = { type = "buffs_defensive" }, -- Tombstone
	[223929] = { type = "buffs_other" }, -- Necrotic Wound

	-- Demon Hunter

	[179057] = { type = "cc" }, -- Chaos Nova
	[187827] = { type = "buffs_defensive" }, -- Metamorphosis
	[188499] = { type = "buffs_defensive" }, -- Blade Dance
	[188501] = { type = "buffs_offensive" }, -- Spectral Sight (author offensive priority)	
	[204490] = { type = "cc" }, -- Sigil of Silence
	[205629] = { type = "buffs_defensive" }, -- Demonic Trample
	[213491] = { type = "cc" }, -- Demonic Trample stun aura
	[205630] = { type = "cc" }, -- Illidan's Grasp
		[208618] = { type = "cc", parent = 205630 }, -- Illidan's Grasp (throw stun)
	[206649] = { type = "buffs_other" }, -- Eye of Leotheras
	[207685] = { type = "cc" }, -- Sigil of Misery

	[211048] = { type = "buffs_offensive" }, -- Chaos Blades
	[211881] = { type = "cc" }, -- Fel Eruption
	[212800] = { type = "buffs_defensive" }, -- Blur
		[196555] = { type = "immunities" }, -- Netherwalk
	[218256] = { type = "buffs_defensive" }, -- Empower Wards
	[221527] = { type = "cc" }, -- Imprison (Detainment Honor Talent)
		[217832] = { type = "cc", parent = 221527 }, -- Imprison (Baseline Undispellable)
	[227225] = { type = "buffs_defensive" }, -- Soul Barrier

	-- Druid

	[99] = { type = "cc" }, -- Incapacitating Roar
		[236748] = { type = "cc", parent = 99 }, -- Intimidating Roar
	[339] = { type = "roots" }, -- Entangling Roots
	[235963] = { type = "roots", parent = 339 }, -- Earthen Grasp (Feral PvP); real aura duration, not its 15s cooldown
	[2637] = { type = "cc" }, -- Hibernate (use observed aura duration)
	[740] = { type = "buffs_defensive" }, -- Tranquility
	[1850] = { type = "buffs_other" }, -- Dash
	[5211] = { type = "cc" }, -- Mighty Bash
	[5217] = { type = "buffs_offensive" }, -- Tiger's Fury
	[22812] = { type = "buffs_defensive" }, -- Barkskin
	[22842] = { type = "buffs_defensive" }, -- Frenzied Regeneration
	[29166] = { type = "buffs_offensive" }, -- Innervate
	[33891] = { type = "buffs_offensive" }, -- Incarnation: Tree of Life
	[45334] = { type = "roots" }, -- Wild Charge
	[61336] = { type = "buffs_defensive" }, -- Survival Instincts
	[81261] = { type = "cc" }, -- Solar Beam
	[102342] = { type = "buffs_defensive" }, -- Ironbark
	[102359] = { type = "roots" }, -- Mass Entanglement
	[102543] = { type = "buffs_offensive" }, -- Incarnation: King of the Jungle
	[102558] = { type = "buffs_offensive" }, -- Incarnation: Guardian of Ursoc
	[102560] = { type = "buffs_offensive" }, -- Incarnation: Chosen of Elune
	[106951] = { type = "buffs_offensive" }, -- Berserk
	[155835] = { type = "buffs_defensive" }, -- Bristling Fur
	[163505] = { type = "cc" }, -- Rake
	[194223] = { type = "buffs_offensive" }, -- Celestial Alignment
	[200851] = { type = "buffs_defensive" }, -- Rage of the Sleeper
	[202244] = { type = "cc" }, -- Overrun PvP stun aura (26124)
	[202425] = { type = "buffs_offensive" }, -- Warrior of Elune
	[204399] = { type = "cc" }, -- Earthfury

	[209749] = { type = "cc" }, -- Faerie Swarm (Slow/Disarm)
	[209753] = { type = "cc", priority = true }, -- Cyclone
		[33786] = { type = "cc", parent = 209753 }, -- Cyclone
		[113506] = { type = "cc", parent = 209753 }, -- Cyclone (Legion LossOfControlFrame variant)
	[22570] = { type = "cc" }, -- Maim
		[203123] = { type = "cc", parent = 22570 }, -- Maim
		[236025] = { type = "cc", parent = 22570 }, -- Enraged Maim (Feral Honor Talent)

	-- Hunter

	[136] = { type = "buffs_defensive", nounitFrames = true, nonameplates = true, noraidFrames = true }, -- Mend Pet
	[3355] = { type = "cc" }, -- Freezing Trap
	[201158] = { type = "roots" }, -- Super Sticky Tar root aura (26124)
	[5384] = { type = "buffs_defensive" }, -- Feign Death
	[19386] = { type = "cc" }, -- Wyvern Sting
	[19574] = { type = "buffs_offensive" }, -- Bestial Wrath
	[19577] = { type = "cc" }, -- Intimidation
		[24394] = { type = "cc", parent = 19577 }, -- Intimidation
	[53480] = { type = "buffs_defensive" }, -- Roar of Sacrifice (Hunter Pet Skill)
	[117526] = { type = "cc" }, -- Binding Shot Stun
	[131894] = { type = "buffs_offensive" }, -- A Murder of Crows (Beast Mastery, Marksmanship)
		[206505] = { type = "buffs_offensive", parent = 131894 }, -- A Murder of Crows (Survival)
	[186265] = { type = "buffs_defensive" }, -- Aspect of the Turtle
	[186289] = { type = "buffs_offensive" }, -- Aspect of the Eagle
	[238559] = { type = "cc" }, -- Bursting Shot
	[193526] = { type = "buffs_offensive" }, -- Trueshot
	[193530] = { type = "buffs_offensive" }, -- Aspect of the Wild
	[199483] = { type = "buffs_defensive" }, -- Camouflage
	[202914] = { type = "debuffs_offensive" }, -- Spider Sting (Armed)
		[202933] = { type = "cc" }, -- Spider Sting (Silenced)
		[233022] = { type = "cc", parent = 202933 }, -- Spider Sting (Silenced)
	[209790] = { type = "cc" }, -- Freezing Arrow
	[209997] = { type = "buffs_defensive" }, -- Play Dead
	[213691] = { type = "cc" }, -- Scatter Shot

	-- Mage

	[66] = { type = "buffs_offensive" }, -- Invisibility
		[110959] = { type = "buffs_defensive" }, -- Greater Invisibility
	[118] = { type = "cc" }, -- Polymorph
		[28271] = { type = "cc", parent = 118 }, -- Polymorph Turtle
		[28272] = { type = "cc", parent = 118 }, -- Polymorph Pig
		[61025] = { type = "cc", parent = 118 }, -- Polymorph Serpent
		[61305] = { type = "cc", parent = 118 }, -- Polymorph Black Cat
		[61721] = { type = "cc", parent = 118 }, -- Polymorph Rabbit
		[61780] = { type = "cc", parent = 118 }, -- Polymorph Turkey
		[126819] = { type = "cc", parent = 118 }, -- Polymorph Porcupine
		[161353] = { type = "cc", parent = 118 }, -- Polymorph Polar Bear Cub
		[161354] = { type = "cc", parent = 118 }, -- Polymorph Monkey
		[161355] = { type = "cc", parent = 118 }, -- Polymorph Penguin
		[161372] = { type = "cc", parent = 118 }, -- Polymorph Peacock
	[122] = { type = "roots" }, -- Frost Nova
		[33395] = { type = "roots", parent = 122 }, -- Freeze
	[11426] = { type = "buffs_defensive" }, -- Ice Barrier
	[12042] = { type = "buffs_offensive" }, -- Arcane Power
	[12051] = { type = "buffs_offensive" }, -- Evocation
	[12472] = { type = "buffs_offensive" }, -- Icy Veins
		[198144] = { type = "buffs_offensive", parent = 12472 }, -- Ice Form
	[31661] = { type = "cc" }, -- Dragon's Breath
	[45438] = { type = "immunities" }, -- Ice Block
		[41425] = { type = "buffs_other" }, -- Hypothermia
	[80353] = { type = "buffs_offensive" }, -- Time Warp
	[82691] = { type = "cc" }, -- Ring of Frost
	[108839] = { type = "buffs_offensive" }, -- Ice Floes
	[157997] = { type = "roots" }, -- Ice Nova
	[190319] = { type = "buffs_offensive" }, -- Combustion
	[198111] = { type = "buffs_defensive" }, -- Temporal Shield
	[198158] = { type = "buffs_offensive" }, -- Mass Invisibility
	[198064] = { type = "buffs_defensive" }, -- Prismatic Cloak
		[198065] = { type = "buffs_defensive", parent = 198064 }, -- Prismatic Cloak
	[205025] = { type = "buffs_offensive" }, -- Presence of Mind
	[228600] = { type = "roots" }, -- Glacial Spike Root

	-- Monk

	[115078] = { type = "cc" }, -- Paralysis
	[115203] = { type = "buffs_defensive" }, -- Fortifying Brew (Brewmaster)
		[201318] = { type = "buffs_defensive", parent = 115203 }, -- Fortifying Brew (Windwalker Honor Talent)
		[243435] = { type = "buffs_defensive", parent = 115203 }, -- Fortifying Brew (Mistweaver)
	[116706] = { type = "roots" }, -- Disable
	[116849] = { type = "buffs_defensive" }, -- Life Cocoon
	[119381] = { type = "cc" }, -- Leg Sweep
	[122278] = { type = "buffs_defensive" }, -- Dampen Harm
	[122470] = { type = "buffs_defensive" }, -- Touch of Karma
	[122783] = { type = "buffs_defensive" }, -- Diffuse Magic
	[137639] = { type = "buffs_offensive" }, -- Storm, Earth, and Fire
	[198909] = { type = "cc" }, -- Song of Chi-Ji
	[201325] = { type = "buffs_defensive" }, -- Zen Meditation
		[115176] = { type = "buffs_defensive", parent = 201325 }, -- Zen Meditation
	[202162] = { type = "buffs_defensive" }, -- Guard
	[202274] = { type = "cc" }, -- Incendiary Brew
	[216113] = { type = "buffs_defensive" }, -- Way of the Crane
	[232055] = { type = "cc" }, -- Fists of Fury
		[120086] = { type = "cc", parent = 232055 }, -- Fists of Fury
	[233759] = { type = "cc" }, -- Grapple Weapon

	-- Paladin

	[498] = { type = "buffs_defensive" }, -- Divine Protection
	[642] = { type = "immunities" }, -- Divine Shield
	[853] = { type = "cc" }, -- Hammer of Justice
	[1022] = { type = "buffs_defensive" }, -- Blessing of Protection
		[204018] = { type = "immunities_spells" }, -- Blessing of Spellwarding
	[1044] = { type = "buffs_defensive" }, -- Blessing of Freedom
	[6940] = { type = "buffs_defensive" }, -- Blessing of Sacrifice
		[199448] = { type = "buffs_defensive", parent = 6940 }, -- Blessing of Sacrifice (Ultimate Sacrifice Honor Talent)
	[20066] = { type = "cc" }, -- Repentance
	[31821] = { type = "buffs_defensive" }, -- Aura Mastery
	[31850] = { type = "buffs_defensive" }, -- Ardent Defender
	[31884] = { type = "buffs_offensive" }, -- Avenging Wrath (Protection/Retribution)
		[31842] = { type = "buffs_offensive", parent = 31884 }, -- Avenging Wrath (Holy)
		[216331] = { type = "buffs_offensive", parent = 31884 }, -- Avenging Crusader (Holy Honor Talent)
		[231895] = { type = "buffs_offensive", parent = 31884 }, -- Crusade (Retribution Talent)
	[31935] = { type = "cc" }, -- Avenger's Shield
	[86659] = { type = "buffs_defensive" }, -- Guardian of Ancient Kings
		[212641] = { type = "buffs_defensive" }, -- Guardian of Ancient Kings (Glyphed)
		[228049] = { type = "immunities" }, -- Guardian of the Forgotten Queen
	[105809] = { type = "buffs_offensive" }, -- Holy Avenger
	[115750] = { type = "cc" }, -- Blinding Light
		[105421] = { type = "cc", parent = 115750 }, -- Blinding Light
	[152262] = { type = "buffs_offensive" }, -- Seraphim
	[184662] = { type = "buffs_defensive" }, -- Shield of Vengeance
	[204150] = { type = "buffs_defensive" }, -- Aegis of Light
	[205191] = { type = "buffs_defensive" }, -- Eye for an Eye
	[210256] = { type = "buffs_defensive" }, -- Blessing of Sanctuary
	[210294] = { type = "immunities_spells" }, -- Divine Favor
	[215652] = { type = "buffs_offensive" }, -- Shield of Virtue


	-- Priest

	[586] = { type = "buffs_defensive" }, -- Fade
		[213602] = { type = "buffs_defensive" }, -- Greater Fade
	[605] = { type = "cc", priority = true }, -- Mind Control
	[8122] = { type = "cc" }, -- Psychic Scream
	[9484] = { type = "cc" }, -- Shackle Undead
	[10060] = { type = "buffs_offensive" }, -- Power Infusion
	[15487] = { type = "cc" }, -- Silence
		[199683] = { type = "cc", parent = 15487 }, -- Last Word
	[33206] = { type = "buffs_defensive" }, -- Pain Suppression
	[47536] = { type = "buffs_defensive" }, -- Rapture
	[47585] = { type = "buffs_defensive" }, -- Dispersion
	[47788] = { type = "buffs_defensive" }, -- Guardian Spirit
	[64843] = { type = "buffs_defensive" }, -- Divine Hymn
	[81782] = { type = "buffs_defensive" }, -- Power Word: Barrier
	[87204] = { type = "cc" }, -- Sin and Punishment
	[193223] = { type = "buffs_offensive" }, -- Surrender to Madness
	[194249] = { type = "buffs_offensive" }, -- Voidform
	[196762] = { type = "buffs_defensive" }, -- Inner Focus
	[197268] = { type = "buffs_defensive" }, -- Ray of Hope
	[197862] = { type = "buffs_defensive" }, -- Archangel
	[197871] = { type = "buffs_offensive" }, -- Dark Archangel
	[200183] = { type = "buffs_defensive" }, -- Apotheosis
	[200196] = { type = "cc" }, -- Holy Word: Chastise
		[200200] = { type = "cc", parent = 200196 }, -- Holy Word: Chastise (Stun)
	[205369] = { type = "debuffs_offensive" }, -- Mind Bomb
		[226943] = { type = "cc" }, -- Mind Bomb (Stun)
	[213610] = { type = "buffs_defensive" }, -- Holy Ward
	[215769] = { type = "buffs_defensive" }, -- Spirit of Redemption
	[221660] = { type = "buffs_other" }, -- Holy Concentration

	-- Rogue

	[408] = { type = "cc" }, -- Kidney Shot
	[1330] = { type = "cc" }, -- Garrote - Silence
	[1776] = { type = "cc" }, -- Gouge
	[1833] = { type = "cc" }, -- Cheap Shot
	[1966] = { type = "buffs_defensive" }, -- Feint
	[2094] = { type = "cc" }, -- Blind
		[199743] = { type = "cc", parent = 2094 }, -- Parley
	[5277] = { type = "buffs_defensive" }, -- Evasion
	[6770] = { type = "cc" }, -- Sap
	[13750] = { type = "buffs_offensive" }, -- Adrenaline Rush
	[31224] = { type = "immunities_spells" }, -- Cloak of Shadows
	[51690] = { type = "buffs_offensive" }, -- Killing Spree
	[79140] = { type = "buffs_offensive" }, -- Vendetta
	[121471] = { type = "buffs_offensive" }, -- Shadow Blades
	[199754] = { type = "buffs_defensive" }, -- Riposte
	[199804] = { type = "cc" }, -- Between the Eyes
	[207736] = { type = "buffs_offensive" }, -- Shadowy Duel
	[212183] = { type = "cc" }, -- Smoke Bomb

	-- Shaman

	[2825] = { type = "buffs_offensive" }, -- Bloodlust
		[32182] = { type = "buffs_offensive", parent = 2825 }, -- Heroism
	[51514] = { type = "cc" }, -- Hex
		[196932] = { type = "cc", parent = 51514 }, -- Voodoo Totem
		[210873] = { type = "cc", parent = 51514 }, -- Hex (Compy)
		[211004] = { type = "cc", parent = 51514 }, -- Hex (Spider)
		[211010] = { type = "cc", parent = 51514 }, -- Hex (Snake)
		[211015] = { type = "cc", parent = 51514 }, -- Hex (Cockroach)
	[79206] = { type = "buffs_defensive" }, -- Spiritwalker's Grace 60 * OTHER
	[108281] = { type = "buffs_defensive" }, -- Ancestral Guidance
	[16166] = { type = "buffs_offensive" }, -- Elemental Mastery
	[64695] = { type = "roots" }, -- Earthgrab Totem
	[77505] = { type = "cc" }, -- Earthquake (Stun)
	[98008] = { type = "buffs_defensive" }, -- Spirit Link Totem
	[108271] = { type = "buffs_defensive" }, -- Astral Shift
		[210918] = { type = "buffs_defensive", parent = 108271 }, -- Ethereal Form
	[114050] = { type = "buffs_offensive" }, -- Ascendance (Elemental)
		[114051] = { type = "buffs_offensive", parent = 114050 }, -- Ascendance (Enhancement)
	[114052] = { type = "buffs_defensive" }, -- Ascendance (Restoration): separate category
	[118345] = { type = "cc" }, -- Pulverize
	[118905] = { type = "cc" }, -- Static Charge
	[197214] = { type = "cc" }, -- Sundering
	[204437] = { type = "cc" }, -- Lightning Lasso (Shaman)
	[204293] = { type = "buffs_defensive" }, -- Spirit Link
	[204366] = { type = "buffs_offensive" }, -- Thundercharge
	[204945] = { type = "buffs_offensive" }, -- Doom Winds


	-- Warlock

	[710] = { type = "cc" }, -- Banish
	[5484] = { type = "cc" }, -- Howl of Terror
	[6358] = { type = "cc" }, -- Seduction
		[115268] = { type = "cc", parent = 6358 }, -- Mesmerize
	[6789] = { type = "cc" }, -- Mortal Coil
	[20707] = { type = "buffs_other", nounitFrames = true, nonameplates = true, noraidFrames = true }, -- Soulstone
	[22703] = { type = "cc" }, -- Infernal Awakening
	[30283] = { type = "cc" }, -- Shadowfury
	[89751] = { type = "buffs_offensive" }, -- Felstorm
		[115831] = { type = "buffs_offensive", parent = 89751 }, -- Wrathstorm
	[89766] = { type = "cc" }, -- Axe Toss
	[104773] = { type = "immunities_spells" }, -- Unending Resolve
	[108416] = { type = "buffs_defensive" }, -- Dark Pact
	[118699] = { type = "cc" }, -- Fear
		[130616] = { type = "cc", parent = 118699 }, -- Fear (Glyph of Fear)
	[171017] = { type = "cc" }, -- Meteor Strike
	[196098] = { type = "buffs_offensive" }, -- Soul Harvest
	[196364] = { type = "cc" }, -- Unstable Affliction (Silence)
	[212284] = { type = "buffs_offensive" }, -- Firestone
	[212295] = { type = "immunities_spells" }, -- Nether Ward


	-- Warrior

	[871] = { type = "buffs_defensive" }, -- Shield Wall
	[1719] = { type = "buffs_offensive" }, -- Battle Cry
	[5246] = { type = "cc" }, -- Intimidating Shout
	[12975] = { type = "buffs_defensive" }, -- Last Stand
	[18499] = { type = "buffs_other" }, -- Berserker Rage
	[23920] = { type = "immunities_spells" }, -- Spell Reflection
		[213915] = { type = "immunities_spells", parent = 23920 }, -- Mass Spell Reflection
		[216890] = { type = "immunities_spells", parent = 23920 }, -- Spell Reflection (Arms, Fury)
	[46968] = { type = "cc" }, -- Shockwave
		[132168] = { type = "cc", parent = 46968 }, -- Shockwave (applied stun)
	[97462] = { type = "buffs_defensive" }, -- Commanding Shout
	[105771] = { type = "roots" }, -- Charge (Warrior)
	[107574] = { type = "buffs_offensive" }, -- Avatar
	[118038] = { type = "buffs_defensive" }, -- Die by the Sword
	[132169] = { type = "cc" }, -- Storm Bolt
	[184364] = { type = "buffs_defensive" }, -- Enraged Regeneration
	[197690] = { type = "buffs_defensive" }, -- Defensive Stance
	[213871] = { type = "buffs_defensive" }, -- Bodyguard
	[227847] = { type = "immunities" }, -- Bladestorm (Arms)
		[46924] = { type = "immunities", parent = 227847 }, -- Bladestorm (Fury)
		[152277] = { type = "buffs_other" }, -- Ravager
	[228920] = { type = "buffs_defensive" }, -- Ravager
	[64058] = { type = "cc" }, -- Psychic Horror disarm (observed aura duration)
	[236077] = { type = "cc" }, -- Disarm
		[236236] = { type = "cc", parent = 236077 }, -- Disarm

	-- Other

	[20549] = { type = "cc" }, -- War Stomp
	[107079] = { type = "cc" }, -- Quaking Palm
	[129597] = { type = "cc" }, -- Arcane Torrent
		[25046] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[28730] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[50613] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[69179] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[80483] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[155145] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[202719] = { type = "cc", parent = 129597 }, -- Arcane Torrent
		[232633] = { type = "cc", parent = 129597 }, -- Arcane Torrent
	[192001] = { type = "buffs_other" }, -- Drink
		[167152] = { type = "buffs_other", parent = 192001 }, -- Refreshment

	-- Legacy (may be deprecated)

	-- 178858 Contender: legacy Draenor garrison effect, not a Legion PvP defensive.

	-- Special
	--[6788] = { type = "special", nounitFrames = true, noraidFrames = true }, -- Weakened Soul
}

-- Original v6.4 priority debuffs; obsolete Faerie Fire (770) and old Faerie Swarm (102355) omitted.
-- Make sure we always see these debuffs, but don't make them bigger
data.PriorityDebuffs = {
	233490, -- Unstable Affliction
	233496, -- Unstable Affliction
	233497, -- Unstable Affliction
	233498, -- Unstable Affliction
	233499, -- Unstable Affliction
	34914, -- Vampiric Touch
	117405, -- Binding Shot
	122470, -- Touch of Karma
	208997, -- Counterstrike Totem
	130736, -- Soul Reaper (Unholy)
}

-- Selected Legion-era auras, not the Shadowlands spell database.

local speedIDs = {2983, 106898, 77764, 77761, 118922, 186257, 116841, 65081, 121557, 58875, 192082}
for _, id in ipairs(speedIDs) do
	local spell = data.Spells[id]
	if spell then spell.type = "buffs_speed_boost"
	else data.Spells[id] = {type = "buffs_speed_boost"} end
end

for _, id in ipairs({77764, 77761}) do
	if data.Spells[id] and data.Spells[106898] then data.Spells[id].parent = 106898 end
end

-- UWoW allied-race extensions inherited from the port. Client observation is required for server-specific IDs.
data.Spells[255723] = { type = "cc" }
data.Spells[287712] = { type = "cc" }
data.Spells[265226] = { type = "buffs_offensive" }
data.Spells[274739] = { type = "buffs_offensive" }
data.Spells[274740] = { type = "buffs_offensive" }
data.Spells[274741] = { type = "buffs_offensive" }
data.Spells[274742] = { type = "buffs_offensive" }
data.Spells[291944] = { type = "buffs_other" }
data.Spells[317829] = { type = "buffs_speed_boost" }

data.Spells[115018] = {type = "immunities"}
data.Spells[212365] = {type = "cc", parent = 3355}
data.Spells[43523] = {type = "cc", parent = 196364}
data.Spells[170855] = {type = "roots", parent = 339}
data.Spells[200166] = {type = "cc"}
data.Spells[96294] = {type = "roots"}
data.Spells[207165] = {type = "cc"}
data.Spells[210141] = {type = "cc"}
data.Spells[206961] = {type = "cc"}
data.Spells[233395] = {type = "roots"}
data.Spells[204085] = {type = "roots"}
data.Spells[91807] = {type = "roots"}
data.Spells[212540] = {type = "roots"}
data.Spells[203126] = {type = "cc"}
data.Spells[190927] = {type = "roots"}
data.Spells[212331] = {type = "roots", parent = 190927}
data.Spells[212353] = {type = "roots", parent = 190927}
data.Spells[162480] = {type = "roots"}
data.Spells[200108] = {type = "roots"}
data.Spells[212638] = {type = "roots"}
data.Spells[224729] = {type = "cc"}
data.Spells[203337] = {type = "cc", parent = 3355}
data.Spells[198121] = {type = "roots"}
data.Spells[220107] = {type = "roots", parent = 198121}
data.Spells[202346] = {type = "cc"}
data.Spells[187219] = {type = "cc", parent = 31935}
data.Spells[199512] = {type = "cc", parent = 31935}
data.Spells[217824] = {type = "cc"}
data.Spells[205290] = {type = "cc"}
data.Spells[64044] = {type = "cc"}
data.Spells[196958] = {type = "cc"}
data.Spells[207777] = {type = "cc"}
data.Spells[198653] = {type = "cc"}
data.Spells[196942] = {type = "cc", parent = 51514}
data.Spells[233582] = {type = "roots"}
data.Spells[171018] = {type = "cc", parent = 171017}
data.Spells[213688] = {type = "cc"}
data.Spells[213427] = {type = "cc"}
data.Spells[199085] = {type = "cc"}
data.Spells[199042] = {type = "roots"}
data.Spells[221792] = {type = "cc", parent = 408}
data.Spells[221404] = {type = "buffs_other"}
data.Spells[221677] = {type = "buffs_other"}
data.Spells[221705] = {type = "buffs_other"}

-- Actual damage reduction / parry auras, distinct from spell casts.
data.Spells[227744] = {type = "buffs_defensive"}
data.Spells[113862] = {type = "buffs_defensive", parent = 110959}

-- Additional observed Legion IDs. Keep aura records separate from cooldown spells.
data.Spells[119910] = {type = "interrupts", duration = 6, parent = 19647} -- Command Demon: Spell Lock
data.Spells[162264] = {type = "buffs_offensive"} -- Havoc Metamorphosis aura
-- Defensive stance is permanent; do not let it fill a portrait by default.
data.Spells[197690].nounitFrames = true
data.Spells[197690].nonameplates = true
data.Spells[197690].noraidFrames = true
-- Legacy Command Demon / sacrifice variants: only actual SPELL_INTERRUPT
-- events are used, never spell casts alone. Match the existing parent duration.
data.Spells[119911] = {type = "interrupts", duration = data.Spells[115781].duration, parent = 115781}
data.Spells[171139] = {type = "interrupts", duration = data.Spells[171138].duration, parent = 171138}
data.Spells[171140] = {type = "interrupts", duration = data.Spells[171138].duration, parent = 171138}

-- RC21: Legion defensive auras, not cast-only totem/ground effects.
-- Both barrier specializations have their own options; actual aura times come from UnitBuff.
data.Spells[235450] = {type = "buffs_defensive"} -- Prismatic Barrier (Arcane)
data.Spells[235313] = {type = "buffs_defensive"} -- Blazing Barrier (Fire)
data.Spells[235314] = {type = "buffs_defensive", parent = 235313} -- Blazing Barrier aura variant
data.Spells[209426] = {type = "buffs_defensive"} -- Darkness absorption aura

-- Former RC27 sArena-only effects; RC31 makes these subject to normal visibility filters.
data.Spells[212182] = {type = "buffs_other"} -- Smoke Bomb
data.Spells[8178] = {type = "immunities_spells"} -- Grounding Totem Effect
data.Spells[236321] = {type = "buffs_defensive"} -- War Banner
data.Spells[207289] = {type = "buffs_offensive"} -- Death Knight: Unholy Frenzy (Legion ID; retail renamed)
data.Spells[152173] = {type = "buffs_offensive"} -- Monk: Serenity
data.Spells[204361] = {type = "buffs_offensive"} -- Shaman: Bloodlust (Honor Talent)
data.Spells[204362] = {type = "buffs_offensive"} -- Shaman: Heroism (Honor Talent)
data.Spells[191634] = {type = "buffs_offensive"} -- Shaman: Stormkeeper
data.Spells[49039] = {type = "buffs_defensive"} -- Death Knight: Lichborne
data.Spells[145629] = {type = "buffs_defensive"} -- Death Knight: Anti-Magic Zone
data.Spells[81256] = {type = "buffs_defensive"} -- Death Knight: Dancing Rune Weapon
data.Spells[117679] = {type = "buffs_defensive"} -- Druid: Incarnation: Tree of Life
data.Spells[236696] = {type = "buffs_defensive"} -- Druid: Thorns
data.Spells[125174] = {type = "buffs_defensive"} -- Monk: Touch of Karma
data.Spells[120954] = {type = "buffs_defensive"} -- Monk: Fortifying Brew
data.Spells[228050] = {type = "buffs_defensive"} -- Paladin: Guardian of the Forgotten Queen
data.Spells[232707] = {type = "buffs_defensive"} -- Priest: Ray of Hope
data.Spells[15286] = {type = "buffs_defensive"} -- Priest: Vampiric Embrace
data.Spells[19236] = {type = "buffs_defensive"} -- Priest: Desperate Prayer
data.Spells[199450] = {type = "buffs_defensive"} -- Ultimate Sacrifice
data.Spells[96243] = {type = "buffs_other"} -- Invisibility invis effect?
data.Spells[110960] = {type = "buffs_other"} -- Greater Invisibility

-- RC29: verified Legion defensive aura and legacy interrupt event alias.
data.Spells[192081] = {type = "buffs_defensive", nounitFrames = true, nonameplates = true, noraidFrames = true} -- Ironfur; opt-in, avoids constant tank mitigation icons
data.Spells[93985] = {type = "interrupts", duration = 4, parent = 106839} -- Skull Bash, confirmed event only
-- 203340 is the Diamond Ice talent; the applied trap aura 203337 is already tracked.


-- RC31: separate applied totem auras from the summoning spell.
-- No synthetic aura or guessed duration is created for an area effect.
data.Spells[98007] = {type = "buffs_defensive", parent = 98008} -- Spirit Link damage reduction
data.Spells[208963] = {type = "buffs_offensive"} -- Skyfury / Totem of Wrath buff
data.Spells[201633] = {type = "buffs_defensive"} -- Earthen Wall absorption aura
data.Spells[207498] = {type = "buffs_defensive"} -- Ancestral Protection health aura
-- 208997 remains only in PriorityDebuffs (original v6.4).

-- RC33: spell IDs that may provide a lifetime, separate from displayed aura IDs.
-- Summon durations are nominal Legion values, not server-confirmed aura durations.
data.TotemAuras = {[8178]=204336, [98007]=98008, [208963]=204330, [201633]=198838, [207498]=207399}
data.TotemSummonDurations = {[204336]=3, [98008]=6, [204330]=15, [198838]=15, [207399]=30}

-- PvP aura presentation audit: these are optional displays, not removed effects.
-- Hypothermia is a long lockout rather than active immunity; Felstorm is recurring pet AoE.
for _,id in ipairs({41425,89751}) do
 local spell=data.Spells[id]
 if spell then spell.nounitFrames=true;spell.nonameplates=true;spell.noraidFrames=true end
end
-- Correct categories without changing observed durations or priority overrides.
-- Blade Dance (188499) retains its defensive aura: Legion dodge matters even with a short CD.
local auraCategories={
 [49028]="buffs_defensive", -- Dancing Rune Weapon (parry)
 [102558]="buffs_defensive", -- Incarnation: Guardian of Ursoc
 [188501]="buffs_other", -- Spectral Sight (stealth detection)
 [66]="buffs_other", -- Invisibility
 [198158]="buffs_other", -- Mass Invisibility
 [108839]="buffs_other", -- Ice Floes
 [12051]="buffs_other", -- Evocation
 [212552]="buffs_speed_boost", -- Wraith Walk
}
for id,category in pairs(auraCategories) do
 if data.Spells[id] then data.Spells[id].type=category end
end

-- RC36: actual applied auras verified against the supplied Legion DB2.
data.Spells[97463] = {type = "buffs_defensive", parent = 97462} -- Commanding Shout: applied health buff
data.Spells[228050].type = "immunities" -- Guardian of the Forgotten Queen: full immunity aura, not mitigation

-- RC37: keep passive talent IDs as settings roots, but do not render them
-- as active control/mitigation. Actual applied auras have their own IDs.
for _, id in ipairs({204080, 198064, 207289, 235314}) do
    data.Spells[id].notAura = true
end
-- 207289 is a passive talent in 7.3.5 (not the later active cooldown).
data.Spells[207290] = {type = "buffs_offensive", parent = 207289}
-- Inner Focus has two separate auras: a stored critical-strike bonus and
-- a five-second immunity to silence/interrupts. Do not display the first as a save.
data.Spells[196762].type = "buffs_other"
data.Spells[196773] = {type = "immunities_spells"}
-- Ultimate Sacrifice's periodic damage on the paladin is not mitigation.
data.Spells[199450].type = "buffs_other"
-- Actual Vengeance defensive auras (not the cast IDs).
data.Spells[203819] = {type = "buffs_defensive"} -- Demon Spikes
-- Fiery Brand reduces only damage dealt by the marked enemy to the DH caster.
data.Spells[207744] = {type = "buffs_defensive"}
data.Spells[207771] = {type = "buffs_defensive", parent = 207744}
