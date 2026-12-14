# Independent Second Review — Wuber 2.7.0 (`v2.6.5..origin/main` & Open 2.7.0 PRs)

Reviewed against `origin/main` (`c950ff4`, 14 Dec 2026) from tag `v2.6.5` (`10:55 UTC`), `AGENTS.md`, `CODE-RULES.md`, `docs/POLITE-SENDING.md`, `docs/MODULE-GUIDE.md`, `tools/forbidden.lua`, and the Forever `1.60.1.71037` Blizzard UI source.

## Two-Minute Summary

### A. Merged into `main` since `v2.6.5`

| PR | Verdict | One-line summary | Detail |
|---:|:---:|---|---|
| **#888** | `OK` | Rider's own question gets a full `D` after 5 s (`NETK.REPLY_QUIET` / `TURN_D_SAME` 15 s -> 5 s); live limits match `docs/POLITE-SENDING.md`. | [A1](#a1-pr-888--riders-own-question-and-5-s-send-limits-ok) |
| **#865** | `OK` | Bounded 3-step channel-name walk (`STEP_MAX = 3`, `NOD_LOOKS = 12`) when drivers are kicked off slots; skips 1-slot riders and waits for WuberNet `Q`. | [A2](#a2-pr-865--rider-channel-walk-after-driver-slot-kicks-ok) |
| **#842** | `BUG` | Arrived gifted riders stay `"arrived"` and are omitted from `UnfinishedCount` and `FinishedInGroup`, stalling `Last ride` and full-party room uninvites (fixed in PR [#900](https://github.com/WuberAddon/wuber/pull/900)). | [F1](#f1-pr-842--arrived-gifted-riders-stall-last-ride-and-full-party-seat-cleanup-bug--fixed) |
| **#843** | `BUG` | Three issues: `DR.WouldDo` still says `invite` (fixed in PR [#902](https://github.com/WuberAddon/wuber/pull/902)); `"fod"`/`"wter"` substring matches `"fodder"`/`"pewter"`; early return drops `c.portalAsk` on leads. | [F3](#f3-pr-843--settings-line-tester-disagrees-with-drivequeue-on-portalfoodwater-bug--fixed), [F4](#f4-pr-843--needs-supplies-substring-false-positives-and-dropped-portalask-bug--reported) |
| **#844** | `BUG` | Two issues: `RaidJoinSound` chimes when the driver's own crew/alert character joins (fixed in PR [#901](https://github.com/WuberAddon/wuber/pull/901)); `W.SOUND.invite = 881` instead of `SOUNDKIT.IG_PLAYER_INVITE = 880`. | [F2](#f2-pr-844--raidjoinsound-plays-customer-chime-for-crew-and-alert-characters-bug--fixed), [F5](#f5-pr-844--wsoundinvite-uses-881-instead-of-soundkitig_player_invite--880-bug--reported) |
| **#882** | `LOOK` | Trims `Wuber/Drive/Queue.lua` to 1,998 lines; four modules sit at 1,998–1,999 lines against `tools/check.lua`'s 2,000-line hard cap. | [A3](#a3-pr-882--2000-line-module-cap-headroom-look) |
| **#519** | `OK` | Git merge drivers and `tools/premerge.py` pass all 12 unit tests on Windows (`tests/tools/merge_drivers_test.py`). | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#870** | `OK` | `docs/POLITE-SENDING.md` wishes row matches code and passes `polestar 19` live-limit verification. | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#871** | `OK` | `lab/WuberLab/TaxiFacts.lua` is passive/Auto-check only, guards secret values via `L.plain`, sends nothing; `labreport.test.js` passes (19/19). | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#873** | `OK` | `lab/WuberLab/AutoCheck.lua` `bigStillOver` waits for a calm big button before judging step completion; developer-only, sends nothing. | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#874** | `OK` | `lab/WuberLab/StowFacts.lua` passively records Stowaways checks in `WuberLabDB.stow` only; sends nothing. | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#867** | `OK` | `lab/WuberLabBar/NetFull.lua` replaces the secure reload button with a 15 s `TYPE /reload NOW` prompt; developer-only. | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#868, #869** | `OK` | CurseForge and website 2.6.5 texts follow marketing wording rules (no "Wuber is free" claim, no internal paths/PRs/tools). | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |
| **#887, #890, #891** | `OK` | 2.7.0 docs/reviews (`PERF-HOTSPOTS-270`, 9-locale `translations-270` at 0 check errors, `STOW-SPOTS-CHECK-270`). | [A4](#a4-prs-519-870-871-873-874-867-868-869-887-890-891-ok) |

