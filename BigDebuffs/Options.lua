local _, ns = ...
local UwowCompatLibStub = ns.LibStub
local BigDebuffs = UwowCompatLibStub("AceAddon-3.0"):GetAddon("BigDebuffs")
local L = UwowCompatLibStub("AceLocale-3.0"):GetLocale("BigDebuffs")

local function BuildSpellOptions()
local WarningDebuffs = {}
for i = 1, #BigDebuffs.WarningDebuffs do
	local id = BigDebuffs.WarningDebuffs[i]
	local name = GetSpellInfo(id)
	-- Use the ID as the option key: multiple auras can share the same name.
	-- Missing spells on custom Legion servers must not abort the options file.
	WarningDebuffs["spell" .. id] = {
		type = "toggle",
		get = function() return BigDebuffs.db.profile.raidFrames.warningList[id] end,
		set = function(_, value) BigDebuffs.db.profile.raidFrames.warningList[id] = value BigDebuffs:Refresh() end,
		name = name or (L["Spell ID"] .. " " .. id),
		desc = L["Show this debuff if present while BigDebuffs are displayed"],
	}
end

local order = {
	immunities = 1,
	immunities_spells = 2,
	cc = 3,
	interrupts = 4,
	buffs_defensive = 5,
	buffs_offensive = 6,
	buffs_other = 7,
	roots = 8,
	special = 9,
	debuffs_offensive = 10, buffs_speed_boost = 11,
}
local SpellNames = {}
local SpellIcons = {}
local Spells = {}
for spellID, spell in pairs(BigDebuffs.Spells) do
	if not spell.parent then
		Spells[spell.type] = Spells[spell.type] or {
			name = L[spell.type],
			type = "group",
			order = order[spell.type],
			args = {},
		}
		local key = "spell"..spellID
		local raidFrames = not spell.arenaOnly and (spell.type == "cc" or spell.type == "roots" or spell.type == "special" or spell.type == "interrupts" or spell.type == "debuffs_offensive")
		Spells[spell.type].args[key] = {
			type = "group",
			get = function(info)
				local name = info[#info]
				return BigDebuffs.db.profile.spells[spellID] and BigDebuffs.db.profile.spells[spellID][name]
			end,
			set = function(info, value)
				local name = info[#info]
				BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
				BigDebuffs.db.profile.spells[spellID][name] = value
				BigDebuffs:Refresh()
			end,
			name = function() local name = SpellNames[spellID] or GetSpellInfo(spellID) SpellNames[spellID] = name return name or (L["Spell ID"] .. " " .. spellID) end,
			icon = function() local icon = SpellIcons[spellID] or GetSpellTexture(spellID) SpellIcons[spellID] = icon return icon end,
			args = {
				visibility = {
					order = 1,
					type = "group",
					name = L["Visibility"],
					inline = true,
					get = function(info)
						local name = info[#info]
						local value = (BigDebuffs.db.profile.spells[spellID] and BigDebuffs.db.profile.spells[spellID][name]) or
							(not BigDebuffs.Spells[spellID]["no"..name] and 1)
						return value == 1
					end,
					set = function(info, value)
						local name = info[#info]
						BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
						value = value and 1 or 0
						BigDebuffs.db.profile.spells[spellID][name] = value

						-- unset if default visibility
						local no = BigDebuffs.Spells[spellID]["no"..name]
						if (value == 1 and not no) or
							(value == 0 and no) then
							BigDebuffs.db.profile.spells[spellID][name] = nil
						end
						BigDebuffs:Refresh()
					end,
					args = {
						raidFrames = not spell.arenaOnly and {
							type = "toggle",
							name = L["Raid Frames"],
							desc = L["Show this spell on the raid frames"],
							width = "full",
							order = 1,
						} or nil,
						nameplates = not spell.arenaOnly and {type = "toggle", name = L["Nameplates"], width = "full", order = 3} or nil,
						unitFrames = {
							type = "toggle",
							name = L["Unit Frames"],
							desc = L["Show this spell on the unit frames"],
							width = "full",
							order = 2
						},
					},
				},
				priority = {
					type = "group",
					inline = true,
					name = L["Priority"],
					args = {
						customPriority = {
							name = L["Custom Priority"],
							type = "toggle",
							order = 2,
							set = function(info, value)
								BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
								BigDebuffs.db.profile.spells[spellID].customPriority = value
								if not value then
									BigDebuffs.db.profile.spells[spellID].priority = nil
								end
								BigDebuffs:Refresh()
							end,
						},
						priority = {
							name = L["Priority"],
							desc = L["Higher priority spells will take precedence regardless of duration"],
							type = "range",
							min = 1,
							max = 100,
							step = 1,
							order = 3,
							disabled = function() return not BigDebuffs.db.profile.spells[spellID] or not BigDebuffs.db.profile.spells[spellID].customPriority end,
							get = function(info)
								-- Pull the category priority
								return BigDebuffs.db.profile.spells[spellID] and BigDebuffs.db.profile.spells[spellID].priority and
									BigDebuffs.db.profile.spells[spellID].priority or
									BigDebuffs.db.profile.priority[spell.type]
							end,
						},
					},
				},
				
				size = raidFrames and {
					name = L["Size"],
					type = "group",
					inline = true,
					args = {
						customSize = {
							name = L["Custom Size"],
							type = "toggle",
							order = 4,
							set = function(info, value)
								local name = info[#info]
								BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
								BigDebuffs.db.profile.spells[spellID].customSize = value
								if not value then
									BigDebuffs.db.profile.spells[spellID].size = nil
								end
								BigDebuffs:Refresh()
							end,
						},
						size = {
							type = "range",
							isPercent = true,
							name = L["Size"],
							desc = L["Set the custom size of this spell"],
							get = function(info)
								-- Pull the category size
								return BigDebuffs.db.profile.spells[spellID] and BigDebuffs.db.profile.spells[spellID].size and
									BigDebuffs.db.profile.spells[spellID].size/100 or
									BigDebuffs.db.profile.raidFrames[string.lower(spell.type)]/100
							end,
							set = function(info, value)
								local name = info[#info]
								BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
								BigDebuffs.db.profile.spells[spellID][name] = value*100
								BigDebuffs:Refresh()
							end,
							disabled = function() return not BigDebuffs.db.profile.spells[spellID] or not BigDebuffs.db.profile.spells[spellID].customSize end,
							min = 0,
							max = 1,
							step = 0.01,
							order = 5,
						},
					},
				} or nil,
			},
		}
	end
end

return WarningDebuffs, Spells
end

-- The six unit-frame groups share identical controls. Construct them from
-- one definition so fixes apply consistently to player, target, party, etc.
local points = {auto=L["Automatic"], TOP=L["TOP"], BOTTOM=L["BOTTOM"], LEFT=L["LEFT"], RIGHT=L["RIGHT"], CENTER=L["CENTER"], TOPLEFT=L["TOPLEFT"], TOPRIGHT=L["TOPRIGHT"], BOTTOMLEFT=L["BOTTOMLEFT"], BOTTOMRIGHT=L["BOTTOMRIGHT"]}
local function Range(name, min, max, order)
	return {type="range", name=L[name], min=min, max=max, step=1, order=order}
end
local function Toggle(name, order)
	return {type="toggle", name=L[name], order=order}
end
local function FontOptions()
	return {type="group", name=L["Timer text"], inline=true, order=12, args={
		cooldownFont={type="select", name=L["Font"], values={FRIZQT="Friz Quadrata", ARIALN="Arial Narrow", MORPHEUS="Morpheus", SKURRI="Skurri"}, order=1},
		cooldownFontSize=Range("Font size",6,48,2),
		cooldownFontEffect={type="select", name=L["Font outline"], values={NONE=L["None"], OUTLINE=L["Outline"], THICKOUTLINE=L["Thick outline"]}, order=3},
	}}
end
local function PlateLayout(addon, key, label, order)
	local platePoints = {}; for k,v in pairs(points) do if k~="auto" then platePoints[k]=v end end
	local args={anchor={type="select", name=L["Anchor"], values=platePoints, order=2}, size=Range("Size",8,128,3), x=Range("Offset X",-150,150,4), y=Range("Offset Y",-150,150,5)}
	args.anchor.disabled=function() return addon.db.profile.nameplates.dualLayout end
	if key=="friendlyAnchor" then args.friendlyAnchorEnabled=Toggle("Separate friendly layout",1) end
	return {type="group", name=L[label], inline=true, order=order, args=args,
		get=function(info) return addon.db.profile.nameplates[key][info[#info]] end,
		set=function(info,v) addon.db.profile.nameplates[key][info[#info]]=v addon:Refresh() end}
end
local function CreateUnitFrameGroup(addon, unit, label, description, order)
	return {
		type = "group",
		name = label,
		desc = description,
		order = order,
		disabled = function(info)
			local field = info[#info]
			if field == unit then return false end
			if field == "enabled" then return not addon.db.profile.unitFrames.enabled end
			return not addon.db.profile.unitFrames.enabled or not addon.db.profile.unitFrames[unit].enabled
		end,
		get = function(info) return addon.db.profile.unitFrames[unit][info[#info]] end,
		set = function(info, value)
			addon.db.profile.unitFrames[unit][info[#info]] = value
			addon:Refresh()
		end,
		args = {
			enabled = {
				type = "toggle", name = L["Enabled"], width = "full", order = 1,
				desc = description,
				disabled = function() return not addon.db.profile.unitFrames.enabled end,
			},
			anchor = {
				type = "select", name = L["Anchor"], order = 2,
				desc = L["Anchor to attach the BigDebuffs frames"],
				values = { auto = L["Automatic"], manual = L["Manual"] },
			},
			size = {
				type = "range", name = L["Size"], order = 3,
				desc = L["Set the size of the frame"],
				min = 8, max = 512, step = 1,
				disabled = function()
					local config = addon.db.profile.unitFrames[unit]
					return not addon.db.profile.unitFrames.enabled or not config.enabled or (config.anchor == "auto" and config.matchFrameHeight)
				end,
			},
			anchorPoint={type="select", name=L["Anchor point"], values=points, order=4},
			relativePoint={type="select", name=L["Relative point"], values=points, order=5},
			x=Range("Offset X",-150,150,6), y=Range("Offset Y",-150,150,7),
			matchFrameHeight=Toggle("Match frame height",8),
		},
	}
end

function BigDebuffs:BuildOptions()
	if self.options then return self.options end

	local WarningDebuffs, Spells = BuildSpellOptions()
	self.options = {
		name = "BigDebuffs",
		descStyle = "inline",
		type = "group",
		plugins = {},
		childGroups = "tree",
		args = {
			vers = {
				order = 1,
				type = "description",
				name = "|cffffd700"..L["Version"].."|r "..(GetAddOnMetadata("BigDebuffs", "Version") or "7.3.5").."\n",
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
				name = L["Toggle Test Mode"],
				order = 3,
				func = "Test",
				handler = BigDebuffs,
			},
			raidFrames = {
				name = L["Raid Frames"],
				type = "group",
				disabled = function(info) return #info > 2 and info[#info] ~= "enabled" and not self.db.profile.raidFrames.enabled end,
				order = 10,
				get = function(info) local name = info[#info] return self.db.profile.raidFrames[name] end,
				set = function(info, value) local name = info[#info] self.db.profile.raidFrames[name] = value self:Refresh() end,
				args = {
					enabled = {
						type = "toggle",
						width = "normal",
						disabled = false,
						name = L["Enabled"],
						desc = L["Enable BigDebuffs on raid frames"],
						order = 1,
					},
					hideBliz = {
						type = "toggle",
						width = "normal",
						name = L["Hide Other Debuffs"],
						set = function(info, value)
							if value then
								self.db.profile.raidFrames.redirectBliz = false
							end
							self.db.profile.raidFrames.hideBliz = value
							self:Refresh()
						end,
						desc = L["Hides other debuffs when BigDebuffs are displayed"],
						order = 2,
					},
					redirectBliz = {
						type = "toggle",
						width = "normal",
						name = L["Redirect Other Debuffs"],
						set = function(info, value)
							if value then
								self.db.profile.raidFrames.hideBliz = false
							end
							self.db.profile.raidFrames.redirectBliz = value
							self:Refresh()
						end,
						desc = L["Redirects other debuffs to the BigDebuffs anchor"],
						order = 3,
					},
					cooldownCount = {
						type = "toggle",
						width = "normal",
						name = L["Cooldown Count"],
						desc = L["Allow Blizzard and other addons to display countdown text on the icons"],
						order = 5,
					},
					increaseBuffs = {
						type = "toggle",
						width = "double",
						name = L["Increase Maximum Buffs"],
						desc = L["Sets the maximum buffs to 6"],
						order = 4,
					},
					maxDebuffs = {
						type = "range",
						name = L["Max Debuffs"],
						desc = L["Set the maximum number of debuffs displayed"],
						min = 1,
						max = 20,
						step = 1,
						order = 10,
					},
					anchor = {
						name = L["Anchor"],
						desc = L["Anchor to attach the BigDebuffs frames"],
						type = "select",
						values = {
							["INNER"] = L["INNER"],
							["LEFT"] = L["LEFT"],
							["RIGHT"] = L["RIGHT"],
							["TOP"] = L["TOP"],
							["BOTTOM"] = L["BOTTOM"],
						},
						order = 11,
					},
					scale = {
						name = L["Size"],
						type = "group",
						inline = true,
						order = 20,
						get = function(info) local name = info[#info] return self.db.profile.raidFrames[name]/100 end,
						set = function(info, value) local name = info[#info] self.db.profile.raidFrames[name] = value*100 self:Refresh() end,
						args = {
							dispellable = {
								type = "range",
								isPercent = true,
								name = L["Dispellable CC"],
								desc = L["Set the size of dispellable crowd control debuffs"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 1,
								get = function(info) local name = info[#info] return self.db.profile.raidFrames.dispellable.cc/100 end,
								set = function(info, value) local name = info[#info] self.db.profile.raidFrames.dispellable.cc = value*100 self:Refresh() end,
							},
							cc = {
								type = "range",
								isPercent = true,
								name = L["Other CC"],
								desc = L["Set the size of crowd control debuffs"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 2,
							},
							warning = {
								type = "range",
								isPercent = true,
								name = L["Warning Debuffs"],
								desc = L["Set the size of warning debuffs"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 6,
							},
							dispellableRoots = {
								type = "range",
								isPercent = true,
								name = L["Dispellable Roots"],
								desc = L["Set the size of dispellable roots"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 4,
								get = function(info) local name = info[#info] return self.db.profile.raidFrames.dispellable.roots/100 end,
								set = function(info, value) local name = info[#info] self.db.profile.raidFrames.dispellable.roots= value*100 self:Refresh() end,
							},
							roots = {
								type = "range",
								isPercent = true,
								name = L["Other Roots"],
								desc = L["Set the size of roots"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 5,
							},
							default = {
								type = "range",
								isPercent = true,
								name = L["Other Debuffs"],
								desc = L["Set the size of other debuffs"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 7,
							},
							pve = {
								type = "range",
								isPercent = true,
								name = L["Dispellable PvE"],
								desc = L["Set the size of dispellable PvE debuffs"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 3,
							},
							interrupts = {
								type = "range",
								isPercent = true,
								name = L["interrupts"],
								desc = L["Set the size of interrupts"],
								min = 0,
								max = 1,
								step = 0.01,
								order = 8,
							},
						},
					},
					warning = {
						name = L["Warning Debuffs"],
						order = 30,
						type = "group",
						inline = true,
						args = WarningDebuffs,
					}	
					
				}
			},
			unitFrames = {
				name = L["Unit Frames"],
				type = "group",
				order = 20,
				disabled = false,
				childGroups = "tree",
				get = function(info) local name = info[#info] return self.db.profile.unitFrames[name] end,
				set = function(info, value) local name = info[#info] self.db.profile.unitFrames[name] = value self:Refresh() end,
				args = {
					enabled = {
						type = "toggle",
						disabled = false,
						width = "full",
						name = L["Enabled"],
						desc = L["Enable BigDebuffs on unit frames"],
						order = 1,
					},
					cooldownCount = {
						type = "toggle",
						width = "full",
						name = L["Cooldown Count"],
						desc = L["Allow Blizzard and other addons to display countdown text on the icons"],
						order = 2,
					},
					tooltips = {
						type = "toggle",
						width = "full",
						name = L["Show Tooltips"],
						desc = L["Show spell information when mousing over the icon"],
						order = 3,
					},
					player = CreateUnitFrameGroup(self, "player", L["Player Frame"], L["Enable BigDebuffs on the player frame"], 1),
					target = CreateUnitFrameGroup(self, "target", L["Target Frame"], L["Enable BigDebuffs on the target frame"], 2),
					focus = CreateUnitFrameGroup(self, "focus", L["Focus Frame"], L["Enable BigDebuffs on the focus frame"], 3),
					pet = CreateUnitFrameGroup(self, "pet", L["Pet Frame"], L["Enable BigDebuffs on the pet frame"], 4),
					party = CreateUnitFrameGroup(self, "party", L["Party Frames"], L["Enable BigDebuffs on the party frames"], 5),
					arena = CreateUnitFrameGroup(self, "arena", L["Arena Frames"], L["Enable BigDebuffs on the arena frames"], 6),
					spells = {
						order = 20,
						name = L["Spells"],
						type = "group",
						inline = true,
						args = {
							cc = {
								type = "toggle",
								width = "normal",
								name = L["cc"],
								desc = L["Show Crowd Control on the unit frames"],
								order = 1,
							},
							immunities = {
								type = "toggle",
								width = "normal",
								name = L["immunities"],
								desc = L["Show Immunities on the unit frames"],
								order = 2,
							},
							interrupts = {
								type = "toggle",
								width = "normal",
								name = L["interrupts"],
								desc = L["Show Interrupts on the unit frames"],
								order = 3,
							},
							immunities_spells = {
								type = "toggle",
								width = "normal",
								name = L["immunities_spells"],
								desc = L["Show Spell Immunities on the unit frames"],
								order = 4,
							},
							buffs_defensive = {
								type = "toggle",
								width = "normal",
								name = L["buffs_defensive"],
								desc = L["Show Defensive Buffs on the unit frames"],
								order = 5,
							},
							buffs_offensive = {
								type = "toggle",
								width = "normal",
								name = L["buffs_offensive"],
								desc = L["Show Offensive Buffs on the unit frames"],
								order = 6,
							},
							buffs_other = {
								type = "toggle",
								width = "normal",
								name = L["buffs_other"],
								desc = L["Show Other Buffs on the unit frames"],
								order = 7,
							},
							roots = {
								type = "toggle",
								width = "normal",
								name = L["roots"],
								desc = L["Show Roots on the unit frames"],
								order = 8,
							},
						},
					},
				}
			},
			spells = {
				name = L["Spells"],
				type = "group",
				childGroups = "tab",
				order = 40,
				args = Spells,
			},
		}
	}

	self.options.args.priority = {
		name = L["Priority"],
		type = "group",
		get = function(info) local name = info[#info] return self.db.profile.priority[name] end,
		set = function(info, value) local name = info[#info] self.db.profile.priority[name] = value self:RefreshPriorities() end,
		order = 30,
		args = {
			immunities = {
				type = "range",
				width = "double",
				name = L["immunities"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 10,
			},
			immunities_spells = {
				type = "range",
				width = "double",
				name = L["immunities_spells"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 11,
			},
			cc = {
				type = "range",
				width = "double",
				name = L["cc"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 12,
			},
			interrupts = {
				type = "range",
				width = "double",
				name = L["interrupts"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 13,
			},
			buffs_defensive = {
				type = "range",
				width = "double",
				name = L["buffs_defensive"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 14,
			},
			buffs_offensive = {
				type = "range",
				width = "double",
				name = L["buffs_offensive"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 15,
			},
			buffs_other = {
				type = "range",
				width = "double",
				name = L["buffs_other"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 16,
			},
			roots = {
				type = "range",
				width = "double",
				name = L["roots"],
				desc = L["Higher priority spells will take precedence regardless of duration"],
				min = 1,
				max = 100,
				step = 1,
				order = 17,
			},
		},
	}

	local raidArgs=self.options.args.raidFrames.args
	raidArgs.timerText=FontOptions()
	raidArgs.iconHighlight={type="toggle", name=L["Icon highlight"], desc=L["Highlight BigDebuffs icons on raid and party frames"], order=7, width="full"}
	raidArgs.showAllClassBuffs=Toggle("Show additional class buffs", 6)
    raidArgs.showAllClassBuffs.desc=L["Tracked helpful auras use the three extra raid buff slots; highest priority first."]
	raidArgs.scale.args.debuffs_offensive={type="range", isPercent=true, name=L["debuffs_offensive"], min=0,max=1,step=0.01,order=9}
	raidArgs.inRaid={type="group", name=L["Large raids"], inline=true, order=13,
		get=function(info) return self.db.profile.raidFrames.inRaid[info[#info]] end,
		set=function(info,v) self.db.profile.raidFrames.inRaid[info[#info]]=v self:Refresh() end,
		args={hide=Toggle("Hide in large raids",1),size=Range("Group size threshold",2,40,2)}}
	local unitArgs=self.options.args.unitFrames.args
	unitArgs.timerText=FontOptions()
	local categories={cc=1,immunities=2,interrupts=3,immunities_spells=4,buffs_defensive=5,buffs_offensive=6,buffs_other=7,roots=8,debuffs_offensive=9,buffs_speed_boost=10}
	local plateSpells={}
	for category, order in pairs(categories) do plateSpells[category]=Toggle(category,order) end
	for _, category in ipairs({"debuffs_offensive","buffs_speed_boost"}) do
		unitArgs.spells.args[category]=Toggle(category,categories[category])
		self.options.args.priority.args[category]=Range(category,1,100,20+categories[category])
	end
	self.options.args.nameplates={name=L["Nameplates"], type="group", order=25,
		get=function(info) return self.db.profile.nameplates[info[#info]] end,
		set=function(info,v) self.db.profile.nameplates[info[#info]]=v self:Refresh() end,
		args={enabled=Toggle("Enabled",1),enemy=Toggle("Enemy nameplates",2),friendly=Toggle("Friendly nameplates",3),npc=Toggle("NPC nameplates",4),cooldownCount=Toggle("Cooldown Count",5),tooltips=Toggle("Show Tooltips",6),
			dualLayout={type="toggle",name=L["Dual nameplate layout"],desc=L["Show debuffs and interrupts on the right and buffs on the left"],order=7,width="full",disabled=function() return not self.db.profile.nameplates.enabled end},
			iconHighlight={type="toggle",name=L["Icon highlight"],desc=L["Highlight nameplate icons in either layout"],order=8,width="full",disabled=function() return not self.db.profile.nameplates.enabled end},
			timerText=FontOptions(),enemyAnchor=PlateLayout(self,"enemyAnchor","Enemy layout",13),friendlyAnchor=PlateLayout(self,"friendlyAnchor","Friendly layout",14),
			spells={type="group",name=L["Spells"],inline=true,order=20,args=plateSpells}}}

	-- Keep every frame's controls on its own page. Shared settings no longer
	-- occupy the area above a tab strip (which overflowed the Legion dialog).
	local general = {type="group", name=L["General settings"], order=0, args={}}
	for _, key in ipairs({"enabled", "cooldownCount", "tooltips", "timerText", "spells"}) do
		general.args[key], unitArgs[key] = unitArgs[key], nil
	end
	general.args.enabled.disabled = false
	general.args.spells.args.cc.width = "full"
	for _, option in pairs(general.args.spells.args) do option.width = "full" end
	unitArgs.general = general
	self.options.args.unitFrames.childGroups = "tree"
	-- Avoid multi-row tab headers for individual spell categories too.
	self.options.args.spells.childGroups = "tree"

	self.options.plugins.profiles = { profiles = UwowCompatLibStub("AceDBOptions-3.0"):GetOptionsTable(self.db) }
	
	-- Profiles work even if the optional dual-specialization library is absent.
	local LibDualSpec = UwowCompatLibStub("LibDualSpec-1.0", true)
	if LibDualSpec then
		LibDualSpec:EnhanceOptions(self.options.plugins.profiles.profiles, self.db)
	end

	return self.options
end

function BigDebuffs:SetupOptions()
	-- Dual-spec profiles must work before opening the UI.
	local dual = UwowCompatLibStub("LibDualSpec-1.0", true)
	if dual then dual:EnhanceDatabase(self.db, "BigDebuffsDBPlus2027") end
	UwowCompatLibStub("AceConfig-3.0"):RegisterOptionsTable("BigDebuffs", function() return self:BuildOptions() end)
	UwowCompatLibStub("AceConfigDialog-3.0"):AddToBlizOptions("BigDebuffs", "BigDebuffs")
end
