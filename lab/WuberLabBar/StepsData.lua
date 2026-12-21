-- 2.9.0 Christmas hat test steps. Each step starts with its show precondition read from code.
WuberLabBarSteps = {
	name = "STEPS-2.9.0-XMAS",
	wuber = "2.9.0",
	-- Quick Auto check screens (generate per release with: node lab/tools/quick-scenes.js --emit-lua)
	quick = { "home", "console_open", "a_set_sound" },
	rows = {
		{ k = "t", t = "About 5 minutes. A = your character in the open world (not in combat, not in an instance). B = your second Wuber character standing next to A with friendly nameplates on." },
		{ k = "h", t = "A: Lab switch and your own Santa hat" },
		{ k = "s", n = 1, t = "Show precondition: out of combat, outside an instance, camera zoomed out (zoom >= 0.8), WuberDB.xmasHat ~= false, and either 24-25 Dec or /wuber xmas on. Type /wuber xmas on. Does a clean Santa hat appear over A's head, replacing any founder/VIG crown, Pioneer emblem, or GLOW UP?" },
		{ k = "s", n = 2, t = "Show precondition: same as step 1, plus B is a Wuber player with a visible friendly nameplate. Look at B's nameplate. Does B wear the Santa hat over their head, replacing their badge, crown, Pioneer emblem, and GLOW UP?" },
		{ k = "h", t = "A + B: BALLER shades combo" },
		{ k = "s", n = 3, t = "Show precondition: /wuber xmas on, WuberDB.xmasHat ~= false, BALLER shades active on A or B (WuberDB.ballerShades / ballerOthers ~= false), out of combat, outside an instance. Check the character with BALLER shades. Do the Gold Aviator Shades stay visible with the Santa hat sitting cleanly right above them?" },
		{ k = "h", t = "Settings toggle and turning off" },
		{ k = "s", n = 4, t = "Show precondition: /wuber xmas on, Settings > Sound & effects open. Toggle \"Christmas hat\" off. Do the Santa hats vanish at once and your usual crowns, badges, Pioneer emblems, and GLOW UP come back? Toggle it back on to confirm the hats return." },
		{ k = "s", n = 5, t = "Show precondition: /wuber xmas on on a non-Christmas date. Type /wuber xmas off. Do the Santa hats vanish and normal over-head marks return?" },
		{ k = "t", t = "Then say \"done\". Anything wrong: click Huh on the Lab bar and say which step." },
	},
}
