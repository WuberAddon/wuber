# Wuber 2.5.0

This is everything since Wuber 2.4.9 (the v2.4.9 tag), newest first. Nothing here is in 2.4.9. These changes have passed the automatic tests in the test game; they have not all been tried in the real game yet.

**Upgrading from 2.4.9: a full game restart is needed.** This update adds new addon files (`Wuber/Core/Locale.lua`, `Wuber/Locales/deDE.lua`, `Wuber/Locales/esES.lua`, `Wuber/Locales/esMX.lua`, `Wuber/Locales/frFR.lua`, `Wuber/Locales/koKR.lua`, `Wuber/Locales/ptBR.lua`, `Wuber/Locales/ruRU.lua`, `Wuber/Locales/zhCN.lua`, `Wuber/Locales/zhTW.lua`, `Wuber/Net/Clickers.lua` and `Wuber/UI/Clickers.lua`), so the game needs a full restart, not just a `/reload`. Exit the game completely and start it again.

## What changes, and what is on by default
- **Translations for nine languages are inside, but not switched on:** German, French, Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean, Simplified Chinese and Traditional Chinese. Every game still reads English. To try the language of your game, type `/wuber language on` (then `/reload` if the words do not change at once); `/wuber language off` goes back to English, and `/wuber language` says what is shown. The Russian, Korean and Chinese letters have not been checked in the real game yet. **Every translation is machine-made, and corrections are welcome:** see CONTRIBUTING.md, "Translations".
- **The Clickers board is new and on by default:** a fourth tab lists Warlocks who cannot open yet because their crew is short, and you can offer to click for them. Settings, Riding, "Show the Clickers board" turns it off.
- **Drivers:** nothing about the crew rule changes (Open still needs 2 others in your group), but the places that show a driver as paused now agree with each other.

