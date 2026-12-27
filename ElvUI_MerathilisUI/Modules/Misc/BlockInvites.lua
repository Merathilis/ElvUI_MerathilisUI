local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

--[[
	Block Group Invites: declines group invites from strangers. Friends, Battle.net friends and
	guild members always get through, the same people as for "Block Join Requests" (Misc.lua) and
	for ElvUI's "Accept Invites".

	After you asked to join a group yourself (unit menu, chat command, Quick Join) every invite gets through
	for a short time, because the leader who invites you may well be a stranger.
	If the inviter cannot be identified, the invite is left alone.
]]

local _G = _G
local format = format
local hooksecurefunc = hooksecurefunc
local next = next

local DeclineGroup = DeclineGroup
local GetTime = GetTime
local IsGuildMember = IsGuildMember
local StaticPopup_Hide = StaticPopup_Hide
local StaticPopupSpecial_Hide = StaticPopupSpecial_Hide

local GetGameAccountInfoByGUID = C_BattleNet.GetGameAccountInfoByGUID
local IsFriend = C_FriendList.IsFriend
local RunNextFrame = RunNextFrame

local REQUEST_WINDOW = 120 -- seconds invites get through after your own join request

local allowUntil = 0
local hooked = false

local function OnJoinRequest()
	allowUntil = GetTime() + REQUEST_WINDOW
end

local function HookJoinRequests()
	if hooked then
		return
	end
	hooked = true

	for _, name in next, { "RequestInviteFromUnit", "ConfirmRequestInviteFromUnit" } do
		if C_PartyInfo[name] then
			hooksecurefunc(C_PartyInfo, name, OnJoinRequest)
		end
	end

	if C_SocialQueue and C_SocialQueue.RequestToJoin then
		hooksecurefunc(C_SocialQueue, "RequestToJoin", OnJoinRequest)
	end
end

-- Runs a frame after the event, so Blizzard has already opened its window. There are three:
-- the plain popup, the one with role selection and the one for groups in Party Sync.
local function Decline()
	DeclineGroup()
	StaticPopup_Hide("PARTY_INVITE")

	if _G.LFGInvitePopup then
		StaticPopupSpecial_Hide(_G.LFGInvitePopup)
	end

	local manager = _G.QuestSessionManager
	local dialog = manager and manager.ConfirmInviteToGroupReceivedDialog
	if dialog and dialog:IsShown() then
		dialog:HideImmediate()
	end
end

function module:PARTY_INVITE_REQUEST(_, name, _, _, _, _, _, _, guid)
	if GetTime() < allowUntil or not E:NotSecretValue(guid) or not guid or guid == "" then
		return
	end

	if GetGameAccountInfoByGUID(guid) or IsFriend(guid) or IsGuildMember(guid) then
		return
	end

	RunNextFrame(Decline)

	if E.db.mui.misc.blockInvites.message and E:NotSecretValue(name) and name then
		F.Print(format(L["Declined a group invite from %s."], format("|Hplayer:%s|h[%s]|h", name, name)))
	end
end

function module:BlockInvites()
	if E.db.mui.misc.blockInvites.enable then
		HookJoinRequests()
		module:RegisterEvent("PARTY_INVITE_REQUEST")
	else
		module:UnregisterEvent("PARTY_INVITE_REQUEST")
	end
end

module:AddCallback("BlockInvites")
