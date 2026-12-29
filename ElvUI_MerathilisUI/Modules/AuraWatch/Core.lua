local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_AuraWatch")
local WS = W:GetModule("Skins")

local ipairs, pairs, next, tonumber, tostring, type, unpack = ipairs, pairs, next, tonumber, tostring, type, unpack
local format, gsub, strmatch, gmatch = format, gsub, strmatch, string.gmatch
local concat, tinsert, wipe = table.concat, tinsert, wipe
local max = math.max

local CreateFont = CreateFont
local CreateFrame = CreateFrame
local GameTooltip = GameTooltip
local GetInventoryItemID = GetInventoryItemID
local InCombatLockdown = InCombatLockdown
local RegisterStateDriver = RegisterStateDriver
local UnregisterStateDriver = UnregisterStateDriver

local C_Item_GetItemSpell = C_Item and C_Item.GetItemSpell
local C_Spell_GetSpellTexture = C_Spell.GetSpellTexture
local C_Spell_GetOverrideSpell = C_Spell.GetOverrideSpell
local C_Spell_GetSpellCooldownDuration = C_Spell.GetSpellCooldownDuration
local C_Spell_GetSpellChargeDuration = C_Spell.GetSpellChargeDuration

local INVSLOT_TRINKET1, INVSLOT_TRINKET2 = 13, 14
local QUESTION_MARK_ICON = 134400

module.MAX_SPELLS = 12
module.MAX_CUSTOM = 8
module.PRESET_KEYS = { "playerBuffs", "targetDebuffs", "trinkets" }
module.UNITS = { "player", "target", "focus", "pet" }

-- Fixed behaviour of the preset groups, the rest comes from the profile.
-- Default spots sit above the player and target frames of the MerathilisUI
-- layout, flush with their outer edges.
local PRESETS = {
	playerBuffs = {
		label = "Player Buffs",
		unit = "player",
		type = "BUFF",
		onlyMine = false,
		point = { "BOTTOMRIGHT", "BOTTOM", -150, 400 },
	},
	targetDebuffs = {
		label = "Target Debuffs",
		unit = "target",
		type = "DEBUFF",
		onlyMine = true,
		point = { "BOTTOMLEFT", "BOTTOM", 150, 400 },
	},
	trinkets = {
		label = "Trinkets",
		unit = "player",
		type = "BUFF",
		onlyMine = false,
		point = { "BOTTOMRIGHT", "BOTTOM", -150, 446 },
	},
}

-- anchor: corner the icons start from, x/y: the way they grow
local DIRECTIONS = {
	RIGHT = { anchor = "TOPLEFT", x = 1, y = 0 },
	LEFT = { anchor = "TOPRIGHT", x = -1, y = 0 },
	UP = { anchor = "BOTTOMLEFT", x = 0, y = 1 },
	DOWN = { anchor = "TOPLEFT", x = 0, y = -1 },
}

-------------------------------------------------------------------------------
--  Support
-------------------------------------------------------------------------------
-- Midnight's AuraContainer matches spell IDs on Blizzard's side, so it also
-- works with the secret aura data in combat. WoW Forever does not have it.
function module:IsSupported()
	if self.supported == nil then
		self.supported = E.Retail
				and C_AuraContainerUtil ~= nil
				and AnchorUtil ~= nil
				and AnchorUtil.FlowLayoutAxis ~= nil
				and C_Spell_GetSpellCooldownDuration ~= nil
				and true
			or false
	end

	return self.supported
end

-------------------------------------------------------------------------------
--  Spell lists
-------------------------------------------------------------------------------
---Reads spell IDs from a text like "12345, 67890 4711"
---@param text string?
---@return number[]
function module:ParseSpellIDs(text)
	local ids, seen = {}, {}
	if type(text) ~= "string" then
		return ids
	end

	for value in gmatch(text, "%d+") do
		local spellID = tonumber(value)
		if spellID and spellID > 0 and spellID < 2147483647 and not seen[spellID] then
			seen[spellID] = true
			tinsert(ids, spellID)
		end
	end

	return ids
