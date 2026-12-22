local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_FriendsWindow") ---@class FriendsWindow

-------------------------------------------------------------------------------
--  Friends Window: Battle.net and character friends in one list of our own,
--  with custom groups, nicknames, a search and sorting. Blizzard's friends
--  window is not touched, it stays one click away.
--
--  This file holds the data, Window.lua the frame.
--
--  Store: MER_FriendsDB, its own saved variable, so a shared profile or global
--  export never carries BattleTags.
--    groups[i]    = { id, name, color = { r, g, b }? }, in display order
--    friends[key] = { nickname = string?, groups = { [groupID] = true }? }
--    collapsed    = { [groupID] = true }
--    position     = { x, y }?
--  A friend's key is the BattleTag, or "Name-Realm" for a character friend.
-------------------------------------------------------------------------------

local _G = _G
local format, ipairs, next, pairs, sort, strfind, strlower, strmatch, strtrim, type =
	format, ipairs, next, pairs, sort, strfind, strlower, strmatch, strtrim, type
local tinsert, tremove = tinsert, tremove

local BNConnected = BNConnected
local BNGetInfo = BNGetInfo
local BNGetNumFriends = BNGetNumFriends
local C_BattleNet = _G.C_BattleNet
local C_BattleNet_GetFriendAccountInfo = C_BattleNet.GetFriendAccountInfo
local C_BattleNet_GetFriendGameAccountInfo = C_BattleNet.GetFriendGameAccountInfo
local C_BattleNet_GetFriendNumGameAccounts = C_BattleNet.GetFriendNumGameAccounts
local C_FriendList = C_FriendList
local GetClassInfo = GetClassInfo
local InCombatLockdown = InCombatLockdown

local CLIENT_WOW = _G.BNET_CLIENT_WOW or "WoW"
local CLIENT_APP = { App = true, BSAp = true } -- desktop and mobile app
local ERR_NOT_IN_COMBAT = ERR_NOT_IN_COMBAT
local WOW_PROJECT_ID = WOW_PROJECT_ID

local STORE_VERSION = 1
local REFRESH_DELAY = 0.2

-- Built-in groups around the custom ones, custom IDs are numbers
module.FAVORITES = "favorites"
module.UNGROUPED = "ungrouped"

local EVENTS = {
	"BN_CONNECTED",
	"BN_DISCONNECTED",
	"BN_FRIEND_ACCOUNT_OFFLINE",
	"BN_FRIEND_ACCOUNT_ONLINE",
	"BN_FRIEND_INFO_CHANGED",
	"BN_FRIEND_LIST_SIZE_CHANGED",
	"BN_INFO_CHANGED",
	"FRIENDLIST_UPDATE",
}

-------------------------------------------------------------------------------
--  Store
-------------------------------------------------------------------------------
function module:Store()
	local store = _G.MER_FriendsDB
	if type(store) ~= "table" or store.version ~= STORE_VERSION then
		store = { version = STORE_VERSION, nextID = 1, groups = {}, friends = {}, collapsed = {} }
		_G.MER_FriendsDB = store
	end
	return store
end

-- Entry of a friend, dropped again once nothing is left in it
local function GetEntry(key, create)
	local friends = module:Store().friends
	if not friends[key] and create then
		friends[key] = {}
	end
	return friends[key]
end

local function CleanEntry(key)
	local friends = module:Store().friends
	local entry = friends[key]
	if not entry then
		return
	end

	if entry.groups and not next(entry.groups) then
		entry.groups = nil
	end
	if not next(entry) then
		friends[key] = nil
	end
end

---Sets or (empty text) removes a nickname
---@param key string
---@param nickname string?
function module:SetNickname(key, nickname)
	nickname = strtrim(nickname or "")
	GetEntry(key, true).nickname = nickname ~= "" and nickname or nil
	CleanEntry(key)
	self:Refresh()
end

---@param key string
---@return string?
function module:GetNickname(key)
	local entry = GetEntry(key)
	return entry and entry.nickname
end

---@return table? group, number? index
function module:FindGroup(id)
	for index, group in ipairs(self:Store().groups) do
		if group.id == id then
			return group, index
		end
	end
end

---@param name string
---@param key string? friend that goes into the new group right away
---@return number? id nil when the name is empty
function module:CreateGroup(name, key)
	name = strtrim(name or "")
	if name == "" then
		return
	end

	local store = self:Store()
	local id = store.nextID
	store.nextID = id + 1
	tinsert(store.groups, { id = id, name = name })

	if key then
		self:SetInGroup(key, id, true)
	else
		self:Refresh()
	end
	return id
