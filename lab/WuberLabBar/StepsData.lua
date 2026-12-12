-- 2.6.5 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.5",
	wuber = "2.6.5",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, then run the steps below." },
		{ k = "h", t = "Payment chime (optional until tonight)" },
		{ k = "s", n = 1, t = "Needs an open shift at 50s (Sounds on, big button shown) and a second account riding (skip if you only have one account open): have the rider open trade and type 5s, then 50s. One chime plays when 50s is reached and the button says \"Accept 50s from ...\", not at 5s and not a second time." },
		{ k = "h", t = "The Wuber channel at login" },
		{ k = "s", n = 2, t = "Needs one account driving (open) and a rider on another account. Log the rider out fully and back in (not a reload), then open Ride at once: the open driver is listed within about 20 seconds of logging in, not after a minute and a half. Do it three times; your General and Trade keep /1 and /2 each time." },
		{ k = "h", t = "Quick UI checks" },
		{ k = "s", n = 3, t = "Out of combat, open Settings -> Window: switch Window height from Normal to Tall, check that lists show more rows, then switch back to Normal." },
		{ k = "s", n = 4, t = "On the Ride tab, open More: check that the \"Pin a bounty\" text lines up with the two buttons under it." },
		{ k = "s", n = 5, t = "On your Warlock (Advanced mode on), open Drive -> Customers: issue a ride coupon to an alt, check it appears, then remove it." },
		{ k = "h", t = "Auto round and photo tour" },
		{ k = "s", n = 6, t = "Needs an English game client (not in a fight, not during a ride, not while open as a driver): Press Auto round on the Lab bar (it runs every automated 2.6.5 check and the whole photo tour, 10 to 15 minutes on an English game; mouse and keys are safe to touch) and wait for 'Auto round finished' in chat." },
		{ k = "h", t = "End" },
		{ k = "s", n = 7, t = "When steps 1 to 6 are done: Press End test on the Lab bar and log out normally." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
