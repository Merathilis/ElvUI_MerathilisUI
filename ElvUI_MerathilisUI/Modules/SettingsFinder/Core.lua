local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_SettingsFinder") ---@class SettingsFinder

-------------------------------------------------------------------------------
--  Settings Finder: "where do I set this up?". While it runs, the frame under
--  the mouse gets a frame drawn around it and a tooltip names the options page
--  it belongs to; Enter opens ElvUI's options right on that page.
--
--  The page comes from the frame or one of its parents:
--    1. a mover: every ElvUI, WindTools and MerathilisUI mover can name its
--       options page (configString, "unitframe,individualUnits,player")
--    2. known frame names (nameplates, bags, chat, action bars...)
--  Paths are checked against the option tree, a part that does not exist is
--  cut off, so the nearest page that exists opens.
--
--  Up/Down walk through the parents of the frame, Escape or combat ends it.
--  Keys are only taken while it runs, every other key passes on to the game.
-------------------------------------------------------------------------------

local _G = _G
local format, gmatch, gsub, ipairs, next, pairs, pcall, select, strmatch, tconcat, tinsert, type =
	format, gmatch, gsub, ipairs, next, pairs, pcall, select, strmatch, table.concat, tinsert, type
local unpack = unpack

local C_AddOns_IsAddOnLoaded = C_AddOns.IsAddOnLoaded
local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local GetMouseFoci = GetMouseFoci
local InCombatLockdown = InCombatLockdown

local UPDATE_INTERVAL = 0.05
local MAX_DEPTH = 25

-- Frames without a mover of their own, by name: Lua pattern, options path (captures fill %1)
local NAME_PATHS = {
	{ "^ElvNP_", "nameplates" },
	{ "^ElvUF_Player", "unitframe,individualUnits,player" },
	{ "^ElvUF_Target", "unitframe,individualUnits,target" },
	{ "^ElvUF_Focus", "unitframe,individualUnits,focus" },
	{ "^ElvUF_Pet", "unitframe,individualUnits,pet" },
	{ "^ElvUF_Party", "unitframe,groupUnits,party" },
	{ "^ElvUF_Raid", "unitframe,groupUnits" },
	{ "^ElvUF_Boss", "unitframe,groupUnits,boss" },
	{ "^ElvUF_Arena", "unitframe,groupUnits,arena" },
	{ "^ElvUF_", "unitframe" },
	{ "^ElvUI_Bar(%d+)", "actionbar,bar%1" },
	{ "^ElvUI_BarPet", "actionbar,barPet" },
	{ "^ElvUI_StanceBar", "actionbar,stanceBar" },
	{ "^ElvUI_.*ContainerFrame", "bags" },
	{ "^ElvUI_Bank", "bags" },
	{ "^ChatFrame%d", "chat" },
	{ "^LeftChat", "chat" },
	{ "^RightChat", "chat" },
	{ "^Minimap", "maps,minimap" },
	{ "^GameTooltip", "tooltip" },
	{ "^ElvUIPlayerBuffs", "auras,buffs" },
	{ "^ElvUIPlayerDebuffs", "auras,debuffs" },
	{ "^CharacterFrame", "mui,modules,armory" },
	{ "^PaperDoll", "mui,modules,armory" },
	{ "^InspectFrame", "mui,modules,armory" },
	{ "^MER_?Bags?", "mui,modules,bags" },
	{ "^MER_?LootFeed", "mui,modules,lootFeed" },
	{ "^MER_?MediaPlayer", "mui,modules,mediaPlayer" },
}

local active = false
local elapsed = 0
local moverByFrame, moverByMover = {}, {}
local chain = {} -- { frame, path, source, name } from the frame under the mouse up to its last parent
local level = 1 -- chain entry that is shown
local lastFocus

local highlight, tooltip, keyCatcher

-------------------------------------------------------------------------------
--  Safe frame access: forbidden frames and secret values stay untouched
-------------------------------------------------------------------------------
local function Usable(frame)
	if type(frame) ~= "table" or not frame.IsForbidden then
		return false
	end
	local ok, forbidden = pcall(frame.IsForbidden, frame)
	return ok and not forbidden
end

