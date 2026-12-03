# Wuber Eats (2.6.0) — Ideas & Facts Summary

> **Purpose:** Feed the Fable design job with verified WoW Forever (Interface 16001) mage facts, three complete in-game flows, a two-layer menu, a warm/cheeky voice pack, and a red-team abuse analysis. Nothing here decides the final feature or edits addon code; every option is labelled with trade-offs and a recommended pick.
>
> **Index:**
> - [`01-mage-facts.md`](01-mage-facts.md) + [`check-facts.py`](check-facts.py) — Conjure spells, water/food ladders, class/pet needs, trade & protected-action boundaries (61 rows: 53 verified, 8 `UNVERIFIED`).
> - [`02-flows.md`](02-flows.md) — Three complete player flows (A, B, C) with `step | who | click type | allowed? | source` tables and `<= 250` B addon-message byte tables.
> - [`03-menu.md`](03-menu.md) — Strictly separated REAL layer (matched 1:1 to L1) and FLAVOUR layer (22 entries), specials board, Water Sommelier mode, tip suggestions, and lower-level clamping.
> - [`04-voice-and-redteam.md`](04-voice-and-redteam.md) + [`check-text.py`](check-text.py) — 102 `VOICE` lines (`<= 120` chars), 5 FX ideas reusing shipped TGA sheets, 3 game sounds, and 10 red-team abuse scenarios.

---

## 1. Three Concept Packages to Choose Between

### Option 1: "Hot-Bag Pantry" (Standing-Stock Courier — **Google's Pick**)
- **Pitch:** Mages pre-conjure stacks of water and bread while sitting in town (`Restock` on `WuberDriveButton`), advertise live bag counts (`stockW|stockF`) in their `E` beacon, and deliver immediately on order—or let nearby customers click *"I'll come to you"* for a 10-second pickup. Because the snacks are already in the Mage's bags, OOM never stalls an active delivery, customers see a green *"Ready now"* badge, and the Mage's console reuses `UI.Driver.Draw`'s Soul Shard gauge style to show Water/Food stacks instead of shards.
- **Flow (L2):** Flow B (*Standing Stock / Hot-Bag Pantry*), with Flow A (*Cook-to-Order*) as automatic fallback if a lower-level customer needs a rank the Mage hasn't pre-stocked.
- **Menu (L3):** REAL layer auto-clamped to `UnitLevel("player")` + FLAVOUR layer (*Dew of Elwynn*, *Mage-Brewed Reserve*, *Warlock's Life-Tap Recovery*, *Bear & Boar Bread Basket*, etc.) with the mandatory honest one-line note beneath every card.
- **Tone (L4):** Warm, cheeky British-English courier voice (*"Fifty silver for a jog across town — beats begging in trade chat!"*), chef titles from *Apprentice Water-Carrier* to *Archmage of Five-Star Snacks*, and shipped FX (`wisp_swarm.tga`, `hourglass.tga`, `arcane_tether.tga`, `arrival_gold.tga`).
- **What is hard:**
  - Live inventory reservation in memory (`reservedW`, `reservedF`) so two customers don't claim the last stack at once.
  - Conjured items vanish after **>15 minutes offline** (`01-mage-facts.md` §1), so login must always re-scan live bags via `BAG_UPDATE_DELAYED` and never trust SavedVariables stock counts.
  - Still requires manual drag/right-click into the trade window and manual gold typing (`C_TradeInfo.SetTradeMoney` is forbidden).
- **Why this is Google's pick:** It eliminates the biggest UX friction in Flow A (waiting 15–30 seconds while a Mage conjures and drinks OOM on the customer's doorstep), works in Classic Era 1–60 *without* needing TBC `Ritual of Refreshment` (which is `UNVERIFIED` on 16001), and turns bag limits into a fun gameplay loop (restock gauge + *"Ready now"* sorting).

