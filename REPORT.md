# Wuber Living Themes — Engineering Report

> Status: **Complete & PASS** — `pr-checks: mode=light check=ok suite=quick transcript=- layout=- languages=- scrub=0/0 => PASS in 13m26s` (`#86`). All 9 skins + colourblind variants pass WCAG contrast (0 failures), readable v2 coin-burst screenshots/GIFs visually verified, `layout-check.lua` clean, 0 scrub hits.
> Branch: `google/living-themes` (worktree: `F:/google-wuber-themes`).

## Overview

Living Themes adds 9 named skins (plus colourblind-safe overrides), flat phone-style procedural textures, pooled zero-GC particles, shared-driver living motion effects, a live Settings Theme Picker, a first-login Quick Setup screen, and the `/wuber theme test` 20-second showcase. Existing theme IDs (`T.THEME_ORDER`) and public addon namespaces (`W.*`, `T.*`, `UI.*`, `DR.*`, `D.*`, `FX.*`) are preserved.

## Skins (9 Named Skins + Colourblind-Safe Variants)

Palette tokens follow the finalized contract (`#15`): `bg`, `nightTop`, `panel`, `card`, `hover`, `line`, `text`, `ink`, `muted`, `accent`, `gold`, `amber`, `red`, `border`, `glow`, `particle`, plus `isLight`, `particleKind`, and per-skin `cb` (colourblind-safe) overrides (`accent`, `amber`, `red`, `glow`, `particle`).

| # | Skin ID | Display Name | Mode | Particle Kind | Core Hex (`bg` / `card` / `accent` / `glow`) | Colourblind-Safe Override (`accent` / `amber` / `red` / `glow` / `particle`) |
|---|---------|--------------|------|---------------|----------------------------------------------|-----------------------------------------------------------------------------|
| 1 | `arcane_plasma` | Arcane Plasma | Dark | `motes` | `#0B0B16` / `#211E3B` / `#A974F5` / `#C28CFF` | `#56B4E9` / `#E69F00` / `#D55E00` / `#7CC9F2` / `#8DD3F7` |
| 2 | `fel_fire` | Fel Fire | Dark | `embers` | `#08110D` / `#182C23` / `#3CE08E` / `#58F5A6` | `#009E73` / `#E69F00` / `#D55E00` / `#33C69E` / `#7CE0C3` |
| 3 | `liquid_gold` | Liquid Gold (BALLER) | Dark | `coins` | `#0F0C07` / `#261E10` / `#F9C53E` / `#FFE17D` | `#E69F00` / `#F0E442` / `#D55E00` / `#F2C14E` / `#F7DC6F` |
| 4 | `molten` | Molten | Dark | `embers` | `#120A07` / `#2C1B14` / `#FF7A3D` / `#FF9B54` | `#E69F00` / `#F0E442` / `#D55E00` / `#F5B841` / `#F7C866` |
| 5 | `frost` | Frost | Dark | `snow` | `#071019` / `#172A3C` / `#66D1FF` / `#8EE2FF` | `#56B4E9` / `#E69F00` / `#D55E00` / `#89CCF0` / `#E3F4FC` |
| 6 | `shadow` | Shadow | Dark | `wisps` | `#0A0710` / `#1F1630` / `#C066FF` / `#D896FF` | `#CC79A7` / `#E69F00` / `#D55E00` / `#DE9EC2` / `#E6B5D1` |
| 7 | `daylight_deluxe` | Daylight Deluxe | Light (`isLight=true`) | `dust` | `#EEF0F6` / `#FFFFFF` / `#6D3FD6` / `#8B63E8` | `#0072B2` / `#B86E00` / `#B84700` / `#3A97CC` / `#56B4E9` |
| 8 | `midnight_neon` | Midnight Neon | Dark | `sparks` | `#060812` / `#151B33` / `#2CE6FF` / `#FF4FD8` | `#56B4E9` / `#E69F00` / `#D55E00` / `#F0E442` / `#56B4E9` |
| 9 | `colorblind_safe` | Colourblind-Safe | Dark | `shapes` | `#080D14` / `#182638` / `#56B4E9` / `#80C8F0` | `#56B4E9` / `#F0E442` / `#D55E00` / `#80C8F0` / `#F0E442` |

## Living Effects