end

function module:GetPresetSpells(key)
	if key == "trinkets" then
		local ids = {}
		for slot = INVSLOT_TRINKET1, INVSLOT_TRINKET2 do
			local itemID = GetInventoryItemID("player", slot)
			if itemID and C_Item_GetItemSpell then
				local _, spellID = C_Item_GetItemSpell(itemID)
				if spellID then
					tinsert(ids, spellID)
				end
				for _, auraID in ipairs(self.TrinketAuras[itemID] or {}) do
					tinsert(ids, auraID)
				end
			end
		end
		return ids
	end

	local _, specID = F.GetPlayerSpec()
	local preset = specID and self.SpecPresets[specID]
	if not preset then
		return {}
	end

	return (key == "playerBuffs" and preset.buffs or preset.debuffs) or {}
end

---Spells a group shows, in their order. Preset groups show the preset first
---and your additional spells after it. Your own spells always get a spot:
---when both together are more than MAX_SPELLS the last preset spells give way.
---@param group table
---@return number[] spells
---@return number[] dropped preset spells left out for lack of room
function module:GetGroupSpells(group)
	local list, dropped = {}, {}

	if not group.preset then
		for _, spellID in ipairs(self:ParseSpellIDs(group.db.spells)) do
			if #list >= self.MAX_SPELLS then
				break
			end
			tinsert(list, spellID)
		end
		return list, dropped
	end

	local excluded = {}
	for _, spellID in ipairs(self:ParseSpellIDs(group.db.exclude)) do
		excluded[spellID] = true
	end

	local extra, isExtra = {}, {}
	for _, spellID in ipairs(self:ParseSpellIDs(group.db.extra)) do
		if not excluded[spellID] and #extra < self.MAX_SPELLS then
			isExtra[spellID] = true
			tinsert(extra, spellID)
		end
	end

	-- A spell that is in the preset and also added sits with the added ones
	local room, seen = self.MAX_SPELLS - #extra, {}
	for _, spellID in ipairs(self:GetPresetSpells(group.key)) do
		if not excluded[spellID] and not isExtra[spellID] and not seen[spellID] then
			seen[spellID] = true
			tinsert(#list < room and list or dropped, spellID)
		end
	end

	for _, spellID in ipairs(extra) do
		tinsert(list, spellID)
	end

	return list, dropped
end

---Every group of the current profile with what it watches
---@return table[]
function module:GetGroups()
	local groups = {}
	for _, key in ipairs(self.PRESET_KEYS) do
		local info = PRESETS[key]
		tinsert(groups, {
			key = key,
			preset = true,
			db = self.db[key],
			label = L[info.label],
			unit = info.unit,
			type = info.type,
			onlyMine = info.onlyMine,
			point = info.point,
		})
	end

	for index = 1, self.MAX_CUSTOM do
		local db = self.db.custom[index]
		if db then
			tinsert(groups, {
				key = "custom" .. index,
				index = index,
				db = db,
				label = self:GetCustomGroupName(index),
				unit = db.unit,
				type = db.type,
				onlyMine = db.onlyMine,
				point = { "TOPLEFT", "CENTER", -560, 260 - (index - 1) * 50 },
			})
		end
	end

	return groups
end

function module:GetCustomGroupName(index)
	local db = self.db and self.db.custom[index]
	local name = db and db.name
	if name and name ~= "" then
		return name
	end

	return format(L["Custom Group %d"], index)
end

-------------------------------------------------------------------------------
--  Buttons
-------------------------------------------------------------------------------
local function ApplyFont(fontString, size)
	local db = module.db.font
	local style = db.style or "OUTLINE"
	local shadow = style:find("SHADOW") ~= nil
	style = gsub(style, "SHADOW", "")
	if style == "NONE" then
		style = ""
	end

	fontString:SetFont(F.GetFontPath(db.name), size, style)
	if shadow then
		fontString:SetShadowColor(0, 0, 0, 1)
		fontString:SetShadowOffset(1, -1)
	else
		fontString:SetShadowOffset(0, 0)
	end
end

local function GetCountdownFont()
	if not module.countdownFont then
		module.countdownFont = CreateFont("MER_AuraWatchCountdownFont")
	end
	ApplyFont(module.countdownFont, module.db.font.durationSize)

	return module.countdownFont
end

local function CreateGlow(button)
	local glow = button:CreateTexture(nil, "BACKGROUND", nil, -8)
	glow:SetPoint("TOPLEFT", button, "TOPLEFT", -3, 3)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 3, -3)
	local color = E:ClassColor(E.myclass, true)
	glow:SetColorTexture(color.r, color.g, color.b, 1)
	glow:SetAlpha(0)

	local animation = glow:CreateAnimationGroup()
	animation:SetLooping("BOUNCE")
	local pulse = animation:CreateAnimation("Alpha")
	pulse:SetFromAlpha(0.15)
	pulse:SetToAlpha(0.9)
	pulse:SetDuration(0.5)
	pulse:SetSmoothing("IN_OUT")
	animation:SetScript("OnStop", function()
		glow:SetAlpha(0)
	end)

	return glow, animation
