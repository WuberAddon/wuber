# L3: The Wuber Eats Menu (Different Kinds of Water and Food)

Design for the Wuber Eats menu on WoW Forever (Interface 16001), built on two strictly separated layers:

1. **The REAL Layer** — exact conjured items, ranks, levels, and restore values from `docs/design/wuber-eats/ideas/01-mage-facts.md` (L1), grouped the way customers actually think, with a deterministic auto-level rule.
2. **The FLAVOUR Layer** — Wuber-only names, tags, and jokes that make conjured water and bread feel like a proper delivery menu without ever lying about what lands in the trade window.

> **Honesty & Hard-Rule Contract:**
> - Flavour names live **only** inside Wuber's UI (`W.L` localised strings). They never claim a different item, never promise "Well Fed" or extra buffs (conjured food is restore-only), and never promise one-click payment.
> - Every menu card shows an **honest one-line note** naming the real item and restore value in `T.C.muted` (`T.SIZE.sub`).
> - **Conjured Mana Gems** (Agate, Jade, Citrine, Ruby, and TBC Emerald) are **Soulbound** and self-only (L1 Section 5). They **never** appear on the delivery menu.
> - **Trade limits:** Up to **6 stacks (120 items)** per trade window (`MAX_TRADABLE_ITEMS = 6`; L1 Section 1). Conjured items expire after **>15 minutes offline** and cannot be mailed, auctioned, or banked.
> - **Payment:** Tips are suggestions only (`T.C.gold`). Wuber never calls `C_TradeInfo.SetTradeMoney`; the customer types the amount into the trade window by hand.

---

## 1. The REAL Layer (Exact L1 Data, Customer-Grouped)

### 1.1 Customer-First Menu Groups

Customers do not think in spell ranks; they think in what they are about to do. The REAL layer organises L1's exact items into six customer-facing groups:

| Customer Group | Who It Is For | Real L1 Items Included | Max Per Trade |
| :--- | :--- | :--- | :--- |
| **Thirsty Leveller's Water** ("water for a thirsty level 12 hunter") | Mana users levelling 1–54 (Hunters, Priests, Druids, Paladins, Shamans, Warlocks, low-level Mages) | Conjured Water (R1, lvl 1+), Conjured Fresh Water (R2, lvl 5+), Conjured Purified Water (R3, lvl 15+), Conjured Spring Water (R4, lvl 25+), Conjured Mineral Water (R5, lvl 35+), Conjured Sparkling Water (R6, lvl 45+) | 6 stacks (120) |
| **Endgame & Raid Hydration** | Level 55–70 healers and casters heading into dungeons or raids | Conjured Crystal Water (R7, lvl 55+), Conjured Mountain Spring Water (R8, lvl 60+, `UNVERIFIED` in 16001), Conjured Glacier Water (R9, lvl 65+, `UNVERIFIED` in 16001) | 6 stacks (120) |
| **Solo Grinding Food** | Warriors, Rogues, and Life-Tapping Warlocks levelling 1–54 | Conjured Muffin (R1, lvl 1+), Conjured Bread (R2, lvl 5+), Conjured Rye (R3, lvl 15+), Conjured Pumpernickel (R4, lvl 25+), Conjured Sourdough (R5, lvl 35+), Conjured Sweet Roll (R6, lvl 45+) | 6 stacks (120) |
| **Big Food for a Raid** | Level 55–70 players needing fast between-pull health recovery (restore-only, no Well Fed) | Conjured Cinnamon Roll (R7, lvl 55+), Conjured Croissant (R8, lvl 65+, `UNVERIFIED` in 16001) | 6 stacks (120) |
| **Hunter Pet Bread Basket** | Hunters with **Bread-eating pets only**: Bears, Boars, Crabs, and Wind Serpents (L1 Section 7). UI warns: *"Cats, Wolves, Raptors, and Owls will not eat conjured bread."* | Any Conjured Food rank (R1–R8) matching pet/owner level | 6 stacks (120) |
| **Mage Table Service** (`UNVERIFIED` in 16001) | Party/raid groups of 3+ (Mage + 2 clickers, 2x Arcane Powder) | Conjured Manna Biscuit via `Ritual of Refreshment` (lvl 70, 20 per click, health + mana, party/raid only; `UNVERIFIED` in 16001) | Table click (20/click) |

