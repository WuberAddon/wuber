# Wuber 2.4.7 (DRAFT: the wording is for the maintainer to approve)

This is everything since Wuber 2.4.6 (the v2.4.6 tag). Nothing here is in 2.4.6. The version number is the maintainer's to confirm. These changes have passed the automatic tests; they have not been tried in the real game by this draft.

This update adds no new addon file, so a `/reload` is enough; no full restart is needed.

## What changes, and what is on by default
- **Changes what you see without any setting:** a long line under a trip in the Trips list.
- **Settings:** one new switch, "Skip requests that offer less than my price" (Settings, Driving; on by default). Also new: "Lowest price I accept" (Settings, Driving; empty, so off, by default; used only while "Skip requests that offer less than my price" is off).
- **Settings, also new:** "Pause driving when I am away, in an instance or on a flight" (on by default; you can turn it off): while you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you, and a helper in your crew does not pass public requests on. The Drive screen says "Paused: away", "Paused: in an instance" or "Paused: on a flight". A public request that comes in during the pause is not kept as a lead. When you are back, out of the instance or landed, Wuber carries on by itself as it was before. Whether you are online as a driver is not changed. Its tooltip: "While you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. It carries on by itself when you are back. Whether you are online as a driver is not changed."
- The strings below are quoted as written in the code.

## For drivers
- Settings, Driving: "Skip requests that offer less than my price" (on by default). Its tooltip: "Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts." A public line or a whisper that names a price below your price (70s, 70 silver, 1g, 1.5g, 1g50s, 50c, free) gets no invite and no whisper, and a helper does not pass it to the crew leader. A bare number is no price.
- Settings, Driving: "Lowest price I accept" (a money field like your price, for example 70s; empty, so off, by default). Its tooltip: "Someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Needs Skip requests that offer less than my price off. Empty: off." It is greyed out while "Skip requests that offer less than my price" is on. With the skip switch off and a lowest price set, a public line or a whisper that names a price below yours but at least your lowest price is taken at their price: their ride, the whispers they get, the payment Wuber expects, "Count a smaller payment as paid", tips and the price a crew helper passes to the leader all use their price, and your own price is never told to them. The one whisper back then reads a line that starts with the word Deal, names the place and their price only, and tells them how to go on by whispering you "summon" and the place. A line below your lowest price is skipped like the skip switch does (no invite, no whisper, nothing passed on). No price, a price that cannot be read, or one at or above your price: your price, as before. The first price accepted from a person holds for that ride and that place; a second line with another price changes nothing. A lowest price at or above your own price does nothing.

## For everyone
- Trips: a long line under a trip's destination (for example the line with the friend's name, the date and the minutes saved) now wraps onto a second line instead of being cut short with "...". When any row wraps, every row in the list is one line taller so the list stays even. The words are unchanged. (#269)
- Themes: switching theme now repaints the windows in the same order every time. This is a small fix with no visible change you should notice; it keeps the test records steady. (#277)

## For developers
Nothing here is visible in the game.
- Test suite: guard tests for more modules, real-click button probes for more screens, more hunted promises for screens, commands and settings pages, and a repair of the card-gate waits in those promises and of the layout sheet cover rule.
- The known-unseen list now names the two cinematic events (CINEMATIC_START and CINEMATIC_STOP) with a reason (#270).

## Things to try if you want to double-check
- Trips on a narrow window: a long line under a trip wraps onto a second line, and every row stays evenly spaced.
- Switching themes in Settings: the windows should look as before.