end

local function CreatePandemicHighlight(button, inset)
	local highlight = button:CreateTexture(nil, "OVERLAY", nil, 7)
	highlight:SetInside(inset)
	highlight:SetColorTexture(1, 0.1, 0.1, 0.3)
	highlight:SetBlendMode("ADD")
	highlight:Hide()

	local animation = highlight:CreateAnimationGroup()
	animation:SetLooping("BOUNCE")
	local pulse = animation:CreateAnimation("Alpha")
	pulse:SetFromAlpha(0.4)
	pulse:SetToAlpha(1)
	pulse:SetDuration(0.4)
	pulse:SetSmoothing("IN_OUT")

	return highlight, animation
end

---Styles a button once: aura buttons of an AuraContainer can only be set up
---in their initializer, so every look is applied here.
local function StyleButton(button, group)
	local size = group.db.size
	button:SetSize(size, size)

	local bg = CreateFrame("Frame", nil, button)
	bg:SetAllPoints()
	bg:SetFrameLevel(max(button:GetFrameLevel() - 1, 0))
	bg:SetTemplate(nil, nil, true)
	WS:CreateShadow(bg)
	button.bg = bg

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetInside(bg)
	icon:SetTexCoord(unpack(E.TexCoords))
	button.icon = icon

	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetInside(bg)
	cooldown:SetReverse(true)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown.noCooldownCount = true -- OmniCC
	cooldown.noOCC = true
	button.cooldown = cooldown

	local textFrame = CreateFrame("Frame", nil, button)
	textFrame:SetAllPoints()
	textFrame:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	button.textFrame = textFrame

	local count = textFrame:CreateFontString(nil, "OVERLAY")
	ApplyFont(count, module.db.font.countSize)
	count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, 1)
	count:SetJustifyH("RIGHT")
	button.count = count

	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetInside(bg)
	highlight:SetColorTexture(1, 1, 1, 0.2)

	return bg, icon, cooldown, count
end

-- Aura buttons, created and filled by the AuraContainer
local function InitializeAuraButton(button, group)
	local bg, icon, cooldown, count = StyleButton(button, group)
	local db = group.db

	button:EnableMouse(module.db.tooltip)
	if button.SetTooltipAnchorPoint then
		button:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT", 0, 0)
	end
	if button.SetHideTooltipInCombat then
		button:SetHideTooltipInCombat(false)
	end

	button:SetIcon(icon)

	-- The remaining time is drawn by Blizzard, it can be secret in combat
	cooldown:SetHideCountdownNumbers(true)
	button:SetDurationCooldown(cooldown)

	local duration = button.textFrame:CreateFontString(nil, "OVERLAY")
	ApplyFont(duration, module.db.font.durationSize)
	duration:SetPoint("CENTER", button, "CENTER", 0, 0)
	button:SetDurationText(duration)

	if module.countFormatter then
		button:SetApplicationCount(count, { formatter = module.countFormatter })
	else
		button:SetApplicationCount(count)
	end

	if db.glow then
		local _, animation = CreateGlow(button)
		button:AddAuraShownAnimation(animation)
	end

	if db.pandemic and group.type == "DEBUFF" and button.AddPandemicRegion then
		local highlight, animation = CreatePandemicHighlight(button, bg)
		button:AddPandemicRegion(highlight)
		button:AddPandemicActiveAnimation(animation)
	end
