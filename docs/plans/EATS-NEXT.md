# Wuber Eats: Next High-Impact Changes

Grounded in the 8-scenario buyer/Mage code walkthrough (`tests/bugsnext/eats_walkthrough_test.lua`, issues #1039-#1043) and `70-wuber-eats-ideas.txt` (L1-L4).

All items respect `CODE-RULES.md`: protected actions only on a real hardware click, no `SetTradeMoney`, addon messages under 80/250 bytes through the throttled outbox, and no Mage portal services.

## 1. Show "Deliver as a Mage" on Ride home for Mages who know Conjure spells
- **Why (walkthrough):** In `Wuber/UI/Eats/Card.lua`, an idle Mage who has not signed up yet and has no conjured food/water in their bags (`Eats.Stock().byHand == true`) does not see the Mage button on Ride home unless another Mage is already delivering or they open Settings.
- **Change:** Show `"Deliver as a Mage"` whenever `Eats.IsMage()` is true and `Eats.CanMake("water") > 0` or `Eats.CanMake("food") > 0` (spellbook known), even with empty bags.
- **Impact:** High — more Mages turn on `Delivering: on`, reducing `"No Mages are delivering right now"` dead-ends for buyers.
- **Size:** Small (`UI/Eats/Card.lua`).
- **Risk:** Low (only affects Mages).

## 2. Remember the buyer's last stack counts as the order-sheet default
- **Why (walkthrough):** Every new order sheet starts at `0` water and `0` food, requiring multiple `+` clicks before `Order` appears (`UI/Eats/Shop.lua`). `"Order again"` only appears on the post-delivery strip.
- **Change:** Save the buyer's last ordered `{ waterStacks, foodStacks }` in `WuberDB` (no names or positions) and pre-fill the sheet with those counts (clamped to `EATS.MAX_STACKS = 6` and what the chosen Mage offers).
- **Impact:** High — cuts repeat-order friction from 4-6 clicks to 2 clicks.
- **Size:** Small (`UI/Eats/Shop.lua`).
- **Risk:** Low.

## 3. Waive the 30s cancel cooldown when a Mage stops responding mid-delivery
- **Why (walkthrough):** If a Mage goes offline after accepting an order, `Eats.PinView` hides the pin after `PIN_HIDE` (180s) and `Eats.Couriers` drops the Mage after `COURIER_TTL` (150s), but the order stays `accepted` for `orderMax` (1800s / 30 min). If the buyer cancels to pick another Mage, `Eats.CancelOrder` still enforces `CANCEL_WAIT = 30s`.
- **Change:** Skip `lastCancelAt` when cancelling an accepted order whose Mage pin has already hit `PIN_HIDE` (or whose courier beacon expired), and show a direct `"Try another Mage"` prompt.
- **Impact:** High — prevents buyers from being locked out for 30s when a Mage disconnects.
- **Size:** Small (`Eats/Order.lua`, `UI/Eats/Shop.lua`).
- **Risk:** Low (only relaxes cooldown after 150-180s of silence).

## 4. Fix silent send failures, stuck combat notes, and blank instance trackers (#1039, #1040, #1042)
- **Why (walkthrough):**
  - `#1039`: `PlaceOrder` returning `nil, "send"` produces no message in `Shop.lua` or `UI/Eats/Handover.lua` (buyer clicks `Order` and nothing happens).
  - `#1040`: `Card.lua` and `Shop.lua` do not clear `"After combat"` on `PLAYER_REGEN_ENABLED`, leaving it stuck on screen after combat ends.
  - `#1042`: When a buyer orders from an instance without coordinates, the Mage's `DrawTrack` shows an empty map with no pin and no explanation.
- **Change:** Add a `"send"` retry note, clear combat notes on `PLAYER_REGEN_ENABLED`, and show `"Buyer's position not shared by the game"` on the Mage's tracker when `t.peer` has not arrived.
- **Impact:** High — eliminates silent UI dead-ends during ordering and delivery.
- **Size:** Small (`UI/Eats/Shop.lua`, `UI/Eats/Card.lua`, `UI/Eats/Handover.lua`, `UI/Eats/Tracker.lua`).
- **Risk:** Low.

## 5. One-click secure Conjure button on the Mage console for accepted orders
- **Why (walkthrough & 70-wuber-eats-ideas.txt L1/L2):** Made-to-order Mages see `"conjure 2"` in `offerRowsText` (`Eats/Order.lua`), then must locate the exact rank in their spellbook before trading.
- **Change:** Add a secure `CastSpellByID` / macro overlay (patterned on `WuberEatsAdvertButton` in `UI/Secure.lua`) over a `"Conjure order"` pill on `console.offer` for the active accepted order's missing rank, active only outside combat on a real hardware click.
- **Impact:** High — speeds up made-to-order fulfillment and avoids wrong-rank trades.
- **Size:** Medium (`UI/Secure.lua`, `UI/Eats/Console.lua`, `Eats/Items.lua`).
- **Risk:** Medium (secure frame rules: must only update attributes out of combat).

## 6. Keep all accepted orders visible and show buyer cancellations on the Mage console (#1041, #1043)
- **Why (walkthrough):**
  - `#1043`: `DrawOffers` sorts waiting offers first and caps at `MAX_OFFERS = 4`, hiding a 2nd accepted order when 3 waiting offers exist.
  - `#1041`: `Eats.Offers()` drops ended orders immediately, so `WORDS.bcancel` (`"The buyer cancelled the order"`) never appears on the Mage's console.
- **Change:** Always render accepted orders before waiting offers (or raise the accepted cap), and keep recently cancelled orders visible for a short window or until dismissed.
- **Impact:** Medium — stops active Mages from losing track of accepted deliveries during busy periods.
- **Size:** Small (`Eats/Order.lua`, `UI/Eats/Shop.lua`).
- **Risk:** Low.

## 7. Honest flavour menu & specials layer on the order sheet (70-wuber-eats-ideas.txt L3/L4)
- **Why (70-wuber-eats-ideas.txt):** Wuber's warm, cheeky voice is a key driver of player engagement, while the current sheet displays only raw item names and level requirements.
- **Change:** Add an optional flavour subtitle per rank (e.g., `"Arcane Mineral"` for Conjured Crystal Water) with a clear, honest note naming the real conjured item and level requirement. Keep all strings in `T.Para` so translations wrap cleanly.
- **Impact:** Medium — makes ordering memorable and encourages repeat orders.
- **Size:** Medium (`Eats/Items.lua`, `UI/Eats/Shop.lua`, `Wuber/Locales/`).
- **Risk:** Low (cosmetic; must follow `needs-author` wording approval and layout checks).
