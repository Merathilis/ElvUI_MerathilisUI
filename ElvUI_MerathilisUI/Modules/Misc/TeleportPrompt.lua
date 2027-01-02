local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc
local WS = W:GetModule("Skins")
local S = E:GetModule("Skins")

-- Mythic+ dungeon teleports don't exist on Forever
if E.Forever then
	return
end

--[[
	Teleport Prompt: after joining a Group Finder group for a current season dungeon,
	a small window names the dungeon and offers its teleport with one click. It hides
	when the player enters the dungeon, leaves the group or enters combat, or on its
	close button. A leader gets it too once the listing names a dungeon.

	Dungeon: resolved by the activity's instance map, with the dungeon name as a
	fallback (see PortalFlyout.GetTeleportForMap / GetTeleportForName). The Group
	Finder hands out secret values while browsing; joining lifts that, but every field
	is still checked with E:IsSecretValue and the lookups run in pcall, so a secret
	value can only skip the prompt. The spell given to the secure button is always
	our own season table's ID, never a Group Finder field.

	Combat: the window parents a secure button, so it is built out of combat only and
	shown, hidden and given a new spell out of combat. Changes in combat wait for
	combat end (PLAYER_REGEN_ENABLED stays registered while one is pending).

	Cost: nothing is built until the first enable, the events are registered only
	while it is on. No Blizzard frame is hooked or written to.
]]

local _G = _G
local pcall = pcall
local type = type

local C_Spell = C_Spell
local C_SpellBook = C_SpellBook
local CreateFrame = CreateFrame
local GetInstanceInfo = GetInstanceInfo
local InCombatLockdown = InCombatLockdown
local IsInGroup = IsInGroup
local IsInInstance = IsInInstance

local C_LFGList = C_LFGList

local PortalFlyout = F.PortalFlyout

local WIDTH = 220
local HEADER_HEIGHT = 24
local PADDING = 8
local BUTTON_HEIGHT = 44
local ICON_SIZE = 34
local NAME_HEIGHT = 18
local FOOTER_HEIGHT = 16
local HEIGHT = HEADER_HEIGHT + PADDING + NAME_HEIGHT + PADDING + BUTTON_HEIGHT + PADDING + FOOTER_HEIGHT + PADDING / 2

-- /muidev debug TeleportPrompt, then /muidev log
local DEBUG_CHANNEL = "TeleportPrompt"
local function Debug(...)
	F.Developer.Debug(DEBUG_CHANNEL, ...)
end

local function DB()
	return E.db.mui.misc.teleportPrompt
end

local frame, teleportButton, events
local enabled = false
local pendingSpellID, pendingName -- dungeon of the current group, set by the resolvers
local shownSpellID -- teleport the prompt last came up for in this group
local pendingShow, pendingHide, pendingApply -- combat-blocked changes

local IsSecret = function(value)
	return E:IsSecretValue(value)
end

-------------------------------------------------------------------------------
-- Dungeon resolving
-------------------------------------------------------------------------------
local function ResolveActivity(activityID)
	if type(activityID) ~= "number" or IsSecret(activityID) then
		return
	end

	local ok, info = pcall(C_LFGList.GetActivityInfoTable, activityID)
	if not ok or type(info) ~= "table" then
		return
	end

	local fullName = info.fullName
	if type(fullName) ~= "string" or IsSecret(fullName) then
		fullName = nil
	end

	local spellID = PortalFlyout.GetTeleportForMap(info.mapID)
	if not spellID and fullName then
		spellID = PortalFlyout.GetTeleportForName(fullName)
	end
	Debug("Activity", activityID, "map", info.mapID, "name", fullName, "teleport", spellID)

	if spellID then
		pendingSpellID = spellID
		-- Only the dungeon, not the difficulty: "Skyreach (Mythic Keystone)" -> "Skyreach"
		pendingName = fullName and fullName:gsub("%s*%b()%s*$", "") or C_Spell.GetSpellName(spellID)
	end
end

