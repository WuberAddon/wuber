# Wuber Eats: the funny pack

Status: wording for the maintainer to rate. Nothing here is built; no addon code changes. Every line still needs the maintainer's yes (`needs-author`) and goes through `W.L` in all nine languages when it is built.

Rate it fast: open [rate.html](rate.html) in a browser, press Funny / Meh / Cut, then "Copy my ratings".

## How to read this

- Each row is one line a player reads or sees, with an id (`EATS_...`). Each row has 3 to 5 candidates, `a` to `e`. The one I rate funniest has a ★ and a reason in five words.
- **Kind** and **limit**: button, status and tag lines are under 40 characters; notifications and screen lines under 90. Lengths count `{mage}`, `{mage2}` and `{rider}` as 12 characters (the longest name the game allows), `{fee}` as "1g 50s" and `{n}` as 2 digits. The **len** column is the starred line.
- **Other languages are longer.** The fit rule of the text-fit work applies: no line is shortened or reworded later to fit; the widget grows, wraps or scales. That is why most English lines sit well under the limit (German and French run about a third longer, Russian more).
- Placeholders: `{mage}` the delivering Mage, `{mage2}` the next Mage, `{rider}` the customer, `{fee}` the Mage's fee (50s unless they change it), `{n}` a number.

## The rules every line obeys

