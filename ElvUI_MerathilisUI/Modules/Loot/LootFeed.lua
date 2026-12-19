local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_LootFeed")
local S = MER:GetModule("MER_Skins")
local WS = W:GetModule("Skins")

local _G = _G
local format, gsub, tonumber, tostring, type, ipairs, pairs, next, unpack =
	format, gsub, tonumber, tostring, type, ipairs, pairs, next, unpack
local ceil, min = math.ceil, math.min
local strfind = string.find
local tinsert, tremove, wipe = table.insert, table.remove, wipe

local CreateFrame = CreateFrame
local CreateColor = CreateColor
local BreakUpLargeNumbers = BreakUpLargeNumbers
local IsLoggedIn = IsLoggedIn
local hooksecurefunc = hooksecurefunc
local After = C_Timer.After
local GetTime = GetTime
local GetMoney = GetMoney
local GetMoneyString = GetMoneyString
local GetNumLootItems = GetNumLootItems
local GetLootSlotType = GetLootSlotType
local GetLootSlotLink = GetLootSlotLink
local GetLootSlotInfo = GetLootSlotInfo
local GetProfessions = GetProfessions
local GetProfessionInfo = GetProfessionInfo
local GameTooltip = GameTooltip
local Item = Item

local C_Item = C_Item
local C_CurrencyInfo = C_CurrencyInfo
local C_TradeSkillUI = C_TradeSkillUI

-- What you just got, as small cards in the toast style: items, money,
-- currencies and skill-ups. The same item again counts up on its row.
--
-- Chat lines can arrive as secret values in instances, so they are only one of
-- the sources: items from the loot window come from the window itself, money
-- from PLAYER_MONEY and currencies from CURRENCY_DISPLAY_UPDATE. Chat covers the
-- rest (quest rewards, crafted items, won rolls) and skill-ups, a secret line is
-- skipped.
local DEBUG_CHANNEL = "LootFeed"

local STRIP_WIDTH = 2
local ICON_INSET = 4
local ICON_GAP = 8
local NAME_GAP = 6
local EDGE_GAP = 8
local QUALITY_GAP = 3
-- The quality icon is this much taller than the name's font
local QUALITY_EXTRA = 4
local SLIDE_OFFSET = 40
local ANIM_IN = 0.35
local ANIM_OUT = 0.5
local SHINE_WIDTH = 40
local SHINE_DURATION = 1
-- Seconds a loot window item waits for its own chat line, which is skipped then
local CHAT_MATCH_WINDOW = 3
local EPIC_QUALITY = 4

local COLOR_ACCENT = { I.Colors.Accent.r, I.Colors.Accent.g, I.Colors.Accent.b }
local COLOR_MONEY = { 1, 0.82, 0 }
local COLOR_SKILL = { 0.9, 0.8, 0.5 }
local COLOR_TEXT = { 0.87, 0.87, 0.87 }
local COLOR_MUTED = { 0.6, 0.64, 0.68 }

local MONEY_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local SKILL_ICON = "Interface\\Icons\\INV_Misc_Book_09"
local QUESTION_MARK_ICON = 134400

-- Money from these windows is a trade, not loot
local MONEY_EXCLUDED_INTERACTIONS = {
	"Merchant",
	"MailInfo",
	"TradePartner",
	"Auctioneer",
	"GuildBanker",
	"Banker",
	"AccountBanker",
	"BlackMarketAuctioneer",
}

local anchorFrame, eventFrame
local pool, active = {}, {}
local lootSlots = {}
local lootedFromWindow = {}
local openInteractions = {}
local excludedInteraction
local lastMoney
local chatPatterns, skillPatterns

local function Debug(...)
	F.Developer.Debug(DEBUG_CHANNEL, ...)
end

local function GetDB()
	return E.db.mui.lootFeed
end

-- Profession quality (reagent rank or crafted quality) of an item, as a chat
-- icon atlas and its tier. Different ranks of a reagent look the same otherwise.
local function GetProfessionQuality(itemInfo)
	if not C_TradeSkillUI or not C_TradeSkillUI.GetItemReagentQualityInfo then
		return
	end

	local info = C_TradeSkillUI.GetItemReagentQualityInfo(itemInfo)
		or (C_TradeSkillUI.GetItemCraftedQualityInfo and C_TradeSkillUI.GetItemCraftedQualityInfo(itemInfo))
	if info and info.iconChat then
		return info.iconChat, info.quality
	end
end

local function GetQualityColor(quality)
	local color = quality and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
	if color then
		return { color.r, color.g, color.b }
	end

	return COLOR_TEXT
end

----------------------------------------------------------------------------
-- Rows
----------------------------------------------------------------------------

local function Row_OnEnter(self)
	self.isHovered = true
	self.AnimOut:Stop()
	self:SetAlpha(1)
	if self.entry and self.entry.link then
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetHyperlink(self.entry.link)
		GameTooltip:Show()
	end
end

