local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BagCategories") ---@class BagCategories

local _G = _G
local format = format
local ipairs, next, select = ipairs, next, select
local tonumber, tostring = tonumber, tostring
local strlower, strfind, strtrim = strlower, strfind, strtrim

local StaticPopup_Show = StaticPopup_Show
local C_Item_GetItemInfo = C_Item.GetItemInfo
local C_Item_GetItemInfoInstant = C_Item.GetItemInfoInstant
local C_Item_GetItemClassInfo = C_Item.GetItemClassInfo
local C_Item_GetItemSubClassInfo = C_Item.GetItemSubClassInfo
local C_Item_IsEquippableItem = C_Item.IsEquippableItem
local C_Item_DoesItemExist = C_Item.DoesItemExist
local C_Item_GetCurrentItemLevel = C_Item.GetCurrentItemLevel
local C_Item_GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo
local C_Item_IsBound = C_Item.IsBound
local C_Item_IsBoundToAccountUntilEquip = C_Item.IsBoundToAccountUntilEquip
local C_Item_IsItemBindToAccount = C_Item.IsItemBindToAccount

local ItemBind = Enum.ItemBind
local IC = Enum.ItemClass

-------------------------------------------------------------------------------
--  Category Rules
-------------------------------------------------------------------------------
-- A custom category can fill itself: every rule that is set must hold. The
-- rules live on the category's own entry in db.userCategories (uc.rules), so
-- deleting the category or exporting the profile takes them along.
--   quality    = { [Enum.ItemQuality] = true }  any of them
--   classID    = Enum.ItemClass, subClassID = optional subclass of it
--   bind       = "boe" (not bound yet) | "warbound"
--   expansion  = expansionID from GetItemInfo
--   ilvlMin    = number, ilvlMax = number (equippable items only)
--   name       = text the item name contains, any case
-- Hand assignments still win, the rules are checked right after them
-- (CategoryClassifier.lua ClassifyItem), in sidebar order.

local ruleLocation = ItemLocation and ItemLocation:CreateEmpty()

-- Location of the live slot, nil for offline items (no slotID)
local function GetLocation(bagID, slotID)
	if not (ruleLocation and bagID and slotID) then
		return nil
	end
	ruleLocation:SetBagAndSlot(bagID, slotID)
	return C_Item_DoesItemExist(ruleLocation) and ruleLocation or nil
end

local function IsWarbound(bindType, itemLink, location)
	if bindType == ItemBind.ToBnetAccount or bindType == ItemBind.ToBnetAccountUntilEquipped then
		return true
	end
	-- Some warbound items report OnAcquire and carry the account flag apart
	if bindType == ItemBind.OnAcquire and C_Item_IsItemBindToAccount then
		return C_Item_IsItemBindToAccount(itemLink) == true
	end
	if bindType == ItemBind.OnEquip and location and C_Item_IsBoundToAccountUntilEquip then
		return C_Item_IsBoundToAccountUntilEquip(location) == true
	end
	return false
end

function module.MatchCategoryRules(rules, itemLink, bagID, slotID, quality)
	if rules.quality then
		if quality == nil then
			quality = select(3, C_Item_GetItemInfo(itemLink))
		end
		if not (quality and rules.quality[quality]) then
			return false
		end
	end

	if rules.classID then
		local _, _, _, _, _, classID, subClassID = C_Item_GetItemInfoInstant(itemLink)
		if classID ~= rules.classID or (rules.subClassID and subClassID ~= rules.subClassID) then
			return false
		end
	end

	local location = GetLocation(bagID, slotID)

	if rules.ilvlMin or rules.ilvlMax then
		if not C_Item_IsEquippableItem(itemLink) then
			return false
		end
		local level = location and C_Item_GetCurrentItemLevel(location)
		level = level or C_Item_GetDetailedItemLevelInfo(itemLink)
		if not level or (rules.ilvlMin and level < rules.ilvlMin) or (rules.ilvlMax and level > rules.ilvlMax) then
			return false
		end
	end

	if rules.name or rules.bind or rules.expansion then
		local name, _, _, _, _, _, _, _, _, _, _, _, _, bindType, expansion = C_Item_GetItemInfo(itemLink)
		if not name then
			return false
		end
		if rules.name and not strfind(strlower(name), strlower(rules.name), 1, true) then
			return false
		end
		if rules.expansion and expansion ~= rules.expansion then
			return false
		end
		if rules.bind then
			local warbound = IsWarbound(bindType, itemLink, location)
			if rules.bind == "warbound" and not warbound then
				return false
			end
			if rules.bind == "boe" then
				local bound = location and C_Item_IsBound and C_Item_IsBound(location)
				if bindType ~= ItemBind.OnEquip or bound or warbound then
					return false
				end
			end
		end
	end

	return true
