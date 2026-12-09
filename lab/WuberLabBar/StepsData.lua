-- 2.6.2 in-game check.
WuberLabBarSteps = {
	name = "STEPS-2.6.2",
	wuber = "2.6.2",
	rows = {
		{ k = "t", t = "About 20 minutes. Start WoW from fully closed first, then open Steps on the Lab bar." },
		{ k = "h", t = "Lab facts (any character)" },
		-- [01]
		{ k = "s", n = 11, t = "Any character: on the Lab bar open Game facts and press \"2.6.2 facts\". When it says \"Hover your Hearthstone now\", hover it in your bags. If it says \"press again\", wait five seconds and press it once more." },
		{ k = "s", n = 12, t = "At any flight master, open the flight map and press \"Flight facts\"." },
		{ k = "s", n = 13, t = "Optional: standing on a zeppelin tower or a dock, press \"Flight facts\" again." },
		{ k = "s", n = 19, t = "Any character, sound on: press \"Sound test\". Listen to the eight sounds, then press Rising or Not rising." },
		{ k = "s", n = 14, t = "Needs a [Wuber] advert in chat (a second account driving with adverts on, or another driver's): press \"Link test\", click [Book] in the line it prints, wait for an advert to show [Book], then fight any monster within five minutes." },
		{ k = "s", n = 15, t = "Only with Polestar installed and one to three finished quests in your log, from a fresh game start and WITHOUT opening any Polestar window or hovering items: press \"Polestar check\" once." },
		{ k = "s", n = 16, t = "Same quests: type /polestar lookup, then press \"Polestar check\" again." },
		{ k = "s", n = 17, t = "In a fight, press \"Polestar check\" once more. Without Polestar, skip these three steps." },
		{ k = "s", n = 23, t = "Only with Polestar and a guide running: press Polestar check three times: once after a fresh game start, once after opening Polestar's Lookup window, once in a fight. Say if anything popped up or an error showed." },
		{ k = "s", n = 18, t = "Needs a second account or a friend to invite you: while in their group, ask them to invite you once more, then press \"Leave test\" and wait. Wuber Lab tries to decline that invite, then leaves the group after five seconds." },
		{ k = "s", n = 20, t = "Needs your second account online and NOT in your group: type its name in the box and press \"Crew invite test\" once. Look at the second account, then press Yes or No." },
		{ k = "s", n = 21, t = "Needs a party of three or more with your Warlock, two clickers and someone outside to summon: press \"Group summon facts\", have a party member type 123 in party chat, then summon them. If you can, do it once more inside a dungeon." },
		{ k = "s", n = 22, t = "Without such a group, skip step 21: the driver release asks for it again later." },
		{ k = "h", t = "Driving: room in the group and Last ride" },
		-- [03]
		{ k = "s", n = 31, t = "Needs a second account riding. On your Warlock, open a shift, summon that rider and take their payment. Click the big button again: the rider stays in the group." },
		{ k = "s", n = 32, t = "Needs a full group and one more rider asking (a third account, or the Lab's pretend rider): the next click says \"Make room\" and removes one finished rider; the waiting rider is invited a moment later." },
		{ k = "s", n = 33, t = "On your Warlock with one rider still listed: click Close. Choose \"Last ride\". The console says \"Last ride\"; finish that rider (they need not leave the group): the shift closes by itself and the Shift complete card shows." },
		{ k = "s", n = 34, t = "Needs a second account with Wuber riding. While Last ride runs, that account asks for a ride: it is declined as busy, and the driver shows as busy, not open." },
		{ k = "h", t = "Riding: leaving the driver's group" },
		-- [04]
		{ k = "s", n = 41, t = "Open Settings: \"Leave the driver's group after I pay\" is on, and \"List me in Wuber's starter list\" says your name ships in the next Wuber release." },
		{ k = "s", n = 44, t = "Take a ride and pay: a few seconds later Wuber leaves the driver's group for you. Only if you can: join a friend's group first; after paying, Wuber does NOT leave it." },
		{ k = "s", n = 45, t = "Needs a second account driving. Open Settings: \"Whisper my driver a thank-you after I pay\" is on with a message already filled in. The \"What Wuber sends\" line mentions the thank-you." },
		{ k = "s", n = 42, t = "Change the message to something of your own. Take a ride and pay: the driver gets your message by whisper once, then a few seconds later Wuber leaves the driver's group for you. Type a message with the word \"summon\" in it: the box refuses it and says why." },
		{ k = "s", n = 43, t = "Switch the thank-you off, take another ride and pay: no whisper, and Wuber still leaves the group." },
		{ k = "h", t = "Your earnings and titles" },
		-- [05]
		{ k = "s", n = 51, t = "Needs a second account riding. On your Warlock: finish three rides and let the rider rate each one on the Done screen. Earnings shows your average and \"from 3 rides\"." },
		{ k = "s", n = 52, t = "On your Warlock: close a shift. The Shift complete card says how many more verified summons you need for your next title." },
		{ k = "s", n = 53, t = "On a driver with no rides yet: Earnings shows 0g, a whole sentence under it and one caption for the hollow squares." },
		{ k = "h", t = "Minimap button and driver tooltip" },
		-- [06]
		{ k = "s", n = 61, t = "Any character, Wuber window closed, with at least one driver open: hover the minimap button. It names how many are open and the two best places for you." },
		{ k = "s", n = 62, t = "Needs a driver open to your usual place or one you watch (the bell): the minimap button shows a small number." },
		{ k = "s", n = 63, t = "Needs a second account driving. Book a ride and close the Wuber window. When the portal is up, the minimap button pulses magenta (or shows the mark the maintainer chose). Open the window: it stops." },
		{ k = "s", n = 64, t = "As a rider who has ridden with a driver before: hover that driver. The tooltip says how many times you rode with them." },
		{ k = "h", t = "Driving: a smaller pause line" },
		-- [07]
		{ k = "s", n = 71, t = "As a Warlock with fewer than two crew in your group: click \"I need clickers\" on the Clickers tab. The big button says \"Paused: crew not complete\" in a smaller line, and the line under it tells you to invite your crew." },
		{ k = "s", n = 72, t = "Invite two crew members. The pause line goes away and the next step on the big button is its usual big size again." },
		{ k = "h", t = "Driving: crew on call" },
		-- [08]
		{ k = "s", n = 81, t = "As a Warlock with two saved crew members who are NOT in your group: Settings, Driving (Advanced), switch on \"Open with my crew on call\". Click Open: it works, and the Drive screen says to invite your crew when a rider is waiting." },
		{ k = "s", n = 82, t = "Needs a second account as a rider: your driver card shows busy with \"crew on call\", not open. Book the ride: you are queued, and the summon waits." },
		{ k = "s", n = 83, t = "Invite two clickers: the big button goes on to the summon as usual. Then switch the setting off again." },
		{ k = "s", n = 84, t = "Settings, Driving: the Always / When riders wait / Only in Wuber control sits fully inside its card, also when the window is narrow." },
		{ k = "h", t = "Lighter art" },
		-- [12]
		{ k = "s", n = 121, t = "Any character: open every Wuber tab once and look at the icons and backgrounds. Nothing is a green box, nothing is blurry or cut off at the edges." },
		{ k = "s", n = 122, t = "Any character: open every Wuber tab once. Icons and backgrounds are as sharp as before: nothing is a green box, blurry or cut off at the edges." },
		{ k = "h", t = "Driving: sounds and the first fare" },
		-- [09]
		{ k = "s", n = 91, t = "Needs a second account as a rider: as a Warlock, open as a driver with sound on. The rider asks for a summon: you hear one sound and see the rider's name, place and price. Alt-tab away before the second rider asks and watch the taskbar." },
		{ k = "s", n = 92, t = "Take two paid rides within ten minutes: a coin sound and the fare line each time, the second a note higher, and \"Run of 2\" on the small console." },
		{ k = "s", n = 93, t = "On a character that has never been paid as a driver: the first paid ride shows \"First fare!\" once." },
		{ k = "s", n = 94, t = "Settings, Sounds: set Driver sounds to Off and take one more paid ride: no sound, the fare line still shows." },
		{ k = "h", t = "Driving: the front door and YOU ARE OPEN" },
		-- [10]
		{ k = "s", n = 101, t = "On a Warlock that never drove (or after /wuber reset first-open, if the Lab offers it): open Wuber. One card says riders pay for summons. Click See what it takes: the Drive tab shows what you need." },
		{ k = "s", n = 102, t = "Drive tab, set up, pick Just me: Find two clickers opens. Needs a second account online, saved in your crew and not in your group: click Invite my crew. It invites them (or fills /invite in the chat box: press Enter)." },
		{ k = "s", n = 103, t = "On a character of another class: open Wuber once. One card offers to run the service with a Warlock friend; Show me opens the Drive tab." },
		{ k = "s", n = 104, t = "As a Warlock with your two clickers in the group: click Open. The green line says YOU ARE OPEN with your place and price." },
		{ k = "s", n = 105, t = "Let one clicker leave the group: the line turns red, RIDERS CANNOT SEE YOU, with Invite my crew and Find clickers. Invite them back." },
		{ k = "s", n = 106, t = "With adverts on, wait for your advert in chat: it ends with the new line for Warlocks." },
		{ k = "s", n = 107, t = "Click Close: the empty list says only You're closed." },
		{ k = "s", n = 108, t = "On the driver console: the big button's lines use a dot between parts, today (7) is not cut to a bare number, and a Note in the customer list reads Note in your language." },
		{ k = "h", t = "Behind the scenes: the hour log" },
		-- [11]
		{ k = "h", t = "The Wuber Helper's list" },
		-- [13]
		{ k = "s", n = 131, t = "Needs the Wuber Helper installed and the game started after it: Settings, Driving (Advanced) shows how many names the Helper's list loaded and when." },
		{ k = "s", n = 132, t = "Let the Helper fetch a newer list, type /reload: the time in Settings changes, and listed drivers who are open show on the Ride tab within a minute." },
		{ k = "h", t = "Riding: Wuber Eats and Why?" },
		-- [14]
		{ k = "s", n = 141, t = "Any character with no drivers open and Wuber Eats on: open Ride home. The \"Why?\" button and the Wuber Eats card do not touch, and every line reads in full." },
		{ k = "h", t = "Driving: short summon reply" },
		-- [15]
		{ k = "s", n = 151, t = "A Warlock driver in Undercity with auto-reply on: from a second character, whisper \"wtb summon undercity\". The reply says you are in Undercity and asks for \"summon UC\". Whisper back \"summon uc\": the request arrives." },
		{ k = "h", t = "Driving: busy count" },
		-- [16]
		{ k = "s", n = 161, t = "On your Warlock with a shift open in a busy city in the evening: open the Drive page. The busy line shows a real count (it can be over 200) and says how many asked for a summon and how many only checked for drivers." },
		{ k = "h", t = "Finding drivers across layers" },
		-- [17]
		{ k = "s", n = 171, t = "Two accounts on DIFFERENT layers (the layer test at the top of Steps): A opens a shift; B logs in as a rider with the Wuber window closed. Within about 2 minutes B's minimap button counts A, and A shows on B's Ride page." },
		{ k = "h", t = "Behind the scenes: the find log" },
		-- [18]
		{ k = "s", n = 181, t = "Any character: /reload, wait two minutes, type /wuber findlog. It lists the drivers heard since the reload with how (channel, whisper, guild, Helper) and when." },
		{ k = "h", t = "Driving: chat lead age" },
		-- [19]
		{ k = "s", n = 191, t = "On your Warlock with a shift open in a busy city: when a chat lead appears in the queue, its row shows its age counting up (e.g. 12s, 1m) and it leaves the queue after about 3 minutes." },
		{ k = "h", t = "End" },
		{ k = "s", n = 990, t = "Click \"End test\", then log out normally (not Alt-F4) so the game saves the Lab report." },
		{ k = "t", t = "Then say \"done\", or \"ship it\" if everything passed. Anything wrong: take a screenshot and say which step." },
	},
}