### Option 2: "Cook-to-Order Courier" (Minimalist MVP)
- **Pitch:** A lean extension of Wuber's existing Warlock queue: a Mage goes online with zero prep, accepts an incoming order card in `UI.Driver.Mini`, conjures the exact requested stacks on `WuberDriveButton` (`SecureActionButtonTemplate` hardware clicks), rides to the customer's opt-in map pin, and trades them over for ~50s.
- **Flow (L2):** Flow A (*Order, the Mage Conjures, Trade Handoff*).
- **Menu (L3):** REAL layer customer groups (*Thirsty Leveller's Water*, *Endgame & Raid Hydration*, *Solo Grinding Food*, *Big Food for a Raid*, *Hunter Pet Bread Basket*) with optional FLAVOUR tags and 50s signature tip suggestion.
- **Tone (L4):** Order/delivery chat lines + toast alerts + Mage-vs-Warlock rivalry jokes.
- **What is hard:**
  - High mana cost at low/mid ranks (conjuring 6 stacks at learn level can take 30+ casts and multiple drink breaks).
  - Customer waits longer while the Mage conjures *and* travels.
  - Same trade-window manual steps and opt-in pin privacy rules.

### Option 3: "Wuber Catering" (Group Table Drop + Soulwell Crossover)
- **Pitch:** Turns a Mage into a mobile food-truck for 5-man dungeons and 25-man raids: a group leader posts a Catering order (e.g. `2g` flat), the Mage rides to the dungeon entrance, joins the group briefly (`W.Invite` / `W.AcceptInvite`), drops a Refreshment Table (`Ritual of Refreshment`) with 2 party clickers, and collects the flat fee (or group chip-in). If a Warlock in the group drops a Soulwell at the same time, Wuber pops a celebratory *"Full Combo! Mage Table + Warlock Soulwell"* toast.
- **Flow (L2):** Flow C (*Wuber Catering — The Table Drop & Group Split*).
- **Menu (L3):** *The Party Buffet Table* (`L1-T1`) + *Healer's Panic Six-Pack* (`L1-W7`) fallback when the group is full (`5/5`) or TBC spells aren't enabled.
- **Tone (L4):** Full Catering + Soulwell crossover jokes (*"Unlike a Healthstone, my biscuits actually taste nice"*).
- **What is hard:**
  - `Ritual of Refreshment` (`L1-T1`) is a TBC Patch 2.3 (level 70) spell and is **`UNVERIFIED`** on WoW Forever Interface 16001.
  - Requires a free slot in the customer's party/raid (`W.Invite` / `W.LeaveGroup`) and 2 human clickers at the ritual portal.
  - Group split/chip-in is advisory only (each player still trades manually).

---

## 2. Five Best Jokes (from `04-voice-and-redteam.md`)

1. *"Warlocks get two gold to stand still; I'll gladly take your silver!"* (Tips)
2. *"Asked for no ice? Too late — I'm a Frost Mage, I AM the ice."* (Running Jokes)
3. *"Unlike a Healthstone, my biscuits actually taste nice."* (Healthstone Aside)
4. *"Hot muffins, cold water, lukewarm jogging speed. On my way!"* (Orders)
5. *"Your courier is on foot — portals don't go to your doorstep."* (Orders)

---

## 3. Five Facts That Most Change the Design

1. **Casting, `/target`, and trade-accept can NEVER be automated; `C_TradeInfo.SetTradeMoney` is forbidden.**
   - *Design impact:* Every conjure cast, `/targetexact`, and `/click TradeFrameTradeButton` must sit on `WuberDriveButton` (`SecureActionButtonTemplate` created at `PLAYER_LOGIN`, edited only out of combat) and fire on a real hardware click. Gold is always typed by the customer; tips are advisory only.
   - *Source:* `Blizzard UI source: Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua:396-405, 450`; `TradeFrame.lua:21`; `TradeInfoDocumentation.lua:10-38`; `CODE-RULES.md:20-23`.
2. **Conjured items vanish after >15 minutes offline, cannot be mailed/AH'd/banked, and cap at 6 stacks (120 items) per trade.**
   - *Design impact:* Wuber must never persist conjured stock in SavedVariables across sessions (always re-scan live bags on login/`BAG_UPDATE_DELAYED`), and order steppers must cap at 6 total stacks per trade (`MAX_TRADABLE_ITEMS = 6`).
   - *Source:* `TradeFrame.lua:1-3` (`MAX_TRADE_ITEMS = 7`, `MAX_TRADABLE_ITEMS = 6`); `01-mage-facts.md` §1 (`wowpedia.fandom.com/wiki/Conjure_Water`, `Conjure_Food`).
3. **Customers can drink/eat 5 levels BEFORE a Mage learns the spell, and conjured food is restore-only (no "Well Fed") and Bread-only for Hunter pets.**
   - *Design impact:* A level 55 customer should be auto-matched to `Conjured Crystal Water` (made by a level 60 Mage), not capped to the customer's own class learn level. The menu must never promise "Well Fed", and the Hunter Pet Bread Basket must warn that only Bears, Boars, Crabs, and Wind Serpents eat Bread.
   - *Source:* `01-mage-facts.md` §3, §6, §7 (`classicdb.ch/?spell=10140`, `wowpedia.fandom.com/wiki/Pet_diet`).
4. **Conjured Mana Gems are Soulbound (`Unique` per tier) and CANNOT be traded.**
   - *Design impact:* Mana Gems must be excluded from the delivery menu entirely; only Water, Food, and (if present on 16001) Refreshment Table biscuits are deliverable.
   - *Source:* `01-mage-facts.md` §5 (`classicdb.ch/?spell=759`, `3552`, `10053`, `10054`).
5. **Customer map pins are new PII/stalking surface area; `Trust only the event sender` + opt-in pin scoping are mandatory.**
   - *Design impact:* `mapId, x, y` must require explicit per-order opt-in, be sent only via whisper (`O`) to the chosen Mage, stop immediately on cancel/timeout/delivery, and never be written to SavedVariables. All addon messages must stay `<= 250` bytes through `Wuber/Net/Transport.lua` (`NETK.BURST = 4`, `NETK.RATE = 1/s`).
   - *Source:* `04-voice-and-redteam.md` Part (b) #4, #8, #10; `Wuber/Net/Transport.lua`; `CODE-RULES.md`.

---

## 4. `UNVERIFIED` Facts the Maintainer Must Check in Game (WoW Forever 16001)

### From L1 (`01-mage-facts.md` — 8 rows flagged by `check-facts.py`)
1. **Yield scaling per cast:** Exact WoW Forever 16001 formula for items created per cast between learn level and level cap (base 2–10 scaling +2/level up to 20).
2. **`Conjure Water (Rank 8)`** — `Conjured Mountain Spring Water` (lvl 60 drink, lvl 65 mage, ~810 mana, 5,100 mana/30s): whether TBC Rank 8 is enabled on 16001.
3. **`Conjure Water (Rank 9)`** — `Conjured Glacier Water` (lvl 65 drink, lvl 70 mage, 885 mana, 7,200 mana/30s, Tome drop): whether TBC Rank 9 is enabled on 16001.
4. **`Conjure Food (Rank 8)`** — `Conjured Croissant` (lvl 65 eat, lvl 70 mage, 885 mana, 7,500 health/30s, Tome drop): whether TBC Rank 8 is enabled on 16001.
5. **`Ritual of Refreshment` (Mage Table)** — Whether `Ritual of Refreshment` / `Conjured Manna Biscuit` exists in the 16001 spellbook and requires 2x Arcane Powder.
6. **`Conjure Mana Emerald` (Rank 5)** — Whether TBC 3-charge Mana Emerald exists on 16001 (still Soulbound/non-tradeable if present).
7. **Water Ladder rows for R8 & R9** — Same TBC availability check as #2 and #3 above.

### From L2 & L4 (Client API & Sound Checks)
8. **Bag scan API (`02-flows.md`):** Whether `C_Container.GetContainerNumSlots`/`GetContainerItemID` or legacy `GetContainerNumSlots`/`GetItemCount` is active on 16001.
9. **Opening trade (`02-flows.md`):** Whether `InitiateTrade("target")` or `/trade` works from a secure macro click without taint on 16001.
10. **Auto-slotting trade items (`02-flows.md`):** Whether `PickupContainerItem` + `ClickTradeButton` is hardware-gated (recommended design keeps item placement manual either way).
11. **Coin clink sound (`04-voice-and-redteam.md`):** Whether `SOUNDKIT.LOOT_WINDOW_COIN_SOUND` (ID `120`) plays on 16001 (fallback: `W.SOUND.open` ID `850`).

---

## 5. Questions for the Fable Design Job (with Recommended Answers)

1. **Which delivery model should ship in 2.6.0: Standing Stock (Flow B), Cook-to-Order (Flow A), or Catering Table (Flow C)?**
   - **Recommended answer:** Ship **Flow B (Standing Stock)** as the primary mode with **Flow A (Cook-to-Order)** as automatic fallback when a customer needs a lower rank, and defer **Flow C (Catering Table)** behind a feature flag until `Ritual of Refreshment` is verified on 16001.
2. **Should Wuber Eats be enabled by default or opt-in in Settings?**
   - **Recommended answer:** **Customer browsing ON by default** (behind a visible "Eats" tab), **Mage courier mode OFF by default** until a Mage explicitly toggles **Open** (matching existing Warlock driver opt-in).
3. **Should Wuber ever auto-place conjured stacks into the trade window (`PickupContainerItem` + `ClickTradeButton`), even if 16001 allows it?**
   - **Recommended answer:** **No — keep item placement manual.** It avoids taint/hardware-gate edge cases, prevents accidental trades of wrong stacks, and keeps the trade flow 100% transparent for both players.
4. **How should customer map-pin privacy be enforced?**
   - **Recommended answer:** **Strict per-order opt-in:** pin is sent only in the `O` whisper to the selected Mage, cleared immediately on cancel/timeout/`TRADE_CLOSED`, and never written to SavedVariables (`04-voice-and-redteam.md` Red-Team #8).
5. **Should Wuber Eats reuse the existing `Net.Beacons` / `Net.Transport` channel and outbox, or open a separate channel?**
   - **Recommended answer:** **Reuse the exact same channel and `Wuber/Net/Transport.lua` outbox** (`E` beacon kind, `NETK.BEACON_EVERY = 60s`, `NETK.BEACON_GAP = 5s`, `NETK.BURST = 4`, `NETK.RATE = 1/s`) so total addon traffic stays within `docs/POLITE-SENDING.md` budgets.
6. **What new anti-abuse rules from L4 should be baked into the first slice?**
   - **Recommended answer:** Add the 4 `NEW RULE NEEDED` guards from L4: (1) max 1 active Eats order per customer + 30s cancel cooldown, (2) same-continent check + reject orders while customer is inside an instance, (3) strict ephemeral opt-in map pin, and (4) increment Served/rating counters only once per unique `orderId` after `TRADE_CLOSED`.
