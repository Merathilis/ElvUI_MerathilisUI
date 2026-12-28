local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc
local WS = W:GetModule("Skins")

-- The Group Finder with its applications only exists on Retail
if E.Forever then
	return
end

--[[
	Group Join Info: after joining a Group Finder group, a small window and/or a chat message
	names the location, the difficulty and the title of the group, so you still know which of
	your applications went through.

	For a Mythic+ group it also lists the members whose keystone fits the dungeon of the group.
	The keystones come from WindTools (LibOpenRaid and LibKeystone), which already asks the group
	for them on every roster change. The answers take a moment, so they are looked up for a while
	after joining. Members without an addon that shares the keystone cannot be listed.

	The window hides after a set time, on a click, when you leave the group and when you enter
	an instance. It has no secure parts, so it may show and hide in combat.

	Queues (dungeon and raid finder, scenarios, battlegrounds, arenas): the chat message comes when
	the queue pops. The window waits until you are inside: Blizzard's invite sits in the same place
	on the screen, and only inside does the game tell which dungeon a random queue picked.

	The Group Finder can hand out secret values. The location is left out then, and a secret
	group title is only given to the font string, never compared or put in the chat.
]]

local _G = _G
local format = format
local ipairs = ipairs
local next = next
local pcall = pcall
local strfind = strfind
local strmatch = strmatch
local tconcat = table.concat
local tinsert = tinsert
local type = type
local wipe = wipe

local CreateFrame = CreateFrame
local GetBattlefieldStatus = GetBattlefieldStatus
local GetDifficultyInfo = GetDifficultyInfo
local GetInstanceInfo = GetInstanceInfo
local GetLFGDungeonInfo = GetLFGDungeonInfo
local GetLFGProposal = GetLFGProposal
local GetRealZoneText = GetRealZoneText
local GetTime = GetTime
local IsInInstance = IsInInstance
local UnitClassBase = UnitClassBase
local UnitName = UnitName

local C_ChallengeMode_GetKeystoneLevelRarityColor = C_ChallengeMode.GetKeystoneLevelRarityColor
local C_ChallengeMode_GetMapUIInfo = C_ChallengeMode.GetMapUIInfo
local C_LFGList = C_LFGList
local C_Timer_NewTicker = C_Timer.NewTicker
local C_Timer_NewTimer = C_Timer.NewTimer

local KI = W:GetModule("KeystoneInfo", true)

local WIDTH = 280
local PADDING = 8
local LINE_HEIGHT = 18
local ACCENT_GAP = 10 -- room for the colored line below the location
local HEIGHT = PADDING * 2 + LINE_HEIGHT * 3 + ACCENT_GAP
local HEIGHT_KEYSTONES = HEIGHT + LINE_HEIGHT
local KEYSTONE_INTERVAL = 2 -- seconds between two looks at the group's keystones
local KEYSTONE_CHECKS = 15
local PARTY_UNITS = { "player", "party1", "party2", "party3", "party4" }
local DIFFICULTY_KEYSTONE = 8 -- sample text of the test
local ENTER_TIMEOUT = 120 -- seconds after which an accepted queue no longer counts for the next instance

local frame, events, hideTimer, keystoneTicker
local keystoneTexts, keystoneSeen = {}, {} -- matches found for the current group

local awaitingProposal = false -- an invite is up whose data was not read yet
local proposalText -- the dungeon or raid finder invite that is up
local battlefieldTexts = {} -- the PvP invites that are up, by queue index
local enteredText, enteredPvP, enteredAt -- the queue you are being ported for

local function DB()
	return E.db.mui.misc.groupJoinInfo
end

-------------------------------------------------------------------------------
-- Group data
-------------------------------------------------------------------------------
-- Blizzard's name holds both: "Skyreach (Mythic Keystone)" -> "Skyreach", "Mythic Keystone"
local function SplitActivity(activity)
	local fullName = activity.fullName
	if type(fullName) ~= "string" or not E:NotSecretValue(fullName) or fullName == "" then
		return
	end

	local location, difficulty = strmatch(fullName, "^(.-)%s*%(([^()]+)%)%s*$")
	if location and location ~= "" then
		return location, difficulty
	end

	-- No brackets (or other ones, as in Chinese): take the name of the difficulty itself
	local difficultyID = activity.difficultyID
	if type(difficultyID) == "number" and E:NotSecretValue(difficultyID) and difficultyID > 0 then
		difficulty = GetDifficultyInfo(difficultyID)
		if difficulty and strfind(fullName, difficulty, 1, true) then
			difficulty = nil
		end
	end

	return fullName, difficulty