## For drivers
- **Clickers wanted:** a Warlock whose crew is short can tick "Ask for clickers" on the Crew page. Players who offer to click show up on the Crew page, and "Add to crew" adds one as a helper. It asks only now and then, stops when your crew is complete, and never touches the driver list, Open, booking or Auto mode. (#415)
- **A driver Wuber has paused by itself shows as paused to riders:** while you are away, in an instance, on a flight, or short of crew, riders now see you as paused instead of open. Before, you were listed first with Request enabled and the request was never accepted, and on a flight your pin travelled across the map. (#393)
- **Every place now agrees that you are paused:** the console status line, the small console's summary and `/wuber drive status` count the automatic pause as a pause; a request made in the Wuber app is declined with "closed" while you are paused; a public-chat buyer relayed by a crew window is ignored while you are paused; and a rider whose ride you already accepted keeps you showing as paused (not open) if the crew drops short. (#416)
- **Advertise is greyed while the crew is not complete:** the Advertise button, and `/wuber drive ad`, now say "No adverts while your crew is not complete." instead of posting an advert for a driver who cannot take anyone. It is live again the moment the crew is complete. (#371)
- **"I'm free now" is no longer read as an offer of nothing:** a rider who writes "wtb summon to uc, im free now" (free meaning available) used to be skipped as a low offer. Such lines now carry no price. A line that asks for a free summon, like "for free" or "free port to uc", still reads as an offer of nothing. (#388)
- **A price followed by a tip is read as the price:** "wtb summon to uc 5g, will tip 20s" used to be read as 20s, so the rider could be skipped or charged 20s. It now reads 5g. (#382)
- **A rider who pays in full is unblocked:** a rider who left the group and traded the whole fare a moment later stayed on the blocked list with "you left without paying last time". Paying the fare in full now unblocks them. (#381)
- **A fare paid just after the rider left now counts as a ride:** the gold already counted, but the lifetime rides (which also feed your driver rank) did not. (#379)
- **A tip paid in a second trade counts as a tip:** the Earnings page counted it, but the customer's row said "no tip". (#383)
- **A driver's replies to junk requests are capped:** whispers from other players asking for rides under the minimum fare, or accepting rides nobody asked for, can no longer fill your send queue and delay a real rider's answer. (#385)
- **The Crew page wraps a member's news line:** with "Share notes with my own accounts" off, "not heard lately · not in your group" is no longer cut short. (#367)
- **The Earnings page no longer suggests a time to try when it has nothing to go on:** the "Try <day> <hour>" hint is not shown for a period with no rides and no open time.
- **Earnings figures use a decimal comma in five languages:** on a German, French, Spanish (Spain), Portuguese or Russian client with the language switched on, figures such as "1,7g" and "2,4 h" are written with a comma. English and the other languages keep the point; the saved target and the gold you type are not changed.
- **The driver visibility lines in Settings fit small windows:** the block that tells a driver what other players can see about them is no longer cut off at 1024x768 and 1366x768. (#387)

## For riders
- **Pay judges the fare left, not the whole fare:** after paying 20s of a 50s fare, the pay button no longer says "You need 50s." when you hold the 30s that is left. (#384)
- **A saved ride belongs to the character that booked it:** logging in on another character of the same account no longer shows that character as being on the first one's ride. (#389)
- **A raincheck offer comes back after a reload or login:** the card with Accept and No thanks is shown again while the offer is still open for its 30 minutes. (#390)

## For everyone
- **Translations for nine languages (see above):** the language files, the lookup that reads them and the conversion of the screens: top-level windows, settings and themes (#421), the rider screens (#418), the driver's and the network's words (#419, #420), on the language files (#417) and the language gate (#391). The Clickers board's words are translated too. Text boxes grow or wrap to fit a longer translation; in English nothing moves.
- **The Advertise button finds the game's channels on other-language clients:** on a German client "Allgemein" and "Handel" were not found, and the button said to join Trade or General first. It now knows the local channel names. (#369)
- **Long paragraphs keep their last words:** on a small screen, a list row's second line, a Settings note or the What's new card could lose its last words to "...". The game's own measurement now decides the height. (#413)
- **Wuber refits when the game window changes:** making the game window smaller, or changing the UI scale, with Wuber open no longer leaves the window running off the screen. (#380)
- **Leftover click areas do nothing in a fight:** an invisible click area left over when a window is closed or dragged away in combat could still cancel a booked ride on a click in the empty spot. It now does nothing. (#386)
- **Reduce motion stills the outlines too:** the violet outline round a Coach tip's target and the gold outline of a Spot no longer pulse while Reduce motion is on. (#377)
- **Long sessions use less memory:** two per-player tables of the whisper fallback (#376) and the flight-price exchange (#378) forget players after a while instead of growing all day.

## For developers
Nothing here is visible in the game.
- The offline fake game can now play a German, French, Spanish, Portuguese, Russian, Korean or Chinese client, so language bugs show in tests (#369).
- The behaviour-transcript baseline works again on a release tree (#392).
- Each pull request can carry its own changelog line in `release/changes/`, and `tools/release-warm.py` builds the changelog and player text drafts from them, so pull requests no longer conflict over the changelog.
- New guard, mutation, button-probe and pinned-API tests, a crew-rule bug-hunt and a study of other summon addons' features (#399, #400, #405, #406, #407).

## Things to try if you want to double-check
- On a client in one of the nine languages, type `/wuber language on`: the Wuber screens read in that language; `/wuber language off` goes back to English. Without it, every client reads English.
- As a Warlock with no crew: tick "Ask for clickers" on the Crew page; on a second account, open the Clickers tab and press "Offer to click".
- As an open driver, fly a flight path: a rider's list shows you as paused, and as open again once you land.
- Shrink the game window with Wuber open: the window refits.

## Maintainer notes (not for players; not copied to CurseForge)
- **LANGUAGES ON IN THIS RELEASE: (filled in by the maintainer; none on this branch, `W.Locale.ON` is empty)**
- The change that switches languages on adds its own lines to this file, to `docs/release-notes-2.5.0.md` and to the What's new card, and rewrites the first bullet under "What changes" (it says no language is on).
- Words that need the maintainer's yes: the What's new card, the first two bullets under "What changes", the two Earnings bullets, and the bullets for #371, #388, #393, #415 and #416 (merged as drafts).
