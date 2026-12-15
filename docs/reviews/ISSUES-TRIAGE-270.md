# Open Issues Triage (Wuber 2.7.0)

Triage of all qualifying open GitHub issues in `WuberAddon/wuber` against `origin/main` (`7d57dbf`, after `31a210b`).

- **Scope:** All 12 open issues on `WuberAddon/wuber` as of 2026-12-14, excluding issues labeled `google` (`#238`, `#394`, `#395`, `#396`, `#397`, `#398`, `#841`) and `#862`.
- **Qualifying open issues:** 4 (`#837`, `#766`, `#523`, `#475`).
- **Action taken on GitHub issues:** None (read-only triage; no issues commented on, labeled, or closed).

## Summary Table

| Issue | Title | Still true on main (`7d57dbf`)? | Likely `file:line` | Size | Merged / open PR |
|---|---|---|---|---|---|
| `#837` | Show recent customer ride history when hovering over ride count | **yes** — `r.again` chip has no `T.Tip`; `DR.RideCount` returns only `(n, last)` | `Wuber/UI/Driver/Rows.lua:556-557`, `Wuber/UI/Driver/Rows.lua:805-824`, `Wuber/Drive/Log.lua:1266-1282` | `M` | none |
| `#766` | Ride coupons for future services | **partial** — summon coupons shipped (`COUPON_SERVICES = { summon = true }`); `portal`/`food`/`water` not enabled | `Wuber/Drive/Raincheck.lua:688-693`, `Wuber/UI/Driver/Rows.lua:745-771` | `S` (or `M` for Eats) | Merged: `#778`, `#785`, `#815`, `#846`, `#849` |
| `#523` | look-260: the login memory budget test is red on the branch itself (9565 KB, limit 9497) | **no** — passes on `origin/main` (`2 passed, 0 failed`) | `tests/scenes/scenes_test.lua:169-184`, `tests/fixtures/scene-budgets.lua:16` | `S` | none (resolved on `main`) |
| `#475` | Surface mode: b4 api chat test fails on main (C_ChatInfo.SendChatMessage alias) | **no** — fixed in `420329b`; passes under `WUBER_SURFACE=1` (`1 passed, 0 failed`) | `tests/fakegame/google_b4_api_chat_test.lua:80-92` | `S` | none (fixed in `420329b`) |

---

## Detailed Findings

### `#837` — Show recent customer ride history when hovering over ride count
- **Still true on main (`7d57dbf`):** **yes**
  - `r.again` is created as `T.Chip(r, "", "muted")` at `Wuber/UI/Driver/Rows.lua:556-557` and populated in `paintAgain` (`Wuber/UI/Driver/Rows.lua:805-824`).
  - `T.Tip` is attached to `r.more`, `r`, `b` (Reply/Invite), and copy-box `f`/`eb` (`Wuber/UI/Driver/Rows.lua:257-258, 508, 551, 876, 927`), but never to `r.again`.
  - `DR.RideCount(name)` (`Wuber/Drive/Log.lua:1266-1282`) only returns `n, last` (count and last timestamp), not recent ride dates, destinations, payments, or tips.
- **How to reproduce in the fake game (sketch):**
  1. Seed `W.db.drive.log.rides` (and `team`) with multiple comma-separated ride entries (`"time,copper,name,dest,how,price"`) for a returning rider spaced >1800s apart, with `copper > price` on at least one ride to represent a tip.
  2. Open the driver console (`UI.Driver.Draw`), enqueue that rider so `paintAgain` shows `r.again`, and fire `r.again:GetScript("OnEnter")(r.again)`.
  3. Assert `GameTooltip` displays the last 5 rides (date, abbreviated destination, total payment, tip) and average tip; currently `r.again` has no `OnEnter` tooltip handler.
- **Likely `file:line`:** `Wuber/UI/Driver/Rows.lua:556-557`, `Wuber/UI/Driver/Rows.lua:805-824`, `Wuber/Drive/Log.lua:1266-1282`.
- **Size:** `M` (new log query helper grouping `rides` + `team` within `ONE_RIDE = 1800`, average-tip calculation, `T.Tip` on `r.again`, plus a follow-up locale PR for any new player-facing strings).
- **Merged or open PR covering it:** `none`.

