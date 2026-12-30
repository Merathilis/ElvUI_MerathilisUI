local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Theme") ---@class Theme
local LSM = E.Libs.LSM

local pairs = pairs

function module:Toggle(theme, value)
	if not self.Initialized then
		return
	end

	local pf = self.profiles or MER:GetModule("MER_Profiles")
	self.profiles = pf

	if theme == "gradientMode" then
		E.db.mui.themes.gradientMode.enable = value
		E.db.unitframe.colors.healthclass = true
		pf:UpdateProfileForGradient()
		F.Event.TriggerEvent("MER_Theme.DatabaseUpdate")
	elseif theme == "darkMode" then
		E.db.mui.themes.gradientMode.enable = false
		E.db.unitframe.colors.healthclass = false
		F.Event.TriggerEvent("MER_Theme.DatabaseUpdate")
	end
end

local function updateCallbackWrapper(self, func, _, ignoreSettings)
	if not ignoreSettings then
		self:SettingsUpdate()
	end
	func()
end

function module:AddFrameToSettingsUpdate(category, frame, func)
	if self.settingsEvents[frame] ~= nil then
		return
	end

	self.settingsEvents[frame] = true
	F.Event.RegisterCallback(
		"MER_Theme.SettingsUpdate." .. category,
		F.Event.GenerateClosure(updateCallbackWrapper, self, func),
		frame
	)
end

function module:UpdateFadeDirection(frame)
	local owner = frame.unitframeType and frame or frame.__owner
	local unitType = frame.unitframeType or (owner and owner.unitframeType)
	local fadeDirection = unitType and self.db.fadeDirection and self.db.fadeDirection[unitType]
	if not fadeDirection then
		fadeDirection = I.Enum.GradientMode.Direction.RIGHT
	end

	frame.fadeMode = I.Enum.GradientMode.Mode[I.Enum.GradientMode.Mode.HORIZONTAL]
	frame.fadeDirection = fadeDirection
end

local function FetchTexture(self, key)
	local textures = self.textureCache
	local path = textures[key]
	if not path then
		path = LSM:Fetch("statusbar", self.db.textures[key])
		textures[key] = path
	end
	return path
end

function module:UpdateStatusBarFrame(frame)
	if not self.isEnabled or not self.db or not self.db.enable then
		return
	end
	if not frame then
		return
	end

	-- Configure Health
	if frame.Health then
		local healthTexture = FetchTexture(self, "health")
		frame.Health:SetStatusBarTexture(healthTexture)
		if frame.Health.bg then
			frame.Health.bg:SetTexture(healthTexture)
		end
		self:UpdateFadeDirection(frame.Health)
		-- A new texture has to be colored again, also on a plain health tick
		self.updateCache[frame.Health] = nil

		if not self:IsHooked(frame.Health, "PostUpdateColor") then
			self:RawHook(frame.Health, "PostUpdateColor", F.Event.GenerateClosure(self.PostUpdateHealthColor, self))
			-- Group frames change their unit, so it is read when the refresh runs
			self:AddFrameToSettingsUpdate("Health", frame.Health, function()
				self:PostUpdateHealthColor(frame.Health, frame.unit)
			end)
		end
		frame.Health.UpdateColor = self.UpdateHealthColor
	end

	-- Configure CastBar
	if frame.Castbar then
		local castTexture = FetchTexture(self, "cast")
		frame.Castbar:SetStatusBarTexture(castTexture)
		if frame.Castbar.bg then
			frame.Castbar.bg:SetTexture(castTexture)
		end
		self:UpdateFadeDirection(frame.Castbar)

		if not self:IsHooked(frame.Castbar, "PostCastStart") then
			self:SecureHook(
				frame.Castbar,
				"PostCastStart",
				F.Event.GenerateClosure(self.PostUpdateCastColor, self, frame.Castbar, false)
			)
			self:SecureHook(
				frame.Castbar,
				"PostCastFail",
				F.Event.GenerateClosure(self.PostUpdateCastColor, self, frame.Castbar, true)
			)
			self:SecureHook(
				frame.Castbar,
				"PostCastInterruptible",
				F.Event.GenerateClosure(self.PostUpdateCastColor, self, frame.Castbar, false)
			)
		end
	end

	-- Configure Power Bar
	if frame.Power then
		local powerTexture = FetchTexture(self, "power")
		frame.Power:SetStatusBarTexture(powerTexture)
		if frame.Power.bg then
			frame.Power.bg:SetTexture(powerTexture)
		end
		self:UpdateFadeDirection(frame.Power)

		if not self:IsHooked(frame.Power, "PostUpdateColor") then
			self:RawHook(frame.Power, "PostUpdateColor", F.Event.GenerateClosure(self.PostUpdatePowerColor, self))
			self:AddFrameToSettingsUpdate("Power", frame.Power, function()
				self:PostUpdatePowerColor(frame.Power, frame.unit)
			end)
		end
	end
end

