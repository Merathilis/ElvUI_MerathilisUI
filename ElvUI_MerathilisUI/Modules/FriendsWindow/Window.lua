local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_FriendsWindow") ---@class FriendsWindow
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

-- The frame of the Friends Window, built when it opens the first time. It is laid out like
-- Blizzard's friends window with the ElvUI and WindTools skin: Battle.net bar, two line rows,
-- tabs below. The icons come from WindTools and follow the settings of its Friend List.

local _G = _G
local format, ipairs, max, pairs, strlower, strtrim, tinsert = format, ipairs, max, pairs, strlower, strtrim, tinsert

local C_Texture = C_Texture
local CreateColor = CreateColor
local CreateDataProvider = CreateDataProvider
local CreateFrame = CreateFrame
local CreateScrollBoxListLinearView = CreateScrollBoxListLinearView
local GameTooltip = GameTooltip
local GetQuestDifficultyColor = GetQuestDifficultyColor
local HideUIPanel = HideUIPanel
local InCombatLockdown = InCombatLockdown
local IsAltKeyDown = IsAltKeyDown
local ScrollUtil = ScrollUtil
local SearchBoxTemplate_OnTextChanged = SearchBoxTemplate_OnTextChanged

local PADDING = 8
local HEADER_HEIGHT = 26
local BAR_HEIGHT = 24
local FOOTER_HEIGHT = 36
local TAB_HEIGHT = 32
local SCROLLBAR_WIDTH = 10
local GROUP_HEIGHT = 22
local STATUS_SIZE = 16
local GAME_ICON_SIZE = 24
local INVITE_WIDTH = 22

-- Everything beside the rows: padding, border and scroll bar
local LIST_INSET = 2 * PADDING + SCROLLBAR_WIDTH + 10
local LIST_TOP = HEADER_HEIGHT + 2 * (BAR_HEIGHT + PADDING) + PADDING

local MEDIA = "Interface\\AddOns\\ElvUI_WindTools\\Media\\FriendList\\"

local STATUS_TEXTURES = {
	default = {
		Online = "Interface\\FriendsFrame\\StatusIcon-Online",
		Offline = "Interface\\FriendsFrame\\StatusIcon-Offline",
		AFK = "Interface\\FriendsFrame\\StatusIcon-Away",
		DND = "Interface\\FriendsFrame\\StatusIcon-DnD",
	},
}
for pack, folder in pairs({ square = "Square", d3 = "D3" }) do
	local path = MEDIA .. "StatusIcons\\" .. folder .. "\\"
	STATUS_TEXTURES[pack] = {
		Online = path .. "Online",
		Offline = path .. "Offline",
		AFK = path .. "AFK",
		DND = path .. "DND",
	}
end

-- By WOW_PROJECT_ID, numbers because not every client knows all of the constants
local PROJECT_ICONS = {
	[1] = "WOW_Retail",
	[2] = "WOW_Classic",
	[5] = "WOW_TBC",
	[11] = "WOW_WotLK",
	[14] = "WOW_Cata",
	[18] = "WOW_Forever",
	[19] = "WOW_MoP",
}
local SEASON_ICONS = { [2] = "WOW_LEG" }

local BNET_COLOR = { r = 0.51, g = 0.773, b = 1 }
-- Name color by game, everything else is Battle.net blue
local CLIENT_COLORS = {
	WoW = { r = 0.866, g = 0.69, b = 0.18 },
	D3 = { r = 0.768, g = 0.121, b = 0.231 },
	OSI = { r = 0.768, g = 0.121, b = 0.231 },
	ANBS = { r = 0.768, g = 0.121, b = 0.231 },
	Fen = { r = 0.768, g = 0.121, b = 0.231 },
	Hero = { r = 0, g = 0.8, b = 1 },
	Pro = { r = 1, g = 1, b = 1 },
	S1 = { r = 0.749, g = 0.501, b = 0.878 },
	S2 = { r = 0.749, g = 0.501, b = 0.878 },
	W3 = { r = 0.796, g = 0.247, b = 0.145 },
	WTCG = { r = 1, g = 0.694, b = 0 },
	GRY = { r = 0.945, g = 0.757, b = 0.149 },
}

local STATUS_ORDER = { "Online", "AFK", "DND" }
local STATUS_LABELS = {
	Online = _G.FRIENDS_LIST_AVAILABLE or L["Online"],
	AFK = _G.FRIENDS_LIST_AWAY or _G.AFK,
	DND = _G.FRIENDS_LIST_BUSY or _G.DND,
}

local window

