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

3624 keys (ruRU has 53 more: the plural few forms).

| key | where | kind | places | max | notes |
|---|---|---|---|---|---|
| short month: Apr | Core/Locale.lua:239 | context |  |  |  |
| short month: Feb | Core/Locale.lua:239 | context |  |  |  |
| short month: Jan | Core/Locale.lua:239 | context |  |  |  |
| short month: Mar | Core/Locale.lua:239 | context |  |  |  |
| short month: Aug | Core/Locale.lua:240 | context |  |  |  |
| short month: Jul | Core/Locale.lua:240 | context |  |  |  |
| short month: Jun | Core/Locale.lua:240 | context |  |  |  |
| short month: May | Core/Locale.lua:240 | context |  |  |  |
| short month: Dec | Core/Locale.lua:241 | context |  |  |  |
| short month: Nov | Core/Locale.lua:241 | context |  |  |  |
| short month: Oct | Core/Locale.lua:241 | context |  |  |  |
| short month: Sep | Core/Locale.lua:241 | context |  |  |  |
| short date: %d %s | Core/Locale.lua:247 | context | d s |  |  |
| The game client is in English: Wuber shows English. | Core/Locale.lua:355 | sentence |  |  |  |
| Wuber shows English, as you chose. /wuber language on goes back to %s (%s), after a /reload. | Core/Locale.lua:359 | format | s s |  |  |
| Wuber shows English after a /reload. /wuber language on keeps %s (%s). | Core/Locale.lua:361 | format | s s |  |  |
| Wuber shows %s (%s). /wuber language off shows English instead, after a /reload. | Core/Locale.lua:363 | format | s s |  |  |
| Wuber shows %s (%s) after a /reload. /wuber language off keeps English. | Core/Locale.lua:365 | format | s s |  |  |
| Language test on: Wuber shows %s (%s). /wuber language off goes back to English. | Core/Locale.lua:368 | format | s s |  |  |
| Language test on: Wuber shows %s (%s) after a /reload. | Core/Locale.lua:370 | format | s s |  |  |
| Wuber shows English: %s (%s) is not switched on yet. /wuber language on tries it. | Core/Locale.lua:372 | format | s s |  |  |
| Abomination Crobana | Core/Base.lua:198 | pending, label |  |  |  |
| Angelol Wrlck | Core/Base.lua:198 | pending, label |  |  |  |
| Apotheker Deadhawk | Core/Base.lua:198 | pending, label |  |  |  |
| Assi Osborn | Core/Base.lua:198 | pending, label |  |  |  |
| Barrie Cinque | Core/Base.lua:198 | pending, label |  |  |  |
| Beschwörbert Unbeschworen | Core/Base.lua:198 | pending, sentence |  |  |  |
| Blazurg Nuxvomica | Core/Base.lua:198 | pending, label |  |  |  |
| Craito Go | Core/Base.lua:198 | pending, label |  |  |  |
| Dark Corner | Core/Base.lua:198 | pending, label |  |  |  |
| Doc Porter | Core/Base.lua:198 | pending, label |  |  |  |
| Drazhul Iceskull | Core/Base.lua:198 | pending, label |  |  |  |
| Enzo Pirelli | Core/Base.lua:198 | pending, label |  |  |  |
| Erc Jâsper | Core/Base.lua:198 | pending, label |  |  |  |
| Escar Duskspeaker | Core/Base.lua:198 | pending, label |  |  |  |
| Filia Mortis | Core/Base.lua:198 | pending, label |  |  |  |
| Granz Bert | Core/Base.lua:198 | pending, label |  |  |  |
| Ifear You | Core/Base.lua:198 | pending, label |  |  |  |
| Kage Oniyama | Core/Base.lua:198 | pending, label |  |  |  |
| Kylian Mbappeste | Core/Base.lua:198 | pending, label |  |  |  |
| Kyscha Velkrath | Core/Base.lua:198 | pending, label |  |  |  |
| Leumas Teufelszunge | Core/Base.lua:198 | pending, label |  |  |  |
| Lootwig Mcgreed | Core/Base.lua:198 | pending, label |  |  |  |
| Luna Soulshatter | Core/Base.lua:198 | pending, label |  |  |  |
| Lynara Pinias | Core/Base.lua:198 | pending, label |  |  |  |
| Lümmel Dot | Core/Base.lua:198 | pending, label |  |  |  |
| Mikesch Schwarzmaler | Core/Base.lua:198 | pending, label |  |  |  |
| Mow Laestor | Core/Base.lua:198 | pending, label |  |  |  |
| Nekrissa Morthera | Core/Base.lua:198 | pending, label |  |  |  |
| Nestum Noir | Core/Base.lua:198 | pending, label |  |  |  |
| Pan Kopfrkingl | Core/Base.lua:198 | pending, label |  |  |  |
| Plankid Mantus | Core/Base.lua:198 | pending, label |  |  |  |
| Rhasta Lock | Core/Base.lua:198 | pending, label |  |  |  |
| Ridegs Scheintot | Core/Base.lua:198 | pending, label |  |  |  |
| Sibyl Shepard | Core/Base.lua:198 | pending, label |  |  |  |
| Sir Fearalot | Core/Base.lua:198 | pending, label |  |  |  |
| Slovved Warlock | Core/Base.lua:198 | pending, label |  |  | glossary: warlock |
| Tokk Ro | Core/Base.lua:198 | pending, label |  |  |  |
| Twinkdeath Moansoul | Core/Base.lua:198 | pending, label |  |  |  |
| Tyrine Arlesia | Core/Base.lua:198 | pending, label |  |  |  |
| Tómmy Shelby | Core/Base.lua:198 | pending, label |  |  |  |
| Vespera Morgath | Core/Base.lua:198 | pending, label |  |  |  |
| Vexia Forg | Core/Base.lua:198 | pending, label |  |  |  |
| Vrilbert Thule | Core/Base.lua:198 | pending, label |  |  |  |
| Winston Gravecourt | Core/Base.lua:198 | pending, label |  |  |  |
| Zeus Keinplan | Core/Base.lua:198 | pending, label |  |  |  |
| Zulmarx Manifesto | Core/Base.lua:198 | pending, label |  |  |  |
| Bronze | Core/Stats.lua:228 (+1) | label |  |  |  |
| Gold | Core/Stats.lua:228 (+1) | label |  |  |  |
| Silver | Core/Stats.lua:228 (+1) | label |  |  |  |
| New rider | Core/Stats.lua:244 (+2) | label |  |  | glossary: rider |
| %s rider | Core/Stats.lua:261 (+4) | format | s |  | glossary: rider |
| %s ride | Core/Stats.lua:262 (+2) | plural | s |  | glossary: ride |
| %s rides | Core/Stats.lua:262 (+2) | plural | s |  | glossary: ride |
| Learner | Core/Stats.lua:268 | label |  |  |  |
| Cabbie | Core/Stats.lua:269 | label |  |  |  |
| Black Cab | Core/Stats.lua:270 | label |  |  |  |
| Chauffeur | Core/Stats.lua:271 | label |  |  |  |
| Has The Knowledge | Core/Stats.lua:272 | label |  |  |  |
| First Ride | Core/Stats.lua:292 | label |  |  | glossary: ride |
| Take your first ride. | Core/Stats.lua:292 | sentence |  |  | glossary: ride |
| 5 Rides | Core/Stats.lua:293 | label |  |  | glossary: ride |
| Take 5 rides. | Core/Stats.lua:293 | sentence |  |  | glossary: ride |
| 10 Rides | Core/Stats.lua:294 | label |  |  | glossary: ride |
| Take 10 rides. | Core/Stats.lua:294 | sentence |  |  | glossary: ride |
| 25 Rides | Core/Stats.lua:295 | label |  |  | glossary: ride |
| Take 25 rides. | Core/Stats.lua:295 | sentence |  |  | glossary: ride |
| 50 Rides | Core/Stats.lua:296 | label |  |  | glossary: ride |
| Take 50 rides. | Core/Stats.lua:296 | sentence |  |  | glossary: ride |
| 100 Rides | Core/Stats.lua:297 | label |  |  | glossary: ride |
| Take 100 rides. | Core/Stats.lua:297 | sentence |  |  | glossary: ride |
| Explorer | Core/Stats.lua:298 | label |  |  |  |
| Ride to 5 different places. | Core/Stats.lua:298 | sentence |  |  | glossary: ride |
| Globetrotter | Core/Stats.lua:299 | label |  |  |  |
| Ride to 10 different places. | Core/Stats.lua:299 | sentence |  |  | glossary: ride |
| Ride to 20 different places. | Core/Stats.lua:300 | sentence |  |  | glossary: ride |
| World Walker | Core/Stats.lua:300 | label |  |  |  |
| Hour Saver | Core/Stats.lua:301 | label |  |  |  |
| Save an hour of flying in total. | Core/Stats.lua:301 | sentence |  |  |  |
| Day Saver | Core/Stats.lua:302 | label |  |  |  |
| Save a whole day of flying in total. | Core/Stats.lua:302 | sentence |  |  |  |
| Loyal | Core/Stats.lua:303 | label |  |  |  |
| Take 5 rides with the same driver. | Core/Stats.lua:303 | sentence |  |  | glossary: driver, ride |
| Night Owl | Core/Stats.lua:304 | label |  |  |  |
| Take a ride between midnight and 5 am. | Core/Stats.lua:304 | sentence |  |  | glossary: ride |
| Ride on a Saturday and the Sunday after it. | Core/Stats.lua:305 | sentence |  |  | glossary: ride |
| Weekend Warrior | Core/Stats.lua:305 | label |  |  |  |
| Ride on 3 days in a row. | Core/Stats.lua:308 | sentence |  |  | glossary: ride |
| Three in a Row | Core/Stats.lua:308 | label |  |  |  |
| Ride on 7 days in a row. | Core/Stats.lua:309 | sentence |  |  | glossary: ride |
| Week Streak | Core/Stats.lua:309 | label |  |  |  |
| First City | Core/Stats.lua:310 | label |  |  |  |
| Take your first ride to a capital city. | Core/Stats.lua:310 | sentence |  |  | glossary: ride |
| First Town | Core/Stats.lua:311 | label |  |  |  |
| Take your first ride to a town. | Core/Stats.lua:311 | sentence |  |  | glossary: ride |
| First Dungeon | Core/Stats.lua:312 | label |  |  | glossary: dungeon |
| Take your first ride to a dungeon or raid. | Core/Stats.lua:312 | sentence |  |  | glossary: dungeon, raid, ride |
| Click the portal for a Warlock you found on the Clickers board. | Core/Stats.lua:313 | sentence |  |  | glossary: portal, warlock |
| First Click | Core/Stats.lua:313 | label |  |  |  |
| 10 Clicks | Core/Stats.lua:314 | label |  |  |  |
| Click 10 portals for Warlocks you found on the Clickers board. | Core/Stats.lua:314 | sentence |  |  | glossary: portal, warlock |
| 50 Clicks | Core/Stats.lua:315 | label |  |  |  |
| Click 50 portals for Warlocks you found on the Clickers board. | Core/Stats.lua:315 | sentence |  |  | glossary: portal, warlock |
| Take %s rides. | Core/Stats.lua:326 (+1) | format | s |  | glossary: ride |
| just now | Core/Runtime.lua:361 (+2) | label |  |  |  |
| %d min ago | Core/Runtime.lua:363 (+2) | format | d |  |  |
| %d h ago | Core/Runtime.lua:364 | format | d |  |  |
| the game blocked one of Wuber's actions. | Core/Runtime.lua:601 | sentence |  |  |  |
| the game blocked %s. | Core/Runtime.lua:602 | format | s |  |  |
| Unknown | Core/Runtime.lua:254 (+7) | pending, label |  |  |  |
| Sl | Core/Perf.lua:80 | pending, label |  |  |  |
| Perf (%.1fs, %s, %d calls): | Core/Perf.lua:132 | pending, format | f s d |  |  |
| Top total: | Core/Perf.lua:149 | pending, sentence |  |  |  |
|   %d. %s %.1fms (x%d) | Core/Perf.lua:152 (+1) | pending, format | d s f d |  |  |
| Top worst: | Core/Perf.lua:154 | pending, sentence |  |  |  |
| Performance probe: on (auto-off in 10 min). | Core/Perf.lua:172 | pending, sentence |  |  |  |
| Performance probe: off. | Core/Perf.lua:176 | pending, sentence |  |  |  |
| zone: Winterspring | Core/Places.lua:191 | context |  |  | glossary: zone |
| April | Core/Wrapped.lua:33 | label |  |  |  |
| August | Core/Wrapped.lua:33 | label |  |  |  |
| February | Core/Wrapped.lua:33 | label |  |  |  |
| January | Core/Wrapped.lua:33 | label |  |  |  |
| July | Core/Wrapped.lua:33 | label |  |  |  |
| June | Core/Wrapped.lua:33 | label |  |  |  |
| March | Core/Wrapped.lua:33 | label |  |  |  |
| May | Core/Wrapped.lua:33 | label |  |  |  |
| September | Core/Wrapped.lua:33 | label |  |  |  |
| December | Core/Wrapped.lua:34 | label |  |  |  |
| November | Core/Wrapped.lua:34 | label |  |  |  |
| October | Core/Wrapped.lua:34 | label |  |  |  |
| Wuber %s is out. Get it on CurseForge. | Net/Update.lua:131 | format | s |  |  |
| A newer Wuber is out. Click to open Help at "Where to get Wuber", which shows the address and how to turn this note off (/wuber updates off). | Net/Update.lua:139 | sentence |  |  |  |
| Update notice: already shown this session (Wuber %s is out). | Net/Update.lua:245 | format | s |  |  |
| Update notice: off (type /wuber updates on). | Net/Update.lua:246 | sentence |  |  |  |
| Update notice: not in combat. | Net/Update.lua:248 | sentence |  |  |  |
| Update notice: waits for another message to close. | Net/Update.lua:249 | sentence |  |  |  |
| Update notice: not during a ride. | Net/Update.lua:250 | sentence |  |  | glossary: ride |
| Update notice: not while you are summoning. | Net/Update.lua:251 | sentence |  |  |  |
| Community: not available in this game. | Net/Community.lua:305 | sentence |  |  |  |
| Community: not joined. | Net/Community.lua:306 | sentence |  |  |  |
| Community: joined, channel %s. | Net/Community.lua:308 | format | s |  |  |
| Community: joined. | Net/Community.lua:309 | sentence |  |  |  |
| not available (no C_Club) | Net/Community.lua:249 | pending, sentence |  |  |  |
| not a member of the Wuber community | Net/Community.lua:251 | pending, sentence |  |  |  |
| , switched off | Net/Community.lua:259 | pending, label |  |  |  |
| Leave combat first. | Net/Transport.lua:720 (+1) | sentence |  |  |  |
| Click Accept on the game's summon box. | Net/Transport.lua:724 | sentence |  |  | glossary: summon |
| %s rated your ride %s out of 5. | Net/Requests.lua:387 | format | s s |  | glossary: ride |
| Type %s in gold, %s in silver, %s in copper, then click Trade. | Net/Rides.lua:753 | format | s s s |  |  |
| Type %s in gold, %s in silver, then click Trade. | Net/Rides.lua:754 | format | s s |  |  |
| Type %s in gold, %s in copper, then click Trade. | Net/Rides.lua:755 | format | s s |  |  |
| Type %s in silver, %s in copper, then click Trade. | Net/Rides.lua:756 | format | s s |  |  |
| Type %s in gold, then click Trade. | Net/Rides.lua:757 | format | s |  |  |
| Type %s in silver, then click Trade. | Net/Rides.lua:758 | format | s |  |  |
| Type %s in copper, then click Trade. | Net/Rides.lua:759 | format | s |  |  |
| Nothing to pay. | Net/Rides.lua:760 | sentence |  |  |  |
| There's no ride to pay for. | Net/Rides.lua:767 | sentence |  |  | glossary: ride |
| Pay once you've arrived. | Net/Rides.lua:768 | sentence |  |  |  |
| Wait for your driver to open a trade. | Net/Rides.lua:769 | sentence |  |  | glossary: driver |
| That trade isn't with your driver. | Net/Rides.lua:772 (+1) | sentence |  |  | glossary: driver |
| This ride costs nothing, so there is nothing to pay. | Net/Rides.lua:777 | sentence |  |  | glossary: ride |
| You need %s. | Net/Rides.lua:782 | format | s |  |  |
| by boat | Net/Rides.lua:221 (+3) | pending, label |  |  | glossary: boat |
| by zeppelin | Net/Rides.lua:221 (+3) | pending, label |  |  |  |
| Sorry, I have to cancel - thanks anyway | Net/Rides.lua:338 (+1) | pending, sentence |  |  |  |
| Trade complete. | Net/Rides.lua:886 | pending, sentence |  |  |  |
| Network: channel joined, %d driver by whisper. | Net/Outreach.lua:463 | plural | d |  | glossary: driver, whisper |
| Network: channel joined, %d drivers by whisper. | Net/Outreach.lua:463 | plural | d |  | glossary: driver, whisper |
| Network: joined (channel %s). | Net/Outreach.lua:464 (+1) | format | s |  |  |
| Network: channel not joined, %d driver by whisper. | Net/Outreach.lua:466 | plural | d |  | glossary: driver, whisper |
| Network: channel not joined, %d drivers by whisper. | Net/Outreach.lua:466 | plural | d |  | glossary: driver, whisper |
| Network: not joined. Requests still work by whisper. | Net/Outreach.lua:467 (+1) | sentence |  |  | glossary: whisper |
| This account can't send addon messages: listening only. | Net/Outreach.lua:475 | sentence |  |  |  |
| realm unknown | Net/Outreach.lua:482 | label |  |  |  |
| by whisper | Net/Outreach.lua:483 | label |  |  | glossary: whisper |
| in the community | Net/Outreach.lua:483 | label |  |  |  |
| on the channel | Net/Outreach.lua:483 | label |  |  |  |
| Drivers online: %s (%s). | Net/Outreach.lua:486 | format | s s |  | glossary: driver |
| Drivers online: %s. | Net/Outreach.lua:487 (+1) | format | s |  | glossary: driver |
| Ruleset: %s. | Net/Outreach.lua:491 | format | s |  |  |
| unknown | Net/Outreach.lua:491 (+1) | label |  |  |  |
| Allgemein | Net/Outreach.lua:84 | pending, label |  |  |  |
| Generale | Net/Outreach.lua:84 | pending, label |  |  |  |
| Geral | Net/Outreach.lua:84 | pending, label |  |  |  |
| Comercio | Net/Outreach.lua:85 | pending, label |  |  |  |
| Commerce | Net/Outreach.lua:85 | pending, label |  |  |  |
| Commercio | Net/Outreach.lua:85 | pending, label |  |  |  |
| Handel | Net/Outreach.lua:85 | pending, label |  |  |  |
| Comercio (Servicios) | Net/Outreach.lua:86 | pending, label |  |  |  |
| Commerce (Services) | Net/Outreach.lua:86 | pending, label |  |  |  |
| Commercio (Servizi) | Net/Outreach.lua:86 | pending, label |  |  |  |
| Comércio (Serviços) | Net/Outreach.lua:86 | pending, label |  |  |  |
| Handel (Dienstleistungen) | Net/Outreach.lua:86 | pending, sentence |  |  |  |
| Amber | Net/Portal.lua:164 | pending, label |  |  |  |
| Azure | Net/Portal.lua:164 | pending, label |  |  |  |
| Copper | Net/Portal.lua:164 | pending, label |  |  |  |
| Crimson | Net/Portal.lua:164 | pending, label |  |  |  |
| Golden | Net/Portal.lua:164 | pending, label |  |  |  |
| Jade | Net/Portal.lua:164 | pending, label |  |  |  |
| Violet | Net/Portal.lua:164 | pending, label |  |  |  |
| Cobalt | Net/Portal.lua:165 | pending, label |  |  |  |
| Coral | Net/Portal.lua:165 | pending, label |  |  |  |
| Emerald | Net/Portal.lua:165 | pending, label |  |  |  |
| Indigo | Net/Portal.lua:165 | pending, label |  |  |  |
| Ivory | Net/Portal.lua:165 | pending, label |  |  |  |
| Scarlet | Net/Portal.lua:165 | pending, label |  |  |  |
| Teal | Net/Portal.lua:165 | pending, label |  |  |  |
| Mossy | Net/Portal.lua:166 | pending, label |  |  |  |
| Opal | Net/Portal.lua:166 | pending, label |  |  |  |
| Pearl | Net/Portal.lua:166 | pending, label |  |  |  |
| Ruby | Net/Portal.lua:166 | pending, label |  |  |  |
| Russet | Net/Portal.lua:166 | pending, label |  |  |  |
| Saffron | Net/Portal.lua:166 | pending, label |  |  |  |
| Sapphire | Net/Portal.lua:166 | pending, label |  |  |  |
| Topaz | Net/Portal.lua:166 | pending, label |  |  |  |
| Brave | Net/Portal.lua:167 | pending, label |  |  |  |
| Breezy | Net/Portal.lua:167 | pending, label |  |  |  |
| Frosty | Net/Portal.lua:167 | pending, label |  |  |  |
| Gentle | Net/Portal.lua:167 | pending, label |  |  |  |
| Mellow | Net/Portal.lua:167 | pending, label |  |  |  |
| Misty | Net/Portal.lua:167 | pending, label |  |  |  |
| Starry | Net/Portal.lua:167 | pending, label |  |  |  |
| Sunny | Net/Portal.lua:167 | pending, label |  |  |  |
| Clever | Net/Portal.lua:168 | pending, label |  |  |  |
| Jolly | Net/Portal.lua:168 | pending, label |  |  |  |
| Lucky | Net/Portal.lua:168 | pending, label |  |  |  |
| Merry | Net/Portal.lua:168 | pending, label |  |  |  |
| Nimble | Net/Portal.lua:168 | pending, label |  |  |  |
| Plucky | Net/Portal.lua:168 | pending, label |  |  |  |
| Quiet | Net/Portal.lua:168 | pending, label |  |  |  |
| Swift | Net/Portal.lua:168 | pending, label |  |  |  |
| Bright | Net/Portal.lua:169 | pending, label |  |  |  |
| Calm | Net/Portal.lua:169 | pending, label |  |  |  |
| Cosy | Net/Portal.lua:169 | pending, label |  |  |  |
| Happy | Net/Portal.lua:169 | pending, label |  |  |  |
| Kind | Net/Portal.lua:169 | pending, label |  |  |  |
| Proud | Net/Portal.lua:169 | pending, label |  |  |  |
| Sleepy | Net/Portal.lua:169 | pending, label |  |  |  |
| Witty | Net/Portal.lua:169 | pending, label |  |  |  |
| Arcane | Net/Portal.lua:170 | pending, label |  |  |  |
| Bold | Net/Portal.lua:170 (+1) | pending, label |  |  |  |
| Dusky | Net/Portal.lua:170 | pending, label |  |  |  |
| Lunar | Net/Portal.lua:170 | pending, label |  |  |  |
| Rosy | Net/Portal.lua:170 | pending, label |  |  |  |
| Snowy | Net/Portal.lua:170 | pending, label |  |  |  |
| Solar | Net/Portal.lua:170 | pending, label |  |  |  |
| Stormy | Net/Portal.lua:170 | pending, label |  |  |  |
| Cheery | Net/Portal.lua:171 | pending, label |  |  |  |
| Dapper | Net/Portal.lua:171 | pending, label |  |  |  |
| Leafy | Net/Portal.lua:171 | pending, label |  |  |  |
| Noble | Net/Portal.lua:171 | pending, label |  |  |  |
| Sandy | Net/Portal.lua:171 | pending, label |  |  |  |
| Steady | Net/Portal.lua:171 | pending, label |  |  |  |
| Velvet | Net/Portal.lua:171 | pending, label |  |  |  |
| Wise | Net/Portal.lua:171 | pending, label |  |  |  |
| Gryphon | Net/Portal.lua:174 | pending, label |  |  |  |
| Kodo | Net/Portal.lua:174 | pending, label |  |  |  |
| Murloc | Net/Portal.lua:174 | pending, label |  |  |  |
| Otter | Net/Portal.lua:174 | pending, label |  |  |  |
| Owl | Net/Portal.lua:174 | pending, label |  |  |  |
| Raptor | Net/Portal.lua:174 | pending, label |  |  |  |
| Turtle | Net/Portal.lua:174 | pending, label |  |  |  |
| Wyvern | Net/Portal.lua:174 | pending, label |  |  |  |
| Bear | Net/Portal.lua:175 | pending, label |  |  |  |
| Beetle | Net/Portal.lua:175 | pending, label |  |  |  |
| Fox | Net/Portal.lua:175 | pending, label |  |  |  |
| Hare | Net/Portal.lua:175 | pending, label |  |  |  |
| Hawk | Net/Portal.lua:175 | pending, label |  |  |  |
| Moth | Net/Portal.lua:175 | pending, label |  |  |  |
| Stag | Net/Portal.lua:175 | pending, label |  |  |  |
| Wolf | Net/Portal.lua:175 | pending, label |  |  |  |
| Crab | Net/Portal.lua:176 | pending, label |  |  |  |
| Drake | Net/Portal.lua:176 | pending, label |  |  |  |
| Frog | Net/Portal.lua:176 | pending, label |  |  |  |
| Seal | Net/Portal.lua:176 | pending, label |  |  |  |
| Sprite | Net/Portal.lua:176 | pending, label |  |  |  |
| Toad | Net/Portal.lua:176 | pending, label |  |  |  |
| Whelp | Net/Portal.lua:176 | pending, label |  |  |  |
| Wisp | Net/Portal.lua:176 | pending, label |  |  |  |
| Furbolg | Net/Portal.lua:177 | pending, label |  |  |  |
| Gnome | Net/Portal.lua:177 | pending, label |  |  |  |
| Mammoth | Net/Portal.lua:177 | pending, label |  |  |  |
| Moonkin | Net/Portal.lua:177 | pending, label |  |  |  |
| Panda | Net/Portal.lua:177 | pending, label |  |  |  |
| Strider | Net/Portal.lua:177 | pending, label |  |  |  |
| Treant | Net/Portal.lua:177 | pending, label |  |  |  |
| Yak | Net/Portal.lua:177 | pending, label |  |  |  |
| Badger | Net/Portal.lua:178 | pending, label |  |  |  |
| Crane | Net/Portal.lua:178 | pending, label |  |  |  |
| Heron | Net/Portal.lua:178 | pending, label |  |  |  |
| Lynx | Net/Portal.lua:178 | pending, label |  |  |  |
| Robin | Net/Portal.lua:178 | pending, label |  |  |  |
| Sparrow | Net/Portal.lua:178 | pending, label |  |  |  |
| Squirrel | Net/Portal.lua:178 | pending, label |  |  |  |
| Swan | Net/Portal.lua:178 | pending, label |  |  |  |
| Elekk | Net/Portal.lua:179 | pending, label |  |  |  |
| Kitten | Net/Portal.lua:179 | pending, label |  |  |  |
| Mouse | Net/Portal.lua:179 | pending, label |  |  |  |
| Nightsaber | Net/Portal.lua:179 | pending, label |  |  |  |
| Phoenix | Net/Portal.lua:179 | pending, label |  |  |  |
| Pony | Net/Portal.lua:179 | pending, label |  |  |  |
| Rabbit | Net/Portal.lua:179 | pending, label |  |  |  |
| Talbuk | Net/Portal.lua:179 | pending, label |  |  |  |
| Lizard | Net/Portal.lua:180 | pending, label |  |  |  |
| Lobster | Net/Portal.lua:180 | pending, label |  |  |  |
| Parrot | Net/Portal.lua:180 | pending, label |  |  |  |
| Penguin | Net/Portal.lua:180 | pending, label |  |  |  |
| Raven | Net/Portal.lua:180 | pending, label |  |  |  |
| Snail | Net/Portal.lua:180 | pending, label |  |  |  |
| Tiger | Net/Portal.lua:180 | pending, label |  |  |  |
| Walrus | Net/Portal.lua:180 | pending, label |  |  |  |
| Dragonfly | Net/Portal.lua:181 | pending, label |  |  |  |
| Firefly | Net/Portal.lua:181 | pending, label |  |  |  |
| Goat | Net/Portal.lua:181 | pending, label |  |  |  |
| Hedgehog | Net/Portal.lua:181 | pending, label |  |  |  |
| Owlet | Net/Portal.lua:181 | pending, label |  |  |  |
| Panther | Net/Portal.lua:181 | pending, label |  |  |  |
| Ram | Net/Portal.lua:181 | pending, label |  |  |  |
| Tortoise | Net/Portal.lua:181 | pending, label |  |  |  |
| Status | Net/Provider.lua:73 | pending, label |  |  |  |
| Beacon | Net/Provider.lua:78 | pending, label |  |  |  |
| Drivers | Net/Provider.lua:83 | pending, label |  |  | glossary: driver |
| Queue | Net/Provider.lua:96 | pending, label |  |  |  |
| Group Finder (preview) | Net/GroupFinder.lua:39 | label |  |  | glossary: group |
| Find and be found through the game's Group Finder | Net/GroupFinder.lua:40 | sentence |  |  | glossary: group |
| You are listed in the Group Finder | Net/GroupFinder.lua:42 | sentence |  |  | glossary: group |
| You are not listed in the Group Finder | Net/GroupFinder.lua:43 | sentence |  |  | glossary: group |
| List me in the Group Finder | Net/GroupFinder.lua:44 | sentence |  |  | glossary: group |
| Remove my listing | Net/GroupFinder.lua:45 | label |  |  |  |
| Search the Group Finder | Net/GroupFinder.lua:46 | label |  |  | glossary: group |
| In the Group Finder, %s | Net/GroupFinder.lua:47 | format | s |  | glossary: group |
| %d more listings mention Wuber: open the Group Finder | Net/GroupFinder.lua:48 | format | d |  | glossary: group |
| You are offline but still listed in the Group Finder | Net/GroupFinder.lua:49 | sentence |  |  | glossary: group |
| Open the Group Finder, go to List yourself, choose the Custom category, pick a Playstyle, click the Note box and type the note below by hand, then List me. | Net/GroupFinder.lua:50 | sentence |  |  | glossary: group |
| Searching... | Net/GroupFinder.lua:51 | sentence |  |  |  |
| No Group Finder category found | Net/GroupFinder.lua:52 | sentence |  |  | glossary: group |
| The Group Finder is not available | Net/GroupFinder.lua:53 | sentence |  |  | glossary: group |
| Wuber summons to %s | Net/GroupFinder.lua:41 | pending, format | s |  | glossary: summon |
| Mode | Net/Clickers.lua:121 (+1) | pending, label |  |  |  |
| Busy | Net/Clickers.lua:125 | pending, label |  |  |  |
| Roster | Net/Clickers.lua:149 | pending, label |  |  |  |
| Opt | Net/Clickers.lua:183 (+1) | pending, label |  |  |  |
| Classic | Theme/Tokens.lua:1214 | label |  |  |  |
| Night-sky violet and gold. | Theme/Tokens.lua:1214 | sentence |  |  |  |
| Bright paper cards with dark ink. | Theme/Tokens.lua:1227 | sentence |  |  |  |
| Daylight | Theme/Tokens.lua:1227 | label |  |  |  |
| Deep charcoal with cool ice-blue highlights. | Theme/Tokens.lua:1240 | sentence |  |  |  |
| Night | Theme/Tokens.lua:1240 | label |  |  |  |
| Dark obsidian with Warlock fel-green highlights. | Theme/Tokens.lua:1253 | sentence |  |  | glossary: warlock |
| Fel | Theme/Tokens.lua:1253 | label |  |  |  |
| Ember | Theme/Tokens.lua:1266 | label |  |  |  |
| Warm charcoal-brown with copper and amber highlights. | Theme/Tokens.lua:1266 | sentence |  |  |  |
| Contrast | Theme/Tokens.lua:1279 | label |  |  |  |
| Pure black surfaces with maximum-contrast text. | Theme/Tokens.lua:1279 | sentence |  |  |  |
| Parchment | Theme/Tokens.lua:1292 | label |  |  |  |
| Warm paper surfaces with rich brown ink. | Theme/Tokens.lua:1292 | sentence |  |  |  |
| Deep blue-teal with crisp seafoam highlights. | Theme/Tokens.lua:1305 | sentence |  |  |  |
| Ocean | Theme/Tokens.lua:1305 | label |  |  |  |
| Rose | Theme/Tokens.lua:1318 | label |  |  |  |
| Soft pink paper with deep plum ink. | Theme/Tokens.lua:1318 | sentence |  |  |  |
| uruuru uruuru | Theme/Tokens.lua:291 | pending, label |  |  |  |
| Move | Theme/Anim.lua:209 | pending, label |  |  |  |
| Pop | Theme/Anim.lua:282 (+2) | pending, label |  |  |  |
| Push | Theme/Anim.lua:967 | pending, label |  |  |  |
| Pioneer | Theme/Widgets.lua:1272 | label |  |  |  |
| Pioneer: one of Wuber's first riders | Theme/Widgets.lua:1272 | sentence |  |  | glossary: rider |
| Pioneer Driver | Theme/Widgets.lua:1273 | label |  |  | glossary: driver |
| Pioneer Driver: one of Wuber's first drivers | Theme/Widgets.lua:1273 | sentence |  |  | glossary: driver |
| Crown | Theme/Widgets.lua:1217 | pending, label |  |  |  |
| Badge | Theme/Widgets.lua:1244 | pending, label |  |  |  |
| Close | Theme/Forms.lua:731 (+15) | label |  |  |  |
| Close this without changing anything else. | Theme/Forms.lua:731 | sentence |  |  |  |
| under a minute | UI/Kit.lua:131 (+2) | label |  |  |  |
| %d min | UI/Kit.lua:133 (+5) | format | d |  |  |
| %d h | UI/Kit.lua:136 | format | d |  |  |
| %d h %d min | UI/Kit.lua:137 (+1) | format | d d |  |  |
| %dst | UI/Kit.lua:155 | format | d |  |  |
| %dnd | UI/Kit.lua:156 | format | d |  |  |
| %drd | UI/Kit.lua:157 | format | d |  |  |
| %dth | UI/Kit.lua:159 | format | d |  |  |
| Saves about %s of flying | UI/Kit.lua:173 | format | s |  |  |
| Worth about %s of your time | UI/Kit.lua:176 | format | s |  |  |
| your driver | UI/Kit.lua:304 (+1) | label |  |  | glossary: driver |
| your destination | UI/Kit.lua:305 | label |  |  |  |
| Flying: %s · this summon really cost %s | UI/Kit.lua:404 | format | s s |  | glossary: summon |
| Flying here would cost %s · this summon really cost %s | UI/Kit.lua:405 | format | s s |  | glossary: summon |
| Flying here costs %s · this summon really costs %s | UI/Kit.lua:406 | format | s s |  | glossary: summon |
| Flying: %s · the summon cost the same | UI/Kit.lua:409 | format | s |  | glossary: summon |
| Flying here would cost %s · the summon cost the same | UI/Kit.lua:410 | format | s |  | glossary: summon |
| Flying here costs %s · the summon costs the same | UI/Kit.lua:411 | format | s |  | glossary: summon |
| Flying: %s · this summon saved you %s | UI/Kit.lua:414 | format | s s |  | glossary: summon |
| Flying here would cost %s · this summon saved you %s | UI/Kit.lua:415 | format | s s |  | glossary: summon |
| Flying here costs %s · this summon saves you %s | UI/Kit.lua:416 | format | s s |  | glossary: summon |
| Saved %s of flight costs | UI/Kit.lua:444 | format | s |  |  |
| %s-day ride streak | UI/Kit.lua:456 | format | s |  | glossary: ride |
| %s rides with %s | UI/Kit.lua:460 | format | s s |  | glossary: ride |
| %s in all | UI/Kit.lua:463 | format | s |  |  |
| Puts back what was just reset. | UI/Toasts.lua:330 | sentence |  |  |  |
| Click to see this driver and book a ride. | UI/Toasts.lua:417 (+1) | sentence |  |  | glossary: driver, ride |
| Click to open Wuber. | UI/Toasts.lua:418 | sentence |  |  |  |
| Undo | UI/Toasts.lua:595 (+1) | label |  |  |  |
| That driver has gone offline | UI/Secure.lua:56 | sentence |  |  | glossary: driver |
| That's you! | UI/Secure.lua:57 | sentence |  |  |  |
| That driver has paused for now | UI/Secure.lua:58 | sentence |  |  | glossary: driver |
| You already have a ride under way | UI/Secure.lua:59 | sentence |  |  | glossary: ride |
| Leave your group first | UI/Secure.lua:60 (+1) | label |  |  | glossary: group |
| The network is unavailable | UI/Secure.lua:61 | sentence |  |  |  |
| You're already there | UI/Secure.lua:62 | label |  |  |  |
| Too late to cancel now | UI/Secure.lua:130 (+1) | label |  |  |  |
| Ride cancelled | UI/Secure.lua:142 (+1) | label |  |  | glossary: ride |
| Ride cancelled. No whisper in combat. | UI/Secure.lua:144 | sentence |  |  | glossary: ride, whisper |
| Can't request in combat | UI/Secure.lua:294 | label |  |  |  |
| Couldn't send the request | UI/Secure.lua:301 (+3) | sentence |  |  |  |
| Request sent. No whisper in combat. | UI/Secure.lua:304 (+1) | sentence |  |  | glossary: whisper |
| Not in combat. | UI/Secure.lua:342 (+7) | sentence |  |  |  |
| Share after combat | UI/Secure.lua:558 (+11) | label |  |  |  |
| Drive | UI/Window.lua:235 | label |  |  | the driver's tab: selling summons (noun) |
| Ride | UI/Window.lua:235 (+1) | label |  |  | the rider's tab: the summon they booked (noun); glossary: ride |
| Trips | UI/Window.lua:235 (+1) | label |  |  |  |
| Clickers | UI/Window.lua:236 | label |  |  |  |
| Find a Warlock and book a summon. | UI/Window.lua:240 | sentence |  |  | glossary: summon, warlock |
| Your rides, your rider level and the milestones you've earned. | UI/Window.lua:241 | sentence |  |  | glossary: level, ride, rider |
| Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews). | UI/Window.lua:242 | sentence |  |  | glossary: crew, driver, summon, warlock |
| Warlocks who need people to click their portal. Offer to click for one. | UI/Window.lua:244 | sentence |  |  | glossary: portal, warlock |
| Open the %s tab. | UI/Window.lua:471 | format | s |  |  |
| Wuber is simpler now. Everything else is in Settings: Advanced mode. | UI/Window.lua:786 | sentence |  |  |  |
| Hide Wuber. Your ride carries on; type /wuber to open it again. | UI/Window.lua:852 | sentence |  |  | glossary: ride |
| Settings | UI/Window.lua:897 (+3) | label |  |  |  |
| Every driving option, in plain words, and the rest of Wuber's settings. | UI/Window.lua:898 | sentence |  |  |  |
| Sounds, effects, the map, your time's worth, and a check of your game. | UI/Window.lua:899 | sentence |  |  |  |
| Network offline | UI/Rider/HomeMap.lua:110 | label |  |  |  |
| Back to your ride's screen. | UI/Rider/HomeMap.lua:131 | sentence |  |  | glossary: ride |
| Your ride | UI/Rider/HomeMap.lua:131 (+1) | label |  |  | glossary: ride |
| Wuber founder | UI/Rider/HomeMap.lua:198 (+4) | label |  |  |  |
| %s · to %s | UI/Rider/HomeMap.lua:201 | format | s s |  |  |
| Click to request | UI/Rider/HomeMap.lua:203 (+1) | label |  |  |  |
| Click to see this driver | UI/Rider/HomeMap.lua:203 | label |  |  | glossary: driver |
| You | UI/Rider/HomeMap.lua:235 (+6) | label |  |  |  |
| This is where riders see you. You can't book yourself. Click to open the Drive tab. | UI/Rider/HomeMap.lua:242 | sentence |  |  | glossary: rider |
| You, as a driver | UI/Rider/HomeMap.lua:242 (+1) | label |  |  | glossary: driver |
| You're %s in line | UI/Rider/HomeMap.lua:423 (+2) | format | s |  |  |
| You're next | UI/Rider/HomeMap.lua:423 (+3) | label |  |  |  |
| Your ride · %s to %s | UI/Rider/HomeMap.lua:425 | format | s s |  | glossary: ride |
| Azeroth | UI/Rider/HomeMap.lua:431 | label |  |  |  |
| continues by boat | UI/Rider/SeaRoute.lua:69 | label |  |  | glossary: boat |
| continues by zeppelin | UI/Rider/SeaRoute.lua:69 | label |  |  |  |
| Eastern Kingdoms | UI/Rider/WorldMap.lua:92 | label |  |  |  |
| Kalimdor | UI/Rider/WorldMap.lua:92 | label |  |  |  |
| A flight master. | UI/Rider/WorldMap.lua:725 | sentence |  |  | glossary: flight master |
| No queue | UI/Rider/WorldMap.lua:762 | label |  |  |  |
| %s in the queue | UI/Rider/WorldMap.lua:763 | format | s |  |  |
|  · busy | UI/Rider/WorldMap.lua:1000 (+1) | label |  |  |  |
|  · paused | UI/Rider/WorldMap.lua:1000 | label |  |  |  |
| Click to book %s. | UI/Rider/WorldMap.lua:1002 | format | s |  |  |
| Click to see this driver. | UI/Rider/WorldMap.lua:1002 | sentence |  |  | glossary: driver |
| To %s | UI/Rider/WorldMap.lua:1002 (+3) | format | s |  |  |
| Riders see you in %s for %s. | UI/Rider/WorldMap.lua:1081 | format | s s |  | glossary: rider |
| your place | UI/Rider/WorldMap.lua:1081 (+1) | label |  |  |  |
| You can't book yourself. Click to open the Drive tab. | UI/Rider/WorldMap.lua:1082 | sentence |  |  |  |
| %s riders want to go here.  | UI/Rider/WorldMap.lua:1148 | format | s |  | glossary: rider |
| 1 rider wants to go here.  | UI/Rider/WorldMap.lua:1148 | sentence |  |  | glossary: rider |
| Wanted: %s | UI/Rider/WorldMap.lua:1148 | format | s |  |  |
| Your bounty.  | UI/Rider/WorldMap.lua:1148 | label |  |  | glossary: bounty |
| A bounty is a wish, not a payment. | UI/Rider/WorldMap.lua:1149 | sentence |  |  | glossary: bounty |
| Boat | UI/Rider/WorldMap.lua:1415 (+1) | label |  |  | glossary: boat |
| Boat or zeppelin | UI/Rider/WorldMap.lua:1415 | label |  |  | glossary: boat |
| Flight | UI/Rider/WorldMap.lua:1419 | label |  |  |  |
| Bounty | UI/Rider/WorldMap.lua:1420 | label |  |  | glossary: bounty |
| Driver | UI/Rider/WorldMap.lua:1420 | label |  |  | glossary: driver |
| Here | UI/Rider/WorldMap.lua:1529 (+3) | label |  |  |  |
| The zone you're in, with drivers near you. | UI/Rider/WorldMap.lua:1529 | sentence |  |  | glossary: driver, zone |
| Both continents: flight routes, drivers and bounties. | UI/Rider/WorldMap.lua:1530 | sentence |  |  | glossary: driver |
| World | UI/Rider/WorldMap.lua:1530 | label |  |  |  |
| This driver | UI/Rider/Cards.lua:66 (+1) | label |  |  | glossary: driver |
| %s is a favourite. We'll tell you when they're online. | UI/Rider/Cards.lua:67 | format | s |  |  |
| %s is no longer a favourite | UI/Rider/Cards.lua:67 | format | s |  |  |
| %s is hidden. Show them again in Settings. | UI/Rider/Cards.lua:82 | format | s |  |  |
| That driver | UI/Rider/Cards.lua:82 | label |  |  | glossary: driver |
| Favourite | UI/Rider/Cards.lua:110 (+5) | label |  |  |  |
| Remove from your favourites. | UI/Rider/Cards.lua:111 | sentence |  |  |  |
| Add to your favourites: we'll tell you when they come online. | UI/Rider/Cards.lua:112 | sentence |  |  |  |
| Hide this driver | UI/Rider/Cards.lua:131 (+1) | label |  |  | glossary: driver |
| Favourites get a heart, and a note when they come online. | UI/Rider/Cards.lua:142 | sentence |  |  |  |
| You won't see this driver anywhere in Wuber. Settings can show them again. | UI/Rider/Cards.lua:143 | sentence |  |  | glossary: driver |
| Remove favourite | UI/Rider/Cards.lua:166 | label |  |  |  |
| Founder | UI/Rider/Cards.lua:204 (+1) | label |  |  |  |
| The people who made Wuber. Rides with them are the real deal. | UI/Rider/Cards.lua:206 | sentence |  |  | glossary: ride |
| %d verified summon. A summon is verified when a rider who asked through Wuber arrives by it. | UI/Rider/Cards.lua:240 | plural | d |  | glossary: rider, summon |
| %d verified summons. A summon is verified when a rider who asked through Wuber arrives by it. | UI/Rider/Cards.lua:240 | plural | d |  | glossary: rider, summon |
| %s has paused for now | UI/Rider/Cards.lua:295 | format | s |  |  |
| %s summons you to %s for %s. | UI/Rider/Cards.lua:307 | format | s s s |  | glossary: summon |
| %s runs it; %s (a Warlock) summons you to %s for %s. You pay %s. | UI/Rider/Cards.lua:308 | format | s s s s s |  | glossary: summon, warlock |
|  A Wuber founder. Wuber was made by this driver's team. | UI/Rider/Cards.lua:310 | sentence |  |  | glossary: driver |
|  Note: %s | UI/Rider/Cards.lua:316 | format | s |  |  |
|  Paused for now. | UI/Rider/Cards.lua:318 | sentence |  |  |  |
|  Click to book. | UI/Rider/Cards.lua:319 | sentence |  |  |  |
|  Click to book. Right-click to favourite or hide. | UI/Rider/Cards.lua:319 | sentence |  |  |  |
| %s's crew fought enemy players recently. You may land in a fight. | UI/Rider/Cards.lua:514 | format | s |  | glossary: crew |
| %s's crew fought enemy players just now. You may land in a fight. | UI/Rider/Cards.lua:515 | format | s |  | glossary: crew |
| %s's crew fought enemy players %s ago. You may land in a fight. | UI/Rider/Cards.lua:516 | format | s s |  | glossary: crew |
| The crew fought enemy players recently. You may land in a fight. | UI/Rider/Cards.lua:517 | sentence |  |  | glossary: crew |
| The crew fought enemy players just now. You may land in a fight. | UI/Rider/Cards.lua:518 | sentence |  |  | glossary: crew |
| The crew fought enemy players %s ago. You may land in a fight. | UI/Rider/Cards.lua:519 | format | s |  | glossary: crew |
| Hot drop | UI/Rider/Cards.lua:520 (+1) | label |  |  |  |
| Enemy players were seen near the summon spot. | UI/Rider/Cards.lua:522 | sentence |  |  | glossary: summon |
| PvP near the summon | UI/Rider/Cards.lua:537 (+2) | label |  |  | glossary: summon |
| No helpers needed | UI/Rider/Cards.lua:550 (+1) | label |  |  |  |
| Bring %d helper | UI/Rider/Cards.lua:552 (+1) | plural | d |  |  |
| Bring %d helpers | UI/Rider/Cards.lua:552 (+1) | plural | d |  |  |
| driver state: Open | UI/Rider/Cards.lua:556 (+1) | context |  |  | glossary: driver |
| Busy · %s waiting | UI/Rider/Cards.lua:558 | format | s |  |  |
| Busy · about 2 min | UI/Rider/Cards.lua:559 | label |  |  |  |
| Paused | UI/Rider/Cards.lua:561 (+6) | label |  |  |  |
| about %d sec | UI/Rider/Cards.lua:572 (+1) | format | d |  |  |
| about %s | UI/Rider/Cards.lua:573 (+9) | format | s |  |  |
| Updated %s | UI/Rider/Cards.lua:578 | format | s |  |  |
| heard %s | UI/Rider/Cards.lua:588 | format | s |  |  |
| Group full | UI/Rider/Cards.lua:599 (+1) | label |  |  | glossary: group |
| Usually %s | UI/Rider/Cards.lua:602 | format | s |  |  |
| Summoned by %s | UI/Rider/Cards.lua:612 (+1) | format | s |  |  |
| Where to? | UI/Rider/Cards.lua:700 (+3) | sentence |  |  |  |
| No drivers to %s right now | UI/Rider/Cards.lua:733 | format | s |  | glossary: driver |
| No place called %s | UI/Rider/Cards.lua:739 | format | s |  |  |
| Type a place, like Undercity or Booty Bay. Only drivers who match are listed. | UI/Rider/Cards.lua:748 | sentence |  |  | glossary: driver |
| Clear | UI/Rider/Cards.lua:749 (+7) | label |  |  |  |
| Clear the search and show every driver. | UI/Rider/Cards.lua:749 | sentence |  |  | glossary: driver |
| Sort: Price | UI/Rider/ListBar.lua:41 | label |  |  |  |
| Sort: Ready now | UI/Rider/ListBar.lua:42 | label |  |  |  |
| Sort: Best | UI/Rider/ListBar.lua:43 | label |  |  |  |
| Open now | UI/Rider/ListBar.lua:44 (+1) | label |  |  |  |
| Drivers set their own price and note. Wuber can't check them. | UI/Rider/ListBar.lua:45 | sentence |  |  | glossary: driver |
| Seen in the last 48 hours: | UI/Rider/ListBar.lua:46 | sentence |  |  |  |
| Sort the list | UI/Rider/ListBar.lua:47 | label |  |  |  |
| Best: drivers who can summon you now come first, then the quickest and cheapest. | UI/Rider/ListBar.lua:48 | sentence |  |  | glossary: driver, summon |
| Price: open drivers first, then busy, then paused; the cheapest first within each. Ready now: the same, but among busy drivers the shortest queue comes first. | UI/Rider/ListBar.lua:48 | sentence |  |  | glossary: driver |
| Show only drivers who are open, with nobody waiting and room in their group. Wuber does not keep this switch for next time. | UI/Rider/ListBar.lua:50 | sentence |  |  | glossary: driver, group |
| Listings are not checked | UI/Rider/ListBar.lua:51 | label |  |  |  |
| Each driver sets their own price and note. Wuber shows what they send and cannot check it. You pay in the trade window, after the summon. | UI/Rider/ListBar.lua:52 | sentence |  |  | glossary: driver, summon |
| Show every driver | UI/Rider/ListBar.lua:53 | label |  |  | glossary: driver |
| Turn Open now off. | UI/Rider/ListBar.lua:54 | sentence |  |  |  |
| Places where two or more drivers were seen in the last 48 hours. Tap one to be told when a driver to that place comes online. | UI/Rider/ListBar.lua:55 | sentence |  |  | glossary: driver |
|  busy driver hidden · Show | UI/Rider/ListBar.lua:60 | sentence |  |  | glossary: driver |
|  busy drivers hidden · Show | UI/Rider/ListBar.lua:60 | sentence |  |  | glossary: driver |
| Heard in chat | UI/Rider/HeardRows.lua:38 | label |  |  |  |
| Not Wuber drivers. Wuber only read what they wrote in public chat and can't check it. | UI/Rider/HeardRows.lua:39 | sentence |  |  | glossary: driver |
| Whisper | UI/Rider/HeardRows.lua:40 (+1) | label |  |  | glossary: whisper |
| no price given | UI/Rider/HeardRows.lua:41 | label |  |  |  |
| Whispered. Watch your chat for the answer. | UI/Rider/HeardRows.lua:42 | sentence |  |  |  |
| Summon to %s | UI/Rider/HeardRows.lua:107 (+1) | format | s |  | glossary: summon |
| Whisper %s | UI/Rider/HeardRows.lua:117 | format | s |  | glossary: whisper |
| Sends one whisper from you: "%s". After that it is between you and them. Wuber does not follow this ride.\nThey wrote: "%s" | UI/Rider/HeardRows.lua:120 | format | s s |  | glossary: ride, whisper |
| Sends one whisper from you: "%s". After that it is between you and them. Wuber does not follow this ride. | UI/Rider/HeardRows.lua:122 | format | s |  | glossary: ride, whisper |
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
| No more alerts for %s | UI/Rider/Home.lua:114 | format | s |  |  |
| We'll tell you when a driver to %s comes online | UI/Rider/Home.lua:114 | format | s |  | glossary: driver |
| Search for a place first. | UI/Rider/Home.lua:122 | sentence |  |  |  |
| You'll get a note when a driver to %s comes online. Click to stop. | UI/Rider/Home.lua:123 | format | s |  | glossary: driver |
| Get a note the moment a driver to %s comes online. | UI/Rider/Home.lua:124 | format | s |  | glossary: driver |
| Your usual | UI/Rider/Home.lua:185 (+2) | label |  |  |  |
| Your most frequent ride. One click takes you straight to booking it. | UI/Rider/Home.lua:202 (+1) | sentence |  |  | glossary: ride |
| You're off the summon list | UI/Rider/Home.lua:224 | sentence |  |  | glossary: summon |
| Asked %s's Warlocks for a summon | UI/Rider/Home.lua:227 | format | s |  | glossary: summon, warlock |
| Couldn't ask right now | UI/Rider/Home.lua:227 (+1) | label |  |  |  |
| Your raid · summons at no charge | UI/Rider/Home.lua:240 | sentence |  |  | glossary: raid, summon |
| Cancel request | UI/Rider/Home.lua:252 (+4) | label |  |  |  |
| Cancel my request | UI/Rider/Home.lua:255 | label |  |  |  |
| Takes you off your raid's summon list. | UI/Rider/Home.lua:255 | sentence |  |  | glossary: raid, summon |
| Raid summons | UI/Rider/Home.lua:258 (+1) | label |  |  | glossary: raid, summon |
| Your raid leader runs summons at no charge for the raid with Wuber. Ask here instead of typing in raid chat. | UI/Rider/Home.lua:258 | sentence |  |  | glossary: raid, summon |
| Get summoned to %s | UI/Rider/Home.lua:262 | format | s |  |  |
| You're on the summon list | UI/Rider/Home.lua:262 | sentence |  |  | glossary: summon |
| Your summon is coming | UI/Rider/Home.lua:262 | label |  |  | glossary: summon |
| the raid | UI/Rider/Home.lua:262 | label |  |  | glossary: raid |
| Accept when it pops | UI/Rider/Home.lua:264 | label |  |  |  |
| %d Warlock | UI/Rider/Home.lua:265 | plural | d |  | glossary: warlock |
| %d Warlocks | UI/Rider/Home.lua:265 | plural | d |  | glossary: warlock |
| %s runs summons | UI/Rider/Home.lua:265 | format | s |  | glossary: summon |
| A bounty is a wish, not a payment. You still pay the driver's fare. | UI/Rider/Home.lua:289 | sentence |  |  | glossary: bounty, driver, fare |
| Bounty pinned: drivers see you want %s | UI/Rider/Home.lua:330 | format | s |  | glossary: bounty, driver |
| Not during a ride | UI/Rider/Home.lua:332 | label |  |  | glossary: ride |
| Pick a town or city | UI/Rider/Home.lua:332 | label |  |  |  |
| Someone summons there now: book them | UI/Rider/Home.lua:332 | sentence |  |  | glossary: summon |
| Couldn't pin a bounty right now | UI/Rider/Home.lua:333 | sentence |  |  | glossary: bounty |
| Bounty taken down | UI/Rider/Home.lua:343 | label |  |  | glossary: bounty |
| Custom | UI/Rider/Home.lua:365 (+2) | label |  |  |  |
| Pledge %s | UI/Rider/Home.lua:391 | format | s |  |  |
| What you'd like to pay for a summon there. Drivers see it; nothing is paid now. | UI/Rider/Home.lua:391 | sentence |  |  | glossary: driver, summon |
| Your own amount | UI/Rider/Home.lua:391 (+1) | label |  |  |  |
| Type an amount like 60s or 1g 20s, then press Enter. | UI/Rider/Home.lua:399 | sentence |  |  |  |
| Pin | UI/Rider/Home.lua:404 (+1) | label |  |  |  |
| Pin a bounty | UI/Rider/Home.lua:417 (+3) | label |  |  | glossary: bounty |
| Drivers nearby see that you want %s for about %s for 30 minutes. %s | UI/Rider/Home.lua:418 | format | s s s |  | glossary: driver |
| this place | UI/Rider/Home.lua:418 (+1) | label |  |  |  |
| Pin %s | UI/Rider/Home.lua:445 | format | s |  |  |
| Drivers see that you want this place. It ends when you book a ride, a driver starts serving it, you take it down, or after 30 minutes. %s | UI/Rider/Home.lua:463 | format | s |  | glossary: driver, ride |
| Take down | UI/Rider/Home.lua:465 | label |  |  |  |
| Your bounty | UI/Rider/Home.lua:466 | label |  |  | glossary: bounty |
| Drivers stop seeing it. | UI/Rider/Home.lua:469 | sentence |  |  | glossary: driver |
| Take the bounty down | UI/Rider/Home.lua:469 | label |  |  | glossary: bounty |
| busy | UI/Rider/Home.lua:486 | label |  |  |  |
| paused | UI/Rider/Home.lua:487 (+1) | label |  |  |  |
| open | UI/Rider/Home.lua:488 | label |  |  |  |
| You're busy as a driver | UI/Rider/Home.lua:491 | label |  |  | glossary: driver |
| You're paused as a driver | UI/Rider/Home.lua:492 | sentence |  |  | glossary: driver |
| You're open as a driver | UI/Rider/Home.lua:493 | label |  |  | glossary: driver |
| somewhere | UI/Rider/Home.lua:495 | label |  |  |  |
| Riders see you like this, in their list and on the maps. You can't book yourself. Click to open the Drive tab. | UI/Rider/Home.lua:500 | sentence |  |  | glossary: rider |
| You're listed as a driver | UI/Rider/Home.lua:516 (+1) | sentence |  |  | glossary: driver |
| usual hours, 24-hour clock: %d-%d | UI/Rider/Home.lua:561 | context | d d |  |  |
| %d days ago | UI/Rider/Home.lua:580 | format | d |  |  |
| yesterday | UI/Rider/Home.lua:580 | label |  |  |  |
| Ping drivers | UI/Rider/Home.lua:620 (+2) | label |  |  | glossary: driver |
| Tell me | UI/Rider/Home.lua:622 (+1) | label |  |  |  |
| Tell me when a driver comes online | UI/Rider/Home.lua:633 (+1) | sentence |  |  | glossary: driver |
| Tell me when one to %s opens\n%s | UI/Rider/Home.lua:636 | format | s s |  |  |
| Tell drivers you want %s: pick what you'd pay, and drivers nearby see it for 30 minutes. %s | UI/Rider/Home.lua:653 | format | s s |  | glossary: driver |
| a place | UI/Rider/Home.lua:653 | label |  |  |  |
| Pin a bounty for %s\n%s | UI/Rider/Home.lua:654 | format | s s |  | glossary: bounty |
| Asked every driver to check in | UI/Rider/Home.lua:668 | sentence |  |  | glossary: driver |
| Drivers were just asked - they're answering | UI/Rider/Home.lua:668 | sentence |  |  | glossary: driver |
| Can't reach the network right now | UI/Rider/Home.lua:672 | sentence |  |  |  |
| You can ping again in %s s | UI/Rider/Home.lua:675 | format | s |  |  |
| Can't ping right now | UI/Rider/Home.lua:677 | label |  |  |  |
| Ask every driver online to check in now, in case one was missed. | UI/Rider/Home.lua:681 | sentence |  |  | glossary: driver |
| Why? | UI/Rider/Home.lua:705 | sentence |  |  |  |
| How Wuber finds drivers, and what helps when the list is short. | UI/Rider/Home.lua:711 | sentence |  |  | glossary: driver |
| Why can't I see anyone? | UI/Rider/Home.lua:711 | sentence |  |  |  |
| Get OpenMap to see drivers on your world map | UI/Rider/Home.lua:721 (+1) | sentence |  |  | glossary: driver, world map |
| Install the free OpenMap addon (on CurseForge) to see drivers, prices and your route on its world map. Without it you still see them on the game's own world map, and every driver here. | UI/Rider/Home.lua:723 (+1) | sentence |  |  | glossary: driver, world map |
| All | UI/Rider/Home.lua:752 (+1) | label |  |  |  |
| All drivers | UI/Rider/Home.lua:772 | label |  |  | glossary: driver |
| Show every driver online. | UI/Rider/Home.lua:773 | sentence |  |  | glossary: driver |
| Only drivers going to %s. | UI/Rider/Home.lua:774 | format | s |  | glossary: driver |
| Tell me when one opens | UI/Rider/Home.lua:867 | label |  |  |  |
| Hide this tip | UI/Rider/Home.lua:958 | label |  |  | glossary: tip |
| Wuber won't show it again. Settings > OpenMap says what it adds. | UI/Rider/Home.lua:958 | sentence |  |  |  |
| Ride again | UI/Rider/Home.lua:968 | label |  |  | glossary: ride |
| Request a summon | UI/Rider/Home.lua:977 (+1) | label |  |  | glossary: summon |
| Puts you on your raid's summon list (the same as typing 123 in raid chat). A Warlock summons you to the raid; accept when it pops. It costs nothing. | UI/Rider/Home.lua:980 | sentence |  |  | glossary: raid, summon, warlock |
| Drivers online | UI/Rider/Home.lua:1019 | label |  |  | glossary: driver |
| Drivers to %s | UI/Rider/Home.lua:1019 | format | s |  | glossary: driver |
| Matching drivers | UI/Rider/Home.lua:1019 | label |  |  | glossary: driver |
| %d open · %d online | UI/Rider/Home.lua:1025 | format | d d |  |  |
| Your bounty: %s for %s | UI/Rider/Home.lua:1088 | format | s s |  | glossary: bounty |
| %s min | UI/Rider/Home.lua:1089 | format | s |  |  |
| with %s | UI/Rider/Home.lua:1137 (+1) | format | s |  |  |
| Ride again · %s · %s | UI/Rider/Home.lua:1165 | format | s s |  | glossary: ride |
| Your usual: %s - nobody's there right now | UI/Rider/Home.lua:1171 | format | s |  |  |
| No drivers match that | UI/Rider/Home.lua:1212 | label |  |  | glossary: driver |
| No drivers to %s yet | UI/Rider/Home.lua:1212 | format | s |  | glossary: driver |
| No drivers online | UI/Rider/Home.lua:1214 | label |  |  | glossary: driver |
| Nobody summons to %s right now | UI/Rider/Home.lua:1264 | format | s |  | glossary: summon |
| We'll tell you when one's online | UI/Rider/Home.lua:1306 | sentence |  |  |  |
| Riders see you as paused. Open up on the Drive tab to take riders. | UI/Rider/Home.lua:1315 | sentence |  |  | glossary: rider |
| Riders see you in %s for %s. No other drivers are online. | UI/Rider/Home.lua:1316 | format | s s |  | glossary: driver, rider |
| Your bounty is up: drivers see you want it. | UI/Rider/Home.lua:1319 | sentence |  |  | glossary: bounty, driver |
| Pin a bounty so drivers see you want it: | UI/Rider/Home.lua:1320 | sentence |  |  | glossary: bounty, driver |
| Can't reach the Wuber network. Leave a chat channel, then type /reload. | UI/Rider/Home.lua:1322 | sentence |  |  |  |
| Usually here %s | UI/Rider/Home.lua:1330 (+1) | format | s |  |  |
| Last driver seen %s. Drivers appear here as soon as they open. | UI/Rider/Home.lua:1332 | format | s |  | glossary: driver |
| Drivers show up here the moment they go online. Fares from %s. | UI/Rider/Home.lua:1334 (+1) | format | s |  | glossary: driver, fare |
| You've mostly seen drivers around %s (local time). They appear here as soon as they open. | UI/Rider/Home.lua:1442 | format | s |  | glossary: driver |
| Ping again in %d s | UI/Rider/Home.lua:1450 | format | d |  |  |
| Your usual: hidden while you search. | UI/Rider/Home.lua:1698 | sentence |  |  |  |
| Your usual: no rides yet, so no usual place. | UI/Rider/Home.lua:1701 | sentence |  |  | glossary: ride |
| Your usual: you are already there. | UI/Rider/Home.lua:1702 | sentence |  |  |  |
| Your usual: %s is paused right now. | UI/Rider/Home.lua:1723 | format | s |  |  |
| Your usual: %s is not open at %s right now. | UI/Rider/Home.lua:1724 (+1) | format | s s |  |  |
| Your usual: nobody is open at %s. | UI/Rider/Home.lua:1735 | format | s |  |  |
| Bounties (driving): off in Settings. | UI/Rider/Home.lua:1739 | sentence |  |  |  |
| Bounty offers: a driver already serves that place. | UI/Rider/Home.lua:1740 | sentence |  |  | glossary: bounty, driver |
| Bounty offers: drivers are online right now. | UI/Rider/Home.lua:1741 | sentence |  |  | glossary: bounty, driver |
| Bounty offers: not while your raid runs summons. | UI/Rider/Home.lua:1742 | sentence |  |  | glossary: bounty, raid, summon |
| Bounty offers: only for a town or city. | UI/Rider/Home.lua:1743 | sentence |  |  | glossary: bounty |
| Bounty offers: you are already there. | UI/Rider/Home.lua:1744 | sentence |  |  | glossary: bounty |
| Bounty offers: Wuber can't reach its network. | UI/Rider/Home.lua:1745 | sentence |  |  | glossary: bounty |
| Bounty offers: you already have one pinned. | UI/Rider/Home.lua:1746 | sentence |  |  | glossary: bounty |
| Bounty offers: you are an open driver. | UI/Rider/Home.lua:1747 | sentence |  |  | glossary: bounty, driver |
| zeppelin | UI/Rider/Booking.lua:46 | label |  |  |  |
| boat | UI/Rider/Booking.lua:47 | label |  |  | glossary: boat |
| About the same | UI/Rider/Booking.lua:78 | label |  |  |  |
| Summon wins by about %s | UI/Rider/Booking.lua:81 | format | s |  | glossary: summon |
| Summon wins by %s | UI/Rider/Booking.lua:82 | format | s |  | glossary: summon |
| Summon wins | UI/Rider/Booking.lua:84 | label |  |  | glossary: summon |
| The boat costs nothing, about %s slower | UI/Rider/Booking.lua:93 | format | s |  | glossary: boat |
| The zeppelin costs nothing, about %s slower | UI/Rider/Booking.lua:93 | format | s |  |  |
| The boat costs nothing, %s slower | UI/Rider/Booking.lua:94 | format | s |  | glossary: boat |
| The zeppelin costs nothing, %s slower | UI/Rider/Booking.lua:94 | format | s |  |  |
| The boat costs nothing | UI/Rider/Booking.lua:96 | label |  |  | glossary: boat |
| The zeppelin costs nothing | UI/Rider/Booking.lua:96 | sentence |  |  |  |
| The boat is %s cheaper, about %s slower | UI/Rider/Booking.lua:104 | format | s s |  | glossary: boat |
| The zeppelin is %s cheaper, about %s slower | UI/Rider/Booking.lua:104 | format | s s |  |  |
| The boat is %s cheaper, %s slower | UI/Rider/Booking.lua:105 | format | s s |  | glossary: boat |
| The zeppelin is %s cheaper, %s slower | UI/Rider/Booking.lua:105 | format | s s |  |  |
| The boat is %s cheaper | UI/Rider/Booking.lua:107 | format | s |  | glossary: boat |
| The zeppelin is %s cheaper | UI/Rider/Booking.lua:107 | format | s |  |  |
| Flying is %s cheaper, about %s slower | UI/Rider/Booking.lua:110 | format | s s |  |  |
| Flying is %s cheaper, %s slower | UI/Rider/Booking.lua:111 | format | s s |  |  |
| Flying is %s cheaper | UI/Rider/Booking.lua:113 | format | s |  |  |
| The boat wins | UI/Rider/Booking.lua:115 | label |  |  | glossary: boat |
| The zeppelin wins | UI/Rider/Booking.lua:115 | label |  |  |  |
| Flying wins | UI/Rider/Booking.lua:116 | label |  |  |  |
| Fly + boat | UI/Rider/Booking.lua:222 | label |  |  | glossary: boat |
| Fly + zeppelin | UI/Rider/Booking.lua:222 | label |  |  |  |
| Zeppelin | UI/Rider/Booking.lua:222 | label |  |  |  |
| Fly | UI/Rider/Booking.lua:321 (+1) | label |  |  |  |
| Summon | UI/Rider/Booking.lua:324 | label |  |  | glossary: summon |
| Fly or summon? | UI/Rider/Booking.lua:335 | sentence |  |  | glossary: summon |
| Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it costs more than flying. A flight time with about in front is worked out from the flight paths, not timed. | UI/Rider/Booking.lua:338 | sentence |  |  | glossary: flight path, summon |
| Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it costs more than flying. | UI/Rider/Booking.lua:339 | sentence |  |  | glossary: summon |
| costing %s | UI/Rider/Booking.lua:383 (+1) | format | s |  |  |
| %d sec | UI/Rider/Booking.lua:397 (+2) | format | d |  |  |
| costing %s (net %s) | UI/Rider/Booking.lua:405 | format | s s |  |  |
| %s (net %s) | UI/Rider/Booking.lua:406 | format | s s |  |  |
| costing %s (saves %s) | UI/Rider/Booking.lua:409 | format | s s |  |  |
| %s (saves %s) | UI/Rider/Booking.lua:410 | format | s s |  |  |
| Your trip | UI/Rider/Booking.lua:493 | label |  |  |  |
| %s to %s. Flying there takes a boat on the way. | UI/Rider/Booking.lua:495 | format | s s |  | glossary: boat |
| %s to %s. Flying there takes a zeppelin on the way. | UI/Rider/Booking.lua:495 | format | s s |  |  |
| %s to %s. From where you stand to where the driver summons you. | UI/Rider/Booking.lua:496 | format | s s |  | glossary: driver, summon |
| same continent | UI/Rider/Booking.lua:205 | pending, label |  |  |  |
| Leave your group from your portrait menu | UI/Rider/Confirm.lua:85 | sentence |  |  | glossary: group |
| You left your group | UI/Rider/Confirm.lua:85 | label |  |  | glossary: group |
| Summon %d sec. | UI/Rider/Confirm.lua:175 | format | d |  | glossary: summon |
| Summon about %d min. | UI/Rider/Confirm.lua:177 | format | d |  | glossary: summon |
| Fly about %d min. | UI/Rider/Confirm.lua:182 | format | d |  |  |
| Against flying | UI/Rider/Confirm.lua:264 (+2) | label |  |  |  |
| How long the summon takes compared with flying there. | UI/Rider/Confirm.lua:276 | sentence |  |  | glossary: summon |
| %s summons you to %s. | UI/Rider/Confirm.lua:331 | format | s s |  | glossary: summon |
| Their crew clicks the portal: nobody else needed. | UI/Rider/Confirm.lua:331 | sentence |  |  | glossary: crew, portal |
| Bring %d friend to click the portal. | UI/Rider/Confirm.lua:332 | plural | d |  | glossary: portal |
| Bring %d friends to click the portal. | UI/Rider/Confirm.lua:332 | plural | d |  | glossary: portal |
| How you pay | UI/Rider/Confirm.lua:345 | label |  |  |  |
| Nothing now. After the summon your driver opens a trade: you type the gold yourself and click Trade. | UI/Rider/Confirm.lua:345 | sentence |  |  | glossary: driver, summon |
| Wuber saw a fight or enemy players near where you'll land. You can still book; be ready. | UI/Rider/Confirm.lua:351 | sentence |  |  |  |
| A raincheck is one summon at no charge from this crew after a paid ride that failed. The driver's Wuber checks it when you request. | UI/Rider/Confirm.lua:372 | sentence |  |  | glossary: crew, driver, ride, summon |
| Use raincheck | UI/Rider/Confirm.lua:373 (+1) | label |  |  |  |
| Leave group | UI/Rider/Confirm.lua:382 (+7) | label |  |  | glossary: group |
| Leave your group so the driver can invite you to theirs. | UI/Rider/Confirm.lua:385 (+1) | sentence |  |  | glossary: driver, group |
| Request summon | UI/Rider/Confirm.lua:387 (+1) | label |  |  | glossary: summon |
| Can't request right now | UI/Rider/Confirm.lua:405 | label |  |  |  |
| One moment - click Request again | UI/Rider/Confirm.lua:410 | sentence |  |  |  |
| Sends your request now. The chat whisper can't be sent in combat; the driver still gets it. | UI/Rider/Confirm.lua:413 | sentence |  |  | glossary: driver, whisper |
| Whispers the driver and sends your request. You pay after you arrive. | UI/Rider/Confirm.lua:414 | sentence |  |  | glossary: driver, whisper |
| Whispers: "%s" | UI/Rider/Confirm.lua:415 | format | s |  | glossary: whisper |
| Back | UI/Rider/Confirm.lua:417 (+6) | label |  |  |  |
| Back to the list of drivers. | UI/Rider/Confirm.lua:417 (+2) | sentence |  |  | glossary: driver |
| %s faster | UI/Rider/Confirm.lua:448 | format | s |  |  |
| about %s faster | UI/Rider/Confirm.lua:448 | format | s |  |  |
| Summon is %s faster | UI/Rider/Confirm.lua:450 | format | s |  | glossary: summon |
| Summon is about %s faster | UI/Rider/Confirm.lua:450 | format | s |  | glossary: summon |
| Saves about %s against the boat from where you stand (the wait for the summon taken off). | UI/Rider/Confirm.lua:454 | format | s |  | glossary: boat, summon |
| Saves about %s against the zeppelin from where you stand (the wait for the summon taken off). | UI/Rider/Confirm.lua:454 | format | s |  | glossary: summon |
| Saves about %s against flying from where you stand (getting to a flight master included, the wait for the summon taken off). | UI/Rider/Confirm.lua:456 | format | s |  | glossary: flight master, summon |
| Net %s vs flying | UI/Rider/Confirm.lua:465 | format | s |  |  |
| Saves %s vs flying | UI/Rider/Confirm.lua:465 | format | s |  |  |
| That time is worth about %s to you (Settings). | UI/Rider/Confirm.lua:473 | format | s |  |  |
| worth about %s of your time | UI/Rider/Confirm.lua:475 | format | s |  |  |
| Change what your time is worth in Settings. | UI/Rider/Confirm.lua:476 | sentence |  |  |  |
| Driver gone | UI/Rider/Confirm.lua:488 | label |  |  | glossary: driver |
| This driver went offline | UI/Rider/Confirm.lua:489 | label |  |  | glossary: driver |
| Driver went offline | UI/Rider/Confirm.lua:490 | label |  |  | glossary: driver |
| Bring %d friend | UI/Rider/Confirm.lua:504 | plural | d |  |  |
| Bring %d friends | UI/Rider/Confirm.lua:504 | plural | d |  |  |
| Crew ready | UI/Rider/Confirm.lua:504 | label |  |  | glossary: crew |
| driver name: %s summons | UI/Rider/Confirm.lua:506 | context | s |  | glossary: driver, summon |
| usually %s | UI/Rider/Confirm.lua:509 | format | s |  |  |
| Use raincheck (covers %s) | UI/Rider/Confirm.lua:630 | format | s |  |  |
| You're in a group. Leave it so the driver can invite you. | UI/Rider/Confirm.lua:649 | sentence |  |  | glossary: driver, group |
| This driver summons to %s, where you are now. Go back and pick a driver going somewhere else. | UI/Rider/Confirm.lua:656 | format | s |  | glossary: driver, summon |
| Trade %s after you arrive | UI/Rider/Confirm.lua:667 | format | s |  |  |
| Raincheck covers %s · trade %s after | UI/Rider/Confirm.lua:670 | format | s s |  |  |
| Raincheck covers %s · nothing to pay | UI/Rider/Confirm.lua:672 (+1) | format | s |  |  |
| You're inside: your driver waits until you're out | UI/Rider/Confirm.lua:675 | sentence |  |  | glossary: driver |
|  · group full | UI/Rider/Confirm.lua:676 | label |  |  | glossary: group |
| You're already in %s. | UI/Rider/Confirm.lua:680 | format | s |  |  |
| Can't request | UI/Rider/Confirm.lua:683 | label |  |  |  |
| Request summon · %s | UI/Rider/Confirm.lua:686 | format | s |  | glossary: summon |
| Request summon · %s (in combat: no whisper) | UI/Rider/Confirm.lua:688 | format | s |  | glossary: summon, whisper |
| Request summon · %s (busy) | UI/Rider/Confirm.lua:690 | format | s |  | glossary: summon |
| Your rider level | UI/Rider/Confirm.lua:719 | label |  |  | glossary: level, rider |
| %d more ride to the next level. | UI/Rider/Confirm.lua:725 | plural | d |  | glossary: level, ride |
| %d more rides to the next level. | UI/Rider/Confirm.lua:725 | plural | d |  | glossary: level, ride |
| Bronze from 3 rides, Silver from 10, Gold from 25. | UI/Rider/Confirm.lua:725 | sentence |  |  | glossary: ride |
| Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level. | UI/Rider/Confirm.lua:727 | sentence |  |  | glossary: driver, level, ride |
| Finding your driver | UI/Rider/Confirm.lua:807 (+1) | label |  |  | glossary: driver |
| Take back your request. Nothing to pay. | UI/Rider/Confirm.lua:832 | sentence |  |  |  |
| the driver | UI/Rider/Confirm.lua:853 | label |  |  | glossary: driver |
| Waiting for %s to accept... | UI/Rider/Confirm.lua:854 | format | s |  |  |
| You're in a group. Leave it so %s can invite you. | UI/Rider/Confirm.lua:859 | format | s |  | glossary: group |
| %s ride with %s | UI/Rider/Confirm.lua:941 (+1) | format | s s |  | glossary: ride |
| Your first ride with %s | UI/Rider/Confirm.lua:949 | format | s |  | glossary: ride |
| The usual fare to %s (%s) | UI/Rider/Confirm.lua:963 | format | s s |  | glossary: fare |
| %s under the usual %s to %s | UI/Rider/Confirm.lua:965 | format | s s s |  |  |
| %s over the usual %s to %s | UI/Rider/Confirm.lua:967 | format | s s s |  |  |
| Bring friends to click the portal | UI/Rider/Confirm.lua:971 | sentence |  |  | glossary: portal |
| Their crew clicks the portal | UI/Rider/Confirm.lua:971 | sentence |  |  | glossary: crew, portal |
| Counted from the trips Wuber keeps on this account. | UI/Rider/Confirm.lua:982 | sentence |  |  |  |
| Rides with this driver | UI/Rider/Confirm.lua:982 | label |  |  | glossary: driver, ride |
| About this driver | UI/Rider/Confirm.lua:993 (+1) | label |  |  | glossary: driver |
| Your rides with this driver (the trips Wuber keeps) and their fare against other drivers to the same place. | UI/Rider/Confirm.lua:1002 | sentence |  |  | glossary: driver, fare, ride |
| Raincheck not taken: normal fare | UI/Rider/Pay.lua:88 | sentence |  |  | glossary: fare |
| Raincheck covers %s · type %s | UI/Rider/Pay.lua:92 | format | s s |  |  |
| Check the gold: you typed %s, but %s is due. | UI/Rider/Pay.lua:128 | format | s s |  |  |
| %s isn't your driver or crew. Don't pay this trade: pay %s. | UI/Rider/Pay.lua:169 | format | s s |  | glossary: crew, driver |
| Wuber: %s | UI/Rider/Pay.lua:188 (+1) | format | s |  |  |
| Pay %s | UI/Rider/Pay.lua:190 (+2) | format | s |  |  |
| Accepted | UI/Rider/Ride.lua:63 (+1) | label |  |  |  |
| Arrived | UI/Rider/Ride.lua:63 (+1) | label |  |  |  |
| Invite | UI/Rider/Ride.lua:63 (+1) | label |  |  |  |
| Pay | UI/Rider/Ride.lua:63 | label |  |  |  |
| Portal | UI/Rider/Ride.lua:63 | label |  |  | glossary: portal |
| %s is summoning you to %s | UI/Rider/Ride.lua:147 | format | s s |  |  |
| Ready to teleport to %s | UI/Rider/Ride.lua:147 | format | s |  |  |
| The portal is up | UI/Rider/Ride.lua:148 | label |  |  | glossary: portal |
| Accept the summon | UI/Rider/Ride.lua:149 | label |  |  | glossary: summon |
| Click Accept summon below, or Accept on the game's summon window. | UI/Rider/Ride.lua:149 | sentence |  |  | glossary: summon |
| A group invite is on its way in about %s s. | UI/Rider/Ride.lua:152 | format | s |  | glossary: group |
| A group invite is on its way shortly. | UI/Rider/Ride.lua:152 | sentence |  |  | glossary: group |
| %s accepted | UI/Rider/Ride.lua:153 | format | s |  |  |
| Accept the invite when it comes. You'll be summoned to %s. | UI/Rider/Ride.lua:154 | format | s |  |  |
| Keep this window handy | UI/Rider/Ride.lua:154 | label |  |  |  |
| %s invited you | UI/Rider/Ride.lua:156 | format | s |  |  |
| Join the group to be summoned. | UI/Rider/Ride.lua:156 | sentence |  |  | glossary: group |
| Accept the invite | UI/Rider/Ride.lua:157 | label |  |  |  |
| Click Accept invite below to join %s's group. | UI/Rider/Ride.lua:157 | format | s |  | glossary: group |
| You're in the group | UI/Rider/Ride.lua:159 | label |  |  | glossary: group |
| Accept the portal when it pops up. | UI/Rider/Ride.lua:160 | sentence |  |  | glossary: portal |
| Stay put | UI/Rider/Ride.lua:160 | label |  |  |  |
| Your portal to %s is coming. | UI/Rider/Ride.lua:162 | format | s |  | glossary: portal |
| Your summon is under way | UI/Rider/Ride.lua:162 | label |  |  | glossary: summon |
| Almost there | UI/Rider/Ride.lua:163 | label |  |  |  |
| When the summon window shows, accept it. | UI/Rider/Ride.lua:163 | sentence |  |  | glossary: summon |
| Welcome to %s. | UI/Rider/Ride.lua:165 | format | s |  |  |
| You've arrived | UI/Rider/Ride.lua:165 | label |  |  |  |
| Pay %s %s | UI/Rider/Ride.lua:166 (+1) | format | s s |  |  |
| Trade %s %s | UI/Rider/Ride.lua:166 (+2) | format | s s |  |  |
| %s opens a trade. Put %s in and accept. | UI/Rider/Ride.lua:167 | format | s s |  |  |
| Put %s in the trade window for %s. | UI/Rider/Ride.lua:169 | format | s s |  |  |
| Put %s in the trade window. | UI/Rider/Ride.lua:169 | format | s |  |  |
| Time to pay | UI/Rider/Ride.lua:169 | label |  |  |  |
| Put %s in the trade window and click Trade. | UI/Rider/Ride.lua:170 | format | s |  |  |
| On the way | UI/Rider/Ride.lua:172 (+1) | label |  |  |  |
| In the queue | UI/Rider/Ride.lua:206 | label |  |  |  |
| %s is getting ready | UI/Rider/Ride.lua:208 | format | s |  |  |
| Opening rift... | UI/Rider/Ride.lua:210 | sentence |  |  |  |
| Opening rift... %s/%s clickers tapped | UI/Rider/Ride.lua:212 | format | s s |  |  |
| Summon sent - accept it! | UI/Rider/Ride.lua:214 | sentence |  |  | glossary: summon |
| The rift closed - trying again | UI/Rider/Ride.lua:216 | sentence |  |  |  |
| The summon, live | UI/Rider/Ride.lua:238 | label |  |  | glossary: summon |
| Your driver's Wuber says how the summon is going: the caster, then each helper's click on the portal. | UI/Rider/Ride.lua:238 | sentence |  |  | glossary: driver, portal, summon |
| Passphrase: %s | UI/Rider/Ride.lua:284 | format | s |  |  |
| Riders ahead of you are summoned first. The time counts down as the driver works through the line. | UI/Rider/Ride.lua:600 | sentence |  |  | glossary: driver, rider |
| Your place in line | UI/Rider/Ride.lua:600 | label |  |  |  |
| Passphrase | UI/Rider/Ride.lua:639 | label |  |  |  |
| Your driver sees the same words. | UI/Rider/Ride.lua:639 | sentence |  |  | glossary: driver |
| Share | UI/Rider/Ride.lua:643 (+13) | label |  |  |  |
| Join a group to share | UI/Rider/Ride.lua:650 (+2) | label |  |  | glossary: group |
| Posts one line to your party. | UI/Rider/Ride.lua:652 (+2) | sentence |  |  | glossary: party |
| Posts to your group: "%s" | UI/Rider/Ride.lua:652 (+2) | format | s |  | glossary: group |
| Type in trade window | UI/Rider/Ride.lua:668 | label |  |  |  |
| What to type | UI/Rider/Ride.lua:686 | label |  |  |  |
| When the trade opens, type this much in the trade window's money box yourself and click Trade.  | UI/Rider/Ride.lua:686 | sentence |  |  |  |
| The game only lets you put gold in a trade. | UI/Rider/Ride.lua:687 | sentence |  |  |  |
| No tip | UI/Rider/Ride.lua:765 (+2) | label |  |  | glossary: tip |
| Pay the fare only. You can always tip next time. | UI/Rider/Ride.lua:765 | sentence |  |  | glossary: fare, tip |
| 10% tip | UI/Rider/Ride.lua:766 | label |  |  | glossary: tip |
| Add 10% for your Warlock, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:766 | format | f |  | glossary: warlock |
| 20% tip | UI/Rider/Ride.lua:767 | label |  |  | glossary: tip |
| Add 20% for your Warlock, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:767 | format | f |  | glossary: warlock |
| Custom tip | UI/Rider/Ride.lua:768 | label |  |  | glossary: tip |
| Pick any tip from 0 to 100%, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:768 | sentence |  |  | glossary: tip |
| Leave no tip. Wuber remembers your choice. | UI/Rider/Ride.lua:785 | sentence |  |  | glossary: tip |
| %d%% tip | UI/Rider/Ride.lua:787 | format | d |  | glossary: tip |
| Add %d%% for your Warlock, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:787 | format | d |  | glossary: warlock |
| None | UI/Rider/Ride.lua:830 (+2) | label |  |  |  |
| Cancel ride | UI/Rider/Ride.lua:850 (+1) | label |  |  | glossary: ride |
| Stop this ride before the summon. You have already paid some or all of the fare. | UI/Rider/Ride.lua:859 | sentence |  |  | glossary: fare, ride, summon |
| Stop this ride before the summon. Nothing to pay. | UI/Rider/Ride.lua:861 | sentence |  |  | glossary: ride, summon |
| End ride | UI/Rider/Ride.lua:864 (+1) | label |  |  | glossary: ride |
| Finish this ride without paying through Wuber, e.g. if you already paid or the driver waived it. | UI/Rider/Ride.lua:870 | sentence |  |  | glossary: driver, ride |
| Accepts the summon: you're on your way. | UI/Rider/Ride.lua:873 | sentence |  |  | glossary: summon |
| Joins the driver's group so they can summon you. | UI/Rider/Ride.lua:874 | sentence |  |  | glossary: driver, group, summon |
| Puts the cursor in the trade's money box and tells you exactly what to type. The game only lets you put gold in a trade yourself. | UI/Rider/Ride.lua:875 | sentence |  |  |  |
| Leave your group so the driver can invite you. | UI/Rider/Ride.lua:876 | sentence |  |  | glossary: driver, group |
| Wuber follows each step for you. | UI/Rider/Ride.lua:877 | sentence |  |  |  |
| %s is relogging a clicker, so there is a short wait. Your summon starts when they're ready. | UI/Rider/Ride.lua:978 | format | s |  | glossary: summon |
| Your driver will wait until you're out. | UI/Rider/Ride.lua:980 | sentence |  |  | glossary: driver |
| Joining the group | UI/Rider/Ride.lua:983 | label |  |  | glossary: group |
| Wuber accepted %s's invite for you. | UI/Rider/Ride.lua:983 | format | s |  |  |
| Summoned by %s. | UI/Rider/Ride.lua:986 | format | s |  |  |
| Wuber driver | UI/Rider/Ride.lua:1036 (+1) | label |  |  | glossary: driver |
| to %s | UI/Rider/Ride.lua:1055 (+2) | format | s |  |  |
| Nothing to pay | UI/Rider/Ride.lua:1086 | label |  |  |  |
| %s fare | UI/Rider/Ride.lua:1088 | format | s |  | glossary: fare |
| %s left of %s | UI/Rider/Ride.lua:1088 | format | s s |  |  |
| %s tip | UI/Rider/Ride.lua:1089 | format | s |  | glossary: tip |
| Accept summon | UI/Rider/Ride.lua:1137 | label |  |  | glossary: summon |
| Accept invite | UI/Rider/Ride.lua:1142 | label |  |  |  |
| Type %s, click Trade | UI/Rider/Ride.lua:1147 | format | s |  |  |
| Joining %s's group... | UI/Rider/Ride.lua:1151 | format | s |  | glossary: group |
| Waiting for the invite | UI/Rider/Ride.lua:1157 | label |  |  |  |
| Waiting for the portal | UI/Rider/Ride.lua:1157 | label |  |  | glossary: portal |
| Summon on its way | UI/Rider/Ride.lua:1158 | label |  |  | glossary: summon |
| Waiting for %s to trade | UI/Rider/Ride.lua:1158 (+1) | format | s |  |  |
| Check before accepting | UI/Rider/Ride.lua:1201 | label |  |  |  |
| Summoner is in %s | UI/Rider/Ride.lua:1201 | format | s |  |  |
| Not %s - check before accepting | UI/Rider/Ride.lua:1202 | format | s |  |  |
| Nobody in this group seems to be in %s. | UI/Rider/Ride.lua:1203 | format | s |  | glossary: group |
| Check before you accept | UI/Rider/Ride.lua:1204 | label |  |  |  |
| Careful: your summoner is in %s, not %s. | UI/Rider/Ride.lua:1205 | format | s s |  |  |
| Careful: nobody in this group seems to be in %s. | UI/Rider/Ride.lua:1206 | format | s |  | glossary: group |
| The summon may take you somewhere else. Read where the game's summon window says before you accept. | UI/Rider/Ride.lua:1207 | sentence |  |  | glossary: summon |
| Accepting is still up to you. | UI/Rider/Ride.lua:1218 | sentence |  |  |  |
| Someone | UI/Rider/Ride.lua:1222 | label |  |  |  |
| %s isn't your driver | UI/Rider/Ride.lua:1223 | format | s |  | glossary: driver |
| Don't pay this trade: pay %s. | UI/Rider/Ride.lua:1224 | format | s |  |  |
| Not your driver | UI/Rider/Ride.lua:1225 | label |  |  | glossary: driver |
| %s isn't your driver or their crew. Cancel this trade and wait for %s. | UI/Rider/Ride.lua:1226 | format | s s |  | glossary: crew, driver |
| about %d min | UI/Rider/Ride.lua:1438 | format | d |  |  |
| any moment now | UI/Rider/Ride.lua:1438 | label |  |  |  |
| Leave combat first | UI/Rider/Ride.lua:1484 (+4) | label |  |  |  |
| Put the fare in the trade window and click Trade | UI/Rider/Ride.lua:1492 (+1) | sentence |  |  | glossary: fare |
| Click Accept on the invite window | UI/Rider/Ride.lua:1502 (+1) | sentence |  |  |  |
| Click Accept on the summon window | UI/Rider/Ride.lua:1520 (+1) | sentence |  |  | glossary: summon |
| Ask for a raincheck | UI/Rider/Done.lua:58 (+1) | label |  |  |  |
| Asked %s for a raincheck | UI/Rider/Done.lua:68 | format | s |  |  |
| You paid and the summon didn't happen. Ask the driver for one summon later at no charge instead.  | UI/Rider/Done.lua:74 | sentence |  |  | glossary: driver, summon |
| Wuber never sends gold back; the driver decides. | UI/Rider/Done.lua:75 | sentence |  |  | glossary: driver |
| Couldn't send your rating | UI/Rider/Done.lua:192 | sentence |  |  |  |
| Thanks! You gave %d star. | UI/Rider/Done.lua:192 | plural | d |  |  |
| Thanks! You gave %d stars. | UI/Rider/Done.lua:192 | plural | d |  |  |
| %d star | UI/Rider/Done.lua:194 (+1) | plural | d |  |  |
| %d stars | UI/Rider/Done.lua:194 (+1) | plural | d |  |  |
| Rate your ride. Your driver is told the stars. You see your ratings in Trips. | UI/Rider/Done.lua:194 | sentence |  |  | glossary: driver, ride |
| Every paid ride goes into Trips: time saved, places, milestones. | UI/Rider/Done.lua:223 | sentence |  |  | glossary: ride |
| Saved to your trips | UI/Rider/Done.lua:223 (+1) | label |  |  |  |
| The flight master's price for the same trip (as you, or one of your characters, saw it), against what you paid. | UI/Rider/Done.lua:227 | sentence |  |  | glossary: flight master |
| Done | UI/Rider/Done.lua:229 (+6) | label |  |  |  |
| Back to the drivers. An unpaid ride isn't saved in Trips. | UI/Rider/Done.lua:234 | sentence |  |  | glossary: driver, ride |
| Back to the drivers. This trip is saved in Trips. | UI/Rider/Done.lua:234 | sentence |  |  | glossary: driver |
| Leaves the driver's group for you. | UI/Rider/Done.lua:261 (+1) | sentence |  |  | glossary: driver, group |
| Tap a star | UI/Rider/Done.lua:303 (+1) | label |  |  |  |
| Thanks for rating | UI/Rider/Done.lua:303 (+1) | label |  |  |  |
| Ride ended | UI/Rider/Done.lua:347 | label |  |  | glossary: ride |
| Removed from the group | UI/Rider/Done.lua:357 | label |  |  | glossary: group |
| Not paid, so no level progress. | UI/Rider/Done.lua:359 | sentence |  |  | glossary: level |
| Drivers can block riders who don't pay. | UI/Rider/Done.lua:360 | sentence |  |  | glossary: driver, rider |
| Paid %s to %s | UI/Rider/Done.lua:380 | format | s s |  |  |
| Thank you for\nriding with %s | UI/Rider/Done.lua:382 | format | s |  |  |
| You saved %s of flying · saved to your trips | UI/Rider/Done.lua:392 | format | s |  |  |
| You saved about %s of flying · saved to your trips | UI/Rider/Done.lua:392 | format | s |  |  |
| They're busy with another ride. | UI/Rider/Done.lua:417 | sentence |  |  | glossary: ride |
| Their group is full right now. | UI/Rider/Done.lua:418 | sentence |  |  | glossary: group |
| They've just closed for now. | UI/Rider/Done.lua:419 | sentence |  |  |  |
| They can't take your request. | UI/Rider/Done.lua:420 | sentence |  |  |  |
| Their price has just changed. | UI/Rider/Done.lua:421 | sentence |  |  |  |
| Next best to the same place | UI/Rider/Done.lua:467 | sentence |  |  |  |
| Next best driver | UI/Rider/Done.lua:483 | label |  |  | glossary: driver |
| The cheapest other driver going to the same place. Click to book them. | UI/Rider/Done.lua:483 | sentence |  |  | glossary: driver |
| Try another driver | UI/Rider/Done.lua:496 (+1) | label |  |  | glossary: driver |
| The driver | UI/Rider/Done.lua:506 | label |  |  | glossary: driver |
| No answer from %s | UI/Rider/Done.lua:509 (+1) | format | s |  |  |
| Drivers sometimes step away. Try another one. | UI/Rider/Done.lua:510 | sentence |  |  | glossary: driver |
| Pick another driver when you're ready. | UI/Rider/Done.lua:516 | sentence |  |  | glossary: driver |
| Nothing to pay. Pick another driver when you're ready. | UI/Rider/Done.lua:518 | sentence |  |  | glossary: driver |
| This ride didn't work out | UI/Rider/Done.lua:522 | sentence |  |  | glossary: ride |
| Something went wrong along the way. Try another driver. | UI/Rider/Done.lua:523 | sentence |  |  | glossary: driver |
| %s can't take this one | UI/Rider/Done.lua:526 | format | s |  |  |
| They can't take your ride right now. | UI/Rider/Done.lua:527 | sentence |  |  | glossary: ride |
| Accept the summon to %s! | UI/Moments.lua:56 | format | s |  | glossary: summon |
| %s accepted - %s to %s | UI/Moments.lua:58 | format | s s s |  |  |
| %s invited you. Accept the invite. | UI/Moments.lua:61 | format | s |  |  |
| Joining %s's group | UI/Moments.lua:63 | format | s |  | glossary: group |
| You've arrived in %s | UI/Moments.lua:66 | format | s |  |  |
| %s can't take this ride | UI/Moments.lua:74 | format | s |  | glossary: ride |
| The ride didn't work out | UI/Moments.lua:78 | label |  |  | glossary: ride |
| Click to see your trips and milestones. | UI/Moments.lua:193 | sentence |  |  |  |
| Nice one! | UI/Moments.lua:193 | sentence |  |  |  |
| New | UI/Moments.lua:285 | label |  |  |  |
| Level up | UI/Moments.lua:286 | label |  |  | glossary: level |
| You're a %s rider! | UI/Moments.lua:287 | format | s |  | glossary: rider |
| Drivers now see you as a %s rider. | UI/Moments.lua:288 | format | s |  | glossary: driver, rider |
| Milestone | UI/Moments.lua:291 | label |  |  |  |
| %s unlocked! | UI/Moments.lua:292 | format | s |  |  |
| Plus %d more milestone. | UI/Moments.lua:295 | plural | d |  |  |
| Plus %d more milestones. | UI/Moments.lua:295 | plural | d |  |  |
| %s favourites online · %s %s to %s | UI/Moments.lua:311 | format | s s s s |  |  |
| %s is online · %s to %s | UI/Moments.lua:313 | format | s s s |  |  |
| %s now summons to %s · %s. Your bounty ended. | UI/Moments.lua:327 | format | s s s |  | glossary: bounty, summon |
| %s drivers to %s are online · from %s | UI/Moments.lua:330 | format | s s s |  | glossary: driver |
| A driver to %s is online · %s %s | UI/Moments.lua:332 | format | s s s |  | glossary: driver |
| %s now summons to %s. Your bounty ended. | UI/Moments.lua:350 | format | s s |  | glossary: bounty, summon |
| A driver | UI/Moments.lua:350 | label |  |  | glossary: driver |
| this crew | UI/Moments.lua:414 | label |  |  | glossary: crew |
| Couldn't answer right now | UI/Moments.lua:416 (+1) | sentence |  |  |  |
| Accept | UI/Moments.lua:421 (+1) | label |  |  |  |
| Your next summon from this crew costs nothing, up to the amount shown. Nothing is paid back in gold. | UI/Moments.lua:422 | sentence |  |  | glossary: crew, summon |
| No thanks | UI/Moments.lua:423 (+2) | label |  |  |  |
| Turn it down. Nothing changes. | UI/Moments.lua:423 | sentence |  |  |  |
| Raincheck | UI/Moments.lua:458 (+1) | label |  |  |  |
| Your driver | UI/Moments.lua:509 | label |  |  | glossary: driver |
| %s offers a raincheck | UI/Moments.lua:511 | format | s |  |  |
| One summon at no charge, up to %s, until %s. | UI/Moments.lua:513 | format | s s |  | glossary: summon |
| One summon at no charge, up to %s. | UI/Moments.lua:514 | format | s |  | glossary: summon |
| One summon at no charge, until %s. | UI/Moments.lua:515 | format | s |  | glossary: summon |
| One summon at no charge. | UI/Moments.lua:516 | sentence |  |  | glossary: summon |
| Raincheck kept: one summon at no charge from %s | UI/Moments.lua:532 | format | s |  | glossary: summon |
| Tell the guild | UI/Moments.lua:606 (+2) | label |  |  |  |
| Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title. | UI/Moments.lua:608 | sentence |  |  | glossary: party, raid, summon |
| New title | UI/Moments.lua:641 | label |  |  |  |
| %s verified summons | UI/Moments.lua:715 | format | s |  | glossary: summon |
| Milestone card: waits until the card on screen closes. | UI/Moments.lua:774 | sentence |  |  |  |
| Milestone card: waits until combat ends. | UI/Moments.lua:775 | sentence |  |  |  |
| Milestone card: waits until your ride ends. | UI/Moments.lua:776 | sentence |  |  | glossary: ride |
| Type a place, like Undercity. Only drivers who match are listed. | UI/Coach.lua:38 | sentence |  |  | glossary: driver |
| Click a card to see the fare, then Request summon. | UI/Coach.lua:40 | sentence |  |  | glossary: fare, summon |
| Pick a driver | UI/Coach.lua:40 | label |  |  | glossary: driver |
| Nothing up front. After the summon your driver opens a trade. Type the fare in the gold box and click Trade. | UI/Coach.lua:42 | sentence |  |  | glossary: driver, fare, summon |
| Pay when you land | UI/Coach.lua:42 | label |  |  |  |
| Sell summons too | UI/Coach.lua:44 | label |  |  | glossary: summon |
| Warlocks and their friends can sell summons from the Drive tab. | UI/Coach.lua:44 | sentence |  |  | glossary: summon, warlock |
| Trips keeps your rides. The cog has every option; hover for tips. | UI/Coach.lua:49 | sentence |  |  | glossary: ride, tip |
| Your trips and settings | UI/Coach.lua:49 | label |  |  |  |
| Got it | UI/Coach.lua:83 (+6) | label |  |  |  |
| Next | UI/Coach.lua:83 (+8) | label |  |  |  |
| Skip tips | UI/Coach.lua:88 (+1) | label |  |  | glossary: tip |
| Next tip | UI/Coach.lua:103 (+2) | label |  |  | glossary: tip |
| Show the next tip. | UI/Coach.lua:103 | sentence |  |  | glossary: tip |
| Hide these tips. Settings > Riding > Tips > Replay shows them again. | UI/Coach.lua:104 | sentence |  |  | glossary: tip |
| Tip %s of %s | UI/Coach.lua:187 (+1) | format | s s |  | glossary: tip |
| First-open guide: not in combat. | UI/Coach.lua:281 | sentence |  |  |  |
| First-open guide: not during a cinematic. | UI/Coach.lua:282 | sentence |  |  |  |
| First-open guide: shows a few seconds after login. | UI/Coach.lua:283 | sentence |  |  |  |
| First-open guide: waits for the card on screen to close. | UI/Coach.lua:284 | sentence |  |  |  |
| First-open guide: stopped for this session. The Replay button on the Login tips row of Settings, Riding, starts it again. | UI/Coach.lua:291 | sentence |  |  | glossary: tip |
| First-open guide: it shows when you open Wuber. | UI/Coach.lua:293 | sentence |  |  |  |
| First-open guide: it shows on the Ride tab's first screen. | UI/Coach.lua:295 | sentence |  |  | glossary: ride |
| First-open guide: not during a ride. | UI/Coach.lua:297 | sentence |  |  | glossary: ride |
| First-open guide: waiting for the tip card to close. | UI/Coach.lua:298 | sentence |  |  | glossary: tip |
| Fly or summon? Wuber shows what flying costs and how long, before you book. | UI/TipTexts.lua:19 | sentence |  |  | glossary: summon |
| Tap World to see every driver on the whole map, with flight routes and boats. | UI/TipTexts.lua:21 | sentence |  |  | glossary: boat, driver |
| No driver going your way? Pin a bounty; Warlocks see it. | UI/TipTexts.lua:23 | sentence |  |  | glossary: bounty, driver, warlock |
| Drivers can show a two-word passphrase, so you know you've got the right Warlock. | UI/TipTexts.lua:25 | sentence |  |  | glossary: driver, warlock |
| Paid and the summon fell through? Your driver can give you a rain check. | UI/TipTexts.lua:27 | sentence |  |  | glossary: driver, rain check, summon |
| At a flight master, look for the card that says "Summon ... Fly ...". | UI/TipTexts.lua:29 | sentence |  |  | glossary: flight master, summon |
| Trips keeps your ride history; Azeroth Wrapped sums up your month. | UI/TipTexts.lua:31 | sentence |  |  | glossary: ride |
| Not sure it's working? Type /wuber test. Found a bug? /wuber bug. | UI/TipTexts.lua:33 | sentence |  |  |  |
| Press Open and riders come to you. The big button always says the next click. | UI/TipTexts.lua:35 | sentence |  |  | glossary: rider |
| Not a Warlock? Pick a Warlock friend or your own alt in Set up driving. | UI/TipTexts.lua:37 | sentence |  |  | glossary: warlock |
| Earnings shows your gold per hour and your best hours to open. | UI/TipTexts.lua:39 | sentence |  |  |  |
| Crews: sell with friends, share the Soul Shards and split the gold fairly. | UI/TipTexts.lua:41 | sentence |  |  | glossary: crew, soul shard |
| Customers remembers your regulars; add your own note to each. | UI/TipTexts.lua:43 | sentence |  |  |  |
| Put "Wuber" in your Trade adverts so riders find you faster. | UI/TipTexts.lua:45 | sentence |  |  | glossary: rider |
| Summons, on demand | UI/Phone.lua:67 | label |  |  | glossary: summon |
| Not on Wuber's network yet: it joins by itself in a moment. | UI/Phone.lua:220 | sentence |  |  |  |
| On Wuber's network. No drivers heard yet. | UI/Phone.lua:221 | sentence |  |  | glossary: driver |
| On Wuber's network and hearing it. No drivers online right now. | UI/Phone.lua:222 | sentence |  |  | glossary: driver |
| On Wuber's network with drivers online. Full bars. | UI/Phone.lua:223 | sentence |  |  | glossary: driver |
| Drag here to move the app. | UI/Phone.lua:237 | sentence |  |  |  |
| Not enough room to unfold. Make the game window wider or Wuber smaller (Settings > Window size). | UI/Phone.lua:269 | sentence |  |  |  |
| After combat | UI/Phone.lua:270 (+4) | label |  |  |  |
| Kept narrow so it doesn't cover your chat box. | UI/Phone.lua:272 | sentence |  |  |  |
| Fold | UI/Phone.lua:321 | label |  |  |  |
| Unfold | UI/Phone.lua:321 | label |  |  |  |
| Back to the phone size: one page, 360 wide. | UI/Phone.lua:323 | sentence |  |  |  |
| Show this page wide, with the map or details beside it. | UI/Phone.lua:323 | sentence |  |  |  |
| Click to open your ride. | UI/Phone.lua:414 | sentence |  |  | glossary: ride |
| Network | UI/Phone.lua:438 | label |  |  |  |
| Few drivers? Tap to see how Wuber finds them | UI/Phone.lua:439 | sentence |  |  | glossary: driver |
| Close Wuber | UI/Phone.lua:491 | label |  |  |  |
| Swipe home: hides the app. Your ride carries on; the minimap button or /wuber opens it again. | UI/Phone.lua:491 | sentence |  |  | glossary: minimap, ride |
| %s of %s | UI/Phone.lua:533 (+2) | format | s s |  |  |
| Finding a driver | UI/Phone.lua:539 | label |  |  | glossary: driver |
| Invited | UI/Phone.lua:540 | label |  |  |  |
| Summoning | UI/Phone.lua:540 | label |  |  |  |
| Portal open | UI/Phone.lua:541 | label |  |  | glossary: portal |
| Portal opening | UI/Phone.lua:541 | label |  |  | glossary: portal |
| Narrow | UI/Fold.lua:287 | label |  |  |  |
| Wide | UI/Fold.lua:287 | label |  |  |  |
| Shared with your guild | UI/Share.lua:164 | label |  |  |  |
| Shared with your party | UI/Share.lua:164 | label |  |  | glossary: party |
| Shared with your raid | UI/Share.lua:164 | label |  |  | glossary: raid |
| Paused: no new invites | UI/Minimap.lua:162 | label |  |  |  |
| Resumed: inviting riders again | UI/Minimap.lua:162 | sentence |  |  | glossary: rider |
| Driving isn't available here | UI/Minimap.lua:165 (+1) | sentence |  |  |  |
| %d driver open now | UI/Minimap.lua:200 | plural | d |  | glossary: driver |
| %d drivers open now | UI/Minimap.lua:200 | plural | d |  | glossary: driver |
| Your ride: %s to %s | UI/Minimap.lua:202 | format | s s |  | glossary: ride |
| Left-click: open or close. Drag: move. | UI/Minimap.lua:206 | sentence |  |  |  |
| Left-click: open or close. Right-click: your driver console. Shift-right-click: pause or resume driving. Drag: move. | UI/Minimap.lua:209 | sentence |  |  | glossary: driver |
| Left-click: open or close. Right-click: your driver console. Drag: move. | UI/Minimap.lua:211 | sentence |  |  | glossary: driver |
| Time saved | UI/Rider/Trips.lua:110 (+3) | label |  |  |  |
| Flying you didn't have to do, added up over every ride, and what that time is worth (your rate is in Settings). | UI/Rider/Trips.lua:121 | sentence |  |  | glossary: ride |
| Earned on %s.  | UI/Rider/Trips.lua:185 (+1) | format | s |  |  |
| Earned.  | UI/Rider/Trips.lua:185 (+1) | label |  |  |  |
| How to earn: %s | UI/Rider/Trips.lua:187 (+1) | format | s |  |  |
| With %s on %s. | UI/Rider/Trips.lua:217 | format | s s |  |  |
| With %s. | UI/Rider/Trips.lua:217 | format | s |  |  |
| a driver | UI/Rider/Trips.lua:217 (+2) | label |  |  | glossary: driver |
| Saved about %s of flying. | UI/Rider/Trips.lua:219 | format | s |  |  |
| Not rated. | UI/Rider/Trips.lua:221 | sentence |  |  |  |
| You gave %s star. | UI/Rider/Trips.lua:221 | plural | s |  |  |
| You gave %s stars. | UI/Rider/Trips.lua:221 | plural | s |  |  |
| Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level when you request. | UI/Rider/Trips.lua:283 | sentence |  |  | glossary: driver, level, ride |
| Rider levels | UI/Rider/Trips.lua:283 (+1) | label |  |  | glossary: level, rider |
| The driver you've ridden with most. | UI/Rider/Trips.lua:296 | sentence |  |  | glossary: driver |
| Your go-to driver | UI/Rider/Trips.lua:296 | label |  |  | glossary: driver |
| Days in a row you've taken a Wuber ride. | UI/Rider/Trips.lua:297 | sentence |  |  | glossary: ride |
| Ride streak | UI/Rider/Trips.lua:297 | label |  |  | glossary: ride |
| Every fare you've paid through Wuber, tips not counted. | UI/Rider/Trips.lua:298 | sentence |  |  | glossary: fare, tip |
| Spent on summons | UI/Rider/Trips.lua:298 | label |  |  | glossary: summon |
| Milestones | UI/Rider/Trips.lua:304 | label |  |  |  |
| Every medal, title and level in one place, and how to earn the ones you don't have yet. | UI/Rider/Trips.lua:310 | sentence |  |  | glossary: level |
| Trophy shelf | UI/Rider/Trips.lua:310 (+2) | label |  |  |  |
| Your trips | UI/Rider/Trips.lua:317 | label |  |  |  |
| No trips yet. Your first ride shows up here. | UI/Rider/Trips.lua:323 | sentence |  |  | glossary: ride |
| Rainchecks | UI/Rider/Trips.lua:333 (+1) | label |  |  |  |
| Summons at no charge that drivers gave you after a paid ride failed. | UI/Rider/Trips.lua:333 | sentence |  |  | glossary: driver, ride, summon |
| %s Rider | UI/Rider/Trips.lua:472 | format | s |  | glossary: rider |
| the next level | UI/Rider/Trips.lua:487 | label |  |  | glossary: level |
| %s more to %s | UI/Rider/Trips.lua:489 | format | s s |  |  |
| the top level. Legend. | UI/Rider/Trips.lua:493 | sentence |  |  | glossary: level |
| %s across %s | UI/Rider/Trips.lua:517 | format | s s |  |  |
| %s place | UI/Rider/Trips.lua:517 (+2) | plural | s |  |  |
| %s places | UI/Rider/Trips.lua:517 (+2) | plural | s |  |  |
| Your first ride starts the count | UI/Rider/Trips.lua:518 | sentence |  |  | glossary: ride |
| worth %s of your time | UI/Rider/Trips.lua:521 | format | s |  |  |
| %s saved vs flying · %s | UI/Rider/Trips.lua:523 | format | s s |  |  |
| Flying you didn't have to do, added up over every ride (%s min to %sh), %s. | UI/Rider/Trips.lua:530 | format | s s s |  | glossary: ride |
| Flying you didn't have to do, added up over every ride (%s min to %sh). | UI/Rider/Trips.lua:531 | format | s s |  | glossary: ride |
| What the flight masters would have charged for the same trips: %s. | UI/Rider/Trips.lua:532 | format | s |  | glossary: flight master |
| Your time's worth is in Settings. | UI/Rider/Trips.lua:533 | sentence |  |  |  |
| %s-day ride streak · ride tomorrow to keep it | UI/Rider/Trips.lua:550 | format | s |  | glossary: ride |
| Your go-to driver: %s · %s rides | UI/Rider/Trips.lua:552 | format | s s |  | glossary: driver, ride |
| Spent %s on summons in all | UI/Rider/Trips.lua:554 | format | s |  | glossary: summon |
| Go-to: %s (%s) | UI/Rider/Trips.lua:565 | format | s s |  |  |
| %s-day streak | UI/Rider/Trips.lua:567 | format | s |  |  |
| Spent %s | UI/Rider/Trips.lua:569 | format | s |  |  |
| Rainchecks (%s) | UI/Rider/Trips.lua:662 | format | s |  |  |
| a crew | UI/Rider/Trips.lua:670 | label |  |  | glossary: crew |
| %s: one summon at no charge, up to %s | UI/Rider/Trips.lua:672 | format | s s |  | glossary: summon |
| %s: one summon at no charge, up to %s, until %s | UI/Rider/Trips.lua:672 | format | s s s |  | glossary: summon |
| Used when you book that crew again (Confirm says so). | UI/Rider/Trips.lua:674 | sentence |  |  | glossary: crew |
| Somewhere | UI/Rider/Trips.lua:798 | label |  |  |  |
| saved %s | UI/Rider/Trips.lua:802 | format | s |  |  |
| %d trip | UI/Rider/Trips.lua:830 | plural | d |  |  |
| %d trips | UI/Rider/Trips.lua:830 | plural | d |  |  |
| Scroll for more | UI/Rider/Trips.lua:963 (+2) | label |  |  |  |
| Scroll for your trips | UI/Rider/Trips.lua:963 | label |  |  |  |
| %s summon | UI/Rider/Wrapped.lua:128 (+2) | plural | s |  | glossary: summon |
| %s summons | UI/Rider/Wrapped.lua:128 (+2) | plural | s |  | glossary: summon |
| %s saved | UI/Rider/Wrapped.lua:131 (+1) | format | s |  |  |
| favourite driver %s | UI/Rider/Wrapped.lua:133 | format | s |  | glossary: driver |
| My %s on Wuber: %s. | UI/Rider/Wrapped.lua:135 | format | s s |  |  |
| My month on Wuber: %s. | UI/Rider/Wrapped.lua:135 | format | s |  |  |
| Your %s in Azeroth | UI/Rider/Wrapped.lua:144 | format | s |  |  |
| Your month in Azeroth | UI/Rider/Wrapped.lua:144 | label |  |  |  |
| most of all %s | UI/Rider/Wrapped.lua:145 | format | s |  |  |
| A few minutes | UI/Rider/Wrapped.lua:147 | label |  |  |  |
| %s of flights skipped | UI/Rider/Wrapped.lua:148 | format | s |  |  |
| Flying you didn't have to do. | UI/Rider/Wrapped.lua:149 | sentence |  |  |  |
| Favourite driver | UI/Rider/Wrapped.lua:151 | label |  |  | glossary: driver |
| Lots of drivers | UI/Rider/Wrapped.lua:151 | label |  |  | glossary: driver |
| %s rides together | UI/Rider/Wrapped.lua:152 | format | s |  | glossary: ride |
| Longest hop: %s to %s | UI/Rider/Wrapped.lua:154 | format | s s |  |  |
| %s new place | UI/Rider/Wrapped.lua:157 | plural | s |  |  |
| %s new places | UI/Rider/Wrapped.lua:157 | plural | s |  |  |
| New this month | UI/Rider/Wrapped.lua:157 | label |  |  |  |
|  and more | UI/Rider/Wrapped.lua:158 | label |  |  |  |
| %s days in a row | UI/Rider/Wrapped.lua:159 | format | s |  |  |
|  ride given | UI/Rider/Wrapped.lua:165 | label |  |  | glossary: ride |
|  rides given | UI/Rider/Wrapped.lua:165 | label |  |  | glossary: ride |
| Behind the portal | UI/Rider/Wrapped.lua:165 | label |  |  | glossary: portal |
| gold the driver took: %s taken | UI/Rider/Wrapped.lua:166 | context | s |  | glossary: driver |
| Best hour: %02d:00 | UI/Rider/Wrapped.lua:167 | format | d |  |  |
|  helper thanked | UI/Rider/Wrapped.lua:168 | label |  |  |  |
|  helpers thanked | UI/Rider/Wrapped.lua:168 | label |  |  |  |
| %s in short | UI/Rider/Wrapped.lua:172 | format | s |  |  |
| Month in short | UI/Rider/Wrapped.lua:172 | label |  |  |  |
| That's a wrap | UI/Rider/Wrapped.lua:172 | label |  |  |  |
| About %s saved | UI/Rider/Wrapped.lua:175 | format | s |  |  |
| Favourite driver: %s | UI/Rider/Wrapped.lua:176 | format | s |  | glossary: driver |
| From your last 100 rides | UI/Rider/Wrapped.lua:177 | label |  |  | glossary: ride |
| Azeroth Wrapped | UI/Rider/Wrapped.lua:197 (+2) | label |  |  |  |
| Tap to see your month | UI/Rider/Wrapped.lua:204 | label |  |  |  |
| Your month in summons: places, time saved, your favourite driver. Tap to play it. | UI/Rider/Wrapped.lua:208 | sentence |  |  | glossary: driver, summon |
| Your %s in Azeroth is ready | UI/Rider/Wrapped.lua:211 | format | s |  |  |
| Wrapped | UI/Rider/Wrapped.lua:221 | label |  |  |  |
| Your months in summons. Click: the last month. Right-click: the months before (up to 6). | UI/Rider/Wrapped.lua:235 | sentence |  |  | glossary: summon |
| Back to your trips. | UI/Rider/Wrapped.lua:269 (+1) | sentence |  |  |  |
| Tap the left or right half to move through your month. Hover to pause. | UI/Rider/Wrapped.lua:300 | sentence |  |  |  |
| Shows this part of your month on the left. | UI/Rider/Wrapped.lua:406 | sentence |  |  |  |
| Your month | UI/Rider/Wrapped.lua:406 | label |  |  |  |
| Your %s in short | UI/Rider/Wrapped.lua:429 | format | s |  |  |
| Your month in short | UI/Rider/Wrapped.lua:429 | label |  |  |  |
| Rides | UI/Rider/Shelf.lua:40 (+1) | label |  |  | glossary: ride |
| Places | UI/Rider/Shelf.lua:41 | label |  |  |  |
| Extras | UI/Rider/Shelf.lua:43 | label |  |  |  |
| Driver titles | UI/Rider/Shelf.lua:44 | label |  |  | glossary: driver |
| Get your first verified summon as a driver. | UI/Rider/Shelf.lua:100 | sentence |  |  | glossary: driver, summon |
| Reach %s verified summons as a driver. | UI/Rider/Shelf.lua:100 | format | s |  | glossary: driver, summon |
| %s of %s earned | UI/Rider/Shelf.lua:247 | format | s s |  |  |
| Wuber won't invite on an unclear whisper or for a place you don't summon to: those wait in your list. It never invites a blocked player. | UI/Settings/Rows.lua:74 | sentence |  |  | glossary: summon, whisper |
| Wuber won't whisper the same person twice in an hour, and never in combat, in a raid, in an instance or during a ride. | UI/Settings/Rows.lua:75 | sentence |  |  | glossary: raid, ride, whisper |
| My time is worth | UI/Settings/Rows.lua:82 (+2) | label |  |  |  |
| value gold hour price fare cost money worth | UI/Settings/Rows.lua:82 | sentence |  |  | glossary: fare |
| Auto-accept my driver's invite | UI/Settings/Rows.lua:83 (+1) | sentence |  |  | glossary: driver |
| invite group party join accept | UI/Settings/Rows.lua:83 | sentence |  |  | glossary: group, party |
| Leave the driver's group after I pay | UI/Settings/Rows.lua:84 (+2) | sentence |  |  | glossary: driver, group |
| group party leave quit | UI/Settings/Rows.lua:84 | label |  |  | glossary: group, party |
| Show sellers heard in chat (preview) | UI/Settings/Rows.lua:85 (+1) | sentence |  |  |  |
| heard chat sellers selling summon trade public warlock list whisper | UI/Settings/Rows.lua:85 | sentence |  |  | glossary: summon, warlock, whisper |
| Share drivers with my guild and group | UI/Settings/Rows.lua:86 (+1) | sentence |  |  | glossary: driver, group |
| share guild group party raid drivers hidden messages ask friends | UI/Settings/Rows.lua:86 | sentence |  |  | glossary: driver, group, party, raid |
| Flight offers | UI/Settings/Rows.lua:87 (+1) | label |  |  |  |
| flight master tip flying flight path bird skip gryphon wyvern taxi | UI/Settings/Rows.lua:87 | sentence |  |  | glossary: flight master, flight path, tip |
| Favourite drivers online | UI/Settings/Rows.lua:88 (+1) | label |  |  | glossary: driver |
| favourite favorite favourites heart online driving starts note toast alert notify ride | UI/Settings/Rows.lua:88 | sentence |  |  | glossary: ride |
| Weekly recap | UI/Settings/Rows.lua:89 (+1) | label |  |  |  |
| week weekly recap summary monday card stats rides summons medals title | UI/Settings/Rows.lua:89 | sentence |  |  | glossary: ride, summon |
| Hidden drivers | UI/Settings/Rows.lua:90 (+1) | label |  |  | glossary: driver |
| hide hidden block ignore unhide show | UI/Settings/Rows.lua:90 | sentence |  |  |  |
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
| Invite riders who whisper me | UI/Settings/Rows.lua:97 (+1) | sentence |  |  | glossary: rider, whisper |
| auto invite group party whisper app requests | UI/Settings/Rows.lua:97 | sentence |  |  | glossary: group, party, whisper |
| Invite public chat riders | UI/Settings/Rows.lua:98 (+1) | sentence |  |  | glossary: rider |
| auto invite trade lfg lookingforgroup public chat riders buyers | UI/Settings/Rows.lua:98 | sentence |  |  | glossary: rider |
| Also answer portal requests | UI/Settings/Rows.lua:99 (+1) | sentence |  |  | glossary: portal |
| portal port teleport mage whisper public | UI/Settings/Rows.lua:99 | sentence |  |  | glossary: mage, portal, whisper |
| Group size | UI/Settings/Rows.lua:100 (+1) | label |  |  | glossary: group |
| largest group one rider at a time raid group size party | UI/Settings/Rows.lua:100 | sentence |  |  | glossary: group, party, raid, rider |
| Chat channels | UI/Settings/Rows.lua:101 (+1) | label |  |  |  |
| channels to watch advert channels advertise chat channels trade lfg lookingforgroup services general | UI/Settings/Rows.lua:101 | sentence |  |  |  |
| Request words | UI/Settings/Rows.lua:102 (+1) | label |  |  |  |
| keywords whisper words | UI/Settings/Rows.lua:102 | label |  |  | glossary: whisper |
| How whispers leave | UI/Settings/Rows.lua:103 (+1) | label |  |  | glossary: whisper |
| whisper send button chat | UI/Settings/Rows.lua:103 | label |  |  | glossary: whisper |
| Riders who leave without paying | UI/Settings/Rows.lua:104 (+1) | sentence |  |  | glossary: rider |
| block blocked tell why unpaid leavers leave paying | UI/Settings/Rows.lua:104 | sentence |  |  |  |
| Key for the big button | UI/Settings/Rows.lua:105 (+2) | label |  |  |  |
| keybind hotkey binding key | UI/Settings/Rows.lua:105 | sentence |  |  |  |
| Big button size | UI/Settings/Rows.lua:106 (+1) | label |  |  |  |
| scale size bigger smaller fit window | UI/Settings/Rows.lua:106 | sentence |  |  |  |
| Lock the big button | UI/Settings/Rows.lua:107 (+1) | label |  |  |  |
| lock big button position move reset middle centre center place | UI/Settings/Rows.lua:107 | sentence |  |  |  |
| Big button on screen | UI/Settings/Rows.lua:108 (+1) | label |  |  |  |
| show big button keep closed always waiting only in wuber | UI/Settings/Rows.lua:108 | sentence |  |  |  |
| Alert character | UI/Settings/Rows.lua:109 (+3) | label |  |  |  |
| bell alert alt multibox account test forget crew | UI/Settings/Rows.lua:109 | sentence |  |  | glossary: crew |
| This is my alert window | UI/Settings/Rows.lua:110 (+1) | label |  |  |  |
| bell alert alt multibox account window crew own driver | UI/Settings/Rows.lua:110 | sentence |  |  | glossary: crew, driver |
| Show ride passphrase | UI/Settings/Rows.lua:111 (+1) | label |  |  | glossary: ride |
| password code word secret phrase | UI/Settings/Rows.lua:111 | sentence |  |  |  |
| Drivers on the world map | UI/Settings/Rows.lua:112 (+2) | label |  |  | glossary: driver, world map |
| pins map world openmap addon | UI/Settings/Rows.lua:112 | sentence |  |  |  |
| Badges over heads | UI/Settings/Rows.lua:113 (+1) | label |  |  |  |
| crowns badges pioneer emblems nameplates plates crown badge heads names | UI/Settings/Rows.lua:113 | sentence |  |  |  |
| Turn on friendly nameplates | UI/Settings/Rows.lua:114 (+3) | sentence |  |  |  |
| nameplates plates names | UI/Settings/Rows.lua:114 | label |  |  |  |
| Minimap button | UI/Settings/Rows.lua:115 (+2) | label |  |  | glossary: minimap |
| minimap icon button | UI/Settings/Rows.lua:115 | label |  |  | glossary: minimap |
| Effects | UI/Settings/Rows.lua:116 (+2) | label |  |  |  |
| animations portals sparkles motion calm graphics fx | UI/Settings/Rows.lua:116 | sentence |  |  | glossary: portal |
| Reduce motion | UI/Settings/Rows.lua:117 (+1) | label |  |  |  |
| animations slide sliding still calm fade accessibility | UI/Settings/Rows.lua:117 | sentence |  |  |  |
| Sounds | UI/Settings/Rows.lua:118 (+2) | label |  |  |  |
| sound volume audio noise chime ping alert mute quiet | UI/Settings/Rows.lua:118 | sentence |  |  |  |
| Advanced mode | UI/Settings/Rows.lua:119 (+1) | label |  |  |  |
| simple advanced extra tools all settings | UI/Settings/Rows.lua:119 | sentence |  |  |  |
| Theme | UI/Settings/Rows.lua:120 (+1) | label |  |  |  |
| theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin | UI/Settings/Rows.lua:120 | sentence |  |  |  |
| Window size | UI/Settings/Rows.lua:121 (+2) | label |  |  |  |
| scale size bigger smaller zoom position move reset middle centre center | UI/Settings/Rows.lua:121 | sentence |  |  |  |
| Wide pages | UI/Settings/Rows.lua:122 (+1) | label |  |  |  |
| fold unfold wide narrow two pane reset per page | UI/Settings/Rows.lua:122 | sentence |  |  |  |
| What Wuber sends | UI/Settings/Rows.lua:123 (+1) | label |  |  |  |
| privacy limits limit hidden messages message whispers sending sent spam rate how many often chat addon | UI/Settings/Rows.lua:123 | sentence |  |  | glossary: whisper |
| Login tips | UI/Settings/Rows.lua:124 (+1) | label |  |  | glossary: tip |
| login tips hints help tip advice learn how tutorial coach replay | UI/Settings/Rows.lua:124 | sentence |  |  | glossary: tip |
| Check my game | UI/Settings/Rows.lua:125 (+1) | label |  |  |  |
| test diagnose problems broken | UI/Settings/Rows.lua:125 | sentence |  |  |  |
| Show Wuber in English | UI/Settings/Rows.lua:126 (+1) | label |  |  |  |
| language english translation translate locale german french spanish portuguese russian korean chinese | UI/Settings/Rows.lua:126 | sentence |  |  |  |
| Map | UI/Settings/Rows.lua:138 (+2) | label |  |  |  |
| Riding | UI/Settings/Rows.lua:138 (+2) | label |  |  |  |
| This window | UI/Settings/Rows.lua:138 (+2) | label |  |  |  |
| %d setting reset. | UI/Settings/Rows.lua:394 | plural | d |  |  |
| %d settings reset. | UI/Settings/Rows.lua:394 | plural | d |  |  |
| Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request, once an hour for each person, never in combat. Every other line waits for your click, unless you switched it on in Messages. | UI/Settings/Rows.lua:408 | sentence |  |  | glossary: whisper |
| Hidden messages go only to Wuber's own hidden channels, to your group and to your driver, your riders, your crew and your alert character, and to other Wuber players Wuber knows of or who write "wuber" in public chat (a hidden question whether they are driving, from login and before you use any feature, which shows them that you run Wuber and are online), and while you drive other Wuber players see your name, that you are online and driving, your price, place and map position, whether you are open, paused or busy, your faction and your Wuber version: at most 12 at once, then at most 2 a second. The only chat lines Wuber sends by itself are one whisper back to a public request (at most once an hour for each person; never in combat, in a raid, in an instance or during a ride) and the lines you switch on in Messages; every other line waits for your own click or key press. | UI/Settings/Rows.lua:409 | sentence |  |  | glossary: crew, driver, group, raid, ride, rider, whisper |
| Friendly nameplates are on | UI/Settings/Rows.lua:493 | sentence |  |  |  |
| Couldn't turn them on. Try the game's Interface options. | UI/Settings/Rows.lua:495 | sentence |  |  |  |
| Turn on friendly nameplates in the game's Interface options | UI/Settings/Rows.lua:499 | sentence |  |  |  |
| The check isn't available in this version | UI/Settings/Rows.lua:530 | sentence |  |  |  |
| Works in your game. | UI/Settings/Rows.lua:550 | sentence |  |  |  |
| Not working: %s. Wuber carries on without it. | UI/Settings/Rows.lua:551 | format | s |  |  |
| Crew messages: %d sent, %d refused, %d heard | UI/Settings/Rows.lua:580 | format | d d d |  | glossary: crew |
| Fine. | UI/Settings/Rows.lua:598 | sentence |  |  |  |
| Needs a look: see your Drive tab. | UI/Settings/Rows.lua:598 | sentence |  |  |  |
| All %2$d game checks passed. %1$d driver line needs a look: see your Drive tab. | UI/Settings/Rows.lua:620 | plural | 2$d 1$d |  | glossary: driver |
| All %2$d game checks passed. %1$d driver lines need a look: see your Drive tab. | UI/Settings/Rows.lua:620 | plural | 2$d 1$d |  | glossary: driver |
| All %2$d game checks passed. %1$d line below needs a look. | UI/Settings/Rows.lua:622 | plural | 2$d 1$d |  |  |
| All %2$d game checks passed. %1$d lines below need a look. | UI/Settings/Rows.lua:622 | plural | 2$d 1$d |  |  |
| All %d checks passed. Your game runs Wuber fully. | UI/Settings/Rows.lua:626 | format | d |  |  |
| %d passed, %d not working (Wuber works around them) | UI/Settings/Rows.lua:629 | format | d d |  |  |
| A short line riders read on your row. Empty: none. | UI/Settings/Rows.lua:792 | sentence |  |  | glossary: rider |
| A short line (32 letters at most) that rides on your regular beacon, so riders read it on your row and on the Confirm card before they ask you. Empty: nothing is added. Letters, digits and simple punctuation only; no links, no gold selling. Changing it sends no extra message: the next regular beacon carries it. | UI/Settings/Rows.lua:793 | sentence |  |  | glossary: ride, rider |
| No note | UI/Settings/Rows.lua:794 | label |  |  |  |
| Every Wuber user on your realm and faction sees this while you are open. | UI/Settings/Rows.lua:795 | sentence |  |  |  |
| Not sent right now: your beacon is full | UI/Settings/Rows.lua:796 | sentence |  |  |  |
| it has a word Wuber doesn't allow (gold selling, links) | UI/Settings/Rows.lua:798 (+1) | sentence |  |  |  |
| it has a long number in it | UI/Settings/Rows.lua:799 (+1) | sentence |  |  |  |
| it has a web address in it | UI/Settings/Rows.lua:800 (+1) | sentence |  |  |  |
| it has a colour code or a picture code in it | UI/Settings/Rows.lua:801 | sentence |  |  |  |
| it has nothing Wuber can send (letters, digits and . , ! ? : ( ) ' - only) | UI/Settings/Rows.lua:802 | sentence |  |  |  |
| the spam filter refused it | UI/Settings/Rows.lua:803 (+2) | sentence |  |  |  |
| While you are open as a driver, every Wuber user on your realm and faction can see: your character's name and service name, that you are online, the place you stand in and where on its map, your price, whether you are free, busy or paused, how many are waiting and whether your group is full, who summons for you when that is another character, your PvP danger warning while there is one, your badge, your average summon time and summon count, your note, which Wuber version you use, and, with List me on, your name in the next release's starter list. While you are closed, your Wuber sends nothing about you. Riders who heard you in the last 14 days remember your name and the place you were at, so they can ask you again. Their Wuber also passes your name to other Wuber users so those can ask whether you are open (they see you only if you answer): for 30 minutes after it last heard you and, unless you turn off "List me in Wuber's starter list", for 24 hours (a Wuber founder's for 30 days). That switch also keeps the place (never your name) out of "Seen in the last 48 hours" on their screen. | UI/Settings/Rows.lua:806 | sentence |  |  | glossary: driver, group, rider, summon |
| The short line a driver adds under their place. | UI/Settings/Rows.lua:808 | sentence |  |  | glossary: driver |
| On: a driver's note shows on their row, in its tooltip and on the Confirm card. Off: no notes are shown. Hiding a driver hides their note too. Drivers set their own notes; Wuber can't check them. | UI/Settings/Rows.lua:809 | sentence |  |  | glossary: driver |
| Not saved: %s | UI/Settings/Rows.lua:846 (+2) | format | s |  |  |
| Press this key to click the big button, also with Wuber closed. Click Set, then press the key. Clear removes it. | UI/Settings/Rows.lua:888 | sentence |  |  |  |
| None set | UI/Settings/Rows.lua:890 (+1) | label |  |  |  |
| Set | UI/Settings/Rows.lua:891 (+3) | label |  |  |  |
| After the fight | UI/Settings/Rows.lua:925 (+2) | label |  |  |  |
| Press... | UI/Settings/Rows.lua:927 | sentence |  |  |  |
| The big button is on %s | UI/Settings/Rows.lua:945 | format | s |  |  |
| Click, then press the key you want (Shift, Ctrl or Alt with it is fine). Esc cancels. | UI/Settings/Rows.lua:958 | sentence |  |  |  |
| Set a key | UI/Settings/Rows.lua:958 | label |  |  |  |
| No key for the big button. | UI/Settings/Rows.lua:959 | sentence |  |  |  |
| Driving: inviting | UI/Settings/Rows.lua:966 | label |  |  |  |
| Public chat channels you read, not whispers. | UI/Settings/Rows.lua:969 | sentence |  |  | glossary: whisper |
| On: invites riders in the public chat channels you read (see Chat channels) who name your place. Wuber can misread chat, so it asks you once when you switch this on. Off: click a name to invite. | UI/Settings/Rows.lua:970 | sentence |  |  | glossary: rider |
| Invite public chat riders: off (the warning can't be shown right now). | UI/Settings/Rows.lua:997 | sentence |  |  | glossary: rider |
| Your name ships in the next Wuber release so new riders can find you. | UI/Settings/Rows.lua:1000 | sentence |  |  | glossary: rider |
| On: your character's name may be written into the next Wuber release, as a driver new riders can ask. Off: it is left out of the next release; a release already out keeps it until the one after. New Wuber users start with a short list of drivers to ask. On: you can be on it (only your name; riders still see you only when you answer them yourself). Off: you are never put on it. Off also keeps you out of riders' "Seen in the last 48 hours" counts. | UI/Settings/Rows.lua:1001 | sentence |  |  | glossary: driver, rider |
| auto: 5, or 10 with a crew of 3+ | UI/Settings/Rows.lua:1018 | sentence |  |  | glossary: crew |
| One rider at a time; the next after the last pays. Size includes your crew. Over 5, the game asks once for a raid. | UI/Settings/Rows.lua:1019 | sentence |  |  | glossary: crew, raid, rider |
| One at a time | UI/Settings/Rows.lua:1030 | label |  |  |  |
| Auto | UI/Settings/Rows.lua:1031 (+1) | label |  |  |  |
| %d people | UI/Settings/Rows.lua:1032 | format | d |  |  |
| Advanced: one whisper, then they whisper you. | UI/Settings/Rows.lua:1046 | sentence |  |  | glossary: whisper |
| Whisper back to public requests | UI/Settings/Rows.lua:1046 | sentence |  |  | glossary: whisper |
| Whispers once to a clear public request for your place. Once an hour per person; never in combat, a raid, an instance or a ride. | UI/Settings/Rows.lua:1047 | sentence |  |  | glossary: raid, ride, whisper |
| Whispers and group lines Wuber writes for you go out in English, for realms with players of many languages. | UI/Settings/Rows.lua:1051 | sentence |  |  | glossary: group, whisper |
| Write to other players in English | UI/Settings/Rows.lua:1051 | sentence |  |  |  |
| Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests. | UI/Settings/Rows.lua:1064 | sentence |  |  | glossary: mage, portal, summon, whisper |
| Skip requests that offer less than my price | UI/Settings/Rows.lua:1077 | sentence |  |  |  |
| Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts. | UI/Settings/Rows.lua:1078 | sentence |  |  | glossary: whisper |
| Empty: off. | UI/Settings/Rows.lua:1087 (+2) | sentence |  |  |  |
| Lowest price I accept | UI/Settings/Rows.lua:1087 | label |  |  |  |
| Someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Needs Skip requests that offer less than my price off. Empty: off. | UI/Settings/Rows.lua:1088 | sentence |  |  | glossary: ride, whisper |
| Give a lower price to a rider who has already had enough rides from you. Set both numbers: how many rides they need (1 to 99) and how much off your price, in percent (1 to 50). Wuber counts the rides in your own earnings log, never goes under its lowest fare, and a lower price the rider typed and you accepted still wins. The rider gets no new line about it: the lower price simply appears in your normal price message. Empty: off. | UI/Settings/Rows.lua:1136 | sentence |  |  | glossary: fare, ride, rider |
| Regulars: rides needed | UI/Settings/Rows.lua:1137 | label |  |  | glossary: ride |
| Regulars: percent off | UI/Settings/Rows.lua:1139 | label |  |  |  |
| Pause driving when I am away, in an instance or on a flight | UI/Settings/Rows.lua:1141 | sentence |  |  |  |
| While you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. It carries on by itself when you are back. Whether you are online as a driver is not changed. | UI/Settings/Rows.lua:1142 | sentence |  |  | glossary: driver, dungeon, flight path, raid, rider, whisper |
| Keep driving with clickers offline | UI/Settings/Rows.lua:1146 | sentence |  |  |  |
| For power users: stay open and take riders while your clickers are logged out. Log them in when a rider is waiting; nothing is summoned until enough of them can click. | UI/Settings/Rows.lua:1147 | sentence |  |  | glossary: rider |
| The public channels Wuber reads for riders. Usually: services, trade, lookingforgroup, world, general. | UI/Settings/Rows.lua:1151 | sentence |  |  | glossary: rider |
| Where your adverts go, in turn: the one posted to longest ago first. Usually services, trade, lookingforgroup. | UI/Settings/Rows.lua:1152 | sentence |  |  |  |
| Read these | UI/Settings/Rows.lua:1156 (+1) | label |  |  |  |
| Advertise in these | UI/Settings/Rows.lua:1173 (+1) | label |  |  |  |
| A whisper with one of these is a request. | UI/Settings/Rows.lua:1188 | sentence |  |  | glossary: whisper |
| Words that make a whisper a request, separated by spaces: summon summons summ sum inv invite ride taxi. | UI/Settings/Rows.lua:1189 | sentence |  |  | glossary: ride, summon, whisper |
| Driving: whispers and trades | UI/Settings/Rows.lua:1192 | sentence |  |  | glossary: whisper |
| Button: your click sends them. | UI/Settings/Rows.lua:1194 | sentence |  |  |  |
| Button: each whisper goes out when you click the big button (the safe way). Chat box: Wuber types it, you press Enter. Off: riders are told nothing. | UI/Settings/Rows.lua:1195 | sentence |  |  | glossary: rider, whisper |
| Your big-button click sends each whisper (falls back to the chat box if your whispers do not go through). | UI/Settings/Rows.lua:1197 | sentence |  |  | glossary: whisper |
| Chat box | UI/Settings/Rows.lua:1198 | label |  |  |  |
| Wuber puts each whisper in the chat box; Enter sends it. | UI/Settings/Rows.lua:1198 | sentence |  |  | glossary: whisper |
| No whispers at all. | UI/Settings/Rows.lua:1199 | sentence |  |  | glossary: whisper |
| Off | UI/Settings/Rows.lua:1199 (+1) | label |  |  |  |
| Count a smaller payment as paid | UI/Settings/Rows.lua:1203 | sentence |  |  |  |
| Off: they're asked for the rest. | UI/Settings/Rows.lua:1203 | sentence |  |  |  |
| Off: the big button never accepts less than your price; the rider is asked for the rest. On: any payment counts. | UI/Settings/Rows.lua:1204 | sentence |  |  | glossary: rider |
| Remove riders after the thanks | UI/Settings/Rows.lua:1206 | sentence |  |  | glossary: rider |
| Shared with your crew. | UI/Settings/Rows.lua:1206 (+1) | sentence |  |  | glossary: crew |
| After the thank-you whisper the rider is removed from your group, freeing the seat. Your crew does the same. | UI/Settings/Rows.lua:1207 | sentence |  |  | glossary: crew, group, rider, whisper |
| A rider who was summoned, landed and left the group owing gold is blocked by themselves (Undo for 10 seconds). | UI/Settings/Rows.lua:1216 | sentence |  |  | glossary: group, rider |
| A blocked player who asks again gets one whisper saying why (at most once every ten minutes). | UI/Settings/Rows.lua:1217 | sentence |  |  | glossary: whisper |
| You get a toast with Undo. | UI/Settings/Rows.lua:1220 | sentence |  |  |  |
| Block and tell them | UI/Settings/Rows.lua:1222 | label |  |  |  |
| Block quietly | UI/Settings/Rows.lua:1223 | label |  |  |  |
| Do nothing | UI/Settings/Rows.lua:1224 | label |  |  |  |
| Nothing happens: the rider stays unblocked and you only get a toast. | UI/Settings/Rows.lua:1224 | sentence |  |  | glossary: rider |
| Allow Scroll of Liminal Passage hops | UI/Settings/Rows.lua:1239 | sentence |  |  |  |
| Let Mages with Wuber book a resting scroll hop to you. | UI/Settings/Rows.lua:1240 (+1) | sentence |  |  | glossary: mage |
| Hop fee | UI/Settings/Rows.lua:1244 | label |  |  |  |
| Gold asked by trade for a Scroll Hop or scroll arrival. | UI/Settings/Rows.lua:1245 (+1) | sentence |  |  |  |
| Auto-block summon scroll abusers | UI/Settings/Rows.lua:1263 | sentence |  |  | glossary: summon |
| Only when a scroll cast is seen during a summon. | UI/Settings/Rows.lua:1264 (+1) | sentence |  |  | glossary: summon |
| Driving: summoning | UI/Settings/Rows.lua:1269 | label |  |  |  |
| 0: never | UI/Settings/Rows.lua:1270 (+1) | label |  |  |  |
| Warn me at this many shards | UI/Settings/Rows.lua:1270 | sentence |  |  |  |
| A warning when your Soul Shards drop to this many, and each one lower. | UI/Settings/Rows.lua:1271 | sentence |  |  | glossary: soul shard |
| %d shard | UI/Settings/Rows.lua:1273 (+5) | plural | d |  |  |
| %d shards | UI/Settings/Rows.lua:1273 (+6) | plural | d |  |  |
| never | UI/Settings/Rows.lua:1273 (+1) | label |  |  |  |
| Advanced: only if the button won't cast. | UI/Settings/Rows.lua:1275 | sentence |  |  |  |
| Summoning spell name | UI/Settings/Rows.lua:1275 | label |  |  |  |
| The summoning spell's name as your game shows it, if the button can't find it (another language). Empty: found by itself. | UI/Settings/Rows.lua:1276 | sentence |  |  |  |
| Found by itself | UI/Settings/Rows.lua:1277 | label |  |  |  |
| Driving: adverts | UI/Settings/Rows.lua:1279 | label |  |  |  |
| Advert reminder | UI/Settings/Rows.lua:1280 | label |  |  |  |
| The Advertise button turns violet and rings after this many minutes (15 at least). It never posts by itself. | UI/Settings/Rows.lua:1281 | sentence |  |  |  |
| every %d min | UI/Settings/Rows.lua:1283 | format | d |  |  |
| Would hold as a lead | UI/Settings/Rows.lua:1287 | label |  |  |  |
| Would ignore | UI/Settings/Rows.lua:1287 (+1) | label |  |  |  |
| Would invite | UI/Settings/Rows.lua:1287 | label |  |  |  |
| Would skip | UI/Settings/Rows.lua:1287 | label |  |  |  |
| Type or paste a chat line and choose where it came from. Wuber says what Auto mode would do with it, and why: invite, hold as a lead, skip or ignore. It follows your own settings, your price, Lowest price I accept and the pause. Nothing is sent, nobody is invited and nothing is saved. | UI/Settings/Rows.lua:1288 | sentence |  |  |  |
| Nothing is sent or saved. | UI/Settings/Rows.lua:1292 | sentence |  |  |  |
| What would this line do? | UI/Settings/Rows.lua:1292 (+1) | sentence |  |  |  |
| %s: %s (%s). | UI/Settings/Rows.lua:1303 | format | s s s |  |  |
| %s: %s. | UI/Settings/Rows.lua:1305 | format | s s |  |  |
| Paste a chat line | UI/Settings/Rows.lua:1312 | label |  |  |  |
| Public chat | UI/Settings/Rows.lua:1325 | label |  |  |  |
| The line was said in a public channel you read. | UI/Settings/Rows.lua:1325 | sentence |  |  |  |
| The line was whispered to you. | UI/Settings/Rows.lua:1326 | sentence |  |  |  |
| Driving: the big button | UI/Settings/Rows.lua:1335 | label |  |  |  |
| Fit: sized for your window | UI/Settings/Rows.lua:1336 | sentence |  |  |  |
| Makes the floating big button bigger or smaller. Fit window sizes it for small screens. | UI/Settings/Rows.lua:1337 | sentence |  |  |  |
| Fit | UI/Settings/Rows.lua:1346 | label |  |  |  |
| Sizes the big button for your game window by itself (good for small screens). | UI/Settings/Rows.lua:1347 | sentence |  |  |  |
| No moving it by accident. | UI/Settings/Rows.lua:1355 | sentence |  |  |  |
| Locked: shift-drag doesn't move the floating big button. | UI/Settings/Rows.lua:1356 | sentence |  |  |  |
| Reset place | UI/Settings/Rows.lua:1358 (+1) | label |  |  |  |
| Puts the floating big button back where it starts. | UI/Settings/Rows.lua:1359 | sentence |  |  |  |
| The big button is back in place | UI/Settings/Rows.lua:1368 | sentence |  |  |  |
| Shows the floating big button (with the mini list under it) while the Wuber window is closed. | UI/Settings/Rows.lua:1372 | sentence |  |  |  |
| Keeps the big button on screen while you're closed and whether or not anyone is in your list. | UI/Settings/Rows.lua:1373 | sentence |  |  |  |
| Always | UI/Settings/Rows.lua:1378 | label |  |  |  |
| When riders wait | UI/Settings/Rows.lua:1379 | label |  |  | glossary: rider |
| Hidden when Wuber is closed. | UI/Settings/Rows.lua:1380 | sentence |  |  |  |
| Only in Wuber | UI/Settings/Rows.lua:1380 | label |  |  |  |
| Driving: more | UI/Settings/Rows.lua:1397 | label |  |  |  |
| A character you have logged in on another account: it flashes, beeps and shows a banner when one of your windows needs a click. Empty: off. | UI/Settings/Rows.lua:1400 | sentence |  |  |  |
| A character on another account. | UI/Settings/Rows.lua:1401 | sentence |  |  |  |
| Name-Realm (empty: off) | UI/Settings/Rows.lua:1413 | label |  |  |  |
| Sound in Background is off in the game's sound settings, so the bell is silent while another window is in front | UI/Settings/Rows.lua:1417 | sentence |  |  |  |
| Test | UI/Settings/Rows.lua:1424 (+2) | label |  |  |  |
| No alert character set | UI/Settings/Rows.lua:1431 (+1) | label |  |  |  |
| Test sent | UI/Settings/Rows.lua:1431 (+1) | label |  |  |  |
| Sends one test alert to your alert character: it should flash, beep and show a banner. | UI/Settings/Rows.lua:1433 | sentence |  |  |  |
| Forget | UI/Settings/Rows.lua:1435 (+2) | label |  |  |  |
| Forgotten | UI/Settings/Rows.lua:1441 | label |  |  |  |
| On your alert character: forget which drivers it listens to (it learns again from the next hello). | UI/Settings/Rows.lua:1443 | sentence |  |  | glossary: driver |
| On: this window takes the first crew hello only from your own driver, so nobody else can make your alert ring. Turn it on in the window you keep for alerts. | UI/Settings/Rows.lua:1446 | sentence |  |  | glossary: crew, driver |
| A short tip inside Wuber the next time you open it. | UI/Settings/Rows.lua:1489 | sentence |  |  | glossary: tip |
| On: a small tip card shows when you open Wuber after login, each tip once. Off: none. Type /wuber tips for one now. | UI/Settings/Rows.lua:1490 | sentence |  |  | glossary: tip |
| Replay | UI/Settings/Rows.lua:1492 (+1) | label |  |  |  |
| Shows the first-open tips again, from the first: how to find a driver, how paying works and where to sell summons. | UI/Settings/Rows.lua:1493 | sentence |  |  | glossary: driver, summon, tip |
| A summon that beats flying: beside the flight map, on it, and while you fly. | UI/Settings/Rows.lua:1496 | sentence |  |  | glossary: summon |
| Shows a faster summon at a flight master's map, and once mid-flight. Never in combat or during a ride. Off: no cards. | UI/Settings/Rows.lua:1497 | sentence |  |  | glossary: flight master, ride, summon |
| A note with a Ride button when a favourite starts driving. | UI/Settings/Rows.lua:1508 | sentence |  |  | glossary: ride |
| Shows a small note with a Ride button when a driver you gave a heart starts driving. At most once per driver every 2 hours, never in combat or in an instance. Off: no note. | UI/Settings/Rows.lua:1509 | sentence |  |  | glossary: driver, ride |
| A card with your last week, on your first login each Monday. | UI/Settings/Rows.lua:1512 | sentence |  |  |  |
| On your first login after Monday 00:00, shows a card with your last week: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress. Never in combat or in an instance. Nothing is sent. Off: no card; Show my week on the Trips tab still works. | UI/Settings/Rows.lua:1513 | sentence |  |  | glossary: driver, ride, rider, summon |
| List players who offer a summon in public chat. They are not Wuber drivers. | UI/Settings/Rows.lua:1517 | sentence |  |  | glossary: driver, summon |
| Lists players who offer a summon in public chat you can already see, even if they don't use Wuber. They are not Wuber drivers and Wuber can't check them. Nothing about them is sent. On this PC Wuber only remembers who you already thanked. A row lasts 5 minutes. Off: nothing is listed. | UI/Settings/Rows.lua:1518 | sentence |  |  | glossary: driver, summon |
| Hidden messages ask your guild and group which Wuber drivers they know. Nothing shows in chat. | UI/Settings/Rows.lua:1522 | sentence |  |  | glossary: driver, group |
| Wuber sends your guild, and your group when strangers are in it, one small hidden message about every 10 minutes: a question about which Wuber drivers they know, or the names of drivers you heard yourself. Drivers who hear the question answer you by whisper. Names you hear this way show only once each driver answers. Nothing shows in chat, and nothing is sent in combat or in an instance. Off: nothing is sent or answered this way. | UI/Settings/Rows.lua:1523 | sentence |  |  | glossary: driver, group, whisper |
| A tab of Warlocks who need people to click their portal. | UI/Settings/Rows.lua:1527 | sentence |  |  | glossary: portal, warlock |
| Show the Clickers board | UI/Settings/Rows.lua:1527 | label |  |  |  |
| Shows the Clickers tab: Warlocks who can't summon yet because they need people to click their portal. You can offer to click for one. They are not drivers you can book. Off: no tab, nothing is kept. | UI/Settings/Rows.lua:1528 | sentence |  |  | glossary: driver, portal, summon, warlock |
| Mages deliver conjured water and food to you. | UI/Settings/Rows.lua:1538 | sentence |  |  | glossary: mage |
| Wuber Eats: on/off | UI/Settings/Rows.lua:1538 | label |  |  |  |
| Deliver as a Mage | UI/Settings/Rows.lua:1541 (+1) | label |  |  | glossary: mage |
| Show | UI/Settings/Rows.lua:1541 | label |  |  |  |
| Wuber Eats is off (Settings) | UI/Settings/Rows.lua:1543 (+3) | sentence |  |  |  |
| Wuber's own text in English instead of your game's language; a change takes effect after a /reload. | UI/Settings/Rows.lua:1557 | sentence |  |  |  |
| Some pages open out to two panes. | UI/Settings/Rows.lua:1569 | sentence |  |  |  |
| Auto: pages that need room (the drivers, booking, trips, settings and the Drive screens) open wide when your game window has room. Always narrow: Wuber stays phone-sized. The button at the top of the window opens or closes a page too. | UI/Settings/Rows.lua:1570 | sentence |  |  | glossary: driver |
| Reset | UI/Settings/Rows.lua:1571 (+5) | label |  |  |  |
| Open wide where it helps, when there is room. | UI/Settings/Rows.lua:1573 | sentence |  |  |  |
| Always narrow | UI/Settings/Rows.lua:1574 | label |  |  |  |
| Always phone-sized. | UI/Settings/Rows.lua:1574 | sentence |  |  |  |
| Every page is back to Auto | UI/Settings/Rows.lua:1606 | sentence |  |  |  |
| Each page remembers whether you opened or closed it with the button at the top. This forgets them all: every page goes back to Auto. | UI/Settings/Rows.lua:1608 | sentence |  |  |  |
| Driving: riders and notes | UI/Settings/Rows.lua:1615 | sentence |  |  | glossary: rider |
| Two words you and the rider both see. | UI/Settings/Rows.lua:1617 (+1) | sentence |  |  | glossary: rider |
| On: you and a Wuber rider see the same two words, so you know it's the right person. Your crew follows the captain. | UI/Settings/Rows.lua:1618 | sentence |  |  | glossary: crew, rider |
| Typed commands: /wuber drive help | UI/Settings/Rows.lua:1631 | sentence |  |  |  |
| Wuber %s · Wuber %s is out: see above.\n/wuber opens this app. | UI/Settings/Rows.lua:1642 | format | s s |  |  |
| Wuber %s · summons on demand · no website, no server.\n/wuber opens this app. | UI/Settings/Rows.lua:1643 | format | s |  | glossary: summon |
| Follows your captain's setting. | UI/Settings/Rows.lua:1666 | sentence |  |  |  |
| Look of the Wuber window. | UI/Settings/Rows.lua:1731 | sentence |  |  |  |
| Changes the colours of the Wuber window at once without /reload. Pre-baked bezel art, badges and the floating driver button keep their own look. | UI/Settings/Rows.lua:1732 | sentence |  |  | glossary: driver |
| %s Applies at once without /reload. Pre-baked bezel art, badges and the floating driver button keep their own look. | UI/Settings/Rows.lua:1796 | format | s |  | glossary: driver |
| off | UI/Settings/Find.lua:57 | label |  |  |  |
| on | UI/Settings/Find.lua:57 | label |  |  |  |
| Founder (automatic) | UI/Settings/Find.lua:69 (+2) | label |  |  |  |
| none | UI/Settings/Find.lua:70 | label |  |  |  |
| Tips %s · flight offers %s | UI/Settings/Find.lua:82 | format | s s |  | glossary: tip |
| tips: off | UI/Settings/Find.lua:82 | context |  |  | glossary: tip |
| tips: on | UI/Settings/Find.lua:82 | context |  |  | glossary: tip |
| flight offers: off | UI/Settings/Find.lua:83 | context |  |  |  |
| flight offers: on | UI/Settings/Find.lua:83 | context |  |  |  |
| Auto-accept %s · your time %dg an hour | UI/Settings/Find.lua:85 | format | s d |  |  |
| auto-accept: off | UI/Settings/Find.lua:85 | context |  |  |  |
| auto-accept: on | UI/Settings/Find.lua:85 | context |  |  |  |
| Badge: %s · advert %s | UI/Settings/Find.lua:87 | format | s s |  |  |
| advert: off | UI/Settings/Find.lua:87 | context |  |  |  |
| advert: on | UI/Settings/Find.lua:87 | context |  |  |  |
| Map pins %s · minimap %s | UI/Settings/Find.lua:89 | format | s s |  | glossary: minimap |
| map pins: off | UI/Settings/Find.lua:89 | context |  |  |  |
| map pins: on | UI/Settings/Find.lua:89 | context |  |  |  |
| minimap: off | UI/Settings/Find.lua:90 | context |  |  | glossary: minimap |
| minimap: on | UI/Settings/Find.lua:90 | context |  |  | glossary: minimap |
| effects level: off | UI/Settings/Find.lua:94 | context |  |  | glossary: level |
| full | UI/Settings/Find.lua:94 | label |  |  |  |
| light | UI/Settings/Find.lua:94 | label |  |  |  |
| Sound %s · effects %s · badges %s | UI/Settings/Find.lua:95 | format | s s s |  |  |
| badges: off | UI/Settings/Find.lua:95 | context |  |  |  |
| badges: on | UI/Settings/Find.lua:95 | context |  |  |  |
| Size %d%% | UI/Settings/Find.lua:101 | format | d |  |  |
| Size %d%% · wide pages %s | UI/Settings/Find.lua:103 | format | d s |  |  |
| auto | UI/Settings/Find.lua:103 | label |  |  |  |
| wide pages: off | UI/Settings/Find.lua:103 | context |  |  |  |
| Why you might see few drivers | UI/Settings/Find.lua:105 | sentence |  |  | glossary: driver |
| A report to copy. Nothing is sent. | UI/Settings/Find.lua:106 | sentence |  |  |  |
| how do does did i me my we can could would should will to where is are was what whats which turn off on stop the a an it of for in get make why find change set | UI/Settings/Find.lua:167 | sentence |  |  |  |
| %s, Advanced | UI/Settings/Find.lua:307 | format | s |  |  |
| In %s. %s | UI/Settings/Find.lua:308 | format | s s |  |  |
| Matches: %s | UI/Settings/Find.lua:309 | format | s |  |  |
| Ask or search settings | UI/Settings/Find.lua:321 | label |  |  |  |
| Ask or search: how do I mute sounds? | UI/Settings/Find.lua:321 | sentence |  |  |  |
| Search settings | UI/Settings/Find.lua:321 (+3) | label |  |  |  |
| Clears the search. | UI/Settings/Find.lua:367 | sentence |  |  |  |
| Click and type a word (sound, invite, map, price) to find a setting. Esc or the x clears it. | UI/Settings/Find.lua:377 (+1) | sentence |  |  |  |
| Help: how Wuber finds drivers | UI/Settings/Find.lua:458 | sentence |  |  | glossary: driver |
| Why you might see few or no drivers, and what helps. | UI/Settings/Find.lua:458 | sentence |  |  | glossary: driver |
| Opens a short report to copy: your Wuber version, game build, window and the last errors. Other players' names become "player 1", "player 2" and nothing is sent. | UI/Settings/Find.lua:461 | sentence |  |  |  |
| Report a bug | UI/Settings/Find.lua:461 (+5) | label |  |  |  |
| Wuber %s · /wuber opens this app | UI/Settings/Find.lua:465 | format | s |  |  |
| No settings match | UI/Settings/Find.lua:472 | label |  |  |  |
| Try another word, like sound, invite or map. | UI/Settings/Find.lua:476 | sentence |  |  |  |
| Clears the search and shows every section again. | UI/Settings/Find.lua:487 | sentence |  |  |  |
| matches: %s | UI/Settings/Find.lua:594 (+1) | format | s |  |  |
| %s · Advanced | UI/Settings/Find.lua:638 | format | s |  |  |
| %dg / hour | UI/Settings/Pages.lua:85 (+2) | format | d |  |  |
| the pages' frame, not a list | UI/Settings/Pages.lua:112 | sentence |  |  |  |
| Wuber's settings are in Wuber's own window. | UI/Settings/Pages.lua:219 | sentence |  |  |  |
| Open Wuber settings | UI/Settings/Pages.lua:223 (+2) | label |  |  |  |
| In combat. Try again when it ends. | UI/Settings/Pages.lua:227 | sentence |  |  |  |
| Opens Wuber's own settings window. | UI/Settings/Pages.lua:237 | sentence |  |  |  |
| How Wuber finds drivers | UI/Settings/Pages.lua:305 | label |  |  | glossary: driver |
| Wuber is a radio network. Drivers call out; every Wuber on your realm hears them. | UI/Settings/Pages.lua:308 | sentence |  |  | glossary: driver |
| It reaches every Wuber on your realm. | UI/Settings/Pages.lua:310 | sentence |  |  |  |
| Whispers are the backup, so a driver may show a few seconds late. A driver's price comes only from that driver's own character. | UI/Settings/Pages.lua:312 | sentence |  |  | glossary: driver, whisper |
| More users, more drivers. Your list grows with every ride and favourite. | UI/Settings/Pages.lua:314 | sentence |  |  | glossary: driver, ride |
| Drivers: Wuber adds the [Wuber] tag to your advert for you. Other players' Wuber reads it. | UI/Settings/Pages.lua:316 | sentence |  |  | glossary: driver |
| Each ruleset is its own world. You only see your own. | UI/Settings/Pages.lua:318 | sentence |  |  |  |
| World map: best with the free OpenMap addon. | UI/Settings/Pages.lua:320 | sentence |  |  | glossary: world map |
| Nobody there? Wait a minute. Tap Ping drivers. Tap Tell me. | UI/Settings/Pages.lua:322 | sentence |  |  | glossary: driver |
| Nothing here is shared outside the game, and Wuber never sends anything in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off). | UI/Settings/Pages.lua:324 | sentence |  |  | glossary: rider |
| Drivers: %s | UI/Settings/Pages.lua:332 | format | s |  | glossary: driver |
| Riders: %s | UI/Settings/Pages.lua:333 | format | s |  | glossary: rider |
| Thanks to our first riders and drivers | UI/Settings/Pages.lua:334 | sentence |  |  | glossary: driver, rider |
| Your time, invites, the flight master tip, hidden drivers. | UI/Settings/Pages.lua:339 | sentence |  |  | glossary: driver, flight master, tip |
| Driving | UI/Settings/Pages.lua:340 | label |  |  |  |
| For Warlocks and crews: badge, adverts, invites, trades, the shift's split. | UI/Settings/Pages.lua:340 | sentence |  |  | glossary: crew, warlock |
| Drivers on the world map, OpenMap, the minimap button. | UI/Settings/Pages.lua:341 | sentence |  |  | glossary: driver, minimap, world map |
| Pings, chimes and the summon alert; portals, sparkles, crowns and badges over heads. | UI/Settings/Pages.lua:342 | sentence |  |  | glossary: portal, summon |
| Sound and effects | UI/Settings/Pages.lua:342 | label |  |  |  |
| Size, wide pages, position, tips, updates and Check my game. | UI/Settings/Pages.lua:343 | sentence |  |  | glossary: tip |
| Back to Settings: every section and the search. | UI/Settings/Panel.lua:125 | sentence |  |  |  |
| Close Settings. Changes are saved as you make them. | UI/Settings/Panel.lua:126 | sentence |  |  |  |
| Hover over anything for help | UI/Settings/Panel.lua:136 | sentence |  |  |  |
| Drivers you chose to hide. | UI/Settings/Panel.lua:197 | sentence |  |  | glossary: driver |
| In Advanced mode, right-click a driver's card to hide them. This shows every hidden driver again. | UI/Settings/Panel.lua:198 | sentence |  |  | glossary: driver |
| Show all | UI/Settings/Panel.lua:198 (+1) | label |  |  |  |
| %d driver is back | UI/Settings/Panel.lua:206 | plural | d |  | glossary: driver |
| %d drivers are back | UI/Settings/Panel.lua:206 | plural | d |  | glossary: driver |
| No hidden drivers | UI/Settings/Panel.lua:206 | label |  |  | glossary: driver |
| Only the driver you booked; nobody else. | UI/Settings/Panel.lua:217 | sentence |  |  | glossary: driver |
| When the driver you booked invites you, Wuber joins their group for you. Invites from anyone else are left alone. | UI/Settings/Panel.lua:218 | sentence |  |  | glossary: driver, group |
| A few seconds after your payment has gone through. | UI/Settings/Panel.lua:220 | sentence |  |  |  |
| Leaves the driver's group by itself a few seconds after you've paid (never in combat). | UI/Settings/Panel.lua:221 | sentence |  |  | glossary: driver, group |
| for time saved | UI/Settings/Panel.lua:224 | label |  |  |  |
| Wuber shows how much flying each summon saves. This turns that time into gold, so you can see if a fare is worth it. | UI/Settings/Panel.lua:225 | sentence |  |  | glossary: fare, summon |
| Drag to set how much an hour of your time is worth, from 1g to 100g. | UI/Settings/Panel.lua:231 | sentence |  |  |  |
| Whispers and Wuber app requests. | UI/Settings/Panel.lua:241 | sentence |  |  | glossary: whisper |
| Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite. | UI/Settings/Panel.lua:242 | sentence |  |  | glossary: summon |
| One line in public chat, by the same click. | UI/Settings/Panel.lua:245 | sentence |  |  |  |
| Opening also posts one advert line in public chat. At most once every 15 minutes. Never in combat, never without your click. Change the words in Messages. | UI/Settings/Panel.lua:246 | sentence |  |  |  |
| On your card, pin and over your head. | UI/Settings/Panel.lua:249 | sentence |  |  |  |
| A badge riders see next to your name. Pick one, or none. A founder has the crown in place of none: it shows on the card when no other badge is picked, and it can't be given to anyone else. | UI/Settings/Panel.lua:250 | sentence |  |  | glossary: rider |
| Your founder's crown. It always shows on your pin and over your head. Pick it to show it on your card too, in place of another badge. It can't be given to anyone else. | UI/Settings/Panel.lua:332 | sentence |  |  |  |
| No badge. | UI/Settings/Panel.lua:334 | sentence |  |  |  |
| Show the %s badge to riders. | UI/Settings/Panel.lua:334 | format | s |  | glossary: rider |
| Best with OpenMap: installed | UI/Settings/Panel.lua:358 (+1) | sentence |  |  |  |
| Best with OpenMap: not installed | UI/Settings/Panel.lua:358 (+1) | sentence |  |  |  |
| Pins show drivers, prices and your route on the world map; click one to book. Best with OpenMap; works without it. | UI/Settings/Panel.lua:359 | sentence |  |  | glossary: driver, world map |
| The Wuber button by the minimap. | UI/Settings/Panel.lua:362 | sentence |  |  | glossary: minimap |
| Shows the Wuber button by the minimap. /wuber always opens the window too. | UI/Settings/Panel.lua:363 | sentence |  |  | glossary: minimap |
| Over your head, for you and others. | UI/Settings/Panel.lua:373 | sentence |  |  |  |
| Show my Pioneer emblem | UI/Settings/Panel.lua:373 | label |  |  |  |
| You are one of Wuber's Pioneers, so others with Wuber see a spinning emblem over your head. Turn this off to hide it, for you and for them. | UI/Settings/Panel.lua:374 | sentence |  |  |  |
| Sound | UI/Settings/Panel.lua:382 | label |  |  |  |
| Pings, chimes and the summon alert. | UI/Settings/Panel.lua:383 | sentence |  |  | glossary: summon |
| Plays a sound when a driver accepts, when the summon is up, and on milestones. | UI/Settings/Panel.lua:384 | sentence |  |  | glossary: driver, summon |
| Portals, sparkles and celebrations. | UI/Settings/Panel.lua:388 | sentence |  |  | glossary: portal |
| Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you. | UI/Settings/Panel.lua:389 | sentence |  |  | glossary: minimap, summon |
| Every effect, full screen portals included. | UI/Settings/Panel.lua:391 | sentence |  |  | glossary: portal |
| Full | UI/Settings/Panel.lua:391 | label |  |  |  |
| Effects in the window only, still badges. | UI/Settings/Panel.lua:392 | sentence |  |  |  |
| Light | UI/Settings/Panel.lua:392 | label |  |  |  |
| No effects. Calm and quick. | UI/Settings/Panel.lua:393 | sentence |  |  |  |
| Nothing slides, grows, pulses or turns. Pages and sheets fade in place instead. | UI/Settings/Panel.lua:398 | sentence |  |  |  |
| Crowns and badges over nameplates. | UI/Settings/Panel.lua:402 | sentence |  |  |  |
| Crowns, badges and Pioneer emblems over nameplates. | UI/Settings/Panel.lua:402 | sentence |  |  |  |
| Shows badges, crowns and Pioneer emblems (violet riders, teal drivers) over heads. Needs friendly nameplates on. Not in dungeons or raids. | UI/Settings/Panel.lua:403 | sentence |  |  | glossary: driver, dungeon, raid, rider |
| Shows driver badges (and the founders' crown) above players' heads. Needs friendly nameplates on. | UI/Settings/Panel.lua:404 | sentence |  |  | glossary: driver |
| Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. Out of combat only. | UI/Settings/Panel.lua:419 | sentence |  |  |  |
| Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. | UI/Settings/Panel.lua:420 | sentence |  |  |  |
| Every setting, and Wuber's extra tools. | UI/Settings/Panel.lua:433 | sentence |  |  |  |
| Advanced mode shows every setting, the wide window, crews, statistics and the other extra tools. Turning it off hides them again and changes nothing you have set. | UI/Settings/Panel.lua:434 | sentence |  |  | glossary: crew |
| let go to apply | UI/Settings/Panel.lua:441 | label |  |  |  |
| Makes the Wuber window bigger or smaller. | UI/Settings/Panel.lua:442 | sentence |  |  |  |
| Drag to make the window bigger or smaller. | UI/Settings/Panel.lua:451 | sentence |  |  |  |
| Window back in its usual place | UI/Settings/Panel.lua:484 | sentence |  |  |  |
| Window moves after combat | UI/Settings/Panel.lua:489 | sentence |  |  |  |
| Puts the window back at its usual place and size: the middle of the screen, or beside the chat box when the middle would cover it. | UI/Settings/Panel.lua:495 | sentence |  |  |  |
| See what your game supports. | UI/Settings/Panel.lua:510 | sentence |  |  |  |
| Check | UI/Settings/Panel.lua:511 | label |  |  |  |
| Tests the game features Wuber uses (drawing, the map, the network, summons) and lists the results. | UI/Settings/Panel.lua:511 | sentence |  |  | glossary: summon |
| %d driver is hidden. | UI/Settings/Panel.lua:654 | plural | d |  | glossary: driver |
| %d drivers are hidden. | UI/Settings/Panel.lua:654 | plural | d |  | glossary: driver |
| In Advanced mode, right-click a card to hide a driver. | UI/Settings/Panel.lua:654 | sentence |  |  | glossary: driver |
| key: On %s | UI/Settings/Panel.lua:707 | context | s |  |  |
| Founder (automatic): the crown shows on your card. | UI/Settings/Panel.lua:724 | sentence |  |  |  |
| Your badge shows on your card. Pick the crown to show it again. | UI/Settings/Panel.lua:725 | sentence |  |  |  |
| Back to where you were. | UI/Settings/Panel.lua:869 | sentence |  |  |  |
| Where to get Wuber | UI/Settings/Panel.lua:927 (+2) | label |  |  |  |
| Click the box, then press Ctrl+C to copy the address. | UI/Settings/Panel.lua:961 (+1) | sentence |  |  |  |
| To stop the note that says a newer Wuber is out, type /wuber updates off. | UI/Settings/Panel.lua:964 | sentence |  |  |  |
| Tips | UI/Settings/Panel.lua:972 | label |  |  | glossary: tip |
| A short hint on the Ride tab. | UI/Settings/Panel.lua:973 | sentence |  |  | glossary: ride |
| Show a tip | UI/Settings/Panel.lua:975 (+2) | label |  |  | glossary: tip |
| Shows a short Wuber tip again on the Ride tab. | UI/Settings/Panel.lua:981 | sentence |  |  | glossary: ride, tip |
| Something not working? | UI/Settings/Panel.lua:985 | sentence |  |  |  |
| Make a report to copy. Nothing is sent. | UI/Settings/Panel.lua:986 | sentence |  |  |  |
| Opens a short report to copy. Other players' names are left out and nothing is sent: you paste it in the comments on Wuber's CurseForge page. | UI/Settings/Panel.lua:994 | sentence |  |  |  |
| No tip now: try again out of combat. | UI/Settings/Panel.lua:1064 | sentence |  |  | glossary: tip |
| No tip now: try again after your ride. | UI/Settings/Panel.lua:1065 | sentence |  |  | glossary: ride, tip |
| You have seen every tip. | UI/Settings/Panel.lua:1066 | sentence |  |  | glossary: tip |
| Tips are on. The next one shows when you open Wuber. | UI/Settings/Panel.lua:1068 (+1) | sentence |  |  | glossary: tip |
| Help: finding drivers | UI/Settings/Panel.lua:1419 | label |  |  | glossary: driver |
| How Wuber finds drivers: why you might see few or none, and what helps. | UI/Settings/Panel.lua:1419 | sentence |  |  | glossary: driver |
| Opens a short report to copy. Nothing is sent. | UI/Settings/Panel.lua:1438 | sentence |  |  |  |
| Book | UI/Bird.lua:114 (+2) | label |  |  |  |
| Book this summon instead of flying. The flight map stays open. | UI/Bird.lua:117 | sentence |  |  | glossary: summon |
| Hide this tip. | UI/Bird.lua:126 | sentence |  |  | glossary: tip |
| Don't show again | UI/Bird.lua:136 (+2) | label |  |  |  |
| No more flight master tips. Turn them back on in Settings > Riding > Flight offers. | UI/Bird.lua:141 | sentence |  |  | glossary: flight master, tip |
| No more of these tips. Turn them back on in Settings > Riding > Flight offers. | UI/Bird.lua:144 | sentence |  |  | glossary: tip |
| A Wuber driver summons there faster than the flight. Click to book. | UI/Bird.lua:148 (+1) | sentence |  |  | glossary: driver, summon |
| Skip the bird | UI/Bird.lua:149 | label |  |  |  |
| Skip the bird: %s summons to %s for %s. Flying is %s and %s.  | UI/Bird.lua:306 | format | s s s s s |  | glossary: summon |
| %s - %s = really %s, and %s back. | UI/Bird.lua:310 | format | s s s s |  |  |
| The summon costs the same as flying, and %s back. | UI/Bird.lua:312 | format | s |  | glossary: summon |
| The summon saves %s of gold, and %s back. | UI/Bird.lua:314 | format | s s |  | glossary: summon |
| %s sec | UI/Bird.lua:332 | format | s |  |  |
| about 1 min | UI/Bird.lua:334 | label |  |  |  |
| Summon %s. Fly %s. | UI/Bird.lua:335 | format | s s |  | glossary: summon |
| Skip the bird: already shown for this flight map. | UI/Bird.lua:360 | sentence |  |  |  |
| Skip the bird: off. Turn Flight offers on in Settings, Riding. | UI/Bird.lua:362 | sentence |  |  |  |
| Skip the bird: not in combat. | UI/Bird.lua:364 | sentence |  |  |  |
| Skip the bird: not during a cinematic. | UI/Bird.lua:365 | sentence |  |  |  |
| Skip the bird: shows a few seconds after login. | UI/Bird.lua:366 | sentence |  |  |  |
| Skip the bird: your ride is waiting for its summon. | UI/Bird.lua:368 | sentence |  |  | glossary: ride, summon |
| Skip the bird: no flight map is open. | UI/Bird.lua:369 | sentence |  |  |  |
| Skip the bird: no room beside the flight map. | UI/Bird.lua:373 | sentence |  |  |  |
| Skip the bird: no driver is open. | UI/Bird.lua:397 | sentence |  |  | glossary: driver |
| Skip the bird: the flight to %s is %s, shorter than a summon's wait. | UI/Bird.lua:401 | format | s s |  | glossary: summon |
| Skip the bird: the flight to %s is %s, so a summon gives under a minute back. | UI/Bird.lua:403 | format | s s |  | glossary: summon |
| Skip the bird: Wuber does not know the flight from here to %s yet. | UI/Bird.lua:405 | format | s |  |  |
| %s · summon to %s · %s sec · costing %s | UI/FlightPins.lua:177 | format | s s s s |  | glossary: summon |
| Flying: about %s min. | UI/FlightPins.lua:181 | format | s |  |  |
| Flight map prices: off in Settings (Riding, Flight offers). | UI/FlightPins.lua:578 | sentence |  |  |  |
| Flight map prices: this flight map is not one Wuber knows. | UI/FlightPins.lua:583 | sentence |  |  |  |
| Flight map prices: no open driver summons to a place on this flight map. | UI/FlightPins.lua:584 | sentence |  |  | glossary: driver, summon |
| Opens Wuber on this driver. You still click Request yourself. | UI/InFlight.lua:119 | sentence |  |  | glossary: driver |
| Don't show | UI/InFlight.lua:124 | label |  |  |  |
| No more offers while you fly. To get them back, turn Flight offers off and on in Settings (Riding). | UI/InFlight.lua:128 | sentence |  |  |  |
| No more offers while you fly. | UI/InFlight.lua:129 | sentence |  |  |  |
| Drag to move | UI/InFlight.lua:136 | label |  |  |  |
| About %s min left. A summon takes about %s sec. | UI/InFlight.lua:388 | format | s s |  | glossary: summon |
| The summon is at %s: check your world map to see it. | UI/InFlight.lua:389 | format | s |  | glossary: summon, world map |
| Book · %s | UI/InFlight.lua:390 | format | s |  |  |
| Mid-flight offer: off in Settings (Riding, Flight offers). | UI/InFlight.lua:451 | sentence |  |  |  |
| Mid-flight offer: already shown on this flight. | UI/InFlight.lua:454 | sentence |  |  |  |
| Mid-flight offer: in combat. | UI/InFlight.lua:455 | sentence |  |  |  |
| Mid-flight offer: on a ride. | UI/InFlight.lua:456 | sentence |  |  | glossary: ride |
| Mid-flight offer: time left is unknown. | UI/InFlight.lua:458 | sentence |  |  |  |
| Mid-flight offer: under 90 seconds left. | UI/InFlight.lua:459 | sentence |  |  |  |
| Mid-flight offer: no open driver to that place. | UI/InFlight.lua:460 | sentence |  |  | glossary: driver |
| Mid-flight offer: no room beside Wuber's window. | UI/InFlight.lua:461 | sentence |  |  |  |
| Open the screen this tip is about. | UI/Tips.lua:279 | sentence |  |  | glossary: tip |
| Show me | UI/Tips.lua:279 | label |  |  |  |
| Turn login tips off. Settings > Riding > Tips turns them back on. | UI/Tips.lua:281 | sentence |  |  | glossary: tip |
| Show the next tip now. | UI/Tips.lua:284 | sentence |  |  | glossary: tip |
| Hide this tip. You won't see it again. | UI/Tips.lua:294 | sentence |  |  | glossary: tip |
| hint: Tip | UI/Tips.lua:325 | context |  |  | glossary: tip |
| TIPS | UI/Tips.lua:412 | label |  |  | glossary: tip |
| That was the last tip. Type /wuber tips to see them again. | UI/Tips.lua:412 | sentence |  |  | glossary: tip |
| TIPS OFF | UI/Tips.lua:417 | label |  |  | glossary: tip |
| Tips are off. Turn Login tips back on in Settings > Riding, or type /wuber tips. | UI/Tips.lua:417 (+1) | sentence |  |  | glossary: tip |
| Login tip: off in Settings (Riding, Tips). | UI/Tips.lua:560 | sentence |  |  | glossary: tip |
| Login tip: waits until the first-open guide has run. | UI/Tips.lua:562 | sentence |  |  | glossary: tip |
| Login tip: you have seen every tip. | UI/Tips.lua:569 | sentence |  |  | glossary: tip |
| Login tip: one shows when you log in, not again after a /reload. /wuber tips shows one now. | UI/Tips.lua:571 | sentence |  |  | glossary: tip |
| Login tip: already shown this login. /wuber tips shows it again. | UI/Tips.lua:573 | sentence |  |  | glossary: tip |
| Login tip: shows the next time you open Wuber. | UI/Tips.lua:574 | sentence |  |  | glossary: tip |
| Login tip: not in combat. | UI/Tips.lua:576 | sentence |  |  | glossary: tip |
| Login tip: not during a cinematic. | UI/Tips.lua:577 | sentence |  |  | glossary: tip |
| Login tip: not during a ride. | UI/Tips.lua:578 | sentence |  |  | glossary: ride, tip |
| Login tip: it shows on the Ride tab's first screen. | UI/Tips.lua:579 | sentence |  |  | glossary: ride, tip |
| Login tip: shows a few seconds after login. | UI/Tips.lua:580 | sentence |  |  | glossary: tip |
| Login tip: waits for the card or guide on screen to close. | UI/Tips.lua:581 | sentence |  |  | glossary: tip |
| What's new in Wuber 2.4 | UI/WhatsNew.lua:41 (+4) | label |  |  |  |
| Auto mode is careful now: Wuber invites by itself when a whisper clearly asks for a ride (public chat buyers only if you switch that on). Anything a whisper leaves unclear waits in your list as a lead. | UI/WhatsNew.lua:42 | sentence |  |  | glossary: ride, whisper |
| Wuber can whisper back once to a clear public request for a summon to your place. Settings, Driving, "Whisper back to public requests" turns it off. | UI/WhatsNew.lua:43 | sentence |  |  | glossary: summon, whisper |
| The flight master's map shows price tags beside places an open driver summons to, and mid-flight Wuber may offer a faster summon. | UI/WhatsNew.lua:44 | sentence |  |  | glossary: driver, flight master, summon |
| Settings has a new Theme row: Classic, Daylight, Night or Fel. The window changes colour at once. | UI/WhatsNew.lua:48 | sentence |  |  |  |
| If a driver removes you from the group at the summon box, the ride now ends with "Removed from the group". Map pulses are calmer. | UI/WhatsNew.lua:49 | sentence |  |  | glossary: driver, group, ride, summon |
| Drivers: Customers shows the last ride's tip, and you can type "WTS" in your own advert line. | UI/WhatsNew.lua:50 | sentence |  |  | glossary: driver, ride, tip |
| Drivers: Settings, Driving has "Skip requests that offer less than my price" and "Lowest price I accept". Wuber pauses driving when you are away, in an instance or on a flight. New: Regulars (a lower price for returning riders, off by default) and a Main window button on the small console. | UI/WhatsNew.lua:54 | sentence |  |  | glossary: driver, rider |
| Riders: the driver list has a "Sort: Price" / "Sort: Ready now" chip, a "Open now" chip and drivers' notes. | UI/WhatsNew.lua:55 | sentence |  |  | glossary: driver, rider |
| Exit the game completely and start it again once: this update adds new files. | UI/WhatsNew.lua:56 (+4) | sentence |  |  |  |
| New arcane effects on the rider and driver screens. Settings, Sound, "Effects" turns them down (Light) or off. | UI/WhatsNew.lua:60 | sentence |  |  | glossary: driver, rider |
| Drivers: you need 2 helpers in your group before you can open. Until then Open is greyed out and says what is missing. | UI/WhatsNew.lua:61 | sentence |  |  | glossary: driver, group |
| Drivers: a crew member who disconnects no longer counts as one of your 2 helpers, and the small console's Open is greyed out until your crew is in the group. | UI/WhatsNew.lua:66 | sentence |  |  | glossary: crew, driver, group |
| Reduce motion now stops the arcane effects at once. | UI/WhatsNew.lua:67 | sentence |  |  |  |
| What's new in Wuber 2.5 | UI/WhatsNew.lua:70 (+3) | label |  |  |  |
| Wuber now speaks your game's language: German, French, Spanish, Portuguese, Russian, Korean or Chinese. Prefer English? Settings has "Show Wuber in English". | UI/WhatsNew.lua:71 | sentence |  |  |  |
| New Clickers tab: a Warlock whose crew is short can ask for clickers, and you can offer to click. | UI/WhatsNew.lua:72 | sentence |  |  | glossary: crew, warlock |
| Drivers: while a clicker relogs, Wuber says whom you are waiting for, and driving goes on by itself once they are back online. | UI/WhatsNew.lua:77 | sentence |  |  | glossary: driver |
| Drivers: you can close the Wuber window while you host. The big button stays on screen. | UI/WhatsNew.lua:78 | sentence |  |  | glossary: driver |
| For power users, off by default: in Advanced mode, Settings, Driving has "Keep driving with clickers offline". | UI/WhatsNew.lua:79 | sentence |  |  |  |
| Clickers in a crew: Earnings now shows your own share of this shift, also with Advanced mode off. | UI/WhatsNew.lua:83 | sentence |  |  | glossary: crew |
| Public chat: "wtb tp" now counts as a summon request, and "wts tp" as a summon seller. | UI/WhatsNew.lua:84 | sentence |  |  | glossary: summon |
| Clickers tab: Warlocks can press "I need clickers", and anyone can press "I can click" so Warlocks who need clickers see them. | UI/WhatsNew.lua:88 | sentence |  |  | glossary: warlock |
| Wuber now asks your guild and group, in hidden messages, which drivers they know. Settings, Riding, "Share drivers with my guild and group" turns it off. | UI/WhatsNew.lua:89 | sentence |  |  | glossary: driver, group |
| What's new in Wuber 2.6 | UI/WhatsNew.lua:93 | label |  |  |  |
| A new flat look for every badge, title and medal, and a Trophy shelf on Trips that shows how to earn the ones you don't have yet. | UI/WhatsNew.lua:94 | sentence |  |  |  |
| Wuber Eats: Mages can deliver conjured water and food to other Wuber players for a small fee. | UI/WhatsNew.lua:95 | sentence |  |  | glossary: mage |
| What's new card: not in combat. | UI/WhatsNew.lua:161 | sentence |  |  |  |
| What's new card: not during a cinematic. | UI/WhatsNew.lua:162 | sentence |  |  |  |
| What's new card: shows a few seconds after login. | UI/WhatsNew.lua:163 (+1) | sentence |  |  |  |
| What's new card: not during a ride. | UI/WhatsNew.lua:164 | sentence |  |  | glossary: ride |
| What's new card: not during a flight. | UI/WhatsNew.lua:165 | sentence |  |  |  |
| What's new card: waits for another message to close. | UI/WhatsNew.lua:166 | sentence |  |  |  |
| What's new card: not while you are summoning. | UI/WhatsNew.lua:167 | sentence |  |  |  |
| What's new card: waits for the card or guide on screen to close. | UI/WhatsNew.lua:168 | sentence |  |  |  |
| What's new card: no room beside the Wuber window. | UI/WhatsNew.lua:176 | sentence |  |  |  |
| See what's new | UI/WhatsNew.lua:348 (+2) | label |  |  |  |
| Show what changed in this version. | UI/WhatsNew.lua:348 (+1) | sentence |  |  |  |
| Hide this card. You won't see it again. | UI/WhatsNew.lua:349 (+2) | sentence |  |  |  |
| Not now | UI/WhatsNew.lua:349 (+1) | label |  |  |  |
| What's new | UI/WhatsNew.lua:406 | label |  |  |  |
| As a rider | UI/Weekly.lua:132 | label |  |  | glossary: rider |
| Rides taken: %s | UI/Weekly.lua:133 | format | s |  | glossary: ride |
| Time saved: %s | UI/Weekly.lua:136 | format | s |  |  |
| Time saved: about %s | UI/Weekly.lua:136 | format | s |  |  |
| Top driver: %s | UI/Weekly.lua:138 | format | s |  | glossary: driver |
| Medals earned: %s | UI/Weekly.lua:139 | format | s |  |  |
| As a driver | UI/Weekly.lua:144 | label |  |  | glossary: driver |
| Summons done: %s | UI/Weekly.lua:145 | format | s |  | glossary: summon |
| Riders served: %s | UI/Weekly.lua:146 | format | s |  | glossary: rider |
| Verified summons: %s | UI/Weekly.lua:147 | format | s |  | glossary: summon |
| Title: %s (%s of %s verified summons for %s) | UI/Weekly.lua:150 | format | s s s s |  | glossary: summon |
| Title: %s (the top title) | UI/Weekly.lua:152 | format | s |  |  |
| Nothing yet this week. Your rides, summons and medals show up here. | UI/Weekly.lua:156 | sentence |  |  | glossary: ride, summon |
| See my week | UI/Weekly.lua:277 (+2) | label |  |  |  |
| Show your rides, summons and medals of last week. | UI/Weekly.lua:277 (+1) | sentence |  |  | glossary: ride, summon |
| Hide this card until next week. | UI/Weekly.lua:278 | sentence |  |  |  |
| Hide this card. | UI/Weekly.lua:282 (+1) | sentence |  |  |  |
| This week so far | UI/Weekly.lua:351 | label |  |  |  |
| Your week on Wuber | UI/Weekly.lua:351 | label |  |  |  |
| Show my week | UI/Weekly.lua:439 (+1) | label |  |  |  |
| Your week so far: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress. | UI/Weekly.lua:443 | sentence |  |  | glossary: driver, ride, rider, summon |
| %s badge | UI/Map/Pins.lua:238 | format | s |  |  |
| One of your favourites | UI/Map/Pins.lua:246 | label |  |  |  |
| Busy right now | UI/Map/Pins.lua:250 | label |  |  |  |
| %d rider waiting | UI/Map/Pins.lua:264 | plural | d |  | glossary: rider |
| %d riders waiting | UI/Map/Pins.lua:264 | plural | d |  | glossary: rider |
| This is you | UI/Map/Pins.lua:267 | label |  |  |  |
| Can't take requests now | UI/Map/Pins.lua:269 | label |  |  |  |
| Ride here | UI/Map/Map.lua:311 (+1) | label |  |  | glossary: ride |
| no drivers yet | UI/Map/Map.lua:312 | label |  |  | glossary: driver |
| %d driver | UI/Map/Map.lua:313 | plural | d |  | glossary: driver |
| %d drivers | UI/Map/Map.lua:313 | plural | d |  | glossary: driver |
| from %s | UI/Map/Map.lua:314 | format | s |  |  |
| Opens Wuber on %s: its drivers, cheapest first. Ctrl-click a place on the map does the same. | UI/Map/Map.lua:432 | format | s |  | glossary: driver |
| Wuber only | UI/Map/Map.lua:554 (+2) | label |  |  |  |
| Dims the rest of the map so Wuber's pins stand out. | UI/Map/Map.lua:581 | sentence |  |  |  |
| Ride here: %s | UI/Map/Map.lua:665 (+1) | format | s |  | glossary: ride |
| Wuber drivers | UI/Map/Map.lua:826 | label |  |  | glossary: driver |
| Leave combat first, then open the map. | UI/Map/Map.lua:892 | sentence |  |  |  |
| Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread messages, so set your place and stations correctly first, and expect the odd wrong invite. Turn it on? | Drive/Core.lua:239 | sentence |  |  | glossary: station |
| Cancel | Drive/Core.lua:352 (+3) | label |  |  |  |
| Yes | Drive/Core.lua:352 (+4) | label |  |  |  |
| Your old summoning addon's team had %d first name only: left out. Add them in Drive > Crew. | Drive/Core.lua:1069 | plural | d |  | glossary: crew |
| Your old summoning addon's team had %d first names only: left out. Add them in Drive > Crew. | Drive/Core.lua:1069 | plural | d |  | glossary: crew |
| services, trade, lookingforgroup, world, general | Drive/Core.lua:78 | pending, sentence |  |  |  |
| services, trade, lookingforgroup | Drive/Core.lua:82 | pending, sentence |  |  |  |
| our spot | Drive/Core.lua:872 | pending, label |  |  |  |
| how much | Drive/Careful.lua:26 (+1) | pending, label |  |  |  |
| dm for | Drive/Careful.lua:28 (+1) | pending, label |  |  |  |
| dm me | Drive/Careful.lua:28 (+1) | pending, label |  |  |  |
| msg for | Drive/Careful.lua:28 | pending, label |  |  |  |
| pm for | Drive/Careful.lua:28 | pending, label |  |  |  |
| w for | Drive/Careful.lua:28 | pending, label |  |  |  |
| whisper me | Drive/Careful.lua:28 (+1) | pending, label |  |  | glossary: whisper |
| can i | Drive/Careful.lua:35 (+1) | pending, label |  |  |  |
| could i | Drive/Careful.lua:35 (+1) | pending, label |  |  |  |
| i need | Drive/Careful.lua:35 | pending, label |  |  |  |
| i want | Drive/Careful.lua:35 | pending, label |  |  |  |
| can someone | Drive/Careful.lua:36 | pending, label |  |  |  |
| can u | Drive/Careful.lua:36 (+1) | pending, label |  |  |  |
| can you | Drive/Careful.lua:36 (+1) | pending, label |  |  |  |
| could you | Drive/Careful.lua:36 (+1) | pending, label |  |  |  |
| looking for | Drive/Careful.lua:44 | pending, label |  |  |  |
| looking to | Drive/Careful.lua:44 | pending, label |  |  |  |
| inv me | Drive/Careful.lua:45 | pending, label |  |  |  |
| invite me | Drive/Careful.lua:45 | pending, label |  |  |  |
| sum me | Drive/Careful.lua:45 | pending, label |  |  |  |
| summ me | Drive/Careful.lua:45 | pending, label |  |  |  |
| summon me | Drive/Careful.lua:45 | pending, label |  |  | glossary: summon |
| wuber advert | Drive/Careful.lua:204 (+1) | pending, label |  |  |  |
| too long | Drive/Careful.lua:205 | pending, label |  |  |  |
| price question | Drive/Careful.lua:208 | pending, label |  |  |  |
| word not understood | Drive/Careful.lua:213 | pending, label |  |  |  |
| thanks about the past | Drive/Careful.lua:216 | pending, label |  |  |  |
| no request word | Drive/Careful.lua:234 | pending, label |  |  |  |
| an offer, not a request | Drive/Careful.lua:244 (+4) | pending, label |  |  |  |
| a question | Drive/Careful.lua:269 | pending, label |  |  |  |
| no asking word | Drive/Careful.lua:272 (+3) | pending, label |  |  |  |
| clear request | Drive/Careful.lua:278 | pending, label |  |  |  |
| you marked this player's invite as wrong | Drive/Careful.lua:336 | pending, sentence |  |  |  |
| you marked these words as a wrong invite | Drive/Careful.lua:340 | pending, sentence |  |  |  |
| game link | Drive/Careful.lua:445 (+2) | pending, label |  |  |  |
| another place | Drive/Careful.lua:451 (+1) | pending, label |  |  |  |
| not a buyer | Drive/Careful.lua:451 | pending, label |  |  |  |
| asks for a mage's portal | Drive/Careful.lua:468 | pending, label |  |  | glossary: mage, portal |
| no place named | Drive/Careful.lua:468 (+5) | pending, label |  |  |  |
| unclear destination | Drive/Careful.lua:468 (+1) | pending, label |  |  |  |
| lock taxi | Drive/Careful.lua:709 | pending, label |  |  |  |
| locks taxi | Drive/Careful.lua:709 | pending, label |  |  |  |
| warlock taxi | Drive/Careful.lua:709 | pending, label |  |  | glossary: warlock |
| Want a summon to %s? Whisper me "summon %s". | Drive/AutoReply.lua:184 | format | s s |  | glossary: summon, whisper |
| Deal: a summon to %s for %s. Whisper me "summon %s". | Drive/AutoReply.lua:193 | format | s s s |  | glossary: summon, whisper |
| no text | Drive/AutoReply.lua:246 (+1) | pending, label |  |  |  |
| wuber tag | Drive/AutoReply.lua:248 | pending, label |  |  |  |
| seller word | Drive/AutoReply.lua:267 (+1) | pending, label |  |  |  |
| no portal word | Drive/AutoReply.lua:285 | pending, label |  |  | glossary: portal |
| port me | Drive/AutoReply.lua:286 | pending, label |  |  |  |
| tp me | Drive/AutoReply.lua:286 | pending, label |  |  |  |
| no asking shape | Drive/AutoReply.lua:287 | pending, label |  |  |  |
| advert phrase | Drive/AutoReply.lua:289 | pending, label |  |  |  |
| no served place | Drive/AutoReply.lua:294 (+1) | pending, label |  |  |  |
| more than one place | Drive/AutoReply.lua:308 (+4) | pending, label |  |  |  |
| place not served | Drive/AutoReply.lua:334 (+2) | pending, label |  |  |  |
| reply too long | Drive/AutoReply.lua:336 (+2) | pending, label |  |  |  |
| whisper back would not invite | Drive/AutoReply.lua:376 | pending, sentence |  |  | glossary: whisper |
| whisper back is not a request | Drive/AutoReply.lua:379 | pending, sentence |  |  | glossary: whisper |
| whisper back place check failed | Drive/AutoReply.lua:382 | pending, sentence |  |  | glossary: whisper |
| whisper back would not route here | Drive/AutoReply.lua:387 | pending, sentence |  |  | glossary: whisper |
| too soon after the last whisper back | Drive/AutoReply.lua:407 | pending, sentence |  |  | glossary: whisper |
| whisper back limit for the hour reached | Drive/AutoReply.lua:410 | pending, sentence |  |  | glossary: whisper |
| portal whisper back limit for the hour reached | Drive/AutoReply.lua:419 | pending, sentence |  |  | glossary: portal, whisper |
| not a driver | Drive/AutoReply.lua:427 (+1) | pending, label |  |  | glossary: driver |
| not open | Drive/AutoReply.lua:430 (+1) | pending, label |  |  |  |
| Inviting riders who whisper you or ask in the app is off | Drive/AutoReply.lua:434 | pending, sentence |  |  | glossary: rider, whisper |
| Listing people who ask for a summon in public chat is off | Drive/AutoReply.lua:437 | pending, sentence |  |  | glossary: summon |
| Whisper back to public requests is off | Drive/AutoReply.lua:440 | pending, sentence |  |  | glossary: whisper |
| whispers are not set to go by themselves | Drive/AutoReply.lua:445 | pending, sentence |  |  | glossary: whisper |
| the game refuses addon chat | Drive/AutoReply.lua:448 (+3) | pending, sentence |  |  |  |
| the game refuses addon invites | Drive/AutoReply.lua:451 | pending, sentence |  |  |  |
| cannot invite | Drive/AutoReply.lua:460 | pending, label |  |  |  |
| in a raid | Drive/AutoReply.lua:466 (+1) | pending, label |  |  | glossary: raid |
| in an instance | Drive/AutoReply.lua:469 (+1) | pending, label |  |  |  |
| paused (away or on a flight) | Drive/AutoReply.lua:473 | pending, sentence |  |  |  |
| clickers offline | Drive/AutoReply.lua:477 | pending, label |  |  |  |
| a ride is in progress | Drive/AutoReply.lua:480 | pending, label |  |  | glossary: ride |
| invites paused | Drive/AutoReply.lua:483 | pending, label |  |  |  |
| group is full | Drive/AutoReply.lua:488 | pending, label |  |  | glossary: group |
| not a full name | Drive/AutoReply.lua:493 (+3) | pending, label |  |  |  |
| another driver | Drive/AutoReply.lua:507 (+1) | pending, label |  |  | glossary: driver |
| never a rider | Drive/AutoReply.lua:514 (+1) | pending, label |  |  | glossary: rider |
| not served again yet | Drive/AutoReply.lua:517 (+1) | pending, label |  |  |  |
| already a rider | Drive/AutoReply.lua:521 | pending, label |  |  | glossary: rider |
| already whispered within the hour | Drive/AutoReply.lua:524 | pending, sentence |  |  |  |
| another driver's turn | Drive/AutoReply.lua:620 | pending, label |  |  | glossary: driver |
| not a clear request | Drive/AutoReply.lua:629 | pending, label |  |  |  |
| Also answer portal requests is off | Drive/AutoReply.lua:632 | pending, sentence |  |  | glossary: portal |
| nowhere to remember the whisper | Drive/AutoReply.lua:680 | pending, sentence |  |  | glossary: whisper |
| could not send | Drive/AutoReply.lua:688 (+1) | pending, label |  |  |  |
| %s runs Wuber %s, this window %s - update the older one. | Drive/Team.lua:466 | format | s s s |  |  |
| you are no longer in %s's crew. | Drive/Team.lua:790 | format | s |  | glossary: crew |
| Nobody called %s is online, so that crew offer is gone. | Drive/Team.lua:904 | format | s |  | glossary: crew |
| %s asked for %s, not %s: on your list because you added them. | Drive/Queue.lua:489 | format | s s s |  |  |
| %s asked for %s: on your list because you added them. | Drive/Queue.lua:490 | format | s s |  |  |
| Give lead to %s | Drive/Queue.lua:839 (+1) | format | s |  |  |
| Convert to raid | Drive/Queue.lua:846 | label |  |  | glossary: raid |
| The game asks "%s" - say yes so %s can join. | Drive/Queue.lua:861 | format | s s |  |  |
| %s joined, but asked for %s. | Drive/Queue.lua:1189 | format | s s |  |  |
| Click the summoning portal - %s is on the way! | Drive/Queue.lua:1702 (+1) | format | s |  | glossary: portal |
| You left %s: you summon to %s now, where you stand. | Drive/Queue.lua:1847 | format | s s |  | glossary: summon |
| Three invites in a row went unanswered. If those players never saw one, invite by hand (/invite Name): they still become riders. | Drive/Queue.lua:1950 | sentence |  |  | glossary: rider |
| Paused: %s waited 4 minutes for a summon. Resume when you're back. | Drive/Queue.lua:1983 | format | s |  | glossary: summon |
| caster cashier castAt endAt arrivedAt paidAt joinedAt invitedAt greeted thanked reminded short shortTold walked priority gone busy  | Drive/Queue.lua:328 | pending, sentence |  |  |  |
| left without paying | Drive/Queue.lua:1064 | pending, label |  |  |  |
| astral recall | Drive/Queue.lua:1780 | pending, label |  |  |  |
| any of us | Drive/Chat.lua:328 (+2) | label |  |  |  |
| pay to: me | Drive/Chat.lua:339 (+2) | context |  |  |  |
| %s and %s | Drive/Chat.lua:358 | format | s s |  |  |
| you are on our blocked list | Drive/Chat.lua:387 | sentence |  |  |  |
| no such message | Drive/Chat.lua:449 | label |  |  |  |
| not a text | Drive/Chat.lua:458 | label |  |  |  |
| you left without paying last time | Drive/Chat.lua:467 (+1) | sentence |  |  |  |
| it is %s letters long: whispers are %s at most | Drive/Chat.lua:470 | format | s s |  | glossary: whisper |
| it is empty | Drive/Chat.lua:477 | label |  |  |  |
| No whisper sent by the button showed up in your chat. From now on a whisper goes into the chat box and your Enter sends it. | Drive/Chat.lua:663 | sentence |  |  | glossary: whisper |
| type this in chat: %s | Drive/Chat.lua:711 | format | s |  |  |
| {service} - instant summons to {dest} for {price}! Whisper me "{keyword}" for an invite. | Drive/Chat.lua:46 | pending, sentence |  |  | glossary: summon, whisper |
| {service}: summoning you to {dest} now - please accept the summon! The ride is {price}; just open trade with any of us when you land. | Drive/Chat.lua:47 | pending, sentence |  |  | glossary: ride, summon |
| {service}: a summon to {dest} is {price}. Whisper me "{keyword}" and your invite is on its way. | Drive/Chat.lua:48 | pending, sentence |  |  | glossary: summon, whisper |
| Welcome to {dest}, {name}! Your ride was {price} - please open trade with any of us. Thank you! | Drive/Chat.lua:49 | pending, sentence |  |  | glossary: ride |
| Thank you, {name}! Enjoy {dest} - {service} is here whenever you need a lift. | Drive/Chat.lua:50 | pending, sentence |  |  |  |
| Thank you for the tip, {name}! Enjoy {dest} - {service} is here whenever you need a lift. | Drive/Chat.lua:51 | pending, sentence |  |  | glossary: tip |
| Thanks {name}! That was {paid} of {price} - could you trade the remaining {due}? Much appreciated. | Drive/Chat.lua:52 | pending, sentence |  |  |  |
| {service}: you are already in a group - leave it and whisper me "{keyword}" again for your invite. | Drive/Chat.lua:53 | pending, sentence |  |  | glossary: group, whisper |
| {service}: saw you need a summon to {dest} - it's {price}. Accept the invite and we'll bring you right over! | Drive/Chat.lua:54 | pending, sentence |  |  | glossary: summon |
| Sorry {name}, {service} won't be summoning you: {reason}. | Drive/Chat.lua:55 | pending, sentence |  |  |  |
| Sorry {name}, that invite was my mistake. Have a good one! | Drive/Chat.lua:56 | pending, sentence |  |  |  |
| {service}: we summon to {places}. Where would you like to go? Whisper me the place. | Drive/Chat.lua:58 | pending, sentence |  |  | glossary: summon, whisper |
| {summoner}: please summon {name} | Drive/Chat.lua:59 | pending, sentence |  |  | glossary: summon |
| Summon coming from {caster} - accept it when it pops | Drive/Chat.lua:60 | pending, sentence |  |  | glossary: summon |
| Summoning {name} - click the portal please | Drive/Chat.lua:61 | pending, sentence |  |  | glossary: portal |
| Book me in one tap next time: get the Wuber addon on CurseForge (search "Wuber"). | Drive/Chat.lua:63 | pending, sentence |  |  |  |
| Sorry {name}, I've moved to {dest} - no summon to {from} right now. | Drive/Chat.lua:66 | pending, sentence |  |  | glossary: summon |
| You can still pay by mail, {name}: send {due} to {payto} by mail, subject Wuber. | Drive/Chat.lua:69 | pending, sentence |  |  |  |
| You're next, {name}. I'll invite you as soon as there is room. | Drive/Chat.lua:72 | pending, sentence |  |  |  |
| {service}: summoning you to {dest} now - please accept the summon! The ride is {price}; please open a trade with {payto} when you land. | Drive/Chat.lua:78 | pending, sentence |  |  | glossary: ride, summon |
| Thanks for riding {service}! Please open a trade with {payto} and type {price}. | Drive/Chat.lua:79 | pending, sentence |  |  |  |
| {service}: saw you need a summon to {dest} - it's {price}, paid to {payto} by trade. Accept the invite and we'll bring you right over! | Drive/Chat.lua:80 | pending, sentence |  |  | glossary: summon |
| Thank you, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift. | Drive/Chat.lua:81 | pending, sentence |  |  |  |
| Thank you for the tip, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift. | Drive/Chat.lua:82 | pending, sentence |  |  | glossary: tip |
| Dan Rider | Drive/Chat.lua:466 (+1) | pending, label |  |  | glossary: rider |
| %s paid you instead of %s: it counts. | Drive/Trade.lua:171 | format | s s |  |  |
| %s paid %s: %s still due. | Drive/Trade.lua:175 | format | s s s |  |  |
| %s paid %s. | Drive/Trade.lua:177 | format | s s |  |  |
| %s gave you %s. | Drive/Trade.lua:181 | format | s s |  |  |
| Somebody | Drive/Trade.lua:181 | label |  |  |  |
| Paused: away | Drive/Service.lua:90 | label |  |  |  |
| Paused: in an instance | Drive/Service.lua:90 | label |  |  |  |
| Paused: on a flight | Drive/Service.lua:90 | label |  |  |  |
| Paused: crew not complete | Drive/Service.lua:91 | sentence |  |  | glossary: crew |
| Open needs 2 others in your group to click the portal: invite them from Crew. | Drive/Service.lua:101 (+1) | sentence |  |  | glossary: crew, group, portal |
| Waiting for %s to come back online: driving goes on by itself. | Drive/Service.lua:136 | format | s |  |  |
| Clickers offline: log in %s to summon riders. | Drive/Service.lua:203 | format | s |  | glossary: rider, summon |
| is not a Warlock | Drive/Service.lua:558 (+1) | label |  |  | glossary: warlock |
| does not know the summoning spell | Drive/Service.lua:560 | sentence |  |  |  |
| has no Soul Shards | Drive/Service.lua:562 (+1) | label |  |  | glossary: soul shard |
| summon on cooldown | Drive/Service.lua:563 (+1) | label |  |  | glossary: summon |
| not in the group | Drive/Service.lua:572 | label |  |  | glossary: group |
| its window is silent | Drive/Service.lua:574 | label |  |  |  |
| Drain Soul a mob as it dies to make more. | Drive/Service.lua:695 | sentence |  |  |  |
| %d Soul Shard left. | Drive/Service.lua:696 | plural | d |  | glossary: soul shard |
| %d Soul Shards left. | Drive/Service.lua:696 | plural | d |  | glossary: soul shard |
| Time to advertise in %s: tap Advertise. | Drive/Service.lua:841 | format | s |  |  |
| Time to advertise: tap Advertise. | Drive/Service.lua:842 | sentence |  |  |  |
| you are away | Drive/LineTest.lua:24 | label |  |  |  |
| you are in an instance | Drive/LineTest.lua:25 | label |  |  |  |
| you are on a flight | Drive/LineTest.lua:26 | label |  |  |  |
| your crew is not complete | Drive/LineTest.lua:27 | sentence |  |  | glossary: crew |
| not clear enough | Drive/LineTest.lua:41 | label |  |  |  |
| seller word: %s | Drive/LineTest.lua:45 | format | s |  |  |
| advert phrase: %s | Drive/LineTest.lua:47 | format | s |  |  |
| word not understood: %s | Drive/LineTest.lua:49 | format | s |  |  |
| nothing typed | Drive/LineTest.lua:60 | label |  |  |  |
| you are not online as a driver | Drive/LineTest.lua:62 | sentence |  |  | glossary: driver |
| you do not read public chat | Drive/LineTest.lua:67 | sentence |  |  |  |
| paused: %s | Drive/LineTest.lua:68 | format | s |  |  |
| a game link, not a request | Drive/LineTest.lua:69 | sentence |  |  |  |
| a cancel; nothing is done by itself | Drive/LineTest.lua:77 | sentence |  |  |  |
| asks your price; waits for your click | Drive/LineTest.lua:78 | sentence |  |  |  |
| not a clear request; waits for your click | Drive/LineTest.lua:79 | sentence |  |  |  |
| a Wuber rider's request | Drive/LineTest.lua:81 | label |  |  | glossary: rider |
| a portal request for %s | Drive/LineTest.lua:91 | format | s |  | glossary: portal |
| offers %s, below %s | Drive/LineTest.lua:99 | format | s s |  |  |
| at their price, %s | Drive/LineTest.lua:101 | format | s |  |  |
| asks for another place; waits for your click | Drive/LineTest.lua:108 | sentence |  |  |  |
| clear request; Invite public chat riders is off | Drive/LineTest.lua:113 | sentence |  |  | glossary: rider |
| clear request; waits while %s | Drive/LineTest.lua:115 | format | s |  |  |
| clear request; you invite riders yourself | Drive/LineTest.lua:117 | sentence |  |  | glossary: rider |
| Ask %s if they paid. | Drive/Ready.lua:151 | format | s |  |  |
| %s left without paying %s. | Drive/Ready.lua:152 | format | s s |  |  |
| %s asked again: blocked for not paying. | Drive/Ready.lua:183 | format | s |  |  |
| Your old summoning addon is still on: it drives until you switch it off. | Drive/Ready.lua:202 | sentence |  |  |  |
| Another addon drives for Wuber now. | Drive/Ready.lua:203 | sentence |  |  |  |
| In %s's crew: you click the portal. | Drive/Ready.lua:206 | format | s |  | glossary: crew, portal |
| Set up driving to run a summoning service with a Warlock friend. | Drive/Ready.lua:207 | sentence |  |  | glossary: warlock |
| You lead the group: only the leader can invite riders. | Drive/Ready.lua:210 | sentence |  |  | glossary: group, rider |
| Make %s leader | Drive/Ready.lua:211 | format | s |  |  |
| Choose | Drive/Ready.lua:219 (+2) | label |  |  |  |
| Choose who summons | Drive/Ready.lua:219 (+1) | label |  |  | glossary: summon |
| %s (no Wuber) | Drive/Ready.lua:237 | format | s |  |  |
| %s - not in your group | Drive/Ready.lua:241 | format | s |  | glossary: group |
| Summoners: %s. | Drive/Ready.lua:244 | format | s |  |  |
| Crew not set up yet: who summons with you? | Drive/Ready.lua:259 | sentence |  |  | glossary: crew, summon |
| Set up my crew | Drive/Ready.lua:259 (+2) | label |  |  | glossary: crew |
| Crew: all %s in your group. | Drive/Ready.lua:264 | format | s |  | glossary: crew, group |
| Crew | Drive/Ready.lua:265 (+9) | label |  |  | the group of Warlocks and helpers a driver works with (noun); glossary: crew |
| Crew: %s of %s in your group - invite them. | Drive/Ready.lua:265 | format | s s |  | glossary: crew, group |
| Hearing Wuber from all of them. | Drive/Ready.lua:272 | sentence |  |  |  |
| Heard Wuber from %s of %s: is it on there? | Drive/Ready.lua:273 | format | s s |  |  |
| Knows the summoning spell. | Drive/Ready.lua:291 | sentence |  |  |  |
| The summoning spell isn't known yet: a Warlock trainer teaches it at level 20. | Drive/Ready.lua:291 | sentence |  |  | glossary: level, warlock |
| The Soul Shard count can't be read. | Drive/Ready.lua:295 | sentence |  |  | glossary: soul shard |
| %d Soul Shard (one per summon). | Drive/Ready.lua:296 | plural | d |  | glossary: soul shard, summon |
| %d Soul Shards (one per summon). | Drive/Ready.lua:296 | plural | d |  | glossary: soul shard, summon |
| No Soul Shards: Drain Soul a mob as it dies to make one. | Drive/Ready.lua:297 | sentence |  |  | glossary: soul shard |
| %s (off) | Drive/Ready.lua:307 | format | s |  |  |
| %s - riders bring a friend | Drive/Ready.lua:308 | format | s |  | glossary: rider |
| Stations: %s. | Drive/Ready.lua:311 | format | s |  | glossary: station |
| Main caster: %s. The others click the portal. | Drive/Ready.lua:322 | format | s |  | glossary: portal |
| %s %s: %s summons instead. | Drive/Ready.lua:324 | format | s s s |  | glossary: summon |
| Nobody can summon now (%s %s). | Drive/Ready.lua:326 | format | s s |  | glossary: summon |
| Me as caster | Drive/Ready.lua:329 | label |  |  |  |
| Whoever clicks casts. | Drive/Ready.lua:329 | sentence |  |  |  |
| You lead the group: this window invites riders. | Drive/Ready.lua:335 | sentence |  |  | glossary: group, rider |
| Another window leads and invites; this one helps. | Drive/Ready.lua:336 | sentence |  |  |  |
| Someone else | Drive/Ready.lua:339 | label |  |  |  |
| %s leads the group: only the leader can invite. Ask %s to make you leader. | Drive/Ready.lua:340 | format | s s |  | glossary: group |
| Whispers go out when you click the big button. | Drive/Ready.lua:345 (+1) | sentence |  |  | glossary: whisper |
| Whispers go in the chat box: Enter sends each one. | Drive/Ready.lua:346 | sentence |  |  | glossary: whisper |
| Whispers are off: riders are told nothing. | Drive/Ready.lua:347 | sentence |  |  | glossary: rider, whisper |
| Another addon now drives for Wuber: your driving is closed. | Drive/Ready.lua:372 | sentence |  |  |  |
| blocked by hand | Drive/Ready.lua:128 (+4) | pending, label |  |  |  |
| Make or join a raid first. | Drive/Raid.lua:70 | sentence |  |  | glossary: raid |
| You need lead or assist | Drive/Raid.lua:95 (+2) | label |  |  |  |
| Raid summons stopped: you're back to selling summons. | Drive/Raid.lua:109 | sentence |  |  | glossary: raid, summon |
| %s has %s: stop your summon. | Drive/Raid.lua:257 | format | s s |  | glossary: summon |
| Raid summons stopped: you left the raid. | Drive/Raid.lua:444 | sentence |  |  | glossary: raid, summon |
| Raid summons stopped: the crew captain left the group. | Drive/Raid.lua:458 | sentence |  |  | glossary: crew, group, raid, summon |
| Raid summons paused: you need lead or assist. | Drive/Raid.lua:474 | sentence |  |  | glossary: raid, summon |
| Nobody runs raid summons in your group. | Drive/Raid.lua:594 | sentence |  |  | glossary: group, raid, summon |
| %d auto-invite · %d wrong | Drive/Log.lua:583 | plural | d d |  |  |
| %d auto-invites · %d wrong | Drive/Log.lua:583 | plural | d d |  |  |
| last 7 days | Drive/Log.lua:950 | label |  |  |  |
| %s per open hour | Drive/Log.lua:955 (+1) | format | s |  |  |
| %s, this window: %d rides, %s in %.1f open hours%s; %d riders seen (%d for %s). | Drive/Log.lua:956 | format | s d s f s d d s |  | glossary: ride, rider |
| The heatmap (gold per open hour, by weekday and hour) is in the Drive tab: Earnings. | Drive/Log.lua:959 | sentence |  |  |  |
| Answer | Drive/Cast.lua:71 (+1) | label |  |  |  |
| Price for | Drive/Cast.lua:71 | label |  |  |  |
| Refuse | Drive/Cast.lua:71 | label |  |  |  |
| Remind | Drive/Cast.lua:71 (+1) | label |  |  |  |
| Thank | Drive/Cast.lua:71 (+1) | label |  |  |  |
| Ask | Drive/Cast.lua:72 | label |  |  |  |
| Greet | Drive/Cast.lua:72 | label |  |  |  |
| Say sorry to | Drive/Cast.lua:72 | label |  |  |  |
| Wuber tip for | Drive/Cast.lua:72 | label |  |  | glossary: tip |
| Tell | Drive/Cast.lua:73 (+3) | label |  |  |  |
| thanks | Drive/Cast.lua:74 | label |  |  |  |
| thanks for the tip | Drive/Cast.lua:74 | label |  |  | glossary: tip |
| the price | Drive/Cast.lua:74 (+1) | label |  |  |  |
| why not | Drive/Cast.lua:74 | label |  |  |  |
| a reminder to pay | Drive/Cast.lua:75 | label |  |  |  |
| the greeting | Drive/Cast.lua:75 | label |  |  |  |
| the rest is due | Drive/Cast.lua:75 | label |  |  |  |
| they're in a group | Drive/Cast.lua:75 | label |  |  | glossary: group |
| how to get Wuber | Drive/Cast.lua:76 | label |  |  |  |
| that you've moved | Drive/Cast.lua:76 | label |  |  |  |
| a question about where to go | Drive/Cast.lua:77 | sentence |  |  |  |
| how to pay by mail | Drive/Cast.lua:77 | label |  |  |  |
| Enum | Drive/Cast.lua:251 | pending, label |  |  |  |
| Pending | Drive/Cast.lua:264 | pending, label |  |  |  |
| not found in the group | Drive/Cast.lua:427 | pending, label |  |  | glossary: group |
| already here | Drive/Cast.lua:429 | pending, label |  |  |  |
| another station | Drive/Cast.lua:430 | pending, label |  |  | glossary: station |
| place changed | Drive/Cast.lua:432 | pending, label |  |  |  |
| summon pending | Drive/Cast.lua:448 | pending, label |  |  | glossary: summon |
| nobody listed | Drive/Cast.lua:458 | pending, label |  |  |  |
| Summon sent to %s | Drive/Plan.lua:53 (+1) | format | s |  | glossary: summon |
| waiting for them to accept it | Drive/Plan.lua:54 (+1) | sentence |  |  |  |
| %s has a summon waiting | Drive/Plan.lua:57 (+1) | format | s |  | glossary: summon |
| no second summon while it is up: it would waste a Soul Shard | Drive/Plan.lua:58 (+1) | sentence |  |  | glossary: soul shard, summon |
| Waiting for %s's %s | Drive/Plan.lua:61 | format | s s |  |  |
| they open a trade with any of you and type the gold | Drive/Plan.lua:62 | sentence |  |  |  |
| Invited %s | Drive/Plan.lua:64 | format | s |  |  |
| waiting for them to join the group | Drive/Plan.lua:65 | sentence |  |  | glossary: group |
| %s waiting: nobody new is invited until you are back | Drive/Plan.lua:69 | format | s |  |  |
| Paused - %s waiting | Drive/Plan.lua:72 (+1) | format | s |  |  |
| nobody new is invited: tap Resume | Drive/Plan.lua:73 (+1) | sentence |  |  |  |
| %s is in the queue | Drive/Plan.lua:75 (+1) | format | s |  |  |
| click a name in the list to invite | Drive/Plan.lua:78 | sentence |  |  |  |
| the group leader invites | Drive/Plan.lua:79 | label |  |  | glossary: group |
| the invite goes out as soon as there is room | Drive/Plan.lua:79 | sentence |  |  |  |
| nobody new is invited until you are back | Drive/Plan.lua:83 | sentence |  |  |  |
| %s is in the group | Drive/Plan.lua:92 (+2) | format | s |  | glossary: group |
| they are offline | Drive/Plan.lua:93 | label |  |  |  |
| they are already here - no summon needed | Drive/Plan.lua:94 | sentence |  |  | glossary: summon |
| they asked for another place | Drive/Plan.lua:95 | sentence |  |  |  |
| no summon to send right now | Drive/Plan.lua:96 | sentence |  |  | glossary: summon |
| taken off the list: right-click their portrait to remove them | Drive/Plan.lua:102 | sentence |  |  |  |
| Open - waiting for riders | Drive/Plan.lua:106 (+1) | sentence |  |  | glossary: rider |
| %s to %s - whisper word: %s | Drive/Plan.lua:107 | format | s s s |  | glossary: whisper |
| Accept %s from %s | Drive/Plan.lua:147 | format | s s |  |  |
| accepts the trade: %s from %s | Drive/Plan.lua:148 | format | s s |  |  |
| click: accepts the trade | Drive/Plan.lua:154 | label |  |  |  |
| click Trade in the trade window | Drive/Plan.lua:156 | sentence |  |  |  |
| %s is in the trade window | Drive/Plan.lua:161 | format | s |  |  |
| Waiting for %s to accept | Drive/Plan.lua:161 | format | s |  |  |
| %s is trading | Drive/Plan.lua:164 (+1) | format | s |  |  |
| you put something in - accept by hand | Drive/Plan.lua:164 | sentence |  |  |  |
| %s offers %s | Drive/Plan.lua:169 | format | s s |  |  |
| %s is due - accept by hand if that is fine | Drive/Plan.lua:170 | format | s |  |  |
| accept by hand if that is fine | Drive/Plan.lua:170 | sentence |  |  |  |
| waiting for %s | Drive/Plan.lua:172 | format | s |  |  |
| Greet %s | Drive/Plan.lua:252 | format | s |  |  |
| whispers %s the greeting (the summon is the next click) | Drive/Plan.lua:253 | format | s |  | glossary: summon, whisper |
| whispers %s the greeting, targets %s and casts the summon | Drive/Plan.lua:265 | format | s s |  | glossary: summon, whisper |
| targets %s and casts the summon | Drive/Plan.lua:266 (+1) | format | s |  | glossary: summon |
| Ask %s to summon %s | Drive/Plan.lua:294 | format | s s |  | glossary: summon |
| whispers %s the greeting, asks %s in raid chat to summon %s | Drive/Plan.lua:297 | format | s s s |  | glossary: raid, summon, whisper |
| whispers %s the greeting, asks %s in party chat to summon %s | Drive/Plan.lua:298 | format | s s s |  | glossary: party, summon, whisper |
| asks %s in raid chat to summon %s | Drive/Plan.lua:300 | format | s s |  | glossary: raid, summon |
| asks %s in party chat to summon %s | Drive/Plan.lua:301 | format | s s |  | glossary: party, summon |
| %s %s (chat box) | Drive/Plan.lua:307 (+1) | format | s s |  |  |
| puts %s for %s into the chat box | Drive/Plan.lua:308 (+1) | format | s s |  |  |
| Tell %s | Drive/Plan.lua:359 | format | s |  |  |
| whispers %s that the summon is coming | Drive/Plan.lua:360 | format | s |  | glossary: summon, whisper |
| whispers %s the summon is coming, asks the raid to click, targets %s and casts the summon | Drive/Plan.lua:415 | format | s s |  | glossary: raid, summon, whisper |
| whispers %s the summon is coming, targets %s and casts the summon | Drive/Plan.lua:416 | format | s s |  | glossary: summon, whisper |
| asks the raid to click, targets %s and casts the summon | Drive/Plan.lua:417 | format | s |  | glossary: raid, summon |
| Summon %s | Drive/Plan.lua:434 (+2) | format | s |  | glossary: summon |
| click: calls the clickers, targets and casts | Drive/Plan.lua:435 | sentence |  |  |  |
| click: targets and casts | Drive/Plan.lua:435 (+1) | label |  |  |  |
| %s shards | Drive/Plan.lua:436 (+1) | format | s |  |  |
| a moment - making sure no other summoner takes them | Drive/Plan.lua:440 | sentence |  |  |  |
| Summoning %s | Drive/Plan.lua:443 (+1) | format | s |  |  |
| the raid clicks the portal | Drive/Plan.lua:444 | sentence |  |  | glossary: portal, raid |
| CLICK THE PORTAL | Drive/Plan.lua:447 (+1) | label |  |  | glossary: portal |
| a Warlock | Drive/Plan.lua:448 | label |  |  | glossary: warlock |
| right-click the portal (%s summons %s) | Drive/Plan.lua:448 | format | s s |  | glossary: portal, summon |
| nobody is summoned: tap Resume | Drive/Plan.lua:450 | sentence |  |  |  |
| No Soul Shards on this Warlock | Drive/Plan.lua:452 (+1) | sentence |  |  | glossary: soul shard, warlock |
| the other summoners take the raiders | Drive/Plan.lua:452 | sentence |  |  |  |
| %s isn't in test mode: a real summon needs Soul Shards | Drive/Plan.lua:453 (+1) | format | s |  | glossary: soul shard, summon |
| %d raider wants a summon | Drive/Plan.lua:461 | plural | d |  | glossary: summon |
| %d raiders want a summon | Drive/Plan.lua:461 | plural | d |  | glossary: summon |
| your summoners take them in turn | Drive/Plan.lua:462 | sentence |  |  |  |
| Raid summons - nobody waiting | Drive/Plan.lua:469 | sentence |  |  | glossary: raid, summon |
| raiders say 123 in raid chat to ask | Drive/Plan.lua:470 | sentence |  |  | glossary: raid |
| click: makes %s the group leader, so riders get their invites | Drive/Plan.lua:483 | format | s |  | glossary: group, rider |
| makes %s the group leader (only the leader can invite riders) | Drive/Plan.lua:484 | format | s |  | glossary: group, rider |
| your crew clicks the portal | Drive/Plan.lua:496 | sentence |  |  | glossary: crew, portal |
| your crew | Drive/Plan.lua:501 | label |  |  | glossary: crew |
| right-click the portal (%s is casting) | Drive/Plan.lua:502 | format | s |  | glossary: portal |
| %s · also %s | Drive/Plan.lua:504 | format | s s |  |  |
| click: tells the price, targets and casts, then Enter sends the price | Drive/Plan.lua:510 | sentence |  |  |  |
| click: tells the price, targets and casts | Drive/Plan.lua:511 | sentence |  |  |  |
| click: targets and casts, then Enter sends the price | Drive/Plan.lua:512 | sentence |  |  |  |
| click, then press Enter to send it | Drive/Plan.lua:518 | sentence |  |  |  |
| %s summons %s | Drive/Plan.lua:527 (+1) | format | s s |  | glossary: summon |
| Your crew | Drive/Plan.lua:527 (+1) | label |  |  | glossary: crew |
| click the portal here when it opens | Drive/Plan.lua:528 | sentence |  |  | glossary: portal |
| summon %s from another window | Drive/Plan.lua:532 | format | s |  | glossary: summon |
| Your Warlock | Drive/Plan.lua:537 | label |  |  | glossary: warlock |
| asked in chat - click the portal when it opens | Drive/Plan.lua:538 | sentence |  |  | glossary: portal |
| click the portal when it opens | Drive/Plan.lua:539 | sentence |  |  | glossary: portal |
| Closed | Drive/Plan.lua:552 (+4) | label |  |  | a driver's status: not taking bookings |
| %s is driving | Drive/Plan.lua:553 | format | s |  |  |
| another addon | Drive/Plan.lua:553 (+3) | label |  |  |  |
| Raid summons stopped | Drive/Plan.lua:558 | label |  |  | glossary: raid, summon |
| tap Open in Wuber's Drive tab | Drive/Plan.lua:559 | sentence |  |  |  |
| tap Start in Wuber's Drive tab | Drive/Plan.lua:559 | sentence |  |  |  |
| Tap Open below to start taking riders | Drive/Plan.lua:560 | sentence |  |  | glossary: rider |
| Tap Start below to begin raid summons | Drive/Plan.lua:560 | sentence |  |  | glossary: raid, summon |
| tap Open below | Drive/Plan.lua:562 | label |  |  |  |
| tap Start below | Drive/Plan.lua:562 | label |  |  |  |
| Oops: remove %s | Drive/Plan.lua:617 | format | s |  |  |
| says sorry to %s and takes them out of the group | Drive/Plan.lua:618 | format | s |  | glossary: group |
| %s %s | Drive/Plan.lua:634 | format | s s |  |  |
| whispers %s %s | Drive/Plan.lua:635 | format | s s |  | glossary: whisper |
| Remove %s | Drive/Plan.lua:654 (+1) | format | s |  |  |
| takes %s out of the group | Drive/Plan.lua:655 (+1) | format | s |  | glossary: group |
| another line went by itself under %s seconds ago | Drive/AutoLines.lua:109 | pending, format | s |  |  |
| another line went to them under %s seconds ago | Drive/AutoLines.lua:111 | pending, format | s |  |  |
| the same line went to them under 10 minutes ago | Drive/AutoLines.lua:112 | pending, sentence |  |  |  |
| %s lines went by themselves in the last minute | Drive/AutoLines.lua:115 | pending, format | s |  |  |
| did not ask you by the app or a whisper | Drive/AutoLines.lua:121 | pending, sentence |  |  | glossary: whisper |
| their whisper was not a clear request | Drive/AutoLines.lua:126 | pending, sentence |  |  | glossary: whisper |
| invited from public chat | Drive/AutoLines.lua:128 | pending, label |  |  |  |
| no such line | Drive/AutoLines.lua:166 | pending, label |  |  |  |
| switched off | Drive/AutoLines.lua:167 | pending, label |  |  |  |
| no rider | Drive/AutoLines.lua:168 | pending, label |  |  | glossary: rider |
| raid summons | Drive/AutoLines.lua:171 | pending, label |  |  | glossary: raid, summon |
| whispers are off | Drive/AutoLines.lua:172 | pending, label |  |  | glossary: whisper |
| no name | Drive/AutoLines.lua:179 (+1) | pending, label |  |  |  |
| not on your list | Drive/AutoLines.lua:180 | pending, label |  |  |  |
| a lead, not a rider | Drive/AutoLines.lua:181 | pending, label |  |  | glossary: rider |
| not waiting in your line | Drive/AutoLines.lua:183 | pending, label |  |  |  |
| not a rider in your group | Drive/AutoLines.lua:185 | pending, sentence |  |  | glossary: group, rider |
| already in your group | Drive/AutoLines.lua:192 | pending, label |  |  | glossary: group |
| a crew member | Drive/AutoLines.lua:197 | pending, label |  |  | glossary: crew |
| pay reminders are off | Drive/AutoLines.lua:203 | pending, label |  |  |  |
| not landed yet | Drive/AutoLines.lua:204 | pending, label |  |  |  |
| already reminded on this ride | Drive/AutoLines.lua:205 | pending, sentence |  |  | glossary: ride |
| has the app: their own screen shows their place | Drive/AutoLines.lua:207 | pending, sentence |  |  |  |
| you invite riders yourself | Drive/AutoLines.lua:209 | pending, sentence |  |  | glossary: rider |
| not first in your line | Drive/AutoLines.lua:213 | pending, label |  |  |  |
| in your line under %s seconds | Drive/AutoLines.lua:214 | pending, format | s |  |  |
| already told on this ride | Drive/AutoLines.lua:215 | pending, sentence |  |  | glossary: ride |
| already greeted | Drive/AutoLines.lua:217 | pending, label |  |  |  |
| no words to send | Drive/AutoLines.lua:236 | pending, label |  |  |  |
| in combat | Drive/Button.lua:783 | label |  |  |  |
| Paused during combat | Drive/Button.lua:843 (+1) | label |  |  |  |
| the button works again after the fight | Drive/Button.lua:843 (+1) | sentence |  |  |  |
| A click %s. | Drive/Button.lua:961 | format | s |  |  |
| A click presses Trade in the trade window. | Drive/Button.lua:963 | sentence |  |  |  |
| Nothing to click right now: the button says what comes next. | Drive/Button.lua:965 | sentence |  |  |  |
| Shift-drag moves it when it floats. | Drive/Button.lua:968 | sentence |  |  |  |
| Your key %s clicks it too. | Drive/Button.lua:968 | format | s |  |  |
| /cast the summoning spell | Drive/Button.lua:972 | sentence |  |  |  |
| Wuber driving | Drive/Button.lua:976 | label |  |  |  |
| Does what it says: one click, one step. | Drive/Button.lua:1145 | sentence |  |  |  |
| The big button | Drive/Button.lua:1145 (+2) | label |  |  |  |
| %s is off the raid's summon list. | Drive/Button.lua:1193 | format | s |  | glossary: raid, summon |
| %s is skipped and blocked. | Drive/Button.lua:1199 | format | s |  |  |
| %s is skipped. They are still in the group: right-click their portrait to remove them. | Drive/Button.lua:1202 | format | s |  | glossary: group |
| %s is skipped. | Drive/Button.lua:1203 | format | s |  |  |
| secure attribute | Drive/Button.lua:807 | pending, label |  |  |  |
| Regular | Drive/Button.lua:994 | pending, label |  |  |  |
| skipped and blocked by hand | Drive/Button.lua:1198 | pending, sentence |  |  |  |
| off screen | Drive/Button.lua:1234 | pending, label |  |  |  |
| under the window | Drive/Button.lua:1238 (+1) | pending, label |  |  |  |
| chat moved | Drive/Button.lua:1246 | pending, label |  |  |  |
| %s cancelled on Wuber, but the summon has begun. | Drive/Net.lua:651 | format | s |  | glossary: summon |
| %s cancelled their Wuber ride. | Drive/Net.lua:659 | format | s |  | glossary: ride |
| %2$s rated the ride %1$d star. | Drive/Net.lua:669 | plural | 2$s 1$d |  | glossary: ride |
| %2$s rated the ride %1$d stars. | Drive/Net.lua:669 | plural | 2$s 1$d |  | glossary: ride |
| Another addon | Drive/Net.lua:776 | label |  |  |  |
| %s drives for you now: Wuber's own driving is off. | Drive/Net.lua:777 | format | s |  |  |
| drive beacon | Drive/Net.lua:686 | pending, label |  |  |  |
| drive request | Drive/Net.lua:687 | pending, label |  |  |  |
| drive cancel | Drive/Net.lua:688 | pending, label |  |  |  |
| drive rating | Drive/Net.lua:689 | pending, label |  |  |  |
| alert character: %s is not online - quiet for %s s. | Drive/Bell.lua:447 | format | s s |  |  |
| alert character: ignored %s (%s). | Drive/Bell.lua:468 | format | s s |  |  |
| not one of your crew - Settings > Driving > Alert character > Forget, then Test from a crew window, trusts a new crew | Drive/Bell.lua:496 | sentence |  |  | glossary: crew |
| alert character: this window flashes for %s (%s). | Drive/Bell.lua:513 | format | s s |  |  |
| Wuber - click to dismiss | Drive/Bell.lua:636 | label |  |  |  |
| Alert | Drive/Bell.lua:638 | label |  |  |  |
| Click to hide this banner. The alert count stays until you click it. | Drive/Bell.lua:638 | sentence |  |  |  |
| Alerts | Drive/Bell.lua:662 | label |  |  |  |
| Click to clear the alert count and close this box. | Drive/Bell.lua:662 | sentence |  |  |  |
| Swap to %s | Drive/Bell.lua:701 | format | s |  |  |
| Swap to your crew | Drive/Bell.lua:701 | label |  |  | glossary: crew |
| alert | Drive/Bell.lua:713 | label |  |  |  |
| not ready | Drive/Bell.lua:736 | label |  |  |  |
| no such name | Drive/Bell.lua:745 | label |  |  |  |
| %s is in your crew - the alert character is a character on another account | Drive/Bell.lua:747 | format | s |  | glossary: crew |
| no alert character set | Drive/Bell.lua:760 | label |  |  |  |
| Test - the alert works | Drive/Bell.lua:762 | label |  |  |  |
| can't reach %s right now (offline, or the game refused it) | Drive/Bell.lua:765 | format | s |  |  |
| No player named '%s' is currently playing. | Drive/Bell.lua:435 | pending, format | s |  |  |
| %s asks for a raincheck: their paid ride failed. Give one from their row. | Drive/Raincheck.lua:381 | format | s |  | glossary: ride |
| Send %s to %s by mail, subject %s. | Drive/Mail.lua:118 | format | s s s |  |  |
| Still owe the fare? | Drive/Mail.lua:131 | sentence |  |  | glossary: fare |
| Mail seen: %s from %s, %s. | Drive/Mail.lua:185 | format | s s s |  |  |
| Mail seen: %s from %s. | Drive/Mail.lua:186 | format | s s |  |  |
| abused Scroll of Liminal Passage | Drive/ScrollHop.lua:116 (+2) | format |  |  |  |
| no item api | Drive/ScrollHop.lua:160 | pending, label |  |  | glossary: item |
| no scroll | Drive/ScrollHop.lua:163 | pending, label |  |  |  |
| casting scroll | Drive/ScrollHop.lua:223 (+1) | pending, label |  |  |  |
| hopped with a scroll | Drive/ScrollHop.lua:260 (+1) | pending, label |  |  |  |
| this Mage arrived without a summon | Drive/ScrollHop.lua:288 | pending, sentence |  |  | glossary: mage, summon |
| driver not resting | Drive/ScrollHop.lua:302 | pending, label |  |  | glossary: driver |
| not mage | Drive/ScrollHop.lua:305 (+1) | pending, label |  |  | glossary: mage |
| mage not resting | Drive/ScrollHop.lua:306 | pending, label |  |  | glossary: mage |
| bad name | Drive/ScrollHop.lua:319 | pending, label |  |  |  |
| no customer | Drive/ScrollHop.lua:344 | pending, label |  |  |  |
| not resting | Drive/ScrollHop.lua:365 | pending, label |  |  |  |
| no net | Drive/ScrollHop.lua:368 | pending, label |  |  |  |
| bad driver | Drive/ScrollHop.lua:370 | pending, label |  |  | glossary: driver |
| rate limit | Drive/ScrollHop.lua:373 | pending, label |  |  |  |
| bad fee | Drive/ScrollHop.lua:379 | pending, label |  |  |  |
| send failed | Drive/ScrollHop.lua:383 | pending, label |  |  |  |
| Removing riders after their ride | Drive/Commands.lua:87 | sentence |  |  | glossary: ride, rider |
| Opening the trade for a rider who landed | Drive/Commands.lua:88 | sentence |  |  | glossary: rider |
| Listing people who ask for a summon in public chat | Drive/Commands.lua:89 | sentence |  |  | glossary: summon |
| Inviting riders in the public chat channels you read who name your place | Drive/Commands.lua:90 | sentence |  |  | glossary: rider |
| One rider at a time | Drive/Commands.lua:91 | label |  |  | glossary: rider |
| Blocking riders who leave without paying | Drive/Commands.lua:92 | sentence |  |  | glossary: rider |
| Telling blocked players why | Drive/Commands.lua:93 | sentence |  |  |  |
| Reminding riders who haven't paid | Drive/Commands.lua:94 | sentence |  |  | glossary: rider |
| Only casting with a Soul Shard | Drive/Commands.lua:95 | sentence |  |  | glossary: soul shard |
| Inviting riders who whisper you or ask in the app | Drive/Commands.lua:97 | sentence |  |  | glossary: rider, whisper |
| Counting a smaller payment as paid | Drive/Commands.lua:98 | sentence |  |  |  |
| Accepting your crew's invites | Drive/Commands.lua:99 | sentence |  |  | glossary: crew |
| Whispering raiders when their summon starts | Drive/Commands.lua:100 | sentence |  |  | glossary: summon |
| Asking the raid to click the portal | Drive/Commands.lua:101 | sentence |  |  | glossary: portal, raid |
| Pausing you when you are away | Drive/Commands.lua:102 | sentence |  |  |  |
| Showing what riders want | Drive/Commands.lua:103 | label |  |  | glossary: rider |
| Sharing notes with your own accounts | Drive/Commands.lua:104 | sentence |  |  |  |
| Driving commands (everything is also in the Drive tab and Settings): | Drive/Commands.lua:112 | sentence |  |  |  |
| %s / %s, %s, %s, %s, %s (or %s), %s, %s | Drive/Commands.lua:113 | format | s s s s s s s s s |  |  |
| %s, %s, %s, %s, %s, %s (%s, %s or %s), %s, %s | Drive/Commands.lua:116 | format | s s s s s s s s s s s |  |  |
| %s / %s (raid summons or selling), %s (who casts, in order; %s), %s (%s) | Drive/Commands.lua:119 | format | s s s s s s |  | glossary: raid, summon |
| Someone who joins your group while you are open and leading becomes a rider (joined). %s invites a player yourself. | Drive/Commands.lua:120 | format | s |  | glossary: group, rider |
| Switches, each with %s or %s: %s. | Drive/Commands.lua:124 | format | s s s |  |  |
| Closed. Nobody is invited or asked to pay. | Drive/Commands.lua:134 (+1) | sentence |  |  |  |
| Can't open right now. | Drive/Commands.lua:143 | sentence |  |  |  |
| Can't close right now. | Drive/Commands.lua:144 | sentence |  |  |  |
| Open: raid summons. Raiders who say 123 in raid chat are summoned at no charge. | Drive/Commands.lua:148 | sentence |  |  | glossary: raid, summon |
| Open: %s to %s. Riders whisper "%s". | Drive/Commands.lua:150 | format | s s s |  | glossary: rider, whisper |
| Only %s can pause or resume: you click the portal. | Drive/Commands.lua:165 | format | s |  | glossary: portal |
| your crew's Warlock | Drive/Commands.lua:165 | label |  |  | glossary: crew, warlock |
| Paused: nobody is summoned until you resume. | Drive/Commands.lua:173 | sentence |  |  |  |
| Paused: nobody new is invited. Riders already with you carry on. | Drive/Commands.lua:173 | sentence |  |  | glossary: rider |
| Resumed. | Drive/Commands.lua:174 (+1) | sentence |  |  |  |
| Your price is %s. Change it like this: %s | Drive/Commands.lua:185 | format | s s |  |  |
| Wuber's lowest fare is %s, so that's your price. | Drive/Commands.lua:189 | format | s |  | glossary: fare |
| Price: %s (riders already in the group keep the price they were told). | Drive/Commands.lua:193 | format | s |  | glossary: group, rider |
| You summon to %s (where you stand). | Drive/Commands.lua:199 | format | s |  | glossary: summon |
| You summon to %s. | Drive/Commands.lua:199 (+2) | format | s |  | glossary: summon |
| Your crew is cleared. | Drive/Commands.lua:212 | sentence |  |  | glossary: crew |
| You left the crew. | Drive/Commands.lua:215 | sentence |  |  | glossary: crew |
| The crew wizard isn't loaded. | Drive/Commands.lua:219 | sentence |  |  | glossary: crew |
| Timed adverts are off. Advertise still posts to the first channel joined. | Drive/Commands.lua:226 | sentence |  |  |  |
| Adverts go to: %s, in turn. | Drive/Commands.lua:228 | format | s |  |  |
| Your next advert can go in %s min. | Drive/Commands.lua:246 | format | s |  |  |
| Join Trade or LookingForGroup first. | Drive/Commands.lua:250 | sentence |  |  |  |
| Your advert line was refused by the spam filter: change it in Messages. | Drive/Commands.lua:252 | sentence |  |  |  |
| There's no advert to post. | Drive/Commands.lua:254 | sentence |  |  |  |
| Your advert is in the chat box: press Enter to post it. | Drive/Commands.lua:260 | sentence |  |  |  |
| Advert reminder every %s minutes while open. | Drive/Commands.lua:268 | format | s |  |  |
| No advert reminder. | Drive/Commands.lua:268 | sentence |  |  |  |
| Whoever clicks first casts. | Drive/Commands.lua:284 | sentence |  |  |  |
| You are the main caster (the next Warlock takes over when you can't). | Drive/Commands.lua:286 | sentence |  |  | glossary: warlock |
| Main caster: %s (the next Warlock takes over when they can't). | Drive/Commands.lua:288 | format | s |  | glossary: warlock |
| No Soul Shard warning. | Drive/Commands.lua:296 | sentence |  |  | glossary: soul shard |
| Warning at %s Soul Shards. | Drive/Commands.lua:296 | format | s |  | glossary: soul shard |
| The big button is on %s. %s removes it. | Drive/Commands.lua:302 | format | s s |  |  |
| No key is set. Example: %s | Drive/Commands.lua:303 | format | s |  |  |
| Key removed. | Drive/Commands.lua:308 | sentence |  |  |  |
| Escape can't be the big button's key. The key was removed. | Drive/Commands.lua:312 | sentence |  |  |  |
| The big button is on %s after this fight. | Drive/Commands.lua:315 | format | s |  |  |
| The big button is on %s. | Drive/Commands.lua:315 | format | s |  |  |
| %s puts a player on the list and invites them. | Drive/Commands.lua:321 | format | s |  |  |
| Open first. | Drive/Commands.lua:325 | sentence |  |  |  |
| %s can't be added to the list right now. | Drive/Commands.lua:330 | format | s |  |  |
| %s is on the list. | Drive/Commands.lua:330 | format | s |  |  |
| Nobody called "%s" is on the list. | Drive/Commands.lua:336 (+1) | format | s |  |  |
| %s is off the list. | Drive/Commands.lua:340 | format | s |  |  |
| %s is marked as paid. | Drive/Commands.lua:355 | format | s |  |  |
| %s can't be blocked (in your crew?). | Drive/Commands.lua:368 | format | s |  | glossary: crew |
| %s won't be served again, in every crew window. | Drive/Commands.lua:368 | format | s |  | glossary: crew |
| %s is served again. | Drive/Commands.lua:378 | format | s |  |  |
| %s wasn't blocked. | Drive/Commands.lua:378 | format | s |  |  |
| %s blocked. | Drive/Commands.lua:384 | format | s |  |  |
| Wuber can't whisper by itself on this game: whispers go by the button (macro) or the chat box. | Drive/Commands.lua:392 | sentence |  |  | glossary: whisper |
| Whispers go by %s (setting: %s). Choose %s, %s, %s or %s. | Drive/Commands.lua:396 | format | s s s s s s |  | glossary: whisper |
| Whispers: %s. | Drive/Commands.lua:402 | format | s |  | glossary: whisper |
| The group grows to %s at most (your crew included). | Drive/Commands.lua:408 | format | s |  | glossary: crew, group |
| Largest group: %s. | Drive/Commands.lua:413 | format | s |  | glossary: group |
| %s (yours): %s | Drive/Commands.lua:420 | format | s s |  |  |
| Placeholders: %s | Drive/Commands.lua:422 | format | s |  |  |
| %s - the kinds: %s | Drive/Commands.lua:429 | format | s s |  |  |
| Now reads: %s | Drive/Commands.lua:435 | format | s |  |  |
| Not saved: %s. | Drive/Commands.lua:442 | format | s |  |  |
| %s now reads: %s | Drive/Commands.lua:446 | format | s s |  |  |
| That is cut off at %s characters: make it shorter. | Drive/Commands.lua:447 | format | s |  |  |
| A whisper with one of these words is a request: %s | Drive/Commands.lua:453 | format | s |  | glossary: whisper |
| Request words: %s (the first one is named in your messages). | Drive/Commands.lua:461 | format | s |  |  |
| That name isn't allowed (%s). | Drive/Commands.lua:468 | format | s |  |  |
| That name isn't allowed. | Drive/Commands.lua:468 | sentence |  |  |  |
| Your service is called %s. | Drive/Commands.lua:472 | format | s |  |  |
| "%s" isn't in this spellbook. | Drive/Commands.lua:483 | format | s |  |  |
| The button casts "%s", which isn't in this spellbook. | Drive/Commands.lua:485 | format | s |  |  |
| The button casts "%s". | Drive/Commands.lua:485 | format | s |  |  |
| The button casts the summoning spell. | Drive/Commands.lua:486 | sentence |  |  |  |
| The button casts the summoning spell, which isn't in this spellbook. | Drive/Commands.lua:487 | sentence |  |  |  |
| No alert character. %s | Drive/Commands.lua:498 | format | s |  |  |
| Your alert character is %s. | Drive/Commands.lua:498 (+1) | format | s |  |  |
| No alert character. | Drive/Commands.lua:501 | sentence |  |  |  |
| This window forgot the crews it alerted for. | Drive/Commands.lua:507 | sentence |  |  | glossary: crew |
| Counts reset. | Drive/Commands.lua:517 (+1) | sentence |  |  |  |
| This session: %s rides, %s. | Drive/Commands.lua:522 | format | s s |  | glossary: ride |
| Ever, on this account: %s rides, %s. | Drive/Commands.lua:525 | format | s s |  | glossary: ride |
| Raiders summoned tonight: %s. | Drive/Commands.lua:528 | format | s |  |  |
| This version can't switch modes. | Drive/Commands.lua:534 | sentence |  |  |  |
| Can't switch: %s. | Drive/Commands.lua:539 | format | s |  |  |
| not now | Drive/Commands.lua:539 | label |  |  |  |
| Raid summons: raiders who say 123 in raid chat are summoned at no charge. Not yet: %s. | Drive/Commands.lua:544 | format | s |  | glossary: raid, summon |
| Raid summons: raiders who say 123 in raid chat are summoned at no charge. | Drive/Commands.lua:545 | sentence |  |  | glossary: raid, summon |
| Selling summons. | Drive/Commands.lua:547 | sentence |  |  | glossary: summon |
| %s (no Wuber: your button asks them in chat) | Drive/Commands.lua:586 | format | s |  |  |
| Summoners, in order: %s. | Drive/Commands.lua:588 | format | s |  |  |
| No summoner chosen: pick a Warlock friend in the crew wizard. | Drive/Commands.lua:589 | sentence |  |  | glossary: crew, warlock |
| You summon (no summoners chosen). | Drive/Commands.lua:589 | sentence |  |  | glossary: summon |
| %s: %d summoner(s), %d helper(s) - switched off | Drive/Commands.lua:603 | format | s d d |  |  |
| %s: %d summoner(s), %d helper(s) | Drive/Commands.lua:605 | format | s d d |  |  |
| Everything the game refused before is tried again. | Drive/Commands.lua:614 | sentence |  |  |  |
| Raid summons running, paused. | Drive/Commands.lua:622 | sentence |  |  | glossary: raid, summon |
| Raid summons running. | Drive/Commands.lua:622 | sentence |  |  | glossary: raid, summon |
| Raid summons stopped, paused. | Drive/Commands.lua:623 | sentence |  |  | glossary: raid, summon |
| Raid summons stopped. | Drive/Commands.lua:623 | sentence |  |  | glossary: raid, summon |
| Driving open: %s to %s, paused. | Drive/Commands.lua:627 | format | s s |  |  |
| Driving open: %s to %s. | Drive/Commands.lua:627 | format | s s |  |  |
| Driving closed, paused. | Drive/Commands.lua:628 | sentence |  |  |  |
| Driving closed. | Drive/Commands.lua:628 | sentence |  |  |  |
| Crew messages: %s sent, %s refused, %s heard. | Drive/Commands.lua:634 | format | s s s |  | glossary: crew |
| Whispers go by %s; seen leaving %s, not seen %s. | Drive/Commands.lua:636 | format | s s s |  | glossary: whisper |
| The big button is shown. | Drive/Commands.lua:642 | sentence |  |  |  |
| The big button is hidden. %s brings it back. | Drive/Commands.lua:646 | format | s |  |  |
| The big button stays where it is. | Drive/Commands.lua:650 | sentence |  |  |  |
| Shift-drag the big button to move it. | Drive/Commands.lua:654 | sentence |  |  |  |
| The big button is back in the middle. | Drive/Commands.lua:658 | sentence |  |  |  |
| The big button fits the window: %s%% here. | Drive/Commands.lua:665 | format | s |  |  |
| The big button is at %s%%. Try %s (0.5 to 3) or %s. | Drive/Commands.lua:670 | format | s s s |  |  |
| The big button can be 0.5 to 3 (or 50 to 300 percent), or %s. It stays at %s%%. | Drive/Commands.lua:675 | format | s s |  |  |
| Big button size: %s%%. | Drive/Commands.lua:679 | format | s |  |  |
| %s: off. | Drive/Commands.lua:700 (+2) | format | s |  |  |
| %s: on. | Drive/Commands.lua:700 (+2) | format | s |  |  |
| %s: off (the warning can't be shown right now). | Drive/Commands.lua:703 | format | s |  |  |
| %s, or %s | Drive/Commands.lua:715 | format | s s |  |  |
| Unknown: %s. %s lists the commands. | Drive/Commands.lua:735 | format | s s |  |  |
| dest <place> | Drive/Commands.lua:113 | pending, label |  |  |  |
| price 1g | Drive/Commands.lua:113 | pending, label |  |  |  |
| service <name> | Drive/Commands.lua:113 | pending, label |  |  |  |
|  <name>; %s | Drive/Commands.lua:115 | pending, format | s |  |  |
| msg <kind> <text> | Drive/Commands.lua:115 | pending, label |  |  |  |
| adevery 15 | Drive/Commands.lua:116 | pending, label |  |  |  |
| bell <name> | Drive/Commands.lua:116 | pending, label |  |  |  |
| lowshards 3 | Drive/Commands.lua:116 | pending, label |  |  |  |
| max 10 | Drive/Commands.lua:116 | pending, label |  |  |  |
| mode auto | Drive/Commands.lua:116 | pending, label |  |  |  |
| bind F5 | Drive/Commands.lua:118 | pending, label |  |  |  |
| scale 1.5 | Drive/Commands.lua:118 | pending, label |  |  |  |
| stations Orgrimmar off | Drive/Commands.lua:119 | pending, label |  |  | glossary: station |
| summoners Bea Jones, Cal Brown | Drive/Commands.lua:119 | pending, sentence |  |  |  |
| summoners clear | Drive/Commands.lua:119 | pending, label |  |  |  |
| add <name> | Drive/Commands.lua:120 | pending, label |  |  |  |
| Choose who summons first: a Warlock has to cast | UI/Driver/State.lua:317 | sentence |  |  | glossary: summon, warlock |
| You need lead or assist in your raid | UI/Driver/State.lua:318 | sentence |  |  | glossary: raid |
| Set up driving first | UI/Driver/State.lua:319 | label |  |  |  |
| Your old summoning addon is still on | UI/Driver/State.lua:320 (+1) | sentence |  |  |  |
| Another addon drives for you right now | UI/Driver/State.lua:321 | sentence |  |  |  |
| Your captain starts and stops the raid summons. | UI/Driver/State.lua:322 | sentence |  |  | glossary: raid, summon |
| %d ride | UI/Driver/State.lua:349 (+5) | plural | d |  | glossary: ride |
| %d rides | UI/Driver/State.lua:349 (+5) | plural | d |  | glossary: ride |
| Shift closed: %s · %s. Click for your summary. | UI/Driver/State.lua:349 | format | s s |  |  |
| %d rider is still with you. Close anyway? | UI/Driver/State.lua:374 | plural | d |  | glossary: rider |
| %d riders are still with you. Close anyway? | UI/Driver/State.lua:374 | plural | d |  | glossary: rider |
| Tip: put the word Wuber in any advert you type yourself. Wuber players' addons hear it and find you. | UI/Driver/State.lua:420 | sentence |  |  | glossary: tip |
| Only your crew's Warlocks can pause | UI/Driver/State.lua:434 | sentence |  |  | glossary: crew, warlock |
| Couldn't make the advert | UI/Driver/State.lua:447 | label |  |  |  |
| Join Trade or General first | UI/Driver/State.lua:447 | sentence |  |  |  |
| Not in combat | UI/Driver/State.lua:447 | label |  |  |  |
| No adverts while your crew is not complete. | UI/Driver/State.lua:448 | sentence |  |  | glossary: crew |
| You can advertise again in %d min | UI/Driver/State.lua:469 | format | d |  |  |
| Your advert line was refused by the spam check. Change it in Messages. | UI/Driver/State.lua:472 | sentence |  |  |  |
| Couldn't post the advert | UI/Driver/State.lua:474 | label |  |  |  |
| You're open · advert posted in %s | UI/Driver/State.lua:522 | format | s |  |  |
| Advert posted in %s | UI/Driver/State.lua:526 (+1) | format | s |  |  |
| Advertise | UI/Driver/State.lua:540 (+5) | label |  |  |  |
| Advertise! | UI/Driver/State.lua:549 (+1) | sentence |  |  |  |
| Advert %dm | UI/Driver/State.lua:555 (+2) | format | d |  |  |
| In combat | UI/Driver/State.lua:557 (+3) | label |  |  |  |
| No channel | UI/Driver/State.lua:559 (+2) | label |  |  |  |
| accepted | UI/Driver/Rows.lua:69 | label |  |  |  |
| summon accepted | UI/Driver/Rows.lua:69 | label |  |  | glossary: summon |
| declined | UI/Driver/Rows.lua:70 | label |  |  |  |
| declined: summon again? | UI/Driver/Rows.lua:70 | sentence |  |  | glossary: summon |
| summon declined | UI/Driver/Rows.lua:70 | label |  |  | glossary: summon |
| has the summon window | UI/Driver/Rows.lua:75 (+3) | label |  |  | glossary: summon |
| came with %s? | UI/Driver/Rows.lua:85 | format | s |  |  |
| already in a group | UI/Driver/Rows.lua:87 | label |  |  | glossary: group |
| asked the price - answered | UI/Driver/Rows.lua:88 | sentence |  |  |  |
| asks the price | UI/Driver/Rows.lua:88 | label |  |  |  |
| asked in chat | UI/Driver/Rows.lua:90 (+1) | label |  |  |  |
| in the queue | UI/Driver/Rows.lua:92 | label |  |  |  |
| invited | UI/Driver/Rows.lua:94 | label |  |  |  |
| ready to summon | UI/Driver/Rows.lua:98 | label |  |  | glossary: summon |
| summon again | UI/Driver/Rows.lua:98 | label |  |  | glossary: summon |
| you | UI/Driver/Rows.lua:100 (+1) | label |  |  |  |
| summoning (%s) | UI/Driver/Rows.lua:101 (+1) | format | s |  |  |
| is here (no ride) | UI/Driver/Rows.lua:107 | label |  |  | glossary: ride |
| owes %s | UI/Driver/Rows.lua:110 (+2) | format | s |  |  |
| paid? ask %s | UI/Driver/Rows.lua:110 | format | s |  |  |
| paid %s | UI/Driver/Rows.lua:111 | format | s |  |  |
| landed | UI/Driver/Rows.lua:112 | label |  |  |  |
| landed · pays %s | UI/Driver/Rows.lua:112 | format | s |  |  |
| paid | UI/Driver/Rows.lua:114 | label |  |  |  |
| paid, left | UI/Driver/Rows.lua:114 | label |  |  |  |
| done | UI/Driver/Rows.lua:116 | label |  |  |  |
| added by you | UI/Driver/Rows.lua:119 (+1) | label |  |  |  |
| in chat | UI/Driver/Rows.lua:119 | label |  |  |  |
| in your group | UI/Driver/Rows.lua:119 (+1) | label |  |  | glossary: group |
| whisper | UI/Driver/Rows.lua:119 | label |  |  | glossary: whisper |
| Booked through the Wuber app. | UI/Driver/Rows.lua:150 | sentence |  |  |  |
| Passphrase: %s (the rider sees the same words). | UI/Driver/Rows.lua:152 | format | s |  | glossary: rider |
| Summoned at %s. | UI/Driver/Rows.lua:154 | format | s |  |  |
| %s has no Wuber, so nobody sees the trade: ask %s if they paid, then Mark as paid. | UI/Driver/Rows.lua:157 | format | s s |  |  |
| Pays %s (the Warlock who summons them). | UI/Driver/Rows.lua:159 | format | s |  | glossary: summon, warlock |
| Click: options. | UI/Driver/Rows.lua:163 (+1) | sentence |  |  |  |
| Click: invite them. | UI/Driver/Rows.lua:165 | sentence |  |  |  |
| Click: summon this one next. | UI/Driver/Rows.lua:167 (+1) | sentence |  |  | glossary: summon |
| Ctrl-click: mark as paid. | UI/Driver/Rows.lua:171 | sentence |  |  |  |
| Right-click: take off the list. | UI/Driver/Rows.lua:172 | sentence |  |  |  |
| Shift-right-click: block (never serve again). | UI/Driver/Rows.lua:173 | sentence |  |  |  |
| Hold, or the Options button: all options. | UI/Driver/Rows.lua:174 (+1) | sentence |  |  |  |
| %s won't be served again. Undo it in Blocked. | UI/Driver/Rows.lua:208 (+1) | format | s |  |  |
| No raincheck for this ride: only a ride paid by trade that failed before %s arrived | UI/Driver/Rows.lua:253 | format | s |  | glossary: ride |
| Couldn't offer a raincheck to %s | UI/Driver/Rows.lua:257 | format | s |  |  |
| Raincheck offered to %s. It counts once they accept. | UI/Driver/Rows.lua:260 | format | s |  |  |
| "Get Wuber" won't be sent | UI/Driver/Rows.lua:273 | sentence |  |  |  |
| Your next big-button click tells %s how to get Wuber | UI/Driver/Rows.lua:274 | format | s |  |  |
| %s is summoned next | UI/Driver/Rows.lua:301 | format | s |  |  |
| %s is off the list | UI/Driver/Rows.lua:304 | format | s |  |  |
| summon again (try %d) | UI/Driver/Rows.lua:337 | format | d |  | glossary: summon |
| asked for a summon | UI/Driver/Rows.lua:338 (+1) | label |  |  | glossary: summon |
| Right-click: take off the list (nothing is said). | UI/Driver/Rows.lua:350 | sentence |  |  |  |
| Options | UI/Driver/Rows.lua:363 (+2) | label |  |  |  |
| Everything you can do for %s. | UI/Driver/Rows.lua:417 | format | s |  |  |
| Rider | UI/Driver/Rows.lua:460 (+4) | label |  |  | glossary: rider |
| %d ride with you | UI/Driver/Rows.lua:690 (+1) | plural | d |  | glossary: ride |
| %d rides with you | UI/Driver/Rows.lua:690 (+1) | plural | d |  | glossary: ride |
| %s ride with you | UI/Driver/Rows.lua:695 | format | s |  | glossary: ride |
| %s asked without the app. Tap: your next big-button click whispers them how to get Wuber (edit it in Messages). At most once a day per rider. | UI/Driver/Rows.lua:716 | format | s |  | glossary: rider, whisper |
| Queued: your next big-button click whispers %s how to get Wuber. Tap again to cancel. | UI/Driver/Rows.lua:717 | format | s |  | glossary: whisper |
| Invite to Wuber | UI/Driver/Rows.lua:734 (+4) | label |  |  |  |
| Next click sends | UI/Driver/Rows.lua:734 (+3) | label |  |  |  |
| whispered you | UI/Driver/Rows.lua:835 | label |  |  |  |
| asked for %s · %s | UI/Driver/Rows.lua:850 | format | s s |  |  |
| asked for %s | UI/Driver/Rows.lua:851 | format | s |  |  |
| Soul Shards | UI/Driver/Build.lua:105 | label |  |  | glossary: soul shard |
| No charge for your raid | UI/Driver/Build.lua:151 | label |  |  | glossary: raid |
| Price and place | UI/Driver/Build.lua:151 (+1) | label |  |  |  |
| Raid summons cost nothing and are only for your own raid. Click to pick which Warlocks summon. | UI/Driver/Build.lua:152 | sentence |  |  | glossary: raid, summon, warlock |
| Your fare and where you summon riders to. Click to change them, or the name riders see. | UI/Driver/Build.lua:153 | sentence |  |  | glossary: fare, rider, summon |
| Summoned tonight | UI/Driver/Build.lua:168 | label |  |  |  |
| Today | UI/Driver/Build.lua:168 (+3) | label |  |  |  |
| Raiders your Warlocks summoned in the last six hours. Click for your earnings from selling. | UI/Driver/Build.lua:169 | sentence |  |  | glossary: warlock |
| Gold and (rides) since midnight. Click for your earnings: which hours pay best. | UI/Driver/Build.lua:170 | sentence |  |  | glossary: ride |
| today (%s) | UI/Driver/Build.lua:238 (+1) | format | s |  |  |
| Its words always say what your next click does: summon, accept the gold, thank. Bind a key to it in Settings. | UI/Driver/Build.lua:456 (+1) | sentence |  |  | glossary: summon |
| Skip | UI/Driver/Build.lua:502 (+1) | label |  |  |  |
| %s is skipped | UI/Driver/Build.lua:517 | format | s |  |  |
| %s is skipped and blocked | UI/Driver/Build.lua:517 | format | s |  |  |
| this rider | UI/Driver/Build.lua:523 | label |  |  | glossary: rider |
| Skip %s: off the list, nothing is said. Shift-click: skip and block. | UI/Driver/Build.lua:524 | format | s |  |  |
| button: Open | UI/Driver/Build.lua:596 (+5) | context |  |  |  |
| Opening works after the fight | UI/Driver/Build.lua:599 | sentence |  |  |  |
| Starting works after the fight | UI/Driver/Build.lua:599 | sentence |  |  |  |
| Start | UI/Driver/Build.lua:609 (+4) | label |  |  |  |
| Stop | UI/Driver/Build.lua:609 (+4) | label |  |  |  |
| Stop raid summons. Nobody new is queued; your Warlocks' buttons go quiet. | UI/Driver/Build.lua:613 | sentence |  |  | glossary: raid, summon, warlock |
| Start raid summons: raiders who type 123 (or summ) in raid chat, or ask in Wuber, are queued and your Warlocks summon them one by one. No charge, no adverts, no invites. | UI/Driver/Build.lua:614 | sentence |  |  | glossary: raid, summon, warlock |
| Stop taking riders. If riders are still with you, Wuber asks first. You vanish from the map. | UI/Driver/Build.lua:616 | sentence |  |  | glossary: rider |
| Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask. | UI/Driver/Build.lua:619 | sentence |  |  | glossary: rider, whisper |
| This click also posts one advert line in public chat (Settings: Post an advert when I go online). | UI/Driver/Build.lua:620 | sentence |  |  |  |
| Pause | UI/Driver/Build.lua:623 (+7) | label |  |  |  |
| Resume | UI/Driver/Build.lua:629 (+5) | label |  |  |  |
| Summon raiders again. | UI/Driver/Build.lua:631 | sentence |  |  | glossary: summon |
| A short break: raiders can still ask and stay in the queue, but nobody is summoned until you resume. | UI/Driver/Build.lua:632 | sentence |  |  |  |
| Start inviting new riders again. | UI/Driver/Build.lua:634 | sentence |  |  | glossary: rider |
| A short break: no new invites. Riders already in your group are still summoned and paid. | UI/Driver/Build.lua:635 | sentence |  |  | glossary: group, rider |
| Warlocks | UI/Driver/Build.lua:639 (+3) | label |  |  | glossary: warlock |
| Pick which Warlocks in your raid summon, and in what order. Each one with Wuber gets a card to say yes. | UI/Driver/Build.lua:642 | sentence |  |  | glossary: raid, summon, warlock |
| Open first, then advertise | UI/Driver/Build.lua:651 | sentence |  |  |  |
| Posts one line in public chat, always starting [Wuber], so riders find you and get the addon. | UI/Driver/Build.lua:660 | sentence |  |  | glossary: rider |
| Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you. | UI/Driver/Build.lua:662 | sentence |  |  |  |
| At most once every 15 minutes, never in combat, only when you click. Change the line in Messages. | UI/Driver/Build.lua:663 | sentence |  |  |  |
| Ready to drive? | UI/Driver/Build.lua:721 (+1) | sentence |  |  |  |
| Riders | UI/Driver/Build.lua:728 (+1) | label |  |  | glossary: rider |
| Tip: hold a name (or tap its Options button) for more. | UI/Driver/Build.lua:750 | sentence |  |  | glossary: tip |
| A Warlock in your crew: summons and clicks. | UI/Driver/Build.lua:795 | sentence |  |  | glossary: crew, summon, warlock |
| A helper in your crew: clicks the portal. | UI/Driver/Build.lua:795 | sentence |  |  | glossary: crew, portal |
| %d Soul Shard. | UI/Driver/Build.lua:796 | plural | d |  | glossary: soul shard |
| %d Soul Shards. | UI/Driver/Build.lua:796 | plural | d |  | glossary: soul shard |
| Casts the next summon. | UI/Driver/Build.lua:797 | sentence |  |  | glossary: summon |
| Not heard from for a while (no Wuber running, or away). | UI/Driver/Build.lua:798 | sentence |  |  |  |
| Doesn't have Wuber: never treated as a rider. | UI/Driver/Build.lua:799 | sentence |  |  | glossary: rider |
| This shift: %s. | UI/Driver/Build.lua:803 | format | s |  |  |
| Click: your crew. | UI/Driver/Build.lua:804 | sentence |  |  | glossary: crew |
| Who summons and clicks with you. Add friends or your own other characters. | UI/Driver/Build.lua:812 | sentence |  |  | glossary: summon |
| Messages | UI/Driver/Build.lua:813 (+3) | label |  |  |  |
| What Wuber whispers to riders (greeting, price, thanks...). Change any of them. | UI/Driver/Build.lua:813 | sentence |  |  | glossary: rider, whisper |
| My advert line | UI/Driver/Build.lua:815 (+1) | label |  |  |  |
| The public line the Advertise button posts. Change its words here. | UI/Driver/Build.lua:815 | sentence |  |  |  |
| Blocked | UI/Driver/Build.lua:816 (+3) | label |  |  |  |
| Players you won't serve, and why. Unblock anyone here. | UI/Driver/Build.lua:816 | sentence |  |  |  |
| Earnings | UI/Driver/Build.lua:817 (+1) | label |  |  |  |
| Rides, gold and which hours of the day pay best. | UI/Driver/Build.lua:817 | sentence |  |  | glossary: ride |
| Customers | UI/Driver/Build.lua:819 (+1) | label |  |  |  |
| Everyone who rode with you: your notes, gifts and their rides. Search by name. | UI/Driver/Build.lua:819 | sentence |  |  | glossary: ride |
| Your business | UI/Driver/Build.lua:832 | label |  |  |  |
| Raid summons aren't ready in this Wuber yet | UI/Driver/Build.lua:875 | sentence |  |  | glossary: raid, summon |
| Couldn't switch | UI/Driver/Build.lua:880 | label |  |  |  |
| Paying riders from anywhere: they find you on the map and in chat, and pay the Warlock who summons them. | UI/Driver/Build.lua:952 | sentence |  |  | glossary: rider, summon, warlock |
| Sell summons | UI/Driver/Build.lua:952 | label |  |  | glossary: summon |
| Summons at no charge for your own raid: raiders type 123 in raid chat and your Warlocks bring them to where they stand. | UI/Driver/Build.lua:953 | sentence |  |  | glossary: raid, summon, warlock |
| Sell summons with Wuber | UI/Driver/Build.lua:1000 | label |  |  | glossary: summon |
| Riders find you on the map and in chat. Wuber invites them, whispers and reads the trade: you press one big button. | UI/Driver/Build.lua:1001 | sentence |  |  | glossary: rider, whisper |
| Drive with friends or multibox | UI/Driver/Build.lua:1002 | sentence |  |  |  |
| Nothing goes in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off) | UI/Driver/Build.lua:1002 | sentence |  |  | glossary: rider |
| You set your own price (50s or more) | UI/Driver/Build.lua:1002 | sentence |  |  |  |
| Run a summoning service | UI/Driver/Build.lua:1005 | label |  |  |  |
| Any class can run it: a Warlock friend or your own Warlock casts, you invite riders, set the price and press one big button. | UI/Driver/Build.lua:1006 | sentence |  |  | glossary: rider, warlock |
| A Warlock friend or your own Warlock summons | UI/Driver/Build.lua:1007 | sentence |  |  | glossary: summon, warlock |
| Raid summons at no charge for your own raid too | UI/Driver/Build.lua:1007 | sentence |  |  | glossary: raid, summon |
| Riders pay the Warlock who summons them | UI/Driver/Build.lua:1007 | sentence |  |  | glossary: rider, summon, warlock |
| Set up driving | UI/Driver/Build.lua:1031 (+2) | label |  |  |  |
| Three short steps: who summons with you, your crew, then a quick check. No commands to type. | UI/Driver/Build.lua:1034 | sentence |  |  | glossary: crew, summon |
| Three short steps: whose Warlock summons, your crew, then who casts. No commands to type. | UI/Driver/Build.lua:1035 | sentence |  |  | glossary: crew, summon, warlock |
| Just open the console | UI/Driver/Build.lua:1037 (+2) | label |  |  |  |
| When a Warlock adds you to their crew, a card asks you to say yes | UI/Driver/Build.lua:1042 | sentence |  |  | glossary: crew, warlock |
| Just help a friend's summons | UI/Driver/Build.lua:1049 (+1) | sentence |  |  | glossary: summon |
| Skip the setup. Open needs two others in your group: set up your crew any time from Crew. | UI/Driver/Build.lua:1050 | sentence |  |  | glossary: crew, group |
| Any class can click a Warlock's portal. When a friend adds you to their crew, a card asks you to say yes; then Wuber calls you when it's time to click. | UI/Driver/Build.lua:1051 | sentence |  |  | glossary: crew, portal, warlock |
| Wuber requests | UI/Driver/Build.lua:1092 | label |  |  |  |
| No Wuber requests yet | UI/Driver/Build.lua:1094 | label |  |  |  |
| Open | UI/Driver/Draw.lua:53 (+1) | label |  |  | a driver's status: open for bookings (adjective, not the verb) |
| Running | UI/Driver/Draw.lua:55 | label |  |  |  |
| Stopped | UI/Driver/Draw.lua:55 | label |  |  |  |
|  Each summon uses one. | UI/Driver/Draw.lua:95 | sentence |  |  | glossary: summon |
| Soul Shards: your summoners %s (%s). | UI/Driver/Draw.lua:102 | format | s s |  | glossary: soul shard |
| Soul Shards: your summoners %s. | UI/Driver/Draw.lua:104 | format | s |  | glossary: soul shard |
| Soul Shards: you %s · crew %s (%s). | UI/Driver/Draw.lua:113 | format | s s s |  | glossary: crew, soul shard |
| Soul Shards: you %s. | UI/Driver/Draw.lua:115 | format | s |  | glossary: soul shard |
| Soul Shards: not known yet. | UI/Driver/Draw.lua:119 | sentence |  |  | glossary: soul shard |
| %s's crew | UI/Driver/Draw.lua:181 | format | s |  | glossary: crew |
| Your captain | UI/Driver/Draw.lua:181 | label |  |  |  |
| No charge | UI/Driver/Draw.lua:186 | label |  |  |  |
| summoned tonight | UI/Driver/Draw.lua:189 | label |  |  |  |
| %2$s to %1$d place | UI/Driver/Draw.lua:196 | plural | 2$s 1$d |  |  |
| %2$s to %1$d places | UI/Driver/Draw.lua:196 | plural | 2$s 1$d |  |  |
| %s to %s | UI/Driver/Draw.lua:196 (+1) | format | s s |  |  |
| no Wuber | UI/Driver/Draw.lua:349 (+3) | label |  |  |  |
| Ready to summon? | UI/Driver/Draw.lua:361 | sentence |  |  | glossary: summon |
| Pick who summons: tap Warlocks | UI/Driver/Draw.lua:380 | sentence |  |  | glossary: summon, warlock |
| Pick the Warlock (a friend or your own) who casts the summons. | UI/Driver/Draw.lua:383 | sentence |  |  | glossary: summon, warlock |
| Your crew isn't set up yet | UI/Driver/Draw.lua:393 | sentence |  |  | glossary: crew |
| Fix | UI/Driver/Draw.lua:412 (+1) | label |  |  |  |
| Puts this right in one click. | UI/Driver/Draw.lua:423 | sentence |  |  |  |
| Ready to drive | UI/Driver/Draw.lua:425 (+2) | label |  |  |  |
| Ready to summon | UI/Driver/Draw.lua:425 | label |  |  | glossary: summon |
| Left after the summon | UI/Driver/Draw.lua:472 | label |  |  | glossary: summon |
| Block | UI/Driver/Draw.lua:488 (+7) | label |  |  |  |
| Won't be served again. Undo it in Blocked. | UI/Driver/Draw.lua:497 (+1) | sentence |  |  |  |
| Dismiss | UI/Driver/Draw.lua:498 (+5) | label |  |  |  |
| Hide this card without blocking. | UI/Driver/Draw.lua:505 (+1) | sentence |  |  |  |
| left after the summon, unpaid · owes %s | UI/Driver/Draw.lua:510 | format | s |  | glossary: summon |
| Hopped with a scroll | UI/Driver/Draw.lua:532 | label |  |  |  |
| Hopped with a scroll · Ask hop fee (%s) by trade | UI/Driver/Draw.lua:533 | format | s |  |  |
| Cast Scroll of Liminal Passage during a summon | UI/Driver/Draw.lua:540 | sentence |  |  | glossary: summon |
| Scroll abuse blocked | UI/Driver/Draw.lua:542 | label |  |  |  |
| %s · Mage (Auto-kicked & blocked) | UI/Driver/Draw.lua:543 | format | s |  | glossary: mage |
| Scroll cast detected | UI/Driver/Draw.lua:547 | label |  |  |  |
| %s · Mage is casting Scroll of Liminal Passage | UI/Driver/Draw.lua:548 | format | s |  | glossary: mage |
| Booked for a summon, not a scroll hop. | UI/Driver/Draw.lua:549 | sentence |  |  | glossary: summon |
| Arrived early (warn only) | UI/Driver/Draw.lua:552 | sentence |  |  |  |
| This Mage arrived without a summon (could be a flight or city portal). | UI/Driver/Draw.lua:553 | sentence |  |  | glossary: mage, portal, summon |
| not the group's leader | UI/Driver/Draw.lua:597 | label |  |  | glossary: group |
| Ask hop fee (%s) by trade | UI/Driver/Draw.lua:605 | format | s |  |  |
| Kick & Block | UI/Driver/Draw.lua:728 (+1) | label |  |  |  |
| Ask hop fee (%s) | UI/Driver/Draw.lua:735 (+1) | format | s |  |  |
| Unblock | UI/Driver/Draw.lua:737 (+2) | label |  |  |  |
| PvP nearby | UI/Driver/Draw.lua:809 | label |  |  |  |
| Your crew fought enemy players %d min ago. | UI/Driver/Draw.lua:812 | format | d |  | glossary: crew |
| Your crew fought enemy players a few minutes ago. | UI/Driver/Draw.lua:812 | sentence |  |  | glossary: crew |
| Riders booking you see a warning that they may land in a fight. It clears after 5 quiet minutes. | UI/Driver/Draw.lua:813 | sentence |  |  | glossary: rider |
| Wuber only sees enemy players whose nameplates show. | UI/Driver/Draw.lua:814 | sentence |  |  |  |
| An enemy player who can attack you showed near your summon spot. | UI/Driver/Draw.lua:816 | sentence |  |  | glossary: summon |
| Riders booking you see a warning. Wuber can't see players without nameplates, and never stops a booking for it. | UI/Driver/Draw.lua:817 | sentence |  |  | glossary: rider |
| PvP nearby · riders are warned | UI/Driver/Draw.lua:821 | sentence |  |  | glossary: rider |
| All places | UI/Driver/Draw.lua:844 | label |  |  |  |
| Show the riders for every place your crew summons to. | UI/Driver/Draw.lua:845 | sentence |  |  | glossary: crew, rider, summon |
| Show only riders summoned at %s (not enough people there to click the portal yet). | UI/Driver/Draw.lua:846 | format | s |  | glossary: portal, rider |
| Show only riders summoned at %s. | UI/Driver/Draw.lua:846 | format | s |  | glossary: rider |
| Keep this window open to summon. The big button is set to show only in Wuber. | UI/Driver/Draw.lua:905 | sentence |  |  | glossary: summon |
| You can close this window. The big button stays on screen and keeps hosting. | UI/Driver/Draw.lua:906 | sentence |  |  |  |
| %d asking | UI/Driver/Draw.lua:977 (+1) | plural | d |  |  |
| %d in progress | UI/Driver/Draw.lua:977 | format | d |  |  |
| Nobody at %s right now | UI/Driver/Draw.lua:1014 | format | s |  |  |
| Tap All to see every rider | UI/Driver/Draw.lua:1015 | sentence |  |  | glossary: rider |
| You're closed | UI/Driver/Draw.lua:1017 | label |  |  |  |
| Riders who ask show up here | UI/Driver/Draw.lua:1018 | sentence |  |  | glossary: rider |
| No new invites until you resume | UI/Driver/Draw.lua:1021 | sentence |  |  |  |
| Waiting for riders | UI/Driver/Draw.lua:1023 | label |  |  | glossary: rider |
| Whisper word: %s · or the Wuber app | UI/Driver/Draw.lua:1024 | format | s |  | glossary: whisper |
| +%d more | UI/Driver/Draw.lua:1118 (+3) | format | d |  |  |
| Taking turns | UI/Driver/Draw.lua:1191 (+2) | label |  |  |  |
| Your summoners cast one after another: the star on a chip shows whose turn is next. | UI/Driver/Draw.lua:1193 | sentence |  |  |  |
| Me | UI/Driver/Draw.lua:1261 (+3) | label |  |  |  |
| %d shard in the team | UI/Driver/Draw.lua:1264 | plural | d |  |  |
| %d shards in the team | UI/Driver/Draw.lua:1264 | plural | d |  |  |
| Tip: join the Wuber community for more visibility | UI/Driver/Draw.lua:1299 | sentence |  |  | glossary: tip |
| The Wuber community's member list (Guild & Communities, J) helps riders on other realm copies find you.  | UI/Driver/Draw.lua:1301 | sentence |  |  | glossary: rider |
| Wuber community | UI/Driver/Draw.lua:1301 (+1) | label |  |  |  |
| Ask the founder's team for an invitation. Wuber adds no channel and nothing shows in your chat. | UI/Driver/Draw.lua:1302 | sentence |  |  |  |
| Join the Wuber community | UI/Driver/Draw.lua:1324 | label |  |  |  |
| Join | UI/Driver/Draw.lua:1329 (+1) | label |  |  |  |
| Accepts the invitation to the Wuber community. Its member list helps riders find you across realms. | UI/Driver/Draw.lua:1337 | sentence |  |  | glossary: rider |
| The community's member list helps riders on other realm copies find you (Guild & Communities, J). No channel, nothing in your chat. | UI/Driver/Draw.lua:1339 | sentence |  |  | glossary: rider |
| Its member list helps riders find you across realms. | UI/Driver/Draw.lua:1345 | sentence |  |  | glossary: rider |
| Open Guild & Communities (J) to accept | UI/Driver/Draw.lua:1345 | sentence |  |  |  |
| Blocked (%d) | UI/Driver/Draw.lua:1416 | format | d |  |  |
| Left before the summon | UI/Driver/Draw.lua:1476 | label |  |  | glossary: summon |
| declined the invite before the summon | UI/Driver/Draw.lua:1516 | sentence |  |  | glossary: summon |
| left the group before the summon | UI/Driver/Draw.lua:1516 | sentence |  |  | glossary: group, summon |
| Your old addon is driving | UI/Driver/Draw.lua:1584 | sentence |  |  |  |
| Your old addon answers Wuber requests until you switch it off. | UI/Driver/Draw.lua:1585 | sentence |  |  |  |
| Driving with %s | UI/Driver/Draw.lua:1588 | format | s |  |  |
| %s answers your Wuber requests. Use its window to drive. | UI/Driver/Draw.lua:1589 | format | s |  |  |
| Couldn't add %s | UI/Driver/Raid.lua:110 | format | s |  |  |
| Queue %s | UI/Driver/Raid.lua:116 | format | s |  |  |
| Adds them to the summon queue by hand. Only for someone who asked (in voice, say): nobody is queued who didn't ask. | UI/Driver/Raid.lua:117 | sentence |  |  | glossary: summon |
| Raid member | UI/Driver/Raid.lua:119 | label |  |  | glossary: raid |
| In your raid but not where your summoners stand (in %s). Tap + to queue them. | UI/Driver/Raid.lua:120 | format | s |  | glossary: raid |
| In your raid but not where your summoners stand. Tap + to queue them. | UI/Driver/Raid.lua:121 | sentence |  |  | glossary: raid |
| Summoners | UI/Driver/Raid.lua:131 (+1) | label |  |  |  |
| Change | UI/Driver/Raid.lua:132 (+1) | label |  |  |  |
| Change summoners | UI/Driver/Raid.lua:136 (+1) | label |  |  |  |
| Tick the Warlocks in your raid who summon, and set who casts first. | UI/Driver/Raid.lua:136 (+1) | sentence |  |  | glossary: raid, summon, warlock |
| Nobody summons yet: tap Warlocks to pick who summons | UI/Driver/Raid.lua:139 (+1) | sentence |  |  | glossary: summon, warlock |
| Raiders | UI/Driver/Raid.lua:142 | label |  |  |  |
| Not here | UI/Driver/Raid.lua:175 | label |  |  |  |
| Raid members who aren't where your summoners stand. Open the list to queue someone by hand (only if they asked). | UI/Driver/Raid.lua:175 | sentence |  |  | glossary: raid |
| +%d more below | UI/Driver/Raid.lua:254 | format | d |  |  |
| %s below | UI/Driver/Raid.lua:257 | format | s |  |  |
| More below | UI/Driver/Raid.lua:290 | label |  |  |  |
| The raid page goes on below. Tap to scroll down, or use the mouse wheel. | UI/Driver/Raid.lua:290 | sentence |  |  | glossary: raid |
| Join a raid to see who isn't here | UI/Driver/Raid.lua:345 | sentence |  |  | glossary: raid |
| Nobody to wait for | UI/Driver/Raid.lua:346 | label |  |  |  |
| Everyone in your raid is here | UI/Driver/Raid.lua:347 | sentence |  |  | glossary: raid |
| %d waiting | UI/Driver/Raid.lua:389 (+1) | plural | d |  |  |
| Raid summons are stopped | UI/Driver/Raid.lua:421 (+1) | label |  |  | glossary: raid, summon |
| Press Start, then raiders type 123 in raid chat | UI/Driver/Raid.lua:422 | sentence |  |  | glossary: raid |
| Your raid leader starts them | UI/Driver/Raid.lua:422 | sentence |  |  | glossary: raid |
| Nobody waiting | UI/Driver/Raid.lua:424 | label |  |  |  |
| Raiders type 123 in raid chat, or tap Request a summon | UI/Driver/Raid.lua:425 | sentence |  |  | glossary: raid, summon |
| Not here (%d) | UI/Driver/Raid.lua:444 (+2) | format | d |  |  |
| Summoned tonight: %s | UI/Driver/Raid.lua:485 | format | s |  |  |
| Raiders (%d) | UI/Driver/Raid.lua:553 | format | d |  |  |
| click: summon next | UI/Driver/Raid.lua:554 | label |  |  | glossary: summon |
| Nobody waiting: raiders type 123 in raid chat | UI/Driver/Raid.lua:577 | sentence |  |  | glossary: raid |
| no frame | UI/Driver/Console.lua:149 (+1) | label |  |  |  |
| Clicks the portal. | UI/Driver/Console.lua:340 | sentence |  |  | glossary: portal |
| Summons and clicks. | UI/Driver/Console.lua:340 | sentence |  |  | glossary: summon |
|  No Wuber: nobody sees their Soul Shards. | UI/Driver/Console.lua:341 | sentence |  |  | glossary: soul shard |
|  Casts the next summon. | UI/Driver/Console.lua:342 | sentence |  |  | glossary: summon |
|  Not heard from for a while. | UI/Driver/Console.lua:343 | sentence |  |  |  |
| \nThis shift: %s.\nClick: your crew. | UI/Driver/Console.lua:344 | format | s |  | glossary: crew |
| no clicks yet | UI/Driver/Console.lua:344 (+1) | label |  |  |  |
| Today's takings | UI/Driver/Console.lua:420 (+1) | label |  |  |  |
| What this character was paid since midnight. Earnings has the rest. | UI/Driver/Console.lua:425 | sentence |  |  |  |
| Auto-invites | UI/Driver/Console.lua:440 | label |  |  |  |
| Invites Wuber sent by itself after a clear request, and how many of them you marked as wrong. | UI/Driver/Console.lua:440 | sentence |  |  |  |
| Your title | UI/Driver/Console.lua:453 | label |  |  |  |
| Verified summons count once a rider who asked through Wuber arrives by your summon: once per rider a day, never your crew. | UI/Driver/Console.lua:454 | sentence |  |  | glossary: crew, rider, summon |
|  The next title comes at %s. | UI/Driver/Console.lua:455 | format | s |  |  |
| Today's takings · %s | UI/Driver/Console.lua:523 | format | s |  |  |
| Your summons: %s | UI/Driver/Console.lua:534 | format | s |  | glossary: summon |
| Request to arrival, averaged over your last %d counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: %s. | UI/Driver/Console.lua:535 | format | d s |  | glossary: summon |
| Your summons | UI/Driver/Console.lua:536 | label |  |  | glossary: summon |
| %d summon | UI/Driver/Console.lua:567 | plural | d |  | glossary: summon |
| %d summons | UI/Driver/Console.lua:567 | plural | d |  | glossary: summon |
| %d to %s | UI/Driver/Console.lua:571 | format | d s |  |  |
| Open a few hours to find your best ones | UI/Driver/Console.lua:614 (+1) | sentence |  |  |  |
| Top window: %02d:00–%02d:00 | UI/Driver/Console.lua:614 (+1) | format | d d |  |  |
| Hide the driver window. | UI/Driver/Console.lua:779 | sentence |  |  | glossary: driver |
| Wuber Drive | UI/Driver/Console.lua:782 | label |  |  |  |
| Back to your driver console. | UI/Driver/Screens.lua:160 | sentence |  |  | glossary: driver |
| Just me | UI/Driver/Wizard.lua:38 (+1) | label |  |  |  |
| You need two others in your group to click. | UI/Driver/Wizard.lua:39 | sentence |  |  | glossary: group |
| You need two others in your group to click the portal before you can open. | UI/Driver/Wizard.lua:40 (+1) | sentence |  |  | glossary: group, portal |
| My friends help | UI/Driver/Wizard.lua:41 | label |  |  |  |
| They click the portal. Warlocks can summon too. | UI/Driver/Wizard.lua:42 | sentence |  |  | glossary: portal, summon, warlock |
| Friends in your group click the portal (any class). Warlock friends can summon too. | UI/Driver/Wizard.lua:43 | sentence |  |  | glossary: group, portal, summon, warlock |
| My other characters | UI/Driver/Wizard.lua:44 | label |  |  |  |
| Each window says yes once. | UI/Driver/Wizard.lua:45 (+1) | sentence |  |  |  |
| You multibox. Your other windows summon and click; each says yes once. | UI/Driver/Wizard.lua:46 | sentence |  |  | glossary: summon |
| You need a Warlock to cast: pick one in the next step. | UI/Driver/Wizard.lua:52 | sentence |  |  | glossary: warlock |
| A Warlock friend | UI/Driver/Wizard.lua:53 | label |  |  | glossary: warlock |
| You invite and take the gold. | UI/Driver/Wizard.lua:54 | sentence |  |  |  |
| A Warlock friend in your group casts. You invite, set the price and look after riders. | UI/Driver/Wizard.lua:55 | sentence |  |  | glossary: group, rider, warlock |
| My other account | UI/Driver/Wizard.lua:56 | label |  |  |  |
| Your own Warlock in another window casts; each window says yes once. | UI/Driver/Wizard.lua:58 | sentence |  |  | glossary: warlock |
| Clicks the portal | UI/Driver/Wizard.lua:67 | label |  |  | glossary: portal |
| Summons and clicks | UI/Driver/Wizard.lua:67 | label |  |  | glossary: summon |
| %s doesn't have Wuber: added as a helper without it | UI/Driver/Wizard.lua:98 | format | s |  |  |
| %s joined | UI/Driver/Wizard.lua:99 (+1) | format | s |  |  |
| %s said no | UI/Driver/Wizard.lua:105 | format | s |  |  |
| No answer: %s may not have Wuber | UI/Driver/Wizard.lua:106 | format | s |  |  |
| Waiting for %s to tap Yes | UI/Driver/Wizard.lua:108 | format | s |  |  |
| In my crew | UI/Driver/Wizard.lua:132 | label |  |  | glossary: crew |
| On: this person gets a crew offer when you tap Send offers. They must tap Yes on their side. | UI/Driver/Wizard.lua:132 | sentence |  |  | glossary: crew |
| Add | UI/Driver/Wizard.lua:133 (+4) | label |  |  |  |
| Add anyway | UI/Driver/Wizard.lua:158 (+3) | label |  |  |  |
| Ask again | UI/Driver/Wizard.lua:158 (+1) | label |  |  |  |
| Remove | UI/Driver/Wizard.lua:158 (+2) | label |  |  |  |
| A Warlock: summons and clicks the portal. | UI/Driver/Wizard.lua:184 | sentence |  |  | glossary: portal, summon, warlock |
| Any other class: clicks the portal. | UI/Driver/Wizard.lua:184 | sentence |  |  | glossary: portal |
| Type a name first | UI/Driver/Wizard.lua:218 | label |  |  |  |
| That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm. | UI/Driver/Wizard.lua:220 (+1) | sentence |  |  |  |
| Name or Name-Realm | UI/Driver/Wizard.lua:231 | label |  |  |  |
| Add by name | UI/Driver/Wizard.lua:237 (+1) | label |  |  |  |
| Sends a crew offer to this player. They tap Yes in their Wuber. Someone without Wuber can be added anyway as a helper. | UI/Driver/Wizard.lua:237 | sentence |  |  | glossary: crew |
| A player who isn't in your group yet: type their name (with -Realm if they're on another realm). | UI/Driver/Wizard.lua:238 | sentence |  |  | glossary: group |
| Crew offer sent to %s | UI/Driver/Wizard.lua:245 | format | s |  | glossary: crew |
| Only your crew's captain can add people | UI/Driver/Wizard.lua:249 | sentence |  |  | glossary: crew |
| Couldn't send the offer to %s | UI/Driver/Wizard.lua:251 | format | s |  |  |
| Who summons with you? | UI/Driver/Wizard.lua:261 (+1) | sentence |  |  | glossary: summon |
| You and two who click the portal. You can change this later. | UI/Driver/Wizard.lua:265 (+1) | sentence |  |  | glossary: portal |
| Pick another one | UI/Driver/Wizard.lua:287 | label |  |  |  |
| Who casts? | UI/Driver/Wizard.lua:303 | sentence |  |  |  |
| One Warlock casts. Two more click the portal. | UI/Driver/Wizard.lua:305 | sentence |  |  | glossary: portal, warlock |
| Pick your crew | UI/Driver/Wizard.lua:333 | label |  |  | glossary: crew |
| Send offers | UI/Driver/Wizard.lua:350 (+2) | label |  |  |  |
| Pick someone first, or add a name | UI/Driver/Wizard.lua:369 | sentence |  |  |  |
| Each person you picked gets one card: "Join your summoning crew?" They tap Yes or No thanks. Nobody joins without their own click. | UI/Driver/Wizard.lua:373 | sentence |  |  | glossary: crew |
| Your other characters in this group. Each window shows a card: tap Yes there once. | UI/Driver/Wizard.lua:405 | sentence |  |  | glossary: group |
| People in your group now. Warlocks summon and click; anyone else clicks the portal. | UI/Driver/Wizard.lua:406 | sentence |  |  | glossary: group, portal, summon, warlock |
| %s added as a helper (without Wuber) | UI/Driver/Wizard.lua:420 (+1) | format | s |  |  |
| Crew is full (%d players) | UI/Driver/Wizard.lua:422 (+2) | format | d |  | glossary: crew |
| Trusts them on this window only: they're never treated as a rider. They don't get the portal call. | UI/Driver/Wizard.lua:428 | sentence |  |  | glossary: portal, rider |
| Nobody in your group yet. Invite your other characters, then they show here. | UI/Driver/Wizard.lua:437 | sentence |  |  | glossary: group |
| Nobody in your group yet. Invite your friends, then they show here. Or add a name below. | UI/Driver/Wizard.lua:438 | sentence |  |  | glossary: group |
| Send offers again | UI/Driver/Wizard.lua:447 | label |  |  |  |
| caster toggle: Summons | UI/Driver/Wizard.lua:541 | context |  |  | glossary: summon |
| On: you cast summons too (first in the list = the main caster). | UI/Driver/Wizard.lua:542 | sentence |  |  | glossary: summon |
| On: this Warlock casts summons. The first in the list casts; when they can't (no shard, away), the next one does. | UI/Driver/Wizard.lua:543 | sentence |  |  | glossary: summon, warlock |
| Earlier | UI/Driver/Wizard.lua:548 | label |  |  |  |
| Move up the order: the first one casts first. | UI/Driver/Wizard.lua:548 | sentence |  |  |  |
| Later | UI/Driver/Wizard.lua:552 (+2) | label |  |  |  |
| Move down the order: casts only when the ones above can't. | UI/Driver/Wizard.lua:552 | sentence |  |  |  |
| Warlock | UI/Driver/Wizard.lua:554 (+1) | label |  |  | glossary: warlock |
| Who summons? | UI/Driver/Wizard.lua:561 | sentence |  |  | glossary: summon |
| Tick the Warlocks who cast. The first one is the main caster; when they can't, the next one does. | UI/Driver/Wizard.lua:564 | sentence |  |  | glossary: warlock |
| Whoever clicks first | UI/Driver/Wizard.lua:583 (+1) | label |  |  |  |
| On: no main caster. Any ticked Warlock casts when they click their big button first. Click again for the order above. | UI/Driver/Wizard.lua:602 | sentence |  |  | glossary: warlock |
| I have a second account to alert | UI/Driver/Wizard.lua:618 | sentence |  |  |  |
| A character on another account that flashes and beeps when one of your windows needs a click. Set it in Settings. | UI/Driver/Wizard.lua:623 | sentence |  |  |  |
| You (%s) | UI/Driver/Wizard.lua:668 (+1) | format | s |  |  |
| casts %s | UI/Driver/Wizard.lua:670 | format | s |  |  |
| casts second | UI/Driver/Wizard.lua:670 | label |  |  |  |
| casts third | UI/Driver/Wizard.lua:670 | label |  |  |  |
| main caster | UI/Driver/Wizard.lua:670 | label |  |  |  |
| not heard lately | UI/Driver/Wizard.lua:673 (+1) | label |  |  |  |
| Tick to summon | UI/Driver/Wizard.lua:676 | label |  |  | glossary: summon |
| A Warlock with Wuber: their big button casts when it's their turn. | UI/Driver/Wizard.lua:686 | sentence |  |  | glossary: warlock |
| A Warlock without Wuber: when it's their turn, your big button asks them in party chat to summon the rider. | UI/Driver/Wizard.lua:687 | sentence |  |  | glossary: party, rider, summon, warlock |
| No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here. | UI/Driver/Wizard.lua:697 | sentence |  |  | glossary: crew, warlock |
| Tick at least one Warlock: someone has to cast. | UI/Driver/Wizard.lua:698 | sentence |  |  | glossary: warlock |
| %s Fix it on your console's Ready card. | UI/Driver/Wizard.lua:732 | format | s |  |  |
| Skip for now | UI/Driver/Wizard.lua:771 (+1) | label |  |  |  |
| Skip this. You can set it up later on the Drive tab. | UI/Driver/Wizard.lua:775 | sentence |  |  |  |
| Pick one of the three first | UI/Driver/Wizard.lua:818 | sentence |  |  |  |
| You're set up. Press Open when you're ready. | UI/Driver/Wizard.lua:830 | sentence |  |  |  |
| Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose. | UI/Driver/Wizard.lua:836 | sentence |  |  | glossary: summon |
| Finish the setup and go back to your console. Press Open there to take riders. | UI/Driver/Wizard.lua:837 | sentence |  |  | glossary: rider |
| The next step. | UI/Driver/Wizard.lua:839 | sentence |  |  |  |
| No more riders for %s | UI/Driver/Crew.lua:71 | format | s |  | glossary: rider |
| Summoning at %s again | UI/Driver/Crew.lua:71 | format | s |  |  |
| Summon here | UI/Driver/Crew.lua:76 | label |  |  | glossary: summon |
| On: riders who want %s are summoned there. Off: they're told the places you do summon to. | UI/Driver/Crew.lua:77 | format | s |  | glossary: rider, summon |
| Station | UI/Driver/Crew.lua:80 | label |  |  | glossary: station |
| no summoner | UI/Driver/Crew.lua:88 | label |  |  |  |
| %d helper | UI/Driver/Crew.lua:89 | plural | d |  |  |
| %d helpers | UI/Driver/Crew.lua:89 | plural | d |  |  |
| Stations | UI/Driver/Crew.lua:141 (+1) | label |  |  | glossary: station |
| Your crew's summoners stand in different places. Each Warlock summons riders who want the place they stand in. | UI/Driver/Crew.lua:147 | sentence |  |  | glossary: crew, rider, summon, warlock |
| one price for all | UI/Driver/Crew.lua:151 | label |  |  |  |
|  · off | UI/Driver/Crew.lua:160 | label |  |  |  |
|  · ready | UI/Driver/Crew.lua:160 | label |  |  |  |
|  · riders bring a friend | UI/Driver/Crew.lua:160 | sentence |  |  | glossary: rider |
| A summoner and two more to click the portal are there. | UI/Driver/Crew.lua:164 | sentence |  |  | glossary: portal |
| Fewer than three there: riders are asked to bring a friend to click the portal. | UI/Driver/Crew.lua:165 | sentence |  |  | glossary: portal, rider |
| In your crew | UI/Driver/Crew.lua:186 | label |  |  | glossary: crew |
| %s is out of your crew | UI/Driver/Crew.lua:192 | format | s |  | glossary: crew |
| Takes them out of your crew. They're told, and are treated like anyone else again. | UI/Driver/Crew.lua:195 | sentence |  |  | glossary: crew |
| In your group | UI/Driver/Crew.lua:199 | label |  |  | glossary: group |
| Sends them a crew offer. They tap Yes in their Wuber. No answer? You can add them anyway as a helper. | UI/Driver/Crew.lua:215 | sentence |  |  | glossary: crew |
| Fair split | UI/Driver/Crew.lua:225 (+3) | label |  |  |  |
| By clicks: the Warlocks who cast share their part by casts, everyone else by portal clicks. Equal: everyone who cast or clicked gets the same. Wuber never moves gold: pay your helpers by trade. | UI/Driver/Crew.lua:226 | sentence |  |  | glossary: portal, warlock |
| How the shift's gold is split | UI/Driver/Crew.lua:227 | sentence |  |  |  |
| Shown on the end-of-shift card. | UI/Driver/Crew.lua:227 | sentence |  |  |  |
| By clicks | UI/Driver/Crew.lua:229 | label |  |  |  |
| Casters share their part by casts; the rest by clicks. | UI/Driver/Crew.lua:229 | sentence |  |  |  |
| Equal | UI/Driver/Crew.lua:230 | label |  |  |  |
| Everyone who cast or clicked gets the same. | UI/Driver/Crew.lua:230 | sentence |  |  |  |
| How much of the shift's gold goes to the Warlocks who cast (shared by casts); the rest goes to the clickers. | UI/Driver/Crew.lua:237 | sentence |  |  | glossary: warlock |
| Casters' part | UI/Driver/Crew.lua:239 (+1) | label |  |  |  |
| with the By clicks rule | UI/Driver/Crew.lua:239 | label |  |  |  |
| %d%% | UI/Driver/Crew.lua:242 | format | d |  |  |
| Run the setup again | UI/Driver/Crew.lua:251 (+1) | label |  |  |  |
| The three-step setup: who summons with you, your crew, the caster and a check. | UI/Driver/Crew.lua:254 | sentence |  |  | glossary: crew, summon |
| Leave this crew | UI/Driver/Crew.lua:255 (+2) | label |  |  | glossary: crew |
| Click again to leave | UI/Driver/Crew.lua:259 | label |  |  |  |
| You left the crew | UI/Driver/Crew.lua:265 | label |  |  | glossary: crew |
| You stop helping this captain: no more portal calls, their invites aren't accepted for you. Click twice. | UI/Driver/Crew.lua:268 | sentence |  |  | glossary: portal |
| Your crew. Warlocks cast and click; others click the portal. Each says yes once. | UI/Driver/Crew.lua:273 | sentence |  |  | glossary: crew, portal, warlock |
| You're in %s's crew: you get the call to click the portal, and their invites are accepted for you. | UI/Driver/Crew.lua:274 | format | s |  | glossary: crew, portal |
| captain | UI/Driver/Crew.lua:289 | label |  |  |  |
| not in your group | UI/Driver/Crew.lua:294 | label |  |  | glossary: group |
| offline | UI/Driver/Crew.lua:295 | label |  |  |  |
| Just you | UI/Driver/Crew.lua:316 | label |  |  |  |
| Greeting | UI/Driver/Messages.lua:38 | label |  |  |  |
| when you start their summon | UI/Driver/Messages.lua:38 | sentence |  |  | glossary: summon |
| Price | UI/Driver/Messages.lua:39 | label |  |  |  |
| when someone asks | UI/Driver/Messages.lua:39 | label |  |  |  |
| when someone asks what it costs | UI/Driver/Messages.lua:39 | sentence |  |  |  |
| Offer | UI/Driver/Messages.lua:40 | label |  |  |  |
| to a buyer in public chat | UI/Driver/Messages.lua:40 | sentence |  |  |  |
| to a buyer in public chat, with the invite | UI/Driver/Messages.lua:40 | sentence |  |  |  |
| Welcome, please pay | UI/Driver/Messages.lua:41 | label |  |  |  |
| when they land | UI/Driver/Messages.lua:41 | label |  |  |  |
| Thanks | UI/Driver/Messages.lua:42 | label |  |  |  |
| when they have paid | UI/Driver/Messages.lua:42 | label |  |  |  |
| Thanks for the tip | UI/Driver/Messages.lua:43 | label |  |  | glossary: tip |
| when they pay more than your price | UI/Driver/Messages.lua:43 | sentence |  |  |  |
| Paid too little | UI/Driver/Messages.lua:44 | label |  |  |  |
| when the trade is short | UI/Driver/Messages.lua:44 | label |  |  |  |
| Already in a group | UI/Driver/Messages.lua:45 | label |  |  | glossary: group |
| when they can't be invited | UI/Driver/Messages.lua:45 | sentence |  |  |  |
| to a blocked player who asks | UI/Driver/Messages.lua:46 | sentence |  |  |  |
| Oops, wrong invite | UI/Driver/Messages.lua:48 (+1) | label |  |  |  |
| when you undo a wrong invite | UI/Driver/Messages.lua:48 | sentence |  |  |  |
| in public chat when you click Advertise | UI/Driver/Messages.lua:49 | sentence |  |  |  |
| when we don't know the place | UI/Driver/Messages.lua:51 | sentence |  |  |  |
| Ask a summoner | UI/Driver/Messages.lua:52 | label |  |  |  |
| chat, to a Warlock without Wuber | UI/Driver/Messages.lua:52 | sentence |  |  | glossary: warlock |
| Raid: summon coming | UI/Driver/Messages.lua:53 | label |  |  | glossary: raid, summon |
| whisper to the raider | UI/Driver/Messages.lua:53 | label |  |  | glossary: whisper |
| Raid: click the portal | UI/Driver/Messages.lua:54 | label |  |  | glossary: portal, raid |
| a raid chat line | UI/Driver/Messages.lua:54 | label |  |  | glossary: raid |
| Get Wuber | UI/Driver/Messages.lua:56 (+2) | label |  |  |  |
| on your next big-button click after you tap Invite to Wuber on their row | UI/Driver/Messages.lua:56 | sentence |  |  |  |
| to the first rider waiting in your line | UI/Driver/Messages.lua:58 | sentence |  |  | glossary: rider |
| Send the greeting by itself | UI/Driver/Messages.lua:66 | sentence |  |  |  |
| Wuber whispers it to your rider without your click, when you start their summon. | UI/Driver/Messages.lua:66 | sentence |  |  | glossary: rider, summon, whisper |
| Only to a rider who asked you and is in your group. Skipped when it cannot go, like in combat. Off: your click sends it. | UI/Driver/Messages.lua:67 | sentence |  |  | glossary: group, rider |
| Send the pay reminder by itself | UI/Driver/Messages.lua:68 | sentence |  |  |  |
| Wuber whispers it to your rider without your click, 25 seconds after they land, once per ride. | UI/Driver/Messages.lua:68 | sentence |  |  | glossary: ride, rider, whisper |
| Only to a rider who asked you and is in your group. When it cannot go by itself, for example in combat, it waits for your click as before. Off: your click sends it. | UI/Driver/Messages.lua:69 | sentence |  |  | glossary: group, rider |
| Send You're next by itself | UI/Driver/Messages.lua:70 | sentence |  |  |  |
| Wuber whispers it without your click to a rider without the app who is first in your line and has waited 10 seconds, once per ride. | UI/Driver/Messages.lua:70 | sentence |  |  | glossary: ride, rider, whisper |
| Only to a rider who whispered you and waits for room. Skipped when it cannot go, such as in combat. Off: never sent. | UI/Driver/Messages.lua:71 | sentence |  |  | glossary: rider |
| dan rider | UI/Driver/Messages.lua:80 | label |  |  | glossary: rider |
| Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you, so riders find you. | UI/Driver/Messages.lua:170 | sentence |  |  | glossary: rider |
| Type it as you'd say it. Tap a chip below to put in the rider's name, your price and so on. | UI/Driver/Messages.lua:206 | sentence |  |  | glossary: rider |
| Your message | UI/Driver/Messages.lua:206 | label |  |  |  |
| Tap to add | UI/Driver/Messages.lua:212 | label |  |  |  |
| The name riders see | UI/Driver/Messages.lua:217 | label |  |  | glossary: rider |
| The rider's name | UI/Driver/Messages.lua:217 | label |  |  | glossary: rider |
| Where you summon to | UI/Driver/Messages.lua:217 | label |  |  | glossary: summon |
| Your price | UI/Driver/Messages.lua:217 | label |  |  |  |
| The word riders whisper | UI/Driver/Messages.lua:218 | label |  |  | glossary: rider, whisper |
| What they paid | UI/Driver/Messages.lua:218 | label |  |  |  |
| What they still owe | UI/Driver/Messages.lua:218 | label |  |  |  |
| Your guild's name | UI/Driver/Messages.lua:218 | label |  |  |  |
| Every place your crew summons to | UI/Driver/Messages.lua:219 | sentence |  |  | glossary: crew, summon |
| Who they trade the gold to | UI/Driver/Messages.lua:219 | sentence |  |  |  |
| Why they're blocked | UI/Driver/Messages.lua:219 | label |  |  |  |
| The Warlock who summons them | UI/Driver/Messages.lua:220 | sentence |  |  | glossary: summon, warlock |
| Who casts this summon | UI/Driver/Messages.lua:220 | label |  |  | glossary: summon |
| %s. For example: %s.\nTap to put it where the cursor is. | UI/Driver/Messages.lua:259 | format | s s |  |  |
| %s.\nTap to put it where the cursor is. | UI/Driver/Messages.lua:260 | format | s |  |  |
| As the rider reads it | UI/Driver/Messages.lua:267 | label |  |  | glossary: rider |
| Exactly what Wuber whispers, here for a made-up rider called Dan. | UI/Driver/Messages.lua:272 | sentence |  |  | glossary: rider, whisper |
| Preview | UI/Driver/Messages.lua:272 | label |  |  |  |
| Reset to default | UI/Driver/Messages.lua:301 (+1) | label |  |  |  |
| Back to Wuber's own words | UI/Driver/Messages.lua:310 | sentence |  |  |  |
| Couldn't reset it | UI/Driver/Messages.lua:314 | label |  |  |  |
| Puts back Wuber's own wording for this message (your crew gets it too if you lead the crew). | UI/Driver/Messages.lua:317 | sentence |  |  | glossary: crew |
| Save | UI/Driver/Messages.lua:318 (+8) | label |  |  |  |
| Saved | UI/Driver/Messages.lua:325 (+1) | label |  |  |  |
| Saved · your crew uses it too | UI/Driver/Messages.lua:325 | sentence |  |  | glossary: crew |
| refused | UI/Driver/Messages.lua:334 (+1) | label |  |  |  |
| Uses this message from now on. If you lead the crew, every window of your crew uses it too. | UI/Driver/Messages.lua:341 | sentence |  |  | glossary: crew |
| Your whispers. Tap one to change it. | UI/Driver/Messages.lua:352 | sentence |  |  | glossary: whisper |
| Sent %s. Click to change it.\n\n%s | UI/Driver/Messages.lua:404 | format | s s |  |  |
| The spam check would refuse this (%s). Change the words. | UI/Driver/Messages.lua:432 | format | s |  |  |
| Sent %s. Wuber adds %s in front. | UI/Driver/Messages.lua:496 | format | s s |  |  |
| sent %s. Wuber adds %s in front. | UI/Driver/Messages.lua:496 | format | s s |  |  |
| Sent %s. | UI/Driver/Messages.lua:498 | format | s |  |  |
| sent %s. | UI/Driver/Messages.lua:498 | format | s |  |  |
| Players Wuber won't invite or summon. Your crew shares this list. | UI/Driver/Messages.lua:624 | sentence |  |  | glossary: crew, summon |
| Nobody blocked | UI/Driver/Messages.lua:633 | label |  |  |  |
| %s can ride with you again | UI/Driver/Messages.lua:668 | format | s |  | glossary: ride |
| They can ask you for summons again. Your crew is told too. | UI/Driver/Messages.lua:671 | sentence |  |  | glossary: crew, summon |
| Blocked: %s | UI/Driver/Messages.lua:673 | format | s |  |  |
| no reason given | UI/Driver/Messages.lua:673 | label |  |  |  |
| %d player | UI/Driver/Messages.lua:679 | plural | d |  |  |
| %d players | UI/Driver/Messages.lua:679 | plural | d |  |  |
| Shift-right-click a rider to block them. Riders who leave without paying are not blocked by themselves: that switch is off in Settings. | UI/Driver/Messages.lua:682 | sentence |  |  | glossary: rider |
| Shift-right-click a rider to block them. Riders who leave without paying are blocked by themselves. | UI/Driver/Messages.lua:683 | sentence |  |  | glossary: rider |
| blocked | UI/Driver/Messages.lua:695 | label |  |  |  |
| Fri | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| Mon | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| Sat | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| Sun | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| Thu | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| Tue | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| Wed | UI/Driver/Earnings.lua:56 (+1) | label |  |  |  |
| %s h | UI/Driver/Earnings.lua:88 (+1) | format | s |  |  |
| heat map key: less | UI/Driver/Earnings.lua:106 | context |  |  |  |
| heat map key: more | UI/Driver/Earnings.lua:106 | context |  |  |  |
| not enough time open yet | UI/Driver/Earnings.lua:189 | label |  |  |  |
| never open at this hour | UI/Driver/Earnings.lua:191 | label |  |  |  |
| %s open | UI/Driver/Earnings.lua:194 (+1) | format | s |  |  |
| %d rider asked | UI/Driver/Earnings.lua:195 (+2) | plural | d |  | glossary: rider |
| %d riders asked | UI/Driver/Earnings.lua:195 (+2) | plural | d |  | glossary: rider |
| Gold an hour, by time of day | UI/Driver/Earnings.lua:222 (+1) | sentence |  |  |  |
| Hollow: under 30 min open | UI/Driver/Earnings.lua:233 | sentence |  |  |  |
| target %s | UI/Driver/Earnings.lua:298 | format | s |  |  |
| 30 days | UI/Driver/Earnings.lua:308 (+2) | label |  |  |  |
| 7 days | UI/Driver/Earnings.lua:308 (+2) | label |  |  |  |
| %d cast | UI/Driver/Earnings.lua:360 | plural | d |  |  |
| %d casts | UI/Driver/Earnings.lua:360 | plural | d |  |  |
| %d click | UI/Driver/Earnings.lua:361 | plural | d |  |  |
| %d clicks | UI/Driver/Earnings.lua:361 | plural | d |  |  |
| Nobody cast or clicked, so it all goes to the runner. | UI/Driver/Earnings.lua:390 | sentence |  |  |  |
| Nobody clicked, so casters share it all by casts, in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:391 | sentence |  |  |  |
| Nobody cast, so clickers share it all by clicks, in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:392 | sentence |  |  |  |
| Everyone who cast or clicked gets the same, in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:393 | sentence |  |  |  |
| Casters %d%%, clickers %d%%. | UI/Driver/Earnings.lua:395 | format | d d |  |  |
| Casters share %d%% by casts, clickers %d%% by clicks, in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:396 | format | d d |  |  |
| This shift | UI/Driver/Earnings.lua:469 (+2) | label |  |  |  |
| casts and clicks | UI/Driver/Earnings.lua:473 (+1) | label |  |  |  |
| Who cast and who clicked the portal since you opened. Every crew window counts the same way, so you all see the same numbers. | UI/Driver/Earnings.lua:476 | sentence |  |  | glossary: crew, portal |
| Fair split, this shift | UI/Driver/Earnings.lua:479 | label |  |  |  |
| so far | UI/Driver/Earnings.lua:480 | label |  |  |  |
| One summon later at no charge, given instead of a refund when a paid ride failed before the rider arrived. Used: they rode on it. | UI/Driver/Earnings.lua:536 | sentence |  |  | glossary: ride, rider, summon |
| Rainchecks: given %d · used %d | UI/Driver/Earnings.lua:541 | format | d d |  |  |
| Since midnight. | UI/Driver/Earnings.lua:660 | sentence |  |  |  |
| The last seven days. | UI/Driver/Earnings.lua:661 | sentence |  |  |  |
| The last thirty days. | UI/Driver/Earnings.lua:662 | sentence |  |  |  |
| Rides this character's window was paid for. | UI/Driver/Earnings.lua:668 | sentence |  |  | glossary: ride |
| Every ride your crew took, whoever was paid. | UI/Driver/Earnings.lua:669 | sentence |  |  | glossary: crew, ride |
| gratuity: %s tips | UI/Driver/Earnings.lua:691 | context | s |  | glossary: tip |
| Gold per open hour | UI/Driver/Earnings.lua:696 | label |  |  |  |
| Gold earned divided by the hours you were open (not paused): the number to beat.\n\n | UI/Driver/Earnings.lua:698 | sentence |  |  |  |
| Riders seen asking: %d for your place, %d in all. Wuber requests: %d (%d declined). Most rival drivers online: %d. | UI/Driver/Earnings.lua:699 | format | d d d d d |  | glossary: driver, rider |
| Top window | UI/Driver/Earnings.lua:728 | label |  |  |  |
| Your best three hours in a row, by gold per open hour. Open then. | UI/Driver/Earnings.lua:728 | sentence |  |  |  |
| Riders asked for summons at this hour while you were closed. | UI/Driver/Earnings.lua:730 | sentence |  |  | glossary: rider, summon |
| Try this hour | UI/Driver/Earnings.lua:730 | label |  |  |  |
| Reset stats | UI/Driver/Earnings.lua:748 (+4) | label |  |  |  |
| Click again to reset | UI/Driver/Earnings.lua:755 | label |  |  |  |
| Counts reset | UI/Driver/Earnings.lua:778 | label |  |  |  |
| Sets the counters of /wuber drive stats and of this session back to zero (click twice). The totals here come from the hour-by-hour log, which stays. | UI/Driver/Earnings.lua:782 | sentence |  |  |  |
| The gold per open hour you aim for: the dotted line on the Earnings chart. | UI/Driver/Earnings.lua:783 | sentence |  |  |  |
| My target per hour | UI/Driver/Earnings.lua:789 (+2) | label |  |  |  |
| for the Earnings chart | UI/Driver/Earnings.lua:793 | label |  |  |  |
| an hour · above your %s target | UI/Driver/Earnings.lua:840 | format | s |  |  |
| an hour · open for a while to see it | UI/Driver/Earnings.lua:841 | sentence |  |  |  |
| an hour · target %s | UI/Driver/Earnings.lua:841 | format | s |  |  |
| Try %s %s | UI/Driver/Earnings.lua:898 | format | s s |  |  |
| Best hours, last 7 days | UI/Driver/Earnings.lua:1071 | label |  |  |  |
| tap a square | UI/Driver/Earnings.lua:1076 (+1) | label |  |  |  |
| Open for a few hours and your best times light up here. | UI/Driver/Earnings.lua:1158 | sentence |  |  |  |
| Each square is one hour of one weekday: the stronger the violet, the more you earned per hour open. Outlined squares: riders asked while you were closed. Tap a square for its numbers. | UI/Driver/Earnings.lua:1160 | sentence |  |  | glossary: rider |
| Peak hours | UI/Driver/Earnings.lua:1160 | label |  |  |  |
| Tap a square for its numbers. | UI/Driver/Earnings.lua:1178 | sentence |  |  |  |
| nothing yet | UI/Driver/Earnings.lua:1182 | label |  |  |  |
| open %s | UI/Driver/Earnings.lua:1187 | format | s |  |  |
| Best hours, last %s days | UI/Driver/Earnings.lua:1248 | format | s |  |  |
| %d rider | UI/Driver/Demand.lua:100 (+1) | plural | d |  | glossary: rider |
| %d riders | UI/Driver/Demand.lua:100 (+1) | plural | d |  | glossary: rider |
| newest %s | UI/Driver/Demand.lua:104 | format | s |  |  |
| Go to %s to serve them: Wuber summons riders to where you stand | UI/Driver/Demand.lua:111 | format | s |  | glossary: rider, summon |
| Serve it | UI/Driver/Demand.lua:134 (+1) | label |  |  |  |
| Go there to serve them. Wuber summons riders to where you stand. | UI/Driver/Demand.lua:141 | sentence |  |  | glossary: rider, summon |
| Opens your price and place with %s chosen. Riders who wanted it hear you serve it. | UI/Driver/Demand.lua:142 | format | s |  | glossary: rider |
| Wanted | UI/Driver/Demand.lua:145 | label |  |  |  |
| Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare. | UI/Driver/Demand.lua:146 | sentence |  |  | glossary: bounty, fare, rider, summon |
| Riders pinned bounties for places nobody summons to right now. Tap to see them all and serve one. | UI/Driver/Demand.lua:188 | sentence |  |  | glossary: rider, summon |
| What riders want | UI/Driver/Demand.lua:188 (+2) | label |  |  | glossary: rider |
| %d rider wants %s | UI/Driver/Demand.lua:193 | plural | d s |  | glossary: rider |
| %d riders want %s | UI/Driver/Demand.lua:193 | plural | d s |  | glossary: rider |
| A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold. | UI/Driver/Demand.lua:216 | sentence |  |  | glossary: bounty, fare, rider |
| Nobody is asking for a place right now. | UI/Driver/Demand.lua:220 | sentence |  |  |  |
| Places nobody summons to right now | UI/Driver/Demand.lua:245 | sentence |  |  | glossary: summon |
| Wanted nearby | UI/Driver/Demand.lua:261 (+1) | label |  |  |  |
| a wish, not a payment | UI/Driver/Demand.lua:265 | label |  |  |  |
| Riders pinned bounties for these places: nobody summons there right now. They still pay your fare; Wuber never moves gold. | UI/Driver/Demand.lua:272 | sentence |  |  | glossary: fare, rider, summon |
| %d rider looking for a ride | UI/Driver/Demand.lua:318 | plural | d |  | glossary: ride, rider |
| %d riders looking for a ride | UI/Driver/Demand.lua:318 | plural | d |  | glossary: ride, rider |
| %d of them to %s | UI/Driver/Demand.lua:322 | format | d s |  |  |
| Riders looking | UI/Driver/Demand.lua:347 | label |  |  | glossary: rider |
| Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it. | UI/Driver/Demand.lua:347 | sentence |  |  | glossary: driver, rider, summon, zone |
| One open driver asks %s now | UI/Driver/Sheets.lua:52 | format | s |  | glossary: driver |
| Open drivers now: lowest %s, middle %s, highest %s | UI/Driver/Sheets.lua:53 | format | s s s |  | glossary: driver |
| My price | UI/Driver/Sheets.lua:83 (+1) | label |  |  |  |
| What one summon costs. Type 50s, 1g or 1g 50s, then Enter or Save. Wuber's lowest fare is 50s. | UI/Driver/Sheets.lua:87 | sentence |  |  | glossary: fare, summon |
| Summon to | UI/Driver/Sheets.lua:101 | label |  |  | glossary: summon |
| Riders are summoned to the place you're standing in (it follows you). | UI/Driver/Sheets.lua:103 | sentence |  |  | glossary: rider |
| Where I stand | UI/Driver/Sheets.lua:103 | label |  |  |  |
| Pick a place by name: it stays the same wherever you stand. | UI/Driver/Sheets.lua:104 | sentence |  |  |  |
| Search places (Undercity, Ratchet...) | UI/Driver/Sheets.lua:114 | sentence |  |  |  |
| Choose a place | UI/Driver/Sheets.lua:117 | label |  |  |  |
| Type part of a place's name and tap it below. | UI/Driver/Sheets.lua:117 | sentence |  |  |  |
| Leave it empty to use where you stand. | UI/Driver/Sheets.lua:121 | sentence |  |  |  |
| Summon riders to this place. | UI/Driver/Sheets.lua:135 | sentence |  |  | glossary: rider, summon |
| Also called | UI/Driver/Sheets.lua:139 (+1) | label |  |  |  |
| uc, under city | UI/Driver/Sheets.lua:140 | label |  |  |  |
| Other words riders use for this place, separated by commas (uc, under city). Wuber spots them in chat. | UI/Driver/Sheets.lua:141 | sentence |  |  | glossary: rider |
| Name riders see | UI/Driver/Sheets.lua:142 (+1) | label |  |  | glossary: rider |
| Your name | UI/Driver/Sheets.lua:144 | label |  |  |  |
| On your card, your map pin and in your whispers. Leave it empty to use your character's name. | UI/Driver/Sheets.lua:145 | sentence |  |  | glossary: whisper |
| Riders see the new price and place at once; your crew gets them too. | UI/Driver/Sheets.lua:150 | sentence |  |  | glossary: crew, rider |
| Type it like 50s, 1g or 1g 50s | UI/Driver/Sheets.lua:184 | sentence |  |  |  |
| Wuber's lowest fare is %s: it'll be %s | UI/Driver/Sheets.lua:188 | format | s s |  | glossary: fare |
| Wuber's lowest fare is %s | UI/Driver/Sheets.lua:191 | format | s |  | glossary: fare |
| That name looks like spam to the filter (%s). Try another. | UI/Driver/Sheets.lua:197 | format | s |  |  |
| Each Warlock summons to where they stand | UI/Driver/Sheets.lua:208 | sentence |  |  | glossary: summon, warlock |
| Right now: %s | UI/Driver/Sheets.lua:238 (+1) | format | s |  |  |
| where you are | UI/Driver/Sheets.lua:273 | label |  |  |  |
| Wuber's lowest fare is %s: your price is %s | UI/Driver/Sheets.lua:302 | format | s s |  | glossary: fare |
| Name not saved: %s | UI/Driver/Sheets.lua:314 | format | s |  |  |
| Summons for the raid | UI/Driver/Sheets.lua:423 | label |  |  | glossary: raid, summon |
| On: you summon raiders too. | UI/Driver/Sheets.lua:424 | sentence |  |  | glossary: summon |
| On: this Warlock has no Wuber, so your big button asks them in raid chat to summon each raider. | UI/Driver/Sheets.lua:425 | sentence |  |  | glossary: raid, summon, warlock |
| On: this Warlock gets a card to say yes; then their big button summons the next raider. | UI/Driver/Sheets.lua:426 | sentence |  |  | glossary: summon, warlock |
| Pick summoners | UI/Driver/Sheets.lua:434 (+1) | label |  |  |  |
| Asked %s to summon | UI/Driver/Sheets.lua:463 | format | s |  | glossary: summon |
| Couldn't ask %s | UI/Driver/Sheets.lua:463 | format | s |  |  |
| %s summons (no Wuber: your button calls them in raid chat) | UI/Driver/Sheets.lua:467 (+1) | format | s |  | glossary: raid, summon |
| Back to the raid console. Ticked Warlocks who said yes summon in this order. | UI/Driver/Sheets.lua:489 | sentence |  |  | glossary: raid, summon, warlock |
| summons %s | UI/Driver/Sheets.lua:508 | format | s |  | glossary: summon |
| summons first | UI/Driver/Sheets.lua:508 | label |  |  | glossary: summon |
| summons second | UI/Driver/Sheets.lua:508 | label |  |  | glossary: summon |
| summons third | UI/Driver/Sheets.lua:508 | label |  |  | glossary: summon |
| said no | UI/Driver/Sheets.lua:509 | label |  |  |  |
| waiting for a yes | UI/Driver/Sheets.lua:509 | label |  |  |  |
| shards unknown | UI/Driver/Sheets.lua:511 | label |  |  |  |
| Has Wuber: gets the big button and the portal call. | UI/Driver/Sheets.lua:517 | sentence |  |  | glossary: portal |
| No Wuber: you call them in raid chat when it's their turn. | UI/Driver/Sheets.lua:517 | sentence |  |  | glossary: raid |
| No Warlocks in your raid yet. Invite them, then tick who summons here. | UI/Driver/Sheets.lua:525 | sentence |  |  | glossary: raid, summon, warlock |
| Warlocks in your raid · tick who summons | UI/Driver/Sheets.lua:536 | sentence |  |  | glossary: raid, summon, warlock |
| Invite them to your group now | UI/Driver/Sheets.lua:568 | sentence |  |  | glossary: group |
| Summon next | UI/Driver/Sheets.lua:569 (+1) | label |  |  | glossary: summon |
| Their summon comes before the others | UI/Driver/Sheets.lua:569 | sentence |  |  | glossary: summon |
| Mark as paid | UI/Driver/Sheets.lua:570 | label |  |  |  |
| They paid some other way (Ctrl-click) | UI/Driver/Sheets.lua:570 | sentence |  |  |  |
| Not a rider (a helper) | UI/Driver/Sheets.lua:571 | label |  |  | glossary: rider |
| They came to click the portal: never billed | UI/Driver/Sheets.lua:571 | sentence |  |  | glossary: portal |
| Says sorry and removes them | UI/Driver/Sheets.lua:572 | sentence |  |  |  |
| Nothing is said (right-click) | UI/Driver/Sheets.lua:573 (+2) | sentence |  |  |  |
| Take off the list | UI/Driver/Sheets.lua:573 (+1) | label |  |  |  |
| Block... | UI/Driver/Sheets.lua:574 | sentence |  |  |  |
| Never serve them again (shift-right-click) | UI/Driver/Sheets.lua:574 (+1) | sentence |  |  |  |
| Move to top | UI/Driver/Sheets.lua:576 | label |  |  |  |
| Summoned next, before the others (click) | UI/Driver/Sheets.lua:576 | sentence |  |  |  |
| Why (they're told if you chose Block and tell them) | UI/Driver/Sheets.lua:579 | sentence |  |  |  |
| A few words on why. Shared with your crew; told to them if that setting is on. | UI/Driver/Sheets.lua:586 | sentence |  |  | glossary: crew |
| Reason | UI/Driver/Sheets.lua:586 | label |  |  |  |
| They won't be invited or summoned again by your crew. Undo it in Blocked. | UI/Driver/Sheets.lua:594 | sentence |  |  | glossary: crew |
| Block %s? | UI/Driver/Sheets.lua:624 | format | s |  |  |
| They won't be served again | UI/Driver/Sheets.lua:624 | sentence |  |  |  |
| Give raincheck | UI/Driver/Sheets.lua:643 | label |  |  |  |
| One summon later at no charge from your crew, instead of a refund | UI/Driver/Sheets.lua:643 | sentence |  |  | glossary: crew, summon |
| Summon again | UI/Driver/Sheets.lua:650 | label |  |  | glossary: summon |
| Nothing is said | UI/Driver/Sheets.lua:658 | label |  |  |  |
| Never serve them again | UI/Driver/Sheets.lua:659 | label |  |  |  |
| Raid summon · no charge | UI/Driver/Sheets.lua:697 | label |  |  | glossary: raid, summon |
| Raider | UI/Driver/Sheets.lua:697 | label |  |  |  |
| Paid by trade · the summon failed before they arrived | UI/Driver/Sheets.lua:706 | sentence |  |  | glossary: summon |
| No raincheck for this ride now | UI/Driver/Sheets.lua:707 | sentence |  |  | glossary: ride |
| Booked through Wuber | UI/Driver/Sheets.lua:713 | label |  |  |  |
| Your price, crew, messages, blocked list and earnings are copied into Wuber. Switch the old addon off and Wuber drives from now on. | UI/Driver/Sheets.lua:755 | sentence |  |  | glossary: crew |
| Switch it off and reload | UI/Driver/Sheets.lua:756 | label |  |  |  |
| Type /reload to finish | UI/Driver/Sheets.lua:762 | label |  |  |  |
| Untick your old summoning addon in the AddOns list (Esc > AddOns), then type /reload. | UI/Driver/Sheets.lua:766 | sentence |  |  |  |
| Switch it off | UI/Driver/Sheets.lua:769 | label |  |  |  |
| Turns your old summoning addon off and asks you to type /reload to finish. Wuber then drives with everything it had. | UI/Driver/Sheets.lua:769 | sentence |  |  |  |
| Keep the old addon driving for now. The card comes back next time you log in. | UI/Driver/Sheets.lua:779 | sentence |  |  |  |
| Pay your helpers by trade. | UI/Driver/Sheets.lua:861 | sentence |  |  |  |
| Post to party | UI/Driver/Sheets.lua:862 (+4) | label |  |  | glossary: party |
| Join a party to post the split | UI/Driver/Sheets.lua:876 | sentence |  |  | glossary: party |
| Waits for the fight to end, then you can post the split in party chat (raid chat in a raid), once, on your click. | UI/Driver/Sheets.lua:880 | sentence |  |  | glossary: party, raid |
| Posts the split in party chat (raid chat in a raid), once, on your click. | UI/Driver/Sheets.lua:881 | sentence |  |  | glossary: party, raid |
| Nothing is paid by this: trade your helpers their share. | UI/Driver/Sheets.lua:882 | sentence |  |  |  |
| +%d more in Earnings.  | UI/Driver/Sheets.lua:1013 | format | d |  |  |
| Posted | UI/Driver/Sheets.lua:1034 | label |  |  |  |
| Shift complete | UI/Driver/Sheets.lua:1086 | label |  |  |  |
| Best hour | UI/Driver/Sheets.lua:1098 | label |  |  |  |
| gold received: Tips | UI/Driver/Sheets.lua:1098 | context |  |  | glossary: tip |
| hours open: Open | UI/Driver/Sheets.lua:1098 | context |  |  |  |
| Nice | UI/Driver/Sheets.lua:1105 | label |  |  |  |
| Back to your console. Earnings has every shift's numbers. | UI/Driver/Sheets.lua:1108 | sentence |  |  |  |
| %s an hour | UI/Driver/Sheets.lua:1127 | format | s |  |  |
| this shift | UI/Driver/Sheets.lua:1129 | label |  |  |  |
| %s yours · %s crew | UI/Driver/Sheets.lua:1131 | format | s s |  | glossary: crew |
| rider paid | UI/Driver/Sheets.lua:1131 | label |  |  | glossary: rider |
| riders paid | UI/Driver/Sheets.lua:1131 | label |  |  | glossary: rider |
| didn't pay | UI/Driver/Sheets.lua:711 | pending, label |  |  |  |
| No rides with you yet | UI/Driver/Customers.lua:81 | label |  |  | glossary: ride |
| last %s | UI/Driver/Customers.lua:84 (+1) | format | s |  |  |
| tipped %s (%d%%) | UI/Driver/Customers.lua:90 | format | s d |  |  |
| no tip | UI/Driver/Customers.lua:92 | label |  |  | glossary: tip |
| %s tipped in all | UI/Driver/Customers.lua:95 | format | s |  |  |
| Cancel "Get Wuber" | UI/Driver/Customers.lua:106 | label |  |  |  |
| Not sent yet: your next big-button click would send it | UI/Driver/Customers.lua:106 | sentence |  |  |  |
| Send "Get Wuber" | UI/Driver/Customers.lua:108 | label |  |  |  |
| Your next big-button click whispers how to get Wuber | UI/Driver/Customers.lua:108 | sentence |  |  | glossary: whisper |
| Already uses Wuber | UI/Driver/Customers.lua:113 (+1) | label |  |  |  |
| No need to tell them about it | UI/Driver/Customers.lua:113 | sentence |  |  |  |
| One of your crew | UI/Driver/Customers.lua:114 | label |  |  | glossary: crew |
| Once a day per rider: again tomorrow | UI/Driver/Customers.lua:115 | sentence |  |  | glossary: rider |
| Sent "Get Wuber" today | UI/Driver/Customers.lua:115 | label |  |  |  |
| "Get Wuber" is off | UI/Driver/Customers.lua:116 | label |  |  |  |
| Whispers are off, or its message is empty (Messages) | UI/Driver/Customers.lua:116 | sentence |  |  | glossary: whisper |
| "Get Wuber" goes with your next big-button click | UI/Driver/Customers.lua:146 | sentence |  |  |  |
| "Get Wuber" queued | UI/Driver/Customers.lua:146 | label |  |  |  |
| Note | UI/Driver/Customers.lua:157 (+3) | label |  |  |  |
| Your own note about this rider. Only you and your own windows see it; the rider never does. | UI/Driver/Customers.lua:160 | sentence |  |  | glossary: rider |
| Gifted | UI/Driver/Customers.lua:162 (+7) | label |  |  |  |
| You gave them a ride as a gift on %s. The stamp stops you gifting them twice. | UI/Driver/Customers.lua:167 (+1) | format | s |  | glossary: ride |
| Click when you give this rider a ride as a gift: it stamps today's date, so you never gift the same person twice. Your own accounts (marked on the Crew page) get the stamp too. | UI/Driver/Customers.lua:168 | sentence |  |  | glossary: crew, ride, rider |
| For a rider who asked in chat, not through the app: whispers them how to get Wuber (edit it in Messages). Only when you click the big button, at most once a day per rider. | UI/Driver/Customers.lua:209 | sentence |  |  | glossary: rider, whisper |
| "Get Wuber" whispers a rider who asked in chat how to get Wuber. It isn't offered to riders Wuber knows run it, more than once a day, or while whispers are off. | UI/Driver/Customers.lua:220 | sentence |  |  | glossary: rider, whisper |
| Gifted %s | UI/Driver/Customers.lua:231 (+1) | format | s |  |  |
| Edit note | UI/Driver/Customers.lua:234 | label |  |  |  |
| %s stamped gifted %s | UI/Driver/Customers.lua:264 (+2) | format | s s |  |  |
| today | UI/Driver/Customers.lua:264 (+4) | label |  |  |  |
| %s was already gifted on %s | UI/Driver/Customers.lua:266 (+2) | format | s s |  |  |
| Note: %s | UI/Driver/Customers.lua:283 (+1) | format | s |  |  |
| Gifted on %s: you gave them a ride as a gift. | UI/Driver/Customers.lua:284 (+1) | format | s |  | glossary: ride |
| "Get Wuber" goes with your next big-button click. | UI/Driver/Customers.lua:285 | sentence |  |  |  |
| Notes go to %s once it marks this window too | UI/Driver/Customers.lua:336 | format | s |  |  |
| Notes no longer go to %s | UI/Driver/Customers.lua:337 | format | s |  |  |
| My own window | UI/Driver/Customers.lua:339 | label |  |  |  |
| Share customer notes with this window. Only mark your own characters. | UI/Driver/Customers.lua:339 | sentence |  |  |  |
| my window | UI/Driver/Customers.lua:341 (+2) | label |  |  |  |
| No changes to save | UI/Driver/Customers.lua:432 | label |  |  |  |
| Nothing to save: the note is empty | UI/Driver/Customers.lua:432 | sentence |  |  |  |
| Remove note? | UI/Driver/Customers.lua:439 | sentence |  |  |  |
| The box is empty: click again to remove the note for %s | UI/Driver/Customers.lua:444 | format | s |  |  |
| Note removed for  | UI/Driver/Customers.lua:449 | label |  |  |  |
| Note saved for  | UI/Driver/Customers.lua:449 | label |  |  |  |
| Don't serve again until  | UI/Driver/Customers.lua:470 | label |  |  |  |
| Don't serve again | UI/Driver/Customers.lua:471 | label |  |  |  |
| For %d days Wuber will not invite this rider by itself or whisper them back; their request stays on your list for you to decide. Only you see this: they are never told and it is never sent to anyone. | UI/Driver/Customers.lua:472 | format | d |  | glossary: rider, whisper |
| Wuber is not inviting or answering this rider by itself until then. Their request still shows on your list. Click to take it off. | UI/Driver/Customers.lua:473 | sentence |  |  | glossary: rider |
| Don't serve again until %s | UI/Driver/Customers.lua:483 | format | s |  |  |
| Click when you give this rider a ride as a gift: it stamps today's date, so you never gift the same person twice. | UI/Driver/Customers.lua:501 | sentence |  |  | glossary: ride, rider |
| Anything you want to remember (200 letters) | UI/Driver/Customers.lua:532 (+1) | sentence |  |  |  |
| One note per rider, 200 letters at most (accented letters count double). Only you and your own windows see it; the rider never does. | UI/Driver/Customers.lua:537 (+1) | sentence |  |  | glossary: rider |
| Only you and your own windows see notes. Never the rider. | UI/Driver/Customers.lua:540 (+1) | sentence |  |  | glossary: rider |
| Keeps the note. To remove one, empty the box and click Save twice. Your own accounts get it too, once each has marked the other on the Crew page. | UI/Driver/Customers.lua:543 (+1) | sentence |  |  | glossary: crew |
| Your note | UI/Driver/Customers.lua:582 | label |  |  |  |
| Your note · %s | UI/Driver/Customers.lua:582 | format | s |  |  |
| Queued: your next big-button click whispers %s how to get Wuber. Click again to cancel. | UI/Driver/Customers.lua:637 | format | s |  | glossary: whisper |
| Your next big-button click whispers %s how to get Wuber (edit it in Messages). At most once a day per rider. | UI/Driver/Customers.lua:639 | format | s |  | glossary: rider, whisper |
| Pick a customer on the left: their note, rides and Gifted stamp show here. | UI/Driver/Customers.lua:655 | sentence |  |  | glossary: ride |
| Customer | UI/Driver/Customers.lua:767 | label |  |  |  |
| Click: the note and the Gifted stamp. | UI/Driver/Customers.lua:775 | sentence |  |  |  |
| Click: their note on the right. | UI/Driver/Customers.lua:775 | sentence |  |  |  |
| Scroll for %d more | UI/Driver/Customers.lua:818 | format | d |  |  |
| no rides yet | UI/Driver/Customers.lua:840 | label |  |  | glossary: ride |
| Search by name | UI/Driver/Customers.lua:865 | label |  |  |  |
| Search | UI/Driver/Customers.lua:867 | label |  |  |  |
| Type part of a name. | UI/Driver/Customers.lua:867 | sentence |  |  |  |
| Nobody by that name. | UI/Driver/Customers.lua:915 | sentence |  |  |  |
| Nobody yet. Riders who pay you show here, the latest first, with your notes and gifts. | UI/Driver/Customers.lua:915 | sentence |  |  | glossary: rider |
| %d more: search by name | UI/Driver/Customers.lua:922 | format | d |  |  |
| %d customer | UI/Driver/Customers.lua:925 | plural | d |  |  |
| %d customers | UI/Driver/Customers.lua:925 | plural | d |  |  |
| Invite to Wuber: only for a rider in your queue now. | UI/Driver/Customers.lua:969 | sentence |  |  | glossary: rider |
| Invite to Wuber: this rider already has Wuber. | UI/Driver/Customers.lua:970 | sentence |  |  | glossary: rider |
| Invite to Wuber: this rider is one of your crew. | UI/Driver/Customers.lua:971 | sentence |  |  | glossary: crew, rider |
| Invite to Wuber: already sent today. | UI/Driver/Customers.lua:972 | sentence |  |  |  |
| Invite to Wuber: not in raid mode. | UI/Driver/Customers.lua:973 | sentence |  |  | glossary: raid |
| Invite to Wuber: whispers to customers are off. | UI/Driver/Customers.lua:974 | sentence |  |  | glossary: whisper |
| Invite to Wuber: your whisper text is empty. | UI/Driver/Customers.lua:975 | sentence |  |  | glossary: whisper |
| Hide them | UI/Driver/Mini.lua:52 (+2) | label |  |  |  |
| A Warlock asks you to help with their summons. Yes or No thanks: nothing changes without your tap. | UI/Driver/Mini.lua:72 | sentence |  |  | glossary: summon, warlock |
| Crew offer | UI/Driver/Mini.lua:72 | label |  |  | glossary: crew |
| Wuber · crew offer | UI/Driver/Mini.lua:85 (+1) | label |  |  | glossary: crew |
| You summon for %s's raid | UI/Driver/Mini.lua:119 | format | s |  | glossary: raid, summon |
| You're in %s's crew | UI/Driver/Mini.lua:119 | format | s |  | glossary: crew |
| Yes, join | UI/Driver/Mini.lua:132 | label |  |  |  |
| You summon raiders who ask: your big button casts on the next one. Leave any time from Crew. | UI/Driver/Mini.lua:133 | sentence |  |  | glossary: crew, summon |
| You'll get a call to click their portal, and their group invites are accepted for you. Leave any time from Crew. | UI/Driver/Mini.lua:134 | sentence |  |  | glossary: crew, group, portal |
| Says no. Nothing changes for you. | UI/Driver/Mini.lua:136 | sentence |  |  |  |
| Says no and hides this player in Wuber: no more offers from them. | UI/Driver/Mini.lua:137 | sentence |  |  |  |
| Wuber · raid summons | UI/Driver/Mini.lua:191 | label |  |  | glossary: raid, summon |
| Summon for %s's raid? | UI/Driver/Mini.lua:192 | format | s |  | glossary: raid, summon |
| You'll get a big button that summons the next raider. No charge, for your own raid; stop any time. | UI/Driver/Mini.lua:193 | sentence |  |  | glossary: raid, summon |
| Join %s's summoning crew? | UI/Driver/Mini.lua:196 | format | s |  | glossary: crew |
| %s. You'll get a call to click the portal and %s's invites are accepted for you. | UI/Driver/Mini.lua:198 | format | s s |  | glossary: portal |
| You'll get a call to click the portal and %s's invites are accepted for you. | UI/Driver/Mini.lua:200 | format | s |  | glossary: portal |
| Pause: no new summons. Resume: summon raiders again. | UI/Driver/Mini.lua:277 | sentence |  |  | glossary: summon |
| Pause: no new invites, riders in your group are still summoned. Resume: invite again. | UI/Driver/Mini.lua:278 | sentence |  |  | glossary: group, rider |
| Stop or start raid summons. The full console is in Wuber's Drive tab. | UI/Driver/Mini.lua:291 | sentence |  |  | glossary: raid, summon |
| Close: stop taking riders. Open: take riders again. The full console is in Wuber's Drive tab. | UI/Driver/Mini.lua:294 | sentence |  |  | glossary: rider |
| Main window | UI/Driver/Mini.lua:297 (+1) | label |  |  |  |
| Not during a cinematic. | UI/Driver/Mini.lua:302 | sentence |  |  |  |
| Open the full Wuber window on the Drive tab. | UI/Driver/Mini.lua:307 | sentence |  |  |  |
| Warlocks pause | UI/Driver/Mini.lua:405 | label |  |  | glossary: warlock |
| +%d more in Wuber's Drive tab | UI/Driver/Mini.lua:476 | format | d |  |  |
| Click to give a raincheck: one summon later at no charge. It counts only once they accept. | UI/Driver/Mini.lua:540 | sentence |  |  | glossary: summon |
| Click to open your driver console. | UI/Driver/Mini.lua:555 | sentence |  |  | glossary: driver |
| %s left without paying: blocked. Click to undo. | UI/Driver/Mini.lua:567 | format | s |  |  |
| %s is blocked (%s). Click to undo. | UI/Driver/Mini.lua:568 | format | s s |  |  |
| by hand | UI/Driver/Mini.lua:568 | label |  |  |  |
| %s is unblocked | UI/Driver/Mini.lua:571 | format | s |  |  |
| Click within 10 seconds to unblock them (your crew too). | UI/Driver/Mini.lua:574 | sentence |  |  | glossary: crew |
| Raid summons: %s · %d waiting · %s tonight | UI/Driver/Mini.lua:646 | format | s d s |  | glossary: raid, summon |
| running | UI/Driver/Mini.lua:646 | label |  |  |  |
| stopped | UI/Driver/Mini.lua:646 | label |  |  |  |
| Driving: closed | UI/Driver/Mini.lua:654 | label |  |  |  |
| Driving: %s · %s · %s today | UI/Driver/Mini.lua:655 | format | s s s |  |  |
| Sorted | UI/Driver/Mini.lua:400 | pending, label |  |  |  |
| Clickers wanted | UI/Clickers.lua:42 | label |  |  |  |
| Warlocks who need people to click their summoning portal. Offer to click and they can invite you to their crew. | UI/Clickers.lua:43 | sentence |  |  | glossary: crew, portal, warlock |
| No Warlock is asking for clickers right now. Warlocks: press I need clickers above. | UI/Clickers.lua:44 | sentence |  |  | glossary: warlock |
| These Warlocks can't summon yet. To book a ride, use the Ride tab. | UI/Clickers.lua:45 | sentence |  |  | glossary: ride, summon, warlock |
| Offer to click | UI/Clickers.lua:46 | label |  |  |  |
| Offered | UI/Clickers.lua:47 | label |  |  |  |
| Offer sent. If they add you, accept the crew offer in your Wuber. | UI/Clickers.lua:48 | sentence |  |  | glossary: crew |
| Ask for clickers | UI/Clickers.lua:49 | label |  |  |  |
| Players with the Clickers board see that you need clickers. Riders don't see you until your crew is complete. | UI/Clickers.lua:50 | sentence |  |  | glossary: crew, rider |
| Offers to click | UI/Clickers.lua:51 | label |  |  |  |
| Add to crew | UI/Clickers.lua:52 | label |  |  | glossary: crew |
| wants to click | UI/Clickers.lua:53 | label |  |  |  |
| Need clickers yourself? | UI/Clickers.lua:55 | sentence |  |  |  |
| I need clickers | UI/Clickers.lua:56 | label |  |  |  |
| You show on other players' Clickers tab. Riders see you once 2 clickers are in your group. | UI/Clickers.lua:57 | sentence |  |  | glossary: group, rider |
| You're in a crew: your captain asks for clickers. | UI/Clickers.lua:58 | sentence |  |  | glossary: crew |
| Clickers available | UI/Clickers.lua:59 | label |  |  |  |
| Happy to click for Warlocks? | UI/Clickers.lua:60 | sentence |  |  | glossary: warlock |
| I can click | UI/Clickers.lua:61 | label |  |  |  |
| Press I can click and Warlocks who need clickers see you and your zone for 30 minutes. | UI/Clickers.lua:62 | sentence |  |  | glossary: warlock, zone |
| Warlocks who need clickers see you and your zone. If one adds you, accept the crew offer in your Wuber. | UI/Clickers.lua:63 | sentence |  |  | glossary: crew, warlock, zone |
| needs %d clicker | UI/Clickers.lua:78 | plural | d |  |  |
| needs %d clickers | UI/Clickers.lua:78 | plural | d |  |  |
| suggested split: equal shares | UI/Clickers.lua:85 | sentence |  |  |  |
| suggested split: clickers share %d%% | UI/Clickers.lua:88 | format | d |  |  |
| Sends them a crew offer. They tap Yes in their Wuber. | UI/Clickers.lua:246 | sentence |  |  | glossary: crew |
| Wuber: suggested share for %s so far: %s | UI/Clickers.lua:570 | format | s s |  |  |
| Lock | UI/Clickers.lua:348 | pending, label |  |  |  |
| Your founder's crown. It shows on your card, pin and over your head by itself; it can't be picked or given to anyone else. | FX/Nameplates.lua:343 | sentence |  |  |  |
| Can't change nameplates in combat. Try again after the fight. | FX/Nameplates.lua:416 | sentence |  |  |  |
| Friendly nameplates are on: crowns and badges show over heads. Shift+V turns them off. | FX/Nameplates.lua:424 | sentence |  |  |  |
| Couldn't switch them on from here. Press Shift+V, or turn on friendly nameplates in the game's settings. | FX/Nameplates.lua:427 | sentence |  |  |  |
| Moo | FX/Nameplates.lua:83 | pending, label |  |  |  |
| Added | FX/Nameplates.lua:242 | pending, label |  |  |  |
| Removed | FX/Nameplates.lua:249 | pending, label |  |  |  |
| Sweep | FX/Nameplates.lua:259 | pending, label |  |  |  |
| Ring | FX/Emblem.lua:75 | label |  |  |  |
| a small portal just above the name, quicker | FX/Emblem.lua:75 | sentence |  |  | glossary: portal |
| Orb | FX/Emblem.lua:76 | label |  |  |  |
| Wuber's portal, bigger and higher up | FX/Emblem.lua:76 | sentence |  |  | glossary: portal |
| Spark | FX/Emblem.lua:77 | label |  |  |  |
| a small faint portal, slow | FX/Emblem.lua:77 | sentence |  |  | glossary: portal |
| custom portal | FX/Emblem.lua:532 | label |  |  | glossary: portal |
| flat ring (the portal art didn't load) | FX/Emblem.lua:533 | sentence |  |  | glossary: portal |
| Pioneer emblem look %s. | FX/Emblem.lua:556 | format | s |  |  |
| Preview on: %s (%s colour, look %s). Only you see it; it ends in two minutes. /wuber emblem stop ends it now. | FX/Emblem.lua:561 | format | s s s |  |  |
| Preview off. | FX/Emblem.lua:563 (+1) | sentence |  |  |  |
| Pioneer emblems over heads: off. | FX/Emblem.lua:572 | sentence |  |  |  |
| Pioneer emblems over heads: on. | FX/Emblem.lua:572 | sentence |  |  |  |
| You aren't on the Pioneer list, so you have no emblem to hide. | FX/Emblem.lua:575 | sentence |  |  |  |
| Your Pioneer emblem is hidden, for you and for others with Wuber. | FX/Emblem.lua:581 | sentence |  |  |  |
| Your Pioneer emblem shows again. | FX/Emblem.lua:581 | sentence |  |  |  |
| Your Pioneer emblem: hidden. /wuber emblem mine on&#124;off | FX/Emblem.lua:583 | sentence |  |  |  |
| Your Pioneer emblem: showing. /wuber emblem mine on&#124;off | FX/Emblem.lua:583 | sentence |  |  |  |
| Pioneer emblems: off, look %s. Art: %s. | FX/Emblem.lua:587 | format | s s |  |  |
| Pioneer emblems: on, look %s. Art: %s. | FX/Emblem.lua:587 | format | s s |  |  |
| /wuber emblem 1&#124;2&#124;3 picks the look; /wuber emblem preview [driver] shows it over your head; on&#124;off; mine on&#124;off. | FX/Emblem.lua:588 | sentence |  |  | glossary: driver |
| Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page. Nothing is sent; players' names are left out. | UI/Bug.lua:34 | sentence |  |  |  |
| Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page. Nothing is sent; players' names are left out. It includes the chat lines you marked as wrong invites, with names removed. | UI/Bug.lua:35 | sentence |  |  |  |
| What happened? | UI/Bug.lua:692 (+1) | sentence |  |  |  |
| What did you do, and what went wrong? | UI/Bug.lua:694 | sentence |  |  |  |
| Type what you did and what went wrong. It goes into the report below. Names are left out. | UI/Bug.lua:697 | sentence |  |  |  |
| Your report | UI/Bug.lua:698 (+1) | label |  |  |  |
| Click it to select it all, then press Ctrl+C to copy. Paste it in the comments on Wuber's CurseForge page. | UI/Bug.lua:707 | sentence |  |  |  |
| Select all | UI/Bug.lua:708 | label |  |  |  |
| Selects the whole report. Then press Ctrl+C to copy it. Paste it in the comments on Wuber's CurseForge page. | UI/Bug.lua:709 | sentence |  |  |  |
| SUMMON PORTAL | UI/Bug.lua:240 | pending, label |  |  | glossary: portal, summon |
| alert character | UI/Bug.lua:272 | pending, label |  |  |  |
| not driving | UI/Bug.lua:281 | pending, label |  |  |  |
| blocked actions | UI/Bug.lua:370 | pending, label |  |  |  |
| other addons | UI/Bug.lua:370 | pending, label |  |  |  |
| perf probe | UI/Bug.lua:370 | pending, label |  |  |  |
| changed settings | UI/Bug.lua:371 | pending, label |  |  |  |
| wrong invites | UI/Bug.lua:371 | pending, label |  |  |  |
| Wuber bug report | UI/Bug.lua:450 | pending, label |  |  |  |
| What happened: | UI/Bug.lua:460 | pending, sentence |  |  |  |
| (not filled in) | UI/Bug.lua:462 | pending, label |  |  |  |
| Errors (last 10): | UI/Bug.lua:464 | pending, sentence |  |  |  |
| Events (last 20): | UI/Bug.lua:473 | pending, sentence |  |  |  |
| Blocked actions (last 5, the Wuber code that made the call): | UI/Bug.lua:483 | pending, sentence |  |  |  |
|  (the last Wuber call before it) | UI/Bug.lua:486 | pending, sentence |  |  |  |
| Wuber calls the game may refuse (last 5): | UI/Bug.lua:489 | pending, sentence |  |  |  |
|   none recorded | UI/Bug.lua:490 | pending, label |  |  |  |
| Wrong invites (last 10): | UI/Bug.lua:499 | pending, sentence |  |  |  |
| Changed settings: | UI/Bug.lua:506 | pending, sentence |  |  |  |
| Other addons: unknown | UI/Bug.lua:515 | pending, label |  |  |  |
| The Wuber window isn't loaded. | UI/Commands.lua:47 | sentence |  |  |  |
| The bug report isn't loaded. Restart the game to finish updating Wuber. | UI/Commands.lua:68 | sentence |  |  |  |
| You drive with %s. Use its own window. | UI/Commands.lua:75 | format | s |  |  |
| Set up driving in the Drive tab first (%s): pick the Warlock who summons for you. | UI/Commands.lua:85 | format | s |  | glossary: summon, warlock |
| You can't drive right now. | UI/Commands.lua:87 | sentence |  |  |  |
| Driver mode isn't loaded, so riders can't see you yet. | UI/Commands.lua:92 | sentence |  |  | glossary: driver, rider |
| You're online as a driver at %s. | UI/Commands.lua:94 | format | s |  | glossary: driver |
| You're not on the Wuber network yet, so riders can't see you unless your community is joined. | UI/Commands.lua:95 | sentence |  |  | glossary: rider |
| You're offline. | UI/Commands.lua:97 | sentence |  |  |  |
| %s sets your price. | UI/Commands.lua:141 | format | s |  |  |
| Your price is %s. Change it with %s. | UI/Commands.lua:146 | format | s s |  |  |
| That isn't a price. Try %s or %s. | UI/Commands.lua:151 | format | s s |  |  |
| The lowest fare on Wuber is %s. A driver's time is worth it. | UI/Commands.lua:155 | format | s |  | glossary: driver, fare |
| The highest fare on Wuber is %s. | UI/Commands.lua:159 | format | s |  | glossary: fare |
| Your price is now %s. | UI/Commands.lua:167 | format | s |  |  |
| Drivers have been asked to check in. | UI/Commands.lua:173 | sentence |  |  | glossary: driver |
| You're not on the Wuber network yet. | UI/Commands.lua:175 | sentence |  |  |  |
| Wait %s s before asking again. | UI/Commands.lua:177 | format | s |  |  |
| Tips are on. | UI/Commands.lua:205 | sentence |  |  | glossary: tip |
| Update notes: off. | UI/Commands.lua:216 | sentence |  |  |  |
| Update notes: on. | UI/Commands.lua:216 | sentence |  |  |  |
| Nothing is hidden right now. | UI/Commands.lua:240 | sentence |  |  |  |
| Hidden right now, and why: | UI/Commands.lua:243 | sentence |  |  |  |
| version %s. | UI/Commands.lua:260 | format | s |  |  |
| Driving: with %s. | UI/Commands.lua:273 | format | s |  |  |
| Driving: online at %s. Requests waiting: %s. | UI/Commands.lua:275 | format | s s |  |  |
| Driving: offline. | UI/Commands.lua:277 | sentence |  |  |  |
| Your ride: %s, %s with %s. | UI/Commands.lua:281 | format | s s s |  | glossary: ride |
| Messages: %s sent, %s heard, %s failed, %s waiting. | UI/Commands.lua:284 | format | s s s s |  |  |
| Drawing windows | UI/Commands.lua:408 (+1) | label |  |  |  |
| Pictures | UI/Commands.lua:435 | label |  |  |  |
| Fonts | UI/Commands.lua:456 | label |  |  |  |
| Animations | UI/Commands.lua:491 | label |  |  |  |
| Your position on the map | UI/Commands.lua:517 | label |  |  |  |
| Distances (time saved, map pins) | UI/Commands.lua:518 | sentence |  |  |  |
| Wuber network | UI/Commands.lua:523 | label |  |  |  |
| Network channel joined | UI/Commands.lua:533 | label |  |  |  |
| not joined yet (or 10 channels already) | UI/Commands.lua:533 | sentence |  |  |  |
| Invites and groups | UI/Commands.lua:534 | label |  |  | glossary: group |
| test heading: Summons | UI/Commands.lua:539 | context |  |  | glossary: summon |
| Money and where you are | UI/Commands.lua:542 | label |  |  |  |
| Request buttons | UI/Commands.lua:550 | label |  |  |  |
| Accept the driver's invite for you | UI/Commands.lua:552 | sentence |  |  | glossary: driver |
| the game refused it on this version (you click Accept invite instead) | UI/Commands.lua:553 | sentence |  |  |  |
| the game refused it on this version | UI/Commands.lua:557 | sentence |  |  |  |
| Crowns over heads (nameplates) | UI/Commands.lua:558 | sentence |  |  |  |
| All %s checks passed. | UI/Commands.lua:571 | format | s |  |  |
| %s of %s checks failed: %s | UI/Commands.lua:573 | format | s s s |  |  |
| Advanced mode: off. | UI/Commands.lua:606 | sentence |  |  |  |
| Advanced mode: on. | UI/Commands.lua:606 | sentence |  |  |  |
| Restart the game to finish updating Wuber. | UI/Commands.lua:674 | sentence |  |  |  |
| Open or close Wuber | UI/Commands.lua:698 | label |  |  |  |
| Why | UI/Commands.lua:223 (+6) | pending, label |  |  |  |
| Wuber summons Ratchet 50s | UI/Commands.lua:441 | pending, sentence |  |  | glossary: summon |
| C_Map world positions | UI/Commands.lua:518 | pending, label |  |  |  |
| Request | UI/Commands.lua:628 | pending, label |  |  |  |
| Send | UI/Commands.lua:628 | pending, label |  |  |  |
| Text | UI/Commands.lua:629 | pending, label |  |  |  |
| Command | UI/Commands.lua:630 | pending, label |  |  |  |
| Readiness | UI/Commands.lua:631 | pending, label |  |  |  |
| Bug | UI/Commands.lua:636 | pending, label |  |  |  |
| BINDING_NAME_CLICK WuberDriveButton:LeftButton | UI/Commands.lua:700 | pending, sentence |  |  |  |
| Wuber Eats is unavailable on this client | Eats/Switch.lua:45 (+2) | sentence |  |  |  |
| Wuber Eats is unavailable on this client (it hit an error) | Eats/Switch.lua:45 (+1) | sentence |  |  |  |
| Wuber Eats is on. | Eats/Switch.lua:47 | sentence |  |  |  |
| Conjured food | Eats/Items.lua:107 (+3) | label |  |  |  |
| Conjured water | Eats/Items.lua:107 (+3) | label |  |  |  |
| Ready now | Eats/Items.lua:145 (+1) | label |  |  |  |
| No answer from this Mage | Eats/Order.lua:51 | label |  |  | glossary: mage |
| Orders aren't getting through on this client | Eats/Order.lua:52 | sentence |  |  |  |
| Your Mage switched Eats off | Eats/Order.lua:53 | sentence |  |  | glossary: mage |
| Order cancelled | Eats/Order.lua:54 | label |  |  |  |
| Your Mage cancelled the order | Eats/Order.lua:55 | sentence |  |  | glossary: mage |
| Your Mage couldn't reach you. The order ended. | Eats/Order.lua:56 | sentence |  |  | glossary: mage |
| Your Mage handed the order back. Choose another Mage. | Eats/Order.lua:57 | sentence |  |  | glossary: mage |
| The order ran out of time | Eats/Order.lua:58 | sentence |  |  |  |
| Delivered | Eats/Order.lua:59 | label |  |  |  |
| The buyer cancelled the order | Eats/Order.lua:60 | sentence |  |  |  |
| Accepted. The buyer is waiting for you. | Eats/Order.lua:61 | sentence |  |  |  |
| Try again | Eats/Order.lua:62 | label |  |  |  |
| Hand over to another Mage | Eats/Order.lua:63 | sentence |  |  | glossary: mage |
| %s ordered food or water. Open Wuber to answer. | Eats/Order.lua:452 | format | s |  |  |
| %s ordered. Open Wuber to answer. | Eats/Order.lua:453 | format | s |  |  |
| %s accepted. Your Mage is on the way. | Eats/Order.lua:548 | format | s |  | glossary: mage |
| %s declined the order | Eats/Order.lua:549 | format | s |  |  |
| %s is busy right now | Eats/Order.lua:550 | format | s |  |  |
| %s is out of stock | Eats/Order.lua:551 | format | s |  |  |
| %d stack ready, conjure %d more | Eats/Order.lua:576 | plural | d d |  |  |
| %d stacks ready, conjure %d more | Eats/Order.lua:576 | plural | d d |  |  |
| conjure %d | Eats/Order.lua:578 | format | d |  |  |
| %s in %s · level %d | Eats/Order.lua:597 | format | s s d |  | glossary: level |
| %s in %s | Eats/Order.lua:599 | format | s s |  |  |
| Fee: %s | Eats/Order.lua:601 | format | s |  |  |
| Right-click %s's portrait, then Trade. | Eats/Handover.lua:92 | format | s |  |  |
| Type %s | Eats/Handover.lua:93 | format | s |  |  |
| Check the trade: %s needs level %d. | Eats/Handover.lua:377 | format | s d |  | glossary: level |
| You ordered %s. | Eats/Handover.lua:382 | format | s |  |  |
| Position not shared by the game here | Eats/Track.lua:42 | sentence |  |  |  |
| Your Mage's position stopped arriving. | Eats/Track.lua:43 | sentence |  |  | glossary: mage |
| Your Mage is somewhere without a map. Probably a boat. | Eats/Track.lua:44 | sentence |  |  | glossary: boat, mage |
| This is really where your Mage is. We checked. | Eats/Track.lua:45 | sentence |  |  | glossary: mage |
| Your Mage has stopped. Probably drinking their own stock. | Eats/Track.lua:46 | sentence |  |  | glossary: mage |
| Your courier is exploring new business opportunities. | Eats/Track.lua:47 | sentence |  |  |  |
| Your Mage is nearby. Try to look like the one who ordered water. | Eats/Track.lua:48 | sentence |  |  | glossary: mage |
| About %d yards. About %d min (a guess). | Eats/Track.lua:243 | format | d d |  |  |
| Your Mage is in %s | Eats/Track.lua:274 | format | s |  | glossary: mage |
| Last seen %s ago | Eats/Track.lua:279 | format | s |  |  |
| Your Mage: %s | Eats/Track.lua:288 | format | s |  | glossary: mage |
| Your Mage took a shortcut through %s. | Eats/Track.lua:305 | format | s |  | glossary: mage |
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
| Details | UI/Eats/Card.lua:34 | label |  |  |  |
| Thirsty? A Mage can bring it. | UI/Eats/Card.lua:35 | sentence |  |  | glossary: mage |
| The game didn't answer an addon message check. | UI/Eats/Card.lua:41 | sentence |  |  |  |
| The game didn't answer an item check. | UI/Eats/Card.lua:42 | sentence |  |  | glossary: item |
| The game didn't answer a class check. | UI/Eats/Card.lua:43 | sentence |  |  |  |
| %d Mage delivering | UI/Eats/Card.lua:177 | plural | d |  | glossary: mage |
| %d Mages delivering | UI/Eats/Card.lua:177 | plural | d |  | glossary: mage |
| Sign up as a Mage courier | UI/Eats/Console.lua:32 | sentence |  |  | glossary: mage |
| Delivering: on | UI/Eats/Console.lua:33 | label |  |  |  |
| Delivering: off | UI/Eats/Console.lua:34 | label |  |  |  |
| Water ready | UI/Eats/Console.lua:35 | label |  |  |  |
| Food ready | UI/Eats/Console.lua:36 | label |  |  |  |
| Fee per order | UI/Eats/Console.lua:37 | label |  |  |  |
| Advertise deliveries | UI/Eats/Console.lua:41 | label |  |  |  |
| You can make | UI/Eats/Console.lua:42 | label |  |  |  |
| In your bags | UI/Eats/Console.lua:43 | label |  |  |  |
| Water: up to %s | UI/Eats/Console.lua:243 | format | s |  |  |
| Food: up to %s | UI/Eats/Console.lua:246 | format | s |  |  |
| No Mages are delivering right now | UI/Eats/Shop.lua:33 | sentence |  |  | glossary: mage |
| In your zone | UI/Eats/Shop.lua:34 | label |  |  | glossary: zone |
| Your Mage comes to you. Your spot is shared with them until the order ends. | UI/Eats/Shop.lua:35 | sentence |  |  | glossary: mage |
| Up to 6 stacks (one trade) | UI/Eats/Shop.lua:36 | sentence |  |  |  |
| Add a stack | UI/Eats/Shop.lua:37 | label |  |  |  |
| Take a stack off | UI/Eats/Shop.lua:38 | label |  |  |  |
| Order | UI/Eats/Shop.lua:39 | label |  |  |  |
| Decline | UI/Eats/Shop.lua:44 | label |  |  |  |
| Can't reach them | UI/Eats/Shop.lua:45 | label |  |  |  |
| Water | UI/Eats/Shop.lua:46 | label |  |  |  |
| Food | UI/Eats/Shop.lua:47 | label |  |  |  |
| Best for your level | UI/Eats/Shop.lua:48 | label |  |  | glossary: level |
| This Mage's best | UI/Eats/Shop.lua:49 | label |  |  | glossary: mage |
| Made to order | UI/Eats/Shop.lua:51 | label |  |  |  |
| This Mage hasn't said what they can make. | UI/Eats/Shop.lua:52 | sentence |  |  | glossary: mage |
| Stronger | UI/Eats/Shop.lua:53 | label |  |  |  |
| Weaker | UI/Eats/Shop.lua:54 | label |  |  |  |
| You already have an order | UI/Eats/Shop.lua:61 (+1) | sentence |  |  |  |
| Wait %d s before ordering again | UI/Eats/Shop.lua:62 (+1) | format | d |  |  |
| Too many orders. Try again in a few minutes. | UI/Eats/Shop.lua:63 (+1) | sentence |  |  |  |
| The game didn't say which zone you're in | UI/Eats/Shop.lua:64 (+1) | sentence |  |  | glossary: zone |
| That Mage isn't delivering any more | UI/Eats/Shop.lua:65 (+2) | sentence |  |  | glossary: mage |
| Rank %d | UI/Eats/Shop.lua:197 | format | d |  |  |
| %s · level %d+ | UI/Eats/Shop.lua:388 | format | s d |  | glossary: level |
| Open trade | UI/Eats/Handover.lua:33 | label |  |  |  |
| Get close first | UI/Eats/Handover.lua:34 | label |  |  |  |
| The game refused the trade | UI/Eats/Handover.lua:35 | sentence |  |  |  |
| I got it | UI/Eats/Handover.lua:36 | label |  |  |  |
| Rate your delivery | UI/Eats/Handover.lua:37 | label |  |  |  |
| Order again | UI/Eats/Handover.lua:40 | label |  |  |  |
| Quick delivery | UI/Eats/Handover.lua:45 | label |  |  |  |
| Friendly Mage | UI/Eats/Handover.lua:46 | label |  |  | glossary: mage |