### Living Motion (`Wuber/FX/Living/Motion.lua` — `W.FX.Motion`)
One shared hidden `OnUpdate` driver with a flat swap-remove array and fixed 32-slot burst pool. Uses `SetFormattedText` for count-ups, no `Scale` animation anywhere, zero per-frame table/string/closure allocations. Stops when hidden, in combat (`InCombatLockdown()`), when Reduce Motion is enabled, or when `W.db.fx == "off"`.

| Effect | API | Description |
|--------|-----|-------------|
| Liquid bottom-up button fill | `AttachLiquid(btn, opts)` | Wave-masked bottom-up fill on hover/press (`:SetColor`, `:SetProgress`, `:ShowHover`, `:ShowPress`, `:HideFill`, `:Stop`, `:Refresh`). |
| CTA breathing & sweep | `AttachCTA(btn, opts)` | Breathing halo and border sweep on the Request / Go Open CTA button (`:SetColor`, `:SetActive`, `:Start`, `:Stop`, `:Refresh`). |
| Portal swirl behind logo | `AttachPortalSwirl(host, opts)` | Layered outer/inner portal swirl and core glow behind the logo (`:SetColor`, `:SetSize`, `:Start`, `:Stop`, `:Refresh`). |
| Spring card slide-and-settle | `SpringIn(frame, opts)` | Non-scaling spring slide-in transition for cards (`:Stop`). |
| Number count-up | `CountUp(fs, fromVal, toVal, opts)` | Smooth integer/amount count-up using `SetFormattedText` (`:Stop`). |
| Coin & spark burst | `Burst(parent, x, y, opts)` | Pooled 32-slot coin/spark burst on ride paid; returns spawned count. |
| Gold text shimmer sweep | `AttachShimmer(host, opts)` | Diagonal dual-lobe shimmer sweep (`:SetColor`, `:Start`, `:Stop`, `:Refresh`). |
| Ready-flash / double-flash | `Flash(frame, opts)` | Double-flash alert when a driver accepts or a summon is ready (default `count = 2`). |

Utility API: `StopAll()`, `Refresh()`, `Stats()`, `CellCoords(idx)`.

### Living Particles (`Wuber/FX/Living/Particles.lua` — `W.FX.Particles`, alias `W.LivingParticles`)
Pre-allocated pool (max 32 textures per layer) with flat array iteration and one shared `OnUpdate` that hides/stops when intensity is `Off`, Reduce Motion is enabled, parent frame is hidden, or player is in combat (resumes on `PLAYER_REGEN_ENABLED`). Intensity levels stored in `W.db`: `Off`, `Low`, `Medium`, `High`.

- Profiles match all 9 skins: `embers` (Fel Fire, Molten), `motes` (Arcane Plasma), `coins` (Liquid Gold), `snow` (Frost), `wisps` (Shadow), `dust` / soft sunbeams (Daylight Deluxe), `sparks` (Midnight Neon), `shapes` (Colourblind-Safe).
- Uses `Wuber/Media/skins/particles_sheet.tga` (256x256, 4x4 grid, 64x64 cells with 2px clear padding).
- API: `GetIntensity`, `SetIntensity`, `ResolveProfile`, `Attach`, `Detach`, `SetSkin`, `Burst`, `Refresh`, `StopAll`, `Stats`.

### Procedural Skin Textures (`Wuber/Media/skins/`, `tools/make_skin_media.py`)
22 power-of-two 32-bit uncompressed RGBA TGAs (flat phone-style, crisp at UI scales 0.64 and 1.15, zero third-party/game art; `crest.tga`, `wordmark.tga`, and `icon.tga` untouched):
- Panels/Glows (v1, `#14`): `skin_border_glow.tga` (128x128), `skin_grain.tga` (128x128), `skin_card_sheen.tga` (128x128), `glow_halo.tga` (128x128), `cta_border_sweep.tga` (128x64)
- Liquid/Shimmer (v1, `#14`): `liquid_wave_mask.tga` (256x64), `liquid_fill_body.tga` (64x128), `shimmer_sweep.tga` (256x64)
- Portal layers (v1, `#14`): `portal_swirl_outer.tga` (256x256), `portal_swirl_inner.tga` (256x256), `portal_core_glow.tga` (128x128)
- Particle sheet (v1, `#14`): `particles_sheet.tga` (256x256, 4x4 grid, indices 0..15)
- Distinct panel materials, animated border & shockwave ring (v2, `#55`): `mat_arcane_plasma.tga`, `mat_fel_fire.tga`, `mat_liquid_gold.tga`, `mat_molten_rock.tga`, `mat_frost_ice.tga`, `mat_shadow_smoke.tga`, `mat_midnight_neon.tga`, `mat_daylight_sun.tga` (all 256x256), `border_runner.tga` (256x64), `expanding_ring.tga` (256x256).
- Contact sheet: `docs/skin_media_preview.png` (refreshed in `#55`).

