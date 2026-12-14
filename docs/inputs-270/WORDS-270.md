# Wuber 2.7.0: every new player line, in one voice

14 Dec 2026, job 5276. Proposals only: nothing is built, pushed or posted. Every line needs the maintainer's yes.
The page to answer on: (a local file) (phones with the lines in place, a box per line, "Copy my answers"). This file is the same table.

**115 lines.** 43 are Stowaways lines the maintainer approved on 14 Dec at 12:03 and are left alone; 15 more were approved then, and a change is still suggested (they stay as approved unless he says switch); 14 other lines kept as proposed, 28 reworded, 15 new (nobody had proposed one). **101 need all nine languages** (deDE, esES, esMX, frFR, koKR, ptBR, ruRU, zhCN, zhTW), or 102 if every approved Stowaways line stays as it is; 5 reuse a line the game already has, so they are translated already; 7 are release text (English only); 1 is the list of place names.

## The voice
- Short, like an app on a phone: a fact, then what to do. "Nobody summons there right now", not "Nobody drives there right now."
- Wuber's own words, always the same one: **driver**, **open**, **summon**, **bounty** (never "wish"), **combat** (never "fight"), **yards** spelled out, **pick up** (never "catch" or "earn"), "Nothing is sent." for privacy.
- Warm where something good happens ("Nice one!", "Wait. There's another one!"), plain where it explains money or time.
- Honest numbers keep their hedge: "about", "at least", "at most", "usually".
- Contractions, as the game already uses ("you're", "it's", "there's").
- Never "free" about Wuber. No line names a Mage. No line points outside the game.

## Seven calls worth the maintainer's eye
Calls 2, 4 and 5 touch Stowaways lines he approved at 12:03: they switch only if he says so.
1. **"Wish" becomes "Pin a bounty" (20).** The plans say Wish; the game has called it a bounty since 2.6.
2. **"Find a summon" becomes "Get me there" (19, 52).** The button opens the place page; it does not book, and sometimes no driver is open.
3. **"Checked" becomes "counted" (5, 12, 13, 21).** "Checked" is our word; the player sees a count.
4. **"Hit!" becomes "Nice one!" (72)**, which the game already says; "Missed" becomes "Not quite" (74).
5. **"In a fight" becomes "combat" (62, 76)**, and a ghost gets its own line (63).
6. **"At most ... for each minute saved" (32), not "about":** minutes saved are a floor, so the price per minute is a ceiling.
7. **The verdict at the starting rate (34, 36):** at 10g an hour, 16 minutes are worth 2g 67s, so a 12g fare reads "Costs more than the time it saves" for most players until they move the slider. The words stay neutral; the starting rate itself is a product call.

## For the builders
- The Lua key is the English text, so a line the maintainer changes changes its key: build from the approved list, not from the plans.
- Placeholders: every line keeps the placeholders of the proposal it replaces, in the same order. Lines 25-40 were written with example numbers in the design and the brief; the %s there are new (a duration, a money amount or a place name, as the samples show).
- Lines 8 and 50 count Stowaways: they need a form for 1 ("1 Stowaway out today") and Russian's 2-4 form, the way "%d drivers open now" has them.
- Line 25 needs its plain twin "Fly to %s: %s" for a timed flight (no "about"), as the dial does today.
- Lines 19 and 52 are one key.
- Settings rows also carry a search-words key (like "value gold hour price fare cost money worth"); the new rows need one each. Not listed here: players never read it as a sentence.
- Creature names (Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag) stay as written in every language, per the Stowaways plan's pick.