local FILTER_LABELS = {
	ONLINE = L["Online"],
	WOW = L["In WoW"],
	ALL = L["All"],
}

module.SORT_LABELS = {
	STATUS = L["Status"],
	NAME = L["Name"],
	LEVEL = L["Level"],
	ZONE = L["Zone"],
	CLASS = L["Class"],
}

-------------------------------------------------------------------------------
--  Texts and icons
-------------------------------------------------------------------------------
-- Settings of the WindTools Friend List, so both lists look the same
local function WindDB()
	local db = E.db.WT and E.db.WT.social
	return db and db.friendList or {}
end

local function StatusTexture(status)
	local textures = WindDB().textures
	local pack = STATUS_TEXTURES[textures and textures.status or "square"] or STATUS_TEXTURES.default
	return pack[status]
end

local function FriendStatus(friend)
	return not friend.online and "Offline" or friend.dnd and "DND" or friend.afk and "AFK" or "Online"
end

local function DisplayName(friend)
	return friend.nickname or friend.accountName or friend.plainName
end

-- Without our colors everything of an offline friend stays gray
local function AccountText(friend)
	local name = DisplayName(friend)
	if not friend.online then
		return name
	end
	local color = WindDB().useClientColor ~= false and CLIENT_COLORS[friend.client] or BNET_COLOR
	return F.String.RGB(name, color)
end

local function LevelText(friend)
	if not friend.level then
		return
	elseif not friend.sameGame then
		return F.String.Muted(friend.level)
	elseif WindDB().hideMaxLevel ~= false and friend.level == W.MaxLevelForPlayerExpansion then
		return
	end
	return F.String.RGB(friend.level, GetQuestDifficultyColor(friend.level))
end

local function CharacterText(friend)
	local name = friend.character
	if not name then
		return
	end

	if friend.online and module.db.classColor then
		name = F.String.Class(name, friend.class or "UNKNOWN")
	end
	local level = LevelText(friend)
	return level and format("%s: %s", name, level) or name
end

local function NameText(friend)
	local character = CharacterText(friend)
	-- A character friend without a nickname is just the character
	if not friend.isBNet and not friend.nickname then
		return character
	end
	return character and format("%s || %s", AccountText(friend), character) or AccountText(friend)
end

local function LastOnline(friend)
	local getText = _G.FriendsFrame_GetLastOnline
	return friend.lastOnline and getText and getText(friend.lastOnline) or L["Offline"]
end

local function InfoText(friend)
	if not friend.online then
		return LastOnline(friend)
	elseif friend.sameGame then
		local zone, realm = friend.zone, friend.realm
		if realm == E.myrealm or WindDB().hideRealm then
			realm = nil
		end
		return zone and realm and format("%s - %s", zone, realm) or zone or realm or friend.presence or ""
	elseif friend.inApp then
		return friend.presence or "Battle.net"
	end
	return friend.presence or friend.zone or ""
end

-- WindTools' icon for the WoW version or the faction, for other games Blizzard's own
local function SetGameIcon(texture, friend)
	local textures = WindDB().textures
	local mode = textures and textures.gameIcon or "PATCH"

	local icon
	if mode == "PATCH" and friend.inWoW then
		icon = SEASON_ICONS[friend.season] or PROJECT_ICONS[friend.project]
	elseif mode == "FACTION" and (friend.faction == "Alliance" or friend.faction == "Horde") then
		icon = friend.faction
	end

	if icon then
		texture:SetTexture(MEDIA .. "GameIcons\\" .. icon)
		texture:SetTexCoord(0.15, 0.85, 0.15, 0.85)
	elseif friend.client and C_Texture.SetTitleIconTexture then
		texture:SetTexCoord(0, 1, 0, 1)
		C_Texture.SetTitleIconTexture(texture, friend.client)
	else
		texture:SetTexture()
	end
end

-------------------------------------------------------------------------------
--  Menus
-------------------------------------------------------------------------------
-- The window owns the menus: rows are handed out again on every refresh
local function OpenMenu(build)
	local menuUtil = _G.MenuUtil
	if menuUtil and menuUtil.CreateContextMenu then
		GameTooltip:Hide()
		menuUtil.CreateContextMenu(window, function(_, root)
			build(root)
		end)
	end
end