local function Row_OnLeave(self)
	self.isHovered = nil
	GameTooltip:Hide()
	if self.inUse then
		self.timerStart = GetTime()
		self.AnimOut:Play()
	end
end

local function Row_OnUpdate(self)
	if self.isHovered or not self.timerStart then
		return
	end

	local width = self.timerWidth * (1 - (GetTime() - self.timerStart) / self.timerDuration)
	if width > 0 then
		self.timer:SetWidth(width)
		self.timer:Show()
	else
		self.timer:Hide()
	end
end

-- Frame and regions without animations or events, the options preview builds
-- its example rows with this as well
function module:BuildRow(parent)
	local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	row:CreateBackdrop("Transparent")
	-- Colors are set for every entry (quality border), the ElvUI sweep must not undo them
	row.backdrop.ignoreUpdates = true
	WS:CreateBackdropShadow(row, true)

	local strip = row:CreateTexture(nil, "ARTWORK")
	strip:SetPoint("TOPLEFT", row.backdrop, "TOPLEFT", E.mult, -E.mult)
	strip:SetPoint("BOTTOMLEFT", row.backdrop, "BOTTOMLEFT", E.mult, E.mult)
	strip:SetWidth(STRIP_WIDTH)
	row.strip = strip

	local timer = row:CreateTexture(nil, "ARTWORK")
	timer:SetPoint("BOTTOMLEFT", strip, "BOTTOMRIGHT")
	timer:SetColorTexture(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3], 0.7)
	row.timer = timer

	local icon = row:CreateTexture(nil, "OVERLAY")
	icon:SetPoint("LEFT", row, "LEFT", STRIP_WIDTH + ICON_GAP, 0)
	icon:SetTexCoord(unpack(E.TexCoords))
	S:CreateBG(icon)
	row.icon = icon

	row.bump = row:CreateFontString(nil, "OVERLAY")
	row.bump:SetPoint("RIGHT", row, "RIGHT", -EDGE_GAP, 0)
	row.bump:SetTextColor(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3])

	row.count = row:CreateFontString(nil, "OVERLAY")
	row.count:SetJustifyH("RIGHT")

	row.name = row:CreateFontString(nil, "OVERLAY")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)

	-- Profession quality, placed before or after the name by LayoutRow
	row.quality = row:CreateTexture(nil, "OVERLAY")
	row.quality:Hide()

	-- The shine of epic loot runs inside the row only
	local clip = CreateFrame("Frame", nil, row)
	clip:SetAllPoints(row)
	clip:SetClipsChildren(true)
	local shine = clip:CreateTexture(nil, "OVERLAY")
	shine:SetColorTexture(1, 1, 1, 1)
	shine:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.18))
	shine:SetWidth(SHINE_WIDTH)
	shine:SetPoint("TOP", clip, "TOP")
	shine:SetPoint("BOTTOM", clip, "BOTTOM")
	shine:SetPoint("RIGHT", clip, "LEFT")
	shine:Hide()
	local shineAnim = shine:CreateAnimationGroup()
	local shineMove = shineAnim:CreateAnimation("Translation")
	shineMove:SetDuration(SHINE_DURATION)
	shineMove:SetSmoothing("OUT")
	shineAnim:SetScript("OnPlay", function()
		shine:Show()
	end)
	shineAnim:SetScript("OnFinished", function()
		shine:Hide()
	end)
	shineAnim.move = shineMove
	row.shine = shine
	row.shineAnim = shineAnim

	return row
end

-- Size, fonts and content of a row, shared with the options preview
function module:LayoutRow(row, entry)
	local db = GetDB()
	local height = db.rowHeight

	row:SetSize(db.width, height)
	row.icon:SetSize(height - ICON_INSET * 2, height - ICON_INSET * 2)
	F.SetFontFamilyWithDB(row.name, db.font)
	F.SetFontFamilyWithDB(row.count, db.font)
	F.SetFontFamilyWithDB(row.bump, db.font)

	local color = entry.color or COLOR_TEXT
	row.strip:SetColorTexture(color[1], color[2], color[3], 1)
	row.icon:SetTexture(entry.icon)
	row.name:SetText(entry.name or "")
	row.name:SetTextColor(unpack(entry.nameColor or color))

	row.count:SetText(entry.countText or "")
	row.count:SetTextColor(unpack(entry.countColor or COLOR_TEXT))

	row.bump:SetText(entry.bumpText or "")
	row.bump:SetShown(entry.bumpText ~= nil)
	row.count:ClearAllPoints()
	if entry.bumpText then
		row.count:SetPoint("RIGHT", row.bump, "LEFT", -4, 0)
	else
		row.count:SetPoint("RIGHT", row, "RIGHT", -EDGE_GAP, 0)
	end

	self:LayoutName(row, entry)

	local bg = E.media.backdropfadecolor
	row.backdrop:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
	if entry.quality and entry.quality >= EPIC_QUALITY then
		row.backdrop:SetBackdropBorderColor(color[1], color[2], color[3], 1)
	else
		row.backdrop:SetBackdropBorderColor(unpack(E.media.bordercolor))
	end

	row.timerWidth = db.width - STRIP_WIDTH - E.mult * 2
	row.timer:SetHeight(db.timerHeight > 0 and db.timerHeight or 1)
	row.timer:SetAlpha(db.timerHeight > 0 and 1 or 0)
