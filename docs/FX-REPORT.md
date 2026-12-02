# Arcane FX Pack — Production Report

## Blender GPU Setup

Blender 5.1.2 (`blender --background --factory-startup --python <script> -- <args>`) runs Cycles on an NVIDIA GeForce RTX 3090 (24 GB VRAM) using **CUDA** (`compute_device_type = "CUDA"`, with automatic fallback to `OPTIX` and then `CPU`) plus `OPENIMAGEDENOISE` (`RGB_ALBEDO_NORMAL` passes) and adaptive sampling (`adaptive_threshold = 0.015`).

- `tools/make_fx.py --arcane` discovers Blender automatically via `WUBER_BLENDER`, `shutil.which("blender")`, the Windows `PROGRAMFILES` Blender Foundation install directory, or plain Python if the `bpy` wheel is installed — with no hardcoded machine paths.
- Blender's bundled Python provides `bpy`, `bmesh`, `mathutils`, and `numpy`, so all eight generator scripts under `tools/fx/` build 3D geometry, bevelled runes, faceted crystals, volumetric shaders, and spark clouds in pure Python/bmesh with zero external image-library dependencies; `tools/make_fx.py` runs under system Python (PIL/NumPy/SciPy) to apply multi-scale bloom, specular glints, RGB edge dilation, 2 px transparent gutters, TGA packing, contact-sheet composition, and GIF export.
- A cross-process 2-slot file-lock semaphore (`GPUSlot(2)` in `tools/fx/arcane_common.py`) ensures at most two Cycles GPU processes render concurrently.
- Two shader refinements caught during blueprint audit lifted final image quality dramatically:
  1. `arcane_world(mode="add")` renders with opaque pitch-black film (`film_transparent = False`, world strength `0`) so straight-alpha 8-bit PNG output never clamps translucent Cycles volumetric nebulae or alpha-faded wisp ribbons; `make_fx.py` then converts full linear emission to ADD `colour * alpha` with clean 2 px transparent gutters.
  2. `dispersive_glass_material()` routes 80% of `Is Shadow Ray` through a tinted `Transparent BSDF` so studio key, rim, and glint lights illuminate interior star-sand and crystal cores through refractive trichromatic glass shells.

---

## Per-Item Production Summary

Every item went through a two-stage visual quality gate: low-sample (`32 spp`) night-composited previews reviewed independently by `@verifier` before committing to final high-sample Cycles GPU renders. Item 7 (`founder` title emblem) was rejected on its first preview for having a flatter violet face and small outer bumps, redesigned with a continuous sculpted 3D royal crown, 9 bold gold sunburst rays, 12 radial filigree ribs, and a 1.6x larger faceted sun-citrine gem, and re-verified before final rendering.

| # | Item | Generator (`tools/fx/`) | Output TGA (`Wuber/Media/fx/`) | Sheet Size | Grid / Cell | Frames | Blend | Samples & Res | Final Render Time (RTX 3090 CUDA) | TGA Bytes | Status |
|---|---|---|---|---|---:|---:|---|---|---:|---:|---|
| 1a | Summoning circle (build-up) | `summon_circle_blend.py` | `summon_circle_build.tga` | `512x512` | `6x4` / `84 px` | 24 | `ADD` | `112 spp`, `320x320` + OIDN | `23.31 s` (40f combined) | `1,048,594` (1.00 MiB) | Done |
| 1b | Summoning circle (idle loop) | `summon_circle_blend.py` | `summon_circle_loop.tga` | `512x256` | `6x3` / `84 px` | 16 (seamless) | `ADD` | `112 spp`, `320x320` + OIDN | *(included in 23.31 s above)* | `524,306` (0.50 MiB) | Done |
| 2 | Dimensional rift | `dimensional_rift_blend.py` | `dimensional_rift.tga` | `512x512` | `6x6` / `84 px` | 32 | `ADD` | `112 spp`, `320x320` + OIDN | `29.32 s` | `1,048,594` (1.00 MiB) | Done |
| 3 | Soul-shard crystal | `soul_shard_blend.py` | `soul_shard.tga` | `512x256` | `8x4` / `64 px` | 32 (seamless) | `BLEND` | `128 spp`, `320x320` + OIDN | `66.37 s` | `524,306` (0.50 MiB) | Done |
| 4 | Arcane tether (3 parts) | `arcane_tether_blend.py` | `arcane_tether.tga` | `256x256` | Strip `256x128` + 2× `128x128` caps | 3 parts | `ADD` | `128 spp`, `512x256` & `256x256` + OIDN | `1.76 s` | `262,162` (0.25 MiB) | Done |
| 5 | Wisp swarm | `wisp_swarm_blend.py` | `wisp_swarm.tga` | `512x256` | `6x3` / `84 px` | 16 (seamless) | `ADD` | `112 spp`, `320x320` + OIDN | `8.15 s` | `524,306` (0.50 MiB) | Done |
| 6 | Hourglass of stars | `hourglass_blend.py` | `hourglass.tga` | `512x256` | `8x4` / `64 px` | 24 (seamless) | `BLEND` | `128 spp`, `320x320` + OIDN | `24.66 s` | `524,306` (0.50 MiB) | Done |
| 7 | Title emblems (6 ranks) | `title_emblems_blend.py` | `title_emblems.tga` | `512x512` | `8x8` / `64 px` | 60 (6×10 seamless) | `BLEND` | `96 spp`, `280x280` + OIDN | `54.08 s` | `1,048,594` (1.00 MiB) | Done |
| 8 | Constellation ring | `constellation_ring_blend.py` | `constellation_ring.tga` | `512x256` | `6x3` / `84 px` | 16 (seamless) | `ADD` | `112 spp`, `320x320` + OIDN | `11.04 s` | `524,306` (0.50 MiB) | Done |

