# Release notes 2.5.0 (CurseForge changelog box)

Paste everything below the line into the CurseForge changelog box for version 2.5.0. Keep it in step with `release/CHANGELOG-2.5.0.md` in the release.

---

# Wuber 2.5.0

Wuber 2.5.0 brings Wuber in nine languages (on for every player) and a new Clickers board.

### Important

* **Upgrading from 2.4.9: exit the game completely and start it again.** This update adds new addon files (the language files, `Core/Locale.lua` and the Clickers files). A `/reload` is not enough.

### New

* **Wuber now follows your game client's language:** German, French, Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean, Simplified Chinese and Traditional Chinese. An English client sees no change; any other client reads English as before. Every translation is machine-made, and corrections are welcome (see CONTRIBUTING.md, "Translations"). Russian, Korean and Chinese use the game's own font. Prefer English? Turn on "Show Wuber in English" in Settings (This window), or type `/wuber language off` and `/reload`; `/wuber language on` goes back. (#417, #418, #419, #420, #421)
* **Clickers board:** a Warlock whose crew is short can ask for clickers on the Crew page, and other players can offer to click from the new Clickers tab. On by default; Settings, Riding, "Show the Clickers board" turns it off. (#415)

### Fixed

* **Paused drivers (drivers):** a driver Wuber has paused by itself (away, in an instance, on a flight, crew short) now shows as paused to riders, in the console, the small console and `/wuber drive status`, and declines app requests. (#393, #416)
* **Earnings (drivers):** the "Try <day> <hour>" hint is no longer shown for a period with no rides and no open time, and on a German, French, Spanish (Spain), Portuguese or Russian client, the figures use a decimal comma.
* **Advertise (drivers):** greyed while the crew is not complete. (#371)
* **Advertise on other-language clients (drivers):** the button finds the game's channels by their local names. (#369)
* **Reading chat (drivers):** "im free now" is no longer read as an offer of nothing, and "5g, will tip 20s" reads as 5g. (#388, #382)
* **Payments (drivers):** a rider who pays in full is unblocked, a fare paid just after the rider left counts as a ride, a tip paid in a second trade counts as a tip, and junk requests can no longer delay a real rider's answer. (#381, #379, #383, #385)
* **Small screens:** the Crew page news line, the driver visibility lines in Settings and long paragraphs are no longer cut short, and the window refits when the game window or UI scale changes. (#367, #387, #413, #380)
* **Riders:** the pay button judges the fare left, a saved ride stays with the character that booked it, and a raincheck offer comes back after a reload or login. (#384, #389, #390)
* **Fights and Reduce motion:** leftover click areas do nothing in combat, and Coach tip and Spot outlines stand still with Reduce motion on. (#386, #377)
* **Long sessions:** two per-player tables no longer grow all day. (#376, #378)

### Behind the scenes

* The fake game can play clients in the nine languages; more guard and probe tests; the transcript baseline works on a release tree. Nothing about how the addon works changes. (#369, #392, #399, #405, #406, #407)
