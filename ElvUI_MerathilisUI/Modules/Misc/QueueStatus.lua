local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc
local WS = W:GetModule("Skins")

-- The dungeon and raid finder with these queues only exist on Retail
if E.Forever then
	return
end

--[[
	Queue Status: a small window that is there as long as you are in a queue. It shows what the
	tooltip of the queue eye shows, without hovering over it: every queue with its time, the roles
	found so far and the average wait. Raid finder wings each get their own row.

	Blizzard's queue eye already listens to every queue event and tells when it is done, so the
	list is only rebuilt then. In between only the clock runs, and only while the window is shown.
	It ignores the mouse and has no secure parts, so it may show and hide in combat.

	It slides in from the nearer side of the screen when you join a queue and back out when you
	leave the last one. A queue that joins an open window fades its row in.
]]

local _G = _G
local format = format
local ipairs = ipairs
local pairs = pairs
local sort = sort
local tinsert = tinsert
local wipe = wipe

local CreateAtlasMarkup = CreateAtlasMarkup
local CreateFrame = CreateFrame
local GetBattlefieldEstimatedWaitTime = GetBattlefieldEstimatedWaitTime
local GetBattlefieldStatus = GetBattlefieldStatus
local GetBattlefieldTimeWaited = GetBattlefieldTimeWaited
local GetIconForRole = GetIconForRole
local GetLFGDungeonInfo = GetLFGDungeonInfo
local GetLFGMode = GetLFGMode
local GetLFGProposal = GetLFGProposal
local GetLFGQueuedList = GetLFGQueuedList
local GetLFGQueueStats = GetLFGQueueStats
local GetMaxBattlefieldID = GetMaxBattlefieldID
local GetTime = GetTime
local SecondsToClock = SecondsToClock
local SecondsToTime = SecondsToTime

local C_PetBattles_GetPVPMatchmakingInfo = C_PetBattles.GetPVPMatchmakingInfo

local WIDTH = 240
local PADDING = 8
local HEADER_HEIGHT = 22
local LINE_HEIGHT = 16
local ROW_GAP = 6
local TIME_WIDTH = 60
local ICON_SIZE = 14
local SLIDE_OFFSET = 60
local ANIM_IN = 0.4
local ANIM_OUT = 0.3
local QUEUES_UPDATED = "QueueStatusUpdate.QueuesUpdated"

local frame
local rows, queues, queuedIDs = {}, {}, {}
local shownNames = {} -- the queues in the window before the current update
local leaving = false -- the window is sliding out

-- Queues without a clock show their state instead
local STATUS_TEXT = {
	proposal = _G.QUEUED_STATUS_PROPOSAL,
	rolecheck = _G.QUEUED_STATUS_ROLE_CHECK_IN_PROGRESS,
	suspended = _G.QUEUED_STATUS_SUSPENDED,
}

-------------------------------------------------------------------------------
-- Collecting the queues
-------------------------------------------------------------------------------
local function RoleText(role, total, needed)
	local found = total - needed
	local color = needed == 0 and "|cff40ff40" or "|cffffffff"
	return format("%s %s%d/%d|r", CreateAtlasMarkup(GetIconForRole(role, false), ICON_SIZE, ICON_SIZE), color, found, total)
end

local function AddQueue(name, status, startTime, wait, roles)
	tinsert(queues, {
		name = name or "",
		status = STATUS_TEXT[status],
		startTime = startTime,
		wait = wait and wait > 0 and wait or nil,
		roles = roles,
	})
end

local function AddDungeonQueue(category, id, mode)
	local name = GetLFGDungeonInfo(id)
	if not name then
		return
	end

	if mode ~= "queued" then
		AddQueue(name, mode)
		return
	end

	local hasData, _, tankNeeds, healerNeeds, dpsNeeds, tanks, healers, dps, _, subType, _, _, _, _, _, wait, startTime =
		GetLFGQueueStats(category, id)
	if not hasData then
		AddQueue(name, mode)
		return
	end

	-- These two have no roles, same as in Blizzard's tooltip
	local roles
	if
		category ~= _G.LE_LFG_CATEGORY_SCENARIO
		and subType ~= _G.LFG_SUBTYPEID_TRAINING_GROUNDS
		and tanks
		and healers
		and dps
	then
		roles = format(
			"%s  %s  %s",
			RoleText("TANK", tanks, tankNeeds),
			RoleText("HEALER", healers, healerNeeds),
			RoleText("DAMAGER", dps, dpsNeeds)
		)
	end

	AddQueue(name, mode, startTime, wait, roles)
