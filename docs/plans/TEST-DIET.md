# Test Diet Proposal: Cut Wait Time, Keep (and Raise) Player-Visible Quality

> **Status:** Study + Proposal only (no tests or checks have been deleted or disabled).  
> **Goal:** Shrink per-PR wait time and CI noise while catching **more** of the bugs players actually see in game.

---

## Decision Checklist (for the maintainer)

- [ ] **Phase 1 (Zero-risk CI & bookkeeping relief):** Auto-fix or move `arch-guard`, `click-ratchet`, `fit_known` ("now fits"), `fakegaps270`, `tests/speed/runs.lua`, and `lab auto coverage` out of the per-PR merge gate (release/nightly only).
- [ ] **Phase 2 (Fast suite diet):** Trim or move the slowest non-player-outcome buckets (`net/channel_floor_265_test` seed count, `v24/chat_gauntlet_test` full replay, `lab/` + `lab_*` runner tests, `lessons/` CI meta-tests, `mutation/` tests, and redundant `r2x`–`r5x` historical round folders) to hourly/nightly/release runs.
- [ ] **Phase 3 (Cadence split):** Run quick check + changed-file tests per PR (~1–3 min), full suite hourly on `main` (or a merge queue), and 9-config layout + 9-language fit + full bookkeeping audit at release time only.
- [ ] **Phase 4 (Catch real player bugs):** Adopt the **Player-Outcome Test Rule** and add missing end-to-end tests for what riders and drivers actually see on screen, in chat, in channels, and in trade.

---

## 1. Measurements (Numbers, Not Opinions)

### 1.1 Test Suite Inventory (`tests/fixtures/test-times.txt` + live part scan)

- **Total test files/parts:** **1,715**
- **Total tests:** **11,146** (**8,924** timed in `tests/fixtures/test-times.txt`; **2,222** newer untimed tests)
- **Total recorded CPU time (timed tests only):** **11,923.7 s** (**198.7 CPU-minutes / 3.31 CPU-hours**)
- **Total assertion calls (`assert`, `eq`, `ok`, `has`, etc.):** **55,014**
- **Orphan entries in `test-times.txt` (removed/renamed tests):** **270** entries (**318.5 s**)

#### Breakdown by Area / Category

| Category | Files | Tests | Recorded CPU Time | Share of Time | Notes |
|---|---:|---:|---:|---:|---|
| Core / Net / UI / Drive / Feature (`root`, `run.lua`, `net`, `ui`, `drive`, `eats`, `driverlist`, `driverpause`, `multibox`, `front`, `comfort`, etc.) | 664 | 5,661 | 5,120.2 s | 42.9% | Core addon behaviour; includes `run.lua` (382 tests, 1,244.4 s) |
| Historical round / bug-hunt folders (`r28`–`r56`, `v24`, `d1`–`d4`, `p242`, `o2747`, `h24`, `gf`, `fga`, `fr`, `dec`, `bugsnext`) | 751 | 2,908 | 3,569.0 s | 29.9% | Point-in-time regression buckets; heavy overlap with feature tests |
| Lab / Tour / Probes (`lab`, `lab244`, `buttons`, `probes2`) | 74 | 372 | 1,124.6 s | 9.4% | In-game Lab harness & tour probe walkers; frequent CI noise |
| Locale / Text-fit / Look (`locale`, `localisation`, `look260`) | 67 | 763 | 810.7 s | 6.8% | Duplicates much of `layout-languages` CI jobs |
| Bookkeeping / Meta / Lessons / Fakegame (`lessons`, `fakegame`, `fakepins2`, `fakegaps270`, `guard270`) | 57 | 281 | 687.7 s | 5.8% | Gate/CI/script self-tests & shape ledgers |
| Mutation tests (`mutation`) | 87 | 1,100 | 564.8 s | 4.7% | Synthetic mutation checks; high setup overhead |
| Speed / Perf / Soak (`speed`, `perf270`, `perf271`, `soak`) | 15 | 61 | 46.7 s | 0.4% | Runner-speed sensitive (`tests/speed/runs.lua`) |
| **Total** | **1,715** | **11,146** | **11,923.7 s** | **100.0%** | **57.1% of CPU time is outside Core/Net/UI/Drive/Feature** |