end

function module:RenameGroup(id, name)
	local group = self:FindGroup(id)
	name = strtrim(name or "")
	if group and name ~= "" then
		group.name = name
		self:Refresh()
	end
end

-- The friends of the group stay, they only lose the group
function module:DeleteGroup(id)
	local _, index = self:FindGroup(id)
	if not index then
		return
	end

	local store = self:Store()
	tremove(store.groups, index)
	store.collapsed[id] = nil

	-- CleanEntry may clear the current key, that is safe inside next
	for key, entry in pairs(store.friends) do
		if entry.groups then
			entry.groups[id] = nil
			CleanEntry(key)
		end
	end

	self:Refresh()
end

---@param offset number -1 moves the group up, 1 down
function module:MoveGroup(id, offset)
	local group, index = self:FindGroup(id)
	local groups = self:Store().groups
	local target = index and index + offset
	if not target or target < 1 or target > #groups then
		return
	end

	tremove(groups, index)
	tinsert(groups, target, group)
	self:Refresh()
end

function module:SetGroupColor(id, r, g, b)
	local group = self:FindGroup(id)
	if group then
		group.color = r and { r = r, g = g, b = b } or nil
		self:Refresh()
	end
end

function module:IsInGroup(key, id)
	local entry = GetEntry(key)
	return (entry and entry.groups and entry.groups[id]) or false
end

function module:SetInGroup(key, id, value)
	local entry = GetEntry(key, true)
	entry.groups = entry.groups or {}
	entry.groups[id] = value and true or nil
	CleanEntry(key)
	self:Refresh()
end

function module:ToggleCollapsed(id)
	local collapsed = self:Store().collapsed
	collapsed[id] = not collapsed[id] or nil
	self:Refresh()
end

-------------------------------------------------------------------------------
--  Friends
-------------------------------------------------------------------------------
-- A value that can be compared and joined: nil for secret, missing or empty ones
local function Clean(value)
	if E:IsSecretValue(value) or value == nil or value == "" then
		return
	end
	return value
end

local function CleanNumber(value)
	value = Clean(value)
	return type(value) == "number" and value > 0 and value or nil
end

local function ClassFile(info)
	local file = Clean(info.classFilename)
	if file then
		return file
	end

	local classID = CleanNumber(info.classID)
	if classID then
		local _, classFile = GetClassInfo(classID)
		return classFile
	end

	local className = Clean(info.className)
	return className and E:UnlocalizedClassName(className)
end

local function ReadBattleNetFriend(index)
	local account = C_BattleNet_GetFriendAccountInfo(index)
	local battleTag = account and Clean(account.battleTag)
	if not battleTag then
		return
	end

	local shortTag = strmatch(battleTag, "^([^#]+)") or battleTag
	local friend = {
		key = battleTag,
		isBNet = true,
		index = index,
		battleTag = battleTag,
		accountName = Clean(account.accountName),
		plainName = shortTag,
		note = Clean(account.note),
		message = Clean(account.customMessage),
		favorite = Clean(account.isFavorite) or false,
		lastOnline = CleanNumber(account.lastOnlineTime),
	}

	local game = account.gameAccountInfo
	if game and Clean(game.isOnline) then
		local client = Clean(game.clientProgram)
		friend.online = true
		friend.client = client
		friend.project = Clean(game.wowProjectID)
		friend.season = Clean(game.timerunningSeasonID)
		friend.afk = Clean(account.isAFK) or Clean(game.isGameAFK) or false
		friend.dnd = Clean(account.isDND) or Clean(game.isGameBusy) or false
		friend.inWoW = client == CLIENT_WOW
		friend.inApp = not client or CLIENT_APP[client] or false
		friend.sameGame = friend.inWoW and friend.project == WOW_PROJECT_ID
		friend.presence = Clean(game.richPresence)

		if friend.inWoW then
			friend.character = Clean(game.characterName)
			friend.realm = Clean(game.realmDisplayName) or Clean(game.realmName)
			friend.level = CleanNumber(game.characterLevel)
			friend.class = ClassFile(game)
			friend.className = Clean(game.className)
			friend.zone = Clean(game.areaName)
			friend.faction = Clean(game.factionName)
		end
	end

	return friend
end

