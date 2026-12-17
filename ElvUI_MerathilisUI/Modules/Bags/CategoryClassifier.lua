local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BagCategories") ---@class BagCategories

local ipairs, pairs = ipairs, pairs
local tinsert, tremove = tinsert, tremove
local tsort, tconcat = table.sort, table.concat
local format, floor = format, math.floor

local C_Item_GetItemInfoInstant = C_Item.GetItemInfoInstant
local C_Container_GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo

local IC = Enum.ItemClass
local CLASS_CONSUMABLE = IC.Consumable
local CLASS_CONTAINER = IC.Container
local CLASS_WEAPON = IC.Weapon
local CLASS_GEM = IC.Gem
local CLASS_ARMOR = IC.Armor
local CLASS_REAGENT = IC.Reagent
local CLASS_TRADEGOODS = IC.Tradegoods
local CLASS_ITEMENHANCEMENT = IC.ItemEnhancement
local CLASS_RECIPE = IC.Recipe
local CLASS_QUEST = IC.Questitem
local CLASS_MISC = IC.Miscellaneous
-- Not yet named Enum.ItemClass members on live retail - numeric IDs reserved
-- for a future expansion's profession/housing item types. Harmless to match
-- against now: no current item has either classID, so both categories just
-- stay empty until Blizzard ships items that use them.
local CLASS_PROFESSION = 19
local CLASS_HOUSING = 20

local BagIndex = Enum.BagIndex
module.ReagentContainer = BagIndex.ReagentBag or math.huge

-- WoW Forever still has the keyring (bagID -1 there). Blizzard's own bag code
-- checks C_ActionBar.ShouldShowKeyring() once at load, same as here. Stays
-- nil on Retail, which turns every keyring branch below into a no-op.
if E.Forever and C_ActionBar and C_ActionBar.ShouldShowKeyring and C_ActionBar.ShouldShowKeyring() then
	module.KeyringContainer = BagIndex.Keyring or _G.KEYRING_CONTAINER
end

-- Retail tab count per bank type: the enum lists nine of each since 12.1.7,
-- C_Bank.FetchMaxNumBankTabs (12.1.7) says how many can actually be bought.
-- Without it the counts from before 12.1.7 (6 character, 5 warband) apply.
local function GetMaxBankTabs(bankType, fallback)
	local fetch = C_Bank and C_Bank.FetchMaxNumBankTabs
	local ok, count = false, nil
	if fetch and bankType then
		ok, count = pcall(fetch, bankType)
	end
	if ok and type(count) == "number" and count > 0 then
		return math.min(count, 9)
	end
	return fallback
end

-- Character bank tabs - the bank is no longer a single flat container, it's
-- tab-bags, same unified Container API as regular bags just with different
-- bagIDs. WoW Forever keeps the classic layout on the same API: the base bank
-- (tab 1) plus up to eight bags put into bought bank bag slots (tabs 2-9).
-- ForeverBankSlot maps such a bagID to its bank bag slot (1 = base bank).
module.BankBagIDs = {}
module.BankBagIDSet = {}
module.ForeverBankSlot = {}
for i = 1, E.Forever and 9 or GetMaxBankTabs(Enum.BankType and Enum.BankType.Character, 6) do
	local id = BagIndex["CharacterBankTab_" .. i]
	if id then
		tinsert(module.BankBagIDs, id)
		module.BankBagIDSet[id] = true
		if E.Forever then
			module.ForeverBankSlot[id] = i
		end
	end
end

-- WoW Forever: name and icon of a bank "tab", i.e. "Bank" for the base bank,
-- else the bag in that bank bag slot (nil name/icon while the slot is empty).
-- Returns nothing for any other bagID, callers fall back to their usual path.
function module.GetForeverBankBagInfo(bagID)
	local slot = module.ForeverBankSlot[bagID]
	if not slot then
		return
	end
	if slot == 1 then
		return true, _G.BANK, nil
	end

	local container = BagIndex.Characterbanktab
	local location = container and _G.ItemLocation:CreateFromBagAndSlot(container, slot)
	if location and C_Item.DoesItemExist(location) then
		return true, C_Item.GetItemName(location), C_Item.GetItemIcon(location)
	end
	return true, _G.BANK_BAG, nil
end