local function SafeCall(frame, method, ...)
	local func = frame[method]
	if not func then
		return nil
	end
	local ok, a, b, c, d, e = pcall(func, frame, ...)
	if ok then
		return a, b, c, d, e
	end
end

local function Plain(value)
	if E.NotSecretValue and not E:NotSecretValue(value) then
		return nil
	end
	return value
end

local function FrameName(frame)
	local name = Plain(SafeCall(frame, "GetName"))
	if type(name) == "string" then
		return name
	end
	local debugName = Plain(SafeCall(frame, "GetDebugName"))
	return type(debugName) == "string" and debugName or nil
end

-------------------------------------------------------------------------------
--  Options paths
-------------------------------------------------------------------------------
local function BuildMoverMaps()
	moverByFrame, moverByMover = {}, {}
	for name, holder in pairs(E.CreatedMovers or {}) do
		if type(holder) == "table" then
			if holder.parent then
				moverByFrame[holder.parent] = name
			end
			if holder.mover then
				moverByMover[holder.mover] = name
			end
		end
	end
end

local function MoverPath(frame)
	local name = moverByFrame[frame] or moverByMover[frame]
	if not name then
		-- Frames that sit on their mover without being its parent
		local relativeTo = Plain((select(2, SafeCall(frame, "GetPoint", 1))))
		name = type(relativeTo) == "table" and moverByMover[relativeTo] or nil
	end

	local holder = name and E.CreatedMovers[name]
	if not holder then
		return nil
	end

	local text = holder.mover and holder.mover.textString or name
	text = gsub(text, "|c%x%x%x%x%x%x%x%x(.-)|r", "%1")
	if type(holder.configString) == "string" and holder.configString ~= "" then
		return holder.configString, text
	end
	return nil, text
end

local function NamePath(name)
	if not name then
		return nil
	end
	for _, entry in ipairs(NAME_PATHS) do
		local capture = strmatch(name, entry[1])
		if capture then
			return (gsub(entry[2], "%%1", type(capture) == "string" and capture or ""))
		end
	end
end

local function Resolve(frame)
	local name = FrameName(frame)
	local path, moverText = MoverPath(frame)
	local source = moverText
	if not path then
		path = NamePath(name)
	end
	return { frame = frame, name = name, path = path, source = source }
end

