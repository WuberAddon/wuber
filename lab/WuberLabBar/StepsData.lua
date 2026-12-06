-- 2.6.0 in-game check, written by the coordinating chat 6 Dec 2026 (was STEPS-2.5.1-RUN1; old file: StepsData.lua.bak-before-260)
WuberLabBarSteps = {
	name = "STEPS-2.6.0",
	wuber = "2.6.0",
	rows = {
		{ k = "t", t = "About 15 minutes. Start WoW from fully closed first (new files: /reload is not enough)." },
		{ k = "h", t = "Wuber 2.6.0 release check" },
		{ k = "h", t = "Start (on your Warlock)" },
		{ k = "s", n = 1, t = "No Lua error pop-ups at login. The What's new card shows once: three lines, line 2 is Wuber Eats." },
		{ k = "s", n = 2, t = "Chat /1: go into a city and wait for Trade to join. General stays /1, Trade /2, and no \"blocked from an action\" pop-up." },
		{ k = "h", t = "Drive tab" },
		{ k = "s", n = 3, t = "Status strip: the soul shard picture (still, glowing) then the number. Hover it: \"N soul shards\". The fare sits beside it, or on its own row when long." },
		{ k = "s", n = 4, t = "With a few riders queued: the mouse wheel moves the list one whole row; never half a row cut at the bottom." },
		{ k = "s", n = 5, t = "English rows wrap, not shrink: rank line, caster row and tracker line take two lines; the Leave pill sits higher on its row." },
		{ k = "h", t = "Everywhere" },
		{ k = "s", n = 6, t = "Flat medals, titles and rider levels; the portal marks on the map pins turn slowly anticlockwise." },
		{ k = "s", n = 7, t = "Trips: the trophy button on the Milestones card opens the Trophy shelf; \"Show my week\" opens the week card." },
		{ k = "s", n = 8, t = "Wuber Eats (needs a Mage): Ride screen shows \"Thirsty? A Mage can bring it.\"; a Mage can sign up as a courier and switch Delivering on." },
		{ k = "h", t = "End" },
		{ k = "s", n = 9, t = "Click \"End test\", then log out normally (not Alt-F4) so the game saves the Lab report." },
		{ k = "t", t = "Then tell Claude \"done\", or \"ship it\" if everything passed. Anything wrong: screenshot it to Claude." },
	},
}