end

-- Cooldown and test buttons are our own frames
local function CreateStaticButton(parent, group)
	local button = CreateFrame("Frame", nil, parent)
	local _, _, cooldown = StyleButton(button, group)
	cooldown:SetHideCountdownNumbers(false)
	cooldown:SetCountdownFont("MER_AuraWatchCountdownFont")
	if cooldown.SetMinimumCountdownDuration then
		cooldown:SetMinimumCountdownDuration(0)
	end

	if group.db.glow then
		button.glow, button.glowAnimation = CreateGlow(button)
	end

	button:EnableMouse(module.db.tooltip)
	button:SetScript("OnEnter", function(self)
		if not self.spellID then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		GameTooltip:SetSpellByID(self.spellID)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)

	return button
end

-------------------------------------------------------------------------------
--  Groups
-------------------------------------------------------------------------------
local function GetGroupLength(group, count)
	local size, spacing = group.db.size, group.db.spacing
	count = max(count, 1)
	return count * size + (count - 1) * spacing
end

function module:GetHolder(group)
	local holder = self.holders[group.key]
	if holder then
		return holder
	end

	local name = "MER_AuraWatch_" .. group.key
	holder = CreateFrame("Frame", name, self.display)
	holder:Size(group.db.size)
	local point = group.point
	holder:Point(point[1], E.UIParent, point[2], point[3], point[4])
	holder.buttons = {}
	holder.moverName = name .. "Mover"

	E:CreateMover(
		holder,
		holder.moverName,
		MER.Title .. L["Aura Watch"] .. ": " .. group.label,
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		function()
			local db = E.db.mui.auraWatch
			return not (db and db.enable and self:IsGroupEnabled(group.key, db))
		end,
		"mui,modules,auraWatch"
	)

	self.holders[group.key] = holder
	return holder
end

function module:IsGroupEnabled(key, db)
	db = db or self.db
	local index = tonumber(strmatch(key, "^custom(%d+)$"))
	local groupDB = index and db.custom[index] or db[key]
	return groupDB and groupDB.enable
end

local function ResizeHolder(holder, group, count)
	local direction = DIRECTIONS[group.db.direction] or DIRECTIONS.RIGHT
	local length, size = GetGroupLength(group, count), group.db.size
	local width = direction.x ~= 0 and length or size
	local height = direction.x ~= 0 and size or length

	holder:Size(width, height)
	if holder.mover then
		holder.mover:Size(width, height)
	end
end

local function DisableContainer(holder)
	local container = holder.container
	if container then
		container:SetEnabled(false)
		container:Hide()
		holder.container = nil
	end
	holder.signature = nil
end

local function HideStaticButtons(holder)
	for _, button in ipairs(holder.buttons) do
		button:Hide()
		button.spellID = nil
		if button.glowAnimation then
			button.glowAnimation:Stop()
		end
	end
end

-- Every setting that is baked into the aura buttons, a change needs new ones
local function GetSignature(group, spells)
	local db, font = group.db, module.db.font
	return concat({
		group.unit,
		group.type,
		tostring(group.onlyMine),
		db.size,
		db.spacing,
		db.direction,
		tostring(db.glow),
		tostring(db.pandemic),
		tostring(module.db.tooltip),
		font.name,
		font.style,
		font.durationSize,
		font.countSize,
		concat(spells, ","),
	}, ";")
end

