local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

--[[
	Player Aliases: an own name for a player (e.g. "Tank Bob" for every alt of Bob), set from the
	unit right-click menu and shown by the [name:MER:alias] tags on the unit frames.

	Stored account wide in E.global.mui.playerAliases.list, keyed "Name-Realm" with the realm
	written without spaces and dashes, so a menu name and a unit name of the same player meet.
	Names that are secret (identity restricted units on Midnight) are never looked up, the tags
	then show the plain name.
]]

local _G = _G
local gsub = string.gsub
local next = next
local strfind = string.find
local strmatch = string.match
local strtrim = strtrim
local type = type

local GenerateClosure = GenerateClosure
local GetNormalizedRealmName = GetNormalizedRealmName
local UnitIsPlayer = UnitIsPlayer
local UnitName = UnitName

-- Unit menus a player can show up in, see Blizzard's UnitPopup "MENU_UNIT_<which>"
local MENU_TYPES = {
	"SELF",
	"PARTY",
	"PLAYER",
	"RAID",
	"RAID_PLAYER",
	"FRIEND",
	"TARGET",
	"FOCUS",
	"GUILD",
	"COMMUNITIES_GUILD_MEMBER",
	"COMMUNITIES_WOW_MEMBER",
}

-- Every tag that reads an alias, refreshed when one changes
module.PlayerAliasTags = { "name:MER:alias", "name:MER:alias:gradient" }

local menusAdded = false

local function DB()
	return E.global.mui.playerAliases
end

local function NormalizeRealm(realm)
	if type(realm) ~= "string" or realm == "" then
		realm = GetNormalizedRealmName() or E.myrealm or ""
	end

	return (gsub(realm, "[%s%-]", ""))
end

---Key of a player in the alias list
---@param name string Character name, may carry its realm as "Name-Realm"
---@param realm string? Realm, nil or empty for your own realm
---@return string?
function module:GetPlayerAliasKey(name, realm)
	if E:IsSecretValue(name) or type(name) ~= "string" or name == "" then
		return
	end

	if E:IsSecretValue(realm) or (realm ~= nil and type(realm) ~= "string") then
		return
	end

	local short, nameRealm = strmatch(name, "^([^%-]+)%-(.+)$")
	if short then
		name, realm = short, nameRealm
	end

	return name .. "-" .. NormalizeRealm(realm)
end

---Alias of a unit, nil when it has none or the feature is off
---@param unit string
---@return string?
function module:GetUnitAlias(unit)
	local db = DB()
	if not (db and db.enable and next(db.list)) then
		return
	end

	local name, realm = UnitName(unit)
	local key = self:GetPlayerAliasKey(name, realm)
	return key and db.list[key]
end

---Sets or (empty text) removes an alias
---@param key string Key from GetPlayerAliasKey
---@param alias string?
function module:SetPlayerAlias(key, alias)
	if not key then
		return
	end

	alias = alias and strtrim(alias) or ""
	DB().list[key] = alias ~= "" and alias or nil

	self:RefreshPlayerAliasTags()
end

function module:RefreshPlayerAliasTags()
	local tags = E.oUF and E.oUF.Tags
	if not (tags and tags.RefreshMethods) then
		return
	end

	for _, tag in next, self.PlayerAliasTags do
		tags:RefreshMethods(tag)
	end
end

local function AcceptAlias(popup)
	local data = popup.data
	if data and data.key then
		module:SetPlayerAlias(data.key, popup.editBox:GetText())
	end
end

E.PopupDialogs.MER_PLAYER_ALIAS = {
	text = L["Alias for %s:"],
	button1 = _G.ACCEPT,
	button2 = _G.CANCEL,
	hasEditBox = 1,
	maxLetters = 24,
	OnShow = function(self, data)
		self.editBox:SetText(data and DB().list[data.key] or "")
		self.editBox:HighlightText()
		self.editBox:SetFocus()
	end,
	OnAccept = AcceptAlias,
	EditBoxOnEnterPressed = function(self)
		local popup = self:GetParent()
		AcceptAlias(popup)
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

function module:ShowPlayerAliasPopup(key)
	if not key then
		return
	end

	E:StaticPopup_Show("MER_PLAYER_ALIAS", F.String.MERATHILISUI(key), nil, { key = key })
end

local function MenuPlayerKey(contextData)
	if not contextData then
		return
	end

	-- Target, focus and party menus also open for NPCs
	local unit = contextData.unit
	if unit then
		local isPlayer = UnitIsPlayer(unit)
		if E:IsSecretValue(isPlayer) or not isPlayer then
			return
		end
	end

	local name = contextData.name or contextData.chatTarget
	if E:IsSecretValue(name) or type(name) ~= "string" then
		return
	end

	local server = contextData.server
	if E:IsSecretValue(server) or (server ~= nil and type(server) ~= "string") then
		return
	end

	-- A chat name can carry the realm already
	if strfind(name, "-", 1, true) then
		server = nil
	end

	return module:GetPlayerAliasKey(name, server)
end

function module:ModifyPlayerAliasMenu(_, rootDescription, contextData)
	if not DB().enable then
		return
	end

	local key = MenuPlayerKey(contextData)
	if not key then
		return
	end

	-- Own section like WindTools' "WindTools Menu", titled in the MerathilisUI colors
	rootDescription:CreateDivider()
	rootDescription:CreateTitle(MER.Title .. L["Menu"])

	local text = DB().list[key] and L["Change Alias"] or L["Set Alias"]
	rootDescription:CreateButton(text, function()
		module:ShowPlayerAliasPopup(key)
	end)
end

function module:PlayerAliases()
	if menusAdded or not DB().enable then
		return
	end

	local menu = _G.Menu
	if not (menu and menu.ModifyMenu) then
		return
	end

	for _, which in next, MENU_TYPES do
		menu.ModifyMenu("MENU_UNIT_" .. which, GenerateClosure(self.ModifyPlayerAliasMenu, self))
	end

	menusAdded = true
end

module:AddCallback("PlayerAliases")