end

-- Whether a rule keeps a grey item out of the junk: the first category in
-- sidebar order whose rules it fits, unless these ask for Poor quality
-- themselves. While the item data is still loading it is kept as well.
function module:IsGreyKeptByRules(itemLink, bagID, slotID, quality)
	-- GetCategories (cached) sets the flag
	local categories = module:GetCategories()
	if not (itemLink and module._hasRuleCategories) then
		return false
	end
	if not C_Item_GetItemInfo(itemLink) then
		return true
	end

	for _, cat in ipairs(categories) do
		if cat.rules and module.MatchCategoryRules(cat.rules, itemLink, bagID, slotID, quality) then
			return not (cat.rules.quality and cat.rules.quality[Enum.ItemQuality.Poor])
		end
	end
	return false
end

-------------------------------------------------------------------------------
--  Editing
-------------------------------------------------------------------------------
local function GetUserCategory(key)
	local userCats = module.db and module.db.userCategories
	if userCats then
		for _, uc in ipairs(userCats) do
			if uc.key == key then
				return uc
			end
		end
	end
end

function module:GetCategoryRules(key)
	local uc = GetUserCategory(key)
	return uc and uc.rules
end

local function RefreshAfterRuleChange()
	module:InvalidateCategoryCache()
	module:RefreshCategoryFrame()
	if module.bankFrame and module.bankFrame:IsShown() and module.RefreshBankCategoryFrame then
		module:RefreshBankCategoryFrame()
	end
end

-- value nil removes the rule, an emptied set goes away with its last rule
local function ApplyRule(uc, field, value)
	if value ~= nil then
		uc.rules = uc.rules or {}
		uc.rules[field] = value
	elseif uc.rules then
		uc.rules[field] = nil
		if not next(uc.rules) then
			uc.rules = nil
		end
	end
end

function module:SetCategoryRule(key, field, value)
	local uc = GetUserCategory(key)
	if uc then
		ApplyRule(uc, field, value)
		RefreshAfterRuleChange()
	end
end

-- Item Type: class and subclass in one go (nil classID removes both)
function module:SetCategoryItemType(key, classID, subClassID)
	local uc = GetUserCategory(key)
	if uc then
		ApplyRule(uc, "subClassID", classID and subClassID or nil)
		ApplyRule(uc, "classID", classID)
		RefreshAfterRuleChange()
	end
end

function module:ClearCategoryRules(key)
	local uc = GetUserCategory(key)
	if uc and uc.rules then
		uc.rules = nil
		RefreshAfterRuleChange()
	end
end

-- Item Level / Name Contains: typed in, empty input removes the rule. A
-- number field ignores input that is not a number.
local function SubmitRuleValue(popup, data)
	if not (data and popup.EditBox) then
		return
	end
	local text = strtrim(popup.EditBox:GetText() or "")
	local value
	if text ~= "" then
		value = data.numeric and tonumber(text) or (not data.numeric and text) or nil
		if value == nil then
			return
		end
	end
	module:SetCategoryRule(data.key, data.field, value)
end

