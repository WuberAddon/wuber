# Arcane FX Pack — UI Wiring Proposal (Art Only, Not Yet Wired)

> **Status:** Proposal for maintainer review. No Lua or UI files are modified in this branch; all nine new TGA sheets live under `Wuber/Media/fx/` ready to wire once approved.

## Shared Engine Conventions (`Wuber/FX/Effects.lua`)

Every proposed effect follows Wuber's existing FX rules:
- **Lazy texture loading:** Textures are assigned on first visible show (`book.texSet`), never at `PLAYER_LOGIN`, keeping memory zero when FX are disabled.
- **FX mode & accessibility (`FX.Mode()`):**
  - `"full"` — full flipbooks, animated tether scroll, and full-screen moments.
  - `"light"` — subtle static or low-rate card accents (rest frame `0`); no fullscreen bursts, no animated badges/emblems.
  - `"off"` or `W.Theme.ReduceMotion() == true` — zero `OnUpdate` ticking; static frame `0` (or hidden for pure light overlays).
- **Zero combat & taint risk:**
  - Every frame is a plain non-secure `CreateFrame("Frame")` (created unparented then `SetParent(...)` per `Wuber/FX/Effects.lua:387`), strictly click-through (`EnableMouse(false)`), and never calls protected APIs or touches Blizzard global frames/tables.
  - Fullscreen / world-overlay effects obey `InCombatLockdown()` (never shown in combat, stopped on `PLAYER_REGEN_DISABLED`, matching `Wuber/FX/Moments.lua:9`).
  - **No `Scale` animation on any frame holding text:** Every FX sits in its own dedicated non-text child frame (`BACKGROUND` or `ARTWORK` layer below text fontstrings); motion uses UV stepping (`SetTexCoord`), `Alpha`, or `Translation` only.
- **Flipbook budget:** Non-hero card flipbooks share `MAX_LIVE = 12` (`Wuber/FX/Effects.lua:45`) with `priority = 1` (below founder crowns at higher priority).
- **Exact `SetTexture` / `SetBlendMode` calls:**
  - Flipbooks & caps use `tex:SetTexture(path, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")` (fallback `tex:SetTexture(path)`) and `tex:SetBlendMode("ADD")` or `"BLEND"`.
  - The tileable tether middle strip uses `tex:SetTexture(path, "REPEAT", "CLAMPTOBLACKADDITIVE")` with `tex:SetBlendMode("ADD")` so `SetTexCoord(uOffset, uOffset + repeats, 0, 0.5)` scrolls seamlessly along any length.
- **New files notice:** Adding new `.tga` files under `Wuber/Media/fx/` requires a full game client restart once wired (a `/reload` does not pick up newly added media files).

---

## Per-Item Wiring Plan

### 1. Summoning Circle (`summon_circle_build.tga` + `summon_circle_loop.tga`)
- **Sheet specs:**
  - `summon_circle_build.tga` — `512x512`, `6x4` grid of `84x84` cells (2 px gutter), 24 frames, `ADD`
  - `summon_circle_loop.tga` — `512x256`, `6x3` grid of `84x84` cells (2 px gutter), 16 frames (indices `0..15`), `ADD`
- **Where in the UI:**
  1. **Driver Ritual / Waiting Portal Backdrop** (`Wuber/UI/Driver/Draw.lua` & `Wuber/UI/Rider/Ride.lua` hero stage behind the portal still/flipbook, `BACKGROUND` sublevel 1, below any text!).
  2. **Fullscreen Ritual Cast Moment** (`Wuber/FX/Moments.lua` when `DRIVE_RITUAL` fires or `RIDE` enters `"summoning"`/`"portal"`): layered behind `portal_open` as a glowing ground sigil.
- **Frame rate & display size:**
  - Build-up: **20 fps** (1.20 s), chaining cleanly via `onDone` into the idle loop at **16 fps** (1.00 s seamless cycle).
  - Display size: `160x160` to `200x200` inside `UI.Rider.Ride`'s `PORTAL` hero region (`Wuber/UI/Rider/Ride.lua:60`), or `280x280` centered on the fullscreen non-combat stage (`FULL_ALPHA = 0.7`).
