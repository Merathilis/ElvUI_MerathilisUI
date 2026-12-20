local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BuffReminder")
local S = MER:GetModule("MER_Skins")

-------------------------------------------------------------------------------
--  Raid Buff Overview (Retail, off by default): one icon per raid buff with
--  how many group members carry it ("18/20") and the members missing it on
--  hover. Independent of the reminder icons.
--
--  Counts are read out of combat only, in combat the row keeps its last counts
--  dimmed (or hides). A buff whose IDs read secret under the aura restriction
--  is left out until the restriction lifts. Offline, dead and out of range
--  members are left out of the totals. Nothing listens while it is off.
--
--  The buff the player can cast is cast by a click on its icon: hovering it out
--  of combat lays a secure button of its own over the icon, so the row itself
--  stays unprotected and can hide or dim in combat.
-------------------------------------------------------------------------------

local _G = _G
local ipairs, next, pairs, pcall, unpack = ipairs, next, pairs, pcall, unpack
local max, format, wipe = math.max, format, wipe

local C_Timer = C_Timer
local CreateFrame = CreateFrame
local GameTooltip = GameTooltip
local GetNumGroupMembers = GetNumGroupMembers
local GetNumSubgroupMembers = GetNumSubgroupMembers
local InCombatLockdown = InCombatLockdown
local IsInGroup = IsInGroup
local IsInRaid = IsInRaid
local RegisterStateDriver = RegisterStateDriver
local UnregisterStateDriver = UnregisterStateDriver
local UnitClass = UnitClass
local UnitExists = UnitExists
local UnitIsConnected = UnitIsConnected
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitIsUnit = UnitIsUnit
local UnitName = UnitName

local C_UnitAuras_GetUnitAuraBySpellID = C_UnitAuras.GetUnitAuraBySpellID

local GAP = 4
local TIP_NAMES = 12
local FROZEN_ALPHA = 0.45
local MOVER = "MER_RaidBuffOverviewMover"

local COLOR_FULL = { r = 0.3, g = 1, b = 0.4 }
local COLOR_PART = { r = 1, g = 0.82, b = 0.2 }
local COLOR_NONE = { r = 1, g = 0.3, b = 0.3 }

local events = CreateFrame("Frame")
local frame, castBtn, castHolder
local icons = {}
local stats = {} -- [buffIndex] = { have, total, caster, missing = { unit, ... } }
local unread = {} -- [buffIndex] = true while the buff's IDs read secret
local states = {} -- [unit] = { [buffIndex] = true / false }, nil = not counted
local classes = {} -- [unit] = class token of a connected member
local found = {} -- [unit] = { [auraInstanceID] = true } for the raid buffs a counted member has
local buffIDs -- [spellID] = true for every raid buff ID, built on first use
local dirty, members = {}, {}
local enabled, active, watching = false, false, false
local flushPending, rosterDirty, frozen, combat, blocked = false, false, false, false, false
local layoutKey

local function GetDB()
	return module.db and module.db.raidOverview
end

local function ClassToken(unit)
	local _, class = UnitClass(unit)
	if class == nil or E:IsSecretValue(class) then
		return nil
	end
	return class
end

-------------------------------------------------------------------------------
--  Reading
-------------------------------------------------------------------------------
local function ReadSecrecy()
	blocked = false
	local restricted = module.AurasRestricted()
	for k, buff in ipairs(module.RAID_BUFFS) do
		local hidden = restricted and not module.AllAurasReadable(buff.buffIDs)
		unread[k] = hidden or nil
		if hidden then
			blocked = true
		end
	end
end

-- Notes the aura instance it found in `seen`, so the UNIT_AURA filter knows
-- its removal; an instance that reads secret marks the unit as opaque, then
-- any removal counts
local function HasAny(unit, ids, seen)
	for i = 1, #ids do
		local ok, aura = pcall(C_UnitAuras_GetUnitAuraBySpellID, unit, ids[i])
		if ok and aura ~= nil then
			local iid = not E:IsSecretValue(aura) and aura.auraInstanceID
			if iid and not E:IsSecretValue(iid) then
				seen[iid] = true
			else
				seen.opaque = true
			end
			return true
		end
	end
	return false
