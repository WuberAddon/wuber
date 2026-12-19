# First Ride Tutorial — Implementation Report

## Summary
Built an interactive, animated First Ride Tutorial inside Wuber (`Wuber/UI/Tutorial/*`) that guides new players through their first summon, Warlock driving setup, Mage Wuber Eats setup, or a local Practice mode ride without sending any messages.

- **Animated Preview:** `TUTORIAL-PREVIEW.html` (delivered separately in the preview folder, with preview flag written).
- **Branch:** `google/first-ride-tutorial`

## New Files
- `Wuber/UI/Tutorial/Data.lua` (`UI.Tutorial.Data`): Saved state (`W.db.tutorial`), existing-ride guard (`HasExistingRides`), class detection, path/step sanitization, and `W.LWords` step copy for Rider (4 steps), Warlock Driver (4 steps), and Mage Eats (3 steps).
- `Wuber/UI/Tutorial/Practice.lua` (`UI.Tutorial.Practice`): Self-contained local `WuberTutorialPracticeCard` (`ready -> portal -> trade -> complete`) with zero network, chat, whisper, `W.drivers`, or `W.db.rides` mutations.
- `Wuber/UI/Tutorial/Overlay.lua` (`UI.Tutorial.Overlay`): `WuberTutorialRing` (pulsing `Alpha`), `WuberTutorialPointer` (bobbing `Translation`, smart above/below anchoring so it never clips offscreen), `WuberTutorialCard` (dynamic height, `T.Box` + `T.Reserve` for all 10 languages, `Translation` + `Alpha` slide-in), `WuberTutorialCelebrate` (6 non-text sparkle dots), `T.ReduceMotion()` support, and `HideAll()` cleanup.
- `Wuber/UI/Tutorial/Core.lua` (`UI.Tutorial.Core`): `W.UI.Tutorial` API, `Mod.Why()`, `WuberFrame` `OnShow`/`OnHide` hooks, event-driven step advancement (`PAGE`, `RIDE`, `SETTINGS`, `DRIVE_MODE`, `DRIVE_QUEUE`), combat pause/resume (`PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED`), `/reload` mid-tutorial resume, and `/wuber tutorial` replay.
- `tests/tutorial/tutorial_test.lua`: 17 fake-game tests covering contracts, `W.MissingParts()`, auto-start guards, all 3 paths, practice mode isolation, skip, `/wuber tutorial` replay, `/reload` mid-tutorial, combat pause/resume (including practice and celebration), reduce motion, and bogus/`NaN` saved-state clamping.
- `tests/layout/tutorial_screens.lua`: 5 layout scenes (`tutorial_rider_1`, `tutorial_rider_practice`, `tutorial_driver_1`, `tutorial_eats_1`, `tutorial_celebrate`).

## Minimal Edits to Existing Files
- `Wuber/Wuber.toc`: Added the 4 `UI\Tutorial\*.lua` entries at the end (new TOC files require a full game restart).
- `tests/fixtures/toc-order.txt`: Added the matching 4 entries.
- `Wuber/UI/Commands.lua`: Added nil-safe `/wuber tutorial` dispatch, `{ "UI.Tutorial.Core", "Why" }` in `WHY`, and the 4 `UI.Tutorial.*` entries in `MOD_PARTS`.
- `docs/MODULE-GUIDE.md`: Added concise entries for the 4 new `UI.Tutorial.*` modules.
- `Wuber/Locales/{deDE,esES,esMX,frFR,koKR,ptBR,ruRU,zhCN,zhTW}.lua`: Hand-translated the 52 missing tutorial keys (57/57 present, 0 missing) above `-- No longer in the code`.
- `tests/layout/extra_screens.lua`: Hooked `tutorial_screens.lua`.
- `tests/layout/allow.lua`: Added `^tutorial_` allow entries for intentional floating tutorial/practice/celebration overlays above Home/Drive.
- `tests/lib/files.lua`: Registered the 4 new `UI/Tutorial/*.lua` files in `F.ADDED`.
- `tests/r28/r28_n_why_test.lua`, `tests/r28/r28_o_why_test.lua`, `tests/locale/rider_screens_test.lua`: Added `UI.Tutorial.Core.Why` stub / `W.UI.Tutorial.Skip()` beside `EndCoach()`.

