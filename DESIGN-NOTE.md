# Next Stop Pop-up & Ride Home Cleanup — Design Note

## Core Principle

A player should only be interrupted with a summon offer when **all three** are true:
1. Their guide, waypoint arrow, or map pin just moved them to a **genuinely far** next step (a summon saves at least 2 minutes — `WORTH_SECONDS = 120` — or it is a multi-leg cross-zone/cross-continent travel step whose final destination is known).
2. An **open Wuber driver under the player's price limit** can summon them to that **final destination** right now (never a departure flight master, dock, or zeppelin tower).
3. The player is in a calm moment where a ride offer is useful rather than distracting.

When no open driver can take the player there, **nothing is shown anywhere** — not a pop-up, not a quest row, not a `"nobody yet"` hint, not a quest-labelled tile on `Where to?`, and not an empty card.

## When It Helps vs. When It Is Noise

| Situation | Decision | Why |
|---|---|---|
| **Login or `/reload`** | **Noise (block)** | Addons restore their last saved step at login; offering a ride immediately feels like spam. Enforce a 10 s login/reload grace (`NEXT_STOP_LOGIN = 10`), reject any target with `since == nil`, reject any target whose `since` falls within 10 s of login, and show zero quest/guide rows on Ride home when no driver can summon. |
| **Just after a summon completes** | **Noise (block 10 min)** | Right after landing from a paid summon, the player's guide advances to the turn-in or nearby step. Popping another summon card seconds later feels pushy and tone-deaf. Start a **10-minute post-summon quiet cooldown** (`NEXT_STOP_AFTER_SUMMON = 600`) whenever a ride reaches `arrived`, `paying`, or `done`. |
| **Levelling inside one zone** | **Noise unless far** | Most quest steps in the current zone are a short walk or mount ride. `Net.Heading` already drops same-place steps and ignores a guide's `far` flag/seconds on the player's own map unless `W.TravelSaved(place) >= 120`. |
| **In a capital or hub** | **Noise unless advancing far** | Standing in Orgrimmar or Ironforge with a quest log full of zones and a Hearthstone on cooldown should never fill Ride home with `"4 quests · Tanaris · nobody yet"` rows. Only a new far guide step out of the capital with an open driver triggers an offer. |
| **After clicking "Not now"** | **Noise (silence + 15 min quiet)** | "Not now" means the player prefers to travel on their own for this stretch. Hide the card, silence that destination for the rest of the session (`ns.dismissed[pk] = true`), **and** start a **15-minute global quiet cooldown** (`NEXT_STOP_DISMISS_QUIET = 900`) across all destinations so another town does not immediately pop up 5 minutes later. |
| **Same destination again later** | **Noise (once per session)** | Showing the same destination twice in one play session turns a helpful prompt into nagging. Record `ns.shownPlaces[pk]` and offer each destination **at most once per session** (unless explicitly forced by a layout check or Lab check). |
| **Combat, instance, BG, raid, arena, scenario** | **Unsafe / noise (block & hide)** | Never interrupt a fight or instanced activity. Check `W.InCombat()`, `InCombatLockdown()`, `W.InInstance()`, `IsInRaid()`, and `IsInInstance()` covering `party`, `raid`, `pvp`, `arena`, and `scenario`. |
| **Group already being summoned / riding / driving** | **Noise (block & hide)** | Never offer a summon while a summon confirm popup is active (`C_SummonInfo.GetSummonConfirmTimeLeft() > 0`), while a raid summon runner is active or queued (`UI.RaidHere()` / `W.Drive.RaidHere()`), while already riding/booking (`rideActive` / `bs.active`), or while actively driving an open shift (`DR.IsOpen()` / `DR.Selling()` / `DR.RaidOn()`). |
| **Dead, ghost, cinematic, Wuber open, another card up** | **Noise (block & hide)** | Defer until the player is alive, out of cinematics, has no other self-appearing Wuber card up, and has closed the Wuber window. |
| **Global pacing caps** | **Prevent guide-hop spam** | Keep at most **1 pop-up per 5 min** (`NEXT_STOP_COOLDOWN = 300`), **5 per hour** (`NEXT_STOP_HOUR = 5`), **60 s auto-fade** (`NEXT_STOP_TTL = 60`), and **5 s event settle** (`NEXT_STOP_SETTLE = 5`). |

