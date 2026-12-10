-- 2.6.3 in-game check (plain English, no-addon steps first, optional addon & 3+ account checks clearly grouped).
WuberLabBarSteps = {
	name = "STEPS-2.6.3",
	wuber = "2.6.3",
	rows = {
		{ k = "t", t = "Start WoW from fully closed, run Auto check on the Lab bar first, then run the steps below." },
		{ k = "h", t = "Booking a place" },
		-- [03b]
		{ k = "s", n = 1, t = "Optional (3+ accounts — skip if you only have 2). Rider in Simple mode (out of combat) with two drivers open to the same place: pick the place and press Summon me (asks without opening a driver page). Let driver 1 ignore it for 20s: Wuber asks driver 2; accept there and check driver 1's late invite is ignored." },
		-- [03b]
		{ k = "s", n = 2, t = "In combat (hit a monster) with a driver open: pick that place and press Summon me. Wuber notes no whisper is sent in combat (or says leave combat first) with no blocked-action box." },
		-- [03c]
		{ k = "s", n = 3, t = "Rider in Simple mode, one open driver who declines: book that place. Rider sees nobody could take it, the pinned wish, and the bell; driver sees the pinned bounty." },
		{ k = "h", t = "For you, flights, boats and chat (no extra addons)" },
		-- [04f]
		{ k = "s", n = 4, t = "Open driver in a far town Wuber lists: Ctrl-click that town on its ZONE map to set a map pin, then open Ride — For you offers it as Next stop. Remove the pin: the chip goes within 10s." },
		-- [05a + 05b]
		{ k = "s", n = 5, t = "Open driver in your Hearthstone city and Hearthstone on cooldown (use it once): open Ride — For you offers home with that driver. Hover your Hearthstone: its tooltip names the driver." },
		-- [05d]
		{ k = "s", n = 6, t = "Wuber closed, out of combat, not in a raid/instance, open driver in a far town (within max gold): drop a new map pin on that town now. A small Next stop card pops up (Summon me books; Not now hides; never in combat or for your own zone)." },
		-- [06a]
		{ k = "s", n = 7, t = "Flight tips on, open driver at a flight point you haven't discovered: talk to a flight master. The card says you can't fly there yet and names the driver; the flight map marks it." },
		-- [06b] (MUST KEEP)
		{ k = "s", n = 8, t = "Flight tips on, out of an instance, flight map closed, open driver on the far side of a boat or zeppelin: stand on that dock or tower a few seconds. The Skip the boat / Skip the zeppelin card names the driver." },
		-- [07] (MUST KEEP)
		{ k = "s", n = 9, t = "Second account open as a Wuber driver posting a [Wuber] advert in public chat, /say or /yell: click [Book] at the end of the line (out of combat) — Wuber opens that driver. Fight a monster right after: no error or blocked-action box." },
		-- [10d]
		{ k = "s", n = 10, t = "No driver open at a place yet: ring the bell on that place, then open a second account as a driver there. One toast appears (a second driver there shows no second toast)." },
		{ k = "h", t = "Driver tools and feedback" },
		-- [14a + 14d]
		{ k = "s", n = 11, t = "Warlock open in a city (Advanced, Whisper back on), second account outside group: ask in Trade for another place (no chip) then your place (shows whispered; hover both). Click Whisper back off on the small window and ask again: no whisper; switch it back on." },
		-- [14a + 14c]
		{ k = "s", n = 12, t = "Optional (3+ accounts — skip if you only have 2). Warlock open, clicker in group in ANOTHER city, third account there: (1) Trade ask for your place -> Warlock whispers once (whispered); (2) mark my window on Crew, send an unclear Trade line -> shows heard by clicker with no whisper; switch my window off -> stops arriving." },
		-- [14b]
		{ k = "s", n = 13, t = "Warlock mid-ride (rider in group), second account outside, /console taintLog 1: Trade ask for your place (no chip), click Reply -> one whisper, turns grey; ask again after 10s -> works again. Enter combat -> Reply greys out with tooltip; check no taint/errors." },
		-- [14d + 17c]
		{ k = "s", n = 14, t = "Warlock open, second account already in another group: type wtb summon in Trade and click it to invite -> dim row says already in a group, big button sends no whisper, fades in ~30s (right-click clears at once). Whisper summon from it -> told it is already in a group." },
		-- [17c]
		{ k = "s", n = 15, t = "Warlock open (chat watching on, Invite public askers off), second account in same city: type wtb summon in Trade -> sound + row. Type again around 30s -> age resets to 0 + sound; leave alone -> gone in ~1 min." },
		-- [17d]
		{ k = "s", n = 16, t = "Warlock open, second account summoned and unpaid: whisper how much? -> big button offers price reminder (one click, one whisper). After 30s type how much in party chat -> same; nothing sent before you click." },
		-- [17e]
		{ k = "s", n = 17, t = "Warlock open with spare group slots: Settings > Driving > Remove riders after thanks -> pick At once (was When full). Summon, take payment, click big button to thank -> removes rider on that click; set back to When full." },
		-- [17f]
		{ k = "s", n = 18, t = "Any row on your driver list: Shift-click -> copy box opens with name selected (Ctrl+C / Ctrl+V into chat; Esc closes box, Wuber stays open). Repeat in combat: no blocked-action box." },
		-- [17g]
		{ k = "s", n = 19, t = "Warlock open, second account in same city: Settings > Sound -> Master channel on, untick WoW Sound Effects. Trade wtb summon -> you hear Zensunim ping; switch Zensunim ping off and repeat after 1 min -> silent; restore all three." },
		-- [17a]
		{ k = "s", n = 20, t = "Optional (3+ accounts — skip if you only have 2). Warlock, two clickers, far rider: summon with both clickers clicking the portal together. Earnings > Crew shows 1 cast for the Warlock and 1 click for each clicker." },
		-- [16]
		{ k = "s", n = 21, t = "Helper nudge: rename WuberHelper folder and /reload -> red bars, tip says not installed, one toast after 1 min. Restore folder with Helper running and /reload -> green bars, tip says working, no toast." },
		{ k = "h", t = "VIG visual and two-account check" },
		-- [17h]
		{ k = "s", n = 22, t = "Non-founder character, standing still out of combat: press VIG test code (gold celebration + crown), VIG party (crown drop, coins, fanfare, 4s fade, crown hover), Reduce motion + VIG party (fade only, turn off after), and VIG pop (gold card + gold confetti + fanfare)." },
		-- [17h]
		{ k = "s", n = 23, t = "Non-founder VIG Warlock (after step 22) + second account nearby: check gold Drive rank medal; on second account check turning crown + tooltip + VIG badge in See all drivers, gold map pin (paused -> grey), and gold summon portal + gold landing burst." },
		{ k = "h", t = "Optional addon checks (switch once per addon — skip any you don't use)" },
		-- [00b + 04c + 05a] Polestar
		{ k = "s", n = 24, t = "Polestar on, open driver in a far town Wuber lists: (1) on a 'Fly to' step press Polestar check in Game facts; (2) on a step in that far town, /reload -> Ride For you offers Next stop (none in your own zone); (3) finished quest handed in at a listed town -> For you offers it." },
		-- [04d] TomTom + Questie
		{ k = "s", n = 25, t = "TomTom + Questie on (Polestar off or its TomTom options off), open driver in a far town: Ctrl-click a Questie pin there -> Ride For you offers Next stop. Remove waypoint -> gone within 10s." },
		-- [04g] Shortest Path Forever
		{ k = "s", n = 26, t = "Shortest Path Forever on, open driver in a far town: Shift-click that town on the world map to start a journey -> Ride For you offers Next stop. Cancel journey -> gone within 10s." },
		-- [04h] RestedXP
		{ k = "s", n = 27, t = "RestedXP Guides on (Polestar off), open driver in a far town: on a guide step there -> Ride For you offers Next stop; on a 'fly to' step -> no Next stop." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so WoW saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