### B. Open 2.7.0 Pull Requests (Read-Only Review)

| PR | Verdict | One-line summary | Detail |
|---:|:---:|---|---|
| **#872** | `BUG` | Copies `w.Faction() == "Alliance"` bug into `AutoLayout2.lua` and `flightmap_screens.lua`; `Explore.PlaceOf(27)` returns `nil`; 15 UI keys diverge from `#890`. | [F6](#f6-open-pr-872--wfaction--alliance-bug-in-layoutlab-exploreplaceof-gap-and-15-untranslated-keys-bug) |
| **#876** | `LOOK` | Clean containment, zero sends, no `SetScale` on text, clean `OnUpdate` lifecycle; 8 UI keys missing from `#890` and v1 pool freezes 67H vs 51A skew. | [F7](#f7-open-pr-876--8-missing-locale-keys-vs-890-and-frozen-v1-pool-faction-skew-look) |
| **#881** | `BUG` | Hosted CI red on 6 jobs (`Rut'theran Village` missing from `taxi.at`, plus 5 button/probe shards); `W.DestHere()` omits faction `side` and returns enemy towns. | [F8](#f8-open-pr-881--wdesthere-returns-enemy-towns-and-ruttheran-village--button-gates-fail-ci-bug) |
| **#875** | `OK` | **Confirmed** prior `"Horde"`/`"Alliance"` vs `W.Faction()` `"H"`/`"A"` bug (and bad test stub) and **confirmed fixed** in commit `69a4872`; minor merge overlap with `#881`. | [F9](#f9-open-pr-875--confirmation-of-faction-bug-and-69a4872-fix-ok) |
| **#883** | `BUG` | Lifting an Oops hold (via hand invite or customer card) clears `Drive.Book` hold but leaves `W.db.drive.oops.players[key]` blocking future auto-invites/whispers. | [F10](#f10-open-pr-883--lifting-an-oops-hold-leaves-wdbdriveoopsplayers-permanently-blocking-the-player-bug) |
| **#892** | `OK` | Network cell caps match `docs/POLITE-SENDING.md` and `v2.6.5` riders ignore `H` field 3; minor prose merge conflict with `#888` (`15 s` vs `5 s`) on `POLITE-SENDING.md:105`. | [B1](#b1-open-pr-892--network-cells-ok) |

---

## Detailed Findings & Evidence

### F1. PR #842 — Arrived gifted riders stall `Last ride` and full-party seat cleanup (`BUG` — Fixed)

