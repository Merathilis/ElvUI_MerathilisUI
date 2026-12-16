local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")
local S = E:GetModule("Skins")

local _G = _G
local next = next
local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc

local MAX_HEADERS = 10
local MAX_DIALOGS = 10

local function handleAll(list, handler)
	for _, frame in next, list do
		if frame and not frame.__MERSkinned then
			frame.__MERSkinned = true
			handler(frame)
		end
	end
end

local function handleScrollBar(scrollFrame)
	if not scrollFrame then
		return
	end

	local bar = scrollFrame.ScrollBar or _G[scrollFrame:GetName() .. "ScrollBar"]
	if not bar or bar.__MERSkinned then
		return
	end
	bar.__MERSkinned = true

	-- modern clients use the trim style scroll bar for the scroll frame templates
	if bar.Back and bar.Forward then
		S:HandleTrimScrollBar(bar)
	else
		S:HandleScrollBar(bar)
	end
end

local function handleInputScrollFrame(frame)
	frame:StripTextures()
	S:HandleEditBox(frame)
	handleScrollBar(frame)
end

local function SkinPopups()
	for i = 1, MAX_DIALOGS do
		local dialog = _G["GIL_Dialog" .. i]
		if not dialog then
			break
		end

		if not dialog.__MERSkinned then
			dialog.__MERSkinned = true
			dialog:StripTextures()
			dialog:SetTemplate("Transparent")
			WS:CreateShadow(dialog)

			if dialog.button1 then
				S:HandleButton(dialog.button1)
			end
			if dialog.button2 then
				S:HandleButton(dialog.button2)
			end
			if dialog.edit then
				S:HandleEditBox(dialog.edit)
			end
		end
	end

	local menu = _G.GIL_ContextMenu
	if menu and not menu.__MERSkinned then
		menu.__MERSkinned = true
		menu:StripTextures()
		menu:SetTemplate("Transparent")
		WS:CreateShadow(menu)
	end
end

-- GIL builds its dialogs and the context menu when they are needed (button clicks, right clicks, slash commands)
local function CheckPopupsNextFrame()
	C_Timer_After(0, SkinPopups)
end

