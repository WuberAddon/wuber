# Wuber Eats: design (2.6.0)

Status: a design for the maintainer to read. Nothing here is built and no addon code changes with this document. The plan of small pull requests is in [PLAN.md](PLAN.md). The ideas pack this builds on is in [ideas/](ideas/00-SUMMARY.md); section 16 says which of its ideas are taken and which are dropped, and why.

## 0. First principle: the Mage always comes to the rider

The maintainer's hard rule, above every other line of this design: **the Mage always delivers the food to the rider; the rider never goes to the Mage.** There is no pick-up, no "I'll come to you", no meeting halfway, no collect flow and no meeting point. The Mage travels to the rider and hands the order over: that is the whole point of Wuber Eats.

What follows from it, everywhere in this design:

- Every order is a delivery to the rider's own spot. The order message has no pick-up field and no rider-moves state exists on either side.
- The rider never has to move. They can keep questing, fishing or standing at the bank; the Mage follows their live spot.
- An order ends in one of two ways only: the hand-over at the rider's spot, or an end without a hand-over (a cancel by either side, a decline, a time-out, or the Mage passing it to another Mage). No order ends with the rider travelling.
- When the Mage cannot reach the rider (another zone, an instance, combat, offline, no route), **the Mage decides**: try again, hand the order over to another Mage, or cancel. The rider is never asked, told or advised to come, meet, step outside or walk anywhere (section 11a).
- No screen, button, tooltip, toast, joke or test says or implies that the rider goes to the Mage. A text test checks the Eats keys for it (section 14).


## 1. The idea in one paragraph

Wuber Eats is a new page in Wuber. A Mage signs up as a delivery driver and goes online. A rider opens the page, sees the Mages who are delivering and what each one really has, and orders conjured water or food. The rider's spot appears on the Mage's map, the Mage travels there (on foot, like a peasant) while the rider stays where they are, and hands the order over in a normal trade that both players accept themselves. The rider types the delivery fee, about 50 silver, into the trade by hand. Then the rider rates the delivery. The joke is the point: a Warlock is paid about 2 gold to stand still, and the Mage jogs across town for 50 silver.

## 2. The calls this design makes