end

-- Name and profession quality icon: before the name, or right behind its text.
-- Behind it, the name is cut to the room left, so a long name keeps the icon.
function module:LayoutName(row, entry)
	local db = GetDB()
	local name, quality = row.name, row.quality
	local atlas = db.qualityIcon ~= "NONE" and entry.qualityAtlas
	local iconSize = db.rowHeight - ICON_INSET * 2

	name:ClearAllPoints()
	-- A width from an earlier "after" layout would hold against the anchors
	name:SetWidth(0)
	quality:ClearAllPoints()
	if not atlas then
		quality:Hide()
		name:SetPoint("LEFT", row.icon, "RIGHT", ICON_GAP, 0)
		name:SetPoint("RIGHT", row.count, "LEFT", -NAME_GAP, 0)
		return
	end

	local _, fontSize = name:GetFont()
	local size = (fontSize or db.font.size) + QUALITY_EXTRA
	quality:SetAtlas(atlas)
	quality:SetSize(size, size)
	quality:Show()

	if db.qualityIcon == "BEFORE" then
		quality:SetPoint("LEFT", row.icon, "RIGHT", ICON_GAP, 0)
		name:SetPoint("LEFT", quality, "RIGHT", QUALITY_GAP, 0)
		name:SetPoint("RIGHT", row.count, "LEFT", -NAME_GAP, 0)
		return
	end

	-- Room right of the name: the count and the bump texts with their gaps
	local right = EDGE_GAP + row.count:GetUnboundedStringWidth()
	if entry.bumpText then
		right = right + 4 + row.bump:GetUnboundedStringWidth()
	end
	local room = db.width - STRIP_WIDTH - ICON_GAP - iconSize - ICON_GAP - right - NAME_GAP - QUALITY_GAP - size
	name:SetPoint("LEFT", row.icon, "RIGHT", ICON_GAP, 0)
	name:SetWidth(min(ceil(name:GetUnboundedStringWidth()) + 1, room > 1 and room or 1))
	quality:SetPoint("LEFT", name, "RIGHT", QUALITY_GAP, 0)
end

local function ReleaseRow(row)
	for i = #active, 1, -1 do
		if active[i] == row then
			tremove(active, i)
		end
	end

	row.inUse = nil
	row.entry = nil
	row.timerStart = nil
	row.AnimIn:Stop()
	row.AnimOut:Stop()
	row.shineAnim:Stop()
	row:Hide()
	tinsert(pool, row)

	module:LayoutRows()
end

local function AcquireRow()
	local row = tremove(pool)
	if row then
		return row
	end

	row = module:BuildRow(anchorFrame)
	row:SetFrameStrata("MEDIUM")
	row:Hide()

	-- Slides in from the right: played in reverse, from the offset back to its spot
	local animIn = row:CreateAnimationGroup()
	local inAlpha = animIn:CreateAnimation("Alpha")
	inAlpha:SetFromAlpha(1)
	inAlpha:SetToAlpha(0)
	inAlpha:SetDuration(ANIM_IN)
	local inMove = animIn:CreateAnimation("Translation")
	inMove:SetOffset(SLIDE_OFFSET, 0)
	inMove:SetDuration(ANIM_IN)
	inMove:SetSmoothing("IN")
	row.AnimIn = animIn

	local animOut = row:CreateAnimationGroup()
	local outAlpha = animOut:CreateAnimation("Alpha")
	outAlpha:SetFromAlpha(1)
	outAlpha:SetToAlpha(0)
	outAlpha:SetDuration(ANIM_OUT)
	animOut:SetToFinalAlpha(true)
	animOut.alpha = outAlpha
	animOut:SetScript("OnFinished", function()
		ReleaseRow(row)
	end)
	row.AnimOut = animOut

	-- Hover for the item tooltip, clicks go through to the world
	row:SetMouseMotionEnabled(true)
	row:SetMouseClickEnabled(false)
	row:SetScript("OnUpdate", Row_OnUpdate)
	row:SetScript("OnEnter", Row_OnEnter)
	row:SetScript("OnLeave", Row_OnLeave)

	return row
end