1. **The Mage always delivers; the customer never goes to the Mage.** No line asks the rider to come, meet, collect, step outside, stand still or stay put (DESIGN section 0 and 11a; the design forbids "stand still" too). Lines that say "carry on playing" are invitations, never instructions.
2. **True to how the feature works.** The menu is only conjured water and food, so the wine is always a joke about getting water. The bicycle icon is decorative and the lines say so. The receipt shows only what the rider's own client saw. Wuber never touches the money box, so tip and fee lines say "typed by you". Conjured stock vanishes after 15 minutes logged out. No Well Fed. Excuses are labelled "Courier excuse:" and sit under the real reason.
3. **The voice and red-team limits of the ideas pack** (`ideas/04-voice-and-redteam.md`) stay: warm, cheeky, family-friendly, plain British English, kind to every player; no one-click payment claims; Wuber never says anything in chat (every "chat-style" line here is screen text or a toast).
4. **Funny, not cruel.** The jokes are on the job (the walk, the water, the Warlock's easy money), never on a player. Nothing about real people, no slurs, nothing sexual, no real brands.
5. **The running jokes:** the overworked water-carrier Mage; "Bring me my wine!" (the customer shouts, the Mage brings water); the Warlock gets 2g to click while the Mage walks for 50s; the customer never moves.

## Where the plain lines stay plain

The privacy consent line on the order sheet, "Type {fee} in the money box", the real decline and cancel reasons, and the stage dots are unchanged. The jokes here sit beside or under them; a joke never replaces a line that tells a player something they need.

## 1. The menu: page, headings and the wine

The game's own item name is always the headline (it is translated by the game); the tags in section 2 sit beside it, never instead of it. Nothing on the menu promises wine, Well Fed or anything but conjured water and food.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_MENU_TITLE` | Eats page title line (rider) | status (40) | **a** Wuber Eats: hungry? Carry on playing.<br>★ **b** Thirsty? A Mage walks it to you.<br>**c** Conjured food, walked to your door.<br>**d** You stay. The snacks travel. | States the whole joke instantly. | 32 |
| `EATS_MENU_WATER_HEAD` | Order sheet: heading over the water list | status (40) | **a** The water list<br>**b** Water, by vintage<br>**c** Waters of the house<br>★ **d** Our wine list (it is water) | Sets up the wine gag. | 27 |
| `EATS_MENU_FOOD_HEAD` | Order sheet: heading over the food list | status (40) | **a** The bread basket<br>**b** Baked by spell<br>★ **c** Freshly conjured carbs<br>**d** Bread, sort of from scratch | Delivery-app speak meets wizardry, nicely. | 22 |
| `EATS_MENU_WINE` | Order sheet: note under the water list | line (90) | **a** "Bring me my wine!" Lovely. The Mage brings water. It is all water.<br>★ **b** No wine on this menu. Shout for it anyway; the Mage will bring water.<br>**c** Asked for wine? Water is wine that skipped the grapes.<br>**d** Wine is not conjurable. The Mage checked. Twice. Here is water. | The shout, the sigh, water. | 69 |
| `EATS_MENU_PRESELECT` | Order sheet: hint by the preselected best water | line (90) | **a** We picked the best water you can drink. Sommelier service, free.<br>★ **b** Your level's finest water is ticked. You may still choose worse.<br>**c** Best water for your level, already ticked. You're welcome.<br>**d** Pre-poured for your level. A lesser vintage is allowed. | True, and a gentle dare. | 64 |
| `EATS_MENU_TOOLOW` | A greyed row the rider is too low for | line (90) | **a** Too strong for you until level {n}. Ask again with more levels.<br>**b** Level {n} and up. This water has standards.<br>**c** Unlocks at level {n}. The water is not being snobby. It is.<br>★ **d** Not until level {n}. Even water has a bouncer. | Snobby water, short and kind. | 45 |

## 2a. The water ladder: tags and descriptions

Tag = the short flavour word beside the game's item name. Description = one line under it, beside the honest restore line the page already shows. Mountain Spring and Glacier rows only appear if the real-client check finds those items (DESIGN section 15, row 1).

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_W1_TAG` | Conjured Water (level 1): tag | tag (40) | **a** still. Very still.<br>★ **b** the house wine (water)<br>**c** entry-level wet<br>**d** tap water, but arcane | Wine gag on cheapest water. | 22 |
| `EATS_W1_DESC` | Conjured Water: description | line (90) | ★ **a** Our first vintage. Notes of nothing, finish of mana.<br>**b** Water. A Mage made it, then a Mage walked it here.<br>**c** The starter water. Ideal for level 1 and for wine requests.<br>**d** Wet, clear and humbly priced. The Mage's feet were not. | Wine-snob words for plain water. | 52 |
| `EATS_W2_TAG` | Conjured Fresh Water (level 5): tag | tag (40) | **a** fresh, allegedly<br>★ **b** made this morning-ish<br>**c** fresher than the last one<br>**d** now with "fresh" | Courier honesty about freshness, ish. | 21 |
| `EATS_W2_DESC` | Conjured Fresh Water: description | line (90) | ★ **a** Fresh for as long as you stay logged in. Log out 15 minutes: gone.<br>**b** As fresh as anything conjured three seconds ago.<br>**c** Fresh water, picked from the finest thin air.<br>**d** So fresh it still has the Mage's fingerprints. (It does not.) | True expiry rule, played straight. | 66 |
| `EATS_W3_TAG` | Conjured Purified Water (level 15): tag | tag (40) | **a** spiritually cleansed<br>**b** no pond involved<br>**c** filtered by spell book<br>★ **d** purified (of what?) | Short question invites the punchline. | 19 |
| `EATS_W3_DESC` | Conjured Purified Water: description | line (90) | ★ **a** Purified. Of what, the Mage would rather not say.<br>**b** Cleaner than anything the Mage has drunk on the road.<br>**c** Purified twice: once by magic, once by the long walk.<br>**d** No frogs were consulted in the making of this water. | Ominous silence beats explaining it. | 49 |
| `EATS_W4_TAG` | Conjured Spring Water (level 25): tag | tag (40) | ★ **a** spring, in any season<br>**b** bouncy<br>**c** from a spring (a spell)<br>**d** seasonal: always spring | Pun lands without any effort. | 21 |
| `EATS_W4_DESC` | Conjured Spring Water: description | line (90) | **a** Sourced from a spring. The spring is a spell. Please do not ask.<br>★ **b** Spring water, delivered at the pace of autumn.<br>**c** Fresh from a mountain spring that does not exist.<br>**d** Spring water, all year round, on foot. | Seasons pun about slow delivery. | 46 |
| `EATS_W5_TAG` | Conjured Mineral Water (level 35): tag | tag (40) | ★ **a** rocks not included<br>**b** with minerals, probably<br>**c** crunchy (it is not)<br>**d** geologically questionable | Customer-service tone, absurd content, deadpan. | 18 |
| `EATS_W5_DESC` | Conjured Mineral Water: description | line (90) | ★ **a** Rich in minerals the Mage could not name under oath.<br>**b** Contains minerals. Which ones? Magic ones. Next question.<br>**c** Mineral water. The minerals walked here too.<br>**d** Ask the Mage which minerals. Watch them panic. | Under oath is the joke. | 52 |
| `EATS_W6_TAG` | Conjured Sparkling Water (level 45): tag | tag (40) | ★ **a** the posh one<br>**b** fizzy with ambition<br>**c** sparkles on its own<br>**d** bubbles, by spell | Every menu has posh one. | 12 |
| `EATS_W6_DESC` | Conjured Sparkling Water: description | line (90) | ★ **a** Sparkling. Mostly thanks to the Mage's personality.<br>**b** Mana with bubbles and attitude.<br>**c** For riders who like their mana with a little sparkle.<br>**d** The fizz is magic. The tired face is real. | Gentle tease, kind to Mage. | 51 |
| `EATS_W7_TAG` | Conjured Crystal Water (level 55): tag | tag (40) | ★ **a** the house special<br>**b** top shelf, walked far<br>**c** the good stuff<br>**d** our finest, on foot | Design-approved, classic restaurant phrase, safe. | 17 |
| `EATS_W7_DESC` | Conjured Crystal Water: description | line (90) | **a** Our finest water, hand-carried by a slightly out-of-breath Mage.<br>**b** Crystal clear, like the Mage's regret about the fee.<br>★ **c** Top of the ladder. The Mage walked every rung.<br>**d** Raid-ready water. The Mage is not raid-ready after the walk. | Ladder joke about the ladder. | 46 |
| `EATS_W8_TAG` | Mountain Spring Water (only if the game has it): tag | tag (40) | ★ **a** fetched from a mountain<br>**b** altitude included<br>**c** mountain-fresh, walked down | Plain, true, makes walking funny. | 23 |
| `EATS_W8_DESC` | Mountain Spring Water: description | line (90) | **a** Mountain spring water. The Mage is still catching their breath.<br>★ **b** Conjured at altitude. Delivered at walking pace.<br>**c** Comes from a mountain. The Mage came from much further. | Contrast: grand source, slow feet. | 48 |
| `EATS_W9_TAG` | Glacier Water (only if the game has it): tag | tag (40) | **a** aged in ice<br>★ **b** slowly moving, like glaciers<br>**c** the cold one | Glacier pace equals delivery pace. | 28 |
| `EATS_W9_DESC` | Glacier Water: description | line (90) | **a** Glacier water: fast to conjure, glacier-paced to deliver.<br>**b** The top water. Cold enough to chill even a Warlock.<br>★ **c** Our oldest vintage: about three seconds. | A three-second vintage is absurd. | 40 |

## 2b. The food ladder: tags and descriptions

Conjured food only restores health: no Well Fed, ever. Bread-eating pets are the only pets mentioned.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_F1_TAG` | Conjured Muffin (level 1): tag | tag (40) | **a** a modest muffin<br>**b** breakfast for heroes<br>**c** the starter crumb<br>★ **d** small but sincere | Sweet, kind and quietly funny. | 17 |
| `EATS_F1_DESC` | Conjured Muffin: description | line (90) | **a** Small, warm and conjured. No Well Fed, but plenty of hope.<br>**b** A muffin, walked across a zone, for you.<br>**c** The muffin of champions (level 1 champions).<br>★ **d** Not a big muffin. A big gesture. | Water-boy devotion in six words. | 32 |
| `EATS_F2_TAG` | Conjured Bread (level 5): tag | tag (40) | **a** just bread. Honest.<br>**b** bread, unbuttered<br>**c** the classic loaf<br>★ **d** pet-approved (some pets) | True: only bread-eating pets count. | 24 |
| `EATS_F2_DESC` | Conjured Bread: description | line (90) | ★ **a** A Mage walked across a zone to bring you bread. Think about that.<br>**b** Bread. It does what bread does, delivered.<br>**c** Plain bread, fancy delivery.<br>**d** Restores health. Does not restore the Mage's feet. | Makes the rider feel spoiled. | 65 |
| `EATS_F3_TAG` | Conjured Rye (level 15): tag | tag (40) | **a** rye, for the discerning<br>**b** dark and mysterious<br>★ **c** bread with opinions | Personified bread is always funny. | 19 |
| `EATS_F3_DESC` | Conjured Rye: description | line (90) | ★ **a** Rye bread. Wry courier.<br>**b** Rye, with a hint of "why am I walking?"<br>**c** For riders who find muffins too frivolous. | Tiny pun in four words. | 23 |
| `EATS_F4_TAG` | Conjured Pumpernickel (level 25): tag | tag (40) | ★ **a** fun to say<br>**b** the dark loaf<br>**c** say it out loud | Everyone knows this is true. | 10 |
| `EATS_F4_DESC` | Conjured Pumpernickel: description | line (90) | ★ **a** Say it out loud. The Mage did, all the way here.<br>**b** The only bread with a funnier name than Wuber.<br>**c** Pumpernickel. Try ordering it with a straight face. | Pictures a muttering walking Mage. | 48 |
| `EATS_F5_TAG` | Conjured Sourdough (level 35): tag | tag (40) | ★ **a** sourdough (and courier)<br>**b** tangy<br>**c** patience required | Grumpy courier, gentle self-roast, kind. | 23 |
| `EATS_F5_DESC` | Conjured Sourdough: description | line (90) | **a** Sourdough. Matches the Mage's mood after the walk.<br>★ **b** Left to rise for zero hours. Magic.<br>**c** A loaf with a starter older than the Mage's boots. | Baker jargon with magic shortcut. | 35 |
| `EATS_F6_TAG` | Conjured Sweet Roll (level 45): tag | tag (40) | **a** a sweet roll for you<br>★ **b** sweet, rolled, walked<br>**c** dessert-adjacent | Three verbs, one sore Mage. | 21 |
| `EATS_F6_DESC` | Conjured Sweet Roll: description | line (90) | **a** A sweet roll, carried here by someone with sore feet.<br>**b** Sweet enough to forgive the delivery time.<br>★ **c** Rolls well. Travels slowly. | Short, punny, true to feature. | 27 |
| `EATS_F7_TAG` | Conjured Cinnamon Roll (level 55): tag | tag (40) | ★ **a** the raid-night roll<br>**b** warm, swirly, walked<br>**c** cinnamon, by spell | Players know raid nights exactly. | 19 |
| `EATS_F7_DESC` | Conjured Cinnamon Roll: description | line (90) | ★ **a** Restores your health. Does not restore the Mage's will to jog.<br>**b** The swirl is decorative. The calories are magic.<br>**c** Big food for big pulls. Smells of arcane cinnamon. | Honest restore line, tired courier. | 62 |
| `EATS_F8_TAG` | Croissant (only if the game has it): tag | tag (40) | **a** buttery, magically<br>★ **b** flaky (the pastry)<br>**c** fancy bread | Pastry or courier? Both, kindly. | 18 |
| `EATS_F8_DESC` | Croissant: description | line (90) | ★ **a** A conjured croissant. The Mage has never been to pastry school.<br>**b** Layers of pastry, layers of walking.<br>**c** Fancy enough for a raid. Delivered like a muffin. | Self-taught baker, extremely confident, proud. | 63 |

## 3. The order screen

The plain consent line ("<Mage> comes to you. Your spot on the map is shared with them until this order ends. It is not saved.") stays exactly as designed and is not a joke; the lines here sit around it. No line asks the rider to come, meet, step outside, stand still or stay put (DESIGN section 11a).

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_ORDER_BTN` | The Order button | button (40) | **a** Order<br>**b** Bring me my water<br>★ **c** Bring me my wine (water)<br>**d** Summon snacks to me | Customer shouts, label stays honest. | 24 |
| `EATS_ORDER_FEE` | Fee line on the order sheet | line (90) | ★ **a** Delivery {fee}. A Warlock gets 2g to stand still.<br>**b** Delivery {fee}. The Mage walks; the Warlock would just click.<br>**c** Delivery {fee}. Cheaper than a summon. Slower than a summon.<br>**d** Delivery {fee}, typed by you in the trade. Legs not included. | Design line; contrast is perfect. | 50 |
| `EATS_ORDER_COMES` | Joke line under the consent line | line (90) | ★ **a** You do not move. The Mage does. That is the whole service.<br>**b** A Warlock brings you to the party. A Mage brings snacks to you.<br>**c** Keep questing, fishing or standing about. The Mage finds you.<br>**d** You are the destination. Congratulations. | Hard rule, stated as joke. | 58 |
| `EATS_ORDER_SIX` | Six-stack limit reached | line (90) | **a** Six stacks is the limit. The trade window has six slots.<br>★ **b** Six stacks max. The trade window has six slots; the Mage has two arms.<br>**c** That is six stacks. The trade window is full. So is the Mage.<br>**d** Six stacks. Any more and the Mage needs a cart. | True limit plus tired arms. | 70 |
| `EATS_ORDER_MAGE_SELF` | A Mage ordering water from another Mage | line (90) | ★ **a** Ordering water as a Mage. We won't tell Dalaran.<br>**b** A Mage ordering water. Bold. Very bold.<br>**c** Outsourcing your own spell? Respect.<br>**d** You can conjure this. We know. We're not judging. Much. | Design line; secrets are funny. | 48 |
| `EATS_ORDER_CANCEL` | Cancel button (before the trade) | button (40) | **a** Cancel order<br>**b** Never mind<br>**c** Cancel (they turn around)<br>★ **d** Call off the water | Treats water like a mission. | 18 |
| `EATS_ORDER_INSTANCE` | Order button off inside an instance (keep the plain reason above it) | line (90) | ★ **a** Mages can't reach you inside an instance. Dungeons don't do takeaway.<br>**b** Inside an instance. No deliveries past the swirly door.<br>**c** Dungeons have a strict no-delivery policy.<br>**d** The dungeon entrance does not accept parcels. | Takeaway joke, never asks movement. | 69 |

## 4. Every status line (tracker)

{mage} is counted as 12 characters, the longest name the game allows. The tracker keeps its plain stage dots; these are the words beside them.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_ST_ORDERED` | Ordered: waiting for the Mage to answer | status (40) | **a** Waiting for {mage} to answer...<br>★ **b** {mage} sensed your thirst...<br>**c** Paging {mage}...<br>**d** {mage} is reading your order... | Mystical, short, matches ping sound. | 34 |
| `EATS_ST_CONJURING` | Conjuring (made to order) | status (40) | ★ **a** {mage} is waving hands at air.<br>**b** Conjuring. Sparkles mandatory.<br>**c** Your order is being magicked.<br>**d** {mage} is conjuring your order. | Spellcasting described as nonsense, truthfully. | 36 |
| `EATS_ST_ONWAY` | On the way | status (40) | ★ **a** {mage} is on the way. On foot.<br>**b** Your water is jogging to you.<br>**c** On the way. You carry on.<br>**d** {mage} is coming to you. | Foot detail lands the contrast. | 36 |
| `EATS_ST_STILL` | Still on the way (Mage trying again) | status (40) | **a** Still on the way. Still on foot.<br>★ **b** Running late. Running, at least.<br>**c** Delivery is a journey.<br>**d** {mage} is having an adventure. | Self-aware, and still literally true. | 32 |
| `EATS_ST_HERE` | Arrived: the Mage is here | status (40) | ★ **a** {mage} is here, out of breath.<br>**b** Knock knock: {mage}, with water.<br>**c** Ding dong. It's {mage}.<br>**d** {mage} has arrived. Trade time. | Water boy arrives, wheezing slightly. | 36 |
| `EATS_ST_PAY` | Pay strip: joke under "Type {fee} in the money box" | status (40) | **a** Wuber can't touch your gold. You can.<br>**b** Your fingers, your gold, your choice.<br>★ **c** Type it in. Wuber has no hands.<br>**d** The money box is all yours. | True rule, absurd reason given. | 31 |
| `EATS_ST_DONE` | Delivered (trade complete) | status (40) | ★ **a** Delivered. Zero steps required.<br>**b** Hydration achieved.<br>**c** Delivered! {mage} may now sit.<br>**d** Delivered. You never had to move. | Sums up the service perfectly. | 31 |
| `EATS_ST_CANCEL_YOU` | Cancelled by the rider | status (40) | ★ **a** Order cancelled. The water goes home.<br>**b** Cancelled. {mage} turns around.<br>**c** Cancelled. The bread is sad.<br>**d** Called off. {mage} sighs. | Water walking home is adorable. | 37 |
| `EATS_ST_CANCEL_MAGE` | Cancelled by the Mage (Sorry screen headline) | status (40) | **a** {mage} had to cancel. Sorry!<br>★ **b** {mage} dropped the tray. Sorry!<br>**c** Order off. Sorry about that!<br>**d** {mage} called it off. Sorry! | Waiter image, no real blame. | 37 |
| `EATS_ST_PASSED` | Order passed to another Mage | notification (90) | **a** {mage} passed your order to {mage2}. Relay delivery!<br>**b** {mage} tagged out. {mage2} has your order now.<br>★ **c** {mage2} took over from {mage}. Fresh legs!<br>**d** Change of courier: {mage2} is on it. | Fresh legs: relay race joke. | 53 |
| `EATS_ST_ETA` | Rotating line under "about N min" | line (90) | ★ **a** Estimates are a courier tradition. So is being late.<br>**b** About {n} min. Mages round down.<br>**c** About {n} min, give or take a murloc.<br>**d** Time estimated by a Mage. Add a little. | Design line; universally true courier. | 52 |

## 5. Sorry screen reasons (cancel, decline, silence)

The real reason always shows; the Sorry screen offers the next Mage and never suggests going anywhere.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_SORRY_FAR` | Mage: too far / another zone | line (90) | ★ **a** Too far for this Mage. Legs have limits.<br>**b** Out of range. {mage} has a range; it is "nearby".<br>**c** {mage}'s boots said no. | Honest about range setting, warm. | 40 |
| `EATS_SORRY_INSTANCE` | Mage: the rider is in an instance | line (90) | **a** {mage} can't deliver into an instance. Dungeons don't do takeaway.<br>★ **b** No deliveries into instances. The bosses would eat it.<br>**c** {mage} could not get past the instance door. | Bosses stealing snacks: very WoW. | 54 |
| `EATS_SORRY_COMBAT` | Mage: combat got in the way | line (90) | **a** A fight got in the way. Snacks and swords don't mix.<br>**b** Combat happened. The bread survived.<br>★ **c** {mage} was busy being attacked. Rude of the monsters. | Blames monsters, kind to everyone. | 59 |
| `EATS_SORRY_BUSY` | Decline: busy (or no answer in time) | line (90) | **a** {mage} is buried in orders. Popular Mage!<br>★ **b** {mage} is busy. Probably drinking their own stock.<br>**c** Busy kitchen. Another Mage is ready. | Mages really do drink constantly. | 56 |
| `EATS_SORRY_STOCK` | Decline: out of stock | line (90) | **a** {mage} ran out of the good stuff.<br>★ **b** Out of stock. Even magic runs dry.<br>**c** {mage}'s bags are empty. Their mana too. | Water pun hidden in excuse. | 34 |
| `EATS_SORRY_CLOSED` | Decline: the Mage closed | line (90) | **a** {mage} closed the kitchen.<br>★ **b** {mage} has gone off shift. Water boys need sleep too.<br>**c** Kitchen closed. The chairs are on the tables. | Water boy energy, maintainer asked. | 59 |
| `EATS_SORRY_LIMIT` | Decline: too many cancels with this Mage | line (90) | **a** {mage} needs a little break from your orders.<br>**b** Too many cancels lately. {mage} is taking a breather.<br>★ **c** {mage} has walked halfway to you too often. | Gentle hint, honest about cancels. | 49 |
| `EATS_SORRY_NOANSWER` | No answer in 45 seconds | line (90) | ★ **a** {mage} did not answer. Probably mid-drink.<br>**b** No answer. {mage} may be eating the menu.<br>**c** {mage} is away from the counter. | Mages drink constantly: very relatable. | 48 |
| `EATS_SORRY_SILENT` | The Mage went silent (150 seconds) | line (90) | **a** We lost {mage}. Sorry! Another Mage is ready.<br>**b** {mage} vanished. Not even a sparkle.<br>★ **c** {mage} went quiet. Like conjured bread at logout. | True conjured-item lore, neatly reused. | 55 |
| `EATS_SORRY_TIMEOUT` | The 20-minute limit | line (90) | **a** Twenty minutes is our limit. Sorry!<br>★ **b** Twenty minutes. Even the water got bored.<br>**c** Order ended at twenty minutes. The bread wanted to stay. | Bored water is absurd, short. | 41 |
| `EATS_SORRY_NEXT` | Offer of the next Mage | button (40) | **a** Try {mage2}<br>**b** Next Mage, please<br>★ **c** Fresh Mage, fresh legs<br>**d** Ask {mage2} instead | Callback to the relay joke. | 22 |

## 6. The Mage's side: console, sign-up and jokes

The Mage hears every Warlock comparison. The Mage console never casts; the Mage conjures from their own spell book.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_MAGE_SIGNUP_BTN` | Sign-up button | button (40) | **a** Sign up as a delivery driver<br>★ **b** Sign up to carry water<br>**c** Become the water Mage<br>**d** Start delivering | Water boy, kept gender-neutral, clear. | 22 |
| `EATS_MAGE_SIGNUP_BLURB` | Sign-up sheet: first line | line (90) | ★ **a** Warlocks summon people for gold. You walk water to people for silver. Welcome!<br>**b** You conjure it. You carry it. They do not move. Welcome to the job.<br>**c** Every great Archmage started by carrying water. Allegedly.<br>**d** Delivering is easy: conjure, walk, trade, repeat, lie down. | Career contrast in one breath. | 78 |
| `EATS_MAGE_OPEN` | Console: subline when Open | status (40) | ★ **a** Open. Your legs have been told.<br>**b** Open for deliveries. Boots on.<br>**c** Kitchen open. Mana up.<br>**d** Open. The thirsty are coming. | Legs as reluctant staff members. | 31 |
| `EATS_MAGE_CLOSED` | Console: subline when Closed | status (40) | ★ **a** Closed. Drink your own stock.<br>**b** Closed. Put your feet up.<br>**c** Off shift. Nobody needs water.<br>**d** Closed. The water rests. | True: Mages drink their stock. | 29 |
| `EATS_MAGE_NEWORDER` | Toast: new order arrives | notification (90) | **a** New order! {rider} is thirsty. Of course they are.<br>**b** {rider} wants water. Somewhere out there, a Warlock is standing still.<br>**c** Order in from {rider}. Lace up.<br>★ **d** {rider} says: "Bring me my wine!" They mean water. | Maintainer's shout, honestly translated, warm. | 55 |
| `EATS_MAGE_WINE` | Console: rotating line on a water order | line (90) | ★ **a** "Bring me my wine!" they cry. You bring water. As always.<br>**b** Another wine request. Another stack of water. You are the water Mage.<br>**c** They wanted wine. They get water and a Mage who walked.<br>**d** Wine was never on the menu. Water was never optional. | Weary servant, eternal water boy. | 57 |
| `EATS_MAGE_LOWSTOCK` | Console: stock is low | status (40) | **a** Stock low. Wiggle your fingers.<br>★ **b** Low on water, water boy.<br>**c** Stock low. Time to conjure.<br>**d** Bags lighter than your pay. | Water boy energy, kindly said. | 24 |
| `EATS_MAGE_LOGOUT` | Console: the 15-minute logout reminder | line (90) | ★ **a** Log out over 15 minutes and your stock melts. Magic has no fridge.<br>**b** Conjured stock vanishes after 15 minutes logged out. So does motivation.<br>**c** Stock vanishes at logout (15 min). Wuber counts again at login. | True rule, homely reason, short. | 66 |
| `EATS_MAGE_WARLOCK` | Console: rotating Warlock comparison | line (90) | **a** A Warlock just earned 2g standing still. You are jogging. Keep going.<br>★ **b** Warlocks click. Mages walk. Both get paid. One gets paid more.<br>**c** Somewhere a Warlock is summoning. You are carrying bread. Proudly.<br>**d** No soul shards needed. Just flour, water and sore boots. | Rhythm first, then the sting. | 62 |
| `EATS_MAGE_CANTREACH` | Can't reach sheet: subline | line (90) | ★ **a** They don't come to you. You go to them. That's the job.<br>**b** Try again, hand over or cancel. Asking them to walk is not an option.<br>**c** You are the delivery. They are the destination. | Hard rule as job description. | 55 |
| `EATS_MAGE_DONE` | Console: delivered summary | status (40) | **a** Delivered! {n} today. Feet: {n}.<br>★ **b** Done. {n} today. Sit, briefly.<br>**c** Delivered. Next thirst, please.<br>**d** {n} delivered. Legs filing a report. | Briefly is the funny word. | 29 |
| `EATS_MAGE_NOORDERS` | Console: empty state, open but no orders | line (90) | **a** No orders yet. Look helpful. Conjure something.<br>★ **b** No orders. Everyone is hydrated. For now.<br>**c** Quiet shift. Drink some stock. Make more. | Cheerful, slightly ominous, and true. | 41 |

## 7. The rider's notifications and tracker lines

Toasts and lines on the rider's own screen. Wuber never says anything in chat; these are not chat messages.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_RIDER_ACCEPTED` | Toast: the Mage accepted | notification (90) | **a** {mage} said yes! Your water is about to have a journey.<br>★ **b** {mage} accepted. Somewhere, boots are being laced.<br>**c** {mage} is on it. Carry on, they will find you.<br>**d** Accepted! {mage} is coming to you. You just keep playing. | Pictures the courier getting ready. | 56 |
| `EATS_RIDER_CONJURING` | Toast: the Mage is conjuring first | notification (90) | **a** {mage} is conjuring your order out of thin air. Fresh thin air.<br>**b** Your order is being made from scratch. Scratch is magic.<br>★ **c** {mage} is conjuring. Expect sparkles, then walking. | Sparkles then walking: the arc. | 57 |
| `EATS_RIDER_ONWAY` | Toast: on the way | notification (90) | **a** {mage} is on foot, heading your way. Carry on playing.<br>★ **b** {mage} is on the way. You don't move a muscle. That's the deal.<br>**c** Your water left the Mage's bags and is walking to you. | Hard rule as a promise. | 69 |
| `EATS_RIDER_HERE` | Toast: the Mage is here | notification (90) | **a** {mage} is here with your order. Trade window time!<br>★ **b** {mage} has arrived. Look around, they are the tired one.<br>**c** Delivery! {mage} is beside you, holding water expectantly. | Tired Mage is easy spotting. | 62 |
| `EATS_RIDER_DONE` | Toast: delivered | notification (90) | **a** Delivered! You moved zero steps. {mage} did the rest.<br>★ **b** Enjoy! {mage} walked so you could drink.<br>**c** Delivered. Rate {mage}'s service, and their stamina. | Sweetly heroic, tiny water boy. | 46 |
| `EATS_BUBBLE_BIKE` | Tracker line: the bicycle icon | line (90) | ★ **a** The bicycle is decorative. The Mage is on foot.<br>**b** The bike wobbles for fun. The real Mage is on the dot.<br>**c** No Mage has ever owned a bicycle. We drew one anyway. | Honest about the fake icon. | 47 |
| `EATS_BUBBLE_WARLOCK` | Tracker line: Warlock contrast | line (90) | ★ **a** With a Warlock, you move. With Wuber Eats, the Mage does.<br>**b** A Warlock would summon you to the food. We do it backwards.<br>**c** No Warlocks were bothered in the making of this delivery. | Both services, one line, true. | 57 |
| `EATS_BUBBLE_STAY` | Tracker line: carry on | line (90) | **a** Carry on questing. Your Mage will find you.<br>**b** Go fishing. Your water is fishing for you.<br>★ **c** Do whatever you like. Water is coming to you anyway. | Freedom, never asks to wait. | 52 |

## 8. Error, empty and limit states

Each joke sits under the plain reason or number, which stays.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_EMPTY_NOMAGES` | Eats home: no Mages delivering | line (90) | ★ **a** No Mages delivering right now. Even water boys sleep.<br>**b** No Mages on shift. They are all drinking.<br>**c** Nobody delivering. The water is resting.<br>**d** Empty. All Mages are somewhere, sitting down. | Water boy, sleepy and kind. | 53 |
| `EATS_ERR_LIVE` | One live order already | line (90) | ★ **a** One order at a time. Your water is already walking.<br>**b** You already have an order on the way. Patience, gourmet.<br>**c** One live order per rider. The Mages have rules. | Walking water image comes back. | 51 |
| `EATS_ERR_COOLDOWN` | 30 seconds after a cancel | line (90) | ★ **a** Give it {n}s. The last Mage is still turning around.<br>**b** {n}s. The water needs a moment.<br>**c** Wait {n}s. Cancelled bread is still sulking. | Plausible image of a U-turn. | 51 |
| `EATS_ERR_CANCELS` | Three cancels: 10 minutes off | line (90) | ★ **a** Three cancels. Ordering opens in {n} min. The Mages need a sit down.<br>**b** {n} min break. The Mages have walked to and fro enough.<br>**c** Lots of turning back today. Back in {n} min. | Kind, honest, tired couriers resting. | 67 |
| `EATS_ERR_MANY` | Four orders in 10 minutes | line (90) | **a** That is a lot of water. Try again in {n} min.<br>★ **b** Four orders in ten minutes. Are you all right? Back in {n} min.<br>**c** Hydration limit reached. Back in {n} min. | Concerned friend, gently teasing you. | 62 |
| `EATS_ERR_BG` | Battleground: Eats paused | line (90) | **a** Eats is paused in battlegrounds. Nobody delivers to a war.<br>★ **b** No deliveries in battlegrounds. The other team would eat it.<br>**c** Battlegrounds: no takeaway. | Snack theft by enemy faction. | 60 |
| `EATS_ERR_NORATING` | No completed trade, so no rating | line (90) | ★ **a** No trade, no stars. Rules of the road.<br>**b** Stars come after the hand-over. That is the deal.<br>**c** Nothing changed hands, so nothing to rate. Yet. | Short and sounds like policy. | 38 |
| `EATS_LOAD_1` | Loading line 1 (list is filling) | status (40) | **a** Listening for Mages...<br>**b** Counting Mages...<br>★ **c** Sniffing out fresh bread... | Delivery-app sniffing, cute little picture. | 27 |
| `EATS_LOAD_2` | Loading line 2 | status (40) | **a** Checking who has water...<br>★ **b** Asking Mages about their bags...<br>**c** Reading the menus... | Slightly nosy, true to beacons. | 32 |
| `EATS_LOAD_3` | Loading line 3 | status (40) | **a** Warming up the bread...<br>**b** Finding someone thirsty-friendly...<br>★ **c** Waking the water boys... | Water boys again, sleepy ones. | 24 |

## 9. Ratings and tips

One rating per completed order. Tips are typed by the rider in the trade; Wuber never touches the money box.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_RATE_ASK` | Rating prompt | status (40) | **a** How was {mage}?<br>★ **b** Rate {mage}'s legs.<br>**c** Rate your water boy.<br>**d** How wet was it? | Rating the actual hard work. | 25 |
| `EATS_RATE_1` | 1 star label | status (40) | **a** Dry.<br>**b** Arrived. Eventually.<br>★ **c** It was water. | Deadpan, kind and totally true. | 13 |
| `EATS_RATE_2` | 2 stars label | status (40) | ★ **a** Damp.<br>**b** Fine, I suppose.<br>**c** Water-ish. | Fits the wetness ladder neatly. | 5 |
| `EATS_RATE_3` | 3 stars label | status (40) | ★ **a** Wet enough.<br>**b** Perfectly adequate water.<br>**c** Did the job. | Ladder middle, pleasingly flat, honest. | 11 |
| `EATS_RATE_4` | 4 stars label | status (40) | **a** Refreshing.<br>**b** Lovely stuff.<br>★ **c** Nearly wine. | Wine callback right near top. | 12 |
| `EATS_RATE_5` | 5 stars label | status (40) | **a** Absolutely drenched.<br>★ **b** Best water ever walked.<br>**c** Archmage of water. | Water boy legend, proper praise. | 23 |
| `EATS_RATE_THANKS` | After rating | status (40) | ★ **a** Thanks! {mage}'s feet thank you.<br>**b** Rated. {mage} may sit down.<br>**c** Thanks! Stars sent. | Feet personified, warm little ending. | 38 |
| `EATS_TIP_HINT` | Pay strip: tip line | line (90) | **a** Tips go in the money box, typed by you. Wuber has no hands.<br>★ **b** Feeling generous? Type a tip. The Mage walked.<br>**c** A tip for the walk? Type it in yourself. | Short guilt trip, very gentle. | 46 |
| `EATS_TIP_SEEN` | Mage console: money seen above the fee | status (40) | **a** A tip! The walk was worth it.<br>★ **b** Tip spotted. Legs feel better.<br>**c** A tip! Buy new boots. | Tips literally healing the legs. | 30 |
| `EATS_TIP_NONE` | Mage console: exactly the fee, no tip | status (40) | **a** No tip. The walk was the reward.<br>★ **b** Fee only. Character building.<br>**c** Exact fee. Honest work. | Stoic, kind, no rider blame. | 29 |

## 10. The rider's receipt (Done screen)

Every number on the receipt is something the rider's own client saw: the items and money in the trade, the time from accept to arrival. "0" lines are true by design.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_RCPT_HEAD` | Receipt heading | status (40) | **a** Your receipt<br>★ **b** Proof of hydration<br>**c** Delivery record<br>**d** Official water paperwork | Bureaucracy meets thirst, very short. | 18 |
| `EATS_RCPT_WALKED` | Receipt line: rider walking | status (40) | ★ **a** Distance you had to walk: 0<br>**b** Steps asked of you: 0<br>**c** Your effort: none required | Hard rule as a statistic. | 27 |
| `EATS_RCPT_TIME` | Receipt line: the Mage's journey | status (40) | **a** Mage's journey: about {n} min<br>★ **b** Time the Mage spent walking: {n} min<br>**c** {mage} walked for about {n} min | Itemises the labour, gently, honestly. | 35 |
| `EATS_RCPT_GOLD` | Receipt line: gold touched by Wuber | status (40) | ★ **a** Gold touched by Wuber: 0<br>**b** Wuber's hands on your money: 0<br>**c** Gold moved by Wuber: none | True rule in accountant voice. | 24 |
| `EATS_RCPT_WARLOCK` | Receipt line: Warlocks | status (40) | **a** Warlocks involved: 0<br>**b** Soul shards used: 0<br>★ **c** Demons consulted: 0 | Warlock contrast, absurd line item. | 19 |
| `EATS_RCPT_FOOT` | Receipt footer | line (90) | **a** Thank you for not moving. It is the whole point.<br>★ **b** Delivered by Mage. Powered by legs. Paid by you, by hand.<br>**c** Delivered to your spot. Your spot is already forgotten. | Rhythm, truth and payment rule. | 57 |
| `EATS_RCPT_AGAIN` | Order again button | button (40) | **a** Order again<br>**b** Same again, water boy<br>**c** Again! (They walk again)<br>★ **d** Another round | Pub phrase, quiet wine callback. | 13 |

## 11. Delivery excuses (rotating, under "Still on the way")

Shown only while the Mage is trying again, always under the real stage line, and always labelled "Courier excuse:" so nobody takes one as the real reason.

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_EXCUSE_1` | Excuse 1 | line (90) | **a** Courier excuse: "I stopped to drink one. Quality control."<br>★ **b** Courier excuse: "My mana was low. I am literally the supplier."<br>**c** Courier excuse: "I drank your order. Conjuring another." | Supplier irony, and completely true. | 63 |
| `EATS_EXCUSE_2` | Excuse 2 | line (90) | ★ **a** Courier excuse: "I Blinked the wrong way."<br>**b** Courier excuse: "A murloc asked for directions."<br>**c** Courier excuse: "I got the zone right. Mostly." | Mage-specific, fresh and self inflicted. | 42 |
| `EATS_EXCUSE_3` | Excuse 3 | line (90) | ★ **a** Courier excuse: "A Warlock offered me a lift. I said no."<br>**b** Courier excuse: "A Warlock laughed at me. I needed a minute."<br>**c** Courier excuse: "I was stopped by a guard for walking suspiciously." | Pride over convenience, class rivalry. | 57 |
| `EATS_EXCUSE_4` | Excuse 4 | line (90) | ★ **a** Courier excuse: "The bicycle is not real. I found out the hard way."<br>**b** Courier excuse: "My boots asked for a break."<br>**c** Courier excuse: "Traffic. By which I mean a raid boss." | Callback to the fake bike. | 68 |

## 12. Three seasonal specials

Banners only, for the holiday's dates: the menu, prices and items do not change. The design dropped calendar logic for the first release, so these wait for a later slice (one date check, no new item).

| id | where | kind (limit) | candidates | ★ why | len |
|---|---|---|---|---|---|
| `EATS_SEASON_VEIL` | Winter Veil banner | notification (90) | **a** Winter Veil special: the same water, delivered with extra cheer. The Mage still walks.<br>★ **b** Winter Veil: our water comes pre-chilled. It always did.<br>**c** Winter Veil special: a Mage walks through the snow so you don't have to. | Honest non-special, festive tone, kind. | 56 |
| `EATS_SEASON_HALLOW` | Hallow's End banner | notification (90) | ★ **a** Hallow's End special: spooky water. It's water. Boo.<br>**b** Hallow's End: trick or treat? Treat. It's bread.<br>**c** Hallow's End: the Mage is in costume as a delivery driver. | Anticlimax is the whole joke. | 52 |
| `EATS_SEASON_BREW` | Brewfest banner | notification (90) | ★ **a** Brewfest special: you shouted for wine at a beer festival. Here is water.<br>**b** Brewfest: still no wine. Still water. Someone has to stay sober.<br>**c** Brewfest special: water. The designated drink. | Wine shout, wrong festival, water. | 73 |

## Counts

123 lines, 426 candidates. Every candidate is under its limit with the 12-character names (checked when the pack was written).

## What still needs the maintainer

- The maintainer's ratings (rate.html). Then the chosen lines go into the first Eats text pull request as the wording table, with tooltips.
- The Order button joke ("Bring me my wine (water)") is starred but is a call: a joke on the one button that sends something. The plain "Order" is candidate a.
- The seasonal banners need one date check in code (the design dropped calendar logic for the first release), so they belong to a later slice.
- The Mountain Spring, Glacier and Croissant rows appear only if the real-client check finds those items.
