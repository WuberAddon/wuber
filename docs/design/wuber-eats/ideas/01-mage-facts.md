# L1: What a Mage Can Really Make (WoW Forever, Interface 16001)

Fact sheet for Wuber Eats covering every Mage conjure spell, item rules, class/pet needs, the water ladder, and client/addon boundaries on WoW Forever (Interface 16001, Classic/TBC-era client).

> **Note on WoW Forever (16001) vs. Classic/TBC:** Interface 16001 runs on a modernised Classic/TBC-era client. Classic Era (1–60) spells are standard; TBC (65–70) ranks and `Ritual of Refreshment` exist in TBC-era data, but whether WoW Forever enables level 61–70 content or customizes conjured yields is marked `UNVERIFIED` until confirmed in the live client.

---

## 1. General Conjured Item & Trading Rules

| Fact | Detail | Source |
| :--- | :--- | :--- |
| Conjured water & food stack size | 20 per bag slot | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Conjured item logout expiry | Disappears if the character stays logged out for more than 15 minutes | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Conjured water & food binding | Not soulbound; freely tradeable to any same-faction player via the trade window (party not required) | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Conjured water & food in mail/AH/bank | Cannot be mailed, auctioned, or stored in a guild bank; disappears after 15 min offline | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Conjured food buff type | Restore-only (health over time while sitting); never grants "Well Fed" | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Conjured water/food tick interval | Restores health/mana in periodic ticks while seated (3-second ticks in Classic/TBC) | web: https://wowpedia.fandom.com/wiki/Drink |
| Conjured Mana Gems binding | Soulbound (Conjured, Unique per gem name); cannot be traded to other players | web: https://wowpedia.fandom.com/wiki/Conjure_Mana_Gem |
| Trade window item slots | 7 total slots (`MAX_TRADE_ITEMS = 7`): 6 tradable item slots (`MAX_TRADABLE_ITEMS = 6`, up to 120 water/food per trade) + 1 "Will not be traded" enchant slot (`TRADE_ENCHANT_SLOT = 7`) | Blizzard UI source: Interface/AddOns/Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:1-3 |
| Trade money input frame | `TradePlayerInputMoneyFrame:SetForbidden()` prevents addon tampering with the player's gold input | Blizzard UI source: Interface/AddOns/Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:21 |
| Yield scaling per cast | Base cast creates 2–10 items at the minimum learn level, scaling up by +2 per character level above learn level to a cap of 20 per cast (exact WoW Forever 16001 formula) | UNVERIFIED |

---

## 2. Conjure Water (All Ranks)

Cast time: **3.0 sec** for all ranks. Stack size: **20**. Tradeable: **Yes**. Logout expiry: **>15 min offline**.

| Rank | Mage Level Learned | Item Created | Min Level to Drink | Items / Cast (at learn -> cap) | Mana Cost | Restore Amount & Duration | How Learned | Source |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Rank 1 | 4 | Conjured Water | 1 | 2 -> 20 | 30 | 151 mana over 18 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 2 | 10 | Conjured Fresh Water | 5 | 2 -> 20 | 60 | 436 mana over 21 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 3 | 20 | Conjured Purified Water | 15 | 2 -> 20 | 180 | 835 mana over 24 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 4 | 30 | Conjured Spring Water | 25 | 2 -> 20 | 300 | 1,344 mana over 27 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 5 | 40 | Conjured Mineral Water | 35 | 2 -> 20 | 420 | 1,992 mana over 30 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 6 | 50 | Conjured Sparkling Water | 45 | 2 -> 20 | 600 | 2,934 mana over 30 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 7 | 60 | Conjured Crystal Water | 55 | 10 -> 20 | 780 | 4,200 mana over 30 sec | Quest *Arcane Refreshment* (Dire Maul) in Classic; Trainer in TBC | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Rank 8 (TBC) | 65 | Conjured Mountain Spring Water | 60 | 10 -> 20 | ~810 | 5,100 mana over 30 sec | Mage Trainer (TBC); availability on WoW Forever 16001 | UNVERIFIED |
| Rank 9 (TBC) | 70 | Conjured Glacier Water | 65 | 20 | 885 | 7,200 mana over 30 sec | Tome of Conjure Water IX (Outland drop); availability on WoW Forever 16001 | UNVERIFIED |

---

## 3. Conjure Food (All Ranks)

Cast time: **3.0 sec** for all ranks. Stack size: **20**. Tradeable: **Yes**. Well Fed: **No (restore-only)**. Counts as **Bread** for Hunter pets. Logout expiry: **>15 min offline**.

