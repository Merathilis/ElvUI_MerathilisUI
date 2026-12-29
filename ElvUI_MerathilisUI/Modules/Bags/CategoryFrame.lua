local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BagCategories") ---@class BagCategories
local B = E:GetModule("Bags")
local TT = E:GetModule("Tooltip")
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")
local EM = MER:GetModule("MER_EquipManager") ---@class EquipmentManager

local _G = _G
local ipairs, pairs = ipairs, pairs
local tinsert, tremove, wipe = tinsert, tremove, wipe
local tsort = table.sort
local floor, ceil = math.floor, math.ceil
local format = format
local strmatch, strlower = strmatch, strlower
local IsShiftKeyDown = IsShiftKeyDown
local IsControlKeyDown = IsControlKeyDown
local IsAltKeyDown = IsAltKeyDown
local IsModifiedClick = IsModifiedClick
local HandleModifiedItemClick = HandleModifiedItemClick
local CursorHasItem = CursorHasItem
local GetCursorInfo = GetCursorInfo
local ClearCursor = ClearCursor

local CreateFrame = CreateFrame
local CreateAnimationGroup = CreateAnimationGroup
local CreateAtlasMarkup = CreateAtlasMarkup
local GetExpansionDisplayInfo = GetExpansionDisplayInfo
local GetMoney = GetMoney
-- Bundled instead of one upvalue each: this file's main chunk is close to
-- Lua's hard limit of 200 locals per function, and going over it makes the
-- whole file fail to compile.
local BankAPI = {
	Close = (C_Bank and C_Bank.CloseBankFrame) or CloseBankFrame,
	FetchPurchasedTabData = C_Bank and C_Bank.FetchPurchasedBankTabData,
	AutoDeposit = C_Bank and C_Bank.AutoDepositItemsIntoBank,
	CanView = C_Bank and C_Bank.CanViewBank,
	FetchNumPurchasedTabs = C_Bank and C_Bank.FetchNumPurchasedBankTabs,
	CanPurchaseTab = C_Bank and C_Bank.CanPurchaseBankTab,
}
local CHARACTER_BANK_TYPE = (Enum.BankType and Enum.BankType.Character) or 0
local WARBAND_BANK_TYPE = (Enum.BankType and Enum.BankType.Account) or 2

local C_Container_GetContainerNumSlots = C_Container.GetContainerNumSlots
local C_Container_GetContainerItemInfo = C_Container.GetContainerItemInfo
local C_Container_GetContainerItemCooldown = C_Container.GetContainerItemCooldown
local C_Container_GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo
local C_Container_SetItemSearch = C_Container.SetItemSearch
local C_Container_PickupContainerItem = C_Container.PickupContainerItem
-- Same reason as BankAPI above: bundled to stay clear of the 200-local
-- limit. The per-item C_Container calls below stay plain upvalues.
local API = {
	IsNewItem = C_NewItems.IsNewItem,
	RemoveNewItem = C_NewItems.RemoveNewItem,
	GetItemInfoInstant = C_Item.GetItemInfoInstant,
	GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo,
	GetItemInfo = C_Item.GetItemInfo,
	IsEquippableItem = C_Item.IsEquippableItem,
	IsBoundToAccountUntilEquip = C_Item.IsBoundToAccountUntilEquip,
	IsItemBindToAccount = C_Item.IsItemBindToAccount,
	GetBagItemTooltip = C_TooltipInfo.GetBagItem,
	GetItemGUID = C_Item.GetItemGUID,
}
local C_MerchantFrame_SellAllJunkItems = C_MerchantFrame.SellAllJunkItems

local BAG_IDS = { 0, 1, 2, 3, 4 }
if module.ReagentContainer and module.ReagentContainer < math.huge then
	tinsert(BAG_IDS, module.ReagentContainer)
end
module.BAG_IDS = BAG_IDS

-- WoW Forever's keyring (CategoryClassifier.lua). Kept out of BAG_IDS: it
-- only holds keys, so it stays out of the free slot count, the "Move to Bag"
-- targets and the junk sweep - it only joins the bags whose items are shown.
-- Stored on the module instead of a local, see the 200-locals note above.
if module.KeyringContainer then
	module.BAG_IDS_WITH_KEYRING = { unpack(BAG_IDS) }
	tinsert(module.BAG_IDS_WITH_KEYRING, module.KeyringContainer)
end

-- The bags whose items the bag frame lists
function module:GetShownBagIDs()
	return module:IsKeyringShown() and module.BAG_IDS_WITH_KEYRING or BAG_IDS
end

local FRAME_NAME = "MER_BagCategoriesFrame"
local SLOT_NAME_PREFIX = "MER_BagCategoriesSlot"
local BANK_FRAME_NAME = "MER_BankCategoriesFrame"
local HEADER_PADDING = 6
local COLLAPSED_SIDEBAR_WIDTH = 50
local VIEW_MODE_ROW_HEIGHT = 24

-- The sidebar scrollbar sits in the same spot collapsed or expanded, inside
-- the sidebar's right border. The collapsed width is sized so the icon
-- column (4 + 4 + 16px) still fits left of it; a smaller inset while
-- collapsed pushed the bar half across the sidebar edge.
local SIDEBAR_SCROLLBAR_INSET = 24
local function GetSidebarChildWidth(sidebarWidth)
	return sidebarWidth - SIDEBAR_SCROLLBAR_INSET - 6
end
module.SIDEBAR_SCROLLBAR_INSET = SIDEBAR_SCROLLBAR_INSET
module.GetSidebarChildWidth = GetSidebarChildWidth

-- Exposed so BankFrame.lua can build its own frame/slot names consistently.
module.BANK_FRAME_NAME = BANK_FRAME_NAME

-- Same restriction ElvUI's own item level display uses: only equippable gear
-- (Armor covers trinkets/rings/necks too) above Common quality.
local ITEMCLASS_ARMOR = Enum.ItemClass.Armor
local ITEMCLASS_WEAPON = Enum.ItemClass.Weapon
local ITEMQUALITY_COMMON = Enum.ItemQuality.Common

local ITEMBIND_ON_EQUIP = Enum.ItemBind.OnEquip or 2
local ITEMBIND_TO_BNET_ACCOUNT = Enum.ItemBind.ToBnetAccount or 8
local ITEMBIND_TO_BNET_ACCOUNT_UNTIL_EQUIPPED = Enum.ItemBind.ToBnetAccountUntilEquipped or 9

local BIND_TEXT = {
	[Enum.ItemBind.OnAcquire or 1] = L["BoP"],
	[Enum.ItemBind.OnEquip or 2] = L["BoE"],
	[Enum.ItemBind.OnUse or 3] = L["BoU"],
	[Enum.ItemBind.ToBnetAccount or 8] = L["BoA"],
}

-- Same equip-location whitelist ElvUI's own bags use (B.IsEquipmentSlot) to
-- gate the Pawn upgrade-arrow check to actual gear slots.
local IS_EQUIPMENT_SLOT = {
	INVTYPE_HEAD = true,
	INVTYPE_NECK = true,
	INVTYPE_SHOULDER = true,
	INVTYPE_BODY = true,
	INVTYPE_CHEST = true,
	INVTYPE_WAIST = true,
	INVTYPE_LEGS = true,
	INVTYPE_FEET = true,
	INVTYPE_WRIST = true,
	INVTYPE_HAND = true,
	INVTYPE_FINGER = true,
	INVTYPE_TRINKET = true,
	INVTYPE_WEAPON = true,
	INVTYPE_SHIELD = true,
	INVTYPE_RANGED = true,
	INVTYPE_CLOAK = true,
	INVTYPE_2HWEAPON = true,
	INVTYPE_TABARD = true,
	INVTYPE_ROBE = true,
	INVTYPE_WEAPONMAINHAND = true,
	INVTYPE_WEAPONOFFHAND = true,
	INVTYPE_HOLDABLE = true,
	INVTYPE_THROWN = true,
	INVTYPE_RANGEDRIGHT = true,
}

-- Same tooltip-scan approach EquipManager.lua uses for ElvUI's own bags
-- (GetContainerItemEquipmentSetInfo is still unreliable) - matches a
-- localized "Equipment Set: <name>" tooltip line.
local MATCH_EQUIPMENT_SETS = EQUIPMENT_SETS:gsub("%-", "%%-"):gsub("%%s", "(.-)")

-- Small inward nudge so slot-overlay text (Count/ItemLevel/BindType) doesn't
-- sit flush against the icon border, keyed by the anchor point it's set to.
local ANCHOR_OFFSETS = {
	TOPLEFT = { 2, -2 },
	TOP = { 0, -2 },
	TOPRIGHT = { -2, -2 },
	LEFT = { 2, 0 },
	CENTER = { 0, 0 },
	RIGHT = { -2, 0 },
	BOTTOMLEFT = { 2, 2 },
	BOTTOM = { 0, 2 },
	BOTTOMRIGHT = { -2, 2 },
}

local function PositionSlotText(fs, point)
	local offset = ANCHOR_OFFSETS[point] or ANCHOR_OFFSETS.BOTTOMRIGHT
	fs:ClearAllPoints()
	fs:Point(point, offset[1], offset[2])
end

-- Font and position of a slot text, only written when the options (or the UI scale) changed:
-- every rebuild runs through all slots. The font path is compared as well, a font can be
-- registered by another addon after the first paint. A module field like SetSlotAttribute below:
-- this file is at the 200 locals limit of Lua 5.1.
function module.StyleSlotText(fs, font)
	local path = E.Libs.LSM:Fetch("font", font.name)
	if
		fs.merFont == path
		and fs.merFontSize == font.size
		and fs.merFontStyle == font.style
		and fs.merFontPosition == font.position
		and fs.merFontScale == E.mult
	then
		return
	end
	fs.merFont, fs.merFontSize, fs.merFontStyle = path, font.size, font.style
	fs.merFontPosition, fs.merFontScale = font.position, E.mult

	fs:FontTemplate(font.name, font.size, font.style)
	PositionSlotText(fs, font.position)
end

-- Writing a secure attribute runs the button's attribute scripts, reading it does not. Compared
-- with the button itself, the click handlers change these attributes for single clicks.
function module.SetSlotAttribute(btn, name, value)
	if btn:GetAttribute(name) ~= value then
		btn:SetAttribute(name, value)
	end
end

-- ElvUI's own Container_OnHide -> BagFrameHidden clears every item's "new"
-- flag (NewItemGlowSlotSwitch -> C_NewItems.RemoveNewItem) whenever
-- B.BagFrame hides - which we do on every single open of our own frame, so
-- Recent Items would always come up empty. Snapshot which items are new
-- right before that happens and fall back to it in CollectItems.
local newItemSnapshot = {}

-- Clears/resets only the keys for this bagIDList (bagID*1000+slotID keys
-- never collide between the 0-5 bag range and the 6-11 bank range), instead
-- of wiping the whole table - bag and bank snapshots happen independently
-- (leaving the bank, then later closing bags, shouldn't erase each other's
-- Recent Items data).
local function SnapshotNewItemsForBags(bagIDList)
	for _, bagID in ipairs(bagIDList) do
		local numSlots = C_Container_GetContainerNumSlots(bagID)
		for slotID = 1, numSlots do
			local key = bagID * 1000 + slotID
			newItemSnapshot[key] = API.IsNewItem(bagID, slotID) or nil
		end
	end
end

-- Recent Items tracks item IDs, not bag/slot positions: a slot-based list
-- follows the slot, so sorting the bags moved the "recent" marks onto
-- whatever item happened to land there. Newest last, capped at
-- db.recentLimit (oldest drops out first).
local recentItems, recentOrder = {}, {}

local function TrimRecentItems()
	local limit = module.db and module.db.recentLimit or 20
	while #recentOrder > limit do
		local oldest = tremove(recentOrder, 1)
		recentItems[oldest] = nil
	end
end

-- "New Items Only": an item that was already in the bags at the last pass
-- (more of a stack you carry, spilling into a fresh slot) does not count as
-- recent. Gear, mailbox and trade arrivals always do; traded items can land
-- just after TRADE_CLOSED, so that grace lasts one pass. Kept as module
-- fields: this file is at the 200 locals limit of Lua 5.1.
do
	local carried, nextCarried = {}, {}

	-- Runs after each bag pass, so the next pass judges against this one
	function module.UpdateCarriedItems()
		module.recentTradeArrival = nil
		if not (module.db and module.db.recentNewOnly) then
			if module.carriedSeeded then
				wipe(carried)
				module.carriedSeeded = nil
			end
			return
		end

		wipe(nextCarried)
		for _, bagID in ipairs(BAG_IDS) do
			for slotID = 1, C_Container_GetContainerNumSlots(bagID) do
				local itemID = C_Container.GetContainerItemID(bagID, slotID)
				if itemID then
					nextCarried[itemID] = true
				end
			end
		end
		carried, nextCarried = nextCarried, carried
		module.carriedSeeded = true
	end

	function module.WasCarriedBefore(itemID)
		if not (module.carriedSeeded and carried[itemID] and module.db.recentNewOnly) then
			return false
		end

		local panels = module.openItemPanels
		if (panels and (panels.mail or panels.trade)) or module.recentTradeArrival then
			return false
		end

		local maxStack = C_Item.GetItemMaxStackSizeByID(itemID)
		return (maxStack and maxStack > 1) or false
	end
end

local function MarkItemRecent(itemID)
	if not itemID or recentItems[itemID] or module.WasCarriedBefore(itemID) then
		return
	end

	recentItems[itemID] = true
	tinsert(recentOrder, itemID)
	TrimRecentItems()
end

function module:IsRecentItem(itemID)
	return (itemID and recentItems[itemID]) or false
end

module.TrimRecentItems = TrimRecentItems

function module:ClearRecentItems()
	wipe(recentItems)
	wipe(recentOrder)
end

local function SnapshotNewItems()
	SnapshotNewItemsForBags(module:GetShownBagIDs())
end

local function SnapshotBankNewItems()
	SnapshotNewItemsForBags(module.BankBagIDs)
	SnapshotNewItemsForBags(module.WarbandBagIDs)
end

