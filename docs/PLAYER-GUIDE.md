# Wuber 4.2.1 player guide

## 1. What Wuber is

Wuber is a World of Warcraft addon for the WoW Forever client that treats a Warlock summon like a ride. Riders see which Warlocks are online, where they summon to and what they charge, and request one with a click. Warlocks can drive too: the Drive tab runs a queue, invites riders, opens the trade for the fare and keeps a small ledger.

Players pay each other in game gold. Wuber never puts gold in a trade and never accepts a trade for you: you do both yourself (see section 6).

## 2. Install and update

1. Download the latest release zip from [Wuber's CurseForge page](https://www.curseforge.com/wow/addons/wuber).
2. Unzip it so that the folder `Wuber` sits inside your game's `Interface\AddOns` folder.
3. Start the game, tick Wuber on the AddOns list and type `/wuber`.

Coming from a version older than 3.0.0? After updating, exit the game completely and start it again once; a `/reload` is not enough, because 3.0.0 added new files. Entries in this guide marked **(full restart)** need that. If you only reload, Wuber shows "Restart the game to finish updating Wuber." instead of an error. Everything else works after a `/reload`, but because the whole update ships together, one full restart covers everything.

Seen a message in the game about a newer Wuber? It can be faked, so ignore it. Check the [download page](https://wuber.io/download/) instead.

After an update:

- Wuber opens nothing by itself, except for a ride, a payment, an invite, an alert you asked for or a warning, and the card beside the flight master's map.
- The short guide comes when you ask for it: Settings, Help, "How Wuber works", "Replay". `/wuber tips` shows a tip.
- What you earned (a milestone, a level, a new title) is said in one small line in the Wuber window, the next time you open it.

## 3. Your first ride (riders)

**How to open Wuber.** Type `/wuber` (or `/ride`), click the minimap button, or use the key set in the game's Key Bindings list, "Wuber" section, "Open or close Wuber" (**full restart**). The minimap button is on by default. Left-click it to open or close Wuber, and drag it to move it. `/wuber minimap` shows or hides it, and the "Ask or search" box in Settings finds it too.

Ride, Trips, Drive and Eats are tabs at the bottom; Eats is where you order food and water from Mages. The Settings cog and the close button are at the top right. Gold is for prices and for the one main button on a screen, violet is for what you picked, and red is the only warning colour.

1. **Choose an open driver on Ride.** In Simple mode, Ride shows the open drivers and one main button. Each driver has a row with their picture, name, price, a "Ride" button and a heart, which shows when you point at the row. Type a driver's whole name to find that driver. If nobody is open, the ride search page has "Tell me when one opens".

   Before you have picked a driver there is nothing to book yet: you pick a driver. The main button on the list shows up in only two cases. "Your usual" shows "Ride again · <place> · <price>" for the ride you take most. During raid summons it shows "Summon me". Booking itself is on the confirm page (next step).

2. **Check the confirm page and request.** Click a driver's row to see their price and route. The button there says "Summon me", and "Back" steps back. If the driver summons to the place where you already stand, the page says so in plain words and tells you to go back and pick another driver. From a driver's page, the Ride tab takes you back to the list of drivers. If you book again while a summon is under way, you are told the driver is busy and the first ride keeps working. The booking card for a driver who went offline no longer shows the earlier driver's price and route.

3. **Follow the black pill.** During a ride a black pill at the top follows it. Click it to get back to your ride from any tab; it takes a click only when the click shows you something new. When you fold the window, the pill sits beside the clock. The pill says:
   - "Finding a driver" after you have sent your request.
   - "Accepted" when the driver has accepted. Auto-accept joins your driver's group even when the invite message arrives first, and a driver who drops you after you joined is reported as a decline.
   - "Invited" once the group invite is out.
   - "Summoning" while the summon is under way. The waiting page says "Stay put". Your ride, its live cast and its danger warning survive a `/reload`.
   - "Portal open" when the portal is up. The page says "Click Accept when the summon comes." The pill can also say "Portal opening" while it is still waiting for clickers, and the page counts how many of them have clicked.
   - "Arrived" when you are there. It also shows what is still to pay.

4. **Pay the driver.** See section 6.

If no invite or summon comes, or the line stands still, your ride offers "Try another driver". One click cancels this ride and lets you pick somebody else. Ask for a city or zone, and drivers there are asked first.

If the game drops you during a ride, log back in within ten minutes and Wuber picks the ride up again. Gold you have already paid still counts.

Nobody open yet? Ask to be told when a driver opens. The alert reaches you with the Wuber window closed too, for up to 24 hours, and "Turn alert off" ends it. **(not yet proven in the real game)**

Trips counts paid rides only. Clicking the line of a new milestone opens Trips. Folded Trips no longer shows an empty "Milestones" card while no medal shows.

## 4. Your first shift (drivers)

Warlocks run a shift from the Drive tab at the bottom of Wuber.

1. **Get your clickers, then set your price and place.** The first time, the Drive tab says who is with you and who is missing. Invite your clickers to your group; when there are enough, the big button says "Start". "Find clickers" is on your crew page while you are missing clickers: Wuber asks players who can click, and you choose whom to invite. Players who want to click press "I can click" on the Drive tab. It makes everybody listed there your clicker and opens you for riders. A clicker who runs Wuber sees whose crew it is and presses "Yes" once. Did a friend join your group to click, and Wuber listed them as a rider? Press "Clicker" on their row: they go straight into your crew, and "Undo" puts them back. If something is in the way, such as a clicker who is too far away, the page says so before you press Start. The price and place sheet has "My price" (type an amount such as `1g` or `1g 50s`, then press Enter or click Save; the lowest is 1g) and "Summon to" with two choices: "Where I stand" (riders are summoned to wherever you are standing) or "Choose" (pick a place by name; it stays the same wherever you stand). `/wuber price 1g` sets the price from chat.
2. **Open your shift.** Once you have a crew, the button on the Drive tab reads "Open"; click it, and it reads "Stop driving" while you are open. (If you run raid summons, it reads "Start" and "Stop".) Opening works after a fight, not during one. In Simple mode, Drive shows the hero card, the big button and your queue. The hero card and the big button sit in the same place in Simple and Advanced mode. "Post to party" no longer sits below the window while the shift card moves. "Your badge" in Settings shows what is really drawn.
3. **Fill the queue.** Riders join by booking in Wuber or by whispering you.
   - Auto mode is careful. It invites by itself only when a whisper clearly asks for a ride. Anything it is not sure about waits in your list as a lead you can click. **(full restart)**
   - A line that sounds like a seller's advert never invites anyone. A buyer line such as "WTB summon to Orgrimmar, whisper me" still counts as a buyer.
   - "Oops, wrong invite" on a rider's row says sorry on your next click and removes them. Wuber remembers them on your own PC only.
   - Pressing Enter in the reason box when you block a rider blocks them.
   - Your riders are kept when you reload or log out and back in. "Stop driving" closes you at once. Riders in your group, and riders who have paid, still get their ride. Riders who only wait leave your list, and their Wuber tells them that you closed.
4. **Summon with the big button.** It never casts on a rider who already has a summon waiting, and it says why when there is nothing to do. It still holds back after a `/reload` when another Warlock's summon is waiting. Moving the Wuber window no longer makes it flicker away. The game's Key Bindings list has a "Key for the big button" entry in its "Wuber" section. **(full restart)**
5. **Crews and raid summons.** The crew offer card stays clear of the big summon button and its console. Leaving or ending a crew gives you back your own price, place and settings. A full crew says "Crew is full". "Raid summons" is no longer cut off in a narrow window on Drive.

**Fair turns.** When prices are close, drivers share the riders more evenly. Riders who keep booking and never join wait behind the others.

**You Drive, You Decide.** Five quick choices for how you drive, on one page: whispers in chat, invites, low offers, riders who leave without paying, and clickers who log off. A click sets each one at once. The page never opens by itself: you find it on the Drive tab, and in Settings, Driving, under "Run the setup again".

What you still do yourself: click the big button for each summon, click the second time on "Oops, wrong invite", click the uncertain whisper leads Auto mode holds back, make your own trades, and open your own mail.

**Titles.** Drivers earn a title from summons that riders confirm: Learner, Cabbie, Black Cab, Chauffeur and Has The Knowledge. Riders see it on the driver's row. **(full restart)** A summon counts when the rider's own Wuber reports the arrival. It only counts for a ride made through Wuber that included a summon, only once per rider per day, and never for crew rides. You start as Learner. Cabbie starts at 10 confirmed summons, Black Cab at 50, Chauffeur at 250 and Has The Knowledge at 1000.

Drive, Earnings and Trips have cleaner charts, a clearer "Best hours" grid and a "Your summons" time once enough summons are counted.

## 5. Simple mode and Advanced mode

Wuber now starts in Simple mode. Riders see the drivers and one main button. Drivers see the big button and their queue.

Everything else is one switch away: Settings, "Advanced mode" (its description reads "Every setting, and Wuber's extra tools."), or type `/wuber advanced`. The command switches between the two modes each time you type it, and says "Advanced mode: on." or "Advanced mode: off." Settings are shorter and grouped in Simple mode. Related switches share one row, and the search box still finds the Advanced ones and tells you where they are.

Switching changes none of your settings, ends no ride and closes no driver. On Drive, the hero card and the big button sit in the same place in both modes, so switching modes in a fight moves nothing.

## 6. Paying and getting paid

Wuber never puts gold in a trade, and it never accepts a trade for you. You put the gold in and accept the trade yourself. Wuber also never opens or takes a mail.

- The pay card, the toast and the strip by the trade window name the same amount.
- If a stranger opens a trade with you, the pay card dims and warns you.
- Type far more gold than you owe (ten times the fare or more, and at least 5g over) and a big card beside the trade says "Check the gold!" with both sums. If the trade still goes through, rider and driver both get a note, so the gold can be handed back. **(not yet proven in the real game)**
- After a part payment, the pay card asks only for what is still owed. When you give change in the trade, only what you keep counts as the fare.
- A payment that arrives after the rider has left the group still counts, once.
- Where a summon costs nothing, Wuber says "at no charge", "costs nothing" or "No charge", and a gift ride says "ride as a gift".
- Drivers: the gift beside "Options" on a rider's row gives that ride away with one click, with "Undo" for five seconds. Nobody asks for the fare after that. It glows for a rider who has had ten rides with you since their last gift. **(not yet proven in the real game)**
- If a rider left without paying, the Done screen says how to send the fare by mail. Mail from a rider who left owing is noted for the driver. **(full restart)**

## 7. Flying and the maps

- Flight times use one speed everywhere, so one Wuber window no longer shows two different "about" times for the same flight, and new characters no longer see times about 6% too short.
- The flight master's map shows a price tag by every place an open driver summons to. Click a tag to open that driver's booking page. **(full restart)**
- The offer card stays until you close it or take a flight.
- A flight in progress survives a `/reload`, and a summon taken while flying no longer teaches Wuber a flight time that is too short.
- On the World Map, open drivers wear a ring with a light that runs round it, and a "Wuber only" switch dims the rest of the map so the pins stand out. The switch moves to the bottom-left corner when Wuber's window covers its usual corner. A map pin's price tag stays clear of its own ring.
- Routes are violet and your own continent is tinted brighter. A route that crosses the sea says "continues by boat" or "continues by zeppelin". **(full restart)**
- When Wuber opens the World Map for you it uses the game's own safe way, and never in a fight. In a fight it says "Leave combat first, then open the map."

## 8. Settings worth knowing about

Settings are shorter and grouped. Resetting a window position, the big button's place or your Earnings stats shows an "Undo" button for a few seconds.

- **"Ask or search"** (the box at the top of Settings): understands a question. Type "how do I turn off sounds?" or "where is the minimap button?" and it finds the row. It also finds the Advanced settings and tells you where they are.
- **"Advanced mode"** (Settings, "Look and size"): see section 5.
- **"Reduce motion"** (Settings, Sound and effects): keeps everything still; pages and sheets fade in place instead of sliding.
- **"Flight offers"** (Settings, Riding): described there as "A summon that beats flying: beside the flight map and on it." Switching it off turns those offers off.
- **"Suggestions"** (Settings, Riding, in Advanced mode; on by default; you can turn it off) **(not yet proven in the real game)**: when an open driver summons to the place of your next quest step, a row on Ride home offers the ride. It follows your quest arrow (Polestar, Shortest Path Forever, RestedXP or TomTom) or your own map pin, and it only shows when a summon saves you travel time. "Flight offers" has a switch of its own.
- **"Whisper back to public requests"** (Settings, Driving; on by default; you can turn it off): when someone in public chat clearly asks for a summon to your place, Wuber whispers them once to say how to ask you and what your summon costs them. The price is the one they pay: within 15 minutes nobody is asked for more than they were told. It waits between whispers (at most once an hour to the same person, and 30 an hour in all), never sends one in combat, in an instance or during a ride, and never sends one to group members, other drivers or blocked players. The row "What Wuber sends" says "never in combat". If you run several game windows (your own crew), a stranger gets one whisper back, not one from each window. **(full restart; not yet proven in the real game)**
- **"Skip requests that offer less than my price"** (Settings, Driving; on by default; you can turn it off): Wuber does not invite or whisper someone in public chat or in a whisper who names a price below yours, like 1g when you ask 2g, and a clicker in your crew does not pass it on. A request with no price, or one at or above yours, is answered as before. The choice is in You Drive, You Decide: "Skip them" or "Tell them my price". The row in Settings shows once you chose to tell them your price.
- **"Lowest price I accept"** (Settings, Driving; empty until you set it, and then lower offers are skipped): with a price in the box, someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered. Wuber's lowest fare is 1g, except during WUBER HOUR. The whisper back names their price (a line that starts with the word Deal, names the place and their price only, and tells them to whisper you "summon" and the place), and their ride, the payment Wuber expects, "Count a smaller payment as paid", tips and a crew clicker's relay all use their price; your own price is never told to them. Less than this is skipped. The first price accepted from a person holds for that ride. **(full restart; not yet proven in the real game)**
- **"Pause driving when I am away, in an instance or on a flight"** (Settings, Driving, in Advanced mode; on by default; you can turn it off): while you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. A clicker in your crew who is in an instance or on a flight does not pass public requests on; one who is only away (AFK) still does. The Drive screen says "Paused: away", "Paused: in an instance" or "Paused: on a flight". A public request that comes in during the pause is not kept as a lead. When you are back, out of the instance or landed, Wuber carries on by itself as it was before. Whether you are online as a driver is not changed.
- **"Show sellers heard in chat"** (Settings, Riding; on by default; you can turn it off): with it on and no Wuber driver open, Home shows a block called "Heard in chat", with players who offered a summon in public chat you can already see (Trade, say or yell), even if they do not use Wuber. They are not Wuber drivers and Wuber cannot check them: they are never in the driver list, on a map, in a count or in a ride. Each row shows the place, the price if the line gave one and how long ago it was heard. A row lasts 5 minutes. Nothing about them is sent, and on this PC Wuber only remembers who you already thanked. The "Whisper" button sends one whisper from you, asking for that summon, only when you click it (at most one to the same player in 5 minutes and three a minute in all, never in combat). After that it is between you and them: Wuber does not follow the ride. A line is read only when it clearly offers one summon to one known place; buyer lines and questions are not read as sellers. **(full restart; not yet proven in the real game)**
- **"Share drivers with my guild and group"** (Settings, Riding; on until you turn it off) **(full restart; not yet proven in the real game)**: Wuber sends a hidden message to your guild, and to your group when strangers are in it, asking which Wuber drivers they know, or passing on the drivers you heard yourself. It is one message per guild or group every 10 minutes, and nothing shows in chat. A driver who hears the question answers you by whisper. Names you hear this way show only once each driver answers, so nobody is listed on someone else's word. Nothing is sent in combat or in an instance, and not to a group of only your crew or your own characters. Off: nothing is sent or answered this way.
- **"Accept the invite of a seller I whispered"** (Settings, Riding; off until you turn it on) **(full restart; not yet proven in the real game)**: after you whisper a seller from "Heard in chat", Wuber accepts the group invite if it comes from exactly that player, once, within 5 minutes. Wuber cannot check sellers: they are not Wuber drivers. It never accepts while you are in a group, on a Wuber ride or booking, in combat, in an instance or driving, and anyone else's invite is left to you. Turning the setting off ends it at once. Off: you answer the invite yourself. "Auto-accept my driver's invite" is a separate setting and stays for the driver you booked.
- **"What would this line do?"** (Settings, Driving, advanced; you can ignore it) **(full restart)**: a box where you type or paste a chat line, choose "Public chat" or "Whisper", and see what Auto mode would do with it: "Would invite", "Would hold as a lead", "Would skip" or "Would ignore", with a short reason. It uses the same reading Wuber uses for real lines, your price, "Lowest price I accept" and the pause. It sends nothing, invites nobody and changes no queue, lead or saved setting, and the line you type is not saved.
- **"Thank-you alerts"** (Settings, Driving, under Alerts; on by default; you can turn it off): off, a rider who only says thank you no longer rings. Requests, payments, summons and problems still alert you.
- **"What Wuber sends"** (Settings; the row lists the limits): what other players can see about you. A player who gets a hidden Wuber message from you sees that you run Wuber and are online. While you drive (open, paused or busy), other Wuber players see you in their list with your name, that you are online and driving, your price, your place and map position, your faction and your Wuber version, and Wuber players who exchanged hidden messages with you can pass your name on to others as a driver they heard. A rider's request goes only to the driver asked. In a group, a Warlock's hidden crew messages to group members who run Wuber carry the Wuber version, the Soul Shard count and where the Warlock stands. Public chat gets only the one whisper back described above and the advert you post yourself with your own click. When you give a ride away to a rider who whispered you, one whisper tells them that there is nothing to pay. After a paid or free ride finishes, Wuber also sends one thank-you whisper to your driver in your own words (on by default; you can change the message or switch it off in Settings, and it is never sent in combat, in a raid or in an instance). With "Show sellers heard in chat" on, a click on "Whisper" sends one whisper from you to that seller; nothing is sent about them. What is sent without a feature: when you log in, and when you open the world map with Wuber's pins on, Wuber sends a hidden question to Wuber players and drivers it knows of, asking whether they are driving; it also sends one hidden question an hour to a player who writes "wuber" in public chat. Nothing else is sent before you use a feature. The question at login and the hourly one have no switch of their own. The one at the map goes with "Drivers on the world map" off. One more hidden question, to your guild and your group about once every 10 minutes, has one: "Share drivers with my guild and group" (on until you turn it off).
- **The driver list** (Wuber's Ride screen, for riders; **full restart**; not yet proven in the real game): the drivers who can summon you now come first. With "Sort and Open now buttons" on (Settings, Riding, in Advanced mode; off until you turn it on), a chip above the driver rows switches between "Sort: Best", "Sort: Price" and "Sort: Ready now" (the choice is kept), and an "Open now" chip hides drivers who are busy or paused (it is not kept; a grey line says how many are hidden). Under a short or empty list, "Seen in the last 48 hours:" names up to three places where two or more different drivers were open, with no names; tapping a place sets the bell for it. A driver's note shows after their place on the row, in its tooltip and on the Confirm card. A row not heard from for over two minutes says how long ago it was heard, in grey. Drivers set their own price and note. Asking a driver works as before: tap the row, then "Summon me".
- **"Show drivers' notes"** (Settings, Riding; on by default; you can turn it off): off shows no driver's note anywhere. Blocking a driver hides their note too.
- **"Regulars: rides needed"** and **"Regulars: percent off"** (Settings, Driving; both empty, so it is off): a lower price for riders who have had enough rides from you, up to 50% off and never under 1g.
- **"Note for riders"** (Settings, Driving; empty, so nothing is added, until you type one; 32 letters at most): a short line riders read after your place while you are open, for example a line about free rides for guildies. The line under the box says "Every Wuber user on your realm and faction sees this while you are open." A note with a link, a colour code or gold selling is refused with the reason shown, and the note you had stays. A new note sends no message of its own: the next regular beacon carries it. If your beacon is full the row says "Not sent right now: your beacon is full".
- **"What riders see about you"** (Settings, Driving, above "List me in Wuber's starter list"): says in full what other Wuber players can see about you while you are open as a driver, and that while you are closed your Wuber sends nothing about you (other players' Wuber can still pass your name on for a few minutes). "List me in Wuber's starter list" off also keeps your place out of riders' "Seen in the last 48 hours" counts.
- **"Show my GLOW UP"** and **"Show GLOW UP on other players"** (Settings, Riding; both on until you turn them off) **(full restart; not yet proven in the real game)**: GLOW UP lights up a driver whose riders tip. A ride with a tip of 10% of the fare or more adds one bar (a BALLER MODE tip adds three). The bars make four tiers, LIT, GLOWING, BLAZING and SUPERNOVA. From the first tipped ride the driver has five gold stars over their head, and each tier adds more on top: a soft glow, then a gold beam and pulsing stars, then an amber aura, rising sparks and stars circling the head, then searchlights, a starburst, spark rings and fast white-gold stars. As a driver you see a chip on your console with your tier (at SUPERNOVA, the minutes it still lasts on the road); hover it to see your ten bars and how many tipped rides lead to the next tier. Bars never fade below SUPERNOVA, open or closed. SUPERNOVA lasts 60 minutes on the road, each tipped ride adds 10 more (2 hours at most), then you are BLAZING again. A ride with no tip changes nothing and is never mentioned. "Show my GLOW UP" off: no glow on you for anyone (Wuber keeps counting, so switching it back on shows what you earned). "Show GLOW UP on other players" off: no stars over other drivers' heads; the small badges in lists stay. Reduce motion: five still stars. Needs friendly nameplates on; hidden in combat and inside instances.
- **"Badges over heads"** and **"Your badge"** (Settings): show the true state of overhead badges and of your own badge, including after `/wuber emblem off`.
- **"Open Wuber settings"**: a button under the game's Options, AddOns. **(full restart)**

## 9. Commands

- `/wuber` (also `/ride`): opens or closes the Wuber window. `/wuber help`, or any word Wuber does not know, opens Settings. With the game's Gamepad UI turned on, Wuber leaves out these commands (see section 10).
- `/wuber advanced`: switches Advanced mode on or off, without changing your settings, rides or shifts.
- `/wuber tips`: shows a tip. **(full restart)**
- `/wuber why`: says what Wuber is hiding right now and why, or "Nothing is hidden right now."
- `/wuber emblem on` and `/wuber emblem off`: show or hide the overhead badges ("Badges over heads" in Settings follows). `/wuber emblem` alone lists the other choices.
- `/wuber minimap`: shows or hides the minimap button.
- `/wuber price 1g`: shows or sets your price as a driver.
- `/wuber bug`: opens "Bug report".

## 10. Troubleshooting

**The back arrow or the Drive switch did not click.** The back arrow works again on Settings and on pushed pages such as Drive, Customers and the ride's confirm page. A hidden strip behind the header was taking the click. The Drive switch is fixed the same way. Every button has been checked with a real click, not only a pretend one.

**Escape does not close the window at once.** Escape closes the top sheet first (for example the rider menu or Bug report), and the next Escape closes the window.

**A tip or the card beside the flight map did not open.** Tips come only when you ask for one. The card never shows in combat or in a cinematic, and not with "No pop-ups" on (Settings, Riding). Type `/wuber why` to see what is hidden and why.

**"AddOn blocked" or "This account can't send addon messages".** With the game's Gamepad UI turned on, Wuber no longer causes "AddOn blocked" messages on the world map. In that mode Wuber also leaves out its `/wuber` command, its Escape-closes-the-window entry and its map opening, so the game does not blame it. If you play with the mouse you see no change. In a raid or boss fight, Wuber holds its hidden addon messages and sends them afterwards, so the game's "This account can't send addon messages" no longer appears.

**A text or a control looks cut off.** Long names and notes wrap instead of being cut off. A long toast message widens to fit a long word and stays on the screen. A cut-off label shows its whole text first in its tooltip. "Tell me when one opens" and "Raid summons" are no longer cut off.

**Bug report.** The first row of Settings opens it, or `/wuber bug`. The whole report is ready and selected: press Ctrl+C (Cmd+C on a Mac) and paste it at wuber.io/bug. It holds no names of other players and no chat, and nothing is sent by itself. Escape closes it.

## 11. Not yet proven in the real game

These are built and pass their automatic tests, but may not have been seen in the real game yet, so please do not count on them:
- The crew and raid fixes, the whisper back to a public request, and the mail note.
- Wuber with the game's Gamepad UI turned on.
