local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Tooltip")

function module:Initialize()
	self:InitializeBuffs()
	self:InitializeAchievement()
	self:InitializeUpgradeTrack()
	self:InitializeMountSource()
	self:InitializePinnedLinks()
end

function module:ProfileUpdate()
	self:UpdateBuffs()
	self:InitializeAchievement()
	self:InitializeUpgradeTrack()
	self:InitializeMountSource()
	self:InitializePinnedLinks()
	self:UpdatePinnedLinks()
end

MER:RegisterModule(module:GetName())