-- B.BagFrame:Hide() for real is exactly what we want here - it makes the
-- whole subtree (every child button/slot) unreachable and invisible in one
-- step, and correctly flips IsShown() to false for anything elsewhere that
-- checks "is the bag frame actually open" (see below for why that matters).
-- The one thing we must avoid is its OnHide handler (Container_OnHide)
-- actually running: it calls CloseBackpack()/CloseBag() as a side effect,
-- which resets the native "bags are open" state ElvUI's own toggle handlers
-- read on the next press of the bag keybind - since our frame is what's
-- actually open at that point, that reset made every subsequent press
-- decide to "open" again instead of alternating (the keybind stopped
-- closing anything). Fix: clear the OnHide script right before :Hide(),
-- restore it right after - a real close (B:CloseAllBags(), never routed
-- through this function) still runs Container_OnHide normally.
--
-- Two earlier attempts got this wrong by never actually calling :Hide():
-- SetAlpha(0)/EnableMouse(false) on the frame itself doesn't stop its
-- children from staying clickable (an invisible child button was eating
-- clicks meant for our own sidebar's collapse arrow), and moving the frame
-- off-screen instead fixed clicks but left IsShown() reporting true - which
-- broke anything that anchors itself to B.BagFrame while it's "open":
-- reported as tooltips (and apparently the Plumber addon's own frame)
-- pinning to the screen's left edge, traced to ElvUI's own "anchor tooltip
-- to bags" option (Tooltip.lua's GameTooltip_SetDefaultAnchor) anchoring
-- the global GameTooltip to B.BagFrame's position - which was real, just
-- sitting off-screen - once it saw IsShown() == true.
local function HideElvUIBagFrame()
	if B.BagFrame and B.BagFrame:IsShown() then
		SnapshotNewItems()

		local onHide = B.BagFrame:GetScript("OnHide")
		B.BagFrame:SetScript("OnHide", nil)
		B.BagFrame:Hide()
		B.BagFrame:SetScript("OnHide", onHide)
	end
end

-- Same technique as HideElvUIBagFrame above, doubly important here: ElvUI's
-- shared Container_OnHide handler calls BankAPI.Close() as a side effect
-- for any frame with isBank=true, which would immediately end the real
-- server-side bank interaction if it ran for real - suppressing OnHide
-- around the :Hide() call avoids that while still getting a real, correct
-- IsShown() == false. module:OnFrameHidden() is responsible for actually
-- closing the bank via BankAPI.Close() when appropriate.
local function HideElvUIBankFrame()
	if B.BankFrame and B.BankFrame:IsShown() then
		SnapshotBankNewItems()

		local onHide = B.BankFrame:GetScript("OnHide")
		B.BankFrame:SetScript("OnHide", nil)
		B.BankFrame:Hide()
		B.BankFrame:SetScript("OnHide", onHide)
	end
end

-- ElvUI's "Anchor Tooltip to Bags" option (Options > ElvUI > Tooltip) only
-- knows about B.BagFrame - since that's now always hidden while our frame is
-- up (see HideElvUIBagFrame above), ElvUI's own default-anchor logic falls
-- through to its generic screen-quadrant fallback instead, which is what
-- was reported as tooltips popping up in the middle of the screen instead
-- of tucked above the bag window like ElvUI users are used to. Blizzard's
-- GameTooltip_SetDefaultAnchor is a plain global function called from all
-- over the place (unit frames, action bars, ElvUI's own bag frame, ...)
-- whenever something wants a tooltip positioned "wherever the user's
-- default is" rather than somewhere explicit - ElvUI itself hooks this same
-- global (see its Tooltip.lua) to layer its own anchor-to-bags/quadrant
-- logic on top of Blizzard's plain default. Hooking it here too (after
-- ElvUI's own hook already ran) lets us override its result with our own
-- frame as the anchor target, using the exact same math and the user's own
-- ElvUI tooltip settings, instead of duplicating that whole system.
--
-- Doesn't affect our own item-slot tooltips (Slot_OnEnter) - those call
-- GameTooltip:SetOwner(self, "ANCHOR_RIGHT") directly and never go through
-- this function at all.
function module:OnGameTooltipDefaultAnchor(tt)
	local db = TT.db
	if not tt or tt:IsForbidden() or not E.private.tooltip.enable or not db or db.cursorAnchor then
		return
	end

	-- Anchor wasn't left at the default by ElvUI's own hook (e.g. combat/
	-- action-bar visibility rules hid it, or something set an explicit
	-- anchor of its own) - leave it alone rather than second-guessing that.
	-- The gamepad radial passes a plain frame without GetAnchorType.
	if not tt.GetAnchorType or tt:GetAnchorType() ~= "ANCHOR_NONE" then
		return
	end

	local anchorBags = db.anchorToBags
	if not anchorBags or anchorBags == "DISABLED" then
		return
	end

	local anchorFrame = (module.frame and module.frame:IsShown() and module.frame)
		or (module.bankFrame and module.bankFrame:IsShown() and module.bankFrame)
	if not anchorFrame then
		return
	end

	tt:ClearAllPoints()
	tt:Point(E.InversePoints[anchorBags], anchorFrame, anchorBags, db.xOffset, db.yOffset)
end

-- Class-colored arrow on hover, the same treatment the title bar buttons,
-- the Recent Items "X" and the placeholder slots already get. Hooked, so
-- the tooltip scripts set up by the caller keep running.
function module.AddCollapseButtonHover(btn)
	local function Tint(r, g, b)
		for _, tex in ipairs({ btn:GetNormalTexture(), btn:GetPushedTexture() }) do
			if tex then
				tex:SetVertexColor(r, g, b)
			end
		end
	end

	btn:HookScript("OnEnter", function()
		local cc = E.myClassColor
		Tint(cc.r, cc.g, cc.b)
	end)
	btn:HookScript("OnLeave", function()
		Tint(1, 1, 1)
	end)
end

-- Expanded: top-right corner next to the "Categories" title. Collapsed: the
-- title is gone and the corner would leave the arrow dangling off to the
-- side, so it sits centered over the icon column (row inset 4 + icon inset
-- 4 + half the 16px icon) instead.
function module.PositionCollapseButton(f, collapsed)
	f.collapseButton:ClearAllPoints()
	if collapsed then
		f.collapseButton:Point("TOP", f.sidebar, "TOPLEFT", 16, -4)
	else
		f.collapseButton:Point("TOPRIGHT", f.sidebar, "TOPRIGHT", -2, -4)
	end
end

-- Softens the sidebar's right edge: a class-colored line that fades out
-- towards the top and bottom, plus a short shadow falling into the gap
-- towards the items. Shared by the bag and bank windows.
function module.AddSidebarEdge(sidebar)
	local cc = E.myClassColor

	local function Half(point, relPoint, fromAlpha, toAlpha)
		local tex = sidebar:CreateTexture(nil, "OVERLAY")
		tex:SetTexture(E.media.blankTex)
		tex:Width(1)
		tex:Point(point, sidebar, point, -1, point == "TOPRIGHT" and -1 or 1)
		tex:Point(relPoint, sidebar, "RIGHT", -1, 0)
		tex:SetGradient("VERTICAL", CreateColor(cc.r, cc.g, cc.b, fromAlpha), CreateColor(cc.r, cc.g, cc.b, toAlpha))
		return tex
	end
	-- VERTICAL gradients run bottom (first color) to top (second color).
	sidebar.edgeTop = Half("TOPRIGHT", "BOTTOMRIGHT", 0.6, 0)
	sidebar.edgeBottom = Half("BOTTOMRIGHT", "TOPRIGHT", 0, 0.6)

	sidebar.edgeShadow = sidebar:CreateTexture(nil, "BACKGROUND")
	sidebar.edgeShadow:SetTexture(E.media.blankTex)
	sidebar.edgeShadow:Width(6)
	sidebar.edgeShadow:Point("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
	sidebar.edgeShadow:Point("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 0, 0)
	sidebar.edgeShadow:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.35), CreateColor(0, 0, 0, 0))
end

-- Reskins a scrollbar to a thin, track-less thumb: HandleScrollBar's own
-- thumbX narrows the thumb via an inset (same technique as the options-page
-- scrollbar, Options/Widgets/ScrollBar.lua), and the separate track backdrop
-- it creates behind the thumb gets hidden outright instead of just inset.
-- ElvUI's own scrollbar skin re-applies its generic accent color
-- (E.media.rgbvaluecolor) on every SetMinMaxValues call (i.e. on every
-- content refresh) via its own ThumbStatus watcher - hook the same event
-- ourselves, after it runs, to recolor the thumb class-colored instead,
-- matching the rest of our class-colored accents (header divider,
-- placeholder "+", selected/pinned sidebar rows).
local function TintScrollThumb(scrollbar)
	if
		scrollbar.Thumb
		and scrollbar.Thumb.backdrop
		and scrollbar:IsEnabled()
		and select(2, scrollbar:GetMinMaxValues()) ~= 0
	then
		local cc = E.myClassColor
		scrollbar.Thumb.backdrop:SetBackdropColor(cc.r, cc.g, cc.b)
	end
end

local function SkinScrollBar(scrollbar)
	local ok = pcall(S.HandleScrollBar, S, scrollbar, nil, 4)
	if ok and scrollbar.backdrop then
		scrollbar.backdrop:Hide()
	end

	hooksecurefunc(scrollbar, "SetMinMaxValues", TintScrollThumb)
	TintScrollThumb(scrollbar)
end

-- Tints the title's "used / total" counter as the container fills up, so a
-- nearly-full bag is noticeable at a glance instead of only by reading numbers.
local function SetTitleCount(fontString, used, total, searchHits)
	-- While a search is active the counter reports the matches instead.
	if searchHits then
		local cc = E.myClassColor
		fontString:SetText(format(L["%d results"], searchHits))
		fontString:SetTextColor(cc.r, cc.g, cc.b)
		return
	end

	fontString:SetText(format("%d / %d %s", used, total, L["Items"]))

	local ratio = total > 0 and used / total or 0
	if ratio >= 0.95 then
		fontString:SetTextColor(1, 0.25, 0.25)
	elseif ratio >= 0.8 then
		fontString:SetTextColor(1, 0.82, 0.2)
	else
		fontString:SetTextColor(1, 1, 1)
	end
end

-- Thin fill-level bar just above the footer row, same warning thresholds as
-- the counter above (class color while there's room). Its own thin texture
-- can't take mouse input, so a slightly taller invisible frame over it carries
-- the explanatory tooltip.
local function FillBar_OnEnter(self)
	if GameTooltip:IsForbidden() then
		return
	end

	local used, total = self.used or 0, self.total or 0
	local percent = total > 0 and floor(used / total * 100 + 0.5) or 0

	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(L["Fill Level"], 1, 1, 1)
	GameTooltip:AddLine(format(L["%d of %d slots used (%d%%)"], used, total, percent), 0.8, 0.8, 0.8)
	GameTooltip:AddLine(format(L["%d free"], total - used), 0.6, 0.6, 0.6)
	GameTooltip:AddLine(L["Class color; turns yellow at 80% and red at 95%."], 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function CreateFillBar(f)
	f.fillBar = f.footer:CreateTexture(nil, "OVERLAY")
	f.fillBar:Height(2)
	f.fillBar:Point("TOPLEFT", f.footer, "TOPLEFT", 0, 3)

	f.fillBarHit = CreateFrame("Frame", nil, f.footer)
	f.fillBarHit:Height(6)
	f.fillBarHit:Point("TOPLEFT", f.footer, "TOPLEFT", 0, 5)
	f.fillBarHit:Point("TOPRIGHT", f.footer, "TOPRIGHT", 0, 5)
	f.fillBarHit:EnableMouse(true)
	f.fillBarHit:SetScript("OnEnter", FillBar_OnEnter)
	f.fillBarHit:SetScript("OnLeave", GameTooltip_Hide)
end

local function SetFillBar(f, used, total)
	f.fillBarHit.used, f.fillBarHit.total = used, total

	local ratio = total > 0 and used / total or 0
	local r, g, b
	if ratio >= 0.95 then
		r, g, b = 1, 0.25, 0.25
	elseif ratio >= 0.8 then
		r, g, b = 1, 0.82, 0.2
	else
		local cc = E.myClassColor
		r, g, b = cc.r, cc.g, cc.b
	end

	f.fillBar:SetColorTexture(r, g, b, 0.9)
	f.fillBar:SetWidth(math.max(1, f.footer:GetWidth() * ratio))
end

-- nil when no search is active. Relies on the native item-search filter
-- having just been applied by this refresh's item collection pass.
local function CountSearchHits(bagIDList)
	if not (module.searchText and module.searchText ~= "") then
		return nil
	end

	local hits = 0
	for _, bagID in ipairs(bagIDList) do
		for slotID = 1, C_Container_GetContainerNumSlots(bagID) do
			local info = C_Container_GetContainerItemInfo(bagID, slotID)
			if info and info.iconFileID and not module.IsSearchFiltered(info, bagID, slotID) then
				hits = hits + 1
			end
		end
	end
	return hits
end

-- Selected fixed sidebar rows (view-mode / bank tab rows) tint their label in
-- class color on top of the existing highlight bar.
function module.SetSelectedRowTextColor(row, isSelected)
	if isSelected then
		local cc = E.myClassColor
		row.text:SetTextColor(cc.r, cc.g, cc.b)
	else
		row.text:SetTextColor(1, 1, 1)
	end
end

local function SetCategoryIcon(tex, cat)
	if not tex or not cat then
		return
	end

	if cat.isAtlas then
		tex:SetAtlas(cat.icon)
		return
	end

	tex:SetTexture(cat.icon)

	-- Raw item icons (numeric fileID, or an "Interface\Icons\..." path) carry
	-- Blizzard's built-in border in their UVs and need cropping; ElvUI's own
	-- pre-cropped media textures already fill the full UV space.
	local icon = cat.icon
	local isRawItemIcon = type(icon) == "number" or (type(icon) == "string" and icon:find([[Icons\]], 1, true))
	if isRawItemIcon then
		tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		tex:SetTexCoord(0, 1, 0, 1)
	end
end

-------------------------------------------------------------------------------
--  Item slot buttons
-------------------------------------------------------------------------------
-- Native Blizzard/Pawn-style stack splitting: SetAttribute is only
-- combat-protected (safe to call from plain insecure code, just not during
-- combat), not restricted to hardware-event contexts, and PreClick runs
-- before the button's own secure type/item dispatch evaluates those
-- attributes for the SAME click - so nil-ing them here (and PostClick
-- restoring them) is the sanctioned way to stop a Shift+Right (or whatever
-- the user's Split Stack binding is) from also using/equipping the item.
local function Slot_SplitStack(self, split)
	if self.BagID and self.SlotID then
		C_Container.SplitContainerItem(self.BagID, self.SlotID, split)

		-- With "Merge Duplicate Stacks" the two halves would be shown as one
		-- slot again right away, as if nothing happened. Keep this item's
		-- stacks apart until the bags close (MergeDuplicateEntries).
		local mergeKey = module.GetItemMergeKey(self.itemLink)
		if mergeKey then
			module.unmergedLinks[mergeKey] = true
		end

		-- The category views show no empty bag slots, so there is nowhere
		-- to click the split-off part down - put it in a free slot right
		-- away instead of leaving it on the cursor. Retried a frame later
		-- in case the cursor isn't filled yet.
		local bagID = self.BagID
		if CursorHasItem() then
			module:PlaceCursorItemNear(bagID)
		else
			C_Timer.After(0, function()
				module:PlaceCursorItemNear(bagID)
			end)
		end
	end
end

-- Opens Blizzard's split dialog for a stackable slot (Shift+click, same as
-- Blizzard's own bags). Shared by the left- and right-click paths.
function module:OpenSplitStack(btn)
	if not btn.BagID or not btn.SlotID then
		return
	end

	local info = C_Container_GetContainerItemInfo(btn.BagID, btn.SlotID)
	if info and not info.isLocked and info.stackCount and info.stackCount > 1 then
		btn.SplitStack = Slot_SplitStack
		_G.StackSplitFrame:OpenStackSplitFrame(info.stackCount, btn, "BOTTOMRIGHT", "TOPRIGHT")
	end
end

-- Pin/Recent/category-assignment actions on a slot need to refresh whichever
-- top-level frame actually owns that slot (module.frame vs module.bankFrame)
-- - always refreshing the bag frame left the Bank frame's own Pinned count
-- stale until some unrelated BAG_UPDATE happened to catch it up, since a
-- bank item never appears in the bag frame's own Pinned section at all.
local function RefreshOwnerFrame(ownerFrame)
	if ownerFrame == module.bankFrame then
		module:RefreshBankCategoryFrame()
	else
		module:RefreshCategoryFrame()
	end
end

-- Mirrors the EXPANDITEM branch of Blizzard's
-- ContainerFrameItemButtonMixin:OnModifiedClick. A module method rather than
-- a file local, this file is close to Lua 5.1's 200-locals limit. Returns
-- true when one of the UIs opened.
function module:OpenExpandItem(bagID, slotID)
	if not bagID or not slotID then
		return false
	end

	local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
	if not C_Item.DoesItemExist(itemLocation) then
		return false
	end

	if C_AzeriteEmpoweredItem and OpenAzeriteEmpoweredItemUIFromItemLocation then
		if C_AzeriteEmpoweredItem.IsAzeriteEmpoweredItem(itemLocation) and C_Item.CanViewItemPowers(itemLocation) then
			OpenAzeriteEmpoweredItemUIFromItemLocation(itemLocation)
			return true
		end
	end

	if C_AzeriteItem and OpenAzeriteEssenceUIFromItemLocation then
		local heartItemLocation = C_AzeriteItem.FindActiveAzeriteItem()
		if heartItemLocation and heartItemLocation:IsEqualTo(itemLocation) then
			OpenAzeriteEssenceUIFromItemLocation(itemLocation)
			return true
		end
	end

	return C_Container.SocketContainerItem(bagID, slotID) and true or false
end

-- Mirrors the auction house branch of Blizzard's
-- ContainerFrameItemButtonMixin:OnClick: with the auction house open a plain
-- right-click puts the item into the sell tab instead of using it. That part
-- is plain Lua in Blizzard's bags and never reaches UseContainerItem, so our
-- secure "/use bag slot" macro doesn't cover it. Returns true when the auction
-- house took the item; the caller then has to suppress the secure dispatch,
-- which is why this stays out of the way in combat.
function module:SendItemToAuctionHouse(bagID, slotID)
	local auctionFrame = _G.AuctionHouseFrame
	if not bagID or not slotID or InCombatLockdown() then
		return false
	end

	if not auctionFrame or not auctionFrame:IsShown() or not auctionFrame.SetPostItem then
		return false
	end

	local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
	if not itemLocation:IsValid() then
		return false
	end

	-- Invalid items only go through on the listing pages, where the auction
	-- house shows its own error for them.
	local isValid = C_AuctionHouse.IsSellItemValid(itemLocation, false)
	if not isValid and not (auctionFrame.IsListingAuctions and auctionFrame:IsListingAuctions()) then
		return false
	end

	auctionFrame:SetPostItem(itemLocation)
	return true
end

-- Confirmation shared by the two refund cases below. The slot is checked
-- again by item GUID on accept, it may hold something else by then.
function module:ShowItemConfirm(text, bagID, slotID, onAccept)
	if not E.PopupDialogs.MER_BAGS_ITEM_CONFIRM then
		E.PopupDialogs.MER_BAGS_ITEM_CONFIRM = {
			text = "%s",
			button1 = _G.YES,
			button2 = _G.NO,
			OnAccept = function(_, data)
				local location = ItemLocation:CreateFromBagAndSlot(data.bagID, data.slotID)
				if C_Item.DoesItemExist(location) and C_Item.GetItemGUID(location) == data.guid then
					data.onAccept(data.bagID, data.slotID)
				end
			end,
			timeout = 0,
			hideOnEscape = 1,
		}
	end

	E:StaticPopup_Show("MER_BAGS_ITEM_CONFIRM", text, nil, {
		bagID = bagID,
		slotID = slotID,
		guid = C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bagID, slotID)),
		onAccept = onAccept,
	})
end

-- Mirrors ContainerFrame_GetExtendedPriceString: an item that can still be
-- refunded is not sold on right-click at a merchant, Blizzard's bags ask
-- first and then return it for its purchase price. Blizzard's own dialog
-- reads the slot from fields on MerchantFrame, which we must not write, hence
-- our own. Returns true when the dialog is up.
function module:ConfirmRefundSale(bagID, slotID)
	local info = C_Container.GetContainerItemPurchaseInfo(bagID, slotID, false)
	if not info or not info.refundSeconds then
		return false
	end

	local money, itemCount, currencyCount = info.money or 0, info.itemCount or 0, info.currencyCount or 0
	if money == 0 and itemCount == 0 and currencyCount == 0 then
		return false
	end

	local parts = {}
	if money > 0 then
		tinsert(parts, GetMoneyString(money))
	end

	for i = 1, itemCount do
		local item = C_Container.GetContainerItemPurchaseItem(bagID, slotID, i, false)
		if item and item.hyperlink then
			tinsert(parts, format(ITEM_QUANTITY_TEMPLATE, item.itemCount or 0, item.hyperlink))
		end
	end

	for i = 1, currencyCount do
		local currency = C_Container.GetContainerItemPurchaseCurrency(bagID, slotID, i, false)
		if currency and currency.name then
			local amount = format(CURRENCY_QUANTITY_TEMPLATE, currency.currencyCount or 0, currency.name)
			tinsert(parts, format("|T%s:0:0:0:-1|t %s", currency.iconFileID or 0, amount))
		end
	end

	local question = format(
		CONFIRM_REFUND_TOKEN_ITEM,
		table.concat(parts, ", "),
		info.hasEnchants and ("\n\n" .. CONFIRM_REFUND_ITEM_ENHANCEMENTS_LOST) or ""
	)
	local link = C_Container.GetContainerItemLink(bagID, slotID)

	module:ShowItemConfirm(link and (link .. "\n\n" .. question) or question, bagID, slotID, function(bag, slot)
		C_Container.ContainerRefundItemPurchase(bag, slot, false)
	end)

	return true
end

-- Blizzard's bags pass the bank they show to UseContainerItem, our secure
-- "/use bag slot" macro can't. With the Warband bank in view a right-click on
-- a bag item is therefore sent there from here, after the same "this ends the
-- refund period" question Blizzard asks. Items the Warband bank doesn't take
-- stay with the macro. Returns true when the click was handled.
function module:DepositToWarbandBank(btn)
	if
		not module.isBankOpen
		or btn.ownerFrame == module.bankFrame
		or not (C_Bank and C_Bank.IsItemAllowedInBankType and C_Bank.CanUseBank)
		or module:GetDisplayedBankType() ~= WARBAND_BANK_TYPE
		or not C_Bank.CanUseBank(WARBAND_BANK_TYPE)
	then
		return false
	end

	local bagID, slotID = btn.BagID, btn.SlotID
	local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
	if
		not C_Item.DoesItemExist(itemLocation) or not C_Bank.IsItemAllowedInBankType(WARBAND_BANK_TYPE, itemLocation)
	then
		return false
	end

	if C_Item.CanBeRefunded(itemLocation) then
		module:ShowItemConfirm(END_REFUND, bagID, slotID, function(bag, slot)
			C_Container.UseContainerItem(bag, slot, nil, WARBAND_BANK_TYPE, false)
		end)
	else
		C_Container.UseContainerItem(bagID, slotID, nil, WARBAND_BANK_TYPE, false)
	end

	return true
end

-- Shift+Right-click (AUTOLOOTTOGGLE) on a container opens it with auto loot
-- switched around. Blizzard's bags treat that as a plain click.
function module:IsLootToggleClick(btn)
	if not IsModifiedClick("AUTOLOOTTOGGLE") or not btn.BagID or not btn.SlotID then
		return false
	end

	local info = C_Container_GetContainerItemInfo(btn.BagID, btn.SlotID)
	return info and info.hasLoot or false
end

-- Everything Blizzard's bags do with a right-click in plain Lua, before or
-- instead of UseContainerItem (ContainerFrameItemButtonMixin:OnClick and
-- ContainerFrameItemButton_OnClick). Our secure "/use bag slot" macro skips
-- all of it, so it is decided here on the press. Returns true when the click
-- is taken care of and the macro must not run. Suppressing the macro takes
-- SetAttribute, so in combat only the socketing UI is left.
function module:TakeOverRightClick(btn)
	local bagID, slotID = btn.BagID, btn.SlotID
	if not bagID or not slotID then
		return false
	end

	if IsModifiedClick() and not module:IsLootToggleClick(btn) then
		if IsModifiedClick("EXPANDITEM") and module:OpenExpandItem(bagID, slotID) then
			return true
		end

		-- Split Stack and the bank's move menu have their own branches in
		-- Slot_OnClick
		if InCombatLockdown() or IsModifiedClick("SPLITSTACK") or (IsControlKeyDown() and module.isBankOpen) then
			return false
		end

		-- A modified click never uses the item: dress-up, chat link and the
		-- like, or nothing at all
		HandleModifiedItemClick(btn.itemLink, ItemLocation:CreateFromBagAndSlot(bagID, slotID))
		return true
	end

	if InCombatLockdown() then
		return false
	end

	local merchant = _G.MerchantFrame
	if merchant and merchant:IsShown() then
		-- Nothing is sold while the buyback tab is open
		return merchant.selectedTab == 2 or module:ConfirmRefundSale(bagID, slotID)
	end

	return module:SendItemToAuctionHouse(bagID, slotID) or module:DepositToWarbandBank(btn)
end

-- Right-click "use" needs real secure type/item attributes on a
-- SecureActionButtonTemplate button to avoid ADDON_ACTION_FORBIDDEN (see
-- UpdateSlotVisual); a plain overlay on top to carry Left/Middle separately
-- didn't work (an unregistered click type doesn't fall through to the frame
-- below, it's just swallowed), so everything lives on one button. PreClick
-- handles our own Left/Middle logic; RightButton falls through untouched to
-- the button's native OnClick, which dispatches the secure type/item
-- attributes (needs the RightButtonDown click phase registered too, see
-- CreateSlotButton).
local function Slot_OnClick(self, mouseButton, down)
	-- LeftButtonDown is registered only for spell targeting (see below):
	-- the secure action may fire on the down phase (ActionButtonUseKeyDown),
	-- so the "/use" macro has to be in place by then. Every other left-click
	-- keeps being handled once, on release.
	if mouseButton == "LeftButton" and down then
		if
			not InCombatLockdown()
			and self.BagID
			and self.SlotID
			and not IsModifiedClick()
			and (SpellCanTargetItem() or SpellCanTargetItemID() or module.QuickActionSpellFor(self))
		then
			-- A spell is waiting for an item target (Disenchant, Milling,
			-- Prospecting, enchant scrolls, armor kits...). Blizzard's own
			-- bags answer that with UseContainerItem(bag, slot), which is
			-- protected - so hand this click to the secure button as a
			-- "/use bag slot" macro. The "item" action can't do it: it equips
			-- gear rather than targeting it. Stays set until the release
			-- below, since the secure action fires on down OR up depending
			-- on the player's key-down setting.
			self:SetAttribute("type1", "macro")
			-- Quick Actions mode casts its spell first (unless one already waits),
			-- the /use then targets the item with it
			local spellName = not (SpellCanTargetItem() or SpellCanTargetItemID()) and module.QuickActionSpellName(self)
			local cast = spellName and format("/cast %s\n", spellName) or ""
			self:SetAttribute("macrotext1", format("%s/use %d %d", cast, self.BagID, self.SlotID))
			self.pendingTargetClick = true
		elseif self.pendingTargetClick and not InCombatLockdown() then
			-- Left over from a targeting press that was released somewhere
			-- else: drop it now, before this plain click's secure dispatch
			-- could run the stale "/use" and use or equip the item.
			self:SetAttribute("type1", nil)
			self:SetAttribute("macrotext1", nil)
			self.pendingTargetClick = nil
		end
		return
	end

	if mouseButton == "LeftButton" and self.pendingTargetClick then
		self.pendingTargetClick = nil
		C_Timer.After(0, function()
			if not InCombatLockdown() then
				self:SetAttribute("type1", nil)
				self:SetAttribute("macrotext1", nil)
			end
		end)
		return
	end

	-- Junk mark mode (title bar button, JunkMarker.lua): a plain left-click
	-- marks or unmarks the item instead of picking it up.
	if mouseButton == "LeftButton" and module.junkMarkMode and not IsModifiedClick() and not CursorHasItem() then
		module:ToggleJunkMarkForSlot(self.BagID, self.SlotID)
		RefreshOwnerFrame(self.ownerFrame)
		return
	end

	-- Shift+Right-click (EXPANDITEM) opens the socketing UI, or the Azerite
	-- trait/essence UI, the same way Blizzard's bags do. Checked before Split
	-- Stack, which shares the Shift modifier by default; only an item that
	-- actually opened one of those UIs swallows the click. Right-click runs
	-- through here on both the down and the up phase: the UI is opened on
	-- down, the secure dispatch is suppressed on both, as either may fire it.
	--
	-- The other right-clicks Blizzard's bags answer without using the item
	-- take the same route, see module:TakeOverRightClick.
	local expandClick = self.pendingExpandClick
	if mouseButton == "RightButton" and not down then
		self.pendingExpandClick = nil
	end

	if
		mouseButton == "RightButton"
		and ((not down and expandClick) or (down and not CursorHasItem() and module:TakeOverRightClick(self)))
	then
		if down then
			self.pendingExpandClick = true
		end

		if not InCombatLockdown() then
			self:SetAttribute("*type2", nil)

			C_Timer.After(0, function()
				if not InCombatLockdown() then
					self:SetAttribute("*type2", "macro")
				end
			end)
		end

		return
	end

	-- Right button here; the left button goes through the chat-link check
	-- first (see below). IsModifiedClick("SPLITSTACK") only checks the held
	-- modifier key, not which mouse button - matched unconditionally it
	-- swallowed Shift+Left-click links and Shift+Middle-click assigns.
	if
		mouseButton == "RightButton"
		and IsModifiedClick("SPLITSTACK")
		and not CursorHasItem()
		and not module:IsLootToggleClick(self)
	then
		if not InCombatLockdown() then
			self:SetAttribute("*type2", nil)

			-- Restored via a deferred call instead of a PostClick script -
			-- merely having a PostClick handler on this button appears to
			-- disturb the native secure dispatch's own timing for a *plain*
			-- right-click (equips instead of selling at a merchant), even
			-- when that handler is a no-op for that click.
			C_Timer.After(0, function()
				if not InCombatLockdown() then
					self:SetAttribute("*type2", "macro")
				end
			end)
		end

		module:OpenSplitStack(self)

		return
	end

	if mouseButton == "LeftButton" then
		if IsModifiedClick() then
			-- Same order as Blizzard's own bags: a chat link (only when a
			-- chat edit box is open), dress-up and the like win; otherwise
			-- Shift+click splits the stack.
			local itemLocation = self.BagID
				and self.SlotID
				and ItemLocation:CreateFromBagAndSlot(self.BagID, self.SlotID)
			if
				not HandleModifiedItemClick(self.itemLink, itemLocation)
				and IsModifiedClick("SPLITSTACK")
				and not CursorHasItem()
			then
				module:OpenSplitStack(self)
			end
		elseif self.BagID and self.SlotID then
			C_Container_PickupContainerItem(self.BagID, self.SlotID)
		end
	elseif mouseButton == "MiddleButton" then
		if IsShiftKeyDown() then
			module:OpenAssignMenu(self)
		else
			module:TogglePinned(self.itemID)
			RefreshOwnerFrame(self.ownerFrame)
		end
	elseif mouseButton == "RightButton" then
		-- Ctrl+Right-click while the bank is open offers a "move to a specific
		-- tab/bag" picker (a plain right-click also deposits/withdraws, but
		-- always into the first free slot - this is for when the destination
		-- matters). Cursor must be empty (nothing to pick a destination for
		-- otherwise); same attribute suppression as the Split Stack case, so
		-- the secure dispatch doesn't deposit the item instead of just
		-- opening the menu.
		if IsControlKeyDown() and not CursorHasItem() and module.isBankOpen and self.BagID and self.SlotID then
			if not InCombatLockdown() then
				self:SetAttribute("*type2", nil)

				C_Timer.After(0, function()
					if not InCombatLockdown() then
						self:SetAttribute("*type2", "macro")
					end
				end)
			end

			module:OpenMoveMenu(self)
			return
		end

		-- Nothing else to do: a plain right-click is dispatched by the
		-- secure "/use bag slot" macro (see UpdateSlotVisual), which goes
		-- through C_Container.UseContainerItem and therefore already sells
		-- at a merchant and deposits/withdraws at an open bank on its own.
	end
end

-- Manual item order, one list of item IDs per section key (category, group
-- or Pinned Items), set by alt-dragging a slot onto another one. Items with
-- no stored position keep their normal order behind the ones that have one,
-- so picking up something new never reshuffles what the user arranged.
function module:GetItemOrder(sectionKey)
	local db = module.db
	return sectionKey and db.itemOrder and db.itemOrder[sectionKey] or nil
end

function module:ClearItemOrder(sectionKey)
	local db = module.db
	if db.itemOrder then
		db.itemOrder[sectionKey] = nil
	end
end

local function ApplyItemOrder(sectionKey, items)
	local order = module:GetItemOrder(sectionKey)
	if not order or #items < 2 then
		return items
	end

	local position = {}
	for index, itemID in ipairs(order) do
		position[itemID] = index
	end

	local decorated = {}
	for index, entry in ipairs(items) do
		tinsert(decorated, {
			entry = entry,
			position = position[entry.itemID] or (#order + index),
			index = index,
		})
	end

	tsort(decorated, function(a, b)
		if a.position == b.position then
			return a.index < b.index
		end
		return a.position < b.position
	end)

	local sorted = {}
	for _, item in ipairs(decorated) do
		tinsert(sorted, item.entry)
	end

	return sorted
end

-- Alt-drag reorder: seeds the stored list from what is on screen, then moves
-- the dragged item in front of the one it was dropped on.
local function MoveItemInOrder(sectionKey, items, draggedID, targetID)
	if not sectionKey or not draggedID or not targetID or draggedID == targetID then
		return
	end

	local db = module.db
	db.itemOrder = db.itemOrder or {}

	local order = db.itemOrder[sectionKey]
	if not order then
		order = {}
		local seen = {}
		for _, entry in ipairs(items) do
			if entry.itemID and not seen[entry.itemID] then
				seen[entry.itemID] = true
				tinsert(order, entry.itemID)
			end
		end
		db.itemOrder[sectionKey] = order
	end

	for index, itemID in ipairs(order) do
		if itemID == draggedID then
			tremove(order, index)
			break
		end
	end

	for index, itemID in ipairs(order) do
		if itemID == targetID then
			tinsert(order, index, draggedID)
			return
		end
	end

	tinsert(order, draggedID)
end

local function Slot_OnDrag(self)
	-- Alt held: rearrange the view instead of physically moving the item.
	-- Deliberately a raw IsAltKeyDown() and not IsModifiedClick(): there is
	-- no Blizzard click binding for "reorder", and a binding check would
	-- also report true for whatever else the player put on Alt. Ours runs
	-- first, so an Alt-drag in our frame always reorders - the tooltip says
	-- so while Alt is held.
	-- Only inside a section that has a stable identity to store an order
	-- under (orderKey is nil for the bag views and All Items).
	if IsAltKeyDown() and self.orderKey and self.itemID then
		module.draggingOrderKey = self.orderKey
		module.draggingOrderItemID = self.itemID
		module.dragHoverOrderItemID = nil
		self:SetAlpha(0.4)
		return
	end

	if self.BagID and self.SlotID and not module.junkMarkMode then
		C_Container_PickupContainerItem(self.BagID, self.SlotID)
	end
end

local function Slot_OnDragStop(self)
	if not module.draggingOrderKey then
		return
	end

	self:SetAlpha(1)

	local sectionKey = module.draggingOrderKey
	local draggedID = module.draggingOrderItemID
	local targetID = module.dragHoverOrderItemID
	module.draggingOrderKey = nil
	module.draggingOrderItemID = nil
	module.dragHoverOrderItemID = nil

	if draggedID and targetID then
		MoveItemInOrder(
			sectionKey,
			module.orderedSectionItems and module.orderedSectionItems[sectionKey],
			draggedID,
			targetID
		)
		RefreshOwnerFrame(self.ownerFrame)
	end
end

-- Replicates the one bit of ContainerFrameItemButtonMixin:OnUpdate() we
-- actually want (the vendor "sell" cursor on hover) without calling the
-- mixin itself - it resolves bag/slot via self:GetBagID()/self:GetID(),
-- which read from a one-frame-per-bag hierarchy our pooled buttons don't
-- have, so it silently uses wrong data if invoked directly (see CreateSlotButton).
local function Slot_UpdateCursor(self)
	if SpellIsTargeting and SpellIsTargeting() then
		return
	end

	if
		_G.MerchantFrame
		and _G.MerchantFrame:IsShown()
		and _G.MerchantFrame.selectedTab == 1
		and self.BagID
		and self.SlotID
	then
		C_Container.ShowContainerSellCursor(self.BagID, self.SlotID)
	else
		ResetCursor()
	end
end

local function Slot_OnEnter(self)
	-- The window holds the secure slots, so its level is protected in combat too
	if self.ownerFrame and not InCombatLockdown() then
		self.ownerFrame:SetFrameLevel(self.ownerFrame:GetFrameLevel())
	end

	if self.BagID and self.SlotID and not GameTooltip:IsForbidden() then
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetBagItem(self.BagID, self.SlotID)
		if module.isBankOpen then
			GameTooltip:AddLine(L["Ctrl+Right-click to move to a specific tab/bag"], 0.6, 0.6, 0.6)
		end

		-- Shown on every item of a reorderable section, not just while Alt
		-- is held: the feature is invisible otherwise, and the hint is where
		-- people look when they wonder why an item sits where it sits.
		if self.orderKey then
			GameTooltip:AddLine(
				L["Alt+Drag onto another item to move it there. Items stay in their bag slots."],
				0.6,
				0.6,
				0.6
			)
		end

		GameTooltip:Show()
	end

	Slot_UpdateCursor(self)

	if module.draggingOrderKey and self.orderKey == module.draggingOrderKey then
		module.dragHoverOrderItemID = self.itemID
	end

	-- Blizzard's own bags drop an item's "new" state as soon as you hover
	-- its slot (ContainerFrameItemButtonMixin:OnUpdate), so do the same -
	-- glow and badge only mark what you haven't looked at yet. The Recent
	-- Items list is tracked separately by item ID and stays put.
	if self.BagID and self.SlotID and self.newItemGlow and self.newItemGlow:IsShown() then
		API.RemoveNewItem(self.BagID, self.SlotID)
		newItemSnapshot[self.BagID * 1000 + self.SlotID] = nil
		self.newItemGlow:Hide()
		if self.newBadge then
			self.newBadge:Hide()
		end
	end
end

local function Slot_OnLeave(self)
	if module.draggingOrderKey and self and module.dragHoverOrderItemID == self.itemID then
		module.dragHoverOrderItemID = nil
	end

	if not GameTooltip:IsForbidden() then
		GameTooltip:Hide()
	end

	if not (SpellIsTargeting and SpellIsTargeting()) then
		ResetCursor()
	end
end

-- Drives the pulsing "new item" glow, same technique as ElvUI's own bags
-- (one shared fade animation per top-level frame, alternating its target
-- alpha between 0 and 1 on every finish instead of a one-shot fade).
local function NewItemGlowOnFinished(self)
	self:SetChange(self:GetChange() == 1 and 0 or 1)
end

-- Bag and Bank/Warband are two independent top-level frames that can both be
-- shown at once (opening the bank auto-shows the bags too, see OnBankOpened),
-- so their pooled slot/header/sub-header/sidebar-row objects can't share one
-- set of tables - two refreshes on the same event tick would otherwise fight
-- over (and visually corrupt) the same recycled buttons. CreateSlotPoolFor
-- (and its Header/SubHeader/Sidebar counterparts below) each produce one
-- independent, closure-owned pool instead, parented/named per the frame that
-- owns them (see CreatePoolSet's bagPools/bankPools instantiation).
-- Darkens item slots with the button's own search overlay (the same dark
-- tint ElvUI's bags use): all of them while a sort settles, and everything
-- outside the hovered bag while hovering the bag bar. SetAlpha isn't an
-- option here - ItemButtonMixin overrides it and would re-show the Blizzard
-- IconBorder we hide. Bag frame only, since both triggers are bag-only.
local slotPools = {}

-- True when Blizzard's item-context system says this slot can't take part
-- in whatever is waiting for an item right now: Disenchant/Milling/
-- Prospecting and other spells with an item condition, enchant scrolls,
-- the scrapper, item upgrades... Blizzard's own bags dim exactly these via
-- ItemButtonUtil, so we ask the same function instead of guessing per spell.
--
-- Disenchant, Milling and Prospecting report no item context at all
-- (confirmed live: GetItemContext() nil, TargetSpellChecksItemCondition()
-- false while the Disenchant cursor is up), so those get their own checks,
-- keyed by the spell that owns the targeting cursor (GetPendingTargetSpellCheck).
local TargetSpellChecks = {
	-- Disenchant: uncommon to epic weapons, armor (minus cosmetics) and
	-- profession gear.
	[13262] = function(bagID, slotID)
		local info = C_Container_GetContainerItemInfo(bagID, slotID)
		if not info or not info.hyperlink or not info.quality then
			return false
		end
		if info.quality < Enum.ItemQuality.Uncommon or info.quality > Enum.ItemQuality.Epic then
			return false
		end

		local _, _, _, _, _, classID, subClassID = API.GetItemInfoInstant(info.hyperlink)
		if classID == Enum.ItemClass.Weapon then
			return true
		elseif classID == Enum.ItemClass.Armor then
			return subClassID ~= Enum.ItemArmorSubclass.Cosmetic
		elseif classID == Enum.ItemClass.Profession then
			return API.IsEquippableItem(info.hyperlink)
		end

		return false
	end,
}

-- Milling and Prospecting: the item's own tooltip says "Millable" /
-- "Prospectable", and both need a stack of at least five.
do
	local function TooltipCheck(globalStringName)
		return function(bagID, slotID)
			local label = _G[globalStringName]
			local info = C_Container_GetContainerItemInfo(bagID, slotID)
			if not label or not info or (info.stackCount or 0) < 5 then
				return false
			end

			local data = API.GetBagItemTooltip(bagID, slotID)
			for _, line in ipairs(data and data.lines or {}) do
				if line.leftText == label then
					return true
				end
			end

			return false
		end
	end
	TargetSpellChecks[51005] = TooltipCheck("ITEM_MILLABLE")
	TargetSpellChecks[31252] = TooltipCheck("ITEM_PROSPECTABLE")
end
module.TargetSpellChecks = TargetSpellChecks

-- Windows Blizzard's item context leaves out (it already covers the bank and
-- the guild bank): while one of them is open, the items it would refuse get
-- the same dim. Each check returns true when the item can go in. Bag window
-- only - the bank window's items aren't handed to these panels from there.
do
	local PanelItemChecks = {
		-- Mail, Send tab only: bound items can't be mailed, apart from Warbound
		-- ones, which can still go to the account's own characters.
		mail = function(location, info)
			if not info.isBound then
				return true
			end
			if C_Item.IsBoundToAccountUntilEquip(location) then
				return true
			end
			return C_Bank and Enum.BankType and C_Bank.IsItemAllowedInBankType(Enum.BankType.Account, location) or false
		end,
		-- Vendor: items without a sell price, unless still refundable
		merchant = function(location, info)
			return not info.hasNoValue or C_Item.CanBeRefunded(location)
		end,
	}
	if C_AuctionHouse and C_AuctionHouse.IsSellItemValid then
		PanelItemChecks.auction = function(location)
			return C_AuctionHouse.IsSellItemValid(location, false) and true or false
		end
	end

	-- Which check applies right now; the auction house and the vendor can't be
	-- open together with the mailbox, but go by priority anyway.
	function module.GetPanelItemCheck()
		if not module.db or not module.db.effects.panelContextDim then
			return
		end

		local panels = module.openItemPanels
		if panels.auction and PanelItemChecks.auction then
			return PanelItemChecks.auction
		elseif panels.mail and _G.SendMailFrame and _G.SendMailFrame:IsShown() then
			return PanelItemChecks.mail
		elseif panels.merchant then
			return PanelItemChecks.merchant
		end
	end
end

local function IsSlotOutOfItemContext(btn)
	if not module.itemContextActive or not module.db.effects.itemContextDim then
		return false
	end
	if not btn.BagID or not btn.SlotID then
		return false
	end

	local spellCheck = module.targetSpellCheck
	if spellCheck then
		return not spellCheck(btn.BagID, btn.SlotID)
	end

	local panelCheck = module.panelItemCheck
	if panelCheck then
		if btn.ownerFrame ~= module.frame then
			return false
		end
		local info = C_Container_GetContainerItemInfo(btn.BagID, btn.SlotID)
		if not info then
			return false
		end
		return not panelCheck(ItemLocation:CreateFromBagAndSlot(btn.BagID, btn.SlotID), info)
	end

	local itemLocation = ItemLocation:CreateFromBagAndSlot(btn.BagID, btn.SlotID)
	local result = _G.ItemButtonUtil.GetItemContextMatchResultForItem(itemLocation)
	return result == _G.ItemButtonUtil.ItemContextMatchResult.Mismatch
end

local function ApplySlotDim(btn)
	if not btn.searchOverlay then
		return
	end

	local dim = IsSlotOutOfItemContext(btn)
	if not dim and module.sortingBags then
		dim = btn.ownerFrame == (module.sortingFrame or module.frame)
	end
	if not dim and btn.ownerFrame == module.frame then
		dim = module.hoveredBagID ~= nil and btn.BagID ~= module.hoveredBagID
	end
	-- Quick Actions mode (QuickActions.lua): everything but the items a spell
	-- works on, which carry that spell's icon instead
	if module.quickActionsMode or btn.quickSpellIcon then
		dim = module.UpdateQuickActionMark(btn) or dim
	end
	btn.searchOverlay:SetShown(dim and true or false)
end

local function RefreshSlotDim()
	for _, pool in ipairs(slotPools) do
		for _, btn in ipairs(pool) do
			if btn:IsShown() then
				ApplySlotDim(btn)
			end
		end
	end
end

-- isList: rows for the List display (ListView.lua) - the same secure item
-- button with all of its click/drag/tooltip handling, just without a backdrop
-- of its own; module.SkinListRow moves the icon and its overlays into a small
-- bordered icon frame at the row's left edge.
local function CreateSlotPoolFor(namePrefix, getContentChild, getOwnerFrame, isList)
	local slotPool = {}
	tinsert(slotPools, slotPool)

	local function CreateSlotButton(index)
		local btn = CreateFrame(
			"ItemButton",
			namePrefix .. index,
			getContentChild(),
			"ContainerFrameItemButtonTemplate,SecureActionButtonTemplate"
		)

		if not isList then
			local ok = pcall(btn.SetTemplate, btn, nil, true)
			if not ok then
				pcall(btn.SetTemplate, btn)
			end
		end

		-- Blizzard's native button chrome (the slot-frame art behind the icon);
		-- we draw our own flat border via SetTemplate instead, same as ElvUI.
		btn:SetNormalTexture(E.ClearTexture)

		-- Same flat hover/pressed overlay ElvUI's own bag slots get; the hover
		-- tint is applied per refresh in UpdateSlotVisual so option changes take
		-- effect on already-pooled buttons.
		pcall(btn.StyleButton, btn)

		-- Blizzard's own native border square; we draw quality color via
		-- SetTemplate/SetItemButtonQuality ourselves, same as ElvUI's own bags.
		if btn.IconBorder then
			btn.IconBorder:SetAlpha(0)
		end

		-- Inset the icon so it doesn't cover our own border, and crop it the
		-- way ElvUI's own bags do instead of Blizzard's default icon framing.
		if btn.icon then
			btn.icon:SetInside()
			btn.icon:SetTexCoords()
		end

		-- IconOverlay/IconOverlay2 (Azerite/Corrupted/Cosmetic/Conduit/Curio/Decor
		-- item frames, set via SetItemButtonOverlay in UpdateSlotVisual) default
		-- to a fixed 37px size from the template; inset them the same way as the
		-- icon so they scale with our own user-configurable item size instead.
		if btn.IconOverlay then
			btn.IconOverlay:SetInside()
		end
		if btn.IconOverlay2 then
			btn.IconOverlay2:SetInside()
		end

		-- Defaults to shown until something hides it. Search doesn't use it (we
		-- filter non-matching items out of the list entirely); it's the sort and
		-- bag-hover dimming instead (ApplySlotDim), tinted like ElvUI's own bags.
		if btn.searchOverlay then
			btn.searchOverlay:SetColorTexture(0, 0, 0, 0.6)
			btn.searchOverlay:Hide()
		end

		btn.itemLevel = btn:CreateFontString(nil, "OVERLAY")
		btn.bindType = btn:CreateFontString(nil, "OVERLAY")

		if btn.BattlepayItemTexture then
			btn.BattlepayItemTexture:Hide()
		end

		-- Re-texture Blizzard's built-in quest-item overlay with ElvUI's own
		-- flat icon (same as ElvUI's own bags), filling the slot instead of
		-- Blizzard's default small corner glow.
		if btn.IconQuestTexture then
			btn.IconQuestTexture:SetTexture(E.Media.Textures.BagQuestIcon)
			btn.IconQuestTexture:SetTexCoord(0, 1, 0, 1)
			btn.IconQuestTexture:SetInside()
			btn.IconQuestTexture:Hide()
		end

		-- Junk (grey, sellable) marker - same atlas ElvUI's own bags use, sized
		-- relative to the item's own size in UpdateSlotVisual since itemSize is
		-- a user option here (ElvUI's bags use a fixed button size).
		btn.JunkIcon = btn:CreateTexture(nil, "OVERLAY", nil, 2)
		btn.JunkIcon:SetAtlas("bags-junkcoin", true)
		btn.JunkIcon:Point("TOPRIGHT", -1, -1)
		btn.JunkIcon:Hide()

		-- Warband marker for Warbound / Warbound-until-equipped items (same atlas
		-- Blizzard's own currency UI uses for account-wide things).
		btn.warboundIcon = btn:CreateTexture(nil, "OVERLAY", nil, 3)
		btn.warboundIcon:SetAtlas("warbands-icon")
		btn.warboundIcon:Point("TOPRIGHT", -1, -1)
		btn.warboundIcon:Hide()

		-- Pinned marker, so a pinned item is recognizable in its normal category
		-- too (same atlas as the Pinned Items category icon).
		btn.pinIcon = btn:CreateTexture(nil, "OVERLAY", nil, 3)
		btn.pinIcon:SetAtlas(module.PinnedCategory.icon)
		btn.pinIcon:Point("BOTTOMLEFT", 1, 1)
		btn.pinIcon:Hide()

		-- Reagent Bag Icon: marks items that sit in the reagent bag, so they
		-- stand out from the same items in the other bags (atlas per option)
		btn.reagentBadge = btn:CreateTexture(nil, "OVERLAY", nil, 4)
		btn.reagentBadge:Hide()

		-- Pawn upgrade-arrow overlay (same as ElvUI's own bags) - Blizzard has no
		-- reliable native API for this, so it's driven entirely by the Pawn
		-- addon's own PawnShouldItemLinkHaveUpgradeArrowUnbudgeted, if installed.
		-- Centered on the icon, clear of the item level text's default TOPLEFT
		-- position. Font strings always draw above textures within the same
		-- layer regardless of sublevel, so real z-order control over the item
		-- level text isn't available here either way - this relies on staying
		-- spatially clear of it instead.
		btn.UpgradeIcon = btn:CreateTexture(nil, "OVERLAY", nil, 7)
		btn.UpgradeIcon:SetTexture(E.Media.Textures.BagUpgradeIcon)
		btn.UpgradeIcon:SetTexCoord(0, 1, 0, 1)
		btn.UpgradeIcon:Point("CENTER")
		btn.UpgradeIcon:Hide()

		-- Equipment Manager set marker (parity with EquipManager.lua's own icon
		-- on ElvUI's native bags) - texture/size/position/color applied fresh in
		-- UpdateEquipSetIcon from the same E.db.mui.bags.equipmentManager options.
		btn.equipIcon = btn:CreateTexture(nil, "OVERLAY")
		btn.equipIcon:Hide()

		-- The mixin resolves bag/slot from a one-frame-per-bag hierarchy we don't
		-- have (all pooled buttons share one parent), so its own OnUpdate and
		-- event handling end up working from wrong data; strip those. OnEnter/
		-- OnLeave get fully replaced (not hooked) since the mixin's own tooltip
		-- logic fights ours the same way. OnClick is left untouched (native) so
		-- its secure type/item dispatch keeps working; PreClick adds our own
		-- Left/Middle handling alongside it without disturbing RightButton.
		btn:SetScript("OnUpdate", nil)
		btn:UnregisterAllEvents()
		btn:SetScript("OnMouseDown", nil)
		btn:SetScript("OnMouseUp", nil)

		-- RightButtonDown too: the secure type/item dispatch needs the down-click
		-- phase registered, not just Up. LeftButtonDown for the same reason, but
		-- only acted on while a spell waits for an item target (Slot_OnClick).
		btn:RegisterForClicks("AnyUp", "RightButtonDown", "LeftButtonDown")
		btn:SetScript("PreClick", Slot_OnClick)

		btn:RegisterForDrag("LeftButton")
		btn:SetScript("OnDragStart", Slot_OnDrag)
		btn:SetScript("OnDragStop", Slot_OnDragStop)
		btn:SetScript("OnReceiveDrag", Slot_OnDrag)

		btn:SetScript("OnEnter", Slot_OnEnter)
		btn:SetScript("OnLeave", Slot_OnLeave)
		btn.UpdateTooltip = Slot_OnEnter

		-- Slot_OnEnter needs to bump the frame level of whichever top-level frame
		-- (bags or bank) this particular button actually belongs to.
		btn.ownerFrame = getOwnerFrame()

		-- Pulsing glow for newly picked-up items (entry.isNew - the same flag
		-- Recent Items uses), shown/colored in UpdateSlotVisual. Reuses ElvUI's
		-- own bag glow texture and its one-shared-animation-per-frame technique
		-- (cheaper than animating every slot individually, and keeps every glow
		-- on the same frame pulsing in sync).
		btn.newItemGlow = btn:CreateTexture(nil, "OVERLAY", nil, 1)
		btn.newItemGlow:SetTexture(E.Media.Textures.BagNewItemGlow)
		btn.newItemGlow:SetInside()
		btn.newItemGlow:Hide()

		local ownerFrame = btn.ownerFrame
		if not ownerFrame.NewItemGlow then
			ownerFrame.NewItemGlow = CreateAnimationGroup(ownerFrame)
			ownerFrame.NewItemGlow:SetLooping(true)

			ownerFrame.NewItemGlow.Fade = ownerFrame.NewItemGlow:CreateAnimation("fade")
			ownerFrame.NewItemGlow.Fade:SetDuration(0.7)
			ownerFrame.NewItemGlow.Fade:SetChange(0)
			ownerFrame.NewItemGlow.Fade:SetEasing("in")
			ownerFrame.NewItemGlow.Fade:SetScript("OnFinished", NewItemGlowOnFinished)
		end
		ownerFrame.NewItemGlow.Fade:AddChild(btn.newItemGlow)

		-- Same numeric cooldown-text/swipe-color treatment ElvUI's own bag slots
		-- get, driven by the user's existing ElvUI > Cooldown > Bags settings.
		-- RegisterCooldown is required, not automatic - ElvUI only applies its
		-- cooldown text to frames it knows about.
		if btn.Cooldown then
			E:RegisterCooldown(btn.Cooldown, "bags")
		end

		if isList then
			module.SkinListRow(btn)
		end

		return btn
	end

	local function AcquireSlot(index)
		local btn = slotPool[index]
		if not btn then
			btn = CreateSlotButton(index)
			slotPool[index] = btn
		end

		btn:Show()
		return btn
	end

	local function ReleaseSlotsFrom(startIndex)
		for i = startIndex, #slotPool do
			slotPool[i]:Hide()
		end
	end

	return { Acquire = AcquireSlot, Release = ReleaseSlotsFrom }
end

-------------------------------------------------------------------------------
--  Category placeholder slots ("+"/empty slots after a category's real
--  items - drag an item onto one to assign it to that category, or pin it
--  for the Pinned section, without physically moving it in the bag)
-------------------------------------------------------------------------------
-- While an item is on the cursor, every drop-target placeholder lights up at
-- full opacity so it's obvious where it can be dropped to assign it; otherwise
-- they sit at their normal resting alpha. One entry per frame's pool (bag and
-- bank), so a cursor change can update both.
local placeholderPools = {}
module.placeholderPools = placeholderPools

local function ApplyDropHighlight(ph)
	local active = module.cursorHasItem and ph.onAssign and module.db.effects.dropTargetHighlight
	ph.dropHighlight:SetShown(active and true or false)
	ph:SetAlpha(active and 1 or ph.restAlpha or 1)
end

local function CreatePlaceholderPoolFor(getContentChild)
	local placeholderPool = {}

	local function OnPlaceholderDrop(self)
		if not (CursorHasItem() and self.onAssign) then
			return
		end

		local kind, itemID = GetCursorInfo()
		if kind == "item" and itemID then
			ClearCursor()
			self.onAssign(itemID)
		end
	end

	-- Every placeholder in a row accepts a drop (not just the visible "+"
	-- one), so all of them get the same hover feedback - a highlight plus a
	-- tooltip explaining what dropping an item here actually does, set fresh
	-- per-render in RenderCategorySections alongside onAssign.
	local function OnPlaceholderEnter(self)
		if GameTooltip:IsForbidden() or not self.tooltipText then
			return
		end

		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.tooltipText, 1, 1, 1, true)
		GameTooltip:Show()
	end

	local function OnPlaceholderLeave()
		GameTooltip_Hide()
	end

	local function CreatePlaceholder(index)
		local btn = CreateFrame("Button", nil, getContentChild())
		-- Same look as a real item slot (border/backdrop created once here);
		-- "transparent" for the filler slots is done via plain frame alpha
		-- below instead of ElvUI's "Transparent" template - that template's
		-- fill color comes from the user's own configurable ElvUI backdrop
		-- fade color, which can end up looking just as opaque as normal
		-- depending on their settings. Alpha is ours to control outright.
		local ok = pcall(btn.SetTemplate, btn, nil, true)
		if not ok then
			pcall(btn.SetTemplate, btn)
		end
		btn:EnableMouse(true)
		btn:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")

		btn.plusIcon = btn:CreateTexture(nil, "OVERLAY")
		btn.plusIcon:SetPoint("CENTER")
		btn.plusIcon:SetSize(14, 14)
		btn.plusIcon:SetTexture(E.Media.Textures.Plus)
		local cc = E.myClassColor
		btn.plusIcon:SetVertexColor(cc.r, cc.g, cc.b)
		btn.plusIcon:Hide()

		btn.dropHighlight = btn:CreateTexture(nil, "ARTWORK")
		btn.dropHighlight:SetInside()
		btn.dropHighlight:SetColorTexture(cc.r, cc.g, cc.b, 0.25)
		btn.dropHighlight:Hide()

		btn:SetScript("OnReceiveDrag", OnPlaceholderDrop)
		btn:SetScript("OnMouseUp", OnPlaceholderDrop)
		btn:SetScript("OnEnter", OnPlaceholderEnter)
		btn:SetScript("OnLeave", OnPlaceholderLeave)

		placeholderPool[index] = btn
		return btn
	end

	local function AcquirePlaceholder(index)
		local btn = placeholderPool[index]
		if not btn then
			btn = CreatePlaceholder(index)
			placeholderPool[index] = btn
		end

		btn:Show()
		return btn
	end

	local function ReleasePlaceholdersFrom(startIndex)
		for i = startIndex, #placeholderPool do
			placeholderPool[i]:Hide()
		end
	end

	tinsert(placeholderPools, function()
		for _, ph in ipairs(placeholderPool) do
			if ph:IsShown() then
				ApplyDropHighlight(ph)
			end
		end
	end)

	return { Acquire = AcquirePlaceholder, Release = ReleasePlaceholdersFrom }
end

-- Pawn's own upgrade check can return nil ("not enough data yet", e.g. right
-- after login/reload before Pawn has scanned the player's equipped gear) -
-- ElvUI's own bags handle this the same way, by polling every 0.5s via
-- OnUpdate until Pawn has an actual true/false answer. Capped at about ten seconds per
-- slot, the next refresh of the window asks again anyway.
local UpdateUpgradeIcon

local function UpgradeCheck_OnUpdate(self, elapsed)
	self.upgradeCheckElapsed = (self.upgradeCheckElapsed or 0) + elapsed
	if self.upgradeCheckElapsed >= 0.5 then
		self.upgradeCheckElapsed = 0
		self.upgradeCheckTries = (self.upgradeCheckTries or 0) + 1
		-- 20 tries, no extra file local: this file is at the 200 locals limit
		if self.upgradeCheckTries >= 20 then
			self:SetScript("OnUpdate", nil)
			return
		end
		UpdateUpgradeIcon(self)
	end
end

function UpdateUpgradeIcon(btn)
	local iconSize = (btn.listIconSize or module.db.itemSize) * 0.65
	btn.UpgradeIcon:SetSize(iconSize, iconSize)

	local itemLink = btn.itemLink
	if not _G.PawnShouldItemLinkHaveUpgradeArrowUnbudgeted or not itemLink then
		btn.UpgradeIcon:Hide()
		btn:SetScript("OnUpdate", nil)
		return
	end

	local _, _, _, equipLoc = API.GetItemInfoInstant(itemLink)
	if not equipLoc or not IS_EQUIPMENT_SLOT[equipLoc] then
		btn.UpgradeIcon:Hide()
		btn:SetScript("OnUpdate", nil)
		return
	end

	-- Pawn prints an error for every call before it is initialized, that counts as "ask later"
	local isUpgrade
	if _G.PawnIsInitialized then
		isUpgrade = _G.PawnShouldItemLinkHaveUpgradeArrowUnbudgeted(itemLink, true)
	end
	if isUpgrade == nil then
		btn.UpgradeIcon:Hide()
		if not btn:GetScript("OnUpdate") then
			btn.upgradeCheckElapsed = 0
			btn.upgradeCheckTries = 0
			btn:SetScript("OnUpdate", UpgradeCheck_OnUpdate)
		end
	else
		btn.UpgradeIcon:SetShown(isUpgrade)
		btn:SetScript("OnUpdate", nil)
	end
end

-- Same tooltip-scan EquipManager.lua uses for ElvUI's native bags
-- (GetContainerItemEquipmentSetInfo is still unreliable).
-- Every refresh asks this for each piece of gear, so the answer is kept per
-- item GUID (it moves with the item) until the equipment sets change, see
-- module.InvalidateEquipSetCache.
module.equipSetCache = {}

function module.InvalidateEquipSetCache()
	wipe(module.equipSetCache)
end

local function IsItemInEquipmentSet(bagID, slotID)
	local location = module.equipSetLocation
	if not location and API.GetItemGUID and ItemLocation then
		location = ItemLocation:CreateEmpty()
		module.equipSetLocation = location
	end

	local guid
	if location then
		location:SetBagAndSlot(bagID, slotID)
		guid = location:IsValid() and API.GetItemGUID(location)
	end

	local cache = module.equipSetCache
	if guid and cache[guid] ~= nil then
		return cache[guid]
	end

	local tooltipData = API.GetBagItemTooltip(bagID, slotID)
	if not tooltipData or not tooltipData.lines then
		return false
	end

	-- The set names as the tooltip lists them ("Set A, Set B"), false when
	-- the item is in no set: the marker only needs the truth value, the set
	-- name label (SetNameLabel.lua) shows the text
	local inSet = false
	local lines = tooltipData.lines
	for i = 1, #lines do
		local text = lines[i] and lines[i].leftText
		local names = text and strmatch(text, MATCH_EQUIPMENT_SETS)
		if names then
			inSet = names ~= "" and names or true
			break
		end
	end

	if guid then
		cache[guid] = inSet
	end

	return inSet
end
module.GetItemEquipmentSets = IsItemInEquipmentSet

---Size, spot, texture and color of the equipment set marker on a slot, also used by
---the options preview (Options/Widgets/BagsPreview.lua)
---@param icon Texture
---@param db table E.db.mui.bags.equipmentManager
function module.StyleEquipSetIcon(icon, db)
	icon:Size(db.size)
	icon:ClearAllPoints()
	icon:Point(db.point, db.xOffset, db.yOffset)

	if db.icon == "EQUIPMGR" then
		icon:SetTexture([[Interface\PaperDollInfoFrame\PaperDollSidebarTabs]])
		icon:SetTexCoord(0.01562500, 0.53125000, 0.46875000, 0.60546875)
	elseif db.icon == "CUSTOM" then
		icon:SetTexture(db.customTexture)
		icon:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)
	else
		icon:SetTexture((EM and EM.equipmentmanager.iconLocations[db.icon]) or db.icon)
		icon:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)
	end

	local c = db.color
	icon:SetVertexColor(c.r, c.g, c.b, c.a)
end

-- Parity with EquipManager.lua's own icon on ElvUI's native bags - reuses
-- that module's icon/size/position/color options (E.db.mui.bags.equipmentManager)
-- instead of duplicating a second set of settings for the same feature.
local function UpdateEquipSetIcon(btn, entry)
	local db = (EM and (EM.db or F.GetDBFromPath("mui.bags.equipmentManager"))) or E.db.mui.bags.equipmentManager
	if not db or not db.enable then
		btn.equipIcon:Hide()
		return
	end

	local _, _, _, equipLoc = API.GetItemInfoInstant(entry.itemLink)
	if not equipLoc or not IS_EQUIPMENT_SLOT[equipLoc] or not IsItemInEquipmentSet(entry.bagID, entry.slotID) then
		btn.equipIcon:Hide()
		return
	end

	module.StyleEquipSetIcon(btn.equipIcon, db)
	btn.equipIcon:Show()
end

local function UpdateSlotCooldown(btn, bagID, slotID)
	local cd = btn.Cooldown
	if not cd then
		return
	end

	local start, duration, enabled = C_Container_GetContainerItemCooldown(bagID, slotID)
	if duration and duration > 0 and enabled == 1 then
		cd:SetCooldown(start, duration)
	else
		cd:Hide()
	end
end

local function UpdateSlotVisual(btn, entry)
	btn.BagID = entry.bagID
	btn.SlotID = entry.slotID

	-- A slot faded out by an alt-drag can come back from the pool before its
	-- drag ever finished (a refresh mid-drag), so always reset it here.
	btn:SetAlpha(1)
	btn:SetID(entry.slotID)
	btn.itemID = entry.itemID
	btn.itemLink = entry.itemLink
	btn.isMerged = entry.isMerged
	-- Keep Layout While Taking Items Out (KeepLayout.lua)
	btn.holdSlots = entry.slotKeys
	btn.holdCleared = nil

	SetItemButtonTexture(btn, entry.icon)

	SetItemButtonCount(btn, entry.count)

	-- Locked (being moved/split) as before, plus optionally vendor trash, so
	-- it reads as "sell me" at a glance; the junk coin icon stays either way.
	SetItemButtonDesaturated(btn, entry.isLocked or (entry.isJunk and module.db.effects.desaturateJunk) or false)
	-- Red icon for items the character can't use (UnusableTint.lua)
	module.PaintUnusableTint(btn, entry)

	if btn.Count then
		module.StyleSlotText(btn.Count, module.db.itemCountFont)
	end

	-- Right-click "use/equip" through a secure "/use bag slot" macro instead
	-- of calling UseContainerItem from Lua (protected, throws
	-- ADDON_ACTION_FORBIDDEN). SetAttribute itself is combat-protected on
	-- secure frames, so skip refreshing it mid-combat; the previous item's
	-- attributes simply stay in place until the next safe refresh.
	--
	-- A macro, not the "item" action: the latter resolves the item by NAME
	-- (EquipItemByName/UseItemByName), and skips equipping entirely when
	-- something with that name is already equipped - so a spare copy of a
	-- piece the player is wearing (same item at another upgrade level, a
	-- second trinket/ring...) simply did nothing on right-click. It also has
	-- no context awareness at all, where "/use bag slot" ends up in
	-- C_Container.UseContainerItem, exactly like Blizzard's own bags: equip
	-- or use normally, sell at a merchant, deposit/withdraw at an open bank.
	--
	-- "*type2", not "type": an unsuffixed "type" applies to every mouse
	-- button, so a left-click also fired the secure action right after our
	-- PreClick had handed the item to the cursor. With a profession spell
	-- waiting for a target (Disenchant, Milling, an enchant scroll...) that
	-- second action swallowed the targeting click, and a middle-click (pin)
	-- used the item as well. "*" covers the modified clicks that do use the
	-- item (auto loot toggle on a container, anything in combat); the others
	-- are suppressed per click, see module:TakeOverRightClick.
	if not InCombatLockdown() then
		local hasSlot = entry.bagID and entry.slotID
		module.SetSlotAttribute(btn, "type", nil)
		module.SetSlotAttribute(btn, "item", nil)
		module.SetSlotAttribute(btn, "*type2", hasSlot and "macro" or nil)
		module.SetSlotAttribute(btn, "*macrotext2", hasSlot and format("/use %d %d", entry.bagID, entry.slotID) or nil)
	end

	-- Blizzard's SetItemButtonQuality paints Blizzard's own (hidden) IconBorder;
	-- we draw the quality color on our own ElvUI-templated backdrop instead,
	-- same as ElvUI's own bags (B:UpdateSlotColors).
	-- List rows (ListView.lua) carry the border on their small icon frame,
	-- the row itself has no backdrop.
	local r, g, b = E:GetItemQualityColor(entry.quality)
	local borderFrame = btn.iconFrame or btn
	borderFrame:SetBackdropBorderColor(r, g, b)
	if E.ForceBorderColor then
		E:ForceBorderColor(borderFrame, r, g, b)
	end

	module.StyleSlotText(btn.itemLevel, module.db.itemLevel.font)
	if entry.itemLevel then
		btn.itemLevel:SetText(entry.itemLevel)
		btn.itemLevel:SetTextColor(r, g, b)
	else
		btn.itemLevel:SetText("")
	end

	module.StyleSlotText(btn.bindType, module.db.itemInfo.font)
	if entry.bindText then
		btn.bindType:SetText(entry.bindText)
		btn.bindType:SetTextColor(r, g, b)
	else
		btn.bindType:SetText("")
	end

	-- Equipment set name on gear (SetNameLabel.lua)
	module.PaintSetNameLabel(btn, entry)

	if btn.IconQuestTexture then
		btn.IconQuestTexture:SetShown(entry.questID and not entry.isActiveQuest and true or false)
	end

	-- Crafted-item quality stars (Enum.ItemCraftingQuality, Dragonflight+),
	-- plus the same Azerite/Corrupted/Cosmetic/Conduit/Curio/Decor item-frame
	-- overlays Blizzard's own bags show - all handled by this one call, which
	-- we otherwise never reach since we skip Blizzard's full item-button
	-- update pipeline. Always-show (not gated to the Professions window being
	-- open) makes sense for a bag view.
	if _G.SetItemButtonOverlay then
		btn.alwaysShowProfessionsQuality = true
		_G.SetItemButtonOverlay(btn, entry.itemLink, entry.quality)
	end

	local iconSize = btn.listIconSize or module.db.itemSize
	btn.JunkIcon:SetSize(iconSize * 0.5, iconSize * 0.5)
	btn.JunkIcon:SetShown(entry.isJunk and true or false)
	module.PlaceJunkCoin(btn, btn.iconFrame or btn)

	btn.warboundIcon:SetSize(iconSize * 0.4, iconSize * 0.4)
	btn.warboundIcon:SetShown(entry.isWarbound and module.db.effects.warboundMarker and true or false)

	btn.pinIcon:SetSize(iconSize * 0.4, iconSize * 0.4)
	btn.pinIcon:SetShown(module.db.effects.pinMarker and module:IsItemPinned(entry.itemID) or false)

	module.PaintReagentBadge(btn, entry, iconSize)

	-- Straddles the slot's top edge like a tab badge, so it doesn't cover
	-- the icon or the item level. Static: the slot glow already pulses.
	-- List rows only keep the glow, a badge on their small icon is too much.
	F.SyncNewFeatureBadge(
		btn,
		"newBadge",
		entry.isNew and module.db.effects.newItemBadge and not btn.isListRow,
		function()
			return F.CreateNewFeatureBadge(btn, "CENTER", btn, "TOP", 0, 0, 0.6, true)
		end
	)

	local fx = module.db.effects
	local showGlow = entry.isNew and fx.newItemGlow
	btn.newItemGlow:SetShown(showGlow and true or false)
	if showGlow then
		btn.newItemGlow:SetVertexColor(r, g, b)
		if not btn.ownerFrame.NewItemGlow:IsPlaying() then
			btn.ownerFrame.NewItemGlow:Play()
		end
	end

	if btn.hover then
		if fx.hoverClassColor then
			local cc = E.myClassColor
			btn.hover:SetColorTexture(cc.r, cc.g, cc.b, 0.3)
		else
			local hc = fx.hoverColor
			btn.hover:SetColorTexture(hc.r, hc.g, hc.b, 0.3)
		end
	end

	UpdateUpgradeIcon(btn)
	UpdateEquipSetIcon(btn, entry)

	-- Blizzard's own highlighting for Scrap, Rune Carving, Upgrade Items, etc.
	-- (ContainerFrameItemButtonMixin); never gets called on its own since this
	-- button isn't part of Blizzard's tracked container frames.
	if btn.UpdateItemContextMatching then
		btn:UpdateItemContextMatching()
	end

	UpdateSlotCooldown(btn, entry.bagID, entry.slotID)
	ApplySlotDim(btn)
end

-- The slots are secure buttons (see UpdateSlotVisual): in combat they can't be
-- shown, hidden or moved, so a rebuild waits for the end of combat. Until then
-- the slots on screen stay where they are and only follow their stack count
-- and cooldown; a used up stack is shown as an empty slot. ItemButtonMixin's
-- SetAlpha only covers icon and count, our own texts and border are cleared.
local function UpdateShownSlotsInPlace()
	for _, pool in ipairs(slotPools) do
		for _, btn in ipairs(pool) do
			if btn:IsShown() and btn.BagID and btn.SlotID then
				local info = C_Container_GetContainerItemInfo(btn.BagID, btn.SlotID)
				if info and info.itemID == btn.itemID then
					if not btn.isMerged then
						SetItemButtonCount(btn, info.stackCount)
					end
					UpdateSlotCooldown(btn, btn.BagID, btn.SlotID)
				else
					btn:SetAlpha(0)
					btn.itemLevel:SetText("")
					btn.bindType:SetText("")
					local borderFrame = btn.iconFrame or btn
					borderFrame:SetBackdropBorderColor(unpack(E.media.bordercolor))
				end
			end
		end
	end
end

function module:DeferRefreshForCombat()
	UpdateShownSlotsInPlace()

	if not module.refreshAfterCombat then
		module.refreshAfterCombat = true
		module:RegisterEvent("PLAYER_REGEN_ENABLED", "OnCombatRefresh")
	end
end

function module:OnCombatRefresh()
	module:UnregisterEvent("PLAYER_REGEN_ENABLED")
	module.refreshAfterCombat = nil

	module:RefreshCategoryFrame()
	if module.RefreshBankCategoryFrame then
		module:RefreshBankCategoryFrame()
	end
end

-------------------------------------------------------------------------------
--  Category headers
-------------------------------------------------------------------------------
-- Clicking a section header folds/unfolds that section's items (state is
-- per section key, saved in db.collapsedSections, shared by both frames).
-- Ignored while a search is active - matches must always be visible.
local function Header_OnClick(self)
	if self.sectionKey == nil or self.searching then
		return
	end

	local collapsed = module.db.collapsedSections
	collapsed[self.sectionKey] = (not collapsed[self.sectionKey]) or nil

	if self.refresh then
		self.refresh()
	end
end

local function Header_OnEnter(self)
	local cc = E.myClassColor
	self.arrow:SetVertexColor(cc.r, cc.g, cc.b)
end

local function Header_OnLeave(self)
	self.arrow:SetVertexColor(0.6, 0.6, 0.6)
end

local function CreateHeaderPoolFor(getContentChild)
	local headerPool = {}

	local function CreateHeader(index)
		local header = CreateFrame("Button", nil, getContentChild())
		header:SetHeight(22)
		header:RegisterForClicks("LeftButtonUp")
		header:SetScript("OnClick", Header_OnClick)
		header:SetScript("OnEnter", Header_OnEnter)
		header:SetScript("OnLeave", Header_OnLeave)

		header.arrow = header:CreateTexture(nil, "OVERLAY")
		header.arrow:SetSize(12, 12)
		header.arrow:Point("RIGHT", -2, 0)
		header.arrow:SetTexture(E.Media.Textures.ArrowUp)
		header.arrow:SetVertexColor(0.6, 0.6, 0.6)

		header.icon = header:CreateTexture(nil, "ARTWORK")
		header.icon:SetSize(16, 16)
		header.icon:Point("LEFT", 2, 0)

		header.text = header:CreateFontString(nil, "OVERLAY")
		header.text:FontTemplate()
		header.text:Point("LEFT", header.icon, "RIGHT", 6, 0)

		-- Divider filling the rest of the header row after the name/count, so
		-- the header reads as a full-width rule instead of stopping short
		-- wherever the text happens to end. Class-colored to match the other
		-- accent bits (selected sidebar row, view-mode bar) instead of a
		-- flat white line.
		local cc = E.myClassColor
		header.line = header:CreateTexture(nil, "ARTWORK")
		header.line:SetColorTexture(cc.r, cc.g, cc.b, 0.35)
		header.line:Height(1)
		header.line:Point("LEFT", header.text, "RIGHT", 8, 0)
		header.line:Point("RIGHT", header.arrow, "LEFT", -6, 0)

		header.clearButton = CreateFrame("Button", nil, header)
		header.clearButton:Size(14)
		header.clearButton:Point("RIGHT", header.arrow, "LEFT", -6, 0)
		pcall(header.clearButton.SetTemplate, header.clearButton)
		header.clearButton.tex = header.clearButton:CreateTexture(nil, "OVERLAY")
		header.clearButton.tex:SetAllPoints()
		header.clearButton.tex:SetTexture(E.Media.Textures.Close)
		header.clearButton:SetScript("OnEnter", function(self)
			self.tex:SetVertexColor(cc.r, cc.g, cc.b)
		end)
		header.clearButton:SetScript("OnLeave", function(self)
			self.tex:SetVertexColor(1, 1, 1)
		end)
		header.clearButton:Hide()

		headerPool[index] = header
		return header
	end

	local function AcquireHeader(index)
		local header = headerPool[index]
		if not header then
			header = CreateHeader(index)
		end

		header:Show()
		return header
	end

	local function ReleaseHeadersFrom(startIndex)
		for i = startIndex, #headerPool do
			headerPool[i]:Hide()
		end
	end

	return { Acquire = AcquireHeader, Release = ReleaseHeadersFrom }
end

-------------------------------------------------------------------------------
--  Category sub-headers (expansion / equipment-set nesting within a category)
-------------------------------------------------------------------------------
-- Logos are wide 2:1 artwork, set icons are square item-style icons with
-- the usual trimmed border.
local function SetSubHeaderIcon(header, icon, isLogo)
	local text = header.text
	text:ClearAllPoints()

	if not icon then
		header.icon:Hide()
		text:Point("LEFT", header, "LEFT", 8, 0)
		return
	end

	local height = header:GetHeight()
	header.icon:SetTexture(icon)
	if isLogo then
		header.icon:SetTexCoord(0, 1, 0, 1)
		header.icon:Size(height * 2, height)
	else
		header.icon:SetTexCoord(unpack(E.TexCoords))
		header.icon:Size(height - 2, height - 2)
	end
	header.icon:Show()
	text:Point("LEFT", header.icon, "RIGHT", 4, 0)
end

local function CreateSubHeaderPoolFor(getContentChild)
	local subHeaderPool = {}

	local function CreateSubHeader(index)
		local header = CreateFrame("Frame", nil, getContentChild())
		header:SetHeight(16)

		-- Plain light-grey text on the frame's own semi-transparent background
		-- was functionally showing (confirmed via debug print - correct text,
		-- correct position, shown=true) but visually unreadable against
		-- whatever bled through behind it. A background bar fixes that
		-- regardless of what's behind, same reasoning as the category headers.
		-- The bar spans about half the content width (sized at render time,
		-- never narrower than the label) and fades out
		-- to the right, so it doesn't compete with the full-width category
		-- header above it.
		header.bg = header:CreateTexture(nil, "BACKGROUND")
		header.bg:SetTexture(E.media.blankTex)
		header.bg:Point("TOPLEFT", 0, 0)
		header.bg:Point("BOTTOMLEFT", 0, 0)
		header.bg:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.45), CreateColor(0, 0, 0, 0))

		-- Class-colored accent stripe on the left edge, echoing the selected
		-- sidebar row bar and the category header divider.
		local cc = E.myClassColor
		header.accent = header:CreateTexture(nil, "ARTWORK")
		header.accent:SetColorTexture(cc.r, cc.g, cc.b, 0.8)
		header.accent:Width(2)
		header.accent:Point("TOPLEFT", 0, 0)
		header.accent:Point("BOTTOMLEFT", 0, 0)

		-- Expansion logo or equipment set icon in front of the label, set
		-- per render by SetSubHeaderIcon.
		header.icon = header:CreateTexture(nil, "ARTWORK")
		header.icon:Point("LEFT", 8, 0)
		header.icon:Hide()

		header.text = header:CreateFontString(nil, "OVERLAY")
		header.text:FontTemplate(nil, 11)
		header.text:SetTextColor(0.9, 0.9, 0.9)
		header.text:Point("LEFT", 8, 0)

		subHeaderPool[index] = header
		return header
	end

	local function AcquireSubHeader(index)
		local header = subHeaderPool[index]
		if not header then
			header = CreateSubHeader(index)
		end

		header:Show()
		return header
	end

	local function ReleaseSubHeadersFrom(startIndex)
		for i = startIndex, #subHeaderPool do
			subHeaderPool[i]:Hide()
		end
	end

	return { Acquire = AcquireSubHeader, Release = ReleaseSubHeadersFrom }