end

local function CollectQueues()
	wipe(queues)

	local proposalExists, proposalID, _, _, _, _, _, _, _, _, _, _, _, proposalCategory = GetLFGProposal()
	for category = 1, _G.NUM_LE_LFG_CATEGORYS do
		wipe(queuedIDs)
		GetLFGQueuedList(category, queuedIDs)
		if proposalExists and proposalCategory == category then
			queuedIDs[proposalID] = true
		end

		for id in pairs(queuedIDs) do
			local mode = GetLFGMode(category, id)
			if mode == "queued" or STATUS_TEXT[mode] then
				AddDungeonQueue(category, id, mode)
			end
		end
	end

	for index = 1, GetMaxBattlefieldID() do
		local status, name, _, _, suspended = GetBattlefieldStatus(index)
		if status == "queued" and suspended then
			AddQueue(name, "suspended")
		elseif status == "queued" then
			local startTime = GetTime() - GetBattlefieldTimeWaited(index) / 1000
			AddQueue(name, status, startTime, GetBattlefieldEstimatedWaitTime(index) / 1000)
		elseif status == "confirm" then
			AddQueue(name, "proposal")
		end
	end

	local status, wait, startTime = C_PetBattles_GetPVPMatchmakingInfo()
	if status == "queued" then
		AddQueue(_G.PET_BATTLE_PVP_QUEUE, status, startTime, wait)
	elseif status == "proposal" or status == "suspended" then
		AddQueue(_G.PET_BATTLE_PVP_QUEUE, status)
	end

	-- The game hands the queued dungeons out in no fixed order
	sort(queues, function(a, b)
		return a.name < b.name
	end)
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function CreateText(parent, size, justify)
	local text = F.CreateFS(parent, size, "", false)
	text:ClearAllPoints()
	text:SetHeight(LINE_HEIGHT)
	text:SetJustifyH(justify)
	text:SetWordWrap(false)
	return text
end

local function GetRow(index)
	local row = rows[index]
	if row then
		return row
	end

	row = CreateFrame("Frame", nil, frame)
	row:SetWidth(WIDTH - PADDING * 2)

	row.Time = CreateText(row, 12, "RIGHT")
	row.Time:SetPoint("TOPRIGHT")
	row.Time:SetWidth(TIME_WIDTH)

	row.Name = CreateText(row, 12, "LEFT")
	row.Name:SetPoint("TOPLEFT")
	row.Name:SetPoint("TOPRIGHT", -TIME_WIDTH, 0)
	row.Name:SetTextColor(1, 0.82, 0)

	row.Wait = CreateText(row, 11, "RIGHT")
	row.Wait:SetPoint("TOPRIGHT", 0, -LINE_HEIGHT)
	row.Wait:SetTextColor(0.6, 0.6, 0.6)

	row.Detail = CreateText(row, 12, "LEFT")
	row.Detail:SetPoint("TOPLEFT", 0, -LINE_HEIGHT)

	local fadeIn = row:CreateAnimationGroup()
	local alpha = fadeIn:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0)
	alpha:SetToAlpha(1)
	alpha:SetDuration(ANIM_IN)
	alpha:SetSmoothing("OUT")
	row.FadeIn = fadeIn

	rows[index] = row
	return row
end

local function UpdateClocks()
	local now = GetTime()
	for index, queue in ipairs(queues) do
		local startTime = queue.startTime
		rows[index].Time:SetText(startTime and SecondsToClock(now - startTime) or "")
	end
end

local function OnUpdate(self, elapsed)
	self.elapsed = self.elapsed + elapsed
	if self.elapsed >= 0.5 then
		self.elapsed = 0
		UpdateClocks()
	end
end

local function HideWindow()
	leaving = false
	frame.AnimIn:Stop()
	frame.AnimOut:Stop()
	frame:Hide()
end

-- Slides over the side of the screen the window is closer to, wherever it was moved
local function GetSlideOffset()
	local center = frame:GetCenter()
	return center and center < E.UIParent:GetWidth() / 2 and -SLIDE_OFFSET or SLIDE_OFFSET
end

local function OpenWindow()
	local opens = leaving or not frame:IsShown()
	leaving = false
	frame.AnimOut:Stop()
	frame:SetAlpha(1)
	frame:Show()

	if opens and E.db.mui.misc.queueStatus.animation then
		frame.AnimIn.move:SetOffset(GetSlideOffset(), 0)
		frame.AnimIn:Play(true)
	end
	return opens
