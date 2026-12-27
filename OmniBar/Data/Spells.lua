-- OmniBar by Jordon

OmniBar = OmniBarCompatLibStub("AceAddon-3.0"):NewAddon("OmniBar")

OmniBar.cooldowns = {

	-- Death Knight

	[47528] = { default = true, duration = 15, class = "DEATHKNIGHT" }, -- Mind Freeze
	[48707] = { duration = 60, class = "DEATHKNIGHT" }, -- Anti-Magic Shell
	[49576] = { duration = { default = 25, [250] = 15 }, class = "DEATHKNIGHT" }, -- Death Grip
	[51052] = { duration = 120, class = "DEATHKNIGHT" }, -- Anti-Magic Zone
	[61999] = { duration = 600, class = "DEATHKNIGHT" }, -- Raise Ally
	[77606] = { duration = 25, class = "DEATHKNIGHT" }, -- Dark Simulacrum
	[212552] = { duration = 45, class = "DEATHKNIGHT" }, -- Wraith Walk

		-- Blood

		[43265] = { duration = { default = 30, [250] = 15 }, class = "DEATHKNIGHT", specID = { 250, 252 } }, -- Death and Decay
		[47476] = { duration = 60, class = "DEATHKNIGHT", specID = { 250 } }, -- Strangulate
		[49028] = { duration = 180, class = "DEATHKNIGHT", specID = { 250 } }, -- Dancing Rune Weapon
		[55233] = { duration = 90, class = "DEATHKNIGHT", specID = { 250 } }, -- Vampiric Blood
		[108199] = { duration = 120, class = "DEATHKNIGHT", specID = { 250 } }, -- Gorefiend's Grasp
		[194679] = { duration = 25, class = "DEATHKNIGHT", specID = { 250 }, charges = 2 }, -- Rune Tap
		[194844] = { duration = 60, class = "DEATHKNIGHT", specID = { 250 } }, -- Bonestorm
		[203173] = { duration = 15, class = "DEATHKNIGHT", specID = { 250 } }, -- Death Chain
		[205223] = { duration = 45, class = "DEATHKNIGHT", specID = { 250 } }, -- Consumption
		[206931] = { duration = 30, class = "DEATHKNIGHT", specID = { 250 } }, -- Blooddrinker
		[206977] = { duration = 120, class = "DEATHKNIGHT", specID = { 250 } }, -- Blood Mirror
		[219809] = { duration = 60, class = "DEATHKNIGHT", specID = { 250 } }, -- Tombstone
		[221562] = { duration = 45, class = "DEATHKNIGHT", specID = { 250, 252 } }, -- Asphyxiate (Blood)
			[108194] = { parent = 221562 }, -- Asphyxiate (Unholy)
		[221699] = { duration = 60, class = "DEATHKNIGHT", specID = { 250 }, charges = 2 }, -- Blood Tap

		-- Frost

		[47568] = { duration = 180, class = "DEATHKNIGHT", specID = { 251 } }, -- Empower Rune Weapon
			[207127] = { parent = 47568 }, -- Hungering Rune Weapon
		[48792] = { duration = 180, class = "DEATHKNIGHT", specID = { 251, 252 } }, -- Icebound Fortitude
		[51271] = { duration = 60, class = "DEATHKNIGHT", specID = { 251 } }, -- Pillar of Frost
		[152279] = { duration = 120, class = "DEATHKNIGHT", specID = { 251} }, -- Breath of Sindragosa
		[190778] = { duration = 300, class = "DEATHKNIGHT", specID = { 251} }, -- Sindragosa's Fury
		[196770] = { duration = 20, class = "DEATHKNIGHT", specID = { 251 } }, -- Remorseless Winter
		[204160] = { duration = 45, class = "DEATHKNIGHT", specID = { 251 } }, -- Chill Streak
		[207167] = { duration = 60, class = "DEATHKNIGHT", specID = { 251} }, -- Blinding Sleet
		[207256] = { duration = 90, class = "DEATHKNIGHT", specID = { 251} }, -- Obliteration

		-- Unholy

		[42650] = { duration = 600, class = "DEATHKNIGHT", specID = { 252 } }, -- Army of the Dead
		[63560] = { duration = 60, class = "DEATHKNIGHT", specID = { 252 } }, -- Dark Transformation

			[152280] = { parent = 43265 }, -- Defile
		[47481] = { duration = 90, class = "DEATHKNIGHT", specID = { 252 } }, -- Gnaw (Ghoul)
		[47482] = { duration = 30, class = "DEATHKNIGHT", specID = { 252 } }, -- Leap (Ghoul)
		[49206] = { duration = 180, class = "DEATHKNIGHT", specID = { 252 } }, -- Summon Gargoyle
			[207349] = { parent = 49206, duration = 120 }, -- Dark Arbiter
		[91802] = { duration = 30, class = "DEATHKNIGHT", specID = { 252 } }, -- Shambling Rush (Ghoul)
		[130736] = { duration = 45, class = "DEATHKNIGHT", specID = { 252 } }, -- Soul Reaper
		[207319] = { duration = 60, class = "DEATHKNIGHT", specID = { 252 } }, -- Corpse Shield
		[220143] = { duration = 90, class = "DEATHKNIGHT", specID = { 252 } }, -- Apocalypse

	-- Demon Hunter

	[179057] = { duration = 60, class = "DEMONHUNTER" }, -- Chaos Nova
	[183752] = { default = true, duration = 15, class = "DEMONHUNTER" }, -- Consume Magic
	[188499] = { duration = 10, class = "DEMONHUNTER" }, -- Blade Dance
	[188501] = { duration = 30, class = "DEMONHUNTER" }, -- Spectral Sight
	[191427] = { duration = { default = 300, [581] = 180 }, class = "DEMONHUNTER" }, -- Metamorphosis
		[187827] = { parent = 191427, duration = 180 }, -- Metamorphosis (Vengeance)
		[162264] = { parent = 191427 }, -- Metamorphosis
	[196718] = { duration = 180, class = "DEMONHUNTER" }, -- Darkness
	[198013] = { duration = 45, class = "DEMONHUNTER" }, -- Eye Beam
	[198793] = { duration = 25, class = "DEMONHUNTER" }, -- Vengeful Retreat
	[203704] = { duration = 60, class = "DEMONHUNTER" }, -- Mana Break
	[205604] = { duration = 60, class = "DEMONHUNTER" }, -- Reverse Magic
	[206649] = { duration = 45, class = "DEMONHUNTER" }, -- Eye of Leotheras
	[206803] = { duration = 60, class = "DEMONHUNTER" }, -- Rain from Above
	[212800] = { duration = 60, class = "DEMONHUNTER" }, -- Blur
		[198589] = { parent = 212800 }, -- Blur (cast ID)
		[196555] = { duration = 120, class = "DEMONHUNTER", specID = { 577 } }, -- Netherwalk
	[214743] = { duration = 40, class = "DEMONHUNTER", specID = { 581 } }, -- Soul Carver
		[207407] = { parent = 214743 }, -- Soul Carver (Vengeance)
	[221527] = { duration = 45, class = "DEMONHUNTER" }, -- Imprison
		[217832] = { parent = 221527, duration = 15 }, -- Imprison (base cast)

		-- Havoc

		[201467] = { duration = 60, class = "DEMONHUNTER", specID = { 577 } }, -- Fury of the Illidari
		[206491] = { duration = 120, class = "DEMONHUNTER", specID = { 577 } }, -- Nemesis
		[211048] = { duration = 120, class = "DEMONHUNTER", specID = { 577 } }, -- Chaos Blades
			[247938] = { parent = 211048 }, -- Chaos Blades (talent cast ID)
		[211881] = { duration = 30, class = "DEMONHUNTER", specID = { 577, 581 } }, -- Fel Eruption

		-- Vengeance
		
		[202137] = { duration = 60, class = "DEMONHUNTER", specID = { 581 } }, -- Sigil of Silence
		[202138] = { duration = 90, class = "DEMONHUNTER", specID = { 581 } }, -- Sigil of Chains
		[204021] = { duration = 60, class = "DEMONHUNTER", specID = { 581 } }, -- Fiery Brand
		[204596] = { duration = 30, class = "DEMONHUNTER", specID = { 581 } }, -- Sigil of Flame
		[205629] = { duration = 45,  class = "DEMONHUNTER", specID = { 581 } }, -- Demonic Trample
		[205630] = { duration = 60, class = "DEMONHUNTER", specID = { 581 } }, -- Illidan's Grasp
		[207684] = { duration = 60, class = "DEMONHUNTER", specID = { 581 } }, -- Sigil of Misery
		[218256] = { duration = 20, class = "DEMONHUNTER", specID = { 581 } }, -- Empower Wards
		[227225] = { duration = 30, class = "DEMONHUNTER", specID = { 581 } }, -- Soul Barrier

	-- Priest

	[586] = { duration = 30, class = "PRIEST" }, -- Fade
		[213602] = { parent = 586, duration = 45 }, -- Greater Fade
	[32375] = { duration = 15, class = "PRIEST" }, -- Mass Dispel

		-- Discipline

		[8122] = { duration = 60, class = "PRIEST", specID = { 256, 258 } }, -- Psychic Scream
		[10060] = { duration = 120, class = "PRIEST", specID = { 256, 258 } }, -- Power Infusion
		[33206] = { duration = 240, class = "PRIEST", specID = { 256, 257, 258 } }, -- Pain Suppression
		[34433] = { duration = 180, class = "PRIEST", specID = { 256, 258 } }, -- Shadowfiend
			[123040] = { parent = 34433, duration = 60 }, -- Mindbender (Discipline)
			[200174] = { parent = 34433, duration = 60 }, -- Mindbender (Shadow)
		[47536] = { duration = 120, class = "PRIEST", specID = { 256 } }, -- Rapture
		[62618] = { duration = 180, class = "PRIEST", specID = { 256 } }, -- Power Word: Barrier
		[73325] = { duration = 90, class = "PRIEST", specID = { 256, 257 } }, -- Leap of Faith
		[197862] = { duration = 60, class = "PRIEST", specID = { 256 } }, -- Archangel
		[204263] = { duration = 45, class = "PRIEST", specID = { 256, 257 } }, -- Shining Force
		[207946] = { duration = 90, class = "PRIEST", specID = { 256 } }, -- Light's Wrath
		[208065] = { duration = 45, class = "PRIEST", specID = { 257 }, charges = 2 }, -- Light of T'uure
		[209780] = { duration = 12, class = "PRIEST", specID = { 256} }, -- Premonition

		-- Holy

		[19236] = { duration = 90, class = "PRIEST", specID = { 257 } }, -- Desperate Prayer
		[47788] = { duration = 240, class = "PRIEST", specID = { 257 } }, -- Guardian Spirit
		[64843] = { duration = 180, class = "PRIEST", specID = { 257 } }, -- Divine Hymn
		[64901] = { duration = 360, class = "PRIEST", specID = { 257 } }, -- Symbol of Hope
		[196762] = { duration = 30, class = "PRIEST", specID = { 257 } }, -- Inner Focus
		[197268] = { duration = 60, class = "PRIEST", specID = { 257 } }, -- Ray of Hope
		[200183] = { duration = 180, class = "PRIEST", specID = { 257 } }, -- Apotheosis
		[213610] = { duration = 30, class = "PRIEST", specID = { 257 } }, -- Holy Ward
		[215769] = { duration = 180, class = "PRIEST", specID = { 257 } }, -- Spirit of Redemption

		-- Shadow

		[15286] = { duration = 180, class = "PRIEST", specID = { 258 } }, -- Vampiric Embrace
		[15487] = { duration = 45, class = "PRIEST", specID = { 258 } }, -- Silence
		[32379] = { duration = 9, class = "PRIEST", specID = { 258 }, charges = 2 }, -- Shadow Word: Death
		[47585] = { duration = 120, class = "PRIEST", specID = { 258 } }, -- Dispersion
		[108968] = { duration = 300, class = "PRIEST", specID = { 258 } }, -- Void Shift
		[193223] = { duration = 600, class = "PRIEST", specID = { 258 } }, -- Surrender to Madness
		[197871] = { duration = 60, class = "PRIEST", specID = { 258 } }, -- Dark Archangel
		[205065] = { duration = 60, class = "PRIEST", specID = { 258 } }, -- Void Torrent
		[205369] = { parent = 8122, duration = 30 }, -- Mind Bomb
		[211522] = { duration = 45, class = "PRIEST", specID = { 258 } }, -- Psyfiend

	-- Paladin

	[633] = { duration = 600, class = "PALADIN" }, -- Lay on Hands
	[642] = { duration = 300, class = "PALADIN" }, -- Divine Shield
	[853] = { duration = 60, class = "PALADIN" }, -- Hammer of Justice
	[1022] = { duration = 300, class = "PALADIN" }, -- Blessing of Protection
		[204018] = { parent = 1022, duration = 180 }, -- Blessing of Spellwarding
	[1044] = { duration = 25, class = "PALADIN" }, -- Blessing of Freedom
	[20066] = { duration = 15, class = "PALADIN" }, -- Repentance
	[31884] = { duration = 120, class = "PALADIN" }, -- Avenging Wrath
		[31842] = { parent = 31884 }, -- Avenging Wrath (Holy)
		[216331] = { parent = 31884, duration = 60 }, -- Avenging Crusader
		[224668] = { parent = 31884 }, -- Crusade
		[231895] = { parent = 31884 }, -- Crusade
	[115750] = { duration = 90, class = "PALADIN" }, -- Blinding Light

		-- Holy

		[498] = { duration = 60, class = "PALADIN", specID = { 65, 66 } }, -- Divine Protection
		[6940] = { duration = 150, class = "PALADIN", specID = { 65, 66 } }, -- Blessing of Sacrifice
		[31821] = { duration = 180, class = "PALADIN", specID = { 65 } }, -- Aura Mastery
		[105809] = { duration = 90, class = "PALADIN", specID = { 65 } }, -- Holy Avenger
		[114158] = { duration = 60, class = "PALADIN", specID = { 65 } }, -- Light's Hammer
		[200652] = { duration = 90, class = "PALADIN", specID = { 65 } }, -- Tyr's Deliverance
		[210294] = { duration = 45, class = "PALADIN", specID = { 65 } }, -- Divine Favor
		[214202] = { duration = 30, class = "PALADIN", specID = { 65 }, charges = 2 }, -- Rule of Law

		-- Protection

		[184092] = { duration = 15, class = "PALADIN", specID = { 66 } }, -- Light of the Protector
			[213652] = { parent = 184092, duration = 10, class = "PALADIN", specID = { 66 } }, -- Hand of the Protector
		[31850] = { duration = 120, class = "PALADIN", specID = { 66 } }, -- Ardent Defender
		[31935] = { default = true, duration = 15, class = "PALADIN", specID = { 66 } }, -- Avenger's Shield
		[86659] = { duration = 300, class = "PALADIN", specID = { 66 } }, -- Guardian of Ancient Kings
			[228049] = { parent = 86659, duration = 180 }, -- Guardian of the Forgotten Queen
		[96231] = { default = true, duration = 15, class = "PALADIN", specID = { 66, 70 } }, -- Rebuke
		[152262] = { duration = 45, class = "PALADIN", specID = { 66 } }, -- Seraphim
		[190784] = { duration = 45, class = "PALADIN" }, -- Divine Steed
		[204035] = { duration = 120, class = "PALADIN", specID = { 66 } }, -- Bastion of Light
		[204150] = { duration = 180, class = "PALADIN", specID = { 66 } }, -- Aegis of Light
		[209202] = { duration = 60, class = "PALADIN", specID = { 66 } }, -- Eye of Tyr
		[215652] = { duration = 45, class = "PALADIN", specID = { 66 } }, -- Shield of Virtue

		-- Retribution

		[184662] = { duration = 120, class = "PALADIN", specID = { 70 } }, -- Shield of Vengeance
		[204939] = { duration = 60, class = "PALADIN", specID = { 70 } }, -- Hammer of Reckoning
		[205191] = { duration = 60, class = "PALADIN", specID = { 70 } }, -- Eye for an Eye
		[205273] = { duration = 30, class = "PALADIN", specID = { 70 } }, -- Wake of Ashes
		[210191] = { duration = 60, class = "PALADIN", specID = { 70 }, charges = 2 }, -- Word of Glory
		[210220] = { duration = 180, class = "PALADIN", specID = { 70 } }, -- Holy Wrath
		[210256] = { duration = 45, class = "PALADIN", specID = { 70 } }, -- Blessing of Sanctuary

	-- Druid

	[1850] = { duration = 180, class = "DRUID" }, -- Dash
	[5211] = { duration = 50, class = "DRUID" }, -- Mighty Bash
	[20484] = { duration = 600, class = "DRUID" }, -- Rebirth
	[102280] = { duration = 30, class = "DRUID" }, -- Displacer Beast
	[102359] = { duration = 30, class = "DRUID" }, -- Mass Entanglement
	[102401] = { duration = 15, class = "DRUID" }, -- Wild Charge
	[132469] = { duration = 30, class = "DRUID" }, -- Typhoon

		-- Balance

		[22812] = { duration = { default = 60, [104] = 90 }, class = "DRUID", specID = { 102, 104, 105 } }, -- Barkskin
		[29166] = { duration = 180, class = "DRUID", specID = { 102, 105 } }, -- Innervate
		[78675] = { default = true, duration = 60, class = "DRUID", specID = { 102 } }, -- Solar Beam
		[102560] = { parent = 194223, duration = 180 }, -- Incarnation: Chosen of Elune
		[108238] = { duration = 90, class = "DRUID", specID = { 102, 103, 105 } }, -- Renewal
		[194223] = { duration = 180, class = "DRUID", specID = { 102 } }, -- Celestial Alignment
		[202425] = { duration = 45, class = "DRUID", specID = { 102 } }, -- Warrior of Elune
		[202770] = { duration = 90, class = "DRUID", specID = { 102 } }, -- Fury of Elune
		[205636] = { duration = 60, class = "DRUID", specID = { 102 } }, -- Force of Nature
		[209749] = { duration = 30, class = "DRUID", specID = { 102 } }, -- Faerie Swarm

		-- Feral

		[5217] = { duration = 30, class = "DRUID", specID = { 103 } }, -- Tiger's Fury
		[22570] = { duration = 10, class = "DRUID", specID = { 103 } }, -- Maim
		[61336] = { duration = { default = 120, [104] = 240 }, class = "DRUID", specID = { 103, 104 }, charges = 2 }, -- Survival Instincts
		[102543] = { parent = 106951, duration = 180 }, -- Incarnation: King of the Jungle
		[106839] = { default = true, duration = 15, class = "DRUID", specID = { 103, 104 } }, -- Skull Bash
		[106898] = { duration = 120, class = "DRUID", specID = { 103, 104 } }, -- Stampeding Roar
		[106951] = { duration = 180, class = "DRUID", specID = { 103 } }, -- Berserk 
		[202060] = { duration = 30, class = "DRUID", specID = { 103 } }, -- Elune's Guidance
		[203242] = { duration = 60, class = "DRUID", specID = { 103 } }, -- Rip and Tear
		[210722] = { duration = 75, class = "DRUID", specID = { 103 } }, -- Ashamane's Frenzy

		-- Guardian

		[99] = { duration = 30, class = "DRUID", specID = { 104 } }, -- Incapacitating Roar
			[236748] = { parent = 99, duration = 30 }, -- Intimidating Roar
		[22842] = { duration = 24, class = "DRUID", specID = { 103, 104 }, charges = 2 }, -- Frenzied Regeneration
		[102558] = { duration = 180, class = "DRUID", specID = { 104 } }, -- Incarnation: Guardian of Ursoc
		[200851] = { duration = 90, class = "DRUID", specID = { 104 } }, -- Rage of the Sleeper
		[202246] = { duration = 25, class = "DRUID", specID = { 104 } }, -- Overrun
		[204066] = { duration = 75, class = "DRUID", specID = { 104 } }, -- Lunar Beam

		-- Restoration

		[740] = { duration = 180, class = "DRUID", specID = { 105} }, -- Tranquility
		[18562] = { duration = 30, class = "DRUID", specID = { 105} }, -- Swiftmend
		[33891] = { duration = 180, class = "DRUID", specID = { 105} }, -- Incarnation: Tree of Life
		[102342] = { duration = 90, class = "DRUID", specID = { 105} }, -- Ironbark
		[102351] = { duration = 30, class = "DRUID", specID = { 105} }, -- Cenarion Ward
		[102793] = { duration = 60, class = "DRUID", specID = { 102, 103, 104, 105 } }, -- Ursol's Vortex
		[197721] = { duration = 60, class = "DRUID", specID = { 105} }, -- Flourish
		[201664] = { duration = 30, class = "DRUID", specID = { 104 } }, -- Demoralizing Roar
		[203651] = { duration = 45, class = "DRUID", specID = { 105} }, -- Overgrowth
		[203727] = { duration = 45, class = "DRUID", specID = { 103, 105 } }, -- Thorns (Feral / Restoration variants)
        [236696] = { parent = 203727, duration = 45 }, -- Feral Thorns
		[208253] = { duration = 90, class = "DRUID", specID = { 105} }, -- Essence of G'Hanir

	-- Warrior

	[100] = { duration = 20, class = "WARRIOR", specID = { 71, 72 } }, -- Charge
		[198758] = { parent = 100 }, -- Intercept
	[1719] = { duration = 60, class = "WARRIOR" }, -- Battle Cry
	[6544] = { duration = 45, class = "WARRIOR" }, -- Heroic Leap
	[6552] = { default = true, duration = 15, class = "WARRIOR" }, -- Pummel
	[18499] = { duration = 60, class = "WARRIOR" }, -- Berserker Rage
	[23920] = { duration = 25, class = "WARRIOR" }, -- Spell Reflection
		[213915] = { parent = 23920, duration = 30 }, -- Mass Spell Reflection
		[216890] = { parent = 23920 }, -- Spell Reflection (Arms, Fury)
	[46968] = { duration = 40, class = "WARRIOR" }, -- Shockwave
	[107570] = { duration = 30, class = "WARRIOR" }, -- Storm Bolt
	[107574] = { duration = 90, class = "WARRIOR" }, -- Avatar
	[236077] = { duration = 45, class = "WARRIOR" }, -- Disarm
		[236236] = { parent = 236077 }, -- Disarm (Protection)

		-- Arms

		[5246] = { duration = 90, class = "WARRIOR", specID = { 71, 72 } }, -- Intimidating Shout
		[97462] = { duration = 180, class = "WARRIOR", specID = { 71, 72 } }, -- Commanding Shout
		[118038] = { duration = 180, class = "WARRIOR", specID = { 71 } }, -- Die by the Sword
		[167105] = { duration = 20, class = "WARRIOR", specID = { 71 } }, -- Colossus Smash
		[197690] = { duration = 6, class = "WARRIOR", specID = { 71 } }, -- Defensive Stance
		[198817] = { duration = 25, class = "WARRIOR", specID = { 71 } }, -- Sharpen Blade
		[209577] = { duration = 60, class = "WARRIOR", specID = { 71 } }, -- Warbreaker 
		[227847] = { duration = 90, class = "WARRIOR", specID = { 71, 72 } }, -- Bladestorm (Arms)
			[46924] = { parent = 227847 }, -- Bladestorm (Fury)
			[152277] = { parent = 227847, duration = 60 }, -- Ravager
		[236273] = { duration = 60 , class = "WARRIOR", specID = { 71 } }, -- Duel

		-- Fury

		[118000] = { duration = 25, class = "WARRIOR", specID = { 72 } }, -- Dragon Roar
		[184364] = { duration = 120, class = "WARRIOR", specID = { 72 } }, -- Enraged Regeneration
		[205545] = { duration = 45, class = "WARRIOR", specID = { 72 } }, -- Odyn's Fury

		-- Protection

		[871] = { duration = 240, class = "WARRIOR", specID = { 73 } }, -- Shield Wall
		[1160] = { duration = 90, class = "WARRIOR", specID = { 73 } }, -- Demoralizing Shout
		[12975] = { duration = 180, class = "WARRIOR", specID = { 73 } }, -- Last Stand
		[2565] = { duration = 13, class = "WARRIOR", specID = { 73 }, charges = 2 }, -- Shield Block
		[198304] = { duration = 15, class = "WARRIOR", specID = { 73 }, charges = 2 }, -- Intercept
		[206572] = { duration = 20, class = "WARRIOR", specID = { 73 } }, -- Dragon Charge
		[213871] = { duration = 15, class = "WARRIOR", specID = { 73 } }, -- Bodyguard
		[228920] = { duration = 60, class = "WARRIOR", specID = { 73 } }, -- Ravager

	-- Warlock

	[1122] = { duration = 180, class = "WARLOCK" }, -- Summon Infernal
	[6358] = { duration = 30, class = "WARLOCK" }, -- Seduction
		[115268] = { parent = 6358 }, -- Mesmerize
	[6360] = { duration = 25, class = "WARLOCK" }, -- Whiplash
		[115770] = { parent = 6360 }, -- Fellash
	[6789] = { duration = 45, class = "WARLOCK" }, -- Mortal Coil
	[18540] = { duration = 180, class = "WARLOCK" }, -- Summon Doomguard
	[20707] = { duration = 600, class = "WARLOCK" }, -- Soulstone
	[104773] = { duration = { default = 180, [267] = 90 }, class = "WARLOCK" }, -- Unending Resolve
	[108416] = { duration = 60, class = "WARLOCK" }, -- Dark Pact
	[108501] = { duration = 90, class = "WARLOCK" }, -- Grimoire of Service	
	[111896] = { duration = 90, class = "WARLOCK" }, -- Grimoire: Succubus
	[119910] = { default = true, duration = 24, class = "WARLOCK" }, -- Spell Lock (Command Demon)
		[19647] = { parent = 119910 }, -- Spell Lock (Felhunter)
		[119911] = { parent = 119910 }, -- Optical Blast (Command Demon)
		[115781] = { parent = 119910 }, -- Optical Blast (Observer)
		[132409] = { parent = 119910 }, -- Spell Lock (Grimoire of Sacrifice)
		[171138] = { parent = 119910 }, -- Shadow Lock (Doomguard)
		[171139] = { parent = 119910 }, -- Shadow Lock (Grimoire of Sacrifice)
		[171140] = { parent = 119910 }, -- Shadow Lock (Command Demon)
	[171152] = { duration = 60, class = "WARLOCK" }, -- Meteor Strike
	[196098] = { duration = 120, class = "WARLOCK" }, -- Soul Harvest
	[199890] = { duration = 15, class = "WARLOCK" }, -- Curse of Tongues
	[199892] = { duration = 20, class = "WARLOCK" }, -- Curse of Weakness
	[199954] = { duration = 45, class = "WARLOCK" }, -- Curse of Fragility
	[212295] = { duration = 45, class = "WARLOCK" }, -- Nether Ward
	[221703] = { duration = 30, class = "WARLOCK" }, -- Casting Circle

		-- Affliction

		[5484] = { duration = 40, class = "WARLOCK", specID = { 265 } }, -- Howl of Terror
		[48181] = { duration = 25, class = "WARLOCK", specID = { 265 } }, -- Haunt
		[205179] = { duration = 40, class = "WARLOCK", specID = { 265 } }, -- Phantom Singularity

		-- Demonology

		[30283] = { duration = 30, class = "WARLOCK", specID = { 266, 267 } }, -- Shadowfury
		[89751] = { duration = 45, class = "WARLOCK", specID = { 266 } }, -- Felstorm
			[115831] = { parent = 89751 }, -- Wrathstorm
		[89766] = { duration = 30, class = "WARLOCK", specID = { 266 } }, -- Axe Toss
		[201996] = { duration = 90, class = "WARLOCK", specID = { 266 } }, -- Call Observer
		[205180] = { duration = 24, class = "WARLOCK", specID = { 266 } }, -- Summon Darkglare
		[205181] = { duration = 14, class = "WARLOCK", specID = { 266 }, charges = 2 }, -- Shadowflame
		[211714] = { duration = 45, class = "WARLOCK", specID = { 266 } }, -- Thal'kiel's Consumption
		[212459] = { duration = 90, class = "WARLOCK", specID = { 266 } }, -- Call Fel Lord
		[212619] = { duration = 24, class = "WARLOCK", specID = { 266 } }, -- Call Felhunter
		[212623] = { duration = 15, class = "WARLOCK", specID = { 266 } }, -- Singe Magic

		--  Destruction

		[17962] = { duration = 10, class = "WARLOCK", specID = { 267 }, charges = 2 }, -- Conflagrate
        [17877] = { parent = 17962, duration = 10, charges = 2 }, -- Shadowburn (talent replacement)
		[80240] = { duration = 45, class = "WARLOCK", specID = { 267 } }, -- Havoc
        [200546] = { parent = 80240, duration = 45 }, -- Bane of Havoc (PvP replacement)
		[152108] = { duration = 30, class = "WARLOCK", specID = { 267 } }, -- Cataclysm
		[196447] = { duration = 25, class = "WARLOCK", specID = { 267 } }, -- Channel Demonfire
		[196586] = { duration = 45, class = "WARLOCK", specID = { 267 }, charges = 3 }, -- Dimensional Rift
		[212284] = { duration = 25, class = "WARLOCK", specID = { 267 } }, -- Firestone

	-- Shaman

	[2825] = { duration = 300, class = "SHAMAN" }, -- Bloodlust
		[32182] = { parent = 2825 }, -- Heroism
	[20608] = { duration = 1800, class = "SHAMAN" }, -- Reincarnation
	[21169] = { parent = 20608, class = "SHAMAN" }, -- actual self-resurrection cast
	[51485] = { duration = 30, class = "SHAMAN" }, -- Earthgrab Totem
	[51514] = { duration = 30, class = "SHAMAN" }, -- Hex
		[196932] = { parent = 51514, duration = 30 }, -- Voodoo Totem
		[210873] = { parent = 51514 }, -- Hex (Compy)
		[211004] = { parent = 51514 }, -- Hex (Spider)
		[211010] = { parent = 51514 }, -- Hex (Snake)
		[211015] = { parent = 51514 }, -- Hex (Cockroach)
	[57994] = { default = true, duration = 12, class = "SHAMAN" }, -- Wind Shear
	[108271] = { duration = 90, class = "SHAMAN" }, -- Astral Shift
		[210918] = { parent = 108271, duration = 45 }, -- Ethereal Form
	[114049] = { duration = 180, class = "SHAMAN" }, -- Ascendance
		[114050] = { parent = 114049 }, -- Ascendance (Elemental)
		[114051] = { parent = 114049 }, -- Ascendance (Enhancement)
		[114052] = { parent = 114049 }, -- Ascendance (Restoration)
	[192058] = { duration = 45, class = "SHAMAN" }, -- Lightning Surge Totem
	[192077] = { duration = 120, class = "SHAMAN" }, -- Wind Rush Totem
	[204330] = { duration = 40, class = "SHAMAN" }, -- Skyfury Totem
	[204331] = { duration = 45, class = "SHAMAN" }, -- Counterstrike Totem
	[204332] = { duration = 30, class = "SHAMAN" }, -- Windfury Totem

		-- Elemental

		[16166] = { duration = 120, class = "SHAMAN", specID = { 262 } }, -- Elemental Mastery
		[51490] = { duration = 45, class = "SHAMAN", specID = { 262 } }, -- Thunderstorm
		[108281] = { duration = 120, class = "SHAMAN", specID = { 262, 264 } }, -- Ancestral Guidance
		[192063] = { duration = 15, class = "SHAMAN", specID = { 262, 264 } }, -- Gust of Wind
		[192222] = { duration = 60, class = "SHAMAN", specID = { 262 } }, -- Liquid Magma Totem
		[198067] = { duration = 300, class = "SHAMAN", specID = { 262 } }, -- Fire Elemental
			[192249] = { parent = 198067, duration = 150 }, -- Storm Elemental
		[198103] = { duration = 300, class = "SHAMAN", specID = { 262 } }, -- Earth Elemental
		[204437] = { duration = 30, class = "SHAMAN", specID = { 262 } }, -- Lightning Lasso
		[205495] = { duration = 60, class = "SHAMAN", specID = { 262 } }, -- Stormkeeper

		-- Enhancement

		[58875] = { duration = 60, class = "SHAMAN", specID = { 263 } }, -- Spirit Walk
		[196884] = { duration = 30, class = "SHAMAN", specID = { 263 } }, -- Feral Lunge
		[197214] = { duration = 40, class = "SHAMAN", specID = { 263 } }, -- Sundering
		[201898] = { duration = 45, class = "SHAMAN", specID = { 263 } }, -- Windsong
		[204366] = { duration = 45, class = "SHAMAN", specID = { 263 } }, -- Thundercharge
		[204945] = { duration = 60, class = "SHAMAN", specID = { 263 } }, -- Doom Winds

		-- Restoration

		[5394] = { duration = 30, class = "SHAMAN", specID = { 264 } }, -- Healing Stream Totem
		[79206] = { duration = 120, class = "SHAMAN", specID = { 264 } }, -- Spiritwalker's Grace
		[98008] = { duration = 180, class = "SHAMAN", specID = { 264 } }, -- Spirit Link Totem
		[108280] = { duration = 180, class = "SHAMAN", specID = { 264 } }, -- Healing Tide Totem
		[157153] = { duration = 30, class = "SHAMAN", specID = { 264 } }, -- Cloudburst Totem
		[198838] = { duration = 60, class = "SHAMAN", specID = { 264 } }, -- Earthen Shield Totem
		[204336] = { duration = 30, class = "SHAMAN", specID = { 264 } }, -- Grounding Totem
		[207399] = { duration = 300, class = "SHAMAN", specID = { 264 } }, -- Ancestral Protection Totem
		[207778] = { duration = 45, class = "SHAMAN", specID = { 264 } }, -- Gift of the Queen

	-- Hunter

	[1543] = { duration = 20, class = "HUNTER" }, -- Flare
	[5384] = { duration = 30, class = "HUNTER" }, -- Feign Death
	[109304] = { duration = 120, class = "HUNTER" }, -- Exhilaration (Beast Mastery, Survival)
	[131894] = { duration = 60, class = "HUNTER" }, -- A Murder of Crows (Beast Mastery, Marksmanship)
		[206505] = { parent = 131894 }, -- A Murder of Crows (Survival)
	[186257] = { duration = 180, class = "HUNTER" }, -- Aspect of the Cheetah; Pathfinder requires evidence
	[186265] = { duration = 180, class = "HUNTER" }, -- Aspect of the Turtle
	[187650] = { duration = 30, class = "HUNTER" }, -- Freezing Trap
        [162488] = { parent = 187650, duration = 60 }, -- Steel Trap (Legion talent replacement)
	[202914] = { duration = 45, class = "HUNTER" }, -- Spider Sting
	[209997] = { duration = 30, class = "HUNTER" }, -- Play Dead

		-- Beast Mastery

		[781] = { duration = 20, class = "HUNTER", specID = { 253, 254, 255 } }, -- Disengage
		[19386] = { duration = 45, class = "HUNTER", specID = { 253, 254 } }, -- Wyvern Sting
		[19574] = { duration = 90, class = "HUNTER", specID = { 253 } }, -- Bestial Wrath
		[19577] = { duration = 60, class = "HUNTER", specID = { 253 } }, -- Intimidation
		[109248] = { duration = 45, class = "HUNTER", specID = { 253, 254 } }, -- Binding Shot
		[147362] = { default = true, duration = 24, class = "HUNTER", specID = { 253, 254 } }, -- Counter Shot
		[193530] = { duration = 120, class = "HUNTER", specID = { 253 } }, -- Aspect of the Wild
		[201430] = { duration = 180, class = "HUNTER", specID = { 253 } }, -- Stampede
		[207068] = { duration = 60, class = "HUNTER", specID = { 253 } }, -- Titan's Thunder
		[208652] = { duration = 30, class = "HUNTER", specID = { 253 } }, -- Dire Beast: Hawk

		-- Marksmanship

		[34477] = { duration = 30, class = "HUNTER", specID = { 253, 254, 255 } }, -- Misdirection / Beast Mastery PvP replacement
        [248518] = { parent = 34477, duration = 45 }, -- Interlope
		[186387] = { duration = 30, class = "HUNTER", specID = { 254 } }, -- Bursting Shot
		[193526] = { duration = 180, class = "HUNTER", specID = { 254 } }, -- Trueshot
		[199483] = { duration = 60, class = "HUNTER", specID = { 253, 254, 255 } }, -- Camouflage
		[204147] = { duration = 20, class = "HUNTER", specID = { 254 } }, -- Windburst
		[206817] = { duration = 60, class = "HUNTER", specID = { 254 } }, -- Sentinel
		[209789] = { duration = 30, class = "HUNTER", specID = { 254 } }, -- Freezing Arrow
		[213691] = { parent = 186387, duration = 30 }, -- Scatter Shot

		-- Survival

		[53271] = { duration = 45, class = "HUNTER", specID = { 255 } }, -- Master's Call
		[186289] = { duration = 120, class = "HUNTER", specID = { 255 } }, -- Aspect of the Eagle		
		[187698] = { duration = 30, class = "HUNTER", specID = { 255 } }, -- Tar Trap
		[187707] = { default = true, duration = 15, class = "HUNTER", specID = { 255 } }, -- Muzzle
		[190925] = { duration = 20, class = "HUNTER", specID = { 255 } }, -- Harpoon
		[191241] = { duration = 25, class = "HUNTER", specID = { 255 } }, -- Sticky Bomb
		[191433] = { duration = 30, class = "HUNTER", specID = { 255 } }, -- Explosive Trap
		[194407] = { duration = 60, class = "HUNTER", specID = { 255 } }, -- Spitting Cobra
		[201078] = { duration = 120, class = "HUNTER", specID = { 255 } }, -- Snake Hunter
		[203415] = { duration = 45, class = "HUNTER", specID = { 255 } }, -- Fury of the Eagle
		[205691] = { duration = 120, class = "HUNTER", specID = { 255 } }, -- Dire Beast: Basilisk
		[212640] = { duration = 25, class = "HUNTER", specID = { 255 } }, -- Mending Bandage

	-- Mage

	[66] = { duration = 300, class = "MAGE" }, -- Invisibility
		[110959] = { parent = 66, duration = 120 }, -- Greater Invisibility
	[1953] = { duration = 15, class = "MAGE" }, -- Blink
		[212653] = { parent = 1953, duration = 15, charges = 2 }, -- Shimmer
	[2139] = { default = true, duration = 24, class = "MAGE" }, -- Counterspell
	[11426] = { duration = 25, class = "MAGE", specID = { 64 } }, -- Ice Barrier
	[45438] = { duration = 240, class = "MAGE" }, -- Ice Block
	[55342] = { duration = 120, class = "MAGE" }, -- Mirror Image
	[80353] = { duration = 300, class = "MAGE" }, -- Time Warp
	[108839] = { duration = 20, class = "MAGE", charges = 3 }, -- Ice Floes
	[113724] = { duration = 45, class = "MAGE" }, -- Ring of Frost
	[116011] = { duration = 40, class = "MAGE", charges = 2 }, -- Rune of Power
	[198111] = { duration = 45, class = "MAGE" }, -- Temporal Shield

		-- Arcane

		[12042] = { duration = 90, class = "MAGE", specID = { 62 } }, -- Arcane Power
		[12051] = { duration = 90, class = "MAGE", specID = { 62 } }, -- Evocation
		[153626] = { duration = 20, class = "MAGE", specID = { 62 } }, -- Arcane Orb
		[157980] = { duration = 25, class = "MAGE", specID = { 62 } }, -- Supernova
		[195676] = { duration = 30, class = "MAGE", specID = { 62 } }, -- Displacement
			[212801] = { parent = 195676 }, -- Displacement (Shimmer variant, Legion)
		[198158] = { duration = 60, class = "MAGE", specID = { 62 } }, -- Mass Invisibility
		[205025] = { duration = 60, class = "MAGE", specID = { 62 } }, -- Presence of Mind
		[224968] = { duration = 60, class = "MAGE", specID = { 62 } }, -- Mark of Aluneth

		-- Fire

		[31661] = { duration = 20, class = "MAGE", specID = { 63 } }, -- Dragon's Breath
        [108853] = { duration = 12, class = "MAGE", specID = { 63 }, charges = 2 }, -- Fire Blast (optional; base recharge, haste/talent unknown)

		[153561] = { duration = 45, class = "MAGE", specID = { 63 } }, -- Meteor
		[157981] = { duration = 25, class = "MAGE", specID = { 63 } }, -- Blast Wave
		[190319] = { duration = 120, class = "MAGE", specID = { 63 } }, -- Combustion
		[194466] = { duration = 45, class = "MAGE", specID = { 63 }, charges = 3 }, -- Phoenix's Flames

		-- Frost

		[122] = { duration = 30, class = "MAGE" }, -- Frost Nova (base; Ice Ward adds a charge)
		[86949] = { duration = 300, class = "MAGE", specID = { 63 } }, -- Cauterize: user-confirmed internal CD
			[87023] = { parent = 86949 }, -- actual proc aura
			[87024] = { parent = 86949 }, -- lockout aura
		[120] = { duration = 12, class = "MAGE", specID = { 64 } }, -- Cone of Cold
		[235219] = { duration = 300, class = "MAGE", specID = { 64 } }, -- Cold Snap
		[12472] = { duration = 180, class = "MAGE", specID = { 64 } }, -- Icy Veins
			[198144] = { parent = 12472, duration = 60 }, -- Ice Form
		[31687] = { duration = 60, class = "MAGE", specID = { 64 } }, -- Summon Water Elemental
		[84714] = { duration = 60, class = "MAGE", specID = { 64 } }, -- Frozen Orb
		[153595] = { duration = 30, class = "MAGE", specID = { 64 } }, -- Comet Storm
		[157997] = { duration = 25, class = "MAGE", specID = { 64 } }, -- Ice Nova
		[205021] = { duration = 60, class = "MAGE", specID = { 64 } }, -- Ray of Frost
		[214634] = { duration = 45, class = "MAGE", specID = { 64 } }, -- Ebonbolt

	-- Rogue

	[1725] = { duration = 30, class = "ROGUE" }, -- Distract
	[1766] = { default = true, duration = 15, class = "ROGUE" }, -- Kick
	[1856] = { duration = 120, class = "ROGUE" }, -- Vanish; Flickering Shadows requires evidence
	[2983] = { duration = 60, class = "ROGUE" }, -- Sprint
	[31224] = { duration = 90, class = "ROGUE" }, -- Cloak of Shadows
	[57934] = { duration = 30, class = "ROGUE" }, -- Tricks of the Trade
	[137619] = { duration = { default = 60, [261] = 40 }, class = "ROGUE" }, -- Marked for Death
	[152150] = { duration = 20, class = "ROGUE" }, -- Death from Above

		-- Assassination

		[408] = { duration = 20, class = "ROGUE", specID = { 259, 261 } }, -- Kidney Shot
		[703] = { duration = 15, class = "ROGUE", specID = { 259 } }, -- Garrote
		[5277] = { duration = 120, class = "ROGUE", specID = { 259, 261 } }, -- Evasion
		[36554] = { duration = 30, class = "ROGUE", specID = { 259, 261 }, specCharges = { [261] = 2 } }, -- Shadowstep
		[79140] = { duration = 120, class = "ROGUE", specID = { 259 } }, -- Vendetta
		[192759] = { duration = 45, class = "ROGUE", specID = { 259 } }, -- Kingsbane
		[200806] = { duration = 45, class = "ROGUE", specID = { 259 } }, -- Exsanguinate
		[206328] = { duration = 25, class = "ROGUE", specID = { 259 } }, -- Shiv

		-- Outlaw

		[1776] = { duration = 10, class = "ROGUE", specID = { 260 } }, -- Gouge
		[2094] = { duration = 120, class = "ROGUE", specID = { 260, 261 } }, -- Blind
			[199743] = { parent = 2094, duration = 20 }, -- Parley
		[13750] = { duration = 180, class = "ROGUE", specID = { 260 } }, -- Adrenaline Rush
		[51690] = { duration = 120, class = "ROGUE", specID = { 260 } }, -- Killing Spree
		[185767] = { duration = 60, class = "ROGUE", specID = { 260 } }, -- Cannonball Barrage
		[195457] = { duration = 30, class = "ROGUE", specID = { 260 } }, -- Grappling Hook
		[198529] = { duration = 120, class = "ROGUE", specID = { 260 } }, -- Plunder Armor
		[199754] = { duration = 120, class = "ROGUE", specID = { 260 } }, -- Riposte
		[199804] = { duration = 20, class = "ROGUE", specID = { 260 } }, -- Between the Eyes
		[202665] = { duration = 90, class = "ROGUE", specID = { 260 } }, -- Curse of the Dreadblades
		[207777] = { duration = 45, class = "ROGUE", specID = { 260 } }, -- Dismantle

		-- Subtlety

		[121471] = { duration = 180, class = "ROGUE", specID = { 261 } }, -- Shadow Blades
		[185313] = { duration = 60, class = "ROGUE", specID = { 261 }, charges = 2 }, -- Shadow Dance
		[207736] = { duration = 120, class = "ROGUE", specID = { 261 } }, -- Shadowy Duel
		[209782] = { duration = 60, class = "ROGUE", specID = { 261 } }, -- Goremaw's Bite
		[212182] = { duration = 180, class = "ROGUE", specID = { 261 } }, -- Smoke Bomb
		[213981] = { duration = 60, class = "ROGUE", specID = { 261 } }, -- Cold Blood

	-- Monk

	[109132] = { duration = 20, class = "MONK", charges = 2 }, -- Roll
		[115008] = { parent = 109132, duration = 20, charges = 2 }, -- Chi Torpedo
	[115078] = { duration = 15, class = "MONK" }, -- Paralysis
	[116841] = { duration = 30, class = "MONK" }, -- Tiger's Lust
	[116844] = { duration = 45, class = "MONK" }, -- Ring of Peace
	[119381] = { duration = 45, class = "MONK" }, -- Leg Sweep
	[119996] = { duration = 25, class = "MONK" }, -- Transcendence: Transfer
	[122278] = { duration = 120, class = "MONK" }, -- Dampen Harm
	[122783] = { duration = 90, class = "MONK" }, -- Diffuse Magic
	[123986] = { duration = 30, class = "MONK" }, -- Chi Burst
	[213664] = { duration = 120, class = "MONK", specID = { 268 } }, -- Nimble Brew

		-- Brewmaster

		[115203] = { duration = 420, class = "MONK", specID = { 268 } }, -- Fortifying Brew
		[243435] = { duration = 90, class = "MONK", specID = { 270 } }, -- Fortifying Brew (Mistweaver)
		[115399] = { duration = 90, class = "MONK", specID = { 268 } }, -- Black Ox Brew
		[116705] = { default = true, duration = 15, class = "MONK", specID = { 268, 269 } }, -- Spear Hand Strike
		[132578] = { duration = 180, class = "MONK", specID = { 268 } }, -- Invoke Niuzao, the Black Ox
		[202162] = { duration = 45, class = "MONK", specID = { 268 } }, -- Guard
		[202370] = { duration = 30, class = "MONK", specID = { 268 } }, -- Mighty Ox Kick

		-- Windwalker

		[101545] = { duration = 25, class = "MONK", specID = { 269 } }, -- Flying Serpent Kick
		[113656] = { duration = 24, class = "MONK", specID = { 269 } }, -- Fists of Fury
		[115080] = { duration = 120, class = "MONK", specID = { 269 } }, -- Touch of Death
			[152173] = { parent = 137639, duration = 90 }, -- Serenity
		[115176] = { duration = 300, class = "MONK", specID = { 268 } }, -- Zen Meditation
			[201325] = { duration = 45, class = "MONK", specID = { 269 } }, -- Zen Moment (PvP)
		[115288] = { duration = 60, class = "MONK", specID = { 269 } }, -- Energizing Elixir
		[122470] = { duration = 90, class = "MONK", specID = { 269 } }, -- Touch of Karma
		[123904] = { duration = 180, class = "MONK", specID = { 269 } }, -- Invoke Xuen, the White Tiger
		[137639] = { duration = 90, class = "MONK", specID = { 269 }, charges = 2 }, -- Storm, Earth, and Fire
		[152175] = { duration = 24, class = "MONK", specID = { 269 } }, -- Whirling Dragon Punch
		[201318] = { duration = 90, class = "MONK", specID = { 269 } }, -- Fortifying Elixir		

		-- Mistweaver

		[205234] = { duration = 15, class = "MONK", specID = { 270 }, charges = 3 }, -- Healing Sphere (PvP)
		[115310] = { duration = 180, class = "MONK", specID = { 270 } }, -- Revival
		[116680] = { duration = 30, class = "MONK", specID = { 270 } }, -- Thunder Focus Tea
		[116849] = { duration = 180, class = "MONK", specID = { 270 } }, -- Life Cocoon
		[197908] = { duration = 90, class = "MONK", specID = { 270 } }, -- Mana Tea
		[198664] = { duration = 180, class = "MONK", specID = { 270 } }, -- Invoke Chi-Ji, the Red Crane
		[198898] = { duration = 15, class = "MONK", specID = { 270 } }, -- Song of Chi-Ji
		[216113] = { duration = 45, class = "MONK", specID = { 270 } }, -- Way of the Crane


    -- Legion artifact actives with an actual cooldown; opt-in, not default PvP icons.
    [214326] = { duration = 75, class = "MONK", specID = { 268 } }, -- Exploding Keg
    [216698] = { duration = 5, class = "WARLOCK", specID = { 265 } }, -- Reap Souls

    -- Optional Legion 26124 additions: verified against OmniCD 1.0.7 and the
    -- corresponding client cooldown/charge categories and talent/spec rows.
    -- No change to the default spell selection.
    [236320] = { duration = 90, class = "WARRIOR", specID = { 71 } }, -- War Banner
    [234877] = { duration = 30, class = "WARLOCK", specID = { 265 } }, -- Curse of Shadows
    [212356] = { duration = 60, class = "WARLOCK", specID = { 265 } }, -- Soulshatter
    [48020] = { duration = 30, class = "WARLOCK" }, -- Demonic Circle: Teleport
    [53480] = { duration = 60, class = "HUNTER" }, -- Roar of Sacrifice (Cunning pet)
    [185311] = { duration = 30, class = "ROGUE" }, -- Crimson Vial
    [2050] = { duration = 60, class = "PRIEST", specID = { 257 } }, -- Holy Word: Serenity
    [88625] = { duration = 60, class = "PRIEST", specID = { 257 } }, -- Holy Word: Chastise
    [34861] = { duration = 60, class = "PRIEST", specID = { 257 } }, -- Holy Word: Sanctify
    [233759] = { duration = 60, class = "MONK", specID = { 269 } }, -- Grapple Weapon
    [115308] = { duration = 21, charges = 3, class = "MONK", specID = { 268 } }, -- Ironskin Brew
        [119582] = { parent = 115308 }, -- Purifying Brew: same charge category 1562
    [235903] = { duration = 10, class = "DEMONHUNTER", specID = { 577 } }, -- Mana Rift
    [236189] = { duration = 90, class = "DEMONHUNTER", specID = { 581 } }, -- Demonic Infusion
    [203720] = { duration = 15, charges = 2, class = "DEMONHUNTER", specID = { 581 } }, -- Demon Spikes
    [212084] = { duration = 60, class = "DEMONHUNTER", specID = { 581 } }, -- Fel Devastation
    [189110] = { duration = 20, charges = 2, class = "DEMONHUNTER", specID = { 581 } }, -- Infernal Strike
    [235450] = { duration = 25, class = "MAGE", specID = { 62 } }, -- Prismatic Barrier
    [235313] = { duration = 25, class = "MAGE", specID = { 63 } }, -- Blazing Barrier
    [236776] = { duration = 40, class = "HUNTER", specID = { 254 } }, -- Hi-Explosive Trap
    [212638] = { duration = 10, class = "HUNTER", specID = { 255 } }, -- Tracker's Net
    [202797] = { duration = 30, class = "HUNTER" }, -- Viper Sting
    [202900] = { duration = 24, class = "HUNTER" }, -- Scorpid Sting

	-- Standard combat racials and PvP medallion; optional in existing profiles.
	[7744] = { duration = 120, class = "RACIAL" },
	[20549] = { duration = 90, class = "RACIAL" },
	[20572] = { duration = 120, class = "RACIAL" },
	[20577] = { duration = 120, class = "RACIAL" }, -- Cannibalize
	[20589] = { duration = 60, class = "RACIAL" },
	[20594] = { duration = 120, class = "RACIAL" },
	[26297] = { duration = 180, class = "RACIAL" },
	[28730] = { duration = 90, class = "RACIAL" },
	[58984] = { duration = 120, class = "RACIAL" },
	[59544] = { duration = 180, class = "RACIAL" },
	[59752] = { duration = 120, class = "RACIAL" },
	[68992] = { duration = 120, class = "RACIAL" },
	[69070] = { duration = 90, class = "RACIAL" },
	[107079] = { duration = 120, class = "RACIAL" },
	[208683] = { duration = 120, class = "RACIAL" },
    [195710] = { parent = 208683, duration = 180, class = "RACIAL" }, -- Honorable Medallion; estimate if talent unknown
    [195901] = { parent = 208683, duration = 60, class = "RACIAL" }, -- observed Adaptation lockout aura (not a separate icon)
	[25046] = { parent = 28730, class = "RACIAL" },
	[28880] = { parent = 59544, class = "RACIAL" },
	[33697] = { parent = 20572, class = "RACIAL" },
	[33702] = { parent = 20572, class = "RACIAL" },
	[50613] = { parent = 28730, class = "RACIAL" },
	[59542] = { parent = 59544, class = "RACIAL" },
	[59543] = { parent = 59544, class = "RACIAL" },
	[59545] = { parent = 59544, class = "RACIAL" },
	[59547] = { parent = 59544, class = "RACIAL" },
	[59548] = { parent = 59544, class = "RACIAL" },
	[69041] = { parent = 69070, class = "RACIAL" },
	[69179] = { parent = 28730, class = "RACIAL" },
	[80483] = { parent = 28730, class = "RACIAL" },
	[121093] = { parent = 59544, class = "RACIAL" },
	[129597] = { parent = 28730, class = "RACIAL" },
	[155145] = { parent = 28730, class = "RACIAL" },
	[202719] = { parent = 28730, class = "RACIAL" },
	[232633] = { parent = 28730, class = "RACIAL" },

	-- Allied races: UWoW x100, combat casts only.
	[255647] = { duration = 150, class = "RACIAL" }, -- LightforgedDraenei
	[256948] = { duration = 180, class = "RACIAL" }, -- VoidElf
	[255654] = { duration = 120, class = "RACIAL" }, -- HighmountainTauren
	[260364] = { duration = 180, class = "RACIAL" }, -- Nightborne
	[265221] = { duration = 120, class = "RACIAL" }, -- DarkIronDwarf
	[287712] = { duration = 150, class = "RACIAL" }, -- KulTiran
	[274738] = { duration = 120, class = "RACIAL" }, -- MagharOrc
	[291944] = { duration = 150, class = "RACIAL" }, -- ZandalariTroll
	[312411] = { duration = 90, class = "RACIAL" }, -- Vulpera
	[1237885] = { duration = 180, class = "RACIAL" }, -- Harronir
	[1259686] = { duration = 90, class = "RACIAL" }, -- Skyborne
}