## A. Ride page: the Explore card (lines 1-9)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 1 | new key | Card label, while it is the flight map only | FLIGHT MAP (Flight plan) | **FLIGHT MAP** | All nine | kept |
| 2 | new key | Card label, once Stowaways joins | (none proposed: the join brief names the page but not the card) (Brief 5285) | **EXPLORE** | All nine | new: New. One card on the Ride page, so one name. |
| 3 | new key | Card big line | %d of %d flight paths (Flight plan) | **%d of %d flight paths** | All nine | kept |
| 4 | new key | Card line | %d to go. A driver is open for %d of them now. (Flight plan) | **%d to go · %d with a driver open now** | All nine | reworded: Matches "%d drivers open now" and the dot Wuber already uses between facts. |
| 5 | new key | Card line, one continent counted | %s: %d of %d. %s: open a flight map there once. (Flight plan) | **%s: %d of %d. %s: open a flight map there to count it.** | All nine | reworded |
| 6 | new key | Card button | Fill my flight map (Flight plan) | **Fill my flight map** | All nine | kept |
| 7 | new key | Card, all learned (shown once) | All %d flight paths (Flight plan) | **All %d flight paths. Nice one!** | All nine | reworded |
| 8 | new key | Card line, once Stowaways joins | Flight map %d of %d · %d Stowaways out today (Brief 5285) | **Flight map %d of %d · %d Stowaways out today** | All nine, plus a form for 1 (and Russian 2-4) | kept |
| 9 | new key | Card, first run (only if the card shows before any flight map was opened; the plan hides it until then) | Open any flight map to start (Design 1.5) | **Open any flight map and Wuber starts counting** | All nine | reworded |

## B. Explore page: the flight map (lines 10-23)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 10 | new key | Page title, once Stowaways joins | Explore (Brief 5285) | **Explore** | All nine | kept |
| 11 | new key | Page title / shelf title | Flight map (Flight plan) | **Flight map** | All nine | kept |
| 12 | new key | Continent chip | %s: checked (Flight plan) | **%s: counted** | All nine | reworded: "Checked" is our word for it. The player sees a count, so "counted". |
| 13 | new key | Continent chip | %s: not checked yet (Flight plan) | **%s: not counted yet** | All nine | reworded |
| 14 | new key | Section | Driver open now (Flight plan) | **Driver open now** | All nine | kept |
| 15 | new key | Section | No driver right now (Flight plan) | **No driver right now** | All nine | kept |
| 16 | new key | Row, a driver near the flight master | %s, %d yd away (Flight plan) | **%s, %d yards away** | All nine | reworded: Wuber spells out "yards" today ("About %d yards."). |
| 17 | new key | Row, the ride if you go alone | Ride from %s (your nearest flight path): at least %d min (Flight plan) | **From %s, your nearest flight path: a ride of at least %d min** | All nine | reworded |
| 18 | new key | Row, no driver | Nobody drives there right now. (Flight plan) | **Nobody summons there right now** | All nine | reworded: Wuber already says "Nobody summons to %s right now". |
| 19 | new key | Row button (also on Stowaway spots) | Find a summon (Design 1.5, Stowaways plan) | **Get me there** | All nine (either wording) | SUGGESTED CHANGE: the same words were approved 14 Dec 12:03 for the Stowaway spots (line 52), so this stays "Find a summon" unless he says switch: It opens the place page; it does not book. Shorter, and true when no driver is open yet. One tick switches this and line 52 together. |
| 20 | existing key (already in nine languages) | Row button where no driver serves the place (design and mock; the plan leaves it to the place page) | Wish (Design 1.5, mock) | **Pin a bounty** | Already translated | reworded: Players know this as a bounty ("Pin a bounty" is on the Ride page today). "Wish" is only our word in the code. |
| 21 | new key | Footnote | Wuber learns your flight paths when you open a flight map. Nothing about them is sent to anyone. (Flight plan) | **Wuber counts your flight paths when you open a flight map. Nothing is sent.** | All nine | reworded: "Nothing is sent." is how Wuber says it elsewhere. |
| 22 | new key | Footnote 2 | Already have one of these? Open the flight map there once. (Flight plan) | **Got one of these already? Open the flight map there and it's ticked off.** | All nine | reworded |
| 23 | new key | Row, a missing flight path and a Stowaway in one place | %s: flight path and %s, %s (Brief 5285) | **%s: a flight path and %s, %s. One trip, two wins.** | All nine | reworded |

