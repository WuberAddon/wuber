-- 2.6.3 in-game check (tidied: proven/dropped probes, automated /lab auto checks, and duplicates removed).
WuberLabBarSteps = {
	name = "STEPS-2.6.3",
	wuber = "2.6.3",
	rows = {
		{ k = "t", t = "Start WoW from fully closed first, run Auto check on the Lab bar, then work through the manual steps below." },
		{ k = "h", t = "Booking a place" },
		-- [03b] (merged old 31 + 32)
		{ k = "s", n = 1, t = "Needs THREE accounts: a rider in Simple mode (out of combat, no active ride) and two drivers open to the same place. Open Wuber: it asks Where to? with tiles. Pick that place and press Summon me: no driver page opens, Wuber starts asking. On the first driver, do not answer for 20 seconds: the rider sees \"no answer\" and asks the second driver. Accept on the second driver: the ride goes on as usual, and a late group invite from the first driver is ignored." },
		-- [03b] (old 35)
		{ k = "s", n = 2, t = "Needs a rider in combat (hit a monster first) with a driver open to a place: open Wuber, pick that place and press Summon me. Wuber starts asking with the note that no whisper is sent in combat, or tells you to leave combat first. No blocked-action box." },
		-- [03c] (old 33, trimmed to live 2-account decline + pinned bounty)
		{ k = "s", n = 3, t = "Needs TWO accounts: a rider in Simple mode and one open driver who declines. Book that place: the rider sees that nobody could take it, that the wish is pinned, and the bell; on the driver's account the wish shows as a pinned bounty." },
		{ k = "h", t = "For you and Next stop" },
		-- [00b + 04c + 05a] (merged old 40 + 47 + 53)
		{ k = "s", n = 4, t = "Only with Polestar enabled and an open driver in a city or town Wuber lists (another zone, far away): (1) on a 'Fly to' step, open Game facts and press \"Polestar check\" once; (2) on a guide step in that far town, /reload and open Wuber Ride: the For you row offers it as Next stop (on a step in your own zone: no Next stop); (3) with a finished quest handed in at a city or town Wuber lists: the For you row offers that place. Without Polestar, skip this step." },
		-- [04d] (old 48)
		{ k = "s", n = 5, t = "Only with TomTom and Questie enabled (Polestar off, or its TomTom options off) and an open driver in a far town Wuber lists: Ctrl-click a Questie quest pin in that town so TomTom's arrow points there, then open Wuber Ride: the For you row offers that town as Next stop. Remove the waypoint: the chip goes within ten seconds. Without TomTom, skip this step." },
		-- [04f] (old 49)
		{ k = "s", n = 6, t = "Any character, no other addon needed, with an open driver in a far town Wuber lists: open the ZONE map of that town and Ctrl-click it to set the game's own map pin, then open Wuber Ride: the For you row offers that town as Next stop. Remove the pin: the chip goes within ten seconds." },
		-- [04g] (old 50)
		{ k = "s", n = 7, t = "Only with Shortest Path Forever enabled and an open driver in a far town Wuber lists: Shift-click that town on the world map so a journey starts, then open Wuber Ride: the For you row offers that town as Next stop. Cancel the journey: the chip goes within ten seconds. Without Shortest Path Forever, skip this step." },
		-- [04h] (old 56)
		{ k = "s", n = 8, t = "Only with RestedXP Guides enabled (Polestar off) and an open driver in a far city or town Wuber lists: on a guide step in that town, open Wuber Ride: the For you row offers it as Next stop. On a 'fly to' step: no Next stop. Without RestedXP, skip this step." },
		-- [05a + 05b] (merged old 51 + 54)
		{ k = "s", n = 9, t = "Needs an open driver in your Hearthstone's bind city and your Hearthstone on cooldown (use it once): open Wuber Ride: the For you row offers your home with that driver. Hover the Hearthstone in your bags or bar: the tooltip names the driver." },
		-- [05d] (old 55, Guidelime removed)
		{ k = "s", n = 10, t = "Needs Wuber's window closed, out of combat, not in a raid or instance, no active ride, suggestions and flight tips on, and an open driver (within your max gold) in a far town Wuber lists in another zone: set a new target there now (game map pin, Polestar/RestedXP step, TomTom arrow, or Shortest Path journey). A small Wuber card offers the summon; Summon me books it at once, Not now hides it. It never shows in a fight, for your current zone, or for a pin already there at login." },
		{ k = "h", t = "Flights, boats and chat" },
		-- [06a] (old 61)
		{ k = "s", n = 11, t = "Needs flight tips on, no active ride, and an open driver at a place you have NOT discovered by flight: talk to a flight master. The card says you can't fly there yet and names the driver; the flight map marks that place." },
		-- [06b] (old 62 — MUST KEEP)
		{ k = "s", n = 12, t = "Needs flight tips on, out of an instance, no active ride, flight map closed, and an open driver on the far side of a boat or zeppelin crossing you can reach: stand on that dock or tower and wait a few seconds. The Skip the boat / Skip the zeppelin card names the driver." },
		-- [07] (old 70 — MUST KEEP)
		{ k = "s", n = 13, t = "Needs a second account open as a Wuber driver (confirmed in Wuber, not hidden) posting a [Wuber] advert in a public channel, /say or /yell. As a rider out of combat, wait for its [Wuber] line in chat: it ends with [Book]. Click [Book]: Wuber opens that driver's page. Then fight any monster: no error and no blocked-action message." },
		-- [10d] (old 102)
		{ k = "s", n = 14, t = "Needs a second account ready to open as a driver (and no driver open there yet): on the rider, ring the bell on that place, then open the driver there. One toast appears; open a second driver at the same place: no second toast." },
		{ k = "h", t = "Driver tools and feedback" },
		-- [14a + 14d] (old 141 + live Whisper back off check from 145)
		{ k = "s", n = 15, t = "Needs your Warlock open in a city (Advanced mode, Whisper back on) and a second account outside your group: on the second account ask in Trade for a summon to a place you do not serve, then for your own place. The served request's row shows whispered and the other shows no chip; hover each: one line says why. Then click Whisper back off on the small window and ask in Trade for your place again: no whisper is sent. Switch Whisper back back on." },
		-- [14a + 14c] (merged old 142 + 144)
		{ k = "s", n = 16, t = "Needs THREE accounts: your Warlock open, your clicker in its group standing in ANOTHER city, and a third account in that city. (1) On the third account ask in Trade for your Warlock's place: your Warlock whispers them once and its row says whispered. (2) On the Crew page mark each of your two windows as my window on the other; on the third account type a long unclear line in Trade (e.g. anyone doing summons today? need to get to <your place> soon pls): your Warlock's list shows it with heard by and the clicker's name, with no whisper or invite. Switch my window off on one side: the next unclear line stops arriving." },
		-- [14b] (old 143)
		{ k = "s", n = 17, t = "Needs your Warlock open with a rider in the group (mid-ride) and a second account outside it, with /console taintLog 1 set first: the second account asks in Trade for your place (no whispered chip). Press Reply on that row: one whisper arrives, whispered shows and Reply turns grey. Ask again and wait ten seconds: Reply works once more. Start a fight: Reply is grey and its tooltip says why. Say if an error or blocked-action line showed." },
		-- [14d + 17c] (merged old 146 + 49)
		{ k = "s", n = 18, t = "Needs your Warlock open and a second account already in a group with someone else: on the second account type wtb summon in Trade, then click the request on the Warlock to invite. The row turns dim and says already in a group, your next big-button click whispers it nothing, and it disappears after about 30 seconds (do it once more and right-click the dim row: gone at once). Then whisper summon from the grouped account: that one IS told it is already in a group." },
		-- [17c] (old 48)
		{ k = "s", n = 19, t = "Needs your Warlock open with chat watching on and Invite public askers off, and a second account in the same city: type wtb summon in Trade. A sound plays and the request appears on your list. Around 30 seconds age, type it again: the age resets to zero and the sound plays again. Leave it alone: gone about a minute later." },
		-- [17d] (old 50)
		{ k = "s", n = 20, t = "Needs your Warlock open and a second account summoned but not yet paid: from the rider whisper the Warlock how much? The big button offers the price reminder; click it once: the rider gets your price line. Wait 30 seconds, type how much in party chat: same one click, one whisper. Nothing whispered before you clicked." },
		-- [17e] (old 68)
		{ k = "s", n = 21, t = "Needs your Warlock open with room left in the group and a second account to summon: in Settings > Driving check Remove riders after the thanks shows At once, When full (picked) and Off. Pick At once, summon the rider, take payment and click the big button to thank them: the same click removes them from the group. Set it back to When full." },
		-- [17f] (old 67)
		{ k = "s", n = 22, t = "Needs at least one row on your driver list (or rider list): Shift-click a row: a small box opens with the name selected. Press Ctrl+C, click chat and Ctrl+V: the name is there. Press Esc: the box closes and Wuber stays open. Do it once in combat: no blocked-action message." },
		-- [17g] (old 69; supersedes 17b probe 66)
		{ k = "s", n = 23, t = "Needs your Warlock open and a second account in the same city: in Settings > Sound check Zensunim ping is on and Play Wuber sounds on the Master channel is off. Switch Master on and untick Sound Effects in WoW's Sound options (leave Master on). Have the second account type wtb summon in Trade: you hear the ping. Switch Zensunim ping off and ask again a minute later: no ping. Put all three back as they were." },
		-- [17a] (old 53)
		{ k = "s", n = 24, t = "Needs FOUR characters: a Warlock, two clickers, and a rider far away. Summon the rider once with both clickers clicking the portal at almost the same moment. Open Earnings > Crew: the Warlock has 1 cast and EACH clicker has 1 click. With fewer than four characters, skip and say so." },
		-- [16] (old 161)
		{ k = "s", n = 25, t = "Helper nudge: (1) with the WuberHelper addon folder renamed: signal bars red, tip says not installed, toast appears once after a minute; (2) folder back and the Helper running, /reload: bars green, tip says working, no toast." },
		{ k = "h", t = "VIG visual and two-account check" },
		-- [17h] (merged old 56 + 57 + 58 + 60)
		{ k = "s", n = 26, t = "Needs a non-founder character standing still out of combat: (1) press \"VIG test code\" -> gold celebration plays once and a small gold crown stays over your head; (2) press \"VIG party\" -> gold crown drops in with flash, ring, gold coins, level-up fanfare and chat line, gone after ~4s, hover crown shows VIG / Very Important Geezer; (3) turn Reduce motion on in Settings and press \"VIG party\" -> fade only, no drop/burst (turn Reduce motion back off); (4) press \"VIG pop\" -> gold milestone card + gold confetti (no violet/pink/green) + fanfare." },
		-- [17h] (merged old 59 + 63 + 64 + 65)
		{ k = "s", n = 27, t = "Needs a non-founder VIG Warlock (after step 26) and a second account running this build nearby: (1) on the VIG Drive page the rank medal is gold and still (if a badge is picked, See all drivers shows it on gold); (2) on the second account: gold crown turns over the VIG's head, tooltip has \"Very Important Geezer\", See all drivers shows a VIG badge; (3) on the world map: VIG's pin is a gold disc with white spiral and crown (paused -> grey); (4) summon the second account: both screens show a gold portal and gold arrival burst (no violet)." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so the game saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