-- UWoW April 2026 / Legion 7.3.5: the active Earthen Grasp replacement, not its passive talent.
-- No alias for ordinary Entangling Roots (339), which has no such cooldown.
OmniBar.cooldowns[235963] = { duration = 15, class = "DRUID", specID = {103} }
-- Published Plus active spells; no implicit default icons. Loaded before Validation copies defaults.
OmniBar.cooldowns[414660] = { duration=120, class="MAGE", specID={64} }
-- Frost replaced Ice Floes; do not alter other specs without evidence.
OmniBar.cooldowns[108839].specID={62,63}
OmniBar.cooldowns[80313] = { duration=30, class="DRUID", specID={104} }
OmniBar.cooldowns[247454] = { duration=20, class="DEMONHUNTER", specID={581} }
OmniBar.cooldowns[1454] = { duration=30, charges=3, class="WARLOCK" }
OmniBar.cooldowns[386071] = { duration=90, class="WARRIOR", specID={73} }
OmniBar.cooldowns[384318] = { duration=30, class="WARRIOR", specID={73} }

-- Tactical visual categories only; original default interrupt selection remains intact.
OmniBar.pvpOptionalRotation = {
 [247454]=true,[1454]=true,[384318]=true,[414660]=true,
 [1725]=true,[2565]=true,[5394]=true,[17962]=true,[20484]=true,[20608]=true,[20707]=true,[32379]=true,
 [34477]=true,[43265]=true,[57934]=true,[61999]=true,[89751]=true,[108853]=true,[114158]=true,[123986]=true,
 [152150]=true,[153595]=true,[153626]=true,[157153]=true,[184092]=true,[185767]=true,[188499]=true,[194407]=true,
 [196447]=true,[197690]=true,[204332]=true,[204596]=true,[205181]=true,[205636]=true,[206817]=true,[208652]=true,
 [216698]=true,
}
OmniBar.pvpTactical = {
 [80313]=true,[386071]=true,
 [66]=true,[99]=true,[100]=true,[122]=true,[408]=true,[498]=true,[586]=true,[642]=true,
 [703]=true,[740]=true,[781]=true,[853]=true,[871]=true,[1022]=true,[1044]=true,[1122]=true,
 [1160]=true,[1543]=true,[1719]=true,[1766]=true,[1776]=true,[1850]=true,[1856]=true,[1953]=true,
 [2050]=true,[2094]=true,[2139]=true,[2983]=true,[5211]=true,[5246]=true,[5277]=true,[5384]=true,
 [5484]=true,[6358]=true,[6360]=true,[6544]=true,[6552]=true,[6789]=true,[6940]=true,[7744]=true,
 [8122]=true,[10060]=true,[11426]=true,[12042]=true,[12051]=true,[12472]=true,[12975]=true,[13750]=true,
 [15286]=true,[15487]=true,[18499]=true,[19236]=true,[19386]=true,[19574]=true,[19577]=true,[20066]=true,
 [20549]=true,[20572]=true,[20589]=true,[20594]=true,[22570]=true,[22812]=true,[22842]=true,[23920]=true,
 [26297]=true,[28730]=true,[29166]=true,[30283]=true,[31224]=true,[31661]=true,[31821]=true,[31850]=true,
 [31884]=true,[31935]=true,[32375]=true,[33206]=true,[33891]=true,[34861]=true,[36554]=true,[45438]=true,
 [46968]=true,[47476]=true,[47481]=true,[47528]=true,[47536]=true,[47568]=true,[47585]=true,[47788]=true,
 [48020]=true,[48707]=true,[48792]=true,[49028]=true,[49206]=true,[49576]=true,[51052]=true,[51271]=true,
 [51485]=true,[51490]=true,[51514]=true,[53271]=true,[53480]=true,[55233]=true,[57994]=true,[58875]=true,
 [58984]=true,[59544]=true,[59752]=true,[61336]=true,[62618]=true,[63560]=true,[64843]=true,[68992]=true,
 [69070]=true,[73325]=true,[77606]=true,[78675]=true,[79140]=true,[79206]=true,[80240]=true,[86659]=true,
 [86949]=true,[88625]=true,[89766]=true,[91802]=true,[96231]=true,[97462]=true,[98008]=true,[101545]=true,
 [102280]=true,[102342]=true,[102351]=true,[102359]=true,[102401]=true,[102558]=true,[102793]=true,[104773]=true,
 [105809]=true,[106839]=true,[106898]=true,[106951]=true,[107079]=true,[107570]=true,[107574]=true,[108199]=true,
 [108238]=true,[108271]=true,[108280]=true,[108416]=true,[108968]=true,[109132]=true,[109248]=true,[109304]=true,
 [111896]=true,[113656]=true,[113724]=true,[114049]=true,[115078]=true,[115080]=true,[115176]=true,[115203]=true,
 [115310]=true,[115399]=true,[115750]=true,[116011]=true,[116705]=true,[116841]=true,[116844]=true,[116849]=true,
 [118038]=true,[119381]=true,[119910]=true,[119996]=true,[121471]=true,[122278]=true,[122470]=true,[122783]=true,
 [132469]=true,[137639]=true,[147362]=true,[152279]=true,[157980]=true,[157981]=true,[157997]=true,[167105]=true,
 [171152]=true,[179057]=true,[183752]=true,[184364]=true,[184662]=true,[185311]=true,[185313]=true,[186257]=true,
 [186265]=true,[186289]=true,[186387]=true,[187650]=true,[187698]=true,[187707]=true,[190319]=true,[190784]=true,
 [190925]=true,[191427]=true,[192058]=true,[192063]=true,[192077]=true,[193526]=true,[193530]=true,[194223]=true,
 [194466]=true,[194679]=true,[195457]=true,[195676]=true,[196098]=true,[196555]=true,[196718]=true,[196762]=true,
 [196770]=true,[196884]=true,[197214]=true,[197268]=true,[197721]=true,[197862]=true,[197871]=true,[197908]=true,
 [198013]=true,[198111]=true,[198158]=true,[198304]=true,[198793]=true,[198817]=true,[198838]=true,[198898]=true,
 [199483]=true,[199754]=true,[199804]=true,[199890]=true,[199892]=true,[199954]=true,[200183]=true,[200851]=true,
 [201318]=true,[201996]=true,[202137]=true,[202138]=true,[202162]=true,[202370]=true,[202665]=true,[202797]=true,
 [202900]=true,[202914]=true,[203727]=true,[204021]=true,[204150]=true,[204330]=true,[204331]=true,[204336]=true,
 [204366]=true,[204437]=true,[204939]=true,[204945]=true,[205191]=true,[205273]=true,[205495]=true,[205604]=true,
 [205629]=true,[205630]=true,[205691]=true,[206328]=true,[206491]=true,[206572]=true,[206649]=true,[206803]=true,
 [206977]=true,[207167]=true,[207256]=true,[207319]=true,[207399]=true,[207684]=true,[207736]=true,[207777]=true,
 [208683]=true,[209749]=true,[209789]=true,[209997]=true,[210256]=true,[210294]=true,[211048]=true,[211522]=true,
 [211881]=true,[212182]=true,[212295]=true,[212459]=true,[212552]=true,[212619]=true,[212623]=true,[212638]=true,
 [212640]=true,[212800]=true,[213610]=true,[213664]=true,[213871]=true,[213981]=true,[214634]=true,[215652]=true,
 [215769]=true,[216113]=true,[218256]=true,[219809]=true,[220143]=true,[221527]=true,[221562]=true,[221703]=true,
 [227225]=true,[227847]=true,[233759]=true,[235219]=true,[235313]=true,[235450]=true,[235903]=true,[236077]=true,
 [236273]=true,[236320]=true,[236776]=true,[243435]=true,
 [235963]=true,
}
-- PvP presentation presets. The engine and canonical aliases are independent.
function OmniBar:ApplyPvPSelection(settings, mode)
    if type(settings) ~= 'table' then return false end
    if mode == 'restore' then
        local backup = settings.pvpSelectionBackup
        if type(backup) ~= 'table' then return false end
        for key, value in pairs(backup) do
            if type(key)=='string' and (key=='noDefault' or key:match('^spell%d+$')) then
                if value==0 then settings[key]=nil elseif type(value)=='boolean' then settings[key]=value end
            end
        end
        settings.pvpSelectionBackup=nil
        return true
    end
    if mode~='tactical' and mode~='clean' then return false end
    local backup=type(settings.pvpSelectionBackup)=='table' and settings.pvpSelectionBackup or {}
    local function set(key, value)
        if settings[key]==value then return end
        if backup[key]==nil then
            if type(settings[key])=='boolean' then backup[key]=settings[key] else backup[key]=0 end
        end
        settings[key]=value
    end
    -- Only canonical, built-in spells; retain custom entries and custom cooldown values.
    for id,spell in pairs(self.cooldowns) do
        if not spell.parent and not spell.custom then
            local key='spell'..id
            if mode=='tactical' then
                set(key, not not (self.pvpTactical[id] or spell.default) and not self.pvpOptionalRotation[id] or false)
            elseif self.pvpOptionalRotation[id] then
                if settings[key]==true or (settings[key]==nil and not settings.noDefault and spell.default) then set(key,false) end
            end
        end
    end
    if next(backup) then settings.pvpSelectionBackup=backup end
    return true
end