local function OpenFriendMenu(friend)
	OpenMenu(function(root)
		root:CreateTitle(DisplayName(friend))

		if friend.isBNet and friend.accountName or friend.online then
			root:CreateButton(L["Whisper"], function()
				module:Whisper(friend)
			end)
		end

		local targets = module:GetInviteTargets(friend)
		for _, target in ipairs(targets) do
			local text = #targets > 1
					and format("%s: %s", L["Invite"], F.String.Class(target.name, target.class or "UNKNOWN"))
				or L["Invite"]
			root:CreateButton(text, function()
				module:Invite(target)
			end)
		end

		root:CreateDivider()
		root:CreateButton(module:GetNickname(friend.key) and L["Change Nickname"] or L["Set Nickname"], function()
			module:ShowNicknamePopup(friend)
		end)

		local groups = root:CreateButton(L["Groups"])
		for _, group in ipairs(module:Store().groups) do
			local id = group.id
			groups:CreateCheckbox(group.name, function()
				return module:IsInGroup(friend.key, id)
			end, function()
				module:SetInGroup(friend.key, id, not module:IsInGroup(friend.key, id))
			end)
		end
		groups:CreateButton(L["New Group"], function()
			module:ShowNewGroupPopup(friend.key)
		end)
	end)
end

local function PickGroupColor(group)
	local color = group.color or E.myClassColor
	local r, g, b = color.r, color.g, color.b
	local hadColor = group.color ~= nil
	local picker = _G.ColorPickerFrame

	picker:SetupColorPickerAndShow({
		r = r,
		g = g,
		b = b,
		hasOpacity = false,
		swatchFunc = function()
			module:SetGroupColor(group.id, picker:GetColorRGB())
		end,
		cancelFunc = function()
			if hadColor then
				module:SetGroupColor(group.id, r, g, b)
			else
				module:SetGroupColor(group.id)
			end
		end,
	})
end

local function OpenGroupMenu(group)
	local _, index = module:FindGroup(group.id)
	if not index then
		return
	end

	OpenMenu(function(root)
		root:CreateTitle(group.name)
		root:CreateButton(L["Rename"], function()
			module:ShowRenameGroupPopup(group)
		end)
		root:CreateButton(L["Color"], function()
			PickGroupColor(group)
		end)
		if group.color then
			root:CreateButton(L["Reset Color"], function()
				module:SetGroupColor(group.id)
			end)
		end
		if index > 1 then
			root:CreateButton(L["Move Up"], function()
				module:MoveGroup(group.id, -1)
			end)
		end
		if index < #module:Store().groups then
			root:CreateButton(L["Move Down"], function()
				module:MoveGroup(group.id, 1)
			end)
		end
		root:CreateDivider()
		root:CreateButton(L["Delete"], function()
			module:ShowDeleteGroupPopup(group)
		end)
	end)
end

local function OpenStatusMenu()
	OpenMenu(function(root)
		root:CreateTitle(L["Status"])
		for _, status in ipairs(STATUS_ORDER) do
			root:CreateRadio(format("|T%s:14:14|t %s", StatusTexture(status), STATUS_LABELS[status]), function()
				local _, current = module:ReadAccount()
				return current == status
			end, function()
				module:SetAccountStatus(status)
			end)
		end
	end)
end

local function OpenSortMenu()
	OpenMenu(function(root)
		root:CreateTitle(L["Sort by"])
		for _, key in ipairs(module.SORT_ORDER) do
			root:CreateRadio(module.SORT_LABELS[key], function()
				return module.db.sort == key
			end, function()
				module.db.sort = key
				module:Refresh()
			end)
		end
	end)
end

-------------------------------------------------------------------------------
--  Rows
-------------------------------------------------------------------------------
local function AddLine(label, value)
	if value then
		GameTooltip:AddDoubleLine(label, value, 0.7, 0.7, 0.7, 1, 1, 1)
	end
end