- **Where:** `Wuber/Drive/Service.lua:453-461` (`DR.UnfinishedCount`), `Wuber/Drive/Core.lua:905-924` (`DR.FinishedInGroup`, called by `DR.FreeSeats` at `Wuber/Drive/Core.lua:982`), and `Wuber/Drive/Plan.lua:664` (`kickNow`), after merge commit `dd989f0` (PR `#842`).
- **What goes wrong for a player:** When a summoned rider whose ride is stamped Gifted lands (`c.state == "arrived"`, `c.gifted == true`), no trade occurs so `c.state` stays `"arrived"` while they remain in the group—preventing **Last ride** from closing the driver's shift and preventing a full 5/5 party from counting the seat as freeable or uninviting the finished rider on the big button to make room for the next customer.
- **Proof:** `tests/carbon270/gifted_finished_test.lua` (fails on `origin/main` `c950ff4` before fix, passes after fix in PR [#900](https://github.com/WuberAddon/wuber/pull/900)):
  ```sh
  lua5.1 tests/run.lua "carbon270 gifted:"
  # Before fix:
  # FAIL  carbon270 gifted: arrived gifted rider closes Last ride, frees a full-party seat, and uninvites to make room
  #       tests/carbon270/gifted_finished_test.lua:42: arrived gifted rider counts as finished: expected 0, got 1
  # (and UnfinishedCount=1, FinishedInGroup=0, SellingAfterLastRide=true)
  ```

### F2. PR #844 — `RaidJoinSound` plays customer chime for crew and alert characters (`BUG` — Fixed)

- **Where:** `Wuber/Drive/Leads.lua:429-453` (`Mod.RaidJoinSound`), merged in commit `31a210b` (PR `#844`).
- **What goes wrong for a player:** While a Warlock is open and selling summons in a raid, whenever one of the driver's own crew clickers, captain, or alert character (`DR.NeverRider(m.key) == true`) joins the raid, Wuber plays a false customer-join sound and spends the 1.5 s join-sound cooldown so a real customer joining right behind them goes silent.
- **Proof:** `tests/carbon270/raid_join_crew_test.lua` (fails on `origin/main` `c950ff4` before fix, passes after fix in PR [#901](https://github.com/WuberAddon/wuber/pull/901)):
  ```sh
  lua5.1 tests/run.lua "carbon270 raid join sound:"
  # Before fix:
  # FAIL  carbon270 raid join sound: crew and alert characters do not trigger customer chime or spend cooldown
  #       expected 0 plays on crew/bell join, got 1
  ```

### F3. PR #843 — Settings line tester disagrees with `Drive.Queue` on portal+food/water (`BUG` — Fixed)

- **Where:** `Wuber/Drive/LineTest.lua:89-92` (`DR.WouldDo`), after merge commit `c154648` (PR `#843`).
- **What goes wrong for a player:** Testing `"wtb port to uc and water"` in Settings -> *"What would this line do?"* tells a solo Warlock that Auto mode will `invite` (`"a portal request for Undercity"`), whereas `Wuber/Drive/Queue.lua:710` actually holds the line as a `lead` without inviting or whispering.
- **Proof:** `tests/carbon270/linetest_supplies_test.lua` (fails on `origin/main` `c950ff4` before fix, passes after fix in PR [#902](https://github.com/WuberAddon/wuber/pull/902)):
  ```sh
  lua5.1 tests/run.lua "carbon270 line tester:"
  # Before fix:
  # FAIL  carbon270 line tester: portal request asking for food or water matches Drive.Queue (lead without Eats Mage, invite with one)
  #       tests/carbon270/linetest_supplies_test.lua:21: expected lead, got invite
  ```

### F4. PR #843 — `NeedsMageSupplies` substring false positives and dropped `portalAsk` (`BUG` — Reported)

*(Reported rather than fixed in a PR because open PR `#883` modifies both `Wuber/Drive/AutoReply.lua` and `Wuber/Drive/Queue.lua`.)*

- **Where:** `Wuber/Drive/AutoReply.lua:911-921, 923-949` (`SUPPLY_WORDS`, `supplyRequested`, `Mod.NeedsMageSupplies`) and `Wuber/Drive/Queue.lua:710`, merged in commit `c154648` (PR `#843`).
- **What goes wrong for a player:**
  1. `supplyRequested` matches unanchored substrings (`text:find(keyword, 1, true)`) for 3–4 letter typo tokens `"fod"` and `"wter"`, so any public portal request containing an English word with those letters (such as `"fodder"` or `"pewter"`) is misclassified as asking for Mage food/water and held as an uninvited, unwhispered lead.
  2. When `Wuber/Drive/Queue.lua:710` returns early to hold a food/water portal ask as a lead, it skips `c.portalAsk = portalPlace` (set at `Queue.lua:748`), so clicking **Reply** by hand on that lead row in `DR.CanManualReply` (`Wuber/Drive/AutoReply.lua:812-844`) cannot tell which destination was asked on a multi-station crew.
  3. `Mod.NeedsMageSupplies` (`AutoReply.lua:937-946`) checks `E.Couriers()` for `(tonumber(mage.maxWater) or 0) > 0`, which ignores requested water tier (e.g. `"lf port org lvl 55 foodwater"` still auto-invites when a level 10 Mage clicker can only conjure level 5 water) and misses a crew Mage whenever `Wuber Eats` is switched off on the Warlock's window (`E.Couriers()` is empty when Eats is off).
- **Proof:** Verified in the fake-game harness against `origin/main` (`c950ff4`):
  ```lua
  -- In harness with an open Orgrimmar Warlock (autoInvite=true, watchPublic=true, autoPublic=true, answerPortals=true):
  W.Mod("Drive.AutoReply").NeedsMageSupplies("lf port to org out of fodder") --> true  (false positive on "fod")
  W.Mod("Drive.AutoReply").NeedsMageSupplies("lf port to org pewter")        --> true  (false positive on "wter")
  -- Firing CHAT_MSG_CHANNEL "wtb port to org and water 80s" in Trade:
  -- DR.Find("Buyer Deal") -> state="lead", agreed=8000, price=8000, portalAsk=nil
  ```

### F5. PR #844 — `W.SOUND.invite` uses `881` instead of `SOUNDKIT.IG_PLAYER_INVITE = 880` (`BUG` — Reported)

*(Reported rather than fixed in a PR because `tests/drive/queue_test.lua:159` hardcodes `id == 881`, and review rules forbid editing existing tests to make them pass.)*

- **Where:** `Wuber/Core/Runtime.lua:404, 413-425` (`W.SOUND.invite = 881`, `W.Sound` with no fallback for `"invite"`) and `tests/drive/queue_test.lua:133-136, 159`, merged in commit `31a210b` (PR `#844`).
- **What goes wrong for a player:** When a new customer joins a selling driver's raid, Wuber calls `PlaySound(881)` with no fallback instead of WoW's invitation sound `SOUNDKIT.IG_PLAYER_INVITE = 880`, playing either silence or the wrong legacy SoundEntries row in the client (`UNPROVEN` in-game whether Forever's `SoundKit.db2` leaves `881` silent or maps it to an unused accept clip; **proven** in Blizzard's `1.60.1.71037` UI source that `IG_PLAYER_INVITE` is `880` and `881` does not exist in `SOUNDKIT`).
- **Proof:** Compare `Wuber/Core/Runtime.lua:404` against Blizzard UI `1.60.1.71037` (`Interface/AddOns/Blizzard_SharedXML/Mainline/SoundKitConstants.lua:64-66`, `IG_QUEST_CANCEL = 879`, `IG_PLAYER_INVITE = 880`, `MONEY_FRAME_OPEN = 891`; `AceConfigDialog-3.0.lua:760` notes `882` is `IG_PLAYER_INVITE_DECLINE`). `tests/drive/queue_test.lua:133-136` passed for the wrong reason by stubbing `a.env.PlaySound = function(id) played[#played + 1] = id; return true, 1 end` and asserting `id == 881`.

### F6. Open PR #872 — `w.Faction() == "Alliance"` bug in layout/Lab, `Explore.PlaceOf` gap, and 15 untranslated keys (`BUG`)

- **Where:** Open PR `#872` (`origin/claude/266-flight-map` @ `0677292`):
  1. `lab/WuberLab/AutoLayout2.lua:3722` and `tests/layout/flightmap_screens.lua:36`
  2. `Wuber/Net/Explore.lua:40-46` (`EX.PlaceOf`) vs `Wuber/Core/Flights.lua:350` (`NODE_PLACE`) and `#881`'s `Wuber/Net/DriverList.lua:333` (`DL.AtFlightMaster`)
  3. `Wuber/Core/FlightKnown.lua:134, 152, 197` and `Wuber/UI/Rider/FlightMap.lua` (15 `W.L`/`W.Lf` keys)
- **What goes wrong for a player:**
  1. **Alliance layout/Lab failure (`BUG`):** Both `AutoLayout2.lua:3722` and `flightmap_screens.lua:36` compute `local side = w.Faction() == "Alliance" and "A" or "H"`. Because `W.Faction()` returns `"A"` or `"H"` (`Wuber/Core/Runtime.lua:464`), `side` evaluates to `"H"` on an Alliance character and writes Horde flight nodes `{22, 23, 25}` with `side = "H"` into `char.fly`; `Core/FlightKnown.lua:168` (`f.side == s`) rejects `"H" ~= "A"`, so `FM.State()` returns `nil`, `flightmap_row` omits the row, and `flightmap_card` fails with `"the card did not show"` on Alliance characters in Lab AutoLayout.
  2. **`EX.PlaceOf(27)` returns `nil` & duplicate API with `#881` (`BUG`):** `Wuber/Net/Explore.lua:43` calls `exact(W.NormPlace(W.FLY.NodePlace(n[1]) or n[1]))`, which does not consult `Core/Flights.lua:350`'s `NODE_PLACE["ruttheran village"] = "darnassus"`. On `main`, `W.Explore.PlaceOf(27)` (`"Rut'theran Village"`) returns `nil`, so open drivers summoning to `"Darnassus"` are missed as `byPlace` tier-1 drivers for node 27. In addition, `#872` (`W.Explore.For`) and `#881` (`W.DriverList.AtFlightMaster`) implement duplicate flight-master driver matchers.
  3. **Disconnected flight networks & 15 keys missing from `#890` (`LOOK`):** Opening a single isolated flight master (e.g., a Horde character opening Booty Bay before connecting central Eastern Kingdoms) marks the entire continent `checked` (`FlightKnown.lua:152`), and because WoW's `TaxiFrame` reports already-learned flight masters on an unconnected sub-network as `"DISTANT"`, `FK.Gaps()` lists the player's own northern EK flight paths (such as Undercity and Tarren Mill) as missing until a northern map is opened. Separately, `Wuber/UI/Rider/FlightMap.lua` uses 15 English keys (`"%s: checked"`, `"%s: not checked yet"`, `"Nobody drives there right now."`, `"%s, %d yd away"`, `"FLIGHT PATHS NOTED"`, etc.) that diverge from `WORDS-270` and are absent from merged `#890` (`docs/translations-270/*.lua`), which will break `layout-languages` when locales are merged.
- **Proof:**
  - Verified `W.Faction()` returns `"A"` (never `"Alliance"`) for Alliance clients in `tests/harness.lua`, and `EX.PlaceOf(27)` returns `nil` while `W.FLY.TaxiData().place[27]` is `"darnassus"`.
  - Key diff scan between `origin/claude/266-flight-map:Wuber/UI/Rider/FlightMap.lua`, `Wuber/Locales/deDE.lua`, and `docs/translations-270/deDE.lua` reports 15 missing keys.

### F7. Open PR #876 — 8 missing locale keys vs `#890` and frozen v1 pool faction skew (`LOOK`)

- **Where:** Open PR `#876` (`origin/claude/270-stowaways` @ `5b04206`): `Wuber/UI/Stow/Card.lua:1168, 1499, 1501, 1677, 1699`, `Wuber/UI/Stow/List.lua:1754, 1848`, and `Wuber/Stow/Data.lua:246-324`.
- **What goes wrong for a player:** Non-English clients will show 8 untranslated English lines (and fail hosted `layout-languages`) if `docs/translations-270/*.lua` (`#890`) is applied as-is, and Alliance players draw daily Stowaways from a smaller frozen v1 place pool (51 Alliance-eligible spots vs 67 Horde-eligible, only 5 Alliance-only towns vs 14 Horde-only) that cannot be rebalanced post-release without a 14-day `POOL_V2_FROM` delay.
- **Proof:**
  - Key scan of `origin/claude/270-stowaways` against `Wuber/Locales/deDE.lua` + `docs/translations-270/deDE.lua` finds 8 missing keys: `"%d Stowaway out today"` (`#890` has `"1 Stowaway out today"`), `"A Stowaway is hiding somewhere in %s."`, `"Open Wuber to find it."`, `"All of today's Stowaways picked up."`, `"Next spot at %s."`, `"Rare Stowaway: %s, %s to %s"`, `"Nobody on board yet."`, and `"%d are out today."`.
  - Pool audit matches `docs/reviews/STOW-SPOTS-CHECK-270.md` (`#891`). All hard safety checks on `#876` passed: 0 addon/chat sends, `Stow.Safe` 3-error circuit breaker, `SetSize` (never `SetScale` on text frames) in `Wuber/UI/Stow/Stage.lua`, `OnUpdate` cleared on combat/hide/payoff finish, `W.MissingParts` and `docs/MODULE-GUIDE.md` updated.

### F8. Open PR #881 — `W.DestHere()` returns enemy towns and `Rut'theran Village` + button gates fail CI (`BUG`)

- **Where:** Open PR `#881` (`origin/claude/266-flight-places` @ `69668e4`): `Wuber/Core/Places.lua:195, 543-548` and `Wuber/Core/Flights.lua:350, 361`.
- **What goes wrong for a player:**
  1. **Enemy-faction destination on Drive console (`BUG`):** `W.DestHere()` (`Wuber/Core/Places.lua:546`) calls `nearTown(wc, wx, wy)` with `side = nil` instead of `W.Faction()`, so a Horde Warlock standing within 250 yards of an Alliance-only 2.7.0 flight master (such as Astranaar, Chillwind Camp, Refuge Pointe, Nethergarde Keep, Thalanaar, or Morgan's Vigil) gets that enemy town as their own `W.DestHere()` summon destination even though `W.PlaceUsable` is `false` (and the reverse for Alliance near Camp Taurajo or Splintertree Post).
  2. **`Rut'theran Village` missing from `W.FLY.TaxiData().at` & red hosted CI (`BUG`):** `Wuber/Core/Places.lua:195` adds `"Rut'theran Village"` (`taxi = { 27 }`) as `kind = "town"`, while `Wuber/Core/Flights.lua:350` still maps `NODE_PLACE["ruttheran village"] = "darnassus"`, leaving `taxi.at["ruttheran village"] == nil`. Hosted CI run `49305183210` fails `suite (16)` (`tests/round6_flights.lua:483`: `towns and cities without a flight point: expected , got Rut'theran Village`), and `#872`'s `W.FlightKnown.Landed("ruttheran village")` would fail to record node 27.
  3. **5 red hosted button/probe CI shards (`BUG`):** Hosted CI run `49305183210` fails `suite (3)`, `(8)`, `(12)`, `(13)`, and `(15)` (`b4 button gate`, `b20 gate`, `buttons rider3`, `buttons rider5`) because fixing `Wuber/UI/Rider/Home.lua:848, 904` (`"A"` instead of `"Alliance"`) and faction-filtering `W.SearchPlaces` changes rendered place buttons (`Undercity` vs `Feathermoon Stronghold`, plus `Dire Maul` shifting `sheet_places` hit coordinates).
- **Proof:**
  - Verified in fake-game harness with `origin/claude/266-flight-places:Wuber/Core/Places.lua`:
    ```text
    [#881-DestHere] Faction=H near node 28 (Astranaar, sides=A) -> DestHere=Astranaar PlaceUsable=false
    ```
  - Verified wire backwards-compatibility with `v2.6.5` is sound: `W.PlaceWire` sends parent zone names on `D`, `Wuber/Net/RingList.lua:514` caps `#<code>` at `W.PLACES_WIRE_MAX` (`79`), and `Wuber/Net/Requests.lua:234` maps echoed zone names back via `W.PlaceFromWire`.

### F9. Open PR #875 — Confirmation of faction bug and `69a4872` fix (`OK`)

- **Where:** Open PR `#875` (`origin/claude/266-wuber-place` @ `69a4872`): `Wuber/Core/Places.lua:158-168` (`W.PlaceForMe`) and `tests/core/place_words_test.lua:6-17`.
- **Confirmation:**
  - **Prior bug confirmed:** Before commit `69a4872`, `Wuber/Core/Places.lua` defined `local MY_SIDE = { Horde = "H", Alliance = "A" }` and indexed `MY_SIDE[W.Faction()]`. Because `W.Faction()` (`Wuber/Core/Runtime.lua:464`) already returns `"H"`, `"A"`, or `""`, `MY_SIDE["H"]` and `MY_SIDE["A"]` both evaluated to `nil`, making `mine == nil` always true and letting `W.PlaceForMe` accept every enemy-faction capital and town (`/wuber stormwind` opened Stormwind for a Horde player). `tests/core/place_words_test.lua` had passed for the wrong reason by stubbing `r.W.Faction = function() return faction end` to return `"Horde"`/`"Alliance"`.
  - **Fix confirmed:** Commit `69a4872` (14 Dec 2026 `15:33:57Z`) checks `s == "H" or s == "A"` directly (and delegates to `W.PlaceUsable` once `#881` merges) and removes the `W.Faction` stub in `tests/core/place_words_test.lua`, asserting `eq(r.W.Faction(), ({ Horde = "H", Alliance = "A", Neutral = "" })[faction])`.
  - **Note:** On `main`, the same `"Alliance"` vs `"A"` bug exists at `Wuber/UI/Rider/Home.lua:848, 904` (fixed in `#881`) and was newly introduced in `#872` (`F6` above). Merging `#875` and `#881` will have a straightforward conflict in `Wuber/Core/Places.lua` around `SIDE` / `SIDE_OF`.

### F10. Open PR #883 — Lifting an Oops hold leaves `W.db.drive.oops.players` permanently blocking the player (`BUG`)

- **Where:** Open PR `#883` (`origin/claude/270-oops-hold` @ `a50c2d3`): `Wuber/Drive/Careful.lua:368-379, 400-420` (`oopsReason`, `DR.OopsPortal`, `DR.Oops`), `Wuber/Drive/Book.lua:628-658` (`DR.SetServeHold`, `DR.LiftOopsHold`), and `Wuber/Drive/Queue.lua:448`.
- **What goes wrong for a player:** After a driver presses **Oops** on a player and later lifts that hold—either by inviting the player by hand (`DR.Invite(lead)` -> `DR.LiftOopsHold`), clicking **Lift** on the customer card (`DR.SetServeHold(name, false)`), or waiting out the 30-day hold—the customer card shows no hold (`DR.ServeHold(name) == nil`), yet `W.db.drive.oops.players[key]` in `Drive.Careful` remains set in `SavedVariables`, silently demoting every future summon or portal request from that player to an uninvited, unwhispered lead.
- **Proof:** Verified in the fake-game harness (`tests/drive/oops_hold_test.lua:230-240` stopped after asserting `eq(DR.ServeHold(MAGE), nil)` without testing a follow-up chat request):
  ```text
  -- After DR.Oops(c), then lifting hold (DR.SetServeHold("Mira Frost", false) -> ServeHold=nil),
  -- then Mira says a brand-new line "need summon to Undercity please" in Trade:
  [#883-oops-lift] ServeHold=nil, oops.players['mira frost']=true, newInvites=0 (expected 1), state=lead
  ```

---

## Clean / Informational Notes on Other PRs

### A1. PR #888 — Rider's own question and 5 s send limits (`OK`)
- `Wuber/Net/Beacons.lua` and `Wuber/Net/Transport.lua` (`Mod.askedAgain`) lower `NETK.REPLY_QUIET` and `NETK.TURN_D_SAME` from `15` to `5` s and answer a rider's own question with a full `D` once 5 s have passed. `lua5.1 tests/run.lua "polestar 19"` passes (`2 passed, 0 failed`).

### A2. PR #865 — Rider channel walk after driver slot kicks (`OK`)
- `Wuber/Net/ChannelSlots.lua` and `Wuber/Net/Channels.lua` bound the rider channel-name walk (`K.STEP_MAX = 3`, `K.NOD_LOOKS = 12`), skip 1-slot riders (`Mod.riderFree() < 2`), wait for WuberNet bridge `Q`, and add no new network message kind.

### A3. PR #882 — 2,000-line module cap headroom (`LOOK`)
- `tools/check.lua` (`0 failures, 18 warnings` on `c950ff4`) enforces a hard 2,000-line cap per module. Four modules on `main` have 1–2 lines of headroom: `Wuber/Drive/Queue.lua` (`1,998`), `Wuber/UI/Driver/Draw.lua` (`1,998`), `Wuber/Net/RingList.lua` (`1,999`), and `Wuber/UI/Rider/Home.lua` (`1,999`; a 3-way `git merge-file` of `#872` + `#881` cleanly stays at `1,999` lines). `Wuber/UI/Settings/Rows.lua` (`1,970` on `main`) reaches `1,988` lines once `#872` (`+1`) and `#876` (`+17`) both merge.

### A4. PRs #519, #870, #871, #873, #874, #867, #868, #869, #887, #890, #891 (`OK`)
- **`#519`:** `python tests/tools/merge_drivers_test.py` passes (`Ran 12 tests in 4.866s — OK`); `python3` resolves cleanly in Git Bash for `tools/merge-drivers/run.sh`.
- **`#870`:** `docs/POLITE-SENDING.md` wishes row verified by `polestar 19`.
- **`#871`, `#873`, `#874`, `#867`:** Developer-only `lab/` changes; passive or Lab Auto-check only, `L.plain`-guarded against secret values, zero addon/chat messages sent in normal play; `node --test lab/tools/test/labreport.test.js` passes (`19/19`).
- **`#868`, `#869`:** CurseForge and website 2.6.5 updates comply with `CODE-RULES.md` marketing wording and player-facing text rules.
- **`#887`, `#890`, `#891`:** Review and pre-translation docs (`lua5.1 docs/translations-270/check.lua` passes all 1,460 entries with 0 errors; see `F6` and `F7` for keys added in `#872`/`#876` outside `WORDS-270`).

### B1. Open PR #892 — Network cells (`OK`)
- `Wuber/Net/ChannelSlots.lua` and `Wuber/Net/RingRider.lua` cell constants (`ASK_CELL_GAP = 15`, `CELL_LOOKS = 2`, `TELL_CELL_GAP = 60`, `CELL_DRIVER_GAP = 180`) match `docs/POLITE-SENDING.md`, and `v2.6.5` riders safely ignore field 3 of `H`. Note a one-word merge conflict on `docs/POLITE-SENDING.md:105` where `#892` still reads `"within 15 s"` from pre-`#888` `main` (`#888` updated that limit to `5 s`).

---

## Fix PRs Opened on `main`

Every fix PR below targets a real bug already merged to `main`, touches zero files modified by any open 2.7.0 PR, adds zero new locale keys, modifies zero existing tests, and includes a new proof test under `tests/carbon270/` that fails before the fix and passes after:

1. **PR [#900](https://github.com/WuberAddon/wuber/pull/900)** (`google/carbon-fix-gifted-finished`) — Fixes **F1** (`#842`): `Wuber/Drive/Service.lua`, `Wuber/Drive/Core.lua`, `Wuber/Drive/Plan.lua` + `tests/carbon270/gifted_finished_test.lua` (arrived gifted riders close `Last ride`, free a seat in a full party, and uninvite on the big button to make room).
2. **PR [#901](https://github.com/WuberAddon/wuber/pull/901)** (`google/carbon-fix-raid-join-crew`) — Fixes **F2** (`#844`): `Wuber/Drive/Leads.lua` + `tests/carbon270/raid_join_crew_test.lua` (skip customer raid-join chime and preserve cooldown when crew or alert characters join).
3. **PR [#902](https://github.com/WuberAddon/wuber/pull/902)** (`google/carbon-fix-linetest-supplies`) — Fixes **F3** (`#843`): `Wuber/Drive/LineTest.lua` + `tests/carbon270/linetest_supplies_test.lua` (`DR.WouldDo` holds portal + food/water lines as `lead` unless an active Wuber Eats Mage supplies them).