#### Top 25 Slowest Test Parts (Recorded vs Live Sample)

Live local sample via `cpucap` (below-normal priority) confirmed `test-times.txt` tracks real wall-clock cost at ~0.42x–0.66x on a fast desktop:
- `comfort/motion_test`: recorded **71.7 s**, live **30.1 s** (0.42x, 3 tests)
- `localisation/localised_clients_test`: recorded **80.8 s**, live **37.6 s** (0.47x, 230 tests)
- `bugsnext/left_before_summon_test`: recorded **103.5 s**, live **68.6 s** (0.66x, 4 tests)

| Rank | Test Part | Tests | Recorded Time | % of Suite | Checks | Area |
|---:|---|---:|---:|---:|---:|---|
| 1 | `run` (`tests/run.lua` built-in tests) | 382 | 1,244.4 s | 10.4% | 389 | Core / Net / Ride / Driver / Map |
| 2 | `net/channel_floor_265_test` | 5 | 600.0 s | 5.0% | 12 | 12-seed × 5-state 20-min channel sim (144k ticks) |
| 3 | `v24/chat_gauntlet_test` | 17 | 438.1 s | 3.7% | 33 | 1,471-line public/whisper chat replay |
| 4 | `lab/lang_run_test` | 7 | 283.8 s | 2.4% | 37 | Lab `LangRound.lua` multi-reload walk |
| 5 | `lab_photo` | 27 | 185.6 s | 1.6% | 195 | Lab screenshot/photo runner |
| 6 | `round4` | 143 | 176.2 s | 1.5% | 989 | Historical round 4 regression |
| 7 | `dec/dec_r_lines_test` | 27 | 158.7 s | 1.3% | 279 | December regression bundle |
| 8 | `r51/c_raidcue_test` | 15 | 133.5 s | 1.1% | 5 | Raid cue regression |
| 9 | `promises/b18_upgrade_matrix_test` | 6 | 121.3 s | 1.0% | 65 | SavedVariables upgrade matrix |
| 10 | `lessons/pr_checks_since_test` | 7 | 114.7 s | 1.0% | 50 | `pr-checks.sh` `--since` script test |
| 11 | `round8_review_adv` | 26 | 107.2 s | 0.9% | 110 | Historical round 8 review tests |
| 12 | `bugsnext/left_before_summon_test` | 4 | 103.5 s | 0.9% | 23 | Left-before-summon regression |
| 13 | `locale/secure_fit_test` | 61 | 102.8 s | 0.9% | 25 | Locale secure button text fit |
| 14 | `probes2/b20_probe_gate_test` | 7 | 97.0 s | 0.8% | 31 | Tour control probe bookkeeping gate |
| 15 | `lessons/pr_checks_languages_test` | 9 | 94.9 s | 0.8% | 55 | `pr-checks.sh` languages flag test |
| 16 | `look260/console_row_snap_test` | 53 | 94.7 s | 0.8% | 42 | 2.6.0 console row snap |
| 17 | `localisation/lng_offline_test` | 13 | 88.5 s | 0.7% | 23 | Offline localisation walk |
| 18 | `lab_run` | 28 | 87.4 s | 0.7% | 513 | Lab runner integration |
| 19 | `lessons/l26_suite_lock_test` | 15 | 85.2 s | 0.7% | 49 | `suite-par.sh` lock script test |
| 20 | `buttons/rider5_test` | 4 | 84.4 s | 0.7% | 1 | 1-check tour button probe |
| 21 | `lab/photo_gated_test` | 15 | 82.6 s | 0.7% | 101 | Lab gated photo runner |
| 22 | `localisation/localised_clients_test` | 230 | 80.8 s | 0.7% | 29 | 9-locale client boot matrix |
| 23 | `lessons/l26_lab_auto_coverage_test` | 6 | 80.0 s | 0.7% | 21 | Lab Auto-check coverage bookkeeping |
| 24 | `lab_passive` | 19 | 78.8 s | 0.7% | 147 | Lab passive runner |
| 25 | `locale/fit_handbuilt_test` | 11 | 74.6 s | 0.6% | 6 | Handbuilt locale fit |