-- Newest row next to the anchor, older ones further out
function module:LayoutRows()
	if not anchorFrame then
		return
	end

	local db = GetDB()
	-- Above the chat there is only room upwards
	local up = db.position == "AUTO" or db.growDirection ~= "DOWN"
	local step = db.rowHeight + db.spacing

	for i, row in ipairs(active) do
		local offset = (#active - i) * step
		row:ClearAllPoints()
		if up then
			row:SetPoint("BOTTOMRIGHT", anchorFrame, "BOTTOMRIGHT", 0, offset)
		else
			row:SetPoint("TOPRIGHT", anchorFrame, "TOPRIGHT", 0, -offset)
		end
	end
end

local function StartTimer(row)
	local db = GetDB()
	row.timerDuration = db.duration
	row.timerStart = GetTime()
	row.AnimOut.alpha:SetStartDelay(db.duration)
	row.AnimOut:Stop()
	if not row.isHovered then
		row.AnimOut:Play()
	end
end

local function FindRow(key)
	for _, row in ipairs(active) do
		if row.entry and row.entry.key == key then
			return row
		end
	end
end

-- entry: key, icon, name, color, quality, link and an update function that
-- fills the count texts from the running totals (entry.total, entry.last)
function module:AddEntry(entry)
	if not anchorFrame then
		return
	end

	local row = FindRow(entry.key)
	if row then
		local old = row.entry
		old.total = (old.total or 0) + (entry.total or 0)
		old.last = entry.total
		old.level = entry.level or old.level
		if old.update then
			old.update(old, true)
		end
		self:LayoutRow(row, old)
		StartTimer(row)
		return
	end

	-- A count-up whose row already ran out has nothing to show on its own
	if not entry.update then
		return
	end

	local db = GetDB()
	while #active >= db.maxRows do
		ReleaseRow(active[1])
	end

	if entry.update then
		entry.update(entry, false)
	end

	row = AcquireRow()
	row.entry = entry
	row.inUse = true
	self:LayoutRow(row, entry)
	tinsert(active, row)
	self:LayoutRows()

	row:SetAlpha(1)
	row:Show()
	row.AnimIn:Play(true)
	StartTimer(row)

	if entry.quality and entry.quality >= EPIC_QUALITY then
		row.shineAnim.move:SetOffset(db.width + SHINE_WIDTH * 2, 0)
		row.shineAnim:Play()
	end
end

----------------------------------------------------------------------------
-- Entries
----------------------------------------------------------------------------

local function UpdateItemEntry(entry, merged)
	entry.countText = entry.total > 1 and format("x%d", entry.total) or entry.itemLevelText
	entry.countColor = entry.total > 1 and COLOR_TEXT or COLOR_MUTED
	entry.bumpText = merged and entry.last and format("+%d", entry.last) or nil
end

local function UpdateMoneyEntry(entry)
	entry.name = GetMoneyString(entry.total, true)
	entry.countText = nil
	entry.bumpText = nil
end

local function UpdateCurrencyEntry(entry)
	entry.countText = format("+%s", BreakUpLargeNumbers(entry.total))
	entry.bumpText = nil
end

local function UpdateSkillEntry(entry, merged)
	entry.countText = tostring(entry.level)
	entry.total = entry.total or 0
	entry.bumpText = merged and entry.total > 0 and format("+%d", entry.total) or nil
end

function module:AddItem(link, quantity)
	local db = GetDB()
	if not db.items or not link or E:IsSecretValue(link) then
		return
	end

	local itemID = C_Item.GetItemInfoInstant(link)
	if not itemID then
		return
	end

	local item = Item:CreateFromItemLink(link)
	if item:IsItemEmpty() then
		return
	end

	item:ContinueOnItemLoad(function()
		local quality = item:GetItemQuality() or 1
		if quality < (GetDB().minQuality or 0) then
			return
		end

		local qualityAtlas, professionQuality = GetProfessionQuality(link)

		local itemLevelText
		if C_Item.IsEquippableItem(link) then
			local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
			-- Weapons and armor only, a bag or a tabard has no level worth showing
			if classID == Enum.ItemClass.Weapon or classID == Enum.ItemClass.Armor then
				local level = item:GetCurrentItemLevel()
				itemLevelText = level and level > 1 and tostring(level) or nil
			end
		end

		module:AddEntry({
			-- Crafted gear shares its item ID across qualities, each gets its own row
			key = "item:" .. itemID .. ":" .. (professionQuality or 0),
			link = link,
			icon = item:GetItemIcon(),
			name = item:GetItemName(),
			quality = quality,
			color = GetQualityColor(quality),
			qualityAtlas = qualityAtlas,
			total = quantity or 1,
			itemLevelText = itemLevelText,
			update = UpdateItemEntry,
		})
	end)
end

function module:AddMoney(amount)
	if not GetDB().money or not amount or amount <= 0 then
		return
	end

	self:AddEntry({
		key = "money",
		icon = MONEY_ICON,
		color = COLOR_MONEY,
		nameColor = COLOR_TEXT,
		total = amount,
		update = UpdateMoneyEntry,
	})
end

-- Blizzard's internal tracking currencies ("EVERGREEN Delves - Tracker ...") count
-- progress in the background and mean nothing to the player. They have no real icon
-- (none, or the question mark placeholder) and often an internal name tag.
local function IsTrackerCurrency(info)
	local icon = info.iconFileID
	if not icon or icon == 0 or icon == QUESTION_MARK_ICON then
		return true
	end

	local name = info.name
	-- Internal tags: "[DNT]" (do not translate), a leading all caps word like "EVERGREEN "
	-- or a leading patch version like "11.0 Delves - System - Season ..." (these carry a real icon)
	return strfind(name, "[DNT]", 1, true) ~= nil
		or strfind(name, "^%u%u%u+ ") ~= nil
		or strfind(name, "^%d+%.%d+ ") ~= nil
end

function module:AddCurrency(currencyID, amount)
	if not GetDB().currency or not currencyID or not amount or amount <= 0 then
		return
	end

	local info = C_CurrencyInfo.GetCurrencyInfo(currencyID)
	-- Hidden tracking currencies are never discovered
	if not info or not info.name or info.name == "" or info.isHeader or not info.discovered then
		Debug("currency skipped", currencyID, info and info.name)
		return
	end

	if IsTrackerCurrency(info) then
		Debug("tracker currency skipped", currencyID, info.name, info.iconFileID)
		return
	end

	local color = GetQualityColor(info.quality)
	self:AddEntry({
		key = "currency:" .. currencyID,
		icon = info.iconFileID,
		name = info.name,
		color = color,
		total = amount,
		update = UpdateCurrencyEntry,
	})
end

-- A profession's icon, matched by name ("Khaz Algar Tailoring" holds "Tailoring")
local function GetSkillIcon(skillName)
	if not GetProfessions then
		return SKILL_ICON
	end

	for _, index in pairs({ GetProfessions() }) do
		if index then
			local name, icon = GetProfessionInfo(index)
			if name and icon and (skillName == name or skillName:find(name, 1, true)) then
				return icon
			end
		end
	end

	return SKILL_ICON
end

function module:AddSkill(skillName, level)
	if not GetDB().skills or not skillName or not level then
		return
	end

	local key = "skill:" .. skillName
	local row = FindRow(key)
	local gain = row and row.entry.level and level - row.entry.level or 0

	self:AddEntry({
		key = key,
		icon = GetSkillIcon(skillName),
		name = skillName,
		color = COLOR_SKILL,
		nameColor = COLOR_TEXT,
		level = level,
		total = gain,
		update = UpdateSkillEntry,
	})
end

----------------------------------------------------------------------------
-- Chat lines
----------------------------------------------------------------------------

-- A format string of the game as a whole-line pattern. Holes become captures,
-- positional ones (%1$s) too, since some languages put the count first.
local function ToPattern(formatString)
	-- Holes become markers first, so escaping the rest leaves them alone
	local pattern = gsub(formatString, "%%%d?%$?s", "\001")
	pattern = gsub(pattern, "%%%d?%$?d", "\002")
	pattern = gsub(pattern, "([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1")
	pattern = gsub(pattern, "\001", "(.+)")
	pattern = gsub(pattern, "\002", "(%%d+)")
	return "^" .. pattern .. "$"
end

-- self: whether the line is plain looting, which the loot window may have shown already
local LOOT_FORMATS = {
	{ "LOOT_ITEM_SELF_MULTIPLE", true },
	{ "LOOT_ITEM_SELF", true },
	{ "LOOT_ITEM_PUSHED_SELF_MULTIPLE" },
	{ "LOOT_ITEM_PUSHED_SELF" },
	{ "LOOT_ITEM_CREATED_SELF_MULTIPLE" },
	{ "LOOT_ITEM_CREATED_SELF" },
	{ "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE" },
	{ "LOOT_ITEM_BONUS_ROLL_SELF" },
}

local function BuildPatterns()
	chatPatterns = {}
	for _, info in ipairs(LOOT_FORMATS) do
		local formatString = _G[info[1]]
		if type(formatString) == "string" then
			tinsert(chatPatterns, { pattern = ToPattern(formatString), fromLoot = info[2] })
		end
	end

	skillPatterns = {}
	for _, name in ipairs({ "SKILL_RANK_UP", "ERR_SKILL_UP_SI" }) do
		local formatString = _G[name]
		if type(formatString) == "string" then
			tinsert(skillPatterns, ToPattern(formatString))
		end
	end
end

-- The link and the count from captures in any order
local function SplitCaptures(a, b)
	if tonumber(a) and not tonumber(b) then
		return b, tonumber(a)
	end

	return a, tonumber(b)
end

-- A loot window item already showed, its chat line is skipped once
local function ConsumeLootedFromWindow(itemID, quantity)
	local seen = lootedFromWindow[itemID]
	if not seen or seen.expires < GetTime() then
		lootedFromWindow[itemID] = nil
		return false
	end

	seen.count = seen.count - quantity
	if seen.count <= 0 then
		lootedFromWindow[itemID] = nil
	end

	return true
end

local function OnChatLoot(text)
	if not text or E:IsSecretValue(text) then
		return
	end

	for _, info in ipairs(chatPatterns) do
		local a, b = text:match(info.pattern)
		if a then
			local link, quantity = SplitCaptures(a, b)
			quantity = quantity or 1
			local itemID = C_Item.GetItemInfoInstant(link)
			if itemID and info.fromLoot and ConsumeLootedFromWindow(itemID, quantity) then
				return
			end

			module:AddItem(link, quantity)
			return
		end
	end
end

local function OnChatSkill(text)
	if not text or E:IsSecretValue(text) then
		return
	end

	for _, pattern in ipairs(skillPatterns) do
		local a, b = text:match(pattern)
		if a then
			local name, level = SplitCaptures(a, b)
			module:AddSkill(name, level)
			return
		end
	end
end

----------------------------------------------------------------------------
-- Loot window, money and currencies
----------------------------------------------------------------------------

local function OnLootOpened()
	wipe(lootSlots)
	local itemType = Enum.LootSlotType and Enum.LootSlotType.Item or 1
	for slot = 1, GetNumLootItems() do
		if GetLootSlotType(slot) == itemType then
			local link = GetLootSlotLink(slot)
			local _, _, quantity, _, _, locked = GetLootSlotInfo(slot)
			if link and not E:IsSecretValue(link) and not E:IsSecretValue(quantity) then
				lootSlots[slot] = { link = link, quantity = quantity or 1, locked = locked }
			end
		end
	end
end

local function OnLootSlotCleared(slot)
	local info = slot and lootSlots[slot]
	lootSlots[slot] = nil
	-- Locked items go to a roll, the won roll comes as a chat line
	if not info or info.locked then
		return
	end

	local itemID = C_Item.GetItemInfoInstant(info.link)
	if itemID then
		local seen = lootedFromWindow[itemID]
		lootedFromWindow[itemID] = {
			count = (seen and seen.expires >= GetTime() and seen.count or 0) + info.quantity,
			expires = GetTime() + CHAT_MATCH_WINDOW,
		}
	end

	module:AddItem(info.link, info.quantity)
end

local function UpdateExcludedInteraction()
	excludedInteraction = next(openInteractions) ~= nil
end

local excludedTypes
local function GetExcludedTypes()
	if not excludedTypes then
		excludedTypes = {}
		local types = Enum.PlayerInteractionType or {}
		for _, name in ipairs(MONEY_EXCLUDED_INTERACTIONS) do
			if types[name] then
				excludedTypes[types[name]] = true
			end
		end
	end

	return excludedTypes
end

local function OnMoneyChanged()
	local money = GetMoney()
	if not money or E:IsSecretValue(money) then
		return
	end

	local gain = lastMoney and money - lastMoney or 0
	lastMoney = money
	if gain > 0 and not excludedInteraction then
		module:AddMoney(gain)
	end
end

local function OnCurrencyChanged(currencyID, _, change)
	if not currencyID or not change or E:IsSecretValue(currencyID) or E:IsSecretValue(change) then
		return
	end

	if change > 0 then
		module:AddCurrency(currencyID, change)
	end
end

local HANDLERS = {
	CHAT_MSG_LOOT = function(text)
		OnChatLoot(text)
	end,
	CHAT_MSG_SKILL = function(text)
		OnChatSkill(text)
	end,
	LOOT_OPENED = OnLootOpened,
	LOOT_SLOT_CLEARED = OnLootSlotCleared,
	LOOT_CLOSED = function()
		wipe(lootSlots)
	end,
	PLAYER_MONEY = OnMoneyChanged,
	-- No gains across a loading screen, the next change counts from here
	PLAYER_ENTERING_WORLD = function()
		lastMoney = GetMoney()
		module:QueuePosition()
	end,
	GROUP_ROSTER_UPDATE = function()
		module:QueuePosition()
	end,
	PLAYER_REGEN_ENABLED = function()
		module:QueuePosition()
	end,
	UI_SCALE_CHANGED = function()
		module:QueuePosition()
	end,
	DISPLAY_SIZE_CHANGED = function()
		module:QueuePosition()
	end,
	CURRENCY_DISPLAY_UPDATE = OnCurrencyChanged,
	PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(interactionType)
		if GetExcludedTypes()[interactionType] then
			openInteractions[interactionType] = true
			UpdateExcludedInteraction()
		end
	end,
	PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(interactionType)
		if openInteractions[interactionType] then
			openInteractions[interactionType] = nil
			UpdateExcludedInteraction()
			-- Money from the closing trade can land right after the window closed
			lastMoney = GetMoney()
		end
	end,
}

-- Which events each source needs
local SOURCE_EVENTS = {
	items = { "CHAT_MSG_LOOT", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED" },
	money = {
		"PLAYER_MONEY",
		"PLAYER_ENTERING_WORLD",
		"PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
		"PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
	},
	currency = { "CURRENCY_DISPLAY_UPDATE" },
	skills = { "CHAT_MSG_SKILL" },
}

local POSITION_EVENTS = {
	"PLAYER_ENTERING_WORLD",
	"GROUP_ROSTER_UPDATE",
	"PLAYER_REGEN_ENABLED",
	"UI_SCALE_CHANGED",
	"DISPLAY_SIZE_CHANGED",
}

----------------------------------------------------------------------------
-- Automatic position: above the left chat, or above group frames on it
----------------------------------------------------------------------------

local AUTO_GAP = 6
local AUTO_FALLBACK = { "BOTTOMLEFT", 10, 230 }
-- How far below the chat's top a group frame may start and still count as on it
local AUTO_OVERLAP_TOLERANCE = 4

local positionQueued
local hookedFrames = {}

-- A frame's edges in E.UIParent units
local function GetRect(frame)
	local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
	if not left or not top then
		return
	end

	local scale = frame:GetEffectiveScale() / E.UIParent:GetEffectiveScale()
	return left * scale, right * scale, bottom * scale, top * scale
end

-- Highest top of the shown unit buttons in a header that sit above the chat
local function GetGroupTop(header, chatLeft, chatRight, chatTop, highest)
	local groups = header.groups and #header.groups > 0 and header.groups or { header }
	for _, group in ipairs(groups) do
		if group:IsVisible() then
			for _, child in ipairs({ group:GetChildren() }) do
				if child:IsVisible() and child.unit then
					local left, right, bottom, top = GetRect(child)
					if
						left
						and right > chatLeft
						and left < chatRight
						and bottom >= chatTop - AUTO_OVERLAP_TOLERANCE
						and top > highest
					then
						highest = top
					end
				end
			end
		end
	end

	return highest
end

function module:UpdatePosition()
	positionQueued = nil
	if not anchorFrame or GetDB().position ~= "AUTO" then
		return
	end

	local chat = _G.LeftChatPanel
	local chatLeft, chatRight, chatBottom, chatTop
	if chat then
		chatLeft, chatRight, chatBottom, chatTop = GetRect(chat)
	end

	anchorFrame:ClearAllPoints()
	if not chatLeft then
		anchorFrame:SetPoint(AUTO_FALLBACK[1], E.UIParent, AUTO_FALLBACK[1], AUTO_FALLBACK[2], AUTO_FALLBACK[3])
		return
	end

	-- A hidden chat panel leaves its space free
	local top = chat:IsShown() and chatTop or chatBottom
	local UF = E:GetModule("UnitFrames", true)
	if UF and UF.headers then
		for _, header in pairs(UF.headers) do
			if header:IsVisible() then
				top = GetGroupTop(header, chatLeft, chatRight, top, top)
			end
		end
	end

	anchorFrame:SetPoint("BOTTOMLEFT", E.UIParent, "BOTTOMLEFT", chatLeft, top + AUTO_GAP)
end

-- Group frames update their buttons right after the event, so this waits a moment
function module:QueuePosition()
	if positionQueued or not anchorFrame or GetDB().position ~= "AUTO" then
		return
	end

	positionQueued = true
	After(0.2, function()
		module:UpdatePosition()
	end)
end

local function QueuePosition()
	module:QueuePosition()
end

local function HookFrame(frame)
	if frame and not hookedFrames[frame] then
		hookedFrames[frame] = true
		frame:HookScript("OnShow", QueuePosition)
		frame:HookScript("OnHide", QueuePosition)
	end
end

local function HookGroupHeaders()
	local UF = E:GetModule("UnitFrames", true)
	if not UF or not UF.headers then
		return
	end

	for _, header in pairs(UF.headers) do
		HookFrame(header)
		for _, group in ipairs(header.groups or {}) do
			HookFrame(group)
		end
	end
end

-- Once, the first time the automatic position is used
function module:SetupAutoPosition()
	if self.autoPositionSetup then
		return
	end
	self.autoPositionSetup = true

	HookGroupHeaders()
	local chat = _G.LeftChatPanel
	if chat then
		HookFrame(chat)
		chat:HookScript("OnSizeChanged", QueuePosition)
	end

	-- Moved chat or group frames, and headers made or rebuilt by ElvUI
	hooksecurefunc(E, "SaveMoverPosition", QueuePosition)
	local UF = E:GetModule("UnitFrames", true)
	if UF and UF.CreateAndUpdateHeaderGroup then
		hooksecurefunc(UF, "CreateAndUpdateHeaderGroup", function()
			HookGroupHeaders()
			QueuePosition()
		end)
	end
end

-- Hands the frame to the mover or takes it back for the automatic position
function module:ApplyPositionMode()
	if not anchorFrame then
		return
	end

	if GetDB().position == "AUTO" then
		E:DisableMover("MER_LootFeedMover")
		self:SetupAutoPosition()
		self:UpdatePosition()
	else
		E:EnableMover("MER_LootFeedMover")
		anchorFrame:ClearAllPoints()
		anchorFrame:SetPoint("BOTTOMRIGHT", anchorFrame.mover, "BOTTOMRIGHT", 0, 0)
	end
end

----------------------------------------------------------------------------
-- Test and setup
----------------------------------------------------------------------------

local TEST_ITEMS = {
	{ id = 2589, quantity = 3 }, -- Linen Cloth
	{ id = 210931, quantity = 4 }, -- Bismuth rank 2, for the profession quality icon
	{ id = 210932, quantity = 2 }, -- Bismuth rank 3
	{ id = 6948, quantity = 1 }, -- Hearthstone
	{ id = 19019, quantity = 1 }, -- Thunderfury, a legendary for the shine
}

function module:Test()
	if not anchorFrame then
		return
	end

	local db = GetDB()
	local delay = 0
	local function Later(func)
		After(delay, func)
		delay = delay + 0.4
	end

	-- The first own profession, else a stand-in name
	local skillName = L["Tailoring"]
	local first = GetProfessions and GetProfessions()
	if first then
		skillName = GetProfessionInfo(first) or skillName
	end

	for _, info in ipairs(TEST_ITEMS) do
		Later(function()
			local item = Item:CreateFromItemID(info.id)
			item:ContinueOnItemLoad(function()
				-- Bypasses the item toggle and the quality filter, a test shows everything
				local quality = item:GetItemQuality() or 1
				module:AddEntry({
					key = "test:item:" .. info.id,
					link = item:GetItemLink(),
					icon = item:GetItemIcon(),
					name = item:GetItemName(),
					quality = quality,
					color = GetQualityColor(quality),
					qualityAtlas = GetProfessionQuality(info.id),
					total = info.quantity,
					update = UpdateItemEntry,
				})
			end)
		end)
	end

	Later(function()
		module:AddEntry({
			key = "test:money",
			icon = MONEY_ICON,
			color = COLOR_MONEY,
			nameColor = COLOR_TEXT,
			total = 124805,
			update = UpdateMoneyEntry,
		})
	end)

	local currency = C_CurrencyInfo.GetBackpackCurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo(1)
	if currency and currency.currencyTypesID then
		Later(function()
			module:AddEntry({
				key = "test:currency",
				icon = currency.iconFileID,
				name = currency.name,
				color = GetQualityColor(C_CurrencyInfo.GetCurrencyInfo(currency.currencyTypesID).quality),
				total = 15,
				update = UpdateCurrencyEntry,
			})
		end)
	end

	Later(function()
		module:AddEntry({
			key = "test:skill",
			icon = GetSkillIcon(skillName),
			name = skillName,
			color = COLOR_SKILL,
			nameColor = COLOR_TEXT,
			level = 87,
			total = 0,
			update = UpdateSkillEntry,
		})
	end)

	-- A second batch of the first item counts it up
	Later(function()
		local info = TEST_ITEMS[1]
		local item = Item:CreateFromItemID(info.id)
		item:ContinueOnItemLoad(function()
			module:AddEntry({ key = "test:item:" .. info.id, total = 2 })
		end)
	end)

	Debug("test", db.maxRows, db.duration)
end

-- Removes every row, e.g. after a setting that changes their size
function module:ClearRows()
	for i = #active, 1, -1 do
		ReleaseRow(active[i])
	end
end

function module:UpdateEvents()
	if not eventFrame then
		return
	end

	local db = GetDB()
	eventFrame:UnregisterAllEvents()
	if not db.enable then
		return
	end

	for source, events in pairs(SOURCE_EVENTS) do
		if db[source] then
			for _, event in ipairs(events) do
				eventFrame:RegisterEvent(event)
			end
		end
	end

	-- Group frames come and go with the group, the automatic position follows them
	if db.position == "AUTO" then
		for _, event in ipairs(POSITION_EVENTS) do
			eventFrame:RegisterEvent(event)
		end
	end

	-- Before the login the money can still read 0, PLAYER_ENTERING_WORLD sets it then
	lastMoney = IsLoggedIn() and GetMoney() or nil
end

-- Called by the options after any setting changed
function module:SettingsUpdate()
	if not anchorFrame then
		return
	end

	local db = GetDB()
	anchorFrame:Size(db.width, db.rowHeight)
	for _, row in ipairs(active) do
		self:LayoutRow(row, row.entry)
	end
	self:ApplyPositionMode()
	self:LayoutRows()
	self:UpdateEvents()
end

function module:Initialize()
	local db = GetDB()
	if not db.enable then
		return
	end

	BuildPatterns()

	anchorFrame = CreateFrame("Frame", nil, E.UIParent)
	anchorFrame:Size(db.width, db.rowHeight)
	anchorFrame:Point("BOTTOMRIGHT", E.UIParent, "BOTTOMRIGHT", -10, 230)
	E:CreateMover(
		anchorFrame,
		"MER_LootFeedMover",
		MER.Title .. L["Loot Feed"],
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		nil,
		"mui,modules,lootFeed"
	)

	eventFrame = CreateFrame("Frame")
	eventFrame:SetScript("OnEvent", function(_, event, ...)
		local handler = HANDLERS[event]
		if handler then
			handler(...)
		end
	end)

	self:ApplyPositionMode()
	self:UpdateEvents()
end

function module:ProfileUpdate()
	if anchorFrame then
		self:ClearRows()
		self:SettingsUpdate()
	end
end

MER:RegisterModule(module:GetName())