### 1.2 Exact Real Item Reference (Matched 1:1 to L1)

#### Water Ladder (L1 Sections 2 & 6)
Cast time: 3.0s. Stack size: 20. Tradeable: Yes (same faction, no party required). Logout expiry: >15 min offline.

| L1 Row ID | Spell & Rank | Exact Item Created | Min Level to Drink | Mage Level Learned | Restore Amount & Duration | Status in 16001 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `L1-W1` | Conjure Water (Rank 1) | Conjured Water | 1 | 4 | 151 mana over 18 sec | Verified (L1) |
| `L1-W2` | Conjure Water (Rank 2) | Conjured Fresh Water | 5 | 10 | 436 mana over 21 sec | Verified (L1) |
| `L1-W3` | Conjure Water (Rank 3) | Conjured Purified Water | 15 | 20 | 835 mana over 24 sec | Verified (L1) |
| `L1-W4` | Conjure Water (Rank 4) | Conjured Spring Water | 25 | 30 | 1,344 mana over 27 sec | Verified (L1) |
| `L1-W5` | Conjure Water (Rank 5) | Conjured Mineral Water | 35 | 40 | 1,992 mana over 30 sec | Verified (L1) |
| `L1-W6` | Conjure Water (Rank 6) | Conjured Sparkling Water | 45 | 50 | 2,934 mana over 30 sec | Verified (L1) |
| `L1-W7` | Conjure Water (Rank 7) | Conjured Crystal Water | 55 | 60 | 4,200 mana over 30 sec | Verified (L1) |
| `L1-W8` | Conjure Water (Rank 8, TBC) | Conjured Mountain Spring Water | 60 | 65 | 5,100 mana over 30 sec | `UNVERIFIED` (L1) |
| `L1-W9` | Conjure Water (Rank 9, TBC) | Conjured Glacier Water | 65 | 70 | 7,200 mana over 30 sec | `UNVERIFIED` (L1) |

#### Food Ladder (L1 Section 3)
Cast time: 3.0s. Stack size: 20. Tradeable: Yes. Well Fed: **No (restore-only)**. Hunter pet diet: **Bread**. Logout expiry: >15 min offline.

| L1 Row ID | Spell & Rank | Exact Item Created | Min Level to Eat | Mage Level Learned | Restore Amount & Duration | Status in 16001 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `L1-F1` | Conjure Food (Rank 1) | Conjured Muffin | 1 | 6 | 61 health over 18 sec | Verified (L1) |
| `L1-F2` | Conjure Food (Rank 2) | Conjured Bread | 5 | 12 | 243 health over 21 sec | Verified (L1) |
| `L1-F3` | Conjure Food (Rank 3) | Conjured Rye | 15 | 22 | 552 health over 24 sec | Verified (L1) |
| `L1-F4` | Conjure Food (Rank 4) | Conjured Pumpernickel | 25 | 32 | 874 health over 27 sec | Verified (L1) |
| `L1-F5` | Conjure Food (Rank 5) | Conjured Sourdough | 35 | 42 | 1,392 health over 30 sec | Verified (L1) |
| `L1-F6` | Conjure Food (Rank 6) | Conjured Sweet Roll | 45 | 52 | 2,148 health over 30 sec | Verified (L1) |
| `L1-F7` | Conjure Food (Rank 7) | Conjured Cinnamon Roll | 55 | 60 | 3,180 health over 30 sec | Verified (L1) |
| `L1-F8` | Conjure Food (Rank 8, TBC) | Conjured Croissant | 65 | 70 | 7,500 health over 30 sec | `UNVERIFIED` (L1) |

#### Refreshment Table (L1 Section 4)

| L1 Row ID | Spell | Exact Item Created | Min Level | Mage Level Learned | Restore Amount & Duration | Status in 16001 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `L1-T1` | Ritual of Refreshment (TBC 2.3) | Conjured Manna Biscuit | 65 (`UNVERIFIED`) | 70 | Health + mana (20 per table click; party/raid only) | `UNVERIFIED` (L1) |

### 1.3 Exact Auto-Level Selection Rule

When a customer opens Wuber Eats, the addon reads `UnitLevel("player")` (sanitised via `W.Num`) and automatically highlights the **highest rank the customer can legally consume**, filtered by what the chosen Mage actually advertises as available.