-- The keys of a path that exist in the option tree, and their names
local function CheckPath(path)
	local keys, names = {}, {}
	local group = E.Options
	for key in gmatch(path or "", "[^,]+") do
		local nextGroup = group and group.args and group.args[key]
		if type(nextGroup) ~= "table" then
			break
		end
		group = nextGroup
		keys[#keys + 1] = key
		local name = nextGroup.name
		if type(name) == "function" then
			local ok, result = pcall(name, { key })
			name = ok and result or nil
		end
		if type(name) == "string" then
			name = gsub(name, "|T.-|t", "")
			name = gsub(name, "|A.-|a", "")
			name = gsub(name, "|c%x%x%x%x%x%x%x%x(.-)|r", "%1")
			name = gsub(name, "^%s+", "")
		end
		names[#names + 1] = (type(name) == "string" and name ~= "") and name or key
	end
	return keys, names
end

local function OptionsLoaded()
	return C_AddOns_IsAddOnLoaded("ElvUI_Options") and E.Options and E.Options.args and next(E.Options.args) ~= nil
end

---Opens ElvUI's options on the page of a path, or the nearest page above it that exists
---@param path string comma separated, like "unitframe,individualUnits,player"
function module:OpenPath(path)
	if InCombatLockdown() then
		F.Print(L["The options can't be opened in combat."])
		return
	end

	local dialog = E.Libs.AceConfigDialog
	local function Select()
		local keys = CheckPath(path)
		if #keys > 0 then
			dialog:SelectGroup("ElvUI", unpack(keys))
		end
	end

	if dialog.OpenFrames and dialog.OpenFrames.ElvUI then
		Select()
	else
		E:ToggleOptions()
		C_Timer_After(0.1, Select)
	end
end

-------------------------------------------------------------------------------
--  Display
-------------------------------------------------------------------------------
local function CreateWidgets()
	if highlight then
		return
	end

	highlight = CreateFrame("Frame", nil, E.UIParent, "BackdropTemplate")
	highlight:SetFrameStrata("TOOLTIP")
	highlight:SetFrameLevel(1)
	highlight:EnableMouse(false)
	highlight:SetBackdrop({ edgeFile = E.media.blankTex, edgeSize = 2 })
	highlight:SetBackdropBorderColor(1, 0.49, 0.04, 1)
	highlight.fill = highlight:CreateTexture(nil, "BACKGROUND")
	highlight.fill:SetAllPoints()
	highlight.fill:SetColorTexture(1, 0.49, 0.04, 0.12)
	highlight:Hide()

	tooltip = CreateFrame("GameTooltip", "MER_SettingsFinderTooltip", E.UIParent, "GameTooltipTemplate")
	tooltip:SetFrameStrata("TOOLTIP")
	local TT = E:GetModule("Tooltip", true)
	if TT and TT.SetStyle then
		pcall(TT.SetStyle, TT, tooltip)
	end

	keyCatcher = CreateFrame("Frame", nil, E.UIParent)
	keyCatcher:Hide()
end

-- Screen rectangle of a frame in UIParent units, nil while it has none or keeps it secret
local function Bounds(frame)
	local ok, left, bottom, width, height, scale = pcall(function()
		local l, b, w, h = frame:GetRect()
		return l, b, w, h, frame:GetEffectiveScale()
	end)
	if not ok or not left or not bottom or not width or not height or not scale then
		return nil
	end
	if not (Plain(left) and Plain(bottom) and Plain(width) and Plain(height) and Plain(scale)) then
		return nil
	end

	local factor = scale / E.UIParent:GetEffectiveScale()
	return left * factor, bottom * factor, width * factor, height * factor
end

local function ShowHighlight(entry)
	local left, bottom, width, height = Bounds(entry.frame)
	if not left or width < 1 or height < 1 then
		highlight:Hide()
		return
	end

	highlight:ClearAllPoints()
	highlight:SetPoint("BOTTOMLEFT", E.UIParent, "BOTTOMLEFT", left, bottom)
	highlight:SetSize(width, height)
	highlight:Show()
end

local function ShowTooltip()
	tooltip:SetOwner(E.UIParent, "ANCHOR_CURSOR_RIGHT", 24, -24)
	tooltip:ClearLines()
	tooltip:AddLine(F.String.MERATHILISUI(L["Settings Finder"]))

	local entry = chain[level]
	if not entry then
		tooltip:AddLine(L["No frame here, point at a part of the interface."], 0.7, 0.7, 0.7, true)
	else
		tooltip:AddDoubleLine(L["Frame"], entry.name or L["unnamed"], 0.7, 0.7, 0.7, 1, 1, 1)
		if entry.source then
			tooltip:AddDoubleLine(L["Mover"], entry.source, 0.7, 0.7, 0.7, 1, 1, 1)
		end

		if entry.path then
			local keys, names = CheckPath(entry.path)
			if #keys > 0 then
				tooltip:AddLine(" ")
				tooltip:AddLine(tconcat(names, " > "), 0.2, 1, 0.2, true)
			elseif not OptionsLoaded() then
				tooltip:AddLine(" ")
				tooltip:AddLine(gsub(entry.path, ",", " > "), 0.2, 1, 0.2, true)
			else
				tooltip:AddLine(" ")
				tooltip:AddLine(L["No options page found for this frame."], 1, 0.4, 0.4, true)
			end
		else
			tooltip:AddLine(" ")
			tooltip:AddLine(L["No options page found for this frame."], 1, 0.4, 0.4, true)
		end

		if #chain > 1 then
			tooltip:AddLine(" ")
			tooltip:AddLine(format(L["Level %d of %d"], level, #chain), 0.7, 0.7, 0.7)
		end
	end

	tooltip:AddLine(" ")
	tooltip:AddLine(L["Enter: open options   Up/Down: parent/child   Esc: stop"], 1, 0.82, 0, true)
	tooltip:Show()
end

local function Refresh()
	local entry = chain[level]
	if entry then
		ShowHighlight(entry)
	else
		highlight:Hide()
	end
	ShowTooltip()
end

local function BuildChain(focus)
	chain = {}
	local frame = focus
	local depth = 0
	while frame and depth < MAX_DEPTH and Usable(frame) do
		if frame == _G.UIParent or frame == E.UIParent or frame == _G.WorldFrame then
			break
		end
		tinsert(chain, Resolve(frame))
		frame = SafeCall(frame, "GetParent")
		depth = depth + 1
	end

	-- Start at the first frame that has a page
	level = 1
	for index, entry in ipairs(chain) do
		if entry.path and #CheckPath(entry.path) > 0 then
			level = index
			break
		end
	end
end

local function OnUpdate(_, delta)
	elapsed = elapsed + delta
	if elapsed < UPDATE_INTERVAL then
		return
	end
	elapsed = 0

	local foci = GetMouseFoci and GetMouseFoci()
	local focus = foci and foci[1]
	if focus == highlight or focus == tooltip then
		return
	end

	if focus ~= lastFocus then
		lastFocus = focus
		BuildChain(focus)
		Refresh()
	elseif chain[level] then
		-- The frame may move or resize
		ShowHighlight(chain[level])
	end
end

local function OnKeyDown(self, key)
	if InCombatLockdown() then
		return
	end

	if key == "ESCAPE" then
		self:SetPropagateKeyboardInput(false)
		module:Stop()
	elseif key == "ENTER" then
		self:SetPropagateKeyboardInput(false)
		local entry = chain[level]
		if entry and entry.path then
			local path = entry.path
			module:Stop()
			module:OpenPath(path)
		else
			F.Print(L["No options page found for this frame."])
		end
	elseif key == "UP" then
		self:SetPropagateKeyboardInput(false)
		if level < #chain then
			level = level + 1
			Refresh()
		end
	elseif key == "DOWN" then
		self:SetPropagateKeyboardInput(false)
		if level > 1 then
			level = level - 1
			Refresh()
		end
	else
		self:SetPropagateKeyboardInput(true)
	end
end

-------------------------------------------------------------------------------
--  Start / Stop
-------------------------------------------------------------------------------
function module:Start()
	if active then
		return
	end
	if InCombatLockdown() then
		F.Print(L["The Settings Finder can't be used in combat."])
		return
	end

	CreateWidgets()

	-- With the options loaded the tooltip shows the names of the pages, not their keys
	if not C_AddOns_IsAddOnLoaded("ElvUI_Options") then
		pcall(C_AddOns.LoadAddOn, "ElvUI_Options")
	end

	BuildMoverMaps()
	active = true
	elapsed, lastFocus, level = UPDATE_INTERVAL, nil, 1
	chain = {}

	keyCatcher:Show()
	keyCatcher:EnableKeyboard(true)
	keyCatcher:SetPropagateKeyboardInput(true)
	keyCatcher:SetScript("OnKeyDown", OnKeyDown)
	keyCatcher:SetScript("OnUpdate", OnUpdate)

	self:RegisterEvent("PLAYER_REGEN_DISABLED", "Stop")
	F.Print(L["Settings Finder: point at a part of the interface and press Enter to open its options, Escape stops."])
end

function module:Stop()
	if not active then
		return
	end
	active = false

	self:UnregisterEvent("PLAYER_REGEN_DISABLED")
	keyCatcher:SetScript("OnKeyDown", nil)
	keyCatcher:SetScript("OnUpdate", nil)
	if not InCombatLockdown() then
		keyCatcher:EnableKeyboard(false)
	end
	keyCatcher:Hide()
	highlight:Hide()
	tooltip:Hide()
	chain = {}
	lastFocus = nil
end

function module:Toggle()
	if active then
		self:Stop()
	else
		self:Start()
	end
end

function module:IsActive()
	return active
end

_G.BINDING_NAME_MER_SETTINGSFINDER = L["Settings Finder"]

function _G.MER_SettingsFinder_Toggle()
	module:Toggle()
end

MER:AddCommand("SETTINGSFINDER", { "/muifind" }, function()
	module:Toggle()
end)

function module:Initialize() end

MER:RegisterModule(module:GetName())