-- The search result is readable once the group is joined, and can expire soon after
local function ResolveSearchResult(resultID)
	if type(resultID) ~= "number" or IsSecret(resultID) then
		return
	end

	local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
	if not ok or type(info) ~= "table" then
		return
	end

	local activityID = info.activityID
	local activityIDs = info.activityIDs
	if activityID == nil and type(activityIDs) == "table" and not IsSecret(activityIDs) then
		activityID = activityIDs[1]
	end
	ResolveActivity(activityID)
end

-- A leader's own listing never fires LFG_LIST_JOINED_GROUP; its activityIDs are never secret
local function ResolveActiveEntry()
	local ok, entry = pcall(C_LFGList.GetActiveEntryInfo)
	if not ok or type(entry) ~= "table" then
		return
	end

	local activityIDs = entry.activityIDs
	if type(activityIDs) == "table" and not IsSecret(activityIDs) then
		ResolveActivity(activityIDs[1])
	end
end

local function ClearPending()
	pendingSpellID, pendingName, pendingShow = nil, nil, nil
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function UpdateButton()
	if not (teleportButton and pendingSpellID) then
		return
	end

	local spellID = pendingSpellID
	local info = C_Spell.GetSpellInfo(spellID)
	if info then
		teleportButton.Icon:SetTexture(info.iconID)
		teleportButton.Label:SetText(info.name)
	end

	local known = C_SpellBook.IsSpellKnown(spellID)
	teleportButton.Icon:SetDesaturated(not known)
	teleportButton.Icon:SetAlpha(known and 1 or 0.4)
	teleportButton.Label:SetTextColor(known and 1 or 0.5, known and 1 or 0.5, known and 1 or 0.5)

	if known then
		PortalFlyout.SetSpellCooldown(teleportButton.Cooldown, spellID)
	else
		teleportButton.Cooldown:Clear()
	end
end