---

### 1.2 GitHub Actions History (Measured via `gh run list` / `gh api`)

#### 7-Day Volume (2026-12-10 to 2026-12-17, `ci.yml` last 1,000 runs)
- **Total runs in 7 days:** **1,000** (~143 runs/day; each code PR spawns up to **38 runner jobs**: `quick`, `quick-changed`, `route`, `overflow-wait`, `suite` ×18, `layout` ×9, `layout-extra`, `layout-languages` ×5, `all-checks`)
- **Conclusions:** **603 success (60.3%)**, **249 failure (24.9%)**, **144 cancelled (14.4%)**, **4 in_progress (0.4%)**

#### Detailed Breakdown of the Last 300 Runs (2026-12-14 to 2026-12-17)
- **Conclusions:** 174 success, 62 failure, 61 cancelled, 3 in_progress
- **Wall-clock latency:**
  - Passing runs: **median 14.4 min**, **p90 22.6 min**, **max 37.9 min**
  - Failing runs: **median 16.8 min**, **p90 22.2 min**, **max 40.9 min**
- **By event:** `pull_request` = 128 success / 62 failure / 11 cancelled; `push` (main) = 43 success / 50 cancelled; `schedule` = 2 success; `workflow_dispatch` = 1 success

#### Root Cause Classification of All 62 Failed Runs (2026-12-14 to 2026-12-17)

| Primary Failure Cause | Failed Runs | Share of Failures | Real Addon Bug or Noise? |
|---|---:|---:|---|
| Feature / PR-in-progress test failures (incl. `WhatsNew` release-card tests) | 32 | 51.6% | Mixed: PR-in-progress fixes & `WhatsNew` state coupling |
| `fakegaps270` shape-drift tests (6–7 tests failing on unrelated PRs) | 10 | 16.1% | **Noise** (fake-game shape drift) |
| Stale Lab tests & `lab auto coverage` / `b4 api facts` | 9 | 14.5% | **Noise** (Lab out of sync with Wuber, e.g., blocked channel PR) |
| `arch-guard` failing on `release/2.7.1`, `release/2.7.2`, `release/2.7.3` | 3 | 4.8% | **Noise** (bookkeeping guard blocking release PRs) |
| Bookkeeping gates (`click-ratchet`, `probes2 b20 gate`, `b4 button gate`) | 3 | 4.8% | **Noise** (hand-maintained ledger/ratchet behind) |
| `tests/speed/runs.lua` (`script runs` budget variance on CI runners) | 2* | 3.2% | **Noise** (shared runner CPU variance; appeared in **11** runs total) |
| Layout / locale clipping (incl. `fit_known` "now fits: take it off") | 2 | 3.2% | **Noise / Layout** (`fit_known` failed **47×** with "line moved" warnings) |
| PR text / quick check (`release-text-check`) | 1 | 1.6% | **Real check** (public-text hygiene) |
| **CI Infrastructure (`overflow-wait` failures across runs)** | *(16 runs)* | *(25.8%)* | **Noise** (overflow runner pool timeout/mismatch) |

**Key takeaway:** **48.4% of failed CI runs (30 of 62)** were pure bookkeeping, stale Lab tests, fake-game shape drift, runner speed variance, or CI overflow infrastructure — **not** a bug in the PR's addon code. Even `fit_known.lua` emitted **"now fits: take it off"** errors when translations *improved*.

---

### 1.3 Real Bugs That Reached Players (Escaped-Bug Audit)