end

-- Returns location, difficulty and, for a Mythic+ group, the instance maps it is listed for
local function GetActivity(resultID)
	local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
	if not ok or not E:NotSecretValue(info) or type(info) ~= "table" then
		return
	end

	local activityIDs = info.activityIDs
	if not E:NotSecretValue(activityIDs) or type(activityIDs) ~= "table" then
		return
	end

	local location, difficulty, maps
	for index, activityID in ipairs(activityIDs) do
		local activity
		if E:NotSecretValue(activityID) then
			ok, activity = pcall(C_LFGList.GetActivityInfoTable, activityID)
		end

		if ok and E:NotSecretValue(activity) and type(activity) == "table" then
			if index == 1 then
				location, difficulty = SplitActivity(activity)
			end

			local mythicPlus, mapID = activity.isMythicPlusActivity, activity.mapID
			if E:NotSecretValue(mythicPlus) and mythicPlus and E:NotSecretValue(mapID) and mapID then
				maps = maps or {}
				maps[mapID] = true
			end
		end
	end

	return location, difficulty, maps
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function HideWindow()
	if hideTimer then
		hideTimer:Cancel()
		hideTimer = nil
	end

	if frame then
		frame:Hide()
	end
end

local function CreateLine(index, size)
	local line = F.CreateFS(frame, size, "", false)
	local offset = -(PADDING + (index - 1) * LINE_HEIGHT + (index > 1 and ACCENT_GAP or 0))
	line:ClearAllPoints()
	line:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, offset)
	line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, offset)
	line:SetHeight(LINE_HEIGHT)
	line:SetJustifyH("CENTER")
	return line
end

local function Build()
	-- Sits right above the Teleport Prompt, both can show for the same group
	frame = CreateFrame("Button", "MER_GroupJoinInfo", E.UIParent)
	frame:Size(WIDTH, HEIGHT)
	frame:Point("TOP", E.UIParent, "TOP", 0, -115)
	frame:SetFrameStrata("DIALOG")
	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)
	frame:RegisterForClicks("AnyUp")
	frame:SetScript("OnClick", HideWindow)
	frame:Hide()

	frame.Location = CreateLine(1, 14)
	frame.Location:SetTextColor(1, 0.82, 0)

	-- Same class colored line as below the header of Copy Chat
	local cc = E.myClassColor
	local accentOffset = -(PADDING + LINE_HEIGHT + ACCENT_GAP / 2)
	local accent = frame:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, accentOffset)
	accent:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, accentOffset)
	accent:SetHeight(1)
	accent:SetColorTexture(cc.r, cc.g, cc.b, 0.8)

	frame.Difficulty = CreateLine(2, 12)
	frame.Difficulty:SetTextColor(0.6, 0.8, 1)
	frame.GroupName = CreateLine(3, 12)
	frame.Keystones = CreateLine(4, 12)

	E:CreateMover(
		frame,
		"MER_GroupJoinInfoMover",
		MER.Title .. L["Group Join Info"],
		nil,
		nil,
		nil,
		"ALL,PARTY,RAID,MERATHILISUI",
		nil,
		"mui,misc,groupJoinInfo"
	)
end

local function UpdateKeystoneLine()
	local text = tconcat(keystoneTexts, ", ")
	frame.Keystones:SetText(text ~= "" and format(L["Keystone: %s"], text) or "")
	frame:SetHeight(text ~= "" and HEIGHT_KEYSTONES or HEIGHT)
end

local function ShowWindow(location, difficulty, groupName)
	HideWindow()
	UpdateKeystoneLine()

	frame.Location:SetText(location or L["Group Finder"])
	frame.Difficulty:SetText(difficulty or "")
	frame.GroupName:SetText(groupName)
	frame:Show()
	E:UIFrameFadeIn(frame, 0.3, 0, 1)

	local duration = DB().duration
	if duration > 0 then
		hideTimer = C_Timer_NewTimer(duration, HideWindow)
	end