function module:BuildAuraContainer(holder, group, spells)
	local signature = GetSignature(group, spells)
	if holder.container and holder.signature == signature then
		holder.container:Show()
		return
	end

	DisableContainer(holder)

	local direction = DIRECTIONS[group.db.direction] or DIRECTIONS.RIGHT
	local size, spacing = group.db.size, group.db.spacing

	local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	container:SetEnabled(false)
	container:SetPoint(direction.anchor, holder, direction.anchor)
	container:SetFlowLayoutAxis(
		direction.y ~= 0 and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal
	)
	container:SetFlowLayoutAnchorPoint(direction.anchor)
	container:SetFlowLayoutGrowthDirection(
		direction.x < 0 and AnchorUtil.FlowDirection.Left or AnchorUtil.FlowDirection.Right,
		direction.y > 0 and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down
	)
	container:SetFlowLayoutPadding(0, 0, 0, 0)
	container:SetFlowLayoutMaximumLineSize(GetGroupLength(group, #spells))
	container:SetUnit(group.unit)

	local filter = group.type == "DEBUFF" and "HARMFUL" or "HELPFUL"
	if group.onlyMine then
		filter = filter .. "|PLAYER"
	end

	-- One aura group per spell keeps the order of the list
	for index, spellID in ipairs(spells) do
		container:AddAuraGroup("spell" .. spellID, filter, {
			maxFrameCount = 1,
			candidateFilters = { includeSpellIDs = { [spellID] = true } },
			initializeFrame = function(button)
				InitializeAuraButton(button, group)
			end,
			layout = {
				layoutIndex = index,
				elementWidth = size,
				elementHeight = size,
				groupSpacing = spacing,
			},
		})
	end

	container:SetEnabled(true)
	container:UpdateAllAuras()

	holder.container = container
	holder.signature = signature
end

function module:BuildStaticButtons(holder, group, spells, isCooldown)
	local direction = DIRECTIONS[group.db.direction] or DIRECTIONS.RIGHT
	local size, spacing = group.db.size, group.db.spacing
	local signature = GetSignature(group, {})

	-- Looks are applied once, new settings need new buttons
	if holder.staticSignature ~= signature then
		HideStaticButtons(holder)
		holder.buttons = {}
		holder.staticSignature = signature
	end

	for index, spellID in ipairs(spells) do
		local button = holder.buttons[index]
		if not button then
			button = CreateStaticButton(holder, group)
			holder.buttons[index] = button
		end

		if button.spellID ~= spellID then
			button.cooldown:Clear()
		end
		button.spellID = spellID
		button.icon:SetTexture(C_Spell_GetSpellTexture(spellID) or QUESTION_MARK_ICON)

		local offset = (index - 1) * (size + spacing)
		button:ClearAllPoints()
		button:SetPoint(direction.anchor, holder, direction.anchor, direction.x * offset, direction.y * offset)
		button:Show()

		-- Cooldown buttons can't tell when a spell is ready, the glow is for the test only
		if button.glowAnimation and not isCooldown then
			button.glowAnimation:Play()
		end

		if isCooldown then
			tinsert(self.cooldownButtons, button)
		end
	end

	for index = #spells + 1, #holder.buttons do
		holder.buttons[index]:Hide()
		holder.buttons[index].spellID = nil
	end
end

-------------------------------------------------------------------------------
--  Cooldowns
-------------------------------------------------------------------------------
function module:UpdateCooldowns()
	if self.testMode then
		return
	end

	for _, button in ipairs(self.cooldownButtons) do
		local spellID = button.spellID
		if spellID then
			spellID = C_Spell_GetOverrideSpell(spellID) or spellID
			local duration = C_Spell_GetSpellChargeDuration and C_Spell_GetSpellChargeDuration(spellID)
				or C_Spell_GetSpellCooldownDuration(spellID, true)
			if duration then
				button.cooldown:SetCooldownFromDurationObject(duration, true)
			else
				button.cooldown:Clear()
			end
		end
	end
end

local COOLDOWN_EVENTS = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED" }

function module:SetCooldownEvents(enabled)
	for _, event in ipairs(COOLDOWN_EVENTS) do
		if enabled then
			self:RegisterEvent(event, "UpdateCooldowns")
		else
			self:UnregisterEvent(event)
		end
	end
end

-------------------------------------------------------------------------------
--  Update
-------------------------------------------------------------------------------
function module:UpdateGroup(group)
	local holder = self:GetHolder(group)
	local spells = self:GetGroupSpells(group)

	ResizeHolder(holder, group, #spells)
	holder.occupied = #spells > 0

	if #spells == 0 then
		DisableContainer(holder)
		HideStaticButtons(holder)
		return
	end

	holder:Show()
	if self.testMode then
		DisableContainer(holder)
		self:BuildStaticButtons(holder, group, spells, false)
	elseif group.type == "COOLDOWN" then
		DisableContainer(holder)
		self:BuildStaticButtons(holder, group, spells, true)
	else
		HideStaticButtons(holder)
		self:BuildAuraContainer(holder, group, spells)
	end
end

function module:UpdateVisibility()
	if not self.display then
		return
	end

	UnregisterStateDriver(self.display, "visibility")
	if self.testMode then
		self.display:Show()
	elseif self.db.combatOnly then
		RegisterStateDriver(self.display, "visibility", "[petbattle] hide; [combat] show; hide")
	else
		RegisterStateDriver(self.display, "visibility", "[petbattle] hide; show")
	end
end

function module:Refresh()
	if not self.display then
		return
	end

	-- New aura containers are only built out of combat
	if InCombatLockdown() then
		self:RegisterEvent("PLAYER_REGEN_ENABLED", "Refresh")
		return
	end
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")

	wipe(self.cooldownButtons)
	GetCountdownFont()

	local active = {}
	if self.db.enable then
		for _, group in ipairs(self:GetGroups()) do
			if group.db.enable then
				active[group.key] = true
				self:UpdateGroup(group)
				E:EnableMover(self.holders[group.key].moverName)
			end
		end
	end

	for key, holder in pairs(self.holders) do
		if not active[key] then
			DisableContainer(holder)
			HideStaticButtons(holder)
			holder:Hide()
			holder.occupied = false
			E:DisableMover(holder.moverName)
		end
	end

	self:SetCooldownEvents(self.db.enable and next(self.cooldownButtons) ~= nil and not self.testMode)
	self:UpdateCooldowns()
	self:UpdateVisibility()
	self:UpdateBigWigsBars()
end

function module:ToggleTestMode()
	self.testMode = not self.testMode
	if self.testTimer then
		self:CancelTimer(self.testTimer)
		self.testTimer = nil
	end
	if self.testMode then
		self.testTimer = self:ScheduleTimer(function()
			self.testTimer = nil
			if self.testMode then
				self:ToggleTestMode()
			end
		end, 30)
	end

	self:Refresh()
	E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
end

function module:PLAYER_EQUIPMENT_CHANGED(_, slot)
	if slot == INVSLOT_TRINKET1 or slot == INVSLOT_TRINKET2 then
		self:Refresh()
	end
end

function module:SettingsUpdate()
	self.db = E.db.mui.auraWatch
	if not self:IsSupported() then
		return
	end

	if self.db.enable and not self.display then
		self:CreateDisplay()
	end

	self:Refresh()
end

function module:CreateDisplay()
	self.display = CreateFrame("Frame", "MER_AuraWatch", E.UIParent)
	self.display:SetAllPoints()
	self.display:SetFrameStrata("LOW")

	if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum.NumericRuleFormatRounding then
		-- Stack counts are secret in combat, the formatter hides a count of 1
		local formatter = C_StringUtil.CreateNumericRuleFormatter()
		formatter:SetBreakpoints({
			{ threshold = 0, format = "" },
			{ threshold = 2, format = "%d", step = 1, rounding = Enum.NumericRuleFormatRounding.Down },
		})
		self.countFormatter = formatter
	end

	self:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "Refresh")
	self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "Refresh")
end

function module:Initialize()
	self.db = E.db.mui.auraWatch
	self.holders = {}
	self.cooldownButtons = {}

	if not self:IsSupported() or not self.db.enable then
		return
	end

	self:CreateDisplay()
	self:Refresh()
end

function module:ProfileUpdate()
	self:SettingsUpdate()
end

MER:RegisterModule(module:GetName())
