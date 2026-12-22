local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_FarmGoals") ---@class FarmGoals
local WS = W:GetModule("Skins")

-------------------------------------------------------------------------------
--  Farm Goals: a small bar of the items and currencies you are farming, each
--  with a target amount. A tile shows what you have, the goal and a progress
--  bar; its tooltip adds what this session brought and about how many more
--  pickups the goal needs.
--
--  Goals are per character: E.private.mui.farmGoals.goals, in display order,
--  { type = "item" | "currency", id = number, goal = number }.
--
--  Add: drop an item on the slot that shows while you carry one on the cursor,
--  /muifarm <link or ID> [amount], or the options page.
-------------------------------------------------------------------------------

local _G = _G
local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min
local format, ipairs, strmatch, strtrim, tonumber, type, unpack =
	format, ipairs, strmatch, strtrim, tonumber, type, unpack
local tinsert, tremove, wipe = tinsert, tremove, wipe

local C_CurrencyInfo_GetCurrencyInfo = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
local C_Item_GetItemCount = C_Item.GetItemCount
local C_Item_GetItemIconByID = C_Item.GetItemIconByID
local C_Item_GetItemInfoInstant = C_Item.GetItemInfoInstant
local C_Item_GetItemNameByID = C_Item.GetItemNameByID
local ClearCursor = ClearCursor
local CreateFrame = CreateFrame
local GameTooltip = GameTooltip
local GetCursorInfo = GetCursorInfo
local InCombatLockdown = InCombatLockdown
local IsInInstance = IsInInstance
local IsShiftKeyDown = IsShiftKeyDown

local QUESTION_MARK_ICON = 134400

-- Counts are still loading for a moment after a loading screen: changes in
-- that time only move the starting point, they are no pickups
local SETTLE_TIME = 3
local UPDATE_DELAY = 0.1

-- anchor: corner the tiles start from, x/y: the way they grow
local DIRECTIONS = {
	RIGHT = { anchor = "TOPLEFT", x = 1, y = 0 },
	LEFT = { anchor = "TOPRIGHT", x = -1, y = 0 },
	UP = { anchor = "BOTTOMLEFT", x = 0, y = 1 },
	DOWN = { anchor = "TOPLEFT", x = 0, y = -1 },
}

local EVENTS = {
	"PLAYER_ENTERING_WORLD",
	"PLAYER_REGEN_DISABLED",
	"PLAYER_REGEN_ENABLED",
	"CURSOR_CHANGED",
}

module.tiles = {}
module.session = {} -- [key] = { last, gained, spent, pickups }, since login or reload

local function Goals()
	return E.private.mui.farmGoals.goals
end

local function Key(entry)
	return entry.type .. ":" .. entry.id
end

local function ShortNumber(value)
	return value >= 10000 and E:ShortValue(value, 1) or format("%d", value)
end

-------------------------------------------------------------------------------
--  Items and currencies
-------------------------------------------------------------------------------
---@param kind string "item" or "currency"
---@param id number
---@return string name, number|string icon
function module:GetInfo(kind, id)
	if kind == "currency" then
		local info = C_CurrencyInfo_GetCurrencyInfo and C_CurrencyInfo_GetCurrencyInfo(id)
		if info and info.name and info.name ~= "" then
			return info.name, info.iconFileID or QUESTION_MARK_ICON
		end
	else
		-- The name of an item the client has not loaded yet comes later, the icon is always there
		local name = C_Item_GetItemNameByID(id) or format("%s %d", L["Item"], id)
		return name, C_Item_GetItemIconByID(id) or QUESTION_MARK_ICON
	end

	return format("%s %d", L["Unknown"], id), QUESTION_MARK_ICON
end

---@return number? count nil while the game does not tell it
function module:GetCount(entry)
	local count
	if entry.type == "currency" then
		local info = C_CurrencyInfo_GetCurrencyInfo and C_CurrencyInfo_GetCurrencyInfo(entry.id)
		count = info and info.quantity
	else
		local bank = self.db.includeBank
		count = C_Item_GetItemCount(entry.id, bank, false, bank, bank)
	end

	if E:IsSecretValue(count) or type(count) ~= "number" then
		return
	end
	return count
end

