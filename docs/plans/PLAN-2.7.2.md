# Wuber 2.7.2 Plan

Release 2.7.2 lands on `main` behind switches as small, cohesive PRs—one issue/item per branch (`agy/<short-name>`), keeping PRs spaced at least 5 minutes apart with at most 4 open `google` PRs waiting on hosted checks at once. Items are ordered below by what players feel most.

---

## Group A: Rides & Money (Items 1–3)

### 1. Paid ride survives `/reload` or logout
- **What the player gets:** When you pay or receive payment for a summon and immediately `/reload` or log out, your ride count, earnings log, and settlement are never lost.
- **Files:**
  - `Wuber/Drive/Trade.lua`: `DR.trade`, `savedTrade`, `tradeDone(t)`, `W.On("TRADE_CLOSED")`, `tradeLine` (`UI_INFO_MESSAGE`), `W.On("PLAYER_LOGOUT")`, `W.On("PLAYER_LOGIN")`.
  - `Wuber/Drive/Log.lua`: `DR.LogRide` (`530–566`), `DR.Settle`.
  - `Wuber/Net/Rides.lua`: `SAVED`, `persist(r)`, `restoreRide()`, `revive(r)` (`225–232`), `countPaid(r)`, `CX.autoEnd(r, t)`, `W.On("TRADE_CLOSED")`, `W.On("PLAYER_MONEY")`, `heardAccept`, `heardStage`, `heardQueue`, `PARTY_INVITE_REQUEST`, `CONFIRM_SUMMON`, `GROUP_ROSTER_UPDATE` (`817`).
  - `Wuber/Core/Stats.lua`: `W.AddTrip` (`183`).
- **Root causes to fix:**
  1. `TRADE_CLOSED` clears `DR.trade = nil` and schedules `W.After(1, tradeDone)` (`0.3s` in `tradeLine`), while `PLAYER_LOGOUT` only saves `DR.trade or savedTrade` and drops `DR.lastTrade` when `not t.counted`. Reloading in that `0.3–1s` window loses `DR.Do("PAID")` -> `DRIVE_PAID` -> `DR.LogRide` and `DR.Settle`.
  2. `revive(r)` is only called on `GROUP_ROSTER_UPDATE`, not on `heardAccept`, `heardStage`, `heardQueue`, `PARTY_INVITE_REQUEST`, or `CONFIRM_SUMMON`, and `revive(r)` blocks when `r.endedInGroup` is set.
  3. `tradeBothAt`, `tradeDoneAt`, `moneyUntil`, and `tradeClosedAt` are missing from `SAVED`, so a reload right after `TRADE_CLOSED` before `PLAYER_MONEY` leaves `r.moneyBefore` uncounted.
  4. `CX.autoEnd` after reload can mark an already-paid trade `r.unpaid = true` into `W.AddTrip`.
- **Proof tests:**
  - Write failing test first: repeatable fake-game scene in `tests/` with fixed seeds, a non-Mage rider, a Warlock driver, and 2 clicker bots, injecting `/reload` and `logout + login` (`5–40s`) at each ride stage (`request`, `group`, `summon`, `land`, `pay`, `thank`).
  - Measure the 2.7.1 baseline first, then assert `DR.Log().rides` has the fare, `W.Stats().rides` / `W.db.rides` has the paid trip (`not unpaid`), and zero `paid_lost`, `driver_only`, `rider_only`, or `stuck` outcomes.
- **Risk:** **High.** Reviving ended rides or misattributing unrelated gold (vendor/mail) on login could corrupt stats. **Mitigation:** Never revive `cancelled`, `endedBy`, or `paid` rides or interfere with `booking.active`; only count purse-diff on login when trade completion was explicitly flagged (`tradeBothAt` / `tradeDoneAt`).
- **Parallelism & dependencies:** Shares `Wuber/Drive/` and `Wuber/Net/Rides.lua` with Item 2 (and `Wuber/Net/` with Item 8); serialize `Wuber/Drive/Trade.lua` and `Wuber/Net/Rides.lua` edits (one Lua writer per file). Can run in parallel with Group C (`Theme/`, `UI/Driver/Rows.lua`, `UI/Driver/Demand.lua`), Group D (`Eats/`, `UI/Stow/`, `UI/Settings/`), and Item 16 (`Core/Runtime.lua`).

### 2. Rider logs out after requesting — driver must not keep holding them
- **What the player gets:** If a rider logs out after requesting a summon or joining your group, your queue automatically clears them so you aren't stuck holding a seat for an offline player.
- **Files:**
  - `Wuber/Drive/Queue.lua`: `DR.QueueTick`, `DR.SyncRoster`, `DR.Remove`, `DR.QUEUE_TTL` (`900`), `CHAT_MSG_SYSTEM`.
  - `Wuber/Net/Base.lua`: `W.NotFoundName`.
  - `Wuber/Drive/Team.lua`: `notOnline` (currently checks crew only, not `DR.customers`).