Sources: `docs/release-notes-2.6.5.md` through `docs/release-notes-2.7.3.md`, open/closed GitHub issues, and recent hotfix commits.

| # | Bug That Reached Players | Release / Issue | Existing Tests? | Why Existing Tests Missed It |
|---:|---|---|---|---|
| 1 | **False "Group full" hid all second-hand drivers** from "Open now" | 2.7.3 (`#1020`) | Yes (`RingRider`, `DriverList` unit tests) | Tests checked internal driver tables/fields; none rendered the rider card UI (`Open now` + label text `"Group full"`) for a ring-told row |
| 2 | **PvE players shown PvP drivers** (same-named alt / mixed channel) | 2.7.2 (`#998`, `#1015`) | Yes (`real_realm_test`, `ruleset`) | Channel discovery tests didn't assert that a PvE rider's visible driver list excludes PvP drivers across the hidden channel |
| 3 | **Paid rides & settlement lost across `/reload` or logout** | 2.7.2 (`#999`) | Yes (reload tests) | Tested ride-in-progress state, not driver earnings/settlement persistence across logout + `/reload` |
| 4 | **Group-full invite error leaves rider stuck in "invited" for 90s** | Open `#1033` | Yes (`Drive` invite tests) | No end-to-end test driving a real `ERR_GROUP_FULL` system message into the rider's visible status & button state |
| 5 | **Reloading mid-summon locks big summon button for up to 5.5 min** | Open `#1032` | Yes (`Drive` reload tests) | Checked `W.ride` restoration, not whether the driver's big button is clickable after `/reload` |
| 6 | **Simple mode "Where to?" offers active "Summon me" for rider's current city** | Open `#1028` | Yes (`ui` / `Home` tests) | Checked place list data, not button enabled/visible state when rider is already in that city |
| 7 | **Simple mode "Where to?" header counts drivers over price limit** while tile says none | Open `#1027` | Yes (`Home` tests) | Asserted tile text or count separately, never consistency between header count and tile text |
| 8 | **Declining invite with auto-accept off still shows "Wuber accepted ...'s invite"** | Open `#1026` | Yes (invite tests) | Tested auto-accept ON path; didn't assert rider's visible toast/status on manual decline |
| 9 | **Second summon after cancelled/expired summon leaves rider on old step** | Open `#1025` | Yes (summon timeout tests) | Single-summon tests only; no multi-summon sequence verifying rider UI resets |
| 10 | **Auto-booking snaps back to Home instead of Sorry screen** when last driver fails | Open `#1024` | Yes (booking tests) | Asserted `W.ride == nil` instead of which screen (`Sorry` vs `Home`) is shown to the rider |
| 11 | **Danger shield tooltip/text implied PvP realm** instead of landing-spot danger | 2.7.2 (`#1006`) | Yes (shield tests) | Tested icon visibility, not tooltip wording shown to players |
| 12 | **Driver status text overlaps Bug / Improve windows** | 2.7.1 (`#952`) | Yes (`layout-check`) | `layout-check` didn't open Bug/Improve sheets simultaneously with the docked Drive strip |
| 13 | **Last Ride mode closes before thanking & removing final customer** | 2.7.0 (`#920`) | Yes (`LastRide` tests) | Tested flag toggle, not chat whisper + group kick ordering before shift end |
| 14 | **Gifted summon still triggers payment collection on arrival** | 2.7.0 (`#792`) | Yes (`Gifted` tests) | Tested stamp state on driver, not whether rider's Pay screen / reminder appears |
| 15 | **Wrong invite on Mage selling portals; Oops didn't block re-invite** | 2.7.0 (`#862`) | Yes (chat parser) | Parser tests checked individual lines, not Oops -> subsequent chat line re-invite |
| 16 | **Tall window wrongly rejected on 720p–800p screens at default size** | 2.6.5 (`#838`) | Yes (`layout-check`) | Layout configs tested `1920x1080`, `2662x2089`, `3840x2160` — never `1280x720` / `1366x768` |
| 17 | **Disabling auto-reply also prevented automatic invites** | 2.6.5 (`#750`) | Yes (`Drive` chat tests) | Tested with default settings; didn't test `autoReply=false` + `autoInvite=true` |
| 18 | **Driver/rider stuck or silent when channel slots full / kicked / reloaded** | 2.6.5 (20+ fixes) | Yes (`Net` tests) | `Net` tests mocked clean channel joins; didn't assert rider sees open driver within 10s when slots are full |
| 19 | **Coupon ride showed full fare to rider; raincheck taken twice on reload** | 2.6.5 | Yes (`Drive`/`Pay` tests) | Tested driver and rider in separate unit tests, not the end-to-end fare both sides see |
| 20 | **Public chat lines (`lf1m`, `layer`, `have summon`, `weapon trainer`) caused wrong auto-invites** | 2.6.5 / 2.7.2 (`#749`, `#1013`) | Yes (`chat_gauntlet_test`) | 438s gauntlet measured aggregate recall % on old fixtures instead of player-reported false-invite patterns |