local function SkinMainFrame()
	local frame = _G.GIL
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	S:HandlePortraitFrame(frame)
	WS:CreateShadow(frame)

	if _G.GILIcon then
		_G.GILIcon:Hide()
	end

	-- Tabs: Ignore List, Chat Filters, Player Notes, Guild Ignore, Options
	for i = 1, 5 do
		local tab = _G["GILTab" .. i]
		if tab then
			S:HandleTab(tab)
			WS:ReskinTab(tab)
		end
	end

	-- Tab frames
	handleAll({
		_G.GILFrame1,
		_G.GILFrame2,
		_G.GILFrame2Edit,
		_G.GILFrame2Block,
		_G.GILFrame3,
		_G.GILFrameNotes,
		_G.GILFrameNotesEdit,
		_G.GILFrameGuild,
	}, function(tabFrame)
		S:HandleFrame(tabFrame)
	end)

	-- Column headers
	for _, prefix in next, { "GILFrame1", "GILFrame2", "GILFrameNotes", "GILFrameGuild" } do
		for i = 1, MAX_HEADERS do
			local header = _G[prefix .. "Header" .. i]
			if header and not header.__MERSkinned then
				header.__MERSkinned = true
				S:HandleFrame(header)
			end
		end
	end

	handleAll({
		-- Ignore List
		_G.GILFrame1IgnoreButton,
		_G.GILFrame1PruneButton,
		_G.GILFrame1AddButton,
		_G.GILFrame1ShareButton,
		-- Chat Filters
		_G.GILFrame2CreateButton,
		_G.GILFrame2RemoveButton,
		_G.GILFrame2BlockButton,
		_G.GILFrame2ResetButton,
		_G.GILFrame2ShareButton,
		_G.GILFrame2EditSaveButton,
		_G.GILFrame2EditCancelButton,
		_G.GILFrame2EditFilterHelp,
		_G.GILFrame2EditTestHelp,
		_G.GILFrame2EditTestTest,
		_G.GILFrame2EditLinkHelp,
		_G.GILFrame2BlockCloseButton,
		_G.GILFrame2BlockEdit,
		-- Player Notes
		_G.GILFrameNotesAdd,
		_G.GILFrameNotesRemove,
		_G.GILFrameNotesShare,
		_G.GILFrameNotesEditKOSHelp,
		_G.GILFrameNotesEditFaction,
		_G.GILFrameNotesEditCancel,
		_G.GILFrameNotesEditSave,
		-- Guild Ignore
		_G.GILFrameGuildAdd,
		_G.GILFrameGuildRemove,
		_G.GILFrameGuildShare,
		_G.GILFrameGuildScan,
		_G.GILFrameGuildExcluded,
	}, function(button)
		S:HandleButton(button)
	end)

	handleAll({
		_G.GILFrame2Active,
		_G.GILFrameNotesEditKOS,
		-- Options
		_G.GILFrame3AskNote,
		_G.GILFrame3SameServer,
		_G.GILFrame3SameFaction,
		_G.GILFrame3TrackChanges,
		_G.GILFrame3SyncMsgs,
		_G.GILFrame3ShowDeclines,
		_G.GILFrame3SyncWarning,
		_G.GILFrame3IgnoreResponse,
		_G.GILFrame3EnableFilter,
		_G.GILFrame3InvertFilter,
		_G.GILFrame3UpdateFilter,
		_G.GILFrame3SkipGuild,
		_G.GILFrame3SkipParty,
		_G.GILFrame3SkipPrivate,
		_G.GILFrame3SkipYourself,
		_G.GILFrame3OpenUI,
		_G.GILFrame3HackUnit,
		_G.GILFrame3HackLFG,
		_G.GILFrame3Minimap,
		_G.GILFrame3KoSEnable,
		_G.GILFrame3GuildEnable,
		_G.GILFrame3GuildMsg,
	}, function(checkbox)
		S:HandleCheckBox(checkbox)
	end)

	handleAll({
		_G.GILFrame2EditDescField,
		_G.GILFrame2EditLinkField,
		_G.GILFrame3Exp,
	}, function(editBox)
		editBox:StripTextures()
		S:HandleEditBox(editBox)
	end)

	handleAll({
		_G.GILFrame2EditFilterField,
		_G.GILFrame2EditTestField,
		_G.GILFrameNotesEditNote,
	}, handleInputScrollFrame)

	handleAll({
		_G.GILFrame3FloodMenu,
		_G.GILFrame3StrataMenu,
		_G.GILFrame3KoSSoundMenu,
	}, function(dropDown)
		S:HandleDropDownBox(dropDown)
	end)

	for _, scrollFrame in next, {
		_G.GILIgnoreScrollFrame,
		_G.GILFilterScrollFrame,
		_G.GILBlockScrollFrame,
		_G.GILSlate3,
		_G.GILNotesScrollFrame,
		_G.GILGuildScrollFrame,
	} do
		handleScrollBar(scrollFrame)
	end

	SkinPopups()
end

function module:GlobalIgnoreList()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.gil then
		return
	end

	-- GIL builds its window on first open (Friends/Social window, /gil, minimap or compartment button)
	-- and sets its tabs as the last step, after all five tabs exist
	if _G.GIL then
		SkinMainFrame()
	else
		hooksecurefunc("PanelTemplates_SetNumTabs", function(frame)
			if frame and frame == _G.GIL then
				SkinMainFrame()
			end
		end)
	end

	SkinPopups()

	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("GLOBAL_MOUSE_UP")
	watcher:SetScript("OnEvent", CheckPopupsNextFrame)

	if _G.SlashCmdList.GIGNORE then
		hooksecurefunc(_G.SlashCmdList, "GIGNORE", CheckPopupsNextFrame)
	end

	module:DisableAddOnSkins("GlobalIgnoreList", false)
end

module:AddCallbackForAddon("GlobalIgnoreList")