local function Row_ShowTooltip(row)
	local data = row.data
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")

	if data.type == "header" then
		GameTooltip:AddLine(data.name)
		GameTooltip:AddDoubleLine(L["Left Click:"], data.collapsed and L["Expand"] or L["Collapse"], 1, 1, 1, 1, 1, 1)
		if data.group then
			GameTooltip:AddDoubleLine(L["Right Click:"], L["Edit Group"], 1, 1, 1, 1, 1, 1)
		end
		GameTooltip:Show()
		return
	end

	local friend = data.friend
	GameTooltip:AddLine(DisplayName(friend))
	if friend.nickname then
		AddLine(L["Name"], friend.accountName or friend.fullName)
	end
	AddLine("BattleTag", friend.battleTag)
	if friend.character then
		AddLine(L["Character"], CharacterText(friend))
		AddLine(L["Class"], friend.className)
		AddLine(L["Realm"], friend.realm)
		AddLine(L["Zone"], friend.zone)
	end
	if friend.online and not friend.sameGame then
		AddLine(L["Status"], friend.presence)
	elseif not friend.online then
		AddLine(L["Last Online"], friend.lastOnline and LastOnline(friend))
	end
	if friend.message then
		GameTooltip:AddLine(friend.message, 0.5, 0.8, 1, true)
	end
	if friend.note then
		GameTooltip:AddLine(format("%s: %s", L["Note"], friend.note), 1, 0.82, 0, true)
	end

	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine(L["Left Click:"], L["Whisper"], 1, 1, 1, 1, 1, 1)
	if friend.sameGame then
		GameTooltip:AddDoubleLine(L["Alt + Left Click:"], L["Invite"], 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:AddDoubleLine(L["Right Click:"], L["Menu"], 1, 1, 1, 1, 1, 1)
	GameTooltip:Show()
end

local function Row_OnLeave()
	GameTooltip:Hide()
end

-- Several game accounts are online at once: the menu asks which one
local function InviteFriend(friend)
	local targets = module:GetInviteTargets(friend)
	if #targets == 1 then
		module:Invite(targets[1])
	elseif #targets > 1 then
		OpenFriendMenu(friend)
	end
end

local function Row_OnClick(row, button)
	local data = row.data
	if data.type == "header" then
		if button == "LeftButton" then
			module:ToggleCollapsed(data.id)
		elseif data.group then
			OpenGroupMenu(data.group)
		end
		return
	end

	local friend = data.friend
	if button == "RightButton" then
		OpenFriendMenu(friend)
	elseif IsAltKeyDown() then
		InviteFriend(friend)
	else
		module:Whisper(friend)
	end
end

local function Invite_OnClick(button)
	InviteFriend(button:GetParent().data.friend)
end

local function Invite_OnEnter(button)
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:AddLine(L["Invite"])
	GameTooltip:Show()
end

local function CreateInviteButton(row)
	local button = CreateFrame("Button", nil, row)
	button:SetWidth(INVITE_WIDTH)
	button:SetPoint("TOPRIGHT", -2, -3)
	button:SetPoint("BOTTOMRIGHT", -2, 3)
	S:HandleButton(button)

	button.Icon = button:CreateTexture(nil, "OVERLAY")
	button.Icon:SetSize(14, 14)
	button.Icon:SetPoint("CENTER")
	button.Icon:SetTexture(W.Media.Icons.buttonPlus)

	button:SetScript("OnClick", Invite_OnClick)
	button:HookScript("OnEnter", Invite_OnEnter)
	button:HookScript("OnLeave", Row_OnLeave)

	return button
end

local function SetupRow(row)
	local cc = E.myClassColor
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	row.Background = row:CreateTexture(nil, "BACKGROUND")
	row.Background:SetPoint("TOPLEFT", 0, -1)
	row.Background:SetPoint("BOTTOMRIGHT", 0, 1)

	-- The blue fade WindTools puts behind the game icon
	row.Fade = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.Fade:SetTexture(E.media.blankTex)
	row.Fade:SetPoint("TOPLEFT", row, "TOP", 0, -1)
	row.Fade:SetPoint("BOTTOMRIGHT", 0, 1)
	row.Fade:SetGradient("HORIZONTAL", CreateColor(0.243, 0.57, 1, 0), CreateColor(0.243, 0.57, 1, 0.25))

	-- Group headers: a fade in the group's color with a solid edge
	row.Tint = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.Tint:SetTexture(E.media.blankTex)
	row.Tint:SetAllPoints(row.Background)
	row.Bar = row:CreateTexture(nil, "ARTWORK")
	row.Bar:SetPoint("TOPLEFT", row.Background)
	row.Bar:SetPoint("BOTTOMLEFT", row.Background)
	row.Bar:SetWidth(2)

	local highlight = row:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints(row.Background)
	highlight:SetColorTexture(cc.r, cc.g, cc.b, 0.15)

	-- Status of a friend, arrow of a group
	row.Status = row:CreateTexture(nil, "ARTWORK")

	row.Text = row:CreateFontString(nil, "OVERLAY")
	row.Text:SetJustifyH("LEFT")
	row.Text:SetWordWrap(false)

	row.Info = row:CreateFontString(nil, "OVERLAY")
	row.Info:SetWordWrap(false)

	row.Favorite = row:CreateTexture(nil, "OVERLAY")
	row.Favorite:SetAtlas("friendslist-favorite")
	row.Favorite:SetSize(17, 17)

	row.Invite = CreateInviteButton(row)

	row.GameIcon = row:CreateTexture(nil, "ARTWORK")
	row.GameIcon:SetSize(GAME_ICON_SIZE, GAME_ICON_SIZE)
	row.GameIcon:SetPoint("RIGHT", row.Invite, "LEFT", -5, 0)

	row:SetScript("OnClick", Row_OnClick)
	row:SetScript("OnEnter", Row_ShowTooltip)
	row:SetScript("OnLeave", Row_OnLeave)
end

local function InitHeader(row, data)
	local color = data.group and data.group.color or E.myClassColor
	local r, g, b = color.r, color.g, color.b
	row.Tint:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.35), CreateColor(r, g, b, 0.03))
	row.Bar:SetColorTexture(r, g, b, 1)

	row.Status:SetTexture(E.Media.Textures.ArrowUp)
	row.Status:SetRotation(data.collapsed and S.ArrowRotation.right or S.ArrowRotation.down)
	row.Status:SetVertexColor(r, g, b)
	row.Status:SetSize(10, 10)
	row.Status:SetPoint("LEFT", 8, 0)

	row.Info:SetPoint("RIGHT", -8, 0)
	row.Info:SetJustifyH("RIGHT")
	row.Info:SetText(format("%d/%d", data.online, data.total))
	row.Info:SetTextColor(0.7, 0.7, 0.7)

	row.Text:SetPoint("LEFT", row.Status, "RIGHT", 6, 0)
	row.Text:SetPoint("RIGHT", row.Info, "LEFT", -8, 0)
	row.Text:SetText(data.name)
	row.Text:SetTextColor(r, g, b)