local function Build()
	frame = CreateFrame("Frame", "MER_TeleportPrompt", E.UIParent)
	frame:Size(WIDTH, HEIGHT)
	frame:Point("TOP", E.UIParent, "TOP", 0, -220)
	frame:SetFrameStrata("DIALOG")
	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)
	frame:EnableMouse(true)
	frame:Hide()

	local title = F.CreateFS(frame, 12, L["Teleport Prompt"], false, "LEFT", PADDING, 0)
	title:ClearAllPoints()
	title:SetPoint("LEFT", frame, "TOPLEFT", PADDING, -HEADER_HEIGHT / 2)

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("RIGHT", frame, "TOPRIGHT", 2, -HEADER_HEIGHT / 2)
	S:HandleCloseButton(close)
	close:SetScript("OnClick", function()
		module:HideTeleportPrompt()
	end)

	local cc = E.myClassColor
	local accent = frame:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -HEADER_HEIGHT)
	accent:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -HEADER_HEIGHT)
	accent:SetHeight(1)
	accent:SetColorTexture(cc.r, cc.g, cc.b, 0.8)

	local name = F.CreateFS(frame, 14, "", false)
	name:ClearAllPoints()
	name:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -(HEADER_HEIGHT + PADDING))
	name:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -(HEADER_HEIGHT + PADDING))
	name:SetHeight(NAME_HEIGHT)
	name:SetJustifyH("CENTER")
	name:SetTextColor(1, 0.82, 0)
	frame.DungeonName = name

	-- type and clicks are set once, only "spell" changes (out of combat)
	local button = CreateFrame("Button", "MER_TeleportPromptButton", frame, "SecureActionButtonTemplate")
	button:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -(HEADER_HEIGHT + PADDING + NAME_HEIGHT + PADDING))
	button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -(HEADER_HEIGHT + PADDING + NAME_HEIGHT + PADDING))
	button:SetHeight(BUTTON_HEIGHT)
	button:SetTemplate("Default")
	button:RegisterForClicks("AnyUp", "AnyDown")
	button:SetAttribute("type", "spell")

	-- Protected frames anchor to frames only, so the swipe gets its own holder
	local iconHolder = CreateFrame("Frame", nil, button)
	iconHolder:SetSize(ICON_SIZE, ICON_SIZE)
	iconHolder:SetPoint("LEFT", button, "LEFT", (BUTTON_HEIGHT - ICON_SIZE) / 2, 0)
	iconHolder:SetTemplate("Default")

	local icon = iconHolder:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 1, -1)
	icon:SetPoint("BOTTOMRIGHT", -1, 1)
	icon:SetTexCoord(unpack(E.TexCoords))
	button.Icon = icon

	local cooldown = CreateFrame("Cooldown", nil, iconHolder, "CooldownFrameTemplate")
	cooldown:SetAllPoints(icon)
	cooldown:SetHideCountdownNumbers(true)
	cooldown:SetDrawBling(false)
	E:RegisterCooldown(cooldown) -- ElvUI's cooldown text
	button.Cooldown = cooldown

	local label = F.CreateFS(button, 12, "", false)
	label:ClearAllPoints()
	label:SetPoint("LEFT", iconHolder, "RIGHT", 8, 0)
	label:SetPoint("RIGHT", button, "RIGHT", -6, 0)
	label:SetJustifyH("LEFT")
	button.Label = label

	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetPoint("TOPLEFT", 1, -1)
	highlight:SetPoint("BOTTOMRIGHT", -1, 1)
	highlight:SetColorTexture(1, 1, 1, 0.1)

	button:SetScript("OnEnter", function(self)
		if not pendingSpellID then
			return
		end
		_G.GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
		_G.GameTooltip:SetSpellByID(pendingSpellID)
		if not C_SpellBook.IsSpellKnown(pendingSpellID) then
			_G.GameTooltip:AddLine(" ")
			_G.GameTooltip:AddLine(L["You have not learned this teleport yet."], 1, 0.3, 0.3, true)
		end
		_G.GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		_G.GameTooltip:Hide()
	end)
	teleportButton = button

	-- Turns the whole feature off; it can be turned back on in the options
	local disable = CreateFrame("Button", nil, frame)
	disable:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PADDING, PADDING / 2)
	disable:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADDING, PADDING / 2)
	disable:SetHeight(FOOTER_HEIGHT)
	local disableLabel = F.CreateFS(disable, 10, L["Don't show again"], false)
	disableLabel:ClearAllPoints()
	disableLabel:SetAllPoints()
	disableLabel:SetJustifyH("CENTER")
	disableLabel:SetTextColor(0.6, 0.6, 0.6)
	disable:SetScript("OnEnter", function(self)
		disableLabel:SetTextColor(1, 0.3, 0.3)
		_G.GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
		_G.GameTooltip:AddLine(
			L["Turns the Teleport Prompt off. You can turn it back on in the MerathilisUI options."],
			1,
			1,
			1,
			true
		)
		_G.GameTooltip:Show()
	end)
	disable:SetScript("OnLeave", function()
		disableLabel:SetTextColor(0.6, 0.6, 0.6)
		_G.GameTooltip:Hide()
	end)
	disable:SetScript("OnClick", function()
		DB().enable = false
		module:TeleportPrompt()
	end)

	E:CreateMover(
		frame,
		"MER_TeleportPromptMover",
		MER.Title .. L["Teleport Prompt"],
		nil,
		nil,
		nil,
		"ALL,PARTY,MERATHILISUI",
		nil,
		"mui,misc,teleportPrompt"
	)
end

local function WatchCombatEnd()
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local function ShowPrompt()
	if not (enabled and pendingSpellID and frame) then
		return
	end

	frame.DungeonName:SetText(pendingName or "")

	if InCombatLockdown() then
		-- No secure writes in combat, and teleports can't be cast there anyway
		pendingShow, pendingHide = true, nil
		WatchCombatEnd()
		return
	end

	teleportButton:SetAttribute("spell", pendingSpellID)
	pendingHide = nil
	UpdateButton()
	frame:Show()
	Debug("Show", pendingName, pendingSpellID)
end

function module:HideTeleportPrompt()
	pendingShow = nil
	if not (frame and frame:IsShown()) then
		pendingHide = nil
		return
	end

	-- Hiding a frame with a secure child is blocked in combat
	if InCombatLockdown() then
		pendingHide = true
		WatchCombatEnd()
		return
	end

	pendingHide = nil
	frame:Hide()
end