## C. Place page: time is gold (lines 24-40)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 24 | new key | Place page, block heading | On your own (Mock, design 1.6) | **On your own** | All nine | kept |
| 25 | new key | Place page, the flight you can take | Fly to Splintertree Post: about 7 min (Mock) | **Fly to %s: about %s** | All nine | reworded: A timed flight drops "about": "Fly to %s: %s" (two keys, as the dial does today). |
| 26 | new key | Place page, the ride after it | Then ride: at least 11 min (Mock) | **Then ride: at least %s** | All nine | reworded |
| 27 | new key | Place page, the sum | Total: at least 18 min (Mock) | **In all: at least %s** | All nine | reworded |
| 28 | new key | Place page, block heading | By summon (Mock, design 1.6) | **By summon** | All nine | kept |
| 29 | new key | Place page, summon time | Usually about 2 min once the driver is ready (Mock) | **Usually about %s once your driver is ready** | All nine | reworded |
| 30 | new key | Place page, booking, confirm: the saving | Saves at least 16 min (Design 1.6, brief 5274) | **Saves at least %s** | All nine | reworded |
| 31 | new key | Next to the saving: what that time is worth | worth about 2g 67s of your time (at 10g an hour) (Brief 5274) | **Worth at least %s of your time** | All nine | reworded: The saving is "at least", so its worth is "at least" too. The rate moves to its own line (35, 36). |
| 32 | new key | Next to the saving: the fare per minute | About 75s of gold per minute saved (Design 1.6, brief 5274) | **At most %s for each minute saved** | All nine | reworded: Minutes saved is a floor, so the cost per minute is a ceiling: "at most" is the honest word, "about" is not. |
| 33 | new key | Verdict, the time is worth more than the fare | Worth it at your rate (Brief 5274) | **Worth it at your rate** | All nine | kept |
| 34 | new key | Verdict, the fare is more | Costs more than your time is worth (Brief 5274) | **Costs more than the time it saves, at your rate** | All nine | reworded: Says what was compared and stays neutral. See the note about the default rate at the top. |
| 35 | new key | The rate, once the player has set it (the line opens Settings at the slider) | (your time: 10g an hour, change in Settings) (Brief 5274) | **Your time: %s an hour. Change it in Settings.** | All nine | reworded |
| 36 | new key | The rate, slider never moved | (10g an hour, the default: set yours in Settings) (Brief 5274) | **Your time: %s an hour to start with. Set "My time is worth" in Settings.** | All nine | reworded: Names the setting, as he asked. |
| 37 | new key | Place page, after the saving | After that you can fly here: about 9 min from Orgrimmar. (Design 1.6) | **Next time, fly here: about %s from %s.** | All nine | reworded |
| 38 | new key | Place page, small print | Times marked about are estimates from flight routes. Ride times are a straight line at mount speed, so the real ride is longer. (Mock) | **"About" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer.** | All nine | reworded: First sentence follows the dial tooltip Wuber has today. |
| 39 | new key | One-line form (dial tooltip, booking) | On your own: fly to Splintertree Post, about 7 min, then ride at least 11 min. (Design 1.6) | **On your own: fly to %s, about %s, then ride at least %s.** | All nine | reworded |
| 40 | new key | One-line form (dial tooltip, booking) | By summon: 12g, usually about 2 min. (Design 1.6) | **By summon: %s, usually about %s.** | All nine | reworded |

## D. Settings (lines 41-48)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 41 | existing key (already in nine languages) | Settings row (in the game today, unchanged) | My time is worth (In the game today) | **My time is worth** | Already translated | kept |
| 42 | new key | Its explanation (the earlier proposal is the line in the game today; the brief asks for one line on what the setting changes) | Wuber shows how much flying each summon saves. This turns that time into gold, so you can see if a fare is worth it. (In the game today, brief 5274) | **What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like.** | All nine | reworded: New wording for an existing row: needs his yes like any changed player text. |
| 43 | new key | Settings row | Flight map card (Flight plan) | **Flight map card** | All nine | kept |
| 44 | new key | Its explanation (none proposed; every Settings row has one) | (none proposed) (New) | **Shows the flight paths you're missing and who can summon you there. Nothing is sent.** | All nine | new: New. |
| 45 | new key | Settings row | Stowaways (Stowaways plan) | **Stowaways** | All nine | approved 14 Dec 12:03, left alone |
| 46 | new key | Its tooltip | Daily creatures to pick up at places around the world. Nothing is sent to anyone. (Stowaways plan) | **Little portal creatures to pick up around the world, in new spots every day. Nothing is sent.** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 47 | new key | Settings row | Easy pickups (Stowaways plan) | **Easy pickups** | All nine | approved 14 Dec 12:03, left alone |
| 48 | new key | Its tooltip | Easier games, always. You can still earn every creature. (Stowaways plan) | **Easier games, every time. You can still pick up every Stowaway.** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch): "Pick up", not "earn": one verb for the whole feature. |