### UI & Commands (`@ui-picker`, `@skins-core`)
- `Wuber/UI/Settings/ThemePicker.lua` (`UI.Settings.ThemePicker`, API `UI.ThemePicker`) — live animated mini Ride-screen previews for every skin (liquid bottom-up fill, breathing glow, portal swirl, shimmer sweep, 3 pre-allocated mini particles per card), particle intensity control (`Off` / `Low` / `Medium` / `High`), Colourblind-safe toggle, Reduce Motion sync, Test button, and ONE shared `OnUpdate` driver (zero per-frame allocations, no `Scale` animation on text frames).
- `Wuber/UI/QuickSetup.lua` (`UI.QuickSetup`, API `UI.QuickSetup`) — first-login one-screen setup (`WuberQuickSetupFrame`) with skin swatches, `Full`/`Calm`/`Still` motion presets (`T.Pill`), Colourblind-safe switch, dismissible via `Looks good`/`Skip`/Escape, nil-safe and combat-safe.
- `Wuber/UI/Settings/Pages.lua` — minimal nil-safe wiring inside `Mod.fxRow` calling `UI.ThemePicker.Build(parent, y)` (preserves `st.controls.fxWindow`).
- `/wuber theme test` — 20-second showcase (`WuberThemeTestFrame`, 5 stages × 4 s, pre-allocated 16-texture pool, stops on combat/hidden/Reduce Motion).
- `/wuber theme setup` — opens Quick Setup.

## Readability & WCAG Contrast

All 6 Readability Hard Rules enforced in both the addon Lua (`#72`) and preview HTML (`#71`):
- **Solid opaque text backing:** Every card, row, stat box, badge, and button label sits on solid opaque (`alpha == 1`) `panel` / `card` / `hover` colours above all animated layers.
- **Effects in non-text zones only:** Panel materials, particles, glows, and Big Moments play strictly in `BACKGROUND` / border / empty gap areas, never across text.
- **Buttons `<= 4 px` edge strip:** `AttachLiquid` (`MAX_LIQUID_STRIP = 4`), `AttachCTA` sweep (`3 px`), and `AttachShimmer` / `DriverAccept` shine (`3 px`) run only as thin bottom-edge strips under solid fills.
- **Big Moments `<= 1.5 s`:** `MAX_MOMENT_SEC = 1.5` clamps `Burst`/`PaidBurst`, `Flash`/`ReadyFlash`, and `DriverAccept` lifetimes.
- **Real Wuber logo untouched:** `crest` / `wordmark` (`logo-96.webp` in HTML) never replaced, tinted, or filtered.
- **Reduce Motion & Intensity Off:** Both produce a fully still, fully readable UI.

Measured WCAG contrast (`#74`, `Living`: **13 passed, 0 failed** including `LivingThemes.Readability`, `LivingFX.Readability`, and `probes2 b20 Settings Window: living themes controls`):

| Skin | Min Normal (`>=4.5:1`) | Min Muted (`>=7.0:1`) | Ink on Gold (`>=4.5:1`) | Min CB Normal (`>=4.5:1`) | Status |
|------|------------------------|-----------------------|-------------------------|---------------------------|--------|
| `arcane_plasma` | 4.55:1 | 7.10:1 | 10.73:1 | 4.54:1 | PASS |
| `colorblind_safe` | 4.52:1 | 8.41:1 | 8.48:1 | 4.52:1 | PASS |
| `daylight_deluxe` | 4.53:1 | 7.12:1 | 5.65:1 | 4.53:1 | PASS |
| `fel_fire` | 4.50:1 | 7.03:1 | 11.42:1 | 4.53:1 | PASS |
| `frost` | 4.58:1 | 7.06:1 | 11.37:1 | 4.51:1 | PASS |
| `liquid_gold` | 5.07:1 | 7.81:1 | 13.25:1 | 4.55:1 | PASS |
| `midnight_neon` | 4.71:1 | 7.00:1 | 14.98:1 | 4.60:1 | PASS |
| `molten` | 4.57:1 | 7.56:1 | 12.29:1 | 4.50:1 | PASS |
| `shadow` | 4.73:1 | 7.11:1 | 11.53:1 | 4.52:1 | PASS |