-- The own alias of a character (Misc > Player Aliases) stands in for a missing nickname
local function GetAlias(key)
	local aliases = E.global.mui.playerAliases
	return aliases and aliases.enable and aliases.list[key] or nil
end

local function ReadCharacterFriend(index)
	local info = C_FriendList.GetFriendInfoByIndex(index)
	local fullName = info and Clean(info.name)
	local key = fullName and MER:GetModule("MER_Misc"):GetPlayerAliasKey(fullName)
	if not key then
		return
	end

	local name, realm = strmatch(fullName, "^([^%-]+)%-(.+)$")
	local online = Clean(info.connected) or false
	return {
		key = key,
		index = index,
		fullName = fullName,
		plainName = name or fullName,
		alias = GetAlias(key),
		character = name or fullName,
		realm = realm,
		note = Clean(info.notes),
		guid = Clean(info.guid),
		online = online,
		afk = online and Clean(info.afk) or false,
		dnd = online and Clean(info.dnd) or false,
		inWoW = online,
		sameGame = online,
		client = CLIENT_WOW,
		project = WOW_PROJECT_ID,
		faction = E.myfaction,
		level = online and CleanNumber(info.level) or nil,
		class = ClassFile(info),
		className = Clean(info.className),
		zone = online and Clean(info.area) or nil,
	}
end

local function Finish(friend)
	friend.nickname = module:GetNickname(friend.key) or friend.alias
	-- An account name can be a protected string that only draws, so it never sorts
	friend.sortName = strlower(friend.nickname or friend.plainName)

	local text = {}
	for _, value in ipairs({ "nickname", "plainName", "battleTag", "character", "realm", "note", "zone", "className" }) do
		if friend[value] then
			tinsert(text, strlower(friend[value]))
		end
	end
	local accountName = friend.accountName
	if accountName and not strfind(accountName, "|K", 1, true) then
		tinsert(text, strlower(accountName))
	end
	friend.searchText = table.concat(text, "\n")

	return friend
end

---All friends, unsorted
---@return table friends, number online
function module:ReadFriends()
	local friends, online = {}, 0

	local function Add(friend)
		if friend then
			tinsert(friends, Finish(friend))
			online = online + (friend.online and 1 or 0)
		end
	end

	for index = 1, CleanNumber((BNGetNumFriends())) or 0 do
		Add(ReadBattleNetFriend(index))
	end
	for index = 1, CleanNumber(C_FriendList.GetNumFriends()) or 0 do
		Add(ReadCharacterFriend(index))
	end

	return friends, online
end

---The own Battle.net account
---@return string? battleTag nil while Battle.net is not reachable
---@return string status Online, AFK or DND
function module:ReadAccount()
	local _, battleTag, _, _, afk, dnd = BNGetInfo()
	local status = Clean(dnd) and "DND" or Clean(afk) and "AFK" or "Online"
	return BNConnected() and Clean(battleTag) or nil, status
end

---@param status string Online, AFK or DND
function module:SetAccountStatus(status)
	if status == "Online" then
		C_BattleNet.SetAFK(false)
		C_BattleNet.SetDND(false)
	elseif status == "AFK" then
		C_BattleNet.SetAFK(true)
	else
		C_BattleNet.SetDND(true)
	end
end

-------------------------------------------------------------------------------
--  Sorting and groups
-------------------------------------------------------------------------------
-- This game first, then other WoW versions, other games and the app, away last in each
local function StatusRank(friend)
	local rank = friend.sameGame and 1 or friend.inWoW and 3 or not friend.inApp and 5 or 7
	return rank + ((friend.afk or friend.dnd) and 1 or 0)
end

-- What each order compares, nil goes last. Same values fall back to the name.
local SORT_VALUES = {
	NAME = function() end,
	STATUS = StatusRank,
	LEVEL = function(friend)
		return friend.level and -friend.level
	end,
	ZONE = function(friend)
		return friend.zone and strlower(friend.zone)
	end,
	CLASS = function(friend)
		return friend.class
	end,
}
module.SORT_ORDER = { "STATUS", "NAME", "LEVEL", "ZONE", "CLASS" }

function module:SortFriends(friends)
	local value = SORT_VALUES[self.db.sort] or SORT_VALUES.STATUS

	sort(friends, function(a, b)
		if a.online ~= b.online and (a.online or b.online) then
			return a.online or false
		end

		if a.online then
			local valueA, valueB = value(a), value(b)
			if valueA ~= valueB then
				if valueA == nil or valueB == nil then
					return valueB == nil
				end
				return valueA < valueB
			end
		end

		if a.sortName ~= b.sortName then
			return a.sortName < b.sortName
		end
		return a.key < b.key
	end)
