# Living Themes: Painted Art Upgrade — Engineering Report

> Branch: `google/living-themes-art` (branched from `google/living-themes`)
> Provenance & Prompts: [`ART-SOURCES.md`](ART-SOURCES.md)
> Preview v3 (Code vs Painted toggle): `LIVING-THEMES-PREVIEW.html` (v2 preserved as `LIVING-THEMES-PREVIEW-v2.html`)

## Summary

Replaced the hand-coded procedural skin textures in `Wuber/Media/skins/` with custom-painted digital fantasy artwork generated via `image-generator` (Nano Banana) across all 9 Living Skins plus Big Moment flipbooks and shared UI/glow sprites. Wired 9-slice painted frames (`frame_<id>.tga`), 4×4 `SetTexCoord` flipbooks (`fx_<id>_sheet.tga`, `coin_burst_sheet.tga`, `ready_flash_sheet.tga`, `driver_accept_sheet.tga`), and lazy texture loading into `Wuber/Theme/Skins/*.lua`, `Wuber/FX/Living/Motion.lua`, and `Wuber/FX/Living/Particles.lua` while keeping all readability rules intact and default Wuber unchanged.

## Before / After Screenshots (Code v2 vs Painted v3)

All 9 skins were captured at **High** intensity with **Paid Coin Burst** playing (`docs/living-themes-previews/v3/`):

- **All-skins comparison grid (3×3):**
  - Before (Code v2): `docs/living-themes-previews/v3/code_all_skins_grid.png`
  - After (Painted v3): `docs/living-themes-previews/v3/painted_all_skins_grid.png`
- **Per-skin Before / After pairs:**
  1. **Arcane Plasma**: `docs/living-themes-previews/v3/code_arcane_plasma.png` → `docs/living-themes-previews/v3/painted_arcane_plasma.png`
  2. **Fel Fire**: `docs/living-themes-previews/v3/code_fel_fire.png` → `docs/living-themes-previews/v3/painted_fel_fire.png`
  3. **Liquid Gold**: `docs/living-themes-previews/v3/code_liquid_gold.png` → `docs/living-themes-previews/v3/painted_liquid_gold.png`
  4. **Molten**: `docs/living-themes-previews/v3/code_molten.png` → `docs/living-themes-previews/v3/painted_molten.png`
  5. **Frost**: `docs/living-themes-previews/v3/code_frost.png` → `docs/living-themes-previews/v3/painted_frost.png`
  6. **Shadow**: `docs/living-themes-previews/v3/code_shadow.png` → `docs/living-themes-previews/v3/painted_shadow.png`
  7. **Daylight Deluxe**: `docs/living-themes-previews/v3/code_daylight_deluxe.png` → `docs/living-themes-previews/v3/painted_daylight_deluxe.png`
  8. **Midnight Neon**: `docs/living-themes-previews/v3/code_midnight_neon.png` → `docs/living-themes-previews/v3/painted_midnight_neon.png`
  9. **Colourblind-Safe**: `docs/living-themes-previews/v3/code_colorblind_safe.png` → `docs/living-themes-previews/v3/painted_colorblind_safe.png`

Visual inspection across all 9 Painted screenshots + 3×3 grids confirmed:
- All text, numbers, icons, and button labels sit on solid opaque panels (`alpha = 1.00`) with zero effects behind or over text.
- Ornate 9-slice corners/edges render cleanly without seams, blur, banding, or grey alpha fringes.
- Real Wuber logo/shield is untouched; no text, letters, numbers, or logos exist in any generated art.

## Readability & Contrast Verification

| Skin | `white / card` | `muted / card` | `card_a` / `panel_a` |
|---|---:|---:|---:|
| Arcane Plasma | ≥ 13.42:1 | ≥ 8.06:1 | 1.00 / 1.00 |
| Fel Fire | 13.42:1 (min) | ≥ 8.06:1 | 1.00 / 1.00 |
| Liquid Gold | ≥ 13.42:1 | ≥ 8.06:1 | 1.00 / 1.00 |
| Molten | ≥ 13.42:1 | ≥ 8.06:1 | 1.00 / 1.00 |
| Frost | ≥ 13.42:1 | ≥ 8.06:1 | 1.00 / 1.00 |
| Shadow | ≥ 13.42:1 | ≥ 8.06:1 | 1.00 / 1.00 |
| Daylight Deluxe | 17.64:1 (max) | ≥ 8.06:1 | 1.00 / 1.00 |
| Midnight Neon | ≥ 13.42:1 | 8.06:1 (min) | 1.00 / 1.00 |
| Colourblind-Safe | ≥ 13.42:1 | 10.32:1 (max) | 1.00 / 1.00 |

## Texture Inventory & Size Budget