## E. Explore page: Stowaways (lines 49-67)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 49 | new key | Shelf label | STOWAWAYS (Stowaways plan) | **STOWAWAYS** | All nine | approved 14 Dec 12:03, left alone |
| 50 | new key | Shelf big line | %d Stowaways out today (Stowaways plan) | **%d Stowaways out today** | All nine, plus a form for 1 (and Russian 2-4) | approved 14 Dec 12:03, left alone |
| 51 | new key | Shelf line, the rare one | Rare: %s, %s to %s (Stowaways plan) | **Rare: %s, %s to %s** | All nine | approved 14 Dec 12:03, left alone |
| 52 | same key as 19 | Spot row button, you are not there | Find a summon (Stowaways plan) | **Get me there** | Covered by 19 | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch): The same line as 19: one key, one translation, one tick. |
| 53 | new key | Spot row, you are there | A Stowaway is here! (Stowaways plan) | **A Stowaway is here!** | All nine | approved 14 Dec 12:03, left alone |
| 54 | new key | Spot row button | Pick it up (Stowaways plan) | **Pick it up** | All nine | approved 14 Dec 12:03, left alone |
| 55 | new key | Spot row, signal bars (tooltip) | Signal: %d of 5 (Stowaways plan) | **Signal: %d of 5** | All nine | approved 14 Dec 12:03, left alone |
| 56 | new key | Spot row, a zone spot | Anywhere in %s (Stowaways plan) | **Anywhere in %s** | All nine | approved 14 Dec 12:03, left alone |
| 57 | new key | Spot row, done | Already picked up here today (Stowaways plan) | **Picked up here today** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 58 | new key | Why not yet: in a dungeon | Step outside to look (Stowaways plan) | **Step outside to look** | All nine | approved 14 Dec 12:03, left alone |
| 59 | new key | Why not yet: on a flight | Land first (Stowaways plan) | **Land first** | All nine | approved 14 Dec 12:03, left alone |
| 60 | new key | Why not yet: wrong continent | Other continent (Stowaways plan) | **On another continent** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 61 | new key | Why not yet: no position yet | Finding you... (Stowaways plan) | **Finding you...** | All nine | approved 14 Dec 12:03, left alone |
| 62 | existing key (already in nine languages) | Why not yet: in combat | Not in a fight (Stowaways plan) | **Not in combat.** | Already translated (the approved "Not in a fight" would be a new key) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch): Wuber says "combat" everywhere else, and this exact line exists. |
| 63 | new key | Why not yet: dead or a ghost (the plan uses "Not in a fight" for this too) | Not in a fight (Stowaways plan) | **Back on your feet first** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch): Split from 62: a ghost is not in combat. Only needed if 62 switches. |
| 64 | new key | Rarity | Common (Stowaways plan) | **Common** | All nine | approved 14 Dec 12:03, left alone |
| 65 | new key | Rarity | Uncommon (Stowaways plan) | **Uncommon** | All nine | approved 14 Dec 12:03, left alone |
| 66 | new key | Rarity | Rare (Stowaways plan) | **Rare** | All nine | approved 14 Dec 12:03, left alone |
| 67 | new key | The surprise second one | Wait. There is another one. (Stowaways plan) | **Wait. There's another one!** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |

## F. The two games (lines 68-77)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 68 | new key | Game title | Give it a lift (Stowaways plan) | **Give it a lift** | All nine | approved 14 Dec 12:03, left alone |
| 69 | new key | Game hint | Hold the mouse button to raise the pad. Keep it under %s. (Stowaways plan) | **Hold the mouse button to lift the pad. Keep it under %s.** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 70 | new key | Game title | Repeat the address (Stowaways plan) | **Repeat the address** | All nine | approved 14 Dec 12:03, left alone |
| 71 | new key | Game hint | Watch the runes, then click them in the same order. (Stowaways plan) | **Watch the runes, then click them in the same order.** | All nine | approved 14 Dec 12:03, left alone |
| 72 | existing key (already in nine languages) | A good move | Hit! (Stowaways plan) | **Nice one!** | Already translated (the approved "Hit!" would be a new key) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch): "Hit!" next to a small creature reads as hitting it. "Nice one!" is already in the game. |
| 73 | new key | A very good move | Perfect! (Stowaways plan) | **Perfect!** | All nine | approved 14 Dec 12:03, left alone |
| 74 | new key | A miss | Missed (Stowaways plan) | **Not quite** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 75 | new key | After three misses | It giggles. Let's make it easier. (Stowaways plan) | **It giggles. Let's make it easier.** | All nine | approved 14 Dec 12:03, left alone |
| 76 | new key | A fight starts mid-game | Paused: you are in a fight (Stowaways plan) | **Paused: you're in combat** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 77 | new key | After the fight (the game waits for the player's click; no line proposed) | (none proposed) (New) | **Click to carry on** | All nine | new: New. The plan resumes on a click but gives it no words. |

## G. Picked up, and the Passenger list (lines 78-102)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 78 | new key | Payoff | Picked up! (Stowaways plan) | **Picked up!** | All nine | approved 14 Dec 12:03, left alone |
| 79 | new key | Payoff, no misses | Clean pickup (Stowaways plan) | **Clean pickup** | All nine | approved 14 Dec 12:03, left alone |
| 80 | new key | Payoff | Best time: %s (Stowaways plan) | **Best time: %s** | All nine | approved 14 Dec 12:03, left alone |
| 81 | new key | Payoff | %s joined your Passenger list (Stowaways plan) | **%s joined your Passenger list** | All nine | approved 14 Dec 12:03, left alone |
| 82 | new key | List title | Passenger list (Stowaways plan) | **Passenger list** | All nine | approved 14 Dec 12:03, left alone |
| 83 | new key | List line | %d of %d picked up (Stowaways plan) | **%d of %d picked up** | All nine | approved 14 Dec 12:03, left alone |
| 84 | new key | List entry, the count | x%d (Stowaways plan) | **x%d** | All nine | approved 14 Dec 12:03, left alone |
| 85 | new key | List entry | First picked up: %s, %s (Stowaways plan) | **First picked up: %s, %s** | All nine | approved 14 Dec 12:03, left alone |
| 86 | new key | List entry, not yet | Not picked up yet (Stowaways plan) | **Still out there** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 87 | new key | Hint while it is a silhouette: Fizzle | Likes thunderstorms. Out all day. (Stowaways plan) | **Likes thunderstorms. Out all day.** | All nine | approved 14 Dec 12:03, left alone |
| 88 | new key | Hint while it is a silhouette: Hitch | Waits where the roads meet. (Stowaways plan) | **Waits where the roads meet.** | All nine | approved 14 Dec 12:03, left alone |
| 89 | new key | Hint while it is a silhouette: Shortcut | Knows a quicker way. Always. (Stowaways plan) | **Knows a quicker way. Always.** | All nine | approved 14 Dec 12:03, left alone |
| 90 | new key | Hint while it is a silhouette: Backseat | Has a map. Has opinions. (Stowaways plan) | **Has a map. Has opinions.** | All nine | approved 14 Dec 12:03, left alone |
| 91 | new key | Hint while it is a silhouette: Roundabout | Goes round and round the hills. (Stowaways plan) | **Goes round and round the hills.** | All nine | approved 14 Dec 12:03, left alone |
| 92 | new key | Hint while it is a silhouette: Detour | Never takes the straight road. (Stowaways plan) | **Never takes the straight road.** | All nine | approved 14 Dec 12:03, left alone |
| 93 | new key | Hint while it is a silhouette: Layover | Naps wherever it lands. (Stowaways plan) | **Naps wherever it lands.** | All nine | approved 14 Dec 12:03, left alone |
| 94 | new key | Hint while it is a silhouette: Jetlag | Only out when it should be asleep. (Stowaways plan) | **Only out when it should be asleep.** | All nine | approved 14 Dec 12:03, left alone |
| 95 | new key | Its line once picked up: Fizzle | "Did someone order a spark?" (Stowaways plan) | **"Did someone order a spark?"** | All nine | approved 14 Dec 12:03, left alone |
| 96 | new key | Its line once picked up: Hitch | "Going my way?" (Stowaways plan) | **"Going my way?"** | All nine | approved 14 Dec 12:03, left alone |
| 97 | new key | Its line once picked up: Shortcut | "Trust me, it's faster." (Stowaways plan) | **"Trust me, it's faster."** | All nine | approved 14 Dec 12:03, left alone |
| 98 | new key | Its line once picked up: Backseat | "You missed the turn." (Stowaways plan) | **"You missed the turn."** | All nine | approved 14 Dec 12:03, left alone |
| 99 | new key | Its line once picked up: Roundabout | "Wheee. Again!" (Stowaways plan) | **"Wheee! Again!"** | All nine (either wording) | SUGGESTED CHANGE to a line approved 14 Dec 12:03 (stays as approved unless he says switch) |
| 100 | new key | Its line once picked up: Detour | "Scenic route it is." (Stowaways plan) | **"Scenic route it is."** | All nine | approved 14 Dec 12:03, left alone |
| 101 | new key | Its line once picked up: Layover | "Five more minutes." (Stowaways plan) | **"Five more minutes."** | All nine | approved 14 Dec 12:03, left alone |
| 102 | new key | Its line once picked up: Jetlag | "What day is it?" (Stowaways plan) | **"What day is it?"** | All nine | approved 14 Dec 12:03, left alone |