```lua
-- Exact deterministic rule (Lua 5.1):
-- Given:
--   customerLevel : integer >= 1 (from UnitLevel("player"))
--   category      : "water" | "food"
--   mageMaxRank   : highest rank the selected Mage advertises (optional; nil when browsing)
--   enableTBC     : boolean (true only if live client confirms TBC ranks on WoW Forever 16001)
--
-- Returns:
--   bestRow       : the highest-rank L1 row where row.minLevel <= customerLevel
--                   and (not mageMaxRank or row.rank <= mageMaxRank)
--                   and (not row.tbcOnly or enableTBC)
```

**Step-by-step resolution:**
1. Filter the ladder (`L1-W1..W9` for water, `L1-F1..F8` for food) to rows enabled on the live realm (exclude `tbcOnly` rows unless confirmed in the client).
2. Keep only rows where `row.minLevel <= customerLevel`.
3. If a specific Mage is selected, also require `row.rank <= mageMaxRank` (so a level 40 Mage offering up to Rank 5 is matched to Rank 5, not Rank 7).
4. Pick the row with the **highest `rank`** (equivalently, highest `minLevel`).
5. **Worked examples:**
   - **Level 12 Hunter** asks for water -> `minLevel <= 12` matches `L1-W1` (1) and `L1-W2` (5) -> auto-selects **`L1-W2` (`Conjured Fresh Water`, Rank 2, 436 mana / 21s)**.
   - **Level 55 Priest** asks for water -> `minLevel <= 55` matches up to `L1-W7` (55) -> auto-selects **`L1-W7` (`Conjured Crystal Water`, Rank 7, 4,200 mana / 30s)** — even though only a level 60 Mage can conjure it.
   - **Level 60 Warrior** asks for raid food (Classic 16001 cap) -> auto-selects **`L1-F7` (`Conjured Cinnamon Roll`, Rank 7, 3,180 health / 30s)**.

---

## 2. The FLAVOUR Layer (Wuber-Only Presentation)

The Flavour Layer wraps the REAL layer in a cheeky delivery-app menu. Every entry below is **strictly cosmetic inside Wuber**:
- **Never** claims a different item or extra stat buff.
- **Always** displays the **Honest Note** directly beneath the flavour description in `T.C.muted` (`T.SIZE.sub`).
- **Always** points to an exact L1 row ID and exact item name.

### 2.1 Menu Entries (22 Entries)