-- Warband/Account Bank tabs - same unified Container API, separate bagID
-- range (15-23 since 12.1.7) from the character bank tabs above, reached through the same
-- bank interaction session (there's no separate open/close event for it).
-- WoW Forever has no warband bank (its enum still lists the IDs), so the list
-- stays empty there and every warband view, row and button with it.
module.WarbandBagIDs = {}
module.WarbandBagIDSet = {}
for i = 1, E.Forever and 0 or GetMaxBankTabs(Enum.BankType and Enum.BankType.Account, 5) do
	local id = BagIndex["AccountBankTab_" .. i]
	if id then
		tinsert(module.WarbandBagIDs, id)
		module.WarbandBagIDSet[id] = true
	end
end

-- Category list/order/matching rules kept 1:1 with the reference addon's own
-- hardcoded defaults (types = Enum.ItemClass numeric IDs, same precedence:
-- Reagent Bag > Item Set Gear > Quest > general type walk > catch-all). Icons
-- stay our own ElvUI-media choices where we already had a fitting one;
-- ElvUI's texture set has nothing for Item Set Gear/Gear Enhancements/Housing
-- (checked E.Media.Textures - it's UI chrome, not thematic icons), so those
-- use Blizzard icons instead. Item Set Gear uses the flat "bags-icon-
-- equipment" atlas - the same icon family already used for JunkIcon below,
-- and Blizzard's own default bag frame uses it for exactly this "equippable
-- gear" grouping. Gear Enhancements/Housing use raw item-icon fileIDs
-- instead (a jewelcrafting cut gem, and Blizzard's own "spell_housing" icon
-- for the upcoming Housing feature) - both already fit their category well
-- and no equivalent flat atlas icon exists for either concept.
local DEFAULT_CATEGORIES = {
	{
		key = "REAGENTBAG",
		name = L["Reagent Bag"],
		containerID = module.ReagentContainer,
		icon = 132854,
	},
	{
		key = "SETGEAR",
		name = L["Item Set Gear"],
		types = { CLASS_ARMOR, CLASS_WEAPON },
		isSetGear = true,
		icon = "bags-icon-equipment",
		isAtlas = true,
		nestByEquipmentSet = true,
	},
	{
		key = "QUEST",
		name = L["Quest Items"],
		types = { CLASS_QUEST },
		isQuest = true,
		icon = E.Media.Textures.Scroll,
		nestByExpansion = true,
	},
	{
		key = "WEAPONS",
		name = L["Weapons & Trinkets"],
		types = { CLASS_WEAPON },
		equipSlots = { INVTYPE_TRINKET = true },
		icon = E.Media.Textures.Combat,
	},
	{
		key = "ARMOR",
		name = L["Armor"],
		types = { CLASS_ARMOR },
		excludeEquipSlots = { INVTYPE_TRINKET = true },
		icon = E.Media.Textures.ChestPlate,
	},
	{
		key = "CONSUMABLES",
		name = L["Consumables"],
		types = { CLASS_CONSUMABLE },
		icon = E.Media.Textures.GreenPotion,
		nestByExpansion = true,
	},
	{
		key = "TRADEGOODS",
		name = L["Trade Goods"],
		types = { CLASS_TRADEGOODS, CLASS_REAGENT },
		icon = E.Media.Textures.FabricSilk,
		nestByExpansion = true,
	},
	{
		key = "GEARENHANCEMENT",
		name = L["Gear Enhancements"],
		types = { CLASS_GEM, CLASS_ITEMENHANCEMENT },
		icon = 7549094,
	},
	{
		key = "PROFESSIONS",
		name = L["Professions"],
		types = { CLASS_PROFESSION, CLASS_RECIPE },
		icon = E.Media.Textures.Catalog,
	},
	{
		key = "HOUSING",
		name = L["Housing"],
		types = { CLASS_HOUSING },
		icon = 7726459,
	},
	-- Only exists while the Junk Marker is on (GetCategories). No item class
	-- matches it: it collects grey items and whatever the player marked, see
	-- ClassifyItem and JunkMarker.lua.
	{
		key = "JUNK",
		name = L["Junk"],
		isJunk = true,
		icon = 133784,
	},
	{
		key = "MISC",
		name = L["Miscellaneous"],
		types = { CLASS_MISC, CLASS_CONTAINER },
		isCatchAll = true,
		icon = E.Media.Textures.Backpack,
	},
}

-- Mirrors the keyring container the same way Reagent Bag mirrors its bag,
-- right after it. Only listed while the keyring is toggled on (GetCategories).
if module.KeyringContainer then
	tinsert(DEFAULT_CATEGORIES, 2, {
		key = "KEYRING",
		name = _G.KEYRING,
		containerID = module.KeyringContainer,
		isKeyring = true,
		icon = 134237, -- Interface/ICONS/INV_Misc_Key_03
	})
end

-- Toggled from the keyring button in the bag bar popout (CategoryFrame.lua)
function module:IsKeyringShown()
	return module.KeyringContainer ~= nil and not (module.db and module.db.showKeyring == false)
end

-- Built-in category groups: several sidebar categories collapse into one
-- combined content section, with their own indented rows underneath the
-- group's row for navigation/counts. Users can build their own groups on
-- top of these (db.customGroups) and add categories to any group
-- (db.groupExtraMembers); no collapse/expand toggle, always shown expanded.
module.DefaultCategoryGroups = {
	{
		key = "GROUP_ARMORY",
		name = L["Equipment"],
		icon = E.Media.Textures.ChestPlate,
		members = { "WEAPONS", "ARMOR", "SETGEAR" },
	},
}

-- Auto-generated names follow the member list ("Armor & Consumables") and
-- are regenerated whenever membership changes, unless the user renamed the
-- group (db.groupNameOverrides) - then their name wins for good.
local function BuildAutoGroupName(memberKeys)
	local names = {}
	for _, memberKey in ipairs(memberKeys) do
		local cat = module:FindCategory(memberKey)
		tinsert(names, cat and cat.name or memberKey)
	end

	if #names == 0 then
		return L["Group"]
	elseif #names == 1 then
		return names[1]
	end

	local last = tremove(names)
	return format("%s & %s", tconcat(names, ", "), last)
end

-- Resolves a group's stored member list into the keys that actually count
-- right now: categories the user pulled out are dropped, categories added
-- to a built-in group are appended.
local function ResolveGroupMembers(group, claimed)
	local db = module.db
	local ungrouped = (db and db.ungroupedCategories) or {}
	local members = {}

	local function AddMember(memberKey)
		if ungrouped[memberKey] or (claimed and claimed[memberKey]) then
			return
		end
		if module:FindCategory(memberKey) then
			tinsert(members, memberKey)
		end
	end

	for _, memberKey in ipairs(group.members) do
		AddMember(memberKey)
	end

	local extra = db and db.groupExtraMembers and db.groupExtraMembers[group.key]
	if extra then
		for _, memberKey in ipairs(extra) do
			AddMember(memberKey)
		end
	end

	return members
end

-- A group needs at least two members to exist as a group; with one left it
-- renders as that plain category again (same as the reference behavior).
-- Resolving groups walks every member through FindCategory, and the flat
-- "All Items" view asks for a category's group once per item - cache the
-- resolved list and drop it whenever the categories or the groups change.
function module:InvalidateCategoryGroupCache()
	module._categoryGroupsCache = nil
end

function module:GetCategoryGroups()
	if module._categoryGroupsCache then
		return module._categoryGroupsCache
	end

	local db = module.db
	local groups = {}

	local function Add(group, claimed)
		local members = ResolveGroupMembers(group, claimed)
		if #members < 2 then
			return
		end

		-- A custom group has no icon of its own: it borrows its first
		-- member's, which has to carry that member's isAtlas flag with it.
		local icon, isAtlas = group.icon, group.isAtlas
		if not icon then
			local firstMember = module:FindCategory(members[1])
			icon = firstMember and firstMember.icon
			isAtlas = firstMember and firstMember.isAtlas
		end

		tinsert(groups, {
			key = group.key,
			name = (db and db.groupNameOverrides and db.groupNameOverrides[group.key])
				or group.name
				or BuildAutoGroupName(members),
			icon = icon,
			isAtlas = isAtlas,
			isUserGroup = group.isUserGroup,
			members = members,
		})
	end

	-- Custom groups are resolved first and claim their members, so a
	-- category the user moved out of a built-in group into one of their own
	-- doesn't end up listed in both.
	local claimed = {}
	if db and db.customGroups then
		for _, group in ipairs(db.customGroups) do
			for _, memberKey in ipairs(group.members) do
				claimed[memberKey] = true
			end
		end

		for _, group in ipairs(db.customGroups) do
			Add({ key = group.key, members = group.members, isUserGroup = true })
		end
	end

	for _, group in ipairs(module.DefaultCategoryGroups) do
		if not (db and db.disbandedGroups and db.disbandedGroups[group.key]) then
			Add(group, claimed)
		end
	end

	module._categoryGroupsCache = groups

	return groups
end

function module:GetCategoryGroupForKey(catKey)
	for _, group in ipairs(module:GetCategoryGroups()) do
		for _, memberKey in ipairs(group.members) do
			if memberKey == catKey then
				return group
			end
		end
	end
end

function module:FindCategoryGroup(groupKey)
	for _, group in ipairs(module:GetCategoryGroups()) do
		if group.key == groupKey then
			return group
		end
	end
end

function module:GetGroupName(group)
	local db = module.db
	return (db and db.groupNameOverrides and db.groupNameOverrides[group.key]) or group.name
end

function module:RenameGroup(groupKey, newName)
	if not groupKey or not newName or newName == "" then
		return
	end

	local db = module.db
	db.groupNameOverrides = db.groupNameOverrides or {}
	db.groupNameOverrides[groupKey] = newName
	module:InvalidateCategoryGroupCache()
end

local function FindCustomGroup(groupKey)
	local db = module.db
	if not db or not db.customGroups then
		return nil
	end

	for index, group in ipairs(db.customGroups) do
		if group.key == groupKey then
			return group, index
		end
	end
end

-- Creates a group out of two categories that are not in one yet. Keys are
-- generated (not derived from the name) so a later rename never orphans the
-- stored overrides/hidden-in-All-Items flags.
function module:CreateCategoryGroup(catKeyA, catKeyB)
	local db = module.db
	if not catKeyA or not catKeyB or catKeyA == catKeyB then
		return nil
	end

	db.customGroups = db.customGroups or {}
	db.nextGroupID = (db.nextGroupID or 0) + 1

	local group = { key = "USERGROUP_" .. db.nextGroupID, members = { catKeyA, catKeyB } }
	tinsert(db.customGroups, group)

	if db.ungroupedCategories then
		db.ungroupedCategories[catKeyA] = nil
		db.ungroupedCategories[catKeyB] = nil
	end

	module:InvalidateCategoryGroupCache()

	return group.key
end

function module:AddCategoryToGroup(catKey, groupKey)
	local db = module.db
	if not catKey or not groupKey then
		return
	end

	if db.ungroupedCategories then
		db.ungroupedCategories[catKey] = nil
	end

	module:InvalidateCategoryGroupCache()

	local customGroup = FindCustomGroup(groupKey)
	if customGroup then
		for _, memberKey in ipairs(customGroup.members) do
			if memberKey == catKey then
				return
			end
		end
		tinsert(customGroup.members, catKey)
		return
	end

	db.groupExtraMembers = db.groupExtraMembers or {}
	db.groupExtraMembers[groupKey] = db.groupExtraMembers[groupKey] or {}
	for _, memberKey in ipairs(db.groupExtraMembers[groupKey]) do
		if memberKey == catKey then
			return
		end
	end
	tinsert(db.groupExtraMembers[groupKey], catKey)
end

function module:DisbandGroup(groupKey)
	local db = module.db

	local _, index = FindCustomGroup(groupKey)
	if index then
		tremove(db.customGroups, index)
	else
		db.disbandedGroups = db.disbandedGroups or {}
		db.disbandedGroups[groupKey] = true
	end

	if db.groupExtraMembers then
		db.groupExtraMembers[groupKey] = nil
	end
	if db.groupNameOverrides then
		db.groupNameOverrides[groupKey] = nil
	end

	-- Stored per key, so a disbanded group would otherwise leave a hidden
	-- flag behind that a later group reusing that key inherits.
	if db.hiddenFromAllItems then
		db.hiddenFromAllItems[groupKey] = nil
	end
	if db.collapsedSections then
		db.collapsedSections[groupKey] = nil
	end

	module:InvalidateCategoryGroupCache()
end

function module:UngroupCategory(catKey)
	local db = module.db
	local group = module:GetCategoryGroupForKey(catKey)

	-- Removing a member from a custom group drops it from that group's own
	-- list; the ungrouped flag alone would keep resurrecting it whenever the
	-- same category is added to another group later.
	local customGroup, customIndex = nil, nil
	if group then
		customGroup, customIndex = FindCustomGroup(group.key)
	end
	if customGroup then
		for index, memberKey in ipairs(customGroup.members) do
			if memberKey == catKey then
				tremove(customGroup.members, index)
				break
			end
		end

		-- A single member is not a group any more (it already renders as a
		-- plain category); drop the leftover entry instead of keeping one
		-- that can never be seen or added to again.
		if #customGroup.members < 2 then
			tremove(db.customGroups, customIndex)
			if db.groupNameOverrides then
				db.groupNameOverrides[customGroup.key] = nil
			end
		end
	end

	if group and db.groupExtraMembers and db.groupExtraMembers[group.key] then
		for index, memberKey in ipairs(db.groupExtraMembers[group.key]) do
			if memberKey == catKey then
				tremove(db.groupExtraMembers[group.key], index)
				break
			end
		end
	end

	db.ungroupedCategories = db.ungroupedCategories or {}
	db.ungroupedCategories[catKey] = true

	module:InvalidateCategoryGroupCache()
end

function module:IsHiddenFromAllItems(key)
	local db = module.db
	return (db and db.hiddenFromAllItems and db.hiddenFromAllItems[key]) or false
end

function module:SetHiddenFromAllItems(key, hidden)
	local db = module.db
	db.hiddenFromAllItems = db.hiddenFromAllItems or {}
	db.hiddenFromAllItems[key] = hidden or nil
end

module.PinnedCategory = {
	key = "PINNED",
	name = L["Pinned Items"],
	isPinned = true,
	icon = "friendslist-recentallies-Pin-yellow",
	isAtlas = true,
}
module.RecentCategory =
	{ key = "RECENT", name = L["Recent Items"], isRecent = true, icon = "auctionhouse-icon-clock", isAtlas = true }

function module:GetCatchAllKey()
	for _, cat in ipairs(DEFAULT_CATEGORIES) do
		if cat.isCatchAll then
			return cat.key
		end
	end
end

function module:GetCategories()
	if module._categoriesCache then
		return module._categoriesCache
	end

	local db = module.db
	local cats = {}

	local nameOverrides = db and db.categoryNameOverrides
	local iconOverrides = db and db.categoryIconOverrides
	local junkEnabled = module:IsJunkMarkerEnabled()
	local keyringShown = module:IsKeyringShown()
	for _, cat in ipairs(DEFAULT_CATEGORIES) do
		local override = nameOverrides and nameOverrides[cat.key]
		local iconOverride = iconOverrides and iconOverrides[cat.key]
		-- Junk is left out entirely while the Junk Marker is off, assignments
		-- to it stay saved for later
		-- The keyring category likewise only while the keyring is shown, and
		-- any category the player turned off (sidebar Delete, or the options).
		local available = (junkEnabled or not cat.isJunk)
			and (keyringShown or not cat.isKeyring)
			and not module:IsCategoryOff(cat.key)
		if available and (override or iconOverride) then
			-- Shallow copy so the rename doesn't mutate the shared
			-- DEFAULT_CATEGORIES table itself.
			local copy = {}
			for k, v in pairs(cat) do
				copy[k] = v
			end
			copy.name = override or cat.name
			if iconOverride then
				copy.icon = iconOverride
				copy.isAtlas = module.IsAtlasIcon(iconOverride)
			end
			tinsert(cats, copy)
		elseif available then
			tinsert(cats, cat)
		end
	end

	local userCats = db and db.userCategories
	module._hasRuleCategories = false
	if userCats then
		local catchAllIndex = #cats
		for i, cat in ipairs(cats) do
			if cat.isCatchAll then
				catchAllIndex = i
				break
			end
		end

		for _, uc in ipairs(userCats) do
			-- Category rules (CategoryRules.lua): only a set with something in it
			local rules = uc.rules and next(uc.rules) and uc.rules or nil
			if rules then
				module._hasRuleCategories = true
			end
			tinsert(cats, catchAllIndex, {
				key = uc.key,
				name = uc.name,
				isUser = true,
				icon = uc.icon or 134400,
				isAtlas = module.IsAtlasIcon(uc.icon),
				rules = rules,
			})
			catchAllIndex = catchAllIndex + 1
		end
	end

	module:ApplyCategoryOrder(cats)

	module._categoriesCache = cats
	return cats
end

-- Sorts by the user's saved sidebar order (from dragging), if any. A key
-- that isn't in the saved order yet (new categories, or before anything's
-- ever been reordered) keeps its existing relative position, appended after
-- every key that IS in the saved order.
function module:ApplyCategoryOrder(cats)
	local order = module.db and module.db.categoryOrder
	if not order or #order == 0 then
		return
	end

	local rank = {}
	for i, key in ipairs(order) do
		rank[key] = i
	end

	local fallbackRank = {}
	local maxRank = #order
	for i, cat in ipairs(cats) do
		fallbackRank[cat] = maxRank + i
	end

	tsort(cats, function(a, b)
		return (rank[a.key] or fallbackRank[a]) < (rank[b.key] or fallbackRank[b])
	end)
end

-- Moves draggedKey to sit right before targetKey in the saved sidebar order,
-- seeding that order from the current (still-default, if untouched) category
-- sequence the first time anything gets dragged.
function module:ReorderCategory(draggedKey, targetKey)
	if not draggedKey or not targetKey or draggedKey == targetKey then
		return
	end

	local db = module.db
	db.categoryOrder = db.categoryOrder or {}
	local order = db.categoryOrder

	if #order == 0 then
		for _, cat in ipairs(module:GetCategories()) do
			tinsert(order, cat.key)
		end
	end

	local fromIndex
	for i, key in ipairs(order) do
		if key == draggedKey then
			fromIndex = i
			break
		end
	end

	if fromIndex then
		tremove(order, fromIndex)
	end

	local toIndex
	for i, key in ipairs(order) do
		if key == targetKey then
			toIndex = i
			break
		end
	end

	tinsert(order, toIndex or (#order + 1), draggedKey)

	module:InvalidateCategoryCache()
end

function module:FindCategory(key)
	if not key then
		return nil
	end

	for _, cat in ipairs(module:GetCategories()) do
		if cat.key == key then
			return cat
		end
	end
end

function module:InvalidateCategoryCache()
	module._categoriesCache = nil
	module._categoryGroupsCache = nil
end

-- itemID -> equipment-set name, rebuilt once per collection pass
-- (CollectItemsFromBags in CategoryFrame.lua) and consulted twice: once here
-- to route a set member into the Item Set Gear category ahead of the normal
-- Weapons/Armor type walk, and again by CategoryFrame.lua to label the
-- sub-header an item's row nests under inside that category.
local equipmentSetItemMap = {}
local equipmentSetIconMap = {}
local function RebuildEquipmentSetItemMap()
	wipe(equipmentSetItemMap)
	wipe(equipmentSetIconMap)

	if not C_EquipmentSet or not C_EquipmentSet.GetEquipmentSetIDs or not C_EquipmentSet.GetItemIDs then
		return
	end

	-- Defensive: guards against any signature mismatch on this API across
	-- client versions - worst case, equipment-set nesting silently no-ops.
	pcall(function()
		local setIDs = C_EquipmentSet.GetEquipmentSetIDs()
		for _, setID in ipairs(setIDs or {}) do
			local name, iconFileID = C_EquipmentSet.GetEquipmentSetInfo(setID)
			local itemIDs = C_EquipmentSet.GetItemIDs(setID)
			if name and iconFileID then
				equipmentSetIconMap[name] = iconFileID
			end
			if name and itemIDs then
				for _, memberItemID in pairs(itemIDs) do
					if memberItemID and memberItemID ~= 0 then
						equipmentSetItemMap[memberItemID] = name
					end
				end
			end
		end
	end)
end
module.RebuildEquipmentSetItemMap = RebuildEquipmentSetItemMap

function module:GetEquipmentSetName(itemID)
	return itemID and equipmentSetItemMap[itemID]
end

function module:GetEquipmentSetIcon(name)
	return name and equipmentSetIconMap[name]
end

function module:ClassifyItem(bagID, slotID, itemID, itemLink, quality)
	if not itemLink then
		return nil
	end

	-- Reagent Bag / Keyring: everything in that container goes to its category
	if bagID and (bagID == module.ReagentContainer or bagID == module.KeyringContainer) then
		for _, cat in ipairs(module:GetCategories()) do
			if cat.containerID == bagID then
				return cat.key
			end
		end
	end

	local db = module.db
	local assignedKey = itemID and db and db.itemAssignments and db.itemAssignments[itemID]
	if assignedKey and module:FindCategory(assignedKey) then
		return assignedKey
	end

	-- Custom categories' rules, in sidebar order. GetCategories (cached)
	-- sets the flag, so no rules cost no walk.
	local categories = module:GetCategories()
	if module._hasRuleCategories and module.MatchCategoryRules then
		for _, cat in ipairs(categories) do
			if cat.rules and module.MatchCategoryRules(cat.rules, itemLink, bagID, slotID, quality) then
				return cat.key
			end
		end
	end

	if bagID and slotID and C_Container_GetContainerItemQuestInfo then
		local questInfo = C_Container_GetContainerItemQuestInfo(bagID, slotID)
		if questInfo and (questInfo.isQuestItem or questInfo.questID) then
			for _, cat in ipairs(module:GetCategories()) do
				if cat.isQuest then
					return cat.key
				end
			end
		end
	end

	-- Grey items go to Junk while the Junk Marker is on. An explicit
	-- assignment (marked items included) already returned above.
	if module:IsJunkMarkerEnabled() and module:IsJunkItem(itemID, quality) then
		return module.JUNK_KEY
	end

	local _, _, _, equipLoc, _, classID = C_Item_GetItemInfoInstant(itemLink)
	if not classID then
		return module:GetCatchAllKey()
	end

	-- Equipment-set membership takes priority over the normal Weapons/Armor
	-- type walk below (matches the reference's own precedence) - a trinket,
	-- weapon or armor piece that's part of any saved set lands in Item Set
	-- Gear instead of its usual category.
	if (classID == CLASS_ARMOR or classID == CLASS_WEAPON) and module:GetEquipmentSetName(itemID) then
		for _, cat in ipairs(module:GetCategories()) do
			if cat.isSetGear then
				return cat.key
			end
		end
	end

	for _, cat in ipairs(module:GetCategories()) do
		if cat.types and not cat.containerID and not cat.isSetGear then
			local matched = false

			for _, t in ipairs(cat.types) do
				if t == classID then
					matched = true
					break
				end
			end

			if not matched and cat.equipSlots and equipLoc and cat.equipSlots[equipLoc] then
				matched = true
			end

			if matched and cat.excludeEquipSlots and equipLoc and cat.excludeEquipSlots[equipLoc] then
				matched = false
			end

			if matched then
				return cat.key
			end
		end
	end

	return module:GetCatchAllKey()
end

function module:AssignItemToCategory(itemID, key)
	if not itemID then
		return
	end

	local db = module.db
	db.itemAssignments = db.itemAssignments or {}
	db.itemAssignments[itemID] = key
end

function module:ClearItemAssignment(itemID)
	if not itemID then
		return
	end

	local db = module.db
	if db.itemAssignments then
		db.itemAssignments[itemID] = nil
	end
end

local userCategorySeq = 0
function module:AddUserCategory(name)
	if not name or name == "" then
		return
	end

	local db = module.db
	db.userCategories = db.userCategories or {}

	userCategorySeq = userCategorySeq + 1
	local key = format("USER_%d_%d", floor(GetTime()), userCategorySeq)

	tinsert(db.userCategories, { key = key, name = name })
	module:InvalidateCategoryCache()

	return key
end

function module:RenameCategory(key, newName)
	if not key or not newName or newName == "" then
		return
	end

	local db = module.db
	if db.userCategories then
		for _, uc in ipairs(db.userCategories) do
			if uc.key == key then
				uc.name = newName
				module:InvalidateCategoryCache()
				return true
			end
		end
	end

	-- Default (non-user) category: persisted as a name override instead of
	-- mutating the shared DEFAULT_CATEGORIES table.
	db.categoryNameOverrides = db.categoryNameOverrides or {}
	db.categoryNameOverrides[key] = newName
	module:InvalidateCategoryCache()
	return true
end

-- Only meaningful for a default (non-user) category - a user category's own
-- name and icon aren't an "override" of anything, they're just deleted along
-- with the category via RemoveUserCategory.
function module:HasCategoryOverrides(key)
	local db = module.db
	return (db.categoryNameOverrides and db.categoryNameOverrides[key] ~= nil)
		or (db.categoryIconOverrides and db.categoryIconOverrides[key] ~= nil)
		or false
end

-- Puts a default category's own name and icon back
function module:ResetCategory(key)
	local db = module.db
	if db.categoryNameOverrides then
		db.categoryNameOverrides[key] = nil
	end
	if db.categoryIconOverrides then
		db.categoryIconOverrides[key] = nil
	end
	module:InvalidateCategoryCache()
end

-- A string icon is an atlas when the client knows it as one, anything else
-- (fileID, texture path) is drawn as a plain texture.
function module.IsAtlasIcon(icon)
	return type(icon) == "string" and C_Texture.GetAtlasInfo(icon) ~= nil
end

-- "Change Icon" for any category: a user category keeps it on its own entry,
-- a default one as an override by key (reset with ResetCategory).
function module:ChangeCategoryIcon(key, icon)
	if not key or not icon then
		return
	end

	if module:SetUserCategoryIcon(key, icon) then
		return true
	end

	local db = module.db
	db.categoryIconOverrides = db.categoryIconOverrides or {}
	db.categoryIconOverrides[key] = icon
	module:InvalidateCategoryCache()
	return true
end

-------------------------------------------------------------------------------
--  Turning default categories off
-------------------------------------------------------------------------------
-- Delete on a default category only turns it off (db.disabledCategories), it
-- comes back from the options. Its items fall through to the next matching
-- category, or Miscellaneous. The catch-all has nowhere to fall through to,
-- and Junk already comes and goes with the Junk Marker, so both stay on.
function module:CanDisableCategory(key)
	for _, cat in ipairs(DEFAULT_CATEGORIES) do
		if cat.key == key then
			return not cat.isCatchAll and not cat.isJunk
		end
	end
	return false
end

function module:IsCategoryOff(key)
	local db = module.db
	return (db and db.disabledCategories and db.disabledCategories[key]) and true or false
end

function module:SetCategoryOff(key, off)
	if off and not module:CanDisableCategory(key) then
		return
	end

	local db = module.db
	db.disabledCategories = db.disabledCategories or {}
	db.disabledCategories[key] = off and true or nil
	module:InvalidateCategoryCache()
end

-- The default categories that can be turned off, for the options list, with
-- their current names and icons.
function module:GetToggleableCategories()
	local list = {}
	local db = module.db
	local nameOverrides = db and db.categoryNameOverrides
	local iconOverrides = db and db.categoryIconOverrides
	for _, cat in ipairs(DEFAULT_CATEGORIES) do
		if module:CanDisableCategory(cat.key) then
			local icon = iconOverrides and iconOverrides[cat.key]
			tinsert(list, {
				key = cat.key,
				name = (nameOverrides and nameOverrides[cat.key]) or cat.name,
				icon = icon or cat.icon,
				isAtlas = (icon and module.IsAtlasIcon(icon)) or (not icon and cat.isAtlas) or false,
			})
		end
	end
	return list
end

function module:SetUserCategoryIcon(key, icon)
	if not key or not icon then
		return
	end

	local db = module.db
	if db.userCategories then
		for _, uc in ipairs(db.userCategories) do
			if uc.key == key then
				uc.icon = icon
				module:InvalidateCategoryCache()
				return true
			end
		end
	end
end

function module:RemoveUserCategory(key)
	local db = module.db
	if not db.userCategories then
		return
	end

	for i, uc in ipairs(db.userCategories) do
		if uc.key == key then
			tremove(db.userCategories, i)

			if db.itemAssignments then
				for itemID, assignedKey in pairs(db.itemAssignments) do
					if assignedKey == key then
						db.itemAssignments[itemID] = nil
					end
				end
			end

			module:InvalidateCategoryCache()
			return true
		end
	end
end

local function CharKey()
	return E.myname .. "-" .. E.myrealm
end

function module:GetPinnedItems()
	local db = module.db
	db.pinnedItemsByChar = db.pinnedItemsByChar or {}

	local key = CharKey()
	db.pinnedItemsByChar[key] = db.pinnedItemsByChar[key] or {}

	return db.pinnedItemsByChar[key]
end

function module:IsItemPinned(itemID)
	if not itemID then
		return false
	end
	return module:GetPinnedItems()[itemID] and true or false
end

function module:TogglePinned(itemID)
	if not itemID then
		return false
	end

	local pinned = module:GetPinnedItems()
	if pinned[itemID] then
		pinned[itemID] = nil
	else
		pinned[itemID] = true
	end

	return pinned[itemID] and true or false
end