---

## 2. Findings

### 2.1 High-Cost, Low-Signal Cut / Demote Candidates
1. **`net/channel_floor_265_test` (600.0 s, 5 tests, 12 checks):** Runs 12 seeds × 5 states × 20 simulated minutes (144,000 ticks) on every single PR. Already supports `WUBER_FLOOR_SEEDS=n`. Running 2 seeds on PRs (or moving 12-seed statistical soak to nightly/release) saves **~500 s CPU** per PR with zero loss of functional coverage.
2. **`v24/chat_gauntlet_test` (438.1 s, 17 tests, 33 checks):** Replays 1,471 lines across multiple modes for aggregate recall floor checks. Did not prevent `#749` or `#1013` false-invite bugs. Sampled 200-line smoke on PRs + full 1,471-line run nightly saves **~370 s CPU**.
3. **Lab & Tour Probe suite in PR CI (`lab/`, `lab_*`, `buttons/`, `probes2/` — 1,124.6 s, 9.4% of suite):** Caused **9 of 62 (14.5%)** recent CI failures, including blocking the channel fix (`claude/channels-keep-general-trade`). Lab is a separate in-game test addon; stale Lab tests should not block addon PRs.
4. **Historical round/bug-hunt folders (`r28`–`r56`, `d1`–`d4`, `p242`, `o2747`, `h24`, `gf`, `fga`, `fr`, `dec`, `bugsnext` — 751 files, 2,908 tests, 3,569.0 s / 29.9%):** Many duplicate `Core/Net/UI/Drive` unit tests or test long-fixed 2.4/2.5 UI quirks (`WhatsNew` card dodging, old console snaps). Merging true invariants into feature suites and retiring/moving historical bundles to nightly/release cuts **~2,500–3,000 s CPU**.
5. **`lessons/` CI-script meta-tests (634.2 s, 25 files):** Tests `pr-checks.sh` and `suite-par.sh` shell scripts on every addon PR (`pr_checks_since_test` 114.7 s, `pr_checks_languages_test` 94.9 s, `l26_suite_lock_test` 85.2 s, `pr_checks_cpu_test` 73.1 s). Should only run when `tools/` changes.
6. **`mutation/` tests (564.8 s, 87 files, 1,100 tests):** Synthetic mutation checks better suited for nightly/release than every PR push.

### 2.2 Duplicate & Redundant Work
- **`quick-changed` vs `suite`:** Every code PR runs changed-file tests in `quick-changed` (`WUBER_SURFACE=1`) AND runs all 11,146 tests again in `suite` (72 shards).
- **`locale/` + `localisation/` (632.6 s) vs `layout-languages` (5 CI runners):** Both check 9-language client boots and text fit. Keep `layout-languages` for locale/UI PRs and release; skip redundant `localisation/` walks on non-UI PRs.
- **9 layout runners (`3 resolutions × 3 scales`) on every UI tweak:** Running `1920x1080@1` + `1280x720@1` (which catches `#838` small-screen bugs!) on PRs and all 9 configs at release cuts layout runners from **10 -> 2** per UI PR.