These are the major calls (network, trades, the rider's position). Each has the option not taken.

| # | Call | Picked | Not picked, and why |
|---|---|---|---|
| 1 | Where the feature lives | A fourth tab, **Eats**, between Ride and Trips. A Mage sees an Order / Deliver switch at the top of it. | A card on the Ride home screen that opens a pushed page (less visible, and a Mage's console has no home). Inside the Drive tab (Drive is the Warlock's page and its crew logic assumes summons). |
| 2 | How a rider finds a Mage | The rider picks a Mage from a list, exactly as a rider picks a Warlock today. Couriers send a small beacon; the order goes to one Mage by addon whisper. | A public order that every Mage hears and the first one takes: it would broadcast where the rider is, it invites spam, and it puts more traffic on the channel. |
| 3 | New message kinds | Two letters only: `E` (courier beacon) and `O` (everything about one order, with a verb field). | Reusing the ride kinds A, N, S, C, T and P: their handlers key on ride ids and old clients would misread them. One letter per verb: the alphabet is nearly used up (18 of 26 letters are taken). |
| 4 | Couriers and drivers | A courier is never a driver: couriers live in their own table and never appear in `W.drivers`, on the driver map, in a driver count or in a ride record. | Adding a "mage" flag to the driver beacon D: it would break the hard rule that only `[Wuber]` drivers appear as drivers. |
| 5 | The rider's position | Shared with every order, because the Mage has to come to it (section 0): the order sheet says so in one plain line, per order, and pressing Order is the consent. Only with the Mage who accepted, only while the order lives, never saved. The order itself carries the zone only; the exact spot goes after the accept. | The spot inside the order (the ideas pack): a Mage who never accepts would still get it. Always-on sharing: never. |
| 6 | The rider who will not share | No order. A delivery needs the rider's spot; the rider can still browse the page, and nothing is sent until they press Order. | "I'll come to you" or "I'll pick up" (the ideas pack): the rider walks to the Mage, which breaks the first principle. A meeting point or a typed meeting note: the rider would travel, and free text sent to strangers needs cleaning, cannot be translated and is an abuse surface. |
| 7 | The hand-over | A normal trade. The Mage puts the stacks in by hand, the rider types the fee by hand, both click the game's own Trade button. Wuber only reads the window and says what it sees. | Placing items in the trade from code, or pressing Trade from a secure button: not needed, unproven in this client, and every protected action is a risk for the whole addon. |
| 8 | Protected actions | The first release of Eats adds **none**: no new secure frame, no cast, no target macro, no trade accept. The Mage conjures from their own spell book or action bar. | A "Restock" cast on a secure button: kept as a later slice, after a real-client check (section 15). |
| 9 | What the menu offers | Only what is true: stacks the Mage holds in their bags right now ("Ready now"), and ranks the Mage's own spell book really has ("Made to order"). The headline of a menu row is the game's own item name. | A fixed menu from a table of spell ranks: nobody has proven which ranks exist in WoW Forever, and a level 60 Mage may not have the rank 7 quest or tome. |
| 10 | The price | One delivery fee per order, set by the Mage, 50 silver unless they change it, plus the tip steps Wuber already has. It is advice: the rider types it. | A price per stack or by level band (the ideas pack): more to read, more to translate, and it loses the joke. |
| 11 | On or off | The Eats tab is on for everyone once the feature ships; one setting hides it. Delivering is off until a Mage signs up. During the build everything sits behind one switch in code that is off, so every pull request merges dark. | Off by default for riders: nobody would find it. |
| 12 | Ratings and counts | A delivery counts once, only after the trade completed with the right player; one rating per completed order. A Mage's count is their own tally and is worded as such. | A shared rating score on the beacon: it is self-reported, so it would be a number anyone can fake. |
| 13 | When the Mage cannot reach the rider | The Mage decides: try again (the order stays open and the rider sees "Still on the way"), hand the order over to another Mage, or cancel. Section 11a. | Asking the rider to come out, come over, meet halfway or step outside: breaks the first principle. Ending the order by itself at once: a short blip (a loading screen, a fight) would cost the rider their order. |

Calls 1, 5, 6, 7, 10, 11 and 13 are what a player notices; they are the ones on the decision card. Section 0 is not a call: it is the maintainer's rule.

## 3. What the game allows (the fence everything stays inside)

- Casting, targeting and accepting a trade can never be automated. They happen only on the player's own real click or key press.
- Wuber never puts gold in a trade (`C_TradeInfo.SetTradeMoney` is forbidden) and never claims that one click pays.
- Nothing in `tools/forbidden.lua` is called. Eats needs none of it: no combat log, no mail, no community invite.
- No `SendChatMessage` from addon code. Eats speaks only in addon messages, each at most 250 bytes, through the one throttled outbox (`Net.Transport`).
- Only the sender the game reports for a message is believed. A name inside a payload is never used; Eats messages carry no names at all.
- New files mean one full game restart for players; the release notes say so.

## 4. The rider's flow

1. **Open the page.** Tab bar: Ride, Eats, Trips, Drive. The Eats page shows the map panel on top (the same panel as Ride home) with a pin for each delivering Mage on the rider's map, and under it the list of Mages: name, zone and "about" distance, fee, a green **Ready now** pill with what they hold, or **Made to order** when they would conjure first.
2. **Pick a Mage.** The nearest Mage with ready stock is first. A favourite Mage ("Your usual") is pinned above, reusing `Net.Favourites`.
3. **The order sheet** (the Confirm sheet's pattern): the water list and the food list for this Mage, each row a real item with its game name, what it restores and from which level it can be drunk; rows the rider is too low for are greyed with the reason. A stepper per row, in stacks of 20, six stacks in all at most (the trade window has six slots). The best water the rider can drink is preselected, one stack.
4. **Where.** There is no choice to make: the Mage always comes to the rider (section 0). One plain line above the Order button: "<Mage> comes to you. Your spot on the map is shared with them until this order ends. It is not saved." Pressing Order is the consent; it is per order and never comes from a saved setting. There is no pick-up, meeting point or "I'll come to you" option.
5. **Order.** A normal button (an addon message needs no hardware click). The page becomes the tracker.
6. **The tracker** (the Ride screen's pattern): "Waiting for <Mage> to answer", then "Conjuring your order" (made to order only), "On the way", "Here". The map shows the rider's dot and the Mage's courier icon moving as the Mage's position updates arrive. An "about N min" line. A Cancel button until the trade opens. The rider never needs to move: they can carry on playing and the Mage follows their live spot. If the Mage is trying again after a blocked run (section 11a) the tracker says "Still on the way"; if the Mage hands the order over, it says "<Mage> passed your order to <other Mage>" and starts again at "On the way" or "Conjuring".
7. **The hand-over.** When a trade opens with the order's Mage, the pay strip under the trade window (the `UI.Rider.Pay` strip) lists what Wuber sees in the window against the order, and says "Type 50s in the money box" (fee plus the chosen tip). If the trade partner is anyone else, the stranger warning Wuber already has shows instead.
8. **Done.** When the game says the trade completed: the Done screen with one to five stars, "Order again", and "Save as my usual". If the rider's own client did not see a completed trade with that Mage, there is no rating to give.
9. **Sorry.** No answer in 45 seconds, a decline (with its reason), a cancel by the Mage (with its reason), the Mage going silent for 150 seconds, or 20 minutes in all: the Sorry screen, with the next Mage offered. The Sorry screen never suggests going to a Mage.

## 5. The Mage's flow

1. **Sign up.** A Mage sees **Order | Deliver** at the top of the Eats page. Deliver, the first time, is one sheet: what it is in three lines, the fee (50s, editable), how far they deliver (this zone, this continent, anywhere; this continent unless changed), and the button "Sign up as a delivery driver". Only a character whose class is Mage sees Deliver at all.
2. **The console.** A big Open / Closed switch (the Drive console's pattern), a stock gauge for water and for food (the look of the shard gauge in `UI.Driver.Draw`), today's deliveries and silver, the fee. Open with empty bags is allowed when the spell book has a conjure rank; the Mage then shows as "Made to order".
3. **Stock.** Wuber counts the conjured stacks in the Mage's bags whenever the bags change, never from saved data (conjured items vanish after 15 minutes logged out). The Mage conjures the way they always do. When stock is low the console says so; it does not cast.
4. **An order arrives.** An offer card (the look of the crew offer card): who, their zone and about how far, what they want, the fee, and Accept / Decline. No spot yet. Ready stock for the order is set aside in memory at once so a second rider cannot order the same stacks. Unanswered for 45 seconds, it declines itself as "busy". At most three orders wait; more are declined as "busy".
5. **Accept.** If the order needs stacks the Mage does not hold, the console lists what to conjure and ticks rows off as the bags fill. The rider is told "Conjuring".
6. **The run.** The console's map panel shows the rider's pin (once the rider's client sends it, after the accept), a dotted route line and "about" distance when both are on one map, or the zone's name and the flight estimate Wuber already has when they are not. The rider's pin moves if the rider moves; the Mage follows it.
7. **Arrive.** The Mage targets the rider the usual way (a click on the player) and opens a trade the usual way, or presses the console's **Open trade** button, which calls the same guarded `InitiateTrade` wrapper the Warlock's payment already uses, and only when the target is the order's rider.
8. **Hand over.** The Mage drags or right-clicks the stacks into the trade. The console ticks each ordered row as it appears in the window and shows the money the rider has typed against the fee. Both click Trade.
9. **Can't reach the rider.** If the run is blocked (section 11a), or the Mage presses "Can't reach" on the console, a sheet offers three buttons: **Try again** (keep the order; the console says what is in the way), **Hand over** (only when another open Mage has the stock; the rider's client sends the order on, section 7), and **Cancel** (with the reason the rider will see). There is no button that asks the rider to come.
10. **Finish.** On "Trade complete" the order closes, the stock gauge drops by what the bags lost, the delivery is counted once, and the summary line shows the silver. The next waiting order comes up.
11. **Going offline.** Closing, logging out, dying, being away, or entering an instance or battleground pauses delivering and tells waiting riders (decline reason "closed").

## 6. What the page looks like

Everything is built from the kit that exists; no new art is needed for the first release.

| Screen | Built from | Notes |
|---|---|---|
| Eats home (rider) | `UI.Rider.Home` list and cards, `UI.Rider.HomeMap` panel | Courier pins use a new small glyph, never the driver's summon glyph. Unfolded: map in the side pane, like Ride. |
| Order sheet | `UI.Rider.Confirm` sheet, `Theme.Forms` steppers | Two lists (water, food), the "comes to you" consent line, total stacks, Order. No where choice: every order is delivered. |
| Tracker | `UI.Rider.Ride`, `UI.Map.Route` dotted line | Stages as a row of dots; the courier icon on the map. |
| Pay strip | `UI.Rider.Pay` | A checklist of items seen, then the amount to type. |
| Done and Sorry | `UI.Rider.Done` | Stars, Order again, Save as my usual. |
| Phone pill | `UI.Phone` | The pill that shows a ride under way shows an order under way; a click opens the tracker. |
| Sign up (Mage) | `UI.Driver.Wizard` sheet pattern | One sheet, not a wizard. |
| Console (Mage) | `UI.Driver.Console` pattern, the gauge of `UI.Driver.Draw` | Open / Closed, two gauges, fee, today. |
| Can't reach (Mage) | The Confirm sheet's pattern | What is in the way, then Try again / Hand over / Cancel (section 11a). |
| Offer card, the run, hand-over | The crew offer card look, `UI.Rider.HomeMap` panel, console rows | One delivery at a time on screen; the queue is a count. |
| Settings | `UI.Settings.Rows` | "Show Wuber Eats" (on), "Sound for a new order" (on), and for Mages the fee and how far. |

Two notes for the 2.6.0 look overhaul, which runs beside this work: the world map background and the arcane tether are being removed, so Eats uses neither (the route is the plain dotted line), and the Eats screens are drawn after the overhaul's kit changes, not before.

The tab bar gets a fourth tab. Four tabs of 90 wide must fit the tab words in all nine languages; that is checked offline by the per-language layout check and is one of the day-one real-client looks.

### The jokes (kept honest)

- The courier icon on the rider's tracker is a little bicycle. Between two real position updates it wobbles along a detour that the rider's own client makes up; at each update it is where the Mage really is. The Mage's real position is never bent.
- The arrival line is the real estimate, labelled "about" like every estimate in Wuber, with a rotating second line under it: "Estimates are a courier tradition. So is being late."
- "Your order is on its way" has its own screen state with the bicycle.
- The fee line on the order sheet: "Delivery 50s. A Warlock gets 2g to stand still."
- A Mage ordering water: "Ordering water as a Mage. We won't tell Dalaran."
- Jokes are screen text and toasts only. Nothing is said in chat by the addon.

## 7. How it talks

Wire format: Wuber's own codec, `W.Encode(kind, ...)`, which writes `KIND~PROTO~field~field`. Both new kinds are registered with `W.NetKind`, so a client older than 2.6.0 does not know them and drops them unread.

### E: the courier's beacon

Heard over the hidden channel, and by whisper as the answer to a rider's ping, on exactly the paths and timers the driver beacon D uses: every 60 seconds give or take 10, a change at most once per 5 seconds, a courier unheard for 150 seconds drops off the list. A stock change is a change; position alone is not.

| Field | Meaning |
|---|---|
| 1 | state: `o` open, `b` busy with an order, `p` paused |
| 2 | delivery fee in copper |
| 3, 4, 5 | the Mage's map id and position in thousandths (the Mage chose to be online) |
| 6 | ready stock: up to four `item:stacks` pairs, best first |
| 7, 8 | the water ranks and food ranks the spell book has, as one number each |
| 9 | orders waiting |
| 10 | deliveries done (the Mage's own tally) |
| 11 | version |

Largest possible: 78 bytes. Typical: `E~1~o~5000~1453~482~615~8079:6,22895:2~127~127~0~12~2.6.0` (57 bytes).

### O: one order

By whisper only, between the rider and the one Mage. Field 1 is the order id (made like a ride id), field 2 the verb.

| Verb | From | Fields after the verb | Largest | Rule |
|---|---|---|---|---|
| `o` order | rider | items (up to three `item:stacks`, six stacks in all), the rider's map id, the fee the rider saw, tip per cent, version. Every order is a delivery to the rider (section 0): there is no pick-up field. | 56 | once; once more after 8 s without an answer |
| `a` accept | Mage | about how long in seconds, the fee, 1 if conjuring comes first | 26 | once |
| `n` decline | Mage | reason: busy, stock, far, closed, limit | 18 | once |
| `q` place in the queue | Mage | place, about how long | 19 | on change |
| `w` where the rider is | rider | map id, x, y in thousandths | 27 | only after `a`, only for a delivery; at most one per 15 s, only after moving, at most 40 per order |
| `m` the Mage's progress | Mage | stage (`k` conjuring, `r` on the way, `y` trying again after a blocked run, `h` here), map id, x, y, about how long | 34 | on a stage change at once; position at most one per 15 s, at most 40 per order |
| `c` cancel | either | reason (from the Mage also: `z` another zone or too far, `i` the rider is in an instance, `f` combat, `x` the rider went offline, `u` no route; `h` handed over) | 19 | once |
| `d` delivered | Mage | items handed over, as a count | 16 | once, after the Mage's own trade completed |
| `t` rating | rider | stars 1 to 5 | 14 | once, only after the rider's own trade completed |

Every example is far under 250 bytes; the longest message Eats can build is the 78-byte beacon.

**Handing an order over.** The Mage presses Hand over; their client sends `c` with reason `h`. Payloads carry no names, so the Mage does not name the next Mage: the rider's client sends the same order (a new order id, the same items, fee and consent) to the nearest open Mage on its own list who has the stock and is not the one who passed it, and tells the rider who has it. The spot goes to the new Mage only after their `a`, as for any order. If no such Mage is on the list, Hand over is not offered. The rider can cancel at any point; nothing asks them to move.

### Trust

- An `o` is taken from any sender that passes the limits in section 11. Every other verb is believed only when the sender the game reports is the other party of that order id; anything else is dropped and counted.
- Numbers are read with `W.Int` and clamped; an item id that is not in Wuber's list of conjured water and food is dropped, so the order sheet can only ever name conjured food and water.
- The fee in `a` must be the fee in the order (or lower), in the way `W.PriceOk` protects a ride's price.
- All of it goes through the one outbox and inherits its burst, rate and queue caps. Position updates are queued so that a newer one replaces an older one still waiting (as the portal tracker's G does), and they are the first thing dropped under load.
- `docs/POLITE-SENDING.md` gets a row for every limit above, in the same pull request as the code, and its test reads them.

## 8. The hand-over, step by step

| Step | Who | How | Wuber's part |
|---|---|---|---|
| Reach the rider | Mage | travels to the rider's live spot; the rider stays where they are and can keep playing | shows the Mage the rider's pin, the route and "about" distance; shows the rider the courier coming |
| Open the trade | either | right-click the player and Trade, or the Mage's Open trade button | the button calls the existing guarded wrapper, only for the order's rider, never in combat, and falls back to "trade them yourself" where the client refuses |
| Put the stacks in | Mage | drag or right-click from the bags | reads the window, ticks ordered rows, warns on a wrong or missing item |
| Type the fee | rider | the game's own money box | shows the amount to type; never touches the box |
| Accept | both | the game's Trade button | nothing |
| Proof | the game | "Trade complete" | closes the order, counts it once, opens the rating |

What each side is told is only what its own client saw: the Mage's console never says "paid" unless the money was in the window when the trade completed, and the rider's strip never says "all there" unless the items were. A trade that completes with less than the order is shown as it was ("1 of 2 stacks"), and nobody is blocked or reported by the addon; the Mage can choose not to deliver to that player again (a local list, nothing sent).

## 9. Where the rider is: how it is known, shared and forgotten

- **Known:** `W.MyPosition()` (the map id and a 0 to 1 position the game gives), the same call the Ride map uses. Inside an instance the game gives no position and a Mage cannot trade across the portal, so the Order button is off there with the plain reason "Mages can't reach you inside an instance"; it comes back by itself when the game gives a position again. The page never tells the rider where to go. Battlegrounds: Eats is paused. If the rider enters an instance during an order, section 11a applies.
- **Shared:** only for an order the rider placed (placing it is the consent, section 4); only after the Mage accepted; only to that Mage, by whisper; rounded to thousandths of the map; refreshed at most every 15 seconds and only after moving.
- **Stopped:** the moment the order is delivered, cancelled, declined or timed out, and on logout. A late `w` for a closed order is never sent, and the Mage's client drops any it gets.
- **Forgotten:** the spot lives in memory inside the order and is wiped with it. It is never written to saved data on either side, never shown to anyone but that Mage, never passed on, and never put in a record of past orders (a record keeps the zone's name at most). After a `/reload` in the middle of an order the order is restored from saved data without a spot, and the rider's client sends a fresh one from the live game.
- **Before the accept** a Mage learns only the zone (the map id), which is what they need to decide.
- A test holds each of these lines (section 14), including one that searches the saved variables for coordinates after a full order.

## 10. Honest menus: what a Mage can really make

- **Ready now** comes from the bags: for each conjured water and food item, `GetItemCount` (the call that already counts soul shards), re-read on `BAG_UPDATE_DELAYED` and at login. Whole stacks of 20 are advertised. Stacks set aside for accepted orders are subtracted.
- **Made to order** comes from the spell book: the ranks of Conjure Water and Conjure Food this character really has. If the client cannot answer that question (section 15), a Mage offers ready stock only.
- **The names** on the menu are the game's own item names from `GetItemInfo`, so they are right in all nine languages without a translation, and so are the level a drink needs and its icon. A flavour tag sits beside the name ("still", "sparkling", "the house special"), never instead of it.
- **Different kinds of water:** every water the Mage has or can make is its own row (Conjured Water, Fresh, Purified, Spring, Mineral, Sparkling, Crystal, and the two later ones if this client has them), each with what it restores. The rider's best is preselected; a rider may pick a lesser water on purpose.
- **Never promised:** a "Well Fed" buff (conjured food only restores), mana gems (soulbound, cannot be traded), a refreshment table (unproven in this client; a later idea), pet food beyond "counts as bread".
- **The list of items** (ids and ranks) is one table in a new `Core` file. Before it ships, a Lab check asks the real game for each id; a row the game does not know is taken out, not guessed.
- A reminder on the Mage's console: conjured items vanish after 15 minutes logged out, so stock is counted again at every login.

## 11. Limits against abuse

| Abuse | Rule | Where |
|---|---|---|
| Order spam | One live order per rider. 30 s after a cancel before the next. At most 4 orders in 10 minutes. | rider's client; the Mage's client also accepts at most one `o` per sender per 30 s and drops the rest unanswered |
| Flooding one Mage | At most 3 orders wait; the rest are declined "busy". An offer unanswered for 45 s declines itself. | Mage's client |
| Fake orders (a forged name) | Not possible: the sender is the one the game reports; payloads carry no names. | `Net.Inbox` trust checks |
| Orders from far away | The Mage's range setting declines "far" by itself; the offer card shows the zone before accepting. | Mage's client |
| Cancelling over and over | Three cancels by a rider in 30 minutes: 10 minutes before the next order. The Mage's client keeps its own count per sender and declines "limit". | both |
| No-show | Three minutes at the rider's spot without a trade: the Mage gets the Can't reach sheet (section 11a) and decides. Counted locally. The rider is never asked to come. | Mage's client |
| Taking the water, typing no silver | The trade is the players' own; the console shows the money before the Mage clicks Trade. "Don't deliver to this player again" is a local list. | Mage's client |
| A fake Mage collecting spots | The spot goes only after an accept, to one Mage, for one order, and stops with it (section 9). The rider can cancel at any time before the trade, which stops the spot at once. | rider's client |
| Fake counts and ratings | A delivery counts once per order id after a completed trade with the right player; one rating per completed order; the beacon's count is worded as the Mage's own tally. | both |
| Position chatter | 15 s gaps, 40 per order, newest replaces waiting, dropped first under load. | `Net.Transport` |
| Several windows of one player | Counts and cooldowns are saved, so a `/reload` does not reset them. Nothing in Eats acts by itself, so nothing fires once per window. | saved data |

## 11a. Red team: the Mage cannot reach the rider

The first principle holds in every row: **the Mage decides** whether to try again, hand the order over to another Mage, or cancel. Wuber never asks, tells or advises the rider to come to the Mage, meet halfway, step outside or walk anywhere, and no text on either side says so. Whatever the Mage picks, the order's 20-minute limit still ends it, and the rider can cancel at any time before the trade.

| Case | What Wuber sees | What the Mage is offered | What the rider sees |
|---|---|---|---|
| Another zone or continent, or out of the Mage's range | The rider's `w` map id is on another continent, or the flight estimate passes the Mage's range | Try again (travel on; the "about" time grows), Hand over to a closer Mage, Cancel (`z`) | "On the way" with the longer time; "<Mage> passed your order to <Mage>"; or Sorry with "too far for this Mage" and the next Mage offered. Never "come closer". |
| The rider is in an instance (dungeon, raid) | The rider's client has no position, so no `w` comes; the Mage's console shows "the rider is inside an instance" | Try again (wait outside; the order stays open and the rider's spot comes back when the game gives one), Hand over, Cancel (`i`) | "Still on the way: your Mage waits until they can reach you". Never "step outside to meet your Mage". |
| Battleground | Eats pauses on the rider's side | Try again, Cancel (`i`) | As for an instance. |
| Combat (either side) | `PLAYER_REGEN_DISABLED` on the Mage; on the rider's side only the trade that will not open | Try again (the console waits for the fight to end), Hand over, Cancel (`f`) | "Still on the way". |
| The rider is offline | No `w`, no answer for 150 seconds, the whisper check fails | Try again (keep the order until the 20-minute limit; the rider's client restores it at login and sends a fresh spot), Cancel (`x`) | On login: the restored tracker. |
| The Mage is offline, dead or away | The rider hears nothing for 150 seconds | Nothing to decide: the Mage cannot answer, so the rider's client ends the order as silence | Sorry, with the next Mage offered. Never "go to the Mage's last pin". |
| No route (another faction's city, deep water, a layer or phase where they cannot see each other, a flight path down) | The Mage presses Can't reach, or the target cannot be found at the spot | Try again (another way; for a layer the sheet offers "Invite to group", the invite needs no click), Hand over, Cancel (`u`) | "Still on the way", or the hand-over line, or Sorry. |
| The rider keeps moving | The spot changes at every `w` | Nothing new: the Mage follows the pin; after 20 minutes the order ends | "On the way". The rider is not asked to stand still or come back. |

Each row is a two-window test in `tests/eats/` (section 14), and each ends either with the hand-over at the rider's spot or with the order ended by the Mage's choice or a limit; none ends with the rider moved.

## 12. Settings and saved data

- `Show Wuber Eats`: on. Off hides the tab and stops listening to E (O for a live order still finishes).
- `Sound for a new order`: on (Mage), using a sound Wuber already ships.
- Mage: signed up or not, fee, how far. Per character.
- Saved: those settings; a Mage's tallies; the rider's "usual" Mage; the local do-not-deliver list; cancel and order counters with their times; a live order's id, Mage, items and stage (so a `/reload` restores it). Never saved: any position, any stock count.
- The whole feature sits behind one switch in code while it is built, the way the language gate worked: off means no tab, no kinds registered, nothing sent.

## 13. Texts

- Every text goes through `W.L`, `W.LC` or `W.Lf` from the first pull request; the key is the English text; all nine language files get every key in the pull request that adds it (the locale tests fail otherwise).
- Item names are the game's, so they need no keys.
- All wording players see needs the maintainer's yes (`needs-author`). The first text pull request carries the full list as a table: about 70 lines of interface text and about 25 joke lines, short plain British English, every control with a tooltip.
- No text is shortened to fit; frames grow with the words, under the fit rule that 2.6.0 brings.

## 14. Tests in the fake game (written first, failing first)

New folder `tests/eats/`. The fake game learns three things first, in a pull request of their own: conjured items in bags with counts and `BAG_UPDATE_DELAYED`; items in the trade window (`GetTradePlayerItemInfo` and `GetTradeTargetItemInfo` return nothing today); a second player's position on a map.

- **Menu:** the best water for a level; a row the rider is too low for cannot be ordered; six stacks at most; stock set aside cannot be ordered twice; an unknown item id is dropped.
- **Beacon:** size never above 250 with the worst stock; a courier is never in `W.drivers`; a stock change sends inside the 5 s gap rule; a silent courier expires.
- **Order, two windows end to end:** order, accept, where, on the way, here, trade, complete, rating; the same with a decline, a cancel by each side, no answer, silence, a `/reload` on each side in the middle.
- **Trust:** every verb from a third player is ignored; a rating without a completed trade is ignored; a second rating is ignored; a fee raised in the accept is refused.
- **Privacy:** no `w` before an accept; none after the order ends; the saved variables hold no coordinates after a full order; the order restored after a reload has no spot until the live game gives one.
- **Limits:** each row of section 11 has a test that sends one more than allowed.
- **First principle (section 0):** an `o` carries no pick-up field and an old-style pick-up flag is dropped; neither side has a state in which the rider travels; every row of section 11a ends with a hand-over at the rider's spot or with the order ended by the Mage's choice or a limit; Hand over sends the order to another Mage and never to the rider; a text check fails on any Eats key that asks the rider to come, collect, pick up, meet or step outside.
- **Rules:** the harness already raises on a forbidden call and on a protected call outside a click; a test walks the whole flow and fails on any. A test proves the money box is never written.
- **Screens:** each new screen is in the layout check (folded and unfolded, nine languages), each new button has a probe that reads the screen, and clicks go through the topmost frame.
- **Promises** for the hunt: "an order always ends", "a rider can always cancel before the trade", "a spot is never saved", "a Mage never sees a spot they were not sent", "the rider is never asked to go to the Mage".

## 15. What the fake game cannot prove (real-client checks)

Each line is paired with how it is checked. Most are read by the Lab's Auto check with no hands; four need a second account for five minutes.

| # | Unknown | How it is settled |
|---|---|---|
| 1 | Which conjure ranks and items exist in WoW Forever (the later water and food ranks, the table) | Auto check: `GetItemInfo` for every id in the table; on a Mage, the spell book's conjure ranks. No hands. |
| 2 | Whether the client answers "does this character know this spell rank" for an addon | Auto check on a Mage. If not: ready stock only. |
| 3 | `GetItemCount` on conjured stacks, and `BAG_UPDATE_DELAYED` after a conjure | Passive check while the maintainer conjures once on a Mage. (The same call is proven for soul shards.) |
| 4 | What the trade window calls return for a stack (name, count) on both sides, and the order of trade events with items | The flight recorder during one real hand-over; the recording becomes the fake game's fixture. Needs two accounts. |
| 5 | `InitiateTrade` from a button click on a targeted stranger (today it runs for a grouped rider) | One press in the same session. A refusal is already handled by the wrapper. |
| 6 | Addon whispers between two players who are not grouped and have never spoken, at this rate | The same session; the outbox's "can this player be whispered" check already guards it. |
| 7 | Two players on one map: are the two clients' map ids and positions comparable; how far apart is trade range in map thousandths | The same session: both stand at a mailbox, then ten paces apart. |
| 8 | Layers or phases: can two players in one city fail to see each other | Asked of the game by watching whether the target can be found; if it can happen, the Mage's Can't reach sheet offers "Invite to group" (the invite call needs no click). |
| 9 | Four tabs in the tab bar in nine languages, and every new screen's real fonts | Auto check and Photo tour, no hands; then offline for later changes. |
| 10 | The courier icon's motion and the tracker at real frame rates | Photo tour and a look. |
| 11 | That a full order raises no blocked-action popup | The taint log switched on for the session. |

Never to be automated, whatever the checks say: casting, targeting, accepting a trade, typing money.

## 16. Ideas taken from the ideas pack, and ideas dropped

| Idea (file) | Verdict | Why |
|---|---|---|
| Standing stock, "Hot-Bag Pantry", with ready-now sorting (00, 02 flow B) | **Taken**, as "Ready now" | It removes the wait on the doorstep and makes the bags a little game. |
| Cook-to-order as the fallback (02 flow A) | **Taken**, as "Made to order" | A Mage with empty bags can still work; honest because it reads the spell book. |
| Catering table and the Soulwell joke (02 flow C) | **Dropped for now** | The table spell is unproven in this client, it needs a group slot and two clickers, and it is a second feature. |
| Stock held back for an accepted order (02) | **Taken** | Stops two riders ordering the last stack. |
| Never keep stock in saved data; count the bags (00 fact 2) | **Taken** | Conjured items vanish while logged out. |
| Six stacks per trade (00 fact 2) | **Taken** | The trade window's own limit. |
| Drinkable five levels before the Mage's rank is learned; no "Well Fed"; bread only for pets (00 fact 3) | **Taken**, but read from the game | The level a drink needs comes from `GetItemInfo`, not from a typed table. |
| Mana gems off the menu (00 fact 4) | **Taken** | Soulbound. |
| Per-order, opt-in pin; never saved; stops on cancel (00 fact 5, 04 red team 8) | **Taken and tightened** | The pin goes after the accept, not in the order. It is no longer optional: a delivery needs it (section 0, call 6). |
| "I'll come to you", "I'll pick up", the 10-second pickup and the `pickup` flag on `O` (00 option 1; 02 flow B steps 3 and 5, "Where Flow B works", screens, wire tables) | **Dropped** | The first principle: the rider never goes to the Mage. |
| "Step outside to meet your Mage" and "Pick another courier from the list" (04 error lines) | **Dropped** | The rider is never sent anywhere; when the Mage cannot reach them the Mage decides (section 11a). |
| Reuse the one channel and outbox (00 question 5) | **Taken** | One budget for everything Wuber sends. |
| The wire tables (02) | **Dropped** | They use a format Wuber does not have (fields split by bars with the version first; the codec writes `E~1~...`), reuse the ride letters A, N, S, C, T and P, put a free-text note and the pin in the order, and their example item ids belong to a later expansion. Section 7 replaces them. |
| The Order button on a secure overlay with a fallback whisper (02) | **Dropped** | An addon message needs no hardware click, and Eats never whispers visible text. |
| Target, open trade and press Trade from the big secure button (02) | **Dropped** | Eats adds no protected action in its first release. |
| Never place items in the trade from code (00 question 3) | **Taken** | Same answer as the pack. |
| One live order, cancel cooldown, same-continent rule, counts once per order after the trade (00 question 6) | **Taken** | Section 11; the continent rule became the Mage's own range setting. |
| Browsing on for riders, delivering off until a Mage opens (00 question 2) | **Taken** | Call 11. |
| Flavour names as the headline with an honest note under them (03) | **Turned round** | The game's item name is the headline and the flavour is a tag beside it: what the rider orders must be the words they then see in the trade window, and the game translates item names for free. |
| The water ladder and "water sommelier" (03) | **Taken** | It is the "different kinds of water" the maintainer asked for; every water is its own row. |
| Twenty-two flavour entries, the specials board by zone, weather, raid night and holidays (03) | **Mostly dropped** | A few tags are kept (still, sparkling, mineral, the house special). Clock and calendar logic and 22 jokes in nine languages are a lot of text to approve for a first release. |
| Tips by level band (03) | **Dropped** | One fee, 50s, and the tip steps that exist. |
| The 102 voice lines (04) | **Some taken, as screen text** | "Chat lines" cannot be sent by the addon. The best jokes go on screens and toasts; all wording waits for the maintainer's yes. |
| Chef titles for Mages, customer titles (04) | **Later** | A nice ladder once deliveries exist to count; it copies the driver rank pattern. |
| Effects from sheets already shipped (04) | **Partly** | The wisp sparkle and the hourglass, yes. The arcane tether, no: 2.6.0 removes it. |
| Sounds Wuber already has (04) | **Taken** | The coin sound stays out until heard in the real client. |
| The red team's ten scenarios (04) | **Taken**, plus one | All ten are rows of section 11 or are already covered by existing rules. Added: the Mage who cannot reach the rider (section 11a). |
| The eight unverified facts and four client questions (00) | **Taken** | They are rows of section 15, with a check for each instead of a question for the maintainer. |
