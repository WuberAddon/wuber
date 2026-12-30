# Wuber's translation keys

Written by `lua5.1 tools/i18n/i18n.lua keysmd`; do not edit by hand (context notes: `docs/localisation/notes.lua`,
widths: `docs/localisation/widths.lua`). Each key is the English text exactly as the code writes it. How to
translate: `docs/localisation/README.md`; the shared words: `docs/localisation/GLOSSARY.md`.

Columns: **where** is the file and line that first shows it (and how many other places use it);
**kind**: `label` (a short text on a button, tab or heading: keep it short), `sentence`, `format` (holds
places a name or number fills: keep each `%s` / `%d` of the same kind, or number them all `%2$s %1$d`),
`plural` (one form of W.Plural; Russian also has `plural few:`), `context` (`context: text`: translate
the text after the colon in that meaning), `pending` (the code still shows it in English as it is; it will
use this key once converted); **places**: the format places to keep; **max**: the most characters that fit,
where known (else keep a label within about 1.3 times the English); **notes**: context, and where a game
word comes from the client instead.

4749 keys (ruRU has 77 more: the plural few forms).

| key | where | kind | places | max | notes |
|---|---|---|---|---|---|
| off | Core/Registry.lua:211 (+3) | label |  |  |  |
| on | Core/Registry.lua:211 (+1) | label |  |  |  |
| short month: Apr | Core/Locale.lua:244 | context |  |  |  |
| short month: Feb | Core/Locale.lua:244 | context |  |  |  |
| short month: Jan | Core/Locale.lua:244 | context |  |  |  |
| short month: Mar | Core/Locale.lua:244 | context |  |  |  |
| short month: Aug | Core/Locale.lua:245 | context |  |  |  |
| short month: Jul | Core/Locale.lua:245 | context |  |  |  |
| short month: Jun | Core/Locale.lua:245 | context |  |  |  |
| short month: May | Core/Locale.lua:245 | context |  |  |  |
| short month: Dec | Core/Locale.lua:246 | context |  |  |  |
| short month: Nov | Core/Locale.lua:246 | context |  |  |  |
| short month: Oct | Core/Locale.lua:246 | context |  |  |  |
| short month: Sep | Core/Locale.lua:246 | context |  |  |  |
| short date: %d %s | Core/Locale.lua:252 | context | d s |  |  |
| Someone | Core/Locale.lua:422 (+1) | label |  |  |  |
| The game client is in English: Wuber shows English. | Core/Locale.lua:475 | sentence |  |  |  |
| Wuber shows English, as you chose. /wuber language on goes back to %s (%s), after a /reload. | Core/Locale.lua:479 | format | s s |  |  |
| Wuber shows English after a /reload. /wuber language on keeps %s (%s). | Core/Locale.lua:481 | format | s s |  |  |
| Wuber shows %s (%s). /wuber language off shows English instead, after a /reload. | Core/Locale.lua:483 | format | s s |  |  |
| Wuber shows %s (%s) after a /reload. /wuber language off keeps English. | Core/Locale.lua:485 | format | s s |  |  |
| Language test on: Wuber shows %s (%s). /wuber language off goes back to English. | Core/Locale.lua:488 | format | s s |  |  |
| Language test on: Wuber shows %s (%s) after a /reload. | Core/Locale.lua:490 | format | s s |  |  |
| Wuber shows English: %s (%s) is not switched on yet. /wuber language on tries it. | Core/Locale.lua:492 | format | s s |  |  |
| Thank you, {driver}! o/ | Core/Base.lua:1227 (+2) | label |  |  | glossary: driver |
| Neutral | Core/Base.lua:558 | pending, label |  |  |  |
| Apotheker Deadhawk | Core/Base.lua:580 | pending, label |  |  |  |
| Assi Osborn | Core/Base.lua:580 | pending, label |  |  |  |
| Barrie Cinque | Core/Base.lua:580 | pending, label |  |  |  |
| Bungus Enjoyer | Core/Base.lua:580 | pending, label |  |  |  |
| Craito Go | Core/Base.lua:580 | pending, label |  |  |  |
| Doc Porter | Core/Base.lua:580 | pending, label |  |  |  |
| Drazhul Iceskull | Core/Base.lua:580 | pending, label |  |  |  |
| Enzo Pirelli | Core/Base.lua:580 | pending, label |  |  |  |
| Granz Bert | Core/Base.lua:580 | pending, label |  |  |  |
| Kage Oniyama | Core/Base.lua:580 | pending, label |  |  |  |
| Kane Blackdeath | Core/Base.lua:580 | pending, label |  |  |  |
| Kyscha Velkrath | Core/Base.lua:580 | pending, label |  |  |  |
| Lootwig Mcgreed | Core/Base.lua:580 | pending, label |  |  |  |
| Luna Soulshatter | Core/Base.lua:580 | pending, label |  |  |  |
| Lunter Hugin | Core/Base.lua:580 | pending, label |  |  |  |
| Lynara Pinias | Core/Base.lua:580 | pending, label |  |  |  |
| Mikesch Schwarzmaler | Core/Base.lua:580 | pending, label |  |  |  |
| Morpheus Thul | Core/Base.lua:580 | pending, label |  |  |  |
| Nakitu Mijasi | Core/Base.lua:580 | pending, label |  |  |  |
| Nekrissa Morthera | Core/Base.lua:580 | pending, label |  |  |  |
| Nestum Noir | Core/Base.lua:580 | pending, label |  |  |  |
| Rippsaw Lock | Core/Base.lua:580 | pending, label |  |  |  |
| Slovved Warlock | Core/Base.lua:580 | pending, label |  |  | glossary: warlock |
| Summgolf Four | Core/Base.lua:580 | pending, label |  |  |  |
| Twinkdeath Moansoul | Core/Base.lua:580 | pending, label |  |  |  |
| Tyrine Arlesia | Core/Base.lua:580 | pending, label |  |  |  |
| Vexia Forg | Core/Base.lua:580 | pending, label |  |  |  |
| Winston Gravecourt | Core/Base.lua:580 | pending, label |  |  |  |
| Zeus Keinplan | Core/Base.lua:580 | pending, label |  |  |  |
| Zulmarx Manifesto | Core/Base.lua:580 | pending, label |  |  |  |
| Bronze | Core/Stats.lua:261 (+1) | label |  |  |  |
| Gold | Core/Stats.lua:261 (+1) | label |  |  |  |
| Silver | Core/Stats.lua:261 (+1) | label |  |  |  |
| New rider | Core/Stats.lua:277 (+2) | label |  |  | glossary: rider |
| %s rider | Core/Stats.lua:294 (+4) | format | s |  | glossary: rider |
| %s ride | Core/Stats.lua:295 (+1) | plural | s |  | glossary: ride |
| %s rides | Core/Stats.lua:295 (+1) | plural | s |  | glossary: ride |
| %s day | Core/Stats.lua:348 (+1) | plural | s |  |  |
| %s days | Core/Stats.lua:348 (+1) | plural | s |  |  |
| %s hour | Core/Stats.lua:349 (+1) | plural | s |  |  |
| %s hours | Core/Stats.lua:349 (+1) | plural | s |  |  |
| %s minute | Core/Stats.lua:354 | plural | s |  |  |
| %s minutes | Core/Stats.lua:354 | plural | s |  |  |
| Gold Aviator Shades: %s left | Core/Stats.lua:364 | format | s |  |  |
| Learner | Core/Stats.lua:372 | label |  |  |  |
| Cabbie | Core/Stats.lua:373 | label |  |  |  |
| Black Cab | Core/Stats.lua:374 | label |  |  |  |
| Chauffeur | Core/Stats.lua:375 | label |  |  |  |
| Has The Knowledge | Core/Stats.lua:376 | label |  |  |  |
| Been Busy, Mate? | Core/Stats.lua:377 | sentence |  |  |  |
| 2 Mins Away | Core/Stats.lua:378 | label |  |  |  |
| Free Mints | Core/Stats.lua:379 | label |  |  |  |
| Knows a Shortcut | Core/Stats.lua:380 | label |  |  |  |
| Card Machine's Broken | Core/Stats.lua:381 | label |  |  |  |
| High Mileage | Core/Stats.lua:382 | label |  |  |  |
| Epic Wuber Driver | Core/Stats.lua:383 | label |  |  | glossary: driver |
| The Dispatcher | Core/Stats.lua:384 | label |  |  |  |
| Lord of the Rift | Core/Stats.lua:385 | label |  |  |  |
| Cosmic Cabbie | Core/Stats.lua:386 | label |  |  |  |
| Literally Uber | Core/Stats.lua:387 | label |  |  |  |
| First Ride | Core/Stats.lua:412 | label |  |  | glossary: ride |
| Take your first ride. | Core/Stats.lua:412 | sentence |  |  | glossary: ride |
| 5 Rides | Core/Stats.lua:413 | label |  |  | glossary: ride |
| Take 5 rides. | Core/Stats.lua:413 | sentence |  |  | glossary: ride |
| 10 Rides | Core/Stats.lua:414 | label |  |  | glossary: ride |
| Take 10 rides. | Core/Stats.lua:414 | sentence |  |  | glossary: ride |
| 25 Rides | Core/Stats.lua:415 | label |  |  | glossary: ride |
| Take 25 rides. | Core/Stats.lua:415 | sentence |  |  | glossary: ride |
| 50 Rides | Core/Stats.lua:416 | label |  |  | glossary: ride |
| Take 50 rides. | Core/Stats.lua:416 | sentence |  |  | glossary: ride |
| 100 Rides | Core/Stats.lua:417 | label |  |  | glossary: ride |
| Take 100 rides. | Core/Stats.lua:417 | sentence |  |  | glossary: ride |
| Explorer | Core/Stats.lua:418 | label |  |  |  |
| Ride to 5 different places. | Core/Stats.lua:418 | sentence |  |  | glossary: ride |
| Globetrotter | Core/Stats.lua:419 | label |  |  |  |
| Ride to 10 different places. | Core/Stats.lua:419 | sentence |  |  | glossary: ride |
| Ride to 20 different places. | Core/Stats.lua:420 | sentence |  |  | glossary: ride |
| World Walker | Core/Stats.lua:420 | label |  |  |  |
| Hour Saver | Core/Stats.lua:421 | label |  |  |  |
| Save an hour of flying in total. | Core/Stats.lua:421 | sentence |  |  |  |
| Day Saver | Core/Stats.lua:422 | label |  |  |  |
| Save a whole day of flying in total. | Core/Stats.lua:422 | sentence |  |  |  |
| Loyal | Core/Stats.lua:423 | label |  |  |  |
| Take 5 rides with the same driver. | Core/Stats.lua:423 | sentence |  |  | glossary: driver, ride |
| Night Owl | Core/Stats.lua:424 | label |  |  |  |
| Take a ride between midnight and 5 am. | Core/Stats.lua:424 | sentence |  |  | glossary: ride |
| Ride on a Saturday and the Sunday after it. | Core/Stats.lua:425 | sentence |  |  | glossary: ride |
| Weekend Warrior | Core/Stats.lua:425 | label |  |  |  |
| Ride on 3 days in a row. | Core/Stats.lua:428 | sentence |  |  | glossary: ride |
| Three in a Row | Core/Stats.lua:428 | label |  |  |  |
| Ride on 7 days in a row. | Core/Stats.lua:429 | sentence |  |  | glossary: ride |
| Week Streak | Core/Stats.lua:429 | label |  |  |  |
| First City | Core/Stats.lua:430 | label |  |  |  |
| Take your first ride to a capital city. | Core/Stats.lua:430 | sentence |  |  | glossary: ride |
| First Town | Core/Stats.lua:431 | label |  |  |  |
| Take your first ride to a town. | Core/Stats.lua:431 | sentence |  |  | glossary: ride |
| First Dungeon | Core/Stats.lua:432 | label |  |  | glossary: dungeon |
| Take your first ride to a dungeon or raid. | Core/Stats.lua:432 | sentence |  |  | glossary: dungeon, raid, ride |
| Click a summoning portal. | Core/Stats.lua:433 | sentence |  |  | glossary: portal |
| First Click | Core/Stats.lua:433 | label |  |  |  |
| 10 Clicks | Core/Stats.lua:434 | label |  |  |  |
| Click 10 summoning portals. | Core/Stats.lua:434 | sentence |  |  | glossary: portal |
| 50 Clicks | Core/Stats.lua:435 | label |  |  |  |
| Click 50 summoning portals. | Core/Stats.lua:435 | sentence |  |  | glossary: portal |
| Complete your first paid summon. | Core/Stats.lua:436 | sentence |  |  | glossary: summon |
| First Fare | Core/Stats.lua:436 | label |  |  | glossary: fare |
| Finish a paid summon during a shift. | Core/Stats.lua:437 | sentence |  |  | glossary: summon |
| First Shift | Core/Stats.lua:437 | label |  |  |  |
| Complete 5 paid summons in one shift. | Core/Stats.lua:438 | sentence |  |  | glossary: summon |
| Five in a Shift | Core/Stats.lua:438 | label |  |  |  |
| First Tip | Core/Stats.lua:439 | label |  |  | glossary: tip |
| Receive your first tip from a rider. | Core/Stats.lua:439 | sentence |  |  | glossary: rider, tip |
| Earn your first 5-star rider rating. | Core/Stats.lua:440 | sentence |  |  | glossary: rider |
| First Five Stars | Core/Stats.lua:440 | label |  |  |  |
| Summon 10 different paying riders. | Core/Stats.lua:441 | sentence |  |  | glossary: rider, summon |
| Ten Riders | Core/Stats.lua:441 | label |  |  | glossary: rider |
| Complete a paid summon between midnight and 5 am server time. | Core/Stats.lua:442 | sentence |  |  | glossary: summon |
| Night Shift | Core/Stats.lua:442 | label |  |  |  |
| Complete a paid summon outside the capital cities. | Core/Stats.lua:443 | sentence |  |  | glossary: summon |
| Far Post | Core/Stats.lua:443 | label |  |  |  |
| Complete paid summons at 5 different places. | Core/Stats.lua:444 | sentence |  |  | glossary: summon |
| Pathfinder | Core/Stats.lua:444 | label |  |  |  |
| Complete 3 paid summons within 20 minutes. | Core/Stats.lua:445 | sentence |  |  | glossary: summon |
| Rush Hour | Core/Stats.lua:445 | label |  |  |  |
| First Light | Core/Stats.lua:447 | label |  |  |  |
| Have a rider's tip light you up. | Core/Stats.lua:447 | sentence |  |  | glossary: rider, tip |
| Reach SUPERNOVA. | Core/Stats.lua:448 | sentence |  |  |  |
| Supernova | Core/Stats.lua:448 | label |  |  |  |
| Take a ride during WUBER HOUR. | Core/Stats.lua:450 | sentence |  |  | glossary: ride |
| WUBER HOUR Rider | Core/Stats.lua:450 | label |  |  | glossary: rider |
| Complete a summon during WUBER HOUR while opted in. | Core/Stats.lua:451 | sentence |  |  | glossary: summon |
| WUBER HOUR Driver | Core/Stats.lua:451 | label |  |  | glossary: driver |
| Take %s rides. | Core/Stats.lua:474 (+1) | format | s |  | glossary: ride |
| Driver %d | Core/Runtime.lua:361 | format | d |  | glossary: driver |
| Seller %d | Core/Runtime.lua:362 | format | d |  |  |
| Mage %d | Core/Runtime.lua:363 | format | d |  | glossary: mage |
| Rider %d | Core/Runtime.lua:364 | format | d |  | glossary: rider |
| price: free | Core/Runtime.lua:484 (+1) | context |  |  |  |
| just now | Core/Runtime.lua:573 (+1) | label |  |  |  |
| %d min ago | Core/Runtime.lua:575 (+1) | format | d |  |  |
| %d h ago | Core/Runtime.lua:576 | format | d |  |  |
| the game blocked one of Wuber's actions. | Core/Runtime.lua:958 | sentence |  |  |  |
| the game blocked %s. | Core/Runtime.lua:959 (+1) | format | s |  |  |
| Unknown | Core/Runtime.lua:448 (+29) | pending, label |  |  |  |
| Master | Core/Runtime.lua:607 (+2) | pending, label |  |  |  |
| Combat | Core/Runtime.lua:718 | pending, label |  |  |  |
| Encounter | Core/Runtime.lua:718 | pending, label |  |  |  |
| 6a09e667 bb67ae85 3c6ef372 a54ff53a 510e527f 9b05688c 1f83d9ab 5be0cd19 | Core/Proof.lua:30 | pending, sentence |  |  |  |
| 428a2f98 71374491 b5c0fbcf e9b5dba5 3956c25b 59f111f1 923f82a4 ab1c5ed5 d807aa98 12835b01 243185be 550c7dc3 72be5d74 80deb1fe 9bdc06a7 c19bf174\ne49b69c1 efbe4786 0fc19dc6 240ca1cc 2de92c6f 4a7484aa 5cb0a9dc 76f988da 983e5152 a831c66d b00327c8 bf597fc7 c6e00bf3 d5a79147 06ca6351 14292967\n27b70a85 2e1b2138 4d2c6dfc 53380d13 650a7354 766a0abb 81c2c92e 92722c85 a2bfe8a1 a81a664b c24b8b70 c76c51a3 d192e819 d6990624 f40e3585 106aa070\n19a4c116 1e376c08 2748774c 34b0bcb5 391c0cb3 4ed8aa4a 5b9cca4f 682e6ff3 748f82ee 78a5636f 84c87814 8cc70208 90befffa a4506ceb bef9a3f7 c67178f2 | Core/Proof.lua:31 | pending, sentence |  |  |  |
| Sl | Core/Perf.lua:80 | pending, label |  |  |  |
| Perf (%.1fs, %s, %d calls): | Core/Perf.lua:134 | pending, format | f s d |  |  |
| Top total: | Core/Perf.lua:151 | pending, sentence |  |  |  |
|   %d. %s %.1fms (x%d) | Core/Perf.lua:154 (+1) | pending, format | d s f d |  |  |
| Top worst: | Core/Perf.lua:156 | pending, sentence |  |  |  |
| Performance probe: on (auto-off in 10 min). | Core/Perf.lua:174 | pending, sentence |  |  |  |
| Performance probe: off. | Core/Perf.lua:178 | pending, sentence |  |  |  |
| zone: Winterspring | Core/Places.lua:422 | context |  |  | glossary: zone |
| April | Core/Wrapped.lua:39 | label |  |  |  |
| August | Core/Wrapped.lua:39 | label |  |  |  |
| February | Core/Wrapped.lua:39 | label |  |  |  |
| January | Core/Wrapped.lua:39 | label |  |  |  |
| July | Core/Wrapped.lua:39 | label |  |  |  |
| June | Core/Wrapped.lua:39 | label |  |  |  |
| March | Core/Wrapped.lua:39 | label |  |  |  |
| May | Core/Wrapped.lua:39 | label |  |  |  |
| September | Core/Wrapped.lua:39 | label |  |  |  |
| December | Core/Wrapped.lua:40 | label |  |  |  |
| November | Core/Wrapped.lua:40 | label |  |  |  |
| October | Core/Wrapped.lua:40 | label |  |  |  |
| The Wuber channel has a password; requests still work by whisper. | Net/Base.lua:1243 | sentence |  |  | glossary: whisper |
| Couldn't join the Wuber network. You may be in 10 chat channels already. You may see fewer drivers, but requests still work by whisper. | Net/Base.lua:1666 | sentence |  |  | glossary: driver, whisper |
| Fare | Net/Channels.lua:85 | pending, label |  |  | glossary: fare |
| Hop | Net/Channels.lua:85 | pending, label |  |  |  |
| Lane | Net/Channels.lua:85 | pending, label |  |  |  |
| Lift | Net/Channels.lua:85 | pending, label |  |  |  |
| Mile | Net/Channels.lua:85 | pending, label |  |  |  |
| Road | Net/Channels.lua:85 | pending, label |  |  |  |
| Route | Net/Channels.lua:85 | pending, label |  |  |  |
| Trip | Net/Channels.lua:85 | pending, label |  |  |  |
| Way | Net/Channels.lua:85 | pending, label |  |  |  |
| Wheel | Net/Channels.lua:85 | pending, label |  |  |  |
|  never alive | Net/Channels.lua:1612 | pending, label |  |  |  |
| world=%s name=%s #%s joined=%s kills24=%d dead=%s paused=%s capped=%d throttled=%d skipped=%d | Net/Channels.lua:1997 | pending, format | s s s s d s s d d d |  |  |
| channel | Net/FindLog.lua:83 | label |  |  |  |
| whisper | Net/FindLog.lua:84 (+1) | label |  |  | glossary: whisper |
| guild | Net/FindLog.lua:85 | label |  |  |  |
| group | Net/FindLog.lua:86 | label |  |  | glossary: group |
| Helper | Net/FindLog.lua:87 | label |  |  |  |
| directory | Net/FindLog.lua:88 | label |  |  |  |
| advert | Net/FindLog.lua:89 | label |  |  |  |
| gossip | Net/FindLog.lua:90 | label |  |  |  |
| login | Net/FindLog.lua:91 | label |  |  |  |
| reload | Net/FindLog.lua:92 | label |  |  |  |
| Find log cleared. | Net/FindLog.lua:360 | sentence |  |  |  |
| Find log: channel %s joined. | Net/FindLog.lua:366 | format | s |  |  |
| Find log: channel not joined. | Net/FindLog.lua:368 | sentence |  |  |  |
| This session: %s. | Net/FindLog.lua:376 | format | s |  |  |
| No drivers logged yet. | Net/FindLog.lua:390 | sentence |  |  | glossary: driver |
| %s %s: heard by %s %d s after %s | Net/FindLog.lua:401 | format | s s s d s |  |  |
| %s %s: dropped after %d s (%s) | Net/FindLog.lua:403 | format | s s d s |  |  |
| %s %s: back by %s after %d s | Net/FindLog.lua:405 | format | s s s d |  |  |
| kick=%d ban=%d owner=%d password=%d refused=%d | Net/FindLog.lua:251 | pending, format | d d d d d |  |  |
| name %d silence: %s | Net/FindLog.lua:261 | pending, format | d s |  |  |
| Wuber %s is out. Get it on CurseForge. | Net/Update.lua:212 | format | s |  |  |
| Happy Christmas from Wuber! Thank you for every ride. | Net/Update.lua:338 | sentence |  |  | glossary: ride |
| Update notice: already shown this session (Wuber %s is out). | Net/Update.lua:355 | format | s |  |  |
| Update notice: off (type /wuber updates on). | Net/Update.lua:356 | sentence |  |  |  |
| Update notice: already shown today (Wuber %s is out). | Net/Update.lua:357 | format | s |  |  |
| Update notice: not in combat. | Net/Update.lua:359 | sentence |  |  |  |
| Update notice: waits for another message to close. | Net/Update.lua:360 | sentence |  |  |  |
| Update notice: not during a ride. | Net/Update.lua:361 | sentence |  |  | glossary: ride |
| Update notice: not while you are summoning. | Net/Update.lua:362 | sentence |  |  |  |
| not available (no C_Club) | Net/Community.lua:257 | pending, sentence |  |  |  |
| not a member | Net/Community.lua:259 | pending, label |  |  |  |
| , switched off | Net/Community.lua:267 | pending, label |  |  |  |
| This account can't send addon messages. You can still see drivers and book: your request goes as a whisper. | Net/Transport.lua:218 | sentence |  |  | glossary: driver, whisper |
| Leave combat first. | Net/Transport.lua:1195 (+1) | sentence |  |  |  |
| Click Accept on the game's summon box. | Net/Transport.lua:1200 | sentence |  |  | glossary: summon |
| Summon didn't go through, the driver is trying again | Net/Transport.lua:1204 (+1) | sentence |  |  | glossary: driver, summon |
| %s rated your ride %s out of 5. | Net/Requests.lua:462 | format | s s |  | glossary: ride |
| That message is too long (at most 255 bytes). | Net/Rides.lua:1895 | sentence |  |  |  |
| A driver's Wuber would read this as a new request. Try other words. | Net/Rides.lua:1898 | sentence |  |  | glossary: driver |
| Type %s in gold, %s in silver, %s in copper, then click Trade. | Net/Rides.lua:2071 | format | s s s |  |  |
| Type %s in gold, %s in silver, then click Trade. | Net/Rides.lua:2072 | format | s s |  |  |
| Type %s in gold, %s in copper, then click Trade. | Net/Rides.lua:2073 | format | s s |  |  |
| Type %s in silver, %s in copper, then click Trade. | Net/Rides.lua:2074 | format | s s |  |  |
| Type %s in gold, then click Trade. | Net/Rides.lua:2075 | format | s |  |  |
| Type %s in silver, then click Trade. | Net/Rides.lua:2076 | format | s |  |  |
| Type %s in copper, then click Trade. | Net/Rides.lua:2077 | format | s |  |  |
| Nothing to pay. | Net/Rides.lua:2078 (+2) | sentence |  |  |  |
| There's no ride to pay for. | Net/Rides.lua:2085 | sentence |  |  | glossary: ride |
| Pay once you've arrived. | Net/Rides.lua:2086 | sentence |  |  |  |
| Wait for your driver to open a trade. | Net/Rides.lua:2087 | sentence |  |  | glossary: driver |
| That trade isn't with your driver. | Net/Rides.lua:2090 (+1) | sentence |  |  | glossary: driver |
| This ride costs nothing, so there is nothing to pay. | Net/Rides.lua:2096 | sentence |  |  | glossary: ride |
| You need %s. | Net/Rides.lua:2101 | format | s |  |  |
| by boat | Net/Rides.lua:574 (+3) | pending, label |  |  | glossary: boat |
| by zeppelin | Net/Rides.lua:574 (+3) | pending, label |  |  |  |
| Sorry, I have to cancel - thanks anyway | Net/Rides.lua:845 (+1) | pending, sentence |  |  |  |
| Trade complete. | Net/Rides.lua:2500 | pending, sentence |  |  |  |
| Wuber Helper connected: %d drivers to check on your server type and faction. | Net/Discovery.lua:438 | format | d |  | glossary: driver |
| "Where to?" showed its places, but its view is not where the old way looks for it | Net/Discovery.lua:1465 | pending, sentence |  |  |  |
| UI.RiderPlaces gave no answer | Net/Discovery.lua:1474 | pending, sentence |  |  |  |
| UI.RiderPlaces: picked is not the name of a place | Net/Discovery.lua:1475 | pending, sentence |  |  |  |
| UI.RiderPlaces: tiles is not a list | Net/Discovery.lua:1477 | pending, sentence |  |  |  |
| UI.RiderPlaces: a tile without the name of its place, or a gap between the tiles | Net/Discovery.lua:1483 | pending, sentence |  |  |  |
| UI.RiderPlaces is missing | Net/Discovery.lua:1498 | pending, sentence |  |  |  |
| Your VIG mark needs a new code, made for this character. Ask for it where you got the first one. | Net/Vig.lua:798 | sentence |  |  |  |
| Book | Net/Outreach.lua:526 (+1) | label |  |  |  |
| Leave combat first | Net/Outreach.lua:540 (+6) | label |  |  |  |
| Network: channel joined, %d driver by whisper. | Net/Outreach.lua:589 | plural | d |  | glossary: driver, whisper |
| Network: channel joined, %d drivers by whisper. | Net/Outreach.lua:589 | plural | d |  | glossary: driver, whisper |
| Network: joined (channel %s). | Net/Outreach.lua:590 (+1) | format | s |  |  |
| Network: channel not joined, %d driver by whisper. | Net/Outreach.lua:592 | plural | d |  | glossary: driver, whisper |
| Network: channel not joined, %d drivers by whisper. | Net/Outreach.lua:592 | plural | d |  | glossary: driver, whisper |
| Network: not joined. Requests still work by whisper. | Net/Outreach.lua:593 (+1) | sentence |  |  | glossary: whisper |
| This account can't send addon messages: listening only. | Net/Outreach.lua:601 (+1) | sentence |  |  |  |
| realm unknown | Net/Outreach.lua:608 | label |  |  |  |
| by whisper | Net/Outreach.lua:609 | label |  |  | glossary: whisper |
| on the channel | Net/Outreach.lua:609 | label |  |  |  |
| Drivers online: %s (%s). | Net/Outreach.lua:612 | format | s s |  | glossary: driver |
| Drivers online: %s. | Net/Outreach.lua:613 (+1) | format | s |  | glossary: driver |
| Ruleset: %s. | Net/Outreach.lua:617 | format | s |  |  |
| unknown | Net/Outreach.lua:617 (+1) | label |  |  |  |
| Allgemein | Net/Outreach.lua:95 | pending, label |  |  |  |
| Generale | Net/Outreach.lua:95 | pending, label |  |  |  |
| Geral | Net/Outreach.lua:95 | pending, label |  |  |  |
| Comercio | Net/Outreach.lua:96 | pending, label |  |  |  |
| Commerce | Net/Outreach.lua:96 | pending, label |  |  |  |
| Commercio | Net/Outreach.lua:96 | pending, label |  |  |  |
| Handel | Net/Outreach.lua:96 | pending, label |  |  |  |
| Comercio (Servicios) | Net/Outreach.lua:97 | pending, label |  |  |  |
| Commerce (Services) | Net/Outreach.lua:97 | pending, label |  |  |  |
| Commercio (Servizi) | Net/Outreach.lua:97 | pending, label |  |  |  |
| Comércio (Serviços) | Net/Outreach.lua:97 | pending, label |  |  |  |
| Handel (Dienstleistungen) | Net/Outreach.lua:97 | pending, sentence |  |  |  |
| Thanks for the summon! I found you with the Wuber addon. | Net/Heard.lua:291 | pending, sentence |  |  | glossary: summon |
| turned away | Net/RingList.lua:1255 (+3) | pending, label |  |  |  |
| Amber | Net/Portal.lua:172 | pending, label |  |  |  |
| Azure | Net/Portal.lua:172 | pending, label |  |  |  |
| Copper | Net/Portal.lua:172 | pending, label |  |  |  |
| Crimson | Net/Portal.lua:172 | pending, label |  |  |  |
| Golden | Net/Portal.lua:172 | pending, label |  |  |  |
| Jade | Net/Portal.lua:172 | pending, label |  |  |  |
| Violet | Net/Portal.lua:172 | pending, label |  |  |  |
| Cobalt | Net/Portal.lua:173 | pending, label |  |  |  |
| Coral | Net/Portal.lua:173 | pending, label |  |  |  |
| Emerald | Net/Portal.lua:173 | pending, label |  |  |  |
| Indigo | Net/Portal.lua:173 | pending, label |  |  |  |
| Ivory | Net/Portal.lua:173 | pending, label |  |  |  |
| Scarlet | Net/Portal.lua:173 | pending, label |  |  |  |
| Teal | Net/Portal.lua:173 | pending, label |  |  |  |
| Mossy | Net/Portal.lua:174 | pending, label |  |  |  |
| Opal | Net/Portal.lua:174 | pending, label |  |  |  |
| Pearl | Net/Portal.lua:174 | pending, label |  |  |  |
| Ruby | Net/Portal.lua:174 | pending, label |  |  |  |
| Russet | Net/Portal.lua:174 | pending, label |  |  |  |
| Saffron | Net/Portal.lua:174 | pending, label |  |  |  |
| Sapphire | Net/Portal.lua:174 | pending, label |  |  |  |
| Topaz | Net/Portal.lua:174 | pending, label |  |  |  |
| Brave | Net/Portal.lua:175 | pending, label |  |  |  |
| Breezy | Net/Portal.lua:175 | pending, label |  |  |  |
| Frosty | Net/Portal.lua:175 | pending, label |  |  |  |
| Gentle | Net/Portal.lua:175 | pending, label |  |  |  |
| Mellow | Net/Portal.lua:175 | pending, label |  |  |  |
| Misty | Net/Portal.lua:175 | pending, label |  |  |  |
| Starry | Net/Portal.lua:175 | pending, label |  |  |  |
| Sunny | Net/Portal.lua:175 | pending, label |  |  |  |
| Clever | Net/Portal.lua:176 | pending, label |  |  |  |
| Jolly | Net/Portal.lua:176 | pending, label |  |  |  |
| Lucky | Net/Portal.lua:176 | pending, label |  |  |  |
| Merry | Net/Portal.lua:176 | pending, label |  |  |  |
| Nimble | Net/Portal.lua:176 | pending, label |  |  |  |
| Plucky | Net/Portal.lua:176 | pending, label |  |  |  |
| Quiet | Net/Portal.lua:176 | pending, label |  |  |  |
| Swift | Net/Portal.lua:176 | pending, label |  |  |  |
| Bright | Net/Portal.lua:177 | pending, label |  |  |  |
| Cosy | Net/Portal.lua:177 | pending, label |  |  |  |
| Happy | Net/Portal.lua:177 | pending, label |  |  |  |
| Kind | Net/Portal.lua:177 | pending, label |  |  |  |
| Proud | Net/Portal.lua:177 | pending, label |  |  |  |
| Sleepy | Net/Portal.lua:177 | pending, label |  |  |  |
| Witty | Net/Portal.lua:177 | pending, label |  |  |  |
| Arcane | Net/Portal.lua:178 | pending, label |  |  |  |
| Bold | Net/Portal.lua:178 (+1) | pending, label |  |  |  |
| Dusky | Net/Portal.lua:178 | pending, label |  |  |  |
| Lunar | Net/Portal.lua:178 | pending, label |  |  |  |
| Rosy | Net/Portal.lua:178 | pending, label |  |  |  |
| Snowy | Net/Portal.lua:178 | pending, label |  |  |  |
| Solar | Net/Portal.lua:178 | pending, label |  |  |  |
| Stormy | Net/Portal.lua:178 | pending, label |  |  |  |
| Cheery | Net/Portal.lua:179 | pending, label |  |  |  |
| Dapper | Net/Portal.lua:179 | pending, label |  |  |  |
| Leafy | Net/Portal.lua:179 | pending, label |  |  |  |
| Noble | Net/Portal.lua:179 | pending, label |  |  |  |
| Sandy | Net/Portal.lua:179 | pending, label |  |  |  |
| Steady | Net/Portal.lua:179 | pending, label |  |  |  |
| Velvet | Net/Portal.lua:179 | pending, label |  |  |  |
| Wise | Net/Portal.lua:179 | pending, label |  |  |  |
| Gryphon | Net/Portal.lua:182 | pending, label |  |  |  |
| Kodo | Net/Portal.lua:182 | pending, label |  |  |  |
| Murloc | Net/Portal.lua:182 | pending, label |  |  |  |
| Otter | Net/Portal.lua:182 | pending, label |  |  |  |
| Owl | Net/Portal.lua:182 | pending, label |  |  |  |
| Raptor | Net/Portal.lua:182 | pending, label |  |  |  |
| Turtle | Net/Portal.lua:182 | pending, label |  |  |  |
| Wyvern | Net/Portal.lua:182 | pending, label |  |  |  |
| Bear | Net/Portal.lua:183 | pending, label |  |  |  |
| Beetle | Net/Portal.lua:183 | pending, label |  |  |  |
| Fox | Net/Portal.lua:183 | pending, label |  |  |  |
| Hare | Net/Portal.lua:183 | pending, label |  |  |  |
| Hawk | Net/Portal.lua:183 | pending, label |  |  |  |
| Moth | Net/Portal.lua:183 | pending, label |  |  |  |
| Stag | Net/Portal.lua:183 | pending, label |  |  |  |
| Wolf | Net/Portal.lua:183 | pending, label |  |  |  |
| Crab | Net/Portal.lua:184 | pending, label |  |  |  |
| Drake | Net/Portal.lua:184 | pending, label |  |  |  |
| Frog | Net/Portal.lua:184 | pending, label |  |  |  |
| Seal | Net/Portal.lua:184 | pending, label |  |  |  |
| Sprite | Net/Portal.lua:184 | pending, label |  |  |  |
| Toad | Net/Portal.lua:184 | pending, label |  |  |  |
| Whelp | Net/Portal.lua:184 | pending, label |  |  |  |
| Wisp | Net/Portal.lua:184 | pending, label |  |  |  |
| Furbolg | Net/Portal.lua:185 | pending, label |  |  |  |
| Gnome | Net/Portal.lua:185 | pending, label |  |  |  |
| Mammoth | Net/Portal.lua:185 | pending, label |  |  |  |
| Moonkin | Net/Portal.lua:185 | pending, label |  |  |  |
| Panda | Net/Portal.lua:185 | pending, label |  |  |  |
| Strider | Net/Portal.lua:185 | pending, label |  |  |  |
| Treant | Net/Portal.lua:185 | pending, label |  |  |  |
| Yak | Net/Portal.lua:185 | pending, label |  |  |  |
| Badger | Net/Portal.lua:186 | pending, label |  |  |  |
| Crane | Net/Portal.lua:186 | pending, label |  |  |  |
| Heron | Net/Portal.lua:186 | pending, label |  |  |  |
| Lynx | Net/Portal.lua:186 | pending, label |  |  |  |
| Robin | Net/Portal.lua:186 | pending, label |  |  |  |
| Sparrow | Net/Portal.lua:186 | pending, label |  |  |  |
| Squirrel | Net/Portal.lua:186 | pending, label |  |  |  |
| Swan | Net/Portal.lua:186 | pending, label |  |  |  |
| Elekk | Net/Portal.lua:187 | pending, label |  |  |  |
| Kitten | Net/Portal.lua:187 | pending, label |  |  |  |
| Mouse | Net/Portal.lua:187 | pending, label |  |  |  |
| Nightsaber | Net/Portal.lua:187 | pending, label |  |  |  |
| Phoenix | Net/Portal.lua:187 | pending, label |  |  |  |
| Pony | Net/Portal.lua:187 | pending, label |  |  |  |
| Rabbit | Net/Portal.lua:187 | pending, label |  |  |  |
| Talbuk | Net/Portal.lua:187 | pending, label |  |  |  |
| Lizard | Net/Portal.lua:188 | pending, label |  |  |  |
| Lobster | Net/Portal.lua:188 | pending, label |  |  |  |
| Parrot | Net/Portal.lua:188 | pending, label |  |  |  |
| Penguin | Net/Portal.lua:188 | pending, label |  |  |  |
| Raven | Net/Portal.lua:188 | pending, label |  |  |  |
| Snail | Net/Portal.lua:188 | pending, label |  |  |  |
| Tiger | Net/Portal.lua:188 | pending, label |  |  |  |
| Walrus | Net/Portal.lua:188 | pending, label |  |  |  |
| Dragonfly | Net/Portal.lua:189 | pending, label |  |  |  |
| Firefly | Net/Portal.lua:189 | pending, label |  |  |  |
| Goat | Net/Portal.lua:189 | pending, label |  |  |  |
| Hedgehog | Net/Portal.lua:189 | pending, label |  |  |  |
| Owlet | Net/Portal.lua:189 | pending, label |  |  |  |
| Panther | Net/Portal.lua:189 | pending, label |  |  |  |
| Ram | Net/Portal.lua:189 | pending, label |  |  |  |
| Tortoise | Net/Portal.lua:189 | pending, label |  |  |  |
| Status | Net/Provider.lua:73 | pending, label |  |  |  |
| Beacon | Net/Provider.lua:78 | pending, label |  |  |  |
| Queue | Net/Provider.lua:97 | pending, label |  |  |  |
| Group Finder (preview) | Net/GroupFinder.lua:44 | label |  |  | glossary: group |
| Find and be found through the game's Group Finder | Net/GroupFinder.lua:45 | sentence |  |  | glossary: group |
| You are listed in the Group Finder | Net/GroupFinder.lua:47 | sentence |  |  | glossary: group |
| You are not listed in the Group Finder | Net/GroupFinder.lua:48 | sentence |  |  | glossary: group |
| List me in the Group Finder | Net/GroupFinder.lua:49 | sentence |  |  | glossary: group |
| Remove my listing | Net/GroupFinder.lua:50 | label |  |  |  |
| Search the Group Finder | Net/GroupFinder.lua:51 | label |  |  | glossary: group |
| Checks the game's Group Finder for Wuber summon listings. | Net/GroupFinder.lua:52 | sentence |  |  | glossary: group, summon |
| In the Group Finder, %s | Net/GroupFinder.lua:53 | format | s |  | glossary: group |
| %d more listings mention Wuber: open the Group Finder | Net/GroupFinder.lua:54 | format | d |  | glossary: group |
| You are offline but still listed in the Group Finder | Net/GroupFinder.lua:55 | sentence |  |  | glossary: group |
| Open the Group Finder, go to List yourself, choose the Custom category, pick a Playstyle, click the Note box and type the note below by hand, then List me. | Net/GroupFinder.lua:56 | sentence |  |  | glossary: group |
| Searching... | Net/GroupFinder.lua:57 (+4) | sentence |  |  |  |
| No Group Finder category found | Net/GroupFinder.lua:58 | sentence |  |  | glossary: group |
| The Group Finder is not available | Net/GroupFinder.lua:59 | sentence |  |  | glossary: group |
| Wuber summons to %s | Net/GroupFinder.lua:46 | pending, format | s |  | glossary: summon |
| Polestar | Net/ForYou.lua:202 (+5) | pending, label |  |  |  |
| register refused: unknown id | Net/Heading.lua:142 | pending, sentence |  |  |  |
| Compat | Net/Heading.lua:511 | pending, label |  |  |  |
| Engine | Net/Heading.lua:671 | pending, label |  |  |  |
| rider silent | Net/ChannelSlots.lua:2589 | pending, label |  |  | glossary: rider |
| channel walk: place=%s dead=%d strikes24=%d paused=%s sent=%d dropped=%d throttled=%d held=%d signs=%s | Net/ChannelSlots.lua:2784 | pending, format | s d d s d d d d s |  |  |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Net/Slots.lua:101 | format | d |  | glossary: driver |
| The game won't let you into Wuber's channels. Log out to the character screen and back in. | Net/Slots.lua:162 (+2) | sentence |  |  |  |
| Too many chat channels for Wuber. Leave one: type /leave and its number. | Net/Slots.lua:184 (+1) | sentence |  |  |  |
| Wuber isn't on its channel. It keeps trying; whispers still work. | Net/Slots.lua:186 (+1) | sentence |  |  | glossary: whisper |
| ^You can only be in (%d+) channels at a time%.$ | Net/Slots.lua:30 | pending, format | d |  |  |
| Classic | Theme/Tokens.lua:2489 | label |  |  |  |
| Night-sky violet and gold. | Theme/Tokens.lua:2489 | sentence |  |  |  |
| Bright paper cards with dark ink. | Theme/Tokens.lua:2502 | sentence |  |  |  |
| Daylight | Theme/Tokens.lua:2502 | label |  |  |  |
| Deep charcoal with cool ice-blue highlights. | Theme/Tokens.lua:2515 | sentence |  |  |  |
| Night | Theme/Tokens.lua:2515 | label |  |  |  |
| Dark obsidian with Warlock fel-green highlights. | Theme/Tokens.lua:2528 | sentence |  |  | glossary: warlock |
| Fel | Theme/Tokens.lua:2528 | label |  |  |  |
| Ember | Theme/Tokens.lua:2541 | label |  |  |  |
| Warm charcoal-brown with copper and amber highlights. | Theme/Tokens.lua:2541 | sentence |  |  |  |
| Contrast | Theme/Tokens.lua:2554 | label |  |  |  |
| Pure black surfaces with maximum-contrast text. | Theme/Tokens.lua:2554 | sentence |  |  |  |
| Parchment | Theme/Tokens.lua:2567 | label |  |  |  |
| Warm paper surfaces with rich brown ink. | Theme/Tokens.lua:2567 | sentence |  |  |  |
| Deep blue-teal with crisp seafoam highlights. | Theme/Tokens.lua:2580 | sentence |  |  |  |
| Ocean | Theme/Tokens.lua:2580 | label |  |  |  |
| Rose | Theme/Tokens.lua:2593 | label |  |  |  |
| Soft pink paper with deep plum ink. | Theme/Tokens.lua:2593 | sentence |  |  |  |
| uruuru uruuru | Theme/Tokens.lua:400 | pending, label |  |  |  |
| win.top      high accent 10 &#124; high\nwin.low      low\nwin.sheen    white @16\nwin.shade    black @60\nplain        base white 22 accent 16 @45 &#124; high accent 6 @48\nraised       base white 22 accent 22 @70 &#124; raised @55\npicked       base accent 50 @55 &#124; high accent 30 @55\nfield        night @42 &#124; high accent 4 black 5 @70\nalert        base red 22 @90 &#124; high red 13 @90\nwarn         base red 14 @70 &#124; high red 8 @70\ngold         base gold 20 @70 &#124; high gold 12 @70\nvig          base gold 14 @90 &#124; high gold 8 @90\nfounder      base gold 7 @60 &#124; high gold 4 @60\nsheet        high accent 16 @98.5 > low high 25 &#124; high accent 4 @98.5 > low\nfloat        high accent 16 @96 > low high 25 &#124; high accent 4 @96 > low\ndark.fill    base accent 30 @50 &#124; high accent 18 @50\ndark.hover   base accent 42 @60 &#124; high accent 25 @60\ndark.press   base accent 52 @70 &#124; high accent 31 @70\nghost.hover  base glow 18 @50 &#124; high glow 11 @50\nghost.press  base glow 28 @60 &#124; high glow 17 @60\ndanger.fill  base red 8 @75 &#124; high red 5 @75\ndanger.hover base red 16 @82 &#124; high red 10 @82\ndanger.press base red 24 @90 &#124; high red 14 @90\noff.fill     base white 14 @60 &#124; high white 10 @60\ntrack.fill   base white 34 @45 &#124; high black 18 @60\ntrack.solid  base white 10 @92 &#124; high white 7 @92\ntabbar.fill  night @25 &#124; high accent 8 @50\ntabbar.pick  base accent 45 @60 &#124; high accent 27 @60\nisland.fill  black | Theme/Tokens.lua:2772 | pending, sentence |  |  |  |
| win.top      low high 45 &#124; low panel 70\nwin.low      low &#124; panel\nwin.sheen    white @5\nwin.shade    black @70\nplain        card\nraised       raised &#124; card accent 5\npicked       card accent 34 &#124; card accent 20\nfield        well &#124; card\nalert        card red 24 &#124; card red 13\nwarn         card red 13 &#124; card red 7\ngold         card gold 18 &#124; card gold 12\nvig          card gold 13 &#124; card gold 8\nfounder      card gold 6 &#124; card gold 4\nsheet        card\nfloat        card\ndark.fill    raised white 8 &#124; card accent 16\ndark.hover   raised white 16 &#124; card accent 24\ndark.press   raised accent 30 &#124; card accent 30\nghost.hover  raised &#124; card accent 10\nghost.press  raised accent 16 &#124; card accent 16\ndanger.fill  card red 16 &#124; card red 8\ndanger.hover card red 22 &#124; card red 12\ndanger.press card red 28 &#124; card red 16\noff.fill     card white 6 &#124; panel card 50\ntrack.fill   raised white 8 &#124; panel black 10\ntrack.solid  well &#124; panel card 50\ntabbar.fill  panel &#124; card\ntabbar.pick  raised accent 10 &#124; card accent 16 | Theme/Tokens.lua:2845 | pending, sentence |  |  |  |
| win.shade    black @45\nplain        base white 32 accent 14 @55 &#124; paper @62\nraised       base white 40 accent 12 @72 &#124; paper accent 6 @75\npicked       base white 10 accent 62 @60 &#124; paper accent 26 @70\nfield        base white 30 accent 12 @45 &#124; paper @72\nalert        base red 36 @72 &#124; paper red 22 @74\nwarn         base red 26 @50 &#124; paper red 10 @62\ngold         base gold 30 @50 &#124; paper gold 14 @62\nvig          base gold 26 @66 &#124; paper gold 14 @75\nfounder      base gold 14 white 10 @50 &#124; paper gold 8 @66\nsheet        high accent 22 @95 > low high 45 &#124; paper @95 > high\nfloat        high accent 22 @84 > low high 45 &#124; paper @88 > high\ndark.fill    base white 34 @50 &#124; paper @66\ndark.hover   base white 46 @60 &#124; paper @85\ndark.press   base white 30 accent 40 @70 &#124; paper accent 16 @85\nghost.hover  base white 30 @45 &#124; paper @66\nghost.press  base white 24 glow 24 @60 &#124; paper glow 12 @75\ndanger.fill  base red 20 @50 &#124; paper red 6 @66\ndanger.hover base red 30 @62 &#124; paper red 12 @75\ndanger.press base red 40 @75 &#124; paper red 18 @85\noff.fill     base white 20 @40 &#124; paper @40\ntrack.fill   base white 46 @50 &#124; high black 10 accent 10 @55\ntabbar.fill  base white 20 accent 16 @34 &#124; paper @60\ntabbar.pick  base white 42 accent 20 @70 &#124; paper accent 12 @85\nisland.fill  night @72 | Theme/Tokens.lua:2889 | pending, sentence |  |  |  |
| win.sheen    white @10\nwin.shade    black @50\nplain        base accent 27 @68 &#124; high accent 14 @85\nraised       base accent 36 @88 &#124; high accent 18 @90\npicked       base accent 30 @85 &#124; high accent 20 @90\nfield        night @60 &#124; high accent 5 black 5 @90\nalert        base red 34 &#124; high red 18\nwarn         base red 26 &#124; high red 13\ngold         base gold 26 &#124; high gold 18\nvig          base gold 18 &#124; high gold 12\nfounder      base gold 12 &#124; high gold 8\nsheet        base accent 8 &#124; high\nfloat        base accent 8 &#124; high\ndark.fill    base accent 36 @90 &#124; high accent 20 @90\ndark.hover   base accent 44 @95 &#124; high accent 26 @95\ndark.press   base accent 52 &#124; high accent 32\ndanger.fill  base red 18 &#124; high red 10\ndanger.hover base red 24 &#124; high red 14\ndanger.press base red 30 &#124; high red 18\noff.fill     base white 10 @90 &#124; high white 10 @90\ntrack.fill   base accent 34 @75 &#124; high accent 22 @85\ntrack.solid  base accent 14 &#124; high accent 10\ntabbar.fill  low @0 &#124; paper @0\ntabbar.pick  base accent 42 @80 &#124; high accent 20 @85\nisland.fill  night accentDeep 50 | Theme/Tokens.lua:2925 | pending, sentence |  |  |  |
| asked before the saved settings are there | Theme/Tokens.lua:3316 | pending, sentence |  |  |  |
| Arcane Plasma | Theme/Skins/ArcanePlasma.lua:18 | pending, label |  |  |  |
| Deep night violet with drifting arcane motes. | Theme/Skins/ArcanePlasma.lua:19 | pending, sentence |  |  |  |
| Fel Fire | Theme/Skins/FelFire.lua:18 | pending, label |  |  |  |
| Dark obsidian with rising fel-green embers. | Theme/Skins/FelFire.lua:19 | pending, sentence |  |  |  |
| Liquid Gold | Theme/Skins/LiquidGold.lua:18 | pending, label |  |  |  |
| Rich bronze-black with shimmering coins. | Theme/Skins/LiquidGold.lua:19 | pending, sentence |  |  |  |
| Molten | Theme/Skins/Molten.lua:18 (+1) | pending, label |  |  |  |
| Forged charcoal with glowing orange embers. | Theme/Skins/Molten.lua:19 | pending, sentence |  |  |  |
| Frost | Theme/Skins/Frost.lua:18 (+1) | pending, label |  |  |  |
| Deep winter blue with falling snow. | Theme/Skins/Frost.lua:19 | pending, sentence |  |  |  |
| Shadow | Theme/Skins/Shadow.lua:18 (+1) | pending, label |  |  |  |
| Deep void violet with drifting wisps. | Theme/Skins/Shadow.lua:19 | pending, sentence |  |  |  |
| Daylight Deluxe | Theme/Skins/DaylightDeluxe.lua:18 | pending, label |  |  |  |
| Bright paper cards with soft sunlit dust. | Theme/Skins/DaylightDeluxe.lua:19 | pending, sentence |  |  |  |
| Midnight Neon | Theme/Skins/MidnightNeon.lua:18 | pending, label |  |  |  |
| Midnight navy with electric cyan sparks. | Theme/Skins/MidnightNeon.lua:19 | pending, sentence |  |  |  |
| High-contrast blue and gold palette with clear shapes. | Theme/Skins/ColorblindSafe.lua:19 | pending, sentence |  |  |  |
| Move | Theme/Anim.lua:375 | pending, label |  |  |  |
| Pop | Theme/Anim.lua:446 (+1) | pending, label |  |  |  |
| Push | Theme/Anim.lua:1170 | pending, label |  |  |  |
| Pioneer | Theme/Widgets.lua:2253 | label |  |  |  |
| Pioneer: one of Wuber's first riders | Theme/Widgets.lua:2253 | sentence |  |  | glossary: rider |
| Pioneer Driver | Theme/Widgets.lua:2254 (+1) | label |  |  | glossary: driver |
| Pioneer Driver: one of Wuber's first drivers | Theme/Widgets.lua:2254 | sentence |  |  | glossary: driver |
| Pioneer Driver No. %d: one of Wuber's first drivers | Theme/Widgets.lua:2275 | format | d |  | glossary: driver |
| Pioneer Driver No. %d | Theme/Widgets.lua:2289 (+1) | format | d |  | glossary: driver |
| UI.Act is not there | Theme/Widgets.lua:512 | pending, label |  |  |  |
| sure needs an act: a slot's button never asks twice | Theme/Widgets.lua:623 | pending, sentence |  |  |  |
| Crown | Theme/Widgets.lua:2177 | pending, label |  |  |  |
| Badge | Theme/Widgets.lua:2225 | pending, label |  |  |  |
| Close | Theme/Forms.lua:1413 (+16) | label |  |  |  |
| Close this without changing anything else. | Theme/Forms.lua:1413 | sentence |  |  |  |
| Favourite | Theme/Forms.lua:3153 (+5) | label |  |  |  |
| Remove from your favourites. | Theme/Forms.lua:3154 (+1) | sentence |  |  |  |
| Add to your favourites: we'll tell you when they come online. | Theme/Forms.lua:3155 (+1) | sentence |  |  |  |
| Hide | Theme/Forms.lua:815 (+3) | pending, label |  |  |  |
| an item without an id | Theme/Forms.lua:3885 | pending, label |  |  | glossary: item |
| two items with one id | Theme/Forms.lua:3885 | pending, label |  |  | glossary: item |
| Stands | Theme/Flow.lua:395 | pending, label |  |  |  |
| Scroll for more | Theme/Stack.lua:403 (+1) | label |  |  |  |
| holds a table inside a table | Theme/Stack.lua:142 | pending, sentence |  |  |  |
| is a table, but no offer and no list of chips | Theme/Stack.lua:155 | pending, sentence |  |  |  |
| is a list with holes | Theme/Stack.lua:159 | pending, label |  |  |  |
| its parts lie over its foot: a column with a foot is made with foot = true, then its body can scroll | Theme/Stack.lua:495 | pending, sentence |  |  |  |
| You are now a Very Important Geezer. | FX/Moments.lua:514 (+1) | sentence |  |  |  |
| VIG | FX/Moments.lua:572 (+3) | label |  |  |  |
| Very Important Geezer | FX/Moments.lua:573 (+4) | label |  |  |  |
| BALLER MODE | FX/Moments.lua:759 (+2) | label |  |  |  |
| BALLER GLOW UP | FX/Moments.lua:982 | label |  |  |  |
| GLOW UP | FX/Moments.lua:982 (+1) | label |  |  |  |
| Your tip took %s to %s | FX/Moments.lua:983 (+1) | format | s s |  | glossary: tip |
| GLOW UP: you're %s | FX/Moments.lua:1014 | format | s |  |  |
| %s from %s | FX/Moments.lua:1017 (+1) | format | s s |  |  |
| Your tip keeps %s %s | FX/Moments.lua:1054 (+1) | format | s s |  | glossary: tip |
| Restart the game to finish updating Wuber. | UI/Kit.lua:155 (+1) | sentence |  |  |  |
| under a minute | UI/Kit.lua:175 (+1) | label |  |  |  |
| %d min | UI/Kit.lua:177 (+6) | format | d |  |  |
| %d h | UI/Kit.lua:180 (+1) | format | d |  |  |
| %d h %d min | UI/Kit.lua:181 (+1) | format | d d |  |  |
| %dst | UI/Kit.lua:194 | format | d |  |  |
| %dnd | UI/Kit.lua:195 | format | d |  |  |
| %drd | UI/Kit.lua:196 | format | d |  |  |
| %dth | UI/Kit.lua:198 | format | d |  |  |
| your driver | UI/Kit.lua:352 (+1) | label |  |  | glossary: driver |
| your destination | UI/Kit.lua:353 | label |  |  |  |
| Flying: %s · this summon really cost %s | UI/Kit.lua:457 | format | s s |  | glossary: summon |
| Flying here would cost %s · this summon really cost %s | UI/Kit.lua:458 | format | s s |  | glossary: summon |
| Flying here costs %s · this summon really costs %s | UI/Kit.lua:459 | format | s s |  | glossary: summon |
| Flying: %s · the summon cost the same | UI/Kit.lua:462 | format | s |  | glossary: summon |
| Flying here would cost %s · the summon cost the same | UI/Kit.lua:463 | format | s |  | glossary: summon |
| Flying here costs %s · the summon costs the same | UI/Kit.lua:464 | format | s |  | glossary: summon |
| Flying: %s · this summon saved you %s | UI/Kit.lua:467 | format | s s |  | glossary: summon |
| Flying here would cost %s · this summon saved you %s | UI/Kit.lua:468 | format | s s |  | glossary: summon |
| Flying here costs %s · this summon saves you %s | UI/Kit.lua:469 | format | s s |  | glossary: summon |
| Saved %s of flight costs | UI/Kit.lua:497 | format | s |  |  |
| %s-day ride streak | UI/Kit.lua:509 | format | s |  | glossary: ride |
| %s rides with %s | UI/Kit.lua:513 | format | s s |  | glossary: ride |
| %s in all | UI/Kit.lua:516 | format | s |  |  |
| You may not see every driver here. Try asking a driver by whisper. | UI/Kit.lua:547 | sentence |  |  | glossary: driver, whisper |
| a page and an id are needed | UI/Kit.lua:676 | pending, sentence |  |  |  |
| Data, Build and Paint are needed | UI/Kit.lua:678 | pending, sentence |  |  |  |
| Foot must be a function | UI/Kit.lua:679 | pending, label |  |  |  |
| it is there already | UI/Kit.lua:680 | pending, label |  |  |  |
| it made no part that can be shown and hidden | UI/Kit.lua:711 | pending, sentence |  |  |  |
| nobody made this block | UI/Kit.lua:726 | pending, label |  |  |  |
| "Where to?" showed its places, but its view is not where this looks for it | UI/Kit.lua:834 | pending, sentence |  |  |  |
| "Where to?" is up, but it never said which places it shows | UI/Kit.lua:838 | pending, sentence |  |  |  |
| a name is needed | UI/Kit.lua:1160 | pending, label |  |  |  |
| up must be a function that says whether it is on screen | UI/Kit.lua:1161 | pending, sentence |  |  |  |
| skip must be a list of rules | UI/Kit.lua:1162 | pending, sentence |  |  |  |
| it is there already, and nothing waits for it | UI/Kit.lua:1168 | pending, sentence |  |  |  |
| it is there already: its rank and rules stay as they are | UI/Kit.lua:1170 | pending, sentence |  |  |  |
| rank must be a number | UI/Kit.lua:1181 | pending, label |  |  |  |
| Click to see this driver and book a ride. | UI/Toasts.lua:727 (+1) | sentence |  |  | glossary: driver, ride |
| Click to open Wuber. | UI/Toasts.lua:728 (+2) | sentence |  |  |  |
| Puts back what was just reset. | UI/Toasts.lua:985 | sentence |  |  |  |
| Undo | UI/Toasts.lua:999 (+5) | label |  |  |  |
| That driver has gone offline | UI/Secure.lua:70 (+1) | sentence |  |  | glossary: driver |
| That's you! | UI/Secure.lua:71 | sentence |  |  |  |
| That driver has paused for now | UI/Secure.lua:72 (+1) | sentence |  |  | glossary: driver |
| You already have a ride under way | UI/Secure.lua:73 | sentence |  |  | glossary: ride |
| Leave your group first | UI/Secure.lua:74 (+2) | label |  |  | glossary: group |
| The network is unavailable | UI/Secure.lua:75 (+1) | sentence |  |  |  |
| You're already there | UI/Secure.lua:76 | label |  |  |  |
| Nobody summons there right now | UI/Secure.lua:77 (+2) | sentence |  |  | glossary: summon |
| You don't have enough gold for this ride. | UI/Secure.lua:79 | sentence |  |  | glossary: ride |
| Their price has just changed. | UI/Secure.lua:80 (+4) | sentence |  |  |  |
| They have just moved to another place. | UI/Secure.lua:81 (+2) | sentence |  |  |  |
| That has just changed. Look again. | UI/Secure.lua:82 (+4) | sentence |  |  |  |
| Something lies over this button. Close it, then click again. | UI/Secure.lua:83 | sentence |  |  |  |
| Not in combat. | UI/Secure.lua:84 (+9) | sentence |  |  |  |
| You need %s | UI/Secure.lua:87 (+2) | format | s |  |  |
| You pay when you land. You can ask as soon as you have enough gold. | UI/Secure.lua:88 | sentence |  |  |  |
| Ride cancelled | UI/Secure.lua:242 (+3) | label |  |  | glossary: ride |
| Ride cancelled. No whisper in combat. | UI/Secure.lua:244 (+1) | sentence |  |  | glossary: ride, whisper |
| Too late to cancel now | UI/Secure.lua:250 (+1) | label |  |  |  |
| Request sent. Click again to cancel. | UI/Secure.lua:1073 | sentence |  |  |  |
| One moment - click again | UI/Secure.lua:1074 (+11) | label |  |  |  |
| Can't request right now | UI/Secure.lua:1119 (+1) | label |  |  |  |
| Couldn't send the request | UI/Secure.lua:1119 (+1) | sentence |  |  |  |
| Request sent. No whisper in combat. | UI/Secure.lua:1147 | sentence |  |  | glossary: whisper |
| Share after combat | UI/Secure.lua:1175 (+10) | label |  |  |  |
| Can't request in combat | UI/Secure.lua:1278 (+1) | label |  |  |  |
| Request button: not set up yet. | UI/Secure.lua:2021 | sentence |  |  |  |
| Request button: not placed (%s). | UI/Secure.lua:2023 | format | s |  |  |
| Request button: %s px off the button. | UI/Secure.lua:2025 | format | s |  |  |
| Request button: covered by %s. | UI/Secure.lua:2027 | format | s |  |  |
| Request button: ready. | UI/Secure.lua:2029 | sentence |  |  |  |
| Last missed click: %s. | UI/Secure.lua:2033 | format | s |  |  |
| shown is no table | UI/Secure.lua:598 | pending, label |  |  |  |
| a driver without her price | UI/Secure.lua:602 | pending, sentence |  |  | glossary: driver |
| no driver and no place | UI/Secure.lua:603 | pending, label |  |  | glossary: driver |
| no player | UI/Secure.lua:605 | pending, label |  |  |  |
| a slot's button never stands in a list | UI/Secure.lua:726 | pending, sentence |  |  |  |
| needs an owner and seconds | UI/Secure.lua:1853 | pending, sentence |  |  |  |
| Window height changes after combat | UI/Window.lua:252 | sentence |  |  |  |
| Not enough room for Tall. | UI/Window.lua:257 | sentence |  |  |  |
| Drive | UI/Window.lua:483 (+1) | label |  |  | the driver's tab: selling summons (noun) |
| Ride | UI/Window.lua:483 (+4) | label |  |  | the rider's tab: the summon they booked (noun); glossary: ride |
| Trips | UI/Window.lua:483 (+1) | label |  |  |  |
| Find a Warlock and book a summon. | UI/Window.lua:488 | sentence |  |  | glossary: summon, warlock |
| Your rides, your rider level and the milestones you've earned. | UI/Window.lua:489 | sentence |  |  | glossary: level, ride, rider |
| Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews). | UI/Window.lua:490 | sentence |  |  | glossary: crew, driver, summon, warlock |
| A Mage can bring you food and water. | UI/Window.lua:492 (+2) | sentence |  |  | glossary: mage |
| Open the %s tab. | UI/Window.lua:809 | format | s |  |  |
| Back | UI/Window.lua:1306 (+23) | label |  |  |  |
| Hide Wuber. Your ride carries on; type /wuber to open it again. | UI/Window.lua:1846 | sentence |  |  | glossary: ride |
| Settings | UI/Window.lua:1902 (+5) | label |  |  |  |
| Every driving option, in plain words, and the rest of Wuber's settings. | UI/Window.lua:1903 | sentence |  |  |  |
| Sounds, effects, the map, and a check of your game. | UI/Window.lua:1904 | sentence |  |  |  |
| Eats | UI/Window.lua:484 (+15) | pending, label |  |  |  |
| UI.Page: the frame it was made for is in no tab | UI/Window.lua:1230 | pending, sentence |  |  |  |
| Raise | UI/Window.lua:1674 | pending, label |  |  |  |
| Azeroth | UI/Rider/HomeMap.lua:141 | label |  |  |  |
| Wuber founder | UI/Rider/HomeMap.lua:155 (+1) | label |  |  |  |
| %s · to %s | UI/Rider/HomeMap.lua:159 | format | s s |  |  |
| On the house | UI/Rider/HomeMap.lua:160 (+14) | label |  |  |  |
| Click to request | UI/Rider/HomeMap.lua:161 (+1) | label |  |  |  |
| Click to see this driver | UI/Rider/HomeMap.lua:161 | label |  |  | glossary: driver |
| Can't send | UI/Rider/HomeMap.lua:281 (+1) | label |  |  |  |
| You | UI/Rider/HomeMap.lua:377 (+5) | label |  |  |  |
| This is where riders see you. You can't book yourself. Click to open the Drive tab. | UI/Rider/HomeMap.lua:382 | sentence |  |  | glossary: rider |
| You, as a driver | UI/Rider/HomeMap.lua:382 (+1) | label |  |  | glossary: driver |
| continues by boat | UI/Rider/SeaRoute.lua:87 (+1) | label |  |  | glossary: boat |
| continues by zeppelin | UI/Rider/SeaRoute.lua:87 (+1) | label |  |  |  |
| Eastern Kingdoms | UI/Rider/WorldMap.lua:97 | label |  |  |  |
| Kalimdor | UI/Rider/WorldMap.lua:97 | label |  |  |  |
| No queue | UI/Rider/WorldMap.lua:525 | label |  |  |  |
| %s in the queue | UI/Rider/WorldMap.lua:526 | format | s |  |  |
|  · busy | UI/Rider/WorldMap.lua:695 (+1) | label |  |  |  |
|  · paused | UI/Rider/WorldMap.lua:695 | label |  |  |  |
| Click to book %s. | UI/Rider/WorldMap.lua:697 | format | s |  |  |
| Click to see this driver. | UI/Rider/WorldMap.lua:697 | sentence |  |  | glossary: driver |
| To %s | UI/Rider/WorldMap.lua:698 (+2) | format | s |  |  |
| Riders see you in %s for %s. | UI/Rider/WorldMap.lua:716 | format | s s |  | glossary: rider |
| your place | UI/Rider/WorldMap.lua:716 (+1) | label |  |  |  |
| You can't book yourself. Click to open the Drive tab. | UI/Rider/WorldMap.lua:717 | sentence |  |  |  |
| You asked for it.  | UI/Rider/WorldMap.lua:721 | label |  |  |  |
| Wanted: %s | UI/Rider/WorldMap.lua:751 | format | s |  |  |
| %s riders want to go here.  | UI/Rider/WorldMap.lua:753 | format | s |  | glossary: rider |
| 1 rider wants to go here.  | UI/Rider/WorldMap.lua:753 | sentence |  |  | glossary: rider |
| Nothing is paid now. | UI/Rider/WorldMap.lua:754 | sentence |  |  |  |
| A flight master. | UI/Rider/WorldMap.lua:800 | sentence |  |  | glossary: flight master |
| Here | UI/Rider/WorldMap.lua:828 (+2) | label |  |  |  |
| The zone you're in, with drivers near you. | UI/Rider/WorldMap.lua:828 | sentence |  |  | glossary: driver, zone |
| World | UI/Rider/WorldMap.lua:828 | label |  |  |  |
| Both continents: flight routes, drivers and wanted places. | UI/Rider/WorldMap.lua:829 | sentence |  |  | glossary: driver |
| Flight | UI/Rider/WorldMap.lua:870 | label |  |  |  |
| Boat | UI/Rider/WorldMap.lua:871 (+1) | label |  |  | glossary: boat |
| Boat or zeppelin | UI/Rider/WorldMap.lua:871 | label |  |  | glossary: boat |
| Driver | UI/Rider/WorldMap.lua:872 | label |  |  | glossary: driver |
| Wanted | UI/Rider/WorldMap.lua:873 | label |  |  |  |
| This driver | UI/Rider/Cards.lua:56 (+1) | label |  |  | glossary: driver |
| %s is a favourite. We'll tell you when they're online. | UI/Rider/Cards.lua:57 | format | s |  |  |
| %s is no longer a favourite | UI/Rider/Cards.lua:57 | format | s |  |  |
| You won't see this driver anywhere in Wuber, and Wuber never books them for you. They aren't told. Undo it here, or later in Settings. | UI/Rider/Cards.lua:76 | sentence |  |  | glossary: driver |
| %s is blocked | UI/Rider/Cards.lua:86 (+4) | format | s |  |  |
| Shows this driver again. | UI/Rider/Cards.lua:87 (+1) | sentence |  |  | glossary: driver |
| Block driver | UI/Rider/Cards.lua:89 (+4) | label |  |  | glossary: driver |
| WUBER HOUR | UI/Rider/Cards.lua:303 (+8) | label |  |  |  |
| %s's crew fought enemy players recently. You may land in a fight. | UI/Rider/Cards.lua:383 | format | s |  | glossary: crew |
| %s's crew fought enemy players just now. You may land in a fight. | UI/Rider/Cards.lua:384 | format | s |  | glossary: crew |
| %s's crew fought enemy players %s ago. You may land in a fight. | UI/Rider/Cards.lua:385 | format | s s |  | glossary: crew |
| The crew fought enemy players recently. You may land in a fight. | UI/Rider/Cards.lua:386 | sentence |  |  | glossary: crew |
| The crew fought enemy players just now. You may land in a fight. | UI/Rider/Cards.lua:387 | sentence |  |  | glossary: crew |
| The crew fought enemy players %s ago. You may land in a fight. | UI/Rider/Cards.lua:388 | format | s |  | glossary: crew |
| Danger at the landing spot | UI/Rider/Cards.lua:389 (+3) | sentence |  |  |  |
| Enemy players were seen near the summon spot. | UI/Rider/Cards.lua:391 | sentence |  |  | glossary: summon |
| Bring %d clicker | UI/Rider/Cards.lua:396 (+1) | plural | d |  |  |
| Bring %d clickers | UI/Rider/Cards.lua:396 (+1) | plural | d |  |  |
| %d ahead of you | UI/Rider/Cards.lua:406 (+2) | format | d |  |  |
| driver state: Open | UI/Rider/Cards.lua:407 (+1) | context |  |  | glossary: driver |
| Busy · crew on call: a short extra wait | UI/Rider/Cards.lua:410 | sentence |  |  | glossary: crew |
| Busy · %s waiting | UI/Rider/Cards.lua:411 | format | s |  |  |
| Busy | UI/Rider/Cards.lua:413 (+4) | label |  |  |  |
| Busy · about 2 min | UI/Rider/Cards.lua:414 | label |  |  |  |
| Paused | UI/Rider/Cards.lua:416 (+7) | label |  |  |  |
| Updated %s | UI/Rider/Cards.lua:421 | format | s |  |  |
| heard %s | UI/Rider/Cards.lua:431 | format | s |  |  |
|  A Wuber founder. Wuber was made by this driver's team. | UI/Rider/Cards.lua:493 | sentence |  |  | glossary: driver |
| Founder | UI/Rider/Cards.lua:493 (+1) | label |  |  |  |
| Danger | UI/Rider/Cards.lua:532 | label |  |  |  |
| Group full | UI/Rider/Cards.lua:540 (+2) | label |  |  | glossary: group |
| Summoned by %s | UI/Rider/Cards.lua:548 (+1) | format | s |  |  |
| Ready to summon | UI/Rider/Cards.lua:556 (+2) | label |  |  | glossary: summon |
| %s summons you to %s for %s. | UI/Rider/Cards.lua:565 | format | s s s |  | glossary: summon |
| %s runs it; %s (a Warlock) summons you to %s for %s. You pay %s. | UI/Rider/Cards.lua:566 | format | s s s s s |  | glossary: summon, warlock |
| %s summons you to %s. | UI/Rider/Cards.lua:567 (+2) | format | s s |  | glossary: summon |
| On the house (guild) | UI/Rider/Cards.lua:567 (+2) | label |  |  |  |
| %d verified summon. A summon is verified when a rider who asked through Wuber arrives by it. | UI/Rider/Cards.lua:578 (+1) | plural | d |  | glossary: rider, summon |
|  Note: %s | UI/Rider/Cards.lua:581 | format | s |  |  |
|  Paused for now. | UI/Rider/Cards.lua:583 | sentence |  |  |  |
|  Click to book. Right-click to favourite or block. | UI/Rider/Cards.lua:584 | sentence |  |  |  |
| Summon me to %s | UI/Rider/Cards.lua:708 (+1) | format | s |  | glossary: summon |
| Click to see who summons there. | UI/Rider/Cards.lua:709 | sentence |  |  | glossary: summon |
| %s has paused for now | UI/Rider/Cards.lua:806 | format | s |  |  |
| That driver | UI/Rider/Cards.lua:820 (+1) | label |  |  | glossary: driver |
| No drivers to %s right now | UI/Rider/Cards.lua:848 | format | s |  | glossary: driver |
| No place called %s | UI/Rider/Cards.lua:850 | format | s |  |  |
| Favourites get a heart, and a note when they come online. | UI/Rider/Cards.lua:956 | sentence |  |  |  |
| Remove favourite | UI/Rider/Cards.lua:977 | label |  |  |  |
| Hide for today | UI/Rider/Cards.lua:1509 | label |  |  |  |
| Hides this suggestion until tomorrow's server reset. | UI/Rider/Cards.lua:1509 | sentence |  |  |  |
| Where to? | UI/Rider/Cards.lua:1533 (+6) | sentence |  |  |  |
| Type a place, like Undercity or Booty Bay. Only drivers who match are listed. | UI/Rider/Cards.lua:1564 | sentence |  |  | glossary: driver |
| Clear | UI/Rider/Cards.lua:1565 (+8) | label |  |  |  |
| Clear the search and show every driver. | UI/Rider/Cards.lua:1565 | sentence |  |  | glossary: driver |
| Sort: Price | UI/Rider/ListBar.lua:41 | label |  |  |  |
| Sort: Ready now | UI/Rider/ListBar.lua:42 | label |  |  |  |
| Sort: Best | UI/Rider/ListBar.lua:43 | label |  |  |  |
| Open now | UI/Rider/ListBar.lua:44 (+1) | label |  |  |  |
| Drivers set their own price and note. | UI/Rider/ListBar.lua:45 | sentence |  |  | glossary: driver |
| Seen in the last 48 hours: | UI/Rider/ListBar.lua:46 | sentence |  |  |  |
| Sort the list | UI/Rider/ListBar.lua:47 | label |  |  |  |
| Best: drivers who can summon you now come first, then the cheapest. | UI/Rider/ListBar.lua:48 | sentence |  |  | glossary: driver, summon |
| Price: open drivers first, then busy, then paused; the cheapest first within each. Ready now: the same, but among busy drivers the shortest queue comes first. | UI/Rider/ListBar.lua:48 | sentence |  |  | glossary: driver |
| Show only drivers who are open, with nobody waiting and room in their group. Wuber does not keep this switch for next time. | UI/Rider/ListBar.lua:50 | sentence |  |  | glossary: driver, group |
| You pay in the trade window, after the summon. | UI/Rider/ListBar.lua:51 | sentence |  |  | glossary: summon |
| Show every driver | UI/Rider/ListBar.lua:52 | label |  |  | glossary: driver |
| Turn Open now off. | UI/Rider/ListBar.lua:53 | sentence |  |  |  |
| Places where two or more drivers were seen in the last 48 hours. Click one to be told when a driver to that place comes online. | UI/Rider/ListBar.lua:54 | sentence |  |  | glossary: driver |
|  busy driver hidden · Show | UI/Rider/ListBar.lua:93 | sentence |  |  | glossary: driver |
|  busy drivers hidden · Show | UI/Rider/ListBar.lua:93 | sentence |  |  | glossary: driver |
| All | UI/Rider/ListBar.lua:185 (+2) | label |  |  |  |
| %d driver | UI/Rider/ListBar.lua:241 (+4) | plural | d |  | glossary: driver |
| %d drivers | UI/Rider/ListBar.lua:241 (+4) | plural | d |  | glossary: driver |
| Show every driver online. | UI/Rider/ListBar.lua:346 (+2) | sentence |  |  | glossary: driver |
| Only drivers going to %s. | UI/Rider/ListBar.lua:347 | format | s |  | glossary: driver |
| All drivers | UI/Rider/ListBar.lua:355 | label |  |  | glossary: driver |
| +%d more | UI/Rider/ListBar.lua:389 (+6) | format | d |  |  |
| Seen earlier today | UI/Rider/ListBar.lua:626 | label |  |  |  |
| Watch again | UI/Rider/ListBar.lua:636 (+1) | label |  |  |  |
| Tell me when a driver comes online | UI/Rider/ListBar.lua:640 (+5) | sentence |  |  | glossary: driver |
| Drivers seen by hour | UI/Rider/ListBar.lua:645 | label |  |  | glossary: driver |
| Each bar is an hour of the day (local time) when drivers were seen recently. | UI/Rider/ListBar.lua:645 | sentence |  |  | glossary: driver |
| Heard in chat | UI/Rider/HeardRows.lua:41 (+1) | label |  |  |  |
| Not Wuber drivers. Wuber can't check what they wrote in public chat. | UI/Rider/HeardRows.lua:42 | sentence |  |  | glossary: driver |
| Whisper | UI/Rider/HeardRows.lua:43 (+1) | label |  |  | glossary: whisper |
| no price given | UI/Rider/HeardRows.lua:44 | label |  |  |  |
| Whispered. Watch your chat for the answer. | UI/Rider/HeardRows.lua:45 | sentence |  |  |  |
| Try again a little later. | UI/Rider/HeardRows.lua:47 (+2) | sentence |  |  |  |
| about %d sec | UI/Rider/HeardRows.lua:76 (+1) | format | d |  |  |
| Summon to %s | UI/Rider/HeardRows.lua:144 (+2) | format | s |  | glossary: summon |
| Whisper %s | UI/Rider/HeardRows.lua:154 | format | s |  | glossary: whisper |
| Sends one whisper from you: "%s". After that it is between you and them. Wuber does not follow this ride.\nThey wrote: "%s" | UI/Rider/HeardRows.lua:157 | format | s s |  | glossary: ride, whisper |
| Sends one whisper from you: "%s". After that it is between you and them. Wuber does not follow this ride. | UI/Rider/HeardRows.lua:159 | format | s |  | glossary: ride, whisper |
| Waiting for %s to answer | UI/Rider/ScrollHop.lua:90 (+1) | format | s |  |  |
| Declined | UI/Rider/ScrollHop.lua:93 | label |  |  |  |
| Needs both of you resting in an inn or city. | UI/Rider/ScrollHop.lua:95 | sentence |  |  | glossary: inn |
| Needs a Scroll of Liminal Passage off cooldown. | UI/Rider/ScrollHop.lua:97 | sentence |  |  |  |
| Scroll Hop · Wuber-to-Wuber | UI/Rider/ScrollHop.lua:102 | sentence |  |  |  |
| Hop to %s · %s | UI/Rider/ScrollHop.lua:103 | format | s s |  |  |
| Separate from Warlock summons · Paid by hand in trade | UI/Rider/ScrollHop.lua:104 | sentence |  |  | glossary: summon, warlock |
| Both resting | UI/Rider/ScrollHop.lua:105 | label |  |  |  |
| Scroll ready | UI/Rider/ScrollHop.lua:106 | label |  |  |  |
| Hop with Scroll (%s) | UI/Rider/ScrollHop.lua:107 (+1) | format | s |  |  |
| All %d flight paths. Nice one! | UI/Rider/FlightMap.lua:115 (+1) | format | d |  | glossary: flight path |
| %s: %d of %d. %s: open a flight map there to count it. | UI/Rider/FlightMap.lua:118 | format | s d d s |  |  |
| %d of %d flight paths | UI/Rider/FlightMap.lua:120 | format | d d |  | glossary: flight path |
| %d Stowaway out today | UI/Rider/FlightMap.lua:126 (+2) | plural | d |  |  |
| %d Stowaways out today | UI/Rider/FlightMap.lua:126 (+2) | plural | d |  |  |
| Flight map %d of %d | UI/Rider/FlightMap.lua:131 | format | d d |  |  |
| Flight path and %s, %s | UI/Rider/FlightMap.lua:210 | format | s s |  | glossary: flight path |
| %s: flight path and %s, %s | UI/Rider/FlightMap.lua:211 | format | s s s |  | glossary: flight path |
| %s, %d yards away | UI/Rider/FlightMap.lua:226 | format | s d |  |  |
| with %s | UI/Rider/FlightMap.lua:226 (+2) | format | s |  |  |
| From %s, your nearest flight path: a ride of at least %d min | UI/Rider/FlightMap.lua:243 | format | s d |  | glossary: flight path, ride |
| FLIGHT MAP | UI/Rider/FlightMap.lua:254 | label |  |  |  |
| New | UI/Rider/FlightMap.lua:254 (+2) | label |  |  |  |
| STOWAWAYS | UI/Rider/FlightMap.lua:254 | label |  |  |  |
| All of today's Stowaways picked up. | UI/Rider/FlightMap.lua:277 (+1) | sentence |  |  |  |
| Stowaways | UI/Rider/FlightMap.lua:278 (+4) | label |  |  |  |
| Explore | UI/Rider/FlightMap.lua:286 (+2) | label |  |  |  |
| Flight map | UI/Rider/FlightMap.lua:286 | label |  |  |  |
| %d of %d | UI/Rider/FlightMap.lua:288 | format | d d |  |  |
| %d to go · %d with a driver open now | UI/Rider/FlightMap.lua:302 | format | d d |  | glossary: driver |
| %s: not counted yet | UI/Rider/FlightMap.lua:303 | format | s |  |  |
| Open any flight map once. | UI/Rider/FlightMap.lua:305 | sentence |  |  |  |
| Wuber then lists the flight paths this character still lacks, and who can summon you there. | UI/Rider/FlightMap.lua:306 | sentence |  |  | glossary: flight path, summon |
| Driver open now | UI/Rider/FlightMap.lua:310 | label |  |  | glossary: driver |
| No driver right now | UI/Rider/FlightMap.lua:310 | label |  |  | glossary: driver |
| Wuber counts your flight paths when you open a flight map. Nothing is sent. | UI/Rider/FlightMap.lua:311 | sentence |  |  | glossary: flight path |
| Got one of these already? Open the flight map there and it's ticked off. | UI/Rider/FlightMap.lua:312 | sentence |  |  |  |
| row reason | UI/Rider/FlightMap.lua:97 | pending, label |  |  |  |
| double value | UI/Rider/FlightMap.lua:162 | pending, label |  |  |  |
| row picture | UI/Rider/FlightMap.lua:258 | pending, label |  |  |  |
| busy | UI/Rider/Home.lua:105 | label |  |  |  |
| paused | UI/Rider/Home.lua:106 (+1) | label |  |  |  |
| open | UI/Rider/Home.lua:107 | label |  |  |  |
| You're busy as a driver | UI/Rider/Home.lua:110 | label |  |  | glossary: driver |
| You're paused as a driver | UI/Rider/Home.lua:111 | sentence |  |  | glossary: driver |
| You're open as a driver | UI/Rider/Home.lua:112 | label |  |  | glossary: driver |
| somewhere | UI/Rider/Home.lua:114 | label |  |  |  |
| Riders see you like this, in their list and on the maps. You can't book yourself. Click to open the Drive tab. | UI/Rider/Home.lua:119 | sentence |  |  | glossary: rider |
| usual hours, 24-hour clock: %d-%d | UI/Rider/Home.lua:162 | context | d d |  |  |
| %d days ago | UI/Rider/Home.lua:181 | format | d |  |  |
| yesterday | UI/Rider/Home.lua:181 | label |  |  |  |
| Tell me when one to %s opens\n%s | UI/Rider/Home.lua:249 | format | s s |  |  |
| Tell me when a driver opens | UI/Rider/Home.lua:253 (+4) | sentence |  |  | glossary: driver |
| We'll tell you when one's online | UI/Rider/Home.lua:253 (+4) | sentence |  |  |  |
| Drivers to %s | UI/Rider/Home.lua:263 | format | s |  | glossary: driver |
| Matching drivers | UI/Rider/Home.lua:265 | label |  |  | glossary: driver |
| Drivers online | UI/Rider/Home.lua:267 | label |  |  | glossary: driver |
| %d open · %d online | UI/Rider/Home.lua:271 | format | d d |  |  |
| %d driver open right now | UI/Rider/Home.lua:273 (+1) | plural | d |  | glossary: driver |
| %d drivers open right now | UI/Rider/Home.lua:273 (+1) | plural | d |  | glossary: driver |
| You're %s in line | UI/Rider/Home.lua:292 (+2) | format | s |  |  |
| You're next | UI/Rider/Home.lua:292 (+3) | label |  |  |  |
| Your ride · %s to %s | UI/Rider/Home.lua:294 | format | s s |  | glossary: ride |
| Back to your ride's screen. | UI/Rider/Home.lua:297 | sentence |  |  | glossary: ride |
| Your ride | UI/Rider/Home.lua:297 (+1) | label |  |  | glossary: ride |
| Your raid · summons at no charge | UI/Rider/Home.lua:309 | sentence |  |  | glossary: raid, summon |
| You're on the summon list | UI/Rider/Home.lua:312 | sentence |  |  | glossary: summon |
| Your summon is coming | UI/Rider/Home.lua:312 | label |  |  | glossary: summon |
| Click Accept when it opens | UI/Rider/Home.lua:313 | sentence |  |  |  |
| Cancel request | UI/Rider/Home.lua:314 (+3) | label |  |  |  |
| Cancel my request | UI/Rider/Home.lua:315 (+1) | label |  |  |  |
| Takes you off your raid's summon list. | UI/Rider/Home.lua:315 (+1) | sentence |  |  | glossary: raid, summon |
| Get summoned to %s | UI/Rider/Home.lua:317 | format | s |  |  |
| the raid | UI/Rider/Home.lua:317 | label |  |  | glossary: raid |
| %d Warlock | UI/Rider/Home.lua:318 | plural | d |  | glossary: warlock |
| %d Warlocks | UI/Rider/Home.lua:318 | plural | d |  | glossary: warlock |
| %s runs summons | UI/Rider/Home.lua:318 | format | s |  | glossary: summon |
| Your raid leader runs summons at no charge for the raid with Wuber. Ask here instead of typing in raid chat. | UI/Rider/Home.lua:321 (+1) | sentence |  |  | glossary: raid, summon |
| Your usual | UI/Rider/Home.lua:333 (+1) | label |  |  |  |
| Your most frequent ride. One click takes you straight to booking it. | UI/Rider/Home.lua:337 | sentence |  |  | glossary: ride |
| Your usual: %s - nobody's there right now | UI/Rider/Home.lua:348 | format | s |  |  |
| Riders see you as paused. Open up on the Drive tab to take riders. | UI/Rider/Home.lua:376 | sentence |  |  | glossary: rider |
| Riders see you in %s for %s. No other drivers are online. | UI/Rider/Home.lua:377 | format | s s |  | glossary: driver, rider |
| Nobody goes there yet. Drivers see what you'd like to pay. | UI/Rider/Home.lua:379 | sentence |  |  | glossary: driver |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | UI/Rider/Home.lua:381 (+1) | sentence |  |  | glossary: driver |
| Usually here %s | UI/Rider/Home.lua:385 (+1) | format | s |  |  |
| Last driver seen %s. Drivers appear here as soon as they open. | UI/Rider/Home.lua:386 | format | s |  | glossary: driver |
| Drivers show up here the moment they go online. | UI/Rider/Home.lua:388 (+1) | sentence |  |  | glossary: driver |
| More | UI/Rider/Home.lua:396 (+2) | label |  |  |  |
| Ask for a summon, ping drivers, or see how Wuber finds drivers. | UI/Rider/Home.lua:397 | sentence |  |  | glossary: driver, summon |
| More options | UI/Rider/Home.lua:397 | label |  |  |  |
| Ask for a summon | UI/Rider/Home.lua:399 (+5) | label |  |  | glossary: summon |
| Ask for a summon: you already did. | UI/Rider/Home.lua:401 (+2) | sentence |  |  | glossary: summon |
| Ask for a summon to %s | UI/Rider/Home.lua:402 | format | s |  | glossary: summon |
| a place | UI/Rider/Home.lua:403 | label |  |  |  |
| Tell drivers you want %s: pick what you'd pay, and drivers nearby see it for 30 minutes. %s | UI/Rider/Home.lua:404 | format | s s |  | glossary: driver |
| Ping again in %d s | UI/Rider/Home.lua:408 | format | d |  |  |
| Ping drivers | UI/Rider/Home.lua:408 (+1) | label |  |  | glossary: driver |
| Ask every driver online to check in now, in case one was missed. | UI/Rider/Home.lua:409 | sentence |  |  | glossary: driver |
| You can ping again in %s s | UI/Rider/Home.lua:409 (+1) | format | s |  |  |
| Why can't I see anyone? | UI/Rider/Home.lua:411 | sentence |  |  |  |
| How Wuber finds drivers, and what helps when the list is short. | UI/Rider/Home.lua:412 | sentence |  |  | glossary: driver |
| Nobody summons to %s right now | UI/Rider/Home.lua:449 | format | s |  | glossary: summon |
| No drivers to %s yet | UI/Rider/Home.lua:453 | format | s |  | glossary: driver |
| No drivers match that | UI/Rider/Home.lua:455 | label |  |  | glossary: driver |
| No driver is open right now. | UI/Rider/Home.lua:457 (+1) | sentence |  |  | glossary: driver |
| No drivers online | UI/Rider/Home.lua:457 | label |  |  | glossary: driver |
| Drivers see you want it. | UI/Rider/Home.lua:461 (+1) | sentence |  |  | glossary: driver |
| You've mostly seen drivers around %s (local time). They appear here as soon as they open. | UI/Rider/Home.lua:463 | format | s |  | glossary: driver |
| You're listed as a driver | UI/Rider/Home.lua:467 | sentence |  |  | glossary: driver |
| See all drivers | UI/Rider/Home.lua:476 (+6) | label |  |  | glossary: driver |
| Wuber is looking for drivers. Got a Warlock, or a friend with one? | UI/Rider/Home.lua:492 | sentence |  |  | glossary: driver, warlock |
| Posts one line in guild or party chat asking if anyone knows a Warlock who wants to drive. | UI/Rider/Home.lua:493 | sentence |  |  | glossary: party, warlock |
| Tell me when one opens | UI/Rider/Home.lua:586 | label |  |  |  |
| You asked for %s · %s | UI/Rider/Home.lua:593 | format | s s |  |  |
| %s min | UI/Rider/Home.lua:594 | format | s |  |  |
| Remove | UI/Rider/Home.lua:595 (+6) | label |  |  |  |
| Drivers stop seeing it. | UI/Rider/Home.lua:596 (+1) | sentence |  |  | glossary: driver |
| Drivers see that you want this place. It ends when you book a ride, a driver starts serving it, you remove it, or after 30 minutes. %s | UI/Rider/Home.lua:597 | format | s |  | glossary: driver, ride |
| Summon me | UI/Rider/Home.lua:616 (+5) | label |  |  | glossary: summon |
| Same as typing 123 in raid chat. A Warlock summons you to the raid. It costs nothing. | UI/Rider/Home.lua:617 | sentence |  |  | glossary: raid, summon, warlock |
| Ride again · %s · %s | UI/Rider/Home.lua:620 | format | s s |  | glossary: ride |
| Asked every driver to check in | UI/Rider/Home.lua:707 | sentence |  |  | glossary: driver |
| Drivers were just asked - they're answering | UI/Rider/Home.lua:707 | sentence |  |  | glossary: driver |
| Can't send right now | UI/Rider/Home.lua:710 | label |  |  |  |
| Can't ping right now | UI/Rider/Home.lua:715 (+1) | label |  |  |  |
| Tell a Warlock | UI/Rider/Home.lua:1346 (+2) | label |  |  | glossary: warlock |
| Know a Warlock? Wuber is looking for summon drivers on this realm. | UI/Rider/Home.lua:1352 | sentence |  |  | glossary: driver, summon, warlock |
| Your usual: hidden while you search. | UI/Rider/Home.lua:1524 | sentence |  |  |  |
| Your usual: no rides yet, so no usual place. | UI/Rider/Home.lua:1527 | sentence |  |  | glossary: ride |
| Your usual: you are already there. | UI/Rider/Home.lua:1528 | sentence |  |  |  |
| Your usual: %s is paused right now. | UI/Rider/Home.lua:1549 | format | s |  |  |
| Your usual: %s is not open at %s right now. | UI/Rider/Home.lua:1550 (+1) | format | s s |  |  |
| Your usual: nobody is open at %s. | UI/Rider/Home.lua:1561 | format | s |  |  |
| What riders want: off in Settings. | UI/Rider/Home.lua:1564 | sentence |  |  | glossary: rider |
| Ask for a summon: a driver already serves that place. | UI/Rider/Home.lua:1565 | sentence |  |  | glossary: driver, summon |
| Ask for a summon: drivers are online right now. | UI/Rider/Home.lua:1566 | sentence |  |  | glossary: driver, summon |
| Ask for a summon: not while your raid runs summons. | UI/Rider/Home.lua:1567 | sentence |  |  | glossary: raid, summon |
| Ask for a summon: only for a town or city. | UI/Rider/Home.lua:1568 | sentence |  |  | glossary: summon |
| Ask for a summon: you are already there. | UI/Rider/Home.lua:1569 | sentence |  |  | glossary: summon |
| Ask for a summon: Wuber can't send messages right now. | UI/Rider/Home.lua:1570 | sentence |  |  | glossary: summon |
| Ask for a summon: you are an open driver. | UI/Rider/Home.lua:1572 | sentence |  |  | glossary: driver, summon |
| Orgrimmar | UI/Rider/Home.lua:202 (+1) | pending, label |  |  |  |
| Thunder Bluff | UI/Rider/Home.lua:202 (+1) | pending, label |  |  |  |
| Undercity | UI/Rider/Home.lua:202 (+1) | pending, label |  |  |  |
| Darnassus | UI/Rider/Home.lua:203 (+1) | pending, label |  |  |  |
| Ironforge | UI/Rider/Home.lua:203 (+2) | pending, label |  |  |  |
| Stormwind | UI/Rider/Home.lua:203 (+1) | pending, label |  |  |  |
| zeppelin | UI/Rider/Booking.lua:50 | label |  |  |  |
| boat | UI/Rider/Booking.lua:51 | label |  |  | glossary: boat |
| Saves at least %s | UI/Rider/Booking.lua:82 (+1) | format | s |  |  |
| About the same | UI/Rider/Booking.lua:83 | label |  |  |  |
| Summon wins by about %s | UI/Rider/Booking.lua:86 | format | s |  | glossary: summon |
| Summon wins by %s | UI/Rider/Booking.lua:87 | format | s |  | glossary: summon |
| Summon wins | UI/Rider/Booking.lua:89 | label |  |  | glossary: summon |
| The boat costs nothing, about %s slower | UI/Rider/Booking.lua:98 | format | s |  | glossary: boat |
| The zeppelin costs nothing, about %s slower | UI/Rider/Booking.lua:98 | format | s |  |  |
| The boat costs nothing, %s slower | UI/Rider/Booking.lua:99 | format | s |  | glossary: boat |
| The zeppelin costs nothing, %s slower | UI/Rider/Booking.lua:99 | format | s |  |  |
| The boat costs nothing | UI/Rider/Booking.lua:101 | label |  |  | glossary: boat |
| The zeppelin costs nothing | UI/Rider/Booking.lua:101 | sentence |  |  |  |
| The boat is %s cheaper, about %s slower | UI/Rider/Booking.lua:109 | format | s s |  | glossary: boat |
| The zeppelin is %s cheaper, about %s slower | UI/Rider/Booking.lua:109 | format | s s |  |  |
| The boat is %s cheaper, %s slower | UI/Rider/Booking.lua:110 | format | s s |  | glossary: boat |
| The zeppelin is %s cheaper, %s slower | UI/Rider/Booking.lua:110 | format | s s |  |  |
| The boat is %s cheaper | UI/Rider/Booking.lua:112 | format | s |  | glossary: boat |
| The zeppelin is %s cheaper | UI/Rider/Booking.lua:112 | format | s |  |  |
| Flying is %s cheaper, about %s slower | UI/Rider/Booking.lua:115 | format | s s |  |  |
| Flying is %s cheaper, %s slower | UI/Rider/Booking.lua:116 | format | s s |  |  |
| Flying is %s cheaper | UI/Rider/Booking.lua:118 | format | s |  |  |
| The boat wins | UI/Rider/Booking.lua:120 | label |  |  | glossary: boat |
| The zeppelin wins | UI/Rider/Booking.lua:120 | label |  |  |  |
| Flying wins | UI/Rider/Booking.lua:121 | label |  |  |  |
| %d sec | UI/Rider/Booking.lua:195 (+4) | format | d |  |  |
| On your own: fly to %s, about %s, then ride at least %s. | UI/Rider/Booking.lua:207 | format | s s s |  | glossary: ride |
| On your own: fly to %s, %s, then ride at least %s. | UI/Rider/Booking.lua:208 | format | s s s |  | glossary: ride |
| By summon: %s, usually about %s. | UI/Rider/Booking.lua:209 | format | s s |  | glossary: summon |
| Summon | UI/Rider/Booking.lua:210 (+1) | label |  |  | glossary: summon |
| "About" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer. | UI/Rider/Booking.lua:214 | sentence |  |  | glossary: flight path, mount, ride |
| Open a flight map here once and Wuber can compare flying with a summon. | UI/Rider/Booking.lua:225 | sentence |  |  | glossary: summon |
| Next time, fly here: about %s from %s. | UI/Rider/Booking.lua:235 | format | s s |  |  |
| Summon is %s faster | UI/Rider/Booking.lua:238 (+1) | format | s |  | glossary: summon |
| Summon is about %s faster | UI/Rider/Booking.lua:238 (+1) | format | s |  | glossary: summon |
| On your own | UI/Rider/Booking.lua:265 | label |  |  |  |
| Fly + boat | UI/Rider/Booking.lua:297 | label |  |  | glossary: boat |
| Fly + zeppelin | UI/Rider/Booking.lua:297 | label |  |  |  |
| Zeppelin | UI/Rider/Booking.lua:297 | label |  |  |  |
| Search for a place first. | UI/Rider/Booking.lua:354 (+1) | sentence |  |  |  |
| You'll get a note when a driver to %s comes online. Click to stop. | UI/Rider/Booking.lua:356 (+1) | format | s |  | glossary: driver |
| Get a note the moment a driver to %s comes online. | UI/Rider/Booking.lua:357 (+1) | format | s |  | glossary: driver |
| Fly | UI/Rider/Booking.lua:385 | label |  |  |  |
| In all: at least %s | UI/Rider/Booking.lua:387 | format | s |  |  |
| about %s | UI/Rider/Booking.lua:391 (+8) | format | s |  |  |
| costing %s | UI/Rider/Booking.lua:392 (+1) | format | s |  |  |
| %s (net %s) | UI/Rider/Booking.lua:410 | format | s s |  |  |
| costing %s (net %s) | UI/Rider/Booking.lua:410 | format | s s |  |  |
| %s (saves %s) | UI/Rider/Booking.lua:412 | format | s s |  |  |
| costing %s (saves %s) | UI/Rider/Booking.lua:412 | format | s s |  |  |
| Fly or summon? | UI/Rider/Booking.lua:426 (+2) | sentence |  |  | glossary: summon |
| Where the knob sits weighs the time a summon saves against what it costs more than flying. A flight time with about in front is worked out from the flight paths, not timed. | UI/Rider/Booking.lua:430 | sentence |  |  | glossary: flight path, summon |
| Where the knob sits weighs the time a summon saves against what it costs more than flying. | UI/Rider/Booking.lua:431 | sentence |  |  | glossary: summon |
| Your trip | UI/Rider/Booking.lua:460 (+1) | label |  |  |  |
| %s to %s. Flying there takes a zeppelin on the way. | UI/Rider/Booking.lua:462 | format | s s |  |  |
| %s to %s. Flying there takes a boat on the way. | UI/Rider/Booking.lua:463 | format | s s |  | glossary: boat |
| %s to %s. From where you stand to where the driver summons you. | UI/Rider/Booking.lua:464 | format | s s |  | glossary: driver, summon |
| Your rider level | UI/Rider/Booking.lua:480 (+1) | label |  |  | glossary: level, rider |
| %d more ride to the next level. | UI/Rider/Booking.lua:483 | plural | d |  | glossary: level, ride |
| %d more rides to the next level. | UI/Rider/Booking.lua:483 | plural | d |  | glossary: level, ride |
| Bronze from 3 rides, Silver from 10, Gold from 25. | UI/Rider/Booking.lua:483 | sentence |  |  | glossary: ride |
| Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level. | UI/Rider/Booking.lua:484 | sentence |  |  | glossary: driver, level, ride |
| Leave group | UI/Rider/Booking.lua:498 (+7) | label |  |  | glossary: group |
| Leave your group so the driver can invite you to theirs. | UI/Rider/Booking.lua:499 (+2) | sentence |  |  | glossary: driver, group |
| Leave your group from your portrait menu | UI/Rider/Booking.lua:516 | sentence |  |  | glossary: group |
| You left your group | UI/Rider/Booking.lua:516 (+1) | label |  |  | glossary: group |
| No more alerts for %s | UI/Rider/Booking.lua:538 (+1) | format | s |  |  |
| We'll tell you when a driver to %s comes online | UI/Rider/Booking.lua:538 | format | s |  | glossary: driver |
| Turn alert off | UI/Rider/Booking.lua:552 (+1) | label |  |  |  |
| same continent | UI/Rider/Booking.lua:287 | pending, label |  |  |  |
| Nothing is paid now. You pay when you land. | UI/Rider/Confirm.lua:63 | sentence |  |  |  |
| You're helping %s right now | UI/Rider/Confirm.lua:92 (+1) | format | s |  |  |
| Leave their group first, then ask for a ride. | UI/Rider/Confirm.lua:93 (+1) | sentence |  |  | glossary: group, ride |
| %s ride with %s | UI/Rider/Confirm.lua:110 (+1) | format | s s |  | glossary: ride |
| Your first ride with %s | UI/Rider/Confirm.lua:119 | format | s |  | glossary: ride |
| The usual fare to %s (%s) | UI/Rider/Confirm.lua:131 | format | s s |  | glossary: fare |
| %s under the usual %s to %s | UI/Rider/Confirm.lua:133 | format | s s s |  |  |
| %s over the usual %s to %s | UI/Rider/Confirm.lua:135 | format | s s s |  |  |
| Bring clickers | UI/Rider/Confirm.lua:139 | label |  |  |  |
| No clickers needed | UI/Rider/Confirm.lua:139 | label |  |  |  |
| Net %s vs flying | UI/Rider/Confirm.lua:160 | format | s |  |  |
| Saves %s vs flying | UI/Rider/Confirm.lua:160 | format | s |  |  |
| You're in a group. Leave it so the driver can invite you. | UI/Rider/Confirm.lua:178 | sentence |  |  | glossary: driver, group |
| Back to the list of drivers. | UI/Rider/Confirm.lua:183 (+4) | sentence |  |  | glossary: driver |
| This driver went offline | UI/Rider/Confirm.lua:209 | label |  |  | glossary: driver |
| driver name: %s summons | UI/Rider/Confirm.lua:238 | context | s |  | glossary: driver, summon |
| You need no clickers. | UI/Rider/Confirm.lua:241 | sentence |  |  |  |
| Bring %d friend to click the portal. | UI/Rider/Confirm.lua:243 | plural | d |  | glossary: portal |
| Bring %d friends to click the portal. | UI/Rider/Confirm.lua:243 | plural | d |  | glossary: portal |
| %d verified summons. A summon is verified when a rider who asked through Wuber arrives by it. | UI/Rider/Confirm.lua:257 | plural | d |  | glossary: rider, summon |
| 67s cap and half-price BALLER MODE (2g 50s) locked in when your ride is accepted. | UI/Rider/Confirm.lua:266 | sentence |  |  | glossary: ride |
| Wuber saw a fight or enemy players near where you'll land. You can still book; be ready. | UI/Rider/Confirm.lua:272 | sentence |  |  |  |
| About this driver | UI/Rider/Confirm.lua:284 | label |  |  | glossary: driver |
| Your rides with this driver (the trips Wuber keeps) and their fare against other drivers to the same place. | UI/Rider/Confirm.lua:285 | sentence |  |  | glossary: driver, fare, ride |
| On the house (guild): nothing to pay, no trade. | UI/Rider/Confirm.lua:292 (+3) | sentence |  |  |  |
| Pay %s when you land | UI/Rider/Confirm.lua:294 (+1) | format | s |  |  |
|  · group full | UI/Rider/Confirm.lua:296 | label |  |  | glossary: group |
| How you pay | UI/Rider/Confirm.lua:297 (+1) | label |  |  |  |
| Nothing now. After the summon your driver opens a trade: you type the gold yourself and click Trade. | UI/Rider/Confirm.lua:298 (+1) | sentence |  |  | glossary: driver, summon |
| Summon me · %s | UI/Rider/Confirm.lua:302 (+3) | format | s |  | glossary: summon |
| You're already in %s. | UI/Rider/Confirm.lua:305 (+1) | format | s |  |  |
| This driver summons to %s, where you are now. Go back and pick a driver going somewhere else. | UI/Rider/Confirm.lua:306 | format | s |  | glossary: driver, summon |
| Can't request | UI/Rider/Confirm.lua:308 (+2) | label |  |  |  |
| Summon me · %s (in combat: no whisper) | UI/Rider/Confirm.lua:311 | format | s |  | glossary: summon, whisper |
| Summon me · %s (busy) | UI/Rider/Confirm.lua:313 | format | s |  | glossary: summon |
| Sends your request now. The chat whisper can't be sent in combat; the driver still gets it. | UI/Rider/Confirm.lua:317 (+1) | sentence |  |  | glossary: driver, whisper |
| Whispers the driver and sends your request. You pay after you arrive. | UI/Rider/Confirm.lua:320 (+2) | sentence |  |  | glossary: driver, whisper |
| Whispers: "%s" | UI/Rider/Confirm.lua:321 | format | s |  | glossary: whisper |
| Free, or up to %s | UI/Rider/Confirm.lua:380 | format | s |  |  |
| Wuber picks the best open driver. | UI/Rider/Confirm.lua:407 (+3) | sentence |  |  | glossary: driver |
| %d open driver | UI/Rider/Confirm.lua:413 | plural | d |  | glossary: driver |
| %d open drivers | UI/Rider/Confirm.lua:413 | plural | d |  | glossary: driver |
| No driver is open to %s right now. | UI/Rider/Confirm.lua:414 (+1) | format | s |  | glossary: driver |
| Summon me · up to %s | UI/Rider/Confirm.lua:441 | format | s |  | glossary: summon |
| Pay by trade after you arrive | UI/Rider/Confirm.lua:445 | sentence |  |  |  |
| from %s | UI/Rider/Confirm.lua:615 (+2) | format | s |  |  |
| no driver yet | UI/Rider/Confirm.lua:615 | label |  |  | glossary: driver |
| Choose a place | UI/Rider/Confirm.lua:636 (+4) | label |  |  |  |
| up to %s | UI/Rider/Confirm.lua:660 | format | s |  |  |
| to %s · %s | UI/Rider/Confirm.lua:663 | format | s s |  |  |
| Which town? | UI/Rider/Confirm.lua:753 | sentence |  |  |  |
| Already asked | UI/Rider/Confirm.lua:768 (+1) | label |  |  |  |
| Offer %s | UI/Rider/Confirm.lua:769 | format | s |  |  |
| What you'd like to pay for a summon there. Drivers see it; nothing is paid now. | UI/Rider/Confirm.lua:769 (+1) | sentence |  |  | glossary: driver, summon |
| Custom | UI/Rider/Confirm.lua:771 (+1) | label |  |  |  |
| Your own amount | UI/Rider/Confirm.lua:772 (+1) | label |  |  |  |
| Type an amount like 1g 20s or 3g, then press Enter. | UI/Rider/Confirm.lua:777 (+1) | sentence |  |  |  |
| Drivers nearby see that you want %s for about %s for 30 minutes. %s | UI/Rider/Confirm.lua:779 | format | s s s |  | glossary: driver |
| %s goes there now. | UI/Rider/Confirm.lua:792 | format | s |  |  |
| Drivers see you want %s | UI/Rider/Confirm.lua:832 | format | s |  | glossary: driver |
| Not during a ride | UI/Rider/Confirm.lua:834 (+1) | label |  |  | glossary: ride |
| Pick a town or city | UI/Rider/Confirm.lua:834 | label |  |  |  |
| Someone summons there now: book them | UI/Rider/Confirm.lua:834 | sentence |  |  | glossary: summon |
| Couldn't ask right now | UI/Rider/Confirm.lua:835 (+1) | label |  |  |  |
| Drivers don't see it any more | UI/Rider/Confirm.lua:845 | sentence |  |  | glossary: driver |
| You're off the summon list | UI/Rider/Confirm.lua:889 | sentence |  |  | glossary: summon |
| Asked %s's Warlocks for a summon | UI/Rider/Confirm.lua:910 | format | s |  | glossary: summon, warlock |
| Counted from the trips Wuber keeps on this account. | UI/Rider/Confirm.lua:1136 | sentence |  |  |  |
| Rides with this driver | UI/Rider/Confirm.lua:1136 | label |  |  | glossary: driver, ride |
| Somewhere else | UI/Rider/Confirm.lua:1597 | label |  |  |  |
| search | UI/Rider/Confirm.lua:1597 | label |  |  |  |
| GLOW UP: %s. Riders have been tipping this driver. | UI/Rider/Pay.lua:160 | format | s |  | glossary: driver, rider |
| A tip of %d%% or more adds to your driver's GLOW UP. | UI/Rider/Pay.lua:211 | format | d |  | glossary: driver, tip |
| Check the gold: you typed %s, but %s is due. | UI/Rider/Pay.lua:254 | format | s s |  |  |
| click Trade in the trade window | UI/Rider/Pay.lua:297 (+1) | sentence |  |  |  |
| Wuber: %s | UI/Rider/Pay.lua:327 (+1) | format | s |  |  |
| %s isn't your driver or crew. Don't pay this trade: pay %s. | UI/Rider/Pay.lua:333 | format | s s |  | glossary: crew, driver |
| Pay %s | UI/Rider/Pay.lua:339 (+1) | format | s |  |  |
| In the queue | UI/Rider/Ride.lua:153 (+1) | label |  |  |  |
| %s is getting ready | UI/Rider/Ride.lua:155 | format | s |  |  |
| Opening rift... | UI/Rider/Ride.lua:157 | sentence |  |  |  |
| Opening rift... %s/%s clickers clicked | UI/Rider/Ride.lua:159 | format | s s |  |  |
| The driver's summon is finishing... | UI/Rider/Ride.lua:162 (+1) | sentence |  |  | glossary: driver, summon |
| Summon sent - accept it! | UI/Rider/Ride.lua:163 | sentence |  |  | glossary: summon |
| The portal closed - trying again | UI/Rider/Ride.lua:165 | sentence |  |  | glossary: portal |
| The portal is up | UI/Rider/Ride.lua:195 | label |  |  | glossary: portal |
| %s is summoning you to %s | UI/Rider/Ride.lua:196 | format | s s |  |  |
| Ready to teleport to %s | UI/Rider/Ride.lua:196 | format | s |  |  |
| Finding your driver | UI/Rider/Ride.lua:198 | label |  |  | glossary: driver |
| Waiting for %s to accept... | UI/Rider/Ride.lua:198 | format | s |  |  |
| %s accepted | UI/Rider/Ride.lua:202 | format | s |  |  |
| A group invite is on its way in about %d min. | UI/Rider/Ride.lua:204 | format | d |  | glossary: group |
| A group invite is on its way in about %s s. | UI/Rider/Ride.lua:204 | format | s |  | glossary: group |
| A group invite is on its way shortly. | UI/Rider/Ride.lua:204 | sentence |  |  | glossary: group |
| %s invited you | UI/Rider/Ride.lua:206 | format | s |  |  |
| Join the group to be summoned. | UI/Rider/Ride.lua:207 | sentence |  |  | glossary: group |
| Joining the group | UI/Rider/Ride.lua:207 | label |  |  | glossary: group |
| Accept the invite when it comes. You'll be summoned to %s. | UI/Rider/Ride.lua:208 | format | s |  |  |
| Wuber accepted %s's invite for you. | UI/Rider/Ride.lua:209 | format | s |  |  |
| You're in the group | UI/Rider/Ride.lua:211 | label |  |  | glossary: group |
| Click Accept when the summon comes. | UI/Rider/Ride.lua:212 | sentence |  |  | glossary: summon |
| Stay put | UI/Rider/Ride.lua:212 | label |  |  |  |
| Portal opening | UI/Rider/Ride.lua:214 (+2) | label |  |  | glossary: portal |
| Your summon is under way | UI/Rider/Ride.lua:214 | label |  |  | glossary: summon |
| Your portal to %s is coming. | UI/Rider/Ride.lua:215 | format | s |  | glossary: portal |
| Time to pay | UI/Rider/Ride.lua:218 | label |  |  |  |
| You've arrived | UI/Rider/Ride.lua:218 | label |  |  |  |
| Welcome to %s. | UI/Rider/Ride.lua:219 | format | s |  |  |
| Summoned by %s. | UI/Rider/Ride.lua:220 | format | s |  |  |
| On the way | UI/Rider/Ride.lua:222 (+2) | label |  |  |  |
| %s needs a moment. Your summon starts when they're ready. | UI/Rider/Ride.lua:224 | format | s |  | glossary: summon |
| Come back to life first. | UI/Rider/Ride.lua:226 | sentence |  |  |  |
| Accepted | UI/Rider/Ride.lua:231 (+2) | label |  |  |  |
| Arrived | UI/Rider/Ride.lua:231 (+2) | label |  |  |  |
| Finding a driver | UI/Rider/Ride.lua:231 (+1) | label |  |  | glossary: driver |
| Portal open | UI/Rider/Ride.lua:231 (+1) | label |  |  | glossary: portal |
| Crew ride | UI/Rider/Ride.lua:240 (+5) | label |  |  | glossary: crew, ride |
| Wuber driver | UI/Rider/Ride.lua:240 (+1) | label |  |  | glossary: driver |
| Gift | UI/Rider/Ride.lua:245 (+1) | label |  |  |  |
| Pay when you land | UI/Rider/Ride.lua:250 (+3) | label |  |  |  |
| Nothing to pay | UI/Rider/Ride.lua:252 (+2) | label |  |  |  |
| Paid %s to %s | UI/Rider/Ride.lua:253 (+1) | format | s s |  |  |
| %s of %s have clicked | UI/Rider/Ride.lua:285 | format | s s |  |  |
| Clickers | UI/Rider/Ride.lua:285 | label |  |  |  |
| any moment now | UI/Rider/Ride.lua:318 (+1) | label |  |  |  |
| %s · declined | UI/Rider/Ride.lua:349 | format | s |  |  |
| %s · no answer | UI/Rider/Ride.lua:350 | format | s |  |  |
| Asking %s... | UI/Rider/Ride.lua:353 (+1) | format | s |  |  |
| That invite is from a driver who answered too late. | UI/Rider/Ride.lua:355 | sentence |  |  | glossary: driver |
| %s isn't your driver | UI/Rider/Ride.lua:360 (+1) | format | s |  | glossary: driver |
| Answer the open group invite first. Then %s can invite you. | UI/Rider/Ride.lua:360 | format | s |  | glossary: group |
| You're in a group. Leave it so %s can invite you. | UI/Rider/Ride.lua:366 (+2) | format | s |  | glossary: group |
| Don't pay this trade: pay %s. | UI/Rider/Ride.lua:377 (+1) | format | s |  |  |
| %s isn't your driver or their crew. Cancel this trade and wait for %s. | UI/Rider/Ride.lua:378 | format | s s |  | glossary: crew, driver |
| Not your driver | UI/Rider/Ride.lua:378 (+1) | label |  |  | glossary: driver |
| Check before accepting | UI/Rider/Ride.lua:385 | label |  |  |  |
| Summoner is in %s | UI/Rider/Ride.lua:385 | format | s |  |  |
| Nobody in this group seems to be in %s. | UI/Rider/Ride.lua:386 | format | s |  | glossary: group |
| Not %s - check before accepting | UI/Rider/Ride.lua:386 | format | s |  |  |
| Check before you accept | UI/Rider/Ride.lua:387 | label |  |  |  |
| Careful: nobody in this group seems to be in %s. | UI/Rider/Ride.lua:388 | format | s |  | glossary: group |
| Careful: your summoner is in %s, not %s. | UI/Rider/Ride.lua:388 | format | s s |  |  |
| The summon may take you somewhere else. Read where the game's summon window says before you accept. | UI/Rider/Ride.lua:389 | sentence |  |  | glossary: summon |
| Accepting is still up to you. | UI/Rider/Ride.lua:397 | sentence |  |  |  |
| to pay now | UI/Rider/Ride.lua:464 | label |  |  |  |
| %s tip | UI/Rider/Ride.lua:468 (+1) | format | s |  | glossary: tip |
| %s fare | UI/Rider/Ride.lua:470 | format | s |  | glossary: fare |
| %s left of %s | UI/Rider/Ride.lua:470 | format | s s |  |  |
| %d%% tip | UI/Rider/Ride.lua:487 | format | d |  | glossary: tip |
| No tip | UI/Rider/Ride.lua:487 (+1) | label |  |  | glossary: tip |
| Pay the fare only. You can always tip next time. | UI/Rider/Ride.lua:488 | sentence |  |  | glossary: fare, tip |
| Add %d%% for your Warlock, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:489 | format | d |  | glossary: warlock |
| None | UI/Rider/Ride.lua:492 (+1) | label |  |  |  |
| Custom tip | UI/Rider/Ride.lua:495 | label |  |  | glossary: tip |
| Pick any tip from 0 to 100%, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:495 | sentence |  |  | glossary: tip |
| Tip %s on top? | UI/Rider/Ride.lua:503 | format | s |  | glossary: tip |
| WUBER HOUR half-price BALLER MODE: add a flat +2g 50s tip to your trade and earn the Silver Badge, Gold Aviator Shades, and 3 GLOW UP bars. Press again to undo before trading. | UI/Rider/Ride.lua:507 | sentence |  |  | glossary: tip |
| Add a flat +5g tip to your trade and earn the Silver Badge and Gold Aviator Shades. Press again to undo before trading. | UI/Rider/Ride.lua:508 | sentence |  |  | glossary: tip |
| Wuber follows each step for you. | UI/Rider/Ride.lua:518 | sentence |  |  |  |
| Leave your group so the driver can invite you. | UI/Rider/Ride.lua:520 | sentence |  |  | glossary: driver, group |
| Accept summon | UI/Rider/Ride.lua:525 | label |  |  | glossary: summon |
| Accepts the summon: you're on your way. | UI/Rider/Ride.lua:525 | sentence |  |  | glossary: summon |
| Accept invite | UI/Rider/Ride.lua:528 | label |  |  |  |
| Joins the driver's group so they can summon you. | UI/Rider/Ride.lua:528 | sentence |  |  | glossary: driver, group, summon |
| Type %s, click Trade | UI/Rider/Ride.lua:531 | format | s |  |  |
| The game only lets you put gold in a trade. | UI/Rider/Ride.lua:532 (+1) | sentence |  |  |  |
| When the trade opens, type this much in the trade window's money box yourself and click Trade.  | UI/Rider/Ride.lua:532 (+1) | sentence |  |  |  |
| Pay %s %s | UI/Rider/Ride.lua:536 | format | s s |  |  |
| Opens a trade with %s. You type %s there yourself, then click Trade. | UI/Rider/Ride.lua:537 | format | s s |  |  |
| Go to %s to pay | UI/Rider/Ride.lua:539 | format | s |  |  |
| Too far away for a trade. Walk up to %s. | UI/Rider/Ride.lua:539 | format | s |  |  |
| Waiting for %s to trade | UI/Rider/Ride.lua:542 | format | s |  |  |
| Joining %s's group... | UI/Rider/Ride.lua:543 | format | s |  | glossary: group |
| Waiting for the invite | UI/Rider/Ride.lua:544 | label |  |  |  |
| Waiting for the portal | UI/Rider/Ride.lua:545 | label |  |  | glossary: portal |
| Summon on its way | UI/Rider/Ride.lua:548 | label |  |  | glossary: summon |
| Take back your request. Nothing to pay. | UI/Rider/Ride.lua:562 | sentence |  |  |  |
| Cancel ride | UI/Rider/Ride.lua:566 (+1) | label |  |  | glossary: ride |
| Stop this ride before the summon. You have already paid some or all of the fare. | UI/Rider/Ride.lua:566 | sentence |  |  | glossary: fare, ride, summon |
| Stop this ride before the summon. Nothing to pay. | UI/Rider/Ride.lua:567 | sentence |  |  | glossary: ride, summon |
| End without paying %s? | UI/Rider/Ride.lua:576 | format | s |  |  |
| %s has not had the fare. Click again only if you paid another way or the driver waived it. | UI/Rider/Ride.lua:577 | format | s |  | glossary: driver, fare |
| End ride | UI/Rider/Ride.lua:580 (+1) | label |  |  | glossary: ride |
| Finish this ride without paying through Wuber, e.g. if you already paid or the driver waived it. | UI/Rider/Ride.lua:581 | sentence |  |  | glossary: driver, ride |
| Passphrase: %s | UI/Rider/Ride.lua:620 | format | s |  |  |
| Your driver sees the same words. | UI/Rider/Ride.lua:620 | sentence |  |  | glossary: driver |
| Click Accept on the summon window | UI/Rider/Ride.lua:690 (+1) | sentence |  |  | glossary: summon |
| Click Accept on the invite window | UI/Rider/Ride.lua:711 (+1) | sentence |  |  |  |
| Put the fare in the trade window and click Trade | UI/Rider/Ride.lua:798 | sentence |  |  | glossary: fare |
| %s of %s | UI/Rider/Ride.lua:1051 (+4) | format | s s |  |  |
| How the summon is going: first the Warlock, then each clicker's click. | UI/Rider/Ride.lua:1081 | sentence |  |  | glossary: summon, warlock |
| The summon, live | UI/Rider/Ride.lua:1081 | label |  |  | glossary: summon |
| Riders ahead of you are summoned first. The time counts down as the driver works through the line. | UI/Rider/Ride.lua:1257 | sentence |  |  | glossary: driver, rider |
| Your place in line | UI/Rider/Ride.lua:1257 | label |  |  |  |
| What to type | UI/Rider/Ride.lua:1263 | label |  |  |  |
| Share | UI/Rider/Ride.lua:1285 (+12) | label |  |  |  |
| Join a group to share | UI/Rider/Ride.lua:1292 (+2) | label |  |  | glossary: group |
| Posts one line to your party. | UI/Rider/Ride.lua:1294 (+2) | sentence |  |  | glossary: party |
| Posts to your group: "%s" | UI/Rider/Ride.lua:1294 (+2) | format | s |  | glossary: group |
| Play | UI/Rider/Ride.lua:1217 (+3) | pending, label |  |  |  |
|  all tips | UI/Rider/Ride.lua:1388 | pending, label |  |  | glossary: tip |
| They're busy with another ride. | UI/Rider/Done.lua:45 | sentence |  |  | glossary: ride |
| Their group is full right now. | UI/Rider/Done.lua:46 | sentence |  |  | glossary: group |
| They've just closed for now. | UI/Rider/Done.lua:47 | sentence |  |  |  |
| They can't be reached from here right now. | UI/Rider/Done.lua:48 | sentence |  |  |  |
| They can't take your request. | UI/Rider/Done.lua:49 | sentence |  |  |  |
| You're on their crew, so they can't take you as a rider. | UI/Rider/Done.lua:52 | sentence |  |  | glossary: crew, rider |
| Their group invite wasn't accepted. Ask again, then accept the invite. | UI/Rider/Done.lua:54 | sentence |  |  | glossary: group |
| Another addon turned the invite down. Switch off its invite blocking, then ask again. | UI/Rider/Done.lua:55 | sentence |  |  |  |
| Removed from the group | UI/Rider/Done.lua:90 (+1) | label |  |  | glossary: group |
| Not paid, so no level progress. | UI/Rider/Done.lua:93 | sentence |  |  | glossary: level |
| Drivers can block riders who don't pay. | UI/Rider/Done.lua:94 | sentence |  |  | glossary: driver, rider |
| You saved %s | UI/Rider/Done.lua:113 (+1) | format | s |  |  |
| %s gave you this ride | UI/Rider/Done.lua:114 (+1) | format | s |  | glossary: ride |
| Thank you for\nriding with %s | UI/Rider/Done.lua:123 | format | s |  |  |
| You saved %s of flying · saved to your trips | UI/Rider/Done.lua:131 | format | s |  |  |
| You saved about %s of flying · saved to your trips | UI/Rider/Done.lua:132 | format | s |  |  |
| Saved to your trips | UI/Rider/Done.lua:134 (+1) | label |  |  |  |
| Ride ended | UI/Rider/Done.lua:152 | label |  |  | glossary: ride |
| Puts %s in your chat box. Nothing is sent until you press Enter. | UI/Rider/Done.lua:160 (+1) | format | s |  |  |
| Tell your guild | UI/Rider/Done.lua:161 (+1) | label |  |  |  |
| Leaves the driver's group for you. | UI/Rider/Done.lua:162 | sentence |  |  | glossary: driver, group |
| Back to the drivers. This trip is saved in Trips. | UI/Rider/Done.lua:167 | sentence |  |  | glossary: driver |
| Back to the drivers. An unpaid ride isn't saved in Trips. | UI/Rider/Done.lua:169 | sentence |  |  | glossary: driver, ride |
| Done | UI/Rider/Done.lua:170 (+14) | label |  |  |  |
| Nobody could take it right now | UI/Rider/Done.lua:204 | sentence |  |  |  |
| You left the group | UI/Rider/Done.lua:226 | label |  |  | glossary: group |
| The group broke up | UI/Rider/Done.lua:228 | label |  |  | glossary: group |
| The driver | UI/Rider/Done.lua:231 | label |  |  | glossary: driver |
| Drivers sometimes step away. Try another one. | UI/Rider/Done.lua:234 | sentence |  |  | glossary: driver |
| No answer from %s | UI/Rider/Done.lua:234 (+1) | format | s |  |  |
| You said no to the summon | UI/Rider/Done.lua:236 | sentence |  |  | glossary: summon |
| Pick another driver when you're ready. | UI/Rider/Done.lua:239 (+1) | sentence |  |  | glossary: driver |
| Nothing to pay. Pick another driver when you're ready. | UI/Rider/Done.lua:240 | sentence |  |  | glossary: driver |
| Something went wrong along the way. Try another driver. | UI/Rider/Done.lua:246 | sentence |  |  | glossary: driver |
| This ride didn't work out | UI/Rider/Done.lua:246 | sentence |  |  | glossary: ride |
| %s can't take this one | UI/Rider/Done.lua:251 (+1) | format | s |  |  |
| They can't take your ride right now. | UI/Rider/Done.lua:257 | sentence |  |  | glossary: ride |
| Ask again | UI/Rider/Done.lua:272 (+7) | label |  |  |  |
| Try another driver | UI/Rider/Done.lua:281 (+1) | label |  |  | glossary: driver |
| Next best to the same place | UI/Rider/Done.lua:296 | sentence |  |  |  |
| Another driver going to the same place. Click to book them. | UI/Rider/Done.lua:297 | sentence |  |  | glossary: driver |
| Next best driver | UI/Rider/Done.lua:301 | label |  |  | glossary: driver |
| You're here | UI/Rider/Done.lua:314 | label |  |  |  |
| Good summon from %s? | UI/Rider/Done.lua:315 | format | s |  | glossary: summon |
| %s sells summons in chat and isn't on Wuber yet. | UI/Rider/Done.lua:316 | format | s |  | glossary: summon |
| Puts a message in your chat box. You press Enter. | UI/Rider/Done.lua:317 | sentence |  |  |  |
| You found %s in "Heard in chat" | UI/Rider/Done.lua:318 | format | s |  |  |
| Say thanks | UI/Rider/Done.lua:320 (+1) | label |  |  |  |
| Back to the drivers. Wuber won't ask about this player again. | UI/Rider/Done.lua:321 | sentence |  |  | glossary: driver |
| Every paid ride goes into Trips: time saved, places, milestones. | UI/Rider/Done.lua:695 | sentence |  |  | glossary: ride |
| Against flying | UI/Rider/Done.lua:698 | label |  |  |  |
| The flight master's price for the same trip (as you, or one of your characters, saw it), against what you paid. | UI/Rider/Done.lua:698 | sentence |  |  | glossary: flight master |
| Just got a free summon! | UI/Rider/Done.lua:108 | pending, sentence |  |  | glossary: summon |
| Just got a free summon, saved %s! | UI/Rider/Done.lua:108 | pending, format | s |  | glossary: summon |
| Accept the summon to %s! | UI/Moments.lua:118 | format | s |  | glossary: summon |
| %s accepted - %s to %s | UI/Moments.lua:119 | format | s s s |  |  |
| Joining %s's group | UI/Moments.lua:123 | format | s |  | glossary: group |
| %s invited you. Accept the invite. | UI/Moments.lua:126 | format | s |  |  |
| You've arrived in %s | UI/Moments.lua:132 | format | s |  |  |
| Trade %s %s | UI/Moments.lua:135 | format | s s |  |  |
| %s can't take this ride | UI/Moments.lua:137 | format | s |  | glossary: ride |
| The ride didn't work out | UI/Moments.lua:139 | label |  |  | glossary: ride |
| %s favourites online · %s %s to %s | UI/Moments.lua:148 | format | s s s s |  |  |
| %s is online · %s to %s | UI/Moments.lua:149 | format | s s s |  |  |
| %s now summons to %s · %s. | UI/Moments.lua:151 | format | s s s |  | glossary: summon |
| %s drivers to %s are online · from %s | UI/Moments.lua:152 | format | s s s |  | glossary: driver |
| A driver to %s is online · %s %s | UI/Moments.lua:153 | format | s s s |  | glossary: driver |
| Drivers now see you as a %s rider. | UI/Moments.lua:224 | format | s |  | glossary: driver, rider |
| You're a %s rider! | UI/Moments.lua:224 | format | s |  | glossary: rider |
| %s unlocked! | UI/Moments.lua:226 | format | s |  |  |
| Plus %d more milestone. | UI/Moments.lua:228 | plural | d |  |  |
| Plus %d more milestones. | UI/Moments.lua:228 | plural | d |  |  |
| Click to see your trips and milestones. | UI/Moments.lua:230 | sentence |  |  |  |
| %s verified summons | UI/Moments.lua:235 | format | s |  | glossary: summon |
| New title | UI/Moments.lua:235 | label |  |  |  |
| Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title. | UI/Moments.lua:238 | sentence |  |  | glossary: party, raid, summon |
| First fare! | UI/Moments.lua:241 | sentence |  |  | glossary: fare |
| %s · %s of %s to %s | UI/Moments.lua:243 | format | s s s s |  |  |
| Posts one line in guild chat, on this click: your first Wuber fare. Party or raid chat when you have no guild. Once per character. | UI/Moments.lua:246 | sentence |  |  | glossary: fare, party, raid |
| You can claim a Pioneer Driver place. | UI/Moments.lua:258 (+2) | sentence |  |  | glossary: driver |
| Click to see more. | UI/Moments.lua:505 | sentence |  |  |  |
| Tell the guild | UI/Moments.lua:553 (+2) | label |  |  |  |
| %s's guild ride: on the house | UI/Moments.lua:596 | format | s |  | glossary: ride |
| %s gifted you this ride! | UI/Moments.lua:598 (+1) | format | s |  | glossary: ride |
| No need to pay: %s gifted this ride | UI/Moments.lua:600 | format | s |  | glossary: ride |
| %s accepts summons for you. To check the fare first, switch that off: %s | UI/Moments.lua:728 | format | s s |  | glossary: fare, summon |
| %s now summons to %s. | UI/Moments.lua:951 | format | s s |  | glossary: summon |
| A driver | UI/Moments.lua:951 | label |  |  | glossary: driver |
| Naowh Forever | UI/Moments.lua:680 | pending, label |  |  |  |
| Leatrix Plus | UI/Moments.lua:691 | pending, label |  |  |  |
| On | UI/Moments.lua:695 | pending, label |  |  |  |
| FREE | UI/Gift.lua:98 | label |  |  |  |
| Type where you want to go. | UI/Coach.lua:34 | sentence |  |  |  |
| Click a driver to see the price. | UI/Coach.lua:36 | sentence |  |  | glossary: driver |
| Pick a driver | UI/Coach.lua:36 | label |  |  | glossary: driver |
| Your driver opens a trade. Put the gold in. Click Trade. | UI/Coach.lua:39 | sentence |  |  | glossary: driver |
| Got a Warlock? Earn gold here. | UI/Coach.lua:41 | sentence |  |  | glossary: warlock |
| Sell summons too | UI/Coach.lua:41 | label |  |  | glossary: summon |
| Everything you can change is here. | UI/Coach.lua:46 | sentence |  |  |  |
| Tip %s of %s | UI/Coach.lua:215 (+1) | format | s s |  | glossary: tip |
| Hide these tips. Settings > Help > Replay shows them again. | UI/Coach.lua:216 (+1) | sentence |  |  | glossary: tip |
| Show the next tip. | UI/Coach.lua:216 | sentence |  |  | glossary: tip |
| Got it | UI/Coach.lua:218 (+2) | label |  |  |  |
| Next | UI/Coach.lua:220 (+3) | label |  |  |  |
| Next tip | UI/Coach.lua:220 (+1) | label |  |  | glossary: tip |
| Skip tips | UI/Coach.lua:221 | label |  |  | glossary: tip |
| Click to preview this look right away. | UI/QuickSetup.lua:72 | sentence |  |  |  |
| Theme | UI/QuickSetup.lua:77 (+2) | label |  |  |  |
| Moving looks | UI/QuickSetup.lua:78 (+1) | label |  |  |  |
| Movement | UI/QuickSetup.lua:79 | label |  |  |  |
| Choose your look | UI/QuickSetup.lua:82 (+1) | label |  |  |  |
| Pick a style and how much motion you like. | UI/QuickSetup.lua:83 | sentence |  |  |  |
| Look saved. Change it anytime in Settings. | UI/QuickSetup.lua:116 | sentence |  |  |  |
| Colourblind colours | UI/QuickSetup.lua:197 (+2) | label |  |  |  |
| Stronger contrast and clear colour pairs. | UI/QuickSetup.lua:200 (+1) | sentence |  |  |  |
| Switches to clearer high-contrast colours. | UI/QuickSetup.lua:203 | sentence |  |  |  |
| Looks good | UI/QuickSetup.lua:281 (+2) | label |  |  |  |
| Close setup and keep your current look. | UI/QuickSetup.lua:327 | sentence |  |  |  |
| Keep the current look. Change it anytime in Settings. | UI/QuickSetup.lua:328 | sentence |  |  |  |
| Skip | UI/QuickSetup.lua:328 (+5) | label |  |  |  |
| Everything moves. | UI/QuickSetup.lua:25 | pending, sentence |  |  |  |
| A little movement. | UI/QuickSetup.lua:26 | pending, sentence |  |  |  |
| Nothing moves. | UI/QuickSetup.lua:27 | pending, sentence |  |  |  |
| Fly or summon? Wuber shows what flying costs and how long, before you book. | UI/TipTexts.lua:19 | sentence |  |  | glossary: summon |
| Click World to see every driver on the whole map, with flight routes and boats. | UI/TipTexts.lua:21 | sentence |  |  | glossary: boat, driver |
| No driver going your way? Ask for a summon. Warlocks see it. | UI/TipTexts.lua:23 | sentence |  |  | glossary: driver, summon, warlock |
| Drivers can show a two-word passphrase, so you know you've got the right Warlock. | UI/TipTexts.lua:25 | sentence |  |  | glossary: driver, warlock |
| At a flight master, look for the card that says "Summon ... Fly ...". | UI/TipTexts.lua:27 | sentence |  |  | glossary: flight master, summon |
| Trips keeps your ride history; Azeroth Wrapped sums up your month. | UI/TipTexts.lua:29 | sentence |  |  | glossary: ride |
| Not sure it's working? Type /wuber test. Found a bug? /wuber bug. | UI/TipTexts.lua:31 | sentence |  |  |  |
| Press Open and riders come to you. The big button always says the next click. | UI/TipTexts.lua:33 | sentence |  |  | glossary: rider |
| Not a Warlock? Pick a Warlock friend or your own alt in Set up driving. | UI/TipTexts.lua:35 | sentence |  |  | glossary: warlock |
| Earnings shows your gold per hour and your best hours to open. | UI/TipTexts.lua:37 | sentence |  |  |  |
| Crews: sell with friends, take turns and split the gold fairly. | UI/TipTexts.lua:39 | sentence |  |  | glossary: crew |
| Customers remembers your regulars; add your own note to each. | UI/TipTexts.lua:41 | sentence |  |  |  |
| Put "Wuber" in your Trade adverts so riders find you faster. | UI/TipTexts.lua:43 | sentence |  |  | glossary: rider |
| Summons, on demand | UI/Phone.lua:75 | label |  |  | glossary: summon |
| Wuber can't send messages yet. It keeps trying by itself. | UI/Phone.lua:228 | sentence |  |  |  |
| On Wuber's network. No drivers heard yet. | UI/Phone.lua:229 | sentence |  |  | glossary: driver |
| On Wuber's network and hearing it. No drivers online right now. | UI/Phone.lua:230 | sentence |  |  | glossary: driver |
| On Wuber's network with drivers online. Full bars. | UI/Phone.lua:231 | sentence |  |  | glossary: driver |
| Wuber Helper is running, but its list is for %s; this character is %s. | UI/Phone.lua:253 | format | s s |  |  |
| Change it in the Helper, then type /reload. | UI/Phone.lua:254 | sentence |  |  |  |
| Wuber Helper is running, but its list is for %s, and Wuber doesn't know this character's server type yet. | UI/Phone.lua:256 | format | s |  |  |
| Pick your server type in Settings, or change it in the Helper. | UI/Phone.lua:257 | sentence |  |  |  |
| Wuber Helper: not installed. | UI/Phone.lua:264 | sentence |  |  |  |
| It finds open drivers on every layer in seconds. Free for Windows. | UI/Phone.lua:265 | sentence |  |  | glossary: driver |
| Get it at wuber.io/helper | UI/Phone.lua:266 | sentence |  |  |  |
| Wuber Helper is installed, but no character is ticked in it. | UI/Phone.lua:273 | sentence |  |  |  |
| Open the Helper from its icon by your clock, tick this character, then type /reload. | UI/Phone.lua:274 | sentence |  |  |  |
| Wuber Helper: installed, but not updating. | UI/Phone.lua:277 | sentence |  |  |  |
| Make sure it is running (look for its icon by your clock), then type /reload. | UI/Phone.lua:278 | sentence |  |  |  |
| Wuber Helper: working. Drivers on every layer are found in seconds. | UI/Phone.lua:281 | sentence |  |  | glossary: driver |
| Few drivers? Click to see how Wuber finds them | UI/Phone.lua:282 (+1) | sentence |  |  | glossary: driver |
| Drag here to move the app. | UI/Phone.lua:299 | sentence |  |  |  |
| Not enough room to unfold. Make the game window wider or Wuber smaller (Settings > Look and size). | UI/Phone.lua:326 | sentence |  |  |  |
| After combat | UI/Phone.lua:327 (+4) | label |  |  |  |
| Kept narrow so it doesn't cover your chat box. | UI/Phone.lua:329 | sentence |  |  |  |
| Fold | UI/Phone.lua:379 | label |  |  |  |
| Unfold | UI/Phone.lua:379 | label |  |  |  |
| Back to the phone size: one page, 360 wide. | UI/Phone.lua:381 | sentence |  |  |  |
| Show this page wide, with the map or details beside it. | UI/Phone.lua:381 | sentence |  |  |  |
| Click to open your ride. | UI/Phone.lua:1370 | sentence |  |  | glossary: ride |
| Network | UI/Phone.lua:1401 | label |  |  |  |
| Close Wuber | UI/Phone.lua:1464 | label |  |  |  |
| Swipe home: hides the app. Your ride carries on; the minimap button or /wuber opens it again. | UI/Phone.lua:1464 | sentence |  |  | glossary: minimap, ride |
| Invited | UI/Phone.lua:1517 (+1) | label |  |  |  |
| Summoning | UI/Phone.lua:1517 (+3) | label |  |  |  |
| Alliance | UI/Phone.lua:241 (+1) | pending, label |  |  |  |
| Horde | UI/Phone.lua:241 (+1) | pending, label |  |  |  |
| Narrow | UI/Fold.lua:288 | label |  |  |  |
| Wide | UI/Fold.lua:288 | label |  |  |  |
| Shared with your guild | UI/Share.lua:201 | label |  |  |  |
| Shared with your party | UI/Share.lua:201 | label |  |  | glossary: party |
| Shared with your raid | UI/Share.lua:201 | label |  |  | glossary: raid |
| %d+ riders asked for a summon in the last 10 minutes | UI/Minimap.lua:101 (+3) | plural | d |  | glossary: rider, summon |
| %d rider asked for a summon in the last 10 minutes | UI/Minimap.lua:102 (+1) | plural | d |  | glossary: rider, summon |
| %d riders asked for a summon in the last 10 minutes | UI/Minimap.lua:102 (+1) | plural | d |  | glossary: rider, summon |
| %d+ Wuber players checked for drivers | UI/Minimap.lua:105 (+5) | plural | d |  | glossary: driver |
| %d Wuber player checked for drivers | UI/Minimap.lua:106 (+2) | plural | d |  | glossary: driver |
| %d Wuber players checked for drivers | UI/Minimap.lua:106 (+2) | plural | d |  | glossary: driver |
| No driver open. Seen earlier: %s. | UI/Minimap.lua:155 | format | s |  | glossary: driver |
| %d driver open now | UI/Minimap.lua:161 | plural | d |  | glossary: driver |
| %d drivers open now | UI/Minimap.lua:161 | plural | d |  | glossary: driver |
| Your ride: %s to %s | UI/Minimap.lua:166 | format | s s |  | glossary: ride |
| Left-click: open or close. Drag: move. | UI/Minimap.lua:174 | sentence |  |  |  |
| Right-click: sell summons with Wuber | UI/Minimap.lua:176 | sentence |  |  | glossary: summon |
| Left-click: open or close. Right-click: your driver console. Shift-right-click: pause or resume driving. Drag: move. | UI/Minimap.lua:181 | sentence |  |  | glossary: driver |
| Left-click: open or close. Right-click: your driver console. Drag: move. | UI/Minimap.lua:183 | sentence |  |  | glossary: driver |
| Paused: no new invites | UI/Minimap.lua:201 | label |  |  |  |
| Resumed: inviting riders again | UI/Minimap.lua:201 | sentence |  |  | glossary: rider |
| Driving isn't available here | UI/Minimap.lua:202 (+1) | sentence |  |  |  |
| Time saved | UI/Rider/Trips.lua:106 (+4) | label |  |  |  |
| %s across %s | UI/Rider/Trips.lua:107 | format | s s |  |  |
| %s place | UI/Rider/Trips.lua:107 (+1) | plural | s |  |  |
| %s places | UI/Rider/Trips.lua:107 (+1) | plural | s |  |  |
| Your first ride starts the count | UI/Rider/Trips.lua:108 | sentence |  |  | glossary: ride |
| %s saved vs flying · %s | UI/Rider/Trips.lua:111 | format | s s |  |  |
| Flying you didn't have to do, added up over every ride (%s min to %sh). | UI/Rider/Trips.lua:114 | format | s s |  | glossary: ride |
| What the flight masters would have charged for the same trips: %s. | UI/Rider/Trips.lua:115 | format | s |  | glossary: flight master |
| Earned by going BALLER MODE on a ride. | UI/Rider/Trips.lua:121 | sentence |  |  | glossary: ride |
| %s Rider | UI/Rider/Trips.lua:139 | format | s |  | glossary: rider |
| %s more to %s | UI/Rider/Trips.lua:141 | format | s s |  |  |
| The top level. Legend. | UI/Rider/Trips.lua:144 | sentence |  |  | glossary: level |
| Rider levels | UI/Rider/Trips.lua:146 (+1) | label |  |  | glossary: level, rider |
| Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level when you request. | UI/Rider/Trips.lua:147 | sentence |  |  | glossary: driver, level, ride |
| Silver Badge | UI/Rider/Trips.lua:154 | label |  |  |  |
| Your go-to driver: %s · %s rides | UI/Rider/Trips.lua:163 | format | s s |  | glossary: driver, ride |
| %s-day ride streak · ride tomorrow to keep it | UI/Rider/Trips.lua:165 | format | s |  | glossary: ride |
| Spent %s on summons in all | UI/Rider/Trips.lua:167 | format | s |  | glossary: summon |
| Go-to: %s (%s) | UI/Rider/Trips.lua:177 | format | s s |  |  |
| %s-day streak | UI/Rider/Trips.lua:179 | format | s |  |  |
| Spent %s | UI/Rider/Trips.lua:181 | format | s |  |  |
| Your go-to driver | UI/Rider/Trips.lua:187 | label |  |  | glossary: driver |
| Ride streak | UI/Rider/Trips.lua:188 | label |  |  | glossary: ride |
| Spent on summons | UI/Rider/Trips.lua:189 | label |  |  | glossary: summon |
| How to earn: %s | UI/Rider/Trips.lua:203 (+1) | format | s |  |  |
| Earned on %s.  | UI/Rider/Trips.lua:205 | format | s |  |  |
| Earned.  | UI/Rider/Trips.lua:205 (+1) | label |  |  |  |
| Milestones | UI/Rider/Trips.lua:234 | label |  |  |  |
| Trophy shelf | UI/Rider/Trips.lua:237 (+2) | label |  |  |  |
| Every medal, title and level in one place, and how to earn the ones you don't have yet. | UI/Rider/Trips.lua:238 | sentence |  |  | glossary: level |
| a driver | UI/Rider/Trips.lua:243 (+1) | label |  |  | glossary: driver |
| With %s on %s. | UI/Rider/Trips.lua:244 | format | s s |  |  |
| With %s. | UI/Rider/Trips.lua:244 | format | s |  |  |
| Saved about %s of flying. | UI/Rider/Trips.lua:245 | format | s |  |  |
| You gave %s star. | UI/Rider/Trips.lua:246 | plural | s |  |  |
| You gave %s stars. | UI/Rider/Trips.lua:246 | plural | s |  |  |
| Somewhere | UI/Rider/Trips.lua:288 | label |  |  |  |
| Your trips | UI/Rider/Trips.lua:300 | label |  |  |  |
| Your last 100 trips | UI/Rider/Trips.lua:302 (+1) | label |  |  |  |
| %d trip | UI/Rider/Trips.lua:303 | plural | d |  |  |
| %d trips | UI/Rider/Trips.lua:303 | plural | d |  |  |
| No trips yet. Your first ride shows up here. | UI/Rider/Trips.lua:304 | sentence |  |  | glossary: ride |
| Scroll for your trips | UI/Rider/Trips.lua:312 | label |  |  |  |
| %s summon | UI/Rider/Wrapped.lua:70 | plural | s |  | glossary: summon |
| %s summons | UI/Rider/Wrapped.lua:70 | plural | s |  | glossary: summon |
|  ride given | UI/Rider/Wrapped.lua:72 | label |  |  | glossary: ride |
|  rides given | UI/Rider/Wrapped.lua:72 | label |  |  | glossary: ride |
| %s saved | UI/Rider/Wrapped.lua:79 (+1) | format | s |  |  |
| favourite driver %s | UI/Rider/Wrapped.lua:80 | format | s |  | glossary: driver |
| My %s on Wuber: %s. | UI/Rider/Wrapped.lua:82 | format | s s |  |  |
| My month on Wuber: %s. | UI/Rider/Wrapped.lua:82 | format | s |  |  |
| Your %s in Azeroth | UI/Rider/Wrapped.lua:99 | format | s |  |  |
| Your month in Azeroth | UI/Rider/Wrapped.lua:99 | label |  |  |  |
| Riders served: %s | UI/Rider/Wrapped.lua:107 (+2) | format | s |  | glossary: rider |
| most of all %s | UI/Rider/Wrapped.lua:110 | format | s |  |  |
| A few minutes | UI/Rider/Wrapped.lua:113 | label |  |  |  |
| %s of flights skipped | UI/Rider/Wrapped.lua:114 | format | s |  |  |
| Flying you didn't have to do. | UI/Rider/Wrapped.lua:115 | sentence |  |  |  |
| Favourite driver | UI/Rider/Wrapped.lua:117 (+1) | label |  |  | glossary: driver |
| Lots of drivers | UI/Rider/Wrapped.lua:117 | label |  |  | glossary: driver |
| %s rides together | UI/Rider/Wrapped.lua:118 | format | s |  | glossary: ride |
| Longest hop: %s to %s | UI/Rider/Wrapped.lua:120 | format | s s |  |  |
| %s new place | UI/Rider/Wrapped.lua:123 | plural | s |  |  |
| %s new places | UI/Rider/Wrapped.lua:123 | plural | s |  |  |
| New this month | UI/Rider/Wrapped.lua:123 | label |  |  |  |
|  and more | UI/Rider/Wrapped.lua:124 | label |  |  |  |
| %s days in a row | UI/Rider/Wrapped.lua:125 | format | s |  |  |
| gold the driver took: %s taken | UI/Rider/Wrapped.lua:130 | context | s |  | glossary: driver |
| Behind the portal | UI/Rider/Wrapped.lua:132 | label |  |  | glossary: portal |
| Best hour: %02d:00 | UI/Rider/Wrapped.lua:137 | format | d |  |  |
|  clicker thanked | UI/Rider/Wrapped.lua:138 | label |  |  |  |
|  clickers thanked | UI/Rider/Wrapped.lua:138 | label |  |  |  |
| %s in short | UI/Rider/Wrapped.lua:142 | format | s |  |  |
| Month in short | UI/Rider/Wrapped.lua:142 | label |  |  |  |
| That's a wrap | UI/Rider/Wrapped.lua:142 | label |  |  |  |
| Gold earned: %s | UI/Rider/Wrapped.lua:149 (+2) | format | s |  |  |
| About %s saved | UI/Rider/Wrapped.lua:159 | format | s |  |  |
| Favourite driver: %s | UI/Rider/Wrapped.lua:163 | format | s |  | glossary: driver |
| Your %s in short | UI/Rider/Wrapped.lua:195 | format | s |  |  |
| Your month in short | UI/Rider/Wrapped.lua:195 | label |  |  |  |
| Back to your trips. | UI/Rider/Wrapped.lua:422 | sentence |  |  |  |
| Click the left or right half to move through your month. Hover to pause. | UI/Rider/Wrapped.lua:539 | sentence |  |  |  |
| Shows this part of your month on the left. | UI/Rider/Wrapped.lua:662 | sentence |  |  |  |
| Your month | UI/Rider/Wrapped.lua:662 | label |  |  |  |
| Azeroth Wrapped | UI/Rider/Wrapped.lua:751 (+1) | label |  |  |  |
| Your month in summons: places, time saved, your favourite driver. Click to play it. | UI/Rider/Wrapped.lua:751 | sentence |  |  | glossary: driver, summon |
| Click to see your month | UI/Rider/Wrapped.lua:772 | label |  |  |  |
| Your %s in Azeroth is ready | UI/Rider/Wrapped.lua:772 | format | s |  |  |
| Wrapped | UI/Rider/Wrapped.lua:780 | label |  |  |  |
| Your months in summons. Click: the last month. Right-click: the months before (up to 6). | UI/Rider/Wrapped.lua:791 | sentence |  |  | glossary: summon |
| Rides | UI/Rider/Shelf.lua:31 (+1) | label |  |  | glossary: ride |
| Places | UI/Rider/Shelf.lua:32 (+2) | label |  |  |  |
| Extras | UI/Rider/Shelf.lua:34 (+1) | label |  |  |  |
| Driving | UI/Rider/Shelf.lua:35 (+2) | label |  |  |  |
| Driver titles | UI/Rider/Shelf.lua:36 | label |  |  | glossary: driver |
| Get your first verified summon as a driver. | UI/Rider/Shelf.lua:49 | sentence |  |  | glossary: driver, summon |
| Reach %s verified summons as a driver. | UI/Rider/Shelf.lua:49 | format | s |  | glossary: driver, summon |
| %s of %s earned | UI/Rider/Shelf.lua:88 | format | s s |  |  |
| Wuber won't invite on an unclear whisper or for a place you don't summon to: those wait in your list. It never invites a blocked player. | UI/Settings/Rows.lua:74 | sentence |  |  | glossary: summon, whisper |
| Wuber won't whisper the same person twice in an hour, and never in combat, in an instance or during a ride. | UI/Settings/Rows.lua:75 | sentence |  |  | glossary: ride, whisper |
| Auto-accept my driver's invite | UI/Settings/Rows.lua:82 (+1) | sentence |  |  | glossary: driver |
| invite group party join accept | UI/Settings/Rows.lua:82 | sentence |  |  | glossary: group, party |
| Leave the driver's group after I pay | UI/Settings/Rows.lua:83 (+2) | sentence |  |  | glossary: driver, group |
| group party leave quit | UI/Settings/Rows.lua:83 | label |  |  | glossary: group, party |
| Show sellers heard in chat | UI/Settings/Rows.lua:84 (+1) | sentence |  |  |  |
| heard chat sellers selling summon trade public warlock list whisper | UI/Settings/Rows.lua:84 | sentence |  |  | glossary: summon, warlock, whisper |
| Share drivers with my guild and group | UI/Settings/Rows.lua:85 (+1) | sentence |  |  | glossary: driver, group |
| share guild group party raid drivers hidden messages ask friends | UI/Settings/Rows.lua:85 | sentence |  |  | glossary: driver, group, party, raid |
| Flight offers | UI/Settings/Rows.lua:86 (+1) | label |  |  |  |
| flight master tip flying flight path bird skip gryphon wyvern taxi | UI/Settings/Rows.lua:86 | sentence |  |  | glossary: flight master, flight path, tip |
| Suggestions | UI/Settings/Rows.lua:87 (+1) | label |  |  |  |
| next stop quest guide arrow waypoint map pin card offer | UI/Settings/Rows.lua:87 | sentence |  |  |  |
| suggestions for you hearthstone quests next stop home | UI/Settings/Rows.lua:87 | sentence |  |  | glossary: hearthstone |
| No pop-ups | UI/Settings/Rows.lua:88 (+1) | label |  |  |  |
| notification notifications | UI/Settings/Rows.lua:88 (+1) | sentence |  |  |  |
| quiet silent popups pop-ups spam ads nagging annoying mute turn off | UI/Settings/Rows.lua:88 | sentence |  |  |  |
| Favourite drivers online | UI/Settings/Rows.lua:89 (+1) | label |  |  | glossary: driver |
| favourite favorite favourites heart online driving starts note toast alert notify ride | UI/Settings/Rows.lua:89 | sentence |  |  | glossary: ride |
| Blocked drivers | UI/Settings/Rows.lua:90 (+1) | label |  |  | glossary: driver |
| hide hidden block blocked ignore unhide unblock show | UI/Settings/Rows.lua:90 | sentence |  |  |  |
| Your badge | UI/Settings/Rows.lua:91 (+1) | label |  |  |  |
| icon crown emblem badge look | UI/Settings/Rows.lua:91 | sentence |  |  |  |
| Post an advert when I go online | UI/Settings/Rows.lua:92 (+1) | sentence |  |  |  |
| advert advertise chat trade services online | UI/Settings/Rows.lua:92 | sentence |  |  |  |
| List me in Wuber's starter list | UI/Settings/Rows.lua:93 (+1) | sentence |  |  |  |
| new riders starter list find | UI/Settings/Rows.lua:93 | sentence |  |  | glossary: rider |
| Note for riders | UI/Settings/Rows.lua:94 (+1) | label |  |  | glossary: rider |
| note message line text say public riders list row | UI/Settings/Rows.lua:94 | sentence |  |  | glossary: rider |
| What riders see about you | UI/Settings/Rows.lua:95 (+1) | sentence |  |  | glossary: rider |
| privacy private public see visible shown reveals who sees data information | UI/Settings/Rows.lua:95 | sentence |  |  |  |
| Show drivers' notes | UI/Settings/Rows.lua:96 (+1) | label |  |  | glossary: driver |
| note notes privacy hide drivers list rider | UI/Settings/Rows.lua:96 | sentence |  |  | glossary: driver, rider |
| wuber hour 4:20 16:20 happy hour 67s baller discount | UI/Settings/Rows.lua:97 | sentence |  |  |  |
| Invite riders who whisper me | UI/Settings/Rows.lua:98 (+1) | sentence |  |  | glossary: rider, whisper |
| auto invite group party whisper app requests | UI/Settings/Rows.lua:98 | sentence |  |  | glossary: group, party, whisper |
| Invite public chat riders | UI/Settings/Rows.lua:99 (+1) | sentence |  |  | glossary: rider |
| auto invite trade lfg lookingforgroup public chat riders buyers | UI/Settings/Rows.lua:99 | sentence |  |  | glossary: rider |
| Also answer portal requests | UI/Settings/Rows.lua:100 (+1) | sentence |  |  | glossary: portal |
| portal port teleport mage whisper public | UI/Settings/Rows.lua:100 | sentence |  |  | glossary: mage, portal, whisper |
| Group size | UI/Settings/Rows.lua:101 (+1) | label |  |  | glossary: group |
| largest group raid group size party | UI/Settings/Rows.lua:101 | sentence |  |  | glossary: group, party, raid |
| Chat channels | UI/Settings/Rows.lua:102 (+1) | label |  |  |  |
| channels to watch advert channels advertise chat channels trade lfg lookingforgroup services general | UI/Settings/Rows.lua:102 | sentence |  |  |  |
| Request words | UI/Settings/Rows.lua:103 (+1) | label |  |  |  |
| keywords whisper words | UI/Settings/Rows.lua:103 | label |  |  | glossary: whisper |
| How whispers leave | UI/Settings/Rows.lua:104 (+1) | label |  |  | glossary: whisper |
| whisper send button chat | UI/Settings/Rows.lua:104 | label |  |  | glossary: whisper |
| Riders who leave without paying | UI/Settings/Rows.lua:105 (+1) | sentence |  |  | glossary: rider |
| block blocked tell why unpaid leavers leave paying | UI/Settings/Rows.lua:105 | sentence |  |  |  |
| Whisper to riders already in a group | UI/Settings/Rows.lua:106 (+2) | sentence |  |  | glossary: group, rider, whisper |
| busy group leave whisper again wuber users only nobody everyone | UI/Settings/Rows.lua:106 | sentence |  |  | glossary: group, whisper |
| Whisper about paying by mail | UI/Settings/Rows.lua:107 (+2) | sentence |  |  | glossary: whisper |
| mail pay owe whisper wuber users only nobody everyone | UI/Settings/Rows.lua:107 | sentence |  |  | glossary: whisper |
| Key for the big button | UI/Settings/Rows.lua:108 (+2) | label |  |  |  |
| keybind hotkey binding key | UI/Settings/Rows.lua:108 | sentence |  |  |  |
| Big button size | UI/Settings/Rows.lua:109 (+1) | label |  |  |  |
| scale size bigger smaller fit window | UI/Settings/Rows.lua:109 | sentence |  |  |  |
| Lock the big button | UI/Settings/Rows.lua:110 (+1) | label |  |  |  |
| lock big button position move reset middle centre center place | UI/Settings/Rows.lua:110 | sentence |  |  |  |
| Big button on screen | UI/Settings/Rows.lua:111 (+1) | label |  |  |  |
| show big button keep closed always waiting only in wuber | UI/Settings/Rows.lua:111 | sentence |  |  |  |
| Alerts in battlegrounds | UI/Settings/Rows.lua:112 (+2) | label |  |  |  |
| battleground bg pvp warsong arathi alterac alerts sounds pop-ups news instance | UI/Settings/Rows.lua:112 | sentence |  |  |  |
| Alert character | UI/Settings/Rows.lua:113 (+3) | label |  |  |  |
| bell alert alt multibox account test forget crew | UI/Settings/Rows.lua:113 (+1) | sentence |  |  | glossary: crew |
| This is my alert window | UI/Settings/Rows.lua:114 (+2) | label |  |  |  |
| bell alert alt multibox account window crew own driver | UI/Settings/Rows.lua:114 | sentence |  |  | glossary: crew, driver |
| Take turns | UI/Settings/Rows.lua:115 (+1) | label |  |  |  |
| take turns soul shards summoner crew rotate most | UI/Settings/Rows.lua:115 | sentence |  |  | glossary: crew, soul shard |
| Call out summons in group chat | UI/Settings/Rows.lua:116 (+1) | sentence |  |  | glossary: group, summon |
| callout call out announce summon portal party raid group chat click | UI/Settings/Rows.lua:116 | sentence |  |  | glossary: group, party, portal, raid, summon |
| Show ride passphrase | UI/Settings/Rows.lua:117 (+1) | label |  |  | glossary: ride |
| password code word secret phrase | UI/Settings/Rows.lua:117 | sentence |  |  |  |
| Drivers on the world map | UI/Settings/Rows.lua:118 (+2) | label |  |  | glossary: driver, world map |
| pins map world openmap addon | UI/Settings/Rows.lua:118 | sentence |  |  |  |
| Badges over heads | UI/Settings/Rows.lua:119 (+1) | label |  |  |  |
| crowns badges pioneer emblems nameplates plates crown badge heads names | UI/Settings/Rows.lua:119 | sentence |  |  |  |
| Show my BALLER shades | UI/Settings/Rows.lua:120 (+1) | label |  |  |  |
| baller mode shades sunglasses aviator gold head overhead plates | UI/Settings/Rows.lua:120 (+1) | sentence |  |  |  |
| Show shades on other players | UI/Settings/Rows.lua:121 (+1) | sentence |  |  |  |
| Show my GLOW UP | UI/Settings/Rows.lua:122 (+1) | label |  |  |  |
| glow up tip light stars beam aura supernova head overhead plates | UI/Settings/Rows.lua:122 (+1) | sentence |  |  | glossary: tip |
| Show GLOW UP on other players | UI/Settings/Rows.lua:123 (+1) | sentence |  |  |  |
| Christmas hat | UI/Settings/Rows.lua:124 (+1) | label |  |  |  |
| christmas xmas santa hat holiday festive head overhead plates | UI/Settings/Rows.lua:124 | sentence |  |  |  |
| Turn on friendly nameplates | UI/Settings/Rows.lua:125 (+1) | sentence |  |  |  |
| nameplates plates names | UI/Settings/Rows.lua:125 | label |  |  |  |
| Minimap button | UI/Settings/Rows.lua:126 (+2) | label |  |  | glossary: minimap |
| minimap icon button | UI/Settings/Rows.lua:126 | label |  |  | glossary: minimap |
| Effects | UI/Settings/Rows.lua:127 (+1) | label |  |  |  |
| animations portals sparkles motion calm graphics fx | UI/Settings/Rows.lua:127 | sentence |  |  | glossary: portal |
| Reduce motion | UI/Settings/Rows.lua:128 (+1) | label |  |  |  |
| animations slide sliding still calm fade accessibility | UI/Settings/Rows.lua:128 | sentence |  |  |  |
| Sounds | UI/Settings/Rows.lua:129 (+2) | label |  |  |  |
| sound volume audio noise chime ping alert mute quiet | UI/Settings/Rows.lua:129 | sentence |  |  |  |
| Advanced mode | UI/Settings/Rows.lua:130 (+1) | label |  |  |  |
| simple advanced extra tools all settings | UI/Settings/Rows.lua:130 | sentence |  |  |  |
| Server type | UI/Settings/Rows.lua:131 (+2) | label |  |  |  |
| realm server region eu us pve pvp rp rppvp hardcore | UI/Settings/Rows.lua:131 | sentence |  |  |  |
| theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin | UI/Settings/Rows.lua:132 (+1) | sentence |  |  |  |
| Size | UI/Settings/Rows.lua:133 (+1) | label |  |  |  |
| scale size bigger smaller zoom position move reset middle centre center | UI/Settings/Rows.lua:133 | sentence |  |  |  |
| scale size bigger smaller zoom small medium large fit screen ui scale | UI/Settings/Rows.lua:133 | sentence |  |  |  |
| text font letters | UI/Settings/Rows.lua:134 | label |  |  |  |
| Driving window size | UI/Settings/Rows.lua:135 (+1) | label |  |  |  |
| driving window console mini size scale bigger smaller small medium large | UI/Settings/Rows.lua:135 | sentence |  |  |  |
| Wide pages | UI/Settings/Rows.lua:136 (+1) | label |  |  |  |
| fold unfold wide narrow two pane reset per page | UI/Settings/Rows.lua:136 | sentence |  |  |  |
| What Wuber sends | UI/Settings/Rows.lua:137 (+1) | label |  |  |  |
| privacy limits limit hidden messages message whispers sending sent spam rate how many often chat addon thank thanks | UI/Settings/Rows.lua:137 | sentence |  |  | glossary: whisper |
| Whisper my driver a thank-you after I pay | UI/Settings/Rows.lua:138 (+1) | sentence |  |  | glossary: driver, whisper |
| thank you thanks whisper goodbye driver paid free | UI/Settings/Rows.lua:138 | sentence |  |  | glossary: driver, whisper |
| thank you thanks whisper message text reset goodbye | UI/Settings/Rows.lua:138 | sentence |  |  | glossary: whisper |
| Check my game | UI/Settings/Rows.lua:139 (+1) | label |  |  |  |
| test diagnose problems broken | UI/Settings/Rows.lua:139 | sentence |  |  |  |
| Streaming: hide names | UI/Settings/Rows.lua:140 (+1) | label |  |  |  |
| stream streaming streamer twitch youtube obs broadcast privacy private hide names rider driver anonymous | UI/Settings/Rows.lua:140 | sentence |  |  | glossary: driver, rider |
| Streaming: login cover marker | UI/Settings/Rows.lua:141 (+1) | sentence |  |  |  |
| stream streaming streamer obs login cover marker account name hide privacy kit | UI/Settings/Rows.lua:141 | sentence |  |  |  |
| Show Wuber in English | UI/Settings/Rows.lua:142 (+1) | label |  |  |  |
| language english translation translate locale german french spanish portuguese russian korean chinese | UI/Settings/Rows.lua:142 | sentence |  |  |  |
| pay paying payment price cost fare gold | UI/Settings/Rows.lua:143 | sentence |  |  | glossary: fare |
| Your price | UI/Settings/Rows.lua:144 (+2) | label |  |  |  |
| price fare cheaper dearer lowest lower raise | UI/Settings/Rows.lua:144 | sentence |  |  | glossary: fare |
| Bug report | UI/Settings/Rows.lua:145 (+3) | label |  |  |  |
| bug report problem error broken crash fault | UI/Settings/Rows.lua:145 | sentence |  |  |  |
| Help: how Wuber finds drivers | UI/Settings/Rows.lua:146 (+2) | sentence |  |  | glossary: driver |
| login tips hints help tip advice learn how tutorial coach replay | UI/Settings/Rows.lua:146 | sentence |  |  | glossary: tip |
| update updates version newer download helper | UI/Settings/Rows.lua:146 | sentence |  |  |  |
| Reset my earnings | UI/Settings/Rows.lua:147 (+1) | label |  |  |  |
| reset earnings gold money copper tips zero clear stats log | UI/Settings/Rows.lua:147 | sentence |  |  | glossary: tip |
| Look and size | UI/Settings/Rows.lua:156 (+1) | label |  |  |  |
| Map | UI/Settings/Rows.lua:156 (+1) | label |  |  |  |
| Riding | UI/Settings/Rows.lua:156 (+1) | label |  |  |  |
| Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request (once an hour for each person, never in combat), and one thank-you whisper to your driver after you pay (change or switch off in Settings). Every other line waits for your click, unless you switched it on in Messages. | UI/Settings/Rows.lua:181 | sentence |  |  | glossary: driver, whisper |
| Hidden messages go only to Wuber's own hidden channels, to your group and to your driver, your riders, your crew and your alert character, and to other Wuber players Wuber knows of or who write "wuber" in public chat (a hidden question whether they are driving, from login and before you use any feature, which shows them that you run Wuber and are online), and while you drive other Wuber players see your name, that you are online and driving, your price, place and map position, whether you are open, paused or busy, your faction and your Wuber version: at most 12 at once, then at most 2 a second. The only chat lines Wuber sends by itself are one whisper back to a public request (at most once an hour for each person; never in combat, in an instance or during a ride), one thank-you whisper to your driver after a paid or free ride (which you can change or switch off in Settings; never in combat, in a raid or in an instance), and the lines you switch on in Messages; every other line waits for your own click or key press. | UI/Settings/Rows.lua:182 | sentence |  |  | glossary: crew, driver, group, raid, ride, rider, whisper |
| A short line riders read on your row. Empty: none. | UI/Settings/Rows.lua:187 | sentence |  |  | glossary: rider |
| A short line (32 letters at most) that rides on your regular beacon, so riders read it on your row and on the Confirm card before they ask you. Empty: nothing is added. Letters, digits and simple punctuation only; no links, no gold selling. Changing it sends no extra message: the next regular beacon carries it. | UI/Settings/Rows.lua:188 | sentence |  |  | glossary: ride, rider |
| No note | UI/Settings/Rows.lua:189 | label |  |  |  |
| Every Wuber user on your realm and faction sees this while you are open. | UI/Settings/Rows.lua:190 | sentence |  |  |  |
| Not sent right now: your beacon is full | UI/Settings/Rows.lua:191 | sentence |  |  |  |
| it has a word Wuber doesn't allow (gold selling, links) | UI/Settings/Rows.lua:193 (+2) | sentence |  |  |  |
| it has a long number in it | UI/Settings/Rows.lua:194 (+2) | sentence |  |  |  |
| it has a web address in it | UI/Settings/Rows.lua:195 (+2) | sentence |  |  |  |
| it has a colour code or a picture code in it | UI/Settings/Rows.lua:196 | sentence |  |  |  |
| it has nothing Wuber can send (letters, digits and . , ! ? : ( ) ' - only) | UI/Settings/Rows.lua:197 | sentence |  |  |  |
| the spam filter refused it | UI/Settings/Rows.lua:198 (+3) | sentence |  |  |  |
| While open: your name, place, price and how busy you are. Closed: Wuber sends nothing about you. | UI/Settings/Rows.lua:201 | sentence |  |  |  |
| While you are open as a driver, every Wuber user on your realm and faction can see: your character's name and service name, that you are online, the place you stand in and where on its map, your price, whether you are free, busy or paused, how many are waiting and whether your group is full, who summons for you when that is another character, your PvP danger warning while there is one, your badge, your average summon time and summon count, your note, which Wuber version you use, and, with List me on, your name in the next release's starter list. While you are closed, your Wuber sends nothing about you. Riders who heard you in the last 14 days remember your name and the place you were at, so they can ask you again. Their Wuber also passes your name to other Wuber users so those can ask whether you are open (they see you only if you answer): for 30 minutes after it last heard you and, unless you turn off "List me in Wuber's starter list", for 24 hours (a Wuber founder's for 30 days). That switch also keeps the place (never your name) out of "Seen in the last 48 hours" on their screen. | UI/Settings/Rows.lua:202 | sentence |  |  | glossary: driver, group, rider, summon |
| While you are open with "Guild rides on the house" on, every Wuber user on your realm and faction can also see that guildies who book you with Wuber ride free. | UI/Settings/Rows.lua:204 | sentence |  |  | glossary: ride |
| The short line a driver adds under their place. | UI/Settings/Rows.lua:206 | sentence |  |  | glossary: driver |
| On: a driver's note shows on their row, in its tooltip and on the Confirm card. Off: no notes are shown. Hiding a driver hides their note too. Drivers set their own notes. | UI/Settings/Rows.lua:207 | sentence |  |  | glossary: driver |
| Only your rides, payments, invites, watched places and warnings still come up. | UI/Settings/Rows.lua:349 | sentence |  |  | glossary: ride |
| On: no card beside the flight map, and no note when a favourite comes online or a group needs a clicker. What still shows: your rides and paying, a crew invite, places you asked to be told about, your open driver shift and warnings. | UI/Settings/Rows.lua:350 | sentence |  |  | glossary: crew, driver, group, ride |
| heading: Suggestions | UI/Settings/Rows.lua:352 | context |  |  |  |
| A summon that beats flying: beside the flight map and on it. | UI/Settings/Rows.lua:353 | sentence |  |  | glossary: summon |
| Shows a faster summon at a flight master's map. Never in combat or during a ride. Off: none. | UI/Settings/Rows.lua:354 | sentence |  |  | glossary: flight master, ride, summon |
| A note with a Ride button when a favourite starts driving. | UI/Settings/Rows.lua:355 | sentence |  |  | glossary: ride |
| Shows a small note with a Ride button when a driver you gave a heart starts driving. At most once per driver every 2 hours, never in combat or in an instance. Off: no note. | UI/Settings/Rows.lua:356 | sentence |  |  | glossary: driver, ride |
| Stowaways, and flight paths you still need. | UI/Settings/Rows.lua:357 | sentence |  |  | glossary: flight path |
| Offer a ride when your next quest step is near an open driver. | UI/Settings/Rows.lua:359 | sentence |  |  | glossary: driver, ride |
| Follows your quest arrow (Polestar, Shortest Path Forever, RestedXP, TomTom). It only shows when a summon saves you travel time. | UI/Settings/Rows.lua:360 | sentence |  |  | glossary: summon |
| Drivers | UI/Settings/Rows.lua:362 | label |  |  | glossary: driver |
| Show them above the drivers on Ride home. | UI/Settings/Rows.lua:365 | sentence |  |  | glossary: driver, ride |
| Sort and Open now buttons | UI/Settings/Rows.lua:365 | sentence |  |  |  |
| On: Sort and Open now show above the drivers on Ride home. Off: the list keeps its usual order and shows every driver. | UI/Settings/Rows.lua:366 | sentence |  |  | glossary: driver, ride |
| Unblock all | UI/Settings/Rows.lua:367 | label |  |  |  |
| %d driver is blocked. | UI/Settings/Rows.lua:368 | plural | d |  | glossary: driver |
| %d drivers are blocked. | UI/Settings/Rows.lua:368 | plural | d |  | glossary: driver |
| Right-click a driver in the list to block them. | UI/Settings/Rows.lua:368 | sentence |  |  | glossary: driver |
| "Block driver" is on a driver's page and on the page after a ride, or right-click a driver in the list. This shows every blocked driver again. | UI/Settings/Rows.lua:369 | sentence |  |  | glossary: driver, ride |
| List players who offer a summon in public chat. They are not Wuber drivers. | UI/Settings/Rows.lua:374 | sentence |  |  | glossary: driver, summon |
| Lists players who offer a summon in public chat you can already see, even if they don't use Wuber. They are not Wuber drivers and Wuber can't check them. Nothing about them is sent. On this PC Wuber only remembers who you already thanked. A row lasts 5 minutes. Off: nothing is listed. | UI/Settings/Rows.lua:375 | sentence |  |  | glossary: driver, summon |
| A card after a summon from a seller you found in "Heard in chat". | UI/Settings/Rows.lua:376 | sentence |  |  | glossary: summon |
| Say thanks to drivers without Wuber | UI/Settings/Rows.lua:376 | sentence |  |  | glossary: driver |
| After the summon the Ride tab offers to put a thank you in your chat box. You press Enter; Wuber never sends it. Wuber remembers on this PC who you thanked or pressed Done on, so it asks once per player. Off: no card. | UI/Settings/Rows.lua:377 | sentence |  |  | glossary: ride, summon |
| Accept the invite of a seller I whispered | UI/Settings/Rows.lua:378 | sentence |  |  |  |
| Only the player you just whispered from "Heard in chat", once, for 5 minutes. | UI/Settings/Rows.lua:378 | sentence |  |  |  |
| After you whisper a seller from "Heard in chat", Wuber accepts the group invite if it comes from that player. Wuber can't check sellers: they are not Wuber drivers. Off: you answer the invite yourself. | UI/Settings/Rows.lua:379 | sentence |  |  | glossary: driver, group, whisper |
| Mages deliver conjured water and food to you. | UI/Settings/Rows.lua:384 | sentence |  |  | glossary: mage |
| Wuber Eats: on/off | UI/Settings/Rows.lua:384 | label |  |  |  |
| Deliver as a Mage | UI/Settings/Rows.lua:386 (+2) | label |  |  | glossary: mage |
| Show | UI/Settings/Rows.lua:386 (+2) | label |  |  |  |
| Show when Mages are delivering | UI/Settings/Rows.lua:388 | sentence |  |  | glossary: mage |
| Daily creatures to pick up at places around the world. Nothing is sent to anyone. | UI/Settings/Rows.lua:396 | sentence |  |  |  |
| Easy pickups | UI/Settings/Rows.lua:398 | label |  |  |  |
| Easier games, always. You can still earn every creature. | UI/Settings/Rows.lua:399 | sentence |  |  |  |
| Over your head, for you and others. | UI/Settings/Rows.lua:402 (+1) | sentence |  |  |  |
| On: Gold Aviator Shades over your head for 3 days after a paid BALLER MODE ride. Off: no shades over your head, and nothing is sent about them. | UI/Settings/Rows.lua:403 | sentence |  |  | glossary: ride |
| Gold Aviator Shades over other players' heads. | UI/Settings/Rows.lua:404 | sentence |  |  |  |
| Shows the Gold Aviator Shades over other players who went BALLER MODE. Needs friendly nameplates on. Hidden in combat and inside instances. | UI/Settings/Rows.lua:405 | sentence |  |  |  |
| Over your head and on your row, while open as a driver. | UI/Settings/Rows.lua:408 | sentence |  |  | glossary: driver |
| On: while you're open as a driver, riders' tips light a GLOW UP over your head and a small badge on your row. Off: no glow on you, for anyone. | UI/Settings/Rows.lua:409 | sentence |  |  | glossary: driver, rider, tip |
| The lights over other drivers' heads. | UI/Settings/Rows.lua:410 | sentence |  |  | glossary: driver |
| Shows other drivers' GLOW UP over their heads while they're open as drivers. Needs friendly nameplates on. Hidden in combat and inside instances. | UI/Settings/Rows.lua:411 | sentence |  |  | glossary: driver |
| Hidden messages ask your guild and group which Wuber drivers they know. Nothing shows in chat. | UI/Settings/Rows.lua:421 | sentence |  |  | glossary: driver, group |
| Wuber sends your guild, and your group when strangers are in it, one small hidden message about every 10 minutes: a question about which Wuber drivers they know, or the names of drivers you heard yourself. Drivers who hear the question answer you by whisper. Names you hear this way show only once each driver answers. Nothing shows in chat, and nothing is sent in combat or in an instance. Off: nothing is sent or answered this way. | UI/Settings/Rows.lua:422 | sentence |  |  | glossary: driver, group, whisper |
| Your driver | UI/Settings/Rows.lua:425 (+1) | label |  |  | glossary: driver |
| Only the driver you booked, or the Mage bringing your Wuber Eats order; nobody else. | UI/Settings/Rows.lua:426 | sentence |  |  | glossary: driver, mage |
| When the driver you booked, or the Mage bringing your Wuber Eats order, invites you, Wuber joins their group for you. Invites from anyone else are left alone. | UI/Settings/Rows.lua:427 | sentence |  |  | glossary: driver, group, mage |
| A few seconds after your payment has gone through. | UI/Settings/Rows.lua:428 | sentence |  |  |  |
| Leaves the driver's group by itself a few seconds after you've paid (never in combat). | UI/Settings/Rows.lua:429 | sentence |  |  | glossary: driver, group |
| In your own words (empty: sends nothing). | UI/Settings/Rows.lua:430 | sentence |  |  |  |
| Sent once by whisper after a paid or free ride. {driver} becomes your driver's name. Leave empty to send nothing. | UI/Settings/Rows.lua:431 | sentence |  |  | glossary: driver, ride, whisper |
| Off | UI/Settings/Rows.lua:432 (+5) | label |  |  |  |
| Reset | UI/Settings/Rows.lua:433 (+8) | label |  |  |  |
| Puts the default thank-you message back. | UI/Settings/Rows.lua:434 | sentence |  |  |  |
| Pins show drivers, prices and your route on the world map; click one to book. Best with OpenMap; works without it. | UI/Settings/Rows.lua:443 | sentence |  |  | glossary: driver, world map |
| Best with OpenMap: installed | UI/Settings/Rows.lua:444 | sentence |  |  |  |
| Best with OpenMap: not installed | UI/Settings/Rows.lua:444 | sentence |  |  |  |
| The Wuber button by the minimap. | UI/Settings/Rows.lua:445 | sentence |  |  | glossary: minimap |
| Shows the Wuber button by the minimap. /wuber always opens the window too. | UI/Settings/Rows.lua:446 | sentence |  |  | glossary: minimap |
| Show my Pioneer emblem | UI/Settings/Rows.lua:456 | label |  |  |  |
| You are one of Wuber's Pioneers, so others with Wuber see a spinning emblem over your head. Turn this off to hide it, for you and for them. | UI/Settings/Rows.lua:457 | sentence |  |  |  |
| Portals, sparkles and celebrations. | UI/Settings/Rows.lua:467 | sentence |  |  | glossary: portal |
| Full: every effect. Calm: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you. | UI/Settings/Rows.lua:468 | sentence |  |  | glossary: minimap, summon |
| Full | UI/Settings/Rows.lua:470 | label |  |  |  |
| Every effect, full screen portals included. | UI/Settings/Rows.lua:471 | sentence |  |  | glossary: portal |
| Calm | UI/Settings/Rows.lua:472 | label |  |  |  |
| Effects in the window only, still badges. | UI/Settings/Rows.lua:473 | sentence |  |  |  |
| No effects. Calm and quick. | UI/Settings/Rows.lua:475 | sentence |  |  |  |
| Nothing slides, grows, pulses or turns. Pages and sheets fade in place instead. | UI/Settings/Rows.lua:478 | sentence |  |  |  |
| Crowns and badges over nameplates. | UI/Settings/Rows.lua:480 | sentence |  |  |  |
| Crowns, badges and Pioneer emblems over nameplates. | UI/Settings/Rows.lua:480 | sentence |  |  |  |
| Shows badges, crowns and Pioneer emblems (violet riders, teal drivers) over heads. Needs friendly nameplates on. Not in dungeons or raids. | UI/Settings/Rows.lua:481 | sentence |  |  | glossary: driver, dungeon, raid, rider |
| Shows driver badges (and the founders' crown) above players' heads. Needs friendly nameplates on. | UI/Settings/Rows.lua:482 | sentence |  |  | glossary: driver |
| Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. Out of combat only. | UI/Settings/Rows.lua:484 | sentence |  |  |  |
| On 24 and 25 Dec. | UI/Settings/Rows.lua:485 | sentence |  |  |  |
| On: a Santa hat appears over every Wuber player's head on Christmas Eve and Christmas Day. Off: your usual badges and emblems show instead. | UI/Settings/Rows.lua:486 | sentence |  |  |  |
| Pings, chimes and the summon alert. | UI/Settings/Rows.lua:492 | sentence |  |  | glossary: summon |
| Plays a sound when a driver accepts, when the summon is up, and on milestones. | UI/Settings/Rows.lua:493 | sentence |  |  | glossary: driver, summon |
| Heard with the game's Sound Effects off. | UI/Settings/Rows.lua:494 | sentence |  |  |  |
| Play Wuber sounds on the Master channel | UI/Settings/Rows.lua:494 | sentence |  |  |  |
| Wuber's sounds then follow the game's Master volume. | UI/Settings/Rows.lua:494 | sentence |  |  |  |
| Coin chime and rising notes on every fare. | UI/Settings/Rows.lua:495 | sentence |  |  | glossary: fare |
| Driver sounds | UI/Settings/Rows.lua:495 | label |  |  | glossary: driver |
| All: fare chimes, rising run notes and request alerts. Fares only: coin chime and rising notes on fares. Off: silent. | UI/Settings/Rows.lua:496 | sentence |  |  | glossary: fare |
| Fare chimes, rising notes and request alerts. | UI/Settings/Rows.lua:499 | sentence |  |  | glossary: fare |
| Fares only | UI/Settings/Rows.lua:500 | label |  |  | glossary: fare |
| Coin chime and rising notes on fares only. | UI/Settings/Rows.lua:501 | sentence |  |  | glossary: fare |
| No driver sounds or flashes. Toasts still show. | UI/Settings/Rows.lua:502 | sentence |  |  | glossary: driver |
| A sound for each new chat request. | UI/Settings/Rows.lua:504 | sentence |  |  |  |
| Plays again when that player asks again. Needs Driver sounds on All. | UI/Settings/Rows.lua:504 | sentence |  |  | glossary: driver |
| Zensunim ping | UI/Settings/Rows.lua:504 | label |  |  |  |
| Check | UI/Settings/Rows.lua:511 | label |  |  |  |
| See what your game supports. | UI/Settings/Rows.lua:511 | sentence |  |  |  |
| Tests the game features Wuber uses (drawing, the map, the network, summons) and lists the results. | UI/Settings/Rows.lua:512 | sentence |  |  | glossary: summon |
| The check isn't available in this version | UI/Settings/Rows.lua:521 | sentence |  |  |  |
| Crew messages: %d sent, %d refused, %d heard | UI/Settings/Rows.lua:544 | format | d d d |  | glossary: crew |
| %d passed, %d not working (Wuber works around them) | UI/Settings/Rows.lua:549 | format | d d |  |  |
| All %d checks passed. Your game runs Wuber fully. | UI/Settings/Rows.lua:551 | format | d |  |  |
| All %2$d game checks passed. %1$d driver line needs a look: see your Drive tab. | UI/Settings/Rows.lua:553 | plural | 2$d 1$d |  | glossary: driver |
| All %2$d game checks passed. %1$d driver lines need a look: see your Drive tab. | UI/Settings/Rows.lua:553 | plural | 2$d 1$d |  | glossary: driver |
| All %2$d game checks passed. %1$d line below needs a look. | UI/Settings/Rows.lua:555 | plural | 2$d 1$d |  |  |
| All %2$d game checks passed. %1$d lines below need a look. | UI/Settings/Rows.lua:555 | plural | 2$d 1$d |  |  |
| Wuber %s · Wuber %s is out. Get it on CurseForge.\n/wuber opens this app. | UI/Settings/Rows.lua:563 | format | s s |  |  |
| Wuber %s · summons on demand · wuber.io\n/wuber opens this app. | UI/Settings/Rows.lua:564 | format | s |  | glossary: summon |
| Friendly nameplates are on | UI/Settings/Rows.lua:579 | sentence |  |  |  |
| Couldn't turn them on. Try the game's Interface options. | UI/Settings/Rows.lua:581 | sentence |  |  |  |
| Turn on friendly nameplates in the game's Interface options | UI/Settings/Rows.lua:585 | sentence |  |  |  |
| %d driver is back | UI/Settings/Rows.lua:641 | plural | d |  | glossary: driver |
| %d drivers are back | UI/Settings/Rows.lua:641 | plural | d |  | glossary: driver |
| No blocked drivers | UI/Settings/Rows.lua:648 | label |  |  | glossary: driver |
| Wuber Eats is off (Settings) | UI/Settings/Rows.lua:654 (+2) | sentence |  |  |  |
| %d setting reset. | UI/Settings/Rows.lua:948 | plural | d |  |  |
| %d settings reset. | UI/Settings/Rows.lua:948 | plural | d |  |  |
| Tell me when riders are waiting | UI/Settings/Rows.lua:982 (+1) | sentence |  |  | glossary: rider |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, never in combat or in an instance. Off: no dot. | UI/Settings/Rows.lua:983 (+1) | sentence |  |  | glossary: driver, minimap, rider |
| Off: Wuber keeps its news quiet inside every dungeon, raid, battleground and arena. On: inside a battleground only, news that still reaches you there rings and shows as in the open world, such as a favourite driver coming online. Trade chat isn't there, and while a match runs the game keeps most chat from addons, so possible buyers and riders' requests usually reach you only after you leave. Pop-ups wait until your fight ends. Arenas, dungeons and raids stay quiet, and Wuber never invites or whispers anyone for you in a battleground. | UI/Settings/Rows.lua:991 (+1) | sentence |  |  | glossary: driver, dungeon, raid, rider, whisper |
| Fine. | UI/Settings/Rows.lua:1522 | sentence |  |  |  |
| Needs a look: see your Drive tab. | UI/Settings/Rows.lua:1522 | sentence |  |  |  |
| Works in your game. | UI/Settings/Rows.lua:1523 | sentence |  |  |  |
| Not working: %s. Wuber carries on without it. | UI/Settings/Rows.lua:1524 | format | s |  |  |
| favOnline flightMapCard suggestions showDriverNotes thankSellers eatsMark ballerShades  | UI/Settings/Rows.lua:260 | pending, sentence |  |  |  |
| flightMapCard suggestions showDriverNotes listButtons heardSellers thankSellers acceptSeller stowEasy ballerShades ballerOthers  | UI/Settings/Rows.lua:326 | pending, sentence |  |  |  |
| Wuber Eats | UI/Settings/Rows.lua:390 (+4) | pending, label |  |  |  |
| Reduce Motion is on: static preview. | UI/Settings/ThemePicker.lua:779 | sentence |  |  |  |
| Theme effects showcase | UI/Settings/ThemePicker.lua:967 (+1) | label |  |  |  |
| Stop | UI/Settings/ThemePicker.lua:981 (+3) | label |  |  |  |
| Stop the effects showcase. | UI/Settings/ThemePicker.lua:981 | sentence |  |  |  |
| Close the showcase preview. | UI/Settings/ThemePicker.lua:1098 | sentence |  |  |  |
| My look | UI/Settings/ThemePicker.lua:1269 (+2) | label |  |  |  |
| Phone | UI/Settings/ThemePicker.lua:1270 | label |  |  |  |
| Glass | UI/Settings/ThemePicker.lua:1271 (+1) | label |  |  |  |
| One Piece | UI/Settings/ThemePicker.lua:1272 | label |  |  |  |
| The Mix | UI/Settings/ThemePicker.lua:1273 | label |  |  |  |
| Live preview on a mini Ride screen. Click to apply. | UI/Settings/ThemePicker.lua:1290 | sentence |  |  | glossary: ride |
| Not known | UI/Settings/ThemePicker.lua:1303 | label |  |  |  |
| %s %s | UI/Settings/ThemePicker.lua:1305 (+2) | format | s s |  |  |
| %s · Set by you. | UI/Settings/ThemePicker.lua:1306 | format | s |  |  |
| Change | UI/Settings/ThemePicker.lua:1357 (+1) | label |  |  |  |
| Frame | UI/Settings/ThemePicker.lua:1358 | label |  |  |  |
| Round corners | UI/Settings/ThemePicker.lua:1359 | label |  |  |  |
| Portal | UI/Settings/ThemePicker.lua:1360 | label |  |  | glossary: portal |
| The island | UI/Settings/ThemePicker.lua:1361 | label |  |  |  |
| Always | UI/Settings/ThemePicker.lua:1362 (+1) | label |  |  |  |
| On a ride | UI/Settings/ThemePicker.lua:1362 | label |  |  | glossary: ride |
| Clock | UI/Settings/ThemePicker.lua:1363 | label |  |  |  |
| Cards | UI/Settings/ThemePicker.lua:1365 | label |  |  |  |
| List | UI/Settings/ThemePicker.lua:1365 | label |  |  |  |
| Save | UI/Settings/ThemePicker.lua:1366 (+6) | label |  |  |  |
| No changes to save | UI/Settings/ThemePicker.lua:1367 (+1) | label |  |  |  |
| Small, Medium and Large are fixed sizes, and the game's own UI scale makes them smaller or bigger with the rest of your interface. Fit my screen picks a size for your screen by itself. | UI/Settings/ThemePicker.lua:1379 | sentence |  |  |  |
| Tall makes the window taller so lists show more rows, within your screen height. | UI/Settings/ThemePicker.lua:1381 | sentence |  |  |  |
| Wuber's own text in English instead of your game's language; a change takes effect after a /reload. | UI/Settings/ThemePicker.lua:1383 | sentence |  |  |  |
| Choose | UI/Settings/ThemePicker.lua:1385 (+4) | label |  |  |  |
| The game no longer names your realm. Choose the server type your character plays on, so Wuber shows drivers and Pioneer Drivers from your own world. | UI/Settings/ThemePicker.lua:1386 | sentence |  |  | glossary: driver |
| Changes the colours of the Wuber window at once. | UI/Settings/ThemePicker.lua:1393 | sentence |  |  |  |
| Live animated previews. | UI/Settings/ThemePicker.lua:1394 | sentence |  |  |  |
| Pick a skin to preview it live on a mini Ride screen. Applies at once. | UI/Settings/ThemePicker.lua:1395 | sentence |  |  | glossary: ride |
| Switches the current skin to clearer high-contrast colours. | UI/Settings/ThemePicker.lua:1397 | sentence |  |  |  |
| Ambient skin particles. | UI/Settings/ThemePicker.lua:1401 | sentence |  |  |  |
| Particle intensity | UI/Settings/ThemePicker.lua:1401 | label |  |  |  |
| Choose Off, Low, Medium, or High for skin particles. | UI/Settings/ThemePicker.lua:1402 | sentence |  |  |  |
| Small, Medium, Large, or a size made for your screen. | UI/Settings/ThemePicker.lua:1405 | sentence |  |  |  |
| Medium | UI/Settings/ThemePicker.lua:1406 (+1) | label |  |  |  |
| Small | UI/Settings/ThemePicker.lua:1406 (+1) | label |  |  |  |
| Large | UI/Settings/ThemePicker.lua:1407 (+1) | label |  |  |  |
| Fit my screen | UI/Settings/ThemePicker.lua:1408 | label |  |  |  |
| A size made for your screen by itself. | UI/Settings/ThemePicker.lua:1409 | sentence |  |  |  |
| Puts the window back at its usual place and size: the middle of the screen, or beside the chat box when the middle would cover it. | UI/Settings/ThemePicker.lua:1412 | sentence |  |  |  |
| Window height | UI/Settings/ThemePicker.lua:1413 | label |  |  |  |
| Normal | UI/Settings/ThemePicker.lua:1414 | label |  |  |  |
| Tall | UI/Settings/ThemePicker.lua:1414 | label |  |  |  |
| Other players show as Rider 1 or Driver 2 in Wuber. | UI/Settings/ThemePicker.lua:1418 | sentence |  |  | glossary: driver, rider |
| On: Wuber's own windows show other players as Rider 1, Driver 2 and so on instead of their names, so a stream of your screen does not show them there. A player keeps the same number until you log out. Whispers, invites and trades still use their real names, and the game's own windows and chat do not change. Nothing about it is sent to other players. Off: names show as usual. | UI/Settings/ThemePicker.lua:1419 | sentence |  |  | glossary: driver, rider, whisper |
| A tiny mark the Wuber Streamer Kit looks for. | UI/Settings/ThemePicker.lua:1421 | sentence |  |  |  |
| On: while you are in the world, Wuber draws a tiny two-colour block in the top-left corner of the game. The Wuber Streamer Kit looks for it in OBS and shows your game on stream only while the block is there, so the login screen and your account name never reach your viewers. The kit's overlay hides the block. Nothing is sent to other players. Off: no block. | UI/Settings/ThemePicker.lua:1422 | sentence |  |  |  |
| Every setting, and Wuber's extra tools. | UI/Settings/ThemePicker.lua:1426 | sentence |  |  |  |
| Advanced mode shows every setting, the wide window, crews, statistics and the other extra tools. Turning it off hides them again and changes nothing you have set. | UI/Settings/ThemePicker.lua:1427 | sentence |  |  | glossary: crew |
| Some pages open out to two panes. | UI/Settings/ThemePicker.lua:1434 | sentence |  |  |  |
| Auto: pages that need room (the drivers, booking, trips, settings and the Drive screens) open wide when your game window has room. Always narrow: Wuber stays phone-sized. The button at the top of the window opens or closes a page too. | UI/Settings/ThemePicker.lua:1435 | sentence |  |  | glossary: driver |
| Auto | UI/Settings/ThemePicker.lua:1437 (+1) | label |  |  |  |
| Open wide where it helps, when there is room. | UI/Settings/ThemePicker.lua:1438 | sentence |  |  |  |
| Always narrow | UI/Settings/ThemePicker.lua:1439 | label |  |  |  |
| Always phone-sized. | UI/Settings/ThemePicker.lua:1440 | sentence |  |  |  |
| Each page remembers whether you opened or closed it with the button at the top. This forgets them all: every page goes back to Auto. | UI/Settings/ThemePicker.lua:1443 | sentence |  |  |  |
| Type something first. | UI/Settings/ThemePicker.lua:1537 (+1) | sentence |  |  |  |
| You have as many looks as Wuber keeps. Remove one first. | UI/Settings/ThemePicker.lua:1537 | sentence |  |  |  |
| Window back in its usual place | UI/Settings/ThemePicker.lua:1564 | sentence |  |  |  |
| Window moves after combat | UI/Settings/ThemePicker.lua:1568 | sentence |  |  |  |
| Every page is back to Auto | UI/Settings/ThemePicker.lua:1583 | sentence |  |  |  |
| EU | UI/Settings/ThemePicker.lua:1690 (+1) | label |  |  |  |
| US | UI/Settings/ThemePicker.lua:1690 (+1) | label |  |  |  |
| No ambient particles. | UI/Settings/ThemePicker.lua:36 | pending, sentence |  |  |  |
| A few subtle particles. | UI/Settings/ThemePicker.lua:37 | pending, sentence |  |  |  |
| Low | UI/Settings/ThemePicker.lua:37 | pending, label |  |  |  |
| Balanced skin particles. | UI/Settings/ThemePicker.lua:38 | pending, sentence |  |  |  |
| High | UI/Settings/ThemePicker.lua:39 | pending, label |  |  |  |
| Rich particle trails. | UI/Settings/ThemePicker.lua:39 | pending, sentence |  |  |  |
| Liquid button fill | UI/Settings/ThemePicker.lua:43 | pending, label |  |  |  |
| Breathing button & portal swirl | UI/Settings/ThemePicker.lua:44 | pending, sentence |  |  | glossary: portal |
| Driver accept & rolling counter | UI/Settings/ThemePicker.lua:45 | pending, sentence |  |  | glossary: driver |
| Paid burst & ready flash | UI/Settings/ThemePicker.lua:46 | pending, label |  |  |  |
| Particle showcase | UI/Settings/ThemePicker.lua:47 | pending, label |  |  |  |
| Hardcore | UI/Settings/ThemePicker.lua:1214 (+2) | pending, label |  |  |  |
| Ask or search settings | UI/Settings/Find.lua:56 | label |  |  |  |
| Ask or search: how do I mute sounds? | UI/Settings/Find.lua:56 | sentence |  |  |  |
| Search settings | UI/Settings/Find.lua:56 (+3) | label |  |  |  |
| How Wuber works | UI/Settings/Find.lua:132 (+2) | label |  |  |  |
| Founder (automatic) | UI/Settings/Find.lua:145 (+1) | label |  |  |  |
| none | UI/Settings/Find.lua:146 | label |  |  |  |
| Pop-ups %s · flight offers %s | UI/Settings/Find.lua:157 | format | s s |  |  |
| pop-ups: off | UI/Settings/Find.lua:157 | context |  |  |  |
| pop-ups: on | UI/Settings/Find.lua:157 | context |  |  |  |
| flight offers: off | UI/Settings/Find.lua:158 | context |  |  |  |
| flight offers: on | UI/Settings/Find.lua:158 | context |  |  |  |
| Auto-accept %s | UI/Settings/Find.lua:160 | format | s |  |  |
| auto-accept: off | UI/Settings/Find.lua:160 | context |  |  |  |
| auto-accept: on | UI/Settings/Find.lua:160 | context |  |  |  |
| Advert %s | UI/Settings/Find.lua:163 | format | s |  |  |
| advert: off | UI/Settings/Find.lua:163 (+1) | context |  |  |  |
| advert: on | UI/Settings/Find.lua:163 (+1) | context |  |  |  |
| Badge: %s · advert %s | UI/Settings/Find.lua:164 | format | s s |  |  |
| Map pins %s · minimap %s | UI/Settings/Find.lua:167 | format | s s |  | glossary: minimap |
| map pins: off | UI/Settings/Find.lua:167 | context |  |  |  |
| map pins: on | UI/Settings/Find.lua:167 | context |  |  |  |
| minimap: off | UI/Settings/Find.lua:168 | context |  |  | glossary: minimap |
| minimap: on | UI/Settings/Find.lua:168 | context |  |  | glossary: minimap |
| calm | UI/Settings/Find.lua:172 | label |  |  |  |
| effects level: off | UI/Settings/Find.lua:172 | context |  |  | glossary: level |
| full | UI/Settings/Find.lua:172 | label |  |  |  |
| Sound %s · effects %s · badges %s | UI/Settings/Find.lua:173 | format | s s s |  |  |
| badges: off | UI/Settings/Find.lua:173 | context |  |  |  |
| badges: on | UI/Settings/Find.lua:173 | context |  |  |  |
| Size %d%% | UI/Settings/Find.lua:177 | format | d |  |  |
| Size %d%% · tall | UI/Settings/Find.lua:177 | format | d |  |  |
| Size %d%% · wide pages %s | UI/Settings/Find.lua:179 | format | d s |  |  |
| auto | UI/Settings/Find.lua:179 | label |  |  |  |
| wide pages: off | UI/Settings/Find.lua:179 | context |  |  |  |
| Why you might see few drivers | UI/Settings/Find.lua:181 | sentence |  |  | glossary: driver |
| A report to copy. Nothing is sent. | UI/Settings/Find.lua:182 | sentence |  |  |  |
| how do does did i me my we can could would should will to where is are was what whats which turn off on stop the a an it of for in get make why find change set | UI/Settings/Find.lua:199 | sentence |  |  |  |
| Wuber %s · /wuber opens this app | UI/Settings/Find.lua:271 | format | s |  |  |
| Opens a short report to copy. Nothing is sent. | UI/Settings/Find.lua:278 | sentence |  |  |  |
| How Wuber finds drivers: why you might see few or none, and what helps. | UI/Settings/Find.lua:280 | sentence |  |  | glossary: driver |
| Why you might see few or no drivers, and what helps. | UI/Settings/Find.lua:281 | sentence |  |  | glossary: driver |
| Help: finding drivers | UI/Settings/Find.lua:282 | label |  |  | glossary: driver |
| %s · Advanced | UI/Settings/Find.lua:294 | format | s |  |  |
| %s, Advanced | UI/Settings/Find.lua:394 | format | s |  |  |
| In %s. %s | UI/Settings/Find.lua:395 | format | s s |  |  |
| Matches: %s | UI/Settings/Find.lua:396 | format | s |  |  |
| Clears the search. | UI/Settings/Find.lua:452 | sentence |  |  |  |
| Click and type a word (sound, invite, map, price) to find a setting. Esc or the x clears it. | UI/Settings/Find.lua:462 (+1) | sentence |  |  |  |
| No settings match | UI/Settings/Find.lua:554 | label |  |  |  |
| Try another word, like sound, invite or map. | UI/Settings/Find.lua:558 | sentence |  |  |  |
| Clears the search and shows every section again. | UI/Settings/Find.lua:562 | sentence |  |  |  |
| matches: %s | UI/Settings/Find.lua:748 (+1) | format | s |  |  |
| You Drive, You Decide | UI/Settings/Pages.lua:207 (+4) | label |  |  |  |
| Bolt | UI/Settings/Pages.lua:210 | label |  |  |  |
| Flame | UI/Settings/Pages.lua:210 | label |  |  |  |
| Moon | UI/Settings/Pages.lua:210 | label |  |  |  |
| Star | UI/Settings/Pages.lua:210 | label |  |  |  |
| Crystal | UI/Settings/Pages.lua:211 | label |  |  |  |
| Skull | UI/Settings/Pages.lua:211 | label |  |  |  |
| Your founder's crown. It always shows on your pin and over your head. Pick it to show it on your card too, in place of another badge. It can't be given to anyone else. | UI/Settings/Pages.lua:217 | sentence |  |  |  |
| No badge. | UI/Settings/Pages.lua:218 | sentence |  |  |  |
| Show the %s badge to riders. | UI/Settings/Pages.lua:222 | format | s |  | glossary: rider |
| On your card, pin and over your head. | UI/Settings/Pages.lua:225 | sentence |  |  |  |
| A badge riders see next to your name. Pick one, or none. A founder has the crown in place of none: it shows on the card when no other badge is picked, and it can't be given to anyone else. | UI/Settings/Pages.lua:226 | sentence |  |  | glossary: rider |
| Founder (automatic): the crown shows on your card. | UI/Settings/Pages.lua:229 | sentence |  |  |  |
| Your badge shows on your card. Pick the crown to show it again. | UI/Settings/Pages.lua:229 | sentence |  |  |  |
| What Wuber does for you while you drive, all on one page. A click sets it at once. They are the same settings as here. | UI/Settings/Pages.lua:238 | sentence |  |  |  |
| Sets your Wuber earnings totals back to 0. Your settings, badges, titles and trip count stay. | UI/Settings/Pages.lua:244 | sentence |  |  |  |
| Set your Wuber earnings back to 0? Your settings, badges, titles and trip count stay. | UI/Settings/Pages.lua:245 | sentence |  |  |  |
| None set | UI/Settings/Pages.lua:251 | label |  |  |  |
| key: On %s | UI/Settings/Pages.lua:251 | context | s |  |  |
| Press this key to click the big button, also with Wuber closed. Click Set, then press the key. Clear removes it. | UI/Settings/Pages.lua:252 | sentence |  |  |  |
| Five quick choices for how you drive. | UI/Settings/Pages.lua:254 (+1) | sentence |  |  |  |
| Run the setup again | UI/Settings/Pages.lua:255 (+1) | label |  |  |  |
| Whispers and Wuber app requests. | UI/Settings/Pages.lua:256 | sentence |  |  | glossary: whisper |
| Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite. | UI/Settings/Pages.lua:257 (+1) | sentence |  |  | glossary: summon |
| Guild rides on the house | UI/Settings/Pages.lua:260 | label |  |  | glossary: ride |
| Guildies who book you with Wuber ride free. Everyone else pays your normal price. | UI/Settings/Pages.lua:260 | sentence |  |  | glossary: ride |
| One line in public chat, by the same click. | UI/Settings/Pages.lua:261 | sentence |  |  |  |
| Opening also posts one advert line in public chat. At most once every 15 minutes. Never in combat, never without your click. Change the words in Messages. | UI/Settings/Pages.lua:262 | sentence |  |  |  |
| Alerts | UI/Settings/Pages.lua:264 (+1) | label |  |  |  |
| Would hold as a lead | UI/Settings/Pages.lua:275 | label |  |  |  |
| Would ignore | UI/Settings/Pages.lua:275 | label |  |  |  |
| Would invite | UI/Settings/Pages.lua:275 | label |  |  |  |
| Would skip | UI/Settings/Pages.lua:275 | label |  |  |  |
| %s: %s (%s). | UI/Settings/Pages.lua:281 | format | s s s |  |  |
| %s: %s. | UI/Settings/Pages.lua:282 (+1) | format | s s |  |  |
| The public channels Wuber reads for riders. Usually: services, trade, lookingforgroup, world, general. | UI/Settings/Pages.lua:285 | sentence |  |  | glossary: rider |
| Where your adverts go, in turn: the one posted to longest ago first. Usually services, trade, lookingforgroup. | UI/Settings/Pages.lua:286 | sentence |  |  |  |
| Listing people who ask for a summon in public chat | UI/Settings/Pages.lua:287 (+1) | sentence |  |  | glossary: summon |
| %s: off. | UI/Settings/Pages.lua:288 (+4) | format | s |  |  |
| Public chat | UI/Settings/Pages.lua:289 (+1) | label |  |  |  |
| Public chat channels you read, not whispers. | UI/Settings/Pages.lua:291 | sentence |  |  | glossary: whisper |
| On: invites riders in the public chat channels you read (see Chat channels) who name your place. Wuber can misread chat, so it asks you once when you switch this on. Off: click a name to invite. | UI/Settings/Pages.lua:292 | sentence |  |  | glossary: rider |
| Advanced: one whisper, then they whisper you. | UI/Settings/Pages.lua:293 | sentence |  |  | glossary: whisper |
| Whisper back to public requests | UI/Settings/Pages.lua:293 (+1) | sentence |  |  | glossary: whisper |
| Whispers once to a clear public request for your place. Once an hour per person; never in combat, an instance or a ride. | UI/Settings/Pages.lua:294 (+2) | sentence |  |  | glossary: ride, whisper |
| Whisper back: off | UI/Settings/Pages.lua:296 (+2) | label |  |  | glossary: whisper |
| Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests. | UI/Settings/Pages.lua:297 | sentence |  |  | glossary: mage, portal, summon, whisper |
| Read these | UI/Settings/Pages.lua:300 | label |  |  |  |
| Advertise in these | UI/Settings/Pages.lua:301 | label |  |  |  |
| 0: never | UI/Settings/Pages.lua:303 (+1) | label |  |  |  |
| Advert reminder | UI/Settings/Pages.lua:303 | label |  |  |  |
| The Advertise button turns violet and rings after this many minutes (15 at least). It never posts by itself. | UI/Settings/Pages.lua:304 | sentence |  |  |  |
| every %d min | UI/Settings/Pages.lua:306 | format | d |  |  |
| never | UI/Settings/Pages.lua:306 (+1) | label |  |  |  |
| A whisper with one of these is a request. | UI/Settings/Pages.lua:307 | sentence |  |  | glossary: whisper |
| Words that make a whisper a request, separated by spaces: summon summons summ sum inv invite ride taxi. | UI/Settings/Pages.lua:308 | sentence |  |  | glossary: ride, summon, whisper |
| Showing what riders want | UI/Settings/Pages.lua:310 (+1) | label |  |  | glossary: rider |
| Nothing is sent or saved. | UI/Settings/Pages.lua:312 | sentence |  |  |  |
| What would this line do? | UI/Settings/Pages.lua:312 | sentence |  |  |  |
| Type or paste a chat line and choose where it came from. Wuber says what Auto mode would do with it, and why: invite, hold as a lead, skip or ignore. It follows your own settings, your price, Lowest price I accept and the pause. Nothing is sent, nobody is invited and nothing is saved. | UI/Settings/Pages.lua:313 | sentence |  |  |  |
| Paste a chat line | UI/Settings/Pages.lua:314 | label |  |  |  |
| The line was said in a public channel you read. | UI/Settings/Pages.lua:315 | sentence |  |  |  |
| The line was whispered to you. | UI/Settings/Pages.lua:316 | sentence |  |  |  |
| Price | UI/Settings/Pages.lua:325 (+2) | label |  |  |  |
| Skip requests that offer less than my price | UI/Settings/Pages.lua:326 | sentence |  |  |  |
| Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts. | UI/Settings/Pages.lua:327 (+1) | sentence |  |  | glossary: whisper |
| Empty: lower offers are skipped. | UI/Settings/Pages.lua:330 | sentence |  |  |  |
| Empty: off. | UI/Settings/Pages.lua:330 | sentence |  |  |  |
| Lowest price I accept | UI/Settings/Pages.lua:330 (+1) | label |  |  |  |
| Someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Empty: every offer below your price is skipped. | UI/Settings/Pages.lua:331 | sentence |  |  | glossary: ride, whisper |
| Wuber's lowest fare is %s, except during WUBER HOUR. | UI/Settings/Pages.lua:332 | format | s |  | glossary: fare |
| Join WUBER HOUR automatically (16:20-17:19 realm time, 67s cap). | UI/Settings/Pages.lua:334 | sentence |  |  |  |
| On: join WUBER HOUR every day from 16:20 to 17:19 realm time. Your fare caps at 67s during the hour and returns to your normal price at 17:20. Off: stay at your normal price unless you join for today. | UI/Settings/Pages.lua:335 (+2) | sentence |  |  | glossary: fare |
| Driving: inviting | UI/Settings/Pages.lua:355 | label |  |  |  |
| Auto: 5, or 10 with a crew of 3+ | UI/Settings/Pages.lua:356 | sentence |  |  | glossary: crew |
| Size includes your crew. Over 5, the game asks once for a raid. | UI/Settings/Pages.lua:357 | sentence |  |  | glossary: crew, raid |
| %d people | UI/Settings/Pages.lua:362 | format | d |  |  |
| Pause driving when I am away, in an instance or on a flight | UI/Settings/Pages.lua:364 | sentence |  |  |  |
| While you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. It carries on by itself when you are back. Whether you are online as a driver is not changed. | UI/Settings/Pages.lua:365 | sentence |  |  | glossary: driver, dungeon, flight path, raid, rider, whisper |
| Pause me when a rider has waited 4 minutes | UI/Settings/Pages.lua:366 | sentence |  |  | glossary: rider |
| Pauses you when a rider has waited 4 minutes and you have done nothing. | UI/Settings/Pages.lua:366 | sentence |  |  | glossary: rider |
| Not saved: %s | UI/Settings/Pages.lua:375 (+3) | format | s |  |  |
| Your name ships in the next Wuber release so new riders can find you. | UI/Settings/Pages.lua:379 | sentence |  |  | glossary: rider |
| On: your character's name may be written into the next Wuber release, as a driver new riders can ask. Off: it is left out of the next release; a release already out keeps it until the one after. New Wuber users start with a short list of drivers to ask. On: you can be on it (only your name; riders still see you only when you answer them yourself). Off: you are never put on it. Off also keeps you out of riders' "Seen in the last 48 hours" counts. | UI/Settings/Pages.lua:380 | sentence |  |  | glossary: driver, rider |
| Follows your driver's setting. | UI/Settings/Pages.lua:385 (+6) | sentence |  |  | glossary: driver |
| Two words you and the rider both see. | UI/Settings/Pages.lua:386 | sentence |  |  | glossary: rider |
| On: you and a Wuber rider see the same two words, so you know it's the right person. Your crew follows you. | UI/Settings/Pages.lua:387 | sentence |  |  | glossary: crew, rider |
| Driving: riders and notes | UI/Settings/Pages.lua:388 | sentence |  |  | glossary: rider |
| Button: your click sends them. | UI/Settings/Pages.lua:393 | sentence |  |  |  |
| Button: each whisper goes out when you click the big button (the safe way). Chat box: Wuber types it, you press Enter. Off: riders are told nothing. | UI/Settings/Pages.lua:394 | sentence |  |  | glossary: rider, whisper |
| Button | UI/Settings/Pages.lua:395 | label |  |  |  |
| Your big-button click sends each whisper (falls back to the chat box if your whispers do not go through). | UI/Settings/Pages.lua:395 | sentence |  |  | glossary: whisper |
| Chat box | UI/Settings/Pages.lua:396 | label |  |  |  |
| Wuber puts each whisper in the chat box; Enter sends it. | UI/Settings/Pages.lua:396 | sentence |  |  | glossary: whisper |
| No whispers at all. | UI/Settings/Pages.lua:397 | sentence |  |  | glossary: whisper |
| Whispers and group lines Wuber writes for you go out in English, for realms with players of many languages. | UI/Settings/Pages.lua:403 | sentence |  |  | glossary: group, whisper |
| Write to other players in English | UI/Settings/Pages.lua:403 | sentence |  |  |  |
| Who is told to leave their group and whisper you again. | UI/Settings/Pages.lua:407 | sentence |  |  | glossary: group, whisper |
| Everyone: any rider who asks while you cannot invite them. Wuber users only: only riders Wuber knows run Wuber. Nobody: that whisper is never offered. | UI/Settings/Pages.lua:408 | sentence |  |  | glossary: rider, whisper |
| Who is told they can still pay by mail. What riders owe and the mail list stay as they are. | UI/Settings/Pages.lua:409 | sentence |  |  | glossary: rider |
| Everyone: any rider who left owing. Wuber users only: only riders Wuber knows run Wuber. Nobody: that whisper is never offered. | UI/Settings/Pages.lua:410 | sentence |  |  | glossary: rider, whisper |
| Everyone | UI/Settings/Pages.lua:412 (+1) | label |  |  |  |
| Nobody | UI/Settings/Pages.lua:413 (+1) | label |  |  |  |
| Wuber users only | UI/Settings/Pages.lua:413 (+1) | label |  |  |  |
| Opening the trade for a rider who landed | UI/Settings/Pages.lua:415 (+1) | sentence |  |  | glossary: rider |
| Reminding riders who haven't paid | UI/Settings/Pages.lua:416 (+1) | sentence |  |  | glossary: rider |
| Count a smaller payment as paid | UI/Settings/Pages.lua:417 | sentence |  |  |  |
| Off: they're asked for the rest. | UI/Settings/Pages.lua:417 | sentence |  |  |  |
| Off: the big button never accepts less than your price; the rider is asked for the rest. On: any payment counts. | UI/Settings/Pages.lua:418 | sentence |  |  | glossary: rider |
| Only when the group is full and another rider is waiting. | UI/Settings/Pages.lua:419 | sentence |  |  | glossary: group, rider |
| Remove riders after the thanks | UI/Settings/Pages.lua:420 | sentence |  |  | glossary: rider |
| Shared with your crew. | UI/Settings/Pages.lua:420 (+1) | sentence |  |  | glossary: crew |
| At once | UI/Settings/Pages.lua:422 | label |  |  |  |
| Your thank-you click also removes the rider. | UI/Settings/Pages.lua:422 | sentence |  |  | glossary: rider |
| When full | UI/Settings/Pages.lua:423 | label |  |  |  |
| Riders stay until they leave. | UI/Settings/Pages.lua:424 | sentence |  |  | glossary: rider |
| A rider who was summoned, landed and left the group owing gold is blocked by themselves (Undo for 10 seconds). | UI/Settings/Pages.lua:426 (+1) | sentence |  |  | glossary: group, rider |
| A blocked player who asks again gets one whisper saying why (at most once every ten minutes). | UI/Settings/Pages.lua:427 (+1) | sentence |  |  | glossary: whisper |
| You get a toast with Undo. | UI/Settings/Pages.lua:428 | sentence |  |  |  |
| Block and tell them | UI/Settings/Pages.lua:429 | label |  |  |  |
| Block quietly | UI/Settings/Pages.lua:430 | label |  |  |  |
| Do nothing | UI/Settings/Pages.lua:431 | label |  |  |  |
| Nothing happens: the rider stays unblocked and you only get a toast. | UI/Settings/Pages.lua:431 (+1) | sentence |  |  | glossary: rider |
| Driving: whispers and trades | UI/Settings/Pages.lua:433 | sentence |  |  | glossary: whisper |
| Warn me at this many shards | UI/Settings/Pages.lua:438 | sentence |  |  |  |
| A warning when your Soul Shards drop to this many, and each one lower. | UI/Settings/Pages.lua:439 | sentence |  |  | glossary: soul shard |
| %d shard | UI/Settings/Pages.lua:440 (+5) | plural | d |  |  |
| %d shards | UI/Settings/Pages.lua:440 (+5) | plural | d |  |  |
| Only casting with a Soul Shard | UI/Settings/Pages.lua:441 (+1) | sentence |  |  | glossary: soul shard |
| Posts a short line in party or raid chat when you start a summon. | UI/Settings/Pages.lua:443 | sentence |  |  | glossary: party, raid, summon |
| On: when you click the big button to start a summon, posts one line in raid chat (if in a raid) or party chat (if in a party) asking everyone to click the portal. At most once every 20 seconds per rider; never in dungeons, raids, battlegrounds, arenas or instance groups. Off: no group chat callout. | UI/Settings/Pages.lua:444 | sentence |  |  | glossary: dungeon, group, party, portal, raid, rider, summon |
| Whispering raiders when their summon starts | UI/Settings/Pages.lua:445 (+1) | sentence |  |  | glossary: summon |
| Asking the raid to click the portal | UI/Settings/Pages.lua:446 (+1) | sentence |  |  | glossary: portal, raid |
| Gold asked by trade for a Scroll Hop or scroll arrival. | UI/Settings/Pages.lua:449 | sentence |  |  |  |
| Let Mages with Wuber book a resting scroll hop to you. | UI/Settings/Pages.lua:449 | sentence |  |  | glossary: mage |
| Allow Scroll of Liminal Passage hops | UI/Settings/Pages.lua:450 | sentence |  |  |  |
| Hop fee | UI/Settings/Pages.lua:451 | label |  |  |  |
| Only when a scroll cast is seen during a summon. | UI/Settings/Pages.lua:453 | sentence |  |  | glossary: summon |
| Auto-block summon scroll abusers | UI/Settings/Pages.lua:454 | sentence |  |  | glossary: summon |
| Advanced: only if the button won't cast. | UI/Settings/Pages.lua:455 | sentence |  |  |  |
| Summoning spell name | UI/Settings/Pages.lua:455 | label |  |  |  |
| Found by itself | UI/Settings/Pages.lua:456 | label |  |  |  |
| The summoning spell's name as your game shows it, if the button can't find it (another language). Empty: found by itself. | UI/Settings/Pages.lua:456 | sentence |  |  |  |
| Driving: summoning | UI/Settings/Pages.lua:457 | label |  |  |  |
| Save two crew members in Crew first. | UI/Settings/Pages.lua:461 | sentence |  |  | glossary: crew |
| For when your clickers are friends nearby. Riders see you as busy until two clickers are in your group. | UI/Settings/Pages.lua:462 | sentence |  |  | glossary: group, rider |
| %s chooses who summons | UI/Settings/Pages.lua:467 | format | s |  | glossary: summon |
| Choose who summons | UI/Settings/Pages.lua:469 (+2) | label |  |  | glossary: summon |
| Off: every Warlock in your crew can summon. On: you pick who summons, and in what order. | UI/Settings/Pages.lua:470 | sentence |  |  | glossary: crew, summon, warlock |
| Who summons? | UI/Settings/Pages.lua:472 (+2) | sentence |  |  | glossary: summon |
| Pick the Warlock who summons. | UI/Settings/Pages.lua:473 (+1) | sentence |  |  | glossary: summon, warlock |
| Off: the main Warlock summons until out of Soul Shards. On: the Warlock with the most Soul Shards summons next. | UI/Settings/Pages.lua:475 | sentence |  |  | glossary: soul shard, summon, warlock |
| Accepting your crew's invites | UI/Settings/Pages.lua:477 (+1) | sentence |  |  | glossary: crew |
| Open with my crew on call | UI/Settings/Pages.lua:479 | sentence |  |  | glossary: crew |
| Keep driving with clickers offline | UI/Settings/Pages.lua:482 | sentence |  |  |  |
| For power users: stay open and take riders while your clickers are logged out. Log them in when a rider is waiting; nothing is summoned until enough of them can click. | UI/Settings/Pages.lua:483 (+1) | sentence |  |  | glossary: rider |
| Crew | UI/Settings/Pages.lua:485 (+14) | label |  |  | the group of Warlocks and helpers a driver works with (noun); glossary: crew |
| A character you have logged in on another account: it flashes, beeps and shows a banner when one of your windows needs a click. Empty: off. | UI/Settings/Pages.lua:490 | sentence |  |  |  |
| Sound in Background is off in the game's sound settings, so the bell is silent while another window is in front | UI/Settings/Pages.lua:492 | sentence |  |  |  |
| Sharing notes with your own accounts | UI/Settings/Pages.lua:497 (+1) | sentence |  |  |  |
| My other account | UI/Settings/Pages.lua:498 | label |  |  |  |
| My own window | UI/Settings/Pages.lua:499 (+2) | label |  |  |  |
| Share customer notes with this window and see the chat requests it hears. Only mark your own characters. | UI/Settings/Pages.lua:499 (+3) | sentence |  |  |  |
| Who summons and clicks with you. Add friends or your own other characters. | UI/Settings/Pages.lua:500 (+2) | sentence |  |  | glossary: summon |
| A character on another account. | UI/Settings/Pages.lua:503 | sentence |  |  |  |
| Name-Realm (empty: off) | UI/Settings/Pages.lua:503 | label |  |  |  |
| Sends one test alert to your alert character: it should flash, beep and show a banner. | UI/Settings/Pages.lua:504 | sentence |  |  |  |
| Test | UI/Settings/Pages.lua:504 | label |  |  |  |
| On: this window takes the first crew hello only from your own driver, so nobody else can make your alert ring. Turn it on in the window you keep for alerts. | UI/Settings/Pages.lua:506 | sentence |  |  | glossary: crew, driver |
| Forget | UI/Settings/Pages.lua:507 | label |  |  |  |
| On your alert character: forget which drivers it listens to (it learns again from the next hello). | UI/Settings/Pages.lua:508 | sentence |  |  | glossary: driver |
| Makes the driving window (the console under the big button) smaller or bigger. Medium is the big button's own size. | UI/Settings/Pages.lua:513 | sentence |  |  |  |
| Shows the floating big button (with the mini list under it) while the Wuber window is closed. | UI/Settings/Pages.lua:514 | sentence |  |  |  |
| Keeps the big button on screen while you're closed and whether or not anyone is in your list. | UI/Settings/Pages.lua:515 | sentence |  |  |  |
| Driving: the big button | UI/Settings/Pages.lua:516 | label |  |  |  |
| When riders wait | UI/Settings/Pages.lua:519 | label |  |  | glossary: rider |
| Hidden when Wuber is closed. | UI/Settings/Pages.lua:520 | sentence |  |  |  |
| Only in Wuber | UI/Settings/Pages.lua:520 | label |  |  |  |
| Fit: sized for your window | UI/Settings/Pages.lua:522 | sentence |  |  |  |
| Makes the floating big button bigger or smaller. Fit window sizes it for small screens. | UI/Settings/Pages.lua:523 | sentence |  |  |  |
| Fit | UI/Settings/Pages.lua:525 | label |  |  |  |
| Sizes the big button for your game window by itself (good for small screens). | UI/Settings/Pages.lua:525 | sentence |  |  |  |
| The console under the big button. | UI/Settings/Pages.lua:527 | sentence |  |  |  |
| The big button's own size. | UI/Settings/Pages.lua:529 | sentence |  |  |  |
| Puts the driving window back to Medium: the big button's own size. | UI/Settings/Pages.lua:531 | sentence |  |  |  |
| Locked: shift-drag doesn't move the floating big button. | UI/Settings/Pages.lua:532 | sentence |  |  |  |
| No moving it by accident. | UI/Settings/Pages.lua:532 | sentence |  |  |  |
| Puts the floating big button back where it starts. | UI/Settings/Pages.lua:533 | sentence |  |  |  |
| Reset place | UI/Settings/Pages.lua:533 | label |  |  |  |
| Typed commands: /wuber drive help | UI/Settings/Pages.lua:534 | sentence |  |  |  |
| That isn't a price. Try %s or %s. | UI/Settings/Pages.lua:566 (+1) | format | s s |  |  |
| Invite public chat riders: off (the warning can't be shown right now). | UI/Settings/Pages.lua:600 | sentence |  |  | glossary: rider |
| After the fight | UI/Settings/Pages.lua:691 (+1) | label |  |  |  |
| The big button is on %s | UI/Settings/Pages.lua:721 | format | s |  |  |
| Earnings reset to 0. | UI/Settings/Pages.lua:730 | sentence |  |  |  |
| The driving window is back to Medium | UI/Settings/Pages.lua:741 | sentence |  |  |  |
| The big button is back in place | UI/Settings/Pages.lua:751 | sentence |  |  |  |
| No alert character set | UI/Settings/Pages.lua:756 (+1) | label |  |  |  |
| Test sent | UI/Settings/Pages.lua:756 (+1) | label |  |  |  |
| Forgotten | UI/Settings/Pages.lua:760 | label |  |  |  |
| Press... | UI/Settings/Pages.lua:948 (+1) | sentence |  |  |  |
| Set | UI/Settings/Pages.lua:948 (+2) | label |  |  |  |
| Click, then press the key you want (Shift, Ctrl or Alt with it is fine). Esc cancels. | UI/Settings/Pages.lua:1000 | sentence |  |  |  |
| Set a key | UI/Settings/Pages.lua:1000 | label |  |  |  |
| No key for the big button. | UI/Settings/Pages.lua:1012 | sentence |  |  |  |
| Cancel | UI/Settings/Pages.lua:1051 (+6) | label |  |  |  |
| Closes without changing anything. | UI/Settings/Pages.lua:1053 | sentence |  |  |  |
| autoInvite guildHouse autoPublic autoReply writeEnglish takeTurns chooseCaster awayGuard clickersOffline crewOnCall autoAccept shareNotes  | UI/Settings/Pages.lua:110 | pending, sentence |  |  |  |
| the pages' frame, not a list | UI/Settings/Panel.lua:134 | sentence |  |  |  |
| Wuber's settings are in Wuber's own window. | UI/Settings/Panel.lua:315 | sentence |  |  |  |
| Open Wuber settings | UI/Settings/Panel.lua:323 (+2) | label |  |  |  |
| In combat. Try again when it ends. | UI/Settings/Panel.lua:327 | sentence |  |  |  |
| Opens Wuber's own settings window. | UI/Settings/Panel.lua:337 | sentence |  |  |  |
| How Wuber finds drivers | UI/Settings/Panel.lua:400 | label |  |  | glossary: driver |
| Nobody there? Click Ping drivers, or Tell me when a driver opens. | UI/Settings/Panel.lua:404 | sentence |  |  | glossary: driver |
| You see every open driver on your realm who uses Wuber. | UI/Settings/Panel.lua:406 | sentence |  |  | glossary: driver |
| Whispers are the backup, so a driver may show a few seconds late. A driver's price comes only from that driver's own character. | UI/Settings/Panel.lua:408 | sentence |  |  | glossary: driver, whisper |
| Drivers: Wuber adds the [Wuber] tag to your advert for you. Other players' Wuber reads it. | UI/Settings/Panel.lua:410 | sentence |  |  | glossary: driver |
| You only see drivers on your own server type. | UI/Settings/Panel.lua:412 | sentence |  |  | glossary: driver |
| World map: best with the free OpenMap addon. | UI/Settings/Panel.lua:414 | sentence |  |  | glossary: world map |
| Wuber answers riders and thanks your driver for you. Settings can turn both off. | UI/Settings/Panel.lua:416 | sentence |  |  | glossary: driver, rider |
| Drivers: %s | UI/Settings/Panel.lua:425 | format | s |  | glossary: driver |
| Riders: %s | UI/Settings/Panel.lua:426 | format | s |  | glossary: rider |
| Thanks to our first riders and drivers | UI/Settings/Panel.lua:429 | sentence |  |  | glossary: driver, rider |
| %d Pioneer Driver | UI/Settings/Panel.lua:430 | plural | d |  | glossary: driver |
| %d Pioneer Drivers | UI/Settings/Panel.lua:430 | plural | d |  | glossary: driver |
| Invites, flight offers and blocked drivers. | UI/Settings/Panel.lua:482 | sentence |  |  | glossary: driver |
| For Warlocks and crews: badge, adverts, invites, trades, the shift's split. | UI/Settings/Panel.lua:483 | sentence |  |  | glossary: crew, warlock |
| Drivers on the world map, OpenMap, the minimap button. | UI/Settings/Panel.lua:484 | sentence |  |  | glossary: driver, minimap, world map |
| Pings, chimes and the summon alert; portals, sparkles, crowns and badges over heads. | UI/Settings/Panel.lua:485 | sentence |  |  | glossary: portal, summon |
| Sound and effects | UI/Settings/Panel.lua:485 | label |  |  |  |
| Look, size and Check my game. | UI/Settings/Panel.lua:486 | sentence |  |  |  |
| Wuber list: %d names from the Wuber Helper, checked %s. Type /reload to load a newer one. | UI/Settings/Panel.lua:570 | format | d s |  |  |
| Wuber list: %d names from the Wuber Helper, loaded %s. Type /reload to load a newer one. | UI/Settings/Panel.lua:571 | format | d s |  |  |
| Your Wuber Helper is out of date: wuber.io/helper | UI/Settings/Panel.lua:573 | sentence |  |  |  |
| Where to get Wuber | UI/Settings/Panel.lua:592 | label |  |  |  |
| Click the box, then press Ctrl+C to copy the address. | UI/Settings/Panel.lua:593 | sentence |  |  |  |
| To stop the note that says a newer Wuber is out, type /wuber updates off. | UI/Settings/Panel.lua:594 | sentence |  |  |  |
| Five short tips: find a driver, pay, sell summons. | UI/Settings/Panel.lua:597 | sentence |  |  | glossary: driver, summon, tip |
| Replay | UI/Settings/Panel.lua:597 | label |  |  |  |
| Shows the tips beside the window, one after the other. | UI/Settings/Panel.lua:598 | sentence |  |  | glossary: tip |
| Got an idea? | UI/Settings/Panel.lua:602 | sentence |  |  |  |
| Send feedback | UI/Settings/Panel.lua:602 (+2) | label |  |  |  |
| Tell us what would make Wuber better. | UI/Settings/Panel.lua:602 | sentence |  |  |  |
| Send an idea or feedback from inside the game. The Wuber Helper delivers it. | UI/Settings/Panel.lua:603 (+2) | sentence |  |  |  |
| Back to Settings: every section and the search. | UI/Settings/Panel.lua:678 | sentence |  |  |  |
| Close Settings. Changes are saved as you make them. | UI/Settings/Panel.lua:679 | sentence |  |  |  |
| Hover over anything for help | UI/Settings/Panel.lua:691 | sentence |  |  |  |
| Back to where you were. | UI/Settings/Panel.lua:1072 | sentence |  |  |  |
| Skip the bird: %s summons to %s for %s. Flying is %s and %s.  | UI/Bird.lua:74 | format | s s s s s |  | glossary: summon |
| %s - %s = really %s, and %s back. | UI/Bird.lua:78 | format | s s s s |  |  |
| The summon costs the same as flying, and %s back. | UI/Bird.lua:80 | format | s |  | glossary: summon |
| The summon saves %s of gold, and %s back. | UI/Bird.lua:82 | format | s s |  | glossary: summon |
| Summon %s. Fly %s. | UI/Bird.lua:100 (+2) | format | s s |  | glossary: summon |
| %s sec | UI/Bird.lua:107 | format | s |  |  |
| Skip the bird | UI/Bird.lua:116 | label |  |  |  |
| Book this summon instead of flying. The flight map stays open. | UI/Bird.lua:117 | sentence |  |  | glossary: summon |
| Can't fly to %s? %s summons there · %s. | UI/Bird.lua:120 | format | s s s |  | glossary: summon |
| You have not discovered the flight to %s yet. Click to book a summon instead. | UI/Bird.lua:121 | format | s |  | glossary: summon |
| about 1 min | UI/Bird.lua:125 | label |  |  |  |
| A Wuber driver summons there faster than the flight. Click to book. | UI/Bird.lua:127 | sentence |  |  | glossary: driver, summon |
| Closes this card. You can turn these off in Settings, Riding. | UI/Bird.lua:257 | sentence |  |  |  |
| Skip the bird: already shown for this flight map. | UI/Bird.lua:413 | sentence |  |  |  |
| Skip the bird: off. Turn Flight offers on in Settings, Riding. | UI/Bird.lua:415 | sentence |  |  |  |
| Skip the bird: off. No pop-ups is on in Settings, Riding. | UI/Bird.lua:417 | sentence |  |  |  |
| Skip the bird: not in combat. | UI/Bird.lua:418 | sentence |  |  |  |
| Skip the bird: not during a cinematic. | UI/Bird.lua:419 | sentence |  |  |  |
| Skip the bird: shows a few seconds after login. | UI/Bird.lua:420 | sentence |  |  |  |
| Skip the bird: your ride is waiting for its summon. | UI/Bird.lua:422 | sentence |  |  | glossary: ride, summon |
| Skip the bird: no flight map is open. | UI/Bird.lua:423 | sentence |  |  |  |
| Skip the bird: no room beside the flight map. | UI/Bird.lua:427 | sentence |  |  |  |
| Skip the bird: no driver is open. | UI/Bird.lua:446 | sentence |  |  | glossary: driver |
| Skip the bird: the flight to %s is %s, shorter than a summon's wait. | UI/Bird.lua:450 | format | s s |  | glossary: summon |
| Skip the bird: the flight to %s is %s, so a summon gives under a minute back. | UI/Bird.lua:452 | format | s s |  | glossary: summon |
| Skip the bird: Wuber does not know the flight from here to %s yet. | UI/Bird.lua:454 | format | s |  |  |
| %s · summon to %s · %s sec · costing %s | UI/FlightPins.lua:244 | format | s s s s |  | glossary: summon |
| No flight discovered here yet. | UI/FlightPins.lua:245 | sentence |  |  |  |
| Flying: about %s min. | UI/FlightPins.lua:246 | format | s |  |  |
| %s · no flight | UI/FlightPins.lua:573 | format | s |  |  |
| Flight map prices: off in Settings (Riding, Flight offers). | UI/FlightPins.lua:653 | sentence |  |  |  |
| Flight map prices: this flight map is not one Wuber knows. | UI/FlightPins.lua:658 | sentence |  |  |  |
| Flight map prices: no open driver summons to a place on this flight map. | UI/FlightPins.lua:659 | sentence |  |  | glossary: driver, summon |
| Get Wuber Helper | UI/InFlight.lua:56 (+1) | label |  |  |  |
| Press Ctrl+C to copy, then paste in your browser. | UI/InFlight.lua:56 (+1) | sentence |  |  |  |
| The game doesn't say on this server. Click yours and Wuber remembers it here. | UI/InFlight.lua:60 | sentence |  |  |  |
| Which server type are you on? | UI/InFlight.lua:61 | sentence |  |  |  |
| Not now | UI/InFlight.lua:70 (+1) | label |  |  |  |
| no db | UI/InFlight.lua:352 (+1) | pending, label |  |  |  |
| asked here | UI/InFlight.lua:353 | pending, label |  |  |  |
| drivers listed | UI/InFlight.lua:355 | pending, label |  |  | glossary: driver |
| That was the last tip. Type /wuber tips to see them again. | UI/Tips.lua:160 | sentence |  |  | glossary: tip |
| Open the screen this tip is about. | UI/Tips.lua:165 | sentence |  |  | glossary: tip |
| Show the next tip now. | UI/Tips.lua:165 | sentence |  |  | glossary: tip |
| hint: Tip | UI/Tips.lua:167 | context |  |  | glossary: tip |
| Show me | UI/Tips.lua:169 | label |  |  |  |
| Hide this tip. You won't see it again. | UI/Tips.lua:203 | sentence |  |  | glossary: tip |
| No tip now: try again out of combat. | UI/Tips.lua:428 | sentence |  |  | glossary: tip |
| No tip now: try again after your ride. | UI/Tips.lua:429 | sentence |  |  | glossary: ride, tip |
| You have seen every tip. | UI/Tips.lua:430 | sentence |  |  | glossary: tip |
| There is no room for a tip now. | UI/Tips.lua:432 | sentence |  |  | glossary: tip |
| As a rider | UI/Weekly.lua:123 (+1) | label |  |  | glossary: rider |
| Rides taken: %s | UI/Weekly.lua:124 | format | s |  | glossary: ride |
| Time saved: %s | UI/Weekly.lua:127 | format | s |  |  |
| Time saved: about %s | UI/Weekly.lua:127 | format | s |  |  |
| Top driver: %s | UI/Weekly.lua:129 | format | s |  | glossary: driver |
| Medals earned: %s | UI/Weekly.lua:130 | format | s |  |  |
| As a driver | UI/Weekly.lua:136 (+1) | label |  |  | glossary: driver |
| Summons done: %s | UI/Weekly.lua:137 | format | s |  | glossary: summon |
| Verified summons: %s | UI/Weekly.lua:140 | format | s |  | glossary: summon |
| Title: %s (%s of %s verified summons for %s) | UI/Weekly.lua:143 | format | s s s s |  | glossary: summon |
| Title: %s (the top title) | UI/Weekly.lua:145 | format | s |  |  |
| Nothing yet this week. Your rides, summons and medals show up here. | UI/Weekly.lua:149 | sentence |  |  | glossary: ride, summon |
| This week so far | UI/Weekly.lua:203 | label |  |  |  |
| Your week on Wuber | UI/Weekly.lua:203 | label |  |  |  |
| Hide this card. | UI/Weekly.lua:328 (+1) | sentence |  |  |  |
| Show my week | UI/Weekly.lua:437 (+1) | label |  |  |  |
| Your week so far: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress. | UI/Weekly.lua:437 | sentence |  |  | glossary: driver, ride, rider, summon |
| This is you | UI/Map/Pins.lua:180 | label |  |  |  |
| Busy right now | UI/Map/Pins.lua:184 | label |  |  |  |
| %d rider waiting | UI/Map/Pins.lua:188 | plural | d |  | glossary: rider |
| %d riders waiting | UI/Map/Pins.lua:188 | plural | d |  | glossary: rider |
| no window | UI/Map/Pins.lua:217 (+2) | pending, label |  |  |  |
| no drivers yet | UI/Map/Map.lua:388 | label |  |  | glossary: driver |
| Ride here | UI/Map/Map.lua:475 (+1) | label |  |  | glossary: ride |
| Opens Wuber on %s: its drivers, cheapest first. | UI/Map/Map.lua:558 | format | s |  | glossary: driver |
| Wuber only | UI/Map/Map.lua:680 (+1) | label |  |  |  |
| Dims the rest of the map so Wuber's pins stand out. | UI/Map/Map.lua:683 | sentence |  |  |  |
| Ride here: %s | UI/Map/Map.lua:820 | format | s |  | glossary: ride |
| Nearest driver: %s · %s · %s | UI/Map/Map.lua:966 | format | s s s |  | glossary: driver |
| Wuber drivers | UI/Map/Map.lua:983 | label |  |  | glossary: driver |
| open Wuber | UI/Map/Map.lua:989 | label |  |  |  |
| Leave combat first, then open the map. | UI/Map/Map.lua:1065 | sentence |  |  |  |
| no place | UI/Map/Map.lua:433 | pending, label |  |  |  |
| Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread messages, so set your place and stations correctly first, and expect the odd wrong invite. Turn it on? | Drive/Core.lua:266 | sentence |  |  | glossary: station |
| Yes | Drive/Core.lua:405 (+5) | label |  |  |  |
| %s can't change your settings. If it is yours, open Crew and switch on "This is my own character". | Drive/Core.lua:638 | format | s |  | glossary: crew |
| Your old summoning addon's team had %d first name only: left out. Add them in Drive > Crew. | Drive/Core.lua:1339 | plural | d |  | glossary: crew |
| Your old summoning addon's team had %d first names only: left out. Add them in Drive > Crew. | Drive/Core.lua:1339 | plural | d |  | glossary: crew |
| services, trade, lookingforgroup, world, general | Drive/Core.lua:82 | pending, sentence |  |  |  |
| services, trade, lookingforgroup | Drive/Core.lua:86 | pending, sentence |  |  |  |
| our spot | Drive/Core.lua:1058 (+2) | pending, label |  |  |  |
| The lowest fare on Wuber is %s. A driver's time is worth it. | Drive/Careful.lua:1123 (+1) | format | s |  | glossary: driver, fare |
| how much | Drive/Careful.lua:27 (+2) | pending, label |  |  |  |
| also carry | Drive/Careful.lua:31 (+2) | pending, label |  |  |  |
| pay what you feel | Drive/Careful.lua:31 (+1) | pending, label |  |  |  |
| dm for | Drive/Careful.lua:34 (+1) | pending, label |  |  |  |
| dm me | Drive/Careful.lua:34 (+1) | pending, label |  |  |  |
| msg for | Drive/Careful.lua:34 | pending, label |  |  |  |
| pm for | Drive/Careful.lua:34 | pending, label |  |  |  |
| w for | Drive/Careful.lua:34 | pending, label |  |  |  |
| whisper me | Drive/Careful.lua:34 (+1) | pending, label |  |  | glossary: whisper |
| can i | Drive/Careful.lua:42 (+3) | pending, label |  |  |  |
| could i | Drive/Careful.lua:42 (+3) | pending, label |  |  |  |
| i need | Drive/Careful.lua:42 | pending, label |  |  |  |
| i want | Drive/Careful.lua:42 | pending, label |  |  |  |
| can someone | Drive/Careful.lua:43 | pending, label |  |  |  |
| can u | Drive/Careful.lua:43 (+3) | pending, label |  |  |  |
| can you | Drive/Careful.lua:43 (+3) | pending, label |  |  |  |
| could you | Drive/Careful.lua:43 (+3) | pending, label |  |  |  |
| looking for | Drive/Careful.lua:51 | pending, label |  |  |  |
| looking to | Drive/Careful.lua:51 | pending, label |  |  |  |
| inv me | Drive/Careful.lua:52 | pending, label |  |  |  |
| invite me | Drive/Careful.lua:52 | pending, label |  |  |  |
| sum me | Drive/Careful.lua:52 | pending, label |  |  |  |
| summ me | Drive/Careful.lua:52 | pending, label |  |  |  |
| summon me | Drive/Careful.lua:52 | pending, label |  |  | glossary: summon |
| wuber advert | Drive/Careful.lua:241 (+2) | pending, label |  |  |  |
| too long | Drive/Careful.lua:242 | pending, label |  |  |  |
| price question | Drive/Careful.lua:245 | pending, label |  |  |  |
| word not understood | Drive/Careful.lua:250 | pending, label |  |  |  |
| thanks about the past | Drive/Careful.lua:253 (+2) | pending, label |  |  |  |
| no request word | Drive/Careful.lua:271 | pending, label |  |  |  |
| an offer, not a request | Drive/Careful.lua:296 (+4) | pending, label |  |  |  |
| a question | Drive/Careful.lua:321 | pending, label |  |  |  |
| no asking word | Drive/Careful.lua:324 (+4) | pending, label |  |  |  |
| clear request | Drive/Careful.lua:330 (+1) | pending, label |  |  |  |
| you marked this player's invite as wrong | Drive/Careful.lua:398 (+1) | pending, sentence |  |  |  |
| you marked these words as a wrong invite | Drive/Careful.lua:403 (+1) | pending, sentence |  |  |  |
| group finder line | Drive/Careful.lua:645 | pending, label |  |  | glossary: group |
| layer invite | Drive/Careful.lua:646 | pending, label |  |  |  |
| already has summon | Drive/Careful.lua:648 (+1) | pending, label |  |  | glossary: summon |
| sil te plait | Drive/Careful.lua:683 | pending, label |  |  |  |
| sil vous plait | Drive/Careful.lua:683 | pending, label |  |  |  |
| sil vous plaît | Drive/Careful.lua:683 | pending, label |  |  |  |
| por favor | Drive/Careful.lua:684 (+1) | pending, label |  |  |  |
| sil te plaît | Drive/Careful.lua:684 | pending, label |  |  |  |
| to 2 go i id ill like want wanna need me us actually instead sorry sry no oh wait mean meant rather can could do for a the  | Drive/Careful.lua:786 | pending, sentence |  |  |  |
| way omw going heading headed flying fly running run walking riding back left leaving just from until till | Drive/Careful.lua:789 | pending, sentence |  |  |  |
| open online on there around available free working busy port ports portal portals ride rides taxi tp tele help pls plz please  | Drive/Careful.lua:845 | pending, sentence |  |  | glossary: portal, ride |
| 1 more | Drive/Careful.lua:860 | pending, label |  |  |  |
| encore un | Drive/Careful.lua:860 | pending, label |  |  |  |
| mais um | Drive/Careful.lua:860 | pending, label |  |  |  |
| noch ein | Drive/Careful.lua:860 | pending, label |  |  |  |
| one more | Drive/Careful.lua:860 | pending, label |  |  |  |
| un autre | Drive/Careful.lua:860 | pending, label |  |  |  |
| de nouveau | Drive/Careful.lua:862 | pending, label |  |  |  |
| de novo | Drive/Careful.lua:862 | pending, label |  |  |  |
| de nuevo | Drive/Careful.lua:862 | pending, label |  |  |  |
| noch mal | Drive/Careful.lua:862 | pending, label |  |  |  |
| once more | Drive/Careful.lua:862 | pending, label |  |  |  |
| game link | Drive/Careful.lua:928 (+3) | pending, label |  |  |  |
| another place | Drive/Careful.lua:934 (+3) | pending, label |  |  |  |
| not a buyer | Drive/Careful.lua:934 | pending, label |  |  |  |
| asks for a mage's portal | Drive/Careful.lua:953 | pending, label |  |  | glossary: mage, portal |
| no place named | Drive/Careful.lua:953 (+6) | pending, label |  |  |  |
| unclear destination | Drive/Careful.lua:953 (+1) | pending, label |  |  |  |
| lock taxi | Drive/Careful.lua:1311 | pending, label |  |  |  |
| locks taxi | Drive/Careful.lua:1311 | pending, label |  |  |  |
| warlock taxi | Drive/Careful.lua:1311 | pending, label |  |  | glossary: warlock |
| already got | Drive/Careful.lua:1322 | pending, label |  |  |  |
| already have | Drive/Careful.lua:1322 | pending, label |  |  |  |
| dont need | Drive/Careful.lua:1322 | pending, label |  |  |  |
| found one | Drive/Careful.lua:1322 | pending, label |  |  |  |
| got one | Drive/Careful.lua:1322 | pending, label |  |  |  |
| never mind | Drive/Careful.lua:1322 | pending, label |  |  |  |
| no longer | Drive/Careful.lua:1322 | pending, label |  |  |  |
| no need | Drive/Careful.lua:1322 | pending, label |  |  |  |
| I'm in %s and can summon you here for %s. Whisper me "summon %s". | Drive/AutoReply.lua:240 | format | s s s |  | glossary: summon, whisper |
| I'm in %s and can summon you here. Whisper me "summon %s". | Drive/AutoReply.lua:242 | format | s s |  | glossary: summon, whisper |
| Deal: I'm in %s and can summon you here for %s. Whisper me "summon %s". | Drive/AutoReply.lua:252 | format | s s s |  | glossary: summon, whisper |
| already whispered within the hour | Drive/AutoReply.lua:166 (+4) | pending, sentence |  |  |  |
| port me | Drive/AutoReply.lua:339 (+1) | pending, label |  |  |  |
| ports me | Drive/AutoReply.lua:339 | pending, label |  |  |  |
| tp me | Drive/AutoReply.lua:339 (+1) | pending, label |  |  |  |
| portals up | Drive/AutoReply.lua:343 | pending, label |  |  | glossary: portal |
| ports up | Drive/AutoReply.lua:343 | pending, label |  |  |  |
| no text | Drive/AutoReply.lua:360 (+2) | pending, label |  |  |  |
| wuber tag | Drive/AutoReply.lua:362 (+1) | pending, label |  |  |  |
| no asking shape | Drive/AutoReply.lua:368 (+2) | pending, label |  |  |  |
| seller word | Drive/AutoReply.lua:376 (+4) | pending, label |  |  |  |
| no portal word | Drive/AutoReply.lua:405 (+1) | pending, label |  |  | glossary: portal |
| advert phrase | Drive/AutoReply.lua:414 (+1) | pending, label |  |  |  |
| no served place | Drive/AutoReply.lua:419 (+2) | pending, label |  |  |  |
| more than one place | Drive/AutoReply.lua:433 (+5) | pending, label |  |  |  |
| place not served | Drive/AutoReply.lua:459 (+3) | pending, label |  |  |  |
| reply too long | Drive/AutoReply.lua:461 (+5) | pending, label |  |  |  |
| whisper back would not invite | Drive/AutoReply.lua:468 (+1) | pending, sentence |  |  | glossary: whisper |
| whisper back is not a request | Drive/AutoReply.lua:471 (+1) | pending, sentence |  |  | glossary: whisper |
| whisper back place check failed | Drive/AutoReply.lua:474 (+1) | pending, sentence |  |  | glossary: whisper |
| whisper back would not route here | Drive/AutoReply.lua:479 (+1) | pending, sentence |  |  | glossary: whisper |
| too soon after the last whisper back | Drive/AutoReply.lua:536 (+1) | pending, sentence |  |  | glossary: whisper |
| whisper back limit for the hour reached | Drive/AutoReply.lua:539 (+1) | pending, sentence |  |  | glossary: whisper |
| portal whisper back limit for the hour reached | Drive/AutoReply.lua:548 (+1) | pending, sentence |  |  | glossary: portal, whisper |
| not a driver | Drive/AutoReply.lua:567 (+3) | pending, label |  |  | glossary: driver |
| not a full name | Drive/AutoReply.lua:571 (+5) | pending, label |  |  |  |
| another driver | Drive/AutoReply.lua:585 (+3) | pending, label |  |  | glossary: driver |
| never a rider | Drive/AutoReply.lua:592 (+2) | pending, label |  |  | glossary: rider |
| not served again yet | Drive/AutoReply.lua:595 (+3) | pending, label |  |  |  |
| already a rider | Drive/AutoReply.lua:602 (+2) | pending, label |  |  | glossary: rider |
| not open | Drive/AutoReply.lua:605 (+2) | pending, label |  |  |  |
| last ride | Drive/AutoReply.lua:608 (+1) | pending, label |  |  | glossary: ride |
| Inviting riders who whisper you or ask in the app is off | Drive/AutoReply.lua:613 (+1) | pending, sentence |  |  | glossary: rider, whisper |
| Listing people who ask for a summon in public chat is off | Drive/AutoReply.lua:616 (+1) | pending, sentence |  |  | glossary: summon |
| Whisper back to public requests is off | Drive/AutoReply.lua:619 (+1) | pending, sentence |  |  | glossary: whisper |
| whispers are not set to go by themselves | Drive/AutoReply.lua:624 (+1) | pending, sentence |  |  | glossary: whisper |
| the game refuses addon chat | Drive/AutoReply.lua:628 (+4) | pending, sentence |  |  |  |
| cannot invite | Drive/AutoReply.lua:640 (+1) | pending, label |  |  |  |
| in an instance | Drive/AutoReply.lua:646 (+3) | pending, label |  |  |  |
| paused (away or on a flight) | Drive/AutoReply.lua:650 (+1) | pending, sentence |  |  |  |
| clickers offline | Drive/AutoReply.lua:654 (+1) | pending, label |  |  |  |
| a ride is in progress | Drive/AutoReply.lua:657 (+1) | pending, label |  |  | glossary: ride |
| invites paused | Drive/AutoReply.lua:660 (+1) | pending, label |  |  |  |
| group is full | Drive/AutoReply.lua:664 (+1) | pending, label |  |  | glossary: group |
| asked again: wait a few seconds | Drive/AutoReply.lua:689 (+1) | pending, sentence |  |  |  |
| another driver's turn | Drive/AutoReply.lua:951 (+1) | pending, label |  |  | glossary: driver |
| nowhere to remember the whisper | Drive/AutoReply.lua:963 (+1) | pending, sentence |  |  | glossary: whisper |
| could not send | Drive/AutoReply.lua:971 (+2) | pending, label |  |  |  |
| not a clear request | Drive/AutoReply.lua:1021 (+3) | pending, label |  |  |  |
| Also answer portal requests is off | Drive/AutoReply.lua:1024 (+1) | pending, sentence |  |  | glossary: portal |
| no single place | Drive/AutoReply.lua:1075 (+2) | pending, label |  |  |  |
| not a lead | Drive/AutoReply.lua:1115 (+2) | pending, label |  |  |  |
| not a chat lead | Drive/AutoReply.lua:1124 (+1) | pending, label |  |  |  |
| water breathing | Drive/AutoReply.lua:1188 | pending, label |  |  |  |
| water elemental | Drive/AutoReply.lua:1188 | pending, label |  |  |  |
| water elementals | Drive/AutoReply.lua:1188 | pending, label |  |  |  |
| water walking | Drive/AutoReply.lua:1188 | pending, label |  |  |  |
| water shield | Drive/AutoReply.lua:1189 | pending, label |  |  |  |
| water totem | Drive/AutoReply.lua:1189 | pending, label |  |  |  |
| %s runs Wuber %s, this window %s - update the older one. | Drive/Team.lua:861 | format | s s s |  |  |
| Nobody called %s is online, so that crew offer is gone. | Drive/Team.lua:1056 (+1) | format | s |  | glossary: crew |
| %d of your crew got the offer; %d are not online | Drive/Team.lua:1058 | format | d d |  | glossary: crew |
| Couldn't send the offer to %s | Drive/Team.lua:1188 (+1) | format | s |  |  |
| Crew is full (%d players) | Drive/Team.lua:1631 (+3) | format | d |  | glossary: crew |
| you are no longer in %s's crew. | Drive/Team.lua:1873 | format | s |  | glossary: crew |
| left the group before the summon | Drive/Queue.lua:377 | sentence |  |  | glossary: group, summon |
| paid | Drive/Queue.lua:377 (+3) | label |  |  |  |
| %s offers %s | Drive/Queue.lua:829 (+2) | format | s s |  |  |
| %s asked for %s, not %s: on your list because you added them. | Drive/Queue.lua:880 | format | s s s |  |  |
| %s asked for %s: on your list because you added them. | Drive/Queue.lua:881 | format | s s |  |  |
| Give lead to %s | Drive/Queue.lua:1474 (+1) | format | s |  |  |
| Convert to raid | Drive/Queue.lua:1487 | label |  |  | glossary: raid |
| The game asks "%s" - say yes so %s can join. | Drive/Queue.lua:1543 | format | s s |  |  |
| %s went BALLER: +%s | Drive/Queue.lua:1977 (+1) | format | s s |  |  |
| %s went BALLER: +5g | Drive/Queue.lua:1979 (+2) | format | s |  |  |
| %s joined, but asked for %s. | Drive/Queue.lua:2136 | format | s s |  |  |
| Summon for %s didn't go through: summon again | Drive/Queue.lua:2591 | format | s |  | glossary: summon |
| Click the summoning portal - %s is on the way! | Drive/Queue.lua:2913 (+1) | format | s |  | glossary: portal |
| You left %s: you summon to %s now, where you stand. | Drive/Queue.lua:3109 | format | s s |  | glossary: summon |
| Three invites in a row went unanswered. If those players never saw one, invite by hand (/invite Name): they still become riders. | Drive/Queue.lua:3306 | sentence |  |  | glossary: rider |
| Paused: %s waited 4 minutes for a summon. Resume when you're back. | Drive/Queue.lua:3364 | format | s |  | glossary: summon |
| caster cashier castAt castFrom heldOver endAt arrivedAt paidAt joinedAt invitedAt greeted greetBy thanked reminded short shortTold walked priority gone goneAt busy  | Drive/Queue.lua:613 | pending, sentence |  |  |  |
|  dont need a? ?summ | Drive/Queue.lua:962 | pending, label |  |  |  |
|  dont need the summ | Drive/Queue.lua:962 | pending, label |  |  |  |
|  no longer need $ | Drive/Queue.lua:962 | pending, label |  |  |  |
|  no longer need a? ?summ | Drive/Queue.lua:962 | pending, label |  |  |  |
|  no longer need it  | Drive/Queue.lua:962 | pending, label |  |  |  |
|  no longer need the summ | Drive/Queue.lua:962 | pending, label |  |  |  |
|  already got a? ?summ | Drive/Queue.lua:963 | pending, label |  |  |  |
|  already have a? ?summ | Drive/Queue.lua:963 | pending, label |  |  |  |
|  dont need it any ?more  | Drive/Queue.lua:963 | pending, label |  |  |  |
|  got a? ?summ%a* already  | Drive/Queue.lua:963 | pending, sentence |  |  |  |
| left without paying | Drive/Queue.lua:1907 | pending, label |  |  |  |
| astral recall | Drive/Queue.lua:3012 | pending, label |  |  |  |
| You were busy: mid-ride, paused or in combat | Drive/Leads.lua:102 | sentence |  |  | glossary: ride |
| Not a clear request for a place you serve | Drive/Leads.lua:103 | sentence |  |  |  |
| Already whispered them this hour | Drive/Leads.lua:104 | sentence |  |  |  |
| Hourly limit reached | Drive/Leads.lua:105 | label |  |  |  |
| Another Wuber driver answered them | Drive/Leads.lua:106 | sentence |  |  | glossary: driver |
| Whispers them Wuber's reply, once. | Drive/Leads.lua:210 | sentence |  |  | glossary: whisper |
| older clicker | Drive/Leads.lua:97 (+1) | pending, label |  |  |  |
| pay to: me | Drive/Chat.lua:377 (+1) | context |  |  |  |
| any of us | Drive/Chat.lua:413 (+2) | label |  |  |  |
| %s and %s | Drive/Chat.lua:445 | format | s s |  |  |
| you are on our blocked list | Drive/Chat.lua:492 | sentence |  |  |  |
| no such message | Drive/Chat.lua:626 | label |  |  |  |
| not a text | Drive/Chat.lua:635 | label |  |  |  |
| you left without paying last time | Drive/Chat.lua:644 (+1) | sentence |  |  |  |
| it is %s letters long: whispers are %s at most | Drive/Chat.lua:647 | format | s s |  | glossary: whisper |
| it is empty | Drive/Chat.lua:654 | label |  |  |  |
| No whisper sent by the button showed up in your chat. From now on a whisper goes into the chat box and your Enter sends it. | Drive/Chat.lua:908 | sentence |  |  | glossary: whisper |
| type this in chat: %s | Drive/Chat.lua:985 | format | s |  |  |
| {service} - instant summons to {dest} for {price}! Whisper me "{keyword}" for an invite. | Drive/Chat.lua:47 | pending, sentence |  |  | glossary: summon, whisper |
| {service}: summoning you to {dest} now - please accept the summon! The ride is {price}; just open trade with any of us when you land. | Drive/Chat.lua:48 | pending, sentence |  |  | glossary: ride, summon |
| {service}: a summon to {dest} is {price}. Whisper me "{keyword}" and your invite is on its way. | Drive/Chat.lua:49 | pending, sentence |  |  | glossary: summon, whisper |
| Welcome to {dest}, {name}! Your ride was {price} - please open trade with any of us. Thank you! | Drive/Chat.lua:50 | pending, sentence |  |  | glossary: ride |
| Thank you, {name}! Enjoy {dest} - {service} is here whenever you need a lift. | Drive/Chat.lua:51 | pending, sentence |  |  |  |
| Thank you for the tip, {name}! Enjoy {dest} - {service} is here whenever you need a lift. | Drive/Chat.lua:52 | pending, sentence |  |  | glossary: tip |
| Thanks {name}! That was {paid} of {price} - could you trade the remaining {due}? Much appreciated. | Drive/Chat.lua:53 | pending, sentence |  |  |  |
| {service}: you are already in a group - leave it and whisper me "{keyword}" again for your invite. | Drive/Chat.lua:54 | pending, sentence |  |  | glossary: group, whisper |
| {service}: saw you need a summon to {dest} - it's {price}. Accept the invite and we'll bring you right over! | Drive/Chat.lua:55 | pending, sentence |  |  | glossary: summon |
| Sorry {name}, {service} won't be summoning you: {reason}. | Drive/Chat.lua:56 | pending, sentence |  |  |  |
| Sorry {name}, that invite was my mistake. Have a good one! | Drive/Chat.lua:57 | pending, sentence |  |  |  |
| {service}: we summon to {places}. Where would you like to go? Whisper me the place. | Drive/Chat.lua:59 | pending, sentence |  |  | glossary: summon, whisper |
| {summoner}: please summon {name} | Drive/Chat.lua:60 | pending, sentence |  |  | glossary: summon |
| Summon coming from {caster} - accept it when it pops | Drive/Chat.lua:61 | pending, sentence |  |  | glossary: summon |
| Summoning {name} - click the portal please | Drive/Chat.lua:62 | pending, sentence |  |  | glossary: portal |
| Thanks for riding with me! You can also book me with the Wuber addon. | Drive/Chat.lua:64 | pending, sentence |  |  |  |
| Sorry {name}, I've moved to {dest} - no summon to {from} right now. | Drive/Chat.lua:67 | pending, sentence |  |  | glossary: summon |
| You can still pay by mail, {name}: send {due} to {payto} by mail, subject Wuber. | Drive/Chat.lua:70 | pending, sentence |  |  |  |
| You're next, {name}. I'll invite you as soon as there is room. | Drive/Chat.lua:73 | pending, sentence |  |  |  |
| {service}: summoning you to {dest} now - please accept the summon! The ride is {price}; please open a trade with {payto} when you land. | Drive/Chat.lua:79 | pending, sentence |  |  | glossary: ride, summon |
| Thanks for riding {service}! Please open a trade with {payto} and type {price}. | Drive/Chat.lua:80 | pending, sentence |  |  |  |
| {service}: saw you need a summon to {dest} - it's {price}, paid to {payto} by trade. Accept the invite and we'll bring you right over! | Drive/Chat.lua:81 | pending, sentence |  |  | glossary: summon |
| Thank you, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift. | Drive/Chat.lua:82 | pending, sentence |  |  |  |
| Thank you for the tip, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift. | Drive/Chat.lua:83 | pending, sentence |  |  | glossary: tip |
| {service}: summoning you to {dest} now - please accept the summon! The ride is free. | Drive/Chat.lua:368 | pending, sentence |  |  | glossary: ride, summon |
| einem von uns | Drive/Chat.lua:385 | pending, label |  |  |  |
| cualquiera de nosotros | Drive/Chat.lua:386 | pending, label |  |  |  |
| n'importe lequel d'entre nous | Drive/Chat.lua:387 | pending, sentence |  |  |  |
| l'un de nous | Drive/Chat.lua:388 | pending, label |  |  |  |
| qualquer um de nós | Drive/Chat.lua:391 | pending, label |  |  |  |
| Dan Rider | Drive/Chat.lua:643 (+1) | pending, label |  |  | glossary: rider |
| %s paid you instead of %s: it counts. | Drive/Trade.lua:321 | format | s s |  |  |
| %s paid %s: %s still due. | Drive/Trade.lua:326 | format | s s s |  |  |
| %s paid %s. | Drive/Trade.lua:328 (+1) | format | s s |  |  |
| %s gave you %s. | Drive/Trade.lua:332 | format | s s |  |  |
| Somebody | Drive/Trade.lua:332 | label |  |  |  |
| Paused: away | Drive/Service.lua:104 | label |  |  |  |
| Paused: in an instance | Drive/Service.lua:104 (+2) | label |  |  |  |
| Paused: on a flight | Drive/Service.lua:104 | label |  |  |  |
| Paused: crew not complete | Drive/Service.lua:105 | sentence |  |  | glossary: crew |
| Paused: not enough Soul Shards | Drive/Service.lua:105 (+1) | sentence |  |  | glossary: soul shard |
| Paused: you are dead | Drive/Service.lua:105 | label |  |  |  |
| Open needs 2 others in your group to click the portal: invite them from Crew. | Drive/Service.lua:115 (+1) | sentence |  |  | glossary: crew, group, portal |
| Waiting for %s to come back online: driving goes on by itself. | Drive/Service.lua:158 | format | s |  |  |
| Crew on call: invite %s when a rider is waiting. | Drive/Service.lua:282 (+2) | format | s |  | glossary: crew, rider |
| Clickers offline: log in %s to summon riders. | Drive/Service.lua:286 | format | s |  | glossary: rider, summon |
| All saved crew members are already in your group | Drive/Service.lua:319 | sentence |  |  | glossary: crew, group |
| No saved crew members to invite | Drive/Service.lua:319 | sentence |  |  | glossary: crew |
| In your group but not in your crew yet: %s. | Drive/Service.lua:592 | format | s |  | glossary: crew, group |
| Add to crew | Drive/Service.lua:593 | label |  |  | glossary: crew |
| They click the portal for you. A clicker never pays. | Drive/Service.lua:593 (+1) | sentence |  |  | glossary: portal |
| %s said no | Drive/Service.lua:596 | format | s |  |  |
| Invite my crew | Drive/Service.lua:629 (+3) | label |  |  | glossary: crew |
| Wuber's lowest fare is %s: your price is %s | Drive/Service.lua:738 (+1) | format | s s |  | glossary: fare |
| %s pressed Close, so you are closed too. | Drive/Service.lua:870 (+1) | format | s |  |  |
| %s pressed Open, so you are open too. | Drive/Service.lua:870 (+2) | format | s |  |  |
| Riders can't see you | Drive/Service.lua:1005 (+4) | label |  |  | glossary: rider |
| Riders see you as paused | Drive/Service.lua:1005 (+3) | label |  |  | glossary: rider |
| %s leads the group: only the leader can invite. Ask %s to make you leader. | Drive/Service.lua:1006 (+4) | format | s s |  | glossary: group |
| It's gone 4:20pm, it's WUBER HOUR! Click Advertise to share your %s summons. | Drive/Service.lua:1469 | format | s |  | glossary: summon |
| offline | Drive/Service.lua:1925 (+2) | label |  |  |  |
| in combat | Drive/Service.lua:1927 (+2) | label |  |  |  |
| is not a Warlock | Drive/Service.lua:1940 (+1) | label |  |  | glossary: warlock |
| does not know the summoning spell | Drive/Service.lua:1942 (+1) | sentence |  |  |  |
| has no Soul Shards | Drive/Service.lua:1944 (+1) | label |  |  | glossary: soul shard |
| summon on cooldown | Drive/Service.lua:1945 (+2) | label |  |  | glossary: summon |
| not linked yet | Drive/Service.lua:1950 (+1) | label |  |  |  |
| not in the group | Drive/Service.lua:1957 | label |  |  | glossary: group |
| its window is silent | Drive/Service.lua:1960 | label |  |  |  |
| Drain Soul a mob as it dies to make more. | Drive/Service.lua:2174 (+4) | sentence |  |  |  |
| %d Soul Shard left. | Drive/Service.lua:2175 | plural | d |  | glossary: soul shard |
| %d Soul Shards left. | Drive/Service.lua:2175 | plural | d |  | glossary: soul shard |
| Time to advertise in %s: click Advertise. | Drive/Service.lua:2337 | format | s |  |  |
| Time to advertise: click Advertise. | Drive/Service.lua:2338 | sentence |  |  |  |
| you are away | Drive/LineTest.lua:25 | label |  |  |  |
| you are in an instance | Drive/LineTest.lua:26 | label |  |  |  |
| you are on a flight | Drive/LineTest.lua:27 (+1) | label |  |  |  |
| you don't have enough Soul Shards | Drive/LineTest.lua:29 | sentence |  |  | glossary: soul shard |
| your crew is not complete | Drive/LineTest.lua:30 | sentence |  |  | glossary: crew |
| you are dead | Drive/LineTest.lua:31 (+1) | label |  |  |  |
| not clear enough | Drive/LineTest.lua:45 | label |  |  |  |
| seller word: %s | Drive/LineTest.lua:49 | format | s |  |  |
| advert phrase: %s | Drive/LineTest.lua:51 | format | s |  |  |
| word not understood: %s | Drive/LineTest.lua:53 | format | s |  |  |
| nothing typed | Drive/LineTest.lua:64 | label |  |  |  |
| you are not online as a driver | Drive/LineTest.lua:66 | sentence |  |  | glossary: driver |
| you do not read public chat | Drive/LineTest.lua:71 | sentence |  |  |  |
| paused: %s | Drive/LineTest.lua:72 | format | s |  |  |
| a game link, not a request | Drive/LineTest.lua:73 | sentence |  |  |  |
| a cancel; nothing is done by itself | Drive/LineTest.lua:82 | sentence |  |  |  |
| asks your price; waits for your click | Drive/LineTest.lua:83 | sentence |  |  |  |
| not a clear request; waits for your click | Drive/LineTest.lua:84 | sentence |  |  |  |
| a Wuber rider's request | Drive/LineTest.lua:86 | label |  |  | glossary: rider |
| a portal request for %s | Drive/LineTest.lua:100 | format | s |  | glossary: portal |
| offers %s, below %s | Drive/LineTest.lua:115 (+1) | format | s s |  |  |
| at their price, %s | Drive/LineTest.lua:117 | format | s |  |  |
| asks for another place; waits for your click | Drive/LineTest.lua:126 | sentence |  |  |  |
| clear request; Invite public chat riders is off | Drive/LineTest.lua:131 | sentence |  |  | glossary: rider |
| clear request; waits while %s | Drive/LineTest.lua:133 | format | s |  |  |
| clear request; you invite riders yourself | Drive/LineTest.lua:135 | sentence |  |  | glossary: rider |
| %s left without paying %s. Undo the block on the Drive tab. | Drive/Ready.lua:320 | format | s s |  |  |
| Ask %s if they paid. | Drive/Ready.lua:327 (+1) | format | s |  |  |
| %s left without paying %s. | Drive/Ready.lua:329 | format | s s |  |  |
| %s asked again: blocked for not paying. | Drive/Ready.lua:374 | format | s |  |  |
| Your old summoning addon is still on: it drives until you switch it off. | Drive/Ready.lua:393 | sentence |  |  |  |
| Another addon drives for Wuber now. | Drive/Ready.lua:394 | sentence |  |  |  |
| Leave this crew | Drive/Ready.lua:402 (+2) | label |  |  | glossary: crew |
| You're in %s's crew | Drive/Ready.lua:402 (+2) | format | s |  | glossary: crew |
| You stop helping this driver. | Drive/Ready.lua:403 | sentence |  |  | glossary: driver |
| In %s's crew: you click the portal. | Drive/Ready.lua:408 | format | s |  | glossary: crew, portal |
| Set up driving to run a summoning service with a Warlock friend. | Drive/Ready.lua:409 | sentence |  |  | glossary: warlock |
| Make %s leader | Drive/Ready.lua:413 | format | s |  |  |
| Make %s the leader: only the leader can invite. | Drive/Ready.lua:413 | format | s |  |  |
| Add | Drive/Ready.lua:421 (+5) | label |  |  |  |
| You need a Warlock | Drive/Ready.lua:421 (+3) | label |  |  | glossary: warlock |
| %s (no Wuber) | Drive/Ready.lua:441 | format | s |  |  |
| %s - not in your group | Drive/Ready.lua:445 | format | s |  | glossary: group |
| Summoners: %s. | Drive/Ready.lua:448 | format | s |  |  |
| Crew not set up yet: who summons with you? | Drive/Ready.lua:463 | sentence |  |  | glossary: crew, summon |
| Set up my crew | Drive/Ready.lua:463 (+2) | label |  |  | glossary: crew |
| Crew: all %s in your group. | Drive/Ready.lua:473 | format | s |  | glossary: crew, group |
| Crew: %s of %s in your group - invite them. | Drive/Ready.lua:474 | format | s s |  | glossary: crew, group |
| Hearing Wuber from all of them. | Drive/Ready.lua:482 | sentence |  |  |  |
| %s of %s have Wuber on | Drive/Ready.lua:483 | format | s s |  |  |
| %d clicker to go | Drive/Ready.lua:491 (+1) | plural | d |  |  |
| %d clickers to go | Drive/Ready.lua:491 (+1) | plural | d |  |  |
| Knows the summoning spell. | Drive/Ready.lua:505 | sentence |  |  |  |
| The summoning spell isn't known yet: a Warlock trainer teaches it at level 20. | Drive/Ready.lua:505 (+1) | sentence |  |  | glossary: level, warlock |
| The Soul Shard count can't be read. | Drive/Ready.lua:509 | sentence |  |  | glossary: soul shard |
| %d Soul Shard (one per summon). | Drive/Ready.lua:510 | plural | d |  | glossary: soul shard, summon |
| %d Soul Shards (one per summon). | Drive/Ready.lua:510 | plural | d |  | glossary: soul shard, summon |
| No Soul Shards: Drain Soul a mob as it dies to make one. | Drive/Ready.lua:511 | sentence |  |  | glossary: soul shard |
| %s (off) | Drive/Ready.lua:521 | format | s |  |  |
| %s - riders bring a clicker | Drive/Ready.lua:522 | format | s |  | glossary: rider |
| Stations: %s. | Drive/Ready.lua:525 | format | s |  | glossary: station |
| Nobody can summon now (%s %s). | Drive/Ready.lua:536 (+2) | format | s s |  | glossary: summon |
| %s summons first. The others help. | Drive/Ready.lua:544 | format | s |  | glossary: summon |
| %s %s: %s summons instead. | Drive/Ready.lua:546 | format | s s s |  | glossary: summon |
| I summon | Drive/Ready.lua:551 | label |  |  | glossary: summon |
| Whoever clicks first summons. | Drive/Ready.lua:551 (+3) | sentence |  |  | glossary: summon |
| You lead the group: this window invites riders. | Drive/Ready.lua:557 | sentence |  |  | glossary: group, rider |
| Another window leads and invites; this one helps. | Drive/Ready.lua:558 | sentence |  |  |  |
| Someone else | Drive/Ready.lua:561 | label |  |  |  |
| Whispers go out when you click the big button. | Drive/Ready.lua:567 (+1) | sentence |  |  | glossary: whisper |
| Whispers go in the chat box: Enter sends each one. | Drive/Ready.lua:568 | sentence |  |  | glossary: whisper |
| Whispers are off: riders are told nothing. | Drive/Ready.lua:569 | sentence |  |  | glossary: rider, whisper |
| Price and place | Drive/Ready.lua:611 (+3) | label |  |  |  |
| Open | Drive/Ready.lua:612 (+5) | label |  |  | a driver's status: open for bookings (adjective, not the verb) |
| First rider | Drive/Ready.lua:613 | label |  |  | glossary: rider |
| First fare | Drive/Ready.lua:614 | label |  |  | glossary: fare |
| Another addon now drives for Wuber: your driving is closed. | Drive/Ready.lua:631 | sentence |  |  |  |
| blocked by hand | Drive/Ready.lua:263 (+6) | pending, label |  |  |  |
| Make or join a raid first. | Drive/Raid.lua:71 | sentence |  |  | glossary: raid |
| You need lead or assist | Drive/Raid.lua:101 (+3) | label |  |  |  |
| Raid summons stopped: you're back to selling summons. | Drive/Raid.lua:149 | sentence |  |  | glossary: raid, summon |
| %s has %s: stop your summon. | Drive/Raid.lua:318 | format | s s |  | glossary: summon |
| Raid summons stopped: you left the raid. | Drive/Raid.lua:545 | sentence |  |  | glossary: raid, summon |
| Raid summons stopped: the driver left the group. | Drive/Raid.lua:560 | sentence |  |  | glossary: driver, group, raid, summon |
| Raid summons paused: you need lead or assist. | Drive/Raid.lua:576 | sentence |  |  | glossary: raid, summon |
| Nobody runs raid summons in your group. | Drive/Raid.lua:698 | sentence |  |  | glossary: group, raid, summon |
| %d auto-invite · %d wrong | Drive/Log.lua:996 | plural | d d |  |  |
| %d auto-invites · %d wrong | Drive/Log.lua:996 | plural | d d |  |  |
| last 7 days | Drive/Log.lua:1803 | label |  |  |  |
| %s per open hour | Drive/Log.lua:1808 (+1) | format | s |  |  |
| %s, this window: %d rides, %s in %.1f open hours%s; %d riders seen (%d for %s). | Drive/Log.lua:1809 | format | s d s f s d d s |  | glossary: ride, rider |
| The heatmap (gold per open hour, by weekday and hour) is in the Drive tab: Earnings. | Drive/Log.lua:1812 | sentence |  |  |  |
| Answer | Drive/Cast.lua:84 (+1) | label |  |  |  |
| Price for | Drive/Cast.lua:84 | label |  |  |  |
| Refuse | Drive/Cast.lua:84 | label |  |  |  |
| Remind | Drive/Cast.lua:84 (+1) | label |  |  |  |
| Thank | Drive/Cast.lua:84 (+1) | label |  |  |  |
| Ask | Drive/Cast.lua:85 | label |  |  |  |
| Greet | Drive/Cast.lua:85 | label |  |  |  |
| Say sorry to | Drive/Cast.lua:85 | label |  |  |  |
| Wuber tip for | Drive/Cast.lua:85 | label |  |  | glossary: tip |
| Tell | Drive/Cast.lua:86 (+3) | label |  |  |  |
| thanks | Drive/Cast.lua:87 | label |  |  |  |
| thanks for the tip | Drive/Cast.lua:87 | label |  |  | glossary: tip |
| the price | Drive/Cast.lua:87 (+1) | label |  |  |  |
| why not | Drive/Cast.lua:87 | label |  |  |  |
| a reminder to pay | Drive/Cast.lua:88 | label |  |  |  |
| the greeting | Drive/Cast.lua:88 | label |  |  |  |
| the rest is due | Drive/Cast.lua:88 | label |  |  |  |
| they're in a group | Drive/Cast.lua:88 | label |  |  | glossary: group |
| how to get Wuber | Drive/Cast.lua:89 | label |  |  |  |
| that you've moved | Drive/Cast.lua:89 | label |  |  |  |
| a question about where to go | Drive/Cast.lua:90 | sentence |  |  |  |
| how to pay by mail | Drive/Cast.lua:90 | label |  |  |  |
| Summoning the next rider, please click the portal! | Drive/Cast.lua:230 (+1) | format |  |  | glossary: portal, rider |
| Summoning %s, please click the portal! | Drive/Cast.lua:236 (+1) | format | s |  | glossary: portal |
| Summoning %s | Drive/Cast.lua:249 (+4) | format | s |  |  |
| %s said no to the summon. Nothing is owed. | Drive/Cast.lua:1199 | format | s |  | glossary: summon |
| Enum | Drive/Cast.lua:358 | pending, label |  |  |  |
| Pending | Drive/Cast.lua:371 | pending, label |  |  |  |
| not found in the group | Drive/Cast.lua:1000 | pending, label |  |  | glossary: group |
| already here | Drive/Cast.lua:1002 | pending, label |  |  |  |
| another station | Drive/Cast.lua:1004 | pending, label |  |  | glossary: station |
| place changed | Drive/Cast.lua:1006 | pending, label |  |  |  |
| wants another place | Drive/Cast.lua:1007 | pending, label |  |  |  |
| summon pending | Drive/Cast.lua:1023 (+1) | pending, label |  |  | glossary: summon |
| a summon is under way | Drive/Cast.lua:1024 (+1) | pending, label |  |  | glossary: summon |
| another Warlock casts | Drive/Cast.lua:1025 (+1) | pending, label |  |  | glossary: warlock |
| nobody listed | Drive/Cast.lua:1040 | pending, label |  |  |  |
| the crew leader has an older Wuber that takes one rider after the other | Drive/Cast.lua:2041 | pending, sentence |  |  | glossary: crew, rider |
| the crew leader's settings were not heard yet | Drive/Cast.lua:2041 | pending, sentence |  |  | glossary: crew |
| not a Warlock | Drive/Cast.lua:2053 | pending, label |  |  | glossary: warlock |
| this Warlock does not know the summoning spell | Drive/Cast.lua:2054 | pending, sentence |  |  | glossary: warlock |
| raid summons | Drive/Cast.lua:2055 (+2) | pending, label |  |  | glossary: raid, summon |
| no other Warlock in your crew | Drive/Cast.lua:2056 | pending, sentence |  |  | glossary: crew, warlock |
| this game takes one portal at a time | Drive/Cast.lua:2057 | pending, sentence |  |  | glossary: portal |
| it is another Warlock's turn | Drive/Cast.lua:2058 | pending, sentence |  |  | glossary: warlock |
| nothing stands in the way | Drive/Cast.lua:2058 | pending, sentence |  |  |  |
| not known | Drive/Cast.lua:2059 (+1) | pending, label |  |  |  |
| Crew clickers counted here: %d. Why click and not the next rider: %s. | Drive/Cast.lua:2060 | pending, format | d s |  | glossary: crew, rider |
| Cast beside another portal: %d went through, %d refused. | Drive/Cast.lua:2068 | pending, format | d d |  | glossary: portal |
| Two portals open at once: %d, both riders got a summon: %d. First one ended by the second: %d. | Drive/Cast.lua:2069 | pending, format | d d d |  | glossary: portal, rider, summon |
| Cast within 3 s of my last portal: %d, the rider before got it: %d. Cast over my own open portal: %d, that rider got it: %d. | Drive/Cast.lua:2070 | pending, format | d d d d |  | glossary: portal, rider |
| Summon box shown before my portal closed: %d of %d. | Drive/Cast.lua:2071 | pending, format | d d |  | glossary: portal, summon |
| Now: %s. The next rider meanwhile: %s. | Drive/Cast.lua:2072 | pending, format | s s |  | glossary: rider |
| one portal at a time | Drive/Cast.lua:2072 | pending, label |  |  | glossary: portal |
| two portals allowed | Drive/Cast.lua:2072 | pending, label |  |  | glossary: portal |
| %s summons %s | Drive/Plan.lua:42 (+1) | format | s s |  | glossary: summon |
| Your crew | Drive/Plan.lua:42 (+5) | label |  |  | glossary: crew |
| click the portal here when it opens | Drive/Plan.lua:43 (+1) | sentence |  |  | glossary: portal |
| Summon sent to %s | Drive/Plan.lua:45 (+2) | format | s |  | glossary: summon |
| no summon to send right now | Drive/Plan.lua:46 (+1) | sentence |  |  | glossary: summon |
| waiting for them to accept it | Drive/Plan.lua:46 (+2) | sentence |  |  |  |
| %s has a summon waiting | Drive/Plan.lua:48 | format | s |  | glossary: summon |
| no second summon while it is up: it would waste a Soul Shard | Drive/Plan.lua:49 | sentence |  |  | glossary: soul shard, summon |
| asked for %s | Drive/Plan.lua:56 (+3) | format | s |  |  |
| Wait here | Drive/Plan.lua:85 (+1) | label |  |  |  |
| click the portal when it opens | Drive/Plan.lua:85 (+4) | sentence |  |  | glossary: portal |
| Add rider | Drive/Plan.lua:97 (+2) | label |  |  | glossary: rider |
| came with %s? | Drive/Plan.lua:98 (+1) | format | s |  |  |
| puts %s in your queue | Drive/Plan.lua:99 | format | s |  |  |
| Waiting for %s's %s | Drive/Plan.lua:140 | format | s s |  |  |
| they open a trade with any of you and type the gold | Drive/Plan.lua:141 | sentence |  |  |  |
| Invited %s | Drive/Plan.lua:145 (+1) | format | s |  |  |
| waiting for them to join the group | Drive/Plan.lua:147 | sentence |  |  | glossary: group |
| %s waiting: nobody new is invited until you are back | Drive/Plan.lua:161 | format | s |  |  |
| Paused · %s waiting | Drive/Plan.lua:164 (+2) | format | s |  |  |
| Click here to take riders again | Drive/Plan.lua:165 (+1) | sentence |  |  | glossary: rider |
| %s asked for a summon | Drive/Plan.lua:168 (+2) | format | s |  | glossary: summon |
| %s is in the queue | Drive/Plan.lua:168 (+1) | format | s |  |  |
| click a name in the list to invite | Drive/Plan.lua:174 | sentence |  |  |  |
| the group leader invites | Drive/Plan.lua:175 | label |  |  | glossary: group |
| the game refuses addon invites | Drive/Plan.lua:176 | sentence |  |  |  |
| you invite riders yourself | Drive/Plan.lua:176 | sentence |  |  | glossary: rider |
| the invite goes out as soon as there is room | Drive/Plan.lua:178 | sentence |  |  |  |
| nobody new is invited until you are back | Drive/Plan.lua:184 | sentence |  |  |  |
| %s is in the group | Drive/Plan.lua:193 (+3) | format | s |  | glossary: group |
| they are offline | Drive/Plan.lua:195 | label |  |  |  |
| they are already here - no summon needed | Drive/Plan.lua:196 | sentence |  |  | glossary: summon |
| they are dead: no summon can reach them | Drive/Plan.lua:197 | sentence |  |  | glossary: summon |
| they asked for another place | Drive/Plan.lua:199 | sentence |  |  |  |
| taken off the list: right-click their portrait to remove them | Drive/Plan.lua:206 | sentence |  |  |  |
| Open · waiting for riders | Drive/Plan.lua:220 (+2) | sentence |  |  | glossary: rider |
| %s to %s · whisper word: %s | Drive/Plan.lua:223 | format | s s s |  | glossary: whisper |
| %s to %s | Drive/Plan.lua:225 (+2) | format | s s |  |  |
| owes %s | Drive/Plan.lua:282 (+6) | format | s |  |  |
| Waiting for %s to accept | Drive/Plan.lua:293 (+1) | format | s |  |  |
| Accept %s from %s | Drive/Plan.lua:303 | format | s s |  |  |
| accepts the trade: %s from %s | Drive/Plan.lua:304 | format | s s |  |  |
| click: accepts the trade | Drive/Plan.lua:310 | label |  |  |  |
| %s is in the trade window | Drive/Plan.lua:317 | format | s |  |  |
| %s is trading | Drive/Plan.lua:320 (+1) | format | s |  |  |
| you put something in - accept by hand | Drive/Plan.lua:320 | sentence |  |  |  |
| %s is due - accept by hand if that is fine | Drive/Plan.lua:326 | format | s |  |  |
| accept by hand if that is fine | Drive/Plan.lua:326 | sentence |  |  |  |
| waiting for %s | Drive/Plan.lua:328 | format | s |  |  |
| whispers %s the greeting, targets %s and casts the summon | Drive/Plan.lua:455 | format | s s |  | glossary: summon, whisper |
| targets %s and casts the summon | Drive/Plan.lua:456 (+1) | format | s |  | glossary: summon |
| Ask %s to summon %s | Drive/Plan.lua:484 | format | s s |  | glossary: summon |
| whispers %s the greeting, asks %s in raid chat to summon %s | Drive/Plan.lua:487 | format | s s s |  | glossary: raid, summon, whisper |
| whispers %s the greeting, asks %s in party chat to summon %s | Drive/Plan.lua:488 | format | s s s |  | glossary: party, summon, whisper |
| asks %s in raid chat to summon %s | Drive/Plan.lua:490 | format | s s |  | glossary: raid, summon |
| asks %s in party chat to summon %s | Drive/Plan.lua:491 | format | s s |  | glossary: party, summon |
| %s %s (chat box) | Drive/Plan.lua:497 (+1) | format | s s |  |  |
| puts %s for %s into the chat box | Drive/Plan.lua:498 (+1) | format | s s |  |  |
| Tell %s | Drive/Plan.lua:549 | format | s |  |  |
| whispers %s that the summon is coming | Drive/Plan.lua:550 | format | s |  | glossary: summon, whisper |
| whispers %s the summon is coming, asks the raid to click, targets %s and casts the summon | Drive/Plan.lua:615 | format | s s |  | glossary: raid, summon, whisper |
| whispers %s the summon is coming, targets %s and casts the summon | Drive/Plan.lua:616 | format | s s |  | glossary: summon, whisper |
| asks the raid to click, targets %s and casts the summon | Drive/Plan.lua:617 | format | s |  | glossary: raid, summon |
| not enough mana for the summon | Drive/Plan.lua:634 | sentence |  |  | glossary: summon |
| clickers near: %d of the 2 you need | Drive/Plan.lua:635 | format | d |  |  |
| stand still to cast | Drive/Plan.lua:636 | label |  |  |  |
| click: dismounts, targets and casts | Drive/Plan.lua:637 | sentence |  |  |  |
| Summon %s | Drive/Plan.lua:647 (+3) | format | s |  | glossary: summon |
| click: calls the clickers, targets and casts | Drive/Plan.lua:650 | sentence |  |  |  |
| click: targets and casts | Drive/Plan.lua:650 (+1) | label |  |  |  |
| %s shards | Drive/Plan.lua:651 (+1) | format | s |  |  |
| a moment - making sure no other summoner takes them | Drive/Plan.lua:655 (+1) | sentence |  |  |  |
| the raid clicks the portal | Drive/Plan.lua:659 | sentence |  |  | glossary: portal, raid |
| CLICK THE PORTAL | Drive/Plan.lua:662 (+1) | label |  |  | glossary: portal |
| a Warlock | Drive/Plan.lua:663 | label |  |  | glossary: warlock |
| right-click the portal (%s summons %s) | Drive/Plan.lua:663 | format | s s |  | glossary: portal, summon |
| Click here to summon again | Drive/Plan.lua:666 | sentence |  |  | glossary: summon |
| No Soul Shards on this Warlock | Drive/Plan.lua:670 (+2) | sentence |  |  | glossary: soul shard, warlock |
| the other summoners take the raiders | Drive/Plan.lua:670 | sentence |  |  |  |
| You need a Soul Shard | Drive/Plan.lua:672 (+1) | label |  |  | glossary: soul shard |
| %s isn't in test mode: a real summon needs Soul Shards | Drive/Plan.lua:674 (+1) | format | s |  | glossary: soul shard, summon |
| %d raider wants a summon | Drive/Plan.lua:680 | plural | d |  | glossary: summon |
| %d raiders want a summon | Drive/Plan.lua:680 | plural | d |  | glossary: summon |
| your summoners take them in turn | Drive/Plan.lua:681 | sentence |  |  |  |
| Raid summons - nobody waiting | Drive/Plan.lua:688 | sentence |  |  | glossary: raid, summon |
| raiders say 123 in raid chat to ask | Drive/Plan.lua:689 | sentence |  |  | glossary: raid |
| click: makes %s the group leader, so riders get their invites | Drive/Plan.lua:702 | format | s |  | glossary: group, rider |
| makes %s the group leader (only the leader can invite riders) | Drive/Plan.lua:703 | format | s |  | glossary: group, rider |
| only 1 clicker from your crew is here, two are needed | Drive/Plan.lua:711 | format |  |  | glossary: crew |
| no clicker from your crew is here, two are needed | Drive/Plan.lua:712 | format |  |  | glossary: crew |
| you are not ticked under %s | Drive/Plan.lua:713 | format | s |  |  |
| no Soul Shards on this Warlock | Drive/Plan.lua:714 | format |  |  | glossary: soul shard, warlock |
| your summon is on cooldown | Drive/Plan.lua:715 | format |  |  | glossary: summon |
| your crew clicks the portal | Drive/Plan.lua:746 (+1) | sentence |  |  | glossary: crew, portal |
| your crew | Drive/Plan.lua:752 | label |  |  | glossary: crew |
| right-click the portal (%s is casting) | Drive/Plan.lua:753 | format | s |  | glossary: portal |
| %s · also %s | Drive/Plan.lua:759 | format | s s |  |  |
| click: tells the price, targets and casts, then Enter sends the price | Drive/Plan.lua:765 | sentence |  |  |  |
| click: tells the price, targets and casts | Drive/Plan.lua:766 | sentence |  |  |  |
| click: targets and casts, then Enter sends the price | Drive/Plan.lua:767 | sentence |  |  |  |
| click, then press Enter to send it | Drive/Plan.lua:777 | sentence |  |  |  |
| summon %s from another window | Drive/Plan.lua:793 | format | s |  | glossary: summon |
| No summoning spell on this Warlock | Drive/Plan.lua:800 (+2) | sentence |  |  | glossary: warlock |
| %s's turn: %s | Drive/Plan.lua:805 | format | s s |  |  |
| Your Warlock | Drive/Plan.lua:811 | label |  |  | glossary: warlock |
| asked in chat - click the portal when it opens | Drive/Plan.lua:812 | sentence |  |  | glossary: portal |
| Closed | Drive/Plan.lua:846 (+5) | label |  |  | a driver's status: not taking bookings |
| %s is driving | Drive/Plan.lua:847 | format | s |  |  |
| another addon | Drive/Plan.lua:847 (+3) | label |  |  |  |
| Raid summons stopped | Drive/Plan.lua:860 | label |  |  | glossary: raid, summon |
| Click here to start raid summons | Drive/Plan.lua:862 | sentence |  |  | glossary: raid, summon |
| Click here to start taking riders | Drive/Plan.lua:862 | sentence |  |  | glossary: rider |
| your driver is closed right now | Drive/Plan.lua:863 | sentence |  |  | glossary: driver |
| %s's crew | Drive/Plan.lua:866 (+1) | format | s |  | glossary: crew |
| Oops: remove %s | Drive/Plan.lua:930 | format | s |  |  |
| says sorry to %s and takes them out of the group | Drive/Plan.lua:931 | format | s |  | glossary: group |
| whispers %s %s | Drive/Plan.lua:946 | format | s s |  | glossary: whisper |
| Remove %s | Drive/Plan.lua:999 (+2) | format | s |  |  |
| takes %s out of the group | Drive/Plan.lua:1000 (+2) | format | s |  | glossary: group |
| Make room: %s | Drive/Plan.lua:1033 | format | s |  |  |
| takes %s out of the group to make room | Drive/Plan.lua:1034 | format | s |  | glossary: group |
| another line went to them under %s seconds ago | Drive/AutoLines.lua:152 | pending, format | s |  |  |
| the same line went to them under 10 minutes ago | Drive/AutoLines.lua:153 (+1) | pending, sentence |  |  |  |
| %s lines went by themselves in the last minute | Drive/AutoLines.lua:156 | pending, format | s |  |  |
| another line went by itself under %s seconds ago | Drive/AutoLines.lua:160 | pending, format | s |  |  |
| did not ask you by the app or a whisper | Drive/AutoLines.lua:167 | pending, sentence |  |  | glossary: whisper |
| their whisper was not a clear request | Drive/AutoLines.lua:172 | pending, sentence |  |  | glossary: whisper |
| invited from public chat | Drive/AutoLines.lua:174 | pending, label |  |  |  |
| a crew member | Drive/AutoLines.lua:202 | pending, label |  |  | glossary: crew |
| no such line | Drive/AutoLines.lua:227 | pending, label |  |  |  |
| switched off | Drive/AutoLines.lua:228 | pending, label |  |  |  |
| no rider | Drive/AutoLines.lua:229 | pending, label |  |  | glossary: rider |
| whispers are off | Drive/AutoLines.lua:233 | pending, label |  |  | glossary: whisper |
| in a raid | Drive/AutoLines.lua:236 | pending, label |  |  | glossary: raid |
| no name | Drive/AutoLines.lua:240 (+1) | pending, label |  |  |  |
| not on your list | Drive/AutoLines.lua:241 | pending, label |  |  |  |
| a lead, not a rider | Drive/AutoLines.lua:242 | pending, label |  |  | glossary: rider |
| not waiting in your line | Drive/AutoLines.lua:244 | pending, label |  |  |  |
| not a rider in your group | Drive/AutoLines.lua:246 | pending, sentence |  |  | glossary: group, rider |
| already in your group | Drive/AutoLines.lua:253 | pending, label |  |  | glossary: group |
| pay reminders are off | Drive/AutoLines.lua:260 | pending, label |  |  |  |
| not landed yet | Drive/AutoLines.lua:261 | pending, label |  |  |  |
| already reminded on this ride | Drive/AutoLines.lua:262 | pending, sentence |  |  | glossary: ride |
| has the app: their own screen shows their place | Drive/AutoLines.lua:264 | pending, sentence |  |  |  |
| not first in your line | Drive/AutoLines.lua:270 | pending, label |  |  |  |
| in your line under %s seconds | Drive/AutoLines.lua:271 | pending, format | s |  |  |
| already told on this ride | Drive/AutoLines.lua:272 | pending, sentence |  |  | glossary: ride |
| already greeted | Drive/AutoLines.lua:276 | pending, label |  |  |  |
| no words to send | Drive/AutoLines.lua:295 | pending, label |  |  |  |
| You need two others in your group to click the portal before you can open. | Drive/Button.lua:937 (+1) | sentence |  |  | glossary: group, portal |
| Paused during combat | Drive/Button.lua:1331 (+2) | label |  |  |  |
| the button works again after the fight | Drive/Button.lua:1331 (+3) | sentence |  |  |  |
| A click %s. | Drive/Button.lua:1568 | format | s |  |  |
| A click presses Trade in the trade window. | Drive/Button.lua:1570 | sentence |  |  |  |
| Nothing to click right now: the button says what comes next. | Drive/Button.lua:1572 | sentence |  |  |  |
| Shift-drag moves it when it floats. | Drive/Button.lua:1575 | sentence |  |  |  |
| Your key %s clicks it too. | Drive/Button.lua:1575 | format | s |  |  |
| /cast the summoning spell | Drive/Button.lua:1579 | sentence |  |  |  |
| Wuber driving | Drive/Button.lua:1583 | label |  |  |  |
| Does what it says: one click, one step. | Drive/Button.lua:1743 | sentence |  |  |  |
| The big button | Drive/Button.lua:1743 (+1) | label |  |  |  |
| %s is off the raid's summon list. | Drive/Button.lua:1822 | format | s |  | glossary: raid, summon |
| %s is skipped and blocked. | Drive/Button.lua:1828 | format | s |  |  |
| %s is skipped. They are still in the group: right-click their portrait to remove them. | Drive/Button.lua:1831 | format | s |  | glossary: group |
| %s is skipped. | Drive/Button.lua:1832 | format | s |  |  |
| secure attribute | Drive/Button.lua:1244 | pending, label |  |  |  |
| Regular | Drive/Button.lua:1601 | pending, label |  |  |  |
| skipped and blocked by hand | Drive/Button.lua:1827 | pending, sentence |  |  |  |
| off screen | Drive/Button.lua:1864 | pending, label |  |  |  |
| under the window | Drive/Button.lua:1868 (+1) | pending, label |  |  |  |
| chat moved | Drive/Button.lua:1876 | pending, label |  |  |  |
| %s cancelled on Wuber, but the summon has begun. | Drive/Net.lua:1187 | format | s |  | glossary: summon |
| %s cancelled their Wuber ride. | Drive/Net.lua:1192 | format | s |  | glossary: ride |
| %2$s rated the ride %1$d star. | Drive/Net.lua:1214 | plural | 2$s 1$d |  | glossary: ride |
| %2$s rated the ride %1$d stars. | Drive/Net.lua:1214 | plural | 2$s 1$d |  | glossary: ride |
| Another addon | Drive/Net.lua:1378 | label |  |  |  |
| %s drives for you now: Wuber's own driving is off. | Drive/Net.lua:1379 | format | s |  |  |
| drive beacon | Drive/Net.lua:1231 | pending, label |  |  |  |
| drive request | Drive/Net.lua:1232 | pending, label |  |  |  |
| drive request again | Drive/Net.lua:1233 | pending, label |  |  |  |
| drive cancel | Drive/Net.lua:1234 | pending, label |  |  |  |
| drive rating | Drive/Net.lua:1235 | pending, label |  |  |  |
| whisper from %s | Drive/Bell.lua:380 | format | s |  | glossary: whisper |
| SUPERNOVA burned out. You're BLAZING: %d more tipped rides to light it again. | Drive/Bell.lua:428 | format | d |  | glossary: ride |
| alert character: %s is not online - quiet for %s s. | Drive/Bell.lua:521 | format | s s |  |  |
| alert character: ignored %s (%s). | Drive/Bell.lua:545 | format | s s |  |  |
| alert character: this window flashes for %s (%s). | Drive/Bell.lua:613 | format | s s |  |  |
| not one of your crew - Settings > Driving > Alert character > Forget, then Test from a crew window, trusts a new crew | Drive/Bell.lua:628 | sentence |  |  | glossary: crew |
| No | Drive/Bell.lua:665 | label |  |  |  |
| Wuber - click to dismiss | Drive/Bell.lua:889 | label |  |  |  |
| Alert | Drive/Bell.lua:891 | label |  |  |  |
| Click to hide this banner. The alert count stays until you click it. | Drive/Bell.lua:891 | sentence |  |  |  |
| Click to clear the alert count and close this box. | Drive/Bell.lua:915 | sentence |  |  |  |
| Swap to %s | Drive/Bell.lua:956 | format | s |  |  |
| Swap to your crew | Drive/Bell.lua:956 | label |  |  | glossary: crew |
| alert | Drive/Bell.lua:968 | label |  |  |  |
| not ready | Drive/Bell.lua:991 | label |  |  |  |
| no such name | Drive/Bell.lua:1000 | label |  |  |  |
| %s is in your crew - the alert character is a character on another account | Drive/Bell.lua:1002 | format | s |  | glossary: crew |
| no alert character set | Drive/Bell.lua:1015 | label |  |  |  |
| Test - the alert works | Drive/Bell.lua:1017 | label |  |  |  |
| can't reach %s right now (offline, or the game refused it) | Drive/Bell.lua:1020 (+1) | format | s |  |  |
| No player named '%s' is currently playing. | Drive/Bell.lua:508 | pending, format | s |  |  |
| Wuber Pioneer claim 1 | Drive/Rank.lua:290 | pending, label |  |  |  |
| You're SUPERNOVA: %d min on the road. Each tipped ride adds %d. | Drive/Glow.lua:273 | format | d d |  | glossary: ride |
| 1 more tipped ride to %s | Drive/Glow.lua:276 | format | s |  | glossary: ride |
| %d more tipped rides to %s | Drive/Glow.lua:277 | format | d s |  | glossary: ride |
| You're %s: %s | Drive/Glow.lua:286 | format | s s |  |  |
| Role | Drive/Glow.lua:78 | pending, label |  |  |  |
| Selling | Drive/Glow.lua:82 | pending, label |  |  |  |
| Find | Drive/Glow.lua:101 | pending, label |  |  |  |
| %s paid before the gift reached them, so it was not given. | Drive/Book.lua:681 | format | s |  |  |
| %s gave you %s, though the ride was a gift. | Drive/Book.lua:693 | format | s s |  | glossary: ride |
| Guildie: free with Wuber | Drive/Book.lua:809 | label |  |  |  |
| Guildie: on the house | Drive/Book.lua:864 (+1) | label |  |  |  |
| Send %s to %s by mail, subject %s. | Drive/Mail.lua:122 | format | s s s |  |  |
| Still owe the fare? | Drive/Mail.lua:135 | sentence |  |  | glossary: fare |
| Mail seen: %s from %s, %s. | Drive/Mail.lua:213 | format | s s s |  |  |
| Mail seen: %s from %s. | Drive/Mail.lua:214 | format | s s |  |  |
| abused Scroll of Liminal Passage | Drive/ScrollHop.lua:116 | format |  |  |  |
| no item api | Drive/ScrollHop.lua:161 | pending, label |  |  | glossary: item |
| no scroll | Drive/ScrollHop.lua:164 | pending, label |  |  |  |
| casting scroll | Drive/ScrollHop.lua:233 (+1) | pending, label |  |  |  |
| hopped with a scroll | Drive/ScrollHop.lua:275 (+1) | pending, label |  |  |  |
| this Mage arrived without a summon | Drive/ScrollHop.lua:305 | pending, sentence |  |  | glossary: mage, summon |
| driver not resting | Drive/ScrollHop.lua:352 | pending, label |  |  | glossary: driver |
| not mage | Drive/ScrollHop.lua:355 (+1) | pending, label |  |  | glossary: mage |
| mage not resting | Drive/ScrollHop.lua:356 | pending, label |  |  | glossary: mage |
| bad name | Drive/ScrollHop.lua:369 | pending, label |  |  |  |
| no customer | Drive/ScrollHop.lua:393 | pending, label |  |  |  |
| not resting | Drive/ScrollHop.lua:414 | pending, label |  |  |  |
| no net | Drive/ScrollHop.lua:417 | pending, label |  |  |  |
| bad driver | Drive/ScrollHop.lua:419 | pending, label |  |  | glossary: driver |
| rate limit | Drive/ScrollHop.lua:422 | pending, label |  |  |  |
| bad fee | Drive/ScrollHop.lua:428 | pending, label |  |  |  |
| send failed | Drive/ScrollHop.lua:432 | pending, label |  |  |  |
| Removing riders after their ride | Drive/Commands.lua:87 | sentence |  |  | glossary: ride, rider |
| Inviting riders in the public chat channels you read who name your place | Drive/Commands.lua:90 | sentence |  |  | glossary: rider |
| Blocking riders who leave without paying | Drive/Commands.lua:91 | sentence |  |  | glossary: rider |
| Telling blocked players why | Drive/Commands.lua:92 | sentence |  |  |  |
| Inviting riders who whisper you or ask in the app | Drive/Commands.lua:96 | sentence |  |  | glossary: rider, whisper |
| Counting a smaller payment as paid | Drive/Commands.lua:97 | sentence |  |  |  |
| Pausing you when you are away | Drive/Commands.lua:101 | sentence |  |  |  |
| Driving commands (everything is also in the Drive tab and Settings): | Drive/Commands.lua:111 | sentence |  |  |  |
| %s / %s, %s, %s, %s, %s (or %s), %s, %s | Drive/Commands.lua:112 | format | s s s s s s s s s |  |  |
| %s, %s, %s, %s, %s, %s (%s, %s or %s), %s, %s | Drive/Commands.lua:115 | format | s s s s s s s s s s s |  |  |
| %s / %s (raid summons or selling), %s (who casts, in order; %s), %s (%s) | Drive/Commands.lua:118 | format | s s s s s s |  | glossary: raid, summon |
| Someone who joins your group while you are open and leading becomes a rider (joined). %s invites a player yourself. | Drive/Commands.lua:119 | format | s |  | glossary: group, rider |
| Switches, each with %s or %s: %s. | Drive/Commands.lua:123 | format | s s s |  |  |
| Closed. Nobody is invited or asked to pay. | Drive/Commands.lua:135 (+1) | sentence |  |  |  |
| Can't open right now. | Drive/Commands.lua:144 | sentence |  |  |  |
| Can't close right now. | Drive/Commands.lua:145 | sentence |  |  |  |
| Open: raid summons. Raiders who say 123 in raid chat are summoned at no charge. | Drive/Commands.lua:149 | sentence |  |  | glossary: raid, summon |
| Open: %s to %s. Riders whisper "%s". | Drive/Commands.lua:151 | format | s s s |  | glossary: rider, whisper |
| Only %s can pause or resume: you click the portal. | Drive/Commands.lua:166 | format | s |  | glossary: portal |
| your crew's Warlock | Drive/Commands.lua:166 | label |  |  | glossary: crew, warlock |
| Paused: nobody is summoned until you resume. | Drive/Commands.lua:174 | sentence |  |  |  |
| Paused: nobody new is invited. Riders already with you carry on. | Drive/Commands.lua:174 | sentence |  |  | glossary: rider |
| Resumed. | Drive/Commands.lua:175 (+1) | sentence |  |  |  |
| Your price is %s. Change it like this: %s | Drive/Commands.lua:186 | format | s s |  |  |
| Wuber's lowest fare is %s, so that's your price. | Drive/Commands.lua:190 | format | s |  | glossary: fare |
| Price: %s (riders already in the group keep the price they were told). | Drive/Commands.lua:197 | format | s |  | glossary: group, rider |
| You summon to %s (where you stand). | Drive/Commands.lua:203 | format | s |  | glossary: summon |
| You summon to %s. | Drive/Commands.lua:203 (+2) | format | s |  | glossary: summon |
| Your crew is cleared. | Drive/Commands.lua:219 | sentence |  |  | glossary: crew |
| You left the crew. | Drive/Commands.lua:222 | sentence |  |  | glossary: crew |
| The crew wizard isn't loaded. | Drive/Commands.lua:226 | sentence |  |  | glossary: crew |
| Timed adverts are off. Advertise still posts to the first channel joined. | Drive/Commands.lua:233 | sentence |  |  |  |
| Adverts go to: %s, in turn. | Drive/Commands.lua:235 | format | s |  |  |
| Your next advert can go in %s min. | Drive/Commands.lua:254 | format | s |  |  |
| Join Trade or LookingForGroup first. | Drive/Commands.lua:258 | sentence |  |  |  |
| Your advert line was refused by the spam filter: change it in Messages. | Drive/Commands.lua:260 | sentence |  |  |  |
| There's no advert to post. | Drive/Commands.lua:262 | sentence |  |  |  |
| Your advert is in the chat box: press Enter to post it. | Drive/Commands.lua:268 | sentence |  |  |  |
| Advert reminder every %s minutes while open. | Drive/Commands.lua:276 | format | s |  |  |
| No advert reminder. | Drive/Commands.lua:276 | sentence |  |  |  |
| You summon first. The next Warlock takes over when you can't. | Drive/Commands.lua:295 | sentence |  |  | glossary: summon, warlock |
| %s summons first. The next Warlock takes over when they can't. | Drive/Commands.lua:297 | format | s |  | glossary: summon, warlock |
| No Soul Shard warning. | Drive/Commands.lua:305 | sentence |  |  | glossary: soul shard |
| Warning at %s Soul Shards. | Drive/Commands.lua:305 | format | s |  | glossary: soul shard |
| The big button is on %s. %s removes it. | Drive/Commands.lua:311 | format | s s |  |  |
| No key is set. Example: %s | Drive/Commands.lua:312 | format | s |  |  |
| Key removed. | Drive/Commands.lua:317 | sentence |  |  |  |
| Escape can't be the big button's key. The key was removed. | Drive/Commands.lua:321 | sentence |  |  |  |
| The big button is on %s after this fight. | Drive/Commands.lua:324 | format | s |  |  |
| The big button is on %s. | Drive/Commands.lua:324 | format | s |  |  |
| %s puts a player on the list and invites them. | Drive/Commands.lua:330 | format | s |  |  |
| Open first. | Drive/Commands.lua:334 (+1) | sentence |  |  |  |
| %s can't be added to the list right now. | Drive/Commands.lua:339 | format | s |  |  |
| %s is on the list. | Drive/Commands.lua:339 | format | s |  |  |
| Nobody called "%s" is on the list. | Drive/Commands.lua:345 (+1) | format | s |  |  |
| %s is off the list. | Drive/Commands.lua:349 | format | s |  |  |
| %s is marked as paid. | Drive/Commands.lua:365 | format | s |  |  |
| %s can't be blocked (in your crew?). | Drive/Commands.lua:378 | format | s |  | glossary: crew |
| %s won't be served again, in every crew window. | Drive/Commands.lua:378 | format | s |  | glossary: crew |
| %s is served again. | Drive/Commands.lua:388 | format | s |  |  |
| %s wasn't blocked. | Drive/Commands.lua:388 | format | s |  |  |
| %s blocked. | Drive/Commands.lua:394 | format | s |  |  |
| Wuber can't whisper by itself on this game: whispers go by the button (macro) or the chat box. | Drive/Commands.lua:402 | sentence |  |  | glossary: whisper |
| Whispers go by %s (setting: %s). Choose %s, %s, %s or %s. | Drive/Commands.lua:406 | format | s s s s s s |  | glossary: whisper |
| Whispers: %s. | Drive/Commands.lua:412 | format | s |  | glossary: whisper |
| Choose %s, %s or %s. | Drive/Commands.lua:422 | format | s s s |  |  |
| The group grows to %s at most (your crew included). | Drive/Commands.lua:434 | format | s |  | glossary: crew, group |
| Largest group: %s. | Drive/Commands.lua:439 | format | s |  | glossary: group |
| %s (yours): %s | Drive/Commands.lua:446 | format | s s |  |  |
| Placeholders: %s | Drive/Commands.lua:448 | format | s |  |  |
| %s - the kinds: %s | Drive/Commands.lua:455 | format | s s |  |  |
| Now reads: %s | Drive/Commands.lua:461 | format | s |  |  |
| Not saved: %s. | Drive/Commands.lua:468 | format | s |  |  |
| %s now reads: %s | Drive/Commands.lua:472 | format | s s |  |  |
| That is cut off at %s characters: make it shorter. | Drive/Commands.lua:473 | format | s |  |  |
| A whisper with one of these words is a request: %s | Drive/Commands.lua:479 | format | s |  | glossary: whisper |
| Request words: %s (the first one is named in your messages). | Drive/Commands.lua:487 | format | s |  |  |
| That name isn't allowed (%s). | Drive/Commands.lua:494 | format | s |  |  |
| That name isn't allowed. | Drive/Commands.lua:494 | sentence |  |  |  |
| Your service is called %s. | Drive/Commands.lua:498 | format | s |  |  |
| "%s" isn't in this spellbook. | Drive/Commands.lua:509 | format | s |  |  |
| The button casts "%s", which isn't in this spellbook. | Drive/Commands.lua:511 | format | s |  |  |
| The button casts "%s". | Drive/Commands.lua:511 | format | s |  |  |
| The button casts the summoning spell. | Drive/Commands.lua:512 | sentence |  |  |  |
| The button casts the summoning spell, which isn't in this spellbook. | Drive/Commands.lua:513 | sentence |  |  |  |
| No alert character. %s | Drive/Commands.lua:528 | format | s |  |  |
| Your alert character is %s. | Drive/Commands.lua:528 (+1) | format | s |  |  |
| No alert character. | Drive/Commands.lua:531 | sentence |  |  |  |
| This window forgot the crews it alerted for. | Drive/Commands.lua:537 | sentence |  |  | glossary: crew |
| Counts reset. | Drive/Commands.lua:547 (+1) | sentence |  |  |  |
| This session: %s rides, %s. | Drive/Commands.lua:552 | format | s s |  | glossary: ride |
| Ever, on this account: %s rides, %s. | Drive/Commands.lua:555 | format | s s |  | glossary: ride |
| Raiders summoned tonight: %s. | Drive/Commands.lua:558 | format | s |  |  |
| This version can't switch modes. | Drive/Commands.lua:564 | sentence |  |  |  |
| Can't switch: %s. | Drive/Commands.lua:569 | format | s |  |  |
| not now | Drive/Commands.lua:569 (+3) | label |  |  |  |
| Raid summons: raiders who say 123 in raid chat are summoned at no charge. Not yet: %s. | Drive/Commands.lua:574 | format | s |  | glossary: raid, summon |
| Raid summons: raiders who say 123 in raid chat are summoned at no charge. | Drive/Commands.lua:575 (+1) | sentence |  |  | glossary: raid, summon |
| Selling summons. | Drive/Commands.lua:577 | sentence |  |  | glossary: summon |
| %s (no Wuber: your button asks them in chat) | Drive/Commands.lua:617 | format | s |  |  |
| Summoners, in order: %s. | Drive/Commands.lua:619 | format | s |  |  |
| No summoner chosen: pick a Warlock friend in the crew wizard. | Drive/Commands.lua:620 | sentence |  |  | glossary: crew, warlock |
| You summon (no summoners chosen). | Drive/Commands.lua:620 | sentence |  |  | glossary: summon |
| %s: %d summoner(s), %d clicker(s) - switched off | Drive/Commands.lua:634 | format | s d d |  |  |
| %s: %d summoner(s), %d clicker(s) | Drive/Commands.lua:636 | format | s d d |  |  |
| Everything the game refused before is tried again. | Drive/Commands.lua:645 | sentence |  |  |  |
| Raid summons running, paused. | Drive/Commands.lua:653 | sentence |  |  | glossary: raid, summon |
| Raid summons running. | Drive/Commands.lua:653 | sentence |  |  | glossary: raid, summon |
| Raid summons stopped, paused. | Drive/Commands.lua:654 | sentence |  |  | glossary: raid, summon |
| Raid summons stopped. | Drive/Commands.lua:654 | sentence |  |  | glossary: raid, summon |
| Driving open: %s to %s, paused. | Drive/Commands.lua:658 | format | s s |  |  |
| Driving open: %s to %s. | Drive/Commands.lua:658 | format | s s |  |  |
| Driving closed, paused. | Drive/Commands.lua:659 | sentence |  |  |  |
| Driving closed. | Drive/Commands.lua:659 | sentence |  |  |  |
| Crew messages: %s sent, %s refused, %s heard. | Drive/Commands.lua:665 | format | s s s |  | glossary: crew |
| Whispers go by %s; seen leaving %s, not seen %s. | Drive/Commands.lua:667 | format | s s s |  | glossary: whisper |
| The big button is shown. | Drive/Commands.lua:673 | sentence |  |  |  |
| The big button is hidden. %s brings it back. | Drive/Commands.lua:677 | format | s |  |  |
| The big button stays where it is. | Drive/Commands.lua:681 | sentence |  |  |  |
| Shift-drag the big button to move it. | Drive/Commands.lua:685 | sentence |  |  |  |
| The big button is back in the middle. | Drive/Commands.lua:689 | sentence |  |  |  |
| The big button fits the window: %s%% here. | Drive/Commands.lua:696 | format | s |  |  |
| The big button is at %s%%. Try %s (0.5 to 3) or %s. | Drive/Commands.lua:701 | format | s s s |  |  |
| The big button can be 0.5 to 3 (or 50 to 300 percent), or %s. It stays at %s%%. | Drive/Commands.lua:706 | format | s s |  |  |
| Big button size: %s%%. | Drive/Commands.lua:710 | format | s |  |  |
| %s: on. | Drive/Commands.lua:731 (+2) | format | s |  |  |
| %s: off (the warning can't be shown right now). | Drive/Commands.lua:734 | format | s |  |  |
| %s, or %s | Drive/Commands.lua:746 | format | s s |  |  |
| Unknown: %s. %s lists the commands. | Drive/Commands.lua:766 | format | s s |  |  |
| dest <place> | Drive/Commands.lua:112 | pending, label |  |  |  |
| price 1g | Drive/Commands.lua:112 | pending, label |  |  |  |
| service <name> | Drive/Commands.lua:112 | pending, label |  |  |  |
|  <name>; %s | Drive/Commands.lua:114 | pending, format | s |  |  |
| msg <kind> <text> | Drive/Commands.lua:114 | pending, label |  |  |  |
| adevery 15 | Drive/Commands.lua:115 | pending, label |  |  |  |
| bell <name> | Drive/Commands.lua:115 | pending, label |  |  |  |
| lowshards 3 | Drive/Commands.lua:115 | pending, label |  |  |  |
| max 10 | Drive/Commands.lua:115 | pending, label |  |  |  |
| mode auto | Drive/Commands.lua:115 | pending, label |  |  |  |
| bind F5 | Drive/Commands.lua:117 | pending, label |  |  |  |
| scale 1.5 | Drive/Commands.lua:117 | pending, label |  |  |  |
| stations Orgrimmar off | Drive/Commands.lua:118 | pending, label |  |  | glossary: station |
| summoners Bea Jones, Cal Brown | Drive/Commands.lua:118 | pending, sentence |  |  |  |
| summoners clear | Drive/Commands.lua:118 | pending, label |  |  |  |
| add <name> | Drive/Commands.lua:119 | pending, label |  |  |  |
| You need lead or assist in your raid | UI/Driver/State.lua:392 | sentence |  |  | glossary: raid |
| Set up driving first | UI/Driver/State.lua:393 | label |  |  |  |
| Your old summoning addon is still on | UI/Driver/State.lua:394 (+1) | sentence |  |  |  |
| Another addon drives for you right now | UI/Driver/State.lua:395 | sentence |  |  |  |
| Your driver starts and stops the raid summons. | UI/Driver/State.lua:396 | sentence |  |  | glossary: driver, raid, summon |
| Shift closed: %s. Click for your summary. | UI/Driver/State.lua:429 | format | s |  |  |
| Suggested share: %s | UI/Driver/State.lua:429 (+1) | format | s |  |  |
| %d ride | UI/Driver/State.lua:449 (+6) | plural | d |  | glossary: ride |
| %d rides | UI/Driver/State.lua:449 (+6) | plural | d |  | glossary: ride |
| Shift closed: %s · %s. Click for your summary. | UI/Driver/State.lua:449 | format | s s |  |  |
| %d rider is still with you. Stop anyway? | UI/Driver/State.lua:475 | plural | d |  | glossary: rider |
| %d riders are still with you. Stop anyway? | UI/Driver/State.lua:475 | plural | d |  | glossary: rider |
| Last ride | UI/Driver/State.lua:476 | label |  |  | glossary: ride |
| Tip: put the word Wuber in any advert you type yourself. Wuber players' addons hear it and find you. | UI/Driver/State.lua:531 | sentence |  |  | glossary: tip |
| Your %d minute is up: finishing the riders waiting. | UI/Driver/State.lua:591 | plural | d |  | glossary: rider |
| Your %d minutes are up: finishing the riders waiting. | UI/Driver/State.lua:591 | plural | d |  | glossary: rider |
| Open for %d more minute | UI/Driver/State.lua:596 | plural | d |  |  |
| Open for %d more minutes | UI/Driver/State.lua:596 | plural | d |  |  |
| Opening works after the fight | UI/Driver/State.lua:710 (+1) | sentence |  |  |  |
| Only your crew's Warlocks can pause | UI/Driver/State.lua:734 (+1) | sentence |  |  | glossary: crew, warlock |
| Couldn't make the advert | UI/Driver/State.lua:747 | label |  |  |  |
| Join Trade or General first | UI/Driver/State.lua:747 | sentence |  |  |  |
| Not in combat | UI/Driver/State.lua:747 | label |  |  |  |
| No adverts while your crew is not complete. | UI/Driver/State.lua:748 | sentence |  |  | glossary: crew |
| You can advertise again in %d min | UI/Driver/State.lua:773 | format | d |  |  |
| Your advert line was refused by the spam check. Change it in Messages. | UI/Driver/State.lua:776 | sentence |  |  |  |
| Couldn't post the advert | UI/Driver/State.lua:778 | label |  |  |  |
| You're open · advert posted in %s | UI/Driver/State.lua:834 | format | s |  |  |
| Advert posted in %s | UI/Driver/State.lua:838 (+1) | format | s |  |  |
| Don't leave now: it usually gets busy in %d minute. | UI/Driver/State.lua:919 (+1) | plural | d |  |  |
| Don't leave now: it usually gets busy in %d minutes. | UI/Driver/State.lua:919 (+1) | plural | d |  |  |
| It can take a while. That is normal. | UI/Driver/State.lua:920 (+1) | sentence |  |  |  |
| %d rider looked in the last %d minutes | UI/Driver/State.lua:926 (+1) | plural | d d |  | glossary: rider |
| %d riders looked in the last %d minutes | UI/Driver/State.lua:926 (+1) | plural | d d |  | glossary: rider |
| Click Advertise above to post in chat. | UI/Driver/State.lua:929 | sentence |  |  |  |
| That's your 10th rider tonight. | UI/Driver/State.lua:945 | sentence |  |  | glossary: rider |
| That's your 25th rider tonight. | UI/Driver/State.lua:946 | sentence |  |  | glossary: rider |
| That's your 50th rider tonight. | UI/Driver/State.lua:947 | sentence |  |  | glossary: rider |
| Day %d of your streak. | UI/Driver/State.lua:967 | format | d |  |  |
| One fare today keeps your %d-day streak. | UI/Driver/State.lua:975 (+1) | format | d |  | glossary: fare |
| Riders you've helped: %d (+%d tonight) | UI/Driver/State.lua:1031 | format | d d |  | glossary: rider |
| Riders you've helped: %d | UI/Driver/State.lua:1033 | format | d |  | glossary: rider |
| Start raid summons: raiders who type 123 (or summ) in raid chat, or ask in Wuber, are queued and your Warlocks summon them one by one. No charge, no adverts, no invites. | UI/Driver/State.lua:1225 | sentence |  |  | glossary: raid, summon, warlock |
| Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask. | UI/Driver/State.lua:1227 | sentence |  |  | glossary: rider, whisper |
| This click also posts one advert line in public chat (Settings: Post an advert when I go online). | UI/Driver/State.lua:1228 | sentence |  |  |  |
| Stop raid summons. Nobody new is queued; your Warlocks' buttons go quiet. | UI/Driver/State.lua:1232 | sentence |  |  | glossary: raid, summon, warlock |
| Stop taking riders. If riders are still with you, Wuber asks first. You vanish from the map. | UI/Driver/State.lua:1234 | sentence |  |  | glossary: rider |
| Busy hour in %d min | UI/Driver/State.lua:1237 (+1) | format | d |  |  |
| Start inviting new riders again. | UI/Driver/State.lua:1241 | sentence |  |  | glossary: rider |
| Summon raiders again. | UI/Driver/State.lua:1241 | sentence |  |  | glossary: summon |
| A short break: raiders can still ask and stay in the queue, but nobody is summoned until you resume. | UI/Driver/State.lua:1242 | sentence |  |  |  |
| A short break: no new invites. Riders already in your group are still summoned and paid. | UI/Driver/State.lua:1243 | sentence |  |  | glossary: group, rider |
| Posts one line in public chat, always starting [Wuber], so riders find you and get the addon. | UI/Driver/State.lua:1249 | sentence |  |  | glossary: rider |
| Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you. | UI/Driver/State.lua:1251 | sentence |  |  |  |
| At most once every 15 minutes, never in combat, only when you click. Change the line in Messages. | UI/Driver/State.lua:1252 | sentence |  |  |  |
| Open for %d minute | UI/Driver/State.lua:1256 | plural | d |  |  |
| Open for %d minutes | UI/Driver/State.lua:1256 | plural | d |  |  |
| Open until I close | UI/Driver/State.lua:1256 | label |  |  |  |
| Click to cycle 15, 30, 60 minutes, or until you close. When time is up, Wuber turns on Last ride so waiting riders are still summoned. | UI/Driver/State.lua:1257 | sentence |  |  | glossary: ride, rider |
| Advert %dm | UI/Driver/State.lua:1264 (+2) | format | d |  |  |
| In combat | UI/Driver/State.lua:1265 (+3) | label |  |  |  |
| No channel | UI/Driver/State.lua:1266 (+2) | label |  |  |  |
| Advertise | UI/Driver/State.lua:1267 (+6) | label |  |  |  |
| Skip works again when this ride is done. | UI/Driver/State.lua:1273 (+1) | sentence |  |  | glossary: ride |
| has the summon window | UI/Driver/State.lua:1274 (+5) | label |  |  | glossary: summon |
| Pause | UI/Driver/State.lua:1284 (+8) | label |  |  |  |
| Resume | UI/Driver/State.lua:1284 (+4) | label |  |  |  |
| Start | UI/Driver/State.lua:1287 (+3) | label |  |  |  |
| button: Open | UI/Driver/State.lua:1287 (+3) | context |  |  |  |
| Raid summons are stopped | UI/Driver/State.lua:1289 (+4) | label |  |  | glossary: raid, summon |
| Warlocks | UI/Driver/State.lua:1292 (+4) | label |  |  | glossary: warlock |
| Pick which Warlocks in your raid summon, and in what order. Each one with Wuber gets a card to say yes. | UI/Driver/State.lua:1293 | sentence |  |  | glossary: raid, summon, warlock |
| Advertise! | UI/Driver/State.lua:1299 (+1) | sentence |  |  |  |
| Open first, then advertise | UI/Driver/State.lua:1302 | sentence |  |  |  |
| %dm | UI/Driver/State.lua:1306 | format | d |  |  |
| Part-time clock | UI/Driver/State.lua:1306 | label |  |  |  |
| Gift ride | UI/Driver/State.lua:1315 (+6) | label |  |  | glossary: ride |
| Running | UI/Driver/State.lua:1326 | label |  |  |  |
| Stopped | UI/Driver/State.lua:1326 | label |  |  |  |
| Last ride: %d rider to go | UI/Driver/State.lua:1357 | plural | d |  | glossary: ride, rider |
| Last ride: %d riders to go | UI/Driver/State.lua:1357 | plural | d |  | glossary: ride, rider |
| No charge | UI/Driver/State.lua:1366 | label |  |  |  |
| No charge for your raid | UI/Driver/State.lua:1366 | label |  |  | glossary: raid |
| Raid summons cost nothing and are only for your own raid. Click to pick which Warlocks summon. | UI/Driver/State.lua:1367 | sentence |  |  | glossary: raid, summon, warlock |
| %2$s to %1$d place | UI/Driver/State.lua:1373 | plural | 2$s 1$d |  |  |
| %2$s to %1$d places | UI/Driver/State.lua:1373 | plural | 2$s 1$d |  |  |
| Your fare and where you summon riders to. Click to change them, or the name riders see. | UI/Driver/State.lua:1376 | sentence |  |  | glossary: fare, rider, summon |
| summoned tonight | UI/Driver/State.lua:1382 | label |  |  |  |
| today | UI/Driver/State.lua:1382 | label |  |  |  |
| Summoned tonight | UI/Driver/State.lua:1384 | label |  |  |  |
| Raiders your Warlocks summoned in the last six hours. Click for your earnings from selling. | UI/Driver/State.lua:1385 | sentence |  |  | glossary: warlock |
| today (%s) | UI/Driver/State.lua:1389 | format | s |  |  |
| Gold and (rides) since midnight. Click for your earnings: which hours pay best. | UI/Driver/State.lua:1391 | sentence |  |  | glossary: ride |
| Today | UI/Driver/State.lua:1391 (+1) | label |  |  |  |
| Starting works after the fight | UI/Driver/State.lua:1403 | sentence |  |  |  |
| Raid summons aren't ready in this Wuber yet | UI/Driver/State.lua:1780 | sentence |  |  | glossary: raid, summon |
| Couldn't switch | UI/Driver/State.lua:1786 | label |  |  |  |
| Paying riders from anywhere: they find you on the map and in chat, and pay the Warlock who summons them. | UI/Driver/State.lua:1881 | sentence |  |  | glossary: rider, summon, warlock |
| Sell summons | UI/Driver/State.lua:1881 | label |  |  | glossary: summon |
| Raid summons | UI/Driver/State.lua:1882 (+3) | label |  |  | glossary: raid, summon |
| Summons at no charge for your own raid: raiders type 123 in raid chat and your Warlocks bring them to where they stand. | UI/Driver/State.lua:1882 | sentence |  |  | glossary: raid, summon, warlock |
| accepted | UI/Driver/Rows.lua:71 | label |  |  |  |
| summon accepted | UI/Driver/Rows.lua:71 | label |  |  | glossary: summon |
| declined | UI/Driver/Rows.lua:72 (+1) | label |  |  |  |
| declined: summon again? | UI/Driver/Rows.lua:72 | sentence |  |  | glossary: summon |
| summon declined | UI/Driver/Rows.lua:72 | label |  |  | glossary: summon |
| said no | UI/Driver/Rows.lua:73 (+1) | label |  |  |  |
| said no to the summon | UI/Driver/Rows.lua:73 | label |  |  | glossary: summon |
| ready | UI/Driver/Rows.lua:74 | label |  |  |  |
| ready to summon | UI/Driver/Rows.lua:74 (+2) | label |  |  | glossary: summon |
| already in a group | UI/Driver/Rows.lua:95 | label |  |  | glossary: group |
| asked the price - answered | UI/Driver/Rows.lua:96 | sentence |  |  |  |
| asks the price | UI/Driver/Rows.lua:96 | label |  |  |  |
| asked in chat | UI/Driver/Rows.lua:98 (+3) | label |  |  |  |
| in the queue | UI/Driver/Rows.lua:100 | label |  |  |  |
| invited | UI/Driver/Rows.lua:102 | label |  |  |  |
| in your group | UI/Driver/Rows.lua:106 (+2) | label |  |  | glossary: group |
| summon again | UI/Driver/Rows.lua:108 (+4) | label |  |  | glossary: summon |
| you | UI/Driver/Rows.lua:113 (+1) | label |  |  |  |
| summoning (%s) | UI/Driver/Rows.lua:114 (+1) | format | s |  |  |
| is here (no ride) | UI/Driver/Rows.lua:120 | label |  |  | glossary: ride |
| Gifted | UI/Driver/Rows.lua:123 | label |  |  |  |
| paid? ask %s | UI/Driver/Rows.lua:130 | format | s |  |  |
| paid %s | UI/Driver/Rows.lua:131 | format | s |  |  |
| landed | UI/Driver/Rows.lua:132 | label |  |  |  |
| landed · pays %s | UI/Driver/Rows.lua:132 | format | s |  |  |
| paid, left | UI/Driver/Rows.lua:134 | label |  |  |  |
| done | UI/Driver/Rows.lua:137 | label |  |  |  |
| added by you | UI/Driver/Rows.lua:160 (+1) | label |  |  |  |
| in chat | UI/Driver/Rows.lua:160 | label |  |  |  |
| Booked through the Wuber app. | UI/Driver/Rows.lua:193 | sentence |  |  |  |
| Passphrase: %s (the rider sees the same words). | UI/Driver/Rows.lua:196 | format | s |  | glossary: rider |
| Summoned at %s. | UI/Driver/Rows.lua:198 | format | s |  |  |
| %s has no Wuber, so nobody sees the trade: ask %s if they paid, then Mark as paid. | UI/Driver/Rows.lua:201 | format | s s |  |  |
| Pays %s (the Warlock who summons them). | UI/Driver/Rows.lua:203 | format | s |  | glossary: summon, warlock |
| Click: options. | UI/Driver/Rows.lua:207 (+1) | sentence |  |  |  |
| Click: invite them. | UI/Driver/Rows.lua:209 | sentence |  |  |  |
| Click: summon this one next. | UI/Driver/Rows.lua:211 (+1) | sentence |  |  | glossary: summon |
| Ctrl-click: mark as paid. | UI/Driver/Rows.lua:215 | sentence |  |  |  |
| Shift-click: copy the name. | UI/Driver/Rows.lua:216 | sentence |  |  |  |
| Right-click: take off the list. | UI/Driver/Rows.lua:217 | sentence |  |  |  |
| Shift-right-click: block (never serve again). | UI/Driver/Rows.lua:218 | sentence |  |  |  |
| Hold, or the Options button: all options. | UI/Driver/Rows.lua:219 (+1) | sentence |  |  |  |
| %s won't be served again. Undo it in Blocked. | UI/Driver/Rows.lua:255 (+1) | format | s |  |  |
| Press Ctrl+C to copy. | UI/Driver/Rows.lua:320 (+1) | sentence |  |  |  |
| Names are hidden while Streaming is on. | UI/Driver/Rows.lua:361 | sentence |  |  |  |
| "Get Wuber" won't be sent | UI/Driver/Rows.lua:405 | sentence |  |  |  |
| Your next big-button click tells %s how to get Wuber | UI/Driver/Rows.lua:406 | format | s |  |  |
| %s is summoned next | UI/Driver/Rows.lua:433 | format | s |  |  |
| %s is off the list | UI/Driver/Rows.lua:436 | format | s |  |  |
| summon again (try %d) | UI/Driver/Rows.lua:469 | format | d |  | glossary: summon |
| asked for a summon | UI/Driver/Rows.lua:470 (+1) | label |  |  | glossary: summon |
| Right-click: take off the list (nothing is said). | UI/Driver/Rows.lua:482 | sentence |  |  |  |
| %s asked without the app. Click: your next big-button click whispers them how to get Wuber (edit it in Messages). At most once a day per rider. | UI/Driver/Rows.lua:509 | format | s |  | glossary: rider, whisper |
| Queued: your next big-button click whispers %s how to get Wuber. Click again to cancel. | UI/Driver/Rows.lua:510 (+1) | format | s |  | glossary: whisper |
| whispered you | UI/Driver/Rows.lua:526 | label |  |  |  |
| asked for %s · %s | UI/Driver/Rows.lua:544 | format | s s |  |  |
| %d ride with you | UI/Driver/Rows.lua:604 (+1) | plural | d |  | glossary: ride |
| %d rides with you | UI/Driver/Rows.lua:604 (+1) | plural | d |  | glossary: ride |
| %s ride with you | UI/Driver/Rows.lua:605 | format | s |  | glossary: ride |
| whispered | UI/Driver/Rows.lua:630 | label |  |  |  |
| They want a summon too: puts them in your queue. | UI/Driver/Rows.lua:639 (+1) | sentence |  |  | glossary: summon |
| Reply | UI/Driver/Rows.lua:643 | label |  |  |  |
| Next click sends | UI/Driver/Rows.lua:646 (+1) | label |  |  |  |
| Gift %s's ride: no fare, no reminder, nobody is blocked. | UI/Driver/Rows.lua:663 (+1) | format | s |  | glossary: fare, ride |
| %d ride with you since the last gift | UI/Driver/Rows.lua:666 | plural | d |  | glossary: ride |
| %d rides with you since the last gift | UI/Driver/Rows.lua:666 | plural | d |  | glossary: ride |
| %d ride with you and no gift yet | UI/Driver/Rows.lua:667 | plural | d |  | glossary: ride |
| %d rides with you and no gift yet | UI/Driver/Rows.lua:667 | plural | d |  | glossary: ride |
| heard by %s | UI/Driver/Rows.lua:678 | format | s |  |  |
| Options | UI/Driver/Rows.lua:842 (+2) | label |  |  |  |
| (%s Tip) | UI/Driver/Rows.lua:1436 | format | s |  | glossary: tip |
| Recent rides (%d of %d) | UI/Driver/Rows.lua:1452 | format | d d |  | glossary: ride |
| Average tip: %s | UI/Driver/Rows.lua:1458 | format | s |  | glossary: tip |
| Everything you can do for %s. | UI/Driver/Rows.lua:1604 | format | s |  |  |
| Rider | UI/Driver/Rows.lua:1627 (+4) | label |  |  | glossary: rider |
| Just 10 more minutes | UI/Driver/Build.lua:174 | label |  |  |  |
| Another ten | UI/Driver/Build.lua:175 | label |  |  |  |
| Claim | UI/Driver/Build.lua:177 | label |  |  |  |
| Hide this Pioneer Driver progress line for this character. | UI/Driver/Build.lua:178 | sentence |  |  | glossary: driver |
| Set up driving | UI/Driver/Build.lua:179 | label |  |  |  |
| Shows who is with you and who is missing. | UI/Driver/Build.lua:179 (+1) | sentence |  |  |  |
| Any class can click a Warlock's portal. When a friend adds you to their crew, a card asks you to say yes; then Wuber calls you when it's time to click. | UI/Driver/Build.lua:180 | sentence |  |  | glossary: crew, portal, warlock |
| Just help a friend's summons | UI/Driver/Build.lua:180 | sentence |  |  | glossary: summon |
|  Each summon uses one. | UI/Driver/Build.lua:220 | sentence |  |  | glossary: summon |
| Soul Shards: your summoners %s (%s). | UI/Driver/Build.lua:227 | format | s s |  | glossary: soul shard |
| Soul Shards: your summoners %s. | UI/Driver/Build.lua:229 | format | s |  | glossary: soul shard |
| Soul Shards: you %s · crew %s (%s). | UI/Driver/Build.lua:238 | format | s s s |  | glossary: crew, soul shard |
| Soul Shards: you %s. | UI/Driver/Build.lua:240 | format | s |  | glossary: soul shard |
| Soul Shards: not known yet. | UI/Driver/Build.lua:244 | sentence |  |  | glossary: soul shard |
| RIDERS CANNOT SEE YOU: crew not complete. | UI/Driver/Build.lua:270 | sentence |  |  | glossary: crew, rider |
| RIDERS SEE YOU AS BUSY: crew on call | UI/Driver/Build.lua:277 | sentence |  |  | glossary: crew, rider |
| YOU ARE OPEN in %s for %s | UI/Driver/Build.lua:288 | format | s s |  |  |
| %d rider asked for a ride in the last 10 minutes | UI/Driver/Build.lua:289 | plural | d |  | glossary: ride, rider |
| %d riders asked for a ride in the last 10 minutes | UI/Driver/Build.lua:289 | plural | d |  | glossary: ride, rider |
| Goal tonight: %s | UI/Driver/Build.lua:341 | format | s |  |  |
| Goal reached | UI/Driver/Build.lua:342 | label |  |  |  |
| Pioneer Driver: %d of %d confirmed summons. | UI/Driver/Build.lua:371 | format | d d |  | glossary: driver, summon |
| %d of %d place was left when this version came out. | UI/Driver/Build.lua:372 | plural | d d |  |  |
| %d of %d places were left when this version came out. | UI/Driver/Build.lua:372 | plural | d d |  |  |
| Run a summoning service | UI/Driver/Build.lua:379 | label |  |  |  |
| Any class can run it. A Warlock summons, you press one big button. | UI/Driver/Build.lua:380 | sentence |  |  | glossary: summon, warlock |
| A Warlock friend or your own Warlock summons | UI/Driver/Build.lua:381 | sentence |  |  | glossary: summon, warlock |
| Raid summons at no charge for your own raid too | UI/Driver/Build.lua:381 | sentence |  |  | glossary: raid, summon |
| Riders pay the Warlock who summons them | UI/Driver/Build.lua:381 | sentence |  |  | glossary: rider, summon, warlock |
| What you need | UI/Driver/Build.lua:382 | label |  |  |  |
| A Warlock of level 20+ who knows the summoning spell | UI/Driver/Build.lua:383 | sentence |  |  | glossary: level, warlock |
| A price | UI/Driver/Build.lua:383 | label |  |  |  |
| Two clickers in the group | UI/Driver/Build.lua:383 | sentence |  |  | glossary: group |
| Tonight's goal | UI/Driver/Build.lua:398 (+1) | label |  |  |  |
| Staying %d:%02d | UI/Driver/Build.lua:412 | format | d d |  |  |
| In those ten minutes: %d rider, %s. Another ten? | UI/Driver/Build.lua:416 | plural | d s |  | glossary: rider |
| In those ten minutes: %d riders, %s. Another ten? | UI/Driver/Build.lua:416 | plural | d s |  | glossary: rider |
| Nobody this time. Thanks for staying. | UI/Driver/Build.lua:418 | sentence |  |  |  |
| Keep this window open to summon. The big button is set to show only in Wuber. | UI/Driver/Build.lua:436 (+1) | sentence |  |  | glossary: summon |
| You can close this window. The big button stays on screen and keeps hosting. | UI/Driver/Build.lua:437 (+1) | sentence |  |  |  |
| Not during a cinematic. | UI/Driver/Build.lua:502 (+1) | sentence |  |  |  |
| When a Warlock adds you to their crew, a card asks you to say yes | UI/Driver/Build.lua:535 | sentence |  |  | glossary: crew, warlock |
| Soul Shards | UI/Driver/Build.lua:654 | label |  |  | glossary: soul shard |
| Ready to drive? | UI/Driver/Build.lua:1120 (+1) | sentence |  |  |  |
| Riders | UI/Driver/Build.lua:1127 (+1) | label |  |  | glossary: rider |
| Tip: hold a name (or click its Options button) for more. | UI/Driver/Build.lua:1150 (+1) | sentence |  |  | glossary: tip |
| A Warlock in your crew: summons and clicks. | UI/Driver/Build.lua:1193 | sentence |  |  | glossary: crew, summon, warlock |
| A clicker in your crew. | UI/Driver/Build.lua:1193 | sentence |  |  | glossary: crew |
| %d Soul Shard. | UI/Driver/Build.lua:1194 | plural | d |  | glossary: soul shard |
| %d Soul Shards. | UI/Driver/Build.lua:1194 | plural | d |  | glossary: soul shard |
| Summons next. | UI/Driver/Build.lua:1195 | sentence |  |  | glossary: summon |
| Not heard from for a while (no Wuber running, or away). | UI/Driver/Build.lua:1196 | sentence |  |  |  |
| Your Wuber can't hear theirs: they click by hand and are never treated as a rider. | UI/Driver/Build.lua:1197 | sentence |  |  | glossary: rider |
| This shift: %s. | UI/Driver/Build.lua:1201 | format | s |  |  |
| Click: your crew. | UI/Driver/Build.lua:1202 | sentence |  |  | glossary: crew |
| Where riders are waiting or asking right now, how many drivers are open, and going prices. | UI/Driver/Build.lua:1210 (+1) | sentence |  |  | glossary: driver, rider |
| Messages | UI/Driver/Build.lua:1212 (+2) | label |  |  |  |
| What Wuber whispers to riders (greeting, price, thanks...). Change any of them. | UI/Driver/Build.lua:1212 | sentence |  |  | glossary: rider, whisper |
| Blocked | UI/Driver/Build.lua:1213 (+6) | label |  |  |  |
| Players you won't serve, and why. Unblock anyone here. | UI/Driver/Build.lua:1213 | sentence |  |  |  |
| Earnings | UI/Driver/Build.lua:1214 (+2) | label |  |  |  |
| Rides, gold and which hours of the day pay best. | UI/Driver/Build.lua:1214 | sentence |  |  | glossary: ride |
| Customers | UI/Driver/Build.lua:1216 (+2) | label |  |  |  |
| Everyone who rode with you: your notes, gifts and their rides. Search by name. | UI/Driver/Build.lua:1216 | sentence |  |  | glossary: ride |
| Your business | UI/Driver/Build.lua:1229 (+1) | label |  |  |  |
| Wuber requests | UI/Driver/Build.lua:1306 | label |  |  |  |
| No Wuber requests yet | UI/Driver/Build.lua:1308 | label |  |  |  |
| no Wuber | UI/Driver/Draw.lua:75 (+3) | label |  |  |  |
| An enemy player who can attack you showed near your summon spot. | UI/Driver/Draw.lua:290 | sentence |  |  | glossary: summon |
| Riders booking you see a warning. Wuber can't see players without nameplates, and never stops a booking for it. | UI/Driver/Draw.lua:291 | sentence |  |  | glossary: rider |
| Your crew fought enemy players %d min ago. | UI/Driver/Draw.lua:294 | format | d |  | glossary: crew |
| Your crew fought enemy players a few minutes ago. | UI/Driver/Draw.lua:294 | sentence |  |  | glossary: crew |
| Riders booking you see a warning that they may land in a fight. It clears after 5 quiet minutes. | UI/Driver/Draw.lua:295 | sentence |  |  | glossary: rider |
| Wuber only sees enemy players whose nameplates show. | UI/Driver/Draw.lua:296 | sentence |  |  |  |
| Danger nearby · riders are warned | UI/Driver/Draw.lua:306 | sentence |  |  | glossary: rider |
| Danger nearby | UI/Driver/Draw.lua:307 | label |  |  |  |
| You're listed where you stand: go to %s to be listed there | UI/Driver/Draw.lua:333 (+1) | format | s |  |  |
| %d of them to %s | UI/Driver/Draw.lua:343 (+1) | format | d s |  |  |
| Riders looking | UI/Driver/Draw.lua:350 (+1) | label |  |  | glossary: rider |
| Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it. | UI/Driver/Draw.lua:350 (+1) | sentence |  |  | glossary: driver, rider, summon, zone |
| Puts this right in one click. | UI/Driver/Draw.lua:387 | sentence |  |  |  |
| Pick who summons: click Warlocks | UI/Driver/Draw.lua:406 | sentence |  |  | glossary: summon, warlock |
| Your crew isn't set up yet | UI/Driver/Draw.lua:419 | sentence |  |  | glossary: crew |
| Ready to summon? | UI/Driver/Draw.lua:423 | sentence |  |  | glossary: summon |
| Ready to drive | UI/Driver/Draw.lua:424 | label |  |  |  |
| Hide this card without blocking. | UI/Driver/Draw.lua:431 | sentence |  |  |  |
| Won't be served again. Undo it in Blocked. | UI/Driver/Draw.lua:431 | sentence |  |  |  |
| Block | UI/Driver/Draw.lua:439 (+8) | label |  |  |  |
| Dismiss | UI/Driver/Draw.lua:440 (+2) | label |  |  |  |
| Left after the summon | UI/Driver/Draw.lua:447 | label |  |  | glossary: summon |
| Left before the summon | UI/Driver/Draw.lua:453 | label |  |  | glossary: summon |
| Raid summons are done. Open to everyone for 15 minutes? | UI/Driver/Draw.lua:461 | sentence |  |  | glossary: raid, summon |
| Open for 15 minutes | UI/Driver/Draw.lua:462 | label |  |  |  |
| 67s summons for an hour, and riders see you first. | UI/Driver/Draw.lua:468 | sentence |  |  | glossary: rider, summon |
| WUBER HOUR at 4:20 | UI/Driver/Draw.lua:468 | label |  |  |  |
| Join today | UI/Driver/Draw.lua:469 | label |  |  |  |
| Not today | UI/Driver/Draw.lua:470 | label |  |  |  |
| Your own price today. Wuber asks again tomorrow. | UI/Driver/Draw.lua:470 | sentence |  |  |  |
| Every day | UI/Driver/Draw.lua:471 | label |  |  |  |
| All places | UI/Driver/Draw.lua:526 | label |  |  |  |
| Show the riders for every place your crew summons to. | UI/Driver/Draw.lua:526 | sentence |  |  | glossary: crew, rider, summon |
| Show only riders summoned at %s (closed: nobody summons there now). | UI/Driver/Draw.lua:527 | format | s |  | glossary: rider, summon |
| Show only riders summoned at %s. | UI/Driver/Draw.lua:528 | format | s |  | glossary: rider |
| Show only riders summoned at %s (not enough people there to click the portal yet). | UI/Driver/Draw.lua:529 | format | s |  | glossary: portal, rider |
| Click All to see every rider | UI/Driver/Draw.lua:546 | sentence |  |  | glossary: rider |
| Nobody at %s right now | UI/Driver/Draw.lua:546 | format | s |  |  |
| Waiting for riders | UI/Driver/Draw.lua:553 | label |  |  | glossary: rider |
| Whisper word: %s · or the Wuber app | UI/Driver/Draw.lua:554 | format | s |  | glossary: whisper |
| %d asking | UI/Driver/Draw.lua:570 (+1) | plural | d |  |  |
| %d in progress | UI/Driver/Draw.lua:570 | format | d |  |  |
| Warlock | UI/Driver/Draw.lua:594 | label |  |  | glossary: warlock |
| clicker | UI/Driver/Draw.lua:594 | label |  |  |  |
| Clicks the portal. | UI/Driver/Draw.lua:601 | sentence |  |  | glossary: portal |
| Summons and clicks. | UI/Driver/Draw.lua:601 | sentence |  |  | glossary: summon |
|  Your Wuber can't hear theirs: nobody sees their Soul Shards. | UI/Driver/Draw.lua:602 | sentence |  |  | glossary: soul shard |
|  Summons next. | UI/Driver/Draw.lua:603 | sentence |  |  | glossary: summon |
|  Not heard from for a while. | UI/Driver/Draw.lua:604 | sentence |  |  |  |
| \nThis shift: %s.\nClick: your crew. | UI/Driver/Draw.lua:605 | format | s |  | glossary: crew |
| no clicks yet | UI/Driver/Draw.lua:605 (+1) | label |  |  |  |
| Me | UI/Driver/Draw.lua:623 (+1) | label |  |  |  |
| %d shard in the team | UI/Driver/Draw.lua:639 | plural | d |  |  |
| %d shards in the team | UI/Driver/Draw.lua:639 | plural | d |  |  |
| Taking turns | UI/Driver/Draw.lua:640 | label |  |  |  |
| Your summoners cast one after another: the star on a chip shows whose turn is next. | UI/Driver/Draw.lua:641 | sentence |  |  |  |
| Blocked (%d) | UI/Driver/Draw.lua:653 | format | d |  |  |
| Today's takings · %s | UI/Driver/Draw.lua:665 | format | s |  |  |
| Today's takings | UI/Driver/Draw.lua:667 | label |  |  |  |
| What this character was paid since midnight. Earnings has the rest. | UI/Driver/Draw.lua:667 | sentence |  |  |  |
| Your summons | UI/Driver/Draw.lua:674 | label |  |  | glossary: summon |
| Your summons: %s | UI/Driver/Draw.lua:674 | format | s |  | glossary: summon |
| Request to arrival, averaged over your last %d counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: %s. | UI/Driver/Draw.lua:675 | format | d s |  | glossary: summon |
| Auto-invites | UI/Driver/Draw.lua:677 | label |  |  |  |
| Invites Wuber sent by itself after a clear request, and how many of them you marked as wrong. | UI/Driver/Draw.lua:679 | sentence |  |  |  |
| %d summon | UI/Driver/Draw.lua:690 (+1) | plural | d |  | glossary: summon |
| %d summons | UI/Driver/Draw.lua:690 (+1) | plural | d |  | glossary: summon |
| %d to %s | UI/Driver/Draw.lua:691 | format | d s |  |  |
| Verified summons count once a rider who asked through Wuber arrives by your summon: once per rider a day, never your crew. | UI/Driver/Draw.lua:698 | sentence |  |  | glossary: crew, rider, summon |
| Your title | UI/Driver/Draw.lua:698 | label |  |  |  |
|  The next title comes at %s. | UI/Driver/Draw.lua:699 | format | s |  |  |
| Top window: %02d:00–%02d:00 | UI/Driver/Draw.lua:706 (+1) | format | d d |  |  |
| Open a few hours to find your best ones | UI/Driver/Draw.lua:707 (+1) | sentence |  |  |  |
| Your old addon answers Wuber requests until you switch it off. | UI/Driver/Draw.lua:720 | sentence |  |  |  |
| Your old addon is driving | UI/Driver/Draw.lua:720 | sentence |  |  |  |
| %s answers your Wuber requests. Use its window to drive. | UI/Driver/Draw.lua:723 | format | s |  |  |
| Driving with %s | UI/Driver/Draw.lua:723 | format | s |  |  |
| to %s | UI/Driver/Draw.lua:736 (+1) | format | s |  |  |
| %s ago | UI/Driver/Reach.lua:53 | format | s |  |  |
| You're away. Move or type, and riders see you open again. | UI/Driver/Reach.lua:57 | sentence |  |  | glossary: rider |
| You're on a flight. Riders see you open again when you land. | UI/Driver/Reach.lua:58 | sentence |  |  | glossary: rider |
| You're in an instance. Leave it so riders can book you. | UI/Driver/Reach.lua:59 | sentence |  |  | glossary: rider |
| You don't have enough Soul Shards. Riders see you open again when you get more. | UI/Driver/Reach.lua:60 | sentence |  |  | glossary: rider, soul shard |
| Your crew isn't complete. Invite your clickers to the group. | UI/Driver/Reach.lua:61 (+1) | sentence |  |  | glossary: crew, group |
| Nobody in your group can invite. Make yourself group leader. | UI/Driver/Reach.lua:63 (+1) | sentence |  |  | glossary: group |
| Invite a Warlock to your group. | UI/Driver/Reach.lua:71 (+1) | sentence |  |  | glossary: group, warlock |
| Riders are summoned to the place you're standing in (it follows you). | UI/Driver/Reach.lua:71 (+2) | sentence |  |  | glossary: rider |
| Listed for riders | UI/Driver/Reach.lua:82 (+3) | label |  |  | glossary: rider |
| Not listed | UI/Driver/Reach.lua:82 | label |  |  |  |
| Seats riders see | UI/Driver/Reach.lua:87 (+2) | label |  |  | glossary: rider |
| %d (%s) | UI/Driver/Reach.lua:88 | format | d s |  |  |
| Riders' channel | UI/Driver/Reach.lua:91 (+5) | label |  |  | glossary: rider |
| not on %s | UI/Driver/Reach.lua:93 (+3) | format | s |  |  |
| Your messages come back | UI/Driver/Reach.lua:98 (+2) | label |  |  |  |
| on %s | UI/Driver/Reach.lua:98 | format | s |  |  |
| on %s only | UI/Driver/Reach.lua:99 | format | s |  |  |
| no answer | UI/Driver/Reach.lua:100 | label |  |  |  |
| %s ago, on %s | UI/Driver/Reach.lua:103 (+1) | format | s s |  |  |
| Other Wuber heard | UI/Driver/Reach.lua:103 (+2) | label |  |  |  |
| not yet this shift | UI/Driver/Reach.lua:106 (+1) | label |  |  |  |
| A rider asked you | UI/Driver/Reach.lua:108 (+1) | label |  |  | glossary: rider |
| Wuber is joining its channel. This takes about 30 s. | UI/Driver/Reach.lua:120 | sentence |  |  |  |
| Checking if riders can see you… | UI/Driver/Reach.lua:130 (+3) | sentence |  |  | glossary: rider |
| Riders see "Group full" | UI/Driver/Reach.lua:137 | label |  |  | glossary: group, rider |
| Your group has %d of %d places taken. Remove finished riders, or raise Group size in Settings. | UI/Driver/Reach.lua:137 | format | d d |  | glossary: group, rider |
| Log in your clickers to take new riders. | UI/Driver/Reach.lua:140 | sentence |  |  | glossary: rider |
| Riders see you as busy | UI/Driver/Reach.lua:140 | label |  |  | glossary: rider |
| Riders who already know you can still book you by whisper. | UI/Driver/Reach.lua:147 | sentence |  |  | glossary: rider, whisper |
| Wuber's channel is resting here for %d h | UI/Driver/Reach.lua:147 | format | d |  |  |
| Trying again in %d s. Riders who already know you can still book you. | UI/Driver/Reach.lua:150 | format | d |  | glossary: rider |
| Wuber's channel isn't answering | UI/Driver/Reach.lua:150 | sentence |  |  |  |
| You're not on the riders' channel | UI/Driver/Reach.lua:158 (+2) | sentence |  |  | glossary: rider |
| Your chat has too many channels. Leave one, and Wuber joins %s by itself. | UI/Driver/Reach.lua:158 | format | s |  |  |
| Wuber joins %s when this fight ends. | UI/Driver/Reach.lua:162 | format | s |  |  |
| You're not on the riders' channel yet | UI/Driver/Reach.lua:162 (+1) | sentence |  |  | glossary: rider |
| Wuber is rejoining %s: wait 30 s. | UI/Driver/Reach.lua:164 | format | s |  |  |
| Type %s | UI/Driver/Reach.lua:166 (+1) | format | s |  |  |
| Wuber is trying the next channel name: wait about 1 min. | UI/Driver/Reach.lua:170 | sentence |  |  |  |
| Your messages aren't getting through | UI/Driver/Reach.lua:170 | sentence |  |  |  |
| Other players here say %s. If that's right, change Server type in Settings. | UI/Driver/Reach.lua:176 | format | s |  |  |
| Server type: %s | UI/Driver/Reach.lua:176 | format | s |  |  |
| Riders can see you | UI/Driver/Reach.lua:187 | label |  |  | glossary: rider |
| Riders see: %s · %d seats · %s | UI/Driver/Reach.lua:187 | format | s d s |  | glossary: rider |
| Can't tell yet: no other Wuber heard for %d min | UI/Driver/Reach.lua:190 | format | d |  |  |
| Your channel works. Quiet times are normal: riders who come online will see you. | UI/Driver/Reach.lua:190 | sentence |  |  | glossary: rider |
| Fix first | UI/Driver/Reach.lua:373 | label |  |  |  |
| Then: %s | UI/Driver/Reach.lua:382 | format | s |  |  |
| Check again | UI/Driver/Reach.lua:385 (+1) | label |  |  |  |
| %d more | UI/Driver/Reach.lua:400 | format | d |  |  |
| Can riders see you? | UI/Driver/Reach.lua:404 (+2) | sentence |  |  | glossary: rider |
| Wuber only says yes when it has heard proof. | UI/Driver/Reach.lua:404 (+1) | sentence |  |  |  |
| Join a raid to see who isn't here | UI/Driver/Raid.lua:89 | sentence |  |  | glossary: raid |
| Nobody to wait for | UI/Driver/Raid.lua:90 | label |  |  |  |
| Everyone in your raid is here | UI/Driver/Raid.lua:91 | sentence |  |  | glossary: raid |
| In your raid but not where your summoners stand (in %s). Click + to queue them. | UI/Driver/Raid.lua:108 | format | s |  | glossary: raid |
| In your raid but not where your summoners stand. Click + to queue them. | UI/Driver/Raid.lua:109 | sentence |  |  | glossary: raid |
| Queue %s | UI/Driver/Raid.lua:111 | format | s |  |  |
| Adds them to the summon queue by hand. Only for someone who asked (in voice, say): nobody is queued who didn't ask. | UI/Driver/Raid.lua:112 | sentence |  |  | glossary: summon |
| Couldn't add %s | UI/Driver/Raid.lua:144 | format | s |  |  |
| Summoners | UI/Driver/Raid.lua:203 (+1) | label |  |  |  |
| Nobody summons yet: click Warlocks to pick who summons | UI/Driver/Raid.lua:206 (+1) | sentence |  |  | glossary: summon, warlock |
| Raiders | UI/Driver/Raid.lua:209 | label |  |  |  |
| Not here | UI/Driver/Raid.lua:243 (+1) | label |  |  |  |
| Raid members who aren't where your summoners stand. Open the list to queue someone by hand (only if they asked). | UI/Driver/Raid.lua:243 | sentence |  |  | glossary: raid |
| +%d more below | UI/Driver/Raid.lua:325 | format | d |  |  |
| %s below | UI/Driver/Raid.lua:328 | format | s |  |  |
| More below | UI/Driver/Raid.lua:364 | label |  |  |  |
| The raid page goes on below. Click to scroll down, or use the mouse wheel. | UI/Driver/Raid.lua:364 | sentence |  |  | glossary: raid |
| %d waiting | UI/Driver/Raid.lua:430 (+3) | plural | d |  |  |
| Press Start, then raiders type 123 in raid chat | UI/Driver/Raid.lua:472 | sentence |  |  | glossary: raid |
| Your raid leader starts them | UI/Driver/Raid.lua:472 | sentence |  |  | glossary: raid |
| Nobody waiting | UI/Driver/Raid.lua:474 (+3) | label |  |  |  |
| Raiders type 123 in raid chat, or click Summon me | UI/Driver/Raid.lua:475 | sentence |  |  | glossary: raid, summon |
| Not here (%d) | UI/Driver/Raid.lua:495 (+2) | format | d |  |  |
| Summoned tonight: %s | UI/Driver/Raid.lua:530 | format | s |  |  |
| Raiders (%d) | UI/Driver/Raid.lua:596 | format | d |  |  |
| click: summon next | UI/Driver/Raid.lua:599 | label |  |  | glossary: summon |
| Nobody waiting: raiders type 123 in raid chat | UI/Driver/Raid.lua:633 | sentence |  |  | glossary: raid |
| Gift this ride | UI/Driver/Console.lua:93 | label |  |  | glossary: ride |
| Skip this rider | UI/Driver/Console.lua:93 | label |  |  | glossary: rider |
| this rider | UI/Driver/Console.lua:103 | label |  |  | glossary: rider |
| %s pays no fare for this ride. | UI/Driver/Console.lua:106 | format | s |  | glossary: fare, ride |
| No pay reminder, nobody is blocked. If they use Wuber, they're told you gifted it. | UI/Driver/Console.lua:107 | sentence |  |  |  |
| Adds no earnings. If they use Wuber, it can still count toward your rank. | UI/Driver/Console.lua:108 | sentence |  |  |  |
| Takes %s off your list. | UI/Driver/Console.lua:112 | format | s |  |  |
| No whisper, no charge. If they use Wuber, they see you can't take the ride. They can ask again. | UI/Driver/Console.lua:113 | sentence |  |  | glossary: ride, whisper |
| Shift-click: skip and block them. | UI/Driver/Console.lua:115 | sentence |  |  |  |
| %s is skipped | UI/Driver/Console.lua:160 | format | s |  |  |
| %s is skipped and blocked | UI/Driver/Console.lua:160 | format | s |  |  |
| %s's ride is a gift | UI/Driver/Console.lua:173 (+1) | format | s |  | glossary: ride |
| Their ride costs what it did. | UI/Driver/Console.lua:173 | sentence |  |  | glossary: ride |
| Too late: %s knows about the gift. | UI/Driver/Console.lua:175 | format | s |  |  |
| Its words always say what your next click does: summon, accept the gold, thank. Bind a key to it in Settings. | UI/Driver/Console.lua:224 | sentence |  |  | glossary: summon |
| Hopped with a scroll | UI/Driver/Console.lua:306 | label |  |  |  |
| Hopped with a scroll · Ask hop fee (%s) by trade | UI/Driver/Console.lua:307 | format | s |  |  |
| Cast Scroll of Liminal Passage during a summon | UI/Driver/Console.lua:314 | sentence |  |  | glossary: summon |
| Scroll abuse blocked | UI/Driver/Console.lua:316 | label |  |  |  |
| %s · Mage (Auto-kicked & blocked) | UI/Driver/Console.lua:317 | format | s |  | glossary: mage |
| Scroll cast detected | UI/Driver/Console.lua:321 (+1) | label |  |  |  |
| %s · Mage is casting Scroll of Liminal Passage | UI/Driver/Console.lua:322 | format | s |  | glossary: mage |
| Booked for a summon, not a scroll hop. | UI/Driver/Console.lua:323 | sentence |  |  | glossary: summon |
| Arrived early (warn only) | UI/Driver/Console.lua:326 | sentence |  |  |  |
| This Mage arrived without a summon (could be a flight or city portal). | UI/Driver/Console.lua:327 | sentence |  |  | glossary: mage, portal, summon |
| Ask hop fee (%s) | UI/Driver/Console.lua:347 | format | s |  |  |
| Unblock | UI/Driver/Console.lua:347 (+2) | label |  |  |  |
| Kick & Block | UI/Driver/Console.lua:389 (+1) | label |  |  |  |
| not the group's leader | UI/Driver/Console.lua:389 | label |  |  | glossary: group |
| Ask hop fee (%s) by trade | UI/Driver/Console.lua:411 | format | s |  |  |
| %s is still in the group. Right-click their portrait to remove them. | UI/Driver/Console.lua:848 | format | s |  | glossary: group |
| no frame | UI/Driver/Console.lua:942 (+1) | label |  |  |  |
| Hide the driver window. | UI/Driver/Console.lua:1312 | sentence |  |  | glossary: driver |
| Wuber Drive | UI/Driver/Console.lua:1315 | label |  |  |  |
| Back to your driver console. | UI/Driver/Screens.lua:109 (+12) | sentence |  |  | glossary: driver |
| Clicks the portal | UI/Driver/Wizard.lua:37 | label |  |  | glossary: portal |
| Summons and clicks | UI/Driver/Wizard.lua:37 | label |  |  | glossary: summon |
| Waiting | UI/Driver/Wizard.lua:74 (+2) | label |  |  |  |
| Said no | UI/Driver/Wizard.lua:75 (+2) | label |  |  |  |
| Add anyway | UI/Driver/Wizard.lua:81 (+1) | label |  |  |  |
| No answer? Press %s. | UI/Driver/Wizard.lua:81 | format | s |  |  |
| No answer? The question waits on their Drive tab. Not there? Look under Blocked, and under Blocked drivers in Settings. | UI/Driver/Wizard.lua:99 | sentence |  |  | glossary: driver |
| Joined | UI/Driver/Wizard.lua:115 (+2) | label |  |  |  |
| Crew offer sent to %s | UI/Driver/Wizard.lua:134 | format | s |  | glossary: crew |
| That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm. | UI/Driver/Wizard.lua:137 (+1) | sentence |  |  |  |
| Only your driver can add people | UI/Driver/Wizard.lua:139 | sentence |  |  | glossary: driver |
| Sends them a crew offer. They click Yes in their Wuber. No answer? You can add them anyway as a clicker. | UI/Driver/Wizard.lua:250 | sentence |  |  | glossary: crew |
| Trusts them on this window only: they're never treated as a rider. They don't get the portal call. | UI/Driver/Wizard.lua:251 | sentence |  |  | glossary: portal, rider |
| A Warlock: summons and clicks the portal. | UI/Driver/Wizard.lua:285 | sentence |  |  | glossary: portal, summon, warlock |
| Any other class: clicks the portal. | UI/Driver/Wizard.lua:285 | sentence |  |  | glossary: portal |
| No Wuber? | UI/Driver/Wizard.lua:290 | sentence |  |  |  |
| Rider? | UI/Driver/Wizard.lua:293 | sentence |  |  | glossary: rider |
| Sends a crew offer to this player. They click Yes in their Wuber. Someone without Wuber can be added anyway as a clicker. | UI/Driver/Wizard.lua:307 | sentence |  |  | glossary: crew |
| Add by name | UI/Driver/Wizard.lua:308 | label |  |  |  |
| Name or Name-Realm | UI/Driver/Wizard.lua:309 | label |  |  |  |
| A player who isn't in your group yet: type their name (with -Realm if they're on another realm). | UI/Driver/Wizard.lua:310 | sentence |  |  | glossary: group |
| Riders don't see you until your crew is complete. | UI/Driver/Wizard.lua:376 | sentence |  |  | glossary: crew, rider |
| Fills in /invite: type their name and press Enter. | UI/Driver/Wizard.lua:382 | sentence |  |  |  |
| Invite a friend | UI/Driver/Wizard.lua:382 | label |  |  |  |
| No thanks | UI/Driver/Wizard.lua:402 (+3) | label |  |  |  |
| Says no. Nothing changes for you. | UI/Driver/Wizard.lua:402 (+2) | sentence |  |  |  |
| Wuber invites and whispers riders for you. | UI/Driver/Wizard.lua:419 | sentence |  |  | glossary: rider, whisper |
| Everybody listed here is your clicker: they click the portal and never pay. Then you're open for riders. | UI/Driver/Wizard.lua:421 | sentence |  |  | glossary: portal, rider |
| You need %d clicker | UI/Driver/Wizard.lua:428 (+1) | plural | d |  |  |
| You need %d clickers | UI/Driver/Wizard.lua:428 (+1) | plural | d |  |  |
| You're ready to drive! | UI/Driver/Wizard.lua:448 | sentence |  |  |  |
| Invite friends or your own characters to your group. | UI/Driver/Wizard.lua:461 | sentence |  |  | glossary: group |
| Add all | UI/Driver/Wizard.lua:467 | label |  |  |  |
| Tick the Warlocks who summon. The first one summons; when they can't, the next one does. | UI/Driver/Wizard.lua:492 | sentence |  |  | glossary: summon, warlock |
| summons first | UI/Driver/Wizard.lua:508 | label |  |  | glossary: summon |
| summons second | UI/Driver/Wizard.lua:508 | label |  |  | glossary: summon |
| summons third | UI/Driver/Wizard.lua:508 | label |  |  | glossary: summon |
| summons %s | UI/Driver/Wizard.lua:509 (+1) | format | s |  | glossary: summon |
| not heard lately | UI/Driver/Wizard.lua:515 (+1) | label |  |  |  |
| You (%s) | UI/Driver/Wizard.lua:518 (+1) | format | s |  |  |
| Tick to summon | UI/Driver/Wizard.lua:519 | label |  |  | glossary: summon |
| A Warlock with Wuber: their big button summons when it's their turn. | UI/Driver/Wizard.lua:522 | sentence |  |  | glossary: summon, warlock |
| Your Wuber can't hear theirs: when it's their turn, your big button asks them in party chat to summon the rider. | UI/Driver/Wizard.lua:523 | sentence |  |  | glossary: party, rider, summon |
| caster toggle: Summons | UI/Driver/Wizard.lua:526 | context |  |  | glossary: summon |
| On: you summon too. The first in the list summons first. | UI/Driver/Wizard.lua:527 | sentence |  |  | glossary: summon |
| On: this Warlock summons. The first in the list summons; when they can't, the next one does. | UI/Driver/Wizard.lua:528 | sentence |  |  | glossary: summon, warlock |
| Earlier | UI/Driver/Wizard.lua:534 | label |  |  |  |
| Later | UI/Driver/Wizard.lua:534 (+2) | label |  |  |  |
| Summons earlier. | UI/Driver/Wizard.lua:535 | sentence |  |  | glossary: summon |
| Summons later. | UI/Driver/Wizard.lua:536 | sentence |  |  | glossary: summon |
| No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here. | UI/Driver/Wizard.lua:545 | sentence |  |  | glossary: crew, warlock |
| Tick at least one Warlock. | UI/Driver/Wizard.lua:547 | sentence |  |  | glossary: warlock |
| Whoever clicks first | UI/Driver/Wizard.lua:553 | label |  |  |  |
| On: whoever clicks first summons. Click again for the order above. | UI/Driver/Wizard.lua:554 | sentence |  |  | glossary: summon |
| Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose. | UI/Driver/Wizard.lua:560 | sentence |  |  | glossary: summon |
| Finish the setup and go back to your console. Press Open there to take riders. | UI/Driver/Wizard.lua:561 | sentence |  |  | glossary: rider |
| %s added as a clicker | UI/Driver/Wizard.lua:616 (+1) | format | s |  |  |
| Type a name first | UI/Driver/Wizard.lua:633 | label |  |  |  |
| no summoner | UI/Driver/Crew.lua:31 | label |  |  |  |
| %d clicker | UI/Driver/Crew.lua:32 | plural | d |  |  |
| %d clickers | UI/Driver/Crew.lua:32 | plural | d |  |  |
| Stations | UI/Driver/Crew.lua:52 | label |  |  | glossary: station |
| one price for all | UI/Driver/Crew.lua:52 | label |  |  |  |
| Your crew's summoners stand in different places. Each Warlock summons riders who want the place they stand in. | UI/Driver/Crew.lua:53 | sentence |  |  | glossary: crew, rider, summon, warlock |
|  · away | UI/Driver/Crew.lua:62 | label |  |  |  |
|  · off | UI/Driver/Crew.lua:62 | label |  |  |  |
|  · ready | UI/Driver/Crew.lua:62 | label |  |  |  |
|  · riders bring a clicker | UI/Driver/Crew.lua:62 | sentence |  |  | glossary: rider |
| A summoner and two more to click the portal are there. | UI/Driver/Crew.lua:64 | sentence |  |  | glossary: portal |
| Fewer than three there: riders are asked to bring a friend to click the portal. | UI/Driver/Crew.lua:65 | sentence |  |  | glossary: portal, rider |
| Summon here | UI/Driver/Crew.lua:69 | label |  |  | glossary: summon |
| On: riders who want %s are summoned there. Off: they're told the places you do summon to. | UI/Driver/Crew.lua:70 | format | s |  | glossary: rider, summon |
| driver | UI/Driver/Crew.lua:83 | label |  |  | glossary: driver |
| clicks by hand | UI/Driver/Crew.lua:88 | label |  |  |  |
| not in your group | UI/Driver/Crew.lua:98 | label |  |  | glossary: group |
| Their Wuber can't talk to yours, or they don't have it. They still count as a clicker: they click the portal themselves. | UI/Driver/Crew.lua:122 | sentence |  |  | glossary: portal |
| Takes them out of your crew. They're told, and are treated like anyone else again. | UI/Driver/Crew.lua:126 | sentence |  |  | glossary: crew |
| This is my own character | UI/Driver/Crew.lua:134 (+1) | label |  |  |  |
| Just you | UI/Driver/Crew.lua:148 | label |  |  |  |
| Fair split | UI/Driver/Crew.lua:172 (+2) | label |  |  |  |
| How the shift's gold is split | UI/Driver/Crew.lua:174 | sentence |  |  |  |
| Shown on the end-of-shift card. | UI/Driver/Crew.lua:174 | sentence |  |  |  |
| By clicks: Warlocks share their part by summons, clickers by portal clicks. Equal: everyone gets the same. Wuber never moves gold: pay your clickers by trade. | UI/Driver/Crew.lua:175 | sentence |  |  | glossary: portal, summon, warlock |
| By clicks | UI/Driver/Crew.lua:178 | label |  |  |  |
| Warlocks share by summons, clickers by clicks. | UI/Driver/Crew.lua:178 | sentence |  |  | glossary: summon, warlock |
| Equal | UI/Driver/Crew.lua:179 | label |  |  |  |
| Everyone who helped gets the same. | UI/Driver/Crew.lua:179 | sentence |  |  |  |
| Warlocks' part | UI/Driver/Crew.lua:186 | label |  |  | glossary: warlock |
| with the By clicks rule | UI/Driver/Crew.lua:186 | label |  |  |  |
| How much of the shift's gold goes to the Warlocks. The rest goes to the clickers. | UI/Driver/Crew.lua:187 | sentence |  |  | glossary: warlock |
| %d%% | UI/Driver/Crew.lua:190 (+1) | format | d |  |  |
| You're in %s's crew: you get the call to click the portal, and their invites are accepted for you. | UI/Driver/Crew.lua:205 | format | s |  | glossary: crew, portal |
| Crew ready | UI/Driver/Crew.lua:208 | label |  |  | glossary: crew |
| In your crew | UI/Driver/Crew.lua:210 | label |  |  | glossary: crew |
| You stop helping this driver. Click twice. | UI/Driver/Crew.lua:218 (+1) | sentence |  |  | glossary: driver |
| Click again to leave | UI/Driver/Crew.lua:219 (+1) | label |  |  |  |
| In your group | UI/Driver/Crew.lua:224 | label |  |  | glossary: group |
| %s is out of your crew | UI/Driver/Crew.lua:260 | format | s |  | glossary: crew |
| No more riders for %s | UI/Driver/Crew.lua:267 | format | s |  | glossary: rider |
| Summoning at %s again | UI/Driver/Crew.lua:267 | format | s |  |  |
| Notes go to %s once it marks this window too | UI/Driver/Crew.lua:274 (+1) | format | s |  |  |
| Notes no longer go to %s | UI/Driver/Crew.lua:275 (+1) | format | s |  |  |
| You left the crew | UI/Driver/Crew.lua:289 (+1) | label |  |  | glossary: crew |
| Greeting | UI/Driver/Messages.lua:27 | label |  |  |  |
| when you start their summon | UI/Driver/Messages.lua:27 | sentence |  |  | glossary: summon |
| when someone asks what it costs | UI/Driver/Messages.lua:28 | sentence |  |  |  |
| Offer | UI/Driver/Messages.lua:29 | label |  |  |  |
| to a buyer in public chat, with the invite | UI/Driver/Messages.lua:29 | sentence |  |  |  |
| Welcome, please pay | UI/Driver/Messages.lua:30 | label |  |  |  |
| when they land | UI/Driver/Messages.lua:30 | label |  |  |  |
| Thanks | UI/Driver/Messages.lua:31 | label |  |  |  |
| when they have paid | UI/Driver/Messages.lua:31 | label |  |  |  |
| Thanks for the tip | UI/Driver/Messages.lua:32 | label |  |  | glossary: tip |
| when they pay more than your price | UI/Driver/Messages.lua:32 | sentence |  |  |  |
| Paid too little | UI/Driver/Messages.lua:33 | label |  |  |  |
| when the trade is short | UI/Driver/Messages.lua:33 | label |  |  |  |
| Already in a group | UI/Driver/Messages.lua:34 | label |  |  | glossary: group |
| when they can't be invited | UI/Driver/Messages.lua:34 | sentence |  |  |  |
| to a blocked player who asks | UI/Driver/Messages.lua:35 | sentence |  |  |  |
| Oops, wrong invite | UI/Driver/Messages.lua:37 (+1) | label |  |  |  |
| when you undo a wrong invite | UI/Driver/Messages.lua:37 | sentence |  |  |  |
| My advert line | UI/Driver/Messages.lua:38 | label |  |  |  |
| in public chat when you click Advertise | UI/Driver/Messages.lua:38 | sentence |  |  |  |
| when we don't know the place | UI/Driver/Messages.lua:40 | sentence |  |  |  |
| Ask a summoner | UI/Driver/Messages.lua:41 | label |  |  |  |
| chat, to a Warlock without Wuber | UI/Driver/Messages.lua:41 | sentence |  |  | glossary: warlock |
| Raid: summon coming | UI/Driver/Messages.lua:42 | label |  |  | glossary: raid, summon |
| whisper to the raider | UI/Driver/Messages.lua:42 | label |  |  | glossary: whisper |
| Raid: click the portal | UI/Driver/Messages.lua:43 | label |  |  | glossary: portal, raid |
| a raid chat line | UI/Driver/Messages.lua:43 | label |  |  | glossary: raid |
| Get Wuber | UI/Driver/Messages.lua:45 (+2) | label |  |  |  |
| on your next big-button click after you pick it in a rider's Options | UI/Driver/Messages.lua:45 | sentence |  |  | glossary: rider |
| to the first rider waiting in your line | UI/Driver/Messages.lua:47 | sentence |  |  | glossary: rider |
| Send the greeting by itself | UI/Driver/Messages.lua:54 | sentence |  |  |  |
| Wuber whispers it to your rider without your click, when you start their summon. | UI/Driver/Messages.lua:54 | sentence |  |  | glossary: rider, summon, whisper |
| Only to a rider who asked you and is in your group. Skipped when it cannot go, like in combat. Off: your click sends it. | UI/Driver/Messages.lua:55 | sentence |  |  | glossary: group, rider |
| Send the pay reminder by itself | UI/Driver/Messages.lua:56 | sentence |  |  |  |
| Wuber whispers it to your rider without your click, 25 seconds after they land, once per ride. | UI/Driver/Messages.lua:56 | sentence |  |  | glossary: ride, rider, whisper |
| Only to a rider who asked you and is in your group. When it cannot go by itself, for example in combat, it waits for your click as before. Off: your click sends it. | UI/Driver/Messages.lua:57 | sentence |  |  | glossary: group, rider |
| Send You're next by itself | UI/Driver/Messages.lua:58 | sentence |  |  |  |
| Wuber whispers it without your click to a rider without the app who is first in your line and has waited 10 seconds, once per ride. | UI/Driver/Messages.lua:58 | sentence |  |  | glossary: ride, rider, whisper |
| Only to a rider who whispered you and waits for room. Skipped when it cannot go, such as in combat. Off: never sent. | UI/Driver/Messages.lua:59 | sentence |  |  | glossary: rider |
| Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you, so riders find you. | UI/Driver/Messages.lua:62 | sentence |  |  | glossary: rider |
| dan rider | UI/Driver/Messages.lua:135 | label |  |  | glossary: rider |
| %s takes the gold, so Wuber uses its own words. | UI/Driver/Messages.lua:191 | format | s |  |  |
| The spam check would refuse this (%s). Change the words. | UI/Driver/Messages.lua:222 | format | s |  |  |
| The name riders see | UI/Driver/Messages.lua:227 | label |  |  | glossary: rider |
| The rider's name | UI/Driver/Messages.lua:227 | label |  |  | glossary: rider |
| Where you summon to | UI/Driver/Messages.lua:227 | label |  |  | glossary: summon |
| The word riders whisper | UI/Driver/Messages.lua:228 | label |  |  | glossary: rider, whisper |
| What they paid | UI/Driver/Messages.lua:228 | label |  |  |  |
| What they still owe | UI/Driver/Messages.lua:228 | label |  |  |  |
| Your guild's name | UI/Driver/Messages.lua:228 | label |  |  |  |
| Every place your crew summons to | UI/Driver/Messages.lua:229 | sentence |  |  | glossary: crew, summon |
| Who they trade the gold to | UI/Driver/Messages.lua:229 | sentence |  |  |  |
| Why they're blocked | UI/Driver/Messages.lua:229 | label |  |  |  |
| The Warlock who summons them | UI/Driver/Messages.lua:230 | sentence |  |  | glossary: summon, warlock |
| Who summons | UI/Driver/Messages.lua:230 | label |  |  | glossary: summon |
| %s. For example: %s.\nClick to put it where the cursor is. | UI/Driver/Messages.lua:235 | format | s s |  |  |
| %s.\nClick to put it where the cursor is. | UI/Driver/Messages.lua:237 | format | s |  |  |
| + Name | UI/Driver/Messages.lua:338 | label |  |  |  |
| + Place | UI/Driver/Messages.lua:338 | label |  |  |  |
| + Price | UI/Driver/Messages.lua:338 (+1) | label |  |  |  |
| Sent %s. | UI/Driver/Messages.lua:364 (+1) | format | s |  |  |
| Sent %s. Wuber adds %s in front. | UI/Driver/Messages.lua:364 | format | s s |  |  |
| As the rider reads it | UI/Driver/Messages.lua:366 | label |  |  | glossary: rider |
| Exactly what Wuber whispers, here for a made-up rider called Dan. | UI/Driver/Messages.lua:367 | sentence |  |  | glossary: rider, whisper |
| Preview | UI/Driver/Messages.lua:367 | label |  |  |  |
| Your message | UI/Driver/Messages.lua:373 | label |  |  |  |
| Type it as you'd say it. Click a chip below to put in the rider's name, your price and so on. | UI/Driver/Messages.lua:374 | sentence |  |  | glossary: rider |
| Click to add | UI/Driver/Messages.lua:376 | label |  |  |  |
| During WUBER HOUR Wuber posts its own line instead of yours. | UI/Driver/Messages.lua:387 | sentence |  |  |  |
| Reset to default | UI/Driver/Messages.lua:391 (+1) | label |  |  |  |
| Puts back Wuber's own wording for this message (your crew gets it too if you lead the crew). | UI/Driver/Messages.lua:392 | sentence |  |  | glossary: crew |
| Uses this message from now on. If you lead the crew, every window of your crew uses it too. | UI/Driver/Messages.lua:395 | sentence |  |  | glossary: crew |
| The coloured words fill themselves in. | UI/Driver/Messages.lua:402 | sentence |  |  |  |
| Back to the usual words | UI/Driver/Messages.lua:403 | label |  |  |  |
| The public line the Advertise button posts. Change its words here. | UI/Driver/Messages.lua:418 | sentence |  |  |  |
| More messages | UI/Driver/Messages.lua:429 | label |  |  |  |
| Sent %s. Click to change it.\n\n%s | UI/Driver/Messages.lua:440 | format | s s |  |  |
| %d player | UI/Driver/Messages.lua:470 | plural | d |  |  |
| %d players | UI/Driver/Messages.lua:470 | plural | d |  |  |
| Players Wuber won't invite or summon. Your crew shares this list. | UI/Driver/Messages.lua:472 | sentence |  |  | glossary: crew, summon |
| Search | UI/Driver/Messages.lua:474 (+1) | label |  |  |  |
| Type a name | UI/Driver/Messages.lua:474 | label |  |  |  |
| Type part of a name. | UI/Driver/Messages.lua:474 (+1) | sentence |  |  |  |
| They won't be invited or summoned again by your crew. Undo it in Blocked. | UI/Driver/Messages.lua:476 (+2) | sentence |  |  | glossary: crew |
| blocked | UI/Driver/Messages.lua:485 | label |  |  |  |
| Blocked: %s | UI/Driver/Messages.lua:486 (+1) | format | s |  |  |
| no reason given | UI/Driver/Messages.lua:486 (+1) | label |  |  |  |
| They can ask you for summons again. Your crew is told too. | UI/Driver/Messages.lua:487 (+1) | sentence |  |  | glossary: crew, summon |
| Nobody by that name. | UI/Driver/Messages.lua:492 (+1) | sentence |  |  |  |
| Nobody blocked | UI/Driver/Messages.lua:494 | label |  |  |  |
| Type a name above and click Block. Riders who leave without paying are not blocked by themselves: that switch is off in Settings. | UI/Driver/Messages.lua:495 | sentence |  |  | glossary: rider |
| Type a name above and click Block. Riders who leave without paying are blocked by themselves. | UI/Driver/Messages.lua:496 | sentence |  |  | glossary: rider |
| refused | UI/Driver/Messages.lua:593 (+3) | label |  |  |  |
| Back to Wuber's own words | UI/Driver/Messages.lua:599 (+2) | sentence |  |  |  |
| Saved | UI/Driver/Messages.lua:599 (+2) | label |  |  |  |
| Saved · your crew uses it too | UI/Driver/Messages.lua:599 (+1) | sentence |  |  | glossary: crew |
| Couldn't reset it | UI/Driver/Messages.lua:652 | label |  |  |  |
| %s can ride with you again | UI/Driver/Messages.lua:704 (+1) | format | s |  | glossary: ride |
| %d more: search by name | UI/Driver/Messages.lua:1260 (+1) | format | d |  |  |
| Scroll for %d more | UI/Driver/Messages.lua:1261 (+1) | format | d |  |  |
| Summons to {dest}, {price}. | UI/Driver/Messages.lua:150 | pending, sentence |  |  | glossary: summon |
| Summons, {price}. | UI/Driver/Messages.lua:150 | pending, sentence |  |  | glossary: summon |
| Fri | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| Mon | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| Sat | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| Sun | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| Thu | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| Tue | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| Wed | UI/Driver/Earnings.lua:28 (+1) | label |  |  |  |
| average, last 30 days | UI/Driver/Earnings.lua:39 | label |  |  |  |
| average, last 7 days | UI/Driver/Earnings.lua:39 | label |  |  |  |
| average, today | UI/Driver/Earnings.lua:39 | label |  |  |  |
| %s h | UI/Driver/Earnings.lua:64 (+1) | format | s |  |  |
| 30 days | UI/Driver/Earnings.lua:78 | label |  |  |  |
| 7 days | UI/Driver/Earnings.lua:78 | label |  |  |  |
| All time | UI/Driver/Earnings.lua:79 | label |  |  |  |
| %d click | UI/Driver/Earnings.lua:130 | plural | d |  |  |
| %d clicks | UI/Driver/Earnings.lua:130 | plural | d |  |  |
| Nobody summoned or clicked: it all goes to the driver. | UI/Driver/Earnings.lua:147 | sentence |  |  | glossary: driver |
| Nobody clicked: the Warlocks share it all by summons. Silver left over goes to the driver. | UI/Driver/Earnings.lua:148 | sentence |  |  | glossary: driver, summon, warlock |
| Nobody summoned: the clickers share it all by clicks. Silver left over goes to the driver. | UI/Driver/Earnings.lua:149 | sentence |  |  | glossary: driver |
| Everyone who helped gets the same. Silver left over goes to the driver. | UI/Driver/Earnings.lua:150 | sentence |  |  | glossary: driver |
| Warlocks %d%%, clickers %d%%. | UI/Driver/Earnings.lua:152 | format | d d |  | glossary: warlock |
| Warlocks share %d%% by summons, clickers %d%% by clicks. Silver left over goes to the driver. | UI/Driver/Earnings.lua:153 | format | d d |  | glossary: driver, summon, warlock |
| nothing yet | UI/Driver/Earnings.lua:274 | label |  |  |  |
| open %s | UI/Driver/Earnings.lua:276 | format | s |  |  |
| %d rider asked | UI/Driver/Earnings.lua:277 (+2) | plural | d |  | glossary: rider |
| %d riders asked | UI/Driver/Earnings.lua:277 (+2) | plural | d |  | glossary: rider |
| Best hours, last %s days | UI/Driver/Earnings.lua:298 | format | s |  |  |
| Peak hours | UI/Driver/Earnings.lua:299 | label |  |  |  |
| Each square is one hour of one weekday: the stronger, the more you earned per hour open. Outlined squares: riders asked while you were closed. Click a square for its numbers. | UI/Driver/Earnings.lua:300 | sentence |  |  | glossary: rider |
| Open for a few hours and your best times light up here. | UI/Driver/Earnings.lua:301 | sentence |  |  |  |
| heat map key: less | UI/Driver/Earnings.lua:302 (+1) | context |  |  |  |
| heat map key: more | UI/Driver/Earnings.lua:303 (+1) | context |  |  |  |
| Click a square for its numbers. | UI/Driver/Earnings.lua:326 | sentence |  |  |  |
| never open at this hour | UI/Driver/Earnings.lua:337 | label |  |  |  |
| not enough time open yet | UI/Driver/Earnings.lua:337 | label |  |  |  |
| %s open | UI/Driver/Earnings.lua:340 (+1) | format | s |  |  |
| Gold an hour, by time of day | UI/Driver/Earnings.lua:365 | sentence |  |  |  |
| Hollow: under 30 min open | UI/Driver/Earnings.lua:367 | sentence |  |  |  |
| target %s | UI/Driver/Earnings.lua:370 (+1) | format | s |  |  |
| Best shift: %s on %s | UI/Driver/Earnings.lua:382 | format | s s |  |  |
| %2$s from %1$d ride | UI/Driver/Earnings.lua:385 | plural | 2$s 1$d |  | glossary: ride |
| %2$s from %1$d rides | UI/Driver/Earnings.lua:385 | plural | 2$s 1$d |  | glossary: ride |
| an hour open | UI/Driver/Earnings.lua:398 | label |  |  |  |
| above your %s target | UI/Driver/Earnings.lua:399 | format | s |  |  |
| Open for a while to see what you make an hour. | UI/Driver/Earnings.lua:400 | sentence |  |  |  |
| gratuity: %s tips | UI/Driver/Earnings.lua:404 | context | s |  | glossary: tip |
| Gold per open hour | UI/Driver/Earnings.lua:406 | label |  |  |  |
| Gold earned divided by the hours you were open (not paused): the number to beat.\n\n | UI/Driver/Earnings.lua:407 | sentence |  |  |  |
| Riders seen asking: %d for your place, %d in all. Wuber requests: %d (%d declined). Most rival drivers online: %d. | UI/Driver/Earnings.lua:408 | format | d d d d d |  | glossary: driver, rider |
| Best hour, last 7 days: %s · %s an hour | UI/Driver/Earnings.lua:410 | format | s s |  |  |
| Fair split, this shift | UI/Driver/Earnings.lua:419 | label |  |  |  |
| so far | UI/Driver/Earnings.lua:419 | label |  |  |  |
| This shift | UI/Driver/Earnings.lua:420 | label |  |  |  |
| Who summoned and who clicked the portal since you opened. You all see the same numbers. | UI/Driver/Earnings.lua:421 | sentence |  |  | glossary: portal |
| Thank-yous | UI/Driver/Earnings.lua:436 | label |  |  |  |
| %s: %s | UI/Driver/Earnings.lua:444 | format | s s |  |  |
| Tonight: %s | UI/Driver/Earnings.lua:455 | format | s |  |  |
| Tonight: off | UI/Driver/Earnings.lua:455 | label |  |  |  |
| Set goal | UI/Driver/Earnings.lua:457 | label |  |  |  |
| Since midnight. | UI/Driver/Earnings.lua:490 | sentence |  |  |  |
| The last seven days. | UI/Driver/Earnings.lua:491 | sentence |  |  |  |
| The last thirty days. | UI/Driver/Earnings.lua:492 | sentence |  |  |  |
| Every ride Wuber has saved. | UI/Driver/Earnings.lua:493 | sentence |  |  | glossary: ride |
| Rides this character's window was paid for. | UI/Driver/Earnings.lua:496 | sentence |  |  | glossary: ride |
| Every ride your crew took, whoever was paid. | UI/Driver/Earnings.lua:497 | sentence |  |  | glossary: crew, ride |
| Click again to reset | UI/Driver/Earnings.lua:508 | label |  |  |  |
| Reset stats | UI/Driver/Earnings.lua:508 | label |  |  |  |
| Sets the counters of /wuber drive stats and of this session back to zero (click twice). The totals here come from the hour-by-hour log, which stays. | UI/Driver/Earnings.lua:509 | sentence |  |  |  |
| Top window | UI/Driver/Earnings.lua:528 | label |  |  |  |
| Your best three hours in a row, by gold per open hour. Open then. | UI/Driver/Earnings.lua:529 | sentence |  |  |  |
| Try %s %s | UI/Driver/Earnings.lua:538 | format | s s |  |  |
| Riders asked for summons at this hour while you were closed. | UI/Driver/Earnings.lua:539 | sentence |  |  | glossary: rider, summon |
| Try this hour | UI/Driver/Earnings.lua:539 | label |  |  |  |
| My target per hour | UI/Driver/Earnings.lua:544 | label |  |  |  |
| The gold per open hour you aim for: the dotted line on the Earnings chart. | UI/Driver/Earnings.lua:544 | sentence |  |  |  |
| for the Earnings chart | UI/Driver/Earnings.lua:544 | label |  |  |  |
| %dg / hour | UI/Driver/Earnings.lua:551 | format | d |  |  |
| Counts reset | UI/Driver/Earnings.lua:616 | label |  |  |  |
| newest %s | UI/Driver/Demand.lua:152 (+3) | format | s |  |  |
| No driver | UI/Driver/Demand.lua:158 | label |  |  | glossary: driver |
| Crowded | UI/Driver/Demand.lua:160 | label |  |  |  |
| offered %s | UI/Driver/Demand.lua:176 | format | s |  |  |
| %d asked this hour | UI/Driver/Demand.lua:194 (+2) | format | d |  |  |
| 0 waiting | UI/Driver/Demand.lua:196 (+1) | label |  |  |  |
| 0 drivers | UI/Driver/Demand.lua:200 (+1) | label |  |  | glossary: driver |
| %d rider wants it | UI/Driver/Demand.lua:201 (+1) | plural | d |  | glossary: rider |
| %d riders want it | UI/Driver/Demand.lua:201 (+1) | plural | d |  | glossary: rider |
| %d busy | UI/Driver/Demand.lua:250 | format | d |  |  |
| %d wanted | UI/Driver/Demand.lua:251 | format | d |  |  |
| and %d more | UI/Driver/Demand.lua:481 | format | d |  |  |
| Drivers wanted: %s. Nobody is open there. | UI/Driver/Demand.lua:482 | format | s |  | glossary: driver |
| Drivers wanted: %d riders asked, nobody is open. | UI/Driver/Demand.lua:489 (+1) | plural | d |  | glossary: driver, rider |
| Opens your price and place with %s chosen. Riders who wanted it hear you serve it. | UI/Driver/Demand.lua:518 | format | s |  | glossary: rider |
| Travel to %s first. Wuber summons riders to where you stand. | UI/Driver/Demand.lua:521 | format | s |  | glossary: rider, summon |
| Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours. | UI/Driver/Demand.lua:524 | sentence |  |  | glossary: driver, rider, summon |
| Places right now | UI/Driver/Demand.lua:549 (+3) | label |  |  |  |
| Where riders are waiting or asking | UI/Driver/Demand.lua:550 (+1) | sentence |  |  | glossary: rider |
| Shows places your Wuber heard right now and in the last hour. Prices are what other open drivers list — your price is always yours. | UI/Driver/Demand.lua:551 | sentence |  |  | glossary: driver |
| Busy & few drivers | UI/Driver/Demand.lua:559 | label |  |  | glossary: driver |
| Most waiting | UI/Driver/Demand.lua:559 | label |  |  |  |
| No driver yet | UI/Driver/Demand.lua:559 | label |  |  | glossary: driver |
| Sort places by this view. | UI/Driver/Demand.lua:560 | sentence |  |  |  |
| (you are here) | UI/Driver/Demand.lua:571 | label |  |  |  |
| Opens your price and place with %s chosen. Your price stays yours. | UI/Driver/Demand.lua:575 | format | s |  |  |
| Serve it | UI/Driver/Demand.lua:575 (+2) | label |  |  |  |
| Go there | UI/Driver/Demand.lua:577 (+1) | label |  |  |  |
| Every active place has a driver right now. | UI/Driver/Demand.lua:585 | sentence |  |  | glossary: driver |
| No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here. | UI/Driver/Demand.lua:587 | sentence |  |  |  |
| What riders want | UI/Driver/Demand.lua:594 (+2) | label |  |  | glossary: rider |
| Places nobody summons to right now | UI/Driver/Demand.lua:595 | sentence |  |  | glossary: summon |
| Riders still pay your price. Wuber never moves gold. | UI/Driver/Demand.lua:596 | sentence |  |  | glossary: rider |
| %d rider | UI/Driver/Demand.lua:604 (+2) | plural | d |  | glossary: rider |
| %d riders | UI/Driver/Demand.lua:604 (+2) | plural | d |  | glossary: rider |
| Riders want to go here and nobody summons there. They pay your price. | UI/Driver/Demand.lua:606 | sentence |  |  | glossary: rider, summon |
| Go there to serve them. Wuber summons riders to where you stand. | UI/Driver/Demand.lua:609 | sentence |  |  | glossary: rider, summon |
| Nobody is asking for a place right now. | UI/Driver/Demand.lua:613 | sentence |  |  |  |
| %d rider wants %s | UI/Driver/Demand.lua:650 (+1) | plural | d s |  | glossary: rider |
| %d riders want %s | UI/Driver/Demand.lua:650 (+1) | plural | d s |  | glossary: rider |
| Places riders want and nobody summons to. Click to see them all. | UI/Driver/Demand.lua:651 | sentence |  |  | glossary: rider, summon |
| No driver heard there right now | UI/Driver/Demand.lua:653 (+1) | sentence |  |  | glossary: driver |
| Where to drive now | UI/Driver/Demand.lua:670 | label |  |  |  |
| Two or more riders asked for this place, and your Wuber hears no driver there. It only knows what it heard in the last 30 minutes: riders may have left since. | UI/Driver/Demand.lua:671 | sentence |  |  | glossary: driver, rider |
| See all places Wuber hears right now and in the last hour. | UI/Driver/Demand.lua:707 | sentence |  |  |  |
| See all | UI/Driver/Demand.lua:708 (+1) | label |  |  |  |
| Go to %s to serve them: Wuber summons riders to where you stand | UI/Driver/Demand.lua:754 | format | s |  | glossary: rider, summon |
| One open driver in %s asks %s now | UI/Driver/Sheets.lua:73 (+1) | format | s s |  | glossary: driver |
| Open drivers in %s now (%d): lowest %s, middle %s, highest %s | UI/Driver/Sheets.lua:74 | format | s d s s s |  | glossary: driver |
| No other open drivers in %s. Across all places: one asks %s | UI/Driver/Sheets.lua:78 | format | s s |  | glossary: driver |
| No other open drivers in %s. Across all places: lowest %s, middle %s, highest %s | UI/Driver/Sheets.lua:79 | format | s s s s |  | glossary: driver |
| One open driver asks %s now | UI/Driver/Sheets.lua:83 | format | s |  | glossary: driver |
| Open drivers now: lowest %s, middle %s, highest %s | UI/Driver/Sheets.lua:84 | format | s s s |  | glossary: driver |
| Summon riders to this place. | UI/Driver/Sheets.lua:207 | sentence |  |  | glossary: rider, summon |
| Others in %s ask %s | UI/Driver/Sheets.lua:221 | format | s s |  |  |
| Others in %s ask %s to %s | UI/Driver/Sheets.lua:222 | format | s s s |  |  |
| Where I stand | UI/Driver/Sheets.lua:233 (+2) | label |  |  |  |
| Leave it empty to use where you stand. | UI/Driver/Sheets.lua:241 | sentence |  |  |  |
| Pick a place by name: only listed while you stand there. | UI/Driver/Sheets.lua:242 (+1) | sentence |  |  |  |
| You're in %s, so riders see %s. | UI/Driver/Sheets.lua:248 | format | s s |  | glossary: rider |
| Your Warlock is in %s, so riders see %s. | UI/Driver/Sheets.lua:250 | format | s s |  | glossary: rider, warlock |
| Wuber's lowest fare is %s | UI/Driver/Sheets.lua:260 | format | s |  | glossary: fare |
| My price | UI/Driver/Sheets.lua:261 | label |  |  |  |
| What one summon costs. Type 1g, 1g 50s or 2g, then Enter or Save. Wuber's lowest fare is 1g. | UI/Driver/Sheets.lua:262 | sentence |  |  | glossary: fare, summon |
| Type it like 1g, 1g 50s or 2g | UI/Driver/Sheets.lua:274 | sentence |  |  |  |
| Wuber's lowest fare is %s: it'll be %s | UI/Driver/Sheets.lua:276 | format | s s |  | glossary: fare |
| Each Warlock summons to where they stand | UI/Driver/Sheets.lua:303 | sentence |  |  | glossary: summon, warlock |
| Right now: %s | UI/Driver/Sheets.lua:303 | format | s |  |  |
| Summon to | UI/Driver/Sheets.lua:305 | label |  |  | glossary: summon |
| Also called | UI/Driver/Sheets.lua:309 (+1) | label |  |  |  |
| Name riders see | UI/Driver/Sheets.lua:312 (+1) | label |  |  | glossary: rider |
| That name looks like spam to the filter (%s). Try another. | UI/Driver/Sheets.lua:315 | format | s |  |  |
| Name not saved: %s | UI/Driver/Sheets.lua:316 | format | s |  |  |
| Riders see the new price and place at once; your crew gets them too. | UI/Driver/Sheets.lua:321 | sentence |  |  | glossary: crew, rider |
| waiting for a yes | UI/Driver/Sheets.lua:380 | label |  |  |  |
| shards unknown | UI/Driver/Sheets.lua:381 | label |  |  |  |
| Has Wuber: gets the big button and the portal call. | UI/Driver/Sheets.lua:385 | sentence |  |  | glossary: portal |
| Your Wuber can't hear theirs: you call them in raid chat when it's their turn. | UI/Driver/Sheets.lua:385 | sentence |  |  | glossary: raid |
| Summons for the raid | UI/Driver/Sheets.lua:389 | label |  |  | glossary: raid, summon |
| On: you summon raiders too. | UI/Driver/Sheets.lua:390 | sentence |  |  | glossary: summon |
| On: your Wuber can't hear theirs, so your big button asks them in raid chat to summon each raider. | UI/Driver/Sheets.lua:391 | sentence |  |  | glossary: raid, summon |
| On: this Warlock gets a card to say yes; then their big button summons the next raider. | UI/Driver/Sheets.lua:392 | sentence |  |  | glossary: summon, warlock |
| Pick summoners | UI/Driver/Sheets.lua:397 (+1) | label |  |  |  |
| Warlocks in your raid · tick who summons | UI/Driver/Sheets.lua:397 | sentence |  |  | glossary: raid, summon, warlock |
| No Warlocks in your raid yet. Invite them, then tick who summons here. | UI/Driver/Sheets.lua:402 | sentence |  |  | glossary: raid, summon, warlock |
| Back to the raid console. Ticked Warlocks who said yes summon in this order. | UI/Driver/Sheets.lua:403 | sentence |  |  | glossary: raid, summon, warlock |
| Move to top | UI/Driver/Sheets.lua:460 | label |  |  |  |
| Summoned next, before the others (click) | UI/Driver/Sheets.lua:460 | sentence |  |  |  |
| Nothing is said (right-click) | UI/Driver/Sheets.lua:461 (+1) | sentence |  |  |  |
| Take off the list | UI/Driver/Sheets.lua:461 (+1) | label |  |  |  |
| Invite | UI/Driver/Sheets.lua:466 | label |  |  |  |
| Invite them to your group now | UI/Driver/Sheets.lua:466 | sentence |  |  | glossary: group |
| Summon again | UI/Driver/Sheets.lua:468 | label |  |  | glossary: summon |
| Summon next | UI/Driver/Sheets.lua:468 | label |  |  | glossary: summon |
| Their summon comes before the others | UI/Driver/Sheets.lua:468 | sentence |  |  | glossary: summon |
| Mark as paid | UI/Driver/Sheets.lua:471 | label |  |  |  |
| They paid some other way (Ctrl-click) | UI/Driver/Sheets.lua:471 | sentence |  |  |  |
| Not a rider (a clicker) | UI/Driver/Sheets.lua:473 | label |  |  | glossary: rider |
| They came to click the portal: never billed | UI/Driver/Sheets.lua:473 | sentence |  |  | glossary: portal |
| Says sorry and removes them | UI/Driver/Sheets.lua:476 | sentence |  |  |  |
| Not a ride request: their same words stay hidden until you reload | UI/Driver/Sheets.lua:478 | sentence |  |  | glossary: ride |
| Oops, false lead | UI/Driver/Sheets.lua:478 | label |  |  |  |
| Nothing is said | UI/Driver/Sheets.lua:480 | label |  |  |  |
| Block... | UI/Driver/Sheets.lua:481 | sentence |  |  |  |
| Never serve them again | UI/Driver/Sheets.lua:481 | label |  |  |  |
| Never serve them again (shift-right-click) | UI/Driver/Sheets.lua:481 | sentence |  |  |  |
| Block %s? | UI/Driver/Sheets.lua:488 | format | s |  |  |
| They won't be served again | UI/Driver/Sheets.lua:488 | sentence |  |  |  |
| Raid summon · no charge | UI/Driver/Sheets.lua:490 (+1) | label |  |  | glossary: raid, summon |
| Raider | UI/Driver/Sheets.lua:490 | label |  |  |  |
| Booked through Wuber | UI/Driver/Sheets.lua:493 | label |  |  |  |
| Why (they're told if you chose Block and tell them) | UI/Driver/Sheets.lua:500 (+1) | sentence |  |  |  |
| A few words on why. Shared with your crew; told to them if that setting is on. | UI/Driver/Sheets.lua:501 | sentence |  |  | glossary: crew |
| Reason | UI/Driver/Sheets.lua:501 | label |  |  |  |
| Pay your clickers by trade. | UI/Driver/Sheets.lua:556 | sentence |  |  |  |
| Shift complete | UI/Driver/Sheets.lua:564 (+3) | label |  |  |  |
| %s an hour | UI/Driver/Sheets.lua:568 (+1) | format | s |  |  |
| this shift | UI/Driver/Sheets.lua:568 | label |  |  |  |
| %s yours · %s crew | UI/Driver/Sheets.lua:570 | format | s s |  | glossary: crew |
| rider paid | UI/Driver/Sheets.lua:570 | label |  |  | glossary: rider |
| riders paid | UI/Driver/Sheets.lua:570 | label |  |  | glossary: rider |
| gold received: Tips | UI/Driver/Sheets.lua:571 | context |  |  | glossary: tip |
| Best hour | UI/Driver/Sheets.lua:576 | label |  |  |  |
| hours open: Open | UI/Driver/Sheets.lua:577 | context |  |  |  |
| New best night! | UI/Driver/Sheets.lua:582 | sentence |  |  |  |
| Back to your console. Earnings has every shift's numbers. | UI/Driver/Sheets.lua:587 (+1) | sentence |  |  |  |
| Nice | UI/Driver/Sheets.lua:588 (+2) | label |  |  |  |
| %d portal clicked this shift | UI/Driver/Sheets.lua:597 | plural | d |  | glossary: portal |
| %d portals clicked this shift | UI/Driver/Sheets.lua:597 | plural | d |  | glossary: portal |
| This is a suggested split, not a promise of payment. | UI/Driver/Sheets.lua:598 | sentence |  |  |  |
| Type /reload to finish | UI/Driver/Sheets.lua:613 | label |  |  |  |
| Untick your old summoning addon in the AddOns list (Esc > AddOns), then type /reload. | UI/Driver/Sheets.lua:613 | sentence |  |  |  |
| Your price, crew, messages, blocked list and earnings are copied into Wuber. Switch the old addon off and Wuber drives from now on. | UI/Driver/Sheets.lua:614 | sentence |  |  | glossary: crew |
| Turns your old summoning addon off and asks you to type /reload to finish. Wuber then drives with everything it had. | UI/Driver/Sheets.lua:615 | sentence |  |  |  |
| Switch it off | UI/Driver/Sheets.lua:616 | label |  |  |  |
| Switch it off and reload | UI/Driver/Sheets.lua:617 | label |  |  |  |
| Keep the old addon driving for now. The card comes back next time you log in. | UI/Driver/Sheets.lua:618 | sentence |  |  |  |
| %s summons (no Wuber: your button calls them in raid chat) | UI/Driver/Sheets.lua:730 | format | s |  | glossary: raid, summon |
| Couldn't ask %s | UI/Driver/Sheets.lua:758 | format | s |  |  |
| Asked %s to summon | UI/Driver/Sheets.lua:759 | format | s |  | glossary: summon |
| Your name | UI/Driver/Sheets.lua:993 | label |  |  |  |
| On your card, your map pin and in your whispers. Leave it empty to use your character's name. | UI/Driver/Sheets.lua:994 | sentence |  |  | glossary: whisper |
| Another place | UI/Driver/Sheets.lua:1030 | label |  |  |  |
| Search places (Undercity, Ratchet...) | UI/Driver/Sheets.lua:1048 | sentence |  |  |  |
| Type part of a place's name and click it below. | UI/Driver/Sheets.lua:1050 | sentence |  |  |  |
| Other names for this place | UI/Driver/Sheets.lua:1072 | sentence |  |  |  |
| Other words riders use for this place, separated by commas (uc, under city). Wuber spots them in chat. | UI/Driver/Sheets.lua:1074 | sentence |  |  | glossary: rider |
| Post to party | UI/Driver/Sheets.lua:1562 (+4) | label |  |  | glossary: party |
| Join a party to post the split | UI/Driver/Sheets.lua:1566 | sentence |  |  | glossary: party |
| Waits for the fight to end, then you can post the split in party chat (raid chat in a raid), once, on your click. | UI/Driver/Sheets.lua:1570 | sentence |  |  | glossary: party, raid |
| Posts the split in party chat (raid chat in a raid), once, on your click. | UI/Driver/Sheets.lua:1571 | sentence |  |  | glossary: party, raid |
| Nothing is paid by this: trade your clickers their share. | UI/Driver/Sheets.lua:1572 | sentence |  |  |  |
| %d more verified summon to %s | UI/Driver/Sheets.lua:528 | pending, format | d s |  | glossary: summon |
| %d more verified summons to %s | UI/Driver/Sheets.lua:528 | pending, format | d s |  | glossary: summon |
| didn't pay | UI/Driver/Sheets.lua:778 (+1) | pending, label |  |  |  |
| block step | UI/Driver/Sheets.lua:1404 | pending, label |  |  |  |
| Gifted on %s: you gave them a ride as a gift. | UI/Driver/Customers.lua:65 | format | s |  | glossary: ride |
| No rides with you yet | UI/Driver/Customers.lua:82 | label |  |  | glossary: ride |
| last %s | UI/Driver/Customers.lua:85 (+1) | format | s |  |  |
| tipped %s (%d%%) | UI/Driver/Customers.lua:91 | format | s d |  |  |
| no tip | UI/Driver/Customers.lua:93 | label |  |  | glossary: tip |
| %s tipped in all | UI/Driver/Customers.lua:96 | format | s |  |  |
| Cancel "Get Wuber" | UI/Driver/Customers.lua:107 | label |  |  |  |
| Not sent yet: your next big-button click would send it | UI/Driver/Customers.lua:107 | sentence |  |  |  |
| Send "Get Wuber" | UI/Driver/Customers.lua:109 | label |  |  |  |
| Your next big-button click whispers how to get Wuber | UI/Driver/Customers.lua:109 | sentence |  |  | glossary: whisper |
| Already uses Wuber | UI/Driver/Customers.lua:114 (+1) | label |  |  |  |
| No need to tell them about it | UI/Driver/Customers.lua:114 | sentence |  |  |  |
| One of your crew | UI/Driver/Customers.lua:115 | label |  |  | glossary: crew |
| Once a day per rider: again tomorrow | UI/Driver/Customers.lua:116 | sentence |  |  | glossary: rider |
| Sent "Get Wuber" today | UI/Driver/Customers.lua:116 | label |  |  |  |
| "Get Wuber" is off | UI/Driver/Customers.lua:117 | label |  |  |  |
| Whispers are off, or its message is empty (Messages) | UI/Driver/Customers.lua:117 | sentence |  |  | glossary: whisper |
| "Get Wuber" goes with your next big-button click | UI/Driver/Customers.lua:147 | sentence |  |  |  |
| "Get Wuber" queued | UI/Driver/Customers.lua:147 | label |  |  |  |
| Note: %s | UI/Driver/Customers.lua:159 (+2) | format | s |  |  |
| "Get Wuber" goes with your next big-button click. | UI/Driver/Customers.lua:161 (+1) | sentence |  |  |  |
| Don't serve again until  | UI/Driver/Customers.lua:201 | label |  |  |  |
| Don't serve again | UI/Driver/Customers.lua:202 | label |  |  |  |
| For %d days Wuber will not invite this rider by itself or whisper them back; their request stays on your list for you to decide. Only you see this: they are never told and it is never sent to anyone. | UI/Driver/Customers.lua:203 | format | d |  | glossary: rider, whisper |
| Wuber is not inviting or answering this rider by itself until then. Their request still shows on your list. Click to take it off. | UI/Driver/Customers.lua:204 | sentence |  |  | glossary: rider |
| Invite to Wuber: only for a rider in your queue now. | UI/Driver/Customers.lua:281 | sentence |  |  | glossary: rider |
| Invite to Wuber: this rider already has Wuber. | UI/Driver/Customers.lua:282 | sentence |  |  | glossary: rider |
| Invite to Wuber: this rider is one of your crew. | UI/Driver/Customers.lua:283 | sentence |  |  | glossary: crew, rider |
| Invite to Wuber: already sent today. | UI/Driver/Customers.lua:284 | sentence |  |  |  |
| Invite to Wuber: not in raid mode. | UI/Driver/Customers.lua:285 | sentence |  |  | glossary: raid |
| Invite to Wuber: whispers to customers are off. | UI/Driver/Customers.lua:286 | sentence |  |  | glossary: whisper |
| Invite to Wuber: your whisper text is empty. | UI/Driver/Customers.lua:287 | sentence |  |  | glossary: whisper |
| Anything you want to remember (200 letters) | UI/Driver/Customers.lua:403 | sentence |  |  |  |
| Note | UI/Driver/Customers.lua:404 (+2) | label |  |  |  |
| One note per rider, 200 letters at most (accented letters count double). Only you and your own windows see it; the rider never does. | UI/Driver/Customers.lua:405 | sentence |  |  | glossary: rider |
| Only you and your own windows see notes. Never the rider. | UI/Driver/Customers.lua:407 | sentence |  |  | glossary: rider |
| Keeps the note. To remove one, empty the box and click Save twice. Your own accounts get it too, once each has marked the other on the Crew page. | UI/Driver/Customers.lua:413 | sentence |  |  | glossary: crew |
| Remove note? | UI/Driver/Customers.lua:414 | sentence |  |  |  |
| Don't serve again until %s | UI/Driver/Customers.lua:431 | format | s |  |  |
| Invite to Wuber | UI/Driver/Customers.lua:443 | label |  |  |  |
| Your next big-button click whispers %s how to get Wuber (edit it in Messages). At most once a day per rider. | UI/Driver/Customers.lua:445 | format | s |  | glossary: rider, whisper |
| Your note | UI/Driver/Customers.lua:462 | label |  |  |  |
| Your note · %s | UI/Driver/Customers.lua:462 | format | s |  |  |
| Gifted %s | UI/Driver/Customers.lua:464 | format | s |  |  |
| Click: their note on the right. | UI/Driver/Customers.lua:502 | sentence |  |  |  |
| Click: their note. | UI/Driver/Customers.lua:502 | sentence |  |  |  |
| no rides yet | UI/Driver/Customers.lua:515 | label |  |  | glossary: ride |
| %d customer | UI/Driver/Customers.lua:574 | plural | d |  |  |
| %d customers | UI/Driver/Customers.lua:574 | plural | d |  |  |
| Search by name | UI/Driver/Customers.lua:577 | label |  |  |  |
| Nobody yet. Riders who pay you show here, the latest first, with your notes and gifts. | UI/Driver/Customers.lua:595 | sentence |  |  | glossary: rider |
| A customer's note, rides and last gift show here. | UI/Driver/Customers.lua:604 | sentence |  |  | glossary: ride |
| For a rider who asked in chat, not through the app: whispers them how to get Wuber (edit it in Messages). Only when you click the big button, at most once a day per rider. | UI/Driver/Customers.lua:620 | sentence |  |  | glossary: rider, whisper |
| "Get Wuber" whispers a rider who asked in chat how to get Wuber. It isn't offered to riders Wuber knows run it, more than once a day, or while whispers are off. | UI/Driver/Customers.lua:624 | sentence |  |  | glossary: rider, whisper |
| Edit note | UI/Driver/Customers.lua:629 | label |  |  |  |
| Note... | UI/Driver/Customers.lua:629 | sentence |  |  |  |
| Your own note about this rider. Only you and your own windows see it; the rider never does. | UI/Driver/Customers.lua:630 | sentence |  |  | glossary: rider |
| Nothing to save: the note is empty | UI/Driver/Customers.lua:808 | sentence |  |  |  |
| The box is empty: click again to remove the note for %s | UI/Driver/Customers.lua:815 | format | s |  |  |
| Note removed for  | UI/Driver/Customers.lua:821 | label |  |  |  |
| Note saved for  | UI/Driver/Customers.lua:821 | label |  |  |  |
| Pause: no new summons. Resume: summon raiders again. | UI/Driver/Mini.lua:110 | sentence |  |  | glossary: summon |
| Pause: no new invites, riders in your group are still summoned. Resume: invite again. | UI/Driver/Mini.lua:111 | sentence |  |  | glossary: group, rider |
| Stop or start raid summons. The full console is in Wuber's Drive tab. | UI/Driver/Mini.lua:131 | sentence |  |  | glossary: raid, summon |
| Close: stop taking riders. Open: take riders again. The full console is in Wuber's Drive tab. | UI/Driver/Mini.lua:134 | sentence |  |  | glossary: rider |
| Main window | UI/Driver/Mini.lua:180 (+2) | label |  |  |  |
| Open the full Wuber window on the Drive tab. | UI/Driver/Mini.lua:180 | sentence |  |  |  |
| Stop helping | UI/Driver/Mini.lua:182 (+1) | label |  |  |  |
| Yes, join | UI/Driver/Mini.lua:191 (+1) | label |  |  |  |
| Warlocks pause | UI/Driver/Mini.lua:203 | label |  |  | glossary: warlock |
| You blocked %s. Yes unblocks them. | UI/Driver/Mini.lua:235 | format | s |  |  |
| Wuber · raid summons | UI/Driver/Mini.lua:238 | label |  |  | glossary: raid, summon |
| Summon for %s's raid? | UI/Driver/Mini.lua:239 | format | s |  | glossary: raid, summon |
| You'll get a big button that summons the next raider. No charge, for your own raid; stop any time. | UI/Driver/Mini.lua:240 | sentence |  |  | glossary: raid, summon |
| Wuber · crew offer | UI/Driver/Mini.lua:243 | label |  |  | glossary: crew |
| Join %s's summoning crew? | UI/Driver/Mini.lua:244 | format | s |  | glossary: crew |
| %s. You'll get a call to click the portal and %s's invites are accepted for you. | UI/Driver/Mini.lua:246 | format | s s |  | glossary: portal |
| You'll get a call to click the portal and %s's invites are accepted for you. | UI/Driver/Mini.lua:248 | format | s |  | glossary: portal |
| +%d more in Wuber's Drive tab | UI/Driver/Mini.lua:290 | format | d |  |  |
| Run of %d | UI/Driver/Mini.lua:291 | format | d |  |  |
| BLAZING | UI/Driver/Mini.lua:303 | label |  |  |  |
| GLOWING | UI/Driver/Mini.lua:303 | label |  |  |  |
| LIT | UI/Driver/Mini.lua:303 | label |  |  |  |
| SUPERNOVA | UI/Driver/Mini.lua:303 | label |  |  |  |
| %s · %d min | UI/Driver/Mini.lua:332 | format | s d |  |  |
| Your bars never fade. SUPERNOVA burns for %d min on the road, then you're BLAZING again. | UI/Driver/Mini.lua:342 | format | d |  |  |
| You summon for %s's raid | UI/Driver/Mini.lua:483 | format | s |  | glossary: raid, summon |
| A Warlock asks you to help with their summons. Yes or No thanks: nothing changes without your click. | UI/Driver/Mini.lua:538 | sentence |  |  | glossary: summon, warlock |
| Crew offer | UI/Driver/Mini.lua:538 | label |  |  | glossary: crew |
| Hide them | UI/Driver/Mini.lua:569 (+1) | label |  |  |  |
| You summon raiders who ask: your big button casts on the next one. Leave any time from Crew. | UI/Driver/Mini.lua:585 | sentence |  |  | glossary: crew, summon |
| You'll get a call to click their portal, and their group invites are accepted for you. Leave any time from Crew. | UI/Driver/Mini.lua:586 | sentence |  |  | glossary: crew, group, portal |
| Says no and hides this player in Wuber: no more offers from them. | UI/Driver/Mini.lua:589 | sentence |  |  |  |
| Drag here to move the big button and this console anywhere on your screen. It stays where you leave it. | UI/Driver/Mini.lua:644 | sentence |  |  |  |
| Drag to move | UI/Driver/Mini.lua:644 (+1) | label |  |  |  |
| Whisper back: on | UI/Driver/Mini.lua:1009 | label |  |  | glossary: whisper |
| Click to switch. | UI/Driver/Mini.lua:1029 | sentence |  |  |  |
| Click to open your driver console. | UI/Driver/Mini.lua:1532 | sentence |  |  | glossary: driver |
| %s left without paying: blocked. Click to undo. | UI/Driver/Mini.lua:1545 | format | s |  |  |
| %s is blocked (%s). Click to undo. | UI/Driver/Mini.lua:1546 | format | s s |  |  |
| by hand | UI/Driver/Mini.lua:1546 | label |  |  |  |
| %s is unblocked | UI/Driver/Mini.lua:1549 | format | s |  |  |
| Click within 10 seconds to unblock them (your crew too). | UI/Driver/Mini.lua:1552 | sentence |  |  | glossary: crew |
| +%s from %s. Tonight: %s · %s · %s | UI/Driver/Mini.lua:1632 | format | s s s s s |  |  |
| +%s from %s. Tonight: %s · %s | UI/Driver/Mini.lua:1634 | format | s s s s |  |  |
| %s asked for a summon to %s · %s | UI/Driver/Mini.lua:1690 | format | s s s |  | glossary: summon |
| %s asked for a summon to %s | UI/Driver/Mini.lua:1692 | format | s s |  | glossary: summon |
| %s asked for a summon · %s | UI/Driver/Mini.lua:1694 | format | s s |  | glossary: summon |
| Raid summons: %s · %d waiting · %s tonight | UI/Driver/Mini.lua:1737 | format | s d s |  | glossary: raid, summon |
| running | UI/Driver/Mini.lua:1737 | label |  |  |  |
| stopped | UI/Driver/Mini.lua:1737 | label |  |  |  |
| Driving: closed | UI/Driver/Mini.lua:1745 | label |  |  |  |
| Driving: %s · %s · %s today | UI/Driver/Mini.lua:1746 | format | s s s |  |  |
| Sorted | UI/Driver/Mini.lua:198 (+1) | pending, label |  |  |  |
| Someone in chat yells for a summon. | UI/Driver/Decide.lua:81 | sentence |  |  | glossary: summon |
| Whisper them | UI/Driver/Decide.lua:82 | label |  |  | glossary: whisper |
| Let them yell | UI/Driver/Decide.lua:83 | label |  |  |  |
| Wuber leaves them alone. You can still answer them yourself. | UI/Driver/Decide.lua:83 | sentence |  |  |  |
| Someone whispers you for a ride. | UI/Driver/Decide.lua:84 | sentence |  |  | glossary: ride, whisper |
| Invite them | UI/Driver/Decide.lua:85 | label |  |  |  |
| I'll do it | UI/Driver/Decide.lua:86 | label |  |  |  |
| They offer less than your price, plus a smile. | UI/Driver/Decide.lua:89 | sentence |  |  |  |
| Skip them | UI/Driver/Decide.lua:90 | label |  |  |  |
| Answered riders are asked your own price. To take less, set %s. | UI/Driver/Decide.lua:91 | format | s |  | glossary: rider |
| Tell them my price | UI/Driver/Decide.lua:91 | label |  |  |  |
| They land and run. No gold, no goodbye. | UI/Driver/Decide.lua:92 | sentence |  |  |  |
| setup: Block and tell them | UI/Driver/Decide.lua:94 | context |  |  |  |
| Let it go | UI/Driver/Decide.lua:95 | label |  |  |  |
| Your clickers log off for dinner. | UI/Driver/Decide.lua:96 | sentence |  |  |  |
| Riders can't see you until two clickers are back. Then it goes on by itself. | UI/Driver/Decide.lua:97 | sentence |  |  | glossary: rider |
| Wait for them | UI/Driver/Decide.lua:97 | label |  |  |  |
| Stay open | UI/Driver/Decide.lua:98 | label |  |  |  |
| Click what you want Wuber to do. | UI/Driver/Decide.lua:105 | sentence |  |  |  |
| Start driving | UI/Driver/Decide.lua:112 | label |  |  |  |
| Keeps every setting as it is now. Run the setup again any time from Settings, Driving. | UI/Driver/Decide.lua:113 (+1) | sentence |  |  |  |
| Wuber: suggested share for %s so far: %s | UI/Clickers.lua:48 | format | s s |  |  |
| You paid %s %s, not %s. | UI/Overpay.lua:70 | format | s s s |  |  |
| Not a tip? Ask for %s back. | UI/Overpay.lua:71 | format | s |  | glossary: tip |
| %s paid you %s, not %s. | UI/Overpay.lua:96 | format | s s s |  |  |
| Not a tip? Hand back %s. | UI/Overpay.lua:97 | format | s |  | glossary: tip |
| Check the gold! | UI/Overpay.lua:182 | sentence |  |  |  |
| You typed | UI/Overpay.lua:183 | label |  |  |  |
| You only owe | UI/Overpay.lua:184 | label |  |  |  |
| That was a lot of gold | UI/Overpay.lua:219 | label |  |  |  |
| Can't change nameplates in combat. Try again after the fight. | FX/Nameplates.lua:620 | sentence |  |  |  |
| Friendly nameplates are on: crowns and badges show over heads. Shift+V turns them off. | FX/Nameplates.lua:628 | sentence |  |  |  |
| Couldn't switch them on from here. Press Shift+V, or turn on friendly nameplates in the game's settings. | FX/Nameplates.lua:631 | sentence |  |  |  |
| You rode with them once | FX/Nameplates.lua:710 | label |  |  |  |
| You rode with them %d time | FX/Nameplates.lua:712 | plural | d |  |  |
| You rode with them %d times | FX/Nameplates.lua:712 | plural | d |  |  |
| Wuber: %s summons to %s · %s | FX/Nameplates.lua:804 | format | s s s |  | glossary: summon |
| Moo | FX/Nameplates.lua:137 | pending, label |  |  |  |
| Added | FX/Nameplates.lua:416 (+1) | pending, label |  |  |  |
| Removed | FX/Nameplates.lua:434 | pending, label |  |  |  |
| Sweep | FX/Nameplates.lua:444 | pending, label |  |  |  |
| Paint | FX/Nameplates.lua:3148 | pending, label |  |  |  |
| Ring | FX/Emblem.lua:75 | label |  |  |  |
| a small portal just above the name, quicker | FX/Emblem.lua:75 | sentence |  |  | glossary: portal |
| Orb | FX/Emblem.lua:76 | label |  |  |  |
| Wuber's portal, bigger and higher up | FX/Emblem.lua:76 | sentence |  |  | glossary: portal |
| Spark | FX/Emblem.lua:77 | label |  |  |  |
| a small faint portal, slow | FX/Emblem.lua:77 | sentence |  |  | glossary: portal |
| custom portal | FX/Emblem.lua:546 | label |  |  | glossary: portal |
| flat ring (the portal art didn't load) | FX/Emblem.lua:547 | sentence |  |  | glossary: portal |
| Pioneer emblem look %s. | FX/Emblem.lua:570 | format | s |  |  |
| Preview on: %s (%s colour, look %s). Only you see it; it ends in two minutes. /wuber emblem stop ends it now. | FX/Emblem.lua:575 | format | s s s |  |  |
| Preview off. | FX/Emblem.lua:577 (+1) | sentence |  |  |  |
| Pioneer emblems over heads: off. | FX/Emblem.lua:586 | sentence |  |  |  |
| Pioneer emblems over heads: on. | FX/Emblem.lua:586 | sentence |  |  |  |
| You aren't on the Pioneer list, so you have no emblem to hide. | FX/Emblem.lua:589 | sentence |  |  |  |
| Your Pioneer emblem is hidden, for you and for others with Wuber. | FX/Emblem.lua:595 | sentence |  |  |  |
| Your Pioneer emblem shows again. | FX/Emblem.lua:595 | sentence |  |  |  |
| Your Pioneer emblem: hidden. /wuber emblem mine on&#124;off | FX/Emblem.lua:597 | sentence |  |  |  |
| Your Pioneer emblem: showing. /wuber emblem mine on&#124;off | FX/Emblem.lua:597 | sentence |  |  |  |
| Pioneer emblems: off, look %s. Art: %s. | FX/Emblem.lua:601 | format | s s |  |  |
| Pioneer emblems: on, look %s. Art: %s. | FX/Emblem.lua:601 | format | s s |  |  |
| /wuber emblem 1&#124;2&#124;3 picks the look; /wuber emblem preview [driver] shows it over your head; on&#124;off; mine on&#124;off. | FX/Emblem.lua:602 | sentence |  |  | glossary: driver |
| channel: joins=%d refusals=%d repairs=%d | UI/BugText.lua:346 | pending, format | d d d |  |  |
| drivers heard (last hour): all=%d whisper=%d table=%d channel=%d | UI/BugText.lua:349 | pending, format | d d d d |  | glossary: driver, whisper |
| most at once: %d | UI/BugText.lua:351 | pending, format | d |  |  |
| channel walk: off | UI/BugText.lua:354 | pending, label |  |  |  |
| accepting group invites by itself | UI/BugText.lua:374 | pending, sentence |  |  | glossary: group |
| the rider or crew member has to click Accept | UI/BugText.lua:374 | pending, sentence |  |  | glossary: crew, rider |
| a late driver's invite stays on the screen | UI/BugText.lua:375 | pending, sentence |  |  | glossary: driver |
| declining invites by itself | UI/BugText.lua:375 | pending, sentence |  |  |  |
| nobody is invited, and trade chat gets no whisper back | UI/BugText.lua:376 | pending, sentence |  |  | glossary: whisper |
| chat lines and whispers by itself | UI/BugText.lua:377 | pending, sentence |  |  | glossary: whisper |
| no whisper back, no thank-you | UI/BugText.lua:377 | pending, sentence |  |  | glossary: whisper |
| leaving the group by itself | UI/BugText.lua:378 | pending, sentence |  |  | glossary: group |
| the player stays in the group after the ride | UI/BugText.lua:378 | pending, sentence |  |  | glossary: group, ride |
| handing over the lead | UI/BugText.lua:379 | pending, label |  |  |  |
| the button does nothing | UI/BugText.lua:379 | pending, label |  |  |  |
| opening trades by itself | UI/BugText.lua:380 | pending, label |  |  |  |
| the rider has to open the trade | UI/BugText.lua:380 | pending, sentence |  |  | glossary: rider |
| a gifted ride's trade stays open | UI/BugText.lua:381 | pending, sentence |  |  | glossary: ride |
| closing trades by itself | UI/BugText.lua:381 | pending, label |  |  |  |
| gold and Accept in a trade | UI/BugText.lua:382 | pending, sentence |  |  |  |
| the player clicks Trade by hand | UI/BugText.lua:382 | pending, sentence |  |  |  |
| no alerts there | UI/BugText.lua:383 | pending, label |  |  |  |
| whispers to the alert character | UI/BugText.lua:383 | pending, sentence |  |  | glossary: whisper |
| crew messages | UI/BugText.lua:384 | pending, label |  |  | glossary: crew |
| no offer, answer, setting or "I am summoning" reaches the crew | UI/BugText.lua:384 | pending, sentence |  |  | glossary: crew |
| they are not made | UI/BugText.lua:473 | pending, label |  |  |  |
|  are paused:  | UI/BugText.lua:482 | pending, label |  |  |  |
|  are switched off:  | UI/BugText.lua:482 | pending, label |  |  |  |
| the game refused one before this log began, or an older Wuber had saved it | UI/BugText.lua:483 | pending, sentence |  |  |  |
| the game refused something %s, and it is a guess that it was these: the game did not name what it refused | UI/BugText.lua:484 | pending, format | s |  |  |
| UNKNOWN(), while Wuber's own call ran | UI/BugText.lua:485 | pending, sentence |  |  |  |
| the game refused one %s (%s) | UI/BugText.lua:485 | pending, format | s s |  |  |
| after the next login | UI/BugText.lua:486 | pending, label |  |  |  |
|  Until then invite the riders by hand. | UI/BugText.lua:490 | pending, sentence |  |  | glossary: rider |
| wait; Wuber tries again by itself. Until then do it by hand. | UI/BugText.lua:490 | pending, sentence |  |  |  |
| Wuber tries the invites again by itself. | UI/BugText.lua:492 | pending, sentence |  |  |  |
| , so as far as Wuber can tell nobody there hears this window | UI/BugText.lua:530 | pending, sentence |  |  |  |
| nothing helps on this account; chat whispers still work. | UI/BugText.lua:535 | pending, sentence |  |  | glossary: whisper |
| this account can't send addon messages, so it only hears the others | UI/BugText.lua:535 | pending, sentence |  |  |  |
| did not let this player into | UI/BugText.lua:547 | pending, sentence |  |  |  |
| said this player is banned from | UI/BugText.lua:547 | pending, sentence |  |  |  |
| the game %s Wuber's channel %s (%s%s) | UI/BugText.lua:547 | pending, format | s s s s |  |  |
| asked this player for a password to | UI/BugText.lua:548 | pending, sentence |  |  |  |
| said this player was kicked from | UI/BugText.lua:548 | pending, sentence |  |  |  |
| log out to the character screen and in again. | UI/BugText.lua:554 (+2) | pending, sentence |  |  |  |
| Wuber is not in its chat channel now | UI/BugText.lua:557 | pending, sentence |  |  |  |
| Wuber is not in its chat channel: the player's chat channels are all taken | UI/BugText.lua:557 | pending, sentence |  |  |  |
| wait a minute; if it stays like this, log out to the character screen and in again. | UI/BugText.lua:558 | pending, sentence |  |  |  |
| . Wuber speaks on %s now, and nothing has come back from there yet | UI/BugText.lua:574 | pending, format | s |  |  |
| . Wuber speaks on %s now, and there they come back | UI/BugText.lua:574 | pending, format | s |  |  |
| own messages stopped coming back from %s %s (%d of %d since login came back)%s%s | UI/BugText.lua:576 | pending, format | s s d d s s |  |  |
| nothing for now. Wuber went on to another channel by itself. If riders still don't see you in five minutes, log out to the character screen and in again. | UI/BugText.lua:578 | pending, sentence |  |  | glossary: rider |
| log out to the character screen and in again. Until then, trade chat is the way to be found. | UI/BugText.lua:579 | pending, sentence |  |  |  |
| own messages to %s don't come back (0 of %d since Wuber joined it %s)%s | UI/BugText.lua:583 | pending, format | s d s s |  |  |
| nothing for now. Wuber went on to another channel by itself. If no driver shows within two minutes, log out to the character screen and in again. | UI/BugText.lua:587 | pending, sentence |  |  | glossary: driver |
| the game did not take %s to the channel %s, last %s (%s) | UI/BugText.lua:598 | pending, format | s s s s |  |  |
| this Mage delivers for Wuber Eats, but as far as Wuber can tell no buyer hears it on the channel:  | UI/BugText.lua:606 | pending, sentence |  |  | glossary: mage |
| an NPC's window is open | UI/BugText.lua:620 | pending, label |  |  |  |
| close the NPC's window; the card then shows by itself. | UI/BugText.lua:620 | pending, sentence |  |  |  |
| finish the fight; the card then shows by itself. | UI/BugText.lua:620 | pending, sentence |  |  |  |
| this window is in a fight | UI/BugText.lua:620 | pending, sentence |  |  |  |
| a film is on | UI/BugText.lua:621 | pending, label |  |  |  |
| a trade is open | UI/BugText.lua:621 | pending, label |  |  |  |
| finish the trade; the card then shows by itself. | UI/BugText.lua:621 | pending, sentence |  |  |  |
| wait for the end of the film; the card then shows by itself. | UI/BugText.lua:621 | pending, sentence |  |  |  |
| , and riders see this window as paused | UI/BugText.lua:624 | pending, sentence |  |  | glossary: rider |
| %s leads the group and is closed: nobody is invited%s | UI/BugText.lua:640 | pending, format | s s |  | glossary: group |
| ask %s to open, or to make you the group's leader. | UI/BugText.lua:640 | pending, format | s |  | glossary: group |
| %s is the captain and is closed, so this window is closed too%s | UI/BugText.lua:649 | pending, format | s s |  |  |
| : the click on Open %s was undone %s by %s | UI/BugText.lua:649 | pending, format | s s s |  |  |
| at once | UI/BugText.lua:649 | pending, label |  |  |  |
| the captain's settings | UI/BugText.lua:650 | pending, label |  |  |  |
| the captain's window | UI/BugText.lua:650 | pending, label |  |  |  |
| ask %s to open and to set the price, or leave the crew to drive for yourself. | UI/BugText.lua:651 | pending, format | s |  | glossary: crew |
| press Open again. | UI/BugText.lua:655 (+1) | pending, sentence |  |  |  |
| this window was closed %s, not by a click here: %s%s | UI/BugText.lua:655 | pending, format | s s s |  |  |
| %s's crew offer was thrown away %s: %s is on this window's own %s list%s | UI/BugText.lua:668 | pending, format | s s s s s |  | glossary: crew |
| take %s off the %s list, then ask them to send the offer again. | UI/BugText.lua:669 | pending, format | s s |  |  |
| %s of the crew is on this window's own blocked list%s: every crew offer of theirs is thrown away | UI/BugText.lua:676 | pending, format | s s |  | glossary: crew |
| take %s off the blocked list. | UI/BugText.lua:676 (+1) | pending, format | s |  |  |
| take %s off the hidden list. | UI/BugText.lua:679 | pending, format | s |  |  |
| %s is on this window's crew list, but their own window says it is in %s: it takes no turn and no setting from here | UI/BugText.lua:687 | pending, format | s s |  | glossary: crew |
| ask %s to join this crew again. | UI/BugText.lua:688 | pending, format | s |  | glossary: crew |
| no crew | UI/BugText.lua:688 | pending, label |  |  | glossary: crew |
| %s of the crew has not been heard for %s | UI/BugText.lua:692 | pending, format | s s |  | glossary: crew |
| %s runs Wuber %s, this window %s | UI/BugText.lua:695 | pending, format | s s s |  |  |
| update Wuber in every window of the crew. | UI/BugText.lua:695 | pending, sentence |  |  | glossary: crew |
| the %s card waits, for %s now: %s | UI/BugText.lua:705 | pending, format | s s s |  |  |
| the last crew offer to %s came to nothing %s: %s | UI/BugText.lua:711 | pending, format | s s s |  | glossary: crew |
| ask %s for a bug report of their own window: it says what became of the offer. | UI/BugText.lua:712 | pending, format | s |  |  |
| leave the instance; Wuber goes on by itself. | UI/BugText.lua:721 | pending, sentence |  |  |  |
| the driver is in an instance (a dungeon, raid or battleground) | UI/BugText.lua:721 | pending, sentence |  |  | glossary: driver, dungeon, raid |
| get back to life; Wuber goes on by itself. | UI/BugText.lua:722 | pending, sentence |  |  |  |
| the driver is dead | UI/BugText.lua:722 | pending, label |  |  | glossary: driver |
| fill up on Soul Shards; Wuber goes on by itself. | UI/BugText.lua:723 | pending, sentence |  |  | glossary: soul shard |
| the Soul Shards are nearly used up | UI/BugText.lua:723 | pending, sentence |  |  | glossary: soul shard |
| the driver is on a flight | UI/BugText.lua:724 | pending, sentence |  |  | glossary: driver |
| wait for the landing; Wuber goes on by itself. | UI/BugText.lua:724 | pending, sentence |  |  |  |
| the game says the driver is away | UI/BugText.lua:725 | pending, sentence |  |  | glossary: driver |
| get the crew into the group (a portal needs three). | UI/BugText.lua:726 | pending, sentence |  |  | glossary: crew, group, portal |
| not enough of the crew is in the group | UI/BugText.lua:726 | pending, sentence |  |  | glossary: crew, group |
| click the rider's name in the list to invite them. | UI/BugText.lua:730 | pending, sentence |  |  | glossary: rider |
| inviting by itself is switched off in the settings | UI/BugText.lua:730 | pending, sentence |  |  |  |
| ask the group's leader to make you the leader. | UI/BugText.lua:731 | pending, sentence |  |  | glossary: group |
| this window does not lead the group, and only its leader can invite | UI/BugText.lua:731 | pending, sentence |  |  | glossary: group |
| Wuber's invites for this minute are used up | UI/BugText.lua:732 | pending, sentence |  |  |  |
| wait a minute. | UI/BugText.lua:732 | pending, sentence |  |  |  |
| make the largest group bigger in the settings, or take a rider out. | UI/BugText.lua:733 | pending, sentence |  |  | glossary: group, rider |
| the group is at the largest size set for it | UI/BugText.lua:733 | pending, sentence |  |  | glossary: group |
| the party is full while an invite is still open | UI/BugText.lua:734 | pending, sentence |  |  | glossary: party |
| wait for the answer, or turn the group into a raid. | UI/BugText.lua:734 | pending, sentence |  |  | glossary: group, raid |
| take somebody out of the group, or turn it into a raid. | UI/BugText.lua:735 | pending, sentence |  |  | glossary: group, raid |
| the game said that the group is full | UI/BugText.lua:735 | pending, sentence |  |  | glossary: group |
| the driver is casting a way out of here | UI/BugText.lua:736 | pending, sentence |  |  | glossary: driver |
| wait until you are there. | UI/BugText.lua:736 | pending, sentence |  |  |  |
| this window is paused (the log does not say by whom) | UI/BugText.lua:742 | pending, sentence |  |  |  |
| get lead or assist, then press the big button. | UI/BugText.lua:745 | pending, sentence |  |  |  |
| press the big button to go on. | UI/BugText.lua:745 | pending, sentence |  |  |  |
| finish the setup, or close it. | UI/BugText.lua:746 | pending, sentence |  |  |  |
| by hand  | UI/BugText.lua:747 | pending, label |  |  |  |
| another window | UI/BugText.lua:761 | pending, label |  |  |  |
| the %s typed here %s does not count: %s is the captain and sets the price%s | UI/BugText.lua:761 | pending, format | s s s s |  |  |
| ask the captain to set the price. | UI/BugText.lua:762 | pending, sentence |  |  |  |
| Open was refused %s: %s | UI/BugText.lua:768 | pending, format | s s |  |  |
| : %s %s and %s no invite | UI/BugText.lua:771 | pending, format | s s s |  |  |
| : nobody new is invited | UI/BugText.lua:771 | pending, label |  |  |  |
| press the big button to take riders again. | UI/BugText.lua:776 | pending, sentence |  |  | glossary: rider |
| this window is paused by itself, because %s%s | UI/BugText.lua:780 | pending, format | s s |  |  |
| this window is open, but riders see %s: %s | UI/BugText.lua:784 | pending, format | s s |  | glossary: rider |
| click %s in the list to invite them all the same. | UI/BugText.lua:793 | pending, format | s |  |  |
| click %s in the list to see which place. | UI/BugText.lua:794 | pending, format | s |  |  |
| click %s in the list to invite them. | UI/BugText.lua:795 | pending, format | s |  |  |
| %s %s for an invite since %s: %s | UI/BugText.lua:798 | pending, format | s s s s |  |  |
| , and %s %s none either | UI/BugText.lua:809 | pending, format | s s |  |  |
| ; %s %s some | UI/BugText.lua:810 | pending, format | s s |  |  |
| %s %s in the group and can't be summoned by this Warlock:  | UI/BugText.lua:811 | pending, format | s s |  | glossary: group, warlock |
| get Soul Shards (Drain Soul on a mob as it dies), or bring a Warlock who has some. | UI/BugText.lua:812 | pending, sentence |  |  | glossary: soul shard, warlock |
| let %s summon, or get Soul Shards. | UI/BugText.lua:812 | pending, format | s |  | glossary: soul shard, summon |
| %s is in the group and not summoned: %s | UI/BugText.lua:832 | pending, format | s s |  | glossary: group |
| the game says that a summon already waits for them | UI/BugText.lua:832 | pending, sentence |  |  | glossary: summon |
| the summon of %s failed %s, last %s: %s | UI/BugText.lua:834 | pending, format | s s s s |  | glossary: summon |
| %s has been in the group for %s and is not summoned; the big button says "%s"%s | UI/BugText.lua:836 | pending, format | s s s s |  | glossary: group |
| %s asked for a ride at 0g and gets no answer: the game has not given Wuber the guild list yet | UI/BugText.lua:842 | pending, format | s |  | glossary: ride |
| open the guild window once. | UI/BugText.lua:842 | pending, sentence |  |  |  |
| %s is asked for %s, but paid %s before they left (%s) and came back: that gold is not counted on this ride | UI/BugText.lua:855 | pending, format | s s s s |  | glossary: ride |
| take no second payment, and mark %s as paid. If they paid twice, give the second one back. | UI/BugText.lua:856 | pending, format | s |  |  |
| take only the %s that is missing. | UI/BugText.lua:856 | pending, format | s |  |  |
| %s paid %s of the %s fare and still owes %s | UI/BugText.lua:859 | pending, format | s s s s |  | glossary: fare |
| take the missing %s, or mark %s as paid to let it go. | UI/BugText.lua:859 | pending, format | s s |  |  |
| %s wants %s, this window drives to %s: listed, not invited | UI/BugText.lua:870 | pending, format | s s s |  |  |
| ask %s whether %s will do, then click their name in the list to invite them. | UI/BugText.lua:871 | pending, format | s s |  |  |
| %s refused in the last 2 hours: %s | UI/BugText.lua:875 | pending, format | s s |  |  |
|  and take %s off the blocked list | UI/BugText.lua:898 | pending, format | s |  |  |
| guild rides are on the house here and %s %s in this driver's guild, but the ride still costs %s (%s) | UI/BugText.lua:901 | pending, format | s s s s |  | glossary: driver, ride |
| take no gold from %s%s. | UI/BugText.lua:902 | pending, format | s s |  |  |
| the game has not given Wuber its guild list yet | UI/BugText.lua:902 | pending, sentence |  |  |  |
| the game's guild list is loaded | UI/BugText.lua:902 | pending, sentence |  |  |  |
| %s, %s of this driver's guild, %s on the blocked list, though guild rides are on the house here | UI/BugText.lua:905 | pending, format | s s s |  | glossary: driver, ride |
| a member | UI/BugText.lua:905 | pending, label |  |  |  |
| the only town with an open driver | UI/BugText.lua:914 | pending, sentence |  |  | glossary: driver |
| the player's usual town | UI/BugText.lua:914 | pending, label |  |  |  |
| it stood there before | UI/BugText.lua:915 | pending, label |  |  |  |
| left over from the page before, nobody tapped it | UI/BugText.lua:915 | pending, sentence |  |  |  |
| leave the group you are in, then ask again. | UI/BugText.lua:917 | pending, sentence |  |  | glossary: group |
| the player was in another group | UI/BugText.lua:917 | pending, sentence |  |  | glossary: group |
| the player was in that place already | UI/BugText.lua:918 | pending, sentence |  |  |  |
| ask another driver, or wait. | UI/BugText.lua:919 | pending, sentence |  |  | glossary: driver |
| the driver was paused | UI/BugText.lua:919 | pending, label |  |  | glossary: driver |
| bring the fare, or ask a cheaper driver. | UI/BugText.lua:920 | pending, sentence |  |  | glossary: driver, fare |
| the player had less gold than the fare | UI/BugText.lua:920 | pending, sentence |  |  | glossary: fare |
| another ride of the player was under way then | UI/BugText.lua:921 | pending, sentence |  |  | glossary: ride |
| cancel the ride you have, then ask again. | UI/BugText.lua:921 | pending, sentence |  |  | glossary: ride |
| ask another driver. | UI/BugText.lua:922 | pending, sentence |  |  | glossary: driver |
| the driver had left the list a moment before | UI/BugText.lua:922 | pending, sentence |  |  | glossary: driver |
|  and were not heard since | UI/BugText.lua:955 | pending, sentence |  |  |  |
| %d of %d players whispered in the last 2 hours got nothing%s, the last %s: the game said "No player named", so they were offline then, or are on another server%s | UI/BugText.lua:955 | pending, format | d d s s s |  |  |
| ; %d of them say themselves that they are on another type of server | UI/BugText.lua:956 | pending, format | d |  |  |
| . Wuber does not know this server's type, so it can't leave out drivers who play on another type of server | UI/BugText.lua:957 | pending, sentence |  |  | glossary: driver |
| ask another driver. If it happens again and again, pick your server type in Settings, Server type. | UI/BugText.lua:958 | pending, sentence |  |  | glossary: driver |
| ask another driver. Wuber leaves them out for a while. | UI/BugText.lua:958 | pending, sentence |  |  | glossary: driver |
| %s did not get the ride request %s: they were offline then, and have been heard since | UI/BugText.lua:964 | pending, format | s s |  | glossary: ride |
| ask again. | UI/BugText.lua:964 (+1) | pending, sentence |  |  |  |
| you cancelled the ride with %s %s | UI/BugText.lua:967 | pending, format | s s |  | glossary: ride |
| ask again, or ask another driver. | UI/BugText.lua:968 | pending, sentence |  |  | glossary: driver |
| my last ride with %s ended %s as %s: %s | UI/BugText.lua:968 | pending, format | s s s s |  | glossary: ride |
| %s closed %s, while this player's ride with them is under way | UI/BugText.lua:976 | pending, format | s s |  | glossary: ride |
| ask %s whether they still drive; if not, %s and ask another driver. | UI/BugText.lua:977 | pending, format | s s |  | glossary: driver |
| cancel the ride | UI/BugText.lua:977 | pending, label |  |  | glossary: ride |
| leave the group | UI/BugText.lua:977 | pending, label |  |  | glossary: group |
| %s was tapped, but %s later Wuber itself put %s on the button (%s), and the ride was asked for %s %s | UI/BugText.lua:986 | pending, format | s s s s s s |  | glossary: ride |
| tell the driver now that you want %s, or cancel and ask again;  | UI/BugText.lua:988 | pending, format | s |  | glossary: driver |
| %s was not asked for a ride %s: %s | UI/BugText.lua:996 | pending, format | s s s |  | glossary: ride |
| crew message | UI/BugText.lua:1001 | pending, label |  |  | glossary: crew |
| crew offer | UI/BugText.lua:1002 | pending, label |  |  | glossary: crew |
| food invite | UI/BugText.lua:1002 | pending, label |  |  |  |
| food order | UI/BugText.lua:1002 | pending, label |  |  |  |
| group invite | UI/BugText.lua:1002 | pending, label |  |  | glossary: group |
| raid summon | UI/BugText.lua:1002 | pending, label |  |  | glossary: raid, summon |
| food trade | UI/BugText.lua:1003 | pending, label |  |  |  |
| an update is only half there (%s missing: %s) | UI/BugText.lua:1028 | pending, format | s s |  |  |
| the saved data in %s can't be read%s | UI/BugText.lua:1045 | pending, format | s s |  |  |
| . Newest of what failed: %s, %s: %s | UI/BugText.lua:1052 | pending, format | s s s |  |  |
| Also: | UI/BugText.lua:1057 | pending, sentence |  |  |  |
| %1 <words> | UI/BugText.lua:1100 | pending, label |  |  |  |
| UI scale %s, Wuber window %s, screen %s, Wuber %s and %s, look %s | UI/BugText.lua:1137 | pending, format | s s s s s s |  |  |
| known for this server | UI/BugText.lua:1154 (+1) | pending, label |  |  |  |
| known from an earlier login | UI/BugText.lua:1154 | pending, sentence |  |  |  |
| picked in Settings | UI/BugText.lua:1154 | pending, label |  |  |  |
| the game names it | UI/BugText.lua:1154 | pending, label |  |  |  |
| a guess, from what other players' Wuber say | UI/BugText.lua:1155 | pending, sentence |  |  |  |
| the game does not name it, and nobody picked it in Settings, Server type | UI/BugText.lua:1155 | pending, sentence |  |  |  |
| %s level %s, server %s, server type %s (%s%s), %s | UI/BugText.lua:1156 | pending, format | s s s s s s s |  | glossary: level |
| no side known | UI/BugText.lua:1158 | pending, label |  |  |  |
| alert character | UI/BugText.lua:1161 | pending, label |  |  |  |
| open but paused | UI/BugText.lua:1170 | pending, label |  |  |  |
| open but paused by itself | UI/BugText.lua:1170 | pending, sentence |  |  |  |
| another addon drives | UI/BugText.lua:1184 | pending, label |  |  |  |
| in no group | UI/BugText.lua:1185 | pending, label |  |  | glossary: group |
| in a fight | UI/BugText.lua:1186 | pending, label |  |  |  |
| added without Wuber | UI/BugText.lua:1196 | pending, label |  |  |  |
| NOT linked (their window says so) | UI/BugText.lua:1198 | pending, sentence |  |  |  |
| heard here, but this window's crew messages are off | UI/BugText.lua:1198 | pending, sentence |  |  | glossary: crew |
| NOT linked | UI/BugText.lua:1205 | pending, label |  |  |  |
| in my group | UI/BugText.lua:1208 | pending, label |  |  | glossary: group |
| not in my group | UI/BugText.lua:1208 | pending, label |  |  | glossary: group |
| asked for, no answer yet from | UI/BugText.lua:1212 | pending, sentence |  |  |  |
| being summoned by | UI/BugText.lua:1212 | pending, label |  |  |  |
| cancelled, with | UI/BugText.lua:1212 | pending, label |  |  |  |
| done with | UI/BugText.lua:1212 | pending, label |  |  |  |
| in the group of | UI/BugText.lua:1212 | pending, label |  |  | glossary: group |
| invited by | UI/BugText.lua:1212 | pending, label |  |  |  |
| not taken by | UI/BugText.lua:1212 | pending, label |  |  |  |
| has the summon | UI/BugText.lua:1213 | pending, label |  |  | glossary: summon |
| in the group | UI/BugText.lua:1213 | pending, label |  |  | glossary: group |
| is being summoned | UI/BugText.lua:1213 | pending, label |  |  |  |
| waits for an invite | UI/BugText.lua:1213 | pending, label |  |  |  |
| , paid %s before they left (%s) | UI/BugText.lua:1217 | pending, format | s s |  |  |
| My ride: %s %s, %s, changed %s%s | UI/BugText.lua:1224 | pending, format | s s s s s |  | glossary: ride |
| cancelled by you, with | UI/BugText.lua:1224 | pending, label |  |  |  |
| did not reach | UI/BugText.lua:1224 | pending, label |  |  |  |
|  (nobody of that name was online here then) | UI/BugText.lua:1225 | pending, sentence |  |  |  |
| , free | UI/BugText.lua:1234 | pending, label |  |  |  |
| and others | UI/BugText.lua:1252 (+1) | pending, label |  |  |  |
| Drivers on my list: %d (open %d, busy %d, paused %d; told of by others %d)%s%s%s | UI/BugText.lua:1271 | pending, format | d d d d d s s s |  | glossary: driver |
| On my blocked list: %s%s; on my hidden list: %s%s | UI/BugText.lua:1289 | pending, format | s s s s |  |  |
| the game has not given it yet | UI/BugText.lua:1296 | pending, sentence |  |  |  |
| this character is in no guild | UI/BugText.lua:1296 | pending, sentence |  |  |  |
| Messages since login: %d sent, %d the game did not take, %d to players who were offline or on another server, %d given up unsent; to the crew: %s sent, %s not sent | UI/BugText.lua:1311 | pending, format | d d d d s s |  | glossary: crew |
|  let in | UI/BugText.lua:1346 | pending, label |  |  |  |
| window open | UI/BugText.lua:1347 | pending, label |  |  |  |
|  (%dx in %s) | UI/BugText.lua:1348 | pending, format | d s |  |  |
| Channel since login: the log does not reach back that far | UI/BugText.lua:1351 | pending, sentence |  |  |  |
| first driver | UI/BugText.lua:1353 | pending, label |  |  | glossary: driver |
| remembered: %s refused%s | UI/BugText.lua:1366 | pending, format | s s |  |  |
| nothing asked for | UI/BugText.lua:1368 | pending, label |  |  |  |
| asked for a password | UI/BugText.lua:1379 | pending, label |  |  |  |
| banned somebody | UI/BugText.lua:1379 | pending, label |  |  |  |
| kicked somebody | UI/BugText.lua:1379 | pending, label |  |  |  |
| refused it | UI/BugText.lua:1379 | pending, label |  |  |  |
| %d of %d own messages came back | UI/BugText.lua:1381 | pending, format | d d |  |  |
| nothing sent there | UI/BugText.lua:1381 | pending, label |  |  |  |
| nobody else heard | UI/BugText.lua:1382 | pending, label |  |  |  |
| others heard %s (%s) | UI/BugText.lua:1382 | pending, format | s s |  |  |
| NOT in it | UI/BugText.lua:1385 | pending, label |  |  |  |
| in none, it needs none while Wuber is not in use | UI/BugText.lua:1385 | pending, sentence |  |  |  |
| Error %s%s: %s: %s | UI/BugText.lua:1469 | pending, format | s s s s |  |  |
|  (a guess: the last Wuber call before it) | UI/BugText.lua:1479 | pending, sentence |  |  |  |
| none recorded | UI/BugText.lua:1487 | pending, label |  |  |  |
| false leads | UI/BugText.lua:1493 | pending, label |  |  |  |
| unsure requests | UI/BugText.lua:1493 | pending, label |  |  |  |
| wrong invites | UI/BugText.lua:1493 | pending, label |  |  |  |
| SUMMON PORTAL | UI/BugText.lua:1503 | pending, label |  |  | glossary: portal, summon |
| letters: D driver open, X driver closed, Q who drives, K names of drivers, M Z I lists of drivers, R ride asked, A yes, N no, C cancel, S ride step, P place in line, G portal clicks, | UI/BugText.lua:1589 | pending, sentence |  |  | glossary: driver, portal, ride |
| Wuber bug report | UI/BugText.lua:1631 | pending, label |  |  |  |
| Verdict: | UI/BugText.lua:1633 | pending, sentence |  |  |  |
| Game: %s, %s; made %s UTC | UI/BugText.lua:1656 | pending, format | s s s |  |  |
| Other addons: unknown | UI/BugText.lua:1665 | pending, label |  |  |  |
| Other addons: %d loaded (names at the end); may get in the way: %s | UI/BugText.lua:1668 | pending, format | d s |  |  |
| none yet | UI/BugText.lua:1678 | pending, label |  |  |  |
| Log (UTC, newest first: what, why, who, value, xTimes): | UI/BugText.lua:1687 | pending, sentence |  |  |  |
| this character | UI/BugText.lua:1697 | pending, label |  |  |  |
| nor can the reason be shown | UI/BugText.lua:1715 | pending, sentence |  |  |  |
| 1. Press Cmd+C | UI/Bug.lua:145 (+1) | label |  |  |  |
| 1. Press Ctrl+C | UI/Bug.lua:145 (+1) | label |  |  |  |
| 2. Paste it at %s | UI/Bug.lua:146 (+1) | format | s |  |  |
| Press this once you have pasted it there. The Claim button goes away. | UI/Bug.lua:158 | sentence |  |  |  |
| What would make Wuber better? | UI/Bug.lua:163 | sentence |  |  |  |
| The Wuber Helper sends it after you log out or /reload. Only your words and your Wuber version are sent. | UI/Bug.lua:165 | sentence |  |  |  |
| Sent next time the Wuber Helper runs. | UI/Bug.lua:166 | sentence |  |  |  |
| Send | UI/Bug.lua:168 (+1) | label |  |  |  |
| The Wuber window isn't loaded. | UI/Commands.lua:64 | sentence |  |  |  |
| The bug report isn't loaded. Restart the game to finish updating Wuber. | UI/Commands.lua:86 | sentence |  |  |  |
| Cleared the unsure-requests list. | UI/Commands.lua:98 | sentence |  |  |  |
| You drive with %s. Use its own window. | UI/Commands.lua:104 | format | s |  |  |
| Set up driving in the Drive tab first (%s): pick the Warlock who summons for you. | UI/Commands.lua:114 | format | s |  | glossary: summon, warlock |
| You can't drive right now. | UI/Commands.lua:116 | sentence |  |  |  |
| Driver mode isn't loaded, so riders can't see you yet. | UI/Commands.lua:121 | sentence |  |  | glossary: driver, rider |
| You're online as a driver at %s. | UI/Commands.lua:123 | format | s |  | glossary: driver |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | UI/Commands.lua:124 | sentence |  |  | glossary: rider |
| You're offline. | UI/Commands.lua:126 | sentence |  |  |  |
| %s sets your price. | UI/Commands.lua:170 | format | s |  |  |
| Your price is %s. Change it with %s. | UI/Commands.lua:175 | format | s s |  |  |
| The highest fare on Wuber is %s. | UI/Commands.lua:188 | format | s |  | glossary: fare |
| Your price is now %s. | UI/Commands.lua:199 | format | s |  |  |
| Drivers have been asked to check in. | UI/Commands.lua:205 | sentence |  |  | glossary: driver |
| Wuber can't send messages right now. | UI/Commands.lua:208 | sentence |  |  |  |
| Wait %s s before asking again. | UI/Commands.lua:210 | format | s |  |  |
| Update notes: off. | UI/Commands.lua:230 | sentence |  |  |  |
| Update notes: on. | UI/Commands.lua:230 | sentence |  |  |  |
| Use /wuber fx off, light or on. | UI/Commands.lua:242 | sentence |  |  |  |
| Effects: off. | UI/Commands.lua:247 | sentence |  |  |  |
| Effects: light. | UI/Commands.lua:249 | sentence |  |  |  |
| Effects: full. | UI/Commands.lua:251 | sentence |  |  |  |
| Theme: %s &#124; Skins: %s | UI/Commands.lua:276 | format | s s |  |  |
| Theme: %s | UI/Commands.lua:278 | format | s |  |  |
| Theme preview isn't loaded. Restart the game to finish updating Wuber. | UI/Commands.lua:286 | sentence |  |  |  |
| Quick setup isn't loaded. Restart the game to finish updating Wuber. | UI/Commands.lua:294 | sentence |  |  |  |
| Colourblind colours: off. | UI/Commands.lua:311 | sentence |  |  |  |
| Colourblind colours: on. | UI/Commands.lua:311 | sentence |  |  |  |
| Particles: %s. | UI/Commands.lua:322 | format | s |  |  |
| Particles: %s (use off, low, medium, or high). | UI/Commands.lua:325 | format | s |  |  |
| Theme: %s. | UI/Commands.lua:337 | format | s |  |  |
| Use /wuber theme <id&#124;list&#124;test&#124;setup&#124;cb on&#124;off&#124;particles off&#124;low&#124;medium&#124;high>. | UI/Commands.lua:341 | sentence |  |  |  |
| Nothing is hidden right now. | UI/Commands.lua:364 | sentence |  |  |  |
| Hidden right now, and why: | UI/Commands.lua:367 | sentence |  |  |  |
| version %s. | UI/Commands.lua:384 | format | s |  |  |
| Driving: with %s. | UI/Commands.lua:397 | format | s |  |  |
| Driving: online at %s. Requests waiting: %s. | UI/Commands.lua:399 | format | s s |  |  |
| Driving: offline. | UI/Commands.lua:401 | sentence |  |  |  |
| Your ride: %s, %s with %s. | UI/Commands.lua:405 | format | s s s |  | glossary: ride |
| Messages: %s sent, %s heard, %s failed, %s waiting. | UI/Commands.lua:408 | format | s s s s |  |  |
| Memory usage isn't available right now. | UI/Commands.lua:424 (+1) | sentence |  |  |  |
| Wuber memory: %.2f MB (%d KB). | UI/Commands.lua:435 | format | f d |  |  |
| Wuber memory: %.0f KB. | UI/Commands.lua:437 | format | f |  |  |
| Drawing windows | UI/Commands.lua:562 (+1) | label |  |  |  |
| Pictures | UI/Commands.lua:589 | label |  |  |  |
| Fonts | UI/Commands.lua:610 | label |  |  |  |
| Animations | UI/Commands.lua:645 | label |  |  |  |
| Your position on the map | UI/Commands.lua:671 | label |  |  |  |
| Distances (time saved, map pins) | UI/Commands.lua:672 | sentence |  |  |  |
| Wuber network | UI/Commands.lua:677 | label |  |  |  |
| Wuber channel (optional) | UI/Commands.lua:689 | label |  |  |  |
| not joined: %s | UI/Commands.lua:689 | format | s |  |  |
| Chat channel slots free: %d of 3 wanted | UI/Commands.lua:692 | format | d |  |  |
| Invites and groups | UI/Commands.lua:693 | label |  |  | glossary: group |
| test heading: Summons | UI/Commands.lua:698 | context |  |  | glossary: summon |
| Money and where you are | UI/Commands.lua:701 | label |  |  |  |
| Request buttons | UI/Commands.lua:709 | label |  |  |  |
| Accept the driver's invite for you | UI/Commands.lua:711 | sentence |  |  | glossary: driver |
| the game refused it on this version (you click Accept invite instead) | UI/Commands.lua:712 | sentence |  |  |  |
| the game refused it on this version | UI/Commands.lua:716 | sentence |  |  |  |
| Crowns over heads (nameplates) | UI/Commands.lua:717 | sentence |  |  |  |
| All %s checks passed. | UI/Commands.lua:730 | format | s |  |  |
| %s of %s checks failed: %s | UI/Commands.lua:732 | format | s s s |  |  |
| Advanced mode: off. | UI/Commands.lua:801 | sentence |  |  |  |
| Advanced mode: on. | UI/Commands.lua:801 | sentence |  |  |  |
| Pick your server type first | UI/Commands.lua:837 | sentence |  |  |  |
| Open or close Wuber | UI/Commands.lua:995 | label |  |  |  |
| Why | UI/Commands.lua:348 (+2) | pending, label |  |  |  |
| Wuber summons Ratchet 50s | UI/Commands.lua:595 | pending, sentence |  |  | glossary: summon |
| C_Map world positions | UI/Commands.lua:672 | pending, label |  |  |  |
| Christmas hat preview: off. | UI/Commands.lua:769 | pending, sentence |  |  |  |
| Christmas hat preview: on. | UI/Commands.lua:769 | pending, sentence |  |  |  |
| Request | UI/Commands.lua:853 | pending, label |  |  |  |
| Text | UI/Commands.lua:854 | pending, label |  |  |  |
| Command | UI/Commands.lua:855 | pending, label |  |  |  |
| Readiness | UI/Commands.lua:856 | pending, label |  |  |  |
| Bug | UI/Commands.lua:861 | pending, label |  |  |  |
| Rings | UI/Commands.lua:925 | pending, label |  |  |  |
| BINDING_NAME_CLICK WuberDriveButton:LeftButton | UI/Commands.lua:997 | pending, sentence |  |  |  |
| Wuber Eats is unavailable on this client | Eats/Switch.lua:45 (+1) | sentence |  |  |  |
| Wuber Eats is unavailable on this client (it hit an error) | Eats/Switch.lua:45 (+1) | sentence |  |  |  |
| Wuber Eats is on. | Eats/Switch.lua:47 | sentence |  |  |  |
| Conjured food | Eats/Items.lua:121 (+3) | label |  |  |  |
| Conjured water | Eats/Items.lua:121 (+3) | label |  |  |  |
| Ready now | Eats/Items.lua:159 (+1) | label |  |  |  |
| Delivering: off | Eats/Mage.lua:1008 (+1) | label |  |  |  |
| Drink | Eats/Mage.lua:851 | pending, label |  |  |  |
| direct ask | Eats/Mage.lua:1024 | pending, label |  |  |  |
| No answer from this Mage | Eats/Order.lua:70 | label |  |  | glossary: mage |
| Orders aren't getting through on this client | Eats/Order.lua:71 | sentence |  |  |  |
| Your Mage switched Eats off | Eats/Order.lua:72 | sentence |  |  | glossary: mage |
| Order cancelled | Eats/Order.lua:73 | label |  |  |  |
| Your Mage cancelled the order | Eats/Order.lua:74 | sentence |  |  | glossary: mage |
| Your Mage couldn't reach you. The order ended. | Eats/Order.lua:75 | sentence |  |  | glossary: mage |
| Your Mage handed the order back. Choose another Mage. | Eats/Order.lua:76 | sentence |  |  | glossary: mage |
| The order ran out of time | Eats/Order.lua:77 | sentence |  |  |  |
| Delivered | Eats/Order.lua:78 | label |  |  |  |
| Your Mage went offline. The order ended. | Eats/Order.lua:79 | sentence |  |  | glossary: mage |
| The buyer cancelled the order | Eats/Order.lua:80 (+1) | sentence |  |  |  |
| Accepted. The buyer is waiting for you. | Eats/Order.lua:81 | sentence |  |  |  |
| Try again | Eats/Order.lua:82 | label |  |  |  |
| Hand over to another Mage | Eats/Order.lua:83 | sentence |  |  | glossary: mage |
| You missed %d orders in a row, so Delivering is off. Turn it on again when you're back. | Eats/Order.lua:481 | format | d |  |  |
| %s ordered food or water. Open Wuber to answer. | Eats/Order.lua:721 | format | s |  |  |
| %s ordered. Open Wuber to answer. | Eats/Order.lua:722 | format | s |  |  |
| %s accepted. Your Mage is on the way. | Eats/Order.lua:884 | format | s |  | glossary: mage |
| %s declined the order | Eats/Order.lua:885 | format | s |  |  |
| %s is busy right now | Eats/Order.lua:886 | format | s |  |  |
| %s is out of stock | Eats/Order.lua:887 (+1) | format | s |  |  |
| %d stack ready, conjure %d more | Eats/Order.lua:912 | plural | d d |  |  |
| %d stacks ready, conjure %d more | Eats/Order.lua:912 | plural | d d |  |  |
| conjure %d | Eats/Order.lua:914 | format | d |  |  |
| %s in %s · level %d | Eats/Order.lua:933 | format | s s d |  | glossary: level |
| %s in %s | Eats/Order.lua:935 | format | s s |  |  |
| Fee: %s | Eats/Order.lua:937 | format | s |  |  |
| Thirsty? A Mage can bring it. | Eats/Order.lua:93 | pending, sentence |  |  | glossary: mage |
| Details | Eats/Order.lua:98 | pending, label |  |  |  |
| Right-click %s's portrait, then Trade. | Eats/Handover.lua:115 | format | s |  |  |
| Check the trade: %s needs level %d. | Eats/Handover.lua:739 | format | s d |  | glossary: level |
| You ordered %s. | Eats/Handover.lua:744 | format | s |  |  |
| Position not shared by the game here | Eats/Track.lua:50 (+1) | sentence |  |  |  |
| Your Mage's position stopped arriving. | Eats/Track.lua:51 | sentence |  |  | glossary: mage |
| Your Mage is somewhere without a map. Probably a boat. | Eats/Track.lua:52 | sentence |  |  | glossary: boat, mage |
| This is really where your Mage is. We checked. | Eats/Track.lua:53 | sentence |  |  | glossary: mage |
| Your Mage has stopped. Probably drinking their own stock. | Eats/Track.lua:54 | sentence |  |  | glossary: mage |
| Your courier is exploring new business opportunities. | Eats/Track.lua:55 | sentence |  |  |  |
| Your Mage is nearby. Try to look like the one who ordered water. | Eats/Track.lua:56 | sentence |  |  | glossary: mage |
| About %d yards. About %d min (a guess). | Eats/Track.lua:343 | format | d d |  |  |
| Your Mage is in %s | Eats/Track.lua:378 | format | s |  | glossary: mage |
| Last seen %s ago | Eats/Track.lua:386 | format | s |  |  |
| Your Mage: %s | Eats/Track.lua:395 | format | s |  | glossary: mage |
| Your Mage took a shortcut through %s. | Eats/Track.lua:412 | format | s |  | glossary: mage |
| About %d yards east. About %d min (a guess). | Eats/Track.lua:552 | format | d d |  |  |
| About %d yards northeast. About %d min (a guess). | Eats/Track.lua:553 | format | d d |  |  |
| About %d yards north. About %d min (a guess). | Eats/Track.lua:554 | format | d d |  |  |
| About %d yards northwest. About %d min (a guess). | Eats/Track.lua:555 | format | d d |  |  |
| About %d yards west. About %d min (a guess). | Eats/Track.lua:556 | format | d d |  |  |
| About %d yards southwest. About %d min (a guess). | Eats/Track.lua:557 | format | d d |  |  |
| About %d yards south. About %d min (a guess). | Eats/Track.lua:558 | format | d d |  |  |
| About %d yards southeast. About %d min (a guess). | Eats/Track.lua:559 | format | d d |  |  |
| %s is near %s in %s | Eats/Track.lua:758 | format | s s s |  |  |
| %s is in %s | Eats/Track.lua:760 | format | s s |  |  |
| Unpaid Intern | Eats/Titles.lua:32 | label |  |  |  |
| Water Boy | Eats/Titles.lua:33 | label |  |  |  |
| Crumb Courier | Eats/Titles.lua:34 | label |  |  |  |
| Muffin Mule | Eats/Titles.lua:35 | label |  |  |  |
| Senior Water Boy | Eats/Titles.lua:36 | label |  |  |  |
| Assistant to the Regional Baker | Eats/Titles.lua:37 | sentence |  |  |  |
| Employee of the Month (Unpaid) | Eats/Titles.lua:38 | sentence |  |  |  |
| Promoted to Water Boy. No raise. | Eats/Titles.lua:41 | sentence |  |  |  |
| Crumb Courier. Your bag smells of bread now. | Eats/Titles.lua:42 | sentence |  |  |  |
| Muffin Mule. Carry on. | Eats/Titles.lua:43 | sentence |  |  |  |
| Senior Water Boy. Same job, longer name. | Eats/Titles.lua:44 | sentence |  |  |  |
| Assistant to the Regional Baker. Not 'Assistant Regional Baker'. | Eats/Titles.lua:45 | sentence |  |  |  |
| Employee of the Month. The plaque is conjured; it vanishes in 15 minutes. | Eats/Titles.lua:46 | sentence |  |  |  |
| Counted by the Mage's own Wuber. | Eats/Titles.lua:47 | sentence |  |  | glossary: mage |
| Deliver it with Wuber Eats: riders order from you, and you set your own fee. | UI/Eats/Card.lua:33 | sentence |  |  | glossary: rider |
| Riders order from you, and you set your own fee. | UI/Eats/Card.lua:34 | sentence |  |  | glossary: rider |
| Start delivering | UI/Eats/Card.lua:36 (+1) | label |  |  |  |
| Order water | UI/Eats/Card.lua:37 | label |  |  |  |
| Order food | UI/Eats/Card.lua:38 | label |  |  |  |
| Your orders aren't getting through. Try again soon. | UI/Eats/Card.lua:42 (+1) | sentence |  |  |  |
| Learn Conjure Water or Conjure Food to deliver. | UI/Eats/Card.lua:43 (+1) | sentence |  |  |  |
| %d Mage delivering | UI/Eats/Card.lua:173 (+1) | plural | d |  | glossary: mage |
| %d Mages delivering | UI/Eats/Card.lua:173 (+1) | plural | d |  | glossary: mage |
| Shown | UI/Eats/Card.lua:708 | pending, label |  |  |  |
| Delivering: on | UI/Eats/Console.lua:28 | label |  |  |  |
| Water ready | UI/Eats/Console.lua:30 | label |  |  |  |
| Food ready | UI/Eats/Console.lua:31 | label |  |  |  |
| Fee per order | UI/Eats/Console.lua:32 | label |  |  |  |
| Up to 6 stacks (one trade) | UI/Eats/Console.lua:33 (+1) | sentence |  |  |  |
| Advertise deliveries | UI/Eats/Console.lua:38 | label |  |  |  |
| You can make | UI/Eats/Console.lua:41 | label |  |  |  |
| In your bags | UI/Eats/Console.lua:42 | label |  |  |  |
| Delivering is paused while you are Away. | UI/Eats/Console.lua:44 | sentence |  |  |  |
| Invite my buyers so we can find each other | UI/Eats/Console.lua:47 | sentence |  |  |  |
| Accept | UI/Eats/Console.lua:49 | label |  |  |  |
| Decline | UI/Eats/Console.lua:50 | label |  |  |  |
| Can't reach them | UI/Eats/Console.lua:51 | label |  |  |  |
| Buyer is at an Inn. | UI/Eats/Console.lua:52 | sentence |  |  | glossary: inn |
| Buyer is not at an Inn. | UI/Eats/Console.lua:53 | sentence |  |  | glossary: inn |
| Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast. | UI/Eats/Console.lua:54 | sentence |  |  | glossary: inn |
| Ask to meet at an Inn | UI/Eats/Console.lua:55 | label |  |  | glossary: inn |
| To get your order faster, wait at an Inn or in a city and I'll come to you. | UI/Eats/Console.lua:56 | sentence |  |  | glossary: inn |
| Water: up to %s | UI/Eats/Console.lua:188 | format | s |  |  |
| Food: up to %s | UI/Eats/Console.lua:189 | format | s |  |  |
| console signup | UI/Eats/Console.lua:302 | pending, label |  |  |  |
| console deliver | UI/Eats/Console.lua:307 | pending, label |  |  |  |
| console ready | UI/Eats/Console.lua:311 | pending, label |  |  |  |
| console invite | UI/Eats/Console.lua:312 | pending, label |  |  |  |
| console more | UI/Eats/Console.lua:313 | pending, label |  |  |  |
| No Mages are delivering right now | UI/Eats/Shop.lua:38 | sentence |  |  | glossary: mage |
| In your zone | UI/Eats/Shop.lua:39 | label |  |  | glossary: zone |
| Your Mage comes to you. Your spot is shared with them until the order ends. | UI/Eats/Shop.lua:40 | sentence |  |  | glossary: mage |
| Add a stack | UI/Eats/Shop.lua:42 | label |  |  |  |
| Take a stack off | UI/Eats/Shop.lua:43 | label |  |  |  |
| Order | UI/Eats/Shop.lua:44 | label |  |  |  |
| Water | UI/Eats/Shop.lua:47 | label |  |  |  |
| Food | UI/Eats/Shop.lua:48 | label |  |  |  |
| Best for your level | UI/Eats/Shop.lua:51 | label |  |  | glossary: level |
| This Mage's best | UI/Eats/Shop.lua:52 | label |  |  | glossary: mage |
| Made to order | UI/Eats/Shop.lua:54 | label |  |  |  |
| This Mage hasn't said what they can make. | UI/Eats/Shop.lua:55 | sentence |  |  | glossary: mage |
| Stronger | UI/Eats/Shop.lua:56 | label |  |  |  |
| Weaker | UI/Eats/Shop.lua:57 | label |  |  |  |
| Change Mage | UI/Eats/Shop.lua:59 | label |  |  | glossary: mage |
| Try the next Mage | UI/Eats/Shop.lua:60 | label |  |  | glossary: mage |
| Faster delivery: wait at an Inn or in a city. | UI/Eats/Shop.lua:61 | sentence |  |  | glossary: inn |
| You're at an Inn: your Mage can reach you fast. | UI/Eats/Shop.lua:62 | sentence |  |  | glossary: inn, mage |
| Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready. | UI/Eats/Shop.lua:63 | sentence |  |  | glossary: inn, mage |
| That Mage isn't delivering any more | UI/Eats/Shop.lua:65 (+1) | sentence |  |  | glossary: mage |
| You already have an order | UI/Eats/Shop.lua:66 | sentence |  |  |  |
| Too many orders. Try again in a few minutes. | UI/Eats/Shop.lua:67 | sentence |  |  |  |
| The game didn't say which zone you're in | UI/Eats/Shop.lua:68 | sentence |  |  | glossary: zone |
| Wait %d s before ordering again | UI/Eats/Shop.lua:84 | format | d |  |  |
| Rank %d | UI/Eats/Shop.lua:150 | format | d |  |  |
| %s · level %d+ | UI/Eats/Shop.lua:246 | format | s d |  | glossary: level |
| Open trade | UI/Eats/Handover.lua:27 | label |  |  |  |
| Fill the trade | UI/Eats/Handover.lua:28 | label |  |  |  |
| Get close first | UI/Eats/Handover.lua:29 | label |  |  |  |
| The game refused the trade | UI/Eats/Handover.lua:30 | sentence |  |  |  |
| I got it | UI/Eats/Handover.lua:31 | label |  |  |  |
| Order again | UI/Eats/Handover.lua:32 | label |  |  |  |
| Invite %s | UI/Eats/Handover.lua:112 | format | s |  |  |
| Target %s | UI/Eats/Handover.lua:113 | format | s |  |  |
| %s wants food or water | UI/Eats/Handover.lua:204 | format | s |  |  |
| Wuber Eats: %d Mage delivering. Click to order. | UI/Eats/Offer.lua:42 | plural | d |  | glossary: mage |
| Wuber Eats: %d Mages delivering. Click to order. | UI/Eats/Offer.lua:42 | plural | d |  | glossary: mage |
| Fizzle | Stow/Data.lua:29 | pending, label |  |  |  |
| Hitch | Stow/Data.lua:30 | pending, label |  |  |  |
| Shortcut | Stow/Data.lua:31 | pending, label |  |  |  |
| Backseat | Stow/Data.lua:32 | pending, label |  |  |  |
| Roundabout | Stow/Data.lua:33 | pending, label |  |  |  |
| Detour | Stow/Data.lua:34 | pending, label |  |  |  |
| Layover | Stow/Data.lua:35 | pending, label |  |  |  |
| Jetlag | Stow/Data.lua:36 | pending, label |  |  |  |
| Feralas | Stow/Data.lua:45 | pending, label |  |  |  |
| Silithus | Stow/Data.lua:45 (+1) | pending, label |  |  |  |
| Tanaris | Stow/Data.lua:45 (+1) | pending, label |  |  |  |
| The Barrens | Stow/Data.lua:45 | pending, label |  |  |  |
| Winterspring | Stow/Data.lua:45 (+1) | pending, label |  |  |  |
| Desolace | Stow/Data.lua:46 (+1) | pending, label |  |  |  |
| Dustwallow Marsh | Stow/Data.lua:46 | pending, label |  |  |  |
| Stonetalon Mountains | Stow/Data.lua:46 | pending, label |  |  |  |
| Thousand Needles | Stow/Data.lua:46 | pending, label |  |  |  |
| Ashenvale | Stow/Data.lua:47 | pending, label |  |  |  |
| Azshara | Stow/Data.lua:47 | pending, label |  |  |  |
| Felwood | Stow/Data.lua:47 (+1) | pending, label |  |  |  |
| Un'Goro Crater | Stow/Data.lua:47 | pending, label |  |  |  |
| Eastern Plaguelands | Stow/Data.lua:48 (+1) | pending, label |  |  |  |
| Hillsbrad Foothills | Stow/Data.lua:48 | pending, label |  |  |  |
| Stranglethorn Vale | Stow/Data.lua:48 (+1) | pending, label |  |  |  |
| Badlands | Stow/Data.lua:49 (+1) | pending, label |  |  |  |
| Burning Steppes | Stow/Data.lua:49 | pending, label |  |  |  |
| Searing Gorge | Stow/Data.lua:49 (+1) | pending, label |  |  |  |
| Western Plaguelands | Stow/Data.lua:49 | pending, label |  |  |  |
| Arathi Highlands | Stow/Data.lua:50 | pending, label |  |  |  |
| Blasted Lands | Stow/Data.lua:50 | pending, label |  |  |  |
| Swamp of Sorrows | Stow/Data.lua:50 (+1) | pending, label |  |  |  |
| The Hinterlands | Stow/Data.lua:50 | pending, label |  |  |  |
| Mount Hyjal | Stow/Data.lua:51 | pending, label |  |  | glossary: mount |
| Silverpine Forest | Stow/Data.lua:51 | pending, label |  |  |  |
| Tirisfal Glades | Stow/Data.lua:51 | pending, label |  |  |  |
| Dun Morogh | Stow/Data.lua:53 | pending, label |  |  |  |
| Durotar | Stow/Data.lua:53 | pending, label |  |  |  |
| Elwynn Forest | Stow/Data.lua:53 | pending, label |  |  |  |
| Mulgore | Stow/Data.lua:53 | pending, label |  |  |  |
| Teldrassil | Stow/Data.lua:53 | pending, label |  |  |  |
| Booty Bay | Stow/Data.lua:96 | pending, label |  |  |  |
| Gadgetzan | Stow/Data.lua:96 | pending, label |  |  |  |
| Ratchet | Stow/Data.lua:96 (+1) | pending, label |  |  |  |
| Cenarion Hold | Stow/Data.lua:97 | pending, label |  |  |  |
| Everlook | Stow/Data.lua:97 | pending, label |  |  |  |
| Light's Hope Chapel | Stow/Data.lua:98 (+2) | pending, label |  |  |  |
| Nighthaven | Stow/Data.lua:98 (+2) | pending, label |  |  |  |
| Uldaman | Stow/Data.lua:100 | pending, label |  |  |  |
| Dire Maul | Stow/Data.lua:101 | pending, label |  |  |  |
| Maraudon | Stow/Data.lua:101 | pending, label |  |  |  |
| Onyxia's Lair | Stow/Data.lua:101 | pending, label |  |  |  |
| Blackrock Mountain | Stow/Data.lua:102 | pending, label |  |  |  |
| Stratholme | Stow/Data.lua:102 | pending, label |  |  |  |
| A Stowaway is here! | UI/Stow/Card.lua:39 | sentence |  |  |  |
| Already picked up here today | UI/Stow/Card.lua:40 | sentence |  |  |  |
| Wait. There is another one. | UI/Stow/Card.lua:41 (+1) | sentence |  |  |  |
| Pick it up | UI/Stow/Card.lua:42 (+1) | label |  |  |  |
| Find a summon | UI/Stow/Card.lua:43 | label |  |  | glossary: summon |
| Passenger list | UI/Stow/Card.lua:44 (+2) | label |  |  |  |
| Step outside to look | UI/Stow/Card.lua:48 | label |  |  |  |
| Land first | UI/Stow/Card.lua:49 | label |  |  |  |
| Not in a fight | UI/Stow/Card.lua:50 | label |  |  |  |
| Other continent | UI/Stow/Card.lua:51 | label |  |  |  |
| Finding you... | UI/Stow/Card.lua:52 | sentence |  |  |  |
| Common | UI/Stow/Card.lua:55 | label |  |  |  |
| Uncommon | UI/Stow/Card.lua:56 | label |  |  |  |
| Rare | UI/Stow/Card.lua:57 | label |  |  |  |
| Likes thunderstorms. Out all day. | UI/Stow/Card.lua:62 | sentence |  |  |  |
| Waits where the roads meet. | UI/Stow/Card.lua:63 | sentence |  |  |  |
| Knows a quicker way. Always. | UI/Stow/Card.lua:64 | sentence |  |  |  |
| Has a map. Has opinions. | UI/Stow/Card.lua:65 | sentence |  |  |  |
| Goes round and round the hills. | UI/Stow/Card.lua:66 | sentence |  |  |  |
| Never takes the straight road. | UI/Stow/Card.lua:67 | sentence |  |  |  |
| Naps wherever it lands. | UI/Stow/Card.lua:68 | sentence |  |  |  |
| Only out when it should be asleep. | UI/Stow/Card.lua:69 | sentence |  |  |  |
| "Did someone order a spark?" | UI/Stow/Card.lua:72 | sentence |  |  |  |
| "Going my way?" | UI/Stow/Card.lua:73 | label |  |  |  |
| "Trust me, it's faster." | UI/Stow/Card.lua:74 | label |  |  |  |
| "You missed the turn." | UI/Stow/Card.lua:75 | label |  |  |  |
| "Wheee. Again!" | UI/Stow/Card.lua:76 | label |  |  |  |
| "Scenic route it is." | UI/Stow/Card.lua:77 | label |  |  |  |
| "Five more minutes." | UI/Stow/Card.lua:78 | label |  |  |  |
| "What day is it?" | UI/Stow/Card.lua:79 | label |  |  |  |
| Fell out of a summon in a thunderstorm and kept the spark. | UI/Stow/Card.lua:84 | sentence |  |  | glossary: summon |
| Has had its thumb out since the very first summon. Not fussy where to. | UI/Stow/Card.lua:85 | sentence |  |  | glossary: summon |
| Knows a quicker way to everywhere. Has never once timed it. | UI/Stow/Card.lua:86 | sentence |  |  |  |
| Holds the map upside down and still tells you where to turn. | UI/Stow/Card.lua:87 | sentence |  |  |  |
| Took a roundabout once and never looked for the way off. | UI/Stow/Card.lua:88 | sentence |  |  |  |
| Wears a cone so it can close any road it likes. Usually the short one. | UI/Stow/Card.lua:89 | sentence |  |  |  |
| Missed its connection long ago and got comfy instead. | UI/Stow/Card.lua:90 | sentence |  |  |  |
| Came from somewhere it was already tomorrow. Hasn't slept since. | UI/Stow/Card.lua:91 | sentence |  |  |  |
| "Ooh, do that again!" | UI/Stow/Card.lua:94 | label |  |  |  |
| "Zap! Going up!" | UI/Stow/Card.lua:94 | label |  |  |  |
| "A lift! Knew you'd stop." | UI/Stow/Card.lua:95 | sentence |  |  |  |
| "Thumbs up! Let's go." | UI/Stow/Card.lua:95 | label |  |  |  |
| "Correct. I'm impressed." | UI/Stow/Card.lua:96 | sentence |  |  |  |
| "See? Quicker than walking." | UI/Stow/Card.lua:96 | sentence |  |  |  |
| "Finally, someone who listens!" | UI/Stow/Card.lua:97 | sentence |  |  |  |
| "Left, left, right. Perfect." | UI/Stow/Card.lua:97 | sentence |  |  |  |
| "Round and up! Again?" | UI/Stow/Card.lua:98 | label |  |  |  |
| "Wheee! Up we go!" | UI/Stow/Card.lua:98 | label |  |  |  |
| "Lovely route. Shall we?" | UI/Stow/Card.lua:99 | sentence |  |  |  |
| "Oh! The long way worked." | UI/Stow/Card.lua:99 | sentence |  |  |  |
| "Mmm. Carry me." | UI/Stow/Card.lua:100 | label |  |  |  |
| "Wake me when we land." | UI/Stow/Card.lua:100 | label |  |  |  |
| "At last. I was wide awake." | UI/Stow/Card.lua:101 | sentence |  |  |  |
| "Is it morning? Let's go!" | UI/Stow/Card.lua:101 | sentence |  |  |  |
| "Too quick for you!" | UI/Stow/Card.lua:104 | label |  |  |  |
| "Whoops. Static." | UI/Stow/Card.lua:104 | label |  |  |  |
| "Next one, maybe." | UI/Stow/Card.lua:105 | label |  |  |  |
| "No rush. I can wait." | UI/Stow/Card.lua:105 | label |  |  |  |
| "Not that one. Think." | UI/Stow/Card.lua:106 | label |  |  |  |
| "Wrong turn. I'd know." | UI/Stow/Card.lua:106 | label |  |  |  |
| "I did say second rune." | UI/Stow/Card.lua:107 | label |  |  |  |
| "No, no. The OTHER one." | UI/Stow/Card.lua:107 | label |  |  |  |
| "Dizzy? Me too!" | UI/Stow/Card.lua:108 | label |  |  |  |
| "Whoops! Round again!" | UI/Stow/Card.lua:108 | label |  |  |  |
| "Hmm. Road closed. Again?" | UI/Stow/Card.lua:109 | sentence |  |  |  |
| "Wrong turning. Nice view, though." | UI/Stow/Card.lua:109 | sentence |  |  |  |
| "Too bumpy. Gently..." | UI/Stow/Card.lua:110 | label |  |  |  |
| "Zzz... huh? Again?" | UI/Stow/Card.lua:110 | label |  |  |  |
| "No... or was that yesterday?" | UI/Stow/Card.lua:111 | sentence |  |  |  |
| "Too early. Or too late." | UI/Stow/Card.lua:111 | sentence |  |  |  |
| Rare Stowaway: %s, %s to %s | UI/Stow/Card.lua:202 | format | s s s |  |  |
| Go to %s | UI/Stow/Card.lua:216 | format | s |  |  |
| Signal: %d of 5 | UI/Stow/Card.lua:217 | format | d |  |  |
| Next spot at %s. | UI/Stow/Card.lua:245 | format | s |  |  |
| Anywhere in %s | UI/Stow/Card.lua:249 (+1) | format | s |  |  |
| Rare: %s, %s to %s | UI/Stow/Card.lua:257 | format | s s s |  |  |
| %d of %d picked up | UI/Stow/Card.lua:290 (+2) | format | d d |  |  |
| shelf size | UI/Stow/Card.lua:758 | pending, label |  |  |  |
| explore shelf | UI/Stow/Card.lua:792 | pending, label |  |  |  |
| Hit! | UI/Stow/Stage.lua:25 | sentence |  |  |  |
| Perfect! | UI/Stow/Stage.lua:26 | sentence |  |  |  |
| Missed | UI/Stow/Stage.lua:27 | label |  |  |  |
| It giggles. Let's make it easier. | UI/Stow/Stage.lua:28 | sentence |  |  |  |
| Paused: you are in a fight | UI/Stow/Stage.lua:29 | sentence |  |  |  |
| Click to carry on | UI/Stow/Stage.lua:30 | label |  |  |  |
| Picked up! | UI/Stow/Stage.lua:31 | sentence |  |  |  |
| Clean pickup | UI/Stow/Stage.lua:32 (+1) | label |  |  |  |
| Give it a lift | UI/Stow/Stage.lua:37 | label |  |  |  |
| Repeat the address | UI/Stow/Stage.lua:37 | label |  |  |  |
| %s joined your Passenger list | UI/Stow/Stage.lua:75 | format | s |  |  |
| Best time: %s | UI/Stow/Stage.lua:76 (+1) | format | s |  |  |
| Hold the mouse button to raise the pad. Keep it under %s. | UI/Stow/Stage.lua:602 | format | s |  |  |
| Watch the runes, then click them in the same order. | UI/Stow/Stage.lua:603 | sentence |  |  |  |
| leave area | UI/Stow/Stage.lua:582 | pending, label |  |  |  |
| stage hidden | UI/Stow/Stage.lua:583 | pending, label |  |  |  |
| stage left | UI/Stow/Stage.lua:584 | pending, label |  |  |  |
| fight over | UI/Stow/Stage.lua:682 | pending, label |  |  |  |
| Not picked up yet | UI/Stow/List.lua:25 | label |  |  |  |
| Nobody on board yet. | UI/Stow/List.lua:27 | sentence |  |  |  |
| %d are out today. | UI/Stow/List.lua:56 | format | d |  |  |
| x%d | UI/Stow/List.lua:79 | format | d |  |  |
| First picked up: %s, %s | UI/Stow/List.lua:80 | format | s s |  |  |
