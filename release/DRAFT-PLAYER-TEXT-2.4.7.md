# Wuber 2.4.7: player text (DRAFT: the wording is for the maintainer to approve)

Player-facing text for the next version, written from the technical draft in `release/DRAFT-CHANGELOG-2.4.7.md`. The draft wins wherever the two differ. The version number is the maintainer's to confirm. This text covers only what changed since Wuber 2.4.5, which players already have.

## File page changelog

# Wuber 2.4.7

This update covers everything since Wuber 2.4.5.

### Important

* **No full restart needed:** this update adds no new file, so a `/reload` (or a normal login) is enough.

### Changed

* **Portal requests get the normal summon whisper (drivers, automatic):** When someone in public chat asks a mage for a portal to a single place you serve, Wuber now treats it like any summon request. It sends the same one whisper, "Want a summon to <place>? Whisper me "summon <place>".", and the same group invite when "Invite public chat riders" is on (it is off by default). The separate portal whisper texts from 2.4.5 are gone. (#261)
* **Skip requests that offer less than my price (drivers, on by default):** Settings, Driving, "Skip requests that offer less than my price". With Skip requests that offer less than my price on (Settings, Driving; on by default), Wuber does not invite or whisper someone in public chat or in a whisper who names a price below yours, like 70s when you ask 1g, and a helper in your crew does not pass it on. A request with no price, or one at or above yours, is answered as before.
* **Lowest price I accept (drivers, off until you set it):** Settings, Driving, "Lowest price I accept". With Skip requests that offer less than my price off, someone in public chat or in a whisper who offers less than your price, but at least your lowest price, gets the ride for what they offered. Wuber's one whisper back names their price (a line that starts with the word Deal, names the place and their price only, and tells them to whisper you "summon" and the place), and their ride, the payment Wuber expects and tips all use their price; your own price is never told to them. Less than your lowest price is skipped. The field is greyed out while Skip requests that offer less than my price is on.
* **Pause driving when I am away, in an instance or on a flight (drivers, on by default):** Settings, Driving, "Pause driving when I am away, in an instance or on a flight" (on by default; you can turn it off): while you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you, and a helper in your crew does not pass public requests on. The Drive screen says "Paused: away", "Paused: in an instance" or "Paused: on a flight". A public request that comes in during the pause is not kept as a lead. When you are back, out of the instance or landed, Wuber carries on by itself as it was before. Whether you are online as a driver is not changed.
* **Show sellers heard in chat (riders, off until you turn it on):** Settings, Riding, "Show sellers heard in chat (preview)" (off until you turn it on): Home shows a block called "Heard in chat" under the drivers with players who offered a summon in public chat. They are not Wuber drivers: never in the driver list, on a map, in a count or in a ride, and Wuber cannot check them. A row lasts 5 minutes; nothing about them is saved or sent. The "Whisper" button sends one whisper from you, only when you click it. Not yet proven in the real game; needs a full restart.
* **Where to find it:** Settings, Driving, "Also answer portal requests". It is still on by default, still needs "Whisper back to public requests" (on by default), and is greyed out while that one is off. Its tooltip now reads: "Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests."
* **Limits are unchanged:** Wuber only answers when exactly one place you serve is named. It never answers an offer to sell or a price, so a line like "WTB port wine" is not read as a request. Portal answers are capped at 10 an hour, inside the usual 30 whispers an hour. A helper in your crew that passes a portal request to the leader gets the same normal summon whisper from the leader.
* **The bell answer and held notes no longer wait behind the What's new card (everyone, automatic):** When you tap the bell (or "Tell me") for a place while the What's new card is open, "We'll tell you when a driver to <place> comes online" now shows at once. Before, it waited until the card closed, and was lost if the card stayed open more than 2 minutes. The notes "favourite online", "driver to a watched place online" and "your bounty ended" are no longer dropped after 2 minutes behind the What's new card or the login tip card; they show when the card closes. (#260)
* **Long lines in the Trips list wrap (everyone, automatic):** The line under a trip's destination used to be cut short with "..." when it was too long. It now wraps onto a second line, and when any row wraps every row is one line taller so the list stays even. The words are unchanged. (#269)

### Fixed

* **The minimap button stays in a minimap-button collector (#262).** If another addon has taken Wuber's minimap button into its own strip, Wuber now leaves it there instead of moving it back onto the minimap.
* **Switching themes repaints in a steady order (#277).** There is no change you should see; it keeps the test records steady.

### Behind the scenes

* The CurseForge page text describes the portal answer as being like any summon request: the same one whisper and the same group invite when "Invite public chat riders" is on.
* More automatic tests for modules, screens and settings pages, and a list of two game events the test game cannot show (the start and stop of a cinematic). Nothing about how the addon works changes.

## Short version

Wuber 2.4.7 changes how a driver answers a portal request: the answer is now the normal summon whisper, with the same invite. It also shows the bell answer and held notes at once instead of losing them behind the What's new card, keeps the minimap button in a collector and wraps long lines in the Trips list. No full restart is needed.

* **Portal requests (drivers):** one normal summon whisper, "Want a summon to <place>? Whisper me "summon <place>"." Settings, Driving, "Also answer portal requests" still switches it.
* **Bell and held notes (everyone):** the bell answer shows at once with the What's new card open, and held notes are no longer lost.
* **Minimap button:** stays where a minimap-button collector put it.
* **Trips (everyone):** a long line under a trip wraps onto a second line instead of ending in "...".

## Player test checklist

Things to try if you want to double-check. Every step says what you should see; if you see something else, please say what.

1. **Portal request (drivers):** with "Also answer portal requests" on and a place you serve, have someone in public chat ask for a mage portal to that one place. Check that Wuber whispers once with the text above (not a different portal text), and that a group invite goes out with it only if "Invite public chat riders" is on. A sale post and a line naming several places should get nothing.
2. **Minimap button with a collector (everyone):** with a minimap-button collector addon that takes Wuber's button, reload and log in again. The button should stay in the collector's strip.
3. **Trips on a narrow window (everyone):** open Trips with a long line under a trip. It should wrap onto a second line, with every row evenly spaced.
4. **Bell answer (everyone):** with the What's new card open, tap the bell for a place. "We'll tell you when a driver to <place> comes online" should show at once.
5. **Themes:** switch between themes in Settings. The windows should look as before.
