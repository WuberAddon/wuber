# Wuber 2.4.7 (DRAFT: the wording is for the maintainer to approve)

This is everything since Wuber 2.4.5, the version players have now. Nothing here is in 2.4.5. The version number is the maintainer's to confirm. These changes have passed the automatic tests; they have not been tried in the real game by this draft.

This update adds no new addon file, so a `/reload` is enough; no full restart is needed.

## What changes, and what is on by default
- **Changes what you see without any setting:** the whisper a portal request gets (drivers), the minimap button next to a minimap-button collector, a long line under a trip in the Trips list, and when notes and the bell answer show behind the What's new card.
- **Settings:** one new switch, "Skip requests that offer less than my price" (Settings, Driving; on by default). "Also answer portal requests" is still on by default, and still needs "Whisper back to public requests" (on by default). Also new: "Lowest price I accept" (Settings, Driving; empty, so off, by default; used only while "Skip requests that offer less than my price" is off).
- The strings below are quoted as written in the code.

## For drivers
- Portal requests now get the normal summon whisper. When someone in public chat asks a mage for a portal to a place you serve, Wuber treats it like any summon request: the same one whisper, "Want a summon to <place>? Whisper me "summon <place>".", and the same group invite when "Invite public chat riders" is on (it is off by default). The separate portal whisper texts that came with 2.4.5 are gone, and the portal request no longer has a whisper of its own. What did not change: Wuber only answers when exactly one place you serve is named, never answers an offer to sell or a price (a line like "WTB port wine" is not read as a request), and keeps to its limit of 10 portal answers an hour inside the usual 30 whispers an hour. The setting is still Settings, Driving, "Also answer portal requests"; its tooltip now reads "Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests." (#261)
- Settings, Driving: "Skip requests that offer less than my price" (on by default). Its tooltip: "Wuber does not invite or whisper someone in public chat who offers less than your price, like 70s when you ask 1g. A request with no price still counts." A public line that names a price below your price (70s, 70 silver, 1g, 1.5g, 1g50s, 50c, free) gets no invite and no whisper, and a helper does not pass it to the crew leader. A bare number is no price.
- Settings, Driving: "Lowest price I accept" (a money field like your price, for example 70s; empty, so off, by default). Its tooltip: "Someone in public chat who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Needs Skip requests that offer less than my price off. Empty: off." It is greyed out while "Skip requests that offer less than my price" is on. With the skip switch off and a lowest price set, a public line that names a price below yours but at least your lowest price is taken at their price: their ride, the whispers they get, the payment Wuber expects, "Count a smaller payment as paid", tips and the price a crew helper passes to the leader all use their price, and your own price is never told to them. The one whisper back then reads a line that starts with the word Deal, names the place and their price only, and tells them how to go on by whispering you "summon" and the place A line below your lowest price is skipped like the skip switch does (no invite, no whisper, nothing passed on). No price, a price that cannot be read, or one at or above your price: your price, as before. The first price accepted from a person holds for that ride and that place; a second line with another price changes nothing. A lowest price at or above your own price does nothing.
- The crew relay is unchanged: when a helper passes a portal request to the crew leader, the leader answers it with the same normal summon whisper by the same rules.

## For everyone
- A minimap button collector can keep the Wuber button. If another addon has taken the Wuber minimap button into its own strip, Wuber leaves it where the collector put it instead of moving it back onto the minimap. (#262)
- Trips: a long line under a trip's destination (for example the line with the friend's name, the date and the minutes saved) now wraps onto a second line instead of being cut short with "...". When any row wraps, every row in the list is one line taller so the list stays even. The words are unchanged. (#269)
- Notes behind the What's new card: when you tap the bell (or "Tell me") for a place while the What's new card is open, "We'll tell you when a driver to <place> comes online" now shows at once; before, it waited until the card closed and was lost if the card stayed open more than 2 minutes. The background notes "favourite online", "driver to a watched place online" and "your bounty ended" are no longer dropped after 2 minutes behind the What's new card or the login tip card; they are kept, one per text, and show when the card closes. (#260)
- Themes: switching theme now repaints the windows in the same order every time. This is a small fix with no visible change you should notice; it keeps the test records steady. (#277)

## Behind the scenes
- The CurseForge page text (`docs/curseforge-page.md` and `release/curseforge-page.md`) describes the portal answer as "like any summon request: the same one whisper (and the same group invite when Invite public chat riders is on)".

## For developers
Nothing here is visible in the game.
- Test suite: guard tests for more modules (#259, #252, #263, #264, #271, #272, #278), real-click button probes for more screens (#265), more hunted promises for screens, commands and settings pages (#273, #279), a repair of the card-gate waits in those promises and of the layout sheet cover rule (#280).
- The known-unseen list now names the two cinematic events (CINEMATIC_START and CINEMATIC_STOP) with a reason (#270).

## Things to try if you want to double-check
- Portal requests: ask in public chat, from another character, for a mage portal to one place a driver serves. The driver should whisper once with the normal summon text above, and, with "Invite public chat riders" on, send a group invite with it. Check that a sale post and a line naming several places get nothing.
- The minimap button with a minimap-button collector addon: it should stay in the collector's strip after a reload and after login.
- Trips on a narrow window: a long line under a trip wraps onto a second line, and every row stays evenly spaced.
- Bell and held notes: open the What's new card, tap the bell for a place, and the answer should show at once.
- Switching themes in Settings: the windows should look as before.
