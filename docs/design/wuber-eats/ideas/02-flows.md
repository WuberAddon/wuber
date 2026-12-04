# Wuber Eats — In-Game Flows (L2 Design)

> **Scope:** Three complete in-game player flows (A, B, C) for **Wuber Eats** (mage food/water delivery inside Wuber), mapped onto existing Wuber modules (`Net.Base`, `Net.Transport`, `Net.Beacons`, `Net.Rides`, `Net.Portal`, `Net.Favourites`, `Drive.Queue`, `Drive.Plan`, `Drive.Button`, `Drive.Trade`, `Drive.Rank`, `UI.Secure`, `UI.Rider.Pay`, `UI.Rider.HomeMap`, `UI.Driver.Mini`), WoW Forever (Interface 16001, Lua 5.1) hardware-click and protected-action rules, and `docs/POLITE-SENDING.md`.
>
> **Hard rules respected throughout:**
> - Protected actions (casting, `/target`, `/w`, `/click TradeFrameTradeButton`) happen **only** from a `SecureActionButtonTemplate` button created at `PLAYER_LOGIN`, on a real hardware click, and never shown/hidden/moved/edited in combat (`CODE-RULES.md`, `UI.Secure`, `Drive.Button`).
> - `C_TradeInfo.SetTradeMoney` is **forbidden** (`CODE-RULES.md`, `tests/harness.lua`). Wuber never puts gold in a trade; the customer types the gold by hand.
> - No `SendChatMessage` from addon code; no forbidden calls (`tools/forbidden.lua`).
> - Every addon message is `<= 250` bytes (`NETK.MAX_BYTES` is 255; Wuber stays at 250), sent through the single throttled outbox in `Wuber/Net/Transport.lua` (`NETK.BURST = 4`, `NETK.RATE = 1/s`, `NETK.MAX_QUEUE = 40`).
> - **Trust only the event sender** (`CHAT_MSG_ADDON` sender), never a player name carried inside a payload (`Net.Base`).
> - Items marked **`UNVERIFIED`** require a real-client check by the maintainer on WoW Forever 1.60.1 before shipping.

---

## Shared Primitives Mapped from Existing Wuber

