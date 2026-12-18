local MER = unpack(ElvUI_MerathilisUI)

MER.Changelog[750] = {
	RELEASE_DATE = "TBD",
	FIXES = {
		"[Skins]: BugSack's send bugs popup no longer shows the BugSack icon in its top left corner.",
		"[Vehicle Bar]: The bar no longer shows up without buttons on override bars past the old page limit, such as the one in Founder's Point. It now also picks the action page in the same order as the default UI: vehicle, override, temporary shapeshift, then bonus bar.",
	},
	NEW = {
		"[Skins]: New HandyNotes skin for its add and edit note window (title and note boxes, icon picker, continent checkbox and buttons). Thanks to Skinner for the idea.",
		"[Skins]: New MapNotes skin: the search bar on the world map with its options panel and result list (checkboxes, dropdowns, sliders, buttons, border), the changelog window and the border of the player and mouse coordinates. MapNotes' own transparency settings keep working.",
		"[Skins]: The screenshot sharing window and its sign in browser as well as the Ping System tutorial (opened from the game's settings) are skinned now, ElvUI leaves them unskinned. Thanks to Skinner for the idea.",
		"[Bags]: New Tooltip Currency Counts in the Offline Bank settings, off by default (Retail). Currency tooltips list how much of that currency each of your characters has, with a total. Warband-wide currencies are left out, the character filter of the item counts applies too.",
		"[Bags]: Custom categories can now fill themselves: right-click a custom category in the sidebar and open Rules. Quality, Item Type (with subtype), Bind Type (Bind on Equip or Warbound), Expansion, Minimum and Maximum Item Level and Name Contains can be set, an item goes into the category when it matches every rule set. Items you put into a category yourself stay there, with several matching categories the first one in the sidebar wins.",
		"[Tooltip]: New Pinned Link Tooltips, off by default. Clicking a chat link while another one is open keeps the previous link in its own tooltip next to it, so several items, spells or achievements can be compared. Pinned tooltips can be dragged, closed with their X or all at once with Escape.",
		"[Notification]: New Check your gear notification. Entering a dungeon, raid or other instance while still wearing a fishing pole, fishing hat, Kirin Tor ring or other fun or teleport gear shows a toast, clicking it opens the character window. Thanks to ViksUI for the idea.",
		"[Misc]: New Auctions Total. The Auctions tab of the auction house shows the total value of your auctions next to your gold, sold auctions whose gold is still in the mail separately. Thanks to ViksUI for the idea.",
		"[Options]: ElvUI settings that a MerathilisUI feature takes over are now marked in ElvUI's own options: they are grayed out, carry the MerathilisUI logo and their tooltip says what replaces them. Affected pages show a notice on top with buttons to the MerathilisUI settings and to turn the feature off. This covers the unit frame health, power and cast bar colors of the Gradient Mode, the Chat Sidebar copy and voice buttons and the character item level info the Armory needs. Information > ElvUI Overrides lists all of them.",
	},
	IMPROVEMENTS = {
		"[Bags]: The Junk Marker settings have a new Never Junk list. Items on it are never junk, not even grey ones, and are never sold by Sell Junk or Vendor Grays, even with the Junk Marker off. Add items by ID or by shift-clicking them, and remove them again from the list. Grey items you unmark in mark mode show up there too.",
		"[Skins]: Removed the Clique skin. MerathilisUI's own HoverCast replaces Clique, which cannot run together with it anyway.",
		"[Skins]: The Permoks Account Manager skin now also covers the account picker on the title bar (shown with more than one account), which newer versions build as a game dropdown.",
		"[Skins]: Updated the KeystoneLoot skin for 2.19: the raid picker of the Raids tab uses the ElvUI arrow and the grip of the now resizable window matches the ElvUI colors.",
		"[Skins]: The Pawn skin now also covers the option radio buttons, the Ignore Stat and No Upgrades checkboxes, the item shortcuts of the Compare tab and the Pawn buttons on the inspect and socketing windows.",
		"[Skins]: Reworked the Capping skin. The timer bars and their icons get the MerathilisUI look as soon as a bar starts instead of being checked every frame, Capping's own icon zoom, aspect ratio and detached icon settings are kept, and bars handed back to other addons with timer bars (BigWigs and others) no longer keep the skin.",
		"[Skins]: Updated the WIM skin for WIM 3.20: its pages in the game's Settings panel are skinned now, WIM shows them in a list of its own that the ElvUI skin of the panel never reached (checkboxes, dropdowns, sliders, section headers, search box, pop up rules with their tabs, filter and channel lists, color list, preview and font list), as well as its confirm and copy popups. Leftovers of the old options window that WIM no longer has were removed.",
		"[Skins]: Updated the Global Ignore List skin for its current version: the new Player Notes and Guild Ignore tabs, the blocked messages view, the new buttons and options, its popups and right click menu are skinned now, and the window is skinned however it is opened (Friends window, /gil, minimap or addon compartment button).",
		"[Aura Watch]: Additional Spells of the preset groups always get a spot now. With more than 12 spells in total the last preset spells give way instead of your own, and the options list which ones are left out. Thanks to NDui for the idea.",
		"[Skins]: BugSack has its own full skin now instead of only adding the version bar on top of the WindTools skin: flat bottom buttons with more room for the error text, a framed text area, tabs sized to their labels, a title bar in the WindTools look with a flat search box and ElvUI's letter as send button, and a skinned send bugs popup. The compatibility check asks whether to keep the MerathilisUI or the WindTools BugSack skin when both are turned on.",
		"[Bags]: The offline viewer now follows the Compact display of its window, so saved bags and banks are packed into blocks side by side like the live ones.",
		"[Bags]: Anchor to Nearest Corner has a Bags Corner and a Bank Corner option. Each can name a fixed screen corner the window grows and shrinks toward wherever it stands, instead of the nearest one.",
		"[Misc]: Dialog Keys can now answer more popups, each group off by default: Confirm Popups also covers binding an item on loot, equip or use and replacing an enchant, Death Popups releases your spirit (a ready soulstone or Reincarnation first), accepts resurrections and recovers your corpse, Group Popups accepts invites, summons and the instance lock. With several popups open the top one is answered. The new Craft Key presses Create in an open profession window.",
		"[Buff Reminder]: Reminders are hidden during flight master flights and come back on landing.",
	},
}