## H. /wuber &lt;place>, and the new places (lines 103-104)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 103 | new key | Login tip (none proposed; the build adds no line: a word Wuber cannot place opens "Where to?" with your words in the box) | (none proposed) (New) | **Know where you're going? Type /wuber tanaris or /ride booty bay.** | All nine | new: New, and optional: without it nothing tells players the command exists. Job 5278 decides where hints show. |
| 104 | place names, not a key | 27 new places for both factions (names, not sentences): Sentinel Hill, Lakeshire, Thelsamar, The Sepulcher, Darkshire, Refuge Pointe, Aerie Peak, Nethergarde Keep, Chillwind Camp, Flame Crest, Morgan's Vigil, Rog'mar, Tidegear Coast, Powderfuse Port, Farholde Keep, Rut'theran Village, Astranaar, Thalanaar, Stonetalon Peak, Nijel's Point, Bloodvenom Post, Zoram'gar Outpost, Talrendis Point, Talonbranch Glade, Camp Taurajo, Summit of Eternity, Tainted Foothills | (the game's own names, as on the work-in-progress branch) (Job 5266 branch) | **(the game's own names: nothing to reword)** | No: names as the game spells them | new: Shown as the game spells them. Towns stay in English in every language today; these follow that. |

## I. What's new card and release notes (lines 105-115)

| # | Key | Where | Earlier proposal | My line | Nine languages? | Note |
|---|---|---|---|---|---|---|
| 105 | new key | What's new card, title | (follows "What's new in Wuber 2.6") (Pattern) | **What's new in Wuber 2.7** | All nine | new |
| 106 | new key | What's new card, line 1 | (none proposed yet) (New) | **Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time.** | All nine | new: New. Job 5278 designs the card; this is the wording for it. |
| 107 | new key | What's new card, line 2 | (none proposed yet) (New) | **Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list.** | All nine | new: New. |
| 108 | existing key (already in nine languages) | What's new card, line 3 | Exit the game completely and start it again once: this update adds new files. (In the game today) | **Exit the game completely and start it again once: this update adds new files.** | Already translated | kept |
| 109 | release text (English only) | Changelog: flight map | (feature in one sentence, per brief) (New) | **Wuber now knows which flight paths your character has. The new Explore page lists the ones you're missing, with an open driver and a price where there is one. Horde and Alliance each see their own.** | No: English only | new |
| 110 | release text (English only) | Changelog: time is gold | (none proposed) (New) | **Fly or summon? is now honest about flight paths you don't have: it counts the flight to your nearest one plus the ride, and tells you if the fare is worth it at your own rate. Set yours in Settings, "My time is worth".** | No: English only | new |
| 111 | release text (English only) | Changelog: Stowaways | (feature in two sentences, per brief) (New) | **Stowaways: little portal creatures that fell out of summons now turn up at places around the world, in new spots every day. Go there, win a short game and add them to your Passenger list. Eight to find, the same for Horde and Alliance.** | No: English only | new |
| 112 | release text (English only) | Changelog: /wuber &lt;place> | (none proposed) (New) | **Type /wuber tanaris or /ride booty bay to jump straight to a place. Typos are forgiven. Booking still takes your own click.** | No: English only | new |
| 113 | release text (English only) | Changelog: new places | (none proposed) (New) | **27 more towns with a flight master are now places you can be summoned to, for both factions. Each character sees the places its own faction can use.** | No: English only | new |
| 114 | release text (English only) | Changelog: finding drivers (only the parts whose fix merges and whose report proves it) | (none proposed) (New) | **Finding drivers: riders with room for only one more chat channel see open drivers sooner, a driver removed from a Wuber channel finds the way back by itself, and nobody waits two minutes for the driver list after opening Wuber.** | No: English only | new: Three fixes still in progress (the network cells, the kicked driver, the full answer). Cut any clause whose fix does not land. |
| 115 | release text (English only) | Changelog: closing line | (none proposed) (New) | **Everything new runs on your own PC. Wuber sends nothing new.** | No: English only | new |

## Later, not in 2.7.0
Seven lines from the design with no 2.7.0 job, so they are in the same voice when their turn comes.

| # | Where | Earlier proposal | My line | Note |
|---|---|---|---|---|
| L1 | After the summon (no 2.7.0 job yet) | Flight master: 140 yd north-east | **Flight master: %d yards %s** | Eight compass words need translating too. |
| L2 | After the summon | Talk to the flight master to learn the path. | **Talk to the flight master to learn the path.** |  |
| L3 | After the summon | Learned: Everlook. 28 of 35. | **%s learned! %d of %d.** |  |
| L4 | After the summon | 1 more near here: Bloodvenom Post | **One more near here: %s** |  |
| L5 | Drive page (2.7.1) | Stowaway spots today: Feralas, Tanaris. Rare: Winterspring 19:00 | **Stowaways today: %s. Rare: %s, %s** |  |
| L6 | Helper, voice (later) | Copied. In the game: Enter, Ctrl+V, Enter. | **Copied. In the game, press Enter, Ctrl+V, Enter.** | Helper text, not the addon. |
| L7 | Postcards (2.7.x) | Gadgetzan · Tanaris · first visit | **%s · %s · first visit** |  |

## Lines already in the game that these sit beside (unchanged, listed so the voice can be compared)
- "Summon is %s faster" / "Summon is about %s faster", "Saves about %s of flying", "Worth about %s of your time", "Change what your time is worth in Settings.", "Fly or summon?"
- "Nobody summons to %s right now", "%d drivers open now", "Pin a bounty", "A bounty is a wish, not a payment."
- "Not in combat.", "Leave combat first.", "Nice one!", "Nothing is sent.", "About %d yards. About %d min (a guess)."

## Where the lines came from
(a local file) (words table), (a local file) (words table), (a local file) (1.5, 1.6, 2.5, 3, 4), the mock (a local file), briefs 5262, 5266, 5267, 5274 and 5285, and the worktrees of the 2.7.0 branches (none adds a player line yet; the network and fix branches add none at all). Jobs 5277 (Stowaways world) and 5278 (first five minutes) had written nothing when this was made: their lines should come through this same table.
