# Wuber Eats — Voice Pack & Red-Team Abuse Analysis

> **Status:** Design & copy proposal (all player-facing strings require the maintainer's approval via `needs-author` and must go through `W.L` for all nine languages before shipping).
> **Tone:** Warm, cheeky, family-friendly, plain British English. Kind to every player, never insulting, no real names, no one-click payment claims. Every voice line below is at most 120 characters (checked by `check-text.py`).

---

## Part (a): The Voice Pack

### 1. Chat Lines (40)

#### Orders (10)
- `VOICE:` "Fresh conjured water on the way — still sparkling from the Ley Lines."
- `VOICE:` "Order up! One stack of biscuits, zero washing up."
- `VOICE:` "Your Mage is Blinking over now. Mind the frostbite."
- `VOICE:` "Bread and water incoming. Fine dining, Azeroth style."
- `VOICE:` "Conjuring your snacks as fast as my mana bar allows."
- `VOICE:` "Hot muffins, cold water, lukewarm jogging speed. On my way!"
- `VOICE:` "Order accepted! I'll be there before your food buff drops."
- `VOICE:` "Two stacks of mana strudel, coming right up. Hold your pulls!"
- `VOICE:` "Your courier is on foot — portals don't go to your doorstep."
- `VOICE:` "Snacking emergency noted. Dispatching your nearest Arcane baker."

#### Deliveries (10)
- `VOICE:` "Delivery at your feet! Open trade whenever you're ready."
- `VOICE:` "Fresh out of the Arcane oven. Enjoy before it vanishes at logout!"
- `VOICE:` "Hand-delivered by a qualified Mage. No Warlocks were harmed."
- `VOICE:` "Here's your refreshment! Please pop the tip in trade yourself."
- `VOICE:` "Biscuits landed safely. May your mana bar stay forever blue."
- `VOICE:` "Delivered! Eat up — conjured crumbs vanish in 15 minutes anyway."
- `VOICE:` "Water's here! Drink responsibly between boss pulls."
- `VOICE:` "Your order has arrived. Five-star service, fifty-silver legs."
- `VOICE:` "Fresh stack in hand. Best served before the tank pulls early."
- `VOICE:` "Doorstep drop complete! Remember to hydrate, adventurer."

#### Running Out / Low Stock (7)
- `VOICE:` "Out of biscuits! Give me five seconds to conjure a fresh batch."
- `VOICE:` "Mana bar's empty — drinking my own stock, back in a tick."
- `VOICE:` "Oven's cooling down. Next batch of water is almost ready!"
- `VOICE:` "Bags are full of arcane crumbs. Clearing a slot for your order."
- `VOICE:` "Last stack just went out! Conjuring more right now."
- `VOICE:` "Short on water — even Mages run dry after a busy raid night."
- `VOICE:` "Kitchen's briefly closed while I Evocate. Won't be a moment!"

#### Tips (7)
- `VOICE:` "Fifty silver for a jog across town — beats begging in trade chat!"
- `VOICE:` "Lovely tip, thank you! That pays for half a rune of teleportation."
- `VOICE:` "Warlocks get two gold to stand still; I'll gladly take your silver!"
- `VOICE:` "Cheers for the tip! Straight into the reagent fund."
- `VOICE:` "Much obliged! Every copper helps keep the mana table warm."
- `VOICE:` "Generous tip! Next time I'll throw in an extra napkin."
- `VOICE:` "Thanks for the silver — my Blink boots were wearing thin."

#### Ratings (6)
- `VOICE:` "Five stars! Crisp water, warm bread, zero Frost Nova accidents."
- `VOICE:` "Thanks for the rating! Always happy to keep Azeroth fed."
- `VOICE:` "Top marks! Tell your healer I deliver mana on demand."
- `VOICE:` "Appreciate the kind review — see you on the next raid night!"
- `VOICE:` "Rated and appreciated! My apron's practically glowing."
- `VOICE:` "Cheers for the stars! Still faster than walking to the innkeeper."

---

### 2. Toast Texts (15)

- `VOICE:` "Wuber Eats: New snack order nearby!"
- `VOICE:` "Wuber Eats: Your Mage is on the way."
- `VOICE:` "Wuber Eats: Courier arrived — open trade to collect."
- `VOICE:` "Wuber Eats: Order delivered! Rate your Mage?"
- `VOICE:` "Wuber Eats: Mage is conjuring a fresh batch."
- `VOICE:` "Wuber Eats: Order cancelled — no hard feelings."
- `VOICE:` "Wuber Eats: You're now online as a delivery Mage."
- `VOICE:` "Wuber Eats: Kitchen closed. You're offline."
- `VOICE:` "Wuber Eats: Low stock! Conjure more snacks."
- `VOICE:` "Wuber Eats: Customer shared their map pin."
- `VOICE:` "Wuber Eats: Order timed out — try again any time."
- `VOICE:` "Wuber Eats: Tip received in trade. Cheers!"
- `VOICE:` "Wuber Eats: New chef title unlocked!"
- `VOICE:` "Wuber Eats: Regular customer ordering again!"
- `VOICE:` "Wuber Eats: Another Mage picked up that order."

---

### 3. Mage "Chef" Titles (10 — Rising with Deliveries Served)

| Tier | Deliveries | Title |
|---:|---:|---|
| 1 | 1 | `VOICE:` "Apprentice Water-Carrier" |
| 2 | 5 | `VOICE:` "Biscuit Runner" |
| 3 | 15 | `VOICE:` "Ley-Line Line Cook" |
| 4 | 30 | `VOICE:` "Blink-Speed Barista" |
| 5 | 50 | `VOICE:` "Arcane Sous-Chef" |
| 6 | 100 | `VOICE:` "Master of the Mana Table" |
| 7 | 200 | `VOICE:` "Head Pastry Conjurer" |
| 8 | 350 | `VOICE:` "Grand Sommelier of Spring Water" |
| 9 | 500 | `VOICE:` "Kirin Tor Executive Chef" |
| 10 | 1000 | `VOICE:` "Archmage of Five-Star Snacks" |

---

### 4. Customer Titles (10 — Rising with Orders Completed)

| Tier | Orders | Title |
|---:|---:|---|
| 1 | 1 | `VOICE:` "Peckish Traveller" |
| 2 | 5 | `VOICE:` "Snack Enthusiast" |
| 3 | 15 | `VOICE:` "Biscuit Regular" |
| 4 | 30 | `VOICE:` "Hydration Champion" |
| 5 | 50 | `VOICE:` "Mana-Thirsty VIP" |
| 6 | 100 | `VOICE:` "Raid-Night Foodie" |
| 7 | 200 | `VOICE:` "Connoisseur of Conjured Crumbs" |
| 8 | 350 | `VOICE:` "Patron of the Pastry Arts" |
| 9 | 500 | `VOICE:` "Golden Spoon Adventurer" |
| 10 | 1000 | `VOICE:` "Grand Gourmet of Azeroth" |

---

### 5. Error & Empty-State Lines (12)

- `VOICE:` "No Mages delivering nearby right now. Try again in a minute!"
- `VOICE:` "You're in combat — finish the fight before ordering snacks."
- `VOICE:` "Can't deliver inside an instance. Step outside to meet your Mage."
- `VOICE:` "Your bags look full! Free up a slot before trading."
- `VOICE:` "You already have an active order. One snack run at a time!"
- `VOICE:` "Share your map pin so your Mage knows where to jog."
- `VOICE:` "That Mage just went offline. Pick another courier from the list."
- `VOICE:` "No orders yet — conjure a stack and wait for the hungry!"
- `VOICE:` "Too far away for a foot delivery. Try a Mage in your zone."
- `VOICE:` "Trade cancelled — no snacks changed hands."
- `VOICE:` "Slow down! Wait a few seconds before placing another order."
- `VOICE:` "Only Mages can sign up as Wuber Eats couriers."

---

### 6. Seasonal Specials (8)

- **Winter Veil:** `VOICE:` "Winter Veil Special: Frost-chilled water & Gingerbread Conjurations!"
- **Brewfest:** `VOICE:` "Brewfest Special: Pretzels and spring water for the morning after."
- **Hallow's End:** `VOICE:` "Hallow's End Special: Spooky mana strudel — no tricks, just treats."
- **Midsummer Fire Festival:** `VOICE:` "Midsummer Special: Ice-cold water straight from a Frost Mage."
- **Lunar Festival:** `VOICE:` "Lunar Festival Special: Lucky dumplings and moonlit spring water."
- **Noblegarden:** `VOICE:` "Noblegarden Special: Fresh-baked buns — no egg-hunting required."
- **Love is in the Air:** `VOICE:` "Love is in the Air: Sweet biscuits shared with your favourite healer."
- **Harvest Festival:** `VOICE:` "Harvest Special: Warm conjured loaves for long autumn journeys."

---

### 7. Running Jokes

1. **Mage vs Warlock Rivalry**
   - `VOICE:` "Warlocks charge two gold to stand still. I jog across town for 50s!"
   - `VOICE:` "No soul shards needed — just flour, water, and sore boots."
   - `VOICE:` "Warlocks move mountains; Mages move muffins. Both are essential."
2. **"No Ice, I AM the Ice"**
   - `VOICE:` "Asked for no ice? Too late — I'm a Frost Mage, I AM the ice."
   - `VOICE:` "Water's naturally chilled. Perks of specking Frost."
3. **Healthstone Aside**
   - `VOICE:` "Unlike a Healthstone, my biscuits actually taste nice."
   - `VOICE:` "Healthstones are crunchy and green. Have a proper strudel instead."

---

### 8. Five Short Animations / FX Ideas (Using Existing Shipped Sheets)

Every effect below reuses a TGA sheet already shipped in `Wuber/Media/fx/` (see `docs/FX-REPORT.md`), adding zero bytes to the addon:

1. **Order Accepted Sparkle** — `Wuber/Media/fx/wisp_swarm.tga` (`512x256`, 16 frames, `ADD`). Play a brief 1-second burst behind the order card when a Mage accepts, giving a "freshly conjured" feel.
2. **Conjuring / En-Route Timer** — `Wuber/Media/fx/hourglass.tga` (`512x256`, 24 frames, `BLEND`). Show the spinning star-sand hourglass next to the ETA while the Mage is jogging over.
3. **Courier-to-Customer Route Glow** — `Wuber/Media/fx/arcane_tether.tga` (`256x512`, `gold` or `arcane` strip, `ADD`). Draw a soft scrolling ribbon between the Mage's pin and the customer's shared pin on the map.
4. **Delivery Arrived / Trade Ready** — `Wuber/Media/fx/arrival_gold.tga` (existing pre-arcane sheet in `Wuber/Media/fx/`). Flash once on the courier-arrived banner when the Mage enters trade range.
5. **Chef Title Promotion** — `Wuber/Media/fx/title_emblems.tga` (`512x512`, 6 ranks × 10 frames, `BLEND`) or `Wuber/Media/fx/milestone.tga`. Play on the unlock toast when a Mage hits a new Chef tier.

---

### 9. Three In-Game Sound Ideas

1. **New Order Ping** — `W.SOUND.ping` (ID `3175`, verified in `Wuber/Core/Runtime.lua`). Crisp, unmistakable, already wired into `W.Sound("ping")` and respects `W.db.sound`.
2. **Courier Arrived / Ready to Trade** — `W.SOUND.found` (ID `8960`, ready-check chime, verified in `Wuber/Core/Runtime.lua`). Distinct from the raid-warning summon alert (`8959`) so players immediately tell a snack delivery from a summon.
3. **Delivery Complete / Tip Clink** — `SOUNDKIT.LOOT_WINDOW_COIN_SOUND` (ID `120`, coin clink — **UNVERIFIED** in WoW Forever Interface 16001; fallback to `W.SOUND.open` ID `850` bag sound if `120` is silent in-client).

---

## Part (b): The Red Team — 10 Abuse & Spam Scenarios

| # | Abuse / Spam Scenario | How Existing Wuber Promises Cover or Fail to Cover It | Verdict / Rule |
|---|---|---|---|
| 1 | **Order flood:** A player mashes "Order" to spam every online Mage with popups. | Shared outbox caps burst (`NETK.BURST = 4`, `NETK.RATE = 1/s`) and `NETK.PING_GAP = 20s` slows discovery pings, but Eats orders need their own per-customer active-order lock and cooldown so one player cannot fan out 4 orders at once. | `NETK.BURST`, `NETK.RATE` (partial) — **NEW RULE NEEDED** (1 active order per customer + 30s cancel cooldown) |
| 2 | **Fake tip / dine-and-dash:** Customer promises 2g in chat, takes the conjured water in trade, and puts 0g in the gold slot. | Wuber never touches `C_TradeInfo.SetTradeMoney` and never claims one-click payment (`CODE-RULES.md`); both players inspect and click Accept themselves. However, Wuber has no Eats-specific "suggested tip" reminder or repeat-offender mute. | `No SetTradeMoney` / `No one-click payment claims` (covered on trade safety) — **NEW RULE NEEDED** (Mage can block/ignore customer locally; tip is always voluntary) |
| 3 | **Ordering from afar (cross-continent bait):** Customer in Silithus orders from a Mage in Stormwind to waste their time. | Discovery already shares zone/map info for drivers, and `NETK.BOOKED_FOR = 600s` stops repeat pushes, but nothing currently prevents an order across continents or unreachable instances. | **NEW RULE NEEDED** (same-continent / zone-distance warning + reject orders while customer is in an instance) |
| 4 | **Ghost / spoofed order ("order on behalf of someone else"):** Malicious addon sends a payload claiming another player ordered food. | Wuber strictly trusts only the WoW addon-message event sender, never a name inside the payload (`AGENTS.md` / `Net` contract). Spoofed sender names are impossible. | **Existing rule: Trust only the event sender** (covered) |
| 5 | **Whisper spam via Eats:** Attacker triggers automated whispers to strangers who don't use Wuber. | `CODE-RULES.md` forbids `SendChatMessage` from addon code (chat only from a secure macro on a real hardware click), and `docs/POLITE-SENDING.md` caps hidden Q whispers (`NETK.Q_GAP = 45s`, `NETK.Q_CAP = 16/60s`, `NETK.MENTION_CAP = 12/hr`). Eats uses addon messages only. | **Existing rules: No `SendChatMessage` from addon code; `NETK.Q_GAP`, `NETK.Q_CAP`, `NETK.MENTION_CAP`** (covered) |
| 6 | **Trade-window bait-and-switch (item side):** Mage offers 1 water instead of 2 stacks, or swaps in a grey junk item right before Accept. | WoW's native trade window flashes and resets Accept on any slot change; Wuber never auto-accepts trades (hardware click only). Addon can also show the expected item name/count on the order card as a visual check. | **Existing rule: Protected actions only on real hardware click** (covered) |
| 7 | **Trade-window bait-and-switch (gold side):** Customer puts 50s in trade, then swaps to 50c right before clicking Accept. | Same as #6: WoW resets trade confirmation on any gold change, and Wuber never calls `C_TradeInfo.SetTradeMoney` or auto-accepts. | **Existing rules: `No SetTradeMoney`; hardware-click trade accept** (covered) |
| 8 | **Location stalking via map pins:** A fake Mage goes online just to harvest customers' exact coordinates continuously. | Currently Wuber only shares driver locations; sharing a customer's live pin is new. Without a strict scope limit, a malicious courier could track a customer after cancellation. | **NEW RULE NEEDED** (customer opts in per order; pin is only sent to the accepted Mage, stops immediately on delivery/cancel/timeout, and is never persisted to SavedVariables) |
| 9 | **Fake rating / review bombing:** A player spams low ratings or fakes 1,000 deliveries to farm Chef titles. | Addon messages are capped at 250 bytes (`AGENTS.md` addon-message rule; `NETK.MAX_BYTES = 255`) and rate-limited (`NETK.RATE = 1/s`), and `RK.PER_RIDE = 3` caps per-ride messages, but ratings/counters are local unless tied to a verified completed trade event. | **NEW RULE NEEDED** (count a delivery/rating only once per unique order ID after a `TRADE_CLOSED` / item-handover check, and cap 1 rating per completed order) |
| 10 | **Channel / advert spam ("Wuber Eats!" flood):** Couriers spam public chat or the addon channel with menu adverts. | `W.ADVERT_GAP = 900s` (15 min) and `NETK.ADVERT_MAX = 200` bytes cap `[Wuber]` adverts; `NETK.BEACON_EVERY = 60s` + `NETK.BEACON_GAP = 5s` cap channel beacons; `NETK.MAX_QUEUE = 40` caps the shared send queue. Eats beacons must share the exact same outbox and gaps. | **Existing rules: `W.ADVERT_GAP`, `NETK.ADVERT_MAX`, `NETK.BEACON_EVERY`, `NETK.BEACON_GAP`, `NETK.MAX_QUEUE`** (covered if Eats shares the existing outbox) |