end

local function PrintMessage(location, difficulty, groupName)
	local parts = {}
	if location then
		tinsert(parts, difficulty and format("%s (%s)", location, difficulty) or location)
	end
	if E:NotSecretValue(groupName) and groupName and groupName ~= "" then
		tinsert(parts, groupName)
	end

	if #parts > 0 then
		F.Print(format(L["Joined group: %s"], tconcat(parts, " - ")))
	end
end

-------------------------------------------------------------------------------
-- Keystones of the group
-------------------------------------------------------------------------------
local function KeystoneText(name, class, level)
	local levelText = "+" .. level
	local color = C_ChallengeMode_GetKeystoneLevelRarityColor(level)
	if color then
		levelText = color:WrapTextInColorCode(levelText)
	end
	return (class and F.String.Class(name, class) or name) .. " " .. levelText
end

local function StopKeystones()
	if keystoneTicker then
		keystoneTicker:Cancel()
		keystoneTicker = nil
	end
	wipe(keystoneTexts)
	wipe(keystoneSeen)
end

local function CheckKeystones(maps)
	local found = false

	for _, unit in ipairs(PARTY_UNITS) do
		local name, realm = UnitName(unit)
		local class = UnitClassBase(unit)
		if E:NotSecretValue(name) and E:NotSecretValue(realm) and name then
			local key = name .. "-" .. (realm or "")
			local data = not keystoneSeen[key] and KI:UnitData(unit)
			local level, challengeMapID = data and data.level, data and data.challengeMapID

			if level and level > 0 and challengeMapID and challengeMapID > 0 then
				local dungeon, _, _, _, _, mapID = C_ChallengeMode_GetMapUIInfo(challengeMapID)
				if mapID and maps[mapID] then
					local text = KeystoneText(name, E:NotSecretValue(class) and class, level)
					keystoneSeen[key] = true
					tinsert(keystoneTexts, text)
					found = true

					if DB().message then
						F.Print(format(L["Keystone: %s"], format("%s (%s)", text, dungeon)))
					end
				end
			end
		end
	end

	if found then
		UpdateKeystoneLine()
	end
end

local function StartKeystones(maps)
	CheckKeystones(maps)
	keystoneTicker = C_Timer_NewTicker(KEYSTONE_INTERVAL, function()
		CheckKeystones(maps)
	end, KEYSTONE_CHECKS)
end

function module:TestGroupJoinInfo()
	if DB().enable and frame then
		StopKeystones()
		if DB().keystones then
			tinsert(keystoneTexts, KeystoneText(E.myname, E.myclass, 10))
		end
		ShowWindow(GetRealZoneText(), GetDifficultyInfo(DIFFICULTY_KEYSTONE), E.myname)
	end
end

-------------------------------------------------------------------------------
-- Queues
-------------------------------------------------------------------------------
local function IsText(value)
	return E:NotSecretValue(value) and type(value) == "string" and value ~= ""
end

local function ClearQueues()
	awaitingProposal = false
	proposalText = nil
	wipe(battlefieldTexts)
	enteredText, enteredPvP, enteredAt = nil, nil, nil
end

local function AnnounceQueue(text)
	if DB().message then
		F.Print(format(L["Queue ready: %s"], text))
	end
end

local function ReadProposal()
	if not awaitingProposal then
		return
	end

	local exists, id, _, subtypeID, name, _, role, _, total, completed, _, _, _, _, silent = GetLFGProposal()
	if not E:NotSecretValue(exists) or not exists then
		return -- the data can follow with LFG_PROPOSAL_UPDATE
	end

	awaitingProposal = false
	if silent or not IsText(name) then
		return
	end

	local _, _, _, _, _, _, _, _, _, _, _, difficultyID = GetLFGDungeonInfo(id)
	local difficulty = difficultyID and difficultyID > 0 and GetDifficultyInfo(difficultyID)
	if difficulty and not strfind(name, difficulty, 1, true) then
		name = format("%s (%s)", name, difficulty)
	end

	local parts = { name }
	-- Blizzard shows no role for these two either
	if subtypeID ~= _G.LFG_SUBTYPEID_SCENARIO and subtypeID ~= _G.LFG_SUBTYPEID_FLEXRAID then
		if role and role ~= "NONE" and _G[role] then
			tinsert(parts, _G[role])
		end
	end
	-- Only worth a word when the group is already under way
	if completed and total and completed > 0 then
		tinsert(parts, format(_G.BOSSES_KILLED, completed, total))
	end

	proposalText = tconcat(parts, " - ")
	AnnounceQueue(proposalText)