end

local function InitFriend(row, friend)
	-- Blizzard's tints: blue for Battle.net, gold for characters, gray while offline
	if not friend.online then
		row.Background:SetColorTexture(0.588, 0.588, 0.588, 0.05)
	elseif friend.isBNet then
		row.Background:SetColorTexture(0, 0.694, 0.941, 0.05)
	else
		row.Background:SetColorTexture(1, 0.824, 0, 0.05)
	end

	row.Status:SetTexture(StatusTexture(FriendStatus(friend)))
	row.Status:SetRotation(0)
	row.Status:SetVertexColor(1, 1, 1)
	row.Status:SetSize(STATUS_SIZE, STATUS_SIZE)
	row.Status:SetPoint("RIGHT", row, "LEFT", 4 + STATUS_SIZE, 0)

	-- Name above and place below the middle, so both lines stay centered at every row height
	local right = -8
	if friend.online then
		right = -(INVITE_WIDTH + GAME_ICON_SIZE + 12)
		SetGameIcon(row.GameIcon, friend)
	end
	if friend.favorite then
		right = right - 17
	end

	row.Text:SetPoint("BOTTOMLEFT", row, "LEFT", STATUS_SIZE + 10, 1)
	row.Text:SetText(NameText(friend))
	-- Only as wide as the name, the star follows it
	local space = module.db.width - LIST_INSET - (STATUS_SIZE + 10) + right
	row.Text:SetWidth(0)
	if space > 0 and row.Text:GetStringWidth() > space then
		row.Text:SetWidth(space)
	end
	row.Favorite:SetPoint("LEFT", row.Text, "RIGHT", 1, 0)

	row.Info:SetPoint("TOPLEFT", row, "LEFT", STATUS_SIZE + 10, -2)
	row.Info:SetPoint("RIGHT", row, "RIGHT", right, 0)
	row.Info:SetJustifyH("LEFT")
	row.Info:SetText(InfoText(friend))

	local color = WindDB().areaColor
	if not friend.online then
		row.Text:SetTextColor(0.5, 0.5, 0.5)
		row.Info:SetTextColor(0.4, 0.4, 0.4)
	else
		row.Text:SetTextColor(1, 1, 1)
		if color and friend.sameGame then
			row.Info:SetTextColor(color.r, color.g, color.b)
		else
			row.Info:SetTextColor(0.6, 0.6, 0.6)
		end
	end

	row.Invite:SetEnabled(friend.sameGame or false)
	row.Invite.Icon:SetDesaturated(not friend.sameGame)
	if friend.sameGame then
		row.Invite.Icon:SetVertexColor(1, 1, 1)
	else
		row.Invite.Icon:SetVertexColor(0.4, 0.4, 0.4)
	end
end

