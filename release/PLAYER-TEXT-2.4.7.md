# Wuber 2.4.7: player text

Player-facing text for the next version, written from the technical changelog in `release/CHANGELOG-2.4.7.md`. The changelog wins wherever the two differ. This text covers only what changed since Wuber 2.4.6 (the v2.4.6 tag).

## File page changelog

# Wuber 2.4.7

This update covers everything since Wuber 2.4.6.

### Important

* **Full game restart needed:** this update adds new addon files (`Wuber/Net/DriverList.lua`, `Wuber/Net/Notes.lua`, `Wuber/Net/Heard.lua`, `Wuber/UI/Rider/ListBar.lua`, `Wuber/UI/Rider/HeardRows.lua`, `Wuber/UI/Notes.lua`, `Wuber/Drive/LineTest.lua` and `Wuber/Drive/Trust.lua`), so exit the game completely and start it again. A `/reload` is not enough.

### Changed

* **Skip requests that offer less than my price (drivers, on by default):** Settings, Driving, "Skip requests that offer less than my price". With Skip requests that offer less than my price on (Settings, Driving; on by default), Wuber does not invite or whisper someone in public chat or in a whisper who names a price below yours, like 70s when you ask 1g, and a helper in your crew does not pass it on. A request with no price, or one at or above yours, is answered as before.
* **Lowest price I accept (drivers, off until you set it):** Settings, Driving, "Lowest price I accept". With Skip requests that offer less than my price off, someone in public chat or in a whisper who offers less than your price, but at least your lowest price, gets the ride for what they offered. Wuber's one whisper back names their price (a line that starts with the word Deal, names the place and their price only, and tells them to whisper you "summon" and the place), and their ride, the payment Wuber expects and tips all use their price; your own price is never told to them. Less than your lowest price is skipped. The field is greyed out while Skip requests that offer less than my price is on.
* **Pause driving when I am away, in an instance or on a flight (drivers, on by default):** Settings, Driving, "Pause driving when I am away, in an instance or on a flight" (on by default; you can turn it off): while you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you, and a helper in your crew does not pass public requests on. The Drive screen says "Paused: away", "Paused: in an instance" or "Paused: on a flight". A public request that comes in during the pause is not kept as a lead. When you are back, out of the instance or landed, Wuber carries on by itself as it was before. Whether you are online as a driver is not changed.
* **What would this line do? (drivers, Settings, Driving, advanced):** a box where you type or paste a chat line, choose "Public chat" or "Whisper", and see what Auto mode would do with it: "Would invite", "Would hold as a lead", "Would skip" or "Would ignore", with a short reason. It uses the same reading Wuber uses for real lines, your price, "Lowest price I accept" and the pause. It sends nothing, invites nobody and changes no queue, lead or saved setting, and the line you type is not saved.
* **Show sellers heard in chat (riders, off until you turn it on):** Settings, Riding, "Show sellers heard in chat (preview)" (off until you turn it on): Home shows a block called "Heard in chat" under the drivers with players who offered a summon in public chat. They are not Wuber drivers: never in the driver list, on a map, in a count or in a ride, and Wuber cannot check them. A row lasts 5 minutes; nothing about them is saved or sent. The "Whisper" button sends one whisper from you, only when you click it. Not yet proven in the real game; needs a full restart.
* **Regulars (drivers, off by default):** Settings, Driving, "Regulars: rides needed" (1 to 99) and "Regulars: percent off" (1 to 50). Both are empty, so it is off, until you fill them in; if only one is filled in it stays off. With both set, a rider who has already had at least that many rides from you gets your price lowered by that percent. Wuber counts the rides in your own earnings log, never goes under its lowest fare, and a lower price the rider typed and you accepted still wins. The rider gets no new line about it: the lower price simply appears in your normal price message. Wuber saves nothing new about the rider.
* **Main window button on the small console (drivers):** The small floating console that shows while the main Wuber window is closed has a new "Main window" button on its own line under Pause and Close. A click opens the Wuber window on the Drive tab. In a fight it does nothing and says "Not in combat."; during a cinematic it says "Not during a cinematic." The console is one line taller. Its tooltip: "Main window: Open the full Wuber window on the Drive tab."
* **Long lines in the Trips list wrap (everyone, automatic):** The line under a trip's destination used to be cut short with "..." when it was too long. It now wraps onto a second line, and when any row wraps every row is one line taller so the list stays even. The words are unchanged. (#269)

* **Driver list for riders (everyone):** A "Sort: Price" / "Sort: Ready now" chip and a "Free only" chip sit above the driver rows on the Ride screen. A driver can add a short note that riders read on their row and on the Confirm card. Under the list, "Seen in the last 48 hours:" names places where two or more drivers were open (never a driver). Drivers set their own price and note, and Wuber can't check them. (full restart)
* **Note for riders (drivers, empty until you type one):** Settings, Driving, "Note for riders". Every Wuber user on your realm and faction sees it while you are open. A new note sends no message of its own; the next regular beacon carries it.
* **What riders see about you (drivers):** Settings, Driving, says in full what other players can see while you are open.
* **Show drivers' notes (riders, on by default):** Settings, Riding. Off hides every note.

### Fixed

* **Public chat lines (drivers, automatic):** Wuber now only lists someone from public chat when they ask for the place you serve. A public line with no place, an unclear place or a mage's portal ask, such as "LF mage portal", is ignored and no longer appears as a rider. Whispers are read as before, and lines for another place were already ignored.
* **Saved lifetime totals (everyone, automatic):** Wuber no longer shows an error when its saved lifetime totals are damaged or cut short (for example a saved record that has lost its drivers or places list). It counts the totals again from your saved trips. (#327)
* **Switching themes repaints in a steady order (#277).** There is no change you should see; it keeps the test records steady.

### Behind the scenes

* More automatic tests for modules, screens and settings pages, and a list of two game events the test game cannot show (the start and stop of a cinematic). Nothing about how the addon works changes.

## Short version

Wuber 2.4.7 lets a driver skip or accept lower offers, pauses driving while away, in an instance or on a flight, wraps long lines in the Trips list, and adds a "What would this line do?" box in Settings, Driving, and an off-by-default "Heard in chat" block on Home. This update adds new addon files, so a full game restart is needed, not just a `/reload`.

* **Prices (drivers):** "Skip requests that offer less than my price" (on by default) and "Lowest price I accept" (off until set).
* **Pause driving (drivers):** on by default while away, in an instance or on a flight.
* **Regulars (drivers):** an optional lower price for riders you have driven enough times (off until you set it).
* **Main window button (drivers):** the small floating console has a button that opens the Wuber window.
* **Public chat (drivers):** a line is only listed as a rider when it asks for the place you serve.
* **Trips (everyone):** a long line under a trip wraps onto a second line instead of ending in "...".

## Player test checklist

Things to try if you want to double-check. Every step says what you should see; if you see something else, please say what.

1. **Trips on a narrow window (everyone):** open Trips with a long line under a trip. It should wrap onto a second line, with every row evenly spaced.
2. **Themes:** switch between themes in Settings. The windows should look as before.