### 2.3 Bookkeeping Blockers (Zero-Bug Merge/Release Delays)
- `arch-guard` blocked 3 consecutive release PRs (`2.7.1`, `2.7.2`, `2.7.3`) because `ARCHITECTURE.md` was updated.
- `fakegaps270` failed **10 unrelated PRs** simultaneously due to fake-game shape drift.
- `tests/speed/runs.lua` failed **11 CI runs** on shared runner CPU jitter.
- `fit_known.lua` failed runs when translations *improved* (`now fits: take it off`).
- `click-ratchet`, `probes2 b20`, `b4 button gate`, `lab auto coverage` blocked PRs for hand-maintained ledger rows rather than addon bugs.

### 2.4 Player-Visible Test Gaps
1. **Rider driver-list & card rendering:** What the rider actually sees (`Open now` count, card label `"Group full"` vs price/place, ring-told vs direct drivers).
2. **Realm / faction / channel isolation:** PvE rider never sees PvP driver in UI list; cross-faction driver never appears.
3. **Multi-step ride state & `/reload` recovery:** Decline, group-full error, reload mid-summon, second summon after cancel, paid ride persistence.
4. **Visible trade & money:** Rider Pay screen & whisper match agreed fare / coupon / gift state.
5. **Small-screen (`1280x720`) & overlapping sheets:** Bug/Improve/WhatsNew over docked Drive strip.

---

## 3. Ranked Cut / Merge / Move Proposal

| Rank | Target | Action | CPU Time Saved | Noise Avoided | Risk |
|---:|---|---|---:|---|---|
| 1 | `tools/gates.lua` ledgers/ratchets (`arch-guard`, `click-ratchet`, `b4/b20` gates, `fit_known` "now fits") | **Move to release-only** (or auto-update) | ~250 s + 6+ gate PRs | Eliminates **~10%** of failed CI runs & release blocks | **Low** — ledgers still audited before release |
| 2 | `lab/`, `lab_*`, `lab244/`, `l26_lab_auto_coverage_test` | **Move to nightly / manual Lab run** | **1,125 s** | Eliminates **14.5%** of failed CI runs (stale Lab) | **Low** — Lab is a separate dev addon |
| 3 | `net/channel_floor_265_test` (12 seeds -> 2 seeds on PR; 12 seeds nightly) | **Trim PR seeds** | **500 s** | Fewer shard timeouts | **Low** — functional paths still tested |
| 4 | `v24/chat_gauntlet_test` (1,471 lines -> 200-line PR smoke; full nightly) | **Trim PR fixture** | **370 s** | Faster shards | **Low** — add targeted tests for reported false-invites |
| 5 | `lessons/` CI-script tests (run only when `tools/` changes) | **Scope to `tools/` PRs** | **634 s** | Zero unrelated PR cost | **None** — addon PRs don't touch `tools/` |
| 6 | `mutation/` folder (87 files, 1,100 tests) | **Move to nightly / release** | **565 s** | Faster PR shards | **Low** — mutation tests don't replace feature tests |
| 7 | `fakegaps270/` & `tests/speed/runs.lua` | **Move to nightly / warning-only** | **50 s** | Eliminates **16.1%** (`fakegaps270`) + **3.2%** (`runs.lua`) noise | **Low** — neither tests shipped player behaviour |
| 8 | Historical round folders (`r28`–`r56`, `d1`–`d4`, `p242`, `o2747`, `h24`, `gf`, `fga`, `fr`, `dec`, `bugsnext`) | **Merge unique invariants into `core/net/ui/drive`; move rest to nightly/release** | **~2,800 s** | Eliminates brittle `WhatsNew`/old-UI flakiness | **Medium** — requires one-time invariant audit |
| 9 | `layout` (9 configs -> 2 on PR: `1920x1080@1` + `1280x720@1`) & `layout-languages` (release/Locale PRs only) | **Scope to UI/Locale; full 9×9 at release** | **13 CI runners/PR** | Cuts overflow queue & `fit_known` noise | **Low** — catches small-screen bugs earlier |
| 10 | `ci-overflow` split (`route` + `overflow-wait`) once PR suite shrinks | **Retire overflow split** | **2–5 min wait/PR** | Eliminates **25.8%** `overflow-wait` infra failures | **Low** — 4–6 shards fit easily on home pool |