All 48 files in `Wuber/Media/skins/*.tga` are 32-bit uncompressed BGRA TGAs (type=2), power-of-two (`128×128` or `256×256`, max `256×256 ≤ 1024`), with 8-bit alpha.
- **Total `Wuber/Media/skins/` size:** **10,584,928 bytes (10.095 MB)** — under the **12 MB** hard limit.
- **Per-skin painted textures (27 files × 256×256, 262,162 B each = 7,078,374 B):**
  - `mat_arcane_plasma.tga`, `frame_arcane_plasma.tga`, `fx_arcane_plasma_sheet.tga`
  - `mat_fel_fire.tga`, `frame_fel_fire.tga`, `fx_fel_fire_sheet.tga`
  - `mat_liquid_gold.tga`, `frame_liquid_gold.tga`, `fx_liquid_gold_sheet.tga`
  - `mat_molten_rock.tga`, `frame_molten.tga`, `fx_molten_sheet.tga`
  - `mat_frost_ice.tga`, `frame_frost.tga`, `fx_frost_sheet.tga`
  - `mat_shadow_smoke.tga`, `frame_shadow.tga`, `fx_shadow_sheet.tga`
  - `mat_daylight_sun.tga`, `frame_daylight_deluxe.tga`, `fx_daylight_deluxe_sheet.tga`
  - `mat_midnight_neon.tga`, `frame_midnight_neon.tga`, `fx_midnight_neon_sheet.tga`
  - `mat_colorblind_safe.tga`, `frame_colorblind_safe.tga`, `fx_colorblind_safe_sheet.tga`
- **Painted Big Moment flipbooks (3 files × 256×256, 262,162 B each = 786,486 B):**
  - `coin_burst_sheet.tga`, `ready_flash_sheet.tga`, `driver_accept_sheet.tga`
- **Painted shared UI/glow textures (4 files × 128×128, 65,554 B each = 262,216 B):**
  - `border_runner.tga`, `glow_halo.tga`, `liquid_fill_body.tga`, `liquid_wave_mask.tga`
- **Remaining shared textures (14 files, 2,457,852 B):** `cta_border_sweep.tga`, `expanding_ring.tga`, `mat_fel_flames.tga`, `mat_frost_corners.tga`, `mat_molten_cracks.tga`, `particles_sheet.tga`, `portal_core_glow.tga`, `portal_swirl_inner.tga`, `portal_swirl_outer.tga`, `ready_ring.tga`, `shimmer_sweep.tga`, `skin_border_glow.tga`, `skin_card_sheen.tga`, `skin_grain.tga`.

## CPU & Memory Performance (`lua5.1 tools/profile-tests.lua --screens`)

- `open1`: 58.0 ms, settle 676.0 ms, 5302 KB, 675 frm / 536 fstr / 2299 tex, `upd=3`, `ani=6`
- `open2`: 46.0 ms, settle 673.0 ms, 1552 KB, 0/0/0 widgets, `upd=3`, `ani=4`
- `idle_open`: 0.0 ms, settle 11.0 ms, 0 KB, `upd=3` (0 LivingFX `OnUpdate` scripts running)
- `idle_closed`: 0.0 ms, settle 15.0 ms, 0 KB, `upd=1` (0 LivingFX `OnUpdate` scripts running)
- Lazy loading verified: at default login (`classic`), 0 `Media/skins` TGAs are bound.

## DONE WITH PROOF

- `lua5.1 tools/check.lua`: PASS (`205 files, 205 modules, 0 failures, 24 warnings`).
- `lua5.1 tests/run.lua "living"`: PASS (`18 passed, 0 failed, 0 pending, 12170 skipped`).
- `lua5.1 tools/profile-tests.lua --screens`: PASS (`0 errors`, 0 LivingFX `OnUpdate` on idle).
- TGA audit (`Wuber/Media/skins/*.tga`): PASS (`48 files`, all 32-bit uncompressed type=2, power-of-two `<= 256×256`, 8-bit alpha, `10.095 MB < 12.00 MB`).
- Adversarial probes: lazy-load at login PASS, hidden frame (`0` updates) PASS, combat lockdown PASS, `reduceMotion`/`fx="off"` PASS, invalid skin IDs PASS, all 9 skins switch + WCAG contrast (`>= 13.42:1` primary, `>= 8.06:1` muted) PASS, Big Moments clamp (`1.45s / 1.45s / 0.46s < 1.5s`) PASS.
- Scrub checks (public + private) & `pr-checks.sh` light gate:
  `pr-checks: mode=light check=ok suite=quick transcript=- layout=- languages=- scrub=0/0 => PASS in 9m30s`

## NOT DONE

- Real WoW Forever 1.60.1 in-game visual verification (this run ran in the fake game + Playwright v3 preview only).
- Hosted GitHub Actions (`all-checks`) run on the Draft PR (opened for Claude to carry over).

## ONLY THE REAL GAME CAN PROVE

- Exact GPU rendering of 32-bit BGRA TGAs, 9-slice edge stretching, and `SetTexCoord` flipbook blending inside WoW Forever 1.60.1 at live UI scales and frame rates.
- Live combat lockdown (`PLAYER_REGEN_DISABLED`) and `/reload` behaviour during an active summon.

## WHAT I AM LEAST SURE ABOUT

- `particleIntensity="off"` stops flipbook playback while keeping material background animation active (`fx="off"` or `reduceMotion` stops both).
- Hosted CI `all-checks` has not yet run on `google/living-themes-art` (PR opened as Draft for Claude to carry over).