| Rank | Mage Level Learned | Item Created | Min Level to Eat | Items / Cast (at learn -> cap) | Mana Cost | Restore Amount & Duration | How Learned | Source |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Rank 1 | 6 | Conjured Muffin | 1 | 2 -> 20 | 60 | 61 health over 18 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 2 | 12 | Conjured Bread | 5 | 2 -> 20 | 105 | 243 health over 21 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 3 | 22 | Conjured Rye | 15 | 2 -> 20 | 180 | 552 health over 24 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 4 | 32 | Conjured Pumpernickel | 25 | 2 -> 20 | 285 | 874 health over 27 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 5 | 42 | Conjured Sourdough | 35 | 2 -> 20 | 420 | 1,392 health over 30 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 6 | 52 | Conjured Sweet Roll | 45 | 2 -> 20 | 585 | 2,148 health over 30 sec | Mage Trainer | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 7 | 60 | Conjured Cinnamon Roll | 55 | 10 -> 20 | 705 | 3,180 health over 30 sec | Tome of Conjure Food VII (Stratholme, Archivist Galford) | web: https://wowpedia.fandom.com/wiki/Conjure_Food |
| Rank 8 (TBC) | 70 | Conjured Croissant | 65 | 20 | 885 | 7,500 health over 30 sec | Tome of Conjure Food VIII (Outland drop); availability on WoW Forever 16001 | UNVERIFIED |

---

## 4. Ritual of Refreshment (Mage Table)

| Fact | Detail | Source |
| :--- | :--- | :--- |
| Spell name & era | `Ritual of Refreshment` (introduced in TBC Patch 2.3; level 70) | web: https://wowpedia.fandom.com/wiki/Ritual_of_Refreshment |
| Requirements | Casting Mage + 2 party/raid members clicking the portal; Reagent: 2x Arcane Powder | web: https://wowpedia.fandom.com/wiki/Ritual_of_Refreshment |
| Mana cost & duration | 80% of base mana; table lasts 3 minutes or 50 charges | web: https://wowpedia.fandom.com/wiki/Ritual_of_Refreshment |
| Item created | `Conjured Manna Biscuit` (stack of 20 per click; restores both health and mana; party/raid members only via table click) | web: https://wowpedia.fandom.com/wiki/Ritual_of_Refreshment |
| Availability in WoW Forever 16001 | Whether `Ritual of Refreshment` / `Conjure Refreshment` exists in the WoW Forever 16001 spellbook | UNVERIFIED |

---

## 5. Conjure Mana Gems (Self-Only, Non-Tradeable)

Cast time: **3.0 sec**. Stack size: **1 (Unique per gem name)**. Tradeable: **No (Soulbound)**. Logout expiry: **>15 min offline**. A Mage can hold one of each gem tier simultaneously.

| Spell / Gem | Rank | Mage Level Learned | Charges | Mana Restored | Mana Cost | Tradeable | Source |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Conjure Mana Agate | 1 | 28 | 1 | 390–410 | ~75% base mana | No (Soulbound) | web: https://wowpedia.fandom.com/wiki/Conjure_Mana_Gem |
| Conjure Mana Jade | 2 | 38 | 1 | 585–615 | ~75% base mana | No (Soulbound) | web: https://wowpedia.fandom.com/wiki/Conjure_Mana_Gem |
| Conjure Mana Citrine | 3 | 48 | 1 | 829–871 | ~75% base mana | No (Soulbound) | web: https://wowpedia.fandom.com/wiki/Conjure_Mana_Gem |
| Conjure Mana Ruby | 4 | 58 | 1 | 1,073–1,127 | ~75% base mana | No (Soulbound) | web: https://wowpedia.fandom.com/wiki/Conjure_Mana_Gem |
| Conjure Mana Emerald (TBC) | 5 | 68 | 3 | 2,340–2,460 per charge | ~75% base mana | No (Soulbound); availability on WoW Forever 16001 | UNVERIFIED |

---

## 6. Water Ladder (Every Water Tier & Level It Works From)