end

-------------------------------------------------------------------------------
--  Sidebar rows
-------------------------------------------------------------------------------
local function Sidebar_OnClick(self, mouseButton)
	if self.wasDragged then
		self.wasDragged = nil
		return
	end

	if mouseButton == "LeftButton" then
		module:ScrollToCategory(self.catKey, self.ownerFrame, self.getOffsets and self.getOffsets())
	elseif mouseButton ~= "RightButton" then
		return
	elseif self.isUser or self.isGroup or self.isGroupMember or not self.isPinnedOrRecent then
		module:OpenCategoryContextMenu(self)
	elseif self.catKey == module.RecentCategory.key or self.catKey == module.AllItemsCategory.key then
		-- Recent Items and All Items are sidebar entries of their own
		module:OpenSidebarViewsMenu(self, self.ownerFrame == module.bankFrame)
	end
end

-- Pinned/Recent stay fixed at the top always, so they're excluded from both
-- ends of a drag (can't be picked up, and dropping onto one is a no-op).
local function Sidebar_OnDragStart(self)
	if InCombatLockdown() or self.isPinnedOrRecent then
		return
	end

	self.wasDragged = true
	module.draggingCategoryKey = self.catKey
	self:SetAlpha(0.4)
end

local function Sidebar_OnDragStop(self)
	self:SetAlpha(1)

	local draggedKey = module.draggingCategoryKey
	local targetKey = module.dragHoverCategoryKey
	module.draggingCategoryKey = nil
	module.dragHoverCategoryKey = nil

	if draggedKey and targetKey and draggedKey ~= targetKey then
		module:ReorderCategory(draggedKey, targetKey)
		module:RefreshCategoryFrame()
	end
end

local function Sidebar_OnEnter(self)
	if module.draggingCategoryKey and not self.isPinnedOrRecent then
		module.dragHoverCategoryKey = self.catKey
	end

	if GameTooltip:IsForbidden() then
		return
	end

	-- Row text/count stay set even while hidden (collapsed sidebar), so this
	-- doubles as the only way to see a category's name/count when collapsed.
	local name = self.text and self.text:GetText()
	if not name or name == "" then
		return
	end

	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(name, 1, 1, 1)
	local count = self.count and self.count:GetText()
	if count and count ~= "" then
		GameTooltip:AddLine(count, 0.6, 0.6, 0.6)
	end
	GameTooltip:Show()
end

local function Sidebar_OnLeave()
	GameTooltip_Hide()
end

local function CreateSidebarPoolFor(getSidebarChild, getOwnerFrame, getOffsets)
	local sidebarPool = {}

	local function CreateSidebarRow(index)
		local row = CreateFrame("Button", nil, getSidebarChild())
		row:SetHeight(24)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", Sidebar_OnClick)
		row:RegisterForDrag("LeftButton")
		row:SetScript("OnDragStart", Sidebar_OnDragStart)
		row:SetScript("OnDragStop", Sidebar_OnDragStop)
		row:SetScript("OnEnter", Sidebar_OnEnter)
		row:SetScript("OnLeave", Sidebar_OnLeave)
		row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")

		-- Alternating-row background, same technique/look as the Armory panel's
		-- alternating stat rows (Core.lua:UpdateCharacterStat): a class-colored
		-- horizontal gradient fading from transparent to a low alpha.
		row.gradient = row:CreateTexture(nil, "BACKGROUND")
		row.gradient:SetAllPoints()
		row.gradient:SetTexture(E.media.blankTex)
		local cc = E.myClassColor
		F.Color.SetGradientRGB(row.gradient, "HORIZONTAL", cc.r, cc.g, cc.b, 0, cc.r, cc.g, cc.b, 0.32)

		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(16, 16)
		row.icon:Point("LEFT", 4, 0)

		row.text = row:CreateFontString(nil, "OVERLAY")
		row.text:FontTemplate()
		row.text:Point("LEFT", row.icon, "RIGHT", 6, 0)
		row.text:Point("RIGHT", -26, 0)
		row.text:SetJustifyH("LEFT")

		row.count = row:CreateFontString(nil, "OVERLAY")
		row.count:FontTemplate()
		row.count:SetTextColor(0.6, 0.6, 0.6)
		row.count:Point("RIGHT", -4, 0)

		-- Sidebar_OnClick needs to know which top-level frame's mainScroll to
		-- scroll and which category-offsets table to look the target up in.
		-- getOffsets is stored (not called once here) because the pooled row
		-- outlives any single refresh - module.categoryOffsets/
		-- bankCategoryOffsets is a brand new table every RefreshCategoryFrame/
		-- RefreshBankCategoryFrame call, so a snapshotted table reference
		-- taken at row-creation time would go stale the moment content
		-- reflows; calling the getter live at click time always resolves to
		-- whichever offsets table the most recent refresh actually built.
		row.ownerFrame = getOwnerFrame()
		row.getOffsets = getOffsets

		sidebarPool[index] = row
		return row
	end

	local function AcquireSidebarRow(index)
		local row = sidebarPool[index]
		if not row then
			row = CreateSidebarRow(index)
		end

		row:SetAlpha(1)
		row:Show()
		return row
	end

	local function ReleaseSidebarRowsFrom(startIndex)
		for i = startIndex, #sidebarPool do
			sidebarPool[i]:Hide()
		end
	end

	-- Shared setup for both a normal/group-parent sidebar row and an indented
	-- group-child row (see BuildCategorySectionsFrom's isGroup handling) -
	-- `indent` shifts the row's own left edge, so a child row's whole
	-- clickable area (icon/text/highlight/gradient) visually nests under its
	-- group parent.
	local function SetupSidebarCategoryRow(
		index,
		indent,
		catKey,
		name,
		icon,
		isAtlas,
		count,
		isUser,
		isPinnedOrRecent,
		isGroup,
		memberKey,
		baseY
	)
		local db = module.db
		local row = AcquireSidebarRow(index)
		local sidebarChild = getSidebarChild()
		local y = (baseY or 0) + (index - 1) * db.sidebarRowHeight
		row:SetHeight(db.sidebarRowHeight)
		row:ClearAllPoints()
		row:Point("TOPLEFT", sidebarChild, "TOPLEFT", indent, -y)
		row:Point("TOPRIGHT", sidebarChild, "TOPRIGHT", 0, -y)
		row.catKey = catKey
		row.isUser = isUser
		row.isPinnedOrRecent = isPinnedOrRecent
		row.isGroup = isGroup or false
		row.isGroupMember = memberKey and true or false
		row.memberKey = memberKey
		row.text:SetText(name)
		row.count:SetText(count)
		row.text:SetShown(not db.sidebarCollapsed)
		row.count:SetShown(not db.sidebarCollapsed)
		SetCategoryIcon(row.icon, { icon = icon, isAtlas = isAtlas })
		row.gradient:SetShown(db.alternatingRowBackground and index % 2 == 0)
		return row
	end

	return {
		Acquire = AcquireSidebarRow,
		Release = ReleaseSidebarRowsFrom,
		SetupSidebarCategoryRow = SetupSidebarCategoryRow,
	}
end

-- Bundles one independent set of the four pools above for a single owning
-- frame (bag or bank) - see the comment on CreateSlotPoolFor for why they
-- can't be shared between the two.
local function CreatePoolSet(namePrefix, getContentChild, getSidebarChild, getOwnerFrame, getOffsets)
	local slot = CreateSlotPoolFor(namePrefix, getContentChild, getOwnerFrame)
	local listRow = CreateSlotPoolFor(namePrefix .. "Row", getContentChild, getOwnerFrame, true)
	local placeholder = CreatePlaceholderPoolFor(getContentChild)
	local header = CreateHeaderPoolFor(getContentChild)
	local subHeader = CreateSubHeaderPoolFor(getContentChild)
	local sidebar = CreateSidebarPoolFor(getSidebarChild, getOwnerFrame, getOffsets)

	return {
		AcquireSlot = slot.Acquire,
		ReleaseSlotsFrom = slot.Release,
		AcquireListRow = listRow.Acquire,
		ReleaseListRowsFrom = listRow.Release,
		AcquirePlaceholder = placeholder.Acquire,
		ReleasePlaceholdersFrom = placeholder.Release,
		AcquireHeader = header.Acquire,
		ReleaseHeadersFrom = header.Release,
		AcquireSubHeader = subHeader.Acquire,
		ReleaseSubHeadersFrom = subHeader.Release,
		AcquireSidebarRow = sidebar.Acquire,
		ReleaseSidebarRowsFrom = sidebar.Release,
		SetupSidebarCategoryRow = sidebar.SetupSidebarCategoryRow,
	}
end

local bagPools = CreatePoolSet(SLOT_NAME_PREFIX, function()
	return module.contentChild
end, function()
	return module.sidebarChild
end, function()
	return module.frame
end, function()
	return module.categoryOffsets
end)

-- BankFrame.lua builds its own pool set the same way, once its own frame's
-- contentChild/sidebarChild/frame/offsets exist.
module.CreatePoolSet = CreatePoolSet

-------------------------------------------------------------------------------
--  Frame construction
-------------------------------------------------------------------------------
function module:ConstructFrame()
	if module.frame then
		return module.frame
	end

	local db = module.db

	local f = CreateFrame("Button", FRAME_NAME, E.UIParent)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:Size(db.width, db.height)
	f:Point("BOTTOMRIGHT", E.UIParent, "BOTTOMRIGHT", -4, 48)
	pcall(f.SetTemplate, f, "Transparent")
	WS:CreateShadow(f)
	f:Hide()
	f:SetScript("OnShow", function(self)
		module:FadeInFrame(self)
	end)
	f:SetScript("OnHide", function()
		module:OnFrameHidden()
	end)
	module.frame = f

	E:CreateMover(
		f,
		"MER_BagCategoriesMover",
		MER.Title .. L["Categorized Bags"],
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		nil,
		"mui,modules,bags,categorizedBags"
	)

	-- Solid title-bar backdrop behind the title text/buttons/search row.
	-- Explicit lower frame level so it stays behind those (plain) sibling
	-- frames instead of drawing over them.
	f.titleBar = CreateFrame("Frame", nil, f)
	f.titleBar:Point("TOPLEFT")
	f.titleBar:Point("TOPRIGHT")
	f.titleBar:Height(30)
	pcall(f.titleBar.SetTemplate, f.titleBar, "Transparent")
	f.titleBar:SetFrameLevel(f:GetFrameLevel())

	f.closeButton = CreateFrame("Button", FRAME_NAME .. "CloseButton", f, "UIPanelCloseButton")
	f.closeButton:Point("TOPRIGHT", 2, 2)
	f.closeButton:SetScript("OnClick", function()
		module:HideCategoryFrame()
	end)
	pcall(S.HandleCloseButton, S, f.closeButton)

	f.titleText = f:CreateFontString(nil, "OVERLAY")
	f.titleText:FontTemplate(nil, 14)
	f.titleText:Point("TOPLEFT", 10, -10)

	f.titleCountText = f:CreateFontString(nil, "OVERLAY")
	f.titleCountText:FontTemplate(nil, 10)
	f.titleCountText:Point("LEFT", f.titleText, "RIGHT", 6, 0)

	-- Small ElvUI-style icon buttons (same textures/skinning as ElvUI's own
	-- bag frame title row). Anchored TOP-to-TOP directly off `f` and each
	-- other (not off the close button, which sits in its own corner at a
	-- different size/height) so this whole row shares one exact y with the
	-- search box below.
	local function CreateTitleButton(name, texture, tooltipText, onClick)
		local btn = CreateFrame("Button", FRAME_NAME .. name, f)
		btn:Size(20)
		pcall(btn.SetTemplate, btn)
		pcall(btn.StyleButton, btn, nil, true)
		if btn.hover then
			local cc = E.myClassColor
			btn.hover:SetColorTexture(cc.r, cc.g, cc.b, 0.3)
		end

		btn.tex = btn:CreateTexture(nil, "OVERLAY")
		btn.tex:SetInside()
		btn.tex:SetTexture(texture)

		if onClick then
			btn:SetScript("OnClick", onClick)
		end

		btn:SetScript("OnEnter", function(self)
			if GameTooltip:IsForbidden() then
				return
			end
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			if type(tooltipText) == "function" then
				tooltipText()
			else
				GameTooltip:AddLine(tooltipText, 1, 1, 1)
			end
			GameTooltip:Show()
		end)
		btn:SetScript("OnLeave", GameTooltip_Hide)

		return btn
	end

	-- Sort is Blizzard's native SortBags(); Stack uses ElvUI's own
	-- stacking (see module:StackItems), which only merges partial stacks
	-- and leaves everything else where it is.
	f.sortButton = CreateTitleButton("SortButton", E.Media.Textures.PetBroom, L["Sort Bags"], function()
		module:StartSortSpinner()
		C_Container.SortBags()
	end)
	f.sortButton:Point("TOPRIGHT", f, "TOPRIGHT", -40, -8)

	f.stackButton = CreateTitleButton("StackButton", E.Media.Textures.Planks, function()
		GameTooltip:AddLine(L["Stack Items In Bags"], 1, 1, 1)
		if module.isBankOpen then
			GameTooltip:AddDoubleLine(L["Hold Shift:"], L["Stack Items To Bank"], 1, 1, 1)
		end
	end, function()
		module:StackItems(module.frame, false)
	end)
	f.stackButton:Point("TOPRIGHT", f.sortButton, "TOPLEFT", -2, 0)

	-- Same spinner ElvUI's own bag frame shows while its custom sort
	-- algorithm is moving items - we don't have that algorithm (SortBags()
	-- above is Blizzard's native, near-instant one), but showing this while
	-- waiting for the resulting BAG_UPDATE burst to settle gives the same
	-- "something is happening" feedback instead of items just silently
	-- rearranging. Sized/colored per module.db.spinner in StartSortSpinner.
	f.spinnerIcon = CreateFrame("Frame", nil, f)
	f.spinnerIcon:Size(80, 80)
	f.spinnerIcon:Point("CENTER")
	f.spinnerIcon:Hide()

	f.vendorGraysButton = CreateTitleButton("VendorGraysButton", 133784, function()
		local value = module:GetJunkValue()
		local title = module:IsJunkMarkerEnabled() and L["Sell Junk"] or L["Vendor Grays"]
		if value > 0 then
			GameTooltip:AddDoubleLine(title, E:FormatMoney(value, "SMART"), 1, 1, 1, 1, 1, 1)
		else
			GameTooltip:AddLine(title, 1, 1, 1)
			GameTooltip:AddLine(L["No gray items to sell."], 0.6, 0.6, 0.6)
		end
	end, function()
		module:VendorGrays()
	end)
	f.vendorGraysButton:Point("TOPRIGHT", f.stackButton, "TOPLEFT", -2, 0)
	-- Raw Blizzard icon (same one ElvUI's own Vendor Grays button uses) has
	-- its border baked into the UV, unlike the flat ElvUI media textures the
	-- sibling buttons use - crop it the same way slot/category icons are.
	f.vendorGraysButton.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	-- Junk Marker mark mode (JunkMarker.lua); only shown while that feature
	-- is on, UpdateJunkMarkButton moves the Bag Bar button over otherwise.
	f.junkMarkButton = CreateTitleButton("JunkMarkButton", E.Media.Textures.Coins, function()
		GameTooltip:AddLine(L["Mark Junk"], 1, 1, 1)
		GameTooltip:AddLine(L["Click items to mark them as junk, click again to unmark them."], 0.6, 0.6, 0.6, true)
	end, function()
		module:SetJunkMarkMode(not module.junkMarkMode)
	end)
	f.junkMarkButton:Point("TOPRIGHT", f.vendorGraysButton, "TOPLEFT", -2, 0)
	-- The same coin the junk items carry, so the button reads as "put that
	-- coin on an item"
	f.junkMarkButton.tex:SetAtlas("bags-junkcoin")
	f.junkMarkButton.tex:ClearAllPoints()
	f.junkMarkButton.tex:Point("TOPLEFT", 3, -3)
	f.junkMarkButton.tex:Point("BOTTOMRIGHT", -3, 3)
	f.junkMarkButton.activeTex = f.junkMarkButton:CreateTexture(nil, "ARTWORK")
	f.junkMarkButton.activeTex:SetInside()
	f.junkMarkButton.activeTex:SetColorTexture(E.myClassColor.r, E.myClassColor.g, E.myClassColor.b, 0.45)
	f.junkMarkButton.activeTex:Hide()
	f.junkMarkButton:Hide()

	-- Quick Actions mode (QuickActions.lua); only shown while that option is
	-- on, UpdateQuickActionsButton re-chains the Bag Bar button
	f.quickActionsButton = CreateTitleButton("QuickActionsButton", 136244, function()
		module:QuickActionsTooltip()
	end, function()
		module:SetQuickActionsMode(not module.quickActionsMode)
	end)
	f.quickActionsButton.tex:SetAtlas("cursor_cast_64")
	f.quickActionsButton.activeTex = f.quickActionsButton:CreateTexture(nil, "ARTWORK")
	f.quickActionsButton.activeTex:SetInside()
	f.quickActionsButton.activeTex:SetColorTexture(E.myClassColor.r, E.myClassColor.g, E.myClassColor.b, 0.45)
	f.quickActionsButton.activeTex:Hide()
	f.quickActionsButton:Hide()

	f.bagBarButton = CreateTitleButton("BagBarButton", E.Media.Textures.Backpack, L["Toggle Bag Bar"], function()
		module:ToggleBagBarPopout()
	end)
	f.bagBarButton:Point("TOPRIGHT", f.vendorGraysButton, "TOPLEFT", -2, 0)
	module.bagBarButton = f.bagBarButton

	-- Grid / List / Compact (ListView.lua)
	f.displayButton = CreateTitleButton("DisplayButton", E.Media.Textures.Dashboard, L["Display"], function(self)
		module:OpenDisplayMenu(self, false)
	end)
	f.displayButton:Point("TOPRIGHT", f.bagBarButton, "TOPLEFT", -2, 0)

	-- Help always stays the leftmost title-bar icon button (right next to the
	-- search box) - anchor any future button off bagBarButton (or whichever
	-- button ends up rightmost of it) instead of inserting after this one.
	-- Auto Deposit lives on the Bank frame's own footer now (BankFrame.lua) -
	-- this frame never shows a bank view any more, so it has nothing to
	-- deposit into.
	f.helpButton = CreateTitleButton("HelpButton", E.Media.Textures.Help, function()
		GameTooltip:AddLine(L["Bag"], 1, 0.82, 0)
		GameTooltip:AddDoubleLine(L["Left Click:"], L["Pick up / move item"], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Right Click:"], L["Use / equip item"], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Shift + Click:"], L["Split Stack"], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Middle Click:"], L["Pin / unpin item"], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Shift + Middle Click:"], L["Assign to Category"], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Alt + Drag:"], L["Reorder items inside a category"], 1, 1, 1)
		GameTooltip:AddLine(L["Changes the display order only - nothing moves in your bags."], 0.6, 0.6, 0.6)

		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(E.Forever and L["Bank (while open)"] or L["Bank / Warband Bank (while open)"], 1, 0.82, 0)
		GameTooltip:AddDoubleLine(L["Right Click:"], L["Deposit / withdraw item"], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Ctrl + Right Click:"], L["Move to Bank Tab / Bag"], 1, 1, 1)

		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L["Vendor (while open)"], 1, 0.82, 0)
		GameTooltip:AddDoubleLine(L["Right Click:"], L["Sell item"], 1, 1, 1)
	end)
	f.helpButton:Point("TOPRIGHT", f.displayButton, "TOPLEFT", -2, 0)

	-- Fixed width (not stretched to fill the row) so it sits directly next to
	-- the buttons/close button, matching the reference layout instead of
	-- spanning the whole remaining title-bar width.
	f.searchBox = CreateFrame("EditBox", FRAME_NAME .. "SearchBox", f, "SearchBoxTemplate")
	f.searchBox:Point("TOPRIGHT", f.helpButton, "TOPLEFT", -6, 0)
	f.searchBox:Size(180, 20)
	f.searchBox:HookScript("OnTextChanged", function(self)
		module.searchText = self:GetText() or ""
		module:RefreshCategoryFrame()
	end)
	pcall(S.HandleEditBox, S, f.searchBox)

	-- Sidebar
	f.sidebar = CreateFrame("Frame", nil, f)
	f.sidebar:Point("TOPLEFT", f, "TOPLEFT", 8, -34)
	f.sidebar:Point("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 60)
	f.sidebar:Width(db.sidebarCollapsed and COLLAPSED_SIDEBAR_WIDTH or db.sidebarWidth)
	pcall(f.sidebar.SetTemplate, f.sidebar, "Transparent")
	module.AddSidebarEdge(f.sidebar)

	f.sidebarHeaderText = f.sidebar:CreateFontString(nil, "OVERLAY")
	f.sidebarHeaderText:FontTemplate()
	f.sidebarHeaderText:Point("TOPLEFT", 4, -4)
	f.sidebarHeaderText:SetText(L["Categories"])

	-- Same skinned arrow ElvUI's own prev/next-style buttons use, rather than
	-- a plain unskinned texture.
	f.collapseButton = CreateFrame("Button", FRAME_NAME .. "CollapseButton", f.sidebar)
	f.collapseButton:Point("TOPRIGHT", -2, -4)
	pcall(S.HandleNextPrevButton, S, f.collapseButton, "left", nil, nil, nil, nil, 14)
	f.collapseButton:SetScript("OnClick", function()
		module:SetSidebarCollapsed(not module.db.sidebarCollapsed)
	end)
	f.collapseButton:SetScript("OnEnter", function(self)
		if GameTooltip:IsForbidden() then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(module.db.sidebarCollapsed and L["Expand Sidebar"] or L["Collapse Sidebar"], 1, 1, 1)
		GameTooltip:Show()
	end)
	f.collapseButton:SetScript("OnLeave", GameTooltip_Hide)
	module.AddCollapseButtonHover(f.collapseButton)

	-- Fixed (non-scrolling) view-mode switcher, always pinned above the
	-- scrollable category/bag list - "All Items" is a flat, ungrouped list;
	-- "OneBag"/"MultiBag" are our existing category/bag grouping modes,
	-- renamed here to match the classic bag-addon terminology.
	f.viewModeRows = {}
	local viewModeDefs = {
		{ key = "ALL", label = L["All Items"] },
		{ key = "CATEGORY", label = L["OneBag"] },
		{ key = "BAG", label = L["MultiBag"] },
	}
	for i, def in ipairs(viewModeDefs) do
		local row = CreateFrame("Button", nil, f.sidebar)
		row:SetHeight(VIEW_MODE_ROW_HEIGHT)
		row:Point("TOPLEFT", f.sidebar, "TOPLEFT", 4, -18 - (i - 1) * VIEW_MODE_ROW_HEIGHT)
		row:Point("TOPRIGHT", f.sidebar, "TOPRIGHT", -4, -18 - (i - 1) * VIEW_MODE_ROW_HEIGHT)
		row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")

		row.selectedTex = row:CreateTexture(nil, "BACKGROUND")
		row.selectedTex:SetAllPoints()
		local cc = E.myClassColor
		row.selectedTex:SetColorTexture(cc.r, cc.g, cc.b, 0.25)

		row.selectedBar = row:CreateTexture(nil, "BORDER")
		row.selectedBar:Point("TOPLEFT", 0, 0)
		row.selectedBar:Point("BOTTOMLEFT", 0, 0)
		row.selectedBar:Width(2)
		row.selectedBar:SetColorTexture(cc.r, cc.g, cc.b, 1)

		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(16, 16)
		row.icon:Point("LEFT", 4, 0)
		row.icon:SetTexture(E.Media.Textures.Backpack)

		row.text = row:CreateFontString(nil, "OVERLAY")
		row.text:FontTemplate()
		row.text:Point("LEFT", row.icon, "RIGHT", 6, 0)
		row.text:Point("RIGHT", -26, 0)
		row.text:SetJustifyH("LEFT")
		row.text:SetText(def.label)

		row.count = row:CreateFontString(nil, "OVERLAY")
		row.count:FontTemplate()
		row.count:SetTextColor(0.6, 0.6, 0.6)
		row.count:Point("RIGHT", -4, 0)

		row.viewModeKey = def.key
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", function(self, mouseButton)
			if mouseButton == "RightButton" then
				module:OpenSidebarViewsMenu(self, false)
				return
			end
			module.db.viewMode = def.key
			module:RefreshCategoryFrame()
			module:RefreshBagBarPopout()
		end)
		row:SetScript("OnEnter", Sidebar_OnEnter)
		row:SetScript("OnLeave", Sidebar_OnLeave)

		f.viewModeRows[i] = row
	end

	-- Pinned Items gets its own fixed shortcut row, right below the view-mode
	-- switcher and above a separator - it's always the first section in every
	-- view mode, so this is just a permanent jump-to-top shortcut, not a 4th
	-- view mode. The Pinned *content* (header + items) still renders normally
	-- further down; only its scrollable sidebar row is replaced by this one.
	f.pinnedRow = CreateFrame("Button", nil, f.sidebar)
	f.pinnedRow:SetHeight(VIEW_MODE_ROW_HEIGHT)
	f.pinnedRow:Point("TOPLEFT", f.sidebar, "TOPLEFT", 4, -18 - #viewModeDefs * VIEW_MODE_ROW_HEIGHT)
	f.pinnedRow:Point("TOPRIGHT", f.sidebar, "TOPRIGHT", -4, -18 - #viewModeDefs * VIEW_MODE_ROW_HEIGHT)
	f.pinnedRow:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")

	f.pinnedRow.icon = f.pinnedRow:CreateTexture(nil, "ARTWORK")
	f.pinnedRow.icon:SetSize(16, 16)
	f.pinnedRow.icon:Point("LEFT", 4, 0)

	f.pinnedRow.text = f.pinnedRow:CreateFontString(nil, "OVERLAY")
	f.pinnedRow.text:FontTemplate()
	f.pinnedRow.text:Point("LEFT", f.pinnedRow.icon, "RIGHT", 6, 0)
	f.pinnedRow.text:Point("RIGHT", -26, 0)
	f.pinnedRow.text:SetJustifyH("LEFT")
	f.pinnedRow.text:SetText(module.PinnedCategory.name)

	f.pinnedRow.count = f.pinnedRow:CreateFontString(nil, "OVERLAY")
	f.pinnedRow.count:FontTemplate()
	f.pinnedRow.count:SetTextColor(0.6, 0.6, 0.6)
	f.pinnedRow.count:Point("RIGHT", -4, 0)

	f.pinnedRow:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f.pinnedRow:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "RightButton" then
			module:OpenSidebarViewsMenu(self, false)
			return
		end
		module:ScrollToCategory(module.PinnedCategory.key)
	end)
	f.pinnedRow:SetScript("OnEnter", Sidebar_OnEnter)
	f.pinnedRow:SetScript("OnLeave", Sidebar_OnLeave)

	f.sidebarSeparator = f.sidebar:CreateTexture(nil, "ARTWORK")
	f.sidebarSeparator:SetColorTexture(1, 1, 1, 0.15)
	f.sidebarSeparator:Height(1)
	f.sidebarSeparator:Point("TOPLEFT", f.pinnedRow, "BOTTOMLEFT", 2, -3)
	f.sidebarSeparator:Point("TOPRIGHT", f.pinnedRow, "BOTTOMRIGHT", -2, -3)

	f.sidebarScroll = CreateFrame("ScrollFrame", FRAME_NAME .. "SidebarScroll", f.sidebar, "UIPanelScrollFrameTemplate")
	f.sidebarScroll:Point("TOPLEFT", 4, -18 - (#viewModeDefs + 1) * VIEW_MODE_ROW_HEIGHT - 10)
	f.sidebarScroll:Point("BOTTOMRIGHT", -24, 4)
	SkinScrollBar(f.sidebarScroll.ScrollBar)

	f.sidebarChild = CreateFrame("Frame", nil, f.sidebarScroll)
	f.sidebarChild:Point("TOPLEFT")
	f.sidebarChild:Width(db.sidebarWidth - 30)
	f.sidebarChild:Height(1)
	f.sidebarScroll:SetScrollChild(f.sidebarChild)
	module.sidebarChild = f.sidebarChild

	f.addCategoryButton = CreateFrame("Button", FRAME_NAME .. "AddCategory", f.sidebar, "UIPanelButtonTemplate")
	f.addCategoryButton:Point("TOP", f.sidebar, "BOTTOM", 0, -2)
	f.addCategoryButton:Size(db.sidebarWidth, 20)
	f.addCategoryButton:SetText(L["Add Category"])
	f.addCategoryButton:SetScript("OnClick", function()
		module:PromptAddCategory()
	end)
	pcall(S.HandleButton, S, f.addCategoryButton)

	-- Main content
	f.mainScroll = CreateFrame("ScrollFrame", FRAME_NAME .. "MainScroll", f, "UIPanelScrollFrameTemplate")
	f.mainScroll:Point("TOPLEFT", f.sidebar, "TOPRIGHT", 8, 0)
	f.mainScroll:Point("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, 36)
	SkinScrollBar(f.mainScroll.ScrollBar)

	f.contentChild = CreateFrame("Frame", nil, f.mainScroll)
	f.contentChild:Point("TOPLEFT")
	f.contentChild:Width(1)
	f.contentChild:Height(1)
	f.mainScroll:SetScrollChild(f.contentChild)
	module.contentChild = f.contentChild

	-- Shown when a search/category filter leaves nothing to display - parented
	-- to the scroll frame itself (not the content child, which shrinks to a
	-- 1px height when empty) so it stays centered in the visible viewport.
	f.emptyText = f.mainScroll:CreateFontString(nil, "OVERLAY")
	f.emptyText:FontTemplate(nil, 14)
	f.emptyText:SetTextColor(0.6, 0.6, 0.6)
	f.emptyText:Point("CENTER")
	f.emptyText:SetText(L["No items found."])
	f.emptyText:Hide()

	-- Footer
	f.footer = CreateFrame("Frame", nil, f)
	f.footer:Point("BOTTOMLEFT", 8, 8)
	f.footer:Point("BOTTOMRIGHT", -8, 8)
	f.footer:Height(20)

	module.CreateFillBar(f)

	f.footer.goldText = f.footer:CreateFontString(nil, "OVERLAY")
	f.footer.goldText:FontTemplate()
	-- Centered on the bottom row, extra currency rows stack above it.
	f.footer.goldText:Point("LEFT", f.footer, "BOTTOMLEFT", 4, 10)

	-- Invisible hit-box over the gold text for the cross-character/Warband
	-- tooltip - a FontString can't itself take mouse input. Gold.lua.
	f.footer.goldButton = module:CreateGoldButton(f.footer, f.footer.goldText)

	-- Tracked currencies (Currencies.lua), shown icon + amount next to gold.
	module:CreateCurrencyButtons(f)

	-- Manually apply Style
	F.CreateStyle(f)

	f:RegisterEvent("PLAYER_MONEY")
	-- Fires both for currency amount changes and for toggling a currency's
	-- "Show on Backpack" watch state, so the footer updates immediately
	-- either way instead of only after a reload.
	f:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
	f:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_MONEY" or event == "CURRENCY_DISPLAY_UPDATE" then
			module:UpdateFooter()
		end
	end)

	return f
end

-- Small inline icons so characters, the account total and the warband bank
-- are told apart at a glance instead of by reading every label.
local function TooltipIcon(atlas)
	return CreateAtlasMarkup(atlas, 14, 14) .. " "
end
module.TooltipIcon = TooltipIcon

function module:UpdateFooter()
	local f = module.frame
	if not f then
		return
	end

	module:UpdateGoldTracking()
	f.footer.goldText:SetText(E:FormatMoney(GetMoney(), "SMART"))

	module:UpdateCurrencies(f)
end

-------------------------------------------------------------------------------
--  Vendor Grays
-------------------------------------------------------------------------------
-- Blizzard's own bulk-sell action (same one ElvUI's own bags default to,
-- see B.db.useBlizzardJunk) - a single server round-trip instead of
-- iterating/selling items one at a time ourselves. It only knows grey
-- items, so with the Junk Marker on our own seller takes over
-- (module:SellJunk, JunkMarker.lua, also where GetJunkValue lives).
function module:VendorGrays()
	if not _G.MerchantFrame or not _G.MerchantFrame:IsShown() then
		E:Print(L["You must be at a vendor."])
		return
	end

	if module:GetJunkValue() == 0 then
		E:Print(L["No gray items to sell."])
		return
	end

	-- Blizzard's bulk sell knows nothing about the Never Junk list and the
	-- category rules either
	if module:IsJunkMarkerEnabled() or next(module.db.junkExcluded or {}) or module._hasRuleCategories then
		module:SellJunk()
		return
	end

	if not C_MerchantFrame_SellAllJunkItems then
		return
	end

	local goldBefore = GetMoney()
	C_MerchantFrame_SellAllJunkItems()

	C_Timer.After(0.5, function()
		local gained = GetMoney() - goldBefore
		if gained > 0 then
			E:Print(format(L["Vendored gray items for: %s"], E:FormatMoney(gained, "SMART")))
		end
	end)
end

-- Blizzard's own "Deposit" button action (same one on ElvUI's Bank frame,
-- B:BankTabs_DepositCharacter/DepositWarband) - sorts bag items straight into
-- whichever bank tab the player configured them for via each tab's "Assign to
-- Tab" rules (the same edit panel our Ctrl+Right-click "Move to Bank Tab"
-- opens), in one call instead of moving items one at a time. Targets whichever
-- of the two banks the sidebar is currently showing.
function module:AutoDepositToBank()
	if not module.isBankOpen or not BankAPI.AutoDeposit then
		E:Print(L["You must be at the bank."])
		return
	end

	local isWarbandView = module.bankViewMode == "WARBAND_ALL" or module.bankViewMode == "ONEWARBAND"
	local bankType = isWarbandView and WARBAND_BANK_TYPE or CHARACTER_BANK_TYPE
	if bankType == WARBAND_BANK_TYPE and module:AnyDepositLosesRefund() then
		module:ShowDepositAllConfirm()
		return
	end

	BankAPI.AutoDeposit(bankType)
end

-- True when a bag item the Warband bank takes can still be refunded, which
-- the deposit would end
function module:AnyDepositLosesRefund()
	for _, bagID in ipairs(module.BAG_IDS) do
		for slotID = 1, C_Container_GetContainerNumSlots(bagID) do
			local location = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
			if
				C_Item.DoesItemExist(location)
				and C_Item.CanBeRefunded(location)
				and C_Bank.IsItemAllowedInBankType(WARBAND_BANK_TYPE, location)
			then
				return true
			end
		end
	end

	return false
end

-- The question Blizzard's own deposit button asks
function module:ShowDepositAllConfirm()
	if not E.PopupDialogs.MER_BAGS_DEPOSIT_ALL_CONFIRM then
		E.PopupDialogs.MER_BAGS_DEPOSIT_ALL_CONFIRM = {
			text = ACCOUNT_BANK_DEPOSIT_ALL_NO_REFUND_CONFIRM,
			button1 = _G.ACCEPT,
			button2 = _G.CANCEL,
			OnAccept = function()
				if module.isBankOpen then
					BankAPI.AutoDeposit(WARBAND_BANK_TYPE)
				end
			end,
			timeout = 0,
			hideOnEscape = 1,
		}
	end

	E:StaticPopup_Show("MER_BAGS_DEPOSIT_ALL_CONFIRM")
end

-------------------------------------------------------------------------------
--  Data collection + render
-------------------------------------------------------------------------------
local categoryItemsScratch = {}

-- Same restriction ElvUI's own item level display uses: only equippable gear
-- (Armor covers trinkets/rings/necks too) above Common quality, and only
-- items that don't have a level yet resolved (avoids the extra tooltip-scan
-- work GetDetailedItemLevelInfo does for everything else in the bags).
local function GetDisplayItemLevel(itemLink, quality)
	if not itemLink or not quality or quality <= ITEMQUALITY_COMMON then
		return nil
	end

	local _, _, _, _, _, classID = API.GetItemInfoInstant(itemLink)
	if classID ~= ITEMCLASS_ARMOR and classID ~= ITEMCLASS_WEAPON then
		return nil
	end

	local iLvl = API.GetDetailedItemLevelInfo(itemLink)
	return iLvl and iLvl > 0 and iLvl or nil
end

-- Only informative for items that aren't bound yet (BoP items are already
-- bound the instant they're looted, so there's nothing left to show).
-- Returns (isWarbound, isUntilEquipped). Warbound items are Warband-account
-- bound outright, or "Warbound until equipped" - which GetItemInfo reports as
-- a plain BoE, so that variant needs the ItemLocation-based check (same
-- approach ElvUI's own bags use). Some warbound items (e.g. Talebound
-- containers, some potions) report a plain BoP bind type and carry the
-- account flag separately, which only IsItemBindToAccount reads.
local function GetWarboundInfo(itemLink, bagID, slotID)
	if not itemLink then
		return false, false
	end

	local _, _, _, _, _, _, _, _, _, _, _, _, _, bindType = API.GetItemInfo(itemLink)
	if bindType == ITEMBIND_TO_BNET_ACCOUNT then
		return true, false
	elseif bindType == Enum.ItemBind.OnAcquire and API.IsItemBindToAccount then
		return API.IsItemBindToAccount(itemLink) == true, false
	elseif bindType == ITEMBIND_TO_BNET_ACCOUNT_UNTIL_EQUIPPED then
		return true, true
	elseif bindType == ITEMBIND_ON_EQUIP and API.IsBoundToAccountUntilEquip then
		if API.IsBoundToAccountUntilEquip(ItemLocation:CreateFromBagAndSlot(bagID, slotID)) then
			return true, true
		end
	end

	return false, false
