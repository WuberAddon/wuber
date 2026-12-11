-- 2.6.4 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.4",
	wuber = "2.6.4",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, run Auto check on the Lab bar first, then run the steps below." },
		{ k = "h", t = "Two-account checks" },
		{ k = "s", n = 52, t = "Needs two accounts: one opens as a driver with the other as crew. On the crew account, the Stay for the next portal choice is there and can be switched on and off." },
		{ k = "s", n = 54, t = "Press I can click; when a second account asks for clickers, one toast offers Click to help." },
		{ k = "s", n = 63, t = "Needs a second account as a rider: take one paid ride and whisper thanks from the rider. Earnings shows the thank-you." },
		{ k = "h", t = "Leylines (finding drivers)" },
		{ k = "s", n = 81, t = "Needs two accounts on 2.6.4 (three if possible), in the same city, not grouped and not in one guild. On account 2 (the rider), type /lab leylines nochannel so drivers can reach it only by whisper." },
		{ k = "s", n = 82, t = "Account 1: open as a driver at any place. Account 2: open Wuber as a rider within a minute. The rider sees account 1, and no \"blocked from an action\" pop-up shows on either window." },
		{ k = "s", n = 83, t = "If you have a third account: open it as a driver at the SAME place as account 1. Within about two minutes the rider on account 2 sees both drivers." },
		{ k = "s", n = 84, t = "Leave every window as it is for 10 minutes. Then: the rider still sees the driver(s); no window shows a disconnect, a \"too many messages\" line or any other chat warning. Take a screenshot of each window's chat." },
		{ k = "s", n = 85, t = "Account 2 on the Where to? screen (Advanced off): while account 1 (and 3) is open it never says \"No driver is open right now.\"; within about a minute each open driver's place has a price and Summon me, and See all drivers lists the same drivers." },
		{ k = "s", n = 86, t = "Account 1: change your price five times in one minute, a few seconds apart. Within about 30 seconds account 2 shows the last price, and no window shows a \"too many messages\" line or any other chat warning." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so WoW saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