local function InitRow(row, data)
	if not row.Text then
		SetupRow(row)
	end
	row.data = data

	local font = module.db.font
	local isHeader = data.type == "header"
	local friend = data.friend
	F.SetFontFamilyWithDB(row.Text, font)
	F.SetFontFamilyWithDB(row.Info, { name = font.name, style = font.style, size = font.size - 1 })

	row.Tint:SetShown(isHeader)
	row.Bar:SetShown(isHeader)
	row.Background:SetShown(not isHeader)
	row.Fade:SetShown(not isHeader and friend.online)
	row.GameIcon:SetShown(not isHeader and friend.online)
	row.Invite:SetShown(not isHeader and friend.online)
	row.Favorite:SetShown(not isHeader and friend.favorite or false)

	-- The same row is a group now and a friend after the next refresh
	row.Status:ClearAllPoints()
	row.Text:ClearAllPoints()
	row.Text:SetWidth(0)
	row.Info:ClearAllPoints()
	row.Favorite:ClearAllPoints()

	if isHeader then
		InitHeader(row, data)
	else
		InitFriend(row, friend)
	end

	-- The list moved on below the mouse
	if GameTooltip:IsOwned(row) then
		Row_ShowTooltip(row)
	end
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local function UpdateTabs()
	local cc = E.myClassColor
	for _, tab in ipairs(window.Tabs) do
		tab.isActive = tab.filter == module.db.filter
		if tab.isActive then
			tab.Text:SetTextColor(cc.r, cc.g, cc.b)
		else
			tab.Text:SetTextColor(0.8, 0.8, 0.8)
		end
		-- The accent line all of our skinned tabs have
		if tab.UpdateTabLine then
			tab.UpdateTabLine()
		end
	end
end

local function CreateTab(parent, filter)
	local tab = CreateFrame("Button", nil, parent)
	tab.filter = filter

	tab.Text = tab:CreateFontString(nil, "OVERLAY")
	tab.Text:FontTemplate(nil, 12)
	tab.Text:SetPoint("CENTER")
	tab.Text:SetText(FILTER_LABELS[filter])
	tab:SetSize(max(70, tab.Text:GetStringWidth() + 30), TAB_HEIGHT)

	tab:SetScript("OnClick", function()
		module.db.filter = filter
		module:Refresh()
	end)
	tab:SetScript("OnEnter", function(self)
		self.Text:SetTextColor(1, 1, 1)
	end)
	tab:SetScript("OnLeave", UpdateTabs)

	S:HandleTab(tab)
	WS:ReskinTab(tab)

	return tab
end

---The bar with the own BattleTag and the status button, like the one of Blizzard's window
local function CreateAccountBar(frame)
	local status = CreateFrame("Button", nil, frame)
	status:SetSize(44, BAR_HEIGHT)
	status:SetPoint("TOPLEFT", PADDING, -(HEADER_HEIGHT + PADDING))
	S:HandleButton(status)
	status:SetScript("OnClick", OpenStatusMenu)

	status.Icon = status:CreateTexture(nil, "OVERLAY")
	status.Icon:SetSize(STATUS_SIZE, STATUS_SIZE)
	status.Icon:SetPoint("LEFT", 6, 0)

	status.Arrow = status:CreateTexture(nil, "OVERLAY")
	status.Arrow:SetSize(10, 10)
	status.Arrow:SetPoint("RIGHT", -5, 0)
	status.Arrow:SetTexture(E.Media.Textures.ArrowUp)
	status.Arrow:SetRotation(S.ArrowRotation.down)
	frame.Status = status

	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT", status, "TOPRIGHT", PADDING, 0)
	bar:SetPoint("TOPRIGHT", -PADDING, -(HEADER_HEIGHT + PADDING))
	bar:SetHeight(BAR_HEIGHT)
	bar:SetTemplate("Transparent")

	-- Battle.net blue that fades into the class color
	local cc = E.myClassColor
	local fade = bar:CreateTexture(nil, "ARTWORK")
	fade:SetInside(bar)
	fade:SetTexture(E.media.blankTex)
	fade:SetGradient("HORIZONTAL", CreateColor(0, 0.694, 0.941, 0.3), CreateColor(cc.r, cc.g, cc.b, 0.3))

	local tag = bar:CreateFontString(nil, "OVERLAY")
	tag:FontTemplate(nil, 13)
	tag:SetPoint("CENTER")
	frame.Tag = tag
end

local function UpdateAccountBar()
	local battleTag, status = module:ReadAccount()
	window.Status:SetEnabled(battleTag ~= nil)
	window.Status.Icon:SetTexture(StatusTexture(battleTag and status or "Offline"))
	window.Tag:SetText(battleTag or _G.BATTLENET_UNAVAILABLE)
	if battleTag then
		window.Tag:SetTextColor(BNET_COLOR.r, BNET_COLOR.g, BNET_COLOR.b)
	else
		window.Tag:SetTextColor(1, 0.82, 0)
	end