end

local function GetBindText(itemLink, isBound, isUntilEquipped)
	if not itemLink or isBound then
		return nil
	end

	if isUntilEquipped then
		return L["WuE"]
	end

	local _, _, _, _, _, _, _, _, _, _, _, _, _, bindType = API.GetItemInfo(itemLink)
	return bindType and BIND_TEXT[bindType]
end

-- Bind search (bags and bank): typing BoP / BoE / WuE / BoA / Soulbound /
-- Warbound (any case) filters by bind type instead of the native tooltip
-- search. A keyword can take an item level ("bop=300", "boe>=280", "wue
-- 290-300") and terms combine with and / or / not (also & | !) and
-- parentheses, terms side by side mean and. Anything else goes to the native
-- search untouched. Scoped in a do block, this file is close to Lua's
-- 200-locals limit.
do
	local BIND_KEYWORDS = {
		bop = true,
		boe = true,
		wue = true,
		boa = true,
		soulbound = true,
		warbound = true,
	}
	local OPERATORS = { ["="] = "=", ["=="] = "=", [">"] = ">", [">="] = ">=", ["<"] = "<", ["<="] = "<=" }
	local MAX_DEPTH = 12
	local ITEMBIND_TO_WOW_ACCOUNT = Enum.ItemBind.ToWoWAccount or 7
	local lastText, lastQuery

	-- nil for anything that isn't made of the known words and symbols only
	local function Tokenize(text)
		local tokens, i, n = {}, 1, #text
		while i <= n do
			local c = strsub(text, i, i)
			if strfind(c, "^%s") then
				i = i + 1
			elseif c == "(" then
				tokens[#tokens + 1] = { kind = "lp" }
				i = i + 1
			elseif c == ")" then
				tokens[#tokens + 1] = { kind = "rp" }
				i = i + 1
			elseif c == "!" then
				tokens[#tokens + 1] = { kind = "not" }
				i = i + 1
			elseif c == "&" or c == "|" then
				tokens[#tokens + 1] = { kind = c == "&" and "and" or "or" }
				i = i + (strsub(text, i + 1, i + 1) == c and 2 or 1)
			elseif strfind(c, "^[<>=]") then
				local op = strmatch(text, "^[<>=]=?", i)
				if not OPERATORS[op] then
					return nil
				end
				tokens[#tokens + 1] = { kind = "op", value = OPERATORS[op] }
				i = i + #op
			elseif strfind(c, "^%d") then
				local low, high, after = strmatch(text, "^(%d+)%s*%-%s*(%d+)()", i)
				if low then
					tokens[#tokens + 1] = { kind = "range", low = tonumber(low), high = tonumber(high) }
					i = after
				else
					local digits = strmatch(text, "^%d+", i)
					tokens[#tokens + 1] = { kind = "num", value = tonumber(digits) }
					i = i + #digits
				end
			elseif strfind(c, "^%a") then
				local word = strmatch(text, "^%a+", i)
				i = i + #word
				if word == "and" or word == "or" or word == "not" then
					tokens[#tokens + 1] = { kind = word }
				elseif BIND_KEYWORDS[word] then
					tokens[#tokens + 1] = { kind = "keyword", value = word }
				else
					return nil
				end
			else
				return nil
			end
		end
		return tokens
	end

	-- not binds tighter than and, and tighter than or. Returns the expression
	-- tree, or nil when the text isn't a complete bind query.
	local function Parse(text)
		local tokens = Tokenize(strlower(strtrim(text or "")))
		if not tokens or #tokens == 0 then
			return nil
		end

		local pos = 1
		local ParseOr

		local function ParseTerm(depth)
			local token = tokens[pos]
			if not token then
				return nil
			end

			if token.kind == "lp" then
				if depth >= MAX_DEPTH then
					return nil
				end
				pos = pos + 1
				local inner = ParseOr(depth + 1)
				if not inner or not tokens[pos] or tokens[pos].kind ~= "rp" then
					return nil
				end
				pos = pos + 1
				return inner
			end

			if token.kind ~= "keyword" then
				return nil
			end
			pos = pos + 1

			local node = { type = "term", keyword = token.value }
			local nextToken = tokens[pos]
			if nextToken and nextToken.kind == "op" then
				local number = tokens[pos + 1]
				if not number or number.kind ~= "num" then
					return nil
				end
				node.op, node.low = nextToken.value, number.value
				pos = pos + 2
			elseif nextToken and nextToken.kind == "range" then
				node.op = "-"
				node.low, node.high = min(nextToken.low, nextToken.high), max(nextToken.low, nextToken.high)
				pos = pos + 1
			elseif nextToken and nextToken.kind == "num" then
				node.op, node.low = "=", nextToken.value
				pos = pos + 1
			end
			return node
		end

		local function ParseNot(depth)
			local token = tokens[pos]
			if token and token.kind == "not" then
				if depth >= MAX_DEPTH then
					return nil
				end
				pos = pos + 1
				local operand = ParseNot(depth + 1)
				return operand and { type = "not", a = operand }
			end
			return ParseTerm(depth)
		end

		local function ParseAnd(depth)
			local left = ParseNot(depth)
			while left and tokens[pos] do
				local kind = tokens[pos].kind
				if kind ~= "and" and kind ~= "keyword" and kind ~= "not" and kind ~= "lp" then
					break
				end
				if kind == "and" then
					pos = pos + 1
				end
				local right = ParseNot(depth)
				left = right and { type = "and", a = left, b = right }
			end
			return left
		end

		ParseOr = function(depth)
			local left = ParseAnd(depth)
			while left and tokens[pos] and tokens[pos].kind == "or" do
				pos = pos + 1
				local right = ParseAnd(depth)
				left = right and { type = "or", a = left, b = right }
			end
			return left
		end

		local root = ParseOr(0)
		if root and pos == #tokens + 1 then
			return root
		end
	end

	local function ActiveQuery()
		local text = module.searchText
		if text ~= lastText then
			lastText = text
			lastQuery = Parse(text)
		end
		return lastQuery
	end

	-- What the terms ask about the slot under test, the item level and the
	-- warbound check only when a term needs them
	local slot = {}

	local function IsUntilEquipped()
		if slot.untilEquipped == nil then
			slot.untilEquipped = not slot.info.isBound
					and select(2, GetWarboundInfo(slot.info.hyperlink, slot.bagID, slot.slotID))
				or false
		end
		return slot.untilEquipped
	end

	local function ItemLevelMatches(node)
		if slot.itemLevel == nil then
			slot.itemLevel = GetDisplayItemLevel(slot.info.hyperlink, slot.info.quality) or false
		end

		local itemLevel = slot.itemLevel
		if not itemLevel then
			return false
		end

		local op, low = node.op, node.low
		if op == "=" then
			return itemLevel == low
		elseif op == ">" then
			return itemLevel > low
		elseif op == ">=" then
			return itemLevel >= low
		elseif op == "<" then
			return itemLevel < low
		elseif op == "<=" then
			return itemLevel <= low
		end
		return itemLevel >= low and itemLevel <= node.high
	end

	local function TermMatches(node)
		local keyword, bindType, isBound = node.keyword, slot.bindType, slot.info.isBound
		local isAccount = bindType == ITEMBIND_TO_WOW_ACCOUNT
			or bindType == ITEMBIND_TO_BNET_ACCOUNT
			or bindType == ITEMBIND_TO_BNET_ACCOUNT_UNTIL_EQUIPPED

		-- BoP items with the separate account flag are warbound too (cached
		-- per slot, only looked up for the two keywords that need it)
		if
			not isAccount
			and bindType == Enum.ItemBind.OnAcquire
			and (keyword == "soulbound" or keyword == "warbound")
		then
			if slot.accountFlag == nil then
				slot.accountFlag = (API.IsItemBindToAccount and API.IsItemBindToAccount(slot.info.hyperlink)) == true
			end
			isAccount = slot.accountFlag
		end

		local match
		if keyword == "bop" then
			match = bindType == Enum.ItemBind.OnAcquire
		elseif keyword == "boa" then
			match = bindType == ITEMBIND_TO_WOW_ACCOUNT
		elseif keyword == "soulbound" then
			match = isBound and not isAccount
		elseif keyword == "warbound" then
			match = isBound and isAccount
		elseif keyword == "wue" then
			match = IsUntilEquipped()
		else
			match = bindType == ITEMBIND_ON_EQUIP and not isBound and not IsUntilEquipped()
		end

		if match and node.op then
			match = ItemLevelMatches(node)
		end
		return match and true or false
	end

	local function Matches(node)
		local nodeType = node.type
		if nodeType == "term" then
			return TermMatches(node)
		elseif nodeType == "not" then
			return not Matches(node.a)
		elseif nodeType == "and" then
			return Matches(node.a) and Matches(node.b)
		end
		return Matches(node.a) or Matches(node.b)
	end

	-- True when a slot is hidden by the active search: the bind query when
	-- one is typed, the native item-search filter otherwise
	function module.IsSearchFiltered(info, bagID, slotID)
		local query = ActiveQuery()
		if not query then
			return info.isFiltered
		end

		slot.info, slot.bagID, slot.slotID = info, bagID, slotID
		slot.bindType = info.hyperlink and select(14, API.GetItemInfo(info.hyperlink))
		slot.untilEquipped, slot.itemLevel, slot.accountFlag = nil, nil, nil

		return not Matches(query)
	end
end

-- Shared with the options preview (Options/Widgets/BagsPreview.lua)
module.GetDisplayItemLevel = GetDisplayItemLevel
module.GetBindText = GetBindText
module.PositionSlotText = PositionSlotText

-- Same junk definition Vendor Grays uses (module:IsJunkItem, JunkMarker.lua):
-- grey items plus marked ones, minus whatever can't be sold at all.
local function GetQuestAndJunkInfo(bagID, slotID, itemID, quality, hasNoValue, itemLink)
	local questID, isActiveQuest
	local questInfo = C_Container_GetContainerItemQuestInfo(bagID, slotID)
	if questInfo then
		questID = questInfo.questID
		isActiveQuest = questInfo.isActive
	end

	local isJunk = not hasNoValue and module:IsJunkItem(itemID, quality, itemLink, bagID, slotID)

	return questID, isActiveQuest, isJunk
end

-------------------------------------------------------------------------------
--  Category sub-grouping (expansion / equipment-set nesting within a category)
-------------------------------------------------------------------------------
-- The itemID -> set-name map itself now lives in CategoryClassifier.lua
-- (module.RebuildEquipmentSetItemMap/module:GetEquipmentSetName) since
-- ClassifyItem needs it too (Item Set Gear routing), not just this file's own
-- sub-header labeling.

-- expacID (15th return of GetItemInfo) maps to Blizzard's own localized
-- EXPANSION_NAME0.."11" globals, the same constants used by e.g. the class
-- trainer/PvP talent expansion filters.
local function GetItemExpansionInfo(itemID)
	if not itemID then
		return nil
	end

	local expacID = select(15, API.GetItemInfo(itemID))
	if not expacID then
		return nil
	end

	return _G["EXPANSION_NAME" .. expacID], expacID
end

-- Expansion logos (the wide 2:1 artwork from the login screen) used as the
-- sub-header icon; cached since the lookup runs for every nested item.
local expansionLogoCache = {}
local function GetExpansionLogo(expacID)
	if not expacID or not GetExpansionDisplayInfo then
		return nil
	end

	local logo = expansionLogoCache[expacID]
	if logo == nil then
		local info = GetExpansionDisplayInfo(expacID)
		logo = info and info.logo or false
		expansionLogoCache[expacID] = logo
	end

	return logo or nil
end

-- Both kinds of nesting are optional; a category only nests when its own
-- rule says so AND the matching option is on.
local function NestsByExpansion(cat)
	return (cat and cat.nestByExpansion and module.db.nestByExpansion) or false
end

local function NestsByEquipmentSet(cat)
	return (cat and cat.nestByEquipmentSet and module.db.nestByEquipmentSet) or false
end

-- "Sets as Own Sections": the set items leave their category (or group) and each
-- equipment set gets a section of its own right after it. Module fields, the
-- main chunk is at its locals limit.
function module.SplitsEquipmentSets(cat)
	return NestsByEquipmentSet(cat) and module.db.equipmentSetSections or false
end

module.EQUIP_SET_SECTION_PREFIX = "EQUIPSET:"

-- Appends one section per equipment set found in `items` (alphabetical, like
-- the sub-headers), items without a set name are skipped.
function module.AppendEquipmentSetSections(sections, items)
	local buckets, names = {}, {}
	for _, entry in ipairs(items) do
		local name = entry.subgroupName
		if name then
			if not buckets[name] then
				buckets[name] = {}
				tinsert(names, name)
			end
			tinsert(buckets[name], entry)
		end
	end
	tsort(names)

	for _, name in ipairs(names) do
		tinsert(sections, {
			key = module.EQUIP_SET_SECTION_PREFIX .. name,
			name = name,
			icon = module:GetEquipmentSetIcon(name) or "bags-icon-equipment",
			isAtlas = module:GetEquipmentSetIcon(name) == nil,
			items = buckets[name],
			isEquipSet = true,
		})
	end
end

-- Groups items sharing the same subgroupName (expansion name, or equipment
-- set name) into contiguous runs, items without one first/unsorted. Returns
-- the reordered items plus a list of { name, index } marking where a small
-- sub-header should be inserted before rendering that item.
local function GroupBySubgroup(items, nestByExpansion)
	local seen, nameOrder, orderedNames = {}, {}, {}
	local nameIcon, nameIsLogo = {}, {}

	for _, entry in ipairs(items) do
		local name = entry.subgroupName
		if name and not seen[name] then
			seen[name] = true
			nameOrder[name] = entry.subgroupOrder or 0
			nameIcon[name] = entry.subgroupIcon
			nameIsLogo[name] = entry.subgroupIconIsLogo
			tinsert(orderedNames, name)
		end
	end

	if #orderedNames == 0 then
		return items, nil
	end

	if nestByExpansion then
		tsort(orderedNames, function(a, b)
			return nameOrder[a] > nameOrder[b]
		end)
	else
		tsort(orderedNames)
	end

	local buckets, result = {}, {}
	for _, entry in ipairs(items) do
		if entry.subgroupName then
			buckets[entry.subgroupName] = buckets[entry.subgroupName] or {}
			tinsert(buckets[entry.subgroupName], entry)
		else
			tinsert(result, entry)
		end
	end

	local subHeaders = {}
	for _, name in ipairs(orderedNames) do
		local bucket = buckets[name]
		if bucket and #bucket > 0 then
			tinsert(subHeaders, {
				name = name,
				index = #result + 1,
				count = #bucket,
				icon = nameIcon[name],
				isLogo = nameIsLogo[name],
			})
			for _, entry in ipairs(bucket) do
				tinsert(result, entry)
			end
		end
	end

	return result, subHeaders
end

-- Item entries are recycled per scratch table: a refresh rebuilds every section from scratch,
-- so the entries of the previous one are free again. Bag and bank use separate scratch tables
-- and therefore separate pools, both windows can be open at once.
-- This file's main chunk is at Lua's limit of 200 locals, so the helpers live on the module.
do
	local entryPools = setmetatable({}, { __mode = "k" })

	function module.ResetItemEntryPool(scratch)
		local pool = entryPools[scratch]
		if not pool then
			pool = { used = 0 }
			entryPools[scratch] = pool
		end
		pool.used = 0
		return pool
	end

	function module.AcquireItemEntry(pool)
		local used = pool.used + 1
		pool.used = used

		local entry = pool[used]
		if entry then
			wipe(entry)
		else
			entry = {}
			pool[used] = entry
		end
		return entry
	end

	-- Reused for every refresh instead of a new lookup table each time
	module.categoryLookup = {}
end

local function CollectItemsFromBags(bagIDList, scratch)
	for k in pairs(scratch) do
		wipe(scratch[k])
	end
	local pool = module.ResetItemEntryPool(scratch)

	local searching = module.searchText and module.searchText ~= ""
	C_Container_SetItemSearch(searching and module.searchText or "")

	local catByKey = module.categoryLookup
	wipe(catByKey)
	for _, cat in ipairs(module:GetCategories()) do
		catByKey[cat.key] = cat
	end
	module:RebuildEquipmentSetItemMap()

	for _, bagID in ipairs(bagIDList) do
		local numSlots = C_Container_GetContainerNumSlots(bagID)

		for slotID = 1, numSlots do
			local info = C_Container_GetContainerItemInfo(bagID, slotID)

			if info and info.iconFileID and not (searching and module.IsSearchFiltered(info, bagID, slotID)) then
				local key = module:ClassifyItem(bagID, slotID, info.itemID, info.hyperlink, info.quality)
				if key then
					scratch[key] = scratch[key] or {}

					local cat = catByKey[key]
					local subgroupName, subgroupOrder, subgroupIcon, subgroupIconIsLogo
					if NestsByExpansion(cat) then
						subgroupName, subgroupOrder = GetItemExpansionInfo(info.itemID)
						subgroupIcon = GetExpansionLogo(subgroupOrder)
						subgroupIconIsLogo = true
					elseif NestsByEquipmentSet(cat) then
						subgroupName = module:GetEquipmentSetName(info.itemID)
						subgroupIcon = module:GetEquipmentSetIcon(subgroupName)
					end

					local questID, isActiveQuest, isJunk =
						GetQuestAndJunkInfo(bagID, slotID, info.itemID, info.quality, info.hasNoValue, info.hyperlink)

					local isWarbound, isUntilEquipped = GetWarboundInfo(info.hyperlink, bagID, slotID)

					local isNew = API.IsNewItem(bagID, slotID) or newItemSnapshot[bagID * 1000 + slotID] or false
					if isNew then
						MarkItemRecent(info.itemID)
					end

					local entry = module.AcquireItemEntry(pool)
					entry.bagID = bagID
					entry.slotID = slotID
					entry.itemID = info.itemID
					entry.itemLink = info.hyperlink
					entry.icon = info.iconFileID
					entry.count = info.stackCount
					entry.quality = info.quality
					entry.isLocked = info.isLocked
					entry.isNew = isNew
					entry.isRecent = module:IsRecentItem(info.itemID) and not (isJunk and module.HideJunkFromRecent())
					entry.itemLevel = module.db.itemLevel.enable and GetDisplayItemLevel(info.hyperlink, info.quality)
						or nil
					entry.bindText = module.db.itemInfo.enable
							and GetBindText(info.hyperlink, info.isBound, isUntilEquipped)
						or nil
					entry.isWarbound = isWarbound
					entry.isBound = info.isBound
					entry.isUntilEquipped = isUntilEquipped
					entry.subgroupName = subgroupName
					entry.subgroupOrder = subgroupOrder
					entry.subgroupIcon = subgroupIcon
					entry.subgroupIconIsLogo = subgroupIconIsLogo
					entry.questID = questID
					entry.isActiveQuest = isActiveQuest
					entry.isJunk = isJunk
					tinsert(scratch[key], entry)
				end
			end
		end
	end

	return scratch
end

local function CollectItems()
	local items = CollectItemsFromBags(module:GetShownBagIDs(), categoryItemsScratch)
	module.UpdateCarriedItems()
	return items
end

local function BuildCategorySectionsFrom(itemsByCategory)
	local db = module.db
	local categories = module:GetCategories()
	local sections = {}

	if db.showPinned then
		local pinned = {}
		for _, cat in ipairs(categories) do
			for _, entry in ipairs(itemsByCategory[cat.key] or {}) do
				if module:IsItemPinned(entry.itemID) then
					tinsert(pinned, entry)
				end
			end
		end

		if #pinned > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = module.PinnedCategory.key,
				name = module.PinnedCategory.name,
				icon = module.PinnedCategory.icon,
				isAtlas = true,
				items = pinned,
			})
		end
	end

	if db.showRecent then
		local recent = {}
		for _, cat in ipairs(categories) do
			for _, entry in ipairs(itemsByCategory[cat.key] or {}) do
				if entry.isRecent then
					tinsert(recent, entry)
				end
			end
		end

		if #recent > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = module.RecentCategory.key,
				name = module.RecentCategory.name,
				icon = module.RecentCategory.icon,
				isAtlas = true,
				items = recent,
				showClear = #recent > 0,
			})
		end
	end

	-- Category groups (e.g. "Equipment") merge several categories' items
	-- into one combined content section; the sidebar still lists each member
	-- underneath the group as its own indented, clickable row (see the
	-- isGroup handling in RefreshCategoryFrame).
	local emittedGroups = {}

	for _, cat in ipairs(categories) do
		local group = module:GetCategoryGroupForKey(cat.key)

		if group then
			if not emittedGroups[group.key] then
				emittedGroups[group.key] = true

				local mergedItems, groupMembers = {}, {}
				local hasNesting, nestByExpansion = false, false
				local setItems

				for _, memberKey in ipairs(group.members) do
					local memberCat = module:FindCategory(memberKey)
					local memberItems = itemsByCategory[memberKey] or {}
					local splitsSets = module.SplitsEquipmentSets(memberCat)

					if splitsSets then
						setItems = setItems or {}
					end
					for _, entry in ipairs(memberItems) do
						if splitsSets and entry.subgroupName then
							tinsert(setItems, entry)
						else
							tinsert(mergedItems, entry)
						end
					end

					if memberCat then
						if NestsByEquipmentSet(memberCat) and not splitsSets then
							hasNesting = true
						end
						if NestsByExpansion(memberCat) then
							hasNesting, nestByExpansion = true, true
						end
					end

					tinsert(groupMembers, {
						key = memberKey,
						name = memberCat and memberCat.name or memberKey,
						icon = memberCat and memberCat.icon,
						isAtlas = memberCat and memberCat.isAtlas,
						count = #memberItems,
					})
				end

				local subHeaders
				if hasNesting then
					mergedItems, subHeaders = GroupBySubgroup(mergedItems, nestByExpansion)
				end

				if #mergedItems > 0 or not db.hideEmptyCategories then
					tinsert(sections, {
						key = group.key,
						name = module:GetGroupName(group),
						icon = group.icon,
						isAtlas = group.isAtlas,
						items = mergedItems,
						subHeaders = subHeaders,
						isGroup = true,
						groupMembers = groupMembers,
					})
				end
				if setItems then
					module.AppendEquipmentSetSections(sections, setItems)
				end
			end
		else
			local items = itemsByCategory[cat.key] or {}
			local splitsSets = module.SplitsEquipmentSets(cat)
			local setItems
			if splitsSets then
				local rest = {}
				setItems = {}
				for _, entry in ipairs(items) do
					tinsert(entry.subgroupName and setItems or rest, entry)
				end
				items = rest
			end
			-- The keyring stays listed while empty, it's a fixed container
			-- like a bag rather than an item type that may or may not exist
			if #items > 0 or not db.hideEmptyCategories or cat.isUser or cat.isKeyring then
				local subHeaders
				if NestsByExpansion(cat) or (NestsByEquipmentSet(cat) and not splitsSets) then
					items, subHeaders = GroupBySubgroup(items, NestsByExpansion(cat))
				end
				tinsert(sections, {
					key = cat.key,
					name = cat.name,
					icon = cat.icon,
					isAtlas = cat.isAtlas,
					items = items,
					subHeaders = subHeaders,
				})
			end
			if setItems then
				module.AppendEquipmentSetSections(sections, setItems)
			end
		end
	end

	return sections
end

local function BuildCategorySections()
	return BuildCategorySectionsFrom(CollectItems())
end

-------------------------------------------------------------------------------
--  Bag view (group by physical bag instead of category)
-------------------------------------------------------------------------------
local bagItemsScratch = {}

local function CollectItemsByBagFrom(bagIDList, scratch)
	for k in pairs(scratch) do
		wipe(scratch[k])
	end
	local pool = module.ResetItemEntryPool(scratch)

	local searching = module.searchText and module.searchText ~= ""
	C_Container_SetItemSearch(searching and module.searchText or "")

	for _, bagID in ipairs(bagIDList) do
		local numSlots = C_Container_GetContainerNumSlots(bagID)

		for slotID = 1, numSlots do
			local info = C_Container_GetContainerItemInfo(bagID, slotID)

			if info and info.iconFileID and not (searching and module.IsSearchFiltered(info, bagID, slotID)) then
				scratch[bagID] = scratch[bagID] or {}

				local questID, isActiveQuest, isJunk =
					GetQuestAndJunkInfo(bagID, slotID, info.itemID, info.quality, info.hasNoValue, info.hyperlink)

				local isWarbound, isUntilEquipped = GetWarboundInfo(info.hyperlink, bagID, slotID)

				local isNew = API.IsNewItem(bagID, slotID) or newItemSnapshot[bagID * 1000 + slotID] or false
				if isNew then
					MarkItemRecent(info.itemID)
				end

				local entry = module.AcquireItemEntry(pool)
				entry.bagID = bagID
				entry.slotID = slotID
				entry.itemID = info.itemID
				entry.itemLink = info.hyperlink
				entry.icon = info.iconFileID
				entry.count = info.stackCount
				entry.quality = info.quality
				entry.isLocked = info.isLocked
				entry.isNew = isNew
				entry.isRecent = module:IsRecentItem(info.itemID) and not (isJunk and module.HideJunkFromRecent())
				entry.itemLevel = module.db.itemLevel.enable and GetDisplayItemLevel(info.hyperlink, info.quality)
					or nil
				entry.bindText = module.db.itemInfo.enable
						and GetBindText(info.hyperlink, info.isBound, isUntilEquipped)
					or nil
				entry.isWarbound = isWarbound
				entry.isBound = info.isBound
				entry.isUntilEquipped = isUntilEquipped
				entry.questID = questID
				entry.isActiveQuest = isActiveQuest
				entry.isJunk = isJunk
				-- Only used to check the "Hide in All Items" flag below,
				-- not shown/used anywhere in the bag-grouped view itself.
				entry.categoryKey = module:ClassifyItem(bagID, slotID, info.itemID, info.hyperlink, info.quality)
				tinsert(scratch[bagID], entry)
			end
		end
	end

	return scratch
end

local function CollectItemsByBag()
	local items = CollectItemsByBagFrom(module:GetShownBagIDs(), bagItemsScratch)
	module.UpdateCarriedItems()
	return items
end

-- Character/Warband bank tabs can have a custom icon/name set by the player
-- (via right-click "Edit Tab" on the real Blizzard bank frame) -
-- C_Bank.FetchPurchasedBankTabData returns that per-tab data (field .ID is
-- the bagID), same source ElvUI itself reads for its own bank tab buttons
-- (Bags.lua, B:BankTab_PurchasedData).
local bankTabDataScratch = {}
local function GetBankTabInfo(bagID)
	if not BankAPI.FetchPurchasedTabData then
		return nil
	end

	local bankType
	if module.BankBagIDSet[bagID] then
		bankType = CHARACTER_BANK_TYPE
	elseif module.WarbandBagIDSet[bagID] then
		bankType = WARBAND_BANK_TYPE
	else
		return nil
	end

	wipe(bankTabDataScratch)
	local tabs = BankAPI.FetchPurchasedTabData(bankType)
	if tabs then
		for _, data in ipairs(tabs) do
			bankTabDataScratch[data.ID] = data
		end
	end

	return bankTabDataScratch[bagID]
end

-- Reagent bag keeps its own dedicated icon (matches the Reagent Bag category);
-- the backpack gets ElvUI's flat backpack icon; a bank tab uses its own
-- (possibly player-customized) icon; every other bag shows the actual equipped
-- bag's own icon, same as looking at your character panel.
local function GetBagIcon(bagID)
	if bagID == 0 then
		return E.Media.Textures.Backpack
	end

	if bagID == module.ReagentContainer then
		return 132854
	end

	if bagID == module.KeyringContainer then
		return 134237 -- Interface/ICONS/INV_Misc_Key_03
	end

	-- WoW Forever bank: the bag in that bank bag slot, the base bank has none
	local isForeverBank, _, foreverIcon = module.GetForeverBankBagInfo(bagID)
	if isForeverBank then
		return foreverIcon or E.Media.Textures.Backpack
	end

	local bankInfo = GetBankTabInfo(bagID)
	if bankInfo and bankInfo.icon then
		return bankInfo.icon
	end

	local invID = C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bagID)
	local texture = invID and GetInventoryItemTexture("player", invID)
	return texture or E.Media.Textures.Backpack
end

local function GetBagDisplayName(bagID)
	if bagID == 0 then
		return _G.BACKPACK_TOOLTIP or L["Backpack"]
	end

	if bagID == module.ReagentContainer then
		return L["Reagent Bag"]
	end

	if bagID == module.KeyringContainer then
		return _G.KEYRING
	end

	local isForeverBank, foreverName = module.GetForeverBankBagInfo(bagID)
	if isForeverBank and foreverName then
		return foreverName
	end

	local bankInfo = GetBankTabInfo(bagID)
	if bankInfo and bankInfo.name then
		return bankInfo.name
	end

	return C_Container.GetBagName(bagID) or format(L["Bag %d"], bagID)
end

-------------------------------------------------------------------------------
--  Bag Bar popout (quick glance at equipped bags, toggled from the title bar)
-------------------------------------------------------------------------------
local BAG_BAR_BUTTON_SIZE, BAG_BAR_SPACING = 30, 4
module.BAG_BAR_BUTTON_SIZE, module.BAG_BAR_SPACING = BAG_BAR_BUTTON_SIZE, BAG_BAR_SPACING

-- Tri-state helper for a fixed-length bank/warband tab list (purchased / next
-- purchasable / locked) - shared by the Bank frame's own sidebar tab rows
-- (BankFrame.lua). C_Bank.PurchaseBankTab always buys "the next" tab, there's no
-- per-tab selection, so only the slot right after the last purchased one can
-- ever be "purchasable"; anything further out stays "locked" until that one
-- is bought (same one-step-at-a-time reveal Blizzard's own tab bar uses).
local function GetBankTabSlotState(bagIDList, bankType, index)
	local bagID = bagIDList[index]
	if not bagID then
		return nil
	end

	local purchasedCount = (bankType and BankAPI.FetchNumPurchasedTabs) and BankAPI.FetchNumPurchasedTabs(bankType)
		or #bagIDList

	if index <= purchasedCount then
		return "purchased", bagID
	elseif index == purchasedCount + 1 and bankType and BankAPI.CanPurchaseTab and BankAPI.CanPurchaseTab(bankType) then
		return "purchasable", bankType
	end

	return "locked"
end

module.GetBankTabSlotState = GetBankTabSlotState

-- Bank/Warband tabs now live in the Bank frame's own sidebar (BankFrame.lua),
-- so this popout only ever needs to show the player's regular equipped bags.
function module:ConstructBagBarPopout()
	if module.bagBarPopout then
		return module.bagBarPopout
	end

	-- Kept local to this function: the file is close to Lua 5.1's limit of
	-- 200 locals per scope.
	local function GetBagInventoryID(bagID)
		if not bagID or bagID == 0 then
			return nil
		end

		return C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bagID)
	end

	-- Returns true when there was an item on the cursor to place
	local function BagBarButton_PutCursorItem(self)
		if not (self.bagID and CursorHasItem()) then
			return false
		end

		if self.bagID == 0 then
			_G.PutItemInBackpack()
		else
			local invID = GetBagInventoryID(self.bagID)
			if invID then
				_G.PutItemInBag(invID)
			end
		end

		return true
	end

	local function BagBarButton_OnDragStart(self)
		local invID = GetBagInventoryID(self.bagID)
		if invID then
			_G.PickupBagFromSlot(invID)
		end
	end

	local f = CreateFrame("Frame", "MER_BagCategoriesBagBar", E.UIParent)
	f:SetFrameStrata("DIALOG")
	pcall(f.SetTemplate, f, "Transparent")
	WS:CreateShadow(f)
	f:Hide()

	f.buttons = {}
	for i = 1, #BAG_IDS do
		local btn = CreateFrame("Button", nil, f)
		btn:Size(BAG_BAR_BUTTON_SIZE, BAG_BAR_BUTTON_SIZE)
		btn:Point("LEFT", BAG_BAR_SPACING + (i - 1) * (BAG_BAR_BUTTON_SIZE + BAG_BAR_SPACING), 0)
		pcall(btn.SetTemplate, btn)

		btn.tex = btn:CreateTexture(nil, "ARTWORK")
		btn.tex:SetInside()
		btn.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		btn.count = btn:CreateFontString(nil, "OVERLAY")
		btn.count:FontTemplate(nil, 10, "OUTLINE")
		btn.count:Point("BOTTOMRIGHT", -1, 1)

		btn:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")

		-- Same as Blizzard's bag slots: an item on the cursor goes into that
		-- slot (a bag gets equipped / swapped in, anything else is put into
		-- the bag), and an equipped bag can be dragged out.
		btn:RegisterForDrag("LeftButton")
		btn:SetScript("OnDragStart", BagBarButton_OnDragStart)
		btn:SetScript("OnReceiveDrag", BagBarButton_PutCursorItem)

		btn:SetScript("OnClick", function(self)
			if not self.bagID then
				return
			end

			if BagBarButton_PutCursorItem(self) then
				return
			end

			module.db.viewMode = "BAG"
			module:RefreshCategoryFrame()
			module:ScrollToCategory("BAG_" .. self.bagID)
		end)

		btn:SetScript("OnEnter", function(self)
			if GameTooltip:IsForbidden() or not self.bagID then
				return
			end

			local numSlots = C_Container_GetContainerNumSlots(self.bagID)
			local freeSlots = C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumFreeSlots(self.bagID)
				or numSlots

			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(
				format("%s (%d/%d)", GetBagDisplayName(self.bagID), numSlots - freeSlots, numSlots),
				1,
				1,
				1
			)
			GameTooltip:Show()

			module.hoveredBagID = self.bagID
			RefreshSlotDim()
		end)
		btn:SetScript("OnLeave", function()
			GameTooltip_Hide()
			module.hoveredBagID = nil
			RefreshSlotDim()
		end)

		f.buttons[i] = btn
	end

	-- Forever's keyring sits after the bags. A click shows or hides it in the
	-- bag frame, a key on the cursor goes into the keyring instead.
	if module.KeyringContainer then
		local function Keyring_PutCursorItem()
			if not CursorHasItem() then
				return false
			end

			if _G.PutKeyInKeyRing then
				_G.PutKeyInKeyRing()
			end

			return true
		end

		local function Keyring_OnEnter(self)
			if module:IsKeyringShown() then
				module.hoveredBagID = self.bagID
				RefreshSlotDim()
			end

			if GameTooltip:IsForbidden() then
				return
			end

			local numSlots = C_Container_GetContainerNumSlots(self.bagID)
			local usedSlots = 0
			for slotID = 1, numSlots do
				local info = C_Container_GetContainerItemInfo(self.bagID, slotID)
				if info and info.iconFileID then
					usedSlots = usedSlots + 1
				end
			end

			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(format("%s (%d/%d)", _G.KEYRING, usedSlots, numSlots), 1, 1, 1)
			GameTooltip:AddDoubleLine(L["Left Click:"], L["Show / hide keyring"], 1, 1, 1)
			GameTooltip:Show()
		end

		local btn = CreateFrame("Button", nil, f)
		btn:Size(BAG_BAR_BUTTON_SIZE, BAG_BAR_BUTTON_SIZE)
		pcall(btn.SetTemplate, btn)
		btn.bagID = module.KeyringContainer

		btn.tex = btn:CreateTexture(nil, "ARTWORK")
		btn.tex:SetInside()
		btn.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		btn.tex:SetTexture(GetBagIcon(btn.bagID))

		btn.count = btn:CreateFontString(nil, "OVERLAY")
		btn.count:FontTemplate(nil, 10, "OUTLINE")
		btn.count:Point("BOTTOMRIGHT", -1, 1)

		btn:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")

		btn:SetScript("OnReceiveDrag", Keyring_PutCursorItem)
		btn:SetScript("OnClick", function(self)
			if Keyring_PutCursorItem() then
				return
			end

			module.db.showKeyring = not module:IsKeyringShown()
			module.hoveredBagID = nil
			module:InvalidateCategoryCache()
			module:RefreshCategoryFrame()
			module:RefreshBagBarPopout()
			Keyring_OnEnter(self)
		end)
		btn:SetScript("OnEnter", Keyring_OnEnter)
		btn:SetScript("OnLeave", function()
			GameTooltip_Hide()
			module.hoveredBagID = nil
			RefreshSlotDim()
		end)

		f.keyringButton = btn
	end

	module.bagBarPopout = f
	return f
end

function module:RefreshBagBarPopout()
	local f = module.bagBarPopout
	if not f then
		return
	end

	for i, btn in ipairs(f.buttons) do
		local bagID = BAG_IDS[i]
		btn.bagID = bagID

		if bagID then
			btn.tex:SetTexture(GetBagIcon(bagID))
			local freeSlots = C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumFreeSlots(bagID)
			btn.count:SetText(freeSlots or "")
			btn:Show()
		else
			btn:Hide()
		end
	end

	local numButtons = #BAG_IDS
	local keyring = f.keyringButton
	if keyring then
		numButtons = numButtons + 1

		keyring:ClearAllPoints()
		keyring:Point("LEFT", BAG_BAR_SPACING + #BAG_IDS * (BAG_BAR_BUTTON_SIZE + BAG_BAR_SPACING), 0)

		local freeSlots = C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumFreeSlots(keyring.bagID)
		keyring.count:SetText(freeSlots or "")

		-- Greyed out while the keyring is hidden from the bag frame
		local shown = module:IsKeyringShown()
		keyring.tex:SetDesaturated(not shown)
		keyring.tex:SetAlpha(shown and 1 or 0.5)
	end

	f:Size(
		numButtons * (BAG_BAR_BUTTON_SIZE + BAG_BAR_SPACING) + BAG_BAR_SPACING,
		BAG_BAR_BUTTON_SIZE + BAG_BAR_SPACING * 2
	)
end

function module:ToggleBagBarPopout()
	local f = module:ConstructBagBarPopout()
	if f:IsShown() then
		f:Hide()
		return
	end

	module:RefreshBagBarPopout()
	f:ClearAllPoints()
	f:Point("BOTTOM", module.bagBarButton, "TOP", 0, 4)
	f:Show()
end

-- alwaysShow bypasses hideEmptyCategories for the per-bag sections only
-- (Pinned/Recent still respect it) - the bank frame's tab view wants every
-- purchased tab listed even when empty, since a physical tab's identity
-- doesn't depend on its current contents the way a soft category's does.
-- skipSidebarRows marks each bag section so RenderCategorySections doesn't
-- also give it a row in the scrollable sidebar - the bank frame already has
-- its own fixed per-tab rows for that (see BankFrame.lua), so a second,
-- scroll-to-section row per tab would just be a confusing duplicate; the
-- regular bag frame's own MultiBag mode has no such fixed rows and still
-- wants them, so it's an opt-in flag rather than the default.
local function BuildBagSectionsFrom(bagIDList, itemsByBag, alwaysShow, skipSidebarRows)
	local db = module.db
	local sections = {}

	-- Pinned/Recent stay useful (and stay at the top) regardless of grouping.
	if db.showPinned then
		local pinned = {}
		for _, bagID in ipairs(bagIDList) do
			for _, entry in ipairs(itemsByBag[bagID] or {}) do
				if module:IsItemPinned(entry.itemID) then
					tinsert(pinned, entry)
				end
			end
		end

		if #pinned > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = module.PinnedCategory.key,
				name = module.PinnedCategory.name,
				icon = module.PinnedCategory.icon,
				isAtlas = true,
				items = pinned,
			})
		end
	end

	if db.showRecent then
		local recent = {}
		for _, bagID in ipairs(bagIDList) do
			for _, entry in ipairs(itemsByBag[bagID] or {}) do
				if entry.isRecent then
					tinsert(recent, entry)
				end
			end
		end

		if #recent > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = module.RecentCategory.key,
				name = module.RecentCategory.name,
				icon = module.RecentCategory.icon,
				isAtlas = true,
				items = recent,
				showClear = #recent > 0,
			})
		end
	end

	for _, bagID in ipairs(bagIDList) do
		local items = itemsByBag[bagID] or {}
		if alwaysShow or #items > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = "BAG_" .. bagID,
				name = GetBagDisplayName(bagID),
				icon = GetBagIcon(bagID),
				isBagSection = true,
				skipSidebarRow = skipSidebarRows or nil,
				items = items,
			})
		end
	end

	return sections
