local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Nameplates")
local NP = E:GetModule("NamePlates")

local gmatch = string.gmatch
local hooksecurefunc = hooksecurefunc
local ipairs, pairs = ipairs, pairs
local CreateFrame = CreateFrame

--[[
	Pandemic Highlight

	Your own debuffs on enemy nameplates get a border while they can be refreshed
	without losing duration. Blizzard's aura buttons know that window themselves
	(AddPandemicRegion), they show and hide the border and play its pulse. The
	remaining time can be secret, so nothing here reads it.

	ElvUI runs Auras_UpdateButton for every aura button once when it is created and
	again after an option change, the hook on it covers both. The buttons can't be
	touched while auras are restricted (combat, encounters, keystones, PvP matches),
	a changed setting waits for the end of that.
--]]

local ENEMY_TYPES = {
	ENEMY_NPC = true,
	ENEMY_PLAYER = true,
}

local WAIT_EVENTS = {
	"PLAYER_REGEN_ENABLED",
	"PLAYER_ENTERING_WORLD",
	"ENCOUNTER_END",
}

local function GetDB()
	return E.db.mui.nameplates.pandemic
end

local function IsEnemyDebuffs(container)
	return container.isNameplate and container.auraType == "debuffs" and ENEMY_TYPES[container.nameplateType]
end

-- Only groups with your own debuffs, the window of somebody else's is of no use.
-- The container has the current filter, button.filter keeps the one from its creation.
local function ShowsOwnAuras(container, button)
	local data = container.filters and container.filters[button.key]
	local filter = data and data.filter
	if not filter then
		return false
	end

	for token in gmatch(filter, "[^|%s]+") do
		if token == "PLAYER" then
			return true
		end
	end

	return false
end

---Border with a pulse animation, also used by the preview in the options
---@param parent Frame
---@return Frame border with .edges and .pulse
function module:CreatePandemicBorder(parent)
	local border = CreateFrame("Frame", nil, parent)
	border:SetAllPoints(parent)
	border:Hide()

	local edges = {}
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do
		edges[side] = border:CreateTexture(nil, "OVERLAY")
		edges[side]:SetTexture(E.media.blankTex)
	end
	edges.top:SetPoint("TOPLEFT")
	edges.top:SetPoint("TOPRIGHT")
	edges.bottom:SetPoint("BOTTOMLEFT")
	edges.bottom:SetPoint("BOTTOMRIGHT")
	-- Between the other two, overlapping corners would be brighter during the pulse
	edges.left:SetPoint("TOPLEFT", edges.top, "BOTTOMLEFT")
	edges.left:SetPoint("BOTTOMLEFT", edges.bottom, "TOPLEFT")
	edges.right:SetPoint("TOPRIGHT", edges.top, "BOTTOMRIGHT")
	edges.right:SetPoint("BOTTOMRIGHT", edges.bottom, "TOPRIGHT")
	border.edges = edges

	local pulse = border:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local alpha = pulse:CreateAnimation("Alpha")
	alpha:SetFromAlpha(1)
	alpha:SetToAlpha(0.25)
	alpha:SetDuration(0.45)
	alpha:SetSmoothing("IN_OUT")
	border.pulse = pulse

	return border
end

---@param border Frame from module:CreatePandemicBorder
---@param db table settings
function module:StylePandemicBorder(border, db)
	local edges, color, size = border.edges, db.color, db.borderSize
	for _, edge in pairs(edges) do
		edge:SetVertexColor(color.r, color.g, color.b)
	end

	edges.top:SetHeight(size)
	edges.bottom:SetHeight(size)
	edges.left:SetWidth(size)
	edges.right:SetWidth(size)
end

local function Disable(button, border)
	if not border or not border.active then
		return
	end

	button:ClearPandemicRegions()
	button:ClearPandemicActiveAnimations()
	border.pulse:Stop()
	border:Hide()
	border.active, border.pulsing = nil, nil
end

local function ConfigureButton(container, button)
	if not button.AddPandemicRegion then
		return
	end

	local db = GetDB()
	local border = button.MER_PandemicBorder
	if not db.enable or not ShowsOwnAuras(container, button) then
		Disable(button, border)
		return
	end

	if not border then
		border = module:CreatePandemicBorder(button)
		button.MER_PandemicBorder = border

		-- Above the cooldown swipe, below the stack count
		local level = button.cooldown and button.cooldown:GetFrameLevel() or button:GetFrameLevel()
		border:SetFrameLevel(level + 1)
		if button.textFrame then
			button.textFrame:SetFrameLevel(level + 2)
		end
	end

	module:StylePandemicBorder(border, db)

	if not border.active then
		border.active = true
		button:AddPandemicRegion(border)
	end

	if db.pulse and not border.pulsing then
		border.pulsing = true
		button:AddPandemicActiveAnimation(border.pulse)
	elseif not db.pulse and border.pulsing then
		border.pulsing = nil
		button:ClearPandemicActiveAnimations()
		border.pulse:Stop()
	end
end

local waitFrame
local function WaitForUnrestricted()
	if not waitFrame then
		waitFrame = CreateFrame("Frame")
		waitFrame:SetScript("OnEvent", function(self)
			self:UnregisterAllEvents()
			-- The restrictions end shortly after these events
			E:Delay(0.5, module.UpdatePandemic, module)
		end)
	end

	for _, event in ipairs(WAIT_EVENTS) do
		waitFrame:RegisterEvent(event)
	end
end

function module:UpdatePandemic()
	if not module.pandemicHooked or not NP.AuraContainersCreated then
		return
	end

	if E:IsRestrictedAuras() then
		WaitForUnrestricted()
		return
	end

	for container in pairs(NP.AuraContainersCreated) do
		if IsEnemyDebuffs(container) then
			for button in pairs(container.buttons) do
				ConfigureButton(container, button)
			end
		end
	end
end

function module:Pandemic()
	-- Only the clients with Blizzard's aura containers
	if not E.Modern or not E.Auras_UpdateButton then
		return
	end

	hooksecurefunc(E, "Auras_UpdateButton", function(_, container, button)
		if IsEnemyDebuffs(container) then
			ConfigureButton(container, button)
		end
	end)
	module.pandemicHooked = true

	-- Buttons that already existed before the hook
	module:UpdatePandemic()
end