## Memory & CPU: Before vs After

Baseline captured pre-living-themes (`#10`) and re-measured post-living-themes v2 (`#80`, `task-270`) with `lua5.1 tools/profile-tests.lua --screens` (0 fake-game errors; saved at `tests/out/speed.txt`).

| Metric | Baseline (Before) | v2 After (`#80`) | Delta |
|--------|-------------------|------------------|-------|
| `open1` | 53.0 ms + 904.0 ms settle, 5302 KB, 635 frm, 514 fstr, 1964 tex, 3 upd, 6 ani | 5302 KB, 675 frm, 536 fstr, 2299 tex, 3 upd, 6 ani | **0 KB**, +40 frm, +22 fstr, +335 tex, 0 upd, 0 ani |
| `open2` | 20.0 ms + 1012.0 ms settle, 1552 KB, 3 upd, 4 ani | 1554 KB, 3 upd, 4 ani | **+2 KB**, 0 upd, 0 ani |
| `home_refresh` | 9.0 ms + 3.0 ms settle, 395 KB, 3 upd, 4 ani | 397 KB, 3 upd, 4 ani | **+2 KB**, 0 upd, 0 ani |
| `settings1` | 15.0 ms + 12.0 ms settle, 297 KB, 3 upd, 4 ani | 409 KB, 3 upd, 4 ani | **+112 KB**, 0 upd, 0 ani |
| `settings2` | 7.0 ms + 11.0 ms settle, 161 KB, 3 upd, 4 ani | _not separately reported in `#80`_ | — |
| `idle_open` (5 s) | 0.0 ms + 10.0 ms settle, 0 KB, 3 upd (`Effects.lua:402`, `Forms.lua:395`, `Kit.lua:107`), 5 ani | 0 KB, 3 upd (`Effects.lua:402`, `Forms.lua:395`, `Kit.lua:107`) | **0 KB**, 0 new idle `OnUpdate` |
| `idle_closed` (5 s) | 0.0 ms + 17.0 ms settle, 0 KB, 1 upd (`Effects.lua:402`), 5 ani | 0 KB, 1 upd (`Effects.lua:402`) | **0 KB**, 0 new closed `OnUpdate` |

Module-level standalone smoke checks so far:
- `Particles.lua` (`#17`): 6,000-frame `OnUpdate` GC delta ~0.52 KB total (600-frame: 0.60 KB — flat, zero per-frame leak).
- `Motion.lua` (`#18`): 60-tick delta 0.53 KB total; all 8 effects drop active count to 0 on combat and hidden parent.

## Complete List of Edits to Existing Files (Merge Reference for after 2.8.2)

From `git diff --stat` (11 modified existing files, 214 insertions, 4 deletions):

- `Wuber/Theme/Tokens.lua` (+25 / -1) — resolves Living Skins via `T.Skins` and colourblind override (`W.db.colorblind`) while preserving `T.THEME_ORDER`.
- `Wuber/UI/Commands.lua` (+97) — `W.MissingParts` entries for new modules and `/wuber theme` command wiring (`test`, `setup`).
- `Wuber/UI/Settings/Pages.lua` (+5) — minimal wiring for Settings Theme Picker.
- `Wuber/Wuber.toc` (+14) — registers all 14 new Lua files in load order.
- `docs/MODULE-GUIDE.md` (+14) — module guide entries for all 14 new Lua files.
- `tests/buttons/probes/TODO.lua` (+6) — probe entries.
- `tests/fixtures/client/api/frames.lua` (+27) — fake-game frame API support.
- `tests/fixtures/toc-order.txt` (+14) — mirrors `Wuber/Wuber.toc` load order.
- `tests/lib/files.lua` (+7 / -1) — test file listing update.
- `tests/run.lua` (+2 / -2) — registers `tests/fx/living_fx_test.lua` and `tests/theme/living_themes_test.lua`.
- `tools/make_media.py` (+3) — hooks `python tools/make_media.py --skins` to `tools/make_skin_media.py`.