end

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	S:HandleButton(button)

	return button
end

local function ApplyPosition()
	local position = module:Store().position
	window:ClearAllPoints()
	if position then
		window:SetPoint("TOPLEFT", E.UIParent, "BOTTOMLEFT", position.x, position.y)
	else
		window:SetPoint("CENTER", E.UIParent, "CENTER", 0, 40)
	end
end

local function SavePosition()
	window:StopMovingOrSizing()
	module:Store().position = { x = window:GetLeft(), y = window:GetTop() }
	ApplyPosition()
end

local function CreateWindow()
	local cc = E.myClassColor

	local frame = CreateFrame("Frame", "MER_FriendsWindow", E.UIParent)
	-- Below the popups that ask for a name
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)
	frame:SetClampedToScreen(true)
	-- The tabs hang below the frame
	frame:SetClampRectInsets(0, 0, 0, -TAB_HEIGHT)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:Hide()
	tinsert(_G.UISpecialFrames, frame:GetName())

	frame:SetScript("OnShow", function()
		module:Listen(true)
		module:Refresh()
	end)
	frame:SetScript("OnHide", function()
		module:Listen(false)
	end)

	-- Header: drag handle, title, close button
	local header = CreateFrame("Frame", nil, frame)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_HEIGHT)
	header:EnableMouse(true)
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function()
		frame:StartMoving()
	end)
	header:SetScript("OnDragStop", SavePosition)

	local title = header:CreateFontString(nil, "OVERLAY")
	title:FontTemplate(nil, 13, "OUTLINE")
	title:SetPoint("CENTER")
	title:SetText(MER.Title .. " " .. L["Friends"])

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("RIGHT", header, "RIGHT", 2, 0)
	close:SetFrameLevel(header:GetFrameLevel() + 1)
	S:HandleCloseButton(close)

	local accent = frame:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 1, 0)
	accent:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -1, 0)
	accent:SetHeight(1)
	accent:SetColorTexture(cc.r, cc.g, cc.b, 0.8)

	CreateAccountBar(frame)

	-- Search and sorting
	local sortButton = CreateButton(frame, "", 110, OpenSortMenu)
	sortButton:SetPoint("TOPRIGHT", -PADDING, -(HEADER_HEIGHT + BAR_HEIGHT + 2 * PADDING))
	frame.Sort = sortButton

	local searchBox = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
	S:HandleEditBox(searchBox)
	searchBox:SetHeight(20)
	searchBox:SetPoint("LEFT", frame, "TOPLEFT", PADDING, -(HEADER_HEIGHT + BAR_HEIGHT + 2 * PADDING + 11))
	searchBox:SetPoint("RIGHT", sortButton, "LEFT", -PADDING, 0)
	searchBox:SetAutoFocus(false)
	searchBox:SetMaxLetters(40)
	searchBox:SetScript("OnTextChanged", function(self)
		SearchBoxTemplate_OnTextChanged(self)
		module:Refresh()
	end)
	searchBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	frame.SearchBox = searchBox

	-- Filter tabs, below the window like Blizzard's
	frame.Tabs = {}
	local previous
	for _, filter in ipairs(module.FILTER_ORDER) do
		local tab = CreateTab(frame, filter)
		if previous then
			tab:SetPoint("LEFT", previous, "RIGHT", -5, 0)
		else
			tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -3, 0)
		end
		tinsert(frame.Tabs, tab)
		previous = tab
	end

	-- The list
	local listHolder = CreateFrame("Frame", nil, frame)
	listHolder:SetPoint("TOPLEFT", PADDING, -LIST_TOP)
	listHolder:SetPoint("BOTTOMRIGHT", -PADDING, FOOTER_HEIGHT)
	listHolder:SetTemplate()

	local scrollBox = CreateFrame("Frame", nil, listHolder, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 2, -2)
	scrollBox:SetPoint("BOTTOMRIGHT", -(SCROLLBAR_WIDTH + 8), 2)
	frame.ScrollBox = scrollBox

	local scrollBar = CreateFrame("EventFrame", nil, listHolder, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, -2)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 2)

	local view = CreateScrollBoxListLinearView()
	view:SetElementExtentCalculator(function(_, data)
		return data.type == "header" and GROUP_HEIGHT or module.db.rowHeight
	end)
	view:SetElementInitializer("Button", InitRow)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
	S:HandleTrimScrollBar(scrollBar)

	local empty = listHolder:CreateFontString(nil, "OVERLAY")
	empty:FontTemplate(nil, 12)
	empty:SetPoint("CENTER")
	empty:SetTextColor(0.6, 0.6, 0.6)
	empty:Hide()
	frame.Empty = empty

	-- Footer: new group, how many are online and Blizzard's window
	local newGroup = CreateButton(frame, L["New Group"], 110, function()
		module:ShowNewGroupPopup()
	end)
	newGroup:SetPoint("BOTTOMLEFT", PADDING, 7)

	local blizzard = CreateButton(frame, "Blizzard", 90, function()
		module:OpenBlizzardWindow()
	end)
	blizzard:SetPoint("BOTTOMRIGHT", -PADDING, 7)

	local count = frame:CreateFontString(nil, "OVERLAY")
	count:FontTemplate(nil, 12)
	count:SetPoint("LEFT", newGroup, "RIGHT", 4, 0)
	count:SetPoint("RIGHT", blizzard, "LEFT", -4, 0)
	count:SetJustifyH("CENTER")
	count:SetWordWrap(false)
	frame.Count = count

	return frame
