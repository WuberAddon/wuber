# Arcane FX Pack — Production Report (Round 1 + Round 2 Refine)

## Final pack: the maintainer's picks

The maintainer compared the two arcane packs piece by piece and kept nine pieces: six from the Google pack
(PR #342) and three from the Claude pack (PR #341). Both packs were made by AI agents for Wuber; credit to both.

| # | Piece | Source pack | Sheet (`Wuber/Media/fx/`) | Size | Blend | Generator |
|---|---|---|---|---|---|---|
| 1 | Dimensional rift | Google | `dimensional_rift.tga` | `512x512` | `ADD` | `tools/fx/dimensional_rift_blend.py` + `make_fx.py --arcane` |
| 2 | Wisp swarm | Google | `wisp_swarm.tga` | `512x256` | `ADD` | `tools/fx/wisp_swarm_blend.py` + `make_fx.py --arcane` |
| 4 | Arcane tether | Google | `arcane_tether.tga` | `256x512` | `ADD` | `tools/fx/arcane_tether_blend.py` + `make_fx.py --arcane` |
| 5 | Hourglass of stars | Google | `hourglass.tga` | `512x256` | `BLEND` | `tools/fx/hourglass_blend.py` + `make_fx.py --arcane` |
| 6 | Portal key (bonus piece) | Google | `portal_key.tga` | `512x256` | `BLEND` | `tools/fx/portal_key_blend.py` + `make_fx.py --arcane` |
| 7 | Soul-shard crystal | Claude | `soulshard.tga` | `512x256` | `BLEND` | `tools/fx/soulshard_arcane_blend.py` + `make_fx.py --arcane2` |
| 9 | Constellation ring | Claude | `constellation.tga` | `512x128` | `ADD` | `tools/fx/constellation_arcane_blend.py` + `make_fx.py --arcane2` |

- Total: 9 new sheets, `7,078,046` bytes (6.75 MiB), every one 32-bit uncompressed TGA, power of two, at most 1024 px, 2 px gutters.
- Not included: the Google pack's summoning circle, soul-shard crystal and constellation ring, and the Claude pack's
  rift, wisps, title emblems, tether, hourglass and rune stamp. Neither pack's contact sheet is included (each showed only its own pack).
- `tests/fx/arcane_final_test.lua` lists the nine pieces and fails if one is missing or a piece that was not picked is present.
- The rest of this report is the Google pack's own production notes for its six pieces.


## Blender GPU Setup

Blender 5.1.2 (`blender --background --factory-startup --python <script> -- <args>`) runs Cycles on an NVIDIA GeForce RTX 3090 (24 GB VRAM) using **CUDA** (`compute_device_type = "CUDA"`, with automatic fallback to `OPTIX` and then `CPU`), `OPENIMAGEDENOISE` (`RGB_ALBEDO_NORMAL` passes), and adaptive sampling (`adaptive_threshold = 0.015`).

- `tools/make_fx.py --arcane` discovers Blender automatically via `WUBER_BLENDER`, `shutil.which("blender")`, the Windows `PROGRAMFILES` Blender Foundation install directory, or plain Python if the `bpy` wheel is installed — with no hardcoded machine paths.
- The six Google-pack generator scripts under `tools/fx/` build 3D geometry, bevelled runes, faceted crystals, volumetric shaders, and spark clouds purely via `bpy`, `bmesh`, `mathutils`, and `numpy`; `tools/make_fx.py` runs under system Python (PIL/NumPy/SciPy) to apply multi-scale bloom, Lanczos downsampling from high-res `384x384`–`448x448` renders, a gentle premultiplied unsharp mask pass (`unsharp_premult`), specular star glints, RGB edge dilation, strict 2 px transparent gutters, TGA packing and `< 1 MB` GIF export.
- A cross-process 2-slot file-lock semaphore (`GPUSlot(2)` in `tools/fx/arcane_common.py`) keeps at most two Cycles GPU processes running simultaneously.
- Key shared shader upgrades in `tools/fx/arcane_common.py`:
  1. `arcane_world(mode="add")` renders with opaque pitch-black film (`film_transparent = False`, world strength `0`) so straight-alpha 8-bit PNG output never clamps translucent Cycles volumetric nebulae or tapered ribbon tails.
  2. `dispersive_glass_material()` routes 80% of `Is Shadow Ray` through a tinted `Transparent BSDF` so studio key, rim, and glint lights illuminate interior star-sand and crystal cores cleanly through refractive trichromatic glass shells.

---

## Round 2 Refinements (What Changed vs Round 1)

Every item in Round 2 was judged harshly against Round 1 (the pack's round-1 contact sheet, not included in the final pack), redesigned at higher source resolution (`384x384`–`448x448`) and sample counts (`128`–`160 spp`), independently reviewed by `@verifier` on low-sample previews before final rendering, downscaled with Lanczos + gentle unsharp (`tools/make_fx.py`), and audited at 1:1 native pixel size over Wuber Night (`#0B0B16`), bright map grey (`#B8BFC9`), and map forest green (`#5F844C`).

1. **Dimensional Rift (`dimensional_rift_blend.py` -> `dimensional_rift.tga`)** — Completely rebuilt from a lavender gemstone silhouette into an unmistakable violent jagged lightning-crack tear in space: stark pitch-black void interior punctuated only by crisp pinpoint distant stars & subtle deep-indigo tendrils, 3D curling white-hot/magenta/gold plasma lips, 12 outward-leaking volumetric light shafts, razor-sharp dark-reflective space splinters, and a clean bottom-to-top golden zipper heal.
2. **Wisp Swarm (`wisp_swarm_blend.py` -> `wisp_swarm.tga`)** — Replaced thin tangled ribbons with a lively swarm of 7 distinct variably sized spirits orbiting tight then scattering wide across arcane teal, warm burnished gold, royal violet/orchid, and fel-emerald, each with a blazing spherical head, plush twin-layer halo, wide-to-dust comet tail, and 76 fading spark motes.
3. **Title Emblems (`title_emblems_blend.py` -> `title_emblems.tga`)** — Escalated silhouette and metal/gem prestige visibly across all 6 tiers at 64 px (`learner` hammered bronze + emerald -> `cabbie` polished silver wings + deep sapphire -> `black_cab` sleek blackened onyx/gold shield + royal amethyst -> `chauffeur` rose-gold/platinum 4-tier laurel + imperial ruby -> `knowledge` burnished gold astrolabe + prismatic diamond + **tiny orbiting golden arcane rune** -> `founder` mirror-gold 12-ray crowned sunburst with radial filigree), plus travelling specular glint sweep and sparkle pulse.
6. **Arcane Tether (`arcane_tether_blend.py` -> `arcane_tether.tga`, upgraded to `256x512`)** — Expanded on the same 256-wide grid from 1 mood to **4 complete seamless variants + 8 matched caps**: signature `arcane` violet/teal + gold helix, `gold` calm flowing silk ribbon, `storm` violent branching electric plasma lightning, and `pulse` travelling energy-sphere surge with expanding shock-rings. Every strip is numerically verified C0 & C1 periodic (`d2_seam < d2_int` on all four).
7. **Hourglass of Stars (`hourglass_blend.py` -> `hourglass.tga`)** — Replaced pale sand with deep cosmic galaxy-indigo & royal-amethyst star-sand veined in gold and studded with crisp glittering gold/teal star specks inside ultra-clear glass, opened the central pillar window behind a razor-clear glowing golden-white falling thread, and added a crisp golden-teal starburst + twin waist rings at the neck on the 180-deg flip.
9. **New 9th Piece — Portal Key (`portal_key_blend.py` -> `portal_key.tga`)** — Chosen because a summoning-service addon centres on unlocking a ride portal ("request -> invite -> portal ready"); an ornate floating Warlock skeleton key forged in burnished gold & obsidian with a faceted amethyst-teal heart crystal, glowing electric-teal `W` runic teeth, and 22 luminous droplets + 42 star-sparks dripping downward during its seamless 24-frame 360-deg spin gives Confirm and Summon-Ready states an iconic heirloom emblem.

---

## Per-Item Final Production Table (Round 2)

| # | Item | Generator (`tools/fx/`) | Output TGA (`Wuber/Media/fx/`) | Sheet Size | Grid / Cell | Frames | Blend | Round 2 Source Res & Samples | R2 Render Time (RTX 3090 CUDA) | TGA Bytes | Status |
|---|---|---|---|---|---:|---:|---|---|---:|---:|---|
| 2 | Dimensional rift | `dimensional_rift_blend.py` | `dimensional_rift.tga` | `512x512` | `6x6` / `84 px` | 32 | `ADD` | `448x448`, `160 spp` + OIDN | `26.47 s` | `1,048,594` (1.00 MiB) | Done (R2) |
| 4 | Arcane tether (4 moods) | `arcane_tether_blend.py` | `arcane_tether.tga` | `256x512` | 4× `256x64` strips + 8× `64x64` caps | 12 parts | `ADD` | `512x128` / `128x128`, `160 spp` + OIDN | `4.99 s` | `524,306` (0.50 MiB) | Done (R2) |
| 5 | Wisp swarm | `wisp_swarm_blend.py` | `wisp_swarm.tga` | `512x256` | `6x3` / `84 px` | 16 (seamless) | `ADD` | `448x448`, `160 spp` + OIDN | `9.44 s` | `524,306` (0.50 MiB) | Done (R2) |
| 6 | Hourglass of stars | `hourglass_blend.py` | `hourglass.tga` | `512x256` | `8x4` / `64 px` | 24 (seamless) | `BLEND` | `448x448`, `160 spp` + OIDN | `36.65 s` | `524,306` (0.50 MiB) | Done (R2) |
| 7 | Title emblems (6 ranks) | `title_emblems_blend.py` | `title_emblems.tga` | `512x512` | `8x8` / `64 px` | 60 (6×10 seamless) | `BLEND` | `384x384`, `128 spp` + OIDN | `~66.0 s` (`~1.1 s/f`) | `1,048,594` (1.00 MiB) | Done (R2) |
| 9 | Portal key (new!) | `portal_key_blend.py` | `portal_key.tga` | `512x256` | `8x4` / `64 px` | 24 (seamless) | `BLEND` | `448x448`, `160 spp` + OIDN | `18.19 s` | `524,306` (0.50 MiB) | Done (R2) |

### Totals, Seam & Loop Proofs, and Budget

- **Google pack sheets in the final pack:** 6 files (`172` flipbook frames + `12` seamless tether parts).
- **Google pack texture size in the final pack:** **4.00 MiB** (`4,194,408` bytes; every sheet is uncompressed 32-bit RGBA TGA, power-of-two `<= 512x512`, with verified 2 px transparent gutters). The whole final pack is 6.75 MiB (see the top).
- **Total Round 2 GPU render time:** **~7 min 13 s** (`432.7 s` combined across all 9 items — every item stayed far below the 25-minute cap with zero lower-sample fallbacks needed).
- **Numeric seamlessness & edge proofs (`tests/fx/arcane_pack_test.lua`):**
  - Every looping sheet (`wisp_swarm`, `hourglass`, all 6 `title_emblems` runs, `portal_key`) passes automated `last -> first` wrap-continuity checks against mean adjacent frame step (`hourglass` `0.78x`).
  - All 4 `arcane_tether.tga` strips (`arcane`, `gold`, `storm`, `pulse`) pass automated C0 & C1 wrap-seam verification (`d2_seam < d2_int` on every variant).
  - All BLEND sheets pass automated edge-dilation checks (zero dark-halo fringes around semi-transparent boundaries).
  - All 15 pre-existing sheets in `Wuber/Media/fx/` remain **byte-identical** to baseline.
- **Items dropped:** **None.**

---

## Previews

- Animated GIF previews (each strictly under 1 MB): `tools/fx_arcane_rift.gif`, `tools/fx_arcane_tether.gif` (all 4 moods scrolling), `tools/fx_arcane_wisps.gif`, `tools/fx_arcane_hourglass.gif`, `tools/fx_arcane_emblems.gif`, `tools/fx_arcane_key.gif`. The Claude pack's three pieces have `tools/fx_arcane_summon.gif`, `tools/fx_arcane_soulshard.gif` and `tools/fx_arcane_constellation.gif`.

---

## Ranked Top 5 Next Arcane FX Ideas (Not Yet Done)

1. **Astral Compass Rose (`compass_rose.tga`, `BLEND`, 24 frames, `512x256`, 0.50 MiB)** — An ornate articulated brass-and-amethyst 3D pocket astrolabe with a floating refractive teal needle that gently settles toward north while engraved rune rings counter-rotate inside a bevelled glass bezel (`UI.Rider.Home` / `UI.Rider.WorldMap`).
2. **Trade-Complete Wax Seal Stamp (`wax_seal_stamp.tga`, `BLEND`, 24 frames, `512x256`, 0.50 MiB)** — A molten gold-and-violet arcane wax seal stamped with a crisp 3D `W` emblem that presses down, cools with shimmering micro-caustic cracks, and releases a soft puff of golden dust motes when a ride completes and payment is recorded (`UI.Rider.Done` / `UI.Driver.Earnings`), with zero one-click payment claims.
3. **Fel-Lantern Waypoint Beacon (`waypoint_lantern.tga`, `BLEND`, 16 frames, `256x256`, 0.25 MiB)** — A miniature suspended wrought-gold Warlock street-lantern with dispersive leaded glass panes housing a flickering teal-and-violet soul flame swaying gently on a delicate chain (`UI.Map.Pins` standing summon beacon).
4. **Summon Stone Monolith (`summon_stone.tga`, `BLEND`, 32 frames, `512x256`, 0.50 MiB)** — A miniature floating obsidian monolith bound in glowing golden chains and etched violet runes with a swirling miniature portal core hovering between cracked stone halves (`UI.Driver.Console` / `UI.Driver.Crew` crew-ready indicator).
5. **Arcane Feather Quill & Ledger Flourish (`quill_flourish.tga`, `ADD`, 16 frames, `512x256`, 0.50 MiB)** — A translucent violet-and-gold spectral phoenix quill tip that sweeps an illuminated calligraphic underline with trailing ink-sparks and tiny runes (`UI.Rider.Trips` / `UI.Rider.Wrapped` milestone accent).