New files added (no merge conflicts with existing files):
- `Wuber/Theme/Skins/` (`Registry.lua`, `ArcanePlasma.lua`, `FelFire.lua`, `LiquidGold.lua`, `Molten.lua`, `Frost.lua`, `Shadow.lua`, `DaylightDeluxe.lua`, `MidnightNeon.lua`, `ColorblindSafe.lua`)
- `Wuber/FX/Living/` (`Motion.lua`, `Particles.lua`)
- `Wuber/UI/Settings/ThemePicker.lua`, `Wuber/UI/QuickSetup.lua`
- `Wuber/Media/skins/*.tga` (12 procedural TGA assets)
- `tests/fx/living_fx_test.lua`, `tests/theme/living_themes_test.lua`, `tests/layout/living_themes_verify.lua`
- `tools/make_skin_media.py`, `tools/capture_skin_previews.py`
- `docs/skin_media_preview.png`, `docs/living-themes-previews/` (3x3 overview PNG + GIF, plus 9 individual `<skin_id>.png` and `<skin_id>.gif` files)
- `docs/living-themes-pr-body.md`
- `REPORT.md`

## DONE WITH PROOF

- **Preview deliverable (v2, `#59`):** `F:/wuber-look/LIVING-THEMES-PREVIEW.html` rebuilt with real untouched Wuber logo (`logo-96.webp` base64 data URI, `naturalWidth=96`, `filter: none`, zero placeholder circles), distinct animated panel materials for all 9 skins, sine-wave liquid buttons, running border comet, boosted particles (Medium=48, High=120), rolling counters, sliding tab underline, and auto-cycling Big Moments; flag written at `F:/jobs/google-done/GOOGLE-WUBER-LIVING-THEMES-preview2.flag`.
- **Procedural textures (v1 `#14` + v2 `#55`):** `python tools/make_media.py --skins` generated all 22 pow2 32-bit RGBA TGAs under `Wuber/Media/skins/` (`crest.tga`, `wordmark.tga`, `icon.tga` untouched); round-trip pixel-exact check PASS; contact sheet `docs/skin_media_preview.png`.
- **Particles standalone check (`#17`):** `lua5.1 tools/check.lua`: 0 failures; all 9 skin profiles, nil-safety, combat/hidden/Reduce Motion stops, and 6,000-frame GC delta (~0.52 KB) verified.
- **Motion standalone check (`#18`):** `lua5.1 tools/check.lua`: 0 failures; all 8 effects, combat/hidden/Reduce Motion stops, and 60-tick GC delta (0.53 KB) verified.
- **PR screenshots & looping GIFs (readable v2 with coin burst, `#75`):** `tools/capture_skin_previews.py` re-captured `docs/living-themes-previews/all_skins_grid.png` (1202x1989, 1.44 MB), `living_themes_showcase.gif` (2.97 MB), and individual `<skin_id>.png` (139–186 KB) + `<skin_id>.gif` (404–561 KB) for all 9 skins (`selected still frame 0/13 at 313ms after Paid Burst trigger`). Visually inspected all 9 individual PNGs + grid: coin burst plays in empty/frame areas, every text card/pill/button sits on a solid opaque backing with zero effects behind or over text, wobbling liquid stays inside the `<= 4 px` bottom strip, and the real Wuber logo (`logo-96.webp`) is untouched on all 9 skins.
- **`lua5.1 tools/check.lua` (`#24`, `#25`):** `check: 205 files, 205 modules, 0 failures, 23 warnings` (after wrapping `T.OnTheme` inside `W.OnLogin` in `Motion.lua` and using `T.Pill` in `QuickSetup.lua` to satisfy `tools/fit-ratchet.txt`).
- **Final `layout-check.lua` (`#37`):** `GAUNTLET layout result=pass shots=66 problems=0 known=1 covered=0 daylight=0 routes=0 languages=0` (`layout-check: result 0 (clean)`).
- **10-language fit check (`#37`):** `tests/layout/living_themes_verify.lua` round 2: `checks=38 errors=0` — **0 hits on `QuickSetup`**, **0 hits on `ThemePicker`** across all 9 skins, all 10 locales (`enUS deDE frFR esES esMX ptBR ruRU koKR zhCN zhTW`), and both UI scales (`0.64`, `1.15`). (`skipBtn` width in `deDE`/`ruRU` and 2-line wrap / `FRAME_W` 360 -> 408 for `zhCN` fixed in `#34`.) `fit_coverage.txt`: PASS (`1837` vs `1838` allowed); `fit_gate_test.lua`: 6/6 PASS; `fit_slots_test.lua`: 4/4 PASS.
- **Theme unit tests (`#32`):** `lua5.1 tests/run.lua "Theme.Tokens"`: `11 passed, 0 failed`; `lua5.1 tests/run.lua "themeswitcher"`: `13 passed, 0 failed`.
- **Integration tests (`#42`, `#38`–`#39`, `#74`):**
  - `Living` (after v2 + Readability Hard Rules, `#74`): **13 passed, 0 failed** (including `LivingThemes.Readability`, `LivingFX.Readability`, and `probes2 b20 Settings Window: living themes controls`).
  - `LivingFX` (`tests/fx/living_fx_test.lua`): **5 passed, 0 failed** (all 9 skin profiles, intensity off/low/medium/high, colourblind remap, hidden=idle, Reduce Motion=still, combat pause/resume, pooled Burst cap raised to 64 in `#63`, zero per-frame GC drift `< 4.0 KB` across 5,400 live frames, zero `CreateAnimation("Scale")`, nil-safe `/reload`). Caught and verified fix for `Motion.lua` `combatFlag` suppression on `PLAYER_REGEN_DISABLED` (`#38` -> `#39`).
  - `LivingThemes` (`tests/theme/living_themes_test.lua`): **4 passed, 0 failed** (all 9 skins registered & live-switching cleanly, `T.THEME_ORDER` preserved at 9 legacy themes, `W.db.colorblind` override live, Settings `ThemePicker` + 20 s `/wuber theme test` showcase + combat stop + slash commands, `QuickSetup` open/dismiss/combat-safe).