end

---Reads the friends again and repaints the list, nothing happens while the window is closed
function module:Refresh()
	if not (window and window:IsShown()) then
		return
	end

	local search = strlower(strtrim(window.SearchBox:GetText() or ""))
	local rows, online, total = self:BuildRows(search)
	-- Another search starts at the top again
	local constants = _G.ScrollBoxConstants
	local keepScroll = search == window.lastSearch
	window.lastSearch = search
	window.ScrollBox:SetDataProvider(
		CreateDataProvider(rows),
		keepScroll and constants.RetainScrollPosition or constants.DiscardScrollPosition
	)

	window.Empty:SetText(search ~= "" and L["Nothing found."] or L["Nobody is here."])
	window.Empty:SetShown(#rows == 0)
	window.Count:SetText(format(L["%d of %d online"], online, total))
	window.Sort:SetText(module.SORT_LABELS[self.db.sort] or module.SORT_LABELS.STATUS)
	UpdateAccountBar()
	UpdateTabs()
end

function module:UpdateLayout()
	if window then
		window:SetSize(self.db.width, self.db.height)
	end
end

function module:ResetPosition()
	self:Store().position = nil
	if window then
		ApplyPosition()
	end
end

function module:Close()
	if window then
		window:Hide()
	end
end

-------------------------------------------------------------------------------
--  Button in Blizzard's window
-------------------------------------------------------------------------------
-- The classic friends window and the new social window, the game decides which one it opens
local BLIZZARD_FRAMES = { "FriendsFrame", "SocialUIFrame" }
local blizzardButtons = {}

local function CreateBlizzardButton(frame)
	local cc = E.myClassColor
	local close = frame.CloseButton

	-- In the title bar beside the close button. Nothing is stored on Blizzard's frame.
	local button = CreateFrame("Button", nil, frame)
	button:SetSize(18, 18)
	button:SetPoint("RIGHT", close, "LEFT", -2, 0)
	button:SetFrameLevel(close:GetFrameLevel() + 1)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture(I.Media.Icons.Chat.friends)
	icon:SetVertexColor(cc.r, cc.g, cc.b)

	button:SetScript("OnClick", function()
		-- Closing Blizzard's window is protected in combat, there both stay open
		if not InCombatLockdown() then
			HideUIPanel(frame)
		end
		if not (window and window:IsShown()) then
			module:Toggle()
		end
	end)
	button:SetScript("OnEnter", function(self)
		icon:SetVertexColor(1, 1, 1)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(MER.Title .. " " .. L["Friends Window"])
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		icon:SetVertexColor(cc.r, cc.g, cc.b)
		GameTooltip:Hide()
	end)

	return button
end

---Shows or hides our button in Blizzard's window, built once it is wanted
function module:UpdateBlizzardButtons()
	local show = self.db.enable and self.db.blizzardButton
	for _, name in ipairs(BLIZZARD_FRAMES) do
		local frame = _G[name]
		if show and not blizzardButtons[name] and frame and frame.CloseButton then
			blizzardButtons[name] = CreateBlizzardButton(frame)
		end
		if blizzardButtons[name] then
			blizzardButtons[name]:SetShown(show)
		end
	end
end

function module:Toggle()
	if not (self.db and self.db.enable) then
		F.Print(L["The Friends Window is off, turn it on in the options under Modules."])
		return
	end

	if not window then
		window = CreateWindow()
		ApplyPosition()
		self:UpdateLayout()
	end
	window:SetShown(not window:IsShown())
end