-- Notes the group's current listing as already shown without showing it, so a
-- /reload or a re-enable doesn't bring the prompt back on the next listing edit
local function SeedFromListing()
	ClearPending()
	ResolveActiveEntry()
	shownSpellID = pendingSpellID
	ClearPending()
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local EVENTS = {
	"LFG_LIST_JOINED_GROUP",
	"LFG_LIST_ACTIVE_ENTRY_UPDATE",
	"GROUP_ROSTER_UPDATE",
	"PLAYER_ENTERING_WORLD",
	"ZONE_CHANGED_NEW_AREA",
	"PLAYER_REGEN_DISABLED",
}

local function SetEvents(on)
	for i = 1, #EVENTS do
		if on then
			events:RegisterEvent(EVENTS[i])
		else
			events:UnregisterEvent(EVENTS[i])
		end
	end
end

local handlers = {}

function handlers.LFG_LIST_JOINED_GROUP(resultID)
	ClearPending()
	ResolveSearchResult(resultID)
	if pendingSpellID then
		shownSpellID = pendingSpellID
		ShowPrompt()
	end
end

-- Fires for the whole group on every create, edit and delist of the listing. The
-- prompt only comes up when the listing names a dungeon new for this group, a
-- delist hides nothing (the dungeon, group and combat rules still do).
function handlers.LFG_LIST_ACTIVE_ENTRY_UPDATE()
	local spellID, name, show = pendingSpellID, pendingName, pendingShow
	ClearPending()
	ResolveActiveEntry()
	if pendingSpellID and pendingSpellID ~= shownSpellID then
		shownSpellID = pendingSpellID
		ShowPrompt()
	else
		pendingSpellID, pendingName, pendingShow = spellID, name, show
	end
end

function handlers.GROUP_ROSTER_UPDATE()
	if not IsInGroup() then
		ClearPending()
		module:HideTeleportPrompt()
		shownSpellID = nil
	end
end

function handlers.PLAYER_ENTERING_WORLD()
	local inInstance, instanceType = IsInInstance()
	if inInstance and instanceType == "party" then
		ClearPending()
		module:HideTeleportPrompt()
		-- The dungeon we stand in counts as shown: listing it again from inside
		-- (looking for a replacement) must not offer its teleport
		local mapID = select(8, GetInstanceInfo())
		shownSpellID = PortalFlyout.GetTeleportForMap(mapID)
	end
end
handlers.ZONE_CHANGED_NEW_AREA = handlers.PLAYER_ENTERING_WORLD

-- InCombatLockdown() already reports true here, but protected calls stay legal until
-- this handler returns: hide now, HideTeleportPrompt would wait for the end of combat
function handlers.PLAYER_REGEN_DISABLED()
	pendingShow, pendingHide = nil, nil
	if frame and frame:IsShown() then
		frame:Hide()
	end
end

function handlers.PLAYER_REGEN_ENABLED()
	if pendingApply then
		pendingApply = nil
		module:TeleportPrompt()
	end

	if pendingShow and pendingSpellID and enabled then
		pendingShow = nil
		ShowPrompt()
	end

	if pendingHide then
		pendingHide = nil
		if frame and frame:IsShown() then
			frame:Hide()
		end
	end

	if not (pendingApply or pendingShow or pendingHide) then
		events:UnregisterEvent("PLAYER_REGEN_ENABLED")
	end
end

-------------------------------------------------------------------------------
-- Login and the options share this path
-------------------------------------------------------------------------------
function module:TeleportPrompt()
	local on = DB().enable == true

	if not events then
		events = CreateFrame("Frame")
		events:SetScript("OnEvent", function(_, event, ...)
			handlers[event](...)
		end)
	end

	if on and not frame then
		if InCombatLockdown() then
			-- The secure button can only be created out of combat
			pendingApply = true
			WatchCombatEnd()
			return
		end
		Build()
	end

	if on == enabled then
		return
	end

	enabled = on
	SetEvents(on)

	if on then
		SeedFromListing()
	else
		ClearPending()
		self:HideTeleportPrompt()
	end
end

module:AddCallback("TeleportPrompt")