### Totals & Budget

- **Total new TGA sheets:** 9 files (`220` flipbook frames + `3` seamless tether parts = `223` game assets).
- **Total new TGA texture size:** **5.75 MiB** (`6,029,474` bytes, reported as `5.75 MB` by `tools/make_fx.py`, strictly under the 6 MiB budget; every sheet is uncompressed 32-bit RGBA TGA, power-of-two `<= 512x512`, with verified 2 px transparent gutters).
- **Total final Cycles GPU render time:** **3 min 38.7 s** (`218.69 s` combined across all 8 items — every item finished well inside the 25-minute cap without needing the lower-sample fallback).
- **Existing media integrity:** All 15 pre-existing sheets in `Wuber/Media/fx/` (`arrival`, `arrival_gold`, `badges`, `crown`, `emblem`, `emblem_teal`, `milestone`, `parts`, `portal_loop`, `portal_loop_gold`, `portal_open`, `portal_open_gold`, `rays`, `runes`, `runes_gold`) are **byte-identical** before and after, proven by `tests/fx/arcane_pack_test.lua` and SHA-256 verification.
- **Items dropped:** **None.** Every item passed independent visual verification on dark Wuber `#0B0B16` night previews at both full render size and native client cell size (`60x60` / `80x80`).

---

## Previews & Contact Sheet

- Contact sheet: `tools/fx_arcane_contact.png` (also copied to `FX-COMPARE/google-contact-sheet.png`), under 3 MB.
- Animated GIF previews (each under 3 MB):
  - `tools/fx_arcane_summon.gif` (24-frame build-up flowing seamlessly into the 16-frame idle loop)
  - `tools/fx_arcane_rift.gif` (32-frame crack -> volumetric starfield nebula -> shards -> seal)
  - `tools/fx_arcane_shard.gif` (32-frame seamless 360° refractive soul-shard crystal turntable)
  - `tools/fx_arcane_tether.gif` (live-scrolled horizontally periodic lightning-and-ribbon tether stitched between start and end caps)
  - `tools/fx_arcane_wisps.gif` (16-frame seamless fel-fire & teal braided wisp swarm)
  - `tools/fx_arcane_hourglass.gif` (24-frame star-sand drain & 180° flip loop)
  - `tools/fx_arcane_emblems.gif` (all 6 jewelled 3D title emblems turning side by side)
  - `tools/fx_arcane_constellation.gif` (16-frame sequential twinkling star-glyph ring)

---

## Ranked Top 5 Next Arcane FX Ideas (Not Yet Done)

1. **Astral Compass Rose (`compass_rose.tga`, `BLEND`, 24 frames, `512x256`, 0.50 MiB)** — An ornate articulated brass-and-amethyst 3D pocket astrolabe with a floating refractive teal needle that gently settles toward north while engraved rune rings counter-rotate inside a bevelled glass bezel. Ideal for the rider's destination picker and world-map header (`UI.Rider.Home` / `UI.Rider.WorldMap`) to visually anchor "Where to?" and cross-continent distance.
2. **Trade-Complete Coin Fountain & Wax Seal (`wax_seal_stamp.tga`, `BLEND` + `ADD`, 24 frames, `512x256`, 0.50 MiB)** — A molten gold-and-violet arcane wax seal stamped with a crisp 3D `W` emblem that presses down, cools with shimmering micro-caustic cracks, and puffs golden dust motes when a ride finishes and payment is recorded (`UI.Rider.Done` / `UI.Driver.Earnings`), giving the receipt screen a tangible heirloom finish without ever making one-click payment claims.
3. **Fel-Lantern Waypoint Beacon (`waypoint_lantern.tga`, `BLEND`, 16 frames, `256x256`, 0.25 MiB)** — A miniature suspended wrought-gold Warlock street-lantern with dispersive leaded glass panes housing a flickering teal-and-violet soul flame swaying gently on a delicate chain. Perfect for marking a driver's standing summon location on the map panel (`UI.Map.Pins`) or "driver is ready here" status cards.
4. **Demonic Closet / Summon Stone Pedestal (`summon_stone.tga`, `BLEND`, 32 frames, `512x256`, 0.50 MiB)** — A miniature floating obsidian monolith bound in glowing golden chains and etched violet runes with a swirling miniature portal core hovering between two cracked stone halves. Tailored for the Driver Console (`UI.Driver.Console` / `UI.Driver.Crew`) to show live crew-ready status (1/2 clickers present -> full ignition when all three ritualists are ready).
5. **Arcane Feather Quill & Glowing Ledger Trail (`quill_flourish.tga`, `ADD`, 16 frames, `512x256`, 0.50 MiB)** — A translucent violet-and-gold spectral phoenix quill tip that sweeps an illuminated calligraphic underline with trailing ink-sparks and tiny runes, designed as a subtle non-text celebration accent under new Trips milestones, Wrapped summaries, and driver notes (`UI.Rider.Trips` / `UI.Rider.Wrapped`).