function module:ConfigureStatusBarFrame(_, frame)
	if frame.Health then
		frame.Health._gradColorFunc = nil
		frame.Health.unitDead = nil
	end

	self:UpdateStatusBarFrame(frame)
end

function module:UpdateStatusBar(_, frame)
	if not self.isEnabled or not self.db or not self.db.enable then
		return
	end
	if not frame then
		return
	end

	local parentFrame = frame:GetParent()
	if not parentFrame then
		return
	end

	self:UpdateStatusBarFrame(parentFrame)
end

function module:UpdateStatusBars()
	for frame in pairs(self.uf.statusbars) do
		if frame then
			self:UpdateStatusBar(nil, frame)
		end
	end
end

-- Needed for gradientMode
function module:ForceSettings()
	local uf = E.db.unitframe
	uf.colors.healthclass = true

	local units = uf.units
	units.player.colorOverride = "USE_DEFAULT"
	units.target.colorOverride = "USE_DEFAULT"
	units.targettarget.colorOverride = "USE_DEFAULT"
	units.focus.colorOverride = "USE_DEFAULT"
	units.raid1.colorOverride = "USE_DEFAULT"
	units.raid2.colorOverride = "USE_DEFAULT"
	units.raid3.colorOverride = "USE_DEFAULT"
	units.party.colorOverride = "USE_DEFAULT"
	units.pet.colorOverride = "USE_DEFAULT"
end

function module:SettingsUpdate()
	-- Clear caches
	self.updateCache = {}
	self.textureCache = {}

	-- Regenerate Colors
	F.Color.GenerateCache()

	-- ForceSettings
	self:ForceSettings()

	-- Refresh fade directions for all registered frames
	for frame in pairs(self.settingsEvents) do
		self:UpdateFadeDirection(frame)
	end
end

function module:TexturesUpdate()
	self.textureCache = {}
	self:UpdateStatusBars()
end

function module:Disable()
	if not self.Initialized then
		return
	end
	if not self:IsHooked(self.uf, "Configure_HealthBar") then
		return
	end

	self:UnhookAll()

	-- Hand the health color back to oUF
	for frame in pairs(self.settingsEvents) do
		if frame.UpdateColor == self.UpdateHealthColor then
			frame.UpdateColor = nil
		end
		self:HideSecretClassShade(frame)
	end

	self.uf:Update_AllFrames()
end

function module:Enable()
	if not self.Initialized then
		return
	end
	if not self.isEnabled or not self.db or not self.db.enable then
		return
	end
	if self:IsHooked(self.uf, "Configure_HealthBar") then
		return
	end

	self:SettingsUpdate()

	self:SecureHook(self.uf, "Configure_HealthBar", "ConfigureStatusBarFrame")
	self:SecureHook(self.uf, "Configure_Castbar", "ConfigureStatusBarFrame")
	self:SecureHook(self.uf, "Configure_Power", "ConfigureStatusBarFrame")

	self:SecureHook(self.uf, "Update_StatusBars", "UpdateStatusBars")
	self:SecureHook(self.uf, "Update_StatusBar", "UpdateStatusBar")

	self.uf:Update_AllFrames()

	-- ElvUI builds frames before plugins load; Configure_* already ran
	self:UpdateStatusBars()
end

function module:DatabaseUpdate()
	self.db = E.db.mui.themes.gradientMode

	local isEnabled = self.db and self.db.enable
	if self.isEnabled == isEnabled then
		-- Still enabled, but the settings can belong to another profile now
		if isEnabled and self:IsHooked(self.uf, "Configure_HealthBar") then
			self:SettingsUpdate()
			self:TexturesUpdate()
		end
		return
	end
	self.isEnabled = isEnabled

	F.Event.ContinueOutOfCombat(function()
		F.Event.ContinueAfterElvUIUpdate(function()
			self:Disable()

			if self.isEnabled then
				if self.uf.Initialized then
					self:Enable()
				else
					self:SecureHook(self.uf, "Initialize", F.Event.GenerateClosure(self.Enable, self))
				end
			end
		end)
	end)
end

function module:Initialize()
	if self.Initialized then
		return
	end

	self.uf = E:GetModule("UnitFrames")

	self.updateCache = {}
	self.textureCache = {}
	self.settingsEvents = {}

	F.Event.RegisterOnceCallback("MER.InitializedSafe", F.Event.GenerateClosure(self.DatabaseUpdate, self))
	F.Event.RegisterCallback("MER.DatabaseUpdate", self.DatabaseUpdate, self)
	F.Event.RegisterCallback("MER_Theme.DatabaseUpdate", self.DatabaseUpdate, self)
	F.Event.RegisterCallback("MER_Theme.SettingsUpdate", self.SettingsUpdate, self)
	F.Event.RegisterCallback("MER_Theme.TexturesUpdate", self.TexturesUpdate, self)

	self.Initialized = true
end

MER:RegisterModule(module:GetName())
