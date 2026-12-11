# Release notes 2.6.3 (CurseForge changelog box)

Paste everything below the line into the CurseForge changelog box for version 2.6.3. Keep it in step with `release/CHANGELOG-2.6.3.md` in the release.

## Maintainer notes (not public)
- Dropped: `04i` (Guidelime).
- Short in-game test run: checked steps `2, 3, 8, 9, 11, 13, 14, 16, 22` of the tidied Lab list plus normal summons; remaining manual Lab steps (`1, 4, 5, 6, 7, 10, 12, 15, 17, 18, 19, 20, 21, 23, 24, 25, 26, 27`) were skipped on purpose (**not checked in game**).

---

# Wuber 2.6.3

Wuber 2.6.3 lets riders book a place with one click, add clickable `[Book]` links to `[Wuber]` chat adverts, see **For you** and **Next stop** suggestions, get summon offers at flight masters and docks, and gives drivers timed shifts, one-click chat replies, streaks, and all-time earnings.

### Important

* **Exit the game completely and start it again once.** This update adds new addon files, so `/reload` is not enough.

### For drivers

* **Timed shifts and post-raid offer:** drivers can open for 15, 30 or 60 minutes; when the time is up Wuber finishes the riders waiting, then closes. After raid summons Wuber offers once a raid night to open for 15 minutes.
* **One-click Reply and Whisper back switch:** a **Reply** button on each chat request sends Wuber's whisper back with one click, also in the middle of a ride (existing whisper limits still apply). Added a **Whisper back** switch on the Drive tab and small window, a **whispered** badge on whispered leads (hover unwhispered leads to see why), and stopped sending "already in a group" whispers to players invited from public chat.
* **Clicker relay and portal credits:** your Warlock's list shows chat requests your own clicker accounts hear in other cities (between windows you marked as your own on the Crew page) and whispers back for served public requests heard only by a clicker. Portal clicks are counted for every helper, even when two click at almost the same moment.
* **Queue sounds, timers, and copy name:** a sound plays when a new chat request lands on your list and when that player asks again (resetting its age). Chat requests clear after a minute (whispers stay three minutes), and requests lost to another group dim and clear after half a minute. Shift-click a name on your list to copy it with Ctrl+C.
* **Earnings, streaks, and quiet-hour notes:** **Earnings** shows your all-time totals and best shift from your own log, and the weekly card shows the week's gold. The Drive console shows your day streak, celebrates your 10th, 25th and 50th rider tonight, marks a new best night on Shift complete, shows a true quiet-hour line after 10 quiet minutes, and notes your busy hour on Close with a **Just 10 more minutes** option.
* **Price reminder and Remove riders choice:** when a rider who has landed asks "how much?" in party chat or a whisper, your next big-button click whispers your price reminder. **Settings > Driving** now offers **At once**, **When full** (default), or **Off** for removing riders after thanks (every Wuber window in your crew needs 2.6.3 for **At once**).
* **Simple mode Warlocks:** Warlocks in Simple mode with no crew now land on the setup card every time they open Drive or tap Open.

### For riders

* **Drivers show up sooner:** when a driver starts driving, riders who are looking for one now see them sooner, also on a busy evening.
* **Summon by place and [Book] from chat:** pick a place and press **Summon me** so Wuber asks an open driver for you, and the next one if the first cannot take you (or tells you why if nobody can, pins your wish, and offers the alert bell). `[Wuber]` adverts in chat now end with a clickable `[Book]` link that opens that driver's page in Wuber.
* **For you suggestions and Next stop:** Ride home suggests places you might want to go (your Hearthstone city while on cooldown, zones with your quests, ready hand-ins, and **Next stop**) with an `x` to hide a suggestion until the next server day and a **Suggestions** switch in Settings. **Next stop** works if you use Polestar, a route or guide addon, a waypoint arrow, or your own map pin, naming a city or town an open Wuber driver summons to (quiet for your current zone). Hovering your Hearthstone on cooldown names the driver for your home city.
* **Flights and docks:** at a flight master, Wuber offers an open driver for a place you have not discovered yet and marks its flight-map tag "no flight". Standing at a boat dock or zeppelin tower, Wuber offers an open driver to the far side when one is available.
* **Cleaner Ride home and lists:** when nobody is open, Ride shows one clear **Tell me when a driver opens** button (with **Pin a bounty**, **Ping drivers**, and **Why can't I see anyone?** under **More**), shows where drivers were seen earlier today with a bell (and in the minimap hover), and lists players offering summons in chat marked as not Wuber drivers. Destination bells ring once when a driver opens, stay quiet until the place has been empty for 15 minutes, and end when you ride there or after 24 hours.
* **Simpler first open, settings, and Roleplay realms:** first open shows Wuber without tips (moved to Help and Settings); Simple mode driver pages show price and how to pay without flight times or net sums; Simple **Settings > Riding** moves **Share drivers** and **Show the Clickers board** under Advanced; Wuber learns when drivers usually play locally on your PC; and on Roleplay realms Wuber only asks and suggests drivers on your own realm type.

### For everyone

* **Settings > Sound:** added **Zensunim ping** (chat request sound, on by default) and **Play Wuber sounds on the Master channel** (hear Wuber with game Sound Effects off). Removed an unused driving setting.
