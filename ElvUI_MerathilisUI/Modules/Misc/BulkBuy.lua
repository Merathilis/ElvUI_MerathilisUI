local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc
local WS = W:GetModule("Skins")
local S = E:GetModule("Skins")

--[[
	Bulk Buy: a shift-click on a vendor item opens a quantity window in place of
	Blizzard's split popup (an item sold one at a time, which gets no popup, opens it
	from the click alone) and buys any amount: one purchase of at most
	GetMerchantItemMaxStack at a time, the next sent once the bags show the last.

	The window caps the amount at what the bags hold (bag families and the reagent
	bag), the money and every item or currency cost allow, and the vendor's stock.
	Extended costs and expensive orders ask first. A purchase paid in a limited
	currency keeps Blizzard's own popup and prompt, so does an item that costs a
	currency directly, and on WoW Forever everything under the Gamepad interface style.

	Taint: Blizzard's split popup is only hidden, nothing is written to it or to the
	merchant buttons. Purchases go through BuyMerchantItem, which is not protected.

	Cost: the hooks are installed on the first enable and return at once while off,
	events are registered only while the window or a confirm is up or a run is going.
]]

local _G = _G
local floor, max, min = math.floor, math.max, math.min
local format, ipairs, select, tconcat, tostring, type, wipe = format, ipairs, select, table.concat, tostring, type, wipe
local band = bit.band

local BuyMerchantItem = BuyMerchantItem
local CreateFrame = CreateFrame
local GetCurrentKeyBoardFocus = GetCurrentKeyBoardFocus
local GetMerchantItemCostInfo = GetMerchantItemCostInfo
local GetMerchantItemCostItem = GetMerchantItemCostItem
local GetMerchantItemID = GetMerchantItemID
local GetMerchantItemLink = GetMerchantItemLink
local GetMerchantItemMaxStack = GetMerchantItemMaxStack
local GetMoney = GetMoney
local hooksecurefunc = hooksecurefunc
local IsModifiedClick = IsModifiedClick

local C_Container = C_Container
local C_CurrencyInfo = C_CurrencyInfo
local C_Item = C_Item
local C_MerchantFrame = C_MerchantFrame
local C_Timer_After = C_Timer.After

local MAX_COSTS = _G.MAX_ITEM_COST or 3
local HIGH_PRICE = _G.MERCHANT_HIGH_PRICE_COST or 1500000
local MAX_LETTERS = 6

local WIDTH = 236
local HEADER_HEIGHT = 24
local PADDING = 8
local ROW_HEIGHT = 20
local BUTTON_WIDTH = 68
local BUTTON_HEIGHT = 22
local HEIGHT = HEADER_HEIGHT + PADDING + ROW_HEIGHT + 4 + ROW_HEIGHT + PADDING + BUTTON_HEIGHT + PADDING

