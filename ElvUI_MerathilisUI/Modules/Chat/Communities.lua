local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Chat")

local _G = _G
local ipairs, tostring, type = ipairs, tostring, type
local strlower, tsort, wipe = strlower, table.sort, wipe

local C_ChatInfo = C_ChatInfo
local C_Club = C_Club
local Enum = Enum

-------------------------------------------------------------------------------
-- Online members of the player's WoW and Battle.net communities, for the
-- chat sidebar's Communities button. Nothing here runs until the button asks.
--
-- Which communities count is one account-wide list:
-- E.global.mui.chat.communityHidden[clubId] = true leaves a community out.
-- A newly joined community counts until it is unticked. Club ids are unique
-- per account, so the list holds no per-character data.
--
-- Every value from C_Club is checked for secrets before it is compared or
-- kept, and every table before it is indexed. The C_Club calls used here are
-- SecretInChatMessagingLockdown (M+, raid encounters), so while chat is
-- locked down nothing here calls them.
-------------------------------------------------------------------------------
local C = {}
module.Communities = C

local GUILD_TYPE = Enum.ClubType and Enum.ClubType.Guild or 2
local BNET_TYPE = Enum.ClubType and Enum.ClubType.BattleNet or 0

-- In the game and reachable: Online, Away and Busy. OnlineMobile is the
-- mobile app, not the game, so it does not count.
local Presence = Enum.ClubMemberPresence
local ONLINE = {
	[Presence and Presence.Online or 1] = true,
	[Presence and Presence.Away or 4] = true,
	[Presence and Presence.Busy or 5] = true,
}

local function Plain(value)
	if E:IsSecretValue(value) then
		return nil
	end

	return value
end

local function PlainString(value)
	value = Plain(value)
	if type(value) ~= "string" or value == "" then
		return nil
	end

	return value
end

-- A table that can be indexed: not secret, and not one the client keeps
-- from insecure code.
local function Readable(t)
	if E:IsSecretValue(t) or type(t) ~= "table" or E:IsSecretTable(t) then
		return false
	end

	return not _G.canaccesstable or _G.canaccesstable(t)
end

-- Chat messaging lockdown: C_Club answers with secrets, so do not ask.
function C.Locked()
	return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() == true or false
end

function C.Available()
	return C_Club and C_Club.GetSubscribedClubs and C_Club.GetClubMembers and C_Club.GetMemberInfo and true or false
end

-------------------------------------------------------------------------------
-- Which communities count
-------------------------------------------------------------------------------
local function HiddenMap()
	return E.global.mui.chat.communityHidden
end

function C.IsShown(clubId)
	return not HiddenMap()[tostring(clubId)]
end

function C.SetShown(clubId, shown)
	HiddenMap()[tostring(clubId)] = not shown or nil
	module:QueueCommunities()
end

-- The player's communities (the guild left out), sorted by name:
-- { { clubId, name, isBNet }, ... }
function C.List()
	local list = {}
	if not C.Available() or C.Locked() then
		return list
	end

	local clubs = C_Club.GetSubscribedClubs()
	if not Readable(clubs) then
		return list
	end

	for _, info in ipairs(clubs) do
		if Readable(info) then
			local clubId, clubType = Plain(info.clubId), Plain(info.clubType)
			if clubId and clubType ~= GUILD_TYPE then
				list[#list + 1] = {
					clubId = clubId,
					name = PlainString(info.shortName) or PlainString(info.name) or "?",
					isBNet = clubType == BNET_TYPE,
				}
			end
		end
	end

	tsort(list, function(a, b)
		return strlower(a.name) < strlower(b.name)
	end)

	return list
end

-- Values for the options' multiselect, keyed by the club id as a string.
function C.OptionValues()
	local values = {}
	for _, club in ipairs(C.List()) do
		values[tostring(club.clubId)] = club.name
	end

	return values
end

-------------------------------------------------------------------------------
-- Counting
-------------------------------------------------------------------------------
-- The communities the last count covered, by club id as a string: a member
-- event for any other club (the guild, an unticked community) changes
-- nothing that is counted.
local counted = {}

function C.Counted(clubId)
	clubId = Plain(clubId)
	return clubId ~= nil and counted[tostring(clubId)] == true
end

-- How many different people are online across the counted communities, or
-- nil in chat lockdown (no answer: the caller keeps the last count).
-- Presence events come about once a second in a busy community, so this
-- reads only self, presence and guid and builds no entries. A member without
-- a guid counts once per community. perClub (optional) gets one
-- { name, online } row per counted community, for the tooltip.
function C.CountOnline(perClub)
	if C.Locked() then
		return nil
	end

	wipe(counted)
	local seen, total = {}, 0

	for _, club in ipairs(C.List()) do
		if C.IsShown(club.clubId) then
			local key = tostring(club.clubId)
			counted[key] = true

			local online = 0
			local members = C_Club.GetClubMembers(club.clubId)
			if Readable(members) then
				for _, memberId in ipairs(members) do
					memberId = Plain(memberId)
					local member = memberId and C_Club.GetMemberInfo(club.clubId, memberId)
					if Readable(member) and Plain(member.isSelf) ~= true and ONLINE[Plain(member.presence)] then
						online = online + 1

						local id = PlainString(member.guid) or (key .. ":" .. memberId)
						if not seen[id] then
							seen[id] = true
							total = total + 1
						end
					end
				end
			end

			if perClub then
				perClub[#perClub + 1] = { name = club.name, online = online }
			end
		end
	end

	return total
end

-- Refused in combat and in chat lockdown: opened from addon code in
-- lockdown, the Communities window's OnShow hands secret club data to
-- C_Club.SetAvatarTexture under our taint.
function C.ToggleFrame()
	if C.Locked() then
		if _G.ERR_CLIENT_LOCKED_OUT then
			_G.UIErrorsFrame:AddMessage(_G.ERR_CLIENT_LOCKED_OUT, 1, 0.1, 0.1, 1)
		end
		return
	end

	if _G.ToggleCommunitiesFrame then
		_G.ToggleCommunitiesFrame()
	elseif _G.ToggleGuildFrame then
		_G.ToggleGuildFrame()
	end
end