- **Root causes to fix:**
  1. `Queue.lua` does not handle `W.NotFoundName` (`ERR_CHAT_PLAYER_NOT_FOUND_S`) when addon/chat whispers bounce for a `queued` rider (holds for `900s` if `InviteUnit` isn't called due to `oneAtATime`, `Busy`, or `autoInvite = false`).
  2. In-group `joined`/`summoning`/`waiting` riders who log out remain in `DR.units` (`UnitIsConnected == false`) because `DR.QueueTick` has no offline timeout to remove them.
- **Proof tests:**
  - Write failing test first using the same repeatable fake-game scene (fixed seeds, non-Mage rider): inject rider `logout` after `request` (while `queued`) and after `group` (`joined`), advance the clock past offline grace (`45–60s`), and assert `DR.customers[riderKey]` and `W.incoming` are cleared, freeing `DR.Busy()`.
  - Measure 2.7.1 baseline first.
- **Risk:** **Medium.** Dropping a rider too quickly would kick players doing a brief `/reload`. **Mitigation:** Enforce an offline grace window (`45–60s`) before removing disconnected in-group riders.
- **Parallelism & dependencies:** Touches `Wuber/Drive/Queue.lua` (also touched by Items 3 and 4) and `Wuber/Net/Base.lua` (also checked in Item 8). Serialize with Items 3 and 4, or land in sequence on `Queue.lua`.

### 3. Fewer wrong invites from public chat
- **What the player gets:** Drivers won't accidentally auto-invite people in public chat who are forming a dungeon group, looking for a layer, or already have a summon.
- **Files:**
  - `Wuber/Drive/Queue.lua`: `publicLine` (`770`).
  - `Wuber/Drive/Careful.lua`: `DR.Careful` (`599–600`), `checkWhisper`, `PUBLIC_ASK_WORDS`, `DR.OopsPortal`.
  - `Wuber/Drive/Places.lua`: `DR.PublicWant`.
  - `Wuber/Drive/AutoReply.lua`: `DR.PortalAsk`.
- **Root causes to fix:**
  1. `Queue.lua:770` invites on `verdict == "invite" or portalPlace`, allowing `DR.PortalAsk` to bypass `DR.Careful`'s `"invite"` gate.
  2. `DR.Careful` (`599–600`) reuses `checkWhisper` for public chat, matching broad `driverKeywords()` (`inv`, `invite`, `ride`, `taxi`) + `FILLER` without filtering dungeon/layer-invite or "we have summon" / `lf1m` patterns.
- **Proof tests:**
  - Write failing test first: table-driven tests in `tests/v24/careful_test.lua` with false-positive public chat lines (`"LF1M tank SM, have summon pls"`, `"can someone inv me to Org layer pls"`, `"we have summon at Org"`, `"LF port to Org"`), asserting `DR.Careful` / `publicLine` does not return `"invite"`.
- **Risk:** **Low–Medium.** Over-filtering could miss real summon buyers in public chat. **Mitigation:** Downgrade borderline public asks to `"lead"` rather than `"ignore"` so real buyers remain visible without triggering an auto-invite.
- **Parallelism & dependencies:** Touches `Wuber/Drive/Queue.lua` and `Wuber/Drive/Careful.lua`; serialize `Queue.lua` changes with Items 2 and 4.

---

## Group B: Driver Queue Setting (Item 4)

### 4. OFF-BY-DEFAULT "Take the next rider while one is on the way"
- **What the player gets:** Drivers can optionally turn on a setting to invite up to two riders ahead while one rider is already on the way, and riders see how many riders are ahead of them.
- **Files:**
  - `Wuber/Drive/Core.lua`: `DR.OPT_LATE` (default `false`), `DR.CleanOpt`.
  - `Wuber/UI/Settings/Rows.lua`: toggle near `drive.maxGroup` (`1077–1104`).
  - `Wuber/Drive/Queue.lua`: `DR.Busy()` (`815`), `inviteRoom` (`913`), `DR.NextWaiting` (`951`), `DR.PumpInvites` (`957`).
  - `Wuber/Drive/Cast.lua`: `DR.NextSummon` (`439`, uses `sorted()` booking order). Cap at 2 riders ahead; full group (`FreeSeats() == 0`) shows `"busy"`.
  - `Wuber/Drive/Net.lua` (`netBeacon` ~`243`), `Wuber/Net/Beacons.lua` (`heardBeacon`, `beaconArgs` fields `1..27`, field `26` reserved), `Wuber/Net/Base.lua` (`109`, `open|busy|paused`), `Wuber/Net/DriverList.lua` (`FreeOnly`, `readyRank`, `bestBefore`, `Sorted`, `OpenFor`). Add trailing D field (e.g. field `28` = ahead count `1`/`2`) so `< 2.7.2` clients ignore it cleanly.
  - `Wuber/UI/Rider/Cards.lua`: `chipFor` (`598`), `fillCard` (`638`).
  - `Wuber/UI/Rider/Confirm.lua`: `883–888`.
  - `Wuber/UI/Rider/Booking.lua`.
  - `Wuber/Locales/*.lua` (9-locale PR **after** English feature PR merges).
  - `tools/gates.lua` (`tour-probes`, `b20-probes` for new Settings row) and `lab/WuberLab/Checklist.lua` (if adding a Lab step).
- **Proof tests:**
  - Failing tests first:
    1. Driver with `OPT_LATE = true` and 1 rider `waiting` (portal up) allows up to 2 ahead in `c.order` for `DR.PumpInvites` & `DR.NextSummon`; a 3rd rider or full group (`FreeSeats() == 0`) reports `"busy"`.
    2. Old-client (`< 2.7.2`) beacon decode test verifying trailing ahead-count field is ignored without error.
    3. Rider UI card & confirm tests asserting `"1 ahead of you"` / `"2 ahead of you"` render cleanly, plus Daylight UI layout check and Settings probe/Lab gate tests (`tests/probes2/b20_settings_probes_test.lua`, `tests/probes2/b20_probe_gate_test.lua`).
- **Risk:** **High.** Touches queue/cast/beacon protocol and Rider/Settings UI. **Mitigation:** Strictly behind `DR.OPT_LATE = false` by default; backward-compatible trailing beacon field; keep English keys only in the feature PR and land 9 locales in a follow-up PR.
- **Parallelism & dependencies:** Serialize `Queue.lua` with Items 2–3, `Settings/Rows.lua` with Item 11, and `Wuber/Locales/*.lua` as a single writer after merge.

---

## Group C: Speed (Items 5–9)

*All speed items are verified by fake-game call counts (`tests/lib/runmeter.lua`, `SetText`/`SetWidth`/`SetPoint`/`UnitClass`/widget creation counts)—never stopwatch wall-clock time.*

### 5. Driver list — skip repainting unchanged rows
- **What the player gets:** Opening or keeping the driver queue open uses less CPU because rows that haven't changed aren't redrawn every tick.
- **Files:**
  - `Wuber/UI/Driver/Rows.lua`: `D.PaintRow(r, c, t)` (`1209`), `layRow` (`615`), `fits` (`1053`), `rowArcane` (`1145`), `paintDisc` (`1033`), `paintCoupon` (`766`).
  - `Wuber/UI/Driver/Draw.lua`: `drawQueue` (`1049`), `D.FlatRow(r)` (`1195`), `D.PaintRow(r, list[i], t)` (`1196`).
  - `Wuber/Theme/Tokens.lua`: `T.WatchFont` / `T.RefreshText` / `FONT_READY` (`339`, `393–395`), `T.ApplyTheme` (`1712`).
- **Implementation:** Compute `what, right, rc = D.Describe(c, t)` and `wdt` first so advancing `t` by `1s` only repaints when formatted text/color changes. Key `r.rowSig` on `c` and its mutable fields (`c.name`, `c.state`, `c.helperOf`, `c.heardVia`, `c.source`, `c.station`, `c.busy`, `c.wantsPrice`, `c.msg`, `c.askedFor`, `c.walked`, `c.coupon`, `c.again`, `c.reply`, `c.note`, `c.gift`), `what`, `right`, `rc`, `wdt`, `r.flat`, `#D.Stations() >= 2`, `D.Passphrase(c)`, `W.db.streaming`, `FXm.Mode()`, `landedAt[c.key]`, active `r.arcKey` shown state, plus a `paintEpoch` bumped on `FONT_READY` / `T.RefreshText`, `T.ApplyTheme`, and `UI_SCALE_CHANGED`.
- **Proof tests:**
  - Failing test first: queue 5 riders, run `D.RefreshNow()` once, then 10 unchanged `D.RefreshNow()` calls; hook row widget methods (`SetText`, `SetWidth`, `SetPoint`, `SetVertexColor`, `Show`, `Hide`) and assert **0 calls** on unchanged redraws, and immediate repaint on state, width, theme, font, or scale change.
- **Risk:** **Medium.** Stale row display if a hide or timer isn't invalidated. **Mitigation:** Clear `r.rowSig = nil` wherever `drawQueue` clears `r.c = nil` on hide (`1097`, `1217`), and skip caching while `r.arcKey and r.arcKey:IsShown()` (`rowArcane` `r.arcKeyUntil` expiry at `1198`).
- **Parallelism & dependencies:** Shares `Wuber/UI/Driver/Draw.lua` with Item 6 (serialize `Draw.lua` edits or combine cleanly); `Tokens.lua` hook only reads/bumps `paintEpoch` (coordinate with Item 7).

### 6. Re-land `#915` safely & Demand sheet first open (`demand1`)
- **What the player gets:** Opening the Demand sheet and refreshing the driver console creates fewer widgets and makes fewer redundant UI updates.
- **Files:**
  - `Wuber/UI/Driver/Draw.lua` + `tests/driverpause/garage270_draw_writes_test.lua` + `tests/speed/script_run_test.lua` (re-landing safe subset of reverted PR `#915`).
  - `Wuber/UI/Driver/Demand.lua`: `D.screens.demand` (`212–252`), `placeRow` (`126`), `Wuber/Theme/Forms.lua` (`T.Sheet` `928`).
  - `tests/speed/runs.lua` (`122`: `demand1 = { ops = 200000, api = 1500, new = 20 }`), `tests/speed/scenes.lua` (`66`).
- **Implementation:**
  1. Re-land `#915` keeping only writes where `Draw.lua` is sole owner (`shownAt`, `paintAt`, `wordsAt`, skipping `labelAt` if shared), invalidated on `T.ApplyTheme`, `T.RefreshText`, and `FONT_READY`.
  2. Lazy-create `s.empty` in `D.screens.demand` only when `#list == 0` / trim `T.Sheet` widget creation so `demand1` `new` widget count stays `<= 20`.
- **Proof tests:**
  - `tests/driverpause/garage270_draw_writes_test.lua` + `tests/speed/script_run_test.lua`.
  - Measure `demand1` `new` widget count via `tests/lib/runmeter.lua` (both empty and with `1+` demand rows) before and after.
- **Risk:** **Medium.** `#915` was previously reverted (`609accd`) because of stale writes. **Mitigation:** Restrict caching to `Draw.lua`-owned writes and invalidate on all theme/font/text refreshes.
- **Parallelism & dependencies:** `Demand.lua` is disjoint from everything else; serialize `Draw.lua` with Item 5.

### 7. Theme text & boxes — finish `#886` and close `#956`
- **What the player gets:** Text labels and hover highlights across every Wuber window skip redundant resizing and batch hover updates cleanly.
- **Files:**
  - `Wuber/Theme/Tokens.lua`: `T.Text` (`fontDirty`, `fitRoom`, `getText(self) == t`, `getWidth(self) == nw`, `not self.wuberBox`, `GetNumPoints < 2`), `T.SetFont`, `T.SetMaxLines`, `T.WholeOnHover` (batched into 1 `W.After(0, flushWhole)` per frame with per-label `pcall`).
  - `tests/perf270/tokens_test.lua` (14 tests, 7 fail before fix).
- **Proof tests:**
  - `tests/perf270/tokens_test.lua` + full hosted suite + hosted 9-language `layout-check` on `#886` after merging `origin/main`.
- **Risk:** **Medium.** Held before 2.7.0 ship due to stale-cache risk on text sizing. **Mitigation:** Rebase/merge `origin/main` into `#886` (`google/perf-tokens`) and let full hosted suite + 3-size/9-language layout-check verify zero regressions before merging; close `#956` (`claude/270-garage-tokens`).
- **Parallelism & dependencies:** Isolated to `Wuber/Theme/Tokens.lua` (coordinate `paintEpoch` hook if Item 5 lands first).

### 8. Fewer "No player named" bounces under load — baseline + remaining delta
- **What the player gets:** Busy servers see fewer "No player named ..." system errors in chat because stale names aren't whispered over a full outbox.
- **Files:**
  - `Wuber/Net/Transport.lua`: `TransportMod.namesLeft` (`75`), `Mod.flyRoom()` (`1110`), outbox `queue` gating for outgoing `K` lists.
  - `Wuber/Net/Discovery.lua`: `NETK.GOSSIP_TOLD_KEEP`, `NETK.GOSSIP_AGED_ASK`, `NETK.DIRECTORY_FRESH`, `heardGossip` (`1203`), second-hand `:N` name trust.
  - `Wuber/Net/Base.lua`, `Wuber/Net/Rides.lua`.
  - Tests: `tests/net/real_load_test.lua`, `tools/real-load.lua`, `tests/net/names_news_test.lua`, `tests/net/bounce_source_test.lua`.
- **Implementation:** Most of `#810` and `#811` is already on `main`. Measure 2.7.1 baseline on `main` across `6+6` seeds (`tests/net/real_load_test.lua` / `tools/real-load.lua`, Windows + Linux RNG). Land only the remaining delta: gate outgoing `K` lists on outbox room (`queue` in `Transport.lua` similar to `Mod.flyRoom()`), tighten trust in second-hand `:N` names if bounces remain elevated, and port any missing regression tests. Close `#810` and `#811` as superseded.
- **Proof tests:**
  - `6+6` seed baseline vs post-change bounce count in `tests/net/real_load_test.lua` + `names_news_test.lua` / `bounce_source_test.lua`.
- **Risk:** **Low–Medium.** Over-gating `K` lists could slow peer discovery. **Mitigation:** Compare `6+6` seed discovery/bounce metrics against 2.7.1 baseline.
- **Parallelism & dependencies:** Serialize `Wuber/Net/` edits with Items 1 and 2 where files overlap (`Transport.lua` is disjoint from Item 1 except `W.IsWarlock` in Item 9).

### 9. `W.IsWarlock` reusing `DR.Class`
- **What the player gets:** Checking whether you are a Warlock reuses the cached class lookup instead of calling the game API repeatedly.
- **Files:**
  - `Wuber/Net/Transport.lua`: `W.IsWarlock()` (`1098`, 28+ callers).
  - `Wuber/Drive/Core.lua`: `DR.Class()` (`470–480`, caches `classFile, classFn` after `W.loggedIn`).
- **Implementation:** In `W.IsWarlock()`, check `local DR = W.Drive; if type(DR) == "table" and type(DR.Class) == "function" then return DR.Class() == "WARLOCK" end`, keeping the existing `UnitClass("player")` fallback before `Drive/Core.lua` loads.
- **Proof tests:**
  - Failing test first: call `W.IsWarlock()` 10 times after `PLAYER_LOGIN` and assert `UnitClass` is called at most once (and re-queries if `UnitClass` is replaced).
- **Risk:** **Low.** `DR.Class()` already handles `UnitClass` replacement and pre-login calls. **Mitigation:** Keep `UnitClass("player")` fallback when `W.Drive` is not yet loaded.
- **Parallelism & dependencies:** Tiny change in `Transport.lua`; serialize with Item 8 if both edit `Transport.lua`.

---

## Group D: Screens & Words (Items 10–15)

### 10. Remaining places showing player names without `W.ShowName`
- **What the player gets:** Streamer hide-names mode masks mage and rider/driver names in Eats status text, First Fare cards, and Bell notices too.
- **Files:**
  - `Wuber/Eats/Order.lua`: `Eats.StatusText` (`545`) — wrap `o.mageName` with `W.ShowName(tostring(o.mageName or "?"), "mage", "as")`.
  - `Wuber/UI/Moments.lua`: `DRIVE_PAID` -> `ch.firstFare` (`976`) — store raw `who` instead of calling `call(W.Short, who)` early so `FirstFareCard` (`795`) `W.ShowName(S(ff.who), "rider", "as")` keeps consistent numbering.
  - `Wuber/Drive/Bell.lua`: `W.Print` (`448`, `514`) — wrap `bellName()` and `b.team` names with `W.ShowName(..., "driver", "full")`.
  - `tests/hidenames/drawn_test.lua`.
- **Proof tests:**
  - Failing test first in `tests/hidenames/drawn_test.lua`: test Eats buyer status toast, `FirstFareCard`, and `Bell.lua` prints under `W.db.streamHide = true`.
- **Risk:** **Low.** No new English strings. **Mitigation:** Verify `tests/hidenames/bypass_test.lua` and `drawn_test.lua` pass.
- **Parallelism & dependencies:** Disjoint files (`Eats/Order.lua`, `UI/Moments.lua`, `Drive/Bell.lua`) — can run in parallel with almost everything else.

### 11. Driver switches missing from Settings
- **What the player gets:** Every driver switch you can toggle by slash command is also available right in Settings.
- **Files:**
  - `Wuber/UI/Settings/Rows.lua`, `Wuber/UI/Settings/Panel.lua` (sync).
  - Reference switches in `Wuber/Drive/Commands.lua` (`DR.COMMAND_TOGGLES`, `86–105`) and `Wuber/Drive/Core.lua` (`DR.OPT_DEFAULTS`, `65–97`): `autoTrade`, `watchPublic`, `remindPay`, `needShards`, `raidsum`, `raidclick`, `awayGuard`, `watchBounty`, `shareNotes` (plus numeric `inviteCap`, `inviteTimeout` if desired).
  - `Wuber/Locales/*.lua` (9-locale PR **after** English feature PR merges).
  - `tests/probes2/b20_settings_probes_test.lua`, `tests/probes2/b20_probe_gate_test.lua`, `tests/buttons/google_b2_settings_probe_test.lua`, `lab/` (`LabBar`/probes if applicable).
- **Proof tests:**
  - Failing test first: Settings panel renders all 9 driver toggles and syncs with `DR.Opt` / `SETTINGS` events (`watchBounty`, `shareNotes`, etc.); Daylight UI layout check + `b20` probe/Lab gate tests pass.
- **Risk:** **Medium.** Adding 9+ rows to Settings affects layout height/fit across 9 languages. **Mitigation:** Keep English strings concise (maintainer-approved first) and verify Daylight layout check on `settings`.
- **Parallelism & dependencies:** Serialize `Wuber/UI/Settings/Rows.lua` with Item 4; serialize `Wuber/Locales/*.lua` as a single writer after merge.

### 12. Home cards that should hide when they no longer apply
- **What the player gets:** Ride Home hides the Wuber Eats card when Eats is off or unavailable, and stops suggesting your Hearthstone destination when you are already there.
- **Files:**
  - `Wuber/UI/Eats/Card.lua`: `Eats.HomeCard` / `draw` (`231–264`) — hide when `Eats.State()` is `"off"` or `"unavailable"`.
  - `Wuber/Net/ForYou.lua`: `homeSuggestion` (`75–93`), `questSuggestions`, `handinSuggestion` (`350–384`) — check `W.AlreadyAt(place.name)` in `homeSuggestion()`.
  - `tests/eats/`, `tests/net/foryou_test.lua`.
- **Proof tests:**
  - Failing test first: assert `Eats.HomeCard` is hidden when `eatsOff = true` or `Eats.State() == "unavailable"`, and `ForYou` omits `homeSuggestion` when `W.AlreadyAt(place.name)` is true.
- **Risk:** **Low–Medium.** Existing `tests/eats/` tests may assert the `"off"` card renders. **Mitigation:** Audit and update those expectations only if they explicitly tested the old always-shown behavior.
- **Parallelism & dependencies:** Disjoint files (`UI/Eats/Card.lua`, `Net/ForYou.lua`); can run in parallel with Groups A–C and E.

### 13. Stowaway spots list, each with its reason line
- **What the player gets:** Every spot in the Stowaway list shows a clear status or reason line so you always know what to do next.
- **Files:**
  - `Wuber/UI/Stow/Card.lua`: `drawRow` (`334–340`).
  - `Wuber/Stow/Here.lua`: `Stow.Here` (currently leaves `status == ""` when on the same continent and not at the spot).
  - `Wuber/Locales/*.lua` (9-locale PR **after** merge).
  - `tests/ui/stow/card_test.lua`.
- **Proof tests:**
  - Failing test first in `tests/ui/stow/card_test.lua`: spot on the same continent but not at the spot renders a non-empty reason/status line; Daylight UI layout check passes.
- **Risk:** **Low.** Text-width fit in `Stow/Card.lua`. **Mitigation:** Use maintainer-approved wording and verify `layout-check.lua --screen stow`.
- **Parallelism & dependencies:** Disjoint from other UI items except `Wuber/Locales/*.lua` (serialize locale PR).

### 14. One place per faction
- **What the player gets:** Faction-restricted places and Stowaway spots only appear for the faction that can actually use them, with no duplicates.
- **Files:**
  - `Wuber/Core/Places.lua`: `SIDE`, `W.PlaceForMe`, `W.PlaceUsable` (`441–460`).
  - `Wuber/Stow/Data.lua`: `Stow.POOL` (`84–103`).
  - `tests/core/place_words_test.lua`.
- **Proof tests:**
  - Failing test first in `tests/core/place_words_test.lua`: assert every entry in `W.PLACES` and `Stow.POOL` maps cleanly to `"H"`, `"A"`, or neutral (`nil`/`"B"`), no faction-specific place is missing from `SIDE`, and `W.PlaceUsable` filters lists without cross-faction duplicates.
- **Risk:** **Low.** **Mitigation:** Audit `W.PLACES` and `Stow.POOL` side by side before editing.
- **Parallelism & dependencies:** Disjoint from `UI/` and `Drive/`; can run in parallel with almost any item.

### 15. Cut duplicate/stale words
- **What the player gets:** Cleaner driver Earnings and Messages screens with no repeated hints, and an up-to-date What's New list without old 2.4/2.5 cards.
- **Files:**
  - `Wuber/UI/Driver/Earnings.lua`: `1393`, `1399`, `1524` (`hm.sub` `"tap a square"` and `hm.hollow` `"Hollow: riders asked while closed."` duplicate `T.Tip(hm, ...)`).
  - `Wuber/UI/Driver/Messages.lua`: `37–60`, `350–352`, `403–405` (`s.intro` + `r.when` repeat `T.Tip(r, m[1], ...)`).
  - `Wuber/UI/WhatsNew.lua`: `40–45`, `75–85`, `130` (remove `notes["2.4.3"]`/`"2.4.2"`, `notes["2.5.1"]`, `notes["2.5.2"]`), `55` (`notes["2.4.7"]`: `"Free only"` -> `"Open now"`).
  - Tests to update: `tests/locale/k4_driver1_test.lua:56`, `tests/v24/rem_words_c_test.lua:149`, `tests/ui/driver/earnings_test.lua:278`, `tests/layout/f3_j_screens.lua:89–125`, `tests/v24/f3_j_whatsnew_test.lua:180`, plus `tests/locale/fit_coverage.txt` (regenerated via merge driver / `premerge.py`).
- **Proof tests:**
  - Failing/updated tests in `earnings_test.lua`, `k4_driver1_test.lua`, `rem_words_c_test.lua`, `f3_j_whatsnew_test.lua`, plus Daylight UI layout check.
- **Risk:** **Low.** Removing old `WhatsNew` keys may break snapshot/layout tests expecting `2.5.1`/`2.5.2`. **Mitigation:** Update the listed test files in the same PR and regenerate `fit_coverage.txt` via the merge driver.
- **Parallelism & dependencies:** Disjoint from `Drive/`, `Net/`, and `Core/`; `Wuber/Locales/*.lua` cleanup runs in a serialized locale PR if needed.

---

## Group E: Behind the Scenes (Items 16–17)

### 16. `Wuber/Core/` SavedVariables pruning
- **What the player gets:** Your saved Wuber data stays lean over time instead of keeping stale per-build entries forever.
- **Files:**
  - `Wuber/Core/Runtime.lua`: `W.db.blockedBuild[build]` & `W.db.provenBuild[build]` (`589–654`) — only current `W.Build()` is read by `W.IsBlocked` / `W.IsProven`; prune `build ~= W.Build()` in `W.InitDB()` / `Runtime.lua`.
  - **Keep untouched (do not prune):**
    - `W.db.totals.drivers[driverKey]` (`Wuber/Core/Stats.lua:64–91, 169–201`): read by `W.RodeWith(key)` (`Wuber/FX/Nameplates.lua:509`) and `W.Stats().favouriteDriver`; pruning would lose rider-driver counts.
    - `W.db.drive.book.list[riderKey]` (`Wuber/Drive/Book.lua:24–29, 916–935`): holds user `note`, `gift`, `regulars`, and lives in `Wuber/Drive/`, not `Wuber/Core/`.
    - `W.db.chars[k].rank.seen[riderKey]` (`Wuber/Drive/Rank.lua:120–122`): already pruned on next rank ride (`d < today`) and lives in `Wuber/Drive/`.
    - Player-authored / bounded tables (`favs`, `hidden`, `watch`, `notes.list`, `drive.blocklist`, `favRuleset`, `chars`, `serverRuleset`, `serverRulesetChosen`, `milestones`, `tipsSeen`, `stow`, plus all tables already capped in `Stats.lua`, `Flights.lua`, `Net/Base.lua`, `Discovery.lua`, `Drive/Log.lua`, etc.).
  - Tests: `tests/core/base_test.lua`, `tests/core/runtime_cache_test.lua`.
- **Proof tests:**
  - Failing test first in `tests/core/runtime_cache_test.lua`: seed `W.db.blockedBuild` and `W.db.provenBuild` with old build keys plus current `W.Build()`, run init/prune, and assert old builds are removed while current `W.Build()` is preserved.
- **Risk:** **Low.** Pruning only stale `blockedBuild`/`provenBuild` keys cannot affect active gameplay. **Mitigation:** Explicitly guard against touching `totals.drivers`, `drive.book.list`, or player-authored tables.
- **Parallelism & dependencies:** Completely disjoint (`Wuber/Core/Runtime.lua`); safe to run in parallel with any group.

### 17. CurseForge page update for 2.7.1 / 2.7.2
- **What the player gets:** The CurseForge store page reflects the latest 2.7.1 and 2.7.2 features and upgrade notes for players.
- **Files:**
  - `release/curseforge-page.html`, `docs/curseforge-page.md` (currently at 2.6.5; `release/curseforge-page.md` is an old 2.4.3 draft).
  - Reference: `docs/release-notes-2.7.1.md`, `release/CHANGELOG-2.7.1.md` (and `2.7.0` equivalents).
- **Proof tests:**
  - `python tools/release-text-check.py --release` (`0` hits) + `scrub-check.py` (`0` hits). Verify every player-facing claim against code (`file:line` cited in PR/change notes, never in player text).
- **Risk:** **Low.** **Mitigation:** Obtain the live 2.7.1 CurseForge page text from the maintainer before drafting updates so no live edits are overwritten.
- **Parallelism & dependencies:** Docs-only PR (`docs/` + `release/`), runs quick checks only.

---

## Parallelism & Sequencing Summary
- **Parallel waves (disjoint files, max 4 open `google` PRs at once, >= 5 min between PRs):**
  - **Wave 1:** Item 7 (`#886` rebase + hosted check), Item 16 (`Core/Runtime.lua`), Item 14 (`Core/Places.lua`), Item 12 (`UI/Eats/Card.lua` + `Net/ForYou.lua`).
  - **Wave 2:** Item 1 (`Drive/Trade.lua` + `Net/Rides.lua`), Item 5 (`UI/Driver/Rows.lua` + `Draw.lua` part 1), Item 6 (`UI/Driver/Demand.lua` + `#915` safe subset), Item 10 (`Eats/Order.lua`, `UI/Moments.lua`, `Drive/Bell.lua`).
  - **Wave 3 (after `Queue.lua` / `Transport.lua` / `Draw.lua` free up):** Item 2 (`Drive/Queue.lua` + `Net/Base.lua`), Item 8 (`Net/Transport.lua` + `Discovery.lua` baseline + delta), Item 13 (`UI/Stow/Card.lua` + `Stow/Here.lua`), Item 15 (`Earnings.lua`, `Messages.lua`, `WhatsNew.lua`).
  - **Wave 4:** Item 3 (`Drive/Queue.lua` + `Careful.lua`), Item 9 (`Net/Transport.lua`), Item 4 (`Drive/Core.lua`, `Queue.lua`, `Cast.lua`, `Settings/Rows.lua`, `Rider/`), Item 11 (`UI/Settings/Rows.lua` + `Panel.lua`).
  - **Wave 5 (single `Wuber/Locales/*.lua` writer, sequential after English PRs merge):** 9-language locale PR(s) for Items 4, 11, 13, 15, plus Item 17 (CurseForge page).

---

## Open PR & Issue Decisions
- **Item 7:** Finish and merge **PR #886** (`google/perf-tokens`) after rebasing/merging `origin/main` and passing full hosted suite + 9-language layout checks; close **PR #956** (`claude/270-garage-tokens`).
- **Item 8:** Measure 2.7.1 baseline (`6+6` seeds) on `main`, land only the remaining outbox/`K`-list + second-hand-`:N` delta in a clean 2.7.2 PR, and close **PR #810** and **PR #811** as superseded.
- **Open GitHub issues:** Audited all 9 open issues (`#972`, `#971`, `#841`, `#398`, `#397`, `#396`, `#395`, `#394`, `#238`) — **none** match Items 1–17 (`#238` is general guard tests).

---

## Maintainer Approvals Needed (`needs-author` / Input)
1. **Item 4 (new English strings):**
   - Settings toggle label & hint/tooltip: `"Take the next rider while one is on the way"`
   - Rider queue chips/confirm text: `"1 ahead of you"`, `"2 ahead of you"`
2. **Item 11 (new Settings rows for 9 driver switches):**
   - Exact English label/description/tooltip for: `autoTrade`, `watchPublic`, `remindPay`, `needShards`, `raidsum`, `raidclick`, `awayGuard`, `watchBounty`, `shareNotes` (e.g., starting from `DR.COMMAND_TOGGLES` text: `"Open trade when a rider lands"`, `"Read public chat for requests"`, `"Remind riders who haven't paid"`, `"Only summon with a Soul Shard"`, `"Whisper raiders when summon starts"`, `"Ask raid to click the portal"`, `"Auto-pause when away on a rider"`, `"Show what riders want"`, `"Share notes with my own accounts"`).
3. **Item 13 (Stowaway fallback reason line):**
   - Exact English wording when a spot is on the same continent and the player is not there yet (e.g., `"Go to <place>"` / `"Somewhere in <zone>"` / `"Until <clock>"`).
4. **Item 15 (changed/trimmed English strings):**
   - Confirm cutting duplicate `hm.sub` / `hm.hollow` / tooltip lines in `Wuber/UI/Driver/Earnings.lua`, trimming `s.intro` / `r.when` in `Wuber/UI/Driver/Messages.lua`, and changing `"Free only"` -> `"Open now"` in `Wuber/UI/WhatsNew.lua:55` (`notes["2.4.7"]`).
5. **Item 17 (CurseForge 2.7.1 live text):**
   - Request the live 2.7.1 CurseForge page text (`"Wuber 2.7.1 is here"`, `"New in 2.7.1"`, `"Upgrading to 2.7.1"`) from the maintainer's chat before editing `release/curseforge-page.html` / `docs/curseforge-page.md`.

---

## Off-limits Boundaries
- Never touch `streamer-kit/`, site streamer pages, external `smalladdons` folders outside this repo, or any other open PRs (except `#886`, `#956`, `#810`, and `#811` as planned above).
