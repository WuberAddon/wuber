-- 2.6.5 in-game check: only what the game cannot check by itself (real second accounts, sounds, a fresh game start).
-- The Auto round now also checks Window height Tall, the Pin a bounty pill, a ride coupon on Customers, General /1 and Trade /2,
-- and the network rows (channel repair, bounces, the outbox burst).
WuberLabBarSteps = {
	name = "STEPS-2.6.5",
	wuber = "2.6.5",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, then run the steps below." },
		{ k = "h", t = "Auto round and photo tour" },
		{ k = "s", n = 1, t = "Needs an English game client, before you open as a driver (not in a fight, not during a ride): Press Auto round on the Lab bar (it runs every automated 2.6.5 check, now also Window height, Pin a bounty, ride coupons, your channel numbers and the network checks, and the whole photo tour, 10 to 15 minutes on an English game; mouse and keys are safe to touch) and wait for 'Auto round finished' in chat." },
		{ k = "h", t = "Two accounts" },
		{ k = "s", n = 2, t = "Needs one account driving (open) and a rider on another account. Log the rider out fully and back in (not a reload), then open Ride at once: the open driver is listed within about 20 seconds of logging in, not after a minute and a half. Do it three times." },
		{ k = "s", n = 3, t = "Same two accounts: the rider takes a ride with that driver and pays. Right after, the rider opens Ride: the same driver is listed again within about 30 seconds." },
		{ k = "s", n = 4, t = "Optional: needs an open shift at 50s (Sounds on, big button shown) and the rider: have the rider open trade and type 5s, then 50s. You hear one chime when 50s is reached, not at 5s and not a second time." },
		{ k = "h", t = "Small hidden channels (optional)" },
		{ k = "s", n = 5, t = "Optional: two accounts of one faction, NOT grouped, both logged in for a minute, the driver open. On each type /lab auto a_net_cycle: both lines say the same world= and the same name= with joined=yes (WuberNet if it still works for your faction on this realm type, else WuberRideH for Horde or WuberRideA for Alliance). Then the rider opens Ride: the driver is listed within about 5 seconds. Nothing about channels appears in chat." },
		{ k = "s", n = 6, t = "Optional: the same two accounts on different layers (they cannot see each other standing in one spot). Rider opens Ride: the driver is still listed within about 30 seconds. Type /lab auto a_net_cycle on both and note whether each says joined=yes." },
		{ k = "s", n = 7, t = "Optional, only if it happens: when a_net_cycle on either account shows a new name in dead=, run it again on both three minutes later: both say the same next name with joined=yes (the walk retries a name for about 2 minutes before it moves). If it shows paused=yes, both say joined=no and Ride still lists the driver (by whisper)." },
		{ k = "h", t = "End" },
		{ k = "s", n = 8, t = "When steps 1 to 4 (and any of 5 to 7 you did) are done: Press End test on the Lab bar and log out normally." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