end

local FILTERS = {
	ONLINE = function(friend)
		return friend.online
	end,
	WOW = function(friend)
		return friend.inWoW
	end,
	ALL = function()
		return true
	end,
}
module.FILTER_ORDER = { "ONLINE", "WOW", "ALL" }

---The rows of the list: a header per group and the friends below it
---@param search string? lower case
---@return table rows, number online, number total
function module:BuildRows(search)
	local friends, online = self:ReadFriends()
	self:SortFriends(friends)

	local store = self:Store()
	local searching = search and search ~= ""
	-- A search looks through everyone, whatever the filter
	local filter = searching and FILTERS.ALL or FILTERS[self.db.filter] or FILTERS.ONLINE

	local sections, byID = {}, {}
	local function AddSection(id, name, group)
		local section = { type = "header", id = id, name = name, group = group, online = 0, total = 0, friends = {} }
		tinsert(sections, section)
		byID[id] = section
	end

	AddSection(self.FAVORITES, L["Favorites"])
	for _, group in ipairs(store.groups) do
		AddSection(group.id, group.name, group)
	end
	AddSection(self.UNGROUPED, #store.groups > 0 and L["No Group"] or L["Friends"])

	local function Put(id, friend, shown)
		local section = byID[id]
		section.total = section.total + 1
		section.online = section.online + (friend.online and 1 or 0)
		if shown then
			tinsert(section.friends, friend)
		end
	end

	for _, friend in ipairs(friends) do
		local shown = filter(friend) and (not searching or strfind(friend.searchText, search, 1, true) ~= nil)
		local placed = false

		if friend.favorite then
			Put(self.FAVORITES, friend, shown)
			placed = true
		end

		local entry = store.friends[friend.key]
		for id in next, entry and entry.groups or {} do
			if byID[id] then
				Put(id, friend, shown)
				placed = true
			end
		end

		if not placed then
			Put(self.UNGROUPED, friend, shown)
		end
	end

	local rows = {}
	for _, section in ipairs(sections) do
		-- A custom group without anyone to show stays visible, so it can be found and edited
		local keepEmpty = section.group and not searching and not self.db.hideEmptyGroups
		if #section.friends > 0 or keepEmpty then
			section.collapsed = not searching and store.collapsed[section.id] or false
			tinsert(rows, section)
			if not section.collapsed then
				for _, friend in ipairs(section.friends) do
					tinsert(rows, { type = "friend", friend = friend })
				end
			end
		end
	end

	return rows, online, #friends
end

-------------------------------------------------------------------------------
--  Actions
-------------------------------------------------------------------------------
function module:Whisper(friend)
	if friend.isBNet then
		if friend.accountName then
			E:GetModule("DataTexts"):SendWhisper(friend.accountName, true)
		end
	elseif friend.online then
		E:GetModule("DataTexts"):SendWhisper(friend.fullName)
	end
end

---Characters of a friend that can come into the group: { id, guid, name }.
---A Battle.net friend can be on several game accounts at once.
function module:GetInviteTargets(friend)
	local targets = {}
	if not friend.online then
		return targets
	end

	if not friend.isBNet then
		tinsert(targets, { id = friend.fullName, guid = friend.guid, name = friend.character, class = friend.class })
		return targets
	end

	-- The index can have moved since the list was read
	local account = C_BattleNet_GetFriendAccountInfo(friend.index)
	if not account or Clean(account.battleTag) ~= friend.battleTag then
		return targets
	end

	for i = 1, CleanNumber(C_BattleNet_GetFriendNumGameAccounts(friend.index)) or 0 do
		local game = C_BattleNet_GetFriendGameAccountInfo(friend.index, i)
		if
			game
			and Clean(game.clientProgram) == CLIENT_WOW
			and Clean(game.wowProjectID) == WOW_PROJECT_ID
			and CleanNumber(game.gameAccountID)
			and Clean(game.characterName)
			-- 0: another region or not in the world yet
			and CleanNumber(game.realmID)
		then
			tinsert(targets, {
				id = game.gameAccountID,
				guid = Clean(game.playerGuid),
				name = game.characterName,
				class = ClassFile(game),
			})
		end
	end

	return targets
end

function module:Invite(target)
	E:GetModule("DataTexts"):InviteFriend(target.id, target.guid)
end

function module:OpenBlizzardWindow()
	if InCombatLockdown() then
		_G.UIErrorsFrame:AddMessage(E.InfoColor .. ERR_NOT_IN_COMBAT)
		return
	end
	_G.ToggleFriendsFrame()
end

-------------------------------------------------------------------------------
--  Popups
-------------------------------------------------------------------------------
local function AcceptPopup(popup)
	local data = popup.data
	if data and data.accept then
		data.accept(popup.editBox:GetText())
	end
end

-- One popup for every name: data = { text, accept = function(text) }
E.PopupDialogs.MER_FRIENDS_NAME = {
	text = "%s",
	button1 = _G.ACCEPT,
	button2 = _G.CANCEL,
	hasEditBox = 1,
	maxLetters = 24,
	OnShow = function(self, data)
		self.editBox:SetText(data and data.text or "")
		self.editBox:HighlightText()
		self.editBox:SetFocus()
	end,
	OnAccept = AcceptPopup,
	EditBoxOnEnterPressed = function(self)
		local popup = self:GetParent()
		AcceptPopup(popup)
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

E.PopupDialogs.MER_FRIENDS_DELETE_GROUP = {
	text = L["Delete the group %s? Your friends stay, they only lose the group."],
	button1 = _G.ACCEPT,
	button2 = _G.CANCEL,
	OnAccept = function(_, id)
		module:DeleteGroup(id)
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

function module:ShowNicknamePopup(friend)
	E:StaticPopup_Show(
		"MER_FRIENDS_NAME",
		format(L["Nickname for %s:"], F.String.MERATHILISUI(friend.battleTag or friend.fullName)),
		nil,
		{
			text = self:GetNickname(friend.key),
			accept = function(text)
				self:SetNickname(friend.key, text)
			end,
		}
	)
end

---@param key string? friend that goes into the new group
function module:ShowNewGroupPopup(key)
	E:StaticPopup_Show("MER_FRIENDS_NAME", L["Name of the new group:"], nil, {
		accept = function(text)
			self:CreateGroup(text, key)
		end,
	})
end

function module:ShowRenameGroupPopup(group)
	E:StaticPopup_Show(
		"MER_FRIENDS_NAME",
		format(L["New name for the group %s:"], F.String.MERATHILISUI(group.name)),
		nil,
		{
			text = group.name,
			accept = function(text)
				self:RenameGroup(group.id, text)
			end,
		}
	)
end

function module:ShowDeleteGroupPopup(group)
	E:StaticPopup_Show("MER_FRIENDS_DELETE_GROUP", F.String.MERATHILISUI(group.name), nil, group.id)
end

-------------------------------------------------------------------------------
--  Events and settings
-------------------------------------------------------------------------------
-- Only a visible window listens, Battle.net sends updates all the time
function module:Listen(listen)
	if not listen then
		self:UnregisterAllEvents()
		return
	end

	for _, event in ipairs(EVENTS) do
		self:RegisterEvent(event, "QueueRefresh")
	end
	-- Asks the server for the character friends, answered by FRIENDLIST_UPDATE
	C_FriendList.ShowFriends()
end

-- One friend coming online fires several events, they are read together
function module:QueueRefresh()
	if self.refreshQueued then
		return
	end
	self.refreshQueued = true
	E:Delay(REFRESH_DELAY, function()
		self.refreshQueued = nil
		self:Refresh()
	end)
end

---True when the chat sidebar's friends button opens this window
function module:HandlesSidebar()
	local db = E.db.mui.friendsWindow
	return db and db.enable and db.sidebar or false
end

function module:SettingsUpdate()
	self.db = E.db.mui.friendsWindow
	self:UpdateBlizzardButtons()
	if not self.db.enable then
		self:Close()
		return
	end
	self:UpdateLayout()
	self:Refresh()
end

function module:Initialize()
	self.db = E.db.mui.friendsWindow
	self:UpdateBlizzardButtons()
end

function module:ProfileUpdate()
	self:SettingsUpdate()
end

_G.BINDING_NAME_MER_FRIENDSWINDOW = L["Friends Window"]

function _G.MER_FriendsWindow_Toggle()
	module:Toggle()
end

MER:AddCommand("FRIENDSWINDOW", { "/muifriends" }, function()
	module:Toggle()
end)

MER:RegisterModule(module:GetName())
