local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options
local ChatModule = MER:GetModule("MER_Chat")

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local options = module.options.modules.args

	local function SidebarDB()
		return E.db.mui.chat.sidebar
	end

	local function Update()
		F.Event.TriggerEvent("ChatSidebar.SettingsUpdate")
	end

	local function Disabled()
		return not MER:HasRequirements(I.Requirements.Chat) or not SidebarDB().enable
	end

	local function ChatDB()
		return E.db.mui.chat
	end

	options.chat = {
		type = "group",
		name = module:AddCategorieIcon(L["Chat"], "chat"),
		args = {
			header = {
				order = 0,
				type = "header",
				name = F.cOption(L["Chat"], "orange"),
			},
			sidebar = {
				order = 1,
				type = "group",
				guiInline = true,
				name = L["Chat Sidebar"],
				get = function(info)
					return SidebarDB()[info[#info]]
				end,
				set = function(info, value)
					SidebarDB()[info[#info]] = value
					Update()
				end,
				disabled = Disabled,
				args = {
					requirement = module.RequirementsNotice(I.Requirements.Chat, 0),
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Adds a slim icon bar inside a chat panel with quick access to friends, guild, communities, copy chat and more."],
						image = I.Media.Icons.Categories.chat,
						disabled = function()
							return not MER:HasRequirements(I.Requirements.Chat)
						end,
					}),
					preview = module.PreviewOption(1.5, "MERChatSidebarPreview", "sidebar"),
					spacer = {
						order = 2,
						type = "description",
						name = "",
					},
					layout = {
						order = 3,
						type = "group",
						inline = true,
						name = L["Layout"],
						args = {
							panel = module.Segmented({
								order = 1,
								type = "select",
								name = L["Chat Panel"],
								values = {
									LEFT = L["Left Chat"],
									RIGHT = L["Right Chat"],
								},
							}, { "LEFT", "RIGHT" }),
							side = module.Segmented({
								order = 2,
								type = "select",
								name = L["Side"],
								desc = L["Which edge of the chat panel the sidebar sits on."],
								values = {
									LEFT = L["Left"],
									RIGHT = L["Right"],
								},
							}, { "LEFT", "RIGHT" }),
							attach = module.Segmented({
								order = 3,
								type = "select",
								name = L["Position"],
								desc = L["Inside shares the chat panel and moves the chat text aside, outside places the sidebar as its own block next to the panel."],
								values = {
									INSIDE = L["Inside"],
									OUTSIDE = L["Outside"],
								},
							}, { "INSIDE", "OUTSIDE" }),
							attachSpacing = {
								order = 4,
								type = "range",
								name = L["Distance"],
								min = 0,
								max = 20,
								step = 1,
								disabled = function()
									return Disabled() or SidebarDB().attach ~= "OUTSIDE"
								end,
							},
							visibility = module.Segmented({
								order = 5,
								type = "select",
								name = L["Visibility"],
								values = {
									ALWAYS = L["Always"],
									MOUSEOVER = L["Mouseover"],
								},
							}, { "ALWAYS", "MOUSEOVER" }),
							divider = {
								order = 6,
								type = "toggle",
								name = L["Divider"],
								desc = L["Draws a thin line between the sidebar and the chat text."],
								disabled = function()
									return Disabled() or SidebarDB().attach == "OUTSIDE"
								end,
							},
							width = {
								order = 7,
								type = "range",
								name = L["Width"],
								min = 18,
								max = 60,
								step = 1,
							},
							iconSize = {
								order = 8,
								type = "range",
								name = L["Icon Size"],
								min = 10,
								max = 40,
								step = 1,
							},
							spacing = {
								order = 9,
								type = "range",
								name = L["Spacing"],
								min = 0,
								max = 20,
								step = 1,
							},
							counterFontSize = {
								order = 10,
								type = "range",
								name = L["Counter Font Size"],
								min = 6,
								max = 20,
								step = 1,
							},
						},
					},
					colors = {
						order = 4,
						type = "group",
						inline = true,
						name = L["Colors"],
						args = {
							iconColor = {
								order = 1,
								type = "color",
								name = L["Icon Color"],
								hasAlpha = false,
								get = function(info)
									local db = SidebarDB()[info[#info]]
									local default = P.chat.sidebar[info[#info]]
									return db.r, db.g, db.b, nil, default.r, default.g, default.b, nil
								end,
								set = function(info, r, g, b)
									local db = SidebarDB()[info[#info]]
									db.r, db.g, db.b = r, g, b
									Update()
								end,
							},
							iconAlpha = {
								order = 2,
								type = "range",
								name = L["Icon Alpha"],
								min = 0.1,
								max = 1,
								step = 0.05,
								isPercent = true,
							},
							spacer = {
								order = 3,
								type = "description",
								name = "",
							},
							hoverClassColor = {
								order = 4,
								type = "toggle",
								name = L["Hover Class Color"],
								desc = L["Highlights hovered icons in your class color."],
							},
							hoverColor = {
								order = 5,
								type = "color",
								name = L["Hover Color"],
								hasAlpha = false,
								disabled = function()
									return Disabled() or SidebarDB().hoverClassColor
								end,
								get = function(info)
									local db = SidebarDB()[info[#info]]
									local default = P.chat.sidebar[info[#info]]
									return db.r, db.g, db.b, nil, default.r, default.g, default.b, nil
								end,
								set = function(info, r, g, b)
									local db = SidebarDB()[info[#info]]
									db.r, db.g, db.b = r, g, b
									Update()
								end,
							},
						},
					},
					buttons = {
						order = 5,
						type = "group",
						inline = true,
						name = L["Buttons"],
						get = function(info)
							return SidebarDB().buttons[info[#info]]
						end,
						set = function(info, value)
							SidebarDB().buttons[info[#info]] = value
							Update()
						end,
						args = {
							desc = {
								order = 0,
								type = "description",
								name = L["Buttons that no longer fit the panel height are left out."]
									.. "\n"
									.. L["Shift + drag an icon in the sidebar to change the order."],
							},
							-- Cards with the icon the button has in the sidebar
							friends = module.ToggleCard({
								order = 1,
								name = L["Friends"],
								desc = L["Shows the number of friends online."],
								image = I.Media.Icons.Chat.friends,
							}, 0.5),
							guild = module.ToggleCard({
								order = 2,
								name = L["Guild"],
								desc = L["Shows the number of guild members online."],
								image = I.Media.Icons.Chat.guild,
							}, 0.5),
							durability = module.ToggleCard({
								order = 3,
								name = L["Durability"],
								desc = L["Shows the durability of your most damaged item."],
								image = I.Media.Icons.Chat.durability,
							}, 0.5),
							copy = module.ToggleCard({
								order = 4,
								name = L["Copy Chat"],
								desc = L["Replaces ElvUI's copy button on the chat windows. Right-click opens the chat menu."],
								image = I.Media.Icons.Chat.copy,
							}, 0.5),
							search = module.ToggleCard({
								order = 4.5,
								name = L["Chat Search"],
								desc = L["Opens the chat search for the chat window next to the sidebar."],
								image = I.Media.Icons.Chat.search,
								disabled = function()
									return Disabled() or not ChatDB().search.enable
								end,
							}, 0.5),
							communities = module.ToggleCard({
								order = 2.5,
								name = F.NewFeatureText(L["Communities"]),
								desc = L["Shows the number of members online in your communities."],
								image = I.Media.Icons.Chat.communities,
								hidden = function()
									return not ChatModule.Communities.Available()
								end,
							}, 0.5),
							voice = module.ToggleCard({
								order = 6,
								name = L["Voice / Channels"],
								desc = L["Opens the channel list. Right-click mutes your microphone, middle-click your speakers."],
								image = I.Media.Icons.Chat.voice,
							}, 0.5),
							hideVoiceButtons = module.ToggleCard({
								order = 7,
								name = L["Hide Voice Buttons"],
								desc = L["Hides the voice buttons on the chat panel, the sidebar button takes their place."],
								image = I.Media.Icons.Chat.voiceoff,
								get = function(info)
									return SidebarDB()[info[#info]]
								end,
								set = function(info, value)
									SidebarDB()[info[#info]] = value
									Update()
								end,
								disabled = function()
									return Disabled() or not SidebarDB().buttons.voice
								end,
							}, 0.5),
							settings = module.ToggleCard({
								order = 8,
								name = L["Settings"],
								image = I.Media.Icons.Chat.settings,
							}, 0.5),
							scroll = module.ToggleCard({
								order = 9,
								name = L["Scroll to Bottom"],
								desc = L["Pinned to the bottom of the sidebar, lights up while the chat is scrolled up."],
								image = I.Media.Icons.Chat.scroll,
							}, 0.5),
							durabilityWarning = {
								order = 10,
								type = "range",
								name = L["Durability Warning"],
								desc = L["The durability counter turns red at or below this value."],
								min = 0,
								max = 100,
								step = 1,
								get = function(info)
									return SidebarDB()[info[#info]]
								end,
								set = function(info, value)
									SidebarDB()[info[#info]] = value
									Update()
								end,
								disabled = function()
									return Disabled() or not SidebarDB().buttons.durability
								end,
							},
							shownCommunities = {
								order = 11,
								type = "multiselect",
								name = L["Shown Communities"],
								desc = L["Communities counted by the Communities button. Applies to your whole account."],
								values = function()
									return ChatModule.Communities.OptionValues()
								end,
								get = function(_, key)
									return ChatModule.Communities.IsShown(key)
								end,
								set = function(_, key, value)
									ChatModule.Communities.SetShown(key, value)
								end,
								hidden = function()
									return not ChatModule.Communities.Available() or not SidebarDB().buttons.communities
								end,
								disabled = Disabled,
							},
							resetOrder = module.ResetButton({
								order = 12,
								type = "execute",
								name = L["Reset Order"],
								func = function()
									SidebarDB().order = P.chat.sidebar.order
									Update()
								end,
							}),
						},
					},
				},
			},
			panel = {
				order = 2,
				type = "group",
				guiInline = true,
				name = L["Chat Panels"],
				get = function(info)
					return ChatDB()[info[#info]]
				end,
				set = function(info, value)
					ChatDB()[info[#info]] = value
					MER:GetModule("MER_Chat"):UpdateResizeGrips()
				end,
				disabled = function()
					return not MER:HasRequirements(I.Requirements.Chat)
				end,
				args = {
					lockSize = module.ToggleCard({
						order = 1,
						name = L["Lock Chat Size"],
						desc = L["Hides the resize grip that shows in the corner of a chat panel while hovering it."],
					}, 0.5),
					combatLog = module.ToggleCard({
						order = 2,
						name = L["Combat Log Filters"],
						desc = L["Colors the active combat log filter in your class color and dims the others."],
						get = function()
							return ChatDB().combatLog.enable
						end,
						set = function(_, value)
							ChatDB().combatLog.enable = value
							MER:GetModule("MER_Chat"):UpdateCombatLog()
						end,
					}, 0.5),
					underline = module.ToggleCard({
						order = 3,
						name = L["Active Underline"],
						desc = L["Marks the active tab with a line in your class color."],
						get = function()
							return ChatDB().tabs.underline
						end,
						set = function(_, value)
							ChatDB().tabs.underline = value
							MER:GetModule("MER_Chat"):UpdateTabs()
						end,
					}, 0.5),
				},
			},
			editBox = {
				order = 3,
				type = "group",
				guiInline = true,
				name = L["Edit Box"],
				get = function(info)
					return ChatDB().editBox[info[#info]]
				end,
				set = function(info, value)
					ChatDB().editBox[info[#info]] = value
					MER:GetModule("MER_Chat"):UpdateEditBoxes()
				end,
				disabled = function(info)
					if not MER:HasRequirements(I.Requirements.Chat) then
						return true
					end
					return info[#info] ~= "enable" and not ChatDB().editBox.enable
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Restyles the chat input box."],
					}),
					editBoxPosition = {
						order = 2,
						type = "select",
						name = function()
							return L["Chat EditBox Position"]
						end,
						desc = L["Same setting as in ElvUI's chat options, shown here for convenience."],
						-- ElvUI's own labels only exist once its options are loaded, so
						-- they are looked up when the dropdown is drawn.
						values = function()
							return {
								BELOW_CHAT = L["Below Chat"],
								ABOVE_CHAT = L["Above Chat"],
								BELOW_CHAT_INSIDE = L["Below Chat (Inside)"],
								ABOVE_CHAT_INSIDE = L["Above Chat (Inside)"],
							}
						end,
						get = function()
							return E.db.chat.editBoxPosition
						end,
						set = function(_, value)
							E.db.chat.editBoxPosition = value
							E:GetModule("Chat"):UpdateEditboxAnchors()
						end,
						disabled = function()
							return not MER:HasRequirements(I.Requirements.Chat)
						end,
					},
					style = {
						order = 3,
						type = "toggle",
						name = L["MerathilisUI Style"],
						desc = L["Transparent backdrop with the MerathilisUI stripes and gradient."],
					},
					backdropAlpha = {
						order = 4,
						type = "range",
						name = L["Backdrop Alpha"],
						desc = L["How opaque the edit box backdrop is. ElvUI's own transparency setting is used for everything else."],
						min = 0,
						max = 1,
						step = 0.05,
						isPercent = true,
						disabled = function()
							local db = ChatDB().editBox
							return not MER:HasRequirements(I.Requirements.Chat) or not db.enable or not db.style
						end,
					},
					accent = {
						order = 5,
						type = "toggle",
						name = L["Chat Type Accent"],
						desc = L["A neutral border with a small bar in the color of the current chat type, instead of coloring the whole border."],
					},
					badge = {
						order = 6,
						type = "toggle",
						name = L["Header Badge"],
						desc = L["Shows the chat type prefix (Say, Guild, Whisper to ...) as a colored badge."],
					},
					animation = {
						order = 7,
						type = "toggle",
						name = L["Open Animation"],
						desc = L["Fades the box in when it opens."],
					},
					glow = {
						order = 8,
						type = "toggle",
						name = L["Class Color Glow"],
						desc = L["A glow in your class color around the box while it is open."],
					},
				},
			},
			copyChat = {
				order = 4,
				type = "group",
				guiInline = true,
				name = L["Copy Chat"],
				get = function(info)
					return ChatDB().copyChat[info[#info]]
				end,
				set = function(info, value)
					ChatDB().copyChat[info[#info]] = value
					MER:GetModule("MER_Chat"):UpdateCopyChat()
				end,
				disabled = function(info)
					if not MER:HasRequirements(I.Requirements.Chat) then
						return true
					end
					return info[#info] ~= "enable" and not ChatDB().copyChat.enable
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Opens the chat history in a MerathilisUI window instead of ElvUI's copy frame. Used by the sidebar copy button and ElvUI's copy button on each chat."],
					}),
					colors = {
						order = 2,
						type = "toggle",
						name = L["Colors"],
						desc = L["Keeps the chat colors in the copied text. Turn it off to copy plain text."],
					},
					fontSize = {
						order = 3,
						type = "range",
						name = L["Font Size"],
						min = 8,
						max = 20,
						step = 1,
					},
				},
			},
			search = {
				order = 4.2,
				type = "group",
				guiInline = true,
				name = L["Chat Search"],
				get = function(info)
					return ChatDB().search[info[#info]]
				end,
				set = function(info, value)
					ChatDB().search[info[#info]] = value
					MER:GetModule("MER_Chat"):UpdateChatSearch()
					Update()
				end,
				disabled = function(info)
					if not MER:HasRequirements(I.Requirements.Chat) then
						return true
					end
					return info[#info] ~= "enable" and not ChatDB().search.enable
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Searches the history of a chat window, the newest matches first. Click a match to scroll the chat to it, Enter jumps to the newest one. Opened by the search button in the chat sidebar."],
					}),
					fontSize = {
						order = 2,
						type = "range",
						name = L["Font Size"],
						min = 8,
						max = 20,
						step = 1,
					},
				},
			},
			invite = {
				order = 4.4,
				type = "group",
				guiInline = true,
				name = L["Invite Links"],
				get = function(info)
					return ChatDB().invite[info[#info]]
				end,
				set = function(info, value)
					ChatDB().invite[info[#info]] = value
					MER:GetModule("MER_Chat"):UpdateInvite()
				end,
				disabled = function(info)
					return info[#info] ~= "enable" and not ChatDB().invite.enable
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Turns invite keywords in whispers, guild, say, yell and chat channels into links. A click on the link invites the sender."],
					}),
					keywords = {
						order = 2,
						type = "input",
						name = L["Keywords"],
						desc = L["Comma separated list of words that become an invite link."],
						width = "full",
					},
					altClick = {
						order = 3,
						type = "toggle",
						name = L["Alt-Click Invite"],
						desc = L["Alt-click a player name in the chat to invite that player."],
						width = "full",
					},
				},
			},
			bubbles = {
				order = 5,
				type = "group",
				guiInline = true,
				name = L["Chat Bubbles"],
				get = function(info)
					return ChatDB().bubbles[info[#info]]
				end,
				set = function(info, value)
					ChatDB().bubbles[info[#info]] = value
					MER:GetModule("MER_Chat"):UpdateBubbles()
				end,
				disabled = function(info)
					if E.private.general.chatBubbles == "disabled" then
						return true
					end
					return info[#info] ~= "enable" and not ChatDB().bubbles.enable
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Gives ElvUI's chat bubbles the MerathilisUI look with a pixel perfect border, and styles the speaker's name."],
					}),
					preview = module.PreviewOption(1.5, "MERChatBubblesPreview", "bubbles"),
					elvuiDisabled = {
						order = 2,
						type = "description",
						name = F.cOption(
							L["Needs ElvUI's chat bubble skin, see ElvUI > General > Cosmetic > Chat Bubbles."],
							"orange"
						),
						hidden = function()
							return E.private.general.chatBubbles ~= "disabled"
						end,
					},
					style = {
						order = 3,
						type = "toggle",
						name = L["MerathilisUI Style"],
						desc = L["Transparent backdrop with the MerathilisUI stripes and gradient."],
					},
					shadow = {
						order = 4,
						type = "toggle",
						name = L["Shadow"],
					},
					backdropHint = {
						order = 5,
						type = "description",
						name = L["The backdrop needs one of ElvUI's two backdrop styles, the name settings work with every style."],
						hidden = function()
							local option = E.private.general.chatBubbles
							return option == "backdrop" or option == "backdrop_noborder"
						end,
					},
					name = {
						order = 6,
						type = "group",
						inline = true,
						name = L["Speaker Name"],
						disabled = function()
							local db = ChatDB().bubbles
							return E.private.general.chatBubbles == "disabled"
								or not db.enable
								or not E.private.general.chatBubbleName
						end,
						args = {
							nameHint = {
								order = 0,
								type = "description",
								name = F.cOption(L["Needs ElvUI's Chat Bubble Names option."], "orange"),
								hidden = function()
									return E.private.general.chatBubbleName
								end,
							},
							groupNames = {
								order = 1,
								type = "toggle",
								name = L["Group Chat Names"],
								desc = L["Also names the bubbles of party, raid and instance chat. ElvUI only names say, yell and NPC bubbles."],
							},
							nameGradient = {
								order = 2,
								type = "toggle",
								name = L["Gradient Name"],
								desc = L["Shows the name in a class color gradient, NPCs in yellow."],
							},
							nameJustify = module.Segmented({
								order = 3,
								type = "select",
								name = L["Alignment"],
								values = {
									LEFT = L["Left"],
									CENTER = L["Center"],
									RIGHT = L["Right"],
								},
							}, { "LEFT", "CENTER", "RIGHT" }),
							nameFontSize = {
								order = 4,
								type = "range",
								name = L["Font Size"],
								min = 6,
								max = 24,
								step = 1,
							},
							nameXOffset = {
								order = 5,
								type = "range",
								name = L["X-Offset"],
								min = -50,
								max = 50,
								step = 1,
							},
							nameYOffset = {
								order = 6,
								type = "range",
								name = L["Y-Offset"],
								min = -50,
								max = 50,
								step = 1,
							},
						},
					},
					hideInInstances = {
						order = 7,
						type = "toggle",
						name = L["Hide in Instances"],
						desc = function()
							local text =
								L["Chat bubbles can't be styled inside instances, so Blizzard's own show there. This turns them off while you are in an instance and back on when you leave."]
							local wt = E.private.WT
							if wt and wt.misc and wt.misc.autoToggleChatBubble then
								text = text
									.. "\n\n"
									.. F.cOption(
										L["Not available while WindTools' Auto Toggle Chat Bubble is enabled."],
										"orange"
									)
							end
							return text
						end,
						disabled = function()
							local wt = E.private.WT
							return E.private.general.chatBubbles == "disabled"
								or not ChatDB().bubbles.enable
								or (wt and wt.misc and wt.misc.autoToggleChatBubble)
						end,
					},
				},
			},
		},
	}

	-------------------------------------------------------------------------------
	-- ElvUI options our chat extensions take over are grayed out while they do,
	-- with a hint pointing here instead.
	-------------------------------------------------------------------------------
	local function VoiceButtonsReplaced()
		local db = SidebarDB()
		return MER:HasRequirements(I.Requirements.Chat) and db.enable and db.buttons.voice and db.hideVoiceButtons
	end

	local function VoiceButtonsReason()
		return L["Replaced by the voice button of the MerathilisUI Chat Sidebar."]
	end

	local REPLACED_ELVUI_OPTIONS = {
		{
			path = { "chat", "general", "hideCopyButton" },
			isReplaced = function()
				local db = SidebarDB()
				return MER:HasRequirements(I.Requirements.Chat) and db.enable and db.buttons.copy
			end,
			reason = function()
				return L["Replaced by the copy button of the MerathilisUI Chat Sidebar."]
			end,
			fallbackDisabled = function()
				return not E.Chat.Initialized
			end,
		},
	}

	-- Every option in ElvUI's voice group brings its own disabled state, which
	-- would win over one set on the group, so each one is taken over on its own.
	for _, key in ipairs({
		"hideVoiceButtons",
		"pinVoiceButtons",
		"desaturateVoiceIcons",
		"mouseoverVoicePanel",
		"voicePanelAlpha",
	}) do
		tinsert(REPLACED_ELVUI_OPTIONS, {
			path = { "chat", "general", "voicechatGroup", key },
			isReplaced = VoiceButtonsReplaced,
			reason = VoiceButtonsReason,
			fallbackDisabled = function()
				return not E.Chat.Initialized
			end,
		})
	end

	-- AceConfigRegistry validates option tables against a fixed key list, so the
	-- "already patched" flag lives here instead of on ElvUI's option.
	local patchedOptions = {}

	local function FindElvUIOption(path)
		local option = E.Options.args[path[1]]
		for i = 2, #path do
			option = option and option.args and option.args[path[i]]
		end
		return option
	end

	local function ReplacedHint(entry)
		return F.cOption(entry.reason(), "orange")
	end

	-- After the whole tree is assembled, the ElvUI options exist by then
	module:AddOptionsPostBuild(function()
		for _, entry in ipairs(REPLACED_ELVUI_OPTIONS) do
			local option = FindElvUIOption(entry.path)
			if option and not patchedOptions[option] then
				patchedOptions[option] = true

				local disabled, desc = option.disabled, option.desc
				option.disabled = function(info)
					if entry.isReplaced() then
						return true
					end
					if type(disabled) == "function" then
						return disabled(info)
					elseif disabled ~= nil then
						return disabled
					end
					return entry.fallbackDisabled and entry.fallbackDisabled() or false
				end

				option.desc = function(info)
					local text = type(desc) == "function" and desc(info) or desc
					if not entry.isReplaced() then
						return text
					end
					return text and (text .. "\n\n" .. ReplacedHint(entry)) or ReplacedHint(entry)
				end
			end
		end
	end)

	local chatArgs = options.chat.args
	module.ModuleCard("chatSidebar", chatArgs.sidebar, "enable")
	module.ModuleCard("chatEditBox", chatArgs.editBox, "enable")
	module.ModuleCard("chatCopyChat", chatArgs.copyChat, "enable")
	module.ModuleCard("chatSearch", chatArgs.search, "enable")
	module.ModuleCard("chatInvite", chatArgs.invite, "enable")
	module.ModuleCard("chatBubbles", chatArgs.bubbles, "enable")
end)
