local MER = unpack(ElvUI_MerathilisUI)

MER.Changelog[748] = {
	RELEASE_DATE = "TBD",
	FIXES = {
		"[Bags]: Warbound items that the game lists as bind on pickup (e.g. Talebound containers) now get the Warbound marker, and the Warbound / Soulbound search words sort them correctly.",
		"[Buff Reminder]: WoW Forever: Divine Spirit no longer counts warriors and rogues as missing it, and Battle Shout no longer counts hunters.",
		"[HoverCast]: A key bound both on the frame and as a hover binding now uses the frame binding while over the frame and the hover binding again after leaving it. Hover bindings also keep working after a rebuild while the cursor is over a unit.",
		"[Group Finder]: A filter expression that can't be read now names the text you typed instead of an internal token name, a typed pipe character (|) included.",
		"[Group Finder]: The voice filter word now also finds groups that list Discord or another voice mode without voice chat text (patch 12.1.7).",
		"[Mail]: Turning the module off now also removes its inbox hook on the reworked mail window (WoW Forever, and Retail since patch 12.1.7).",
		"[Minimap Buttons]: The mail icon tooltip now lists every known sender when one of the last three is unknown.",
		"[Name Hover]: Quest objectives with a progress bar are also found through the tooltip again when the NPC has no progress value of its own, and the Enemy Forces text next to the name no longer pushes the name off center.",
		"[Profiles]: WoW Forever: Applying the Permoks Account Manager profile no longer throws a Lua error, and it uses its own Forever profile.",
	},
	NEW = {
		"[Armory]: WoW Forever: The character stats use the Armory's own list with Forever's stats (attributes, weapons, modifiers, defense and resistances), the stat picker, the average item level, the socket panel and the gear set panel.",
		"[Buff Reminder]: WoW Forever: Shadow Protection can be tracked as a raid buff. Off by default.",
		"[Auction Favorites]: Shares your auction house favorites between all characters of the account. Optionally keeps the current season's flasks, potions, gems and weapon oils as favorites, and can clear out the consumables of older expansions.",
		"[Bags]: Equipment Set Name option shows the name of the equipment set a piece of gear belongs to on its slot, in the bags and the bank. Off by default.",
		"[Group Finder]: Region Flags option shows the leader's country flag instead of the region tag (NA, DE, FR, ...). Off by default.",
		"[Loot Feed]: Shows what you just got as small cards: items, money, currencies and skill-ups. The same item again counts up on its card, epic loot gets a short shine, and hovering a card shows the item tooltip. By default it sits above the left chat and moves up over party and raid frames shown there, or it can use its own mover. Optional minimum quality, with a test button and preview in the options.",
		"[Name Hover]: Optional crossed swords in front of an NPC's name while it is in combat (on by default), a background with its own color and padding, and a Cursor Anchor with X/Y offsets to choose where the text sits next to the cursor.",
		"[Notification]: Banners at the top of the screen for level ups (with the new spells and dungeons), new zones (with subzone and PvP status, and the city's map art in capitals) and reputation ranks. They replace the game's zone text and level-up toasts, have an adjustable background opacity and test buttons in the options. Can be moved with the ElvUI movers.",
		"[Teleport Prompt]: After joining a Group Finder group for a current season dungeon, a small window offers the dungeon's teleport with one click. It hides when you enter the dungeon, leave the group or enter combat. Can be moved with the ElvUI movers.",
		"[Details Embed]: The embedded Details windows slide out over the screen edge and back in instead of just disappearing, with a colored tab to bring them back. Optionally they slide in when combat starts, slide out a few seconds after it (not while the cursor is over them) and stay shown in instances.",
		"[Blizzard DamageMeter]: The damage meter slides in from the screen edge when the game shows it, and a tab next to it slides it out and back in. Same combat and instance options as the Details embed, the direction follows the nearer screen edge or can be set.",
		"[Bulk Buy]: Shift-click on a vendor item opens a window to buy any amount, also more than one stack, with +1 Stack and Max buttons, the total cost and how much fits in your bags. Expensive purchases and ones paid with items or currencies ask first.",
		"[Unit Frames / Nameplates]: Important Cast Glow puts Blizzard's important cast glow around the castbar of hostile units while they cast a spell the game marks as important. On by default, optionally without the pulse or in your own color.",
		"[Unit Frames / Nameplates]: Interrupt Flash plays Blizzard's interrupt effects on an interrupted cast, a red glow around the castbar that fades out and a short shake of the bar. On unitframes it can also add who interrupted the cast to the castbar text. On by default.",
	},
	IMPROVEMENTS = {
		"[Bags]: The bank shows as many bank and Warband bank tabs as the game allows since patch 12.1.7, instead of a fixed 6 and 5.",
		"[Group Finder]: Filter expressions without a class word, hasbl, hasbr or myclass no longer look up the class of every group member, so the list updates faster.",
		"[Name Hover]: Target, combat state and AFK status now update while you keep hovering the same unit.",
		"[Name Hover]: Level and target of target can be turned on separately for players and NPCs, with new options for class colored player names, reaction colored NPC names, the level color, quest objectives and completed objectives. The Classification option now also hides the Elite / Rare text.",
	},
}