_G.StaticPopupDialogs["MER_BAGCATEGORIES_RULE_VALUE"] = {
	text = "%s",
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 40,
	OnShow = function(self, data)
		local rules = data and module:GetCategoryRules(data.key)
		local value = rules and rules[data.field]
		self.EditBox:SetText(value and tostring(value) or "")
		self.EditBox:HighlightText()
	end,
	OnAccept = function(self, data)
		SubmitRuleValue(self, data)
	end,
	EditBoxOnEnterPressed = function(self)
		local parent = self:GetParent()
		SubmitRuleValue(parent, parent.data)
		parent:Hide()
	end,
	EditBoxOnEscapePressed = function(self)
		self:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

-- Item classes offered under Item Type, in this order (the ones the client
-- names; the rest stay out)
local RULE_ITEM_CLASSES = {
	IC.Weapon,
	IC.Armor,
	IC.Consumable,
	IC.Container,
	IC.Gem,
	IC.ItemEnhancement,
	IC.Tradegoods,
	IC.Reagent,
	IC.Recipe,
	IC.Profession or 19,
	IC.Battlepet,
	IC.Housing or 20,
	IC.Questitem,
	IC.Miscellaneous,
}

local QUALITY_MAX = Enum.ItemQuality.Heirloom or 7
local MAX_SUBCLASS = 40

local function QualityText(quality)
	local r, g, b = E:GetItemQualityColor(quality)
	return E:RGBToHex(r, g, b) .. (_G["ITEM_QUALITY" .. quality .. "_DESC"] or quality) .. "|r"
end

local function ValueLabel(label, value)
	if value == nil then
		return label
	end
	return format("%s: |cff00ff96%s|r", label, tostring(value))
end

local function PromptValue(key, field, label, numeric)
	StaticPopup_Show("MER_BAGCATEGORIES_RULE_VALUE", label, nil, { key = key, field = field, numeric = numeric })
end

-- "Rules" submenu on a custom category's right-click menu
function module.AddCategoryRuleEntries(rootDescription, key)
	local menu = rootDescription:CreateButton(L["Rules"])
	local MenuResponse = _G.MenuResponse

	local function Rules()
		return module:GetCategoryRules(key) or {}
	end

	menu:SetTooltip(function(tooltip)
		GameTooltip_SetTitle(tooltip, L["Rules"])
		GameTooltip_AddNormalLine(
			tooltip,
			L["Items that match every rule set here go into this category. Items you put into a category yourself stay there."]
		)
	end)

	-- Quality: any of the checked ones
	local qualityMenu = menu:CreateButton(L["Quality"])
	for quality = 0, QUALITY_MAX do
		if _G["ITEM_QUALITY" .. quality .. "_DESC"] then
			qualityMenu:CreateCheckbox(QualityText(quality), function()
				local set = Rules().quality
				return set and set[quality] or false
			end, function()
				local set = Rules().quality or {}
				set[quality] = not set[quality] or nil
				module:SetCategoryRule(key, "quality", next(set) and set or nil)
				return MenuResponse and MenuResponse.Refresh
			end)
		end
	end

	-- Item Type: a whole class, or one of its subclasses
	local typeMenu = menu:CreateButton(L["Item Type"])
	typeMenu:CreateRadio(L["Any"], function()
		return Rules().classID == nil
	end, function()
		module:SetCategoryItemType(key, nil)
	end)
	for _, classID in ipairs(RULE_ITEM_CLASSES) do
		local className = C_Item_GetItemClassInfo(classID)
		if className and className ~= "" then
			local rules = Rules()
			local label = rules.classID == classID and ("|cff00ff96" .. className .. "|r") or className
			local classMenu = typeMenu:CreateButton(label)
			classMenu:CreateRadio(format("%s (%s)", className, L["All"]), function()
				local r = Rules()
				return r.classID == classID and r.subClassID == nil
			end, function()
				module:SetCategoryItemType(key, classID, nil)
			end)
			for subClassID = 0, MAX_SUBCLASS do
				local subName = C_Item_GetItemSubClassInfo(classID, subClassID)
				if subName and subName ~= "" and subName ~= className then
					classMenu:CreateRadio(subName, function()
						local r = Rules()
						return r.classID == classID and r.subClassID == subClassID
					end, function()
						module:SetCategoryItemType(key, classID, subClassID)
					end)
				end
			end
		end
	end

	-- Binding
	local bindMenu = menu:CreateButton(L["Bind Type"])
	for _, entry in ipairs({ { nil, L["Any"] }, { "boe", L["Bind on Equip"] }, { "warbound", L["Warbound"] } }) do
		local value, label = entry[1], entry[2]
		bindMenu:CreateRadio(label, function()
			return Rules().bind == value
		end, function()
			module:SetCategoryRule(key, "bind", value)
		end)
	end

	-- Expansion
	local expansionMenu = menu:CreateButton(L["Expansion"])
	expansionMenu:CreateRadio(L["Any"], function()
		return Rules().expansion == nil
	end, function()
		module:SetCategoryRule(key, "expansion", nil)
	end)
	local expansionID = 0
	while _G["EXPANSION_NAME" .. expansionID] do
		local id = expansionID
		expansionMenu:CreateRadio(_G["EXPANSION_NAME" .. id], function()
			return Rules().expansion == id
		end, function()
			module:SetCategoryRule(key, "expansion", id)
		end)
		expansionID = expansionID + 1
	end

	-- Typed values: the current one shows in the label
	local current = Rules()
	menu:CreateButton(ValueLabel(L["Minimum Item Level"], current.ilvlMin), function()
		PromptValue(key, "ilvlMin", L["Minimum Item Level"], true)
	end)
	menu:CreateButton(ValueLabel(L["Maximum Item Level"], current.ilvlMax), function()
		PromptValue(key, "ilvlMax", L["Maximum Item Level"], true)
	end)
	menu:CreateButton(ValueLabel(L["Name Contains"], current.name), function()
		PromptValue(key, "name", L["Name Contains"], false)
	end)

	if next(current) then
		menu:CreateDivider()
		menu:CreateButton(L["Clear Rules"], function()
			module:ClearCategoryRules(key)
		end)
	end
end
