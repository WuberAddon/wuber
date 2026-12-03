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

2349 keys (ruRU has 1 more: the plural few forms).

| key | where | kind | places | max | notes |
|---|---|---|---|---|---|
| The game client is in English: Wuber shows English. | Core/Locale.lua:260 | sentence |  |  |  |
| Language test on: Wuber shows %s (%s). /wuber language off goes back to English. | Core/Locale.lua:262 | format | s s |  |  |
| Language test on: Wuber shows %s (%s) after a /reload. | Core/Locale.lua:264 | format | s s |  |  |
| Wuber shows English: %s (%s) is not switched on yet. /wuber language on tries it. | Core/Locale.lua:266 | format | s s |  |  |
| Bronze | Core/Stats.lua:161 (+2) | pending, label |  |  |  |
| Gold | Core/Stats.lua:161 (+1) | pending, label |  |  |  |
| Silver | Core/Stats.lua:161 (+2) | pending, label |  |  |  |
| New rider | Core/Stats.lua:177 (+2) | pending, label |  |  | glossary: rider |
| Learner | Core/Stats.lua:201 | pending, label |  |  |  |
| Cabbie | Core/Stats.lua:202 | pending, label |  |  |  |
| Black Cab | Core/Stats.lua:203 | pending, label |  |  |  |
| Chauffeur | Core/Stats.lua:204 | pending, label |  |  |  |
| Has The Knowledge | Core/Stats.lua:205 (+1) | pending, label |  |  |  |
| First Ride | Core/Stats.lua:223 | pending, label |  |  | glossary: ride |
| Take your first ride. | Core/Stats.lua:223 | pending, sentence |  |  | glossary: ride |
| 5 Rides | Core/Stats.lua:224 | pending, label |  |  | glossary: ride |
| Take 5 rides. | Core/Stats.lua:224 | pending, sentence |  |  | glossary: ride |
| 10 Rides | Core/Stats.lua:225 | pending, label |  |  | glossary: ride |
| Take 10 rides. | Core/Stats.lua:225 | pending, sentence |  |  | glossary: ride |
| 25 Rides | Core/Stats.lua:226 | pending, label |  |  | glossary: ride |
| Take 25 rides. | Core/Stats.lua:226 | pending, sentence |  |  | glossary: ride |
| 50 Rides | Core/Stats.lua:227 | pending, label |  |  | glossary: ride |
| Take 50 rides. | Core/Stats.lua:227 | pending, sentence |  |  | glossary: ride |
| 100 Rides | Core/Stats.lua:228 | pending, label |  |  | glossary: ride |
| Take 100 rides. | Core/Stats.lua:228 | pending, sentence |  |  | glossary: ride |
| Explorer | Core/Stats.lua:229 | pending, label |  |  |  |
| Ride to 5 different places. | Core/Stats.lua:229 | pending, sentence |  |  | glossary: ride |
| Globetrotter | Core/Stats.lua:230 | pending, label |  |  |  |
| Ride to 10 different places. | Core/Stats.lua:230 | pending, sentence |  |  | glossary: ride |
| Ride to 20 different places. | Core/Stats.lua:231 | pending, sentence |  |  | glossary: ride |
| World Walker | Core/Stats.lua:231 | pending, label |  |  |  |
| Hour Saver | Core/Stats.lua:232 | pending, label |  |  |  |
| Save an hour of flying in total. | Core/Stats.lua:232 | pending, sentence |  |  |  |
| Day Saver | Core/Stats.lua:233 | pending, label |  |  |  |
| Save a whole day of flying in total. | Core/Stats.lua:233 | pending, sentence |  |  |  |
| Loyal | Core/Stats.lua:234 | pending, label |  |  |  |
| Take 5 rides with the same driver. | Core/Stats.lua:234 | pending, sentence |  |  | glossary: driver, ride |
| Night Owl | Core/Stats.lua:235 | pending, label |  |  |  |
| Take a ride between midnight and 5 am. | Core/Stats.lua:235 | pending, sentence |  |  | glossary: ride |
| Ride on a Saturday and the Sunday after it. | Core/Stats.lua:236 | pending, sentence |  |  | glossary: ride |
| Weekend Warrior | Core/Stats.lua:236 | pending, label |  |  |  |
| Unknown | Core/Runtime.lua:254 (+7) | pending, label |  |  |  |
| the game blocked one of Wuber's actions. | Core/Runtime.lua:578 | pending, sentence |  |  |  |
| Sl | Core/Perf.lua:80 | pending, label |  |  |  |
| Perf (%.1fs, %s, %d calls): | Core/Perf.lua:132 | pending, format | f s d |  |  |
| Top total: | Core/Perf.lua:149 | pending, sentence |  |  |  |
|   %d. %s %.1fms (x%d) | Core/Perf.lua:152 (+1) | pending, format | d s f d |  |  |
| Top worst: | Core/Perf.lua:154 | pending, sentence |  |  |  |
| Performance probe: on (auto-off in 10 min). | Core/Perf.lua:172 | pending, sentence |  |  |  |
| Performance probe: off. | Core/Perf.lua:176 | pending, sentence |  |  |  |
| April | Core/Wrapped.lua:27 | pending, label |  |  |  |
| August | Core/Wrapped.lua:27 | pending, label |  |  |  |
| February | Core/Wrapped.lua:27 | pending, label |  |  |  |
| January | Core/Wrapped.lua:27 | pending, label |  |  |  |
| July | Core/Wrapped.lua:27 | pending, label |  |  |  |
| June | Core/Wrapped.lua:27 | pending, label |  |  |  |
| March | Core/Wrapped.lua:27 | pending, label |  |  |  |
| May | Core/Wrapped.lua:27 | pending, label |  |  |  |
| September | Core/Wrapped.lua:27 | pending, label |  |  |  |
| December | Core/Wrapped.lua:28 | pending, label |  |  |  |
| November | Core/Wrapped.lua:28 | pending, label |  |  |  |
| October | Core/Wrapped.lua:28 | pending, label |  |  |  |
| Update notice: not in combat. | Net/Update.lua:248 | pending, sentence |  |  |  |
| Update notice: waits for another message to close. | Net/Update.lua:249 | pending, sentence |  |  |  |
| Update notice: not during a ride. | Net/Update.lua:250 | pending, sentence |  |  | glossary: ride |
| Update notice: not while you are summoning. | Net/Update.lua:251 | pending, sentence |  |  |  |
| not available (no C_Club) | Net/Community.lua:249 | pending, sentence |  |  |  |
| not a member of the Wuber community | Net/Community.lua:251 | pending, sentence |  |  |  |
| , switched off | Net/Community.lua:259 | pending, label |  |  |  |
| Community: not available in this game. | Net/Community.lua:305 | pending, sentence |  |  |  |
| Community: not joined. | Net/Community.lua:306 | pending, sentence |  |  |  |
| Community: joined. | Net/Community.lua:309 | pending, sentence |  |  |  |
| another addon | Net/Beacons.lua:342 (+4) | pending, label |  |  |  |
| by boat | Net/Rides.lua:221 (+3) | pending, label |  |  | glossary: boat |
| by zeppelin | Net/Rides.lua:221 (+3) | pending, label |  |  |  |
| Sorry, I have to cancel - thanks anyway | Net/Rides.lua:338 (+1) | pending, sentence |  |  |  |
| Nothing to pay. | Net/Rides.lua:756 | pending, sentence |  |  |  |
| There's no ride to pay for. | Net/Rides.lua:764 | pending, sentence |  |  | glossary: ride |
| Pay once you've arrived. | Net/Rides.lua:765 | pending, sentence |  |  |  |
| Wait for your driver to open a trade. | Net/Rides.lua:766 | pending, sentence |  |  | glossary: driver |
| That trade isn't with your driver. | Net/Rides.lua:769 (+1) | pending, sentence |  |  | glossary: driver |
| This ride costs nothing, so there is nothing to pay. | Net/Rides.lua:774 | pending, sentence |  |  | glossary: ride |
| Leave combat first. | Net/Rides.lua:780 | pending, sentence |  |  |  |
| Trade complete. | Net/Rides.lua:883 | pending, sentence |  |  |  |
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
| 1 driver by whisper | Net/Outreach.lua:460 | pending, label |  |  | glossary: driver, whisper |
| Network: not joined. Requests still work by whisper. | Net/Outreach.lua:466 (+1) | pending, sentence |  |  | glossary: whisper |
| realm unknown | Net/Outreach.lua:481 | pending, label |  |  |  |
| by whisper | Net/Outreach.lua:482 | pending, label |  |  | glossary: whisper |
| in the community | Net/Outreach.lua:482 | pending, label |  |  |  |
| on the channel | Net/Outreach.lua:482 | pending, label |  |  |  |
| Amber | Net/Portal.lua:161 | pending, label |  |  |  |
| Azure | Net/Portal.lua:161 | pending, label |  |  |  |
| Copper | Net/Portal.lua:161 | pending, label |  |  |  |
| Crimson | Net/Portal.lua:161 | pending, label |  |  |  |
| Golden | Net/Portal.lua:161 | pending, label |  |  |  |
| Jade | Net/Portal.lua:161 | pending, label |  |  |  |
| Violet | Net/Portal.lua:161 | pending, label |  |  |  |
| Cobalt | Net/Portal.lua:162 | pending, label |  |  |  |
| Coral | Net/Portal.lua:162 | pending, label |  |  |  |
| Emerald | Net/Portal.lua:162 | pending, label |  |  |  |
| Indigo | Net/Portal.lua:162 | pending, label |  |  |  |
| Ivory | Net/Portal.lua:162 | pending, label |  |  |  |
| Scarlet | Net/Portal.lua:162 | pending, label |  |  |  |
| Teal | Net/Portal.lua:162 | pending, label |  |  |  |
| Mossy | Net/Portal.lua:163 | pending, label |  |  |  |
| Opal | Net/Portal.lua:163 | pending, label |  |  |  |
| Pearl | Net/Portal.lua:163 | pending, label |  |  |  |
| Ruby | Net/Portal.lua:163 | pending, label |  |  |  |
| Russet | Net/Portal.lua:163 | pending, label |  |  |  |
| Saffron | Net/Portal.lua:163 | pending, label |  |  |  |
| Sapphire | Net/Portal.lua:163 | pending, label |  |  |  |
| Topaz | Net/Portal.lua:163 | pending, label |  |  |  |
| Brave | Net/Portal.lua:164 | pending, label |  |  |  |
| Breezy | Net/Portal.lua:164 | pending, label |  |  |  |
| Frosty | Net/Portal.lua:164 | pending, label |  |  |  |
| Gentle | Net/Portal.lua:164 | pending, label |  |  |  |
| Mellow | Net/Portal.lua:164 | pending, label |  |  |  |
| Misty | Net/Portal.lua:164 | pending, label |  |  |  |
| Starry | Net/Portal.lua:164 | pending, label |  |  |  |
| Sunny | Net/Portal.lua:164 | pending, label |  |  |  |
| Clever | Net/Portal.lua:165 | pending, label |  |  |  |
| Jolly | Net/Portal.lua:165 | pending, label |  |  |  |
| Lucky | Net/Portal.lua:165 | pending, label |  |  |  |
| Merry | Net/Portal.lua:165 | pending, label |  |  |  |
| Nimble | Net/Portal.lua:165 | pending, label |  |  |  |
| Plucky | Net/Portal.lua:165 | pending, label |  |  |  |
| Quiet | Net/Portal.lua:165 | pending, label |  |  |  |
| Swift | Net/Portal.lua:165 | pending, label |  |  |  |
| Bright | Net/Portal.lua:166 | pending, label |  |  |  |
| Calm | Net/Portal.lua:166 | pending, label |  |  |  |
| Cosy | Net/Portal.lua:166 | pending, label |  |  |  |
| Happy | Net/Portal.lua:166 | pending, label |  |  |  |
| Kind | Net/Portal.lua:166 | pending, label |  |  |  |
| Proud | Net/Portal.lua:166 | pending, label |  |  |  |
| Sleepy | Net/Portal.lua:166 | pending, label |  |  |  |
| Witty | Net/Portal.lua:166 | pending, label |  |  |  |
| Arcane | Net/Portal.lua:167 | pending, label |  |  |  |
| Bold | Net/Portal.lua:167 (+1) | pending, label |  |  |  |
| Dusky | Net/Portal.lua:167 | pending, label |  |  |  |
| Lunar | Net/Portal.lua:167 | pending, label |  |  |  |
| Rosy | Net/Portal.lua:167 | pending, label |  |  |  |
| Snowy | Net/Portal.lua:167 | pending, label |  |  |  |
| Solar | Net/Portal.lua:167 | pending, label |  |  |  |
| Stormy | Net/Portal.lua:167 | pending, label |  |  |  |
| Cheery | Net/Portal.lua:168 | pending, label |  |  |  |
| Dapper | Net/Portal.lua:168 | pending, label |  |  |  |
| Leafy | Net/Portal.lua:168 | pending, label |  |  |  |
| Noble | Net/Portal.lua:168 | pending, label |  |  |  |
| Sandy | Net/Portal.lua:168 | pending, label |  |  |  |
| Steady | Net/Portal.lua:168 | pending, label |  |  |  |
| Velvet | Net/Portal.lua:168 | pending, label |  |  |  |
| Wise | Net/Portal.lua:168 | pending, label |  |  |  |
| Gryphon | Net/Portal.lua:171 | pending, label |  |  |  |
| Kodo | Net/Portal.lua:171 | pending, label |  |  |  |
| Murloc | Net/Portal.lua:171 | pending, label |  |  |  |
| Otter | Net/Portal.lua:171 | pending, label |  |  |  |
| Owl | Net/Portal.lua:171 | pending, label |  |  |  |
| Raptor | Net/Portal.lua:171 | pending, label |  |  |  |
| Turtle | Net/Portal.lua:171 | pending, label |  |  |  |
| Wyvern | Net/Portal.lua:171 | pending, label |  |  |  |
| Bear | Net/Portal.lua:172 | pending, label |  |  |  |
| Beetle | Net/Portal.lua:172 | pending, label |  |  |  |
| Fox | Net/Portal.lua:172 | pending, label |  |  |  |
| Hare | Net/Portal.lua:172 | pending, label |  |  |  |
| Hawk | Net/Portal.lua:172 | pending, label |  |  |  |
| Moth | Net/Portal.lua:172 | pending, label |  |  |  |
| Stag | Net/Portal.lua:172 | pending, label |  |  |  |
| Wolf | Net/Portal.lua:172 | pending, label |  |  |  |
| Crab | Net/Portal.lua:173 | pending, label |  |  |  |
| Drake | Net/Portal.lua:173 | pending, label |  |  |  |
| Frog | Net/Portal.lua:173 | pending, label |  |  |  |
| Seal | Net/Portal.lua:173 | pending, label |  |  |  |
| Sprite | Net/Portal.lua:173 | pending, label |  |  |  |
| Toad | Net/Portal.lua:173 | pending, label |  |  |  |
| Whelp | Net/Portal.lua:173 | pending, label |  |  |  |
| Wisp | Net/Portal.lua:173 | pending, label |  |  |  |
| Furbolg | Net/Portal.lua:174 | pending, label |  |  |  |
| Gnome | Net/Portal.lua:174 | pending, label |  |  |  |
| Mammoth | Net/Portal.lua:174 | pending, label |  |  |  |
| Moonkin | Net/Portal.lua:174 | pending, label |  |  |  |
| Panda | Net/Portal.lua:174 | pending, label |  |  |  |
| Strider | Net/Portal.lua:174 | pending, label |  |  |  |
| Treant | Net/Portal.lua:174 | pending, label |  |  |  |
| Yak | Net/Portal.lua:174 | pending, label |  |  |  |
| Badger | Net/Portal.lua:175 | pending, label |  |  |  |
| Crane | Net/Portal.lua:175 | pending, label |  |  |  |
| Heron | Net/Portal.lua:175 | pending, label |  |  |  |
| Lynx | Net/Portal.lua:175 | pending, label |  |  |  |
| Robin | Net/Portal.lua:175 | pending, label |  |  |  |
| Sparrow | Net/Portal.lua:175 | pending, label |  |  |  |
| Squirrel | Net/Portal.lua:175 | pending, label |  |  |  |
| Swan | Net/Portal.lua:175 | pending, label |  |  |  |
| Elekk | Net/Portal.lua:176 | pending, label |  |  |  |
| Kitten | Net/Portal.lua:176 | pending, label |  |  |  |
| Mouse | Net/Portal.lua:176 | pending, label |  |  |  |
| Nightsaber | Net/Portal.lua:176 | pending, label |  |  |  |
| Phoenix | Net/Portal.lua:176 | pending, label |  |  |  |
| Pony | Net/Portal.lua:176 | pending, label |  |  |  |
| Rabbit | Net/Portal.lua:176 | pending, label |  |  |  |
| Talbuk | Net/Portal.lua:176 | pending, label |  |  |  |
| Lizard | Net/Portal.lua:177 | pending, label |  |  |  |
| Lobster | Net/Portal.lua:177 | pending, label |  |  |  |
| Parrot | Net/Portal.lua:177 | pending, label |  |  |  |
| Penguin | Net/Portal.lua:177 | pending, label |  |  |  |
| Raven | Net/Portal.lua:177 | pending, label |  |  |  |
| Snail | Net/Portal.lua:177 | pending, label |  |  |  |
| Tiger | Net/Portal.lua:177 | pending, label |  |  |  |
| Walrus | Net/Portal.lua:177 | pending, label |  |  |  |
| Dragonfly | Net/Portal.lua:178 | pending, label |  |  |  |
| Firefly | Net/Portal.lua:178 | pending, label |  |  |  |
| Goat | Net/Portal.lua:178 | pending, label |  |  |  |
| Hedgehog | Net/Portal.lua:178 | pending, label |  |  |  |
| Owlet | Net/Portal.lua:178 | pending, label |  |  |  |
| Panther | Net/Portal.lua:178 | pending, label |  |  |  |
| Ram | Net/Portal.lua:178 | pending, label |  |  |  |
| Tortoise | Net/Portal.lua:178 | pending, label |  |  |  |
| Driving | Net/Provider.lua:43 (+1) | pending, label |  |  |  |
| Accept | Net/Provider.lua:62 (+1) | pending, label |  |  |  |
| Decline | Net/Provider.lua:67 | pending, label |  |  |  |
| Status | Net/Provider.lua:73 | pending, label |  |  |  |
| Beacon | Net/Provider.lua:78 | pending, label |  |  |  |
| Drivers | Net/Provider.lua:83 | pending, label |  |  | glossary: driver |
| Queue | Net/Provider.lua:96 | pending, label |  |  |  |
| Group Finder (preview) | Net/GroupFinder.lua:39 | pending, label |  |  | glossary: group |
| Find and be found through the game's Group Finder | Net/GroupFinder.lua:40 | pending, sentence |  |  | glossary: group |
| Wuber summons to %s | Net/GroupFinder.lua:41 | pending, format | s |  | glossary: summon |
| You are listed in the Group Finder | Net/GroupFinder.lua:42 | pending, sentence |  |  | glossary: group |
| You are not listed in the Group Finder | Net/GroupFinder.lua:43 | pending, sentence |  |  | glossary: group |
| List me in the Group Finder | Net/GroupFinder.lua:44 | pending, sentence |  |  | glossary: group |
| Remove my listing | Net/GroupFinder.lua:45 | pending, label |  |  |  |
| Search the Group Finder | Net/GroupFinder.lua:46 | pending, label |  |  | glossary: group |
| In the Group Finder, %s | Net/GroupFinder.lua:47 | pending, format | s |  | glossary: group |
| %d more listings mention Wuber: open the Group Finder | Net/GroupFinder.lua:48 | pending, format | d |  | glossary: group |
| You are offline but still listed in the Group Finder | Net/GroupFinder.lua:49 | pending, sentence |  |  | glossary: group |
| Open the Group Finder, go to List yourself, choose the Custom category, pick a Playstyle, click the Note box and type the note below by hand, then List me. | Net/GroupFinder.lua:50 | pending, sentence |  |  | glossary: group |
| No Group Finder category found | Net/GroupFinder.lua:52 | pending, sentence |  |  | glossary: group |
| The Group Finder is not available | Net/GroupFinder.lua:53 | pending, sentence |  |  | glossary: group |
| Mode | Net/Clickers.lua:97 | pending, label |  |  |  |
| Busy | Net/Clickers.lua:101 | pending, label |  |  |  |
| uruuru uruuru | Theme/Tokens.lua:291 | pending, label |  |  |  |
| Classic | Theme/Tokens.lua:848 | pending, label |  |  |  |
| Night-sky violet and gold. | Theme/Tokens.lua:848 | pending, sentence |  |  |  |
| Bright paper cards with dark ink. | Theme/Tokens.lua:861 | pending, sentence |  |  |  |
| Daylight | Theme/Tokens.lua:861 | pending, label |  |  |  |
| Deep charcoal with cool ice-blue highlights. | Theme/Tokens.lua:874 | pending, sentence |  |  |  |
| Night | Theme/Tokens.lua:874 | pending, label |  |  |  |
| Dark obsidian with Warlock fel-green highlights. | Theme/Tokens.lua:887 | pending, sentence |  |  | glossary: warlock |
| Fel | Theme/Tokens.lua:887 | pending, label |  |  |  |
| Ember | Theme/Tokens.lua:900 | pending, label |  |  |  |
| Warm charcoal-brown with copper and amber highlights. | Theme/Tokens.lua:900 | pending, sentence |  |  |  |
| Contrast | Theme/Tokens.lua:913 | pending, label |  |  |  |
| Pure black surfaces with maximum-contrast text. | Theme/Tokens.lua:913 | pending, sentence |  |  |  |
| Parchment | Theme/Tokens.lua:926 | pending, label |  |  |  |
| Warm paper surfaces with rich brown ink. | Theme/Tokens.lua:926 | pending, sentence |  |  |  |
| Deep blue-teal with crisp seafoam highlights. | Theme/Tokens.lua:939 | pending, sentence |  |  |  |
| Ocean | Theme/Tokens.lua:939 | pending, label |  |  |  |
| Rose | Theme/Tokens.lua:952 | pending, label |  |  |  |
| Soft pink paper with deep plum ink. | Theme/Tokens.lua:952 | pending, sentence |  |  |  |
| Stop | Theme/Anim.lua:49 (+7) | pending, label |  |  |  |
| Move | Theme/Anim.lua:209 | pending, label |  |  |  |
| Pop | Theme/Anim.lua:282 (+2) | pending, label |  |  |  |
| Push | Theme/Anim.lua:892 | pending, label |  |  |  |
| Crown | Theme/Widgets.lua:1184 | pending, label |  |  |  |
| Badge | Theme/Widgets.lua:1211 | pending, label |  |  |  |
| Pioneer | Theme/Widgets.lua:1239 | pending, label |  |  |  |
| Pioneer: one of Wuber's first riders | Theme/Widgets.lua:1239 | pending, sentence |  |  | glossary: rider |
| Pioneer Driver | Theme/Widgets.lua:1240 | pending, label |  |  | glossary: driver |
| Pioneer Driver: one of Wuber's first drivers | Theme/Widgets.lua:1240 | pending, sentence |  |  | glossary: driver |
| Close | Theme/Forms.lua:462 (+13) | pending, label |  |  |  |
| Close this without changing anything else. | Theme/Forms.lua:462 | pending, sentence |  |  |  |
| under a minute | UI/Kit.lua:131 (+2) | pending, label |  |  |  |
| your driver | UI/Kit.lua:302 (+1) | pending, label |  |  | glossary: driver |
| your destination | UI/Kit.lua:303 | pending, label |  |  |  |
| would cost  | UI/Kit.lua:400 | pending, label |  |  |  |
| Puts back what was just reset. | UI/Toasts.lua:326 | pending, sentence |  |  |  |
| Click to see this driver and book a ride. | UI/Toasts.lua:413 | pending, sentence |  |  | glossary: driver, ride |
| Click to open Wuber. | UI/Toasts.lua:414 | pending, sentence |  |  |  |
| Undo | UI/Toasts.lua:556 (+1) | pending, label |  |  |  |
| That driver has gone offline | UI/Secure.lua:54 | pending, sentence |  |  | glossary: driver |
| That's you! | UI/Secure.lua:55 | pending, sentence |  |  |  |
| That driver has paused for now | UI/Secure.lua:56 | pending, sentence |  |  | glossary: driver |
| You already have a ride under way | UI/Secure.lua:57 | pending, sentence |  |  | glossary: ride |
| Leave your group first | UI/Secure.lua:58 (+1) | pending, label |  |  | glossary: group |
| The network is unavailable | UI/Secure.lua:59 | pending, sentence |  |  |  |
| You're already there | UI/Secure.lua:60 | pending, label |  |  |  |
| Too late to cancel now | UI/Secure.lua:110 (+1) | pending, label |  |  |  |
| Ride cancelled | UI/Secure.lua:122 (+1) | pending, label |  |  | glossary: ride |
| Ride cancelled. No whisper in combat. | UI/Secure.lua:124 | pending, sentence |  |  | glossary: ride, whisper |
| Ride | UI/Secure.lua:145 (+31) | pending, label |  |  | the rider's tab: the summon they booked (noun); glossary: ride |
| Drive | UI/Secure.lua:154 (+16) | pending, label |  |  | the driver's tab: selling summons (noun) |
| Can't request in combat | UI/Secure.lua:251 | pending, label |  |  |  |
| Couldn't send the request | UI/Secure.lua:258 (+3) | pending, sentence |  |  |  |
| Request sent. No whisper in combat. | UI/Secure.lua:261 (+1) | pending, sentence |  |  | glossary: whisper |
| Share after combat | UI/Secure.lua:430 (+7) | pending, label |  |  |  |
| Not in combat. | UI/Secure.lua:455 (+3) | pending, sentence |  |  |  |
| Warlocks who need people to click their portal. Offer to click for one. | UI/Window.lua:1300 | sentence |  |  | glossary: portal, warlock |
| Find a Warlock and book a summon. | UI/Window.lua:232 | pending, sentence |  |  | glossary: summon, warlock |
| Your rides, your rider level and the milestones you've earned. | UI/Window.lua:233 | pending, sentence |  |  | glossary: level, ride, rider |
| Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews). | UI/Window.lua:234 | pending, sentence |  |  | glossary: crew, driver, summon, warlock |
| Clickers | UI/Window.lua:422 (+1) | pending, label |  |  |  |
| Wuber is simpler now. Everything else is in Settings: Advanced mode. | UI/Window.lua:772 | pending, sentence |  |  |  |
| Settings | UI/Window.lua:883 (+4) | pending, label |  |  |  |
| Every driving option, in plain words, and the rest of Wuber's settings. | UI/Window.lua:884 | pending, sentence |  |  |  |
| Sounds, effects, the map, your time's worth, and a check of your game. | UI/Window.lua:885 | pending, sentence |  |  |  |
| Trips | UI/Window.lua:943 (+5) | pending, label |  |  |  |
| Network offline | UI/Rider/HomeMap.lua:106 | pending, label |  |  |  |
| Back to your ride's screen. | UI/Rider/HomeMap.lua:127 | pending, sentence |  |  | glossary: ride |
| Your ride | UI/Rider/HomeMap.lua:127 (+1) | pending, label |  |  | glossary: ride |
| Wuber founder | UI/Rider/HomeMap.lua:194 (+3) | pending, label |  |  |  |
| Click to request | UI/Rider/HomeMap.lua:199 (+1) | pending, label |  |  |  |
| Click to see this driver | UI/Rider/HomeMap.lua:199 | pending, label |  |  | glossary: driver |
| You | UI/Rider/HomeMap.lua:231 (+5) | pending, label |  |  |  |
| This is where riders see you. You can't book yourself. Click to open the Drive tab. | UI/Rider/HomeMap.lua:238 | pending, sentence |  |  | glossary: rider |
| You, as a driver | UI/Rider/HomeMap.lua:238 (+1) | pending, label |  |  | glossary: driver |
| You're next | UI/Rider/HomeMap.lua:419 (+3) | pending, label |  |  |  |
| Azeroth | UI/Rider/HomeMap.lua:427 | pending, label |  |  |  |
| Eastern Kingdoms | UI/Rider/WorldMap.lua:66 | pending, label |  |  |  |
| Kalimdor | UI/Rider/WorldMap.lua:66 | pending, label |  |  |  |
| A flight master. | UI/Rider/WorldMap.lua:720 | pending, sentence |  |  | glossary: flight master |
| No queue | UI/Rider/WorldMap.lua:757 | pending, label |  |  |  |
|  · busy | UI/Rider/WorldMap.lua:995 (+1) | pending, label |  |  |  |
|  · paused | UI/Rider/WorldMap.lua:995 | pending, label |  |  |  |
| \nClick to see this driver. | UI/Rider/WorldMap.lua:997 | pending, sentence |  |  | glossary: driver |
| your place | UI/Rider/WorldMap.lua:1076 (+1) | pending, label |  |  |  |
| 1 rider wants to go here.  | UI/Rider/WorldMap.lua:1143 | pending, sentence |  |  | glossary: rider |
| Your bounty.  | UI/Rider/WorldMap.lua:1143 | pending, label |  |  | glossary: bounty |
| Boat | UI/Rider/WorldMap.lua:1407 (+1) | pending, label |  |  | glossary: boat |
| Boat or zeppelin | UI/Rider/WorldMap.lua:1407 | pending, label |  |  | glossary: boat |
| Flight | UI/Rider/WorldMap.lua:1411 | pending, label |  |  |  |
| Bounty | UI/Rider/WorldMap.lua:1412 | pending, label |  |  | glossary: bounty |
| Driver | UI/Rider/WorldMap.lua:1412 (+1) | pending, label |  |  | glossary: driver |
| Here | UI/Rider/WorldMap.lua:1501 (+3) | pending, label |  |  |  |
| The zone you're in, with drivers near you. | UI/Rider/WorldMap.lua:1501 | pending, sentence |  |  | glossary: driver, zone |
| Both continents: flight routes, drivers and bounties. | UI/Rider/WorldMap.lua:1502 | pending, sentence |  |  | glossary: driver |
| World | UI/Rider/WorldMap.lua:1502 | pending, label |  |  |  |
| This driver | UI/Rider/Cards.lua:63 (+1) | pending, label |  |  | glossary: driver |
| That driver | UI/Rider/Cards.lua:79 | pending, label |  |  | glossary: driver |
| Favourite | UI/Rider/Cards.lua:107 (+5) | pending, label |  |  |  |
| Remove from your favourites. | UI/Rider/Cards.lua:108 | pending, sentence |  |  |  |
| Add to your favourites: we'll tell you when they come online. | UI/Rider/Cards.lua:109 | pending, sentence |  |  |  |
| Hide this driver | UI/Rider/Cards.lua:128 (+1) | pending, label |  |  | glossary: driver |
| Favourites get a heart, and a note when they come online. | UI/Rider/Cards.lua:139 | pending, sentence |  |  |  |
| You won't see this driver anywhere in Wuber. Settings can show them again. | UI/Rider/Cards.lua:140 | pending, sentence |  |  | glossary: driver |
| Remove favourite | UI/Rider/Cards.lua:163 | pending, label |  |  |  |
| Founder | UI/Rider/Cards.lua:201 (+1) | pending, label |  |  |  |
| The people who made Wuber. Rides with them are the real deal. | UI/Rider/Cards.lua:203 | pending, sentence |  |  | glossary: ride |
| 1 verified summon | UI/Rider/Cards.lua:233 | pending, label |  |  | glossary: summon |
|  Click to book. | UI/Rider/Cards.lua:296 | pending, sentence |  |  |  |
|  Click to book. Right-click to favourite or hide. | UI/Rider/Cards.lua:296 | pending, sentence |  |  |  |
| Hot drop | UI/Rider/Cards.lua:475 (+1) | pending, label |  |  |  |
| The crew | UI/Rider/Cards.lua:475 | pending, label |  |  | glossary: crew |
| Enemy players were seen near the summon spot. | UI/Rider/Cards.lua:477 | pending, sentence |  |  | glossary: summon |
| PvP near the summon | UI/Rider/Cards.lua:492 (+2) | pending, label |  |  | glossary: summon |
| No helpers needed | UI/Rider/Cards.lua:505 (+1) | pending, label |  |  |  |
| Open | UI/Rider/Cards.lua:511 (+9) | pending, label |  |  | a driver's status: open for bookings (adjective, not the verb) |
| Busy · about 2 min | UI/Rider/Cards.lua:514 | pending, label |  |  |  |
| Paused | UI/Rider/Cards.lua:516 (+6) | pending, label |  |  |  |
| Where to? | UI/Rider/Cards.lua:653 (+3) | pending, sentence |  |  |  |
| Type a place, like Undercity or Booty Bay. Only drivers who match are listed. | UI/Rider/Cards.lua:701 | pending, sentence |  |  | glossary: driver |
| Clear | UI/Rider/Cards.lua:702 (+5) | pending, label |  |  |  |
| Clear the search and show every driver. | UI/Rider/Cards.lua:702 | pending, sentence |  |  | glossary: driver |
| Sort: Price | UI/Rider/ListBar.lua:40 | pending, label |  |  |  |
| Sort: Ready now | UI/Rider/ListBar.lua:41 | pending, label |  |  |  |
| Free only | UI/Rider/ListBar.lua:42 (+1) | pending, label |  |  |  |
| Drivers set their own price and note. Wuber can't check them. | UI/Rider/ListBar.lua:43 | pending, sentence |  |  | glossary: driver |
| Seen in the last 48 hours: | UI/Rider/ListBar.lua:44 | pending, sentence |  |  |  |
| Sort the list | UI/Rider/ListBar.lua:45 | pending, label |  |  |  |
| Price: open drivers first, then busy, then paused; the cheapest first within each. Ready now: the same, but among busy drivers the shortest queue comes first. | UI/Rider/ListBar.lua:46 | pending, sentence |  |  | glossary: driver |
| Show only drivers who are open, with nobody waiting and room in their group. Wuber does not keep this switch for next time. | UI/Rider/ListBar.lua:48 | pending, sentence |  |  | glossary: driver, group |
| Listings are not checked | UI/Rider/ListBar.lua:49 | pending, label |  |  |  |
| Each driver sets their own price and note. Wuber shows what they send and cannot check it. You pay in the trade window, after the summon. | UI/Rider/ListBar.lua:50 | pending, sentence |  |  | glossary: driver, summon |
| Show every driver | UI/Rider/ListBar.lua:51 | pending, label |  |  | glossary: driver |
| Turn Free only off. | UI/Rider/ListBar.lua:52 | pending, sentence |  |  |  |
| Places where two or more drivers were seen in the last 48 hours. Tap one to be told when a driver to that place comes online. | UI/Rider/ListBar.lua:53 | pending, sentence |  |  | glossary: driver |
|  busy driver hidden · Show | UI/Rider/ListBar.lua:58 | pending, sentence |  |  | glossary: driver |
|  busy drivers hidden · Show | UI/Rider/ListBar.lua:58 | pending, sentence |  |  | glossary: driver |
| Heard in chat | UI/Rider/HeardRows.lua:38 | pending, label |  |  |  |
| Not Wuber drivers. Wuber only read what they wrote in public chat and can't check it. | UI/Rider/HeardRows.lua:39 | pending, sentence |  |  | glossary: driver |
| Whisper | UI/Rider/HeardRows.lua:40 (+1) | pending, label |  |  | glossary: whisper |
| no price given | UI/Rider/HeardRows.lua:41 | pending, label |  |  |  |
| Whispered. Watch your chat for the answer. | UI/Rider/HeardRows.lua:42 | pending, sentence |  |  |  |
| Search for a place first. | UI/Rider/Home.lua:121 | pending, sentence |  |  |  |
| Your usual | UI/Rider/Home.lua:180 (+2) | pending, label |  |  |  |
| Your most frequent ride. One click takes you straight to booking it. | UI/Rider/Home.lua:195 (+1) | pending, sentence |  |  | glossary: ride |
| You're off the summon list | UI/Rider/Home.lua:217 | pending, sentence |  |  | glossary: summon |
| Couldn't ask right now | UI/Rider/Home.lua:220 (+1) | pending, label |  |  |  |
| Your raid · summons at no charge | UI/Rider/Home.lua:233 | pending, sentence |  |  | glossary: raid, summon |
| Cancel request | UI/Rider/Home.lua:245 (+4) | pending, label |  |  |  |
| Cancel my request | UI/Rider/Home.lua:248 | pending, label |  |  |  |
| Takes you off your raid's summon list. | UI/Rider/Home.lua:248 | pending, sentence |  |  | glossary: raid, summon |
| Raid summons | UI/Rider/Home.lua:251 (+1) | pending, label |  |  | glossary: raid, summon |
| Your raid leader runs summons at no charge for the raid with Wuber. Ask here instead of typing in raid chat. | UI/Rider/Home.lua:251 | pending, sentence |  |  | glossary: raid, summon |
| You're on the summon list | UI/Rider/Home.lua:255 | pending, sentence |  |  | glossary: summon |
| Your summon is coming | UI/Rider/Home.lua:255 | pending, label |  |  | glossary: summon |
| the raid | UI/Rider/Home.lua:255 | pending, label |  |  | glossary: raid |
| Accept when it pops | UI/Rider/Home.lua:257 | pending, label |  |  |  |
|  Warlock | UI/Rider/Home.lua:258 | pending, label |  |  | glossary: warlock |
|  Warlocks | UI/Rider/Home.lua:258 | pending, label |  |  | glossary: warlock |
| A bounty is a wish, not a payment. You still pay the driver's fare. | UI/Rider/Home.lua:282 | pending, sentence |  |  | glossary: bounty, driver, fare |
| Not during a ride | UI/Rider/Home.lua:325 | pending, label |  |  | glossary: ride |
| Pick a town or city | UI/Rider/Home.lua:325 | pending, label |  |  |  |
| Someone summons there now: book them | UI/Rider/Home.lua:325 | pending, sentence |  |  | glossary: summon |
| Couldn't pin a bounty right now | UI/Rider/Home.lua:326 | pending, sentence |  |  | glossary: bounty |
| Bounty taken down | UI/Rider/Home.lua:336 | pending, label |  |  | glossary: bounty |
| Custom | UI/Rider/Home.lua:353 (+2) | pending, label |  |  |  |
| What you'd like to pay for a summon there. Drivers see it; nothing is paid now. | UI/Rider/Home.lua:384 | pending, sentence |  |  | glossary: driver, summon |
| Your own amount | UI/Rider/Home.lua:384 (+1) | pending, label |  |  |  |
| Type an amount like 60s or 1g 20s, then press Enter. | UI/Rider/Home.lua:392 | pending, sentence |  |  |  |
| Pin | UI/Rider/Home.lua:397 (+1) | pending, label |  |  |  |
| Pin a bounty | UI/Rider/Home.lua:410 (+3) | pending, label |  |  | glossary: bounty |
| this place | UI/Rider/Home.lua:411 (+1) | pending, label |  |  |  |
| Drivers see that you want this place. It ends when you book a ride, a driver starts serving it, you take it  | UI/Rider/Home.lua:457 | pending, sentence |  |  | glossary: driver, ride |
| Take down | UI/Rider/Home.lua:460 | pending, label |  |  |  |
| Your bounty | UI/Rider/Home.lua:461 | pending, label |  |  | glossary: bounty |
| Drivers stop seeing it. | UI/Rider/Home.lua:464 | pending, sentence |  |  | glossary: driver |
| Take the bounty down | UI/Rider/Home.lua:464 | pending, label |  |  | glossary: bounty |
| Riders see you like this, in their list and on the maps. You can't book yourself. Click to open the Drive tab. | UI/Rider/Home.lua:485 | pending, sentence |  |  | glossary: rider |
| You're listed as a driver | UI/Rider/Home.lua:500 (+1) | pending, sentence |  |  | glossary: driver |
| Ping drivers | UI/Rider/Home.lua:602 (+2) | pending, label |  |  | glossary: driver |
| Tell me | UI/Rider/Home.lua:604 (+1) | pending, label |  |  |  |
| Tell me when a driver comes online | UI/Rider/Home.lua:615 (+1) | pending, sentence |  |  | glossary: driver |
| a place | UI/Rider/Home.lua:635 | pending, label |  |  |  |
| Asked every driver to check in | UI/Rider/Home.lua:651 | pending, sentence |  |  | glossary: driver |
| Drivers were just asked - they're answering | UI/Rider/Home.lua:651 | pending, sentence |  |  | glossary: driver |
| Can't reach the network right now | UI/Rider/Home.lua:655 | pending, sentence |  |  |  |
| Can't ping right now | UI/Rider/Home.lua:660 | pending, label |  |  |  |
| Ask every driver online to check in now, in case one was missed. | UI/Rider/Home.lua:664 | pending, sentence |  |  | glossary: driver |
| Why? | UI/Rider/Home.lua:683 | pending, sentence |  |  |  |
| How Wuber finds drivers, and what helps when the list is short. | UI/Rider/Home.lua:689 | pending, sentence |  |  | glossary: driver |
| Why can't I see anyone? | UI/Rider/Home.lua:689 | pending, sentence |  |  |  |
| Get OpenMap to see drivers on your world map | UI/Rider/Home.lua:699 (+1) | pending, sentence |  |  | glossary: driver, world map |
| Install the free OpenMap addon (on CurseForge) to see drivers, prices and your route on its world map.  | UI/Rider/Home.lua:701 (+1) | pending, sentence |  |  | glossary: driver, world map |
| All | UI/Rider/Home.lua:731 (+1) | pending, label |  |  |  |
| All drivers | UI/Rider/Home.lua:751 | pending, label |  |  | glossary: driver |
| Show every driver online. | UI/Rider/Home.lua:752 | pending, sentence |  |  | glossary: driver |
| Tell me when one opens | UI/Rider/Home.lua:845 | pending, label |  |  |  |
| Hide this tip | UI/Rider/Home.lua:928 | pending, label |  |  | glossary: tip |
| Wuber won't show it again. Settings > OpenMap says what it adds. | UI/Rider/Home.lua:928 | pending, sentence |  |  |  |
| Ride again | UI/Rider/Home.lua:938 | pending, label |  |  | glossary: ride |
| Request a summon | UI/Rider/Home.lua:947 (+1) | pending, label |  |  | glossary: summon |
| Puts you on your raid's summon list (the same as typing 123 in raid chat). A Warlock summons you to the raid; accept when it pops. It costs nothing. | UI/Rider/Home.lua:950 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Drivers online | UI/Rider/Home.lua:989 | pending, label |  |  | glossary: driver |
| Matching drivers | UI/Rider/Home.lua:989 | pending, label |  |  | glossary: driver |
| No drivers match that | UI/Rider/Home.lua:1169 | pending, label |  |  | glossary: driver |
| No drivers online | UI/Rider/Home.lua:1171 | pending, label |  |  | glossary: driver |
| We'll tell you when one's online | UI/Rider/Home.lua:1263 | pending, sentence |  |  |  |
| Riders see you as paused. Open up on the Drive tab to take riders. | UI/Rider/Home.lua:1272 | pending, sentence |  |  | glossary: rider |
| Your bounty is up: drivers see you want it. | UI/Rider/Home.lua:1276 | pending, sentence |  |  | glossary: bounty, driver |
| Pin a bounty so drivers see you want it: | UI/Rider/Home.lua:1277 | pending, sentence |  |  | glossary: bounty, driver |
| Can't reach the Wuber network. You may be in ten chat channels already. | UI/Rider/Home.lua:1279 | pending, sentence |  |  |  |
| Your usual: hidden while you search. | UI/Rider/Home.lua:1652 | pending, sentence |  |  |  |
| Your usual: no rides yet, so no usual place. | UI/Rider/Home.lua:1655 | pending, sentence |  |  | glossary: ride |
| Your usual: you are already there. | UI/Rider/Home.lua:1656 | pending, sentence |  |  |  |
| Bounties (driving): off in Settings. | UI/Rider/Home.lua:1693 | pending, sentence |  |  |  |
| Bounty offers: a driver already serves that place. | UI/Rider/Home.lua:1694 | pending, sentence |  |  | glossary: bounty, driver |
| Bounty offers: drivers are online right now. | UI/Rider/Home.lua:1695 | pending, sentence |  |  | glossary: bounty, driver |
| Bounty offers: not while your raid runs summons. | UI/Rider/Home.lua:1696 | pending, sentence |  |  | glossary: bounty, raid, summon |
| Bounty offers: only for a town or city. | UI/Rider/Home.lua:1697 | pending, sentence |  |  | glossary: bounty |
| Bounty offers: you are already there. | UI/Rider/Home.lua:1698 | pending, sentence |  |  | glossary: bounty |
| Bounty offers: Wuber can't reach its network. | UI/Rider/Home.lua:1699 | pending, sentence |  |  | glossary: bounty |
| Bounty offers: you already have one pinned. | UI/Rider/Home.lua:1700 | pending, sentence |  |  | glossary: bounty |
| Bounty offers: you are an open driver. | UI/Rider/Home.lua:1701 | pending, sentence |  |  | glossary: bounty, driver |
| About the same | UI/Rider/Booking.lua:72 | pending, label |  |  |  |
| Summon wins | UI/Rider/Booking.lua:75 | pending, label |  |  | glossary: summon |
| Flying | UI/Rider/Booking.lua:79 (+1) | pending, label |  |  |  |
| same continent | UI/Rider/Booking.lua:177 | pending, label |  |  |  |
| Zeppelin | UI/Rider/Booking.lua:194 | pending, label |  |  |  |
| Fly | UI/Rider/Booking.lua:281 (+1) | pending, label |  |  |  |
| Summon | UI/Rider/Booking.lua:284 | pending, label |  |  | glossary: summon |
| Fly or summon? | UI/Rider/Booking.lua:295 | pending, sentence |  |  | glossary: summon |
| Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it  | UI/Rider/Booking.lua:298 | pending, sentence |  |  | glossary: summon |
|  A flight time with about in front is worked out from the flight paths, not timed. | UI/Rider/Booking.lua:299 | pending, sentence |  |  | glossary: flight path |
| Your trip | UI/Rider/Booking.lua:441 | pending, label |  |  |  |
| Leave your group from your portrait menu | UI/Rider/Confirm.lua:85 | pending, sentence |  |  | glossary: group |
| You left your group | UI/Rider/Confirm.lua:85 | pending, label |  |  | glossary: group |
| Against flying | UI/Rider/Confirm.lua:257 (+2) | pending, label |  |  |  |
| How long the summon takes compared with flying there. | UI/Rider/Confirm.lua:269 | pending, sentence |  |  | glossary: summon |
| Their crew clicks the portal: nobody else needed. | UI/Rider/Confirm.lua:324 | pending, sentence |  |  | glossary: crew, portal |
| How you pay | UI/Rider/Confirm.lua:338 | pending, label |  |  |  |
| Nothing now. After the summon your driver opens a trade: you type the gold yourself and click Trade. | UI/Rider/Confirm.lua:338 | pending, sentence |  |  | glossary: driver, summon |
| Wuber saw a fight or enemy players near where you'll land. You can still book; be ready. | UI/Rider/Confirm.lua:344 | pending, sentence |  |  |  |
| A raincheck is one summon at no charge from this crew after a paid ride that failed. The driver's Wuber checks it when you request. | UI/Rider/Confirm.lua:365 | pending, sentence |  |  | glossary: crew, driver, ride, summon |
| Use raincheck | UI/Rider/Confirm.lua:366 (+1) | pending, label |  |  |  |
| Leave group | UI/Rider/Confirm.lua:375 (+3) | pending, label |  |  | glossary: group |
| Leave your group so the driver can invite you to theirs. | UI/Rider/Confirm.lua:378 (+1) | pending, sentence |  |  | glossary: driver, group |
| Request summon | UI/Rider/Confirm.lua:380 (+1) | pending, label |  |  | glossary: summon |
| Can't request right now | UI/Rider/Confirm.lua:398 | pending, label |  |  |  |
| One moment - click Request again | UI/Rider/Confirm.lua:403 | pending, sentence |  |  |  |
| Sends your request now. The chat whisper can't be sent in combat; the driver still gets it. | UI/Rider/Confirm.lua:406 | pending, sentence |  |  | glossary: driver, whisper |
| Whispers the driver and sends your request. You pay after you arrive. | UI/Rider/Confirm.lua:407 | pending, sentence |  |  | glossary: driver, whisper |
| Back | UI/Rider/Confirm.lua:410 (+5) | pending, label |  |  |  |
| Back to the list of drivers. | UI/Rider/Confirm.lua:410 (+2) | pending, sentence |  |  | glossary: driver |
| Summon is  | UI/Rider/Confirm.lua:439 | pending, label |  |  | glossary: summon |
|  against flying from where you stand (getting to a flight master included, the wait for the summon taken off). | UI/Rider/Confirm.lua:441 | pending, sentence |  |  | glossary: flight master, summon |
| Change what your time is worth in Settings. | UI/Rider/Confirm.lua:460 | pending, sentence |  |  |  |
| Driver gone | UI/Rider/Confirm.lua:472 | pending, label |  |  | glossary: driver |
| This driver went offline | UI/Rider/Confirm.lua:473 | pending, label |  |  | glossary: driver |
| Driver went offline | UI/Rider/Confirm.lua:474 | pending, label |  |  | glossary: driver |
| Crew ready | UI/Rider/Confirm.lua:488 | pending, label |  |  | glossary: crew |
| You're in a group. Leave it so the driver can invite you. | UI/Rider/Confirm.lua:627 | pending, sentence |  |  | glossary: driver, group |
|  · nothing to pay | UI/Rider/Confirm.lua:647 | pending, label |  |  |  |
| You're inside: your driver waits until you're out | UI/Rider/Confirm.lua:649 | pending, sentence |  |  | glossary: driver |
|  · group full | UI/Rider/Confirm.lua:650 | pending, label |  |  | glossary: group |
| Can't request | UI/Rider/Confirm.lua:657 | pending, label |  |  |  |
| Your rider level | UI/Rider/Confirm.lua:693 | pending, label |  |  | glossary: level, rider |
|  more ride | UI/Rider/Confirm.lua:699 | pending, label |  |  | glossary: ride |
|  more rides | UI/Rider/Confirm.lua:699 | pending, label |  |  | glossary: ride |
| Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level. | UI/Rider/Confirm.lua:701 | pending, sentence |  |  | glossary: driver, level, ride |
| Finding your driver | UI/Rider/Confirm.lua:780 | pending, label |  |  | glossary: driver |
| Take back your request. Nothing to pay. | UI/Rider/Confirm.lua:803 | pending, sentence |  |  |  |
| the driver | UI/Rider/Confirm.lua:824 | pending, label |  |  | glossary: driver |
| Bring friends to click the portal | UI/Rider/Confirm.lua:936 | pending, sentence |  |  | glossary: portal |
| Their crew clicks the portal | UI/Rider/Confirm.lua:936 | pending, sentence |  |  | glossary: crew, portal |
| Counted from the trips Wuber keeps on this account. | UI/Rider/Confirm.lua:947 | pending, sentence |  |  |  |
| Rides with this driver | UI/Rider/Confirm.lua:947 | pending, label |  |  | glossary: driver, ride |
| About this driver | UI/Rider/Confirm.lua:958 (+1) | pending, label |  |  | glossary: driver |
| Your rides with this driver (the trips Wuber keeps) and their fare against other drivers to the same place. | UI/Rider/Confirm.lua:967 | pending, sentence |  |  | glossary: driver, fare, ride |
| Raincheck not taken: normal fare | UI/Rider/Pay.lua:85 | pending, sentence |  |  | glossary: fare |
| nothing to pay | UI/Rider/Pay.lua:89 | pending, label |  |  |  |
| Accepted | UI/Rider/Ride.lua:62 (+2) | pending, label |  |  |  |
| Arrived | UI/Rider/Ride.lua:62 (+3) | pending, label |  |  |  |
| Invite | UI/Rider/Ride.lua:62 (+1) | pending, label |  |  |  |
| Pay | UI/Rider/Ride.lua:62 | pending, label |  |  |  |
| Portal | UI/Rider/Ride.lua:62 | pending, label |  |  | glossary: portal |
| The portal is up | UI/Rider/Ride.lua:122 | pending, label |  |  | glossary: portal |
| Accept the summon | UI/Rider/Ride.lua:123 | pending, label |  |  | glossary: summon |
| Click Accept summon below, or Accept on the game's summon window. | UI/Rider/Ride.lua:123 | pending, sentence |  |  | glossary: summon |
| Keep this window handy | UI/Rider/Ride.lua:128 | pending, label |  |  |  |
| Join the group to be summoned. | UI/Rider/Ride.lua:130 | pending, sentence |  |  | glossary: group |
| Accept the invite | UI/Rider/Ride.lua:131 | pending, label |  |  |  |
| You're in the group | UI/Rider/Ride.lua:133 | pending, label |  |  | glossary: group |
| Accept the portal when it pops up. | UI/Rider/Ride.lua:134 | pending, sentence |  |  | glossary: portal |
| Stay put | UI/Rider/Ride.lua:134 | pending, label |  |  |  |
| Your summon is under way | UI/Rider/Ride.lua:136 | pending, label |  |  | glossary: summon |
| Almost there | UI/Rider/Ride.lua:137 | pending, label |  |  |  |
| When the summon window shows, accept it. | UI/Rider/Ride.lua:137 | pending, sentence |  |  | glossary: summon |
| You've arrived | UI/Rider/Ride.lua:139 | pending, label |  |  |  |
| Time to pay | UI/Rider/Ride.lua:143 | pending, label |  |  |  |
| On the way | UI/Rider/Ride.lua:146 (+1) | pending, label |  |  |  |
| Opening rift... | UI/Rider/Ride.lua:184 | pending, sentence |  |  |  |
| Summon sent - accept it! | UI/Rider/Ride.lua:188 | pending, sentence |  |  | glossary: summon |
| The rift closed - trying again | UI/Rider/Ride.lua:190 | pending, sentence |  |  |  |
| The summon, live | UI/Rider/Ride.lua:211 | pending, label |  |  | glossary: summon |
| Your driver's Wuber says how the summon is going: the caster, then each helper's click on the portal. | UI/Rider/Ride.lua:211 | pending, sentence |  |  | glossary: driver, portal, summon |
| Riders ahead of you are summoned first. The time counts down as the driver works through the line. | UI/Rider/Ride.lua:584 | pending, sentence |  |  | glossary: driver, rider |
| Your place in line | UI/Rider/Ride.lua:584 | pending, label |  |  |  |
| Passphrase | UI/Rider/Ride.lua:623 | pending, label |  |  |  |
| Your driver sees the same words. | UI/Rider/Ride.lua:623 | pending, sentence |  |  | glossary: driver |
| Share | UI/Rider/Ride.lua:625 (+10) | pending, label |  |  |  |
| Join a group to share | UI/Rider/Ride.lua:629 (+2) | pending, label |  |  | glossary: group |
| Posts one line to your party. | UI/Rider/Ride.lua:631 (+2) | pending, sentence |  |  | glossary: party |
| Type in trade window | UI/Rider/Ride.lua:647 | pending, label |  |  |  |
| What to type | UI/Rider/Ride.lua:663 | pending, label |  |  |  |
| When the trade opens, type this much in the trade window's money box yourself and click Trade.  | UI/Rider/Ride.lua:663 | pending, sentence |  |  |  |
| No tip | UI/Rider/Ride.lua:726 (+2) | pending, label |  |  | glossary: tip |
| Pay the fare only. You can always tip next time. | UI/Rider/Ride.lua:726 | pending, sentence |  |  | glossary: fare, tip |
| 10% tip | UI/Rider/Ride.lua:727 | pending, label |  |  | glossary: tip |
| Add 10% for your Warlock, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:727 | pending, format | f |  | glossary: warlock |
| 20% tip | UI/Rider/Ride.lua:728 | pending, label |  |  | glossary: tip |
| Add 20% for your Warlock, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:728 | pending, format | f |  | glossary: warlock |
| Custom tip | UI/Rider/Ride.lua:729 | pending, label |  |  | glossary: tip |
| Pick any tip from 0 to 100%, rounded up to whole silver. Wuber remembers your choice. | UI/Rider/Ride.lua:729 | pending, sentence |  |  | glossary: tip |
| Leave no tip. Wuber remembers your choice. | UI/Rider/Ride.lua:746 | pending, sentence |  |  | glossary: tip |
| None | UI/Rider/Ride.lua:791 (+2) | pending, label |  |  |  |
| Cancel ride | UI/Rider/Ride.lua:806 (+1) | pending, label |  |  | glossary: ride |
| Stop this ride before the summon. You have already paid some or all of the fare. | UI/Rider/Ride.lua:815 | pending, sentence |  |  | glossary: fare, ride, summon |
| Stop this ride before the summon. Nothing to pay. | UI/Rider/Ride.lua:817 | pending, sentence |  |  | glossary: ride, summon |
| End ride | UI/Rider/Ride.lua:820 (+1) | pending, label |  |  | glossary: ride |
| Finish this ride without paying through Wuber, e.g. if you already paid or the driver waived it. | UI/Rider/Ride.lua:826 | pending, sentence |  |  | glossary: driver, ride |
| Accepts the summon: you're on your way. | UI/Rider/Ride.lua:829 | pending, sentence |  |  | glossary: summon |
| Joins the driver's group so they can summon you. | UI/Rider/Ride.lua:830 | pending, sentence |  |  | glossary: driver, group, summon |
| Puts the cursor in the trade's money box and tells you exactly what to type. The game only lets you put gold in a trade yourself. | UI/Rider/Ride.lua:831 | pending, sentence |  |  |  |
| Leave your group so the driver can invite you. | UI/Rider/Ride.lua:832 | pending, sentence |  |  | glossary: driver, group |
| Wuber follows each step for you. | UI/Rider/Ride.lua:833 | pending, sentence |  |  |  |
| Your driver will wait until you're out. | UI/Rider/Ride.lua:914 | pending, sentence |  |  | glossary: driver |
| Joining the group | UI/Rider/Ride.lua:917 | pending, label |  |  | glossary: group |
| Wuber driver | UI/Rider/Ride.lua:944 (+1) | pending, label |  |  | glossary: driver |
| Nothing to pay | UI/Rider/Ride.lua:991 | pending, label |  |  |  |
| Accept summon | UI/Rider/Ride.lua:1027 | pending, label |  |  | glossary: summon |
| Accept invite | UI/Rider/Ride.lua:1032 | pending, label |  |  |  |
| Waiting for the invite | UI/Rider/Ride.lua:1047 | pending, label |  |  |  |
| Waiting for the portal | UI/Rider/Ride.lua:1047 | pending, label |  |  | glossary: portal |
| Summon on its way | UI/Rider/Ride.lua:1048 | pending, label |  |  | glossary: summon |
| Check before accepting | UI/Rider/Ride.lua:1091 | pending, label |  |  |  |
| Check before you accept | UI/Rider/Ride.lua:1094 | pending, label |  |  |  |
| Someone | UI/Rider/Ride.lua:1112 | pending, label |  |  |  |
| Not your driver | UI/Rider/Ride.lua:1115 | pending, label |  |  | glossary: driver |
| any moment now | UI/Rider/Ride.lua:1327 | pending, label |  |  |  |
| Leave combat first | UI/Rider/Ride.lua:1373 (+4) | pending, label |  |  |  |
| Put the fare in the trade window and click Trade | UI/Rider/Ride.lua:1381 (+1) | pending, sentence |  |  | glossary: fare |
| Click Accept on the invite window | UI/Rider/Ride.lua:1391 (+1) | pending, sentence |  |  |  |
| Click Accept on the summon window | UI/Rider/Ride.lua:1409 (+1) | pending, sentence |  |  | glossary: summon |
| Ask for a raincheck | UI/Rider/Done.lua:58 (+1) | pending, label |  |  |  |
| You paid and the summon didn't happen. Ask the driver for one summon later at no charge instead.  | UI/Rider/Done.lua:74 | pending, sentence |  |  | glossary: driver, summon |
| Couldn't send your rating | UI/Rider/Done.lua:183 | pending, sentence |  |  |  |
| Rate your ride. Your driver is told the stars. You see your ratings in Trips. | UI/Rider/Done.lua:185 | pending, sentence |  |  | glossary: driver, ride |
| Every paid ride goes into Trips: time saved, places, milestones. | UI/Rider/Done.lua:214 | pending, sentence |  |  | glossary: ride |
| Saved to your trips | UI/Rider/Done.lua:214 (+1) | pending, label |  |  |  |
| The flight master's price for the same trip (as you, or one of your characters, saw it), against what you paid. | UI/Rider/Done.lua:218 | pending, sentence |  |  | glossary: flight master |
| Done | UI/Rider/Done.lua:220 (+6) | pending, label |  |  |  |
| Back to the drivers. An unpaid ride isn't saved in Trips. | UI/Rider/Done.lua:225 | pending, sentence |  |  | glossary: driver, ride |
| Back to the drivers. This trip is saved in Trips. | UI/Rider/Done.lua:225 | pending, sentence |  |  | glossary: driver |
| Tap a star | UI/Rider/Done.lua:271 | pending, label |  |  |  |
| Thanks for rating | UI/Rider/Done.lua:271 | pending, label |  |  |  |
| Ride ended | UI/Rider/Done.lua:310 | pending, label |  |  | glossary: ride |
| Removed from the group | UI/Rider/Done.lua:320 | pending, label |  |  | glossary: group |
| Not paid, so no level progress.\n\n | UI/Rider/Done.lua:322 | pending, sentence |  |  | glossary: level |
| Flying:  | UI/Rider/Done.lua:363 | pending, label |  |  |  |
| They're busy with another ride. | UI/Rider/Done.lua:377 | pending, sentence |  |  | glossary: ride |
| Their group is full right now. | UI/Rider/Done.lua:378 | pending, sentence |  |  | glossary: group |
| They've just closed for now. | UI/Rider/Done.lua:379 | pending, sentence |  |  |  |
| They can't take your request. | UI/Rider/Done.lua:380 | pending, sentence |  |  |  |
| Their price has just changed. | UI/Rider/Done.lua:381 | pending, sentence |  |  |  |
| Next best to the same place | UI/Rider/Done.lua:427 | pending, sentence |  |  |  |
| Next best driver | UI/Rider/Done.lua:443 | pending, label |  |  | glossary: driver |
| The cheapest other driver going to the same place. Click to book them. | UI/Rider/Done.lua:443 | pending, sentence |  |  | glossary: driver |
| Try another driver | UI/Rider/Done.lua:448 (+1) | pending, label |  |  | glossary: driver |
| The driver | UI/Rider/Done.lua:458 | pending, label |  |  | glossary: driver |
| Drivers sometimes step away. Try another one. | UI/Rider/Done.lua:462 | pending, sentence |  |  | glossary: driver |
| Pick another driver when you're ready. | UI/Rider/Done.lua:468 | pending, sentence |  |  | glossary: driver |
| Nothing to pay. Pick another driver when you're ready. | UI/Rider/Done.lua:470 | pending, sentence |  |  | glossary: driver |
| This ride didn't work out | UI/Rider/Done.lua:474 | pending, sentence |  |  | glossary: ride |
| Something went wrong along the way. Try another driver. | UI/Rider/Done.lua:475 | pending, sentence |  |  | glossary: driver |
| They can't take your ride right now. | UI/Rider/Done.lua:479 | pending, sentence |  |  | glossary: ride |
| The ride didn't work out | UI/Moments.lua:78 | pending, label |  |  | glossary: ride |
| Click to see your trips and milestones. | UI/Moments.lua:175 | pending, sentence |  |  |  |
| Nice one! | UI/Moments.lua:175 | pending, sentence |  |  |  |
| New | UI/Moments.lua:261 | pending, label |  |  |  |
| Level up | UI/Moments.lua:262 | pending, label |  |  | glossary: level |
| Milestone | UI/Moments.lua:267 | pending, label |  |  |  |
|  more milestone. | UI/Moments.lua:271 | pending, sentence |  |  |  |
|  more milestones. | UI/Moments.lua:271 | pending, sentence |  |  |  |
| A driver | UI/Moments.lua:320 | pending, label |  |  | glossary: driver |
| this crew | UI/Moments.lua:382 | pending, label |  |  | glossary: crew |
| Couldn't answer right now | UI/Moments.lua:384 (+1) | pending, sentence |  |  |  |
| Your next summon from this crew costs nothing, up to the amount shown. Nothing is paid back in gold. | UI/Moments.lua:390 | pending, sentence |  |  | glossary: crew, summon |
| No thanks | UI/Moments.lua:391 (+2) | pending, label |  |  |  |
| Turn it down. Nothing changes. | UI/Moments.lua:391 | pending, sentence |  |  |  |
| Raincheck | UI/Moments.lua:426 (+1) | pending, label |  |  |  |
| Your driver | UI/Moments.lua:477 | pending, label |  |  | glossary: driver |
| Tell the guild | UI/Moments.lua:570 (+2) | pending, label |  |  |  |
| Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title. | UI/Moments.lua:572 | pending, sentence |  |  | glossary: party, raid, summon |
| New title | UI/Moments.lua:605 (+1) | pending, label |  |  |  |
| Milestone card: waits until the card on screen closes. | UI/Moments.lua:737 | pending, sentence |  |  |  |
| Milestone card: waits until combat ends. | UI/Moments.lua:738 | pending, sentence |  |  |  |
| Milestone card: waits until your ride ends. | UI/Moments.lua:739 | pending, sentence |  |  | glossary: ride |
| Type a place, like Undercity. Only drivers who match are listed. | UI/Coach.lua:38 | pending, sentence |  |  | glossary: driver |
| Click a card to see the fare, then Request summon. | UI/Coach.lua:40 | pending, sentence |  |  | glossary: fare, summon |
| Pick a driver | UI/Coach.lua:40 | pending, label |  |  | glossary: driver |
| Nothing up front. After the summon, type the fare in your driver's trade and click Trade. | UI/Coach.lua:42 | pending, sentence |  |  | glossary: driver, fare, summon |
| Pay when you land | UI/Coach.lua:42 | pending, label |  |  |  |
| Sell summons too | UI/Coach.lua:44 | pending, label |  |  | glossary: summon |
| Warlocks and their friends can sell summons from the Drive tab. | UI/Coach.lua:44 | pending, sentence |  |  | glossary: summon, warlock |
| Trips keeps your rides. The cog has every option; hover for tips. | UI/Coach.lua:49 | pending, sentence |  |  | glossary: ride, tip |
| Your trips and settings | UI/Coach.lua:49 | pending, label |  |  |  |
| Next | UI/Coach.lua:81 (+6) | pending, label |  |  |  |
| Skip tips | UI/Coach.lua:83 (+1) | pending, label |  |  | glossary: tip |
| Next tip | UI/Coach.lua:91 (+2) | pending, label |  |  | glossary: tip |
| Show the next tip. | UI/Coach.lua:91 | pending, sentence |  |  | glossary: tip |
| Hide these tips. Settings > Riding > Tips > Replay shows them again. | UI/Coach.lua:92 | pending, sentence |  |  | glossary: tip |
| Got it | UI/Coach.lua:178 (+2) | pending, label |  |  |  |
| First-open guide: not in combat. | UI/Coach.lua:269 | pending, sentence |  |  |  |
| First-open guide: not during a cinematic. | UI/Coach.lua:270 | pending, sentence |  |  |  |
| First-open guide: shows a few seconds after login. | UI/Coach.lua:271 | pending, sentence |  |  |  |
| First-open guide: waits for the card on screen to close. | UI/Coach.lua:272 | pending, sentence |  |  |  |
| First-open guide: stopped for this session. The Replay button on the Login tips row of Settings, Riding, starts it again. | UI/Coach.lua:279 | pending, sentence |  |  | glossary: tip |
| First-open guide: it shows when you open Wuber. | UI/Coach.lua:281 | pending, sentence |  |  |  |
| First-open guide: it shows on the Ride tab's first screen. | UI/Coach.lua:283 | pending, sentence |  |  | glossary: ride |
| First-open guide: not during a ride. | UI/Coach.lua:285 | pending, sentence |  |  | glossary: ride |
| First-open guide: waiting for the tip card to close. | UI/Coach.lua:286 | pending, sentence |  |  | glossary: tip |
| Fly or summon? Wuber shows what flying costs and how long, before you book. | UI/TipTexts.lua:19 | pending, sentence |  |  | glossary: summon |
| Tap World to see every driver on the whole map, with flight routes and boats. | UI/TipTexts.lua:21 | pending, sentence |  |  | glossary: boat, driver |
| No driver going your way? Pin a bounty; Warlocks see it. | UI/TipTexts.lua:23 | pending, sentence |  |  | glossary: bounty, driver, warlock |
| Drivers can show a two-word passphrase, so you know you've got the right Warlock. | UI/TipTexts.lua:25 | pending, sentence |  |  | glossary: driver, warlock |
| Paid and the summon fell through? Your driver can give you a rain check. | UI/TipTexts.lua:27 | pending, sentence |  |  | glossary: driver, rain check, summon |
| At a flight master, look for the card that says "Summon ... Fly ...". | UI/TipTexts.lua:29 | pending, sentence |  |  | glossary: flight master, summon |
| Trips keeps your ride history; Azeroth Wrapped sums up your month. | UI/TipTexts.lua:31 | pending, sentence |  |  | glossary: ride |
| Press Open and riders come to you. The big button always says the next click. | UI/TipTexts.lua:35 | pending, sentence |  |  | glossary: rider |
| Not a Warlock? Pick a Warlock friend or your own alt in Set up driving. | UI/TipTexts.lua:37 | pending, sentence |  |  | glossary: warlock |
| Earnings shows your gold per hour and your best hours to open. | UI/TipTexts.lua:39 | pending, sentence |  |  |  |
| Crews: sell with friends, share the Soul Shards and split the gold fairly. | UI/TipTexts.lua:41 | pending, sentence |  |  | glossary: crew, soul shard |
| Customers remembers your regulars; add your own note to each. | UI/TipTexts.lua:43 | pending, sentence |  |  |  |
| Put "Wuber" in your Trade adverts so riders find you faster. | UI/TipTexts.lua:45 | pending, sentence |  |  | glossary: rider |
| Summons, on demand | UI/Phone.lua:66 | pending, label |  |  | glossary: summon |
| Not on Wuber's network yet: it joins by itself in a moment. | UI/Phone.lua:120 | pending, sentence |  |  |  |
| On Wuber's network. No drivers heard yet. | UI/Phone.lua:121 | pending, sentence |  |  | glossary: driver |
| On Wuber's network and hearing it. No drivers online right now. | UI/Phone.lua:122 | pending, sentence |  |  | glossary: driver |
| On Wuber's network with drivers online. Full bars. | UI/Phone.lua:123 | pending, sentence |  |  | glossary: driver |
| Drag here to move the app. | UI/Phone.lua:137 | pending, sentence |  |  |  |
| Not enough room to unfold. Make the game window wider or Wuber smaller (Settings > Window size). | UI/Phone.lua:169 | pending, sentence |  |  |  |
| After combat | UI/Phone.lua:170 | pending, label |  |  |  |
| Kept narrow so it doesn't cover your chat box. | UI/Phone.lua:172 | pending, sentence |  |  |  |
| Fold | UI/Phone.lua:221 (+1) | pending, label |  |  |  |
| Unfold | UI/Phone.lua:221 | pending, label |  |  |  |
| Back to the phone size: one page, 360 wide. | UI/Phone.lua:223 | pending, sentence |  |  |  |
| Show this page wide, with the map or details beside it. | UI/Phone.lua:223 | pending, sentence |  |  |  |
| Click to open your ride. | UI/Phone.lua:309 | pending, sentence |  |  | glossary: ride |
| Network | UI/Phone.lua:333 | pending, label |  |  |  |
| Close Wuber | UI/Phone.lua:386 | pending, label |  |  |  |
| Finding a driver | UI/Phone.lua:413 | pending, label |  |  | glossary: driver |
| Invited | UI/Phone.lua:413 (+1) | pending, label |  |  |  |
| Portal open | UI/Phone.lua:414 (+3) | pending, label |  |  | glossary: portal |
| Summoning | UI/Phone.lua:414 (+1) | pending, label |  |  |  |
| Portal opening | UI/Phone.lua:425 (+1) | pending, label |  |  | glossary: portal |
| Narrow | UI/Fold.lua:287 | pending, label |  |  |  |
| Wide | UI/Fold.lua:287 | pending, label |  |  |  |
| Shared with your guild | UI/Share.lua:176 | pending, label |  |  |  |
| Shared with your party | UI/Share.lua:176 | pending, label |  |  | glossary: party |
| Shared with your raid | UI/Share.lua:176 | pending, label |  |  | glossary: raid |
| Paused: no new invites | UI/Minimap.lua:139 | pending, label |  |  |  |
| Resumed: inviting riders again | UI/Minimap.lua:139 | pending, sentence |  |  | glossary: rider |
| Driving isn't available here | UI/Minimap.lua:142 (+1) | pending, sentence |  |  |  |
| 1 driver open now | UI/Minimap.lua:177 | pending, label |  |  | glossary: driver |
| Left-click: open or close. Drag: move. | UI/Minimap.lua:183 | pending, sentence |  |  |  |
|  Shift-right-click: pause or resume driving. | UI/Minimap.lua:185 | pending, sentence |  |  |  |
| Time saved | UI/Rider/Trips.lua:102 (+2) | pending, label |  |  |  |
| Flying you didn't have to do, added up over every ride, and what that time is worth (your rate is in Settings). | UI/Rider/Trips.lua:113 | pending, sentence |  |  | glossary: ride |
| Earned.  | UI/Rider/Trips.lua:172 | pending, label |  |  |  |
| a driver | UI/Rider/Trips.lua:204 (+1) | pending, label |  |  | glossary: driver |
| Not rated. | UI/Rider/Trips.lua:208 | pending, sentence |  |  |  |
| Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level when you request. | UI/Rider/Trips.lua:264 | pending, sentence |  |  | glossary: driver, level, ride |
| Rider levels | UI/Rider/Trips.lua:264 | pending, label |  |  | glossary: level, rider |
| The driver you've ridden with most. | UI/Rider/Trips.lua:277 | pending, sentence |  |  | glossary: driver |
| Your go-to driver | UI/Rider/Trips.lua:277 | pending, label |  |  | glossary: driver |
| Days in a row you've taken a Wuber ride. | UI/Rider/Trips.lua:278 | pending, sentence |  |  | glossary: ride |
| Ride streak | UI/Rider/Trips.lua:278 | pending, label |  |  | glossary: ride |
| Every fare you've paid through Wuber, tips not counted. | UI/Rider/Trips.lua:279 | pending, sentence |  |  | glossary: fare, tip |
| Spent on summons | UI/Rider/Trips.lua:279 | pending, label |  |  | glossary: summon |
| Milestones | UI/Rider/Trips.lua:285 | pending, label |  |  |  |
| Your trips | UI/Rider/Trips.lua:293 | pending, label |  |  |  |
| No trips yet. Your first ride shows up here. | UI/Rider/Trips.lua:299 | pending, sentence |  |  | glossary: ride |
| Rainchecks | UI/Rider/Trips.lua:309 (+1) | pending, label |  |  |  |
| Summons at no charge that drivers gave you after a paid ride failed. | UI/Rider/Trips.lua:309 | pending, sentence |  |  | glossary: driver, ride, summon |
| the next level | UI/Rider/Trips.lua:438 | pending, label |  |  | glossary: level |
| Your first ride starts the count | UI/Rider/Trips.lua:463 | pending, sentence |  |  | glossary: ride |
| a crew | UI/Rider/Trips.lua:614 | pending, label |  |  | glossary: crew |
| Somewhere | UI/Rider/Trips.lua:719 | pending, label |  |  |  |
| Scroll for more | UI/Rider/Trips.lua:876 (+2) | pending, label |  |  |  |
| Scroll for your trips | UI/Rider/Trips.lua:876 | pending, label |  |  |  |
| A few minutes | UI/Rider/Wrapped.lua:143 | pending, label |  |  |  |
| Flying you didn't have to do. | UI/Rider/Wrapped.lua:145 | pending, sentence |  |  |  |
| Favourite driver | UI/Rider/Wrapped.lua:147 | pending, label |  |  | glossary: driver |
| Lots of drivers | UI/Rider/Wrapped.lua:147 | pending, label |  |  | glossary: driver |
|  new place | UI/Rider/Wrapped.lua:153 | pending, label |  |  |  |
|  new places | UI/Rider/Wrapped.lua:153 | pending, label |  |  |  |
| New this month | UI/Rider/Wrapped.lua:153 | pending, label |  |  |  |
|  and more | UI/Rider/Wrapped.lua:154 | pending, label |  |  |  |
|  ride given | UI/Rider/Wrapped.lua:161 | pending, label |  |  | glossary: ride |
|  rides given | UI/Rider/Wrapped.lua:161 | pending, label |  |  | glossary: ride |
| Behind the portal | UI/Rider/Wrapped.lua:161 | pending, label |  |  | glossary: portal |
| Best hour: %02d:00 | UI/Rider/Wrapped.lua:163 | pending, format | d |  |  |
|  helper thanked | UI/Rider/Wrapped.lua:164 | pending, label |  |  |  |
|  helpers thanked | UI/Rider/Wrapped.lua:164 | pending, label |  |  |  |
| Month | UI/Rider/Wrapped.lua:167 | pending, label |  |  |  |
| That's a wrap | UI/Rider/Wrapped.lua:167 | pending, label |  |  |  |
| About  | UI/Rider/Wrapped.lua:170 | pending, label |  |  |  |
| From your last 100 rides | UI/Rider/Wrapped.lua:172 | pending, label |  |  | glossary: ride |
| Azeroth Wrapped | UI/Rider/Wrapped.lua:192 (+2) | pending, label |  |  |  |
| Tap to see your month | UI/Rider/Wrapped.lua:199 | pending, label |  |  |  |
| Your month in summons: places, time saved, your favourite driver. Tap to play it. | UI/Rider/Wrapped.lua:203 | pending, sentence |  |  | glossary: driver, summon |
| Wrapped | UI/Rider/Wrapped.lua:216 | pending, label |  |  |  |
| Your months in summons. Click: the last month. Right-click: the months before (up to 6). | UI/Rider/Wrapped.lua:230 | pending, sentence |  |  | glossary: summon |
| Back to your trips. | UI/Rider/Wrapped.lua:258 (+1) | pending, sentence |  |  |  |
| Tap the left or right half to move through your month. Hover to pause. | UI/Rider/Wrapped.lua:289 | pending, sentence |  |  |  |
| Shows this part of your month on the left. | UI/Rider/Wrapped.lua:393 | pending, sentence |  |  |  |
| Your month | UI/Rider/Wrapped.lua:393 | pending, label |  |  |  |
| A tab of Warlocks who need people to click their portal. | UI/Settings/Rows.lua:1378 | sentence |  |  | glossary: portal, warlock |
| Show the Clickers board | UI/Settings/Rows.lua:1378 | label |  |  |  |
| Shows the Clickers tab: Warlocks who can't summon yet because they need people to click their portal. You can offer to click for one. They are not drivers you can book. Off: no tab, nothing is kept. | UI/Settings/Rows.lua:1379 | sentence |  |  | glossary: driver, portal, summon, warlock |
| Wuber won't invite on an unclear whisper or for a place you don't summon to: those wait in your list. It never invites a blocked player. | UI/Settings/Rows.lua:74 | pending, sentence |  |  | glossary: summon, whisper |
| Wuber won't whisper the same person twice in an hour, and never in combat, in a raid, in an instance or during a ride. | UI/Settings/Rows.lua:75 | pending, sentence |  |  | glossary: raid, ride, whisper |
| My time is worth | UI/Settings/Rows.lua:82 (+2) | pending, label |  |  |  |
| value gold hour price fare cost money worth | UI/Settings/Rows.lua:82 | pending, sentence |  |  | glossary: fare |
| Auto-accept my driver's invite | UI/Settings/Rows.lua:83 (+1) | pending, sentence |  |  | glossary: driver |
| invite group party join accept | UI/Settings/Rows.lua:83 | pending, sentence |  |  | glossary: group, party |
| Leave the group after the ride | UI/Settings/Rows.lua:84 (+2) | pending, sentence |  |  | glossary: group, ride |
| group party leave quit | UI/Settings/Rows.lua:84 | pending, label |  |  | glossary: group, party |
| Show sellers heard in chat (preview) | UI/Settings/Rows.lua:85 (+1) | pending, sentence |  |  |  |
| heard chat sellers selling summon trade public warlock list whisper | UI/Settings/Rows.lua:85 | pending, sentence |  |  | glossary: summon, warlock, whisper |
| Flight offers | UI/Settings/Rows.lua:86 (+1) | pending, label |  |  |  |
| flight master tip flying flight path bird skip gryphon wyvern taxi | UI/Settings/Rows.lua:86 | pending, sentence |  |  | glossary: flight master, flight path, tip |
| Hidden drivers | UI/Settings/Rows.lua:87 (+1) | pending, label |  |  | glossary: driver |
| hide hidden block ignore unhide show | UI/Settings/Rows.lua:87 | pending, sentence |  |  |  |
| Your badge | UI/Settings/Rows.lua:88 (+1) | pending, label |  |  |  |
| icon crown emblem badge look | UI/Settings/Rows.lua:88 | pending, sentence |  |  |  |
| Post an advert when I go online | UI/Settings/Rows.lua:89 (+1) | pending, sentence |  |  |  |
| advert advertise chat trade services online | UI/Settings/Rows.lua:89 | pending, sentence |  |  |  |
| List me in Wuber's starter list | UI/Settings/Rows.lua:90 (+1) | pending, sentence |  |  |  |
| new riders starter list find | UI/Settings/Rows.lua:90 | pending, sentence |  |  | glossary: rider |
| Note for riders | UI/Settings/Rows.lua:91 (+1) | pending, label |  |  | glossary: rider |
| note message line text say public riders list row | UI/Settings/Rows.lua:91 | pending, sentence |  |  | glossary: rider |
| What riders see about you | UI/Settings/Rows.lua:92 (+1) | pending, sentence |  |  | glossary: rider |
| privacy private public see visible shown reveals who sees data information | UI/Settings/Rows.lua:92 | pending, sentence |  |  |  |
| Show drivers' notes | UI/Settings/Rows.lua:93 (+1) | pending, label |  |  | glossary: driver |
| note notes privacy hide drivers list rider | UI/Settings/Rows.lua:93 | pending, sentence |  |  | glossary: driver, rider |
| Invite riders who whisper me | UI/Settings/Rows.lua:94 (+1) | pending, sentence |  |  | glossary: rider, whisper |
| auto invite group party whisper app requests | UI/Settings/Rows.lua:94 | pending, sentence |  |  | glossary: group, party, whisper |
| Invite public chat riders | UI/Settings/Rows.lua:95 (+1) | pending, sentence |  |  | glossary: rider |
| auto invite trade lfg lookingforgroup public chat riders buyers | UI/Settings/Rows.lua:95 | pending, sentence |  |  | glossary: rider |
| Also answer portal requests | UI/Settings/Rows.lua:96 (+1) | pending, sentence |  |  | glossary: portal |
| portal port teleport mage whisper public | UI/Settings/Rows.lua:96 | pending, sentence |  |  | glossary: mage, portal, whisper |
| Group size | UI/Settings/Rows.lua:97 (+1) | pending, label |  |  | glossary: group |
| largest group one rider at a time raid group size party | UI/Settings/Rows.lua:97 | pending, sentence |  |  | glossary: group, party, raid, rider |
| Chat channels | UI/Settings/Rows.lua:98 (+1) | pending, label |  |  |  |
| channels to watch advert channels advertise chat channels trade lfg lookingforgroup services general | UI/Settings/Rows.lua:98 | pending, sentence |  |  |  |
| Request words | UI/Settings/Rows.lua:99 (+1) | pending, label |  |  |  |
| keywords whisper words | UI/Settings/Rows.lua:99 | pending, label |  |  | glossary: whisper |
| How whispers leave | UI/Settings/Rows.lua:100 (+1) | pending, label |  |  | glossary: whisper |
| whisper send button chat | UI/Settings/Rows.lua:100 | pending, label |  |  | glossary: whisper |
| Riders who leave without paying | UI/Settings/Rows.lua:101 (+1) | pending, sentence |  |  | glossary: rider |
| block blocked tell why unpaid leavers leave paying | UI/Settings/Rows.lua:101 | pending, sentence |  |  |  |
| Key for the big button | UI/Settings/Rows.lua:102 (+2) | pending, label |  |  |  |
| keybind hotkey binding key | UI/Settings/Rows.lua:102 | pending, sentence |  |  |  |
| Big button size | UI/Settings/Rows.lua:103 (+1) | pending, label |  |  |  |
| scale size bigger smaller fit window | UI/Settings/Rows.lua:103 | pending, sentence |  |  |  |
| Lock the big button | UI/Settings/Rows.lua:104 (+1) | pending, label |  |  |  |
| lock big button position move reset middle centre center place | UI/Settings/Rows.lua:104 | pending, sentence |  |  |  |
| Big button on screen | UI/Settings/Rows.lua:105 (+1) | pending, label |  |  |  |
| show big button keep closed always waiting only in wuber | UI/Settings/Rows.lua:105 | pending, sentence |  |  |  |
| Alert character | UI/Settings/Rows.lua:106 (+3) | pending, label |  |  |  |
| bell alert alt multibox account test forget crew | UI/Settings/Rows.lua:106 | pending, sentence |  |  | glossary: crew |
| This is my alert window | UI/Settings/Rows.lua:107 (+1) | pending, label |  |  |  |
| bell alert alt multibox account window crew own driver | UI/Settings/Rows.lua:107 | pending, sentence |  |  | glossary: crew, driver |
| Show ride passphrase | UI/Settings/Rows.lua:108 (+1) | pending, label |  |  | glossary: ride |
| password code word secret phrase | UI/Settings/Rows.lua:108 | pending, sentence |  |  |  |
| Drivers on the world map | UI/Settings/Rows.lua:109 (+2) | pending, label |  |  | glossary: driver, world map |
| pins map world openmap addon | UI/Settings/Rows.lua:109 | pending, sentence |  |  |  |
| Badges over heads | UI/Settings/Rows.lua:110 (+1) | pending, label |  |  |  |
| crowns badges pioneer emblems nameplates plates crown badge heads names | UI/Settings/Rows.lua:110 | pending, sentence |  |  |  |
| Turn on friendly nameplates | UI/Settings/Rows.lua:111 (+3) | pending, sentence |  |  |  |
| nameplates plates names | UI/Settings/Rows.lua:111 | pending, label |  |  |  |
| Minimap button | UI/Settings/Rows.lua:112 (+2) | pending, label |  |  | glossary: minimap |
| minimap icon button | UI/Settings/Rows.lua:112 | pending, label |  |  | glossary: minimap |
| Effects | UI/Settings/Rows.lua:113 (+2) | pending, label |  |  |  |
| animations portals sparkles motion calm graphics fx | UI/Settings/Rows.lua:113 | pending, sentence |  |  | glossary: portal |
| Reduce motion | UI/Settings/Rows.lua:114 (+1) | pending, label |  |  |  |
| animations slide sliding still calm fade accessibility | UI/Settings/Rows.lua:114 | pending, sentence |  |  |  |
| Sounds | UI/Settings/Rows.lua:115 (+2) | pending, label |  |  |  |
| sound volume audio noise chime ping alert mute quiet | UI/Settings/Rows.lua:115 | pending, sentence |  |  |  |
| Advanced mode | UI/Settings/Rows.lua:116 (+1) | pending, label |  |  |  |
| simple advanced extra tools all settings | UI/Settings/Rows.lua:116 | pending, sentence |  |  |  |
| Theme | UI/Settings/Rows.lua:117 (+1) | pending, label |  |  |  |
| theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin | UI/Settings/Rows.lua:117 | pending, sentence |  |  |  |
| Window size | UI/Settings/Rows.lua:118 (+2) | pending, label |  |  |  |
| scale size bigger smaller zoom position move reset middle centre center | UI/Settings/Rows.lua:118 | pending, sentence |  |  |  |
| Wide pages | UI/Settings/Rows.lua:119 (+1) | pending, label |  |  |  |
| fold unfold wide narrow two pane reset per page | UI/Settings/Rows.lua:119 | pending, sentence |  |  |  |
| What Wuber sends | UI/Settings/Rows.lua:120 (+1) | pending, label |  |  |  |
| privacy limits limit hidden messages message whispers sending sent spam rate how many often chat addon | UI/Settings/Rows.lua:120 | pending, sentence |  |  | glossary: whisper |
| Login tips | UI/Settings/Rows.lua:121 (+1) | pending, label |  |  | glossary: tip |
| login tips hints help tip advice learn how tutorial coach replay | UI/Settings/Rows.lua:121 | pending, sentence |  |  | glossary: tip |
| Check my game | UI/Settings/Rows.lua:122 (+1) | pending, label |  |  |  |
| test diagnose problems broken | UI/Settings/Rows.lua:122 | pending, sentence |  |  |  |
| Map | UI/Settings/Rows.lua:133 (+2) | pending, label |  |  |  |
| Riding | UI/Settings/Rows.lua:133 (+2) | pending, label |  |  |  |
| This window | UI/Settings/Rows.lua:133 (+2) | pending, label |  |  |  |
| 1 setting reset. | UI/Settings/Rows.lua:308 | pending, sentence |  |  |  |
| Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request, once an hour for each person, never in combat. Every other line waits for your click, unless you switched it on in Messages. | UI/Settings/Rows.lua:322 | pending, sentence |  |  | glossary: whisper |
| Hidden messages go only to Wuber's own hidden channels, to your group and to your driver, your riders, your crew and your alert character, and to other Wuber players Wuber knows of or who write "wuber" in public chat (a hidden question whether they are driving, from login and before you use any feature, which shows them that you run Wuber and are online), and while you drive other Wuber players see your name, that you are online and driving, your price, place and map position, whether you are open, paused or busy, your faction and your Wuber version: at most 12 at once, then at most 2 a second. The only chat lines Wuber sends by itself are one whisper back to a public request (at most once an hour for each person; never in combat, in a raid, in an instance or during a ride) and the lines you switch on in Messages; every other line waits for your own click or key press. | UI/Settings/Rows.lua:323 | pending, sentence |  |  | glossary: crew, driver, group, raid, ride, rider, whisper |
| Friendly nameplates are on | UI/Settings/Rows.lua:407 | pending, sentence |  |  |  |
| The check isn't available in this version | UI/Settings/Rows.lua:444 | pending, sentence |  |  |  |
| Works in your game. | UI/Settings/Rows.lua:464 | pending, sentence |  |  |  |
| Crew messages: %d sent, %d refused, %d heard | UI/Settings/Rows.lua:493 | pending, format | d d d |  | glossary: crew |
| Fine. | UI/Settings/Rows.lua:511 | pending, sentence |  |  |  |
| Needs a look: see your Drive tab. | UI/Settings/Rows.lua:511 | pending, sentence |  |  |  |
|  driver line needs | UI/Settings/Rows.lua:532 | pending, label |  |  | glossary: driver |
|  driver lines need | UI/Settings/Rows.lua:532 | pending, label |  |  | glossary: driver |
|  line below needs | UI/Settings/Rows.lua:534 | pending, label |  |  |  |
|  lines below need | UI/Settings/Rows.lua:534 | pending, label |  |  |  |
| A short line riders read on your row. Empty: none. | UI/Settings/Rows.lua:689 | pending, sentence |  |  | glossary: rider |
| A short line (32 letters at most) that rides on your regular beacon, so riders read it on your row and on the Confirm card before they ask you.  | UI/Settings/Rows.lua:690 | pending, sentence |  |  | glossary: ride, rider |
| No note | UI/Settings/Rows.lua:692 | pending, label |  |  |  |
| Every Wuber user on your realm and faction sees this while you are open. | UI/Settings/Rows.lua:693 | pending, sentence |  |  |  |
| Not sent right now: your beacon is full | UI/Settings/Rows.lua:694 | pending, sentence |  |  |  |
| Not saved:  | UI/Settings/Rows.lua:695 | pending, label |  |  |  |
| it has a word Wuber doesn't allow (gold selling, links) | UI/Settings/Rows.lua:697 (+1) | pending, sentence |  |  |  |
| it has a long number in it | UI/Settings/Rows.lua:698 (+1) | pending, sentence |  |  |  |
| it has a web address in it | UI/Settings/Rows.lua:699 (+1) | pending, sentence |  |  |  |
| it has a colour code or a picture code in it | UI/Settings/Rows.lua:700 | pending, sentence |  |  |  |
| it has nothing Wuber can send (letters, digits and . , ! ? : ( ) ' - only) | UI/Settings/Rows.lua:701 | pending, sentence |  |  |  |
| the spam filter refused it | UI/Settings/Rows.lua:702 (+2) | pending, sentence |  |  |  |
| While you are open as a driver, every Wuber user on your realm and faction can see: your character's name and service name, that you are online,  | UI/Settings/Rows.lua:705 | pending, sentence |  |  | glossary: driver |
|  Off also keeps you out of riders' "Seen in the last 48 hours" counts. | UI/Settings/Rows.lua:713 | pending, sentence |  |  | glossary: rider |
| The short line a driver adds under their place. | UI/Settings/Rows.lua:715 | pending, sentence |  |  | glossary: driver |
| On: a driver's note shows on their row, in its tooltip and on the Confirm card. Off: no notes are shown. Hiding a driver hides their note too. Drivers set their own notes; Wuber can't check them. | UI/Settings/Rows.lua:716 | pending, sentence |  |  | glossary: driver |
| Press this key to click the big button, also with Wuber closed. Click Set, then press the key. Clear removes it. | UI/Settings/Rows.lua:795 | pending, sentence |  |  |  |
| None set | UI/Settings/Rows.lua:797 (+1) | pending, label |  |  |  |
| Set | UI/Settings/Rows.lua:798 (+2) | pending, label |  |  |  |
| After the fight | UI/Settings/Rows.lua:832 (+2) | pending, label |  |  |  |
| Click, then press the key you want (Shift, Ctrl or Alt with it is fine). Esc cancels. | UI/Settings/Rows.lua:865 | pending, sentence |  |  |  |
| Set a key | UI/Settings/Rows.lua:865 | pending, label |  |  |  |
| No key for the big button. | UI/Settings/Rows.lua:866 | pending, sentence |  |  |  |
| Driving: inviting | UI/Settings/Rows.lua:873 | pending, label |  |  |  |
| Public chat channels you read, not whispers. | UI/Settings/Rows.lua:876 | pending, sentence |  |  | glossary: whisper |
| On: invites riders in the public chat channels you read (see Chat channels) who name your place. Wuber can misread chat, so it asks you once when you switch this on. Off: click a name to invite. | UI/Settings/Rows.lua:877 | pending, sentence |  |  | glossary: rider |
| Invite public chat riders: off (the warning can't be shown right now). | UI/Settings/Rows.lua:904 | pending, sentence |  |  | glossary: rider |
| So new riders can find you. | UI/Settings/Rows.lua:907 | pending, sentence |  |  | glossary: rider |
| New Wuber users start with a short list of drivers to ask. On: you can be on it (only your name; riders still see you  | UI/Settings/Rows.lua:908 | pending, sentence |  |  | glossary: driver, rider |
| auto: 5, or 10 with a crew of 3+ | UI/Settings/Rows.lua:926 | pending, sentence |  |  | glossary: crew |
| One rider at a time; the next after the last pays. Size includes your crew. Over 5, the game asks once for a raid. | UI/Settings/Rows.lua:927 | pending, sentence |  |  | glossary: crew, raid, rider |
| One at a time | UI/Settings/Rows.lua:938 | pending, label |  |  |  |
| Auto | UI/Settings/Rows.lua:939 (+1) | pending, label |  |  |  |
| Advanced: one whisper, then they whisper you. | UI/Settings/Rows.lua:954 | pending, sentence |  |  | glossary: whisper |
| Whisper back to public requests | UI/Settings/Rows.lua:954 | pending, sentence |  |  | glossary: whisper |
| Whispers once to a clear public request for your place. Once an hour per person; never in combat, a raid, an instance or a ride. | UI/Settings/Rows.lua:955 | pending, sentence |  |  | glossary: raid, ride, whisper |
| Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests. | UI/Settings/Rows.lua:970 | pending, sentence |  |  | glossary: mage, portal, summon, whisper |
| Skip requests that offer less than my price | UI/Settings/Rows.lua:983 | pending, sentence |  |  |  |
| Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts. | UI/Settings/Rows.lua:984 | pending, sentence |  |  | glossary: whisper |
| Empty: off. | UI/Settings/Rows.lua:993 (+2) | pending, sentence |  |  |  |
| Lowest price I accept | UI/Settings/Rows.lua:993 | pending, label |  |  |  |
| Someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Needs Skip requests that offer less than my price off. Empty: off. | UI/Settings/Rows.lua:994 | pending, sentence |  |  | glossary: ride, whisper |
| Give a lower price to a rider who has already had enough rides from you. Set both numbers: how many rides they need (1 to 99) and how much off your price, in percent (1 to 50). Wuber counts the rides in your own earnings log, never goes under its lowest fare, and a lower price the rider typed and you accepted still wins. The rider gets no new line about it: the lower price simply appears in your normal price message. Empty: off. | UI/Settings/Rows.lua:1042 | pending, sentence |  |  | glossary: fare, ride, rider |
| Regulars: rides needed | UI/Settings/Rows.lua:1043 | pending, label |  |  | glossary: ride |
| Regulars: percent off | UI/Settings/Rows.lua:1045 | pending, label |  |  |  |
| Pause driving when I am away, in an instance or on a flight | UI/Settings/Rows.lua:1047 | pending, sentence |  |  |  |
| While you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. It carries on by itself when you are back. Whether you are online as a driver is not changed. | UI/Settings/Rows.lua:1048 | pending, sentence |  |  | glossary: driver, dungeon, flight path, raid, rider, whisper |
| The public channels Wuber reads for riders. Usually: services, trade, lookingforgroup, world, general. | UI/Settings/Rows.lua:1052 | pending, sentence |  |  | glossary: rider |
| Where your adverts go, in turn: the one posted to longest ago first. Usually services, trade, lookingforgroup. | UI/Settings/Rows.lua:1053 | pending, sentence |  |  |  |
| Read these | UI/Settings/Rows.lua:1057 (+1) | pending, label |  |  |  |
| Advertise in these | UI/Settings/Rows.lua:1074 (+1) | pending, label |  |  |  |
| A whisper with one of these is a request. | UI/Settings/Rows.lua:1089 | pending, sentence |  |  | glossary: whisper |
| Words that make a whisper a request, separated by spaces: summon summons summ sum inv invite ride taxi. | UI/Settings/Rows.lua:1090 | pending, sentence |  |  | glossary: ride, summon, whisper |
| Driving: whispers and trades | UI/Settings/Rows.lua:1093 | pending, sentence |  |  | glossary: whisper |
| Button: your click sends them. | UI/Settings/Rows.lua:1095 | pending, sentence |  |  |  |
| Button: each whisper goes out when you click the big button (the safe way). Chat box: Wuber types it, you press Enter. Off: riders are told nothing. | UI/Settings/Rows.lua:1096 | pending, sentence |  |  | glossary: rider, whisper |
| Your big-button click sends each whisper (falls back to the chat box if your whispers do not go through). | UI/Settings/Rows.lua:1098 | pending, sentence |  |  | glossary: whisper |
| Chat box | UI/Settings/Rows.lua:1099 | pending, label |  |  |  |
| Wuber puts each whisper in the chat box; Enter sends it. | UI/Settings/Rows.lua:1099 | pending, sentence |  |  | glossary: whisper |
| No whispers at all. | UI/Settings/Rows.lua:1100 | pending, sentence |  |  | glossary: whisper |
| Off | UI/Settings/Rows.lua:1100 (+1) | pending, label |  |  |  |
| Count a smaller payment as paid | UI/Settings/Rows.lua:1104 | pending, sentence |  |  |  |
| Off: they're asked for the rest. | UI/Settings/Rows.lua:1104 | pending, sentence |  |  |  |
| Off: the big button never accepts less than your price; the rider is asked for the rest. On: any payment counts. | UI/Settings/Rows.lua:1105 | pending, sentence |  |  | glossary: rider |
| Remove riders after the thanks | UI/Settings/Rows.lua:1107 | pending, sentence |  |  | glossary: rider |
| Shared with your crew. | UI/Settings/Rows.lua:1107 (+1) | pending, sentence |  |  | glossary: crew |
| After the thank-you whisper the rider is removed from your group, freeing the seat. Your crew does the same. | UI/Settings/Rows.lua:1108 | pending, sentence |  |  | glossary: crew, group, rider, whisper |
| A rider who was summoned, landed and left the group owing gold is blocked by themselves (Undo for 10 seconds). | UI/Settings/Rows.lua:1117 | pending, sentence |  |  | glossary: group, rider |
| A blocked player who asks again gets one whisper saying why (at most once every ten minutes). | UI/Settings/Rows.lua:1118 | pending, sentence |  |  | glossary: whisper |
| You get a toast with Undo. | UI/Settings/Rows.lua:1121 | pending, sentence |  |  |  |
| Block and tell them | UI/Settings/Rows.lua:1123 | pending, label |  |  |  |
| Block quietly | UI/Settings/Rows.lua:1124 | pending, label |  |  |  |
| Do nothing | UI/Settings/Rows.lua:1125 | pending, label |  |  |  |
| Nothing happens: the rider stays unblocked and you only get a toast. | UI/Settings/Rows.lua:1125 | pending, sentence |  |  | glossary: rider |
| Driving: summoning | UI/Settings/Rows.lua:1140 | pending, label |  |  |  |
| 0: never | UI/Settings/Rows.lua:1141 (+1) | pending, label |  |  |  |
| Warn me at this many shards | UI/Settings/Rows.lua:1141 | pending, sentence |  |  |  |
| A warning when your Soul Shards drop to this many, and each one lower. | UI/Settings/Rows.lua:1142 | pending, sentence |  |  | glossary: soul shard |
| Advanced: only if the button won't cast. | UI/Settings/Rows.lua:1146 | pending, sentence |  |  |  |
| Summoning spell name | UI/Settings/Rows.lua:1146 | pending, label |  |  |  |
| The summoning spell's name as your game shows it, if the button can't find it (another language). Empty: found by itself. | UI/Settings/Rows.lua:1147 | pending, sentence |  |  |  |
| Found by itself | UI/Settings/Rows.lua:1148 | pending, label |  |  |  |
| Driving: adverts | UI/Settings/Rows.lua:1150 | pending, label |  |  |  |
| Advert reminder | UI/Settings/Rows.lua:1151 | pending, label |  |  |  |
| The Advertise button turns violet and rings after this many minutes (15 at least). It never posts by itself. | UI/Settings/Rows.lua:1152 | pending, sentence |  |  |  |
| Would hold as a lead | UI/Settings/Rows.lua:1158 | pending, label |  |  |  |
| Would ignore | UI/Settings/Rows.lua:1158 (+1) | pending, label |  |  |  |
| Would invite | UI/Settings/Rows.lua:1158 | pending, label |  |  |  |
| Would skip | UI/Settings/Rows.lua:1158 | pending, label |  |  |  |
| Type or paste a chat line and choose where it came from. Wuber says what Auto mode would do with it, and why: invite, hold as a lead, skip or ignore. It follows your own settings, your price, Lowest price I accept and the pause. Nothing is sent, nobody is invited and nothing is saved. | UI/Settings/Rows.lua:1159 | pending, sentence |  |  |  |
| Nothing is sent or saved. | UI/Settings/Rows.lua:1163 | pending, sentence |  |  |  |
| What would this line do? | UI/Settings/Rows.lua:1163 (+1) | pending, sentence |  |  |  |
| Paste a chat line | UI/Settings/Rows.lua:1178 | pending, label |  |  |  |
| Public chat | UI/Settings/Rows.lua:1191 | pending, label |  |  |  |
| The line was said in a public channel you read. | UI/Settings/Rows.lua:1191 | pending, sentence |  |  |  |
| The line was whispered to you. | UI/Settings/Rows.lua:1192 | pending, sentence |  |  |  |
| Driving: the big button | UI/Settings/Rows.lua:1201 | pending, label |  |  |  |
| Fit: sized for your window | UI/Settings/Rows.lua:1202 | pending, sentence |  |  |  |
| Makes the floating big button bigger or smaller. Fit window sizes it for small screens. | UI/Settings/Rows.lua:1203 | pending, sentence |  |  |  |
| Fit | UI/Settings/Rows.lua:1212 | pending, label |  |  |  |
| Sizes the big button for your game window by itself (good for small screens). | UI/Settings/Rows.lua:1213 | pending, sentence |  |  |  |
| No moving it by accident. | UI/Settings/Rows.lua:1221 | pending, sentence |  |  |  |
| Locked: shift-drag doesn't move the floating big button. | UI/Settings/Rows.lua:1222 | pending, sentence |  |  |  |
| Reset place | UI/Settings/Rows.lua:1224 (+1) | pending, label |  |  |  |
| Puts the floating big button back where it starts. | UI/Settings/Rows.lua:1225 | pending, sentence |  |  |  |
| The big button is back in place | UI/Settings/Rows.lua:1234 | pending, sentence |  |  |  |
| Shows the floating big button (with the mini list under it) while the Wuber window is closed. | UI/Settings/Rows.lua:1237 | pending, sentence |  |  |  |
| Keeps the big button on screen while you're closed and whether or not anyone is in your list. | UI/Settings/Rows.lua:1238 | pending, sentence |  |  |  |
| Always | UI/Settings/Rows.lua:1243 | pending, label |  |  |  |
| When riders wait | UI/Settings/Rows.lua:1244 | pending, label |  |  | glossary: rider |
| Hidden when Wuber is closed. | UI/Settings/Rows.lua:1245 | pending, sentence |  |  |  |
| Only in Wuber | UI/Settings/Rows.lua:1245 | pending, label |  |  |  |
| Driving: more | UI/Settings/Rows.lua:1262 | pending, label |  |  |  |
| A character you have logged in on another account: it flashes, beeps and shows a banner when one of your windows needs a click. Empty: off. | UI/Settings/Rows.lua:1265 | pending, sentence |  |  |  |
| A character on another account. | UI/Settings/Rows.lua:1266 | pending, sentence |  |  |  |
| Name-Realm (empty: off) | UI/Settings/Rows.lua:1278 | pending, label |  |  |  |
| Test | UI/Settings/Rows.lua:1289 (+1) | pending, label |  |  |  |
| No alert character set | UI/Settings/Rows.lua:1296 (+1) | pending, label |  |  |  |
| Test sent | UI/Settings/Rows.lua:1296 (+1) | pending, label |  |  |  |
| Sends one test alert to your alert character: it should flash, beep and show a banner. | UI/Settings/Rows.lua:1298 | pending, sentence |  |  |  |
| Forget | UI/Settings/Rows.lua:1300 (+1) | pending, label |  |  |  |
| Forgotten | UI/Settings/Rows.lua:1306 | pending, label |  |  |  |
| On your alert character: forget which drivers it listens to (it learns again from the next hello). | UI/Settings/Rows.lua:1308 | pending, sentence |  |  | glossary: driver |
| On: this window takes the first crew hello only from your own driver, so nobody else can make your alert ring. Turn it on in the window you keep for alerts. | UI/Settings/Rows.lua:1311 | pending, sentence |  |  | glossary: crew, driver |
| A short tip inside Wuber the next time you open it. | UI/Settings/Rows.lua:1354 | pending, sentence |  |  | glossary: tip |
| Replay | UI/Settings/Rows.lua:1357 (+1) | pending, label |  |  |  |
| Shows the first-open tips again, from the first: how to find a driver, how paying works and where to sell summons. | UI/Settings/Rows.lua:1358 | pending, sentence |  |  | glossary: driver, summon, tip |
| A summon that beats flying: beside the flight map, on it, and while you fly. | UI/Settings/Rows.lua:1360 | pending, sentence |  |  | glossary: summon |
| Shows a faster summon at a flight master's map, and once mid-flight. Never in combat or during a ride. Off: no cards. | UI/Settings/Rows.lua:1361 | pending, sentence |  |  | glossary: flight master, ride, summon |
| List players who offer a summon in public chat. They are not Wuber drivers. | UI/Settings/Rows.lua:1373 | pending, sentence |  |  | glossary: driver, summon |
| Lists players who offer a summon in public chat you can already see, even if they don't use Wuber. They are not Wuber drivers and Wuber can't check them. Nothing about them is saved or sent. A row lasts 5 minutes. Off: nothing is listed. | UI/Settings/Rows.lua:1374 | pending, sentence |  |  | glossary: driver, summon |
| Some pages open out to two panes. | UI/Settings/Rows.lua:1390 | pending, sentence |  |  |  |
| Auto: pages that need room (the drivers, booking, trips, settings and the Drive screens) open wide when your game  | UI/Settings/Rows.lua:1391 | pending, sentence |  |  | glossary: driver |
| Open wide where it helps, when there is room. | UI/Settings/Rows.lua:1395 | pending, sentence |  |  |  |
| Always narrow | UI/Settings/Rows.lua:1396 | pending, label |  |  |  |
| Always phone-sized. | UI/Settings/Rows.lua:1396 | pending, sentence |  |  |  |
| Reset | UI/Settings/Rows.lua:1409 (+3) | pending, label |  |  |  |
| Every page is back to Auto | UI/Settings/Rows.lua:1428 | pending, sentence |  |  |  |
| Each page remembers whether you opened or closed it with the button at the top. This forgets them all: every page goes back to Auto. | UI/Settings/Rows.lua:1430 | pending, sentence |  |  |  |
| Driving: riders and notes | UI/Settings/Rows.lua:1437 | pending, sentence |  |  | glossary: rider |
| Two words you and the rider both see. | UI/Settings/Rows.lua:1439 (+1) | pending, sentence |  |  | glossary: rider |
| On: you and a Wuber rider see the same two words, so you know it's the right person. Your crew follows the captain. | UI/Settings/Rows.lua:1440 | pending, sentence |  |  | glossary: crew, rider |
| Follows your captain's setting. | UI/Settings/Rows.lua:1488 | pending, sentence |  |  |  |
| Look of the Wuber window. | UI/Settings/Rows.lua:1552 | pending, sentence |  |  |  |
| Founder (automatic) | UI/Settings/Find.lua:62 (+2) | pending, label |  |  |  |
| Why you might see few drivers | UI/Settings/Find.lua:96 | pending, sentence |  |  | glossary: driver |
| A report to copy. Nothing is sent. | UI/Settings/Find.lua:97 | pending, sentence |  |  |  |
| how do does did i me my we can could would should will to where is are was what whats which  | UI/Settings/Find.lua:154 | pending, sentence |  |  |  |
| Ask or search settings | UI/Settings/Find.lua:306 | pending, label |  |  |  |
| Ask or search: how do I mute sounds? | UI/Settings/Find.lua:306 | pending, sentence |  |  |  |
| Search settings | UI/Settings/Find.lua:306 (+3) | pending, label |  |  |  |
| Clears the search. | UI/Settings/Find.lua:341 | pending, sentence |  |  |  |
| Click and type a word (sound, invite, map, price) to find a setting. Esc or the x clears it. | UI/Settings/Find.lua:351 (+1) | pending, sentence |  |  |  |
| Help: how Wuber finds drivers | UI/Settings/Find.lua:432 | pending, sentence |  |  | glossary: driver |
| Why you might see few or no drivers, and what helps. | UI/Settings/Find.lua:432 | pending, sentence |  |  | glossary: driver |
| Opens a short report to copy: your Wuber version, game build, window and the last errors. Other players' names become "player 1", "player 2" and nothing is sent. | UI/Settings/Find.lua:435 | pending, sentence |  |  |  |
| Report a bug | UI/Settings/Find.lua:435 (+4) | pending, label |  |  |  |
| No settings match | UI/Settings/Find.lua:446 | pending, label |  |  |  |
| Try another word, like sound, invite or map. | UI/Settings/Find.lua:450 | pending, sentence |  |  |  |
| Clears the search and shows every section again. | UI/Settings/Find.lua:456 | pending, sentence |  |  |  |
| the pages' frame, not a list | UI/Settings/Pages.lua:59 | pending, sentence |  |  |  |
| Wuber's settings are in Wuber's own window. | UI/Settings/Pages.lua:162 | pending, sentence |  |  |  |
| Open Wuber settings | UI/Settings/Pages.lua:166 (+1) | pending, label |  |  |  |
| In combat. Try again when it ends. | UI/Settings/Pages.lua:170 | pending, sentence |  |  |  |
| Opens Wuber's own settings window. | UI/Settings/Pages.lua:180 | pending, sentence |  |  |  |
| How Wuber finds drivers | UI/Settings/Pages.lua:235 | pending, label |  |  | glossary: driver |
| Wuber is a radio network. Drivers call out; every Wuber on your realm hears them. | UI/Settings/Pages.lua:238 | pending, sentence |  |  | glossary: driver |
| It reaches every Wuber on your realm. | UI/Settings/Pages.lua:240 | pending, sentence |  |  |  |
| Whispers are the backup, so a driver may show a few seconds late. A driver's price comes only from that driver's own character. | UI/Settings/Pages.lua:242 | pending, sentence |  |  | glossary: driver, whisper |
| More users, more drivers. Your list grows with every ride and favourite. | UI/Settings/Pages.lua:244 | pending, sentence |  |  | glossary: driver, ride |
| Each ruleset is its own world. You only see your own. | UI/Settings/Pages.lua:248 | pending, sentence |  |  |  |
| World map: best with the free OpenMap addon. | UI/Settings/Pages.lua:250 | pending, sentence |  |  | glossary: world map |
| Nobody there? Wait a minute. Tap Ping drivers. Tap Tell me. | UI/Settings/Pages.lua:252 | pending, sentence |  |  | glossary: driver |
| Nothing here is shared outside the game, and Wuber never sends anything in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off). | UI/Settings/Pages.lua:254 | pending, sentence |  |  | glossary: rider |
| Your time, invites, the flight master tip, hidden drivers. | UI/Settings/Pages.lua:268 | pending, sentence |  |  | glossary: driver, flight master, tip |
| For Warlocks and crews: badge, adverts, invites, trades, the shift's split. | UI/Settings/Pages.lua:269 | pending, sentence |  |  | glossary: crew, warlock |
| Drivers on the world map, OpenMap, the minimap button. | UI/Settings/Pages.lua:270 | pending, sentence |  |  | glossary: driver, minimap, world map |
| Pings, chimes and the summon alert; portals, sparkles, crowns and badges over heads. | UI/Settings/Pages.lua:271 | pending, sentence |  |  | glossary: portal, summon |
| Sound and effects | UI/Settings/Pages.lua:271 | pending, label |  |  |  |
| Size, wide pages, position, tips, updates and Check my game. | UI/Settings/Pages.lua:272 | pending, sentence |  |  | glossary: tip |
| Back to Settings: every section and the search. | UI/Settings/Panel.lua:125 | pending, sentence |  |  |  |
| Close Settings. Changes are saved as you make them. | UI/Settings/Panel.lua:126 | pending, sentence |  |  |  |
| Hover over anything for help | UI/Settings/Panel.lua:136 | pending, sentence |  |  |  |
| Drivers you chose to hide. | UI/Settings/Panel.lua:197 | pending, sentence |  |  | glossary: driver |
| In Advanced mode, right-click a driver's card to hide them. This shows every hidden driver again. | UI/Settings/Panel.lua:198 | pending, sentence |  |  | glossary: driver |
| Show all | UI/Settings/Panel.lua:198 (+1) | pending, label |  |  |  |
| 1 driver is back | UI/Settings/Panel.lua:206 | pending, label |  |  | glossary: driver |
| No hidden drivers | UI/Settings/Panel.lua:206 | pending, label |  |  | glossary: driver |
| Only the driver you booked; nobody else. | UI/Settings/Panel.lua:217 | pending, sentence |  |  | glossary: driver |
| When the driver you booked invites you, Wuber joins their group for you. Invites from anyone else are left alone. | UI/Settings/Panel.lua:218 | pending, sentence |  |  | glossary: driver, group |
| A few seconds after you've paid. | UI/Settings/Panel.lua:220 | pending, sentence |  |  |  |
| Leaves the driver's group by itself a few seconds after you've paid (never in combat). | UI/Settings/Panel.lua:221 | pending, sentence |  |  | glossary: driver, group |
| for time saved | UI/Settings/Panel.lua:224 | pending, label |  |  |  |
| Wuber shows how much flying each summon saves. This turns that time into gold, so you can see if a fare is worth it. | UI/Settings/Panel.lua:225 | pending, sentence |  |  | glossary: fare, summon |
| Drag to set how much an hour of your time is worth, from 1g to 100g. | UI/Settings/Panel.lua:231 | pending, sentence |  |  |  |
| Whispers and Wuber app requests. | UI/Settings/Panel.lua:241 | pending, sentence |  |  | glossary: whisper |
| Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite. | UI/Settings/Panel.lua:242 | pending, sentence |  |  | glossary: summon |
| One line in public chat, by the same click. | UI/Settings/Panel.lua:245 | pending, sentence |  |  |  |
| Opening also posts one advert line in public chat. At most once every 15 minutes. Never in combat, never without your click. Change the words in Messages. | UI/Settings/Panel.lua:246 | pending, sentence |  |  |  |
| On your card, pin and over your head. | UI/Settings/Panel.lua:249 | pending, sentence |  |  |  |
| A badge riders see next to your name. Pick one, or none. A founder has the crown in place of none: it shows on the card when no other badge is picked, and it can't be given to anyone else. | UI/Settings/Panel.lua:250 | pending, sentence |  |  | glossary: rider |
| Your founder's crown. It always shows on your pin and over your head. Pick it to show it on your card too, in place of another badge. It can't be given to anyone else. | UI/Settings/Panel.lua:332 | pending, sentence |  |  |  |
| No badge. | UI/Settings/Panel.lua:334 | pending, sentence |  |  |  |
| Best with OpenMap: installed | UI/Settings/Panel.lua:358 (+1) | pending, sentence |  |  |  |
| Best with OpenMap: not installed | UI/Settings/Panel.lua:358 (+1) | pending, sentence |  |  |  |
| Pins show drivers, prices and your route on the world map; click one to book. Best with OpenMap; works without it. | UI/Settings/Panel.lua:359 | pending, sentence |  |  | glossary: driver, world map |
| The Wuber button by the minimap. | UI/Settings/Panel.lua:362 | pending, sentence |  |  | glossary: minimap |
| Over your head, for you and others. | UI/Settings/Panel.lua:373 | pending, sentence |  |  |  |
| Show my Pioneer emblem | UI/Settings/Panel.lua:373 | pending, label |  |  |  |
| You are one of Wuber's Pioneers, so others with Wuber see a spinning emblem over your head. Turn this off to hide it, for you and for them. | UI/Settings/Panel.lua:374 | pending, sentence |  |  |  |
| Sound | UI/Settings/Panel.lua:382 | pending, label |  |  |  |
| Pings, chimes and the summon alert. | UI/Settings/Panel.lua:383 | pending, sentence |  |  | glossary: summon |
| Plays a sound when a driver accepts, when the summon is up, and on milestones. | UI/Settings/Panel.lua:384 | pending, sentence |  |  | glossary: driver, summon |
| Portals, sparkles and celebrations. | UI/Settings/Panel.lua:388 | pending, sentence |  |  | glossary: portal |
| Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you. | UI/Settings/Panel.lua:389 | pending, sentence |  |  | glossary: minimap, summon |
| Every effect, full screen portals included. | UI/Settings/Panel.lua:391 | pending, sentence |  |  | glossary: portal |
| Full | UI/Settings/Panel.lua:391 | pending, label |  |  |  |
| Effects in the window only, still badges. | UI/Settings/Panel.lua:392 | pending, sentence |  |  |  |
| Light | UI/Settings/Panel.lua:392 | pending, label |  |  |  |
| No effects. Calm and quick. | UI/Settings/Panel.lua:393 | pending, sentence |  |  |  |
| Nothing slides, grows, pulses or turns. Pages and sheets fade in place instead. | UI/Settings/Panel.lua:398 | pending, sentence |  |  |  |
| Crowns and badges over nameplates. | UI/Settings/Panel.lua:402 | pending, sentence |  |  |  |
| Crowns, badges and Pioneer emblems over nameplates. | UI/Settings/Panel.lua:402 | pending, sentence |  |  |  |
| Shows badges, crowns and Pioneer emblems (violet riders, teal drivers) over heads. Needs friendly nameplates on. Not in dungeons or raids. | UI/Settings/Panel.lua:403 | pending, sentence |  |  | glossary: driver, dungeon, raid, rider |
| Shows driver badges (and the founders' crown) above players' heads. Needs friendly nameplates on. | UI/Settings/Panel.lua:404 | pending, sentence |  |  | glossary: driver |
| Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. Out of combat only. | UI/Settings/Panel.lua:419 | pending, sentence |  |  |  |
| Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. | UI/Settings/Panel.lua:420 | pending, sentence |  |  |  |
| Every setting, and Wuber's extra tools. | UI/Settings/Panel.lua:433 | pending, sentence |  |  |  |
| Advanced mode shows every setting, the wide window, crews, statistics and the other extra tools. Turning it off hides them again and changes nothing you have set. | UI/Settings/Panel.lua:434 | pending, sentence |  |  | glossary: crew |
| let go to apply | UI/Settings/Panel.lua:441 | pending, label |  |  |  |
| Makes the Wuber window bigger or smaller. | UI/Settings/Panel.lua:442 | pending, sentence |  |  |  |
| Drag to make the window bigger or smaller. | UI/Settings/Panel.lua:451 | pending, sentence |  |  |  |
| Window back in its usual place | UI/Settings/Panel.lua:484 | pending, sentence |  |  |  |
| Window moves after combat | UI/Settings/Panel.lua:489 | pending, sentence |  |  |  |
| Puts the window back at its usual place and size: the middle of the screen, or beside the chat box when the middle would cover it. | UI/Settings/Panel.lua:495 | pending, sentence |  |  |  |
| See what your game supports. | UI/Settings/Panel.lua:510 | pending, sentence |  |  |  |
| Check | UI/Settings/Panel.lua:511 | pending, label |  |  |  |
| Tests the game features Wuber uses (drawing, the map, the network, summons) and lists the results. | UI/Settings/Panel.lua:511 | pending, sentence |  |  | glossary: summon |
| 1 driver is hidden. | UI/Settings/Panel.lua:654 | pending, sentence |  |  | glossary: driver |
| In Advanced mode, right-click a card to hide a driver. | UI/Settings/Panel.lua:654 | pending, sentence |  |  | glossary: driver |
| Founder (automatic): the crown shows on your card. | UI/Settings/Panel.lua:724 | pending, sentence |  |  |  |
| Your badge shows on your card. Pick the crown to show it again. | UI/Settings/Panel.lua:725 | pending, sentence |  |  |  |
| Back to where you were. | UI/Settings/Panel.lua:869 | pending, sentence |  |  |  |
| Where to get Wuber | UI/Settings/Panel.lua:927 (+2) | pending, label |  |  |  |
| Click the box, then press Ctrl+C to copy the address. | UI/Settings/Panel.lua:961 (+1) | pending, sentence |  |  |  |
| Tips | UI/Settings/Panel.lua:972 (+1) | pending, label |  |  | glossary: tip |
| A short hint on the Ride tab. | UI/Settings/Panel.lua:973 | pending, sentence |  |  | glossary: ride |
| Show a tip | UI/Settings/Panel.lua:975 (+1) | pending, label |  |  | glossary: tip |
| Shows a short Wuber tip again on the Ride tab. | UI/Settings/Panel.lua:980 | pending, sentence |  |  | glossary: ride, tip |
| Something not working? | UI/Settings/Panel.lua:984 | pending, sentence |  |  |  |
| Make a report to copy. Nothing is sent. | UI/Settings/Panel.lua:985 | pending, sentence |  |  |  |
| Opens a short report to copy. Other players' names are left out and nothing is sent:  | UI/Settings/Panel.lua:992 | pending, sentence |  |  |  |
| No tip now: try again out of combat. | UI/Settings/Panel.lua:1062 | pending, sentence |  |  | glossary: tip |
| No tip now: try again after your ride. | UI/Settings/Panel.lua:1063 | pending, sentence |  |  | glossary: ride, tip |
| You have seen every tip. | UI/Settings/Panel.lua:1064 | pending, sentence |  |  | glossary: tip |
| Tips are on. The next one shows when you open Wuber. | UI/Settings/Panel.lua:1066 (+1) | pending, sentence |  |  | glossary: tip |
| Help: finding drivers | UI/Settings/Panel.lua:1417 | pending, label |  |  | glossary: driver |
| How Wuber finds drivers: why you might see few or none, and what helps. | UI/Settings/Panel.lua:1417 | pending, sentence |  |  | glossary: driver |
| Opens a short report to copy. Nothing is sent. | UI/Settings/Panel.lua:1426 | pending, sentence |  |  |  |
| Book | UI/Bird.lua:114 (+2) | pending, label |  |  |  |
| Book this summon instead of flying. The flight map stays open. | UI/Bird.lua:117 | pending, sentence |  |  | glossary: summon |
| Hide this tip. | UI/Bird.lua:126 | pending, sentence |  |  | glossary: tip |
| Don't show again | UI/Bird.lua:133 (+2) | pending, label |  |  |  |
| No more flight master tips. Turn them back on in Settings > Riding > Flight offers. | UI/Bird.lua:138 | pending, sentence |  |  | glossary: flight master, tip |
| No more of these tips. Turn them back on in Settings > Riding > Flight offers. | UI/Bird.lua:141 | pending, sentence |  |  | glossary: tip |
| A Wuber driver summons there faster than the flight. Click to book. | UI/Bird.lua:145 | pending, sentence |  |  | glossary: driver, summon |
| Skip the bird | UI/Bird.lua:146 | pending, label |  |  |  |
| about 1 min | UI/Bird.lua:320 | pending, label |  |  |  |
| Skip the bird: already shown for this flight map. | UI/Bird.lua:346 | pending, sentence |  |  |  |
| Skip the bird: off. Turn Flight offers on in Settings, Riding. | UI/Bird.lua:348 | pending, sentence |  |  |  |
| Skip the bird: not in combat. | UI/Bird.lua:350 | pending, sentence |  |  |  |
| Skip the bird: not during a cinematic. | UI/Bird.lua:351 | pending, sentence |  |  |  |
| Skip the bird: shows a few seconds after login. | UI/Bird.lua:352 | pending, sentence |  |  |  |
| Skip the bird: your ride is waiting for its summon. | UI/Bird.lua:354 | pending, sentence |  |  | glossary: ride, summon |
| Skip the bird: no flight map is open. | UI/Bird.lua:355 | pending, sentence |  |  |  |
| Skip the bird: no room beside the flight map. | UI/Bird.lua:359 | pending, sentence |  |  |  |
| Skip the bird: no driver is open. | UI/Bird.lua:383 | pending, sentence |  |  | glossary: driver |
| Flight map prices: off in Settings (Riding, Flight offers). | UI/FlightPins.lua:578 | pending, sentence |  |  |  |
| Flight map prices: this flight map is not one Wuber knows. | UI/FlightPins.lua:583 | pending, sentence |  |  |  |
| Flight map prices: no open driver summons to a place on this flight map. | UI/FlightPins.lua:584 | pending, sentence |  |  | glossary: driver, summon |
| Opens Wuber on this driver. You still click Request yourself. | UI/InFlight.lua:119 | pending, sentence |  |  | glossary: driver |
| Don't show | UI/InFlight.lua:124 | pending, label |  |  |  |
| No more offers while you fly. To get them back, turn Flight offers off and on in Settings (Riding). | UI/InFlight.lua:128 | pending, sentence |  |  |  |
| No more offers while you fly. | UI/InFlight.lua:129 | pending, sentence |  |  |  |
| Drag to move | UI/InFlight.lua:136 | pending, label |  |  |  |
| Mid-flight offer: off in Settings (Riding, Flight offers). | UI/InFlight.lua:451 | pending, sentence |  |  |  |
| Mid-flight offer: already shown on this flight. | UI/InFlight.lua:454 | pending, sentence |  |  |  |
| Mid-flight offer: in combat. | UI/InFlight.lua:455 | pending, sentence |  |  |  |
| Mid-flight offer: on a ride. | UI/InFlight.lua:456 | pending, sentence |  |  | glossary: ride |
| Mid-flight offer: time left is unknown. | UI/InFlight.lua:458 | pending, sentence |  |  |  |
| Mid-flight offer: under 90 seconds left. | UI/InFlight.lua:459 | pending, sentence |  |  |  |
| Mid-flight offer: no open driver to that place. | UI/InFlight.lua:460 | pending, sentence |  |  | glossary: driver |
| Mid-flight offer: no room beside Wuber's window. | UI/InFlight.lua:461 | pending, sentence |  |  |  |
| Open the screen this tip is about. | UI/Tips.lua:279 | pending, sentence |  |  | glossary: tip |
| Show me | UI/Tips.lua:279 | pending, label |  |  |  |
| Turn login tips off. Settings > Riding > Tips turns them back on. | UI/Tips.lua:281 | pending, sentence |  |  | glossary: tip |
| Show the next tip now. | UI/Tips.lua:284 | pending, sentence |  |  | glossary: tip |
| Hide this tip. You won't see it again. | UI/Tips.lua:294 | pending, sentence |  |  | glossary: tip |
| Tip | UI/Tips.lua:325 | pending, label |  |  | glossary: tip |
| TIPS OFF | UI/Tips.lua:417 | pending, label |  |  | glossary: tip |
| Login tip: off in Settings (Riding, Tips). | UI/Tips.lua:560 | pending, sentence |  |  | glossary: tip |
| Login tip: waits until the first-open guide has run. | UI/Tips.lua:562 | pending, sentence |  |  | glossary: tip |
| Login tip: you have seen every tip. | UI/Tips.lua:569 | pending, sentence |  |  | glossary: tip |
| Login tip: shows the next time you open Wuber. | UI/Tips.lua:574 | pending, sentence |  |  | glossary: tip |
| Login tip: not in combat. | UI/Tips.lua:576 | pending, sentence |  |  | glossary: tip |
| Login tip: not during a cinematic. | UI/Tips.lua:577 | pending, sentence |  |  | glossary: tip |
| Login tip: not during a ride. | UI/Tips.lua:578 | pending, sentence |  |  | glossary: ride, tip |
| Login tip: it shows on the Ride tab's first screen. | UI/Tips.lua:579 | pending, sentence |  |  | glossary: ride, tip |
| Login tip: shows a few seconds after login. | UI/Tips.lua:580 | pending, sentence |  |  | glossary: tip |
| Login tip: waits for the card or guide on screen to close. | UI/Tips.lua:581 | pending, sentence |  |  | glossary: tip |
| What's new in Wuber 2.4 | UI/WhatsNew.lua:41 (+4) | pending, label |  |  |  |
| Auto mode is careful now: Wuber invites by itself when a whisper clearly asks for a ride (public chat buyers only if you switch that on). Anything a whisper leaves unclear waits in your list as a lead. | UI/WhatsNew.lua:42 | pending, sentence |  |  | glossary: ride, whisper |
| Wuber can whisper back once to a clear public request for a summon to your place. Settings, Driving, "Whisper back to public requests" turns it off. | UI/WhatsNew.lua:43 | pending, sentence |  |  | glossary: summon, whisper |
| The flight master's map shows price tags beside places an open driver summons to, and mid-flight Wuber may offer a faster summon. | UI/WhatsNew.lua:44 | pending, sentence |  |  | glossary: driver, flight master, summon |
| Settings has a new Theme row: Classic, Daylight, Night or Fel. The window changes colour at once. | UI/WhatsNew.lua:49 | pending, sentence |  |  |  |
| If a driver removes you from the group at the summon box, the ride now ends with "Removed from the group". Map pulses are calmer. | UI/WhatsNew.lua:50 | pending, sentence |  |  | glossary: driver, group, ride, summon |
| Drivers: Customers shows the last ride's tip, and you can type "WTS" in your own advert line. | UI/WhatsNew.lua:51 | pending, sentence |  |  | glossary: driver, ride, tip |
| Drivers: Settings, Driving has "Skip requests that offer less than my price" and "Lowest price I accept". Wuber pauses driving when you are away, in an instance or on a flight. New: Regulars (a lower price for returning riders, off by default) and a Main window button on the small console. | UI/WhatsNew.lua:55 | pending, sentence |  |  | glossary: driver, rider |
| Exit the game completely and start it again once: this update adds new files. | UI/WhatsNew.lua:57 (+1) | pending, sentence |  |  |  |
| New arcane effects on the rider and driver screens. Settings, Sound, "Effects" turns them down (Light) or off. | UI/WhatsNew.lua:61 | pending, sentence |  |  | glossary: driver, rider |
| Drivers: you need 2 helpers in your group before you can open. Until then Open is greyed out and says what is missing. | UI/WhatsNew.lua:62 | pending, sentence |  |  | glossary: driver, group |
| Drivers: a crew member who disconnects no longer counts as one of your 2 helpers, and the small console's Open is greyed out until your crew is in the group. | UI/WhatsNew.lua:67 | pending, sentence |  |  | glossary: crew, driver, group |
| Reduce motion now stops the arcane effects at once. | UI/WhatsNew.lua:68 | pending, sentence |  |  |  |
| What's new card: not in combat. | UI/WhatsNew.lua:131 | pending, sentence |  |  |  |
| What's new card: not during a cinematic. | UI/WhatsNew.lua:132 | pending, sentence |  |  |  |
| What's new card: shows a few seconds after login. | UI/WhatsNew.lua:133 (+1) | pending, sentence |  |  |  |
| What's new card: not during a ride. | UI/WhatsNew.lua:134 | pending, sentence |  |  | glossary: ride |
| What's new card: not during a flight. | UI/WhatsNew.lua:135 | pending, sentence |  |  |  |
| What's new card: waits for another message to close. | UI/WhatsNew.lua:136 | pending, sentence |  |  |  |
| What's new card: not while you are summoning. | UI/WhatsNew.lua:137 | pending, sentence |  |  |  |
| What's new card: waits for the card or guide on screen to close. | UI/WhatsNew.lua:138 | pending, sentence |  |  |  |
| What's new card: no room beside the Wuber window. | UI/WhatsNew.lua:146 | pending, sentence |  |  |  |
| See what's new | UI/WhatsNew.lua:317 (+2) | pending, label |  |  |  |
| Show what changed in this version. | UI/WhatsNew.lua:317 (+1) | pending, sentence |  |  |  |
| Hide this card. You won't see it again. | UI/WhatsNew.lua:318 (+2) | pending, sentence |  |  |  |
| Not now | UI/WhatsNew.lua:318 | pending, label |  |  |  |
| What's new | UI/WhatsNew.lua:375 | pending, label |  |  |  |
| One of your favourites | UI/Map/Pins.lua:243 | pending, label |  |  |  |
| Busy right now | UI/Map/Pins.lua:247 | pending, label |  |  |  |
| Group full | UI/Map/Pins.lua:258 | pending, label |  |  | glossary: group |
|  rider waiting | UI/Map/Pins.lua:261 | pending, label |  |  | glossary: rider |
|  riders waiting | UI/Map/Pins.lua:261 | pending, label |  |  | glossary: rider |
| This is you | UI/Map/Pins.lua:264 | pending, label |  |  |  |
| Can't take requests now | UI/Map/Pins.lua:266 | pending, label |  |  |  |
| Ride here | UI/Map/Map.lua:430 | pending, label |  |  | glossary: ride |
| Wuber only | UI/Map/Map.lua:552 (+2) | pending, label |  |  |  |
| Dims the rest of the map so Wuber's pins stand out. | UI/Map/Map.lua:579 | pending, sentence |  |  |  |
| Wuber drivers | UI/Map/Map.lua:824 | pending, label |  |  | glossary: driver |
| Leave combat first, then open the map. | UI/Map/Map.lua:890 | pending, sentence |  |  |  |
| services, trade, lookingforgroup, world, general | Drive/Core.lua:78 | pending, sentence |  |  |  |
| services, trade, lookingforgroup | Drive/Core.lua:82 | pending, sentence |  |  |  |
| Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread | Drive/Core.lua:233 | pending, sentence |  |  |  |
| Cancel | Drive/Core.lua:346 (+1) | pending, label |  |  |  |
| Yes | Drive/Core.lua:346 (+2) | pending, label |  |  |  |
| our spot | Drive/Core.lua:866 | pending, label |  |  |  |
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
| lock taxi | Drive/Careful.lua:708 | pending, label |  |  |  |
| locks taxi | Drive/Careful.lua:708 | pending, label |  |  |  |
| warlock taxi | Drive/Careful.lua:708 | pending, label |  |  | glossary: warlock |
| no text | Drive/AutoReply.lua:235 (+1) | pending, label |  |  |  |
| wuber tag | Drive/AutoReply.lua:237 | pending, label |  |  |  |
| seller word | Drive/AutoReply.lua:256 (+1) | pending, label |  |  |  |
| no portal word | Drive/AutoReply.lua:274 | pending, label |  |  | glossary: portal |
| port me | Drive/AutoReply.lua:275 | pending, label |  |  |  |
| tp me | Drive/AutoReply.lua:275 | pending, label |  |  |  |
| no asking shape | Drive/AutoReply.lua:276 | pending, label |  |  |  |
| advert phrase | Drive/AutoReply.lua:278 | pending, label |  |  |  |
| no served place | Drive/AutoReply.lua:283 (+1) | pending, label |  |  |  |
| more than one place | Drive/AutoReply.lua:297 (+4) | pending, label |  |  |  |
| place not served | Drive/AutoReply.lua:323 (+2) | pending, label |  |  |  |
| reply too long | Drive/AutoReply.lua:325 (+2) | pending, label |  |  |  |
| whisper back would not invite | Drive/AutoReply.lua:365 | pending, sentence |  |  | glossary: whisper |
| whisper back is not a request | Drive/AutoReply.lua:368 | pending, sentence |  |  | glossary: whisper |
| whisper back place check failed | Drive/AutoReply.lua:371 | pending, sentence |  |  | glossary: whisper |
| whisper back would not route here | Drive/AutoReply.lua:376 | pending, sentence |  |  | glossary: whisper |
| too soon after the last whisper back | Drive/AutoReply.lua:396 | pending, sentence |  |  | glossary: whisper |
| whisper back limit for the hour reached | Drive/AutoReply.lua:399 | pending, sentence |  |  | glossary: whisper |
| portal whisper back limit for the hour reached | Drive/AutoReply.lua:408 | pending, sentence |  |  | glossary: portal, whisper |
| not a driver | Drive/AutoReply.lua:416 (+1) | pending, label |  |  | glossary: driver |
| not open | Drive/AutoReply.lua:419 (+1) | pending, label |  |  |  |
| Inviting riders who whisper you or ask in the app is off | Drive/AutoReply.lua:423 | pending, sentence |  |  | glossary: rider, whisper |
| Listing people who ask for a summon in public chat is off | Drive/AutoReply.lua:426 | pending, sentence |  |  | glossary: summon |
| Whisper back to public requests is off | Drive/AutoReply.lua:429 | pending, sentence |  |  | glossary: whisper |
| whispers are not set to go by themselves | Drive/AutoReply.lua:434 | pending, sentence |  |  | glossary: whisper |
| the game refuses addon chat | Drive/AutoReply.lua:437 (+3) | pending, sentence |  |  |  |
| the game refuses addon invites | Drive/AutoReply.lua:440 | pending, sentence |  |  |  |
| cannot invite | Drive/AutoReply.lua:449 | pending, label |  |  |  |
| in combat | Drive/AutoReply.lua:452 (+1) | pending, label |  |  |  |
| in a raid | Drive/AutoReply.lua:455 (+1) | pending, label |  |  | glossary: raid |
| in an instance | Drive/AutoReply.lua:458 (+1) | pending, label |  |  |  |
| paused (away or on a flight) | Drive/AutoReply.lua:462 | pending, sentence |  |  |  |
| a ride is in progress | Drive/AutoReply.lua:465 | pending, label |  |  | glossary: ride |
| invites paused | Drive/AutoReply.lua:468 | pending, label |  |  |  |
| group is full | Drive/AutoReply.lua:473 | pending, label |  |  | glossary: group |
| not a full name | Drive/AutoReply.lua:478 (+3) | pending, label |  |  |  |
| in your group | Drive/AutoReply.lua:489 (+2) | pending, label |  |  | glossary: group |
| another driver | Drive/AutoReply.lua:492 (+1) | pending, label |  |  | glossary: driver |
| never a rider | Drive/AutoReply.lua:499 (+1) | pending, label |  |  | glossary: rider |
| not served again yet | Drive/AutoReply.lua:502 (+1) | pending, label |  |  |  |
| already a rider | Drive/AutoReply.lua:506 | pending, label |  |  | glossary: rider |
| already whispered within the hour | Drive/AutoReply.lua:509 | pending, sentence |  |  |  |
| another driver's turn | Drive/AutoReply.lua:605 | pending, label |  |  | glossary: driver |
| not a clear request | Drive/AutoReply.lua:614 | pending, label |  |  |  |
| Also answer portal requests is off | Drive/AutoReply.lua:617 | pending, sentence |  |  | glossary: portal |
| nowhere to remember the whisper | Drive/AutoReply.lua:665 | pending, sentence |  |  | glossary: whisper |
| could not send | Drive/AutoReply.lua:673 (+1) | pending, label |  |  |  |
| caster cashier castAt endAt arrivedAt paidAt joinedAt invitedAt greeted thanked reminded short shortTold walked priority gone busy  | Drive/Queue.lua:326 | pending, sentence |  |  |  |
| Convert to raid | Drive/Queue.lua:843 | pending, label |  |  | glossary: raid |
| left without paying | Drive/Queue.lua:1045 | pending, label |  |  |  |
| astral recall | Drive/Queue.lua:1757 | pending, label |  |  |  |
| {service} - instant summons to {dest} for {price}! Whisper me "{keyword}" for an invite. | Drive/Chat.lua:45 | pending, sentence |  |  | glossary: summon, whisper |
| {service}: summoning you to {dest} now - please accept the summon! The ride is {price}; just open trade with any of us when you land. | Drive/Chat.lua:46 | pending, sentence |  |  | glossary: ride, summon |
| {service}: a summon to {dest} is {price}. Whisper me "{keyword}" and your invite is on its way. | Drive/Chat.lua:47 | pending, sentence |  |  | glossary: summon, whisper |
| Welcome to {dest}, {name}! Your ride was {price} - please open trade with any of us. Thank you! | Drive/Chat.lua:48 | pending, sentence |  |  | glossary: ride |
| Thank you, {name}! Enjoy {dest} - {service} is here whenever you need a lift. | Drive/Chat.lua:49 | pending, sentence |  |  |  |
| Thank you for the tip, {name}! Enjoy {dest} - {service} is here whenever you need a lift. | Drive/Chat.lua:50 | pending, sentence |  |  | glossary: tip |
| Thanks {name}! That was {paid} of {price} - could you trade the remaining {due}? Much appreciated. | Drive/Chat.lua:51 | pending, sentence |  |  |  |
| {service}: you are already in a group - leave it and whisper me "{keyword}" again for your invite. | Drive/Chat.lua:52 | pending, sentence |  |  | glossary: group, whisper |
| {service}: saw you need a summon to {dest} - it's {price}. Accept the invite and we'll bring you right over! | Drive/Chat.lua:53 | pending, sentence |  |  | glossary: summon |
| Sorry {name}, {service} won't be summoning you: {reason}. | Drive/Chat.lua:54 | pending, sentence |  |  |  |
| Sorry {name}, that invite was my mistake. Have a good one! | Drive/Chat.lua:55 | pending, sentence |  |  |  |
| {service}: we summon to {places}. Where would you like to go? Whisper me the place. | Drive/Chat.lua:57 | pending, sentence |  |  | glossary: summon, whisper |
| {summoner}: please summon {name} | Drive/Chat.lua:58 | pending, sentence |  |  | glossary: summon |
| Summon coming from {caster} - accept it when it pops | Drive/Chat.lua:59 | pending, sentence |  |  | glossary: summon |
| Summoning {name} - click the portal please | Drive/Chat.lua:60 | pending, sentence |  |  | glossary: portal |
| Book me in one tap next time: get the Wuber addon on CurseForge (search "Wuber"). | Drive/Chat.lua:62 | pending, sentence |  |  |  |
| Sorry {name}, I've moved to {dest} - no summon to {from} right now. | Drive/Chat.lua:65 | pending, sentence |  |  | glossary: summon |
| You can still pay by mail, {name}: send {due} to {payto} by mail, subject Wuber. | Drive/Chat.lua:68 | pending, sentence |  |  |  |
| You're next, {name}. I'll invite you as soon as there is room. | Drive/Chat.lua:71 | pending, sentence |  |  |  |
| {service}: summoning you to {dest} now - please accept the summon! The ride is {price}; please open a trade with {payto} when you land. | Drive/Chat.lua:77 | pending, sentence |  |  | glossary: ride, summon |
| Thanks for riding {service}! Please open a trade with {payto} and type {price}. | Drive/Chat.lua:78 | pending, sentence |  |  |  |
| {service}: saw you need a summon to {dest} - it's {price}, paid to {payto} by trade. Accept the invite and we'll bring you right over! | Drive/Chat.lua:79 | pending, sentence |  |  | glossary: summon |
| Thank you, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift. | Drive/Chat.lua:80 | pending, sentence |  |  |  |
| Thank you for the tip, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift. | Drive/Chat.lua:81 | pending, sentence |  |  | glossary: tip |
| any of us | Drive/Chat.lua:259 (+2) | pending, label |  |  |  |
| no such message | Drive/Chat.lua:355 | pending, label |  |  |  |
| not a text | Drive/Chat.lua:364 | pending, label |  |  |  |
| Dan Rider | Drive/Chat.lua:372 (+1) | pending, label |  |  | glossary: rider |
| dan rider | Drive/Chat.lua:372 (+1) | pending, label |  |  | glossary: rider |
| you left without paying last time | Drive/Chat.lua:373 (+2) | pending, sentence |  |  |  |
| it is empty | Drive/Chat.lua:383 | pending, label |  |  |  |
| No whisper sent by the button showed up in your chat. From now on a whisper goes into the chat box and your Enter sends it. | Drive/Chat.lua:569 | pending, sentence |  |  | glossary: whisper |
| Somebody | Drive/Trade.lua:181 | pending, label |  |  |  |
| Paused: away | Drive/Service.lua:87 | pending, label |  |  |  |
| Paused: in an instance | Drive/Service.lua:87 | pending, label |  |  |  |
| Paused: on a flight | Drive/Service.lua:87 | pending, label |  |  |  |
| Paused: crew not complete | Drive/Service.lua:88 | pending, sentence |  |  | glossary: crew |
| Open needs 2 others in your group to click the portal: invite them from Crew. | Drive/Service.lua:98 (+1) | pending, sentence |  |  | glossary: crew, group, portal |
| is not a Warlock | Drive/Service.lua:463 (+1) | pending, label |  |  | glossary: warlock |
| does not know the summoning spell | Drive/Service.lua:465 | pending, sentence |  |  |  |
| has no Soul Shards | Drive/Service.lua:467 (+1) | pending, label |  |  | glossary: soul shard |
| summon on cooldown | Drive/Service.lua:468 (+1) | pending, label |  |  | glossary: summon |
| not in the group | Drive/Service.lua:477 | pending, label |  |  | glossary: group |
| its window is silent | Drive/Service.lua:479 | pending, label |  |  |  |
|  Drain Soul a mob as it dies to make more. | Drive/Service.lua:600 | pending, sentence |  |  |  |
| you are away | Drive/LineTest.lua:22 | pending, label |  |  |  |
| you are in an instance | Drive/LineTest.lua:22 | pending, label |  |  |  |
| you are on a flight | Drive/LineTest.lua:22 | pending, label |  |  |  |
| your crew is not complete | Drive/LineTest.lua:23 | pending, sentence |  |  | glossary: crew |
| not clear enough | Drive/LineTest.lua:35 | pending, label |  |  |  |
| nothing typed | Drive/LineTest.lua:46 | pending, label |  |  |  |
| you are not online as a driver | Drive/LineTest.lua:48 | pending, sentence |  |  | glossary: driver |
| you do not read public chat | Drive/LineTest.lua:53 | pending, sentence |  |  |  |
| a game link, not a request | Drive/LineTest.lua:55 | pending, sentence |  |  |  |
| a cancel; nothing is done by itself | Drive/LineTest.lua:63 | pending, sentence |  |  |  |
| asks your price; waits for your click | Drive/LineTest.lua:64 | pending, sentence |  |  |  |
| not a clear request; waits for your click | Drive/LineTest.lua:65 | pending, sentence |  |  |  |
| a Wuber rider's request | Drive/LineTest.lua:67 | pending, label |  |  | glossary: rider |
| asks for another place; waits for your click | Drive/LineTest.lua:94 | pending, sentence |  |  |  |
| clear request; Invite public chat riders is off | Drive/LineTest.lua:99 | pending, sentence |  |  | glossary: rider |
| clear request; you invite riders yourself | Drive/LineTest.lua:103 | pending, sentence |  |  | glossary: rider |
| you are on our blocked list | Drive/Ready.lua:127 | pending, sentence |  |  |  |
| Your old summoning addon is still on: it drives until you switch it off. | Drive/Ready.lua:162 | pending, sentence |  |  |  |
| Another addon drives for Wuber now. | Drive/Ready.lua:163 | pending, sentence |  |  |  |
| Set up driving to run a summoning service with a Warlock friend. | Drive/Ready.lua:167 | pending, sentence |  |  | glossary: warlock |
| You lead the group: only the leader can invite riders. | Drive/Ready.lua:170 | pending, sentence |  |  | glossary: group, rider |
| Choose | Drive/Ready.lua:179 (+2) | pending, label |  |  |  |
| Choose who summons | Drive/Ready.lua:179 (+1) | pending, label |  |  | glossary: summon |
| Crew not set up yet: who summons with you? | Drive/Ready.lua:219 | pending, sentence |  |  | glossary: crew, summon |
| Set up my crew | Drive/Ready.lua:219 (+2) | pending, label |  |  | glossary: crew |
| Crew | Drive/Ready.lua:225 (+8) | pending, label |  |  | the group of Warlocks and helpers a driver works with (noun); glossary: crew |
| Hearing Wuber from all of them. | Drive/Ready.lua:232 | pending, sentence |  |  |  |
| Knows the summoning spell. | Drive/Ready.lua:251 | pending, sentence |  |  |  |
| The summoning spell isn't known yet: a Warlock trainer teaches it at level 20. | Drive/Ready.lua:251 | pending, sentence |  |  | glossary: level, warlock |
| The Soul Shard count can't be read. | Drive/Ready.lua:255 | pending, sentence |  |  | glossary: soul shard |
| No Soul Shards: Drain Soul a mob as it dies to make one. | Drive/Ready.lua:257 | pending, sentence |  |  | glossary: soul shard |
|  - riders bring a friend | Drive/Ready.lua:266 | pending, label |  |  | glossary: rider |
| Me as caster | Drive/Ready.lua:286 | pending, label |  |  |  |
| Whoever clicks casts. | Drive/Ready.lua:286 | pending, sentence |  |  |  |
| You lead the group: this window invites riders. | Drive/Ready.lua:292 | pending, sentence |  |  | glossary: group, rider |
| Another window leads and invites; this one helps. | Drive/Ready.lua:293 | pending, sentence |  |  |  |
| Someone else | Drive/Ready.lua:296 | pending, label |  |  |  |
| Whispers go out when you click the big button. | Drive/Ready.lua:302 (+1) | pending, sentence |  |  | glossary: whisper |
| Whispers go in the chat box: Enter sends each one. | Drive/Ready.lua:303 | pending, sentence |  |  | glossary: whisper |
| Whispers are off: riders are told nothing. | Drive/Ready.lua:304 | pending, sentence |  |  | glossary: rider, whisper |
| Another addon now drives for Wuber: your driving is closed. | Drive/Ready.lua:329 | pending, sentence |  |  |  |
| Make or join a raid first. | Drive/Raid.lua:70 | pending, sentence |  |  | glossary: raid |
| You need lead or assist | Drive/Raid.lua:95 (+2) | pending, label |  |  |  |
| Raid summons stopped: you're back to selling summons. | Drive/Raid.lua:109 | pending, sentence |  |  | glossary: raid, summon |
| Raid summons stopped: you left the raid. | Drive/Raid.lua:444 | pending, sentence |  |  | glossary: raid, summon |
| Raid summons stopped: the crew captain left the group. | Drive/Raid.lua:458 | pending, sentence |  |  | glossary: crew, group, raid, summon |
| Raid summons paused: you need lead or assist. | Drive/Raid.lua:474 | pending, sentence |  |  | glossary: raid, summon |
| Nobody runs raid summons in your group. | Drive/Raid.lua:594 | pending, sentence |  |  | glossary: group, raid, summon |
| %d %s · %d wrong | Drive/Log.lua:572 | pending, format | d s d |  |  |
| Fri | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| Mon | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| Sat | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| Sun | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| Thu | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| Tue | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| Wed | Drive/Log.lua:761 (+2) | pending, label |  |  |  |
| last 7 days | Drive/Log.lua:939 | pending, label |  |  |  |
| %s, this window: %d rides, %s in %.1f open hours%s; %d riders seen (%d for %s). | Drive/Log.lua:945 | pending, format | s d s f s d d s |  | glossary: ride, rider |
| The heatmap (gold per open hour, by weekday and hour) is in the Drive tab: Earnings. | Drive/Log.lua:948 | pending, sentence |  |  |  |
| Answer | Drive/Cast.lua:69 (+1) | pending, label |  |  |  |
| Price for | Drive/Cast.lua:69 | pending, label |  |  |  |
| Refuse | Drive/Cast.lua:69 | pending, label |  |  |  |
| Remind | Drive/Cast.lua:69 (+1) | pending, label |  |  |  |
| Thank | Drive/Cast.lua:69 (+1) | pending, label |  |  |  |
| Ask | Drive/Cast.lua:70 | pending, label |  |  |  |
| Greet | Drive/Cast.lua:70 | pending, label |  |  |  |
| Say sorry to | Drive/Cast.lua:70 | pending, label |  |  |  |
| Wuber tip for | Drive/Cast.lua:70 | pending, label |  |  | glossary: tip |
| Tell | Drive/Cast.lua:71 (+3) | pending, label |  |  |  |
| thanks for the tip | Drive/Cast.lua:72 | pending, label |  |  | glossary: tip |
| the price | Drive/Cast.lua:72 (+1) | pending, label |  |  |  |
| why not | Drive/Cast.lua:72 | pending, label |  |  |  |
| a reminder to pay | Drive/Cast.lua:73 | pending, label |  |  |  |
| the greeting | Drive/Cast.lua:73 | pending, label |  |  |  |
| the rest is due | Drive/Cast.lua:73 | pending, label |  |  |  |
| they're in a group | Drive/Cast.lua:73 | pending, label |  |  | glossary: group |
| how to get Wuber | Drive/Cast.lua:74 | pending, label |  |  |  |
| that you've moved | Drive/Cast.lua:74 | pending, label |  |  |  |
| a question about where to go | Drive/Cast.lua:75 | pending, sentence |  |  |  |
| how to pay by mail | Drive/Cast.lua:75 | pending, label |  |  |  |
| Enum | Drive/Cast.lua:249 | pending, label |  |  |  |
| Pending | Drive/Cast.lua:262 | pending, label |  |  |  |
| Declined | Drive/Cast.lua:264 | pending, label |  |  |  |
| not found in the group | Drive/Cast.lua:425 | pending, label |  |  | glossary: group |
| already here | Drive/Cast.lua:427 | pending, label |  |  |  |
| another station | Drive/Cast.lua:428 | pending, label |  |  | glossary: station |
| place changed | Drive/Cast.lua:430 | pending, label |  |  |  |
| summon pending | Drive/Cast.lua:446 | pending, label |  |  | glossary: summon |
| nobody listed | Drive/Cast.lua:456 | pending, label |  |  |  |
| waiting for them to accept it | Drive/Plan.lua:54 (+1) | pending, sentence |  |  |  |
| no second summon while it is up: it would waste a Soul Shard | Drive/Plan.lua:58 (+1) | pending, sentence |  |  | glossary: soul shard, summon |
| they open a trade with any of you and type the gold | Drive/Plan.lua:62 | pending, sentence |  |  |  |
| waiting for them to join the group | Drive/Plan.lua:65 | pending, sentence |  |  | glossary: group |
| nobody new is invited: tap Resume | Drive/Plan.lua:73 (+1) | pending, sentence |  |  |  |
| click a name in the list to invite | Drive/Plan.lua:78 | pending, sentence |  |  |  |
| the group leader invites | Drive/Plan.lua:79 | pending, label |  |  | glossary: group |
| the invite goes out as soon as there is room | Drive/Plan.lua:79 | pending, sentence |  |  |  |
| nobody new is invited until you are back | Drive/Plan.lua:83 | pending, sentence |  |  |  |
| they are offline | Drive/Plan.lua:93 | pending, label |  |  |  |
| they are already here - no summon needed | Drive/Plan.lua:94 | pending, sentence |  |  | glossary: summon |
| they asked for another place | Drive/Plan.lua:95 | pending, sentence |  |  |  |
| no summon to send right now | Drive/Plan.lua:96 | pending, sentence |  |  | glossary: summon |
| taken off the list: right-click their portrait to remove them | Drive/Plan.lua:102 | pending, sentence |  |  |  |
| Open - waiting for riders | Drive/Plan.lua:106 (+1) | pending, sentence |  |  | glossary: rider |
| click: accepts the trade | Drive/Plan.lua:152 | pending, label |  |  |  |
| click Trade in the trade window | Drive/Plan.lua:154 | pending, sentence |  |  |  |
| you put something in - accept by hand | Drive/Plan.lua:162 | pending, sentence |  |  |  |
| accept by hand if that is fine | Drive/Plan.lua:168 | pending, sentence |  |  |  |
| asks the raid to click,  | Drive/Plan.lua:404 | pending, label |  |  | glossary: raid |
| calls the clickers,  | Drive/Plan.lua:421 | pending, label |  |  |  |
| a moment - making sure no other summoner takes them | Drive/Plan.lua:426 | pending, sentence |  |  |  |
| the raid clicks the portal | Drive/Plan.lua:430 | pending, sentence |  |  | glossary: portal, raid |
| CLICK THE PORTAL | Drive/Plan.lua:433 (+1) | pending, label |  |  | glossary: portal |
| a Warlock | Drive/Plan.lua:434 | pending, label |  |  | glossary: warlock |
| nobody is summoned: tap Resume | Drive/Plan.lua:436 | pending, sentence |  |  |  |
| No Soul Shards on this Warlock | Drive/Plan.lua:438 (+1) | pending, sentence |  |  | glossary: soul shard, warlock |
| the other summoners take the raiders | Drive/Plan.lua:438 | pending, sentence |  |  |  |
|  raider wants | Drive/Plan.lua:447 | pending, label |  |  |  |
|  raiders want | Drive/Plan.lua:447 | pending, label |  |  |  |
| your summoners take them in turn | Drive/Plan.lua:448 | pending, sentence |  |  |  |
| Raid summons - nobody waiting | Drive/Plan.lua:455 | pending, sentence |  |  | glossary: raid, summon |
| raiders say 123 in raid chat to ask | Drive/Plan.lua:456 | pending, sentence |  |  | glossary: raid |
| your crew clicks the portal | Drive/Plan.lua:482 | pending, sentence |  |  | glossary: crew, portal |
| your crew | Drive/Plan.lua:487 (+1) | pending, label |  |  | glossary: crew |
| tells the price,  | Drive/Plan.lua:494 | pending, label |  |  |  |
| , then Enter sends the price | Drive/Plan.lua:495 | pending, sentence |  |  |  |
| click, then press Enter to send it | Drive/Plan.lua:500 | pending, sentence |  |  |  |
| Your crew | Drive/Plan.lua:505 (+1) | pending, label |  |  | glossary: crew |
| click the portal here when it opens | Drive/Plan.lua:506 | pending, sentence |  |  | glossary: portal |
| Your Warlock | Drive/Plan.lua:515 | pending, label |  |  | glossary: warlock |
| asked in chat - click the portal when it opens | Drive/Plan.lua:516 | pending, sentence |  |  | glossary: portal |
| click the portal when it opens | Drive/Plan.lua:517 | pending, sentence |  |  | glossary: portal |
| Closed | Drive/Plan.lua:530 (+4) | pending, label |  |  | a driver's status: not taking bookings |
| Raid summons stopped | Drive/Plan.lua:536 | pending, label |  |  | glossary: raid, summon |
| tap Open in Wuber's Drive tab | Drive/Plan.lua:537 | pending, sentence |  |  |  |
| tap Start in Wuber's Drive tab | Drive/Plan.lua:537 | pending, sentence |  |  |  |
| Tap Open below to start taking riders | Drive/Plan.lua:538 | pending, sentence |  |  | glossary: rider |
| Tap Start below to begin raid summons | Drive/Plan.lua:538 | pending, sentence |  |  | glossary: raid, summon |
| tap Open below | Drive/Plan.lua:540 | pending, label |  |  |  |
| tap Start below | Drive/Plan.lua:540 | pending, label |  |  |  |
| the same line went to them under 10 minutes ago | Drive/AutoLines.lua:112 | pending, sentence |  |  |  |
| did not ask you by the app or a whisper | Drive/AutoLines.lua:121 | pending, sentence |  |  | glossary: whisper |
| their whisper was not a clear request | Drive/AutoLines.lua:126 | pending, sentence |  |  | glossary: whisper |
| invited from public chat | Drive/AutoLines.lua:128 | pending, label |  |  |  |
| no such line | Drive/AutoLines.lua:163 | pending, label |  |  |  |
| switched off | Drive/AutoLines.lua:164 | pending, label |  |  |  |
| no rider | Drive/AutoLines.lua:165 | pending, label |  |  | glossary: rider |
| raid summons | Drive/AutoLines.lua:168 | pending, label |  |  | glossary: raid, summon |
| whispers are off | Drive/AutoLines.lua:169 | pending, label |  |  | glossary: whisper |
| no name | Drive/AutoLines.lua:176 (+1) | pending, label |  |  |  |
| not on your list | Drive/AutoLines.lua:177 | pending, label |  |  |  |
| a lead, not a rider | Drive/AutoLines.lua:178 | pending, label |  |  | glossary: rider |
| not waiting in your line | Drive/AutoLines.lua:180 | pending, label |  |  |  |
| not a rider in your group | Drive/AutoLines.lua:182 | pending, sentence |  |  | glossary: group, rider |
| already in your group | Drive/AutoLines.lua:189 | pending, label |  |  | glossary: group |
| not in your group | Drive/AutoLines.lua:191 (+1) | pending, label |  |  | glossary: group |
| a crew member | Drive/AutoLines.lua:194 | pending, label |  |  | glossary: crew |
| pay reminders are off | Drive/AutoLines.lua:200 | pending, label |  |  |  |
| not landed yet | Drive/AutoLines.lua:201 | pending, label |  |  |  |
| already reminded on this ride | Drive/AutoLines.lua:202 | pending, sentence |  |  | glossary: ride |
| has the app: their own screen shows their place | Drive/AutoLines.lua:204 | pending, sentence |  |  |  |
| you invite riders yourself | Drive/AutoLines.lua:206 | pending, sentence |  |  | glossary: rider |
| not the group's leader | Drive/AutoLines.lua:209 | pending, label |  |  | glossary: group |
| not first in your line | Drive/AutoLines.lua:210 | pending, label |  |  |  |
| already told on this ride | Drive/AutoLines.lua:212 | pending, sentence |  |  | glossary: ride |
| already greeted | Drive/AutoLines.lua:214 | pending, label |  |  |  |
| no words to send | Drive/AutoLines.lua:233 | pending, label |  |  |  |
| secure attribute | Drive/Button.lua:745 | pending, label |  |  |  |
| Paused during combat | Drive/Button.lua:781 (+1) | pending, label |  |  |  |
| the button works again after the fight | Drive/Button.lua:781 (+1) | pending, sentence |  |  |  |
| A click presses Trade in the trade window. | Drive/Button.lua:901 | pending, sentence |  |  |  |
| Nothing to click right now: the button says what comes next. | Drive/Button.lua:903 | pending, sentence |  |  |  |
| Wuber driving | Drive/Button.lua:914 | pending, label |  |  |  |
| Regular | Drive/Button.lua:932 | pending, label |  |  |  |
| Does what it says: one click, one step. | Drive/Button.lua:1083 | pending, sentence |  |  |  |
| The big button | Drive/Button.lua:1083 (+2) | pending, label |  |  |  |
| skipped and blocked by hand | Drive/Button.lua:1136 | pending, sentence |  |  |  |
| . They are still in the group: right-click their portrait to remove them. | Drive/Button.lua:1140 | pending, sentence |  |  | glossary: group |
| off screen | Drive/Button.lua:1171 | pending, label |  |  |  |
| under the window | Drive/Button.lua:1175 (+1) | pending, label |  |  |  |
| chat moved | Drive/Button.lua:1183 | pending, label |  |  |  |
| drive beacon | Drive/Net.lua:678 | pending, label |  |  |  |
| drive request | Drive/Net.lua:679 | pending, label |  |  |  |
| drive cancel | Drive/Net.lua:680 | pending, label |  |  |  |
| drive rating | Drive/Net.lua:681 | pending, label |  |  |  |
| Another addon | Drive/Net.lua:768 | pending, label |  |  |  |
| No player named '%s' is currently playing. | Drive/Bell.lua:435 | pending, format | s |  |  |
| not one of your crew - Settings > Driving > Alert character > Forget, then Test from a crew window, trusts a new crew | Drive/Bell.lua:496 | pending, sentence |  |  | glossary: crew |
| Wuber - click to dismiss | Drive/Bell.lua:636 | pending, label |  |  |  |
| Alert | Drive/Bell.lua:638 | pending, label |  |  |  |
| Click to hide this banner. The alert count stays until you click it. | Drive/Bell.lua:638 | pending, sentence |  |  |  |
| Alerts | Drive/Bell.lua:662 | pending, label |  |  |  |
| Click to clear the alert count and close this box. | Drive/Bell.lua:662 | pending, sentence |  |  |  |
| not ready | Drive/Bell.lua:736 | pending, label |  |  |  |
| no such name | Drive/Bell.lua:745 | pending, label |  |  |  |
| no alert character set | Drive/Bell.lua:760 | pending, label |  |  |  |
| Test - the alert works | Drive/Bell.lua:762 | pending, label |  |  |  |
| Removing riders after their ride | Drive/Commands.lua:79 | pending, sentence |  |  | glossary: ride, rider |
| Opening the trade for a rider who landed | Drive/Commands.lua:80 | pending, sentence |  |  | glossary: rider |
| Listing people who ask for a summon in public chat | Drive/Commands.lua:81 | pending, sentence |  |  | glossary: summon |
| Inviting riders in the public chat channels you read who name your place | Drive/Commands.lua:82 | pending, sentence |  |  | glossary: rider |
| One rider at a time | Drive/Commands.lua:83 | pending, label |  |  | glossary: rider |
| Blocking riders who leave without paying | Drive/Commands.lua:84 | pending, sentence |  |  | glossary: rider |
| Telling blocked players why | Drive/Commands.lua:85 | pending, sentence |  |  |  |
| Reminding riders who haven't paid | Drive/Commands.lua:86 | pending, sentence |  |  | glossary: rider |
| Only casting with a Soul Shard | Drive/Commands.lua:87 | pending, sentence |  |  | glossary: soul shard |
| Inviting riders who whisper you or ask in the app | Drive/Commands.lua:89 | pending, sentence |  |  | glossary: rider, whisper |
| Counting a smaller payment as paid | Drive/Commands.lua:90 | pending, sentence |  |  |  |
| Accepting your crew's invites | Drive/Commands.lua:91 | pending, sentence |  |  | glossary: crew |
| Whispering raiders when their summon starts | Drive/Commands.lua:92 | pending, sentence |  |  | glossary: summon |
| Asking the raid to click the portal | Drive/Commands.lua:93 | pending, sentence |  |  | glossary: portal, raid |
| Pausing you when you are away | Drive/Commands.lua:94 | pending, sentence |  |  |  |
| Showing what riders want | Drive/Commands.lua:95 | pending, label |  |  | glossary: rider |
| Sharing notes with your own accounts | Drive/Commands.lua:96 | pending, sentence |  |  |  |
| Driving commands (everything is also in the Drive tab and Settings): | Drive/Commands.lua:104 | pending, sentence |  |  |  |
| Can't open right now. | Drive/Commands.lua:130 | pending, sentence |  |  |  |
| Can't close right now. | Drive/Commands.lua:131 | pending, sentence |  |  |  |
| Open: raid summons. Raiders who say 123 in raid chat are summoned at no charge. | Drive/Commands.lua:135 | pending, sentence |  |  | glossary: raid, summon |
| Closed. Nobody is invited or asked to pay. | Drive/Commands.lua:139 | pending, sentence |  |  |  |
| your crew's Warlock | Drive/Commands.lua:152 | pending, label |  |  | glossary: crew, warlock |
| Paused: nobody is summoned until you resume. | Drive/Commands.lua:160 | pending, sentence |  |  |  |
| Paused: nobody new is invited. Riders already with you carry on. | Drive/Commands.lua:160 | pending, sentence |  |  | glossary: rider |
| Resumed. | Drive/Commands.lua:161 (+1) | pending, sentence |  |  |  |
|  (where you stand) | Drive/Commands.lua:186 | pending, label |  |  |  |
| Your crew is cleared. | Drive/Commands.lua:199 | pending, sentence |  |  | glossary: crew |
| You left the crew. | Drive/Commands.lua:202 | pending, sentence |  |  | glossary: crew |
| The crew wizard isn't loaded. | Drive/Commands.lua:206 | pending, sentence |  |  | glossary: crew |
| Timed adverts are off. Advertise still posts to the first channel joined. | Drive/Commands.lua:213 | pending, sentence |  |  |  |
| Join Trade or LookingForGroup first. | Drive/Commands.lua:237 | pending, sentence |  |  |  |
| Your advert line was refused by the spam filter: change it in Messages. | Drive/Commands.lua:239 | pending, sentence |  |  |  |
| There's no advert to post. | Drive/Commands.lua:241 | pending, sentence |  |  |  |
| Your advert is in the chat box: press Enter to post it. | Drive/Commands.lua:247 | pending, sentence |  |  |  |
| No advert reminder. | Drive/Commands.lua:255 | pending, sentence |  |  |  |
| Whoever clicks first casts. | Drive/Commands.lua:271 | pending, sentence |  |  |  |
| You are the main caster (the next Warlock takes over when you can't). | Drive/Commands.lua:273 | pending, sentence |  |  | glossary: warlock |
| No Soul Shard warning. | Drive/Commands.lua:283 | pending, sentence |  |  | glossary: soul shard |
| Key removed. | Drive/Commands.lua:295 | pending, sentence |  |  |  |
| Escape can't be the big button's key. The key was removed. | Drive/Commands.lua:299 | pending, sentence |  |  |  |
|  after this fight. | Drive/Commands.lua:302 | pending, sentence |  |  |  |
| Open first. | Drive/Commands.lua:312 | pending, sentence |  |  |  |
| blocked by hand | Drive/Commands.lua:354 (+3) | pending, label |  |  |  |
| Wuber can't whisper by itself on this game: whispers go by the button (macro) or the chat box. | Drive/Commands.lua:379 | pending, sentence |  |  | glossary: whisper |
| the summoning spell | Drive/Commands.lua:471 | pending, label |  |  |  |
| , which isn't in this spellbook. | Drive/Commands.lua:472 | pending, sentence |  |  |  |
| No alert character. | Drive/Commands.lua:486 | pending, sentence |  |  |  |
| This window forgot the crews it alerted for. | Drive/Commands.lua:492 | pending, sentence |  |  | glossary: crew |
| Counts reset. | Drive/Commands.lua:502 (+1) | pending, sentence |  |  |  |
| This version can't switch modes. | Drive/Commands.lua:519 | pending, sentence |  |  |  |
| not now | Drive/Commands.lua:524 | pending, label |  |  |  |
| Selling summons. | Drive/Commands.lua:531 | pending, sentence |  |  | glossary: summon |
| No summoner chosen: pick a Warlock friend in the crew wizard. | Drive/Commands.lua:573 | pending, sentence |  |  | glossary: crew, warlock |
| You summon (no summoners chosen). | Drive/Commands.lua:573 | pending, sentence |  |  | glossary: summon |
|  - switched off | Drive/Commands.lua:587 | pending, label |  |  |  |
| Everything the game refused before is tried again. | Drive/Commands.lua:595 | pending, sentence |  |  |  |
| , paused | Drive/Commands.lua:601 (+1) | pending, label |  |  |  |
| The big button is shown. | Drive/Commands.lua:619 | pending, sentence |  |  |  |
| The big button stays where it is. | Drive/Commands.lua:627 | pending, sentence |  |  |  |
| Shift-drag the big button to move it. | Drive/Commands.lua:631 | pending, sentence |  |  |  |
| The big button is back in the middle. | Drive/Commands.lua:635 | pending, sentence |  |  |  |
| Stations | UI/Driver/State.lua:249 (+2) | pending, label |  |  | glossary: station |
| Choose who summons first: a Warlock has to cast | UI/Driver/State.lua:301 | pending, sentence |  |  | glossary: summon, warlock |
| You need lead or assist in your raid | UI/Driver/State.lua:302 | pending, sentence |  |  | glossary: raid |
| Set up driving first | UI/Driver/State.lua:303 | pending, label |  |  |  |
| Your old summoning addon is still on | UI/Driver/State.lua:304 (+1) | pending, sentence |  |  |  |
| Another addon drives for you right now | UI/Driver/State.lua:305 | pending, sentence |  |  |  |
| Your captain starts and stops the raid summons. | UI/Driver/State.lua:306 | pending, sentence |  |  | glossary: raid, summon |
|  rider is | UI/Driver/State.lua:358 | pending, label |  |  | glossary: rider |
|  riders are | UI/Driver/State.lua:358 | pending, label |  |  | glossary: rider |
| Tip: put the word Wuber in any advert you type yourself. Wuber players' addons hear it and find you. | UI/Driver/State.lua:403 | pending, sentence |  |  | glossary: tip |
| Only your crew's Warlocks can pause | UI/Driver/State.lua:417 | pending, sentence |  |  | glossary: crew, warlock |
| Couldn't make the advert | UI/Driver/State.lua:430 | pending, label |  |  |  |
| Join Trade or General first | UI/Driver/State.lua:430 | pending, sentence |  |  |  |
| Not in combat | UI/Driver/State.lua:430 | pending, label |  |  |  |
| No adverts while your crew is not complete. | UI/Driver/State.lua:431 | pending, sentence |  |  | glossary: crew |
| Your advert line was refused by the spam check. Change it in Messages. | UI/Driver/State.lua:455 | pending, sentence |  |  |  |
| Couldn't post the advert | UI/Driver/State.lua:457 | pending, label |  |  |  |
| Advertise | UI/Driver/State.lua:523 (+4) | pending, label |  |  |  |
| Advertise! | UI/Driver/State.lua:532 | pending, sentence |  |  |  |
| In combat | UI/Driver/State.lua:540 (+1) | pending, label |  |  |  |
| No channel | UI/Driver/State.lua:542 | pending, label |  |  |  |
| summon accepted | UI/Driver/Rows.lua:67 | pending, label |  |  | glossary: summon |
| declined: summon again? | UI/Driver/Rows.lua:68 | pending, sentence |  |  | glossary: summon |
| summon declined | UI/Driver/Rows.lua:68 | pending, label |  |  | glossary: summon |
| has the summon window | UI/Driver/Rows.lua:72 (+3) | pending, label |  |  | glossary: summon |
| already in a group | UI/Driver/Rows.lua:84 | pending, label |  |  | glossary: group |
| asked the price - answered | UI/Driver/Rows.lua:85 | pending, sentence |  |  |  |
| asks the price | UI/Driver/Rows.lua:85 | pending, label |  |  |  |
| asked in chat | UI/Driver/Rows.lua:87 (+1) | pending, label |  |  |  |
| in the queue | UI/Driver/Rows.lua:89 | pending, label |  |  |  |
| ready to summon | UI/Driver/Rows.lua:95 | pending, label |  |  | glossary: summon |
| summon again | UI/Driver/Rows.lua:95 | pending, label |  |  | glossary: summon |
| is here (no ride) | UI/Driver/Rows.lua:104 | pending, label |  |  | glossary: ride |
| paid, left | UI/Driver/Rows.lua:111 | pending, label |  |  |  |
| added by you | UI/Driver/Rows.lua:116 (+1) | pending, label |  |  |  |
| in chat | UI/Driver/Rows.lua:116 | pending, label |  |  |  |
| Booked through the Wuber app. | UI/Driver/Rows.lua:147 | pending, sentence |  |  |  |
| Click: options. | UI/Driver/Rows.lua:160 (+1) | pending, sentence |  |  |  |
| Click: invite them. | UI/Driver/Rows.lua:162 | pending, sentence |  |  |  |
| Click: summon this one next. | UI/Driver/Rows.lua:164 (+1) | pending, sentence |  |  | glossary: summon |
| Ctrl-click: mark as paid. | UI/Driver/Rows.lua:168 | pending, sentence |  |  |  |
| Right-click: take off the list. | UI/Driver/Rows.lua:169 | pending, sentence |  |  |  |
| Shift-right-click: block (never serve again). | UI/Driver/Rows.lua:170 | pending, sentence |  |  |  |
| Hold, or the Options button: all options. | UI/Driver/Rows.lua:171 (+1) | pending, sentence |  |  |  |
| "Get Wuber" won't be sent | UI/Driver/Rows.lua:270 | pending, sentence |  |  |  |
| asked for a summon | UI/Driver/Rows.lua:335 (+1) | pending, label |  |  | glossary: summon |
| Right-click: take off the list (nothing is said). | UI/Driver/Rows.lua:347 | pending, sentence |  |  |  |
| Options | UI/Driver/Rows.lua:361 (+1) | pending, label |  |  |  |
| Rider | UI/Driver/Rows.lua:443 (+4) | pending, label |  |  | glossary: rider |
| %s asked without the app. Tap: your next big-button click whispers them how to get Wuber | UI/Driver/Rows.lua:656 | pending, format | s |  | glossary: whisper |
| Queued: your next big-button click whispers %s how to get Wuber. Tap again to cancel. | UI/Driver/Rows.lua:658 | pending, format | s |  | glossary: whisper |
| Invite to Wuber | UI/Driver/Rows.lua:675 (+4) | pending, label |  |  |  |
| Next click sends | UI/Driver/Rows.lua:675 (+3) | pending, label |  |  |  |
| whispered you | UI/Driver/Rows.lua:775 | pending, label |  |  |  |
| Soul Shards | UI/Driver/Build.lua:98 | pending, label |  |  | glossary: soul shard |
| No charge for your raid | UI/Driver/Build.lua:140 | pending, label |  |  | glossary: raid |
| Price and place | UI/Driver/Build.lua:140 (+1) | pending, label |  |  |  |
| Raid summons cost nothing and are only for your own raid. Click to pick which Warlocks summon. | UI/Driver/Build.lua:141 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Your fare and where you summon riders to. Click to change them, or the name riders see. | UI/Driver/Build.lua:142 | pending, sentence |  |  | glossary: fare, rider, summon |
| Summoned tonight | UI/Driver/Build.lua:157 | pending, label |  |  |  |
| Today | UI/Driver/Build.lua:157 (+2) | pending, label |  |  |  |
| Raiders your Warlocks summoned in the last six hours. Click for your earnings from selling. | UI/Driver/Build.lua:158 | pending, sentence |  |  | glossary: warlock |
| Gold and (rides) since midnight. Click for your earnings: which hours pay best. | UI/Driver/Build.lua:159 | pending, sentence |  |  | glossary: ride |
| Skip | UI/Driver/Build.lua:400 (+1) | pending, label |  |  |  |
| this rider | UI/Driver/Build.lua:421 | pending, label |  |  | glossary: rider |
| Opening | UI/Driver/Build.lua:444 | pending, label |  |  |  |
| Starting | UI/Driver/Build.lua:444 | pending, label |  |  |  |
| Start | UI/Driver/Build.lua:454 (+3) | pending, label |  |  |  |
| Stop raid summons. Nobody new is queued; your Warlocks' buttons go quiet. | UI/Driver/Build.lua:458 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Start raid summons: raiders who type 123 (or summ) in raid chat, or ask in Wuber, are queued and your Warlocks summon them one by one. No charge, no adverts, no invites. | UI/Driver/Build.lua:459 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Stop taking riders. If riders are still with you, Wuber asks first. You vanish from the map. | UI/Driver/Build.lua:461 | pending, sentence |  |  | glossary: rider |
| Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask. | UI/Driver/Build.lua:464 | pending, sentence |  |  | glossary: rider, whisper |
| Pause | UI/Driver/Build.lua:468 (+6) | pending, label |  |  |  |
| Resume | UI/Driver/Build.lua:474 (+4) | pending, label |  |  |  |
| Summon raiders again. | UI/Driver/Build.lua:476 | pending, sentence |  |  | glossary: summon |
| A short break: raiders can still ask and stay in the queue, but nobody is summoned until you resume. | UI/Driver/Build.lua:477 | pending, sentence |  |  |  |
| Start inviting new riders again. | UI/Driver/Build.lua:479 | pending, sentence |  |  | glossary: rider |
| A short break: no new invites. Riders already in your group are still summoned and paid. | UI/Driver/Build.lua:480 | pending, sentence |  |  | glossary: group, rider |
| Warlocks | UI/Driver/Build.lua:484 (+2) | pending, label |  |  | glossary: warlock |
| Pick which Warlocks in your raid summon, and in what order. Each one with Wuber gets a card to say yes. | UI/Driver/Build.lua:487 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Open first, then advertise | UI/Driver/Build.lua:496 | pending, sentence |  |  |  |
| Ready to drive? | UI/Driver/Build.lua:527 (+1) | pending, sentence |  |  |  |
| Riders | UI/Driver/Build.lua:534 (+1) | pending, label |  |  | glossary: rider |
| Tip: hold a name (or tap its Options button) for more. | UI/Driver/Build.lua:555 | pending, sentence |  |  | glossary: tip |
| A Warlock in your crew: summons and clicks. | UI/Driver/Build.lua:593 | pending, sentence |  |  | glossary: crew, summon, warlock |
| A helper in your crew: clicks the portal. | UI/Driver/Build.lua:593 | pending, sentence |  |  | glossary: crew, portal |
| Soul Shard | UI/Driver/Build.lua:594 | pending, label |  |  | glossary: soul shard |
| Who summons and clicks with you. Add friends or your own other characters. | UI/Driver/Build.lua:610 | pending, sentence |  |  | glossary: summon |
| Messages | UI/Driver/Build.lua:611 (+3) | pending, label |  |  |  |
| What Wuber whispers to riders (greeting, price, thanks...). Change any of them. | UI/Driver/Build.lua:611 | pending, sentence |  |  | glossary: rider, whisper |
| My advert line | UI/Driver/Build.lua:613 (+1) | pending, label |  |  |  |
| The public line the Advertise button posts. Change its words here. | UI/Driver/Build.lua:613 | pending, sentence |  |  |  |
| Blocked | UI/Driver/Build.lua:614 (+3) | pending, label |  |  |  |
| Players you won't serve, and why. Unblock anyone here. | UI/Driver/Build.lua:614 | pending, sentence |  |  |  |
| Earnings | UI/Driver/Build.lua:615 (+1) | pending, label |  |  |  |
| Rides, gold and which hours of the day pay best. | UI/Driver/Build.lua:615 | pending, sentence |  |  | glossary: ride |
| Customers | UI/Driver/Build.lua:617 (+1) | pending, label |  |  |  |
| Everyone who rode with you: your notes, gifts and their rides. Search by name. | UI/Driver/Build.lua:617 | pending, sentence |  |  | glossary: ride |
| Your business | UI/Driver/Build.lua:630 | pending, label |  |  |  |
| Raid summons aren't ready in this Wuber yet | UI/Driver/Build.lua:673 | pending, sentence |  |  | glossary: raid, summon |
| Couldn't switch | UI/Driver/Build.lua:678 | pending, label |  |  |  |
| Paying riders from anywhere: they find you on the map and in chat, and pay the Warlock who summons them. | UI/Driver/Build.lua:750 | pending, sentence |  |  | glossary: rider, summon, warlock |
| Sell summons | UI/Driver/Build.lua:750 | pending, label |  |  | glossary: summon |
| Summons at no charge for your own raid: raiders type 123 in raid chat and your Warlocks bring them to where they stand. | UI/Driver/Build.lua:751 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Sell summons with Wuber | UI/Driver/Build.lua:798 | pending, label |  |  | glossary: summon |
| Riders find you on the map and in chat. Wuber invites them, whispers and reads the trade: you press one big button. | UI/Driver/Build.lua:799 | pending, sentence |  |  | glossary: rider, whisper |
| Drive with friends or multibox | UI/Driver/Build.lua:800 | pending, sentence |  |  |  |
| Nothing goes in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off) | UI/Driver/Build.lua:800 | pending, sentence |  |  | glossary: rider |
| You set your own price (50s or more) | UI/Driver/Build.lua:800 | pending, sentence |  |  |  |
| Run a summoning service | UI/Driver/Build.lua:803 | pending, label |  |  |  |
| Any class can run it: a Warlock friend or your own Warlock casts, you invite riders, set the price and press one big button. | UI/Driver/Build.lua:804 | pending, sentence |  |  | glossary: rider, warlock |
| A Warlock friend or your own Warlock summons | UI/Driver/Build.lua:805 | pending, sentence |  |  | glossary: summon, warlock |
| Raid summons at no charge for your own raid too | UI/Driver/Build.lua:805 | pending, sentence |  |  | glossary: raid, summon |
| Riders pay the Warlock who summons them | UI/Driver/Build.lua:805 | pending, sentence |  |  | glossary: rider, summon, warlock |
| Set up driving | UI/Driver/Build.lua:829 (+2) | pending, label |  |  |  |
| Three short steps: who summons with you, your crew, then a quick check. No commands to type. | UI/Driver/Build.lua:832 | pending, sentence |  |  | glossary: crew, summon |
| Three short steps: whose Warlock summons, your crew, then who casts. No commands to type. | UI/Driver/Build.lua:833 | pending, sentence |  |  | glossary: crew, summon, warlock |
| Just open the console | UI/Driver/Build.lua:835 (+2) | pending, label |  |  |  |
| When a Warlock adds you to their crew, a card asks you to say yes | UI/Driver/Build.lua:840 | pending, sentence |  |  | glossary: crew, warlock |
| Just help a friend's summons | UI/Driver/Build.lua:847 (+1) | pending, sentence |  |  | glossary: summon |
| Skip the setup. Open needs two others in your group: set up your crew any time from Crew. | UI/Driver/Build.lua:848 | pending, sentence |  |  | glossary: crew, group |
| Any class can click a Warlock's portal. When a friend adds you to their crew, a card asks you to say yes; then Wuber calls you when it's time to click. | UI/Driver/Build.lua:849 | pending, sentence |  |  | glossary: crew, portal, warlock |
| Wuber requests | UI/Driver/Build.lua:890 | pending, label |  |  |  |
| No Wuber requests yet | UI/Driver/Build.lua:892 | pending, label |  |  |  |
| Running | UI/Driver/Draw.lua:52 | pending, label |  |  |  |
| Stopped | UI/Driver/Draw.lua:52 | pending, label |  |  |  |
|  Each summon uses one. | UI/Driver/Draw.lua:92 | pending, sentence |  |  | glossary: summon |
| Your captain | UI/Driver/Draw.lua:172 | pending, label |  |  |  |
| summoned tonight | UI/Driver/Draw.lua:180 | pending, label |  |  |  |
| Summoners | UI/Driver/Draw.lua:305 (+5) | pending, label |  |  |  |
| no Wuber | UI/Driver/Draw.lua:335 (+3) | pending, label |  |  |  |
| Ready to summon? | UI/Driver/Draw.lua:347 | pending, sentence |  |  | glossary: summon |
| Pick who summons: tap Warlocks | UI/Driver/Draw.lua:366 | pending, sentence |  |  | glossary: summon, warlock |
| Pick the Warlock (a friend or your own) who casts the summons. | UI/Driver/Draw.lua:369 | pending, sentence |  |  | glossary: summon, warlock |
| Your crew isn't set up yet | UI/Driver/Draw.lua:379 | pending, sentence |  |  | glossary: crew |
| Fix | UI/Driver/Draw.lua:398 (+2) | pending, label |  |  |  |
| Puts this right in one click. | UI/Driver/Draw.lua:409 | pending, sentence |  |  |  |
| Ready to drive | UI/Driver/Draw.lua:411 (+2) | pending, label |  |  |  |
| Ready to summon | UI/Driver/Draw.lua:411 | pending, label |  |  | glossary: summon |
| Left after the summon | UI/Driver/Draw.lua:461 | pending, label |  |  | glossary: summon |
| Block | UI/Driver/Draw.lua:477 (+3) | pending, label |  |  |  |
| Won't be served again. Undo it in Blocked. | UI/Driver/Draw.lua:484 | pending, sentence |  |  |  |
| Dismiss | UI/Driver/Draw.lua:485 (+1) | pending, label |  |  |  |
| Hide this card without blocking. | UI/Driver/Draw.lua:492 | pending, sentence |  |  |  |
| PvP nearby | UI/Driver/Draw.lua:523 | pending, label |  |  |  |
|  a few minutes ago | UI/Driver/Draw.lua:526 | pending, label |  |  |  |
| An enemy player who can attack you showed near your summon spot. | UI/Driver/Draw.lua:530 | pending, sentence |  |  | glossary: summon |
| PvP nearby · riders are warned | UI/Driver/Draw.lua:535 | pending, sentence |  |  | glossary: rider |
| All places | UI/Driver/Draw.lua:558 | pending, label |  |  |  |
| Show the riders for every place your crew summons to. | UI/Driver/Draw.lua:559 | pending, sentence |  |  | glossary: crew, rider, summon |
|  (not enough people there to click the portal yet). | UI/Driver/Draw.lua:560 | pending, sentence |  |  | glossary: portal |
| Tap All to see every rider | UI/Driver/Draw.lua:665 | pending, sentence |  |  | glossary: rider |
| You're closed | UI/Driver/Draw.lua:667 | pending, label |  |  |  |
| Riders who ask show up here | UI/Driver/Draw.lua:668 | pending, sentence |  |  | glossary: rider |
| No new invites until you resume | UI/Driver/Draw.lua:671 | pending, sentence |  |  |  |
| Waiting for riders | UI/Driver/Draw.lua:673 | pending, label |  |  | glossary: rider |
| Me | UI/Driver/Draw.lua:806 (+4) | pending, label |  |  |  |
| Tip: join the Wuber community for more visibility | UI/Driver/Draw.lua:840 | pending, sentence |  |  | glossary: tip |
| The Wuber community's member list (Guild & Communities, J) helps riders on other realm copies find you.  | UI/Driver/Draw.lua:842 | pending, sentence |  |  | glossary: rider |
| Wuber community | UI/Driver/Draw.lua:842 (+1) | pending, label |  |  |  |
| Join the Wuber community | UI/Driver/Draw.lua:865 | pending, label |  |  |  |
| Join | UI/Driver/Draw.lua:870 (+1) | pending, label |  |  |  |
| Accepts the invitation to the Wuber community. Its member list helps riders find you across realms. | UI/Driver/Draw.lua:878 | pending, sentence |  |  | glossary: rider |
| The community's member list helps riders on other realm copies find you (Guild & Communities, J). No channel, nothing in your chat. | UI/Driver/Draw.lua:880 | pending, sentence |  |  | glossary: rider |
| Its member list helps riders find you across realms. | UI/Driver/Draw.lua:886 | pending, sentence |  |  | glossary: rider |
| Open Guild & Communities (J) to accept | UI/Driver/Draw.lua:886 | pending, sentence |  |  |  |
| Your old addon is driving | UI/Driver/Draw.lua:1031 | pending, sentence |  |  |  |
| Your old addon answers Wuber requests until you switch it off. | UI/Driver/Draw.lua:1032 | pending, sentence |  |  |  |
| Adds them to the summon queue by hand. Only for someone who asked (in voice, say): nobody is queued who didn't ask. | UI/Driver/Raid.lua:117 | pending, sentence |  |  | glossary: summon |
| Raid member | UI/Driver/Raid.lua:119 | pending, label |  |  | glossary: raid |
| Change | UI/Driver/Raid.lua:131 (+1) | pending, label |  |  |  |
| Change summoners | UI/Driver/Raid.lua:135 (+1) | pending, label |  |  |  |
| Tick the Warlocks in your raid who summon, and set who casts first. | UI/Driver/Raid.lua:135 (+1) | pending, sentence |  |  | glossary: raid, summon, warlock |
| Nobody summons yet: tap Warlocks to pick who summons | UI/Driver/Raid.lua:138 (+1) | pending, sentence |  |  | glossary: summon, warlock |
| Raiders | UI/Driver/Raid.lua:141 | pending, label |  |  |  |
| Not here | UI/Driver/Raid.lua:174 | pending, label |  |  |  |
| Raid members who aren't where your summoners stand. Open the list to queue someone by hand (only if they asked). | UI/Driver/Raid.lua:174 | pending, sentence |  |  | glossary: raid |
| More below | UI/Driver/Raid.lua:289 | pending, label |  |  |  |
| The raid page goes on below. Tap to scroll down, or use the mouse wheel. | UI/Driver/Raid.lua:289 | pending, sentence |  |  | glossary: raid |
| Join a raid to see who isn't here | UI/Driver/Raid.lua:344 | pending, sentence |  |  | glossary: raid |
| Nobody to wait for | UI/Driver/Raid.lua:345 | pending, label |  |  |  |
| Everyone in your raid is here | UI/Driver/Raid.lua:346 | pending, sentence |  |  | glossary: raid |
| Raid summons are stopped | UI/Driver/Raid.lua:419 (+1) | pending, label |  |  | glossary: raid, summon |
| Press Start, then raiders type 123 in raid chat | UI/Driver/Raid.lua:420 | pending, sentence |  |  | glossary: raid |
| Your raid leader starts them | UI/Driver/Raid.lua:420 | pending, sentence |  |  | glossary: raid |
| Nobody waiting | UI/Driver/Raid.lua:422 | pending, label |  |  |  |
| Raiders type 123 in raid chat, or tap Request a summon | UI/Driver/Raid.lua:423 | pending, sentence |  |  | glossary: raid, summon |
| click: summon next | UI/Driver/Raid.lua:552 | pending, label |  |  | glossary: summon |
| Nobody waiting: raiders type 123 in raid chat | UI/Driver/Raid.lua:575 | pending, sentence |  |  | glossary: raid |
| no frame | UI/Driver/Console.lua:148 (+1) | pending, label |  |  |  |
| Clicks the portal. | UI/Driver/Console.lua:339 | pending, sentence |  |  | glossary: portal |
| Summons and clicks. | UI/Driver/Console.lua:339 | pending, sentence |  |  | glossary: summon |
| no clicks yet | UI/Driver/Console.lua:343 (+1) | pending, label |  |  |  |
| Today's takings | UI/Driver/Console.lua:415 (+1) | pending, label |  |  |  |
| What this character was paid since midnight. Earnings has the rest. | UI/Driver/Console.lua:420 | pending, sentence |  |  |  |
| Invites Wuber sent by itself after a clear request, and how many of them you marked as wrong. | UI/Driver/Console.lua:435 | pending, sentence |  |  |  |
| Your title | UI/Driver/Console.lua:448 | pending, label |  |  |  |
| Verified summons count once a rider who asked through Wuber arrives by your summon: once per rider a day, never your crew. | UI/Driver/Console.lua:449 | pending, sentence |  |  | glossary: crew, rider, summon |
| Your summons | UI/Driver/Console.lua:530 | pending, label |  |  | glossary: summon |
| 1 summon | UI/Driver/Console.lua:563 | pending, label |  |  | glossary: summon |
| Open a few hours to find your best ones | UI/Driver/Console.lua:602 (+1) | pending, sentence |  |  |  |
| Top window: %02d:00–%02d:00 | UI/Driver/Console.lua:602 (+1) | pending, format | d d |  |  |
| Hide the driver window. | UI/Driver/Console.lua:767 | pending, sentence |  |  | glossary: driver |
| Wuber Drive | UI/Driver/Console.lua:770 | pending, label |  |  |  |
| Back to your driver console. | UI/Driver/Screens.lua:161 | pending, sentence |  |  | glossary: driver |
| Just me | UI/Driver/Wizard.lua:38 (+1) | pending, label |  |  |  |
| You need two others in your group to click. | UI/Driver/Wizard.lua:39 | pending, sentence |  |  | glossary: group |
| You need two others in your group to click the portal before you can open. | UI/Driver/Wizard.lua:40 (+1) | pending, sentence |  |  | glossary: group, portal |
| My friends help | UI/Driver/Wizard.lua:41 | pending, label |  |  |  |
| They click the portal. Warlocks can summon too. | UI/Driver/Wizard.lua:42 | pending, sentence |  |  | glossary: portal, summon, warlock |
| Friends in your group click the portal (any class). Warlock friends can summon too. | UI/Driver/Wizard.lua:43 | pending, sentence |  |  | glossary: group, portal, summon, warlock |
| My other characters | UI/Driver/Wizard.lua:44 | pending, label |  |  |  |
| Each window says yes once. | UI/Driver/Wizard.lua:45 (+1) | pending, sentence |  |  |  |
| You multibox. Your other windows summon and click; each says yes once. | UI/Driver/Wizard.lua:46 | pending, sentence |  |  | glossary: summon |
| You need a Warlock to cast: pick one in the next step. | UI/Driver/Wizard.lua:52 | pending, sentence |  |  | glossary: warlock |
| A Warlock friend | UI/Driver/Wizard.lua:53 | pending, label |  |  | glossary: warlock |
| You invite and take the gold. | UI/Driver/Wizard.lua:54 | pending, sentence |  |  |  |
| A Warlock friend in your group casts. You invite, set the price and look after riders. | UI/Driver/Wizard.lua:55 | pending, sentence |  |  | glossary: group, rider, warlock |
| My other account | UI/Driver/Wizard.lua:56 | pending, label |  |  |  |
| Your own Warlock in another window casts; each window says yes once. | UI/Driver/Wizard.lua:58 | pending, sentence |  |  | glossary: warlock |
| Clicks the portal | UI/Driver/Wizard.lua:67 | pending, label |  |  | glossary: portal |
| Summons and clicks | UI/Driver/Wizard.lua:67 | pending, label |  |  | glossary: summon |
| In my crew | UI/Driver/Wizard.lua:132 | pending, label |  |  | glossary: crew |
| On: this person gets a crew offer when you tap Send offers. They must tap Yes on their side. | UI/Driver/Wizard.lua:132 | pending, sentence |  |  | glossary: crew |
| Add | UI/Driver/Wizard.lua:133 (+3) | pending, label |  |  |  |
| A Warlock: summons and clicks the portal. | UI/Driver/Wizard.lua:165 | pending, sentence |  |  | glossary: portal, summon, warlock |
| Any other class: clicks the portal. | UI/Driver/Wizard.lua:165 | pending, sentence |  |  | glossary: portal |
| Add anyway | UI/Driver/Wizard.lua:172 (+2) | pending, label |  |  |  |
| Ask again | UI/Driver/Wizard.lua:182 | pending, label |  |  |  |
| Remove | UI/Driver/Wizard.lua:185 (+1) | pending, label |  |  |  |
| Type a name first | UI/Driver/Wizard.lua:199 | pending, label |  |  |  |
| That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm. | UI/Driver/Wizard.lua:201 (+1) | pending, sentence |  |  |  |
| Name or Name-Realm | UI/Driver/Wizard.lua:208 | pending, label |  |  |  |
| Add by name | UI/Driver/Wizard.lua:213 (+1) | pending, label |  |  |  |
| Sends a crew offer to this player. They tap Yes in their Wuber. Someone without Wuber can be added anyway as a helper. | UI/Driver/Wizard.lua:213 | pending, sentence |  |  | glossary: crew |
| A player who isn't in your group yet: type their name (with -Realm if they're on another realm). | UI/Driver/Wizard.lua:214 | pending, sentence |  |  | glossary: group |
| Only your crew's captain can add people | UI/Driver/Wizard.lua:225 | pending, sentence |  |  | glossary: crew |
| Who summons with you? | UI/Driver/Wizard.lua:237 (+1) | pending, sentence |  |  | glossary: summon |
| You and two who click the portal. You can change this later. | UI/Driver/Wizard.lua:241 (+1) | pending, sentence |  |  | glossary: portal |
| Pick another one | UI/Driver/Wizard.lua:263 | pending, label |  |  |  |
| Who casts? | UI/Driver/Wizard.lua:279 | pending, sentence |  |  |  |
| One Warlock casts. Two more click the portal. | UI/Driver/Wizard.lua:281 | pending, sentence |  |  | glossary: portal, warlock |
| Pick your crew | UI/Driver/Wizard.lua:309 | pending, label |  |  | glossary: crew |
| Send offers | UI/Driver/Wizard.lua:326 (+2) | pending, label |  |  |  |
| Pick someone first, or add a name | UI/Driver/Wizard.lua:345 | pending, sentence |  |  |  |
| Each person you picked gets one card: "Join your summoning crew?" They tap Yes or No thanks. Nobody joins without their own click. | UI/Driver/Wizard.lua:349 | pending, sentence |  |  | glossary: crew |
| Your other characters in this group. Each window shows a card: tap Yes there once. | UI/Driver/Wizard.lua:381 | pending, sentence |  |  | glossary: group |
| People in your group now. Warlocks summon and click; anyone else clicks the portal. | UI/Driver/Wizard.lua:382 | pending, sentence |  |  | glossary: group, portal, summon, warlock |
| Trusts them on this window only: they're never treated as a rider. They don't get the portal call. | UI/Driver/Wizard.lua:404 | pending, sentence |  |  | glossary: portal, rider |
| Nobody in your group yet. Invite your other characters, then they show here. | UI/Driver/Wizard.lua:413 | pending, sentence |  |  | glossary: group |
| Nobody in your group yet. Invite your friends, then they show here. Or add a name below. | UI/Driver/Wizard.lua:414 | pending, sentence |  |  | glossary: group |
| Send offers again | UI/Driver/Wizard.lua:423 | pending, label |  |  |  |
| Summons | UI/Driver/Wizard.lua:515 (+1) | pending, label |  |  | glossary: summon |
| On: you cast summons too (first in the list = the main caster). | UI/Driver/Wizard.lua:516 | pending, sentence |  |  | glossary: summon |
| On: this Warlock casts summons. The first in the list casts; when they can't (no shard, away), the next one does. | UI/Driver/Wizard.lua:517 | pending, sentence |  |  | glossary: summon, warlock |
| Earlier | UI/Driver/Wizard.lua:522 | pending, label |  |  |  |
| Move up the order: the first one casts first. | UI/Driver/Wizard.lua:522 | pending, sentence |  |  |  |
| Later | UI/Driver/Wizard.lua:526 (+2) | pending, label |  |  |  |
| Move down the order: casts only when the ones above can't. | UI/Driver/Wizard.lua:526 | pending, sentence |  |  |  |
| Warlock | UI/Driver/Wizard.lua:528 (+1) | pending, label |  |  | glossary: warlock |
| Who summons? | UI/Driver/Wizard.lua:535 | pending, sentence |  |  | glossary: summon |
| Tick the Warlocks who cast. The first one is the main caster; when they can't, the next one does. | UI/Driver/Wizard.lua:538 | pending, sentence |  |  | glossary: warlock |
| Whoever clicks first | UI/Driver/Wizard.lua:557 (+1) | pending, label |  |  |  |
| On: no main caster. Any ticked Warlock casts when they click their big button first. Click again for the order above. | UI/Driver/Wizard.lua:576 | pending, sentence |  |  | glossary: warlock |
| I have a second account to alert | UI/Driver/Wizard.lua:592 | pending, sentence |  |  |  |
| A character on another account that flashes and beeps when one of your windows needs a click. Set it in Settings. | UI/Driver/Wizard.lua:597 | pending, sentence |  |  |  |
| main caster | UI/Driver/Wizard.lua:644 | pending, label |  |  |  |
| not heard lately | UI/Driver/Wizard.lua:647 (+1) | pending, label |  |  |  |
| Tick to summon | UI/Driver/Wizard.lua:648 | pending, label |  |  | glossary: summon |
| A Warlock with Wuber: their big button casts when it's their turn. | UI/Driver/Wizard.lua:655 | pending, sentence |  |  | glossary: warlock |
| A Warlock without Wuber: when it's their turn, your big button asks them in party chat to summon the rider. | UI/Driver/Wizard.lua:656 | pending, sentence |  |  | glossary: party, rider, summon, warlock |
| No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here. | UI/Driver/Wizard.lua:666 | pending, sentence |  |  | glossary: crew, warlock |
| Tick at least one Warlock: someone has to cast. | UI/Driver/Wizard.lua:667 | pending, sentence |  |  | glossary: warlock |
| Skip for now | UI/Driver/Wizard.lua:740 (+1) | pending, label |  |  |  |
| The next step. | UI/Driver/Wizard.lua:744 (+1) | pending, sentence |  |  |  |
| Pick one of the three first | UI/Driver/Wizard.lua:787 | pending, sentence |  |  |  |
| You're set up. Press Open when you're ready. | UI/Driver/Wizard.lua:799 | pending, sentence |  |  |  |
| Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose. | UI/Driver/Wizard.lua:805 | pending, sentence |  |  | glossary: summon |
| Finish the setup and go back to your console. Press Open there to take riders. | UI/Driver/Wizard.lua:806 | pending, sentence |  |  | glossary: rider |
| Summon here | UI/Driver/Crew.lua:76 | pending, label |  |  | glossary: summon |
| Station | UI/Driver/Crew.lua:80 | pending, label |  |  | glossary: station |
| no summoner | UI/Driver/Crew.lua:88 | pending, label |  |  |  |
| Your crew's summoners stand in different places. Each Warlock summons riders who want the place they stand in. | UI/Driver/Crew.lua:149 | pending, sentence |  |  | glossary: crew, rider, summon, warlock |
| one price for all | UI/Driver/Crew.lua:153 | pending, label |  |  |  |
|  · off | UI/Driver/Crew.lua:162 | pending, label |  |  |  |
|  · ready | UI/Driver/Crew.lua:162 | pending, label |  |  |  |
|  · riders bring a friend | UI/Driver/Crew.lua:162 | pending, sentence |  |  | glossary: rider |
| A summoner and two more to click the portal are there. | UI/Driver/Crew.lua:166 | pending, sentence |  |  | glossary: portal |
| Fewer than three there: riders are asked to bring a friend to click the portal. | UI/Driver/Crew.lua:167 | pending, sentence |  |  | glossary: portal, rider |
| In your crew | UI/Driver/Crew.lua:188 | pending, label |  |  | glossary: crew |
| Takes them out of your crew. They're told, and are treated like anyone else again. | UI/Driver/Crew.lua:197 | pending, sentence |  |  | glossary: crew |
| In your group | UI/Driver/Crew.lua:201 | pending, label |  |  | glossary: group |
| Sends them a crew offer. They tap Yes in their Wuber. No answer? You can add them anyway as a helper. | UI/Driver/Crew.lua:217 | pending, sentence |  |  | glossary: crew |
| Fair split | UI/Driver/Crew.lua:227 (+3) | pending, label |  |  |  |
| By clicks: the Warlocks who cast share their part by casts, everyone else by portal clicks. Equal: everyone who cast or  | UI/Driver/Crew.lua:228 | pending, sentence |  |  | glossary: portal, warlock |
| How the shift's gold is split | UI/Driver/Crew.lua:230 | pending, sentence |  |  |  |
| Shown on the end-of-shift card. | UI/Driver/Crew.lua:230 | pending, sentence |  |  |  |
| By clicks | UI/Driver/Crew.lua:232 | pending, label |  |  |  |
| Casters share their part by casts; the rest by clicks. | UI/Driver/Crew.lua:232 | pending, sentence |  |  |  |
| Equal | UI/Driver/Crew.lua:233 | pending, label |  |  |  |
| Everyone who cast or clicked gets the same. | UI/Driver/Crew.lua:233 | pending, sentence |  |  |  |
| How much of the shift's gold goes to the Warlocks who cast (shared by casts); the rest goes to the clickers. | UI/Driver/Crew.lua:240 | pending, sentence |  |  | glossary: warlock |
| Casters' part | UI/Driver/Crew.lua:242 (+1) | pending, label |  |  |  |
| with the By clicks rule | UI/Driver/Crew.lua:242 | pending, label |  |  |  |
| Run the setup again | UI/Driver/Crew.lua:254 (+1) | pending, label |  |  |  |
| The three-step setup: who summons with you, your crew, the caster and a check. | UI/Driver/Crew.lua:257 | pending, sentence |  |  | glossary: crew, summon |
| Leave this crew | UI/Driver/Crew.lua:258 (+2) | pending, label |  |  | glossary: crew |
| Click again to leave | UI/Driver/Crew.lua:262 | pending, label |  |  |  |
| You left the crew | UI/Driver/Crew.lua:268 | pending, label |  |  | glossary: crew |
| You stop helping this captain: no more portal calls, their invites aren't accepted for you. Click twice. | UI/Driver/Crew.lua:271 | pending, sentence |  |  | glossary: portal |
| Your crew. Warlocks cast and click; others click the portal. Each says yes once. | UI/Driver/Crew.lua:276 | pending, sentence |  |  | glossary: crew, portal, warlock |
| Just you | UI/Driver/Crew.lua:319 | pending, label |  |  |  |
| Greeting | UI/Driver/Messages.lua:38 | pending, label |  |  |  |
| when you start their summon | UI/Driver/Messages.lua:38 | pending, sentence |  |  | glossary: summon |
| Price | UI/Driver/Messages.lua:39 | pending, label |  |  |  |
| when someone asks | UI/Driver/Messages.lua:39 | pending, label |  |  |  |
| when someone asks what it costs | UI/Driver/Messages.lua:39 | pending, sentence |  |  |  |
| Offer | UI/Driver/Messages.lua:40 | pending, label |  |  |  |
| to a buyer in public chat | UI/Driver/Messages.lua:40 | pending, sentence |  |  |  |
| to a buyer in public chat, with the invite | UI/Driver/Messages.lua:40 | pending, sentence |  |  |  |
| Welcome, please pay | UI/Driver/Messages.lua:41 | pending, label |  |  |  |
| when they land | UI/Driver/Messages.lua:41 | pending, label |  |  |  |
| Thanks | UI/Driver/Messages.lua:42 | pending, label |  |  |  |
| when they have paid | UI/Driver/Messages.lua:42 | pending, label |  |  |  |
| Thanks for the tip | UI/Driver/Messages.lua:43 | pending, label |  |  | glossary: tip |
| when they pay more than your price | UI/Driver/Messages.lua:43 | pending, sentence |  |  |  |
| Paid too little | UI/Driver/Messages.lua:44 | pending, label |  |  |  |
| when the trade is short | UI/Driver/Messages.lua:44 | pending, label |  |  |  |
| Already in a group | UI/Driver/Messages.lua:45 | pending, label |  |  | glossary: group |
| when they can't be invited | UI/Driver/Messages.lua:45 | pending, sentence |  |  |  |
| to a blocked player who asks | UI/Driver/Messages.lua:46 | pending, sentence |  |  |  |
| Oops, wrong invite | UI/Driver/Messages.lua:48 (+1) | pending, label |  |  |  |
| when you undo a wrong invite | UI/Driver/Messages.lua:48 | pending, sentence |  |  |  |
| in public chat when you click Advertise | UI/Driver/Messages.lua:49 | pending, sentence |  |  |  |
| when we don't know the place | UI/Driver/Messages.lua:51 | pending, sentence |  |  |  |
| Ask a summoner | UI/Driver/Messages.lua:52 | pending, label |  |  |  |
| chat, to a Warlock without Wuber | UI/Driver/Messages.lua:52 | pending, sentence |  |  | glossary: warlock |
| Raid: summon coming | UI/Driver/Messages.lua:53 | pending, label |  |  | glossary: raid, summon |
| whisper to the raider | UI/Driver/Messages.lua:53 | pending, label |  |  | glossary: whisper |
| Raid: click the portal | UI/Driver/Messages.lua:54 | pending, label |  |  | glossary: portal, raid |
| a raid chat line | UI/Driver/Messages.lua:54 | pending, label |  |  | glossary: raid |
| Get Wuber | UI/Driver/Messages.lua:56 (+2) | pending, label |  |  |  |
| on your next big-button click after you tap Invite to Wuber on their row | UI/Driver/Messages.lua:56 | pending, sentence |  |  |  |
| to the first rider waiting in your line | UI/Driver/Messages.lua:58 | pending, sentence |  |  | glossary: rider |
| Send the greeting by itself | UI/Driver/Messages.lua:66 | pending, sentence |  |  |  |
| Wuber whispers it to your rider without your click, when you start their summon. | UI/Driver/Messages.lua:66 | pending, sentence |  |  | glossary: rider, summon, whisper |
| Only to a rider who asked you and is in your group. Skipped when it cannot go, like in combat. Off: your click sends it. | UI/Driver/Messages.lua:67 | pending, sentence |  |  | glossary: group, rider |
| Send the pay reminder by itself | UI/Driver/Messages.lua:68 | pending, sentence |  |  |  |
| Wuber whispers it to your rider without your click, 25 seconds after they land, once per ride. | UI/Driver/Messages.lua:68 | pending, sentence |  |  | glossary: ride, rider, whisper |
| Only to a rider who asked you and is in your group. When it cannot go by itself, for example in combat, it waits for your click as before. Off: your click sends it. | UI/Driver/Messages.lua:69 | pending, sentence |  |  | glossary: group, rider |
| Send You're next by itself | UI/Driver/Messages.lua:70 | pending, sentence |  |  |  |
| Wuber whispers it without your click to a rider without the app who is first in your line and has waited 10 seconds, once per ride. | UI/Driver/Messages.lua:70 | pending, sentence |  |  | glossary: ride, rider, whisper |
| Only to a rider who whispered you and waits for room. Skipped when it cannot go, such as in combat. Off: never sent. | UI/Driver/Messages.lua:71 | pending, sentence |  |  | glossary: rider |
| Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you, so riders find you. | UI/Driver/Messages.lua:170 | pending, sentence |  |  | glossary: rider |
| Type it as you'd say it. Tap a chip below to put in the rider's name, your price and so on. | UI/Driver/Messages.lua:206 | pending, sentence |  |  | glossary: rider |
| Your message | UI/Driver/Messages.lua:206 | pending, label |  |  |  |
| Tap to add | UI/Driver/Messages.lua:212 | pending, label |  |  |  |
| The name riders see | UI/Driver/Messages.lua:217 | pending, label |  |  | glossary: rider |
| The rider's name | UI/Driver/Messages.lua:217 | pending, label |  |  | glossary: rider |
| Where you summon to | UI/Driver/Messages.lua:217 | pending, label |  |  | glossary: summon |
| Your price | UI/Driver/Messages.lua:217 | pending, label |  |  |  |
| The word riders whisper | UI/Driver/Messages.lua:218 | pending, label |  |  | glossary: rider, whisper |
| What they paid | UI/Driver/Messages.lua:218 | pending, label |  |  |  |
| What they still owe | UI/Driver/Messages.lua:218 | pending, label |  |  |  |
| Your guild's name | UI/Driver/Messages.lua:218 | pending, label |  |  |  |
| Every place your crew summons to | UI/Driver/Messages.lua:219 | pending, sentence |  |  | glossary: crew, summon |
| Who they trade the gold to | UI/Driver/Messages.lua:219 | pending, sentence |  |  |  |
| Why they're blocked | UI/Driver/Messages.lua:219 | pending, label |  |  |  |
| The Warlock who summons them | UI/Driver/Messages.lua:220 | pending, sentence |  |  | glossary: summon, warlock |
| Who casts this summon | UI/Driver/Messages.lua:220 | pending, label |  |  | glossary: summon |
| As the rider reads it | UI/Driver/Messages.lua:266 | pending, label |  |  | glossary: rider |
| Exactly what Wuber whispers, here for a made-up rider called Dan. | UI/Driver/Messages.lua:271 | pending, sentence |  |  | glossary: rider, whisper |
| Preview | UI/Driver/Messages.lua:271 | pending, label |  |  |  |
| Reset to default | UI/Driver/Messages.lua:300 (+1) | pending, label |  |  |  |
| Back to Wuber's own words | UI/Driver/Messages.lua:307 | pending, sentence |  |  |  |
| Couldn't reset it | UI/Driver/Messages.lua:311 | pending, label |  |  |  |
| Puts back Wuber's own wording for this message (your crew gets it too if you lead the crew). | UI/Driver/Messages.lua:314 | pending, sentence |  |  | glossary: crew |
| Save | UI/Driver/Messages.lua:315 (+8) | pending, label |  |  |  |
| Saved | UI/Driver/Messages.lua:322 (+1) | pending, label |  |  |  |
| Saved · your crew uses it too | UI/Driver/Messages.lua:322 | pending, sentence |  |  | glossary: crew |
| Uses this message from now on. If you lead the crew, every window of your crew uses it too. | UI/Driver/Messages.lua:338 | pending, sentence |  |  | glossary: crew |
| Your whispers. Tap one to change it. | UI/Driver/Messages.lua:349 | pending, sentence |  |  | glossary: whisper |
| Sent  | UI/Driver/Messages.lua:461 | pending, label |  |  |  |
| Players Wuber won't invite or summon. Your crew shares this list. | UI/Driver/Messages.lua:575 | pending, sentence |  |  | glossary: crew, summon |
| Nobody blocked | UI/Driver/Messages.lua:584 | pending, label |  |  |  |
| Unblock | UI/Driver/Messages.lua:600 (+1) | pending, label |  |  |  |
| They can ask you for summons again. Your crew is told too. | UI/Driver/Messages.lua:610 | pending, sentence |  |  | glossary: crew, summon |
| no reason given | UI/Driver/Messages.lua:612 | pending, label |  |  |  |
| Riders who leave without paying are not blocked by themselves: that switch is off in Settings. | UI/Driver/Messages.lua:621 | pending, sentence |  |  | glossary: rider |
| Riders who leave without paying are blocked by themselves. | UI/Driver/Messages.lua:622 | pending, sentence |  |  | glossary: rider |
| not enough time open yet | UI/Driver/Earnings.lua:184 | pending, label |  |  |  |
| never open at this hour | UI/Driver/Earnings.lua:186 | pending, label |  |  |  |
| Gold an hour, by time of day | UI/Driver/Earnings.lua:217 (+1) | pending, sentence |  |  |  |
| Hollow: under 30 min open | UI/Driver/Earnings.lua:222 | pending, sentence |  |  |  |
| 30 days | UI/Driver/Earnings.lua:297 (+1) | pending, label |  |  |  |
| 7 days | UI/Driver/Earnings.lua:297 (+1) | pending, label |  |  |  |
| , in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:379 | pending, sentence |  |  |  |
| Nobody cast or clicked, so it all goes to the runner. | UI/Driver/Earnings.lua:380 | pending, sentence |  |  |  |
| Everyone who cast or clicked gets the same, in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:383 | pending, sentence |  |  |  |
| Casters %d%%, clickers %d%%. | UI/Driver/Earnings.lua:385 | pending, format | d d |  |  |
| Casters share %d%% by casts, clickers %d%% by clicks, in whole silver; any silver left goes to the runner. | UI/Driver/Earnings.lua:386 | pending, format | d d |  |  |
| This shift | UI/Driver/Earnings.lua:459 (+2) | pending, label |  |  |  |
| casts and clicks | UI/Driver/Earnings.lua:463 (+1) | pending, label |  |  |  |
| Who cast and who clicked the portal since you opened. Every crew window counts the same way, so you all see the same numbers. | UI/Driver/Earnings.lua:466 | pending, sentence |  |  | glossary: crew, portal |
| Fair split, this shift | UI/Driver/Earnings.lua:469 | pending, label |  |  |  |
| so far | UI/Driver/Earnings.lua:470 | pending, label |  |  |  |
| One summon later at no charge, given instead of a refund when a paid ride failed before the rider arrived. Used: they rode on it. | UI/Driver/Earnings.lua:526 | pending, sentence |  |  | glossary: ride, rider, summon |
| Since midnight. | UI/Driver/Earnings.lua:645 | pending, sentence |  |  |  |
| The last seven days. | UI/Driver/Earnings.lua:646 | pending, sentence |  |  |  |
| The last thirty days. | UI/Driver/Earnings.lua:647 | pending, sentence |  |  |  |
| Rides this character's window was paid for. | UI/Driver/Earnings.lua:653 | pending, sentence |  |  | glossary: ride |
| Every ride your crew took, whoever was paid. | UI/Driver/Earnings.lua:654 | pending, sentence |  |  | glossary: crew, ride |
| Gold per open hour | UI/Driver/Earnings.lua:681 | pending, label |  |  |  |
| Gold earned divided by the hours you were open (not paused): the number to beat.\n\n | UI/Driver/Earnings.lua:683 | pending, sentence |  |  |  |
| Riders seen asking: %d for your place, %d in all. Wuber requests: %d (%d declined). Most rival drivers online: %d. | UI/Driver/Earnings.lua:684 | pending, format | d d d d d |  | glossary: driver, rider |
| Top window | UI/Driver/Earnings.lua:714 | pending, label |  |  |  |
| Your best three hours in a row, by gold per open hour. Open then. | UI/Driver/Earnings.lua:714 | pending, sentence |  |  |  |
| Riders asked for summons at this hour while you were closed. | UI/Driver/Earnings.lua:716 | pending, sentence |  |  | glossary: rider, summon |
| Try this hour | UI/Driver/Earnings.lua:716 | pending, label |  |  |  |
| Reset stats | UI/Driver/Earnings.lua:734 (+4) | pending, label |  |  |  |
| Click again to reset | UI/Driver/Earnings.lua:741 | pending, label |  |  |  |
| Counts reset | UI/Driver/Earnings.lua:764 | pending, label |  |  |  |
| The gold per open hour you aim for: the dotted line on the Earnings chart. | UI/Driver/Earnings.lua:769 | pending, sentence |  |  |  |
| My target per hour | UI/Driver/Earnings.lua:775 (+2) | pending, label |  |  |  |
| for the Earnings chart | UI/Driver/Earnings.lua:779 | pending, label |  |  |  |
| an hour · open for a while to see it | UI/Driver/Earnings.lua:827 | pending, sentence |  |  |  |
| Each square is one hour of one weekday: the stronger the violet, the more you earned per hour open.  | UI/Driver/Earnings.lua:987 | pending, sentence |  |  |  |
| Best hours, last 7 days | UI/Driver/Earnings.lua:1055 | pending, label |  |  |  |
| Open for a few hours and your best times light up here. | UI/Driver/Earnings.lua:1137 | pending, sentence |  |  |  |
| Peak hours | UI/Driver/Earnings.lua:1139 | pending, label |  |  |  |
| Tap a square for its numbers. | UI/Driver/Earnings.lua:1157 | pending, sentence |  |  |  |
| tap a square | UI/Driver/Earnings.lua:1228 | pending, label |  |  |  |
| Serve it | UI/Driver/Demand.lua:133 (+1) | pending, label |  |  |  |
| Go there to serve them. Wuber summons riders to where you stand. | UI/Driver/Demand.lua:139 | pending, sentence |  |  | glossary: rider, summon |
| Wanted | UI/Driver/Demand.lua:143 | pending, label |  |  |  |
| Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare. | UI/Driver/Demand.lua:144 | pending, sentence |  |  | glossary: bounty, fare, rider, summon |
| Riders pinned bounties for places nobody summons to right now. Tap to see them all and serve one. | UI/Driver/Demand.lua:186 | pending, sentence |  |  | glossary: rider, summon |
| What riders want | UI/Driver/Demand.lua:186 (+2) | pending, label |  |  | glossary: rider |
| A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold. | UI/Driver/Demand.lua:214 | pending, sentence |  |  | glossary: bounty, fare, rider |
| Nobody is asking for a place right now. | UI/Driver/Demand.lua:218 | pending, sentence |  |  |  |
| Places nobody summons to right now | UI/Driver/Demand.lua:243 | pending, sentence |  |  | glossary: summon |
| Wanted nearby | UI/Driver/Demand.lua:259 (+1) | pending, label |  |  |  |
| a wish, not a payment | UI/Driver/Demand.lua:263 | pending, label |  |  |  |
| Riders pinned bounties for these places: nobody summons there right now. They still pay your fare; Wuber never moves gold. | UI/Driver/Demand.lua:265 | pending, sentence |  |  | glossary: fare, rider, summon |
| My price | UI/Driver/Sheets.lua:58 (+1) | pending, label |  |  |  |
| What one summon costs. Type 50s, 1g or 1g 50s, then Enter or Save. Wuber's lowest fare is 50s. | UI/Driver/Sheets.lua:62 | pending, sentence |  |  | glossary: fare, summon |
| Summon to | UI/Driver/Sheets.lua:67 | pending, label |  |  | glossary: summon |
| Riders are summoned to the place you're standing in (it follows you). | UI/Driver/Sheets.lua:69 | pending, sentence |  |  | glossary: rider |
| Where I stand | UI/Driver/Sheets.lua:69 | pending, label |  |  |  |
| Pick a place by name: it stays the same wherever you stand. | UI/Driver/Sheets.lua:70 | pending, sentence |  |  |  |
| Search places (Undercity, Ratchet...) | UI/Driver/Sheets.lua:79 | pending, sentence |  |  |  |
| Choose a place | UI/Driver/Sheets.lua:82 | pending, label |  |  |  |
| Type part of a place's name and tap it below. | UI/Driver/Sheets.lua:82 | pending, sentence |  |  |  |
| Leave it empty to use where you stand. | UI/Driver/Sheets.lua:86 | pending, sentence |  |  |  |
| Summon riders to this place. | UI/Driver/Sheets.lua:100 | pending, sentence |  |  | glossary: rider, summon |
| Also called | UI/Driver/Sheets.lua:104 (+1) | pending, label |  |  |  |
| uc, under city | UI/Driver/Sheets.lua:105 | pending, label |  |  |  |
| Other words riders use for this place, separated by commas (uc, under city). Wuber spots them in chat. | UI/Driver/Sheets.lua:106 | pending, sentence |  |  | glossary: rider |
| Name riders see | UI/Driver/Sheets.lua:107 (+1) | pending, label |  |  | glossary: rider |
| Your name | UI/Driver/Sheets.lua:109 | pending, label |  |  |  |
| On your card, your map pin and in your whispers. Leave it empty to use your character's name. | UI/Driver/Sheets.lua:110 | pending, sentence |  |  | glossary: whisper |
| Riders see the new price and place at once; your crew gets them too. | UI/Driver/Sheets.lua:115 | pending, sentence |  |  | glossary: crew, rider |
| Type it like 50s, 1g or 1g 50s | UI/Driver/Sheets.lua:148 | pending, sentence |  |  |  |
| Each Warlock summons to where they stand | UI/Driver/Sheets.lua:172 | pending, sentence |  |  | glossary: summon, warlock |
| where you are | UI/Driver/Sheets.lua:226 | pending, label |  |  |  |
| Summons for the raid | UI/Driver/Sheets.lua:375 | pending, label |  |  | glossary: raid, summon |
| On: you summon raiders too. | UI/Driver/Sheets.lua:376 | pending, sentence |  |  | glossary: summon |
| On: this Warlock has no Wuber, so your big button asks them in raid chat to summon each raider. | UI/Driver/Sheets.lua:377 | pending, sentence |  |  | glossary: raid, summon, warlock |
| On: this Warlock gets a card to say yes; then their big button summons the next raider. | UI/Driver/Sheets.lua:378 | pending, sentence |  |  | glossary: summon, warlock |
| Pick summoners | UI/Driver/Sheets.lua:386 (+1) | pending, label |  |  |  |
| Back to the raid console. Ticked Warlocks who said yes summon in this order. | UI/Driver/Sheets.lua:441 | pending, sentence |  |  | glossary: raid, summon, warlock |
| summons first | UI/Driver/Sheets.lua:460 | pending, label |  |  | glossary: summon |
| said no | UI/Driver/Sheets.lua:461 | pending, label |  |  |  |
| waiting for a yes | UI/Driver/Sheets.lua:461 | pending, label |  |  |  |
| shards unknown | UI/Driver/Sheets.lua:463 | pending, label |  |  |  |
| Has Wuber: gets the big button and the portal call. | UI/Driver/Sheets.lua:469 | pending, sentence |  |  | glossary: portal |
| No Wuber: you call them in raid chat when it's their turn. | UI/Driver/Sheets.lua:469 | pending, sentence |  |  | glossary: raid |
| No Warlocks in your raid yet. Invite them, then tick who summons here. | UI/Driver/Sheets.lua:477 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Warlocks in your raid · tick who summons | UI/Driver/Sheets.lua:488 | pending, sentence |  |  | glossary: raid, summon, warlock |
| Invite them to your group now | UI/Driver/Sheets.lua:520 | pending, sentence |  |  | glossary: group |
| Summon next | UI/Driver/Sheets.lua:521 (+1) | pending, label |  |  | glossary: summon |
| Their summon comes before the others | UI/Driver/Sheets.lua:521 | pending, sentence |  |  | glossary: summon |
| Mark as paid | UI/Driver/Sheets.lua:522 | pending, label |  |  |  |
| They paid some other way (Ctrl-click) | UI/Driver/Sheets.lua:522 | pending, sentence |  |  |  |
| Not a rider (a helper) | UI/Driver/Sheets.lua:523 | pending, label |  |  | glossary: rider |
| They came to click the portal: never billed | UI/Driver/Sheets.lua:523 | pending, sentence |  |  | glossary: portal |
| Says sorry and removes them | UI/Driver/Sheets.lua:524 | pending, sentence |  |  |  |
| Nothing is said (right-click) | UI/Driver/Sheets.lua:525 (+2) | pending, sentence |  |  |  |
| Take off the list | UI/Driver/Sheets.lua:525 (+1) | pending, label |  |  |  |
| Never serve them again (shift-right-click) | UI/Driver/Sheets.lua:526 (+1) | pending, sentence |  |  |  |
| Move to top | UI/Driver/Sheets.lua:528 | pending, label |  |  |  |
| Summoned next, before the others (click) | UI/Driver/Sheets.lua:528 | pending, sentence |  |  |  |
| Why (they're told if you chose Block and tell them) | UI/Driver/Sheets.lua:531 | pending, sentence |  |  |  |
| A few words on why. Shared with your crew; told to them if that setting is on. | UI/Driver/Sheets.lua:538 | pending, sentence |  |  | glossary: crew |
| Reason | UI/Driver/Sheets.lua:538 | pending, label |  |  |  |
| They won't be invited or summoned again by your crew. Undo it in Blocked. | UI/Driver/Sheets.lua:546 | pending, sentence |  |  | glossary: crew |
| They won't be served again | UI/Driver/Sheets.lua:576 | pending, sentence |  |  |  |
| Give raincheck | UI/Driver/Sheets.lua:595 | pending, label |  |  |  |
| One summon later at no charge from your crew, instead of a refund | UI/Driver/Sheets.lua:595 | pending, sentence |  |  | glossary: crew, summon |
| Summon again | UI/Driver/Sheets.lua:602 | pending, label |  |  | glossary: summon |
| Nothing is said | UI/Driver/Sheets.lua:610 | pending, label |  |  |  |
| Never serve them again | UI/Driver/Sheets.lua:611 | pending, label |  |  |  |
| Raider | UI/Driver/Sheets.lua:649 | pending, label |  |  |  |
| Paid by trade · the summon failed before they arrived | UI/Driver/Sheets.lua:658 | pending, sentence |  |  | glossary: summon |
| No raincheck for this ride now | UI/Driver/Sheets.lua:659 | pending, sentence |  |  | glossary: ride |
| didn't pay | UI/Driver/Sheets.lua:663 | pending, label |  |  |  |
| Booked through Wuber | UI/Driver/Sheets.lua:665 | pending, label |  |  |  |
| Your price, crew, messages, blocked list and earnings are copied into Wuber. Switch the old addon off and Wuber drives from now on. | UI/Driver/Sheets.lua:707 | pending, sentence |  |  | glossary: crew |
| Switch it off and reload | UI/Driver/Sheets.lua:708 | pending, label |  |  |  |
| Switch it off | UI/Driver/Sheets.lua:721 | pending, label |  |  |  |
| Keep the old addon driving for now. The card comes back next time you log in. | UI/Driver/Sheets.lua:731 | pending, sentence |  |  |  |
| Pay your helpers by trade. | UI/Driver/Sheets.lua:813 | pending, sentence |  |  |  |
| Post to party | UI/Driver/Sheets.lua:814 (+3) | pending, label |  |  | glossary: party |
| Join a party to post the split | UI/Driver/Sheets.lua:826 | pending, sentence |  |  | glossary: party |
| Waits for the fight to end, then you can post the split in party chat (raid chat in a raid), once, on your click. | UI/Driver/Sheets.lua:830 | pending, sentence |  |  | glossary: party, raid |
| Posts the split in party chat (raid chat in a raid), once, on your click. | UI/Driver/Sheets.lua:831 | pending, sentence |  |  | glossary: party, raid |
| Posted | UI/Driver/Sheets.lua:984 | pending, label |  |  |  |
| Shift complete | UI/Driver/Sheets.lua:1036 | pending, label |  |  |  |
| Best hour | UI/Driver/Sheets.lua:1048 | pending, label |  |  |  |
| Rides | UI/Driver/Sheets.lua:1048 | pending, label |  |  | glossary: ride |
| Nice | UI/Driver/Sheets.lua:1055 | pending, label |  |  |  |
| Back to your console. Earnings has every shift's numbers. | UI/Driver/Sheets.lua:1058 | pending, sentence |  |  |  |
| rider paid | UI/Driver/Sheets.lua:1081 | pending, label |  |  | glossary: rider |
| riders paid | UI/Driver/Sheets.lua:1081 | pending, label |  |  | glossary: rider |
| No rides with you yet | UI/Driver/Customers.lua:79 | pending, label |  |  | glossary: ride |
| no tip | UI/Driver/Customers.lua:90 | pending, label |  |  | glossary: tip |
| Cancel "Get Wuber" | UI/Driver/Customers.lua:104 | pending, label |  |  |  |
| Not sent yet: your next big-button click would send it | UI/Driver/Customers.lua:104 | pending, sentence |  |  |  |
| Send "Get Wuber" | UI/Driver/Customers.lua:106 | pending, label |  |  |  |
| Your next big-button click whispers how to get Wuber | UI/Driver/Customers.lua:106 | pending, sentence |  |  | glossary: whisper |
| Already uses Wuber | UI/Driver/Customers.lua:111 (+1) | pending, label |  |  |  |
| No need to tell them about it | UI/Driver/Customers.lua:111 | pending, sentence |  |  |  |
| One of your crew | UI/Driver/Customers.lua:112 | pending, label |  |  | glossary: crew |
| Once a day per rider: again tomorrow | UI/Driver/Customers.lua:113 | pending, sentence |  |  | glossary: rider |
| Sent "Get Wuber" today | UI/Driver/Customers.lua:113 | pending, label |  |  |  |
| "Get Wuber" is off | UI/Driver/Customers.lua:114 | pending, label |  |  |  |
| Whispers are off, or its message is empty (Messages) | UI/Driver/Customers.lua:114 | pending, sentence |  |  | glossary: whisper |
| "Get Wuber" whispers a rider who asked in chat how to get Wuber. It isn't offered to | UI/Driver/Customers.lua:116 | pending, sentence |  |  | glossary: rider, whisper |
| "Get Wuber" goes with your next big-button click | UI/Driver/Customers.lua:146 | pending, sentence |  |  |  |
| "Get Wuber" queued | UI/Driver/Customers.lua:146 | pending, label |  |  |  |
| Note | UI/Driver/Customers.lua:157 (+3) | pending, label |  |  |  |
| Gifted | UI/Driver/Customers.lua:162 (+7) | pending, label |  |  |  |
| Click when you give this rider a ride as a gift: it stamps today's date, so you never gift the same person twice. Your own accounts (marked on the Crew page) get the stamp too. | UI/Driver/Customers.lua:168 | pending, sentence |  |  | glossary: crew, ride, rider |
| For a rider who asked in chat, not through the app: whispers them how to get Wuber ( | UI/Driver/Customers.lua:184 | pending, sentence |  |  | glossary: rider, whisper |
| Edit note | UI/Driver/Customers.lua:210 | pending, label |  |  |  |
| "Get Wuber" goes with your next big-button click. | UI/Driver/Customers.lua:260 | pending, sentence |  |  |  |
| Share customer notes with this window. Only mark your own characters. | UI/Driver/Customers.lua:297 | pending, sentence |  |  |  |
| My own window | UI/Driver/Customers.lua:316 | pending, label |  |  |  |
| my window | UI/Driver/Customers.lua:318 | pending, label |  |  |  |
| No changes to save | UI/Driver/Customers.lua:408 | pending, label |  |  |  |
| Nothing to save: the note is empty | UI/Driver/Customers.lua:408 | pending, sentence |  |  |  |
| Remove note? | UI/Driver/Customers.lua:415 | pending, sentence |  |  |  |
| Note removed for  | UI/Driver/Customers.lua:425 | pending, label |  |  |  |
| Note saved for  | UI/Driver/Customers.lua:425 | pending, label |  |  |  |
| Keeps the note. To remove one, empty the box and click Save twice. Your own accounts get it too, once each has marked the other on the Crew page. | UI/Driver/Customers.lua:429 | pending, sentence |  |  | glossary: crew |
| Don't serve again until  | UI/Driver/Customers.lua:448 | pending, label |  |  |  |
| Don't serve again | UI/Driver/Customers.lua:449 | pending, label |  |  |  |
| For %d days Wuber will not invite this rider by itself or whisper them back; their request stays on your list for you to decide. Only you see this: they are never told and it is never sent to anyone. | UI/Driver/Customers.lua:450 | pending, format | d |  | glossary: rider, whisper |
| Wuber is not inviting or answering this rider by itself until then. Their request still shows on your list. Click to take it off. | UI/Driver/Customers.lua:451 | pending, sentence |  |  | glossary: rider |
| Click when you give this rider a ride as a gift: it stamps today's date, so you never gift the same person twice. | UI/Driver/Customers.lua:479 | pending, sentence |  |  | glossary: ride, rider |
| Anything you want to remember (200 letters) | UI/Driver/Customers.lua:510 (+1) | pending, sentence |  |  |  |
| One note per rider, 200 letters at most (accented letters count double). Only you and your own windows see it; the rider never does. | UI/Driver/Customers.lua:515 (+1) | pending, sentence |  |  | glossary: rider |
| Only you and your own windows see notes. Never the rider. | UI/Driver/Customers.lua:518 (+1) | pending, sentence |  |  | glossary: rider |
|  stamped gifted  | UI/Driver/Customers.lua:549 (+1) | pending, label |  |  |  |
|  was already gifted on  | UI/Driver/Customers.lua:549 (+1) | pending, label |  |  |  |
| Your note | UI/Driver/Customers.lua:560 | pending, label |  |  |  |
| Pick a customer on the left: their note, rides and Gifted stamp show here. | UI/Driver/Customers.lua:632 | pending, sentence |  |  | glossary: ride |
| Customer | UI/Driver/Customers.lua:743 | pending, label |  |  |  |
| Click: the note and the Gifted stamp. | UI/Driver/Customers.lua:751 | pending, sentence |  |  |  |
| Click: their note on the right. | UI/Driver/Customers.lua:751 | pending, sentence |  |  |  |
| no rides yet | UI/Driver/Customers.lua:814 | pending, label |  |  | glossary: ride |
| Search by name | UI/Driver/Customers.lua:833 | pending, label |  |  |  |
| Search | UI/Driver/Customers.lua:835 | pending, label |  |  |  |
| Type part of a name. | UI/Driver/Customers.lua:835 | pending, sentence |  |  |  |
| Nobody by that name. | UI/Driver/Customers.lua:883 | pending, sentence |  |  |  |
| Nobody yet. Riders who pay you show here, the latest first, with your notes and gifts. | UI/Driver/Customers.lua:883 | pending, sentence |  |  | glossary: rider |
| Invite to Wuber: only for a rider in your queue now. | UI/Driver/Customers.lua:937 | pending, sentence |  |  | glossary: rider |
| Invite to Wuber: this rider already has Wuber. | UI/Driver/Customers.lua:938 | pending, sentence |  |  | glossary: rider |
| Invite to Wuber: this rider is one of your crew. | UI/Driver/Customers.lua:939 | pending, sentence |  |  | glossary: crew, rider |
| Invite to Wuber: already sent today. | UI/Driver/Customers.lua:940 | pending, sentence |  |  |  |
| Invite to Wuber: not in raid mode. | UI/Driver/Customers.lua:941 | pending, sentence |  |  | glossary: raid |
| Invite to Wuber: whispers to customers are off. | UI/Driver/Customers.lua:942 | pending, sentence |  |  | glossary: whisper |
| Invite to Wuber: your whisper text is empty. | UI/Driver/Customers.lua:943 | pending, sentence |  |  | glossary: whisper |
| A Warlock asks you to help with their summons. Yes or No thanks: nothing changes without your tap. | UI/Driver/Mini.lua:51 | pending, sentence |  |  | glossary: summon, warlock |
| Crew offer | UI/Driver/Mini.lua:51 | pending, label |  |  | glossary: crew |
| Wuber · crew offer | UI/Driver/Mini.lua:64 (+1) | pending, label |  |  | glossary: crew |
| Hide them | UI/Driver/Mini.lua:81 (+1) | pending, label |  |  |  |
| Yes, join | UI/Driver/Mini.lua:102 | pending, label |  |  |  |
| You summon raiders who ask: your big button casts on the next one. Leave any time from Crew. | UI/Driver/Mini.lua:103 | pending, sentence |  |  | glossary: crew, summon |
| You'll get a call to click their portal, and their group invites are accepted for you. Leave any time from Crew. | UI/Driver/Mini.lua:104 | pending, sentence |  |  | glossary: crew, group, portal |
| Says no. Nothing changes for you. | UI/Driver/Mini.lua:106 | pending, sentence |  |  |  |
| Says no and hides this player in Wuber: no more offers from them. | UI/Driver/Mini.lua:107 | pending, sentence |  |  |  |
| Wuber · raid summons | UI/Driver/Mini.lua:161 | pending, label |  |  | glossary: raid, summon |
| You'll get a big button that summons the next raider. No charge, for your own raid; stop any time. | UI/Driver/Mini.lua:163 | pending, sentence |  |  | glossary: raid, summon |
| Pause: no new summons. Resume: summon raiders again. | UI/Driver/Mini.lua:243 | pending, sentence |  |  | glossary: summon |
| Pause: no new invites, riders in your group are still summoned. Resume: invite again. | UI/Driver/Mini.lua:244 | pending, sentence |  |  | glossary: group, rider |
| Stop or start raid summons. The full console is in Wuber's Drive tab. | UI/Driver/Mini.lua:257 | pending, sentence |  |  | glossary: raid, summon |
| Close: stop taking riders. Open: take riders again. The full console is in Wuber's Drive tab. | UI/Driver/Mini.lua:260 | pending, sentence |  |  | glossary: rider |
| Main window | UI/Driver/Mini.lua:263 (+1) | pending, label |  |  |  |
| Not during a cinematic. | UI/Driver/Mini.lua:268 | pending, sentence |  |  |  |
| Open the full Wuber window on the Drive tab. | UI/Driver/Mini.lua:273 | pending, sentence |  |  |  |
| Sorted | UI/Driver/Mini.lua:366 | pending, label |  |  |  |
| Warlocks pause | UI/Driver/Mini.lua:371 | pending, label |  |  | glossary: warlock |
| Click to give a raincheck: one summon later at no charge. It counts only once they accept. | UI/Driver/Mini.lua:505 | pending, sentence |  |  | glossary: summon |
| Click to open your driver console. | UI/Driver/Mini.lua:520 | pending, sentence |  |  | glossary: driver |
| by hand | UI/Driver/Mini.lua:533 | pending, label |  |  |  |
| Click within 10 seconds to unblock them (your crew too). | UI/Driver/Mini.lua:539 | pending, sentence |  |  | glossary: crew |
| Driving: closed | UI/Driver/Mini.lua:618 | pending, label |  |  |  |
| Clickers wanted | UI/Clickers.lua:34 | label |  |  |  |
| Warlocks who need people to click their summoning portal. Offer to click and they can invite you to their crew. | UI/Clickers.lua:35 | sentence |  |  | glossary: crew, portal, warlock |
| No Warlock is asking for clickers right now. | UI/Clickers.lua:36 | sentence |  |  | glossary: warlock |
| These Warlocks can't summon yet. To book a ride, use the Ride tab. | UI/Clickers.lua:37 | sentence |  |  | glossary: ride, summon, warlock |
| Offer to click | UI/Clickers.lua:38 | label |  |  |  |
| Offered | UI/Clickers.lua:39 | label |  |  |  |
| Offer sent. If they add you, accept the crew offer in your Wuber. | UI/Clickers.lua:40 | sentence |  |  | glossary: crew |
| Ask for clickers | UI/Clickers.lua:41 | label |  |  |  |
| Players with the Clickers board see that you need clickers. Riders don't see you until your crew is complete. | UI/Clickers.lua:42 | sentence |  |  | glossary: crew, rider |
| Offers to click | UI/Clickers.lua:43 | label |  |  |  |
| Add to crew | UI/Clickers.lua:44 | label |  |  | glossary: crew |
| wants to click | UI/Clickers.lua:45 | label |  |  |  |
| just now | UI/Clickers.lua:55 | label |  |  |  |
| %d min ago | UI/Clickers.lua:56 | format | d |  |  |
| needs %d clicker | UI/Clickers.lua:60 | plural | d |  |  |
| needs %d clickers | UI/Clickers.lua:60 | plural | d |  |  |
| Sends them a crew offer. They tap Yes in their Wuber. | UI/Clickers.lua:186 | sentence |  |  | glossary: crew |
| Moo | FX/Nameplates.lua:83 | pending, label |  |  |  |
| Added | FX/Nameplates.lua:242 | pending, label |  |  |  |
| Removed | FX/Nameplates.lua:249 | pending, label |  |  |  |
| Sweep | FX/Nameplates.lua:259 | pending, label |  |  |  |
| Your founder's crown. It shows on your card, pin and over your head by itself; it can't be picked or given to anyone else. | FX/Nameplates.lua:343 | pending, sentence |  |  |  |
| Can't change nameplates in combat. Try again after the fight. | FX/Nameplates.lua:416 | pending, sentence |  |  |  |
| Friendly nameplates are on: crowns and badges show over heads. Shift+V turns them off. | FX/Nameplates.lua:424 | pending, sentence |  |  |  |
| Couldn't switch them on from here. Press Shift+V, or turn on friendly nameplates in the game's settings. | FX/Nameplates.lua:427 | pending, sentence |  |  |  |
| Ring | FX/Emblem.lua:76 (+1) | pending, label |  |  |  |
| a small portal just above the name, quicker | FX/Emblem.lua:76 | pending, sentence |  |  | glossary: portal |
| Orb | FX/Emblem.lua:77 | pending, label |  |  |  |
| Wuber's portal, bigger and higher up | FX/Emblem.lua:77 | pending, sentence |  |  | glossary: portal |
| Spark | FX/Emblem.lua:78 | pending, label |  |  |  |
| a small faint portal, slow | FX/Emblem.lua:78 | pending, sentence |  |  | glossary: portal |
| custom portal | FX/Emblem.lua:531 | pending, label |  |  | glossary: portal |
| flat ring (the portal art didn't load) | FX/Emblem.lua:532 | pending, sentence |  |  | glossary: portal |
| Preview off. | FX/Emblem.lua:562 (+1) | pending, sentence |  |  |  |
| Pioneer emblems over heads: off. | FX/Emblem.lua:571 | pending, sentence |  |  |  |
| Pioneer emblems over heads: on. | FX/Emblem.lua:571 | pending, sentence |  |  |  |
| You aren't on the Pioneer list, so you have no emblem to hide. | FX/Emblem.lua:574 | pending, sentence |  |  |  |
| Your Pioneer emblem is hidden, for you and for others with Wuber. | FX/Emblem.lua:580 | pending, sentence |  |  |  |
| Your Pioneer emblem shows again. | FX/Emblem.lua:580 | pending, sentence |  |  |  |
| Paste it in the comments on Wuber's CurseForge page. | UI/Bug.lua:33 | pending, sentence |  |  |  |
| Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page. Nothing is sent; players' names are left out. | UI/Bug.lua:34 | pending, sentence |  |  |  |
| SUMMON PORTAL | UI/Bug.lua:239 | pending, label |  |  | glossary: portal, summon |
| alert character | UI/Bug.lua:271 | pending, label |  |  |  |
| not driving | UI/Bug.lua:280 | pending, label |  |  |  |
| blocked actions | UI/Bug.lua:369 | pending, label |  |  |  |
| other addons | UI/Bug.lua:369 | pending, label |  |  |  |
| perf probe | UI/Bug.lua:369 | pending, label |  |  |  |
| changed settings | UI/Bug.lua:370 | pending, label |  |  |  |
| wrong invites | UI/Bug.lua:370 | pending, label |  |  |  |
| Wuber bug report | UI/Bug.lua:449 | pending, label |  |  |  |
| What happened: | UI/Bug.lua:459 | pending, sentence |  |  |  |
| (not filled in) | UI/Bug.lua:461 | pending, label |  |  |  |
| Errors (last 10): | UI/Bug.lua:463 | pending, sentence |  |  |  |
| Events (last 20): | UI/Bug.lua:472 | pending, sentence |  |  |  |
| Blocked actions (last 5, the Wuber code that made the call): | UI/Bug.lua:482 | pending, sentence |  |  |  |
|  (the last Wuber call before it) | UI/Bug.lua:485 | pending, sentence |  |  |  |
| Wuber calls the game may refuse (last 5): | UI/Bug.lua:488 | pending, sentence |  |  |  |
|   none recorded | UI/Bug.lua:489 | pending, label |  |  |  |
| Wrong invites (last 10): | UI/Bug.lua:498 | pending, sentence |  |  |  |
| Changed settings: | UI/Bug.lua:505 | pending, sentence |  |  |  |
| Other addons: unknown | UI/Bug.lua:514 | pending, label |  |  |  |
| What happened? | UI/Bug.lua:691 (+1) | pending, sentence |  |  |  |
| What did you do, and what went wrong? | UI/Bug.lua:693 | pending, sentence |  |  |  |
| Type what you did and what went wrong. It goes into the report below. Names are left out. | UI/Bug.lua:696 | pending, sentence |  |  |  |
| Your report | UI/Bug.lua:697 (+1) | pending, label |  |  |  |
| Select all | UI/Bug.lua:707 | pending, label |  |  |  |
| The Wuber window isn't loaded. | UI/Commands.lua:46 | pending, sentence |  |  |  |
| The bug report isn't loaded. Restart the game to finish updating Wuber. | UI/Commands.lua:67 | pending, sentence |  |  |  |
| You can't drive right now. | UI/Commands.lua:86 | pending, sentence |  |  |  |
| Driver mode isn't loaded, so riders can't see you yet. | UI/Commands.lua:91 | pending, sentence |  |  | glossary: driver, rider |
| You're not on the Wuber network yet, so riders can't see you unless your community is joined. | UI/Commands.lua:94 | pending, sentence |  |  | glossary: rider |
| You're offline. | UI/Commands.lua:96 | pending, sentence |  |  |  |
| Drivers have been asked to check in. | UI/Commands.lua:172 | pending, sentence |  |  | glossary: driver |
| You're not on the Wuber network yet. | UI/Commands.lua:174 | pending, sentence |  |  |  |
| Tips are on. | UI/Commands.lua:204 | pending, sentence |  |  | glossary: tip |
| Why | UI/Commands.lua:222 (+6) | pending, label |  |  |  |
| Nothing is hidden right now. | UI/Commands.lua:239 | pending, sentence |  |  |  |
| Hidden right now, and why: | UI/Commands.lua:242 | pending, sentence |  |  |  |
| Driving: offline. | UI/Commands.lua:276 | pending, sentence |  |  |  |
| Drawing windows | UI/Commands.lua:407 (+1) | pending, label |  |  |  |
| Pictures | UI/Commands.lua:434 | pending, label |  |  |  |
| Wuber summons Ratchet 50s | UI/Commands.lua:440 | pending, sentence |  |  | glossary: summon |
| Fonts | UI/Commands.lua:455 | pending, label |  |  |  |
| Animations | UI/Commands.lua:490 | pending, label |  |  |  |
| Your position on the map | UI/Commands.lua:516 | pending, label |  |  |  |
| C_Map world positions | UI/Commands.lua:517 | pending, label |  |  |  |
| Distances (time saved, map pins) | UI/Commands.lua:517 | pending, sentence |  |  |  |
| Wuber network | UI/Commands.lua:522 | pending, label |  |  |  |
| Network channel joined | UI/Commands.lua:532 | pending, label |  |  |  |
| not joined yet (or 10 channels already) | UI/Commands.lua:532 | pending, sentence |  |  |  |
| Invites and groups | UI/Commands.lua:533 | pending, label |  |  | glossary: group |
| Money and where you are | UI/Commands.lua:541 | pending, label |  |  |  |
| Request buttons | UI/Commands.lua:549 | pending, label |  |  |  |
| Accept the driver's invite for you | UI/Commands.lua:551 | pending, sentence |  |  | glossary: driver |
| the game refused it on this version (you click Accept invite instead) | UI/Commands.lua:552 | pending, sentence |  |  |  |
| the game refused it on this version | UI/Commands.lua:556 | pending, sentence |  |  |  |
| Crowns over heads (nameplates) | UI/Commands.lua:557 | pending, sentence |  |  |  |
| Request | UI/Commands.lua:625 | pending, label |  |  |  |
| Send | UI/Commands.lua:625 | pending, label |  |  |  |
| Text | UI/Commands.lua:626 | pending, label |  |  |  |
| Command | UI/Commands.lua:627 | pending, label |  |  |  |
| Readiness | UI/Commands.lua:628 | pending, label |  |  |  |
| Bug | UI/Commands.lua:632 | pending, label |  |  |  |
| Show | UI/Commands.lua:633 | pending, label |  |  |  |
| Restart the game to finish updating Wuber. | UI/Commands.lua:666 | pending, sentence |  |  |  |
| Open or close Wuber | UI/Commands.lua:689 | pending, label |  |  |  |
| BINDING_NAME_CLICK WuberDriveButton:LeftButton | UI/Commands.lua:691 | pending, sentence |  |  |  |