end

local function BuildBagSections()
	return BuildBagSectionsFrom(module:GetShownBagIDs(), CollectItemsByBag())
end

-------------------------------------------------------------------------------
--  All Items view (flat, ungrouped list)
-------------------------------------------------------------------------------
module.AllItemsCategory = { key = "ALL_ITEMS", name = L["All Items"], icon = E.Media.Textures.Backpack }

-- A category (or the group it belongs to, e.g. "Equipment") can be flagged
-- via its context menu to not show up in the flat "All Items" view, while
-- still appearing normally in OneBag/MultiBag.
local function IsCategoryHiddenFromAllItems(categoryKey)
	if not categoryKey then
		return false
	end

	if module:IsHiddenFromAllItems(categoryKey) then
		return true
	end

	local group = module:GetCategoryGroupForKey(categoryKey)
	return group and module:IsHiddenFromAllItems(group.key) or false
end

local function BuildFlatSectionsFrom(bagIDList, itemsByBag)
	local db = module.db
	local sections = {}

	if db.showPinned then
		local pinned = {}
		for _, bagID in ipairs(bagIDList) do
			for _, entry in ipairs(itemsByBag[bagID] or {}) do
				if module:IsItemPinned(entry.itemID) then
					tinsert(pinned, entry)
				end
			end
		end

		if #pinned > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = module.PinnedCategory.key,
				name = module.PinnedCategory.name,
				icon = module.PinnedCategory.icon,
				isAtlas = true,
				items = pinned,
			})
		end
	end

	if db.showRecent then
		local recent = {}
		for _, bagID in ipairs(bagIDList) do
			for _, entry in ipairs(itemsByBag[bagID] or {}) do
				if entry.isRecent then
					tinsert(recent, entry)
				end
			end
		end

		if #recent > 0 or not db.hideEmptyCategories then
			tinsert(sections, {
				key = module.RecentCategory.key,
				name = module.RecentCategory.name,
				icon = module.RecentCategory.icon,
				isAtlas = true,
				items = recent,
				showClear = #recent > 0,
			})
		end
	end

	local allItems = {}
	for _, bagID in ipairs(bagIDList) do
		for _, entry in ipairs(itemsByBag[bagID] or {}) do
			-- "Hide in All Items" (category/group context menu) only affects
			-- this flat view - OneBag/MultiBag still show everything.
			if not IsCategoryHiddenFromAllItems(entry.categoryKey) then
				tinsert(allItems, entry)
			end
		end
	end

	tinsert(sections, {
		key = module.AllItemsCategory.key,
		name = module.AllItemsCategory.name,
		icon = module.AllItemsCategory.icon,
		items = allItems,
	})

	return sections