end

-- [spellID] = true for every raid buff ID
local function GetBuffIDs()
	if not buffIDs then
		buffIDs = {}
		for _, buff in ipairs(module.RAID_BUFFS) do
			for _, id in ipairs(buff.buffIDs) do
				buffIDs[id] = true
			end
		end
	end
	return buffIDs
end

-- True when a UNIT_AURA payload can change a count: a raid buff added, or the
-- removal of an instance ReadUnit found. A payload that can't be read counts
-- as a change.
local function AuraRelevant(unit, info)
	if info == nil or E:IsSecretValue(info) then
		return true
	end
	local full = info.isFullUpdate
	if full ~= nil and (E:IsSecretValue(full) or full) then
		return true
	end

	local added = info.addedAuras
	if added ~= nil then
		if E:IsSecretValue(added) then
			return true
		end
		local ids = GetBuffIDs()
		for i = 1, #added do
			local aura = added[i]
			if aura ~= nil and not E:IsSecretValue(aura) then
				local id = aura.spellId
				if id ~= nil and not E:IsSecretValue(id) and ids[id] then
					return true
				end
			end
		end
	end

	local removed = info.removedAuraInstanceIDs
	local seen = found[unit]
	if removed ~= nil and seen and next(seen) then
		if E:IsSecretValue(removed) then
			return true
		elseif seen.opaque and #removed > 0 then
			return true
		end
		for i = 1, #removed do
			local iid = removed[i]
			if iid ~= nil and not E:IsSecretValue(iid) and seen[iid] then
				return true
			end
		end
	end
	return false
end

local function Counted(unit)
	local dead = UnitIsDeadOrGhost(unit)
	if E:IsSecretValue(dead) then
		dead = false
	end
	if dead then
		return false
	end
	-- UnitInRange is false for the player outside a group, the player is always near
	local isPlayer = unit == "player" or UnitIsUnit(unit, "player")
	if isPlayer == true then
		return true
	end
	return module.SafeUnitInRange(unit)
end

local function ReadUnit(unit)
	local state, seen = states[unit], found[unit]
	if seen then
		wipe(seen)
	end
	local online = UnitIsConnected(unit)
	if E:IsSecretValue(online) then
		online = true
	end
	if not (UnitExists(unit) and online) then
		classes[unit] = nil
		if state then
			wipe(state)
		end
		return
	end

	classes[unit] = ClassToken(unit)
	if not state then
		state = {}
		states[unit] = state
	end
	wipe(state)
	if not Counted(unit) then
		return
	end
	if not seen then
		seen = {}
		found[unit] = seen
	end
	for k, buff in ipairs(module.RAID_BUFFS) do
		if not unread[k] and module.UnitBenefits(unit, buff.benefit) then
			state[k] = HasAny(unit, buff.buffIDs, seen)
		end
	end
end

local function CollectUnits()
	wipe(members)
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			members["raid" .. i] = true
		end
	else
		members.player = true
		if IsInGroup() then
			for i = 1, GetNumSubgroupMembers() do
				members["party" .. i] = true
			end
		end
	end
	for unit, state in pairs(states) do
		if not members[unit] then
			wipe(state)
			classes[unit] = nil
			if found[unit] then
				wipe(found[unit])
			end
		end
	end
end