## Independent Adversarial Review
An independent reviewer agent inspected the code, ran live tests/layout checks, and tried to break the tutorial across 5 areas:
1. **Slash commands & `/reload` fallback:** Verified `/wuber tutorial`, `/wuber why`, `W.MissingParts()`, and the restart message when `UI.Tutorial` is absent.
2. **All buttons & paths:** Verified Rider (4 steps + celebration), Driver (4 steps), Eats (3 steps), Practice mode, Skip, Secondary switch, and Next/Done.
3. **Combat, empty/existing/bad data:** Caught 3 real bugs — `step = 999` / `NaN` auto-completing instead of clamping to step 1, combat during celebration reverting to step 4 on exit, and combat during Practice leaving `WuberTutorialPracticeCard` visible. All 3 were fixed and covered by new regression tests.
4. **Hard rules & security:** Verified 0 forbidden calls (`tools/forbidden.lua`), 0 `SendChatMessage` / `SetTradeMoney`, 0 `OnUpdate` scripts, 0 `Scale` animations on text frames, and 0 personal names / "free" / VIP / reward mentions.
5. **10-language layout fit:** Caught `deDE` `"Überspringen"` truncation on `c.skip`, pointer offscreen below Drive tab bar, and `tutorial_driver_1` unconfigured welcome card overlap. All fixed and re-verified with 0 problems across all 9 locales.

---

## DONE WITH PROOF
- `lua5.1 tools/check.lua`: `check: 195 files, 195 modules, 0 failures, 23 warnings`
- `lua5.1 tests/run.lua "tutorial"`: `17 passed, 0 failed, 0 pending, 12170 skipped`
- `lua5.1 tests/run.lua "eats switch"`: `5 passed, 0 failed, 0 pending, 12182 skipped`
- `lua5.1 tests/run.lua "accounts for every Wuber TOC file"`: `1 passed, 0 failed, 0 pending, 12186 skipped`
- `lua5.1 tests/run.lua "r28 REC-01"`: `24 passed, 0 failed, 0 pending, 12163 skipped`
- `lua5.1 tests/run.lua "stay_card: Close shows busy hour"`: `1 passed, 0 failed, 0 pending, 12186 skipped`
- `lua5.1 tests/run.lua "locale k3 driver1"`: `5 passed, 0 failed, 0 pending, 12182 skipped`
- `lua5.1 tests/run.lua "locale rider: Home's empty list"`: `1 passed, 0 failed, 0 pending, 12186 skipped`
- Break-and-restore proof: temporarily broke assertion in `tutorial: auto-starts on step 1 for new player with 0 rides` (`0 passed, 1 failed`), then restored (`1 passed, 0 failed`).
- `lua5.1 tools/layout-check.lua --screen tutorial_rider_1,tutorial_rider_practice,tutorial_driver_1,tutorial_eats_1,tutorial_celebrate --no-languages`: `GAUNTLET layout result=pass shots=45 problems=0 known=0 covered=0 daylight=0 routes=0 languages=0`
- `lua5.1 tools/layout-check.lua --screen tutorial_rider_1,tutorial_rider_practice,tutorial_driver_1,tutorial_eats_1,tutorial_celebrate --languages-only`: `GAUNTLET layout result=pass shots=45 problems=0 known=0 covered=0 daylight=0 routes=0 languages=0`
- `scrub-check.py` (public and private patterns): `0 hits` each.

## NOT DONE
- `tools/pr-checks.sh .`: ran twice via `cpucap.py`, hitting 600s per-chunk timeouts on 4 locale/surface shards under heavy host CPU load and 3 pre-existing missing keys (`%s - %s - %s`, `%s -> %s`, `%s (%s)`) in `locale_test.lua` on `main`. Left as a **DRAFT PR** for GitHub hosted CI to run the full suite cleanly.
- In-game WoW Forever client verification (maintainers only).

## ONLY THE REAL GAME CAN PROVE
- Visual positioning, animation smoothness, and click-through behaviour of `WuberTutorialRing`, `WuberTutorialPointer`, `WuberTutorialCard`, `WuberTutorialPracticeCard`, and `WuberTutorialCelebrate` inside the real WoW Forever 1.60.1 client.
- Font rendering and word-wrapping of all 10 languages in the live game client.
- Full game restart behaviour for the 4 new files in `Wuber.toc` and `/reload` resilience mid-tutorial in a live session.

## WHAT I AM LEAST SURE ABOUT
- Real-game `WuberFrame` strata/level interaction with every third-party UI or frame-scale combination when `WuberTutorialPointer` anchors above/below small controls like tab buttons.
