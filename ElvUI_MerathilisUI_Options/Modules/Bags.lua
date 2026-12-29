local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Core.lua
module:AddOptions(function()
	local EM = MER:GetModule("MER_EquipManager") ---@class EquipmentManager
	local BC = MER:GetModule("MER_BagCategories") ---@class BagCategories
	local B = E:GetModule("Bags")

	local options = module.options.modules.args

	-- Repaints the categorized bag and bank windows, both skip it while closed
	-- Own disabled replaces the group's, so the requirement is repeated there
	local function BagsDisabled()
		return not MER:HasRequirements(I.Requirements.Bags)
	end

	local function RefreshCategoryFrames()
		BC:RefreshCategoryFrame()
		BC:RefreshBankCategoryFrame()
	end

	-- Fixed screen corner one window holds with Anchor to Nearest Corner
	local CORNER_VALUES = {
		NEAREST = L["Nearest"],
		TOPLEFT = L["Top Left"],
		TOPRIGHT = L["Top Right"],
		BOTTOMLEFT = L["Bottom Left"],
		BOTTOMRIGHT = L["Bottom Right"],
	}
	local CORNER_SORTING = { "NEAREST", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

	-- Never Junk list (db.junkExcluded). Item names the client hasn't loaded
	-- yet show as their ID and fill in once the item data arrives.
	local selectedNeverJunk
	local requestedItems = {}

	local function NeverJunkLabel(itemID)
		local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
		if not name then
			if not requestedItems[itemID] then
				requestedItems[itemID] = true
				Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
					E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
				end)
			end
			return format("%s %d", L["Item"], itemID)
		end

		local color = ITEM_QUALITY_COLORS[quality]
		local text = color and color.hex .. name .. "|r" or name
		return format("|T%s:0|t %s |cff808080(%d)|r", icon or 134400, text, itemID)
	end

	local function NeverJunkValues()
		local values = {}
		for itemID in pairs(E.db.mui.bags.categorizedBags.junkExcluded or {}) do
			values[itemID] = NeverJunkLabel(itemID)
		end
		return values
	end

	local function NeverJunkSorting()
		local sorting = {}
		for itemID in pairs(E.db.mui.bags.categorizedBags.junkExcluded or {}) do
			tinsert(sorting, itemID)
		end
		table.sort(sorting)
		return sorting
	end

	local function CornerOption(order, name)
		return {
			order = order,
			type = "select",
			name = name,
			desc = L["The screen corner this window grows and shrinks toward, wherever it stands. Nearest picks the corner closest to the window."],
			values = CORNER_VALUES,
			sorting = CORNER_SORTING,
			disabled = function()
				return BagsDisabled() or not E.db.mui.bags.categorizedBags.anchorToCorner
			end,
			set = function(info, value)
				E.db.mui.bags.categorizedBags[info[#info]] = value
				if BC.UpdateCornerAnchors then
					BC:UpdateCornerAnchors()
				end
			end,
		}
	end

	options.bags = {
		type = "group",
		name = module:AddCategorieIcon(L["Bags"], "bags"),
		-- One tab each, so Categorized Bags gets the full height instead of the
		-- space left below the Equipment Manager
		childGroups = "tab",
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Bags"],
			},
			requirements = module.RequirementsNotice(I.Requirements.Bags, 0.5),
			equipmentManager = {
				order = 1,
				type = "group",
				name = L["Equipment Manager"],
				disabled = BagsDisabled,
				get = function(info)
					return E.db.mui.bags.equipmentManager[info[#info]]
				end,
				-- The categorized bags draw the same icon from these settings
				set = function(info, value)
					E.db.mui.bags.equipmentManager[info[#info]] = value
					EM:UpdateItemDisplay()
					RefreshCategoryFrames()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Enables an indicator on equipment icons located in your bags to show if they are part of an equipment set."],
						set = function(info, value)
							E.db.mui.bags.equipmentManager[info[#info]] = value
							B:UpdateLayouts()
							B:UpdateAllBagSlots(true)
							RefreshCategoryFrames()
						end,
					}),
					preview = module.PreviewOption(1.5, "MERBagsPreview", "equipmentManager"),
					-- Get/set come from the parent group, the keys stay flat in the db
					position = {
						order = 2,
						type = "group",
						name = L["Position"],
						guiInline = true,
						args = {
							size = {
								order = 1,
								type = "range",
								name = L["Size"],
								min = 8,
								max = 64,
								step = 1,
							},
							point = {
								order = 2,
								type = "select",
								name = L["Anchor Point"],
								values = I.Values.positionValues,
							},
							xOffset = {
								order = 3,
								type = "range",
								name = L["X-Offset"],
								min = -64,
								max = 64,
								step = 1,
							},
							yOffset = {
								order = 4,
								type = "range",
								name = L["Y-Offset"],
								min = -64,
								max = 64,
								step = 1,
							},
						},
					},
					style = {
						order = 3,
						type = "group",
						name = L["Icon"],
						guiInline = true,
						args = {
							icon = {
								order = 1,
								type = "select",
								name = L["Icon"],
								values = function()
									return EM.equipmentmanager.icons
								end,
							},
							color = {
								order = 2,
								type = "color",
								name = COLOR,
								hasAlpha = true,
								get = function(info)
									local t = E.db.mui.bags.equipmentManager[info[#info]]
									local d = P.bags.equipmentManager[info[#info]]
									return t.r, t.g, t.b, t.a, d.r, d.g, d.b, d.a
								end,
								set = function(info, r, g, b, a)
									local t = E.db.mui.bags.equipmentManager[info[#info]]
									t.r, t.g, t.b, t.a = r, g, b, a
									EM:UpdateItemDisplay()
									RefreshCategoryFrames()
								end,
							},
							customTexture = {
								order = 3,
								type = "input",
								name = L["Custom Texture"],
								desc = L["You can use a file id or path.\nFile id as an example.\niconFileID: 3547163\n\nAlready an option but showing as a path example.\nPath: Interface\\AddOns\\ElvUI_SLE\\media\\textures\\lock"],
								width = "double",
								hidden = function()
									return E.db.mui.bags.equipmentManager.icon ~= "CUSTOM"
								end,
							},
						},
					},
				},
			},
			categorizedBags = {
				order = 2,
				type = "group",
				name = L["Categorized Bags"],
				childGroups = "tab",
				disabled = BagsDisabled,
				get = function(info)
					return E.db.mui.bags.categorizedBags[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.bags.categorizedBags[info[#info]] = value

					if BC.frame then
						BC.frame:Size(E.db.mui.bags.categorizedBags.width, E.db.mui.bags.categorizedBags.height)
						BC:RefreshCategoryFrame()
					end

					-- Most of these settings (empty categories, pinned/recent,
					-- merging, nesting) drive both windows, so an open Bank has
					-- to be repainted as well. Resizing first also restores the
					-- configured height after Auto Height is switched back off.
					if BC.bankFrame and BC.RefreshBankCategoryFrame then
						BC.bankFrame:Size(
							E.db.mui.bags.categorizedBags.bankWidth,
							E.db.mui.bags.categorizedBags.bankHeight
						)
						BC:RefreshBankCategoryFrame()
					end
				end,
				args = {
					general = {
						order = 1,
						type = "group",
						name = L["General"],
						args = {
							enable = module.ToggleCard({
								order = 1,
								name = L["Enable"],
								desc = L["Replaces ElvUI's bag frame with a category-sidebar view (Pinned/Recent items, custom categories). Requires a UI reload to take effect."],
								image = I.Media.Icons.Categories.bags,
								set = function(info, value)
									E.db.mui.bags.categorizedBags[info[#info]] = value
									E:StaticPopup_Show("CONFIG_RL")
								end,
							}),
							preview = module.PreviewOption(1.5, "MERBagsPreview", "categorized"),
							hideEmptyCategories = {
								order = 2,
								type = "toggle",
								name = L["Hide Empty Categories"],
							},
							showPinned = {
								order = 3,
								type = "toggle",
								name = L["Show Pinned Items"],
							},
							showRecent = {
								order = 4,
								type = "toggle",
								name = L["Show Recent Items"],
							},
							alternatingRowBackground = {
								order = 5,
								type = "toggle",
								name = L["Alternating Row Background"],
								desc = L["Shades every second sidebar category row, same as the Armory panel's alternating stat rows."],
							},
							autoSize = {
								order = 6,
								type = "toggle",
								name = L["Auto Height"],
								desc = L["Shrinks the bag and bank windows to fit their contents. The configured height becomes the maximum instead of a fixed size."],
							},
							autoSizeItemsOnly = {
								order = 6.1,
								type = "toggle",
								name = F.NewFeatureText(L["Fit Items Only"]),
								desc = L["The category list no longer sets a minimum height for the bag and bank windows. They are only as tall as your items need and a longer list scrolls."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.autoSize
								end,
							},
							anchorToCorner = {
								order = 6.5,
								type = "toggle",
								name = L["Anchor to Nearest Corner"],
								desc = L["The bag and bank windows each hold the screen corner nearest to them, so they grow and shrink toward it when their size changes instead of running off the screen. The corner is picked again when you move a window."],
								set = function(info, value)
									E.db.mui.bags.categorizedBags[info[#info]] = value
									if BC.UpdateCornerAnchors then
										BC:UpdateCornerAnchors()
									end
								end,
							},
							bagsCorner = CornerOption(6.6, L["Bags Corner"]),
							bankCorner = CornerOption(6.7, L["Bank Corner"]),
							nestByExpansion = {
								order = 7,
								type = "toggle",
								name = L["Group by Expansion"],
								desc = L["Splits categories like Consumables or Trade Goods into sub-headers per expansion, newest first."],
							},
							nestByEquipmentSet = {
								order = 8,
								type = "toggle",
								name = L["Group by Equipment Set"],
								desc = L["Splits the gear categories into sub-headers per Blizzard equipment set."],
							},
							equipmentSetSections = {
								order = 8.5,
								type = "toggle",
								name = L["Sets as Own Sections"],
								desc = L["Shows each equipment set as its own section, right after the category or group that holds the set gear, instead of sub-headers inside it."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.nestByEquipmentSet
								end,
							},
							mergeDuplicates = {
								order = 9,
								type = "toggle",
								name = L["Merge Duplicate Stacks"],
								desc = L["Shows identical items from several bag slots as one slot with the combined count. Gear is never merged, and merging pauses while a vendor, mailbox, trade, auction house or bank window is open, since those only ever take one stack at a time."],
							},
							keepLayout = {
								order = 9.5,
								type = "toggle",
								name = L["Keep Layout While Taking Items Out"],
								desc = L["The bags and the bank keep every slot in place while you sell, use, delete or deposit items: an emptied slot stays as a gap and nothing moves under the cursor. The windows sort themselves again when an item comes in, when you sort or search, or when you reopen them. Not used by the List display."],
							},
							clearRecentOnClose = {
								order = 10,
								type = "toggle",
								name = L["Clear Recent on Close"],
								desc = L["Empties the Recent Items list whenever you close the bags, instead of keeping it until you clear it yourself."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.showRecent
								end,
							},
							recentLimit = {
								order = 11,
								type = "range",
								name = L["Recent Items Limit"],
								desc = L["How many items the Recent Items list keeps at most; the oldest drops out first."],
								min = 5,
								max = 50,
								step = 1,
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.showRecent
								end,
							},
							recentNewOnly = {
								order = 11.05,
								type = "toggle",
								name = L["New Items Only"],
								desc = L["Only items you were not carrying before appear in Recent Items, so looting more of a stack you already have no longer adds it. Gear and items from the mailbox or a trade always appear."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.showRecent
								end,
							},
							openWithCharacter = {
								order = 11.1,
								type = "toggle",
								name = L["Toggle with Character Window"],
								desc = L["Opens the bags together with the character window and closes them again when it closes."],
								set = function(info, value)
									E.db.mui.bags.categorizedBags[info[#info]] = value
									BC:UpdateCharacterFrameHook()
								end,
							},
							quickActions = {
								order = 11.2,
								type = "toggle",
								name = L["Quick Actions"],
								desc = L["Adds a title bar button that highlights the items Disenchant or Pick Lock can work on. Clicking a highlighted item casts the spell on it."],
								set = function(info, value)
									E.db.mui.bags.categorizedBags[info[#info]] = value
									if not value then
										BC:SetQuickActionsMode(false)
									end
									if BC.frame and BC.frame:IsShown() then
										BC:RefreshCategoryFrame()
									end
								end,
							},
							trackedCurrencies = {
								order = 12,
								type = "multiselect",
								dialogControl = "MERDropdown",
								name = L["Footer Currencies"],
								desc = L["The currencies shown in the footer, per character and without Blizzard's limit of three. Ticking a currency in the Currency tab still adds it here. Drag one currency onto another in the footer to reorder them."],
								width = 1.5,
								values = function()
									local values, order = BC:GetCurrencyOptionList()
									return setmetatable(values, { order = order, itemType = "MERDropdownItemIcon" })
								end,
								get = function(_, key)
									return BC:IsCurrencyTracked(key)
								end,
								set = function(_, key, value)
									BC:SetCurrencyTracked(key, value)
								end,
							},
							resetCurrencies = module.ResetButton({
								order = 12.1,
								type = "execute",
								name = L["Reset Currencies"],
								desc = L["Replaces this character's footer currencies with the ones shown on the backpack in the Currency tab, in Blizzard's order."],
								func = function()
									BC:ResetTrackedCurrencies()
								end,
							}),
							-- Delete on a default category in the sidebar turns
							-- it off, this is where it comes back
							shownCategories = {
								order = 12.9,
								type = "multiselect",
								dialogControl = "MERDropdown",
								name = L["Categories"],
								desc = L["The built-in categories the bags sort items into. Items of a category that is off go to the next matching one, or Miscellaneous. Delete in a category's right-click menu turns it off as well."],
								width = 1.5,
								values = function()
									local values, order = {}, {}
									for _, cat in ipairs(BC:GetToggleableCategories()) do
										local markup = cat.isAtlas and CreateAtlasMarkup(cat.icon, 14, 14)
											or ("|T" .. cat.icon .. ":14:14:0:0:64:64:5:59:5:59|t")
										values[cat.key] = markup .. " " .. cat.name
										tinsert(order, cat.key)
									end
									return setmetatable(values, { order = order })
								end,
								get = function(_, key)
									return not BC:IsCategoryOff(key)
								end,
								set = function(_, key, value)
									BC:SetCategoryOff(key, not value)
									RefreshCategoryFrames()
								end,
							},
							resetCategoryGroups = module.ResetButton({
								order = 13,
								type = "execute",
								name = L["Reset Category Groups"],
								desc = L['Restores any category group (e.g. "Equipment") you disbanded or removed a category from, removes the groups you created yourself and clears any group renames.'],
								func = function()
									local db = BC.db
									db.ungroupedCategories = nil
									db.disbandedGroups = nil
									db.groupNameOverrides = nil
									db.customGroups = nil
									db.groupExtraMembers = nil

									BC:InvalidateCategoryCache()
									RefreshCategoryFrames()
								end,
							}),
							spinnerGroup = {
								order = 14,
								type = "group",
								inline = true,
								name = L["Sort Spinner"],
								desc = L["Same spinner ElvUI's own bag frame shows while sorting."],
								get = function(info)
									return E.db.mui.bags.categorizedBags.spinner[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.spinner[info[#info]] = value
								end,
								args = {
									enable = {
										order = 1,
										type = "toggle",
										name = L["Enable"],
									},
									size = {
										order = 2,
										type = "range",
										name = L["Size"],
										min = 20,
										max = 80,
										step = 1,
									},
									color = {
										order = 3,
										type = "color",
										name = COLOR,
										get = function(info)
											local t = E.db.mui.bags.categorizedBags.spinner[info[#info]]
											local d = P.bags.categorizedBags.spinner[info[#info]]
											return t.r, t.g, t.b, t.a, d.r, d.g, d.b
										end,
										set = function(info, r, g, b)
											local t = E.db.mui.bags.categorizedBags.spinner[info[#info]]
											t.r, t.g, t.b = r, g, b
										end,
									},
								},
							},
						},
					},
					sizes = {
						order = 2,
						type = "group",
						name = L["Sizes"],
						args = {
							preview = module.PreviewOption(0.5, "MERBagsPreview", "categorized"),
							bagWindow = {
								order = 1,
								type = "group",
								inline = true,
								name = L["Bag Window"],
								args = {
									itemSize = {
										order = 1,
										type = "range",
										name = L["Item Size"],
										min = 24,
										max = 48,
										step = 1,
									},
									itemSpacingH = {
										order = 2,
										type = "range",
										name = L["Item Spacing (Horizontal)"],
										min = 0,
										max = 10,
										step = 1,
									},
									itemSpacingV = {
										order = 3,
										type = "range",
										name = L["Item Spacing (Vertical)"],
										min = 0,
										max = 10,
										step = 1,
									},
									sidebarWidth = {
										order = 4,
										type = "range",
										name = L["Sidebar Width"],
										min = 100,
										max = 220,
										step = 1,
									},
									sidebarRowHeight = {
										order = 5,
										type = "range",
										name = L["Sidebar Row Height"],
										min = 18,
										max = 36,
										step = 1,
									},
									headerHeight = {
										order = 6,
										type = "range",
										name = L["Category Header Height"],
										min = 16,
										max = 32,
										step = 1,
									},
									sectionSpacing = {
										order = 7,
										type = "range",
										name = L["Spacing Between Categories"],
										min = 0,
										max = 32,
										step = 1,
									},
									width = {
										order = 8,
										type = "range",
										name = L["Width"],
										min = 380,
										max = 900,
										step = 1,
									},
									height = {
										order = 9,
										type = "range",
										name = L["Height"],
										min = 300,
										max = 800,
										step = 1,
									},
								},
							},
							bankWindow = {
								order = 2,
								type = "group",
								inline = true,
								name = L["Bank Window"],
								get = function(info)
									return E.db.mui.bags.categorizedBags[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags[info[#info]] = value

									if BC.bankFrame then
										BC.bankFrame:Size(
											E.db.mui.bags.categorizedBags.bankWidth,
											E.db.mui.bags.categorizedBags.bankHeight
										)
										BC:RefreshBankCategoryFrame()
									end
								end,
								args = {
									bankSidebarWidth = {
										order = 1,
										type = "range",
										name = L["Sidebar Width"],
										min = 100,
										max = 220,
										step = 1,
									},
									bankWidth = {
										order = 2,
										type = "range",
										name = L["Width"],
										min = 380,
										max = 900,
										step = 1,
									},
									bankHeight = {
										order = 3,
										type = "range",
										name = L["Height"],
										min = 300,
										max = 800,
										step = 1,
									},
								},
							},
						},
					},
					fonts = {
						order = 3,
						type = "group",
						name = L["Fonts"],
						args = {
							preview = module.PreviewOption(0.5, "MERBagsPreview", "categorized"),
							itemCountFont = {
								order = 1,
								type = "group",
								inline = true,
								name = L["Item Count"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.itemCountFont[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.itemCountFont[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									name = {
										order = 1,
										type = "select",
										dialogControl = "LSM30_Font",
										name = L["Font"],
										values = E.LSM:HashTable("font"),
									},
									style = {
										order = 2,
										type = "select",
										name = L["Outline"],
										values = MER.Values.FontFlags,
										sortByValue = true,
									},
									size = {
										order = 3,
										type = "range",
										name = L["Size"],
										min = 6,
										max = 24,
										step = 1,
									},
									position = {
										order = 4,
										type = "select",
										name = L["Position"],
										values = I.Values.positionValues,
									},
								},
							},
							itemLevel = {
								order = 2,
								type = "group",
								inline = true,
								name = L["Item Level"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.itemLevel[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.itemLevel[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									enable = {
										order = 1,
										type = "toggle",
										name = L["Enable"],
										width = "full",
									},
									font = {
										order = 2,
										type = "group",
										inline = true,
										name = L["Font"],
										disabled = function()
											return BagsDisabled() or not E.db.mui.bags.categorizedBags.itemLevel.enable
										end,
										get = function(info)
											return E.db.mui.bags.categorizedBags.itemLevel.font[info[#info]]
										end,
										set = function(info, value)
											E.db.mui.bags.categorizedBags.itemLevel.font[info[#info]] = value
											RefreshCategoryFrames()
										end,
										args = {
											name = {
												order = 1,
												type = "select",
												dialogControl = "LSM30_Font",
												name = L["Font"],
												values = E.LSM:HashTable("font"),
											},
											style = {
												order = 2,
												type = "select",
												name = L["Outline"],
												values = MER.Values.FontFlags,
												sortByValue = true,
											},
											size = {
												order = 3,
												type = "range",
												name = L["Size"],
												min = 6,
												max = 24,
												step = 1,
											},
											position = {
												order = 4,
												type = "select",
												name = L["Position"],
												values = I.Values.positionValues,
											},
										},
									},
								},
							},
							itemInfo = {
								order = 3,
								type = "group",
								inline = true,
								name = L["Item Info"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.itemInfo[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.itemInfo[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									enable = module.ToggleCard({
										order = 1,
										name = L["Enable"],
										desc = L["Shows a bind-type indicator (BoE, BoU, ...) on items that aren't bound yet."],
									}),
									font = {
										order = 2,
										type = "group",
										inline = true,
										name = L["Font"],
										disabled = function()
											return BagsDisabled() or not E.db.mui.bags.categorizedBags.itemInfo.enable
										end,
										get = function(info)
											return E.db.mui.bags.categorizedBags.itemInfo.font[info[#info]]
										end,
										set = function(info, value)
											E.db.mui.bags.categorizedBags.itemInfo.font[info[#info]] = value
											RefreshCategoryFrames()
										end,
										args = {
											name = {
												order = 1,
												type = "select",
												dialogControl = "LSM30_Font",
												name = L["Font"],
												values = E.LSM:HashTable("font"),
											},
											style = {
												order = 2,
												type = "select",
												name = L["Outline"],
												values = MER.Values.FontFlags,
												sortByValue = true,
											},
											size = {
												order = 3,
												type = "range",
												name = L["Size"],
												min = 6,
												max = 24,
												step = 1,
											},
											position = {
												order = 4,
												type = "select",
												name = L["Position"],
												values = I.Values.positionValues,
											},
										},
									},
								},
							},
							setName = {
								order = 3.5,
								type = "group",
								inline = true,
								name = L["Equipment Set Name"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.setName[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.setName[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									enable = module.ToggleCard({
										order = 1,
										name = L["Enable"],
										desc = L["Shows the name of the equipment set a piece of gear belongs to on its slot, in the bags and the bank."],
									}),
									font = {
										order = 2,
										type = "group",
										inline = true,
										name = L["Font"],
										disabled = function()
											return BagsDisabled() or not E.db.mui.bags.categorizedBags.setName.enable
										end,
										get = function(info)
											return E.db.mui.bags.categorizedBags.setName.font[info[#info]]
										end,
										set = function(info, value)
											E.db.mui.bags.categorizedBags.setName.font[info[#info]] = value
											RefreshCategoryFrames()
										end,
										args = {
											name = {
												order = 1,
												type = "select",
												dialogControl = "LSM30_Font",
												name = L["Font"],
												values = E.LSM:HashTable("font"),
											},
											style = {
												order = 2,
												type = "select",
												name = L["Outline"],
												values = MER.Values.FontFlags,
												sortByValue = true,
											},
											size = {
												order = 3,
												type = "range",
												name = L["Size"],
												min = 6,
												max = 24,
												step = 1,
											},
											position = {
												order = 4,
												type = "select",
												name = L["Position"],
												values = I.Values.positionValues,
											},
										},
									},
								},
							},
							headerFont = {
								order = 4,
								type = "group",
								inline = true,
								name = L["Category Headers"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.headerFont[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.headerFont[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									name = {
										order = 1,
										type = "select",
										dialogControl = "LSM30_Font",
										name = L["Font"],
										values = E.LSM:HashTable("font"),
									},
									style = {
										order = 2,
										type = "select",
										name = L["Outline"],
										values = MER.Values.FontFlags,
										sortByValue = true,
									},
									size = {
										order = 3,
										type = "range",
										name = L["Size"],
										min = 8,
										max = 24,
										step = 1,
									},
								},
							},
							subHeaderFont = {
								order = 5,
								type = "group",
								inline = true,
								name = L["Sub-Headers"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.subHeaderFont[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.subHeaderFont[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									name = {
										order = 1,
										type = "select",
										dialogControl = "LSM30_Font",
										name = L["Font"],
										values = E.LSM:HashTable("font"),
									},
									style = {
										order = 2,
										type = "select",
										name = L["Outline"],
										values = MER.Values.FontFlags,
										sortByValue = true,
									},
									size = {
										order = 3,
										type = "range",
										name = L["Size"],
										min = 8,
										max = 24,
										step = 1,
									},
								},
							},
						},
					},
					effects = {
						order = 4,
						type = "group",
						name = L["Effects"],
						get = function(info)
							return E.db.mui.bags.categorizedBags.effects[info[#info]]
						end,
						set = function(info, value)
							E.db.mui.bags.categorizedBags.effects[info[#info]] = value
							BC:ApplyBackgroundOpacity()

							RefreshCategoryFrames()
						end,
						args = {
							preview = module.PreviewOption(0.5, "MERBagsPreview", "categorized"),
							fade = {
								order = 1,
								type = "toggle",
								name = L["Fade Windows"],
								desc = L["Fades the bag and bank windows in when opened and out when closed."],
							},
							fadeDuration = {
								order = 2,
								type = "range",
								name = L["Fade Duration"],
								min = 0.05,
								max = 0.5,
								step = 0.01,
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.effects.fade
								end,
							},
							newItemGlow = {
								order = 3,
								type = "toggle",
								name = L["New Item Glow"],
								desc = L["Pulsing glow on newly picked-up items."],
							},
							newItemBadge = {
								order = 4,
								type = "toggle",
								name = L["New Item Badge"],
								desc = L["Shows a small NEW badge on newly picked-up items, in addition to the glow."],
							},
							placeholderAlpha = {
								order = 5,
								type = "range",
								name = L["Empty Slot Opacity"],
								desc = L['Opacity of the empty drop-target slots at the end of each category (the first "+" slot always stays fully visible).'],
								min = 0,
								max = 1,
								step = 0.05,
								isPercent = true,
							},
							dropTargetHighlight = {
								order = 6,
								type = "toggle",
								name = L["Highlight Drop Targets"],
								desc = L["Lights up the empty slots at the end of each category while an item is on the cursor, so it's clear where it can be dropped to assign it."],
							},
							hoverClassColor = {
								order = 7,
								type = "toggle",
								name = L["Use Class Color"],
								desc = L["Tints the item slot hover highlight in your class color."],
							},
							hoverColor = {
								order = 8,
								type = "color",
								name = L["Hover Color"],
								disabled = function()
									return BagsDisabled() or E.db.mui.bags.categorizedBags.effects.hoverClassColor
								end,
								get = function(info)
									local t = E.db.mui.bags.categorizedBags.effects[info[#info]]
									local d = P.bags.categorizedBags.effects[info[#info]]
									return t.r, t.g, t.b, 1, d.r, d.g, d.b
								end,
								set = function(info, r, g, b)
									local t = E.db.mui.bags.categorizedBags.effects[info[#info]]
									t.r, t.g, t.b = r, g, b

									RefreshCategoryFrames()
								end,
							},
							warboundMarker = {
								order = 9,
								type = "toggle",
								name = L["Warbound Marker"],
								desc = L["Shows a small Warband icon on items that are Warbound or Warbound until equipped."],
								hidden = E.Forever, -- no warbands on WoW Forever
							},
							itemContextDim = {
								order = 10,
								type = "toggle",
								name = L["Dim Unusable Items"],
								desc = L["While a spell or window waits for an item (Disenchant, Milling, Prospecting, enchant scrolls, the scrapper...), darkens every item it can't be used on."],
							},
							panelContextDim = {
								order = 10.5,
								type = "toggle",
								name = L["Dim At Auction, Mail And Vendor"],
								desc = L["Also darkens the items the auction house, the mailbox's Send tab or a vendor won't take: items that can't be auctioned, bound items that can't be mailed and items without a sell price."],
								disabled = function()
									return not E.db.mui.bags.categorizedBags.effects.itemContextDim
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.effects[info[#info]] = value
									BC.EvaluateItemContext()

									RefreshCategoryFrames()
								end,
							},
							desaturateJunk = {
								order = 11,
								type = "toggle",
								name = L["Desaturate Junk"],
								desc = L["Greys out grey-quality items, in addition to the coin icon they already get."],
							},
							unusableTint = {
								order = 11.5,
								type = "toggle",
								name = L["Tint Unusable Items"],
								desc = L["Colors items your character can't use red: gear and consumables with a requirement you don't meet, items above your level and recipes you can't learn or already know."],
								set = function(info, value)
									E.db.mui.bags.categorizedBags.effects[info[#info]] = value
									BC:UpdateUnusableTint()
								end,
							},
							pinMarker = {
								order = 12,
								type = "toggle",
								name = L["Pinned Marker"],
								desc = L["Shows a small pin icon on pinned items, also in their normal category."],
							},
							reagentBadge = {
								order = 12.5,
								type = "select",
								name = L["Reagent Bag Icon"],
								desc = L["Shows a small icon of your choice on items in the reagent bag, so they stand out from the same items in your other bags. Their stacks then only merge with other reagent bag stacks."],
								hidden = function()
									return BC.ReagentContainer == math.huge -- no reagent bag on this client
								end,
								values = function()
									local names = {
										GOLDLEAF = L["Golden Leaf"],
										GOLDNUGGET = L["Gold Nugget"],
										GOLDHAMMER = L["Golden Hammer"],
										PROFESSION = L["Profession"],
									}
									local values = { NONE = L["None"] }
									for _, style in ipairs(BC.REAGENT_BADGE_STYLES) do
										local name = names[style]
										if not name then
											-- The game's own profession name, the key where the API is missing
											local ok, skillLine =
												pcall(C_TradeSkillUI.GetProfessionSkillLineID, Enum.Profession[style])
											local okName, display = false, nil
											if ok and skillLine then
												okName, display =
													pcall(C_TradeSkillUI.GetTradeSkillDisplayName, skillLine)
											end
											name = okName and display or style
										end
										local atlas = BC.REAGENT_BADGE_ATLAS[style]
											or ("worldquest-icon-" .. strlower(style))
										values[style] = CreateAtlasMarkup(atlas, 14, 14) .. " " .. name
									end
									return values
								end,
								sorting = function()
									local order = { "NONE" }
									for _, style in ipairs(BC.REAGENT_BADGE_STYLES) do
										tinsert(order, style)
									end
									return order
								end,
							},
							subHeaderIcons = {
								order = 13,
								type = "toggle",
								name = L["Sub-Header Icons"],
								desc = L["Shows the expansion logo or equipment set icon in front of the sub-headers."],
							},
							customBackground = {
								order = 14,
								type = "toggle",
								name = L["Custom Window Opacity"],
								desc = L["Overrides ElvUI's transparent backdrop opacity for the bag and bank windows."],
							},
							backgroundAlpha = {
								order = 15,
								type = "range",
								name = L["Window Opacity"],
								min = 0,
								max = 1,
								step = 0.05,
								isPercent = true,
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.effects.customBackground
								end,
							},
						},
					},
					displayModes = {
						order = 5,
						type = "group",
						name = L["Display"],
						args = {
							displayMode = module.Segmented({
								order = 1,
								type = "select",
								name = L["Bag Window"],
								desc = L["Grid shows item icons, List one row per item with sortable columns, Compact packs the categories side by side. Also switchable from the title bar."],
								values = {
									GRID = L["Grid"],
									LIST = L["List"],
									COMPACT = L["Compact"],
								},
							}, { "GRID", "LIST", "COMPACT" }),
							bankDisplayMode = module.Segmented({
								order = 2,
								type = "select",
								name = L["Bank Window"],
								values = {
									GRID = L["Grid"],
									LIST = L["List"],
									COMPACT = L["Compact"],
								},
							}, { "GRID", "LIST", "COMPACT" }),
							list = {
								order = 3,
								type = "group",
								inline = true,
								name = L["List"],
								get = function(info)
									return E.db.mui.bags.categorizedBags.list[info[#info]]
								end,
								set = function(info, value)
									E.db.mui.bags.categorizedBags.list[info[#info]] = value
									RefreshCategoryFrames()
								end,
								args = {
									rowHeight = {
										order = 1,
										type = "range",
										name = L["Row Height"],
										min = 16,
										max = 32,
										step = 1,
									},
									fontSize = {
										order = 2,
										type = "range",
										name = L["Font Size"],
										min = 8,
										max = 16,
										step = 1,
									},
									stripes = {
										order = 3,
										type = "toggle",
										name = L["Alternating Row Background"],
									},
									sectionValue = {
										order = 4,
										type = "toggle",
										name = L["Category Value"],
										desc = L["Shows what the items of a category sell for next to its name."],
									},
									resetColumns = module.ResetButton({
										order = 5,
										type = "execute",
										name = L["Reset Columns"],
										desc = L["Right-click a column header in the list to show, hide or move columns. Click a column to sort by it."],
										func = function()
											local db = E.db.mui.bags.categorizedBags.list
											db.columns = nil
											db.sortKey = nil
											RefreshCategoryFrames()
										end,
									}),
								},
							},
						},
					},
					junkMarker = {
						order = 6,
						type = "group",
						name = L["Junk Marker"],
						get = function(info)
							return E.db.mui.bags.categorizedBags.junkMarker[info[#info]]
						end,
						set = function(info, value)
							E.db.mui.bags.categorizedBags.junkMarker[info[#info]] = value
							BC:InvalidateCategoryCache()
							BC:UpdateJunkAutoSell()
							RefreshCategoryFrames()
						end,
						args = {
							enable = {
								order = 1,
								type = "toggle",
								name = L["Enable"],
								desc = L["Adds a Junk category for grey items and everything you mark as junk. The coin button in the title bar starts marking: click items to mark or unmark them. Sell Junk at a vendor sells all of it."],
							},
							autoSell = {
								order = 2,
								type = "toggle",
								name = L["Auto Sell"],
								desc = L["Sells all junk as soon as you open a vendor. Items that can still be refunded are never sold."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.junkMarker.enable
								end,
							},
							sellSummary = {
								order = 3,
								type = "toggle",
								name = L["Sale Summary"],
								desc = L["Prints how many items were sold and for how much."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.junkMarker.enable
								end,
							},
							sortByValue = {
								order = 4,
								type = "toggle",
								name = L["Sort by Value"],
								desc = L["Orders the Junk category by sell price, most valuable first."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.junkMarker.enable
								end,
							},
							showInRecent = {
								order = 5,
								type = "toggle",
								name = L["Show Junk in Recent Items"],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.junkMarker.enable
								end,
							},
							separateSection = {
								order = 6,
								type = "toggle",
								name = L["Junk Section in All Items / MultiBag"],
								desc = L["Pulls the junk out of All Items and the bags in MultiBag into a Junk section of its own."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.junkMarker.enable
								end,
							},
							atTop = {
								order = 7,
								type = "toggle",
								name = L["Junk at the Top"],
								desc = L["Shows the Junk section right below Pinned and Recent Items instead of at the end."],
								disabled = function()
									return BagsDisabled() or not E.db.mui.bags.categorizedBags.junkMarker.enable
								end,
							},
							coinCorner = {
								order = 8,
								type = "select",
								name = L["Coin Icon Position"],
								desc = L["Corner of the coin icon on junk items."],
								values = {
									TOPLEFT = L["Top Left"],
									TOPRIGHT = L["Top Right"],
									BOTTOMLEFT = L["Bottom Left"],
									BOTTOMRIGHT = L["Bottom Right"],
								},
							},
							resetMarks = module.ResetButton({
								order = 9,
								type = "execute",
								name = L["Reset Junk Marks"],
								desc = L["Unmarks every item you marked as junk and makes all grey items junk again."],
								confirm = true,
								func = function()
									local db = E.db.mui.bags.categorizedBags
									if db.itemAssignments then
										for itemID, key in pairs(db.itemAssignments) do
											if key == BC.JUNK_KEY then
												db.itemAssignments[itemID] = nil
											end
										end
									end
									db.junkExcluded = {}
									RefreshCategoryFrames()
								end,
							}),
							neverJunk = {
								order = 10,
								type = "group",
								inline = true,
								name = L["Never Junk"],
								args = {
									desc = {
										order = 1,
										type = "description",
										name = L["Items on this list are never junk, not even grey ones, and Sell Junk / Vendor Grays never sells them. Unmarking a grey item in mark mode puts it here too."],
									},
									add = {
										order = 2,
										type = "input",
										name = L["Add Items"],
										desc = L["Item IDs or item links, separated by spaces or commas. Shift-click an item to paste its link."],
										width = 1.5,
										get = function()
											return ""
										end,
										validate = function(_, value)
											if #BC.ParseItemIDs(value) == 0 then
												return L["No valid item IDs."]
											end
											return true
										end,
										set = function(_, value)
											for _, itemID in ipairs(BC.ParseItemIDs(value)) do
												BC:AddJunkExclusion(itemID)
											end
											BC:InvalidateCategoryCache()
											RefreshCategoryFrames()
										end,
									},
									spacer = {
										order = 3,
										type = "description",
										name = "",
									},
									list = {
										order = 4,
										type = "select",
										name = L["Never Junk Items"],
										width = 1.5,
										values = NeverJunkValues,
										sorting = NeverJunkSorting,
										get = function()
											local excluded = E.db.mui.bags.categorizedBags.junkExcluded
											return excluded and excluded[selectedNeverJunk] and selectedNeverJunk or nil
										end,
										set = function(_, value)
											selectedNeverJunk = value
										end,
									},
									remove = {
										order = 5,
										type = "execute",
										name = L["Remove"],
										disabled = function()
											local excluded = E.db.mui.bags.categorizedBags.junkExcluded
											return BagsDisabled() or not (excluded and excluded[selectedNeverJunk])
										end,
										func = function()
											BC:RemoveJunkExclusion(selectedNeverJunk)
											selectedNeverJunk = nil
											BC:InvalidateCategoryCache()
											RefreshCategoryFrames()
										end,
									},
								},
							},
						},
					},
					offlineBank = {
						order = 7,
						type = "group",
						name = L["Offline Bank"],
						-- Account-wide like the inventories it saves
						get = function(info)
							return E.global.mui.bags.offline[info[#info]]
						end,
						set = function(info, value)
							E.global.mui.bags.offline[info[#info]] = value
							BC:UpdateOffline()
							RefreshCategoryFrames()
						end,
						args = {
							enable = module.ToggleCard({
								order = 1,
								name = L["Offline Bank"],
								desc = L["Saves the bags, bank, equipment and mail of each character when you see them, plus the warband and guild bank. A button in the bag and bank title shows them anywhere and searches through all characters."],
							}),
							tooltip = module.ToggleCard({
								order = 2,
								name = L["Tooltip Item Counts"],
								desc = L["Item tooltips list how many of that item each of your characters owns, plus the warband and guild bank."],
							}),
							currencies = module.ToggleCard({
								order = 3,
								name = L["Tooltip Currency Counts"],
								desc = L["Currency tooltips list how much of that currency each of your characters has, for example in the Currency tab or the bag footer. Warband-wide currencies are left out. A character shows up after logging in with it once."],
								hidden = function()
									return E.Forever
								end,
							}),
							tooltipOptions = {
								order = 4,
								type = "group",
								inline = true,
								name = L["Tooltip Counts"],
								disabled = function()
									local offline = E.global.mui.bags.offline
									return BagsDisabled()
										or not (offline.tooltip or (offline.currencies and not E.Forever))
								end,
								args = {
									tooltipScope = {
										order = 1,
										type = "select",
										name = L["Characters"],
										values = {
											ALL = L["All Characters"],
											CONNECTED = L["Connected Realms"],
										},
									},
									tooltipOwnFaction = {
										order = 2,
										type = "toggle",
										name = L["Own Faction Only"],
									},
								},
							},
							wipe = {
								order = 5,
								type = "execute",
								name = L["Delete All Saved Data"],
								confirm = true,
								confirmText = L["Delete every saved inventory of all characters?"],
								func = function()
									BC.Offline.Wipe()
								end,
							},
						},
					},
					autoGold = {
						order = 8,
						type = "group",
						name = L["Warband Gold"],
						hidden = function()
							return E.Forever
						end,
						-- Account-wide, so a shared profile never moves anyone's gold
						get = function(info)
							return E.global.mui.bags.autoGold[info[#info]]
						end,
						set = function(info, value)
							E.global.mui.bags.autoGold[info[#info]] = value
							BC:UpdateAutoGold()
						end,
						args = {
							enable = module.ToggleCard({
								order = 1,
								name = L["Auto Deposit/Withdraw Gold"],
								desc = L["Opening the bank moves gold between the character and the warband bank until the character carries the set amount. Applies to all characters of the account."],
							}),
							amount = {
								order = 2,
								type = "input",
								name = L["Gold To Keep"],
								desc = L["The gold every character keeps on hand. While this is empty no gold moves, 0 deposits everything."],
								disabled = function()
									return BagsDisabled() or not E.global.mui.bags.autoGold.enable
								end,
								get = function()
									local amount = E.global.mui.bags.autoGold.amount
									return amount and tostring(amount) or ""
								end,
								set = function(_, value)
									E.global.mui.bags.autoGold.amount = tonumber(value)
									BC:UpdateAutoGold()
								end,
								validate = function(_, value)
									return value == "" or strmatch(value, "^%d+$") ~= nil
								end,
							},
							chat = {
								order = 3,
								type = "toggle",
								name = L["Chat Message"],
								desc = L["Prints every transfer to the chat."],
								disabled = function()
									return BagsDisabled() or not E.global.mui.bags.autoGold.enable
								end,
							},
						},
					},
				},
			},
		},
	}

	-- Every font of the categorized bags in a popup behind a button with a summary
	local fontArgs = options.bags.args.categorizedBags.args.fonts.args
	local function BagsFontSummary(...)
		local path = { ... }
		return module.FontSummary(function()
			local db = E.db.mui.bags.categorizedBags
			for _, key in ipairs(path) do
				db = db and db[key]
			end
			return db
		end)
	end
	module.CogGroup(fontArgs, "itemCountFont", BagsFontSummary("itemCountFont"))
	module.CogGroup(fontArgs.itemLevel.args, "font", BagsFontSummary("itemLevel", "font"))
	module.CogGroup(fontArgs.itemInfo.args, "font", BagsFontSummary("itemInfo", "font"))
	module.CogGroup(fontArgs.setName.args, "font", BagsFontSummary("setName", "font"))
	module.CogGroup(fontArgs, "headerFont", BagsFontSummary("headerFont"))
	module.CogGroup(fontArgs, "subHeaderFont", BagsFontSummary("subHeaderFont"))

	module.ModuleCard("bagsSortSpinner", options.bags.args.categorizedBags.args.general.args.spinnerGroup, "enable")
	module.ModuleCard("bagsItemLevel", fontArgs.itemLevel, "enable")
	module.ModuleCard("bagsItemInfo", fontArgs.itemInfo, "enable")
	module.ModuleCard("bagsSetName", fontArgs.setName, "enable")
end)