---

## 4. Proposed Testing Cadence

| Cadence | What Runs | Expected Wait Time |
|---|---|---|
| **Per Change (Local)** | `lua5.1 tools/check.lua` + `tests-for.lua --run <changed>` + `scrub-check.py` (public + private) | **< 45 s** |
| **Per PR (GitHub)** | `quick` (scrub, `check.lua`, public-text) + **Core/Net/UI/Drive PR Suite** (~4–6 shards, ~4,500s CPU total) + 2-window layout (only if `Wuber/UI/` or `Theme/` changed) | **2–4 min** (down from 14.4–22.6 min; 6–8 runners vs 38) |
| **Hourly / Shared `main` Integration** | Full remaining suite (`channel_floor` 12-seed, `chat_gauntlet`, `mutation/`, historical rounds, `speed/`, `fakegaps270`) | **~8–10 min** (background, never blocks PRs) |
| **Per Release (`release/x.y.z`)** | Wide full suite + all 9 layout configs + all 9 `layout-languages` + Lab suite + all `tools/gates.lua` ledgers/ratchets + `release-text-check.py` | **~15–20 min** (once per release) |

---

## 5. Rule for NEW Tests

> **Every new bugfix or feature test MUST assert what the player sees, hears, clicks, or loses — never internal tables alone.**

### Concrete Examples

**Example 1 — Tonight's false `"Group full"` bug (2.7.3):**
- **Bad (misses the bug):** `eq(rider.W.drivers[key].seats, nil)` — checks an internal table field; passes even if the UI renders `"Group full"` and hides the card from `"Open now"`.
- **Good (catches the bug):** Open the Rider window on `"Open now"`, receive a ring-told `D` row from a peer, and assert the driver card **is visible** in the list, **does not** show `"Group full"`, and the `"Request"` button is clickable.

**Example 2 — PvE/PvP channel mixup (2.7.2):**
- **Bad (misses the bug):** `eq(Chan.Parse(msg).ruleset, "P")` — unit-tests the parser in isolation; passes even if `DriverList` still shows PvP drivers to a PvE rider.
- **Good (catches the bug):** Boot a PvE rider and a PvP driver on the shared channel, open the Rider window, and assert the PvP driver **never appears** in the rider's visible list, `"Open now"` count, or map pins.

---

## 6. Totals: Today vs After

| Metric | Today | After Proposal | Change |
|---|---:|---:|---|
| **PR Suite Tests** | 11,146 | ~5,500–6,000 (focused) + full hourly on `main` | **-45% to -50% on PRs** |
| **PR Suite CPU Time** | 11,923.7 s (199 min) | ~4,500–5,200 s (75–87 min) | **-56% to -62%** |
| **Runner Jobs per Code PR** | 38 jobs (home + overflow) | 6–8 jobs (home pool only) | **-80% runners** |
| **PR Wall-Clock Wait (median / p90)** | 14.4 min / 22.6 min | **2–4 min / 5 min** | **~4×–5× faster** |
| **CI Noise Failure Rate** | **48.4%** (30/62 failed runs) | **< 10%** (gates/Lab/overflow removed from PRs) | **-80% noise** |
| **Real Player-Bug Catch Rate** | Missed 20+ shipped/open UI & state bugs | **Higher** (all new/top bugs gated on player-visible outcomes + `1280x720`) | **More real bugs caught** |