### `#766` — Ride coupons for future services
- **Still true on main (`7d57dbf`):** **partial**
  - Summon ride coupons are implemented in `Wuber/Drive/Raincheck.lua:688-706`, persisted across `/reload` in `Wuber/Drive/Core.lua:1328`, integrated with `Wuber/Drive/Book.lua:727-743` and `Wuber/Drive/Net.lua:431, 444, 464, 622, 644`, and shown in the queue via `"Coupon available"` / `"Coupon redeemed"` chips in `Wuber/UI/Driver/Rows.lua:745-771`.
  - However, `COUPON_SERVICES = { summon = true }` (`Wuber/Drive/Raincheck.lua:691`) only enables `summon`; the issue body also mentions `portal`, `food`, and `water` (and Mages do not get portals per `AGENTS.md`).
- **How to reproduce in the fake game (sketch):**
  1. Call `DR.IssueCoupon("Rider-Realm", "summon")` and verify `DR.CouponState("Rider-Realm") == "available"`.
  2. Call `DR.IssueCoupon("Rider-Realm", "food")` (or `"portal"` / `"water"`) and observe it is rejected because `COUPON_SERVICES` (`Wuber/Drive/Raincheck.lua:691`) only allows `"summon"`.
- **Likely `file:line`:** `Wuber/Drive/Raincheck.lua:688-693`, `Wuber/UI/Driver/Rows.lua:745-771`.
- **Size:** `S` (to close as shipped for summons after maintainer confirmation, or `M` if extending `COUPON_SERVICES` to Eats food/water).
- **Merged or open PR covering it:** Merged: PR `#778` (`#766 Add ride coupons for summons`), PR `#785` (translations), PR `#815` (Lab Auto check), PR `#846` (coupon tooltip), PR `#849` (payment fixes).

### `#523` — look-260: the login memory budget test is red on the branch itself (9565 KB, limit 9497)
- **Still true on main (`7d57dbf`):** **no**
  - Verified directly on `origin/main` (`7d57dbf`):
    ```
    $ lua5.1 tests/run.lua "the login stays inside its memory budget"
    PASS  scenes: the login stays inside its memory budget
    PASS  scenes: the login stays inside its memory budget

    2 passed, 0 failed, 0 pending, 10794 skipped
    ```
  - Frozen budget is `login_kb = 9220` (+3% = 9497 KB) in `tests/fixtures/scene-budgets.lua:16`.
- **How to reproduce in the fake game (sketch):**
  - Run `lua5.1 tests/run.lua "the login stays inside its memory budget"` (`tests/scenes/scenes_test.lua:169-184`, which runs `SCENES.login(ctx)` five times and checks the median against `SC.memoryLimit(BUDGETS.memory.login_kb)`).
- **Likely `file:line`:** `tests/scenes/scenes_test.lua:169-184`, `tests/fixtures/scene-budgets.lua:16`.
- **Size:** `S` (stale branch report; already passing on `main`).
- **Merged or open PR covering it:** `none` (resolved on `main`).

### `#475` — Surface mode: b4 api chat test fails on main (C_ChatInfo.SendChatMessage alias)
- **Still true on main (`7d57dbf`):** **no**
  - Fixed in commit `420329b`, where `tests/fakegame/google_b4_api_chat_test.lua:86-92` unwraps `c.surfaceWrap` before comparing `c.env.C_ChatInfo.SendChatMessage` and `c.env.SendChatMessage`.
  - Verified directly on `origin/main` (`7d57dbf`):
    ```
    $ WUBER_SURFACE=1 lua5.1 tests/run.lua "b4 api chat"
    PASS  b4 api chat: ledger schema, honest evidence, and fake-game conformance

    1 passed, 0 failed, 0 pending, 10795 skipped
    ```
- **How to reproduce in the fake game (sketch):**
  - Run `WUBER_SURFACE=1 lua5.1 tests/run.lua "b4 api chat"` (`tests/fakegame/google_b4_api_chat_test.lua:80-92`).
- **Likely `file:line`:** `tests/fakegame/google_b4_api_chat_test.lua:80-92`.
- **Size:** `S` (already fixed on `main` in commit `420329b`).
- **Merged or open PR covering it:** `none` open (already fixed on `main` in commit `420329b`).
