-- 2.6.3 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.3",
	wuber = "2.6.3",
	rows = {
		{ k = "t", t = "About 20 minutes. Start WoW from fully closed first, then open Steps on the Lab bar." },
		{ k = "h", t = "Lab facts: where you are heading" },
		-- [00b]
		{ k = "s", n = 40, t = "Only with Polestar and a guide on a step that sends you to another zone by flight or boat (a 'Fly to' step is best): press \"Polestar check\" once. Without Polestar, skip this step." },
		{ k = "s", n = 41, t = "Any character, no addon needed: open the ZONE map of a town in another zone and Ctrl-click the town to put the game's pin on it. Close the map, open Game facts and press \"Heading check\". Then put the pin on the same town on the CONTINENT map and press again. Remove the pin and press once more." },
		{ k = "s", n = 42, t = "Only with TomTom and Questie switched on (Polestar off, or its 'Answer TomTom' and 'Follow TomTom' off): open Game facts first, then Ctrl-click a Questie quest pin in another zone so TomTom's arrow points there, and press \"Heading check\". Remove the waypoint and press again. Then press once in a fight and once right after it. Without TomTom, skip this step." },
		{ k = "s", n = 43, t = "Only with Shortest Path Forever switched on: Shift-click a town on another continent, or one you would fly to, on the world map so a journey starts, press \"Heading check\". Cancel the journey and press again. Without it, skip this step. Say if anything popped up or an error showed." },
		-- [00c]
		{ k = "s", n = 44, t = "Only with RestedXP Guides switched on (Polestar and Guidelime off) and a guide running, a free one is fine. Press \"Guide check\" three times: once on a quest step whose arrow points into ANOTHER zone; once on a 'Fly to' step; and, if you can, once on a step that is on the other continent. Skip steps in RestedXP to reach them. Without RestedXP, skip this step." },
		{ k = "s", n = 45, t = "Only with Guidelime and Questie switched on (Polestar and RestedXP off) and a guide running, with Guidelime's own arrow showing: press \"Guide check\" on a quest step whose arrow points into another zone, and once more on a 'Fly to' step. Without Guidelime, skip this step." },
		{ k = "s", n = 46, t = "Any character with one to three finished quests in the log (one handed in at a capital if you can): press \"Guide check\". Click one finished quest in the quest tracker, press again. Say if anything popped up or an error showed." },
		{ k = "h", t = "Booking a place" },
		-- [02]
		-- [02b]
		-- [03a]
		-- [03b]
		{ k = "s", n = 31, t = "Needs THREE accounts: a rider and two drivers open to the same place. As the rider (Simple mode): open Wuber. It asks Where to? with tiles. Pick that place and press Summon me. No driver page opens: Wuber starts asking." },
		{ k = "s", n = 32, t = "On the first driver's account, do not answer for 20 seconds. The rider's screen says \"no answer\" and asks the second driver. Accept there: the ride goes on as usual, and the first driver's late group invite is not taken as the ride's." },
		{ k = "s", n = 35, t = "In a fight (hit a monster first), open Wuber and press Summon me: Wuber starts asking with the note that no whisper is sent in combat, or tells you to leave combat first. No blocked-action box." },
		-- [03c]
		{ k = "s", n = 33, t = "With only one driver open who declines: the rider sees that nobody could take it, that the wish is pinned, and the bell. Pick a grey tile and press Summon me: it says no driver is open there. Press Cancel during a booking: no further driver is asked. On the driver's account the wish shows as a pinned bounty." },
		-- [03d]
		{ k = "s", n = 34, t = "In Simple mode, open See all drivers and tap a driver: the page shows the price and how to pay, no flight times or sums. Switch Advanced on in Settings: the comparison is back and says each number once." },
		{ k = "h", t = "For you and Next stop" },
		-- [04a]
		-- [04b]
		-- [04c]
		{ k = "s", n = 47, t = "Only with Polestar running a guide step in a city or town Wuber lists, in another zone and far away: /reload, open Wuber Ride: the For you row offers that place as Next stop (after 05a). On a step in the zone you are in: no Next stop." },
		-- [04d]
		{ k = "s", n = 48, t = "Only with TomTom and Questie: Ctrl-click a Questie quest pin in a town Wuber lists, in another zone and far away, so TomTom's arrow points there. Open Wuber Ride: the For you row offers that town as Next stop (after 05a). Remove the waypoint: the chip goes within ten seconds." },
		-- [04e]
		-- [04f]
		{ k = "s", n = 49, t = "Any character, no other addon needed: open the ZONE map of a far town Wuber lists and put the game's own pin on the town (Ctrl-click), open Wuber Ride: the For you row offers that town as Next stop (after 05a). Remove the pin: the chip goes within ten seconds." },
		-- [04g]
		{ k = "s", n = 50, t = "Only with Shortest Path Forever: Shift-click a far town Wuber lists, in another zone, on the world map so a journey starts. Open Wuber Ride: the For you row offers that town as Next stop (after 05a). Cancel the journey: the chip goes within ten seconds." },
		-- [04h]
		{ k = "s", n = 56, t = "Only with RestedXP Guides running a guide whose step is in a city or town Wuber lists, in another zone and far away: open Wuber Ride: the For you row offers that place as Next stop (after 05a). On a 'fly to' step: no Next stop. Without RestedXP, skip this step." },
		-- [04i]
		-- [05a]
		{ k = "s", n = 51, t = "Needs a driver open to your Hearthstone's city, and your Hearthstone on cooldown (use it once). Open Ride home: the For you row offers your home with that driver." },
		{ k = "s", n = 52, t = "With quests in a zone a driver summons to: the For you row shows how many quests and the driver. Click its x: it is gone for today." },
		{ k = "s", n = 53, t = "Only with Polestar and a finished quest handed in at a city or town Wuber lists: the row offers that place. Without Polestar, skip this step." },
		-- [05b]
		{ k = "s", n = 54, t = "Needs a driver open to your Hearthstone's city, and your Hearthstone on cooldown (use it once). Hover the Hearthstone: the tooltip names the driver." },
		-- [05c]
		-- [05d]
		{ k = "s", n = 55, t = "Needs a driver open in a town Wuber lists, in another zone and far from you (your second account can drive), and Wuber's window closed. Then any one of: a Polestar, RestedXP or Guidelime guide step in that town; TomTom's arrow set there by a Questie pin; the game's own map pin there; a Shortest Path journey there. Make the target appear or change now (finish the step, click the pin). A small Wuber card offers the summon; Summon me books it at once. Not now hides it; it never shows in a fight, never for a place in the zone you are in, and never for a pin that was already there when you logged in." },
		{ k = "h", t = "Flights and boats" },
		-- [06a]
		{ k = "s", n = 61, t = "Needs a driver open to a place you have NOT discovered by flight. Talk to a flight master: the card says you can't fly there yet and names the driver; the flight map marks that place." },
		-- [06b]
		{ k = "s", n = 62, t = "Needs a driver open on the far side of a boat or zeppelin you can reach. Stand on that dock or tower and wait a few seconds: the Skip the boat card names the driver." },
		{ k = "h", t = "Book from chat" },
		-- [07]
		{ k = "s", n = 70, t = "Needs a second account driving with adverts on. As a rider, wait for its [Wuber] line in chat: it ends with [Book]. Click it: Wuber opens that driver's page. Then fight any monster: no error and no blocked-action message." },
		{ k = "h", t = "Stay and streak" },
		-- [08a]
		{ k = "s", n = 82, t = "Open and wait ten quiet minutes: a card replaces Waiting for riders with one line about riders asking or the busy hour. The busy-hour line needs a week of your own driving, so you may not see it: the Photo tour shows it." },
		-- [08b]
		{ k = "s", n = 81, t = "On a driver with paid rides on more than one day: the console shows your day streak." },
		-- [08c]
		{ k = "s", n = 83, t = "On a driver with paid rides on more than one day: Earnings shows All time and your best shift, and the weekly card shows the week's gold." },
		{ k = "h", t = "Part-time driving" },
		-- [09a]
		{ k = "s", n = 91, t = "Set the clock beside Open to 15 minutes and open with your crew: the console counts down; at the end Wuber finishes any riders waiting and closes." },
		-- [09b]
		{ k = "s", n = 92, t = "Needs your crew in a group. Start raid summons, then stop them, outside a dungeon and closed: one card offers to open for 15 minutes. Press it: the console counts down from 15." },
		{ k = "h", t = "The empty Ride screen" },
		-- [10a]
		{ k = "s", n = 101, t = "Open Ride when no driver is open: the screen says so, lists places seen earlier with a bell each. Nothing looks bookable. The minimap hover names a place seen earlier." },
		-- [10b]
		{ k = "s", n = 104, t = "With no driver open, have a second account offer a summon in public chat: Ride lists it under 'Not Wuber drivers'." },
		-- [10c]
		{ k = "s", n = 103, t = "With no driver open, open See all drivers: one button, Tell me when a driver opens. Press More: Pin a bounty, Ping drivers and Why can't I see anyone? are there. Under them Wuber asks if you have a Warlock." },
		-- [10d]
		{ k = "s", n = 102, t = "Needs a second account as a driver: ring the bell on a place, then open the driver there. One toast; open a second driver there: no second toast." },
		{ k = "h", t = "Simple first steps" },
		-- [11a]
		{ k = "s", n = 111, t = "Settings, Riding, Tips, Replay: the five tips play from the first. (A fresh install is checked by the Lab's Auto check.)" },
		-- [11b]
		{ k = "s", n = 112, t = "On a Warlock in Simple mode, alone: open the Drive tab twice (close Wuber in between). Both times the card says what it takes and offers to find two clickers; no Closed screen whose Open says no." },
		-- [11c]
		{ k = "s", n = 113, t = "Settings, Riding in Simple mode: no Share drivers or Clickers board rows, but Show sellers heard in chat and Wuber Eats are still there. Turn Advanced on: the two are back, with the values you had." },
		{ k = "h", t = "Driver tools" },
		-- [14a]
		{ k = "s", n = 141, t = "Needs your Warlock open in a city and a second account that is not in your group. On the second account ask in Trade for a summon to a place you do not serve, then for your own place. The served request's row on your Drive tab shows whispered and the other shows no chip; hover each: one line says why." },
		{ k = "s", n = 142, t = "Needs your Warlock, a clicker account in your group standing in ANOTHER city, and a third account in that city. On the third account ask in Trade for a summon to your Warlock's place. Your Warlock whispers them back once and its row says whispered. Say if two whispers arrived or none." },
		-- [14b]
		{ k = "s", n = 143, t = "Needs your Warlock with a rider in the group (mid-ride) and a second account outside it, with /console taintLog 1 set before you start. The second account asks in Trade for your place: its row shows no whispered chip. Press Reply on that row: one whisper arrives, whispered shows and Reply turns grey. Ask again from the second account and wait ten seconds: Reply works once more. Start a fight: Reply is grey and its tooltip says why. Say if an error or a blocked-action line showed." },
		-- [14c]
		{ k = "s", n = 144, t = "Needs your Warlock open, your own clicker account in its group standing in ANOTHER city, and a third account in that city. On the Crew page mark each of your two windows as my window on the other. On the third account type a long unclear line in Trade, for example: anyone doing summons today? need to get to (your place) soon pls. Your Warlock's list shows that line with heard by and the clicker's name, and nobody is whispered or invited by it. Switch my window off on one side: the next line no longer arrives." },
		-- [14d]
		{ k = "s", n = 145, t = "On your Warlock in Advanced mode, open: the Riders line of the Drive tab and the small window both say Whisper back: on. Click it on the small window: both say off, Settings, Driving agrees, and a Trade request for your place from a second account gets no whisper. Click again: on. Say if the small window's buttons moved off the window." },
		{ k = "s", n = 146, t = "Needs a second account that is already in a group with someone else. Click its chat request on your list to invite it: the row says already in a group, and your next big-button click whispers it nothing. Then whisper summon from the grouped account: that one IS told it is already in a group." },
		{ k = "h", t = "Small fixes" },
		-- [15]
		{ k = "s", n = 151, t = "On a Warlock, open Settings and look at Driving: there is no 'Allow Scroll of Liminal Passage hops' switch and no 'Hop fee' box." },
		-- [16]
		{ k = "s", n = 161, t = "Helper nudge: (1) with the WuberHelper addon folder renamed: signal bars red, tip says not installed, toast appears once after a minute; (2) folder back and the Helper running, /reload: bars green, tip says working, no toast." },
		{ k = "h", t = "Driver feedback" },
		-- [17a]
		{ k = "s", n = 53, t = "Needs a Warlock, two clickers and a rider far away. Summon the rider once, with both clickers clicking the portal at almost the same moment. Then open Earnings and look at Crew: the Warlock has 1 cast and EACH clicker has 1 click. With only three characters, skip this step and say so." },
		-- [17b]
		{ k = "s", n = 66, t = "In the game's own sound options untick Sound Effects (leave Master on). Open Game facts and press \"Lead sound\". Say if you heard a sound. Tick Sound Effects again afterwards." },
		-- [17c]
		{ k = "s", n = 48, t = "Warlock open as a driver with chat watching on and Invite public askers off. From a second account in the same city type in Trade: wtb summon. On the Warlock: a sound plays and the request is on your list. When its age shows about 30 seconds, type the same line again: the age goes back to zero and the sound plays again. Then leave it alone: the request is gone about a minute later." },
		{ k = "s", n = 49, t = "Put the second account in a group with any other character. Type wtb summon in Trade again and click the request on the Warlock to invite: the row turns dim and says already in a group. Wait: it is gone about half a minute later. Do it once more and right-click the dim row: gone at once." },
		-- [17d]
		{ k = "s", n = 50, t = "Summon the second account and do not pay yet. From it whisper the Warlock: how much? The big button now offers the reminder; click it once: the second account gets your price line. Wait half a minute, type how much in party chat: the same, one click, one whisper. Nothing was whispered before you clicked." },
		-- [17e]
		{ k = "s", n = 68, t = "On the Warlock open Settings, Driving: Remove riders after the thanks shows At once, When full and Off, with When full picked. Pick At once. Summon one rider with room left in the group, take the payment and click the big button to thank them: the same click takes them out of the group. Set it back to When full." },
		-- [17f]
		{ k = "s", n = 67, t = "Shift-click a row on your driver list: a small box opens with the name selected. Press Ctrl+C, click into the chat line and press Ctrl+V: the name is there. Press Esc: the box closes and Wuber stays open. Do it once in a fight: no message about a blocked action." },
		-- [17g]
		{ k = "s", n = 69, t = "On the Warlock open Settings, Sound: Zensunim ping is on and Play Wuber sounds on the Master channel is off. Switch the Master one on and untick Sound Effects in the game's own sound options. Have the second account type wtb summon in Trade: you hear the ping. Switch Zensunim ping off and have it ask again a minute later: no ping. Then put all three back as they were." },
		-- [17h]
		{ k = "s", n = 56, t = "Stand still out of a fight on a character that is not one of the founder's and press \"VIG test code\": the gold celebration plays once and a small gold crown stays over your head. Open Settings and Wuber's help: nothing there mentions it. Say if an error showed." },
		{ k = "s", n = 57, t = "Stand still out of a fight and press \"VIG party\": a gold crown drops in above the middle of the screen and lands with a flash, a ring and gold coins; \"VIG\" and \"Very Important Geezer\" show in gold under it; you hear the level-up fanfare; chat says you are now a Very Important Geezer. It is gone after about four seconds and a small gold crown stays over your head. Hover that crown: it says VIG and Very Important Geezer. Say if anything looked wrong or an error showed." },
		{ k = "s", n = 58, t = "Switch on Reduce motion in Wuber's Settings and press \"VIG party\" again: the crown and the words fade in and out, nothing drops, bursts or moves. Switch Reduce motion off again." },
		{ k = "s", n = 59, t = "Only with a second account running this build near your VIG character: on the second account, look at the VIG: a gold crown turns over their head. Hover them: the tooltip has a line \"Very Important Geezer\". If the VIG is open as a driver, open See all drivers: their row shows a VIG badge after the name; hover the badge." },
		{ k = "s", n = 60, t = "Press \"VIG pop\": a milestone card pops at the top with a gold round tile and a gold burst of confetti (no violet, pink or green in it), and you hear the fanfare. Say if any of it was not gold or an error showed." },
		{ k = "s", n = 63, t = "Only on a Warlock that is not one of the founder's characters, after the VIG step above: open the Drive page. The medal on your rank card is gold and stands still. If you have picked a badge, open See all drivers while you are open: your picture is that badge on gold." },
		{ k = "s", n = 64, t = "Only with a second account running this build: open the VIG as a driver, then on the second account open the world map. The VIG's pin has a gold disc with the white spiral, turns like the others, is the same size, and has the gold crown above it. Pause the VIG: the pin goes grey like any paused pin." },
		{ k = "s", n = 65, t = "Only with a second account running this build: summon it from the VIG Warlock. Both screens show a gold summoning portal, and the rider lands in a gold burst, not a violet one. Say if anything was violet or an error showed." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so the game saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
