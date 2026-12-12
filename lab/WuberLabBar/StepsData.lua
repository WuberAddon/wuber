-- 2.6.5 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.5",
	wuber = "2.6.5",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, run Auto check on the Lab bar first, then run the steps below." },
		{ k = "h", t = "Tonight's goal" },
		-- [02]
		{ k = "s", n = 21, t = "On your Warlock: set tonight's goal to 2g (Earnings page) and open a shift. The console shows an empty bar." },
		{ k = "s", n = 22, t = "Needs a second account riding: take two paid rides. The bar fills; when the goal is met it says so. Close the shift: the card says the goal was reached." },
		{ k = "h", t = "Riders' wishes" },
		-- [05]
		{ k = "s", n = 51, t = "Needs your Warlock with its crew in your group (online, NOT driving), and two riders (other accounts or the Lab's pretend riders) pinning a wish for the same place. The Warlock gets one note naming the place, with [Open my shift]." },
		{ k = "h", t = "From players' reports" },
		-- [09]
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so WoW saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