local function Tally()
	for k, buff in ipairs(module.RAID_BUFFS) do
		local s = stats[k]
		if not s then
			s = { missing = {} }
			stats[k] = s
		end
		s.have, s.total, s.caster = 0, 0, false
		wipe(s.missing)
		for unit in pairs(members) do
			if classes[unit] == buff.class then
				s.caster = true
			end
			local v = states[unit] and states[unit][k]
			if v ~= nil then
				s.total = s.total + 1
				if v then
					s.have = s.have + 1
				else
					s.missing[#s.missing + 1] = unit
				end
			end
		end
	end
end

-------------------------------------------------------------------------------
--  Tooltip and click to cast
-------------------------------------------------------------------------------
local function ShowTooltip(self)
	local s = stats[self.index]
	if not s then
		return
	end
	local buff = module.RAID_BUFFS[self.index]
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
	GameTooltip:AddLine(module.SpellName(buff.castSpell, buff.name), 1, 1, 1)
	if not s.caster then
		GameTooltip:AddLine(L["No one in the group can cast this."], 0.6, 0.6, 0.6)
	elseif #s.missing == 0 then
		GameTooltip:AddLine(L["Everyone has it."], 0.3, 1, 0.4)
	else
		GameTooltip:AddLine(L["Missing:"], 1, 0.82, 0.2)
		local shown = 0
		for _, unit in ipairs(s.missing) do
			if shown == TIP_NAMES then
				break
			end
			local name = UnitName(unit)
			if name ~= nil and not E:IsSecretValue(name) then
				local color = classes[unit] and E:ClassColor(classes[unit])
				if color then
					GameTooltip:AddLine(name, color.r, color.g, color.b)
				else
					GameTooltip:AddLine(name, 1, 1, 1)
				end
				shown = shown + 1
			end
		end
		if #s.missing > shown then
			GameTooltip:AddLine(format(L["+%d more"], #s.missing - shown), 0.6, 0.6, 0.6)
		end
	end
	if frozen then
		GameTooltip:AddLine(L["Paused in combat."], 0.6, 0.6, 0.6)
	end
	if self == castBtn then
		GameTooltip:AddLine(L["Click to cast."], 0.6, 0.6, 0.6)
	end
	GameTooltip:Show()
end

-- The holder's visibility driver is registered only while the button shows:
-- a registered driver is evaluated every 0.2 s
local function HideCast()
	if castBtn and castBtn:IsShown() and not InCombatLockdown() then
		castBtn:Hide()
		UnregisterStateDriver(castHolder, "visibility")
	end
end

-- The index of the buff the player can cast, nil when none
local function CastIndex()
	local class = E.myclass
	for k, buff in ipairs(module.RAID_BUFFS) do
		if buff.class == class and module.Known(buff.castSpell) then
			return k
		end
	end
end

local function BuildCast()
	-- Its own holder: hidden in combat by the state driver (registered in
	-- PlaceCast), the row never carries a protected child
	castHolder = CreateFrame("Frame", nil, E.UIParent)
	castHolder:SetFrameStrata("MEDIUM")

	castBtn = CreateFrame("Button", "MER_RaidBuffOverviewCast", castHolder, "SecureActionButtonTemplate")
	castBtn:SetFrameStrata("MEDIUM")
	castBtn:SetFrameLevel(20)
	castBtn:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
	castBtn:SetAttribute("type1", "spell")
	castBtn:SetAttribute("unit1", "player")
	castBtn:Hide()

	local highlight = castBtn:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.12)

	castBtn:SetScript("OnEnter", ShowTooltip)
	castBtn:SetScript("OnLeave", function()
		GameTooltip:Hide()
		HideCast()
	end)
end

-- Lays the cast button over a hovered icon of the player's own buff, in
-- UIParent coordinates, so nothing secure is anchored to the row
local function PlaceCast(b)
	if InCombatLockdown() or frozen or CastIndex() ~= b.index then
		return
	end
	local x, y = b.icon:GetCenter()
	if not x then
		return
	end
	if not castBtn then
		BuildCast()
	end
	local scale = b.icon:GetEffectiveScale() / _G.UIParent:GetEffectiveScale()
	castBtn.index = b.index
	castBtn:SetAttribute("spell1", module.RAID_BUFFS[b.index].castSpell)
	castBtn:SetSize(b.icon:GetWidth() * scale, b.icon:GetHeight() * scale)
	castBtn:ClearAllPoints()
	castBtn:SetPoint("CENTER", _G.UIParent, "BOTTOMLEFT", x * scale, y * scale)
	if not castBtn:IsShown() then
		-- Resolved at once, so the holder shows again after a combat hid it
		RegisterStateDriver(castHolder, "visibility", "[combat] hide; show")
		castBtn:Show()
	end
end

-------------------------------------------------------------------------------
--  Row
-------------------------------------------------------------------------------
local function OnIconEnter(self)
	ShowTooltip(self)
	PlaceCast(self)
end

local function OnIconLeave()
	GameTooltip:Hide()
end

local function CreateIcon(k)
	local b = CreateFrame("Frame", nil, frame)
	b.index = k

	b.icon = CreateFrame("Frame", nil, b)
	b.icon:SetPoint("TOP", b, "TOP", 0, 0)
	b.tex = b.icon:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b.tex:SetTexCoord(unpack(E.TexCoords))
	b.tex:SetTexture(module.Tex(module.RAID_BUFFS[k].castSpell))
	S:CreateBG(b.tex)

	b.count = b.icon:CreateFontString(nil, "OVERLAY")

	b:EnableMouse(true)
	b:SetScript("OnEnter", OnIconEnter)
	b:SetScript("OnLeave", OnIconLeave)
	icons[k] = b
	return b
end

local function Metrics(db)
	local size = db.iconSize
	local fontSize = db.countFont.size
	if db.countPosition == "CENTER" then
		return size, size, size
	end
	return size, size + 10, size + 2 + fontSize
end

local function Style()
	local db = GetDB()
	local size, cellW, cellH = Metrics(db)
	local font = E.LSM:Fetch("font", db.countFont.name)
	local x, y = db.countXOffset, db.countYOffset
	for _, b in pairs(icons) do
		b:SetSize(cellW, cellH)
		b.icon:SetSize(size, size)
		b.count:FontTemplate(font, db.countFont.size, db.countFont.style)
		b.count:ClearAllPoints()
		if db.countPosition == "CENTER" then
			b.count:SetPoint("CENTER", b.icon, "CENTER", x, y)
		else
			b.count:SetPoint("TOP", b.icon, "BOTTOM", x, y - 2)
		end
	end
	layoutKey = nil
end

local function Build()
	if frame then
		return
	end
	frame = CreateFrame("Frame", "MER_RaidBuffOverview", E.UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetSize(200, 40)
	frame:SetPoint("TOP", E.UIParent, "TOP", 0, -200)
	frame:Hide()
	for k = 1, #module.RAID_BUFFS do
		CreateIcon(k)
	end

	E:CreateMover(
		frame,
		MOVER,
		MER.Title .. L["Raid Buff Overview"],
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		nil,
		"mui,modules,buffReminder"
	)
end

local function Render()
	local db = GetDB()
	local _, cellW, cellH = Metrics(db)
	local n, key = 0, ""
	for k, b in pairs(icons) do
		local s = stats[k]
		local show = s and s.total > 0 and not unread[k] and (s.caster or db.showUnavailable)
		if show and db.hideComplete and s.caster and s.have >= s.total then
			show = false
		end
		if show then
			n = n + 1
			key = key .. k .. ","
			b.count:SetText(s.have .. "/" .. s.total)
			if not s.caster then
				b.tex:SetDesaturated(true)
				b:SetAlpha(0.5)
				b.count:SetTextColor(0.6, 0.6, 0.6)
			else
				b.tex:SetDesaturated(false)
				b:SetAlpha(1)
				local c
				if s.have >= s.total then
					c = db.colorFull or COLOR_FULL
				elseif s.have == 0 then
					c = db.colorNone or COLOR_NONE
				else
					c = db.colorPart or COLOR_PART
				end
				b.count:SetTextColor(c.r, c.g, c.b)
			end
		end
		b:SetShown(show and true or false)
	end

	-- Re-placed only when the shown set or the cell size changed
	key = key .. cellW .. "x" .. cellH
	if key ~= layoutKey then
		layoutKey = key
		HideCast()
		local i = 0
		for k = 1, #icons do
			local b = icons[k]
			if b:IsShown() then
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", frame, "TOPLEFT", i * (cellW + GAP), 0)
				i = i + 1
			end
		end
		frame:SetSize(max(1, n) * (cellW + GAP) - GAP, cellH)
	end

	frame:SetAlpha(frozen and FROZEN_ALPHA or 1)
	frame:SetShown(n > 0 and not (frozen and db.hideInCombat))
end

-------------------------------------------------------------------------------
--  Refresh: same-burst events end in one pass, a roster change re-reads every
--  member, aura and range changes only the members they named
-------------------------------------------------------------------------------
local function Flush()
	flushPending = false
	if not active then
		wipe(dirty)
		rosterDirty = false
		return
	end
	local wasFrozen = frozen
	frozen = combat
	if frozen then
		if not wasFrozen then
			Render()
		end
		return
	end

	local wasBlocked = blocked
	ReadSecrecy()
	if rosterDirty or wasFrozen or blocked ~= wasBlocked then
		rosterDirty = false
		wipe(dirty)
		CollectUnits()
		for unit in pairs(members) do
			ReadUnit(unit)
		end
	else
		for unit in pairs(dirty) do
			if members[unit] then
				ReadUnit(unit)
			end
		end
		wipe(dirty)
	end
	Tally()
	Render()
end

local function Schedule()
	if not flushPending then
		flushPending = true
		C_Timer.After(0.2, Flush)
	end
end

local UNIT_EVENTS = { "UNIT_AURA", "UNIT_CONNECTION", "UNIT_IN_RANGE_UPDATE", "UNIT_PHASE" }
local STATE_EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "READY_CHECK", "CHALLENGE_MODE_START" }

local function SetEvents(list, on)
	for _, event in ipairs(list) do
		if on then
			events:RegisterEvent(event)
		else
			events:UnregisterEvent(event)
		end
	end
end

-- Unit events only out of combat, the counts are frozen there anyway
local function Watch(on)
	if on == watching then
		return
	end
	watching = on
	SetEvents(UNIT_EVENTS, on)
end

local function WantActive(db)
	if db.showIn == "ALWAYS" then
		return true
	elseif db.showIn == "RAID" then
		return IsInRaid()
	end
	return IsInGroup()
end

local function SetActive(on)
	if on == active then
		return
	end
	active = on
	if on then
		Build()
		Style()
		SetEvents(STATE_EVENTS, true)
		combat = InCombatLockdown()
		Watch(not combat)
		frozen = true
		rosterDirty = true
		Flush()
	else
		SetEvents(STATE_EVENTS, false)
		Watch(false)
		if frame then
			frame:Hide()
		end
		layoutKey = nil
		HideCast()
	end
end

events:SetScript("OnEvent", function(_, event, unit, info)
	if event == "UNIT_AURA" then
		if members[unit] and AuraRelevant(unit, info) then
			dirty[unit] = true
			Schedule()
		end
	elseif event == "UNIT_IN_RANGE_UPDATE" or event == "UNIT_CONNECTION" or event == "UNIT_PHASE" then
		-- ReadUnit re-reads class, connection and range of the one member
		if members[unit] then
			dirty[unit] = true
			Schedule()
		end
	elseif event == "GROUP_ROSTER_UPDATE" then
		local db = GetDB()
		local want = db and WantActive(db) or false
		if want ~= active then
			SetActive(want)
		elseif active then
			rosterDirty = true
			Schedule()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		combat = true
		Watch(false)
		Flush()
	elseif event == "PLAYER_REGEN_ENABLED" then
		combat = false
		Watch(true)
		HideCast()
		Schedule()
	else -- READY_CHECK, CHALLENGE_MODE_START
		rosterDirty = true
		Schedule()
	end
end)

---Called on load, profile switch and option changes
function module:UpdateRaidOverview()
	if E.Forever then
		return
	end

	local db = GetDB()
	local on = db and db.enable or false
	if on ~= enabled then
		enabled = on
		if on then
			events:RegisterEvent("GROUP_ROSTER_UPDATE")
			-- Created on the first enable, only a later one has to bring it back
			if frame then
				E:EnableMover(MOVER)
			end
		else
			events:UnregisterEvent("GROUP_ROSTER_UPDATE")
			SetActive(false)
			if frame then
				E:DisableMover(MOVER)
			end
			return
		end
	end
	if not on then
		return
	end

	-- The mover is needed even before the row first shows, Unlock Mode places it
	Build()
	if WantActive(db) ~= active then
		SetActive(not active)
	elseif active then
		Style()
		Render()
	end
end
