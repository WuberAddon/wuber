-- 2.6.4 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.4",
	wuber = "2.6.4",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, run Auto check on the Lab bar first, then run the steps below." },
		{ k = "h", t = "Lab tools for this test" },
		-- [00b]
		{ k = "s", n = 20, t = "Lab tool: Pretend confirmed summons. Type /lab pioneer 417 to see the Pioneer lines later in this list; /lab pioneer stop ends it. This window only; nothing is saved." },
		{ k = "h", t = "Your first shift" },
		-- [02a]
		{ k = "s", n = 21, t = "On a Warlock that was never paid as a driver: the Drive tab shows Your first shift with five ticks. Open with your crew: the first three are ticked." },
		-- [02b]
		{ k = "s", n = 22, t = "Stay open with no rider for a minute: the line says it can take a while, with how many riders looked in the last 10 minutes." },
		{ k = "h", t = "Pioneer Drivers" },
		-- [04a]
		{ k = "s", n = 41, t = "On a Warlock that has been paid once: set the Lab's pretend confirmed summons to 417. The Drive tab shows the Pioneer Driver line with your count and the places left; its close button hides it." },
		-- [04b]
		{ k = "s", n = 42, t = "Set the Lab's pretend confirmed summons to 419, then take one more confirmed summon (or set 420): the claim card shows; Show my claim shows your name, realm type, count and date." },
		-- [04c]
		{ k = "s", n = 43, t = "On a character in the Pioneer list (or the Lab's pretend list): the console says Pioneer Driver No. N, and Settings shows the Pioneer Drivers as a count with a scrolling box." },
		{ k = "h", t = "Your clicks" },
		-- [05a]
		{ k = "s", n = 51, t = "On a character that has clicked portals before: the Clickers tab says how many." },
		-- [05b]
		{ k = "s", n = 52, t = "Needs two accounts: one opens as a driver with the other as crew. On the crew account, the Stay for the next portal choice is there and can be switched on and off." },
		-- [05c]
		{ k = "s", n = 53, t = "Needs a driver with you as crew: after a shift the helper's card shows your clicks and the suggested share." },
		-- [05d]
		{ k = "s", n = 54, t = "Press I can click; when a second account asks for clickers, one toast offers Click to help." },
		-- [05e]
		{ k = "s", n = 55, t = "On a Warlock with 25 or more clicks that never drove: the Drive tab shows once, You know the job. Start your own service?" },
		{ k = "h", t = "Driver medals" },
		-- [06a]
		{ k = "s", n = 61, t = "On a driver with paid rides: open the Trophy shelf. The Driving row shows the medals you have already earned." },
		-- [06b]
		{ k = "s", n = 62, t = "On a driver with paid rides: the console says how many riders you have brought, and how many tonight." },
		-- [06c]
		{ k = "s", n = 63, t = "Needs a second account as a rider: take one paid ride and whisper thanks from the rider. Earnings shows the thank-you." },
		{ k = "h", t = "Your realm type" },
		-- [07]
		{ k = "s", n = 71, t = "Open Settings: the Realm type row shows the realm type Wuber uses for this character. Only if it says Not known: choose yours, and the Ride tab lists drivers from your own world." },
		{ k = "h", t = "Your Wuber Helper" },
		-- [07h]
		{ k = "s", n = 57, t = "With a Wuber Helper older than 1.0.7: open Settings. Under List me it says, Your Wuber Helper is out of date: wuber.io/helper. Nothing popped up at login." },
		{ k = "h", t = "Leylines (finding drivers)" },
		-- [leylines]
		{ k = "s", n = 81, t = "Needs two accounts on this build (three if you can), in the same city, not grouped and not in one guild. On EVERY account type /lab leylines on (this window only; a /reload goes back to this build's own setting). On account 2, the rider, also type /lab leylines nochannel: it leaves the Wuber channel until a /reload, so drivers can reach it only by whisper." },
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