end

local function BuildFlatSections()
	return BuildFlatSectionsFrom(module:GetShownBagIDs(), CollectItemsByBag())
end

-- Panels that hand over one bag slot at a time (mail, trade, auction house,
-- vendor, bank, guild bank): a merged slot button only passes along the one
-- slot behind it, so three merged stacks would mail/sell exactly one. While
-- any of them is open, duplicates stay split.
module.openItemPanels = {}

local ITEM_PANEL_EVENTS = {
	MAIL_SHOW = { "mail", true },
	MAIL_CLOSED = { "mail", false },
	TRADE_SHOW = { "trade", true },
	TRADE_CLOSED = { "trade", false },
	AUCTION_HOUSE_SHOW = { "auction", true },
	AUCTION_HOUSE_CLOSED = { "auction", false },
	MERCHANT_SHOW = { "merchant", true },
	MERCHANT_CLOSED = { "merchant", false },
	GUILDBANKFRAME_OPENED = { "guildbank", true },
	GUILDBANKFRAME_CLOSED = { "guildbank", false },
}
module.ITEM_PANEL_EVENTS = ITEM_PANEL_EVENTS

function module:SetItemPanelOpen(key, open)
	if (module.openItemPanels[key] or false) == open then
		return
	end

	module.openItemPanels[key] = open or nil

	-- The mailbox opens on the Inbox tab, the mail check only applies on the
	-- Send tab, and switching tabs fires no event of its own
	if key == "mail" and open and not module.sendMailHooked and _G.SendMailFrame then
		module.sendMailHooked = true
		_G.SendMailFrame:HookScript("OnShow", module.EvaluateItemContext)
		_G.SendMailFrame:HookScript("OnHide", module.EvaluateItemContext)
	end

	-- Before the refreshes below, which dim the slots from it
	module.EvaluateItemContext()

	if module.frame and module.frame:IsShown() then
		module:RefreshCategoryFrame()
	end
	if module.bankFrame and module.bankFrame:IsShown() then
		module:RefreshBankCategoryFrame()
	end
end

function module:OnItemPanelEvent(event)
	local panel = ITEM_PANEL_EVENTS[event]
	if panel then
		module:SetItemPanelOpen(panel[1], panel[2])
		-- New Items Only: traded items can land after the window closes. Set
		-- after the refresh above, so the grace covers the pass that sees them.
		if event == "TRADE_CLOSED" and module.db.recentNewOnly then
			module.recentTradeArrival = true
		end
	end
end

local function AnyItemPanelOpen()
	if next(module.openItemPanels) ~= nil then
		return true
	end

	-- The bank counts as one of those panels, but it has its own event
	-- handlers already (OnBankOpened/OnBankClosed) - read its state instead
	-- of duplicating them here.
	return module.isBankOpen and true or false
end

-- Collapses identical stacks (same item link) into one button showing the
-- combined count; the button still acts on the first stack's bag/slot, which
-- is why this is off while an item panel is open. Gear is left alone: two
-- copies of the same piece are still two separate things to compare, equip
-- or hand in, and the reference behaves the same way.
-- Items split in this session, keyed by link: shown as separate stacks
-- until the bag window closes, so a split is actually visible.
module.unmergedLinks = {}

-- Crafted items carry the crafter's GUID in their link, so two stacks made by
-- different players would never merge. The key drops that GUID but keeps the
-- item's quality and bonuses. A module field: this file is at the 200 locals limit.
function module.GetItemMergeKey(link)
	if not link or not link:find(":Player-", 1, true) then
		return link
	end

	return (link:gsub("(|Hitem:[^|]-):Player%-%d+%-%x+([:|])", "%1:%2", 1))
end

