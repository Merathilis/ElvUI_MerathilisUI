local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options
local Preview = module.Preview

local GetQuestDifficultyColor = GetQuestDifficultyColor
local UnitFactionGroup = UnitFactionGroup
local C_CreatureInfo_GetRaceInfo = C_CreatureInfo and C_CreatureInfo.GetRaceInfo

-- Name Hover next to a sample cursor: a player of the opposing faction and an
-- elite enemy in combat with a quest objective and the Enemy Forces line. Used
-- as `dialogControl` on a description named "nameHover". The samples are the
-- module's own display (CreateDisplay / LayoutDisplay / PositionDisplay), so
-- fonts, layout, background and cursor anchor match the real frame.

local HEIGHT = 160
local CURSOR_SIZE = 20
local CURSOR_TEX = [[Interface\CURSOR\Point]]

local SAMPLE_NAME = "Merathilis"
local SAMPLE_GUILD = "MerathilisUI"
local SAMPLE_CLASS = "PALADIN"
local SAMPLE_ENEMY_LEVEL_OFFSET = 2

local FORCES_SAMPLES = {
	PERCENT = "+1.25%",
	NUMBER = "+5",
	BOTH = "+5 (1.25%)",
}
local PROGRESS_SAMPLES = {
	PERCENT = "(45% / 100%)",
	NUMBER = "(212 / 470)",
	BOTH = "(212 (45%) / 470 (100%))",
}
local CONTEXT_COLOR = { r = 0.7, g = 0.7, b = 0.7 }

local function GetNameHover()
	return MER:GetModule("MER_NameHover")
end

local function Color(text, color)
	return GetNameHover():GetTextWithColor(text, color)
end

-- The opposing faction and one of its races
local function GetSampleFaction(NH)
	if UnitFactionGroup("player") == "Horde" then
		return _G.FACTION_ALLIANCE, NH.COLOR_ALLIANCE, 1
	end
	return _G.FACTION_HORDE, NH.COLOR_HORDE, 2
end

local function LevelText(db, enabled, level)
	if not enabled then
		return nil
	end
	if not db.levelColor then
		return tostring(level)
	end
	return Color(tostring(level), GetQuestDifficultyColor(level))
end

local function CreateSample(parent)
	local sample = GetNameHover():CreateDisplay(parent)

	-- The cursor tip is the point the display anchors to
	sample.cursor = parent:CreateTexture(nil, "OVERLAY")
	sample.cursor:SetSize(CURSOR_SIZE, CURSOR_SIZE)
	sample.cursor:SetTexture(CURSOR_TEX)

	return sample
end

local function ShowSample(sample, parent, x, y, lines)
	local NH = GetNameHover()

	NH:StyleDisplay(sample)
	sample.mainText:SetText(lines.main or "")
	NH:LayoutDisplay(sample, lines)
	NH:PositionDisplay(sample, parent, x, y)

	sample.cursor:ClearAllPoints()
	sample.cursor:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", x, y)
end

local function JoinWithSpace(...)
	return GetNameHover():CombineText(...)
end

local function PlayerLines(db)
	local NH = GetNameHover()
	local factionName, factionColor, raceID = GetSampleFaction(NH)
	local raceInfo = C_CreatureInfo_GetRaceInfo and C_CreatureInfo_GetRaceInfo(raceID)

	local target
	if db.playerTarget then
		target = Color(">", NH.COLOR_DEFAULT) .. Color(E.myname, E:ClassColor(E.myclass, true))
	end

	local guild
	if db.guildName or db.guildRank then
		guild = ""
		if db.guildName then
			guild = "<" .. Color(SAMPLE_GUILD, NH.COLOR_GUILD) .. ">"
		end
		if db.guildRank then
			guild = guild .. (guild ~= "" and " " or "") .. "[" .. Color(_G.OFFICER or "Officer", NH.COLOR_GUILD) .. "]"
		end
	end

	return {
		main = JoinWithSpace(
			LevelText(db, db.playerLevel, E.mylevel),
			Color(SAMPLE_NAME, db.classColor and _G.RAID_CLASS_COLORS[SAMPLE_CLASS] or NH.COLOR_DEFAULT),
			target
		),
		guild = guild,
		header = JoinWithSpace(
			db.faction and Color(factionName, factionColor) or nil,
			db.race and raceInfo and Color(raceInfo.raceName, NH.COLOR_DEFAULT) or nil
		),
		status = db.status and Color("<AFK>", NH.COLOR_DEAD) or nil,
	}
end

local function EnemyLines(db)
	local NH = GetNameHover()
	local target
	if db.npcTarget then
		target = Color(">", NH.COLOR_DEFAULT) .. Color(E.myname, E:ClassColor(E.myclass, true))
	end

	local forces
	if db.mythicPlus_ShowForces then
		forces = Color(FORCES_SAMPLES[db.mythicPlus_ContributionFormat] or FORCES_SAMPLES.PERCENT, NH.COLOR_DEFAULT)
		if db.mythicPlus_ShowProgress then
			local progress = PROGRESS_SAMPLES[db.mythicPlus_ProgressFormat] or PROGRESS_SAMPLES.PERCENT
			forces = forces .. " " .. Color(progress, CONTEXT_COLOR)
		end
	end

	return {
		main = JoinWithSpace(
			LevelText(db, db.npcLevel, E.mylevel + SAMPLE_ENEMY_LEVEL_OFFSET),
			Color(_G.ENEMY or "Enemy", db.reactionColor and NH.COLOR_HOSTILE or NH.COLOR_DEFAULT),
			target
		),
		header = db.classification and Color("Elite", NH.COLOR_ELITE) or nil,
		sub = db.questShow and (NH.ICON_LIST .. "3/8 " .. (_G.QUESTS_LABEL or "")) or nil,
		subCount = db.questShow and 1 or 0,
		forces = forces,
		inCombat = db.combatIcon or nil,
	}
end

local function Build(widget)
	widget.frame:SetClipsChildren(true)
	widget.player = CreateSample(widget.frame)
	widget.enemy = CreateSample(widget.frame)
end

local function Update(widget)
	local db = E.db.mui.nameHover
	local width = widget.frame:GetWidth()

	-- Cursor tips in the middle height, so every Cursor Anchor stays inside the preview
	ShowSample(widget.player, widget.frame, width * 0.28, HEIGHT * 0.5, PlayerLines(db))
	ShowSample(widget.enemy, widget.frame, width * 0.7, HEIGHT * 0.5, EnemyLines(db))

	Preview.SetEnabled(widget, db.enable)
end

Preview.Register("MERNameHoverPreview", 1, HEIGHT, Build, Update)