- **Exact texture calls:**
  ```lua
  -- In SHEETS (Wuber/FX/Effects.lua):
  summon_circle_build = { file = "summon_circle_build", w = 512, h = 512, cell = 84, cols = 6, blend = "ADD" },
  summon_circle_loop  = { file = "summon_circle_loop",  w = 512, h = 256, cell = 84, cols = 6, blend = "ADD" },
  -- In BOOKS:
  summon_circle_build = { sheet = "summon_circle_build", first = 0, count = 24, fps = 20 },
  summon_circle_loop  = { sheet = "summon_circle_loop",  first = 0, count = 16, fps = 16, loop = true },
  -- Runtime per frame:
  tex:SetTexture("Interface\\AddOns\\Wuber\\Media\\fx\\summon_circle_build", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  tex:SetBlendMode("ADD")
  tex:SetTexCoord(FX.FrameCoords("summon_circle_build", idx))
  ```
- **Combat & taint safety:** Click-through dedicated FX container; fullscreen layer gated by `not InCombatLockdown()` and torn down on `PLAYER_REGEN_DISABLED`; card/hero container sits in a separate sibling frame behind text (never animated with `Scale`).
- **What the player sees:** As the Warlock starts the ritual, golden and violet rings trace themselves outward ring-by-ring with engraved runes igniting around the perimeter, locking closed with a teal-gold caustic flash and settling into a slowly counter-rotating arcane summoning seal until the rider accepts.

---

### 2. Dimensional Rift (`dimensional_rift.tga`)
- **Sheet spec:** `512x512`, `6x6` grid of `84x84` cells (2 px gutter), 32 frames (indices `0..31`), `ADD`
- **Where in the UI:**
  1. **Summon Ready / Portal Tear Moment** (`Wuber/FX/Moments.lua` on `RIDE` transition to `"portal"` or `"arrived"` as an optional high-drama arcane tear accent, or `Wuber/UI/Rider/Ride.lua` when the summon dialog arrives!).
  2. **Driver "Summon Sent" Confirmation Flourish** (`Wuber/UI/Driver/Console.lua` / `Wuber/UI/Toasts.lua` decorative non-text icon container when a rider clicks through a portal).
- **Frame rate & display size:** **20 fps** (1.60 s one-shot), displayed at `144x144` (hero card) or `240x240` (fullscreen moment).
- **Exact texture calls:**
  ```lua
  dimensional_rift = { file = "dimensional_rift", w = 512, h = 512, cell = 84, cols = 6, blend = "ADD" },
  -- BOOKS:
  dimensional_rift = { sheet = "dimensional_rift", first = 0, count = 32, fps = 20 },
  -- Runtime:
  tex:SetTexture("Interface\\AddOns\\Wuber\\Media\\fx\\dimensional_rift", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  tex:SetBlendMode("ADD")
  tex:SetTexCoord(FX.FrameCoords("dimensional_rift", idx))
  ```
- **Combat & taint safety:** Non-secure overlay; fullscreen instance skipped during `InCombatLockdown()` and stopped on combat start or `PLAYER_LEAVING_WORLD`; zero text descendants.
- **What the player sees:** A sharp electric-teal crack snaps open through the dark UI, tears wide to expose a swirling deep-violet starfield nebula while shimmering prismatic shards peel outward, crackles briefly, then zips cleanly shut with a closing flash.

---

### 3. Soul-Shard Crystal (`soul_shard.tga`)
- **Sheet spec:** `512x256`, `8x4` grid of `64x64` cells (2 px gutter), 32 frames, `BLEND`
- **Where in the UI:**
  - **Rider Confirm Card** (`Wuber/UI/Rider/Confirm.lua`, decorative emblem beside the fare / driver summary card header, strictly outside the secure `UI.Secure` Request button!).
  - **Driver Ready / Shard Indicator** (`Wuber/UI/Driver/Build.lua` header accent when online and ready to summon).
- **Frame rate & display size:** **16 fps** (2.00 s seamless 360° turn), displayed at `36x36` to `48x48` (matching `FX.Crown` proportions). Under `"light"` or `"off"`, holds static frame `0`.
- **Exact texture calls:**
  ```lua
  soul_shard = { file = "soul_shard", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
  -- BOOKS:
  soul_shard = { sheet = "soul_shard", first = 0, count = 32, fps = 16, loop = true },
  -- Runtime:
  local shard = W.FX.Flipbook(cardArtHost, "soul_shard", 40)
  shard:SetSeed(driverName) -- spreads turn phase across multiple cards
  ```
