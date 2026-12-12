-- 2.6.5 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.5",
	wuber = "2.6.5",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, run Auto check on the Lab bar first, then run the steps below." },
		{ k = "h", t = "Tonight's goal" },
		{ k = "s", n = 1, t = "Needs one Warlock account (not in an open shift): on Earnings, set tonight's goal to 2g and open a shift. The console shows an empty bar." },
		{ k = "s", n = 2, t = "Needs an open shift with tonight's goal set to 2g and a second account riding: take two paid rides totalling at least 2g. The bar fills; when the goal is met it says Goal reached. Close the shift: the Shift complete card says Goal reached." },
		{ k = "h", t = "Riders' wishes" },
		{ k = "s", n = 3, t = "Needs your Warlock online with its full crew in your group (selling mode, NOT driving, outside combat and instances, Show what riders want on), and two riders (other accounts or the Lab's pretend riders) pinning a wish for the same place. The Warlock gets one note naming the place, with [Open my shift]." },
		{ k = "s", n = 4, t = "Needs your Warlock online and NOT driving (outside combat and instances, Tell me when riders are waiting on), and two other accounts (or the Lab's pretend riders) asking for a summon at a place where no driver is open: the minimap button shows a gold dot, its hover names the place, the Drive tab shows a gold mark, and one toast offers Open up (or See how)." },
		{ k = "h", t = "From players' reports" },
		{ k = "s", n = 5, t = "Needs one Warlock account with Advanced mode on and at least one past customer (not in your crew) in Drive -> Customers. Click a customer to open their record, press [Block], and confirm in the block dialog: their record and row show Blocked, the button switches to [Unblock], and they appear in Blocked. Press [Unblock]: Blocked clears on their record and row, and they are removed from Blocked." },
		{ k = "s", n = 6, t = "Needs an open shift watching public chat and a second account posting an unclear request like \"orgrimmar summon?\" in public chat: type /wuber improve. The copy window lists the line with any player names replaced by <name>; /wuber improve clear empties it." },
		{ k = "s", n = 7, t = "Needs an open shift at 50s (Sounds on, big button shown) and a second account riding: have the rider open trade and type 5s, then 50s. One chime plays when 50s is reached and the button says \"Accept 50s from ...\", not at 5s and not a second time." },
		{ k = "s", n = 8, t = "Needs one Warlock account with Advanced mode on and two or more blocked players from different dates in Drive -> Blocked. Open Blocked: the newest blocked player is listed first (any entry with no date last), and typing part of a name in Search by name filters the list to matching players." },
		{ k = "h", t = "Photo tour" },
		{ k = "s", n = 9, t = "Needs an English game client (not in a fight, not during a ride, not while open as a driver): Press Auto round on the Lab bar (it runs every check and the whole photo tour, 10 to 15 minutes on an English game; mouse and keys are safe to touch) and wait for 'Auto round finished' in chat." },
		{ k = "h", t = "End" },
		{ k = "s", n = 10, t = "When steps 1 to 9 are done: click \"End test\", then log out normally (not Alt-F4) so WoW saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