## Pop-up Look, Content & Actions

- **Theme-aware surface (Daylight UI safe):** Replace the hardcoded dark fill `{ 0.09, 0.08, 0.17, 0.97 }` in `buildNextStopCard()` with `T.Card(f, ..., { colour = "card", radius = 14, border = "accent", solid = true })`, a visible 1 px theme-aware edge (`T.Rounded` using `"accent"`), and a `W.Listen("THEME", ...)` repaint handler so Daylight, Parchment, Rose, Daylight Deluxe, and every dark theme render crisp, high-contrast surfaces and ink.
- **Content:** Place, driver short name, price, and estimated summon wait from `UI.SummonWait(d)` — e.g. `"Next stop Gadgetzan? Mia summons there · 50s · about 30 sec."` — staying concise and **never naming Polestar** or any other guide addon.
- **Buttons:**
  - **Summon me:** Hides the pop-up and opens the normal booking screen (`UI.Show("place", place)`). Does **not** arm `UI.ArmPlaceRequest` and books or sends **nothing** by itself.
  - **Not now:** Hides the pop-up, silences that destination for the session, and starts the 15-minute global quiet cooldown.
- **Setting:** Controlled by `W.db.nextStop` (`"Next stop rides"`, default `true`), with localized strings in all 9 languages.

## Inside the Wuber Window (Clutter Removal Choice)

- **Multi-row quest/guide clutter is removed.** Ride home no longer renders quest-log counts, standalone hand-in rows, Hearthstone cooldown rows, or `"nobody yet"` rows.
- **`Where to?` (Simple mode)** no longer writes quest, hand-in, or Hearthstone labels onto place tiles, and never injects unserved quest zones into the quick-place grid.
- **Choice for when a summon *is* possible:** Keep **at most one small `"Summon me to <place>"` row** inside Ride home's existing `s.forYou` slot, strictly gated by the same eligibility rules as the pop-up (current `Heading` next-stop step only, open driver within price cap, not already there, not in combat/instance/riding/driving/summon-waiting, `W.db.nextStop ~= false` and `W.db.suggestions ~= false`, not dismissed today). Clicking it opens `UI.Show("place", place)`. When a summon is possible, the pop-up is the primary place it appears (outside the window); inside the window there is at most that one clean action button and zero quest text. For `Where to?`, a summon-possible next-stop place may sort into the plain quick-place tiles with its **plain place name only** (zero quest/guide words).
- **`W.ForYou()` API** in `Wuber/Net/ForYou.lua` remains intact so lower-level callers and Net tests stay compatible; the UI (`UI.Rider.Cards` and `UI.Rider.Home`) is what filters out all quest/guide clutter and unserved entries.

## Guide Coverage & Final Destination Rule

- `Wuber/Net/Heading.lua` reads **Polestar**, **Shortest Path Forever (SPF)**, **RestedXP (RXP)**, **TomTom**, and the **world map pin** (with a slot for Guidelime).
- On multi-leg travel steps (flight, boat, zeppelin, airship, tram, portal, hearth, teleport), Polestar checks `Target().final` if provided, then `Nav.GetRoute()`'s final leg, then `Engine.GetWaypoint()`; if an unresolved travel step has no `next` leg, it returns `nil` rather than offering the departure flight master or dock.
- RXP skips departure arrows for `fly`, `zone`, `zoneskip`, `hs`, and `deathskip` steps and only emits a destination when uniquely known (or bind location when Hearthstone cooldown >= 2 min).
- SPF uses `j.goal` directly. TomTom and map pin mark spots with a 10-minute freshness limit (`NEXT_STOP_MARK = 600`).