local BAGS = { _G.BACKPACK_CONTAINER or 0 }
for bag = 1, _G.NUM_BAG_SLOTS or 4 do
	BAGS[#BAGS + 1] = bag
end
local REAGENT_BAG = Enum.BagIndex and Enum.BagIndex.ReagentBag
if REAGENT_BAG then
	BAGS[#BAGS + 1] = REAGENT_BAG
end

-- /muidev debug BulkBuy, then /muidev log
local DEBUG_CHANNEL = "BulkBuy"
local function Debug(...)
	F.Developer.Debug(DEBUG_CHANNEL, ...)
end

local function DB()
	return E.db.mui.misc.bulkBuy
end

local dialog, events, job, confirmShown, hooked
local refreshQueued = false
local costParts = {} -- CostText's pieces, reused
local limits = {} -- MaxPurchases' breakdown, read by the Max tooltip

local function Enabled()
	return DB().enable == true
end

-- Blizzard's split popup is part of the controller navigation there
local function GamepadInterface()
	if not E.Forever then
		return false
	end
	local style, types = _G.C_InputInterfaceStyle, Enum.InputDeviceInterfaceType
	return style ~= nil and types ~= nil and style.GetCurrentStyle() == types.Gamepad
end

-------------------------------------------------------------------------------
-- Limits and costs
-------------------------------------------------------------------------------

-- Free room for the item in the bags it may go into: empty slots in bags of its
-- family (a quiver takes only arrows, a soul bag only shards), the reagent bag for
-- reagents, and what its own partial stacks still hold (also returned on its own)
local function BagRoom(itemID, stackSize)
	local family = C_Item.GetItemFamily(itemID) or 0
	local isReagent = select(17, C_Item.GetItemInfo(itemID))
	local room, partial = 0, 0

	for _, bag in ipairs(BAGS) do
		local fits
		if bag == REAGENT_BAG then
			fits = isReagent
		else
			local _, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
			fits = not bagFamily or bagFamily == 0 or band(bagFamily, family) ~= 0
		end

		if fits then
			for slot = 1, C_Container.GetContainerNumSlots(bag) do
				local id = C_Container.GetContainerItemID(bag, slot)
				if not id then
					room = room + stackSize
				elseif id == itemID then
					local info = C_Container.GetContainerItemInfo(bag, slot)
					local free = max(stackSize - (info and info.stackCount or stackSize), 0)
					room = room + free
					partial = partial + free
				end
			end
		end
	end

	return room, partial
end

-- The most whole purchases the bags, the stock, the money and every item or
-- currency cost allow. Each limit goes into limits for the Max tooltip: fit,
-- afford (math.huge for a free item) and stock (-1 for unlimited) in purchases
local function MaxPurchases(index, info, itemID, step, stackSize)
	local room, partial = BagRoom(itemID, stackSize)
	local fit = floor(min(room, 999999) / step)

	local afford = math.huge
	if info.price > 0 then
		afford = floor(GetMoney() / info.price)
	end
	for i = 1, MAX_COSTS do
		local _, value, link, currencyName = GetMerchantItemCostItem(index, i)
		if link and value and value > 0 then
			local have
			if currencyName then
				local currency = C_CurrencyInfo.GetCurrencyInfoFromLink(link)
				have = currency and currency.quantity
			else
				have = C_Item.GetItemCount(link, false, false, true)
			end
			if have then
				afford = min(afford, floor(have / value))
			end
		end
	end

	local purchases = min(fit, afford)
	if info.numAvailable >= 0 then
		purchases = min(purchases, info.numAvailable)
	end

	limits.fit, limits.afford, limits.stock, limits.partial = fit, afford, info.numAvailable, partial
	return max(purchases, 0)
end

local function CostText(index, info, purchases)
	wipe(costParts)
	if info.price > 0 then
		costParts[#costParts + 1] = C_CurrencyInfo.GetCoinTextureString(info.price * purchases)
	end
	for i = 1, MAX_COSTS do
		local texture, value = GetMerchantItemCostItem(index, i)
		if texture and value and value > 0 then
			costParts[#costParts + 1] = format("%d |T%s:0:0:0:0:64:64:5:59:5:59|t", value * purchases, texture)
		end
	end
	return tconcat(costParts, "  ")
end

-- Paid in a limited currency: Blizzard confirms it with its own prompt, which says
-- when it is the last purchase you can make
local function LimitedCurrencyCost(index)
	if (GetMerchantItemCostInfo(index) or 0) ~= 1 then
		return false
	end
	local _, _, link = GetMerchantItemCostItem(index, 1)
	local limited = C_Item.GetLimitedCurrencyItemInfo
	return link ~= nil and limited ~= nil and limited(link) ~= nil
end

-------------------------------------------------------------------------------
-- Buying
-------------------------------------------------------------------------------
local function SyncEvents()
	if not events then
		return
	end

	if job or confirmShown or (dialog and dialog:IsShown()) then
		events:RegisterEvent("MERCHANT_CLOSED")
	else
		events:UnregisterEvent("MERCHANT_CLOSED")
	end

	if job then
		events:RegisterEvent("BAG_UPDATE_DELAYED")
		events:RegisterEvent("UI_ERROR_MESSAGE")
	else
		events:UnregisterEvent("BAG_UPDATE_DELAYED")
		events:UnregisterEvent("UI_ERROR_MESSAGE")
	end
end

-- Ends the run. One that ends short (a red error, full bags, the merchant closed,
-- a new order) says how far it got.
local function StopJob()
	local current = job
	job = nil
	SyncEvents()
	if not current then
		return
	end

	local got = C_Item.GetItemCount(current.itemID) - current.base
	Debug("Stop", current.itemID, "got", got, "of", current.target)
	if got < current.target then
		F.Print(format(L["Bulk Buy stopped after %d of %d."], max(got, 0), current.target))
	end
end

-- Sends the next purchase once the bags show the last one; stops on a drop in the
-- count, at the target, or when the merchant no longer sells the item there
local function StepJob()
	local current = job
	if not current then
		return
	end

	local count = C_Item.GetItemCount(current.itemID)
	if count < current.last then
		StopJob()
		return
	end
	current.last = count

	local got = count - current.base
	if got < current.issued then
		return
	end

	local amount = floor(min(current.chunk, current.target - got) / current.step) * current.step
	if amount <= 0 or GetMerchantItemID(current.index) ~= current.itemID then
		StopJob()
		return
	end

	current.issued = got + amount
	Debug("Buy", current.itemID, amount, "issued", current.issued)
	BuyMerchantItem(current.index, amount)
end

-- One order at a time: a new one ends the run still going (and says so)
local function StartJob(index, itemID, quantity, step, chunk)
	if job then
		StopJob()
	end
	if GetMerchantItemID(index) ~= itemID then
		return
	end

	local count = C_Item.GetItemCount(itemID)
	job = {
		index = index,
		itemID = itemID,
		target = quantity,
		step = step,
		chunk = chunk,
		base = count,
		last = count,
		issued = 0,
	}
	SyncEvents()
	StepJob()
end

E.PopupDialogs.MER_BULK_BUY_CONFIRM = {
	text = "%s",
	button1 = L["Buy"],
	button2 = _G.CANCEL,
	OnAccept = function(_, start)
		confirmShown = nil
		start()
	end,
	OnCancel = function()
		confirmShown = nil
		SyncEvents()
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

-- The amount in the box, snapped down to whole purchases within the limit
local function Current()
	local value = dialog.EditBox:GetNumber() or 0
	return floor(min(max(value, 0), dialog.maxQuantity) / dialog.step) * dialog.step
end

local function ShowCost(quantity)
	dialog.Total:SetFormattedText("%s %s", L["Total:"], CostText(dialog.index, dialog.info, quantity / dialog.step))
	dialog.Buy:SetEnabled(quantity > 0)
end

local function SetValue(quantity)
	quantity = floor(min(max(quantity, 0), dialog.maxQuantity) / dialog.step) * dialog.step
	dialog.EditBox:SetText(tostring(quantity))
	dialog.EditBox:HighlightText()
	ShowCost(quantity)
end

-- Re-reads the item after a merchant repaint (paging, the Buyback tab, stock or
-- money changes) and closes the window once its button moved on
local function Refresh()
	local index, owner = dialog.index, dialog.owner
	local info = (_G.MerchantFrame.selectedTab or 1) == 1 and C_MerchantFrame.GetItemInfo(index)
	if not info or GetMerchantItemID(index) ~= dialog.itemID or not owner:IsVisible() or owner:GetID() ~= index then
		dialog:Hide()
		return
	end

	dialog.info = info
	dialog.step = max(info.stackCount, 1)
	dialog.maxQuantity = MaxPurchases(index, info, dialog.itemID, dialog.step, dialog.stackSize) * dialog.step

	if dialog.EditBox:HasFocus() and (dialog.EditBox:GetNumber() or 0) <= dialog.maxQuantity then
		ShowCost(Current())
	else
		SetValue(Current())
	end
end

local function DoBuy()
	local quantity = Current()
	local index, itemID, step, chunk, info = dialog.index, dialog.itemID, dialog.step, dialog.chunk, dialog.info
	dialog:Hide()
	if quantity < step then
		return
	end

	local purchases = quantity / step
	local function start()
		StartJob(index, itemID, quantity, step, chunk)
	end

	if info.hasExtendedCost or info.price * purchases >= HIGH_PRICE then
		local text = format(
			L["Buy %d x %s for %s?"],
			quantity,
			GetMerchantItemLink(index) or info.name or "",
			CostText(index, info, purchases)
		)
		if not C_MerchantFrame.IsMerchantItemRefundable(index) then
			text = text .. "\n\n" .. L["This purchase is not refundable."]
		end
		confirmShown = true
		E:StaticPopup_Show("MER_BULK_BUY_CONFIRM", text, nil, start)
		SyncEvents()
	else
		start()
	end
end

-- Enter and Buy: a typed amount that is not a whole number of purchases first
-- snaps to one, so the box shows what is bought
local function BuyOrSnap()
	local quantity = Current()
	if quantity ~= (dialog.EditBox:GetNumber() or 0) then
		SetValue(quantity)
		return
	end
	DoBuy()
end

-- +1 Stack: up to the next full stack, at least one more purchase
local function NextStack()
	local current = Current()
	local nextAmount = (floor(current / dialog.stackSize) + 1) * dialog.stackSize
	if floor(nextAmount / dialog.step) * dialog.step <= current then
		nextAmount = current + dialog.step
	end
	return nextAmount
end

local function Highlight(value)
	return F.String.MERATHILISUI(tostring(value))
end

-- A Max tooltip amount in items, highlighted when it is the limit
local function LimitLine(tooltip, label, purchases, top)
	local amount = tostring(purchases * dialog.step)
	tooltip:AddDoubleLine(label, purchases == top and Highlight(amount) or amount, 1, 1, 1, 1, 1, 1)
end

local function MaxTooltip(self)
	local tooltip = _G.GameTooltip
	local top = floor(dialog.maxQuantity / dialog.step)
	tooltip:SetOwner(self, "ANCHOR_TOP", 0, 4)
	tooltip:AddDoubleLine(L["You can buy"], Highlight(dialog.maxQuantity), 1, 0.82, 0, 1, 1, 1)
	LimitLine(tooltip, L["Fits in your bags"], limits.fit, top)
	if limits.afford ~= math.huge then
		LimitLine(tooltip, L["You can afford"], limits.afford, top)
	end
	if limits.stock >= 0 then
		LimitLine(tooltip, L["Vendor has"], limits.stock, top)
	end
	tooltip:Show()
end

local function StackTooltip(self)
	local tooltip = _G.GameTooltip
	local amount = floor(min(NextStack(), dialog.maxQuantity) / dialog.step) * dialog.step
	tooltip:SetOwner(self, "ANCHOR_TOP", 0, 4)
	tooltip:AddDoubleLine(L["Goes to"], Highlight(max(amount, 0)), 1, 0.82, 0, 1, 1, 1)
	tooltip:AddDoubleLine(L["Stack Size"], tostring(dialog.stackSize), 1, 1, 1, 1, 1, 1)
	if limits.partial > 0 then
		tooltip:AddDoubleLine(L["Room in partial stacks"], tostring(limits.partial), 1, 1, 1, 1, 1, 1)
	end
	tooltip:Show()
end

local function HideTooltip()
	_G.GameTooltip:Hide()
end

local function CreateButton(text, onClick, onEnter)
	local button = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	button:Size(BUTTON_WIDTH, BUTTON_HEIGHT)
	button:SetText(text)
	S:HandleButton(button)
	button:SetScript("OnClick", onClick)
	if onEnter then
		button:SetScript("OnEnter", onEnter)
		button:SetScript("OnLeave", HideTooltip)
	end
	return button
end

local function CreateDialog()
	dialog = CreateFrame("Frame", "MER_BulkBuy", E.UIParent)
	dialog:Size(WIDTH, HEIGHT)
	dialog:SetFrameStrata("DIALOG")
	dialog:SetTemplate("Transparent")
	WS:CreateShadow(dialog)
	dialog:SetClampedToScreen(true)
	dialog:EnableMouse(true)
	dialog:Hide()
	dialog:SetScript("OnShow", SyncEvents)
	dialog:SetScript("OnHide", SyncEvents)
	_G.tinsert(_G.UISpecialFrames, "MER_BulkBuy")

	local title = F.CreateFS(dialog, 12, L["Bulk Buy"], false)
	title:ClearAllPoints()
	title:SetPoint("LEFT", dialog, "TOPLEFT", PADDING, -HEADER_HEIGHT / 2)

	local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
	close:SetPoint("RIGHT", dialog, "TOPRIGHT", 2, -HEADER_HEIGHT / 2)
	S:HandleCloseButton(close)

	local cc = E.myClassColor
	local accent = dialog:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", dialog, "TOPLEFT", 1, -HEADER_HEIGHT)
	accent:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -1, -HEADER_HEIGHT)
	accent:SetHeight(1)
	accent:SetColorTexture(cc.r, cc.g, cc.b, 0.8)

	local label = F.CreateFS(dialog, 12, L["Amount:"], false)
	label:ClearAllPoints()
	label:SetPoint("TOPLEFT", dialog, "TOPLEFT", PADDING, -(HEADER_HEIGHT + PADDING + 3))

	local editBox = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
	editBox:Size(70, ROW_HEIGHT)
	editBox:SetPoint("LEFT", label, "RIGHT", 10, 0)
	editBox:SetAutoFocus(false)
	editBox:SetNumeric(true)
	editBox:SetMaxLetters(MAX_LETTERS)
	editBox:SetJustifyH("CENTER")
	S:HandleEditBox(editBox)
	editBox:SetScript("OnTextChanged", function(_, userInput)
		if userInput then
			ShowCost(Current())
		end
	end)
	editBox:SetScript("OnEnterPressed", BuyOrSnap)
	editBox:SetScript("OnEscapePressed", function()
		dialog:Hide()
	end)
	-- The wheel steps by one purchase
	editBox:EnableMouseWheel(true)
	editBox:SetScript("OnMouseWheel", function(_, delta)
		SetValue(Current() + delta * dialog.step)
	end)
	dialog.EditBox = editBox

	local total = F.CreateFS(dialog, 12, "", false)
	total:ClearAllPoints()
	total:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -(ROW_HEIGHT - 12) - 6)
	total:SetPoint("RIGHT", dialog, "RIGHT", -PADDING, 0)
	total:SetJustifyH("LEFT")
	dialog.Total = total

	local stack = CreateButton(L["+1 Stack"], function(self)
		SetValue(NextStack())
		if self:IsMouseOver() then
			StackTooltip(self)
		end
	end, StackTooltip)
	stack:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", PADDING, PADDING)

	local maxButton = CreateButton(L["Max"], function()
		SetValue(dialog.maxQuantity)
	end, MaxTooltip)
	maxButton:SetPoint("BOTTOM", dialog, "BOTTOM", 0, PADDING)

	dialog.Buy = CreateButton(L["Buy"], BuyOrSnap)
	dialog.Buy:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -PADDING, PADDING)
end

-------------------------------------------------------------------------------
-- Taking over the click
-------------------------------------------------------------------------------

-- Blizzard's split popup when it is open on owner and ours to take over. Not while
-- a key is still held in it: its OnHide replays key releases through RunBinding,
-- which must not run from our code.
local function OwnsSplitPopup(owner)
	local split = _G.StackSplitFrame
	if not split or not split:IsShown() or split.owner ~= owner then
		return false
	end
	if split.down and next(split.down) then
		return false
	end
	return true
end

-- A shift-click on an item sold one at a time, unless it went into a focused edit
-- box (not the window's own) as a link
local function SingleBuyClick(index)
	local focus = GetCurrentKeyBoardFocus()
	return (_G.MerchantFrame.selectedTab or 1) == 1
		and IsModifiedClick("SPLITSTACK")
		and GetMerchantItemMaxStack(index) == 1
		and (not focus or (dialog ~= nil and focus == dialog.EditBox))
end

local function TakeOver(button)
	if not Enabled() or GamepadInterface() then
		return
	end

	local index = button:GetID()
	local split = OwnsSplitPopup(button)
	if not index or not (split or SingleBuyClick(index)) then
		return
	end

	local itemID = GetMerchantItemID(index)
	local info = itemID and C_MerchantFrame.GetItemInfo(index)
	if not info or info.currencyID or LimitedCurrencyCost(index) then
		return
	end

	-- Only hidden: its OnHide resets the button's own split state
	if split then
		_G.StackSplitFrame:Hide()
	end

	if not dialog then
		CreateDialog()
	end

	local step = max(info.stackCount, 1)
	local maxStack = GetMerchantItemMaxStack(index)
	dialog.owner, dialog.index, dialog.itemID, dialog.info, dialog.step = button, index, itemID, info, step
	dialog.chunk = max(floor((maxStack or step) / step) * step, step)
	-- An item not loaded yet has no stack size: one purchase's cap stands in
	dialog.stackSize = max(C_Item.GetItemMaxStackSizeByID(itemID) or maxStack or step, 1)
	dialog.maxQuantity = step
	dialog.EditBox:SetText(tostring(step))
	Debug("Open", itemID, "step", step, "chunk", dialog.chunk, "stack", dialog.stackSize)

	dialog:ClearAllPoints()
	dialog:SetPoint("BOTTOMLEFT", button, "TOPLEFT", -4, 6)
	dialog:Show()
	Refresh()

	if dialog:IsShown() then
		dialog.EditBox:SetFocus()
		dialog.EditBox:HighlightText()
	end
end

-- Merchant repaints come in bursts: one refresh on the next frame
local function OnRepaint()
	if refreshQueued or not (dialog and dialog:IsShown()) then
		return
	end

	refreshQueued = true
	C_Timer_After(0, function()
		refreshQueued = false
		if dialog:IsShown() then
			Refresh()
		end
	end)
end

local function OnEvent(_, event)
	if event == "BAG_UPDATE_DELAYED" then
		StepJob()
	elseif event == "MERCHANT_CLOSED" then
		if confirmShown then
			confirmShown = nil
			E:StaticPopup_Hide("MER_BULK_BUY_CONFIRM")
		end
		if dialog then
			dialog:Hide()
		end
		StopJob()
	else
		-- UI_ERROR_MESSAGE: any red error during a run ends it, so a purchase the
		-- server refused (full bags, too little money) never stalls it
		StopJob()
	end
end

-- Login and the options share this path
function module:BulkBuy()
	if not Enabled() then
		if confirmShown then
			confirmShown = nil
			E:StaticPopup_Hide("MER_BULK_BUY_CONFIRM")
		end
		if dialog then
			dialog:Hide()
		end
		StopJob()
		return
	end

	if hooked then
		return
	end

	if not (C_MerchantFrame and C_MerchantFrame.GetItemInfo) then
		return
	end

	hooked = true
	events = CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)

	if type(_G.MerchantItemButton_OnModifiedClick) == "function" then
		hooksecurefunc("MerchantItemButton_OnModifiedClick", TakeOver)
	end
	if type(_G.MerchantFrame_Update) == "function" then
		hooksecurefunc("MerchantFrame_Update", OnRepaint)
	end
end

module:AddCallback("BulkBuy")
