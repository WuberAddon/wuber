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
		{ k = "s", n = 52, t = "Needs your Warlock online and NOT driving, and two other accounts (or the Lab's pretend riders) asking for a summon while no driver is open: the minimap button shows a gold dot, its hover says drivers are wanted, and one toast offers Open up." },
		{ k = "h", t = "From players' reports" },
		-- [09]
		{ k = "s", n = 91, t = "Needs one Warlock account with Advanced mode on and at least one past customer (not in your crew) in Drive -> Customers. Click a customer to open their record, press [Block], and confirm in the block dialog: their record and row show Blocked, the button switches to [Unblock], and they appear in Blocked. Press [Unblock]: Blocked clears on their record and row, and they are removed from Blocked." },
		{ k = "s", n = 92, t = "Needs an open shift watching public chat and a second account posting an unclear request like \"orgrimmar summon?\" in public chat: type /wuber improve. The copy window lists the line with any player names replaced by <name>; /wuber improve clear empties it." },
		{ k = "s", n = 94, t = "Needs an open shift at 50s (Sounds on, big button shown) and a second account riding: have the rider open trade and type 5s, then 50s. One chime plays when 50s is reached and the button says \"Accept 50s from ...\", not at 5s and not a second time." },
		{ k = "s", n = 95, t = "Needs one Warlock account with Advanced mode on and two or more blocked players from different dates in Drive -> Blocked. Open Blocked: the newest blocked player is listed first (any entry with no date last), and typing part of a name in Search by name filters the list to matching players." },
		{ k = "h", t = "The Wuber channel at login" },
		{ k = "s", n = 101, t = "Needs one account driving (open) and a rider on another account. Log the rider out fully and back in (not a reload), then open Ride at once: the open driver is listed within about 20 seconds of logging in, not after a minute and a half. Do it three times; your General and Trade keep /1 and /2 each time." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so WoW saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