- **Combat & taint safety:** Lives inside a plain non-secure art child of `Confirm.lua`'s card (NEVER parented to or overlapping the `SecureActionButtonTemplate` request pill in `Wuber/UI/Secure.lua` so combat show/hide of the confirm card never causes taint). Click-through; no `Scale` animation.
- **What the player sees:** A jewel-cut amethyst-violet Warlock Soul Shard embraced by golden filigree claws with a glowing violet-and-teal nebula swirling inside its facets, turning smoothly in place with soft specular glints.

---

### 4. Arcane Tether — 4 Mood Variants (`arcane_tether.tga`)
- **Sheet spec:** `256x512` (0.50 MiB), 4-mood × 3-part atlas (`ADD`):
  - **Tileable periodic middle strips** (`256x64` each, horizontally periodic `u in [0, 1]`, 2 px transparent top/bottom gutter):
    - `arcane` (signature violet/teal + gold helix): `v in [0.000, 0.125]` (`y = 0..63`)
    - `gold` (calm gold silk ribbon — idle/confirmed driver-to-rider link): `v in [0.125, 0.250]` (`y = 64..127`)
    - `storm` (violent storm arc — active ritual / urgent summon): `v in [0.250, 0.375]` (`y = 128..191`)
    - `pulse` (pulse-travelling surge — summon cast in progress / energy packet flowing): `v in [0.375, 0.500]` (`y = 192..255`)
  - **Matched Start & End Caps** (`64x64` each, 2 px transparent gutter all around):
    - `arcane`: start `(0, 256)` `u=[0,0.25], v=[0.500,0.625]`; end `(64, 256)` `u=[0.25,0.50], v=[0.500,0.625]`
    - `gold`: start `(128, 256)` `u=[0.50,0.75], v=[0.500,0.625]`; end `(192, 256)` `u=[0.75,1.00], v=[0.500,0.625]`
    - `storm`: start `(0, 320)` `u=[0,0.25], v=[0.625,0.750]`; end `(64, 320)` `u=[0.25,0.50], v=[0.625,0.750]`
    - `pulse`: start `(128, 320)` `u=[0.50,0.75], v=[0.625,0.750]`; end `(192, 320)` `u=[0.75,1.00], v=[0.625,0.750]`
- **Where in the UI:**
  1. **Driver-to-Rider Route Line** (`Wuber/UI/Map/Route.lua` on Wuber's docked map panel `M.RouteOnPanel`): `gold` while waiting/queued, `arcane` when accepted/en-route, `pulse` while summoning, `storm` for urgent/express summons when `FX.Mode() == "full"`.
  2. **Ride Progress Connector** (`Wuber/UI/Rider/Ride.lua` between driver and rider nodes on the active ride header).
- **Frame rate & display size:** Beam height `18` to `26 px`; start/end caps `26x26 px` anchored at endpoints; middle strip stretched to distance `len` with `uScroll` stepping at **1.2 repeats/sec** via the shared `FX` driver (zero extra `OnUpdate` frames).
- **Exact texture calls:**
  ```lua
  local PATH = "Interface\\AddOns\\Wuber\\Media\\fx\\arcane_tether"
  local TETHER = {
      arcane = { sv0 = 0.000, sv1 = 0.125, cu = 0.00, cv0 = 0.500, cv1 = 0.625 },
      gold   = { sv0 = 0.125, sv1 = 0.250, cu = 0.50, cv0 = 0.500, cv1 = 0.625 },
      storm  = { sv0 = 0.250, sv1 = 0.375, cu = 0.00, cv0 = 0.625, cv1 = 0.750 },
      pulse  = { sv0 = 0.375, sv1 = 0.500, cu = 0.50, cv0 = 0.625, cv1 = 0.750 },
  }
  local t = TETHER[mood or "arcane"]
  capStart:SetTexture(PATH, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  capStart:SetBlendMode("ADD")
  capStart:SetTexCoord(t.cu, t.cu + 0.25, t.cv0, t.cv1)
  capEnd:SetTexture(PATH, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  capEnd:SetBlendMode("ADD")
  capEnd:SetTexCoord(t.cu + 0.25, t.cu + 0.50, t.cv0, t.cv1)
  local reps = math.max(1, len / (h * 4))
  mid:SetTexture(PATH, "REPEAT", "CLAMPTOBLACKADDITIVE")
  mid:SetBlendMode("ADD")
  mid:SetTexCoord(uScroll, uScroll + reps, t.sv0, t.sv1)
  ```
- **Combat & taint safety:** Drawn strictly on Wuber's own non-secure map panel or Ride frame (never modifying Blizzard's protected `WorldMapFrame` tables). Click-through; static (no UV scroll) when `FX.Mode() ~= "full"`.
- **What the player sees:** A living mood-matched arcane energy arc — calm flowing gold silk when queued, braided violet-teal lightning when matched, pulsing energy surges while summoning, or crackling storm bolts during active casts — seamlessly linking driver to rider with zero visible tiling seam.

