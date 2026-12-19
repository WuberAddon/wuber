# Living Themes

> **Draft PR** — awaiting final verification numbers, screenshots/GIFs, and gate check line.
> **Full game restart required:** this change adds new files to `Wuber/Wuber.toc`. Nil-safe fallbacks are included for `/reload` with an older file list.

## Summary

Adds 9 animated, flat phone-style skins to Wuber with colourblind-safe variants, pooled particle effects, living motion effects, a live Settings Theme Picker, a first-login Quick Setup screen, and a 20-second `/wuber theme test` showcase.

- **9 Named Skins** (each with colourblind-safe overrides):
  - **Arcane Plasma** (motes)
  - **Fel Fire** (embers)
  - **Liquid Gold** (coins)
  - **Molten** (embers)
  - **Frost** (snow)
  - **Shadow** (wisps)
  - **Daylight Deluxe** (soft sunbeams and dust, light theme)
  - **Midnight Neon** (sparks)
  - **Colourblind-Safe** (distinct shapes and high-contrast palette)
- **Living Motion Effects** (`Wuber/FX/Living/Motion.lua`):
  - Liquid bottom-up button fill on hover and press
  - Breathing halo and border sweep on the main Request / Go Open button
  - Spinning portal swirl behind the logo
  - Spring card slide-and-settle (no scaling on text frames)
  - Smooth number count-ups
  - Coin and spark burst when a ride is paid
  - Gold text shimmer sweep
  - Double-flash alert when a driver accepts or a summon is ready
- **Pooled Particles** (`Wuber/FX/Living/Particles.lua`):
  - Pre-allocated pool with one shared `OnUpdate` driver
  - Intensity options: Off, Low, Medium, High
- **Safety & Performance**:
  - Reduce Motion turns every animation and particle into a clean still
  - Animations and particles stop completely when hidden or in combat
  - Existing theme names and addon APIs stay intact
- **UI & Commands**:
  - Live animated Settings Theme Picker with particle intensity slider, Reduce Motion toggle, and Colourblind-safe toggle
  - One-screen Quick Setup on first login (dismissible)
  - `/wuber theme test` runs a 20-second showcase of every effect
  - `/wuber theme setup` opens Quick Setup

## Skin Previews

![All Living Themes 3x3 Grid](docs/living-themes-previews/all_skins_grid.png)

![All Living Themes Animated Showcase](docs/living-themes-previews/living_themes_showcase.gif)

| Skin | Screenshot | Animated GIF |
|------|------------|--------------|
| Arcane Plasma | ![Arcane Plasma](docs/living-themes-previews/arcane_plasma.png) | ![Arcane Plasma animated](docs/living-themes-previews/arcane_plasma.gif) |
| Fel Fire | ![Fel Fire](docs/living-themes-previews/fel_fire.png) | ![Fel Fire animated](docs/living-themes-previews/fel_fire.gif) |
| Liquid Gold | ![Liquid Gold](docs/living-themes-previews/liquid_gold.png) | ![Liquid Gold animated](docs/living-themes-previews/liquid_gold.gif) |
| Molten | ![Molten](docs/living-themes-previews/molten.png) | ![Molten animated](docs/living-themes-previews/molten.gif) |
| Frost | ![Frost](docs/living-themes-previews/frost.png) | ![Frost animated](docs/living-themes-previews/frost.gif) |
| Shadow | ![Shadow](docs/living-themes-previews/shadow.png) | ![Shadow animated](docs/living-themes-previews/shadow.gif) |
| Daylight Deluxe | ![Daylight Deluxe](docs/living-themes-previews/daylight_deluxe.png) | ![Daylight Deluxe animated](docs/living-themes-previews/daylight_deluxe.gif) |
| Midnight Neon | ![Midnight Neon](docs/living-themes-previews/midnight_neon.png) | ![Midnight Neon animated](docs/living-themes-previews/midnight_neon.gif) |
| Colourblind-Safe | ![Colourblind-Safe](docs/living-themes-previews/colorblind_safe.png) | ![Colourblind-Safe animated](docs/living-themes-previews/colorblind_safe.gif) |

Procedural texture contact sheet: `docs/skin_media_preview.png`.

## What Changed

- **New:** `Wuber/Theme/Skins/*.lua` (registry + 9 skins + colourblind-safe overrides)
- **New:** `Wuber/FX/Living/Motion.lua`, `Wuber/FX/Living/Particles.lua`
- **New:** `Wuber/UI/Settings/ThemePicker.lua`, `Wuber/UI/QuickSetup.lua`
- **New:** `Wuber/Media/skins/*.tga` (22 procedural textures including distinct panel materials, animated border runner, and expanding shockwave ring; real Wuber logo assets untouched), `tools/make_skin_media.py`, `tools/capture_skin_previews.py`
- **Updated:** `Wuber/Theme/Tokens.lua`, `Wuber/UI/Commands.lua`, `Wuber/UI/Settings/Pages.lua`, `Wuber/Wuber.toc`, `docs/MODULE-GUIDE.md`, `tests/fixtures/toc-order.txt`, `tests/run.lua`, `tools/make_media.py`

## Tests & Verification

```text
pr-checks: mode=light check=ok suite=quick transcript=- layout=- languages=- scrub=0/0 => PASS in 13m26s
```

- `stub report: added by this branch without one: 0` (`guess-ratchet.txt` untouched; `:GetValue`, `:SetFormattedText`, and `:Select` cited with Blizzard 1.60.1 `evidence = "docs"` rows in `tests/fixtures/client/api/frames.lua`)
- `guess ratchet`: **4/4 PASS**; `b4 api gate`: **2/2 PASS**
- `lua5.1 tools/check.lua`: `check: 205 files, 205 modules, 0 failures, 24 warnings`
- `lua5.1 tools/layout-check.lua`: `GAUNTLET layout result=pass shots=66 problems=0 known=1 covered=0 daylight=0 routes=0 languages=0` (0 hits on `QuickSetup` and `ThemePicker` across all 9 skins, 10 locales, scales `0.64` and `1.15`)
- `Living` (with Readability Hard Rules & WCAG contrast audit): **13 passed, 0 failed** (0 WCAG failures across all 9 skins + colourblind variants; solid opaque text backings; `<= 4 px` button liquid strip; `<= 1.5 s` Big Moments)
- `LivingFX` (`tests/fx/living_fx_test.lua`): **5 passed, 0 failed**
- `LivingThemes` (`tests/theme/living_themes_test.lua`): **4 passed, 0 failed**
- `python scrub-check.py` (public): `scanned 3454 text files, skipped 327 binary; 0 hits`
- `python scrub-check.py` (private): `scanned 3454 text files, skipped 327 binary; 0 hits`
- `lua5.1 tools/profile-tests.lua --screens` (v2 after vs before): `open1` **0 KB delta**, `open2` **+2 KB**, `home_refresh` **+2 KB**, `settings1` **+112 KB**, `idle_open` **0 KB / 0 new `OnUpdate`**, `idle_closed` **0 KB / 0 new `OnUpdate`**

## Not Proven in the Fake Game

- Real-game visual crispness and blending at UI scales 0.64 and 1.15
- Real-game frame pacing and Lua GC under `High` particles in crowded scenes
- Real-client `/reload` transition before a full restart