| # | Flavour Name | Tag(s) | One-Line Flavour Description | Honest One-Line Note (Shown in UI) | Exact L1 Row |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | **Tap Arcane (Still)** | `Still` · `Starter` | Unfiltered apprentice hydration, conjured three seconds ago in a mild panic. | Menu name only — you receive real **Conjured Water** (151 mana / 18s, lvl 1+). | `L1-W1` (Conjure Water R1) |
| 2 | **Dew of Elwynn** | `Still` · `Fresh` | Crisp enough to wake up a level 12 Hunter's mana bar before the next pull. | Menu name only — you receive real **Conjured Fresh Water** (436 mana / 21s, lvl 5+). | `L1-W2` (Conjure Water R2) |
| 3 | **Filtered Mana Mist** | `Purified` · `Everyday` | Twice-strained through a clean robe sleeve for discerning dungeon regulars. | Menu name only — you receive real **Conjured Purified Water** (835 mana / 24s, lvl 15+). | `L1-W3` (Conjure Water R3) |
| 4 | **Ancient Spring Reserve** | `Ancient Spring` · `Mid-Tier` | Tastes like a mountain brook that technically did not exist five seconds ago. | Menu name only — you receive real **Conjured Spring Water** (1,344 mana / 27s, lvl 25+). | `L1-W4` (Conjure Water R4) |
| 5 | **Arcane Mineral** | `Arcane Mineral` · `Crisp` | Rich in imaginary electrolytes and very real mana restoration. | Menu name only — you receive real **Conjured Mineral Water** (1,992 mana / 30s, lvl 35+). | `L1-W5` (Conjure Water R5) |
| 6 | **Dalaran Fizz** | `Sparkling` · `Lively` | Gently carbonated with leftover Frostbolt energy; zero calories, plenty of mana. | Menu name only — you receive real **Conjured Sparkling Water** (2,934 mana / 30s, lvl 45+). | `L1-W6` (Conjure Water R6) |
| 7 | **Mage-Brewed Reserve** | `Crystal` · `House Special` | Our flagship Dire Maul vintage — the bottle every raid healer asks for by name. | Menu name only — you receive real **Conjured Crystal Water** (4,200 mana / 30s, lvl 55+). | `L1-W7` (Conjure Water R7) |
| 8 | **Healer's Panic Six-Pack** | `Crystal` · `Bulk (120)` | Six full stacks for when the tank refuses to wait for you to sit down. | Menu name only — you receive 6x20 real **Conjured Crystal Water** (4,200 mana / 30s, lvl 55+). | `L1-W7` (Conjure Water R7) |
| 9 | **High-Altitude Spring** | `Mountain` · `TBC` | Bottled at Outland elevation for casters who burn through mana like parchment. | Menu name only — you receive real **Conjured Mountain Spring Water** (5,100 mana / 30s, lvl 60+; `UNVERIFIED` in 16001). | `L1-W8` (Conjure Water R8, `UNVERIFIED`) |
| 10 | **Frostbolt on the Rocks** | `Glacier` · `TBC` | Sub-zero hydration; no ice needed, the courier is the ice. | Menu name only — you receive real **Conjured Glacier Water** (7,200 mana / 30s, lvl 65+; `UNVERIFIED` in 16001). | `L1-W9` (Conjure Water R9, `UNVERIFIED`) |
| 11 | **Apprentice's Pocket Muffin** | `Bakery` · `Starter` | Slightly warm, faintly glowing, and gone if you log out for tea. | Menu name only — you receive real **Conjured Muffin** (61 health / 18s, lvl 1+; restore-only, no Well Fed). | `L1-F1` (Conjure Food R1) |
| 12 | **Goldshire Crust** | `Bakery` · `Everyday` | Honest white bread for honest solo grinding; butter not conjured. | Menu name only — you receive real **Conjured Bread** (243 health / 21s, lvl 5+; restore-only, no Well Fed). | `L1-F2` (Conjure Food R2) |
| 13 | **Darkshore Rye Loaf** | `Bakery` · `Hearty` | Dense enough to stop a Defias Pillager, soft enough to eat between pulls. | Menu name only — you receive real **Conjured Rye** (552 health / 24s, lvl 15+; restore-only, no Well Fed). | `L1-F3` (Conjure Food R3) |
| 14 | **Ironforge Pumpernickel** | `Bakery` · `Heavy` | Built for Warriors who pull three mobs and call it a warm-up. | Menu name only — you receive real **Conjured Pumpernickel** (874 health / 27s, lvl 25+; restore-only, no Well Fed). | `L1-F4` (Conjure Food R4) |
| 15 | **Artisan Arcane Sourdough** | `Bakery` · `Artisan` | Made from a 0-second starter culture; pairs well with Life Tap regret. | Menu name only — you receive real **Conjured Sourdough** (1,392 health / 30s, lvl 35+; restore-only, no Well Fed). | `L1-F5` (Conjure Food R5) |
| 16 | **Stormwind Sweet Roll** | `Bakery` · `Sweet` | Guard-approved pastry; please do not let anyone steal it. | Menu name only — you receive real **Conjured Sweet Roll** (2,148 health / 30s, lvl 45+; restore-only, no Well Fed). | `L1-F6` (Conjure Food R6) |
| 17 | **Stratholme Cinnamon Swirl** | `Bakery` · `Raid-Size` | Fresh from Archivist Galford's library — big health recovery for long raid nights. | Menu name only — you receive real **Conjured Cinnamon Roll** (3,180 health / 30s, lvl 55+; restore-only, no Well Fed). | `L1-F7` (Conjure Food R7) |
| 18 | **Warlock's Life-Tap Recovery** | `Bakery` · `Warlock Pick` | Because you tapped yourself to 12% health and the healer is looking away. | Menu name only — you receive real **Conjured Cinnamon Roll** (3,180 health / 30s, lvl 55+; restore-only, no Well Fed). | `L1-F7` (Conjure Food R7) |
| 19 | **Shattrath Flaky Croissant** | `Bakery` · `TBC` | Eighty-four arcane layers of pure between-pull recovery. | Menu name only — you receive real **Conjured Croissant** (7,500 health / 30s, lvl 65+; restore-only, `UNVERIFIED` in 16001). | `L1-F8` (Conjure Food R8, `UNVERIFIED`) |
| 20 | **Bear & Boar Bread Basket** | `Pet-Safe Bread` · `Hunter` | Crunch-free loaf for Bears, Boars, Crabs, and Wind Serpents (cats will judge you). | Menu name only — you receive real **Conjured Bread** (243 health / 21s, lvl 5+; Bread diet only). | `L1-F2` (Conjure Food R2) |
| 21 | **Good-Boy Pumpernickel** | `Pet-Safe Bread` · `Hunter` | Keeps a mid-level Boar loyal without emptying your quiver budget. | Menu name only — you receive real **Conjured Pumpernickel** (874 health / 27s, lvl 25+; Bread diet only). | `L1-F4` (Conjure Food R4) |
| 22 | **The Party Buffet Table** | `Table Service` · `TBC` | Two volunteers click the portal, everybody eats — no trade window required. | Menu name only — casts **Ritual of Refreshment** for **Conjured Manna Biscuit** (party/raid only; `UNVERIFIED` in 16001). | `L1-T1` (Ritual of Refreshment, `UNVERIFIED`) |