end

-- Called when the loading screen is gone and when the game reports the match as active
local function ShowEntered()
	if not enteredText then
		return
	end

	if GetTime() - enteredAt > ENTER_TIMEOUT then
		enteredText = nil
		return
	end

	-- A match can turn active while you are still in the dungeon you queued from
	local location, instanceType, _, difficulty = GetInstanceInfo()
	if not IsInInstance() or (enteredPvP and instanceType ~= "pvp" and instanceType ~= "arena") then
		return
	end

	local text = enteredText
	enteredText = nil

	if DB().window then
		StopKeystones()
		ShowWindow(IsText(location) and location or nil, IsText(difficulty) and difficulty or nil, text)
	end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local handlers = {}

function handlers.LFG_PROPOSAL_SHOW()
	if DB().queues then
		proposalText = nil
		awaitingProposal = true
		ReadProposal()
	end
end

handlers.LFG_PROPOSAL_UPDATE = ReadProposal

function handlers.LFG_PROPOSAL_FAILED()
	awaitingProposal = false
	proposalText = nil
end

function handlers.LFG_PROPOSAL_SUCCEEDED()
	if proposalText then
		enteredText, enteredPvP, enteredAt = proposalText, false, GetTime()
		proposalText = nil
	end
end

function handlers.UPDATE_BATTLEFIELD_STATUS(index)
	if not DB().queues then
		return
	end

	local status, name, _, rated, _, queueType, _, role = GetBattlefieldStatus(index)
	if not E:NotSecretValue(status) then
		return
	end

	if status == "confirm" then
		-- Fires again and again while the invite is up
		if not battlefieldTexts[index] and IsText(name) then
			local hasRole = queueType == "BATTLEGROUND" and not rated and role and _G[role]
			battlefieldTexts[index] = hasRole and format("%s - %s", name, hasRole) or name
			AnnounceQueue(battlefieldTexts[index])
		end
	elseif battlefieldTexts[index] then
		local text = battlefieldTexts[index]
		battlefieldTexts[index] = nil
		if status == "active" then
			enteredText, enteredPvP, enteredAt = text, true, GetTime()
			ShowEntered()
		end
	end
end

handlers.LOADING_SCREEN_DISABLED = ShowEntered

function handlers.LFG_LIST_JOINED_GROUP(resultID, groupName)
	local db = DB()
	local location, difficulty, maps = GetActivity(resultID)

	StopKeystones()
	if db.window then
		ShowWindow(location, difficulty, groupName)
	end
	if db.message then
		PrintMessage(location, difficulty, groupName)
	end
	if db.keystones and maps and KI and KI.UnitData then
		StartKeystones(maps)
	end
end

function handlers.GROUP_LEFT()
	StopKeystones()
	HideWindow()
end

function handlers.PLAYER_ENTERING_WORLD()
	if IsInInstance() then
		StopKeystones()
		HideWindow()
	end
end

function module:GroupJoinInfo()
	local db = DB()

	if not db.enable then
		if events then
			events:UnregisterAllEvents()
		end
		ClearQueues()
		StopKeystones()
		HideWindow()
		return
	end

	if not events then
		events = CreateFrame("Frame")
		events:SetScript("OnEvent", function(_, event, ...)
			handlers[event](...)
		end)
		Build()
	end

	for event in next, handlers do
		events:RegisterEvent(event)
	end

	if not db.window then
		HideWindow()
	end
	if not db.keystones then
		StopKeystones()
	end
	if not db.queues then
		ClearQueues()
	end
end

module:AddCallback("GroupJoinInfo")
