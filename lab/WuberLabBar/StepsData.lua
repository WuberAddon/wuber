-- 2.6.1 in-game check. Each 2.6.1 pull request adds its rows below its own marker. The release cut removes empty
-- sections and the marker lines and numbers the steps 1 to N.
WuberLabBarSteps = {
	name = "STEPS-2.6.1",
	wuber = "2.6.1",
	rows = {
		{ k = "t", t = "About 20 minutes. Start WoW from fully closed first, then open Steps on the Lab bar." },
		{ k = "h", t = "Lab facts (any character)" },
		-- [01]
		{ k = "s", n = 11, t = "Any character: on the Lab bar open Game facts and press \"Eats facts\". If it says \"press again\", wait five seconds and press it once more." },
		{ k = "s", n = 12, t = "On a Mage, if you have one: press \"Eats facts\" there too, so the report shows which water and food spells this Mage knows." },
		{ k = "h", t = "Riding and driving" },
		-- [03]
		{ k = "s", n = 31, t = "Needs a second account driving. As the rider, once the driver has sent the summon: the pill at the top no longer says \"Portal opening\"; it agrees with \"The portal is up\"." },
		{ k = "s", n = 32, t = "On your Warlock with a shift open on the Drive tab: type /wuber drive off. The Shift complete card shows, the same as clicking Close." },
		{ k = "s", n = 33, t = "Needs a second account riding. On your Warlock: accept that rider's request and summon them. The Drive page no longer counts them as \"looking for a ride\"." },
		{ k = "h", t = "Your week on Wuber" },
		-- [04]
		{ k = "s", n = 41, t = "On a character that had Wuber rides before 2.6.0: Trips, then \"Show my week\". \"Medals earned\" lists no medal you did not earn this week." },
		{ k = "s", n = 42, t = "Same character: open the Trophy shelf. Medals earned before 2.6.0 say \"Earned.\" without the day you updated." },
		{ k = "s", n = 43, t = "Only if the weekly pop-up showed at this login: open Trips, press \"Show my week\", then \"Got it\". /reload: the pop-up does not come back." },
		{ k = "h", t = "Lab bar" },
		-- [05]
		{ k = "s", n = 51, t = "Any character: type /labbar to hide the bar, take a screenshot, type /labbar again. The bar comes back fully visible." },
		{ k = "s", n = 52, t = "On your Warlock in a fight, with the Wuber window NOT moved this session: the paused button sits on its Drive slot." },
		{ k = "h", t = "Words and tips" },
		-- [10]
		{ k = "s", n = 101, t = "Drive tab -> Driver set-up (shows for a Warlock that has not finished it, or via Crew): pick a non-solo option, click Next to step 2, hover \"Skip for now\". The tip says you can set it up later on the Drive tab." },
		{ k = "s", n = 102, t = "On a character with the first-open tips not yet done (or after Settings > Riding > Replay tips), open Wuber on Ride -> Home with no ride: step 3 \"Pay when you land\" says the driver opens a trade and the fare goes in the gold box." },
		{ k = "s", n = 103, t = "On your Warlock with at least one verified summon this week: Trips, \"Show my week\". The driver line reads \"Verified summons:\" followed by the number." },
		{ k = "h", t = "Wuber Eats: switches and toasts" },
		-- [11]
		{ k = "s", n = 111, t = "Any character: type /wuber eats on. Chat says \"Wuber Eats is on.\"" },
		{ k = "s", n = 112, t = "Settings, the Wuber Eats row: one line under it says what Eats is. Switch it off: the Ride screen card says Eats is off; tap it and Settings opens." },
		{ k = "s", n = 113, t = "On a Mage: Settings, Riding has \"Deliver as a Mage\", even with no conjured water or food in your bags." },
		{ k = "s", n = 114, t = "Needs a second account. On a Mage delivering, when the other account orders: a toast and the bell (if Sound is on) say an order arrived." },
		{ k = "s", n = 115, t = "Same two accounts. As the buyer, close the Wuber window after ordering: a toast says when the Mage accepts or declines." },
		{ k = "h", t = "Wuber Eats: choosing water and food" },
		-- [12]
		{ k = "s", n = 121, t = "Needs a Mage on another account, on 2.6.1, with Delivering on (or judge 121-124 from the Lab Auto check pictures if no Mage is at hand). On a character of the same faction: the Ride screen shows the Eats card (shows while a Mage of your faction delivers, or on a Mage, or with an active order). Open it and pick the Mage." },
		{ k = "s", n = 122, t = "On the order sheet: Water and Food each show one item with \"level N+\" and \"Best for your level\". The level fits your character." },
		{ k = "s", n = 123, t = "Use the Weaker and Stronger buttons on Water: it steps only through water you can use, never above your level, and stops at your best. Use - and + to set the stack count." },
		{ k = "s", n = 124, t = "Order one stack of water. On the Mage's account the offer names that exact water." },
		{ k = "h", t = "Wuber Eats: the Mage's console" },
		-- [13]
		{ k = "s", n = 131, t = "On a Mage signed up as a courier with Delivering on (open Deliver as a Mage on Ride home): the console says \"You can make\" with your best water and food, then one line per water and food in your bags with its own count." },
		{ k = "s", n = 132, t = "Needs a second account ordering from this Mage: the offer shows the buyer's level, each item by name, and how many stacks are ready or still to conjure." },
		{ k = "s", n = 133, t = "Change your fee, and have the buyer order within a minute: the buyer's strip and your offer show the same fee." },
		{ k = "h", t = "Wuber Eats: the trade" },
		-- [14]
		{ k = "s", n = 141, t = "Needs a Mage on another account. With an accepted order and a trade open with that Mage (shows while the order is accepted): order one stack of water. When the Mage puts in the water you ordered, the row ticks on the Mage's console and no warning shows on your card." },
		{ k = "s", n = 142, t = "Same (needs a Mage on another account), but the Mage puts in a different water: no tick, and one line under the fee says to check the trade. Nothing is blocked." },
		{ k = "h", t = "Scroll of Liminal Passage" },
		-- [16]
		{ k = "s", n = 161, t = "Any character: on the Lab bar open Game facts and press \"Scroll facts\". If it says \"press again\", wait five seconds and press it once more." },
		{ k = "s", n = 162, t = "On a Mage holding a Scroll of Liminal Passage (if you have one): press \"Scroll facts\" again and log out normally." },
		-- [19]
		{ k = "s", n = 191, t = "Settings > Scroll Hop: confirm \"Allow Scroll of Liminal Passage hops\" is off by default, hop fee defaults to 50s, and auto-block abusers is on." },
		{ k = "s", n = 192, t = "With a Mage holding a scroll (both resting, both running Wuber): book a Scroll Hop and confirm it shows as a separate route, not a Warlock summon." },
		{ k = "s", n = 193, t = "Abuse test: Mage books a regular summon and casts Scroll of Liminal Passage; confirm driver sees the alert, kicks/blocks on first strike, or asks the hop fee." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so the game saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