---

## 3. The Specials Board (Dynamic With the Real Game)

A compact top banner on the Wuber Eats page (`T.Card`, `T.C.panel` with `T.C.accent` tag pill) that rotates its **flavour copy and featured real-layer shortcut** based on live, read-only game state — never inventing items or buffs:

| Live Game Trigger | How Wuber Detects It (Read-Only) | Specials Board Headline & Featured Shortcut |
| :--- | :--- | :--- |
| **Raid Night** | Player is in a raid group (`IsInRaid()`) or server time is Wed/Sun 19:00–23:00 | *"Raid Night Rush: Healers drink first."* Highlights **Healer's Panic Six-Pack** (`L1-W7`, 6 stacks) + **Stratholme Cinnamon Swirl** (`L1-F7`). |
| **Rainy / Damp Zone** | `GetRealZoneText()` matches wet zones (Stranglethorn Vale, Swamp of Sorrows, Dustwallow Marsh, Wetlands, Feralas) | *"Damp out there — warm up with fresh bread."* Highlights the player's auto-level **Bakery** item (`L1-F1..F8`) with a cosy flavour tag. |
| **Desert / Hot Zone** | `GetRealZoneText()` matches Tanaris, Silithus, Blasted Lands, Badlands, Thousand Needles | *"Heatwave Hydration: Double-stack water."* Highlights the player's auto-level **Water** (`L1-W1..W9`) defaulted to 2 stacks (40). |
| **Snowy Zone** | `GetRealZoneText()` matches Dun Morogh, Winterspring, Alterac Mountains | *"Naturally chilled — no Frostbolt required."* Highlights **Dalaran Fizz** (`L1-W6`) or auto-level water. |
| **In-Game Holidays** | Calendar / local date window (Winter Veil, Brewfest, Hallow's End, Midsummer, Lunar Festival) | Seasonal flavour banner only (e.g., Winter Veil: *"Greatfather's Cinnamon Swirl"* -> `L1-F7`; Brewfest: *"Designated Driver's Still Water"* -> auto-level water). |
| **Dungeon Entrance / City Hub** | Player in Stormwind, Ironforge, Orgrimmar, Undercity, or outside an instance portal | *"Express Curbside Drop-Off."* Highlights quick 2-stack water + 1-stack food combo (3 trade slots). |

---

## 4. "Water Sommelier" Mode

An optional, off-by-default toggle in Wuber Eats settings (`Sommelier mode: tasting notes & class pairings`). When enabled:

- **Tasting Notes:** Each water card expands by one quiet line (`T.C.muted`, `T.SIZE.sub`) with a playful "terroir" note (e.g., for `L1-W7`: *"Nose: crisp Dire Maul ozone. Palate: 4,200 mana over 30 seconds. Finish: vanishes if you log out for 15 minutes."*).
- **Class Pairing Badge:** Reads `UnitClass("player")` to show a gentle pairing tag:
  - Priest / Druid / Paladin / Shaman -> *"Pairs well with chain-pulling tanks."*
  - Warlock -> *"Recommended alongside one stack of Bread for Life Tap."*
  - Hunter -> *"Light hydration; add Bread only if your pet is a Bear, Boar, Crab, or Wind Serpent."*
  - Warrior / Rogue -> *"You do not need water — switching your pairing to Bakery."* (Auto-focuses the Food group.)
- **"Sommelier's Pick" Button:** One click pre-fills the order form with the exact **REAL auto-level rule** (Section 1.3). It never overrides level rules and always keeps the honest item name visible.

---

## 5. Rank-Appropriate Tip Suggestions

Wuber Eats plays on the joke that Warlocks earn ~2g a summon while Mage couriers run across town for ~50s. Tip suggestions are **advisory text only** (`T.C.gold`, `T.SIZE.price`), never enforced and never auto-filled into the trade window (`C_TradeInfo.SetTradeMoney` is forbidden).

| Tier | Real Item Ranks | Suggested Base Tip (1–2 stacks) | Bulk Tip (3–6 stacks, up to 120 items) | Travel / Express Add-On |
| :--- | :--- | :--- | :--- | :--- |
| **Starter (lvl 1–14)** | `L1-W1..W2`, `L1-F1..F2` | **5s – 15s** (or "Pay what you can") | **15s – 25s** | +10s if Mage travels out of a capital |
| **Mid-Level (lvl 15–44)** | `L1-W3..W5`, `L1-F3..F5` | **20s – 35s** | **35s – 50s** | +15s for cross-zone delivery |
| **High-Level (lvl 45–54)** | `L1-W6`, `L1-F6` | **35s – 50s** | **50s – 75s** | +25s for remote zone / dungeon entrance |
| **Endgame Classic (lvl 55–60)** | `L1-W7`, `L1-F7` | **50s** (the signature Wuber Eats fare) | **75s – 1g** | +25s–50s for raid entrance drop-off |
| **TBC Endgame (lvl 60–70, `UNVERIFIED`)** | `L1-W8..W9`, `L1-F8`, `L1-T1` | **75s – 1g** | **1g – 1g 50s** | +50s for Outland travel (or 2x Arcane Powder note for `L1-T1`) |

- **UI copy rule:** Every tip pill carries a tooltip (`T.Tip`): *"Suggested tip only. Type your chosen amount into the trade window yourself."*
- **Free / Goodwill option:** Mages can toggle *"On the house (0s)"* on their driver card, matching Wuber's existing free-ride support.

---

## 6. Lower-Level Customer Handling

Because conjured water and food enforce a strict minimum level to consume, Wuber Eats prevents wasted trips in three places:

1. **While browsing (auto-clamped):**
   - The auto-level rule (Section 1.3) pre-selects the highest usable rank (`minLevel <= customerLevel`).
   - Higher ranks remain visible if the customer expands *"All ranks"*, but are dimmed (`T.C.offText`) with a red level badge (`T.C.red`): **`Needs lvl 55`**. The order button is disabled for unusable ranks with a tooltip explaining why.
2. **When a Mage only stocks a higher rank:**
   - If a level 42 customer picks a level 60 Mage who only has `L1-W7` (`Conjured Crystal Water`, lvl 55+) pre-conjured in bags, Wuber shows an inline warning card (`T.C.red`) **before** the order is sent:
     - *"You are level 42. Conjured Crystal Water needs level 55. Ask this Mage to conjure **Conjured Mineral Water (Rank 5, lvl 35+)** instead?"*
   - One tap switches the order to `L1-W5` so the Mage knows to conjure Rank 5 before travelling. If the Mage declines or does not know a lower rank, the order never dispatches.
3. **The "5-Levels-Ahead" Perk (L1 Section 6):**
   - In Classic/TBC, customers can drink water **5 levels before** a Mage can conjure it (e.g., a level 55 player can drink `L1-W7` `Conjured Crystal Water`, which requires a level 60 Mage).
   - Even a level 55 Mage benefits from ordering `L1-W7` from a level 60 Wuber Eats courier — Wuber highlights this honestly as *"Top rank usable at your level (conjured by a lvl 60 Mage)"*.
