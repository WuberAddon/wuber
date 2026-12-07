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
		{ k = "h", t = "Wuber Eats: switches and toasts" },
		-- [11]
		{ k = "h", t = "Wuber Eats: choosing water and food" },
		-- [12]
		{ k = "h", t = "Wuber Eats: the Mage's console" },
		-- [13]
		{ k = "h", t = "Wuber Eats: the trade" },
		-- [14]
		{ k = "h", t = "Scroll of Liminal Passage" },
		-- [16]
		{ k = "s", n = 161, t = "Any character: on the Lab bar open Game facts and press \"Scroll facts\". If it says \"press again\", wait five seconds and press it once more." },
		{ k = "s", n = 162, t = "On a Mage holding a Scroll of Liminal Passage (if you have one): press \"Scroll facts\" again and log out normally." },
		-- [19]
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so the game saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