-- Reagent Bag Icon styles, in option order: profession icons (named after the
-- game's own profession names) and a few golden symbols. Module fields: this
-- file is at the 200 locals limit.
module.REAGENT_BADGE_STYLES = {
	"GOLDLEAF",
	"GOLDNUGGET",
	"GOLDHAMMER",
	"PROFESSION",
	"Herbalism",
	"Mining",
	"Skinning",
	"Alchemy",
	"Tailoring",
	"Leatherworking",
	"Enchanting",
	"Blacksmithing",
	"Engineering",
	"Jewelcrafting",
	"Inscription",
}

module.REAGENT_BADGE_ATLAS = {
	GOLDLEAF = "Professions_Tracking_Herb",
	GOLDNUGGET = "Professions_Tracking_Ore",
	GOLDHAMMER = "Professions-Crafting-Orders-Icon",
	PROFESSION = "profession",
}

-- The atlas of the chosen style while the option is on, else nil
function module.GetReagentBadgeAtlas()
	local style = module.db.effects.reagentBadge
	if not style or style == "NONE" then
		return nil
	end

	return module.REAGENT_BADGE_ATLAS[style] or ("worldquest-icon-" .. strlower(style))
end

-- Only items that really sit in the reagent bag get it (the offline bank keeps
-- the bag ID too); it moves left of the Warband marker when both show.
function module.PaintReagentBadge(btn, entry, iconSize)
	local badge = btn.reagentBadge
	local atlas = entry.bagID == module.ReagentContainer and module.GetReagentBadgeAtlas()
	if not atlas then
		badge:Hide()
		return
	end

	if badge.atlas ~= atlas then
		badge.atlas = atlas
		badge:SetAtlas(atlas)
	end
	badge:SetSize(iconSize * 0.4, iconSize * 0.4)

	local anchor = btn.iconFrame or btn
	badge:ClearAllPoints()
	if btn.warboundIcon:IsShown() then
		badge:Point("TOPRIGHT", btn.warboundIcon, "TOPLEFT", -1, 0)
	else
		badge:Point("TOPRIGHT", anchor, "TOPRIGHT", -1, -1)
	end
	badge:Show()
end

local function MergeDuplicateEntries(items)
	if not module.db.mergeDuplicates or AnyItemPanelOpen() then
		return items
	end

	-- With the Reagent Bag Icon on, reagent bag stacks only merge among
	-- themselves, else the badge would vanish into one combined stack
	local splitReagents = module.GetReagentBadgeAtlas() ~= nil
	local seen, merged = {}, {}
	for _, entry in ipairs(items) do
		local key = module.GetItemMergeKey(entry.itemLink)
		if key and not API.IsEquippableItem(entry.itemLink) and not module.unmergedLinks[key] then
			if splitReagents and entry.bagID == module.ReagentContainer then
				key = key .. "#reagent"
			end
			local existing = seen[key]
			if existing then
				-- Copy on first duplicate: the entry itself is also painted
				-- by the untouched bag views, which must keep the real
				-- per-slot count.
				if not existing.isMerged then
					local proxy = {}
					for field, value in pairs(existing) do
						proxy[field] = value
					end
					proxy.isMerged = true
					-- Every slot behind the merged button (KeepLayout.lua)
					proxy.slotKeys = { existing.bagID * 1000 + existing.slotID }
					merged[existing.mergeIndex] = proxy
					seen[key] = proxy
					proxy.mergeIndex = existing.mergeIndex
					existing = proxy
				end
				tinsert(existing.slotKeys, entry.bagID * 1000 + entry.slotID)

				existing.count = (existing.count or 1) + (entry.count or 1)
				existing.isNew = existing.isNew or entry.isNew
			else
				tinsert(merged, entry)
				entry.mergeIndex = #merged
				seen[key] = entry
			end
		else
			tinsert(merged, entry)
		end
	end

	return merged
end

-- Sidebar rows and section headers keep counting real stacks, so the numbers
-- don't change just because the view merges them.
-- A section can carry a manual item order when it has a stable identity to
-- store one under: the physical bag views and the flat All Items list don't,
-- Recent Items is ordered by when things arrived, and a section split into
-- expansion/set sub-headers is already arranged by those buckets.
local function GetSectionOrderKey(section)
	if
		section.isBagSection
		or section.key == module.RecentCategory.key
		or section.subHeaders
		or section.key == module.AllItemsCategory.key
		or (section.key == module.JUNK_KEY and module.IsJunkSortedByValue())
	then
		return nil
	end

	return section.key
end

local function MergeSectionItems(sections)
	module.orderedSectionItems = wipe(module.orderedSectionItems or {})

	for _, section in ipairs(sections) do
		section.itemCount = #section.items

		section.orderKey = GetSectionOrderKey(section)
		if section.orderKey then
			section.items = ApplyItemOrder(section.orderKey, section.items)
			module.orderedSectionItems[section.orderKey] = section.items
		end

		if not section.isBagSection then
			section.items = MergeDuplicateEntries(section.items)
		end

		-- Merging moves every item behind a merged stack forward, so the
		-- sub-headers (expansion/equipment set) look up where they start again.
		if section.subHeaders and #section.items ~= section.itemCount then
			for _, sub in ipairs(section.subHeaders) do
				for index, entry in ipairs(section.items) do
					if entry.subgroupName == sub.name then
						sub.index = index
						break
					end
				end
			end
		end

		if section.key == module.JUNK_KEY and module.IsJunkSortedByValue() then
			section.items = module.SortJunkByValue(section.items)
		end
	end

	return sections
end
module.MergeSectionItems = MergeSectionItems

local function BuildSections()
	local viewMode = module.db.viewMode

	local sections
	if viewMode == "BAG" then
		sections = BuildBagSections()
	elseif viewMode == "ALL" then
		sections = BuildFlatSections()
	else
		sections = BuildCategorySections()
	end

	return MergeSectionItems(module.ApplyJunkSection(sections, viewMode))
end

function module:SetSidebarCollapsed(collapsed)
	module.db.sidebarCollapsed = collapsed
	module:RefreshCategoryFrame()
end

-- Shared by both the bag and bank frames' sidebar category rows
-- (Sidebar_OnClick passes the clicked row's own ownerFrame/offsets); the two
-- positional defaults keep every other existing call site (the bag frame's
-- own Pinned-row shortcut, the Bag Bar's "jump to this bag" click) working
-- unchanged.
function module:ScrollToCategory(key, frame, offsets)
	frame = frame or module.frame
	offsets = offsets or module.categoryOffsets

	-- Jumping to a folded section unfolds it first (no point scrolling to a
	-- bare header). The refresh replaces the offsets table, so re-resolve it.
	local collapsed = module.db.collapsedSections
	local searching = module.searchText and module.searchText ~= ""
	if collapsed[key] and not searching then
		collapsed[key] = nil
		if frame == module.bankFrame then
			module:RefreshBankCategoryFrame()
			offsets = module.bankCategoryOffsets
		else
			module:RefreshCategoryFrame()
			offsets = module.categoryOffsets
		end
	end

	local offset = offsets and offsets[key]
	if offset and frame then
		frame.mainScroll:SetVerticalScroll(offset)
	end
end

-- Recent Items' clear button (section header, compact label): the list itself
-- is the tracked item IDs; the glow on top of it is the native flag OR our
-- open-time snapshot (see SnapshotNewItemsForBags), so all three have to go.
function module.ClearRecentSection(section)
	module:ClearRecentItems()
	for _, entry in ipairs(section.items) do
		API.RemoveNewItem(entry.bagID, entry.slotID)
		newItemSnapshot[entry.bagID * 1000 + entry.slotID] = nil
	end
end

-- A section header at y (Grid and List display). Returns the space it takes,
-- padding included, and whether the section is folded.
function module.SetupSectionHeader(ctx, header, section, y, searching)
	local db = module.db
	local headerFont = db.headerFont
	header.text:FontTemplate(headerFont.name, headerFont.size, headerFont.style)
	header:SetHeight(math.max(db.headerHeight, headerFont.size + 8))
	header:ClearAllPoints()
	header:Point("TOPLEFT", ctx.contentChild, "TOPLEFT", 0, -y)
	header:Point("TOPRIGHT", ctx.contentChild, "TOPRIGHT", 0, -y)
	header.text:SetText(format("%s |cff999999(%d)|r", section.name, section.itemCount or #section.items))
	SetCategoryIcon(header.icon, section)

	local collapsed = not searching and db.collapsedSections[section.key] and true or false
	header.sectionKey = section.key
	header.refresh = ctx.refresh
	header.searching = searching
	header.arrow:SetShown(not searching)
	header.arrow:SetRotation(collapsed and S.ArrowRotation.right or S.ArrowRotation.down)

	if section.showClear then
		header.clearButton:Show()
		header.clearButton:SetScript("OnClick", function()
			module.ClearRecentSection(section)
			ctx.refresh()
		end)
	else
		header.clearButton:Hide()
	end

	return header:GetHeight() + HEADER_PADDING, collapsed
end

-- An expansion/equipment-set sub-header at y. Returns its height.
function module.SetupSubHeader(ctx, subHeader, sub, y)
	local subHeaderFont = module.db.subHeaderFont
	subHeader.text:FontTemplate(subHeaderFont.name, subHeaderFont.size, subHeaderFont.style)
	subHeader:SetHeight(math.max(16, subHeaderFont.size + 5))
	subHeader:ClearAllPoints()
	subHeader:Point("TOPLEFT", ctx.contentChild, "TOPLEFT", 6, -y)
	subHeader:Point("TOPRIGHT", ctx.contentChild, "TOPRIGHT", -6, -y)
	subHeader.text:SetText(format("%s |cff999999(%d)|r", sub.name, sub.count))
	SetSubHeaderIcon(subHeader, module.db.effects.subHeaderIcons and sub.icon, sub.isLogo)
	local iconWidth = subHeader.icon:IsShown() and (subHeader.icon:GetWidth() + 4) or 0
	subHeader.bg:Width(
		math.max(subHeader.text:GetStringWidth() + iconWidth + 48, (ctx.contentChild:GetWidth() - 12) * 0.5)
	)

	return subHeader:GetHeight()
end

-- What dropping an item on a section's "+" does (pin it, or assign it to
-- that category), plus the tooltip saying so. Nothing for sections that are
-- just another arrangement of the same items (Recent, groups, bags, All Items).
function module.GetSectionAssignHandler(ctx, section)
	if section.key == module.PinnedCategory.key then
		return function(itemID)
			if not module:IsItemPinned(itemID) then
				module:TogglePinned(itemID)
			end
			ctx.refresh()
		end,
			L["Drag an item here to pin it."]
	end

	if
		section.key == module.RecentCategory.key
		or section.isGroup
		or section.isBagSection
		or section.isEquipSet
		or section.key == module.AllItemsCategory.key
	then
		return nil
	end

	-- Reagent Bag / Keyring follow their container, an assignment would only
	-- pull other items in (same exclusion as the Assign to Category menu)
	local cat = module:FindCategory(section.key)
	if cat and cat.containerID then
		return nil
	end

	local categoryKey = section.key
	return function(itemID)
		module:AssignItemToCategory(itemID, categoryKey)
		ctx.refresh()
	end,
		format(L["Drag an item here to assign it to %s."], section.name)
end

-- The Grid display: a header per section, the items in rows under it, and
-- "+" drop slots filling out each category's last row. Returns the height.
function module.RenderGridContent(ctx, sections, contentWidth)
	local db = module.db
	local pools = ctx.pools

	local columns = floor((contentWidth + db.itemSpacingH) / (db.itemSize + db.itemSpacingH))
	if columns < 1 then
		columns = 1
	end

	local slotIndex, headerIndex, subHeaderIndex, placeholderIndex = 0, 0, 0, 0
	local y = 0
	local searching = module.searchText and module.searchText ~= ""

	for _, section in ipairs(sections) do
		ctx.offsets[section.key] = y

		headerIndex = headerIndex + 1
		local headerHeight, collapsed =
			module.SetupSectionHeader(ctx, pools.AcquireHeader(headerIndex), section, y, searching)
		y = y + headerHeight

		local col = 0
		local rowStartY = y

		-- "+"/empty slots after a group of real items - drag an item onto
		-- one to assign it to this category (or pin it, for Pinned), without
		-- physically moving it in the bag. Computed up front so it can also
		-- close out each expansion/equipment-set sub-header's own row below,
		-- not just the section's very last one.
		local assignHandler, placeholderTooltip = module.GetSectionAssignHandler(ctx, section)

		local function PadRowWithPlaceholders()
			if not assignHandler then
				return
			end

			local placeholderCount = (col == 0) and columns or (columns - col)
			for i = 1, placeholderCount do
				placeholderIndex = placeholderIndex + 1
				local ph = pools.AcquirePlaceholder(placeholderIndex)
				ph:ClearAllPoints()
				ph:Size(db.itemSize)
				ph:Point("TOPLEFT", ctx.contentChild, "TOPLEFT", col * (db.itemSize + db.itemSpacingH), -rowStartY)
				ph.onAssign = assignHandler
				ph.tooltipText = placeholderTooltip
				local isAddSlot = i == 1
				ph.plusIcon:SetShown(isAddSlot)
				-- All of these accept a drop, but only the "+" one should
				-- visually read as an actual button - the rest stay
				-- transparent, purely there to fill the row out to full width.
				ph.restAlpha = isAddSlot and 1 or db.effects.placeholderAlpha
				ApplyDropHighlight(ph)

				col = col + 1
				if col >= columns then
					col = 0
					rowStartY = rowStartY + db.itemSize + db.itemSpacingV
				end
			end
		end

		if not collapsed and #section.items > 0 then
			local subHeaders = section.subHeaders
			local nextSubHeader = subHeaders and subHeaders[1]
			local nextSubHeaderPos = 2

			for itemIndex, entry in ipairs(section.items) do
				-- A subgroup (expansion/equipment-set name) always starts its
				-- own row, with a small indented header above its items -
				-- close out the previous group's row with placeholders first
				-- (a no-op the very first time, since col is still 0 then).
				if nextSubHeader and nextSubHeader.index == itemIndex then
					if itemIndex > 1 then
						PadRowWithPlaceholders()
					end

					if col > 0 then
						col = 0
						rowStartY = rowStartY + db.itemSize + db.itemSpacingV
					end

					subHeaderIndex = subHeaderIndex + 1
					local subHeader = pools.AcquireSubHeader(subHeaderIndex)
					rowStartY = rowStartY + module.SetupSubHeader(ctx, subHeader, nextSubHeader, rowStartY) + 2

					nextSubHeader = subHeaders[nextSubHeaderPos]
					nextSubHeaderPos = nextSubHeaderPos + 1
				end

				slotIndex = slotIndex + 1
				local btn = pools.AcquireSlot(slotIndex)
				UpdateSlotVisual(btn, entry)
				btn.orderKey = section.orderKey

				btn:ClearAllPoints()
				btn:Size(db.itemSize)
				btn:Point("TOPLEFT", ctx.contentChild, "TOPLEFT", col * (db.itemSize + db.itemSpacingH), -rowStartY)

				col = col + 1
				if col >= columns then
					col = 0
					rowStartY = rowStartY + db.itemSize + db.itemSpacingV
				end
			end
		end

		-- Closes out either the section's only group (no sub-headers) or the
		-- last sub-header group (earlier ones were already closed above).
		if not collapsed then
			PadRowWithPlaceholders()
		end

		if col > 0 then
			rowStartY = rowStartY + db.itemSize + db.itemSpacingV
		end
		y = rowStartY

		y = y + db.sectionSpacing
	end

	pools.ReleaseSlotsFrom(slotIndex + 1)
	pools.ReleasePlaceholdersFrom(placeholderIndex + 1)
	pools.ReleaseHeadersFrom(headerIndex + 1)
	pools.ReleaseSubHeadersFrom(subHeaderIndex + 1)

	return y
end

-- Shared layout core for the scrollable "category sections" part of a
-- sidebar+content pair (headers, sub-headers, item slots, sidebar category
-- rows) - used by both the bag frame's RefreshCategoryFrame and the bank
-- frame's own RefreshBankCategoryFrame (BankFrame.lua). Everything about
-- WHICH fixed rows sit above this (bag's ALL/CATEGORY/BAG switcher vs the
-- bank's tab list) stays specific to each frame and lives outside this
-- function; this only ever draws sections already built by BuildSections()/
-- the bank frame's own tab-section builder into ctx.contentChild/ctx.sidebarChild.
--
-- ctx fields: frame, contentChild, sidebarChild, pools (from CreatePoolSet),
-- pinnedRow, offsets (the table to record each section's scroll offset
-- into), width, sidebarWidth, displayMode ("GRID"/"LIST"/"COMPACT"), refresh
-- (the frame's own Refresh*Frame to re-invoke from a Recent-items Clear
-- button), sidebarBaseY (optional pixel offset to start category rows below -
-- the bank frame renders its own tab-selector rows into the same scrollable
-- sidebarChild ahead of these, see BankFrame.lua's RefreshBankCategoryFrame).
-- The sidebar is the same for every display; the content is drawn by
-- RenderGridContent above, or ListView.lua/CompactView.lua.
local function RenderCategorySections(ctx, sections)
	local db = module.db
	local pools = ctx.pools

	local contentWidth = ctx.width - ctx.sidebarWidth - 44
	ctx.contentChild:Width(contentWidth)

	-- Default to 0 up front: with hideEmptyCategories on, an empty Pinned
	-- section is omitted from `sections` entirely (see the builders), so the
	-- loop below never reaches the `ctx.pinnedRow.count:SetText(...)` branch
	-- for it - unpinning the last item would otherwise leave the sidebar
	-- shortcut's count stuck at its previous, now-stale value.
	ctx.pinnedRow.count:SetText(0)

	local sidebarIndex = 0
	for _, section in ipairs(sections) do
		-- Pinned Items has its own fixed shortcut row above the scrollable
		-- list (see ConstructFrame/ConstructBankFrame), so it's excluded from
		-- the scrollable sidebar rows here - only its content header/items
		-- still render. skipSidebarRow (bank tab sections) is the same idea:
		-- a fixed row already exists elsewhere for it.
		if section.key == module.PinnedCategory.key then
			ctx.pinnedRow.count:SetText(section.itemCount or #section.items)
		elseif not section.skipSidebarRow then
			sidebarIndex = sidebarIndex + 1
			-- Bag sections aren't reorderable either (no persisted "bag order"
			-- concept, and physical bags aren't user-defined categories).
			pools.SetupSidebarCategoryRow(
				sidebarIndex,
				0,
				section.key,
				section.name,
				section.icon,
				section.isAtlas,
				section.itemCount or #section.items,
				section.key:find("^USER_") and true or false,
				section.key == module.RecentCategory.key
					or section.key == module.AllItemsCategory.key
					or section.isBagSection == true
					or section.isEquipSet == true
					or section.isGroup == true,
				section.isGroup,
				nil,
				ctx.sidebarBaseY
			)

			-- A category group ("Equipment") shows its member categories as
			-- indented rows right underneath, always expanded - clicking one
			-- jumps to the same merged content section as the parent, just
			-- with that member's own item count/icon for orientation. Skipped
			-- entirely while collapsed rather than hidden after the fact - a
			-- collapsed member row's icon would sit partly outside the narrow
			-- icon-only column (or overlap its parent's), and merely hiding it
			-- still reserves its row slot, leaving a visible gap in the icon
			-- strip below the parent.
			if section.isGroup and section.groupMembers and not db.sidebarCollapsed then
				for _, member in ipairs(section.groupMembers) do
					sidebarIndex = sidebarIndex + 1
					pools.SetupSidebarCategoryRow(
						sidebarIndex,
						14,
						section.key,
						member.name,
						member.icon,
						member.isAtlas,
						member.count,
						false,
						true,
						false,
						member.key,
						ctx.sidebarBaseY
					)
				end
			end
		end
	end

	pools.ReleaseSidebarRowsFrom(sidebarIndex + 1)
	ctx.sidebarChild:Height(math.max(1, (ctx.sidebarBaseY or 0) + sidebarIndex * db.sidebarRowHeight))

	local displayMode = ctx.displayMode
	if displayMode ~= "LIST" then
		pools.ReleaseListRowsFrom(1)
		module.HideListContent(ctx)
	end
	if displayMode ~= "COMPACT" then
		module.HideCompactContent(ctx)
	end

	local height
	if displayMode == "LIST" then
		pools.ReleaseSlotsFrom(1)
		pools.ReleasePlaceholdersFrom(1)
		height = module.RenderListContent(ctx, sections, contentWidth)
	elseif displayMode == "COMPACT" then
		pools.ReleaseHeadersFrom(1)
		pools.ReleaseSubHeadersFrom(1)
		pools.ReleasePlaceholdersFrom(1)
		height = module.RenderCompactContent(ctx, sections, contentWidth)
	else
		height = module.RenderGridContent(ctx, sections, contentWidth)
	end

	ctx.contentChild:Height(math.max(1, height))

	if ctx.emptyText then
		ctx.emptyText:SetShown(#sections == 0)
	end
end
module.UpdateSlotVisual = UpdateSlotVisual
module.SetSubHeaderIcon = SetSubHeaderIcon

-- Shrinks a window to whatever its content needs, using the configured
-- height as the upper bound - so the height slider becomes "at most this
-- tall" instead of "always this tall". The chrome (title bar, search row,
-- footer) is measured from the live geometry rather than hardcoded, so it
-- keeps working when those change size.
local AUTO_HEIGHT_MIN = 220

local function ApplyAutoHeight(frame, contentChild, sidebarChild, maxHeight)
	if not module.db.autoSize or InCombatLockdown() then
		return
	end

	local scrollHeight = frame.mainScroll:GetHeight()
	if not scrollHeight or scrollHeight <= 0 then
		return
	end

	local chrome = frame:GetHeight() - scrollHeight
	local wanted = contentChild:GetHeight() + chrome + 4

	-- A long category list must not end up scrolling inside a window that
	-- was shrunk to fit a handful of items, so the sidebar sets its own
	-- floor. With Fit Items Only the list may scroll, just enough of it to
	-- stay usable is kept in view.
	local listHeight = sidebarChild:GetHeight()
	if module.db.autoSizeItemsOnly then
		listHeight = math.min(listHeight, 170)
	end
	wanted = math.max(wanted, frame:GetHeight() - frame.sidebarScroll:GetHeight() + listHeight)

	wanted = math.min(maxHeight, math.max(AUTO_HEIGHT_MIN, wanted))

	if math.abs(wanted - frame:GetHeight()) >= 1 then
		frame:Height(wanted)
	end
end
module.ApplyAutoHeight = ApplyAutoHeight

module.RenderCategorySections = RenderCategorySections

function module:RefreshCategoryFrame()
	if not module.frame or not module.frame:IsShown() then
		return
	end

	if InCombatLockdown() then
		module:DeferRefreshForCombat()
		return
	end

	-- Keep Layout While Taking Items Out (KeepLayout.lua)
	if module.HoldLayoutPass("bag") then
		return
	end

	-- Picks up a lowered Recent Items limit from the options without waiting
	-- for the next item to come in.
	TrimRecentItems()

	local db = module.db
	local sections = BuildSections()

	module.categoryOffsets = {}

	local f = module.frame
	local sidebarWidth = db.sidebarCollapsed and COLLAPSED_SIDEBAR_WIDTH or db.sidebarWidth
	f.sidebar:Width(sidebarWidth)
	f.addCategoryButton:SetShown(not db.sidebarCollapsed)

	local totalSlots, usedSlots, listedItems = 0, 0, 0
	for _, bagID in ipairs(BAG_IDS) do
		local numSlots = C_Container_GetContainerNumSlots(bagID)
		-- Forever's quivers, ammo pouches and soul, herb or enchanting bags
		-- only take their own kind of item, so their slots stay out of the
		-- free slot count (the bag family is 0 for a normal bag). The reagent
		-- bag slot is the exception: its own family (and a profession bag put
		-- there) takes materials, so only arrows (1), bullets (2) or soul
		-- shards (4) keep a bag in that slot out of the count
		local _, family = C_Container.GetContainerNumFreeSlots(bagID)
		local special
		if E.Forever and family and family ~= 0 then
			if bagID == module.ReagentContainer then
				special = family == 1 or family == 2 or family == 4
			else
				special = true
			end
		end
		if not special then
			totalSlots = totalSlots + numSlots
		end
		for slotID = 1, numSlots do
			local info = C_Container_GetContainerItemInfo(bagID, slotID)
			if info and info.iconFileID then
				listedItems = listedItems + 1
				if not special then
					usedSlots = usedSlots + 1
				end
			end
		end
	end

	-- The view rows count the items listed, so shown keys count there too,
	-- while the keyring's slots stay out of the free slot count in the title,
	-- just like the special bags above.
	if module:IsKeyringShown() then
		local keyringID = module.KeyringContainer
		for slotID = 1, C_Container_GetContainerNumSlots(keyringID) do
			local info = C_Container_GetContainerItemInfo(keyringID, slotID)
			if info and info.iconFileID then
				listedItems = listedItems + 1
			end
		end
	end

	-- ALL/CATEGORY/BAG switcher, minus the views hidden from the sidebar
	-- (SidebarViews.lua). All three modes just rearrange the SAME items, so
	-- they all show the same total item count next to them.
	local fixedRows = {}
	for _, row in ipairs(f.viewModeRows) do
		tinsert(fixedRows, { frame = row, shown = module:IsSidebarViewShown(row.viewModeKey) })
		row.text:SetShown(not db.sidebarCollapsed)
		row.count:SetShown(not db.sidebarCollapsed)
		row.count:SetText(listedItems)
		local isSelected = row.viewModeKey == db.viewMode
		row.selectedTex:SetShown(isSelected)
		row.selectedBar:SetShown(isSelected)
		module.SetSelectedRowTextColor(row, isSelected)
	end

	module.LayoutFixedSidebarRows(f, fixedRows, db.showPinned)
	f.sidebarChild:Width(GetSidebarChildWidth(sidebarWidth))

	f.pinnedRow.text:SetShown(not db.sidebarCollapsed)
	f.pinnedRow.count:SetShown(not db.sidebarCollapsed)
	SetCategoryIcon(f.pinnedRow.icon, module.PinnedCategory)

	module.PositionCollapseButton(f, db.sidebarCollapsed)

	local collapseArrowRotation = S.ArrowRotation and S.ArrowRotation[db.sidebarCollapsed and "right" or "left"]
	if collapseArrowRotation then
		for _, tex in ipairs({ f.collapseButton:GetNormalTexture(), f.collapseButton:GetPushedTexture() }) do
			if tex then
				tex:SetRotation(collapseArrowRotation)
			end
		end
	end

	f.sidebarHeaderText:SetShown(not db.sidebarCollapsed)

	RenderCategorySections({
		frame = f,
		displayMode = db.displayMode,
		contentChild = module.contentChild,
		sidebarChild = module.sidebarChild,
		pools = bagPools,
		pinnedRow = f.pinnedRow,
		offsets = module.categoryOffsets,
		width = db.width,
		sidebarWidth = sidebarWidth,
		emptyText = f.emptyText,
		refresh = function()
			module:RefreshCategoryFrame()
		end,
	}, sections)

	-- Before the auto height, extra currency rows grow the footer.
	module:UpdateFooter()
	ApplyAutoHeight(f, module.contentChild, module.sidebarChild, db.height)

	f.titleText:SetText(L["Inventory"])
	SetTitleCount(f.titleCountText, usedSlots, totalSlots, CountSearchHits(module:GetShownBagIDs()))
	SetFillBar(f, usedSlots, totalSlots)
	module:UpdateJunkMarkButton()
	module:UpdateQuickActionsButton()
	module:OfflineSyncFrame(f)
	module.ArmLayoutHold("bag", usedSlots, totalSlots)
end

-------------------------------------------------------------------------------
--  Add / rename / delete categories
-------------------------------------------------------------------------------
-- Only ever add our own keys to StaticPopupDialogs below; never assign the
-- global itself (even as `x = x or {}`) - writing the global from insecure code
-- taints it for every Blizzard popup, breaking protected calls in their
-- OnAccept handlers (e.g. UpgradeItem in the item upgrade confirmation).

-- Lets a plain spell/item/currency/achievement ID resolve to that thing's
-- icon (same lookup order as Modules/Misc/IconSearch.lua), so users can set a
-- category icon without knowing a raw texture fileID; anything else is taken
-- as a literal texture path/fileID.
local function ResolveIconInput(input)
	if not input or input == "" then
		return nil
	end

	local id = tonumber(input)
	if not id then
		return input
	end

	local spell = C_Spell.GetSpellTexture(id)
	if spell then
		return spell
	end

	local item = C_Item.GetItemIconByID(id)
	if item then
		return item
	end

	local currencyInfo = C_CurrencyInfo.GetCurrencyInfo(id)
	if currencyInfo and currencyInfo.iconFileID then
		return currencyInfo.iconFileID
	end

	local achievementIcon = select(10, GetAchievementInfo(id))
	if achievementIcon then
		return achievementIcon
	end

	return id
end

_G.StaticPopupDialogs["MER_BAGCATEGORIES_ICON"] = {
	text = L["Enter a spell/item/currency ID, or a texture path/ID, for the category icon:"],
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 256,
	OnShow = function(self, data)
		if data and data.key then
			local cat = module:FindCategory(data.key)
			if cat and self.EditBox then
				self.EditBox:SetText(tostring(cat.icon or ""))
			end
		end
	end,
	OnAccept = function(self, data)
		if data and data.key and self.EditBox then
			local icon = ResolveIconInput(self.EditBox:GetText())
			if icon then
				module:ChangeCategoryIcon(data.key, icon)
				module:RefreshCategoryFrame()
			end
		end
	end,
	EditBoxOnEnterPressed = function(self)
		local parent = self:GetParent()
		if parent.data and parent.data.key then
			local icon = ResolveIconInput(parent.EditBox:GetText())
			if icon then
				module:ChangeCategoryIcon(parent.data.key, icon)
				module:RefreshCategoryFrame()
			end
		end
		parent:Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

_G.StaticPopupDialogs["MER_BAGCATEGORIES_RENAME"] = {
	text = L["Enter a new name:"],
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 30,
	OnShow = function(self, data)
		if data and data.key and self.EditBox then
			local group = module:FindCategoryGroup(data.key)
			if group then
				self.EditBox:SetText(module:GetGroupName(group))
			else
				local cat = module:FindCategory(data.key)
				if cat then
					self.EditBox:SetText(cat.name)
				end
			end
		end
	end,
	OnAccept = function(self, data)
		if data and data.key then
			local newName = self.EditBox and self.EditBox:GetText()
			if module:FindCategoryGroup(data.key) then
				module:RenameGroup(data.key, newName)
			else
				module:RenameCategory(data.key, newName)
			end
			module:RefreshCategoryFrame()
		end
	end,
	EditBoxOnEnterPressed = function(self)
		local parent = self:GetParent()
		if parent.data and parent.data.key then
			local newName = parent.EditBox:GetText()
			if module:FindCategoryGroup(parent.data.key) then
				module:RenameGroup(parent.data.key, newName)
			else
				module:RenameCategory(parent.data.key, newName)
			end
			module:RefreshCategoryFrame()
		end
		parent:Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

-- A modest, curated palette of long-stable, generic item-style icons for the
-- Add Category grid (not a full icon browser); the custom ID input below the
-- grid covers anything not in this set, via the same ResolveIconInput lookup
-- used for "Change Icon".
local ADD_CATEGORY_ICON_GRID = {
	[[Interface\Icons\INV_Sword_04]],
	[[Interface\Icons\INV_Axe_01]],
	[[Interface\Icons\INV_Shield_04]],
	[[Interface\Icons\INV_Chest_Cloth_17]],
	[[Interface\Icons\INV_Potion_54]],
	[[Interface\Icons\INV_Misc_Gem_01]],
	[[Interface\Icons\INV_Misc_Bag_08]],
	[[Interface\Icons\INV_Scroll_03]],
	[[Interface\Icons\INV_Misc_Book_09]],
	[[Interface\Icons\INV_Misc_Coin_02]],
	[[Interface\Icons\INV_Misc_Key_03]],
	[[Interface\Icons\INV_Misc_Food_15]],
}

function module:UpdateAddCategoryIconSelection()
	local f = module.addCategoryFrame
	if not f then
		return
	end

	for _, btn in ipairs(f.iconButtons) do
		if btn.icon == f.selectedIcon then
			btn:SetBackdropBorderColor(1, 0.82, 0)
		else
			pcall(btn.SetBackdropBorderColor, btn, unpack(E.media.bordercolor))
		end
	end
end

function module:SubmitAddCategoryFrame()
	local f = module.addCategoryFrame
	if not f then
		return
	end

	local name = f.nameBox:GetText()
	if not name or name == "" then
		return
	end

	local icon = f.selectedIcon
	local customInput = f.customIconBox:GetText()
	if customInput and customInput ~= "" then
		icon = ResolveIconInput(customInput)
	end

	local key = module:AddUserCategory(name)
	if key and icon then
		module:SetUserCategoryIcon(key, icon)
	end

	module:RefreshCategoryFrame()
	f:Hide()
end

function module:ConstructAddCategoryFrame()
	if module.addCategoryFrame then
		return module.addCategoryFrame
	end

	local buttonSize, spacing, columns = 30, 4, 6
	local gridRows = ceil(#ADD_CATEGORY_ICON_GRID / columns)
	local gridHeight = gridRows * (buttonSize + spacing) - spacing

	local f = CreateFrame("Frame", "MER_BagCategoriesAddFrame", E.UIParent)
	f:Size(260, 254 + gridHeight)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f.customBackdropAlpha = 0.85
	pcall(f.SetTemplate, f)
	WS:CreateShadow(f)
	f:Hide()

	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)

	f.title = f:CreateFontString(nil, "OVERLAY")
	f.title:FontTemplate(nil, 14)
	f.title:Point("TOP", 0, -10)
	f.title:SetText(L["New Custom Category"])

	f.closeButton = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	f.closeButton:Point("TOPRIGHT", 2, 2)
	f.closeButton:SetScript("OnClick", function()
		f:Hide()
	end)
	pcall(S.HandleCloseButton, S, f.closeButton)

	f.nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.nameBox:Size(220, 20)
	f.nameBox:Point("TOP", 0, -36)
	f.nameBox:SetAutoFocus(false)
	f.nameBox:SetMaxLetters(30)
	f.nameBox:SetScript("OnEnterPressed", function()
		module:SubmitAddCategoryFrame()
	end)
	pcall(S.HandleEditBox, S, f.nameBox)

	f.iconLabel = f:CreateFontString(nil, "OVERLAY")
	f.iconLabel:FontTemplate()
	f.iconLabel:Point("TOPLEFT", f.nameBox, "BOTTOMLEFT", 0, -14)
	f.iconLabel:SetText(L["Icon:"])

	f.iconButtons = {}
	for i, icon in ipairs(ADD_CATEGORY_ICON_GRID) do
		local btn = CreateFrame("Button", nil, f)
		btn:Size(buttonSize, buttonSize)
		pcall(btn.SetTemplate, btn)

		btn.tex = btn:CreateTexture(nil, "ARTWORK")
		btn.tex:SetInside()
		btn.tex:SetTexture(icon)
		btn.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		btn.icon = icon

		btn:SetScript("OnClick", function()
			f.selectedIcon = icon
			f.customIconBox:SetText("")
			module:UpdateAddCategoryIconSelection()
		end)

		local col = (i - 1) % columns
		local row = floor((i - 1) / columns)
		btn:Point("TOPLEFT", f.iconLabel, "BOTTOMLEFT", col * (buttonSize + spacing), -6 - row * (buttonSize + spacing))

		f.iconButtons[i] = btn
	end

	f.customIconLabel = f:CreateFontString(nil, "OVERLAY")
	f.customIconLabel:FontTemplate()
	f.customIconLabel:Point("TOPLEFT", f.iconLabel, "BOTTOMLEFT", 0, -10 - gridHeight)
	f.customIconLabel:SetText(L["Custom Icon ID:"])

	f.customIconBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.customIconBox:Size(150, 20)
	f.customIconBox:Point("TOPLEFT", f.customIconLabel, "BOTTOMLEFT", 4, -4)
	f.customIconBox:SetAutoFocus(false)
	f.customIconBox:SetMaxLetters(256)
	f.customIconBox:SetScript("OnEnterPressed", function()
		module:SubmitAddCategoryFrame()
	end)
	pcall(S.HandleEditBox, S, f.customIconBox)

	f.createButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.createButton:Size(100, 22)
	f.createButton:Point("BOTTOM", 0, 12)
	f.createButton:SetText(L["Create"] or _G.ACCEPT)
	f.createButton:SetScript("OnClick", function()
		module:SubmitAddCategoryFrame()
	end)
	pcall(S.HandleButton, S, f.createButton)

	module.addCategoryFrame = f
	return f
end

function module:PromptAddCategory()
	local f = module:ConstructAddCategoryFrame()
	f:ClearAllPoints()
	if module.frame and module.frame:IsShown() then
		f:Point("CENTER", module.frame, "CENTER", 0, 0)
	else
		f:Point("CENTER")
	end
	f.nameBox:SetText("")
	f.customIconBox:SetText("")
	f.selectedIcon = nil
	module:UpdateAddCategoryIconSelection()
	f:Show()
	f.nameBox:SetFocus()
end

-- "Create Group With" / "Add to Group": offered on every category that is
-- not in a group yet. Creating one needs a partner category that is free
-- too, adding one needs an existing group - each submenu is skipped when
-- there is nothing to put in it.
local function AddGroupingSubmenus(rootDescription, key)
	-- The reagent bag and the keyring mirror a physical container rather than
	-- a rule-based category, so they stay out of groups on both ends.
	local ownCat = module:FindCategory(key)
	if ownCat and ownCat.containerID then
		return
	end

	local freeCategories = {}
	for _, cat in ipairs(module:GetCategories()) do
		if cat.key ~= key and not cat.containerID and not module:GetCategoryGroupForKey(cat.key) then
			tinsert(freeCategories, cat)
		end
	end

	if #freeCategories > 0 then
		local createSub = rootDescription:CreateButton(L["Create Group With"])
		for _, cat in ipairs(freeCategories) do
			createSub:CreateButton(cat.name, function()
				module:CreateCategoryGroup(key, cat.key)
				module:InvalidateCategoryCache()
				module:RefreshCategoryFrame()
			end)
		end
	end

	local groups = module:GetCategoryGroups()
	if #groups > 0 then
		local addSub = rootDescription:CreateButton(L["Add to Group"])
		for _, group in ipairs(groups) do
			addSub:CreateButton(module:GetGroupName(group), function()
				module:AddCategoryToGroup(key, group.key)
				module:InvalidateCategoryCache()
				module:RefreshCategoryFrame()
			end)
		end
	end
end

-- Rename / Change Icon / Reset / Delete, the same for every category, default
-- ones included. A default category's name and icon are stored as overrides
-- by key (Reset puts the defaults back), and Delete only turns it off - it
-- comes back from the options. A user category is deleted for good.
function module.AddCategoryEditEntries(rootDescription, key)
	local cat = module:FindCategory(key)
	local isUser = cat and cat.isUser

	rootDescription:CreateButton(L["Rename"], function()
		StaticPopup_Show("MER_BAGCATEGORIES_RENAME", nil, nil, { key = key })
	end)

	rootDescription:CreateButton(L["Change Icon"], function()
		StaticPopup_Show("MER_BAGCATEGORIES_ICON", nil, nil, { key = key })
	end)

	-- Custom categories can fill themselves by rules (CategoryRules.lua)
	if isUser and module.AddCategoryRuleEntries then
		module.AddCategoryRuleEntries(rootDescription, key)
	end

	if not isUser and module:HasCategoryOverrides(key) then
		rootDescription:CreateButton(L["Reset"], function()
			module:ResetCategory(key)
			module:RefreshCategoryFrame()
		end)
	end

	if isUser then
		rootDescription:CreateButton(L["Delete"], function()
			module:RemoveUserCategory(key)
			module:RefreshCategoryFrame()
		end)
	elseif module:CanDisableCategory(key) then
		local button = rootDescription:CreateButton(L["Delete"], function()
			module:SetCategoryOff(key, true)
			module:RefreshCategoryFrame()
		end)
		button:SetOnEnter(function(frame)
			if GameTooltip:IsForbidden() then
				return
			end
			GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
			GameTooltip:AddLine(L["Delete"], 1, 1, 1)
			GameTooltip:AddLine(
				L["Turns the category off. You can turn it on again in the options."],
				0.6,
				0.6,
				0.6,
				true
			)
			GameTooltip:Show()
		end)
		button:SetOnLeave(GameTooltip_Hide)
	end
end

function module:OpenCategoryContextMenu(row)
	if not _G.MenuUtil or not _G.MenuUtil.CreateContextMenu then
		return
	end

	local key = row.catKey

	-- Group-member row: the row's own catKey points at the *group's* merged
	-- content section (for scrolling), but Rename/Ungroup act on the actual
	-- member category, so use memberKey instead wherever this differs.
	if row.isGroupMember then
		local memberKey = row.memberKey
		local memberCat = module:FindCategory(memberKey)

		_G.MenuUtil.CreateContextMenu(row, function(_, rootDescription)
			module.AddCategoryEditEntries(rootDescription, memberKey)

			rootDescription:CreateButton(format(L["Ungroup %s"], memberCat and memberCat.name or memberKey), function()
				module:UngroupCategory(memberKey)
				module:InvalidateCategoryCache()
				module:RefreshCategoryFrame()
			end)
		end)

		return
	end

	if row.isGroup then
		local group = module:FindCategoryGroup(key)
		if not group then
			return
		end

		_G.MenuUtil.CreateContextMenu(row, function(_, rootDescription)
			rootDescription:CreateButton(L["Rename"], function()
				StaticPopup_Show("MER_BAGCATEGORIES_RENAME", nil, nil, { key = key })
			end)

			rootDescription:CreateButton(L["Disband Group"], function()
				module:DisbandGroup(key)
				module:InvalidateCategoryCache()
				module:RefreshCategoryFrame()
			end)

			if module:GetItemOrder(key) then
				rootDescription:CreateButton(L["Reset Item Order"], function()
					module:ClearItemOrder(key)
					module:RefreshCategoryFrame()
				end)
			end

			rootDescription:CreateButton(
				module:IsHiddenFromAllItems(key) and L["Show in All Items"] or L["Hide in All Items"],
				function()
					module:SetHiddenFromAllItems(key, not module:IsHiddenFromAllItems(key))
					module:RefreshCategoryFrame()
				end
			)
		end)

		return
	end

	if row.isUser then
		_G.MenuUtil.CreateContextMenu(row, function(_, rootDescription)
			module.AddCategoryEditEntries(rootDescription, key)

			if module:GetItemOrder(key) then
				rootDescription:CreateButton(L["Reset Item Order"], function()
					module:ClearItemOrder(key)
					module:RefreshCategoryFrame()
				end)
			end

			AddGroupingSubmenus(rootDescription, key)
		end)

		return
	end

	-- A default (built-in) category: Hide-in-All-Items is exactly as
	-- meaningful here as it already is for a group - stored generically by
	-- category key, not specially for groups.
	_G.MenuUtil.CreateContextMenu(row, function(_, rootDescription)
		module.AddCategoryEditEntries(rootDescription, key)

		if module:GetItemOrder(key) then
			rootDescription:CreateButton(L["Reset Item Order"], function()
				module:ClearItemOrder(key)
				module:RefreshCategoryFrame()
			end)
		end

		AddGroupingSubmenus(rootDescription, key)

		rootDescription:CreateButton(
			module:IsHiddenFromAllItems(key) and L["Show in All Items"] or L["Hide in All Items"],
			function()
				module:SetHiddenFromAllItems(key, not module:IsHiddenFromAllItems(key))
				module:RefreshCategoryFrame()
			end
		)
	end)
end

function module:OpenAssignMenu(slot)
	if not _G.MenuUtil or not _G.MenuUtil.CreateContextMenu then
		return
	end
	if not slot.itemID then
		return
	end

	local itemID = slot.itemID
	local ownerFrame = slot.ownerFrame
	_G.MenuUtil.CreateContextMenu(slot, function(_, rootDescription)
		rootDescription:CreateTitle(L["Assign to Category"])
		-- The bank groups by tab, not by category, so an assignment made
		-- here only shows once the item is back in the bags.
		if ownerFrame and ownerFrame == module.bankFrame then
			rootDescription:CreateTitle("|cff999999" .. L["Takes effect once the item is in your bags."] .. "|r")
		end

		for _, cat in ipairs(module:GetCategories()) do
			if not cat.containerID then
				rootDescription:CreateButton(cat.name, function()
					module:AssignItemToCategory(itemID, cat.key)
					RefreshOwnerFrame(ownerFrame)
				end)
			end
		end

		local db = module.db
		if db.itemAssignments and db.itemAssignments[itemID] then
			rootDescription:CreateButton(L["Clear Assignment"], function()
				module:ClearItemAssignment(itemID)
				RefreshOwnerFrame(ownerFrame)
			end)
		end
	end)
end

-------------------------------------------------------------------------------
--  Move to Bank Tab / Move to Bag (Ctrl+Right-click while the bank is open)
-------------------------------------------------------------------------------
local function FindFreeSlot(bagID)
	local numSlots = C_Container_GetContainerNumSlots(bagID)
	for slotID = 1, numSlots do
		if not C_Container_GetContainerItemInfo(bagID, slotID) then
			return slotID
		end
	end
	return nil
end

-- Drops whatever is on the cursor into a free slot of the same container
-- group the item came from: the source bag first, then the other bags (or
-- bank tabs of the same bank). Leaves the cursor alone if everything's full.
function module:PlaceCursorItemNear(bagID)
	if not CursorHasItem() then
		return
	end

	local group = BAG_IDS
	if module.BankBagIDSet and module.BankBagIDSet[bagID] then
		group = module.BankBagIDs
	elseif module.WarbandBagIDSet and module.WarbandBagIDSet[bagID] then
		group = module.WarbandBagIDs
	end

	local order = { bagID }
	for _, id in ipairs(group) do
		if id ~= bagID then
			tinsert(order, id)
		end
	end

	for _, id in ipairs(order) do
		local freeSlot = FindFreeSlot(id)
		if freeSlot then
			C_Container_PickupContainerItem(id, freeSlot)
			return
		end
	end
end

local function MoveItemToBag(sourceBagID, sourceSlotID, destBagID)
	if InCombatLockdown() or CursorHasItem() then
		return
	end

	-- Check for a free slot BEFORE touching the cursor - if the destination
	-- is full we want to bail out cleanly instead of leaving the item stuck
	-- on the cursor with nowhere for it to go back to.
	local freeSlot = FindFreeSlot(destBagID)
	if not freeSlot then
		_G.UIErrorsFrame:AddMessage(L["No free slot available."], 1, 0.1, 0.1)
		return
	end

	C_Container_PickupContainerItem(sourceBagID, sourceSlotID)
	C_Container_PickupContainerItem(destBagID, freeSlot)
end

function module:OpenMoveMenu(slot)
	if not _G.MenuUtil or not _G.MenuUtil.CreateContextMenu then
		return
	end
	if not slot.BagID or not slot.SlotID then
		return
	end

	local sourceBagID, sourceSlotID = slot.BagID, slot.SlotID
	local movingFromBank = module.BankBagIDSet[sourceBagID] or module.WarbandBagIDSet[sourceBagID]

	_G.MenuUtil.CreateContextMenu(slot, function(_, rootDescription)
		local function AddTargets(title, bagIDList)
			local titleAdded = false
			for _, bagID in ipairs(bagIDList) do
				-- Skip the slot's own bag and any tab/bag with zero slots (an
				-- unpurchased bank tab, or an inventory bag slot with no bag
				-- equipped in it).
				if bagID ~= sourceBagID and C_Container_GetContainerNumSlots(bagID) > 0 then
					if not titleAdded then
						rootDescription:CreateTitle(title)
						titleAdded = true
					end

					rootDescription:CreateButton(GetBagDisplayName(bagID), function()
						MoveItemToBag(sourceBagID, sourceSlotID, bagID)
						module:RefreshCategoryFrame()
						module:RefreshBagBarPopout()
					end)
				end
			end
		end

		if movingFromBank then
			AddTargets(L["Move to Bag"], BAG_IDS)
		else
			AddTargets(L["Move to Bank Tab"], module.BankBagIDs)
			AddTargets(L["Move to Warband Tab"], module.WarbandBagIDs)
		end
	end)
end

-------------------------------------------------------------------------------
--  Show / hide / toggle + bag toggle hooks
-------------------------------------------------------------------------------
-- Our slot buttons are SecureActionButtonTemplate (needed for right-click
-- "use" without ADDON_ACTION_FORBIDDEN, see UpdateSlotVisual), which makes
-- Show()/Hide() on any frame containing them combat-protected too - calling
-- either from insecure code throws ADDON_ACTION_BLOCKED. Guarded here so
-- every caller (hooks, the close button, the mover) is covered; whatever
-- shown/hidden state we're in when combat starts just stays frozen.
-- Shared by both top-level frames (bag + bank). Fade-in runs from OnShow; the
-- fade-out has to defer the real Hide() until the fade finishes, so every
-- hide path goes through FadeOutHide instead of calling :Hide() directly.
function module:FadeInFrame(f)
	local fx = module.db.effects
	local startAlpha = f.fadingOut and f:GetAlpha() or 0

	-- A fade-out cut short by a re-open must not fire its stale Hide callback
	-- when the new fade-in finishes.
	f.fadingOut = nil
	if f.FadeObject then
		f.FadeObject.finishedFunc = nil
	end

	if fx.fade then
		E:UIFrameFadeIn(f, fx.fadeDuration, startAlpha, 1)
	else
		E:UIFrameFadeRemoveFrame(f)
		f:SetAlpha(1)
	end
end

function module:FadeOutHide(f)
	local fx = module.db.effects
	if not fx.fade then
		f:Hide()
		return
	end

	-- A close in the frame combat starts in (e.g. another addon closing the
	-- bags on PLAYER_REGEN_DISABLED) can't wait for the fade, see OnCombatStart
	if module.combatStartTime == GetTime() then
		module:FinishFadeOut(f)
		return
	end

	if f.fadingOut then
		return
	end

	f.fadingOut = true
	E:UIFrameFadeOut(f, fx.fadeDuration, f:GetAlpha(), 0)
	f.FadeObject.finishedFunc = function()
		f.fadingOut = nil
		-- Hide() on these frames is combat-protected (secure slot buttons), so
		-- if combat started mid-fade just restore the frame instead.
		if InCombatLockdown() then
			f:SetAlpha(1)
			return
		end
		f:Hide()
	end
end

-- Skips the fade and hides right away.
function module:FinishFadeOut(f)
	f.fadingOut = nil
	if f.FadeObject then
		f.FadeObject.finishedFunc = nil
	end
	E:UIFrameFadeRemoveFrame(f)
	f:SetAlpha(1)
	f:Hide()
end

-- PLAYER_REGEN_DISABLED fires right before the lockdown, the last moment our
-- windows can still be hidden. A fade-out would end inside the lockdown and
-- leave the window open, so one that is running is finished now, and
-- FadeOutHide skips the fade for a close that comes later in this same frame
-- (the order of the event handlers across addons is not fixed).
function module:OnCombatStart()
	module.combatStartTime = GetTime()

	if module.frame and module.frame.fadingOut then
		module:FinishFadeOut(module.frame)
	end
	if module.bankFrame and module.bankFrame.fadingOut then
		module:FinishFadeOut(module.bankFrame)
	end
end

-- Optional override of ElvUI's shared "Transparent" backdrop alpha for the
-- window panels (frame, title bar, sidebar) - customBackdropAlpha is honored
-- by both SetTemplate and ElvUI's media-update sweep, so it sticks.
function module:ApplyBackgroundOpacity()
	local fx = module.db.effects
	local fadeColor = E.media.backdropfadecolor
	local alpha = fx.customBackground and fx.backgroundAlpha or nil

	for _, f in ipairs({ module.frame or false, module.bankFrame or false }) do
		if f then
			for _, panel in ipairs({ f, f.titleBar, f.sidebar }) do
				if panel and panel.SetBackdropColor then
					panel.customBackdropAlpha = alpha
					panel:SetBackdropColor(fadeColor[1], fadeColor[2], fadeColor[3], alpha or fadeColor[4])
				end
			end
		end
	end
end

function module:ShowCategoryFrame()
	if InCombatLockdown() then
		return
	end

	module:ConstructFrame()
	module:ApplyBackgroundOpacity()
	HideElvUIBagFrame()

	module.frame:Show()
	if module.frame.fadingOut then
		module:FadeInFrame(module.frame)
	end
	module:RegisterBagEventsFor("bag")
	-- The bag bar can still jump into a view hidden from the sidebar; the
	-- next opening goes back to a listed one.
	module:EnsureShownBagView()
	module:RefreshCategoryFrame()
	PlaySound(SOUNDKIT.IG_BACKPACK_OPEN or 862)
end

function module:HideCategoryFrame()
	if InCombatLockdown() then
		return
	end

	if module.frame and module.frame:IsShown() then
		module:FadeOutHide(module.frame)
	end
end

function module:OnFrameHidden()
	module:UnregisterBagEventsFor("bag")
	module.junkMarkMode = nil
	module:SetQuickActionsMode(false)

	wipe(module.unmergedLinks)

	if module.db.clearRecentOnClose then
		module:ClearRecentItems()

		-- The Bank window lists Recent Items too and can outlive the bag
		-- window (closing the bags doesn't close it).
		if module.bankFrame and module.bankFrame:IsShown() then
			module:RefreshBankCategoryFrame()
		end
	end

	-- The native item-search filter is shared, global Blizzard state (see
	-- module.searchText) - only clear it once neither of our frames still
	-- wants it, so closing the bag frame doesn't wipe a search the still-open
	-- Bank frame is using.
	if not (module.bankFrame and module.bankFrame:IsShown()) then
		C_Container_SetItemSearch("")
	end

	if module.addCategoryFrame and module.addCategoryFrame:IsShown() then
		module.addCategoryFrame:Hide()
	end

	if module.bagBarPopout and module.bagBarPopout:IsShown() then
		module.bagBarPopout:Hide()
	end

	for i = 1, NUM_BAG_FRAMES or 4 do
		CloseBag(i)
	end
	CloseBackpack()

	if module.frame.NewItemGlow then
		module.frame.NewItemGlow:Stop()
	end

	-- Clear any pending "the bank opened this bag frame automatically" state
	-- on every hide path (manual close button, /reload, etc.) so a later,
	-- unrelated bank open/close never misfires an auto-close of a bag frame
	-- the user has since reopened themselves.
	module.frame_openedByBank = nil

	PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE or 863)
end

-- Every ElvUI bag-opening path - the plain keybind (ToggleBackpack/
-- ToggleAllBags/ToggleBag), the mail/vendor auto-open (OpenAllBags(frame)),
-- its "Auto Toggle" option (auction house/trade/professions/soulbind forge,
-- B:AutoToggleFunction) and its guild bank auto-open (B:GuildBankShow) - all
-- funnel through B:OpenBags()/B:CloseAllBags() to actually show/hide
-- B.BagFrame (see ElvUI's Bags.lua). Hooking those two directly, instead of
-- every individual entry point above them, covers all of those contexts from
-- one place with no risk of firing twice for the same user action.
--
-- (Two earlier attempts got this wrong: hooking the native global
-- ToggleAllBags/ToggleBackpack/OpenAllBags/CloseAllBags in addition to
-- B:OpenBags()/B:CloseAllBags() double-fired on a plain keybind press - the
-- native hook and the nested B:OpenBags() call it triggers both ran - and
-- toggled our frame shut again right after opening it. Hooking
-- B:AutoToggleFunction directly instead didn't fire at all: AceEvent
-- captures that function by value when registering its triggering events,
-- before our hook wraps it, so the wrapped version is never what actually
-- gets called.)
function module:OnElvUIBagsOpened()
	-- The hooks stay after a switch to a profile with the categorized bags off,
	-- ElvUI's own bag frame is used then
	if InCombatLockdown() or not module:IsCategorizedBagsActive() then
		return
	end

	HideElvUIBagFrame()
	module:ShowCategoryFrame()
end

function module:OnElvUIBagsClosed()
	if InCombatLockdown() then
		return
	end

	module:HideCategoryFrame()
end

-- Mirrors ToggleAllBags/OpenAllBags for the bank: BANKFRAME_OPENED/CLOSED are
-- still the correct events for the current retail bank (confirmed against
-- ElvUI's own Bags.lua) even though the bank itself is now tab-based rather
-- than a single container. The Bank/Warband frame is a fully separate window
-- (BankFrame.lua) now, so this only ever shows/hides module.bankFrame - the
-- bag frame is a related but independent concern (see the auto-open note
-- below).
function module:OnBankOpened()
	if
		InCombatLockdown()
		or not module:IsCategorizedBagsActive()
		or (#module.BankBagIDs == 0 and #module.WarbandBagIDs == 0)
	then
		return
	end

	module.isBankOpen = true
	HideElvUIBankFrame()

	-- Mirrors ElvUI's own OpenBank landing logic - the Warband Bank Distance
	-- Inhibitor grants remote Warband access without personal bank access at
	-- that spot, so land on whichever bank the player can actually view.
	local canViewCharacter = not BankAPI.CanView or BankAPI.CanView(CHARACTER_BANK_TYPE)
	module.bankViewMode =
		module:GetOpeningBankView((not canViewCharacter and #module.WarbandBagIDs > 0) and "WARBAND_ALL" or "BANK_ALL")

	module:ShowBankFrame()

	-- Opening the bank also shows the bag frame, if it isn't already up (so
	-- items can be dragged between the two) - but only auto-close it again
	-- later if it was actually us that opened it (module.frame_openedByBank,
	-- cleared on every bag-frame hide path in OnFrameHidden), so a bag frame
	-- the player already had open manually is left alone either way.
	if not InCombatLockdown() and not (module.frame and module.frame:IsShown() and not module.frame.fadingOut) then
		module.frame_openedByBank = true
		module:ShowCategoryFrame()
	end
end

function module:OnBankClosed()
	module.isBankOpen = false
	module.bankTabFilter = nil

	if B.BankFrame then
		B.BankFrame:SetAlpha(1)
		B.BankFrame:EnableMouse(true)
	end

	if not InCombatLockdown() then
		module:HideBankFrame()

		if module.frame_openedByBank then
			module:HideCategoryFrame()
		end
	end
end

-- Fires when a bank tab's name/icon/deposit rules are changed via the edit
-- panel (B:BankTabs_ShowSettings) - refresh the Bank frame's own sidebar tab
-- rows so the new icon/name show up immediately instead of only after
-- closing and reopening the bank.
function module:OnBankTabsChanged()
	if module.RefreshBankCategoryFrame then
		module:RefreshBankCategoryFrame()
	end
end

-- Sort/Stack call Blizzard's native SortBags() (see ConstructFrame), which
-- has no "finished" signal of its own - just a burst of BAG_UPDATE/
-- BAG_UPDATE_DELAYED events as items settle. Generation counter debounce:
-- every refresh received while sortingBags is set reschedules the stop:
-- StopSortSpinner only actually stops it once 0.4s pass with no further
-- refresh, so the spinner spans the whole burst instead of blinking off
-- after the first event in it.
local sortSpinnerGeneration = 0

local function StopSortSpinner(generation)
	if generation ~= sortSpinnerGeneration then
		return
	end

	module.sortingBags = nil
	RefreshSlotDim()

	local frame = module.sortingFrame or module.frame
	module.sortingFrame = nil
	if frame and frame.spinnerIcon then
		E:StopSpinner(frame.spinnerIcon)
	end
end

function module:PokeSortSpinner()
	sortSpinnerGeneration = sortSpinnerGeneration + 1
	E:Delay(0.4, StopSortSpinner, sortSpinnerGeneration)
end

-- Items are dimmed while sorting even with the spinner itself turned off,
-- same as ElvUI's own bags.
-- Stacking goes through ElvUI's own sorter (Sort.lua) instead of a second
-- copy of it: B.Compress merges partial stacks in place, B.Stack moves
-- partial stacks from one side into matching stacks on the other. Its bag
-- groups only know the backpack + four bags ("bags") and the character bank
-- tabs ("bank") - no reagent bag, no Warband bank - so the Warband view has
-- no stacking of its own.
-- fromBank: stack the character bank (true) or the bags (false). Holding
-- Shift while the bank is open moves partial stacks to the other side.
function module:StackItems(frame, fromBank)
	if not (B.CommandDecorator and B.Stack and B.Compress) then
		return
	end

	local toOtherSide = IsShiftKeyDown() and module.isBankOpen
	local command
	if fromBank then
		command = toOtherSide and B:CommandDecorator(B.Stack, "bank bags") or B:CommandDecorator(B.Compress, "bank")
	else
		command = toOtherSide and B:CommandDecorator(B.Stack, "bags bank") or B:CommandDecorator(B.Compress, "bags")
	end

	module:StartSortSpinner(frame)
	command()
end

-- frame: the window being sorted (the bag frame when omitted; the Bank
-- window passes itself), which gets the spinner and the dimmed slots.
function module:StartSortSpinner(frame)
	frame = frame or module.frame
	if not frame then
		return
	end

	module.sortingBags = true
	module.sortingFrame = frame
	RefreshSlotDim()

	local db = module.db.spinner
	if db and db.enable and frame.spinnerIcon then
		-- Item slots sit several levels below the frame (scroll frame ->
		-- content child -> slot, plus badges on top), so a plain child of the
		-- frame ends up behind them. Set per start, since the frame's own
		-- level moves when it's raised.
		local spinner = frame.spinnerIcon
		spinner:SetFrameLevel(frame:GetFrameLevel() + 30)
		E:StartSpinner(spinner, nil, nil, nil, nil, db.size, db.color.r, db.color.g, db.color.b)
	end

	module:PokeSortSpinner()
end

-- Created when a bag window first opens
local eventFrame
-- BAG_CONTAINER_UPDATE: a bag was equipped, swapped or removed (bank bags too)
-- BAG_UPDATE_COOLDOWN: only repaints the cooldowns, see OnBagEvent
local BAG_REFRESH_EVENTS = {
	"BAG_UPDATE",
	"BAG_UPDATE_DELAYED",
	"BAG_CONTAINER_UPDATE",
	"ITEM_LOCK_CHANGED",
	"EQUIPMENT_SETS_CHANGED",
	"BAG_UPDATE_COOLDOWN",
}

-- RefreshCategoryFrame()/RefreshBankCategoryFrame() are full rebuilds (every
-- item re-classified into its category, every pooled header/sub-header/slot/
-- sidebar-row re-laid-out) - fine at the cost of one of those per discrete
-- pickup/drop, but ITEM_LOCK_CHANGED and BAG_UPDATE both fire once per slot
-- touched, not once per user action. A native SortBags() on a fuller
-- inventory moves dozens of slots, so this handler used to run a full
-- rebuild for each one of those, back to back, in the same burst of events -
-- reported as the whole game freezing for several seconds after clicking
-- Sort. Throttled to at most one rebuild per 0.15s (imperceptible for the
-- single-item case, but collapses a same-frame burst of N events into 1
-- rebuild instead of N) via a pending-flag + E:Delay, the same debounce
-- technique StartSortSpinner/PokeSortSpinner already use above.
local refreshPending = false

-- Bag and Bank/Warband are two independent frames that can both be open at
-- once (see OnBankOpened's auto-open), each refreshed off the same handful
-- of events - route to whichever ones are actually shown right now instead
-- of assuming there's only ever one.
local function DoThrottledRefresh()
	refreshPending = false

	-- Only these passes may keep the layout (KeepLayout.lua)
	module.holdEventPass = true

	if module.frame and module.frame:IsShown() then
		module:RefreshCategoryFrame()
	end

	if module.bankFrame and module.bankFrame:IsShown() and module.RefreshBankCategoryFrame then
		module:RefreshBankCategoryFrame()
	end

	module.holdEventPass = nil

	-- Bag icons and free slot counts (a bag swapped in from the popout)
	if module.bagBarPopout and module.bagBarPopout:IsShown() then
		module:RefreshBagBarPopout()
	end
end

-- Using an item that is not consumed, or one that shares its cooldown with
-- others (potions, healthstones), changes no slot, so no BAG_UPDATE follows
-- and the swipes on screen would stay stale until the next rebuild. Blizzard's
-- own bags repaint their cooldowns off BAG_UPDATE_COOLDOWN at frame level, our
-- slots don't get that. Kept as module fields: this file is at the 200 locals
-- limit of Lua 5.1.
function module.RepaintShownCooldowns()
	module.cooldownRepaintQueued = nil
	for _, pool in ipairs(slotPools) do
		for _, btn in ipairs(pool) do
			if btn:IsShown() and btn.BagID and btn.SlotID then
				UpdateSlotCooldown(btn, btn.BagID, btn.SlotID)
			end
		end
	end
end

-- Every slot button on screen, bag and bank, any display (UnusableTint.lua)
function module.ForEachShownSlot(fn)
	for _, pool in ipairs(slotPools) do
		for _, btn in ipairs(pool) do
			if btn:IsShown() then
				fn(btn)
			end
		end
	end
end

local function OnBagEvent(_, event)
	-- Fires in bursts (once per item sharing the cooldown), so at most one
	-- repaint per frame, and never a full rebuild
	if event == "BAG_UPDATE_COOLDOWN" then
		if not module.cooldownRepaintQueued then
			module.cooldownRepaintQueued = true
			C_Timer.After(0, module.RepaintShownCooldowns)
		end
		return
	end

	if event == "EQUIPMENT_SETS_CHANGED" then
		module.InvalidateEquipSetCache()
	end

	if module.sortingBags then
		module:PokeSortSpinner()
	end

	if not refreshPending then
		refreshPending = true
		E:Delay(0.15, DoThrottledRefresh)
	end
end

-- `owner` is "bag" or "bank" - a plain RegisterEvent/UnregisterAllEvents per
-- frame would have one frame's close kill live refresh for the other, still-
-- open one, since they'd share this single event frame. RegisterEvent itself
-- is idempotent (safe to call again while already registered), so only the
-- unregister side actually needs the reference count.
local bagEventOwners = {}

-- The cursor and item targeting events only matter while a window shows the
-- slots: CURSOR_CHANGED fires on every cursor icon change and
-- CURRENT_SPELL_CAST_CHANGED on every cast
local CURSOR_EVENTS = {
	CURSOR_CHANGED = "OnCursorChanged",
	CURRENT_SPELL_CAST_CHANGED = "OnItemContextChanged",
	UPDATE_SPELL_TARGET_ITEM_CONTEXT = "OnItemContextChanged",
}

function module:RegisterBagEventsFor(owner)
	if not next(bagEventOwners) then
		for event, method in pairs(CURSOR_EVENTS) do
			module:RegisterEvent(event, method)
		end

		-- Whatever changed while no window was open
		module:OnCursorChanged()
		module.EvaluateItemContext()
		module.InvalidateEquipSetCache()
	end

	bagEventOwners[owner] = true
	if not eventFrame then
		eventFrame = CreateFrame("Frame")
		eventFrame:SetScript("OnEvent", OnBagEvent)
	end
	for _, event in ipairs(BAG_REFRESH_EVENTS) do
		eventFrame:RegisterEvent(event)
	end
end

function module:UnregisterBagEventsFor(owner)
	bagEventOwners[owner] = nil
	if next(bagEventOwners) then
		return
	end

	for event in pairs(CURSOR_EVENTS) do
		module:UnregisterEvent(event)
	end
	if eventFrame then
		eventFrame:UnregisterAllEvents()
	end
end

-- CURSOR_CHANGED also fires for plain cursor-icon changes while hovering, so
-- only touch the placeholders when "an item is on the cursor" actually flips.
-- Same two events Blizzard itself drives its bag dimming from (EventRouting:
-- CURRENT_SPELL_CAST_CHANGED / UPDATE_SPELL_TARGET_ITEM_CONTEXT).
-- CURRENT_SPELL_CAST_CHANGED fires on every cast, so bail out early unless
-- the context actually changed or one of our windows is showing it.
-- Which of our known spells owns the targeting cursor: C_Spell.IsCurrentSpell
-- is true while a spell is "being cast or queued to be cast", which includes
-- waiting for its item target - the same check Blizzard's spell flyouts use
-- to highlight a pending spell. (Hooking UseAction doesn't work for this:
-- action bar presses are handled by the client without calling it.)
local function GetPendingTargetSpellCheck()
	for spellID, check in pairs(TargetSpellChecks) do
		if C_Spell.IsCurrentSpell(spellID) then
			return check, spellID
		end
	end
end

function module.EvaluateItemContext()
	local blizzardContext = _G.ItemButtonUtil and _G.ItemButtonUtil.GetItemContext() ~= nil or false

	local spellCheck
	if not blizzardContext and SpellIsTargeting() and SpellCanTargetItem() then
		spellCheck = GetPendingTargetSpellCheck()
	end

	local panelCheck
	if not blizzardContext and not spellCheck then
		panelCheck = module.GetPanelItemCheck()
	end

	local active = blizzardContext or spellCheck ~= nil or panelCheck ~= nil

	if active == module.itemContextActive and spellCheck == module.targetSpellCheck and not active then
		return
	end

	module.itemContextActive = active
	module.targetSpellCheck = spellCheck
	module.panelItemCheck = panelCheck

	local bagsShown = module.frame and module.frame:IsShown()
	local bankShown = module.bankFrame and module.bankFrame:IsShown()
	if bagsShown or bankShown then
		RefreshSlotDim()
	end
end

-- Deferred a frame: SpellIsTargeting() isn't reliably up to date yet while
-- CURRENT_SPELL_CAST_CHANGED is still being dispatched (the live log showed
-- it reporting false around the targeting cursor).
function module:OnItemContextChanged()
	C_Timer.After(0, module.EvaluateItemContext)
end

function module:OnCursorChanged()
	local hasItem = CursorHasItem() and true or false
	if hasItem == module.cursorHasItem then
		return
	end

	module.cursorHasItem = hasItem
	for _, refresh in ipairs(placeholderPools) do
		refresh()
	end
end

-------------------------------------------------------------------------------
--  Lifecycle
-------------------------------------------------------------------------------
-- The categorized bags sit on top of ElvUI's bag module: with ElvUI's bags
-- turned off (another bag addon in use) none of our hooks or events may go
-- in, or the bank event still pops our windows open next to that addon's.
-- E.private needs a reload to change, so this can't flip mid-session.
function module:IsCategorizedBagsActive()
	return E.private.bags.enable and module.db and module.db.enable and true or false
end

-- Hooks and events are set up once, the first time a profile with the
-- categorized bags turned on is active (at login or after a profile switch).
-- The handlers check IsCategorizedBagsActive themselves. The cursor events
-- come and go with the windows, see RegisterBagEventsFor.
local function SetupHooks()
	if module.hooksSetUp then
		return
	end
	module.hooksSetUp = true

	module:SecureHook(B, "OpenBags", "OnElvUIBagsOpened")
	module:SecureHook(B, "CloseAllBags", "OnElvUIBagsClosed")
	module:SecureHook("GameTooltip_SetDefaultAnchor", "OnGameTooltipDefaultAnchor")
	module:RegisterEvent("PLAYER_REGEN_DISABLED", "OnCombatStart")

	-- Registered even when duplicate merging is off: the option can be
	-- flipped at any time, and a missed open/close would leave the panel
	-- state wrong until the next one. A renamed/removed event must not take
	-- the whole module down with it, hence the pcall.
	for event in pairs(module.ITEM_PANEL_EVENTS) do
		pcall(module.RegisterEvent, module, event, "OnItemPanelEvent")
	end

	if #module.BankBagIDs > 0 or #module.WarbandBagIDs > 0 then
		module:RegisterEvent("BANKFRAME_OPENED", "OnBankOpened")
		module:RegisterEvent("BANKFRAME_CLOSED", "OnBankClosed")
		module:RegisterEvent("BANK_TABS_CHANGED", "OnBankTabsChanged")
		module:RegisterEvent("BANK_TAB_SETTINGS_UPDATED", "OnBankTabsChanged")
	end
end

-- Opens the bags with the character window and closes them with it. The hooks
-- go in on first use only, so the option costs nothing while it stays off.
function module:UpdateCharacterFrameHook()
	local frame = _G.CharacterFrame
	if not (frame and module:IsCategorizedBagsActive() and module.db.openWithCharacter) or module.characterHooked then
		return
	end
	module.characterHooked = true

	frame:HookScript("OnShow", function()
		if
			module:IsCategorizedBagsActive()
			and module.db.openWithCharacter
			and not (module.frame and module.frame:IsShown())
		then
			module:ShowCategoryFrame()
		end
	end)
	frame:HookScript("OnHide", function()
		if module:IsCategorizedBagsActive() and module.db.openWithCharacter then
			module:HideCategoryFrame()
		end
	end)
end

-- One-time cleanup for a profile saved before Bank/Warband got their own
-- frame: db.viewMode ("CATEGORY"/"ALL"/"BAG" now) could still hold a
-- leftover "BANK"/"WARBAND" from back when this field also drove the bag
-- frame's own view - neither is a bag-frame view any more, and leaving
-- one in place would mean no sidebar row ever shows as selected.
local function MigrateViewMode(db)
	if db.viewMode == "BANK" or db.viewMode == "WARBAND" then
		db.viewMode = "CATEGORY"
	end
end

function module:Initialize()
	local db = F.GetDBFromPath("mui.bags.categorizedBags") or E.db.mui.bags.categorizedBags
	module.db = db

	module.searchText = ""
	module.bankViewMode = module.bankViewMode or "BANK_ALL"

	-- Account-wide and independent of the categorized bags, see Offline.lua and AutoGold.lua
	module:UpdateOffline()
	module:UpdateAutoGold()
	module:UpdateGoldSession()
	module:UpdateUnusableTint()

	if not module:IsCategorizedBagsActive() then
		return
	end

	MigrateViewMode(db)
	SetupHooks()
	module:UpdateJunkAutoSell()
	module:UpdateCharacterFrameHook()
end

function module:ProfileUpdate()
	local db = F.GetDBFromPath("mui.bags.categorizedBags") or E.db.mui.bags.categorizedBags
	module.db = db
	module:InvalidateCategoryCache()

	-- A profile with the categorized bags off closes ours, the next open uses
	-- ElvUI's bag frame. Hiding our bank frame also ends the bank interaction.
	module:UpdateJunkAutoSell()
	module:UpdateGoldSession()
	module:UpdateUnusableTint()

	if not module:IsCategorizedBagsActive() then
		module:HideCategoryFrame()
		module:HideBankFrame()
		return
	end

	MigrateViewMode(db)
	SetupHooks()
	module:UpdateCharacterFrameHook()

	if module.frame and module.frame:IsShown() then
		module:RefreshCategoryFrame()
	end

	if module.bankFrame and module.bankFrame:IsShown() and module.RefreshBankCategoryFrame then
		module:RefreshBankCategoryFrame()
	end
end

-------------------------------------------------------------------------------
--  Exposed to BankFrame.lua
-------------------------------------------------------------------------------
-- Load_Bags.xml loads each Modules/Bags/*.lua file as its own separate Lua
-- chunk, so file-local `local function`s here aren't visible there - anything
-- BankFrame.lua needs to call has to be published onto the shared `module`
-- table instead (already true of CreatePoolSet/RenderCategorySections/
-- GetBankTabSlotState/BANK_FRAME_NAME above; simple upvalues like
-- CHARACTER_BANK_TYPE or the C_Bank.* functions aren't real logic, so
-- BankFrame.lua just redeclares those itself rather than routing them
-- through here too).
module.CollectItemsByBagFrom = CollectItemsByBagFrom
module.BuildFlatSectionsFrom = BuildFlatSectionsFrom
module.BuildBagSectionsFrom = BuildBagSectionsFrom
module.GetBagIcon = GetBagIcon
module.GetBagDisplayName = GetBagDisplayName
module.SetCategoryIcon = SetCategoryIcon
module.VIEW_MODE_ROW_HEIGHT = VIEW_MODE_ROW_HEIGHT
module.COLLAPSED_SIDEBAR_WIDTH = COLLAPSED_SIDEBAR_WIDTH
module.SkinScrollBar = SkinScrollBar
module.SetTitleCount = SetTitleCount
module.AnyItemPanelOpen = AnyItemPanelOpen
module.SetFillBar = SetFillBar
module.CreateFillBar = CreateFillBar
module.CountSearchHits = CountSearchHits

MER:RegisterModule(module:GetName())
