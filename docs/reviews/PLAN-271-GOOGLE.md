# Wuber 2.7.1 Independent Review & Plan

Baseline inspected: `origin/main` (`1c8551a`) plus open 2.7.0 pull requests (`#810`, `#811`, `#879`, `#883`, `#884`, `#886`, `#892`, `#911`, `#919`, `#924`, `#937`, `#940`, `#942`, etc.) and open/closed GitHub issues (`#837`, `#841`, `#862`, `#920`).

---

## 1. Plain English First (The Top 10 for 2.7.1)

| # | What to do | Why a player feels it | Size | Risk |
|---|---|---|---|---|
| 1 | **Fix Alliance fallback capitals on Home (`"A"` vs `"Alliance"`)** | Alliance riders with no usual/watched place currently get Horde capitals (`Orgrimmar`, `Undercity`, `Thunder Bluff`) suggested instead of Stormwind/Ironforge/Darnassus. | S | Low |
| 2 | **Reset rider portal state when a summon fails before `CONFIRM_SUMMON`** | When a clicker moves mid-cast, the rider stays stuck on "The portal is up" for up to 5 minutes and cannot rebook cleanly. | S | Low |
| 3 | **Finish "Last Ride" thank-you & auto-remove before closing (#920)** | Drivers using Last Ride mode won't have the shift close before thanking and removing the final paying rider. | S | Low |
| 4 | **Clarify "Best hour" vs "Top window" on Earnings & Shift Complete** | Drivers comparing Shift Complete's "Best hour" (raw gold in one hour) with Earnings' "Top window" (3-hour g/h) and heatmap won't get conflicting answers. | S | Low |
| 5 | **Add a one-click "Turn off effects" link on portal FX / `/wuber fx off`** | Players startled by full-screen portal/celebration effects can turn them off immediately without hunting through Settings > Sound and effects. | S | Low |
| 6 | **Explain per-PC summon counts & add a simple DB export/import string** | Players switching between two PCs understand why counts differ and can copy their stats/log if they want. | M | Low |
| 7 | **Lazy-build non-secure UI screens after `PLAYER_LOGIN`** | Cuts login CPU/memory spikes (currently ~3,050 widgets and 61,500 API calls at login) so zoning/logging in feels snappier. | L | Med |
| 8 | **Trim `Forms.lua` `collectRows` and `Places.lua` Trade-chat scan** | Removes the remaining ~45% CPU hot spots on busy driver evenings (building on `#884` and `#886`). | M | Med |
| 9 | **Split `Home.lua`, `RingList.lua`, `Draw.lua`, `Queue.lua`, `Rows.lua` below 1,500 lines** | Eliminates `check.lua` 2,000-line cap failures (and `Home.lua:1018`'s 55-upvalue warning) that block unrelated PRs and make bug fixes fragile. | M | Low |
| 10 | **Close the top fake-game API gaps (`PARTY_INVITE_REQUEST`, Trade, `C_Spell`)** | Stops tests from passing against wrong Blizzard 1.60.1 return shapes and reduces real-game surprises. | M | Low |

---

## 2. Full Ranked List with Evidence

### Lens 1: Players (14 Dec Reports, Open Issues, and Guides)

#### Status of 14 Dec Reports Against 2.7.0 Open PRs
1. **Driver's "underpaid" prompt ignored its own switch** — **Mostly fixed in 2.7.0 (`#918` merged, `#937` open).**
   - `#918` (`63fe455`) fixed `DR.SettleShort()` (`Wuber/Drive/Trade.lua:199-207`) and `o.remindPay ~= false` (`Wuber/Drive/Chat.lua:575-583`) so toggling "Count a smaller payment as paid" settles existing/reloaded short rides and `/wuber drive remind off` suppresses the `"short"` whisper. `#937` adds honest money-edge tests.
   - **2.7.1 follow-up:** Merge `#937`; no further code change needed unless real-game play surfaces another edge.
2. **Crew owner with many alts got offers naming offline characters & first-word names** — **Mostly fixed in 2.7.0 (`#924` open).**
   - `#924` uses full names for crew offers/lists/toasts, hides `"No player named ... is currently playing"` for Wuber's own crew whispers, skips characters shown offline in group/friends/guild, and paces offers (4 at once, then 1/s).
   - **2.7.1 follow-ups:** Guild roster cache in WoW can be stale, and `"heard by"` / `"You (name)"` in the raid picker (`Wuber/UI/Driver/Wizard.lua:769`, `Wuber/UI/Driver/Rows.lua:1158`) still use `short()`.
3. **Rider whose summon failed (clicker moved) was stuck on "summon is there", couldn't rebook, and was refused as "blocked" after leaving** — **Partially fixed in `#940`; core gap remains for 2.7.1.**
   - `#940` clears the 30-minute hold after a finished/accepted ride or hand invite and adds `"helper"`, `"crew"`, and `"hold"` decline reasons.
   - **Remaining bug (`Wuber/Net/Rides.lua:791-795`, `Wuber/Net/Portal.lua:83`, `Wuber/Net/Base.lua:195`):** `Rides.lua` only clears `r.state` from `"portal"` back to `"ingroup"`/`"accepted"` on `CANCEL_SUMMON`. When a clicker moves during the ritual cast *before* `CONFIRM_SUMMON` fires on the rider's client, `CANCEL_SUMMON` never fires. `Wuber/Net/Portal.lua` (`G` message) carries `"f"` (summon failed), but `Rides.lua` does not step `r.state` back to `"ingroup"` on `"f"`, leaving the rider stuck on `"The portal is up"` / `"Your summon is under way"` (`Wuber/UI/Rider/Ride.lua:148, 162`) for up to 300s (`Base.lua:195`).
4. **Driver who gives rides away had no clean way to gift one** — **Addressed in 2.7.0 (`#942` open).**
   - `#942` turns after-ride Skip into **Gift ride**, allows gifting from the row menu at any time, closes open trades (`CloseTrade`), and notifies 2.7.0 riders.
   - **2.7.1 follow-up:** Verify `CloseTrade` in the real game (unproven in `#942`); consider an optional per-shift "Gift all rides" toggle if drivers still gift whole shifts manually.
5. **Earnings page confused two drivers about their best hour** — **Open UX gap for 2.7.1.**
   - Wuber currently shows three different "best" metrics with similar wording:
     - `Wuber/UI/Driver/Sheets.lua:1252, 1292` (Shift Complete): **"Best hour"** = single clock hour (`0..23`) with highest raw copper in that shift (`Wuber/Drive/Log.lua:1376-1377`).
     - `Wuber/UI/Driver/Earnings.lua:1044`: **"Top window: HH:00–HH:00"** = best 3-hour rolling window by gold/open-hour (`D.TopWindow`).
     - `Wuber/UI/Driver/Earnings.lua:1246, 1448`: **"Best hours, last 7 days"** = 7×24 heatmap by gold/open-hour (requiring `HEAT_ENOUGH = 30` min open, `Earnings.lua:1372`).
   - **2.7.1 fix:** Align labels and tooltips (e.g., `"Best 3h window"` vs `"Peak hour (this shift)"`) and show the shift's gold/h next to the single hour so drivers aren't misled by a 5-minute spike vs a 3-hour average.
6. **Player on two PCs saw different summon counts** — **Open gap for 2.7.1.**
   - All counts live in local `WuberDB` (`Wuber/Core/Base.lua:850`, `Wuber/Core/Stats.lua:20`, `Wuber/Drive/Log.lua:23`). Neither `site/pages/faq.html` nor `docs/PLAYER-GUIDE.md` explains that WoW SavedVariables are per-PC, and there is no export/import string to merge or carry counts between PCs.
7. **Player asked how to turn off the portal effect** — **Open UX gap for 2.7.1.**
   - The setting exists at `Wuber/UI/Settings/Panel.lua:393-395` (**Settings > Sound and effects > Effects > Off**), and `site/pages/guides/ride-effects.html:50` documents it, but in-game there is no quick `/wuber fx off` command or subtle "Effects: Settings" link/hint when a portal effect plays (`Wuber/FX/Moments.lua`).

#### Additional Player-Facing Bugs & Open Issues
- **[HIGH] Alliance riders get Horde fallback capitals (`Wuber/UI/Rider/Home.lua:848, 904`):**
  - `W.Faction()` (`Wuber/Net/Base.lua:442-448`) returns `"H"`, `"A"`, or `""`.
  - `Home.lua:848` (`defaultWatchPlace`) and `Home.lua:904` (`pickWhereTiles`) compare `W.Faction() == "Alliance"`, which is **always false**. Alliance riders with no usual/watched place are suggested `Orgrimmar`, `Undercity`, `Thunder Bluff`.
- **[HIGH] Last Ride mode closes before thanking and removing the final customer (`#920`):**
  - `DR.CheckLastRide()` (`Wuber/Drive/Service.lua`) uses `DR.UnfinishedCount()`, which excludes `"paid"` and `"done"` customers even while thank-you whispers or auto-kick actions are still pending.
- **[MED] Wrong invite on Mage selling portals — Oops doesn't block repeat invites (`#862`):**
  - Open PR `#883` addresses this; if not merged for 2.7.0, prioritize for 2.7.1.
- **[LOW] Hovering ride count shows recent customer history (`#837`):**
  - Open PR `#911` implements this; if deferred from 2.7.0, carry into 2.7.1.
- **[LOW] 2.6.5 UI review findings (`#841`: `#838`, `#839`, `#840`):**
  - All three sub-issues are closed; close `#841` tracking issue if verified.

---

### Lens 2: Code Health

1. **Oversized modules at or near the 2,000-line `check.lua` cap (16 warnings in `tools/check.lua --warn`):**
   - `Wuber/UI/Rider/Home.lua` (2,000 lines; also `Home.lua:1018` has **55 upvalues**), `Wuber/Net/RingList.lua` (2,000), `Wuber/UI/Driver/Draw.lua` (1,999), `Wuber/Drive/Queue.lua` (1,989), `Wuber/UI/Settings/Rows.lua` (1,971), `Wuber/UI/Driver/Build.lua` (1,832), `Wuber/Theme/Tokens.lua` (1,804), `Wuber/Theme/Forms.lua` (1,780), `Wuber/Net/ChannelSlots.lua` (1,774), `Wuber/Net/Channels.lua` (1,665), `Wuber/Net/RingRider.lua` (1,600), `Wuber/UI/Rider/WorldMap.lua` (1,589), `Wuber/UI/Rider/Ride.lua` (1,566), `Wuber/UI/Driver/Earnings.lua` (1,546), `Wuber/Drive/Log.lua` (1,543), `Wuber/UI/Window.lua` (1,523).
   - `Drive/Queue.lua` already hit 2,001 lines and broke `origin/main` in `PR #884`. Split pure helpers/renderers out of the top 5 modules in 2.7.1.
2. **Duplicated faction & name-formatting logic:**
   - Faction mapping `"Horde"`/`"Alliance"` -> `"H"`/`"A"` is duplicated in `Wuber/Core/Base.lua:461`, `Wuber/Core/Flights.lua:541-542`, and `Wuber/Net/Base.lua:445-446`, while `Wuber/UI/Rider/Home.lua:848, 904` checked `"Alliance"` directly and broke. Centralize on `W.Faction()` (`"H"`/`"A"`/`""`) everywhere.
   - Local `short(n)` wrappers are redefined across UI/Drive files (`UI/Driver/State.lua:106`, `UI/Driver/Screens.lua:63`, `UI/Driver/Rows.lua:24`, etc.) instead of one shared helper.
3. **Dead / parked code:**
   - `Wuber/Net/Channels.lua:88` sets `DEAD_ON = false` (based on 13 Dec in-game test showing kicked/banned clients get no notice), leaving `Mod.kill`, strike tracking, and 24h pause code parked in `Channels.lua`. Keep only if `DEAD_ON` may be re-enabled; otherwise prune or isolate.
   - Parked feature switches (`W.RINGS_ON`, `W.RINGS_LISTS_ON`, `W.SCROLL_HOP_ON`) should stay clean and documented.
4. **SavedVariables (`WuberDB`) growth over months of play:**
   - Bounded tables: `Wuber/Drive/Log.lua:56-57` (`rides = 10000`, `team = 2500`, `asks = 2500`, `ratings = 500`, `thanks = 50`, `MAX_DAYS = 120`), `Wuber/Net/Base.lua:591` (`HOUR_LOG_MAX = 840`), `Wuber/Core/Stats.lua:20` (`rides = 100`).
   - **Unbounded / long-lived tables:** `WuberDB.chars`, `WuberDB.serverRuleset`, `WuberDB.blockedBuild`, `WuberDB.provenBuild` (`Wuber/Core/Base.lua:854`), and `WuberDB.drive.book` (`Wuber/Drive/Book.lua:24`) have no age/count pruning. Over months of alt-hopping and client builds, `book` and `provenBuild` grow monotonically. Add a lightweight prune on login (e.g., old builds in `provenBuild`/`blockedBuild`, stale `book` entries with no notes/blocks/gifts after 180 days).
5. **Login memory & CPU vs scene budgets (`tests/speed/runs.lua`, `PERF-DRIVE-270.md`):**
   - `tests/speed/runs.lua:102, 152-154`: `login` budget is `1,750,000` ops, `61,500` API calls, `3,050` widgets (`CEILING = 95,000`), because **every screen's frames are built at `PLAYER_LOGIN`** even though only secure action buttons must exist before combat.
   - Open PRs `#884` (`Earnings.lua`, `Eats`) and `#886` (`Tokens.lua`) address 3 of the top `PERF-DRIVE-270.md` (`#879`) hot spots. Remaining high-impact hot spots for 2.7.1: `Wuber/Theme/Forms.lua:401-485` (`collectRows` full-tree walk on `SetContentHeight`), `Wuber/Drive/Places.lua:225-263` (Trade-chat fuzzy scan), and lazy-building non-secure UI tabs on first open.
6. **Fake-game vs Blizzard 1.60.1.71037 gaps (`docs/reviews/FAKE-GAPS-270.md`):**
   - 281 `same`, **26 `differs`**, **22 `unknown`** out of 329 ledger APIs. Key mismatches: `PARTY_INVITE_REQUEST` slots 7/8 swapped (`tests/harness.lua:4548`), `GetTradePlayerItemInfo`/`GetTradeTargetItemInfo` return counts (`tests/harness.lua:7215-7224`), `C_Spell.GetSpellInfo`/`GetSpellCooldown` missing fields (`tests/harness.lua:6795-6806`), and 15 unimplemented globals (`C_AddOns.GetNumAddOns`, `GetTaxiMapID`, etc.).

---

### Lens 3: Network (`docs/POLITE-SENDING.md`, `Wuber/Net/`)

1. **Session-only channel skips & stuck-in-channel behavior (`Wuber/Net/Channels.lua:88, 108, 115`):**
   - With `DEAD_ON = false`, a passworded/locked/kicked channel is only skipped in memory (`SKIP = { 1800, 7200, 28800 }`), so `/reload` forgets every skip and re-walks locked channels.
   - Kicked/banned clients stay listed in the channel and `LeaveChannelByName` can take minutes (`STUCK_RETRY = 120` in `Channels.lua:115`).
2. **Quiet realms, cold starts, and older Wuber versions (`#810`, `#811`, `#892`, `#919`):**
   - Open PR `#919` keeps waiting riders on the first channel name; `#810` cuts chatter to long-gone drivers; `#811` reduces whispers to offline players; `#892` handles one-slot/no-slot riders among 2.6.4 drivers.
   - **Remaining fragility:** On quiet realms where no open driver is on the channel, cold-start riders still fall back to `NETK.SEEDS_KNOWN = 8` / `NETK.ROUND_MAX = 8` (`Wuber/Net/Discovery.lua`) and founder directories (`NETK.DIRECTORY_FRESH = 600`), which can take 20–40s if starter names are offline.
3. **Circuit breaker & malformed-list recovery (`Wuber/Net/RingGuard.lua`, `Wuber/Net/RingList.lua:85-87`):**
   - `RingGuard` (`WHISPER_PER_MIN = 56`, `LIST_PER_MIN = 50`, `CHANNEL_PER_MIN = 40`, `RIDE_PER_MIN = 30`, `IGNORE_FOR = 300`) protects against floods.
   - However, `RingList.on()` (`RingList.lua:85-87`) disables lists for the **entire session** after 3 malformed lists in a minute (`MALFORMED_MAX = 3`), with no automatic re-enablement or user-visible indicator in `/wuber netreport`.

---

### Lens 4: Tests and Process

1. **Fake-game drift & harness-load warnings:**
   - The 26 `differs` APIs in `docs/reviews/FAKE-GAPS-270.md` allow tests to pass on return shapes Blizzard 1.60.1 never returns (e.g., `PARTY_INVITE_REQUEST` slot types, `GetTradePlayerItemInfo` 6 vs 8 returns).
   - `tools/check.lua --warn` also flags `tests/localisation/localised_clients_test.lua:16` assigning `H.*` at file load (invisible to `newClient`).
2. **Missing negative / edge coverage:**
   - State transitions triggered by missing game events (e.g., clicker moving before `CONFIRM_SUMMON` so `CANCEL_SUMMON` never fires in `Wuber/Net/Rides.lua:791-795`) and UI-vs-Core contract mismatches (`W.Faction()` `"A"` vs `"Alliance"` in `Wuber/UI/Rider/Home.lua:848, 904`) lacked negative tests.
   - `CloseTrade` (`#942`) and guild/friends offline checks (`#924`) remain unproven in the real game.
3. **Test organization & gate friction (`docs/TEST-REGROUP.md`, `tools/gates.lua`):**
   - Legacy round-named folders (`r24`–`r54`, `round*`, `winners/` with 1,121 generated tests) make `tests-for.lua` and test discovery noisy.
   - Touching `Wuber/Locales/*.lua` (4,300+ lines × 9 files) forces full-suite / 9-language layout passes; 8 bookkeeping gates in `tools/gates.lua` (`click-ratchet`, `guess-ratchet`, `api-ledger`, `evidence-ledger`, `tour-probes`, `b20-probes`, `lab-auto-coverage`, `fakepins2`) require `update-gates.sh` when touched.

---

## 3. What NOT to Do in 2.7.1 (and Why)

- **No Mage portals, no Mage coupons, no Mage summon shortcuts:** Hard rule — Mages get only Wuber Eats deliveries.
- **Never call Wuber "free":** Hard rule — keep all player text and tooltips compliant.
- **No out-of-game player contact or input injection:** Hard rule — no Discord/web player-interaction features and nothing sending input into WoW.
- **Keep Multi-place ("On call" / Fleet) parked:** Hard rule — *parked, revisit when the 2.6.5/2.7.0 channel-cycling and ring-list network has 2+ weeks of clean real-game stability*.
- **No paid features or perks inside the addon:** Hard rule.
- **No large 9-locale / UI-overhaul PRs mixed with bug fixes:** Keep feature PRs English-only first, then batch 9-language updates separately so CI stays fast (~4–5 min).
- **Do not turn `DEAD_ON = true` in `Channels.lua`:** Real-game 13 Dec tests proved kicked/banned clients receive no game notice; enabling it would write false dead channels.

---

## 4. Decisions the Maintainer Must Make

1. **Failed summon before `CONFIRM_SUMMON` (clicker moved):**
   - **Option A (Recommended):** In `Wuber/Net/Rides.lua`, handle `G` `"f"` (failed) from `Portal.lua` by stepping `r.state` back from `"summoning"`/`"portal"` to `"ingroup"` (or `"accepted"` if not grouped) and clearing `r.summonUp`, so the rider can rebook or wait for the next cast immediately.
   - **Option B:** Leave `Rides.lua` as-is and shorten the `summoning` timeout in `Wuber/Net/Base.lua:195` from 300s to 90s.
2. **"Best hour" wording on Shift Complete vs Earnings:**
   - **Option A (Recommended):** Rename Shift Complete's `"Best hour"` tile (`Sheets.lua:1252`) to `"Peak hour"` (with gold/h subtext) and Earnings' `"Top window"` (`Earnings.lua:1044`) to `"Best 3h window"`.
   - **Option B:** Keep `"Best hour"` on both and add an explanatory tooltip only.
3. **Two-PC summon counts:**
   - **Option A (Recommended):** Document per-PC `WuberDB` behavior in `site/pages/faq.html` + `docs/PLAYER-GUIDE.md`, and add a simple `/wuber export` / `/wuber import` string for `W.db.totals` + `W.db.drive.stats` in 2.7.1.
   - **Option B:** FAQ/guide note only (no export/import).
4. **In-game "Turn off portal effects" discovery:**
   - **Option A (Recommended):** Add `/wuber fx off|light|full` slash command + a small muted `"Effects off? /wuber fx off"` hint on the first portal celebration tooltip.
   - **Option B:** Keep it in Settings > Sound and effects only (search alias `"portal"` already exists in `Rows.lua:118`).
5. **Fake-game gap fixes (`docs/reviews/FAKE-GAPS-270.md`):**
   - **Option A (Recommended):** Fix the 9 concrete `tests/harness.lua` / `tests/lib/*.lua` return-shape mismatches in one dedicated `tests/`-only PR early in 2.7.1.
   - **Option B:** Fix each API mismatch lazily only when a test hits it.

---

## 5. What Was Read and What Was Not Run

- **Read / inspected:**
  - `origin/main` (`1c8551a`), open PRs (`gh pr list --state open --limit 50`, detailed inspection of `#810`, `#811`, `#879`, `#883`, `#884`, `#886`, `#911`, `#918`, `#919`, `#924`, `#937`, `#940`, `#942`), and issues (`#837`, `#841`, `#862`, `#920`).
  - `Wuber/` modules: `Core/Base.lua`, `Core/Stats.lua`, `Drive/Chat.lua`, `Drive/Log.lua`, `Drive/Queue.lua`, `Drive/Trade.lua`, `Net/Base.lua`, `Net/Channels.lua`, `Net/ChannelSlots.lua`, `Net/RingGuard.lua`, `Net/RingList.lua`, `Net/RingRider.lua`, `Net/Rides.lua`, `UI/Driver/Earnings.lua`, `UI/Driver/Sheets.lua`, `UI/Rider/Home.lua`, `UI/Rider/Ride.lua`, `UI/Settings/Panel.lua`, `UI/Settings/Rows.lua`.
  - Docs & test specs: `docs/POLITE-SENDING.md`, `docs/KNOWN-BUGS.md`, `docs/TEST-REGROUP.md`, `docs/reviews/FAKE-GAPS-270.md`, `site/pages/guides/ride-effects.html`, `tests/speed/runs.lua`, `tests/fakegaps270/fake_gaps_270_test.lua`, `tools/gates.lua`.
- **Run in this session:**
  - `lua5.1 tools/check.lua --warn` — passed (`175 files, 175 modules, 0 failures, 18 warnings`).
  - `lua5.1 tests/run.lua "speed/"` — passed (`1 passed, 0 failed, 10851 skipped`).
- **Not run:**
  - Full 10,852-test suite (`suite-par.sh`), `tools/layout-check.lua`, 9-language fit pass, `tools/profile-tests.lua --screens`, and real-game `Wow.exe` / `lab/` checks.
