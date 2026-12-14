-- 2.6.5 test build: the whole test is the "Auto test" button (NetFull.lua). Only what an addon cannot do is left.
WuberLabBarSteps = {
	name = "STEPS-2.6.5-AUTOTEST",
	wuber = "2.6.5",
	rows = {
		{ k = "t", t = "About 25 minutes, nearly all of it hands off. A = your Warlock driver, B = your second account as the rider. Every 8 minutes a chime asks for one key tap on each window (stops the AFK logout). The Photo tour runs by itself on A at the end: don't press it." },
		{ k = "h", t = "Auto test" },
		{ k = "s", n = 1, t = "Start WoW fully closed on both, log both in and stand together: same faction, not grouped. A game in English." },
		{ k = "s", n = 2, t = "Press Auto test on the Lab bar on both, then leave them alone. At the chime, tap a key on both windows (a jump is fine). When the screen says TYPE /reload NOW (red text and a horn), type /reload on that window (B twice, then both once to save). No button to press." },
		{ k = "h", t = "Only you can do this (optional)" },
		{ k = "s", n = 3, t = "One paid ride (needs two more players to click the portal, so not with just your two accounts): A opens, B books, takes it and pays (Sounds on: A hears one chime, at the full price only). B opens Ride right after: A is listed within 30 seconds." },
		{ k = "t", t = "Then say \"done\". Every check says PASS or FAIL in chat and is saved. Anything wrong: take a screenshot and say which check." },
	},
}