end

local function CloseWindow()
	if leaving then
		return
	end

	-- Nothing to see while the interface is hidden, and no animation would run then either
	if not E.db.mui.misc.queueStatus.animation or not frame:IsVisible() then
		HideWindow()
		return
	end

	leaving = true
	frame.AnimIn:Stop()
	frame.AnimOut.move:SetOffset(GetSlideOffset(), 0)
	frame.AnimOut:Play()
end

local function UpdateWindow()
	CollectQueues()

	-- The rows keep their last content while the window slides out
	if #queues == 0 then
		CloseWindow()
		return
	end

	local opened = OpenWindow()

	local offset = HEADER_HEIGHT + PADDING
	for index, queue in ipairs(queues) do
		local row = GetRow(index)
		local detail = queue.status or queue.roles
		local height = (detail or queue.wait) and LINE_HEIGHT * 2 or LINE_HEIGHT

		row.Name:SetText(queue.name)
		row.Detail:SetText(detail or "")
		row.Wait:SetText(queue.wait and "~ " .. SecondsToTime(queue.wait, false, false, 1) or "")
		row:SetHeight(height)
		row:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -offset)
		row:Show()
		if not opened and not shownNames[queue.name] and E.db.mui.misc.queueStatus.animation then
			row.FadeIn:Play()
		end
		offset = offset + height + ROW_GAP
	end

	for index = #queues + 1, #rows do
		rows[index]:Hide()
	end

	wipe(shownNames)
	for _, queue in ipairs(queues) do
		shownNames[queue.name] = true
	end

	UpdateClocks()
	frame:SetHeight(offset - ROW_GAP + PADDING)
end

local function CreateSlide(duration)
	local slide = frame:CreateAnimationGroup()
	local alpha = slide:CreateAnimation("Alpha")
	alpha:SetFromAlpha(1)
	alpha:SetToAlpha(0)
	alpha:SetDuration(duration)

	slide.move = slide:CreateAnimation("Translation")
	slide.move:SetDuration(duration)
	slide.move:SetSmoothing("IN")
	return slide
end

local function Build()
	frame = CreateFrame("Frame", "MER_QueueStatus", E.UIParent)
	frame:Size(WIDTH, HEADER_HEIGHT + PADDING * 2 + LINE_HEIGHT * 2)
	frame:Point("TOPRIGHT", E.UIParent, "TOPRIGHT", -250, -200)
	frame:SetFrameStrata("MEDIUM")
	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)
	frame.elapsed = 0
	frame:SetScript("OnUpdate", OnUpdate)
	frame:Hide()

	-- Both run from the spot of the window to the side, the first one is played in reverse
	frame.AnimIn = CreateSlide(ANIM_IN)
	frame.AnimOut = CreateSlide(ANIM_OUT)
	frame.AnimOut:SetToFinalAlpha(true)
	frame.AnimOut:SetScript("OnFinished", HideWindow)
	-- Hiding the interface ends a running animation without finishing it
	frame:SetScript("OnHide", function()
		if leaving then
			HideWindow()
		end
	end)

	local title = CreateText(frame, 12, "LEFT")
	title:SetPoint("LEFT", frame, "TOPLEFT", PADDING, -HEADER_HEIGHT / 2)
	title:SetText(L["Queues"])

	local cc = E.myClassColor
	local accent = frame:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -HEADER_HEIGHT)
	accent:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -HEADER_HEIGHT)
	accent:SetHeight(1)
	accent:SetColorTexture(cc.r, cc.g, cc.b, 0.8)

	E:CreateMover(
		frame,
		"MER_QueueStatusMover",
		MER.Title .. L["Queue Status"],
		nil,
		nil,
		nil,
		"ALL,PARTY,RAID,MERATHILISUI",
		nil,
		"mui,misc,queueStatus"
	)
end

function module:QueueStatus()
	if not E.db.mui.misc.queueStatus.enable then
		if frame then
			_G.EventRegistry:UnregisterCallback(QUEUES_UPDATED, frame)
			HideWindow()
		end
		return
	end

	if not frame then
		Build()
	end

	_G.EventRegistry:RegisterCallback(QUEUES_UPDATED, UpdateWindow, frame)
	UpdateWindow()
end

module:AddCallback("QueueStatus")