---

### 5. Wisp Swarm (`wisp_swarm.tga`)
- **Sheet spec:** `512x256`, `6x3` grid of `84x84` cells (2 px gutter), 16 frames (indices `0..15`), `ADD`
- **Where in the UI:**
  1. **Finding / Searching State Accent** (`Wuber/UI/Rider/Confirm.lua` Finding screen, ambient arcane halo behind the searching indicator).
  2. **Driver Online / Active Queue Aura** (`Wuber/UI/Driver/Draw.lua` subtle decorative flare behind the active-status emblem when drivers are accepting riders).
  3. **Milestone / Tip Celebration Accent** (`Wuber/UI/Moments.lua` non-text background flourish behind a completed-ride celebration card).
- **Frame rate & display size:** **18 fps** (0.89 s seamless loop), displayed at `72x72` to `112x112`, `alpha = 0.75` so it frames content gently without competing with text contrast.
- **Exact texture calls:**
  ```lua
  wisp_swarm = { file = "wisp_swarm", w = 512, h = 256, cell = 84, cols = 6, blend = "ADD" },
  -- BOOKS:
  wisp_swarm = { sheet = "wisp_swarm", first = 0, count = 16, fps = 18, loop = true },
  -- Runtime:
  local wisps = W.FX.Flipbook(ambientHost, "wisp_swarm", 96)
  ```
- **Combat & taint safety:** Non-secure click-through child on `BACKGROUND` layer; hidden or frozen when `FX.Mode() ~= "full"`; never touches secure buttons or text frames.
- **What the player sees:** Fel-emerald and arcane-teal luminous wisps trailing tapered glowing ribbons swoop inward in a 3D braided vortex and scatter outward with drifting sparks in a hypnotic continuous loop.

---

### 6. Hourglass of Stars (`hourglass.tga`)
- **Sheet spec:** `512x256`, `8x4` grid of `64x64` cells (2 px gutter), 24 frames (indices `0..23`), `BLEND`
- **Where in the UI:**
  1. **ETA & Waiting States** (`Wuber/UI/Rider/Ride.lua` while waiting for invite / summon cast / queue position; `Wuber/UI/Rider/Confirm.lua` Finding state beside the elapsed timer).
  2. **Driver Queue Wait / Break Indicator** (`Wuber/UI/Driver/Rows.lua` / `Wuber/UI/Driver/Mini.lua` compact waiting indicator).
- **Frame rate & display size:** **12 fps** (2.00 s cycle: 1.33 s serene star-sand pour + 0.67 s magical 180° flip), displayed at `28x28` to `44x44` in a dedicated icon frame beside (never containing) the ETA text!
- **Exact texture calls:**
  ```lua
  hourglass = { file = "hourglass", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
  -- BOOKS:
  hourglass = { sheet = "hourglass", first = 0, count = 24, fps = 12, loop = true },
  -- Runtime:
  local hg = W.FX.Flipbook(etaIconHost, "hourglass", 36)
  ```
- **Combat & taint safety:** Plain non-secure icon frame; stops ticking automatically via `OnHide` (`Wuber/FX/Effects.lua:406`) when the waiting state ends; holds upright static frame `0` when `FX.Mode() == "off"` or Reduce Motion is enabled.
- **What the player sees:** A miniature burnished-gold and refractive crystal hourglass filled with glowing golden-violet star-sand pouring through a radiant teal-gold pinched neck; when the upper bulb empties, the hourglass smoothly flips 180° with a flash of starlight to begin the next cycle.