- **Final `scrub-check.py` (public, `#42`):** `scanned 3454 text files, skipped 327 binary; 0 hits` (`scrub-patterns.public.txt`).
- **Final `scrub-check.py` (private, `#42`):** `scanned 3454 text files, skipped 327 binary; 0 hits` (`F:/agnostic/opensource/scrub-patterns.private.txt`).
- **Gate fixes (`#56`, all 4 run-1 items resolved):**
  - `tests/lib/files.lua`: added all 14 new Living Themes TOC files (`lua5.1 tests/run.lua "files.lua"` -> `1 passed, 0 failed`).
  - `Wuber/FX/Living/Motion.lua`: renamed `MEDIA` -> `SKIN_DIR` (`lua5.1 tests/run.lua "Media texture"` -> `1 passed, 0 failed`).
  - `ThemePicker.lua` / `Motion.lua`: balanced `:SetSize` / `:SetWidth` / `:SetAlpha` / `:SetVertexColor` (`lua5.1 tests/run.lua "fakepins2 b20 gate"` -> `1 passed, 0 failed`).
  - `LiquidProto.SetColor` + `tools/update-gates.sh api-ledger` (`tests/fixtures/client/api/frames.lua`): (`lua5.1 tests/run.lua "b4 api gate"` -> `2 passed, 0 failed`).
  - `lua5.1 tools/check.lua`: `check: 205 files, 205 modules, 0 failures, 24 warnings`.