---Reads an item or currency from a link, an item ID or the name of an item you carry
---@param text string
---@return string? kind, number? id
function module:Parse(text)
	text = strtrim(text or "")
	if text == "" then
		return
	end

	local currencyID = tonumber(strmatch(text, "|Hcurrency:(%d+)"))
	if currencyID then
		local info = C_CurrencyInfo_GetCurrencyInfo and C_CurrencyInfo_GetCurrencyInfo(currencyID)
		if info then
			return "currency", currencyID
		end
		return
	end

	local itemID = tonumber(strmatch(text, "|Hitem:(%d+)")) or tonumber(text) or text
	itemID = C_Item_GetItemInfoInstant(itemID)
	if itemID then
		return "item", itemID
	end
end

-------------------------------------------------------------------------------
--  Goals
-------------------------------------------------------------------------------
---@return table? entry, number? index
function module:FindGoal(kind, id)
	for index, entry in ipairs(Goals()) do
		if entry.type == kind and entry.id == id then
			return entry, index
		end
	end
end

---Adds a goal or changes the amount of an existing one, 0 or less removes it
function module:SetGoal(kind, id, amount)
	amount = floor(amount)
	local entry, index = self:FindGoal(kind, id)

	if amount <= 0 then
		if index then
			tremove(Goals(), index)
			self.session[Key(entry)] = nil
		end
	elseif entry then
		entry.goal = amount
	else
		tinsert(Goals(), { type = kind, id = id, goal = amount })
	end

	self:Refresh()
	self:RefreshOptions()
end

function module:RemoveGoal(kind, id)
	self:SetGoal(kind, id, 0)
end

-- An open options page lists the goals
function module:RefreshOptions()
	local dialog = E.Libs.AceConfigDialog
	if dialog and dialog.OpenFrames and dialog.OpenFrames.ElvUI then
		E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
	end
end

-------------------------------------------------------------------------------
--  Session
-------------------------------------------------------------------------------
-- Moves the session of a goal on to the current count
function module:Track(entry, count)
	local key = Key(entry)
	local session = self.session[key]
	if not session then
		session = { last = count, gained = 0, spent = 0, pickups = 0 }
		self.session[key] = session
		return session
	end

	local change = count - session.last
	if change == 0 then
		return session
	end

	local before = session.last
	session.last = count
	if not self.settled then
		return session
	end

	if change > 0 then
		session.gained = session.gained + change
		session.pickups = session.pickups + 1
		if before < entry.goal and count >= entry.goal then
			self:AnnounceGoal(entry)
		end
	else
		session.spent = session.spent - change
	end

	return session
end

---About how many more pickups of this session's average size reach the goal
---@return number? nil without a pickup yet or with the goal reached
function module:GetRemainingPickups(entry, count, session)
	if count >= entry.goal or session.pickups == 0 then
		return
	end
	return ceil((entry.goal - count) / (session.gained / session.pickups))
end

function module:AnnounceGoal(entry)
	if not self.db.notify then
		return
	end

	local name, icon = self:GetInfo(entry.type, entry.id)
	local message = format(L["Goal reached: %d"], entry.goal)

	-- Without the notification module there is no toast, the chat has to do
	local notification = E.db.mui.notification
	local toast = notification
		and notification.enable
		and MER:GetModule("MER_Notification"):DisplayToast(name, message, nil, icon)
	if not toast then
		F.Print(format("%s - %s", name, message))
	end
end

-- The counts mean something else now (bank option), start over from here
function module:ResetBaselines()
	for _, entry in ipairs(Goals()) do
		local session = self.session[Key(entry)]
		if session then
			session.last = self:GetCount(entry) or session.last
		end
	end
end

-------------------------------------------------------------------------------
--  Goal popup
-------------------------------------------------------------------------------
local function AcceptGoal(popup)
	local data = popup.data
	local amount = tonumber(strtrim(popup.editBox:GetText() or ""))
	if data and amount then
		module:SetGoal(data.type, data.id, amount)
	end
end