| Wuber Eats concept | Reused Wuber module / mechanism | Notes |
|---|---|---|
| Mage online beacon | `Net.Beacons` + `W.NetKind` (`E` kind, channel + whisper fallback) | Same 60 s +/- 10 s beacon (`NETK.BEACON_EVERY`), 5 s change gap (`NETK.BEACON_GAP`), 150 s TTL (`NETK.DRIVER_TTL`). |
| Outbox & throttling | `Net.Transport` (`W.SendChannel`, `W.SendTo`, `W.FlushQueue`) | One shared token bucket (`BURST = 4`, `RATE = 1/s`). Coalesces duplicate beacons/stages for the same order ID. |
| Customer order queue | `Drive.Queue` (`DR.customers`, `DR.Create`, `DR.SetState`, `DR.Sorted`) | Same state machine pattern, extended with Eats states (`ordered` -> `accepted` -> `conjuring` -> `enroute` -> `arrived` -> `trading` -> `served`). |
| Big action button | `Drive.Button` (`WuberDriveButton`) + `Drive.Plan` | One secure button created at `PLAYER_LOGIN`; macro text updated out of combat to match the next step (Conjure -> Target/Trade -> Accept Trade). |
| Floating mini console | `UI.Driver.Mini` (`D.UpdateMini`, `UI.CrewOffer`) | Shows active delivery, customer zone/coords, stack count, and incoming order offer card. |
| Customer map & pin | `UI.Rider.HomeMap` + `UI.Map.Base` + `UI.Map.Route` | Customer explicitly opts in to share their current `mapID, x, y` only for the active order; never saved to disk or broadcast to the channel. |
| Tip & trade pay strip | `UI.Rider.Pay` (`UI.TIP_STOPS`, `UI.SetTipPct`, `UI.TradePartnerOK`) | Shows "Type 50s (or 60s with 20% tip) in the trade box" under `TradeFrame`. Never claims one-click payment. |
| Trade verification | `Drive.Trade` (`DR.TradeUpdate`, `DR.TradeDone`) | Reads `GetTargetTradeMoney()`, `GetPlayerTradeMoney()`, `GetTradePlayerItemInfo(slot)`, `TRADE_CLOSED` + `UI_INFO_MESSAGE` ("Trade complete"). |
| Regulars & favourites | `Net.Favourites` (`W.ToggleFav`, `W.Usual`) | "Your usual mage" card on the Eats tab. |
| Served counter & rank | `Drive.Rank` (`DR.RankCount`, `DR.RankInfo`) | Incremented only on verified delivery (trade complete + customer rating/ack from the order's event sender). |

---

## Flow A: "Order, the Mage Conjures, Trade Handoff" (Cook-to-Order)

### Story (Customer & Mage)
1. **Mage goes online:** A Mage opens Wuber -> **Eats** (or Drive -> Eats mode), sets a delivery fee (e.g. `50s`, compared to a Warlock's `2g` summon) and menu (Water, Food, or Combo), and toggles **Open**. `Net.Beacons` broadcasts an Eats beacon (`E`) on the hidden channel.
2. **Customer orders:** A hungry rider in Ironforge opens Wuber -> **Eats**, sees online Mages sorted by distance/price (and their "Your usual" from `W.Usual`), picks a Mage, selects "2 stacks Water + 1 stack Food", and ticks "Share my map pin for this order". They click **Order** (a secure button overlay in `UI.Secure` that can also send a fallback `/w` if the account is whisper-only, while `W.SendTo` sends the `O` addon message).
3. **Mage accepts:** The Mage sees an incoming order card (reusing `UI.CrewOffer` style) in `UI.Driver.Mini`: customer name, zone + distance, requested stacks, and fee. Mage clicks **Accept**. `W.SendTo` sends `A` (accepted) with ETA.
4. **Mage conjures on demand:** `Drive.Plan` sees the Mage's bags do not yet hold the requested stacks. Out of combat, `WuberDriveButton` arms `/cast Conjure Water` (or `Conjure Food` / `Conjure Refreshment`). The Mage clicks `WuberDriveButton` (real hardware click) until bag counts match the order. Each stage change sends a compact `S` update (`conjuring` -> `enroute`).
5. **Mage travels to customer:** The Mage's map (`UI.Map.Route`) shows the customer's shared pin (`mapID, x, y` from the `O` message). As the Mage rides/blinks/portals over, the customer's live screen (`UI.Rider.Ride` adapted for Eats) shows "Preparing -> On the way -> Here!" (reusing `Net.Portal` live-tracker feel).
6. **Arrival & Trade:** Within trade range, `WuberDriveButton` arms `/targetexact <Customer>` (out of combat). Mage clicks it (hardware click), then opens trade (either clicking Blizzard's portrait Trade or a hardware-clicked macro `/trade` — see `UNVERIFIED` note below).
7. **Handoff & Payment:**
   - The Mage places the conjured stacks into the trade window by hand (right-click/drag from bags). `Drive.Trade` watches `TRADE_PLAYER_ITEM_CHANGED` and verifies the item count matches the order.
   - `UI.Rider.Pay` shows the pay strip under `TradeFrame`: *"50s + 10s tip = 60s — type 60s in the gold box and click Trade"*. The customer types the gold by hand.
   - Once both stacks and gold are present, `WuberDriveButton` arms `/click TradeFrameTradeButton` (matching existing `Drive.Trade` + `Drive.Button`). Both players click Trade (real hardware clicks).
8. **Proof & Rating:** `TRADE_CLOSED` + `UI_INFO_MESSAGE` ("Trade complete") fires on both clients. The customer's Done screen (`UI.Rider.Done`) offers a 1-5 star rating (`T` message) and "Save as usual". The Mage's "Served" counter (`Drive.Rank` equivalent) increments by 1.

### Action & Permission Table (Flow A)

| step | who | click type | allowed? | source |
|---|---|---|---|---|
| 1. Toggle Eats driver online | Mage | Normal UI button click | Yes (sends `E` beacon via `W.SendChannel` outbox) | `Wuber/Net/Beacons.lua`, `Wuber/Net/Transport.lua` |
| 2. Pick menu, opt-in map pin, click Order | Customer | Secure button overlay (`UI.Secure`) on real hardware click | Yes (`W.SendTo` sends `O`; secure macro sends fallback `/w` only if needed) | `Wuber/UI/Secure.lua`, `CODE-RULES.md` |
| 3. Click Accept on order card | Mage | Normal UI button click | Yes (updates `Drive.Queue`, sends `A` via `W.SendTo`) | `Wuber/UI/Driver/Mini.lua`, `Wuber/Net/Requests.lua` |
| 4. Cast Conjure Water / Food / Refreshment | Mage | Real hardware click on `WuberDriveButton` (`SecureActionButtonTemplate`) | Yes (protected cast; macro set out of combat only) | `CODE-RULES.md`, `Wuber/Drive/Button.lua` |
| 5. Read bag counts to check if stacks are ready | Addon (Mage) | Automatic (`BAG_UPDATE_DELAYED`) | Yes (read-only `GetItemCount` / `C_Container`; exact 1.60.1 bag API `UNVERIFIED`) | `Wuber/Core/Runtime.lua` (`pcall` guard), `UNVERIFIED` |
| 6. Share customer map pin (`mapID, x, y`) | Customer | Opt-in checkbox + Order click | Yes (`C_Map.GetBestMapForUnit` + `GetPlayerMapPosition`, guarded with `W.Num`/`W.Plain`; sent only to accepted/chosen mage) | `Wuber/UI/Map/Base.lua`, `CODE-RULES.md` |
| 7. Target customer on arrival | Mage | Real hardware click on `WuberDriveButton` (`/targetexact`) | Yes (protected `/target`; set out of combat) | `CODE-RULES.md`, `Wuber/Drive/Button.lua` |
| 8. Open trade window (`InitiateTrade` / `/trade`) | Mage or Customer | Real hardware click (Blizzard UI or macro) | `UNVERIFIED` whether `InitiateTrade("target")` works from non-secure click on 1.60.1; safe path is player clicking Blizzard Trade or secure `/trade` macro | `UNVERIFIED` (needs real-client check) |
| 9. Place conjured stacks in trade slots | Mage | Real hardware click (player right-clicks/drags from bags) | Automated `PickupContainerItem`+`ClickTradeButton` is `UNVERIFIED` / likely hardware-gated; player places items by hand | `UNVERIFIED` (safe default: manual) |
| 10. Enter gold + tip in trade window | Customer | Manual typing in Blizzard `TradePlayerInputMoneyFrame` | **Addon automation FORBIDDEN** (`C_TradeInfo.SetTradeMoney` is banned); player types gold | `CODE-RULES.md`, `tests/harness.lua` |
| 11. Accept trade | Mage & Customer | Real hardware click (`TradeFrameTradeButton` or `WuberDriveButton` `/click TradeFrameTradeButton`) | Yes (protected; hardware click required) | `Wuber/Drive/Trade.lua`, `Wuber/Drive/Button.lua` |
| 12. Submit 1-5 star rating | Customer | Normal UI button click on Done screen | Yes (sends `T` via `W.SendTo`, trusted only from order's customer) | `Wuber/Net/Rides.lua`, `Wuber/UI/Rider/Done.lua` |

### Where Flow A Works
- **Cities (Stormwind, Orgrimmar, Ironforge, Dalaran, etc.):** Best case. `C_Map` coords work, no combat, short travel, easy trade.
- **Open world (same zone & same shard/layer):** Works if Mage and Customer are in the same continent/zone and phase. If on different layers/shards, they must group up (`W.Invite` / `W.AcceptInvite`) to phase together before trading.
- **Dungeons & Raids:** Works only if both are inside the same instance (no map pin needed—just "Inside instance"). Outside-to-inside delivery cannot trade across the portal.
- **Battlegrounds:** Blocked/disabled for paid delivery (cross-realm trade restrictions on gold; conjured items can be traded cross-realm in BGs, but `C_Map` / combat / no-gold rules make paid Eats unsuitable; show "Not available in battlegrounds").
- **Different continents / zones:** Allowed to order, but UI warns "Mage is in another zone (~X min)" and shows `Booking.RouteHeader` distance.

### Edge Cases (Flow A)
- **Mage OOM:** `UnitPower("player", 0)` check in `Drive.Plan` detects low mana; `WuberDriveButton` switches to *"Drink first (OOM)"* (or arms `/use` drink macro out of combat) and sends stage `conjuring` so the customer sees "Mage is drinking / conjuring".
- **In combat:** `WuberDriveButton` cannot change attributes or show/hide (`PLAYER_REGEN_DISABLED`). Queue still accepts addon messages; UI shows "In combat — button updates when clear".
- **Mage AFK / Dead / Logs out:** `UnitIsAFK` / `UnitIsDeadOrGhost` auto-pauses Eats (`DR.AutoPauseLine` pattern) and stops sending `E` beacons. If the Mage disconnects mid-order, `NETK.QUEUE_SILENCE` (150 s) times out the customer's order cleanly with a Sorry screen (`UI.Rider.Done`).
- **Two customers ask at once:** `Drive.Queue` queues both (FIFO, capped at `NETK.MAX_INCOMING = 20`). Customer #2 receives `P` (queue position + ETA) just like Warlock summons.
- **Customer is a Mage:** Allowed (maybe low-level Mage wanting higher-rank water, or lazy!), with a playful tooltip/toast: *"Ordering water as a Mage — we won't tell Dalaran."*
- **Customer is a Warlock (Healthstone crossover):** Allowed. If the customer's class is `WARLOCK`, the Done/Trade strip can show a one-line joke (*"Tip in silver, or bring a Healthstone next time"*), without ever altering trade rules or listing Warlocks as Eats drivers.

### Screens Shown (Flow A)
- **Customer:** Eats Home (reuses `UI.Rider.Home` + `UI.Rider.Cards` + `UI.Rider.HomeMap`), Order Confirm sheet (`UI.Rider.Confirm` with stack steppers + map-pin opt-in), Live Delivery tracker (`UI.Rider.Ride` with Preparing / On the way / Arrived), Trade Pay strip (`UI.Rider.Pay`), Done & Rate (`UI.Rider.Done`).
- **Mage:** Eats Console tab (`UI.Driver.Console` with Open/Pause toggle, fee, menu), Floating Mini Console (`UI.Driver.Mini` with queue rows + `UI.CrewOffer` incoming card), `WuberDriveButton` (Conjure -> Target -> Accept Trade).

### Addon Message Bytes Table (Flow A)
All messages use `W.Encode` (`1|<KIND>|...`), sent via `Wuber/Net/Transport.lua` (`NETK.BURST = 4`, `NETK.RATE = 1/s`), hard cap `<= 250` bytes. Event sender is always authoritative; no player names are trusted from payloads.

| Kind | Direction & Channel | Wire Format (`|`-delimited) | Max Bytes | Worst-Case Example | Throttle / Budget Rule |
|---|---|---|---|---|---|
| `E` | Mage -> Channel (or whisper fallback) | `1|E|state|priceCopper|waterId|foodId|stockW|stockF|zoneId|x|y|queueN|ver` | 96 B | `1|E|open|5000|43523|43518|0|0|1453|482|615|2|2.5.1` (49 B) | `NETK.BEACON_EVERY` (60 s +/- 10 s), `NETK.BEACON_GAP` (5 s) |
| `O` | Customer -> Mage (Whisper) | `1|O|orderId|waterStacks|foodStacks|mapId|x|y|tipPct|note` | 140 B | `1|O|e9f2a1|3|2|1453|512|448|20|By the AH bridge please` (55 B) | 1 per order; resend once after `NETK.RESEND_AFTER` (8 s) if no `A`/`N` |
| `A` | Mage -> Customer (Whisper) | `1|A|orderId|etaSec|priceCopper` | 48 B | `1|A|e9f2a1|120|5000` (19 B) | 1 per accepted order (coalesced in outbox) |
| `N` | Mage -> Customer (Whisper) | `1|N|orderId|reason` | 36 B | `1|N|e9f2a1|busy` (15 B) | 1 per declined order (`busy`/`full`/`closed`/`oom`) |
| `S` | Mage -> Customer (Whisper) | `1|S|orderId|stage|etaSec` | 48 B | `1|S|e9f2a1|enroute|45` (21 B) | Coalesced per `orderId` in `Net.Transport`; max 1 per stage |
| `P` | Mage -> Customer (Whisper) | `1|P|orderId|pos|etaSec` | 40 B | `1|P|e9f2a1|2|180` (16 B) | Reuses existing `P` queue-position kind |
| `C` | Customer -> Mage (Whisper) | `1|C|orderId` | 24 B | `1|C|e9f2a1` (10 B) | 1 per cancel; trusted only from order's customer |
| `T` | Customer -> Mage (Whisper) | `1|T|orderId|stars|servedAck` | 32 B | `1|T|e9f2a1|5|1` (14 B) | 1 per completed delivery; increments Mage's served counter |

---

## Flow B: "Standing Stock: Mage Keeps Stacks, Customer Takes What They Need" (Hot-Bag Pantry)

### Story (Customer & Mage)
1. **Mage pre-stocks before going online:** While sitting in a capital city, the Mage conjures 6-12 stacks of Water and Food in advance (using `WuberDriveButton` in "Restock" mode out of combat). `BAG_UPDATE_DELAYED` scans the Mage's bags and updates their live inventory (`stockW = 8, stockF = 4`).
2. **Mage opens with live stock:** The Mage toggles **Open (Standing Stock)** and sets a per-stack price (e.g. `15s/stack`, or `50s` flat for up to 4 stacks). Their `E` beacon advertises exact live stock (`stockW=8, stockF=4`). If stock hits `0`, the Mage auto-pauses ("Out of stock — click Restock") just like a Warlock out of Soul Shards (`Drive.Service`).
3. **Customer shops from live stock:** The customer opens Wuber -> **Eats**, sees a green **"Ready now (8 Water, 4 Food)"** badge on the Mage's card (sorted to the top by `Net.DriverList` ready-now sort). The customer picks `2 Water, 1 Food` (clamped to available stock), shares their pin (or selects "I'll come to you" if both are in the same city), and clicks **Reserve & Order**.
4. **Instant reservation & zero-conjure dispatch:** The Mage's addon reserves `2W, 1F` in memory (`reservedW`, `reservedF`) so a second customer cannot claim the last stack. The Mage clicks **Accept** (or rides straight over) — no drinking, no conjuring delay.
5. **Fast trade handoff:** At the meetup spot, the Mage targets the customer (hardware click on `WuberDriveButton`), opens trade, and drops the pre-conjured stacks into the trade window. `UI.Rider.Pay` displays the exact total for the stacks taken + chosen tip. Customer types the gold and both click Trade (hardware clicks).
6. **Automatic stock decrement & restock prompt:** On `TRADE_CLOSED` ("Trade complete"), `BAG_UPDATE_DELAYED` sees `stockW` dropped from 8 to 6 and `stockF` from 4 to 3. The next `E` beacon (throttled by `NETK.BEACON_GAP = 5 s`) broadcasts the new stock. When stock drops below the Mage's threshold (e.g. `< 2`), `WuberDriveButton` offers **Restock** out of combat.

### Action & Permission Table (Flow B)

| step | who | click type | allowed? | source |
|---|---|---|---|---|
| 1. Pre-conjure stacks ("Restock" button) | Mage | Real hardware click on `WuberDriveButton` (`SecureActionButtonTemplate`) | Yes (protected spell cast; macro set out of combat) | `CODE-RULES.md`, `Wuber/Drive/Button.lua` |
| 2. Scan bags for live stock count | Addon (Mage) | Automatic (`BAG_UPDATE_DELAYED`) | Yes (read-only bag scan; exact 1.60.1 `C_Container` vs legacy API `UNVERIFIED`) | `Wuber/Core/Runtime.lua`, `UNVERIFIED` |
| 3. Broadcast live stock in `E` beacon | Addon (Mage) | Automatic on timer / stock change | Yes (via `W.SendChannel`, capped by `NETK.BEACON_GAP = 5 s`) | `docs/POLITE-SENDING.md`, `Wuber/Net/Beacons.lua` |
| 4. Select stack counts & click Reserve | Customer | Secure button overlay (`UI.Secure`) on real hardware click | Yes (`W.SendTo` sends `O` with `mode=stock`; fallback `/w` if needed) | `Wuber/UI/Secure.lua` |
| 5. Reserve stock & click Accept | Mage | Normal UI button click | Yes (in-memory reservation in `Drive.Queue`, sends `A` via `W.SendTo`) | `Wuber/Drive/Queue.lua`, `Wuber/Net/Requests.lua` |
| 6. Target customer on arrival | Mage | Real hardware click on `WuberDriveButton` (`/targetexact`) | Yes (protected `/target`; set out of combat) | `CODE-RULES.md`, `Wuber/Drive/Button.lua` |
| 7. Open trade & place stacks | Mage | Real hardware click (Blizzard Trade + manual bag click/drag) | Opening via `InitiateTrade` & auto-slotting via `PickupContainerItem` are `UNVERIFIED`; manual trade + drag is 100% safe | `UNVERIFIED` (safe default: manual) |
| 8. Type gold & accept trade | Customer | Manual typing + real hardware click on Trade | **Addon gold-setting FORBIDDEN** (`C_TradeInfo.SetTradeMoney`); Trade accept is hardware-gated | `CODE-RULES.md`, `Wuber/Drive/Trade.lua` |
| 9. Accept trade & verify delivery | Mage | Real hardware click on `WuberDriveButton` (`/click TradeFrameTradeButton`) | Yes (protected; hardware click required) | `Wuber/Drive/Trade.lua`, `Wuber/Drive/Button.lua` |
| 10. Rate delivery & update served count | Customer | Normal UI button click on Done screen | Yes (sends `T` via `W.SendTo`; trusted only from order's customer) | `Wuber/Net/Rides.lua` |

### Where Flow B Works
- **Cities & Hub towns (Ironforge bridge, Orgrimmar bank roof, Dalaran fountain):** Ideal. High turnover, zero conjuring downtime, customers can even choose "I'll come to you" for a 10-second pickup.
- **Open world / Raid entrances (e.g. Blackrock Mountain, Naxxramas):** Works great when a Mage parks outside a raid entrance with 10 stacks ready.
- **Dungeons / Raids / Battlegrounds:** Same limits as Flow A (must be in same instance; BGs disabled for paid orders).
- **Different shards/layers:** Requires brief group invite (`W.Invite`) to phase together.

### Edge Cases (Flow B)
- **Mage OOM:** Doesn't block active deliveries because stock is already in bags! Only blocks Restock when stock runs low.
- **In combat:** Reservation and beacons still work; `WuberDriveButton` waits for `PLAYER_REGEN_ENABLED` to arm `/targetexact` or Restock.
- **Mage AFK / Dead / Logs out:** Conjured items **disappear after 15 minutes offline** in WoW! On login, `BAG_UPDATE_DELAYED` reads live bags (never trusts stale saved stock, per `CODE-RULES.md`: *"work state out again from the live game"*). If bags are empty, stock is `0` and Eats starts paused.
- **Two customers ask at once for the last 2 stacks:** First `O` received reserves the 2 stacks; second `O` gets `N|orderId|out_of_stock` immediately (or is offered a fallback to Flow A cook-to-order).
- **Customer is a Mage or Warlock:** Same as Flow A; a Warlock buying 4 stacks of water for a raid night can still be marked a "Regular" in `Drive.Book` (`DR.BookEntry`).

### Screens Shown (Flow B)
- **Customer:** Eats Home with **"Ready now: 8W / 4F"** stock pill on each Mage card; Order sheet with stack steppers capped to live stock + "Deliver to me" / "I'll pick up" toggle; Live Delivery + Trade Pay strip + Done/Rate.
- **Mage:** Eats Console with **Stock Gauge** (reusing `UI.Driver.Draw` `D.PaintFuel` Soul Shard gauge style, showing Water/Food stacks instead of shards!), Reserved count, Restock button on `WuberDriveButton`, and Mini Console queue.

### Addon Message Bytes Table (Flow B)
Reuses Flow A's wire kinds (`E`, `O`, `A`, `N`, `S`, `C`, `T`) with stock fields already built into `E` (`stockW|stockF`) and one optional field on `O` (`pickup` flag: `0` = deliver, `1` = customer comes to mage). Total bytes remain well under 250 B.

| Kind | Direction & Channel | Wire Format (`|`-delimited) | Max Bytes | Worst-Case Example | Throttle / Budget Rule |
|---|---|---|---|---|---|
| `E` | Mage -> Channel (or whisper fallback) | `1|E|state|priceCopper|waterId|foodId|stockW|stockF|zoneId|x|y|queueN|ver` | 96 B | `1|E|open|1500|43523|43518|8|4|1454|540|610|1|2.5.1` (50 B) | `NETK.BEACON_EVERY` (60 s), `NETK.BEACON_GAP` (5 s) |
| `O` | Customer -> Mage (Whisper) | `1|O|orderId|waterStacks|foodStacks|mapId|x|y|tipPct|pickup` | 72 B | `1|O|b4c109|2|1|1454|551|602|10|1` (32 B) | 1 per order; resend once after 8 s |
| `A` | Mage -> Customer (Whisper) | `1|A|orderId|etaSec|priceCopper|resW|resF` | 56 B | `1|A|b4c109|30|4500|2|1` (22 B) | 1 per accepted reservation |
| `N` | Mage -> Customer (Whisper) | `1|N|orderId|reason` | 36 B | `1|N|b4c109|nostock` (18 B) | 1 per decline (`nostock`/`busy`/`closed`) |
| `S` | Mage -> Customer (Whisper) | `1|S|orderId|stage|etaSec` | 48 B | `1|S|b4c109|arrived|0` (20 B) | Coalesced per `orderId` |
| `C` | Customer -> Mage (Whisper) | `1|C|orderId` | 24 B | `1|C|b4c109` (10 B) | 1 per cancel (releases reservation) |
| `T` | Customer -> Mage (Whisper) | `1|T|orderId|stars|servedAck` | 32 B | `1|T|b4c109|5|1` (14 B) | 1 per verified trade |

---

## Flow C (Original Idea): "Wuber Catering — The Table Drop & Group Split (with Soulwell Crossover)"

### Why Nobody Has Thought of This
Individual 50s water deliveries are great comedy, but the **biggest real pain point** in WoW is a 5-man dungeon party or 25-man raid (or a city guild hangout) with **no Mage** — or a Mage who doesn't want to trade 15 people one by one.
**Wuber Catering** turns a Mage into a **mobile food-truck**:
1. A party/raid leader (or any group member) posts a **Catering Order** ("Table drop at Stormwind gates / Karazhan entrance — 2g flat").
2. A Mage accepts, travels to the pin, joins the group briefly (via `W.Invite` / `W.AcceptInvite`), and casts **Ritual of Refreshment** (a Refreshment Table) on a real hardware click — with 2 group members clicking the portal just like a Warlock summon!
3. Every Wuber user in the group sees a live **"Table is up! Grab your snacks"** toast/card (reusing `Net.Portal`'s live ritual tracker!).
4. **Group Split / Chip-In:** The host pays the agreed flat fee via normal trade, *or* any group member can click "Chip in" on their Wuber Eats card to see a suggested per-person split (e.g. `40s each` for a 5-man) in `UI.Rider.Pay` and trade the Mage directly.
5. **The Warlock Soulwell Crossover (Joke Feature):** If a Warlock is already in the group and drops a **Ritual of Souls (Soulwell)** while the Mage's Refreshment Table is up, Wuber detects both casts (via `UNIT_SPELLCAST_SUCCEEDED` on party/raid units — **never** `COMBAT_LOG_EVENT_UNFILTERED`, which is forbidden!) and shows a playful celebratory toast: *"Full Combo! Mage Table + Warlock Soulwell — dinner and green rocks."* Warlocks are **never** listed as Eats drivers in `W.drivers`; it's purely a delightful in-group moment.

### Story (Host, Group, Mage)
1. **Host posts a Catering Order:** A party leader outside a dungeon opens Wuber -> **Eats -> Catering**, selects "Refreshment Table", sets a flat offer (e.g. `2g`, or picks a Mage's listed table price), and shares their map pin. Clicking **Request Table** sends `O` with `kind=table` and `groupSize=5`.
2. **Mage accepts & travels:** The Mage sees a **"Catering: 5-player Table (2g)"** offer card in `UI.Driver.Mini`, clicks **Accept**, and travels to the pin.
3. **Brief group join:** On arrival, the host invites the Mage (`W.Invite`, or Mage requests invite); `W.AcceptInvite` joins the group so the Mage can drop a party/raid-usable Refreshment Table.
4. **The Table Drop:** Out of combat, `WuberDriveButton` arms `/cast Ritual of Refreshment` (or if the Mage is below table level, falls back to Flow A/B stack trades). The Mage clicks `WuberDriveButton` (real hardware click). Two party members click the ritual portal in-world.
5. **Live Table Tracker:** `UNIT_SPELLCAST_SUCCEEDED` on `"player"` (the Mage) triggers a `G` (or `S|table_up`) addon message to the host/group (reusing `Net.Portal` pattern). Everyone in the group with Wuber gets a toast: *"Refreshment Table is up — click it to grab food & water!"*
6. **Payment & Proof:** The host opens trade with the Mage, types `2g` (guided by `UI.Rider.Pay`, never automated), and both click Trade (real hardware clicks). On `TRADE_CLOSED` ("Trade complete"), the Mage leaves the group (`W.LeaveGroup`, optional manual button), the host rates the delivery (`T`), and the Mage's Catering / Served counter increments.

### Action & Permission Table (Flow C)

| step | who | click type | allowed? | source |
|---|---|---|---|---|
| 1. Request Catering Table + share pin | Host (Customer) | Secure button overlay (`UI.Secure`) on real hardware click | Yes (`W.SendTo` sends `O` with `table=1`; fallback `/w` if needed) | `Wuber/UI/Secure.lua`, `Wuber/Net/Transport.lua` |
| 2. Accept Catering Order | Mage | Normal UI button click on `UI.CrewOffer`-style card | Yes (updates `Drive.Queue`, sends `A` via `W.SendTo`) | `Wuber/UI/Driver/Mini.lua`, `Wuber/Net/Requests.lua` |
| 3. Invite Mage / Accept group invite | Host & Mage | Normal UI button click (`W.Invite` / `W.AcceptInvite`) | Yes (already used in `Wuber/Net/Transport.lua`) | `Wuber/Net/Transport.lua` |
| 4. Cast `Ritual of Refreshment` | Mage | Real hardware click on `WuberDriveButton` (`SecureActionButtonTemplate`) | Yes (protected cast; macro set out of combat only) | `CODE-RULES.md`, `Wuber/Drive/Button.lua` |
| 5. Click ritual portal & loot Refreshment Table | Group members | Real hardware click in 3D world | Yes (native Blizzard world interaction; addon never automates) | Game client |
| 6. Detect Table (and optional Warlock Soulwell) cast | Addon (Mage / Group) | Automatic (`UNIT_SPELLCAST_SUCCEEDED` on `"player"` / `"partyN"` / `"raidN"`) | Yes (`UNIT_SPELLCAST_SUCCEEDED` is allowed; `COMBAT_LOG_EVENT_UNFILTERED` is **never** used) | `tools/forbidden.lua`, `Wuber/Drive/Cast.lua` |
| 7. Open trade & type flat fee (or group chip-in) | Host (or Group) | Real hardware click + manual gold typing | **Addon gold-setting FORBIDDEN** (`C_TradeInfo.SetTradeMoney`); player types gold | `CODE-RULES.md`, `tests/harness.lua` |
| 8. Accept trade | Mage & Host | Real hardware click (`TradeFrameTradeButton` or `WuberDriveButton` `/click TradeFrameTradeButton`) | Yes (protected; hardware click required) | `Wuber/Drive/Trade.lua`, `Wuber/Drive/Button.lua` |
| 9. Leave group & rate | Mage & Host | Normal UI button clicks (`W.LeaveGroup`, `W.Rate`) | Yes (`W.LeaveGroup` in `Net.Transport`; `T` message via `W.SendTo`) | `Wuber/Net/Transport.lua`, `Wuber/Net/Rides.lua` |

### Where Flow C Works
- **Cities & Raid/Dungeon Entrances:** Best case. Easy to invite the Mage temporarily, drop the table, pay, and part ways.
- **Inside Dungeons/Raids:** Only if the group has an open slot and the Mage zones in.
- **Open world:** Works anywhere the group can stand together out of combat.
- **Battlegrounds:** Disabled for paid Catering (cross-realm gold restriction).

### Edge Cases (Flow C)
- **Mage OOM or missing Arcane Powder:** `Drive.Plan` checks mana and reagent count (`GetItemCount(17020)` for Arcane Powder, `UNVERIFIED` whether Forever 1.60.1 requires reagents for Ritual of Refreshment) before accepting or casting, and warns the Mage if missing.
- **Group is full (5/5 or 40/40):** Host's UI warns *"Your group is full — make 1 temporary spot for the Mage, or order individual stacks (Flow A/B)."*
- **In combat:** Cannot cast Ritual of Refreshment or change `WuberDriveButton`; UI waits for `PLAYER_REGEN_ENABLED`.
- **Mage AFK / Dead / Logs out:** Auto-pauses; if Mage drops before the table is cast, host can cancel cleanly with `C`.
- **Two groups ask at once:** Queued in `Drive.Queue`; group #2 gets `P` (position + ETA).
- **Host is a Mage:** Allowed with a joke (*"Subcontracting the table — respect."*).
- **Warlock Soulwell Crossover:** If a Warlock in the group casts `Ritual of Souls`, Wuber shows the *"Full Combo! Mage Table + Warlock Soulwell"* toast. Never adds the Warlock to `W.drivers` or claims payment for Healthstones.

### Screens Shown (Flow C)
- **Host / Group:** Eats -> Catering card ("Table Drop — 2g flat"), Live Table Tracker (reusing `Net.Portal` progress bar: *"Mage on the way -> Casting Table (need 2 clickers!) -> Table is up!"*), Trade Pay strip with optional per-person split calculator (display-only), Done & Rate.
- **Mage:** Eats Console with "Catering" toggle + table fee, Mini Console with group size & pin, `WuberDriveButton` (`Cast Table` -> `Accept Trade`).

### Addon Message Bytes Table (Flow C)
Extends Flow A/B with `table` flag on `E`/`O` and reuses `S` for table phases (`casting_table`, `table_up`). All messages `<= 250` bytes, sent through `Wuber/Net/Transport.lua`, trusting only the event sender.

| Kind | Direction & Channel | Wire Format (`|`-delimited) | Max Bytes | Worst-Case Example | Throttle / Budget Rule |
|---|---|---|---|---|---|
| `E` | Mage -> Channel (or whisper fallback) | `1|E|state|priceCopper|waterId|foodId|stockW|stockF|zoneId|x|y|queueN|ver|tablePrice` | 108 B | `1|E|open|5000|43523|43518|4|2|1453|482|615|0|2.5.1|20000` (56 B) | `NETK.BEACON_EVERY` (60 s), `NETK.BEACON_GAP` (5 s) |
| `O` | Host -> Mage (Whisper) | `1|O|orderId|waterStacks|foodStacks|mapId|x|y|tipPct|pickup|table|groupN` | 84 B | `1|O|c7d201|0|0|1453|610|320|15|0|1|5` (36 B) | 1 per order; resend once after 8 s |
| `A` | Mage -> Host (Whisper) | `1|A|orderId|etaSec|priceCopper` | 48 B | `1|A|c7d201|90|20000` (20 B) | 1 per accepted catering order |
| `S` | Mage -> Host (Whisper) | `1|S|orderId|stage|etaSec` | 52 B | `1|S|c7d201|table_up|0` (21 B) | Coalesced per `orderId` (`enroute`, `casting_table`, `table_up`) |
| `C` | Host -> Mage (Whisper) | `1|C|orderId` | 24 B | `1|C|c7d201` (10 B) | 1 per cancel |
| `T` | Host -> Mage (Whisper) | `1|T|orderId|stars|servedAck` | 32 B | `1|T|c7d201|5|1` (14 B) | 1 per verified trade |

---

## Real-Client Verification Checklist (Marked `UNVERIFIED` Above)
Before implementing, the maintainer should verify these four points on WoW Forever 1.60.1:
1. **Bag API:** Confirm whether `C_Container.GetContainerNumSlots`/`GetContainerItemID` or legacy `GetContainerNumSlots`/`GetItemCount` is present on 1.60.1.
2. **Opening Trade:** Confirm whether `InitiateTrade("target")` or `/trade` works from a secure macro click without taint.
3. **Slotting Items in Trade:** Confirm whether `PickupContainerItem` + `ClickTradeButton` is protected/hardware-gated (recommended design keeps item placement manual either way).
4. **Refreshment Table Reagent:** Confirm whether `Ritual of Refreshment` exists and requires Arcane Powder on WoW Forever 1.60.1.