- **Final `lua5.1 tools/check.lua` (`@addon-verifier`):** `check: 205 files, 205 modules, 0 failures, 24 warnings` (`CHECK_EXIT=0`).
- **Final `lua5.1 tests/run.lua "living"` (`@addon-verifier`):** `10 passed, 0 failed, 0 pending, 12170 skipped` (`LIVING_EXIT=0`), covering `LivingFX.Particles` (4/4), `LivingFX.Motion` (2/2 including 8 materials, animated borders, tab underline, RollCounter, Big Moments), `LivingThemes.Registry` (2/2), `LivingThemes.ThemePicker` (1/1), and `LivingThemes.QuickSetup` (1/1).
- **Final `scrub-check.py` (public, `@addon-verifier`):** `scanned 3454 text files, skipped 327 binary; 0 hits` (`scrub-patterns.public.txt`, `PUB_SCRUB_EXIT=0`).
- **Final `scrub-check.py` (private, `@addon-verifier`):** `scanned 3454 text files, skipped 327 binary; 0 hits` (`F:/agnostic/opensource/scrub-patterns.private.txt`, `PRIV_SCRUB_EXIT=0`).
- **Forbidden-word scan (`@addon-verifier`):** `FORBIDDEN_HITS=0` (`\bfree\b`, `\bvip\b`, `\brewards?\b`, personal names, Windows usernames).
- **Direct check of timed-out `p2` test (`@addon-verifier`):** `lua5.1 tests/run.lua "v24 gauntlet: the reply's own instruction"` -> `PASS` (`1 passed, 0 failed, 0 pending, 12179 skipped` in 16s).
- **Final `pr-checks.sh` (clean green run, `task-394`, 13m28s — over 10 min due to `Wuber.toc` + `Theme/Tokens.lua` scope, `#86`):**
  ```text
  pr-checks: PASS (light gate)
  pr-checks: mode=light check=ok suite=quick transcript=- layout=- languages=- scrub=0/0 => PASS in 13m26s
  ```
  (`stub report: added by this branch without one: 0`; `guess-ratchet.txt` untouched — 3 rows in `tests/fixtures/client/api/frames.lua` updated with real Blizzard 1.60.1 `evidence = "docs"` citations from `SimpleSliderAPIDocumentation.lua:92`, `SimpleStatusBarAPIDocumentation.lua:162`, `SimpleFontStringAPIDocumentation.lua:539`, `SimpleButtonAPIDocumentation.lua:359`, and `StanceBar.lua:105`; `guess ratchet` 4/4 PASS, `b4 api gate` 2/2 PASS.)
- **API & rules audit (`#31`):** CLEAN across all 14 new + 3 edited files (WoW 1.60.1 APIs excluding `Blizzard_Deprecated`, `tools/forbidden.lua`, `CODE-RULES.md`, Lua 5.1 only, zero `SetScale`/`AnimationGroup`, zero protected calls in combat, zero per-frame allocations in shared drivers, zero hits for `free`/`VIP`/`reward(s)`/personal names, `/reload` nil-safety verified).
  - Fixed during audit (`#27` -> `#29`, `#30`, `#31`):
    - `FX/Living/Motion.lua:1380`: `T.OnTheme(M, function() M.Refresh() end)` (matching `Tokens.lua:1713` `(obj, fn)` signature).
    - `FX/Living/Particles.lua:229`: `isReducedMotion()` also checks `db.fx == "off"`, and lines `27-30` use a private zero-GC LCG (`rngState`) instead of global `math.random` (6,000-frame GC delta `0.5176 KB` total).
    - `UI/Commands.lua:359`: fallback fires `W.Fire("SETTINGS", "particleIntensity")`.

## NOT DONE

- None for Living Themes (`pr-checks: mode=light ... => PASS in 13m26s`, `#86`).
- Pre-existing unrelated items noted during layout check (`#37`): bare-client `Phone.lua:52` splash banner / `Find.lua:272` Sound scroll clip in CJK (untouched).

## ONLY THE REAL GAME CAN PROVE

- Visual crispness and alpha blending of all 12 TGA textures at real in-game UI scales 0.64 and 1.15 across all monitor resolutions.
- Actual GPU/frame-time smoothness and WoW client Lua GC behavior with particles at `High` intensity during busy city scenes and combat transitions (`PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED`).
- Exact `/reload` transition behavior from an older 2.8.x file list before a full game restart (new `.toc` files require a full game restart to load).
- First-login Quick Setup timing alongside real addon load events and other player addons.
- Real combat lockdown protection with live frames and hardware clicks.

## WHAT I AM LEAST SURE ABOUT

- Whether any handbuilt widget in `ThemePicker.lua` or `QuickSetup.lua` triggers `tools/fit-ratchet.txt` or clips longer translated strings (e.g. German/Russian) at UI scale 0.64 or 1.15.
- Whether `liquid_wave_mask.tga` and `shimmer_sweep.tga` scrolling UV offsets stay seamless at all button aspect ratios inside real WoW texture filtering.
- Whether `profile-tests.lua --screens` shows any frame/texture/update count jump once `ThemePicker` and `QuickSetup` are attached on real screen open/refresh cycles.