---

### 7. Title Emblems (`title_emblems.tga`)
- **Sheet spec:** `512x512`, `8x8` grid of `64x64` cells (2 px gutter), 60 frames = 6 emblems × 10 frames row-major (exact same grid & layout as `badges.tga`), `BLEND`:
  - Index `0..9`: `learner` ("Learner" — burnished copper scroll crest, emerald-teal crystal)
  - Index `10..19`: `cabbie` ("Cabbie" — brushed silver winged compass medallion, sapphire-teal lozenge)
  - Index `20..29`: `black_cab` ("Black Cab" — obsidian & gold lantern shield, royal amethyst gem)
  - Index `30..39`: `chauffeur` ("Chauffeur" — platinum & rose-gold laurel crest, imperial ruby-magenta gem)
  - Index `40..49`: `knowledge` ("Has The Knowledge" — ornate gold astrolabe star crest, opalescent diamond-teal prism)
  - Index `50..59`: `founder` ("Founder" variant — mirror-gold & velvet-violet crowned starburst, sun-gold & violet twin gem; strictly gated by `W.IsCreator` / EU-PvE founder check!)
- **Where in the UI:**
  - **Trips / Wrapped / Profile Title Header** (`Wuber/UI/Rider/Trips.lua`, `Wuber/UI/Rider/Wrapped.lua`, `Wuber/UI/Moments.lua` milestone banner next to the earned title from `Wuber/Core/Stats.lua:201-205`).
  - **Driver Earnings / Rank Header** (`Wuber/UI/Driver/Earnings.lua` alongside the player's current rank title).
- **Frame rate & display size:** **12 fps** (eased slow turn lingering face-on, identical cadence to `badge_*` in `Wuber/FX/Effects.lua:85`), displayed at `28x28` to `48x48`. On `"light"` or `"off"`, displays static face-on frame `first + 0` (`SetStill(true)`).
- **Exact texture calls:**
  ```lua
  -- In SHEETS:
  title_emblems = { file = "title_emblems", w = 512, h = 512, cell = 64, cols = 8, blend = "BLEND" },
  -- Title id -> starting cell index:
  local TITLE_FIRST = {
      learner = 0, cabbie = 10, black_cab = 20,
      chauffeur = 30, knowledge = 40, founder = 50,
  }
  for id, first in pairs(TITLE_FIRST) do
      BOOKS["title_" .. id] = { sheet = "title_emblems", first = first, count = 10, fps = 12, loop = true, badge = id }
  end
  -- Runtime:
  local emb = W.FX.Flipbook(titleIconHost, "title_" .. titleId, 36)
  ```
- **Combat & taint safety:** Non-secure decorative frame; uses the exact `badge` gating (`mode ~= "full"` stays static face-on, `Wuber/FX/Effects.lua:260`); founder variant (`founder`) must ONLY be selected when `W.IsCreator` / `W.FOUNDER_RULESET` confirms genuine EU-PvE founder status (never unlocked via saved preferences).
- **What the player sees:** A bespoke miniature 3D jewelled heraldic crest matching their earned Wuber title — distinct in silhouette, precious metal, and refractive gemstone — gently turning to catch gold and arcane-teal highlights.

---

### 8. Constellation Ring (`constellation_ring.tga`)
- **Sheet spec:** `512x256`, `6x3` grid of `84x84` cells (2 px gutter), 16 frames (indices `0..15`), `ADD`
- **Where in the UI:**
  1. **Title / Milestone / Wrapped Halo** (`Wuber/UI/Moments.lua` & `Wuber/UI/Rider/Wrapped.lua`, orbiting cleanly behind a Title Emblem or Soul-Shard Crystal!).
  2. **Active Destination Pin Halo** (`Wuber/UI/Map/Pins.lua` on Wuber's own map panel around the rider's selected destination pin when `FX.Mode() == "full"`).
- **Frame rate & display size:** **16 fps** (1.00 s seamless rotation + twinkle wave), displayed at `64x64` to `120x120` behind a centered emblem or pin (`BACKGROUND` layer).
- **Exact texture calls:**
  ```lua
  constellation_ring = { file = "constellation_ring", w = 512, h = 256, cell = 84, cols = 6, blend = "ADD" },
  -- BOOKS:
  constellation_ring = { sheet = "constellation_ring", first = 0, count = 16, fps = 16, loop = true },
  -- Runtime:
  local ring = W.FX.Flipbook(haloHost, "constellation_ring", 88)
  ```
- **Combat & taint safety:** Non-secure click-through background halo; respects `MAX_LIVE` and `FX.Mode()`; zero text inside the animated frame.
- **What the player sees:** Eight glowing 3D star-glyphs linked by fine golden-teal constellation filaments orbit gracefully around the featured badge or pin, twinkling in a smooth sequential wave around the ring.

---

### 9. Portal Key (`portal_key.tga`) — Round 2 New Piece
- **Sheet spec:** `512x256` (0.50 MiB), `8x4` grid of `64x64` cells (2 px transparent gutter), 24 frames (indices `0..23`), `BLEND`
- **Where in the UI:**
  1. **Summon Ready / Unlocked Banner** (`Wuber/UI/Rider/Ride.lua` when a ride transitions to `"accepted"` or `"portal"` — signalling that the driver's portal is unlocked and ready to accept!).
  2. **Confirm / Regulars Unlock Accent** (`Wuber/UI/Rider/Confirm.lua` beside the "Request summon" summary or regulars card header, strictly outside `UI.Secure`'s protected button!).
- **Frame rate & display size:** **16 fps** (1.50 s seamless 360° spin + dripping arcane light motes), displayed at `32x32` to `44x44` in a dedicated non-text icon container. Under `"light"` or `"off"`, displays static hero frame `0`.
- **Exact texture calls:**
  ```lua
  portal_key = { file = "portal_key", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
  -- BOOKS:
  portal_key = { sheet = "portal_key", first = 0, count = 24, fps = 16, loop = true },
  -- Runtime:
  local keyFx = W.FX.Flipbook(readyIconHost, "portal_key", 38)
  ```
- **Combat & taint safety:** Plain non-secure decorative frame, click-through (`EnableMouse(false)`), never parented to `UI.Secure`'s secure button, auto-unregisters on `OnHide`, zero `Scale` animation on text containers, respects `FX.Mode()` and `W.Theme.ReduceMotion()`.
- **What the player sees:** An ornate floating Warlock skeleton key forged in burnished gold and obsidian with a faceted amethyst-teal heart crystal, spinning majestically in place while dripping luminous golden and violet arcane droplets from its runic teeth.

---

## Summary Table

| # | Effect | Sheet(s) | Blend | FPS | Suggested UI Size | Primary Screen(s) |
|---|---|---|---|---:|---:|---|
| 1 | Summoning circle | `summon_circle_build.tga`, `summon_circle_loop.tga` | `ADD` | 20 / 16 | 160–280 px | `UI.Rider.Ride`, `FX.Moments`, `UI.Driver.Draw` |
| 2 | Dimensional rift | `dimensional_rift.tga` | `ADD` | 20 | 144–240 px | `FX.Moments`, `UI.Rider.Ride` |
| 3 | Soul-shard crystal | `soul_shard.tga` | `BLEND` | 16 | 36–48 px | `UI.Rider.Confirm`, `UI.Driver.Build` |
| 4 | Arcane tether (×4 moods) | `arcane_tether.tga` (`256x512`) | `ADD` | 20 (UV scroll) | 18–26 px tall | `UI.Map.Route`, `UI.Rider.Ride` |
| 5 | Wisp swarm | `wisp_swarm.tga` | `ADD` | 18 | 72–112 px | `UI.Rider.Confirm` (Finding), `UI.Driver.Draw` |
| 6 | Hourglass of stars | `hourglass.tga` | `BLEND` | 12 | 28–44 px | `UI.Rider.Ride`, `UI.Rider.Confirm` (ETA/wait) |
| 7 | Title emblems (×6) | `title_emblems.tga` | `BLEND` | 12 | 28–48 px | `UI.Rider.Trips`, `UI.Rider.Wrapped`, `UI.Moments` |
| 8 | Constellation ring | `constellation_ring.tga` | `ADD` | 16 | 64–120 px | `UI.Moments`, `UI.Rider.Wrapped`, `UI.Map.Pins` |
| 9 | Portal key | `portal_key.tga` | `BLEND` | 16 | 32–44 px | `UI.Rider.Ride`, `UI.Rider.Confirm` |