| Buyer Level | Best Conjured Water | Mage Level Required to Make It | Mana Restored | Notes | Source |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 1–4 | Conjured Water (Rank 1) | 4 | 151 / 18s | Usable at level 1 | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 5–14 | Conjured Fresh Water (Rank 2) | 10 | 436 / 21s | 5 levels ahead of Mage learn level | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 15–24 | Conjured Purified Water (Rank 3) | 20 | 835 / 24s | 5 levels ahead of Mage learn level | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 25–34 | Conjured Spring Water (Rank 4) | 30 | 1,344 / 27s | 5 levels ahead of Mage learn level | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 35–44 | Conjured Mineral Water (Rank 5) | 40 | 1,992 / 30s | 5 levels ahead of Mage learn level | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 45–54 | Conjured Sparkling Water (Rank 6) | 50 | 2,934 / 30s | 5 levels ahead of Mage learn level | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 55–59 (60 in Classic) | Conjured Crystal Water (Rank 7) | 60 | 4,200 / 30s | Top Classic Era water; requires Dire Maul quest in Classic | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| 60–64 (TBC) | Conjured Mountain Spring Water (Rank 8) | 65 | 5,100 / 30s | TBC only; WoW Forever 16001 availability | UNVERIFIED |
| 65–70 (TBC) | Conjured Glacier Water (Rank 9) | 70 | 7,200 / 30s | TBC tome drop; WoW Forever 16001 availability | UNVERIFIED |

---

## 7. What Each Class Needs (Drinkers, Eaters & Hunter Pets)

| Class | Needs Water? | Needs Food? | Notes | Source |
| :--- | :--- | :--- | :--- | :--- |
| Mage | Yes (makes own) | Yes (makes own) | Rarely buys unless low-level buying higher-rank water | web: https://wowpedia.fandom.com/wiki/Conjure_Water |
| Priest | Yes (heavy) | Low (self-heals) | Primary water buyer in dungeons/raids | web: https://wowpedia.fandom.com/wiki/Class |
| Warlock | Yes (medium) | Yes (Life Tap) | Eats food after Life Tap or drinks water | web: https://wowpedia.fandom.com/wiki/Class |
| Druid | Yes (heavy for healer/caster) | Low (self-heals) | Water buyer for Resto/Balance | web: https://wowpedia.fandom.com/wiki/Class |
| Paladin | Yes (heavy for healer) | Low (self-heals) | Water buyer for Holy/Prot/Ret | web: https://wowpedia.fandom.com/wiki/Class |
| Shaman | Yes (heavy) | Low (self-heals) | Water buyer across all specs | web: https://wowpedia.fandom.com/wiki/Class |
| Hunter | Yes (medium) | Yes (self + bread-eating pets) | Conjured food counts as **Bread**: feeds Bears, Boars, Crabs, and Wind Serpents only (Cats/Wolves/Raptors/Owls/etc. do NOT eat Bread) | web: https://wowpedia.fandom.com/wiki/Pet_diet |
| Warrior | No (Rage) | Yes (heavy while soloing) | Food-only buyer | web: https://wowpedia.fandom.com/wiki/Class |
| Rogue | No (Energy) | Yes (medium) | Food-only buyer | web: https://wowpedia.fandom.com/wiki/Class |

---

## 8. Protected Actions (What Can ONLY Be Done By Hand)

| Action | Can Addon Do It Automatically? | Exact Rule / Boundary | Source |
| :--- | :--- | :--- | :--- |
| Casting Conjure Water / Food / Gems | **No** | `CastSpellByID` and `CastSpellByName` are protected; only executable via `SECURE_ACTIONS.spell` / `SECURE_ACTIONS.macro` on a real hardware click of a secure button created out of combat | Blizzard UI source: Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua:396-405 |
| Casting from Spellbook | **No** | `C_SpellBook.CastSpellBookItem` requires untainted execution (`SecretArguments = "AllowedWhenUntainted"`) | Blizzard UI source: Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua:21-31 |
| Running macros / `/target` / chat | **No** | `SECURE_ACTIONS.macro` requires a real hardware click; no `SendChatMessage` from addon code | Blizzard UI source: Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua:450 |
| Putting gold in the trade window | **No (Forbidden)** | `C_TradeInfo.SetTradeMoney`, `AddTradeMoney`, and `PickupTradeMoney` have `HasRestrictions = true`, and Wuber explicitly forbids `C_TradeInfo.SetTradeMoney` — the player must type the gold amount | Blizzard UI source: Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeInfoDocumentation.lua:10-38 |
| Accepting a trade | **No** | Trade-accept happens only on a real hardware click; never one-click automated payment | Repo doc: CODE-RULES.md:20-23 |
| Sending/attaching mail or COD | **No (Wuber rule)** | `SetSendMailMoney`, `SetSendMailCOD`, `SendMail`, `ClickSendMailItemButton` are forbidden in Wuber | Repo doc: tools/forbidden.lua:49-56 |