E.PopupDialogs.MER_FARM_GOAL = {
	text = L["How many of %s do you want?"],
	button1 = _G.ACCEPT,
	button2 = _G.CANCEL,
	hasEditBox = 1,
	maxLetters = 9,
	OnShow = function(self, data)
		local entry = data and module:FindGoal(data.type, data.id)
		self.editBox:SetText(entry and entry.goal or "")
		self.editBox:HighlightText()
		self.editBox:SetFocus()
	end,
	OnAccept = AcceptGoal,
	EditBoxOnEnterPressed = function(self)
		local popup = self:GetParent()
		AcceptGoal(popup)
		popup:Hide()
	end,
	EditBoxOnEscapePressed = function(self)
		self:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

function module:ShowGoalPopup(kind, id)
	local name = self:GetInfo(kind, id)
	E:StaticPopup_Show("MER_FARM_GOAL", F.String.MERATHILISUI(name), nil, { type = kind, id = id })
end

-- An item on the cursor becomes a goal, true when there was one
local function TakeCursorItem()
	local kind, itemID = GetCursorInfo()
	if kind ~= "item" or not itemID then
		return false
	end

	ClearCursor()
	module:ShowGoalPopup("item", itemID)
	return true
end

-------------------------------------------------------------------------------
--  Tiles
-------------------------------------------------------------------------------
local function Tile_OnClick(self, button)
	if TakeCursorItem() then
		return
	end

	local entry = self.entry
	if not entry then
		return
	end

	if button == "LeftButton" then
		module:ShowGoalPopup(entry.type, entry.id)
	elseif button == "RightButton" and IsShiftKeyDown() then
		GameTooltip:Hide()
		module:RemoveGoal(entry.type, entry.id)
	end
end

local function Tile_OnEnter(self)
	local entry = self.entry
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")

	if not entry then
		GameTooltip:AddLine(L["Farm Goals"])
		GameTooltip:AddLine(L["Drop an item here to set a farm goal for it."], 1, 1, 1, true)
		GameTooltip:Show()
		return
	end

	if entry.type == "currency" then
		GameTooltip:SetCurrencyByID(entry.id)
	else
		GameTooltip:SetItemByID(entry.id)
	end

	local count, session = self.count, module.session[Key(entry)]
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(F.String.MERATHILISUI(L["Farm Goals"]))
	if count and session then
		local done = count >= entry.goal
		GameTooltip:AddDoubleLine(
			L["Goal"],
			format("%d / %d", count, entry.goal),
			1,
			1,
			1,
			done and 0.2 or 1,
			done and 1 or 0.82,
			done and 0.2 or 0
		)
		if not done then
			GameTooltip:AddDoubleLine(L["Remaining"], entry.goal - count, 1, 1, 1, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine(L["Gained this session"], session.gained, 1, 1, 1, 0.2, 1, 0.2)
		if session.spent > 0 then
			GameTooltip:AddDoubleLine(L["Spent this session"], session.spent, 1, 1, 1, 1, 0.3, 0.3)
		end

		local pickups = module:GetRemainingPickups(entry, count, session)
		if pickups then
			GameTooltip:AddDoubleLine(L["Pickups to go"], format("~%d", pickups), 1, 1, 1, 1, 1, 1)
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine(L["Left Click:"], L["Change Goal"], 1, 1, 1, 1, 1, 1)
	GameTooltip:AddDoubleLine(L["Shift + Right Click:"], L["Remove"], 1, 1, 1, 1, 1, 1)
	GameTooltip:Show()
end

local function Tile_OnLeave()
	GameTooltip:Hide()
end

function module:CreateTile()
	local tile = CreateFrame("Button", nil, self.bar)
	tile:SetTemplate()
	WS:CreateShadow(tile)
	tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	tile.icon = tile:CreateTexture(nil, "ARTWORK")
	tile.icon:SetInside()
	tile.icon:SetTexCoord(unpack(E.TexCoords))

	tile.progress = CreateFrame("StatusBar", nil, tile)
	tile.progress:SetStatusBarTexture(E.media.normTex)
	tile.progress:Point("BOTTOMLEFT", tile, "BOTTOMLEFT", 1, 1)
	tile.progress:Point("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -1, 1)
	tile.progress:Height(3)
	tile.progress.bg = tile.progress:CreateTexture(nil, "BACKGROUND")
	tile.progress.bg:SetAllPoints()
	tile.progress.bg:SetColorTexture(0, 0, 0, 0.7)

	-- Above the progress bar
	local overlay = CreateFrame("Frame", nil, tile)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(tile.progress:GetFrameLevel() + 1)

	tile.goalText = overlay:CreateFontString(nil, "OVERLAY")
	tile.goalText:Point("TOPRIGHT", tile, "TOPRIGHT", -1, -2)
	tile.countText = overlay:CreateFontString(nil, "OVERLAY")
	tile.countText:Point("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -1, 5)

	tile:SetScript("OnClick", Tile_OnClick)
	tile:SetScript("OnReceiveDrag", TakeCursorItem)
	tile:SetScript("OnEnter", Tile_OnEnter)
	tile:SetScript("OnLeave", Tile_OnLeave)

	return tile
end

function module:PaintTile(tile, entry)
	local db = self.db
	tile.entry = entry

	F.SetFontFamilyWithDB(tile.countText, { name = db.font.name, style = db.font.style, size = db.font.countSize })
	F.SetFontFamilyWithDB(tile.goalText, { name = db.font.name, style = db.font.style, size = db.font.goalSize })

	-- The slot to drop an item on
	if not entry then
		tile.count = nil
		tile.icon:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
		tile.icon:SetDesaturated(false)
		tile.countText:SetText("")
		tile.goalText:SetText("")
		tile.progress:Hide()
		return
	end

	local _, icon = self:GetInfo(entry.type, entry.id)
	tile.icon:SetTexture(icon)
	tile.goalText:SetText(ShortNumber(entry.goal))
	tile.goalText:SetTextColor(0.7, 0.7, 0.7)
	tile.progress:Show()
	tile.progress:SetMinMaxValues(0, entry.goal)

	local count = self:GetCount(entry)
	tile.count = count
	if not count then
		tile.countText:SetText("?")
		tile.countText:SetTextColor(1, 1, 1)
		tile.progress:SetValue(0)
		return
	end

	self:Track(entry, count)

	local progress = min(count / entry.goal, 1)
	local r, g, b = E:ColorGradient(progress, 1, 0.3, 0.3, 1, 0.82, 0, 0.2, 1, 0.2)
	tile.icon:SetDesaturated(count == 0)
	tile.countText:SetText(ShortNumber(count))
	tile.countText:SetTextColor(r, g, b)
	tile.progress:SetValue(min(count, entry.goal))
	tile.progress:SetStatusBarColor(r, g, b)
end

-------------------------------------------------------------------------------
--  Bar
-------------------------------------------------------------------------------
function module:CreateBar()
	local bar = CreateFrame("Frame", "MER_FarmGoals", E.UIParent)
	bar:SetFrameStrata("LOW")
	bar:Size(self.db.size)
	bar:Point("TOPLEFT", E.UIParent, "LEFT", 4, 100)
	bar:Hide()
	self.bar = bar

	E:CreateMover(
		bar,
		"MER_FarmGoalsMover",
		MER.Title .. L["Farm Goals"],
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		function()
			local db = E.db.mui.farmGoals
			return not (db and db.enable)
		end,
		"mui,modules,farmGoals"
	)
end

function module:ShouldShow()
	local db = self.db
	if not db.enable then
		return false
	end
	if db.hideInCombat and (self.inCombat or InCombatLockdown()) then
		return false
	end
	if db.hideInInstance and IsInInstance() then
		return false
	end
	return true
end

function module:Refresh()
	local bar = self.bar
	if not bar then
		return
	end

	local db, goals = self.db, Goals()
	local direction = DIRECTIONS[db.direction] or DIRECTIONS.RIGHT
	local step = db.size + db.spacing
	local shown = db.enable and #goals or 0

	-- Hidden tiles are painted as well: they keep counting the session
	for index = 1, shown do
		local tile = self.tiles[index]
		if not tile then
			tile = self:CreateTile()
			self.tiles[index] = tile
		end
		self:PaintTile(tile, goals[index])
	end

	if db.enable and db.dropSlot and self.carriesItem then
		shown = shown + 1
		local tile = self.tiles[shown]
		if not tile then
			tile = self:CreateTile()
			self.tiles[shown] = tile
		end
		self:PaintTile(tile, nil)
	end

	for index, tile in ipairs(self.tiles) do
		if index <= shown then
			tile:Size(db.size)
			tile:ClearAllPoints()
			tile:Point(
				direction.anchor,
				bar,
				direction.anchor,
				direction.x * (index - 1) * step,
				direction.y * (index - 1) * step
			)
			tile:Show()
		else
			tile.entry = nil
			tile:Hide()
		end
	end

	-- The drop slot hangs over the end, so carrying an item does not move the bar
	local length = max(1, #goals) * step - db.spacing
	local width = direction.x ~= 0 and length or db.size
	local height = direction.y ~= 0 and length or db.size
	bar:Size(width, height)
	if bar.mover then
		bar.mover:Size(width, height)
	end

	bar:SetShown(shown > 0 and self:ShouldShow())

	-- Keep an open tooltip current
	for index = 1, shown do
		local tile = self.tiles[index]
		if tile:IsShown() and GameTooltip:IsOwned(tile) then
			Tile_OnEnter(tile)
		end
	end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
-- One loot fires several events, they are read together
function module:QueueRefresh()
	if self.refreshQueued then
		return
	end
	self.refreshQueued = true
	E:Delay(UPDATE_DELAY, self.RunQueuedRefresh)
end

function module.RunQueuedRefresh()
	module.refreshQueued = nil
	if module.db.enable then
		module:Refresh()
	end
end

function module:PLAYER_ENTERING_WORLD()
	self.settled = false
	self.settleToken = (self.settleToken or 0) + 1
	local token = self.settleToken
	E:Delay(SETTLE_TIME, function()
		if token ~= self.settleToken or not self.db.enable then
			return
		end
		-- Takes over the loaded counts before changes count as pickups
		self:Refresh()
		self.settled = true
	end)
	self:Refresh()
end

function module:PLAYER_REGEN_DISABLED()
	self.inCombat = true
	self:Refresh()
end

function module:PLAYER_REGEN_ENABLED()
	self.inCombat = false
	self:Refresh()
end

function module:CURSOR_CHANGED()
	local carries = GetCursorInfo() == "item"
	if carries ~= (self.carriesItem or false) then
		self.carriesItem = carries
		self:Refresh()
	end
end

function module:UpdateEvents()
	if self.db.enable == (self.listening or false) then
		return
	end
	self.listening = self.db.enable

	if not self.db.enable then
		self:UnregisterAllEvents()
		self.settled = false
		self.carriesItem = false
		wipe(self.session)
		return
	end

	for _, event in ipairs(EVENTS) do
		self:RegisterEvent(event)
	end
	self:RegisterEvent("BAG_UPDATE_DELAYED", "QueueRefresh")
	if C_CurrencyInfo_GetCurrencyInfo then
		self:RegisterEvent("CURRENCY_DISPLAY_UPDATE", "QueueRefresh")
	end

	-- Switched on in the options: the world is there already
	self:PLAYER_ENTERING_WORLD()
end

function module:SettingsUpdate()
	self.db = E.db.mui.farmGoals

	if self.db.enable and not self.bar then
		self:CreateBar()
	end

	if self.includeBank ~= nil and self.includeBank ~= self.db.includeBank then
		self:ResetBaselines()
	end
	self.includeBank = self.db.includeBank

	self:UpdateEvents()
	self:Refresh()
end

function module:Initialize()
	self:SettingsUpdate()
end

function module:ProfileUpdate()
	self:SettingsUpdate()
end

MER:AddCommand("FARMGOALS", { "/muifarm" }, function(msg)
	msg = strtrim(msg or "")
	if msg == "" then
		E:ToggleOptions("mui,modules,farmGoals")
		return
	end

	if not (module.db and module.db.enable) then
		F.Print(L["Farm Goals is off, turn it on in the options under Modules."])
		return
	end

	-- The amount is a second word: "<link> 200", "210930 200"
	local text, amount = strmatch(msg, "^(.-)%s+(%d+)$")
	local kind, id = module:Parse(text or msg)
	if not kind and text then
		-- An item name that ends with a number
		amount = nil
		kind, id = module:Parse(msg)
	end
	if not kind then
		F.Print(L["Usage: /muifarm [item or currency link, or item ID] [amount]"])
		return
	end

	if amount then
		module:SetGoal(kind, id, tonumber(amount))
	else
		module:ShowGoalPopup(kind, id)
	end
end)

MER:RegisterModule(module:GetName())
