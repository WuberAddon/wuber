# Stowaways 83 Spots Verification (Wuber 2.7.0)

Review of `origin/claude/270-google-inputs:docs/inputs-270/stowaways-spots-270.lua` (83 spots, 63 rows) and `origin/claude/270-google-inputs:docs/inputs-270/STOWAWAYS-WORLD-270.md` against:
- `Wuber/Core/Places.lua` and `Wuber/Core/Flights.lua` on `origin/main` and `origin/claude/266-flight-places`
- GitHub PR #876 (`claude/270-stowaways`: `Wuber/Stow/Data.lua`, `tests/stow/fairness_test.lua`)
- WoW Forever 1.60.1 client/addon data mirrored under `addonlearn/` (`UiMapAssignment.csv`, `TaxiNodes.csv`, `MapUtils/zonelevels.lua`, `Polestar/Maps/ZoneLevels.lua`, `Polestar/Nav/DangerHubs.lua`)

## Summary

- **Spots checked:** 83 (`OK`: **72**, `WRONG`: **6**, `UNSURE`: **5**)
- **Fairness counts:** **HOLD** — every count claimed in `STOWAWAYS-WORLD-270.md` (per faction: 63 spots, 43 shared, 20 twin, 23 zones / 28 towns / 12 dungeon doors, 28 common / 40 uncommon / 7 rare, 5 first stops, all 8 creature counts, and all level-band-by-kind counts) matches the Lua data file exactly (see script and verbatim output below).
- **Branch & PR #876 notes:**
  - 19 of the 40 twin-row towns exist only on `origin/claude/266-flight-places` (`Wuber/Core/Places.lua:177-207`) and are absent from `origin/main` (`W.PLACES` has 79 entries on `origin/main` vs 106 on `origin/claude/266-flight-places`). Merging `claude/266-flight-places` first is required.
  - PR #876 (`claude/270-stowaways`) currently ships the older unbalanced pool in `Wuber/Stow/Data.lua` (72 entries: 26 zones, 28 towns, 18 doors; 67 Horde vs 51 Alliance) rather than this 83-spot proposal.
  - Rows `t17`, `t18`, `t19` pair unequal level bands (Grom'gol `mid` vs Menethil Harbor `low`; Stonard `mid` vs Nethergarde Keep `high`; Kargath `mid` vs Chillwind Camp `high`); each individual spot's band matches its own zone, so the pairing itself is an open design decision (question 4 in `STOWAWAYS-WORLD-270.md:44`).

### Key findings (`WRONG` and `UNSURE`)

1. **Guards claims fail on 3 towns (`WRONG`):**
   - `t16h` **Flame Crest** (`Burning Steppes`): `DangerHubs.lua` (build 70532/70959) shows **0 Horde guard disks within 400 yd** (every other faction town in the pool has 4–87 guard disks within 0.8–7.0 yd), violating `STOWAWAYS-WORLD-270.md:15` ("Always one in a guarded town").
   - `n07` **Marshal's Refuge** (`Un'Goro Crater`): Listed as one of the "seven neutral towns with guards" for Jetlag (`STOWAWAYS-WORLD-270.md:16, 45`), but Marshal's Refuge has **no neutral PvP guards** in Classic.
   - `n08` **Thorium Point** (`Searing Gorge`): In the `u*-1` guarded-town pool (`STOWAWAYS-WORLD-270.md:15`), but Thorium Point has **no neutral PvP guards** in Classic.
2. **Coordinate / map-pin defects (`WRONG`):**
   - `d11` **Ahn'Qiraj**: `x = -8400, y = 1500` is **118.8 yd south of Silithus map 1451's southern bound** (`Region_0 = -8281.25` in `UiMapAssignment.csv:42`), giving `my = 1.051 > 1.0` (outside the zone map) and 305.8 yd south of `Places.lua:113`'s `(0.29, 0.92)` pin.
   - `n06` **Light's Hope Chapel**: `W.TAXI` nodes 67 & 68 (`2299.3, -5313.9`) project to `(0.711, 0.486)` on 1.60.1 EPL map 1423 (`UiMapAssignment.csv:14`), which is **521.3 yd NW** of `Places.lua:87`'s `(0.81, 0.59)` pin (exceeds `HERE_YARDS = 300`; `(0.81, 0.59)` is the legacy 1.12 EPL map coordinate).
   - `n09` **Nighthaven**: `x = 7464.4, y = -2305.3` averages non-Druid Moonglade flight masters `49` & `69` south of Lake Elune'ara (`calc = (0.400, 0.667)`), **495.6 yd south** of Nighthaven's `(0.52, 0.40)` pin (Druid Nighthaven flight masters `62` & `63` are at `7793.6, -2403.5` in `TaxiNodes.csv:63-64`). Also `band = high` conflicts with `MapUtils/zonelevels.lua:40` (`15-15`; Moonglade is a sanctuary, though walking there crosses Felwood/Timbermaw).
3. **Hand-coordinate offsets > 300 yd (`UNSURE`):**
   - `d04` **Sunken Temple** (320.3 yd), `d06` **Dire Maul** (426.1 yd), and `t20a` **Gnomeregan** (309.9 yd) have `pin = "hand"` `(x, y)` values that disagree with `Places.lua`'s `(mx, my)` pins by more than `HERE_YARDS = 300` on 1.60.1 `UiMapAssignment.csv`. Verify exact in-game door positions before relying on `(x, y)` or `(mx, my)`.
4. **Borderline level band (`UNSURE`):**
   - `z04` **Thousand Needles** and `t08h` **Freewind Post** are marked `band = "mid"` (30–50), while `MapUtils/zonelevels.lua:31` gives `24-35` and `Polestar/Maps/ZoneLevels.lua:41` gives `25-34` (straddling `low` and `mid`).

---

## All 83 Spots Verification Table

| id | verdict | why | source |
|---|---|---|---|
| `z01` | **OK** | Zone exists; shared (contested); `(2500, -900)` inside map 1440 `(0.451, 0.565)`; level 19-30 fits `low`. | `Wuber/Core/Places.lua:125`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:31`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:30` |
| `z02` | **OK** | Zone exists; shared (contested); `(1300, 700)` inside map 1442 `(0.521, 0.496)`; level 15-25 fits `low`. | `Wuber/Core/Places.lua:124`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:33`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:32` |
| `z03` | **OK** | Zone exists; shared (contested); `(-700, -500)` inside map 1424 `(0.490, 0.516)`; level 20-31 fits `low`. | `Wuber/Core/Places.lua:130`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:15`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:14` |
| `z04` | **UNSURE** | Name, faction (B), and coords `(0.356, 0.455)` inside map 1441 hold, but `band = mid` (30-50) is borderline for Thousand Needles (`MapUtils` 24-35, `Polestar` 25-34). | `Wuber/Core/Places.lua:123`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:32`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:31`, `addonlearn/src/Polestar/0.4.2-146148a/addon/Polestar/Maps/ZoneLevels.lua:41` |
| `z05` | **OK** | Zone exists; shared (contested); `(-900, 1800)` inside map 1443 `(0.541, 0.451)`; level 30-39 fits `mid`. | `Wuber/Core/Places.lua:121`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:34`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:33` |
| `z06` | **OK** | Zone exists; shared (contested); `(-1300, -2600)` inside map 1417 `(0.481, 0.486)`; level 30-40 fits `mid`. | `Wuber/Core/Places.lua:138`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:8`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:7` |
| `z07` | **OK** | Zone exists; shared (contested); `(-12500, -100)` inside map 1434 `(0.364, 0.313)`; level 30-50 fits `mid`. | `Wuber/Core/Places.lua:129`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:25`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:24` |
| `z08` | **OK** | Zone exists; shared (contested); `(-3500, -3700)` inside map 1445 `(0.519, 0.419)`; level 36-61 fits `mid`. | `Wuber/Core/Places.lua:122`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:36`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:35` |
| `z09` | **OK** | Zone exists; shared (contested); `(-6700, -3300)` inside map 1418 `(0.491, 0.489)`; level 36-45 fits `mid`. | `Wuber/Core/Places.lua:135`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:9`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:8` |
| `z10` | **OK** | Zone exists; shared (contested); `(-10300, -3300)` inside map 1435 `(0.470, 0.444)`; level 36-43 fits `mid`. | `Wuber/Core/Places.lua:136`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:26`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:25` |
| `z11` | **OK** | Zone exists; shared (contested); `(-4600, 1500)` inside map 1444 `(0.567, 0.482)`; level 41-60 fits `mid`. | `Wuber/Core/Places.lua:120`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:35`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:34` |
| `z12` | **OK** | Zone exists; shared (contested); `(-7600, -3900)` inside map 1446 `(0.534, 0.375)`; level 40-50 fits `mid`. | `Wuber/Core/Places.lua:117`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:37`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:36` |
| `z13` | **OK** | Zone exists; shared (contested); `(100, -3300)` inside map 1425 `(0.448, 0.532)`; level 41-49 fits `mid`. | `Wuber/Core/Places.lua:139`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:16`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:15` |
| `z14` | **OK** | Zone exists; shared (contested); `(3500, -5200)` inside map 1447 `(0.379, 0.545)`; level 42-55 fits `high`. | `Wuber/Core/Places.lua:128`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:38`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:37` |
| `z15` | **OK** | Zone exists; shared (contested); `(-6800, -1200)` inside map 1427 `(0.393, 0.471)`; level 43-56 fits `high`. | `Wuber/Core/Places.lua:134`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:18`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:17` |
| `z16` | **OK** | Zone exists; shared (contested); `(-6900, -1500)` inside map 1449 `(0.550, 0.378)`; level 48-55 fits `high`. | `Wuber/Core/Places.lua:126`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:40`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:39` |
| `z17` | **OK** | Zone exists; shared (contested); `(5200, -700)` inside map 1448 `(0.407, 0.504)`; level 47-54 fits `high`. | `Wuber/Core/Places.lua:127`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:39`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:38` |
| `z18` | **OK** | Zone exists; shared (contested); `(-11400, -3000)` inside map 1419 `(0.525, 0.373)`; level 46-63 fits `high`. | `Wuber/Core/Places.lua:137`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:10`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:9` |
| `z19` | **OK** | Zone exists; shared (contested); `(-8100, -2000)` inside map 1428 `(0.592, 0.547)`; level 50-59 fits `high`. | `Wuber/Core/Places.lua:133`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:19`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:18` |
| `z20` | **OK** | Zone exists; shared (contested); `(1500, -1900)` inside map 1422 `(0.539, 0.651)`; level 46-57 fits `high`. | `Wuber/Core/Places.lua:132`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:13`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:12` |
| `z21` | **OK** | Zone exists; shared (contested); `(2200, -4300)` inside map 1423 `(0.475, 0.520)`; level 54-59 fits `high`. | `Wuber/Core/Places.lua:131`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:14`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:13` |
| `z22` | **OK** | Zone exists; shared (contested); `(6500, -4400)` inside map 1452 `(0.575, 0.430)`; level 55-60 fits `high`. | `Wuber/Core/Places.lua:118`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:43`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:42` |
| `z23` | **OK** | Zone exists; shared (contested); `(-7200, 800)` inside map 1451 `(0.499, 0.535)`; level 55-59 fits `high`. | `Wuber/Core/Places.lua:119`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:42`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:41` |
| `n01` | **OK** | Town in The Barrens; faction `B` matches `W.TAXI`; `(0.631, 0.371)` inside map 1413; level 10-33 fits `low`; neutral guards (0 hostile faction guards within 400 yd). | `Wuber/Core/Places.lua:64`, `Wuber/Core/Flights.lua:840`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:4`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:5`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n02` | **OK** | Town in Stranglethorn Vale; faction `B` matches `W.TAXI`; `(0.272, 0.773)` inside map 1434; level 30-50 fits `mid`; neutral guards (0 hostile faction guards within 400 yd). | `Wuber/Core/Places.lua:83`, `Wuber/Core/Flights.lua:793`, `Wuber/Core/Flights.lua:794`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:25`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:24`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n03` | **OK** | Town in Tanaris; faction `B` matches `W.TAXI`; `(0.513, 0.274)` inside map 1446; level 40-50 fits `mid`; neutral guards (0 hostile faction guards within 400 yd). | `Wuber/Core/Places.lua:66`, `Wuber/Core/Flights.lua:810`, `Wuber/Core/Flights.lua:811`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:37`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:36`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n04` | **OK** | Town in Winterspring; faction `B` matches `W.TAXI`; `(0.614, 0.365)` inside map 1452; level 55-60 fits `high`; neutral guards (0 hostile faction guards within 400 yd). | `Wuber/Core/Places.lua:67`, `Wuber/Core/Flights.lua:819`, `Wuber/Core/Flights.lua:820`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:43`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:42`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n05` | **OK** | Town in Silithus; faction `B` matches `W.TAXI`; `(0.498, 0.357)` inside map 1451; level 55-59 fits `high`; neutral guards (0 hostile faction guards within 400 yd). | `Wuber/Core/Places.lua:68`, `Wuber/Core/Flights.lua:833`, `Wuber/Core/Flights.lua:834`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:42`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:41`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n06` | **WRONG** | Name, faction (both: taxi 67 A + 68 H), level (54-59 -> high), and neutral Argent guards hold, but `map/mx/my` `(0.81, 0.59)` is 521.3 yd SE of flight masters `(2299.3, -5313.9)` which project to `(0.711, 0.486)` on 1.60.1 map 1423 (exceeds `HERE_YARDS = 300`; old 1.12 EPL coords). | `Wuber/Core/Places.lua:87`, `Wuber/Core/Flights.lua:828`, `Wuber/Core/Flights.lua:829`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:14`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:13` |
| `n07` | **WRONG** | Name, faction (both: taxi 79 HA), coords `(0.453, 0.060)` on map 1449, and level (48-55 -> high) hold, but `STOWAWAYS-WORLD-270.md:15-16` claims all 7 Jetlag towns and `u*-1` towns have guards; Marshal's Refuge has no neutral PvP guards in Classic (0 guard disks in `DangerHubs.lua`). | `Wuber/Core/Places.lua:77`, `Wuber/Core/Flights.lua:839`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:40`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:39`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n08` | **WRONG** | Name, faction (both: taxi 74 A + 75 H), coords `(0.364, 0.305)` on map 1427, and level (43-56 -> high) hold, but `STOWAWAYS-WORLD-270.md:15` claims every `u*-1` town has guards; Thorium Point has no neutral PvP guards in Classic (0 guard disks in `DangerHubs.lua`). | `Wuber/Core/Places.lua:92`, `Wuber/Core/Flights.lua:835`, `Wuber/Core/Flights.lua:836`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:18`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:17`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `n09` | **WRONG** | Two issues: (1) `taxi = {49, 69}` (`7464.4, -2305.3`) is the midpoint of non-Druid Moonglade flight masters south of Lake Elune'ara `(0.400, 0.667)`, 495.6 yd south of Nighthaven `(0.52, 0.40)` (Druid Nighthaven nodes 62/63 are at `7793.6, -2403.5`); (2) `band = high` conflicts with `MapUtils` `15-15` (sanctuary; Polestar `23-60`), though walking there crosses Felwood/Timbermaw. | `Wuber/Core/Places.lua:78`, `Wuber/Core/Flights.lua:818`, `Wuber/Core/Flights.lua:830`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:41`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:40`, `addonlearn/polestar-src/rust/tests/golden/travel/input/sources/wago/1.60.1.70450/TaxiNodes.csv:63`, `addonlearn/src/Polestar/0.4.2-146148a/addon/Polestar/Maps/ZoneLevels.lua:50` |
| `d01` | **OK** | Dungeon in Ashenvale; faction `B`; `(0.166, 0.110)` inside map 1440 (hand pin offset 191 yd <300 yd; 0 faction guards within 400 yd); level 19-30 fits `low`. | `Wuber/Core/Places.lua:110`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:31`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:30` |
| `d02` | **OK** | Dungeon in Badlands; faction `B`; `(0.352, 0.109)` inside map 1418 (hand pin offset 219 yd <300 yd; nearest Alliance guards 6 (min 358.7yd), >300 yd across ridge); level 36-45 fits `mid`. | `Wuber/Core/Places.lua:106`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:9`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:8` |
| `d03` | **OK** | Dungeon in Tanaris; faction `B`; `(0.387, 0.201)` inside map 1446 (0 faction guards within 400 yd); level 40-50 fits `mid`. | `Wuber/Core/Places.lua:97`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:37`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:36` |
| `d04` | **UNSURE** | Name, faction (B), and level (36-43 -> mid) hold, and `(x, y)` is inside map 1435 `(0.770, 0.359)`, but `pin = hand` `(x, y)` is 320.3 yd from `Places.lua`'s `(0.7, 0.54)` pin (exceeds `HERE_YARDS = 300`; verify exact door coords in-game). | `Wuber/Core/Places.lua:107`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:26`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:25` |
| `d05` | **OK** | Dungeon in Stranglethorn Vale; faction `B`; `(0.536, 0.177)` inside map 1434 (0 faction guards within 400 yd); level 30-50 fits `mid`. | `Wuber/Core/Places.lua:111`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:25`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:24` |
| `d06` | **UNSURE** | Name, faction (B), and level (41-60 -> mid) hold, and `(x, y)` is inside map 1444 `(0.599, 0.359)`, but `pin = hand` `(x, y)` is 426.1 yd from `Places.lua`'s `(0.59, 0.45)` pin (exceeds `HERE_YARDS = 300`; verify exact door coords in-game). | `Wuber/Core/Places.lua:98`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:35`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:34` |
| `d07` | **OK** | Dungeon in Dustwallow Marsh; faction `B`; `(0.525, 0.765)` inside map 1445 (0 faction guards within 400 yd); level 36-61 fits `mid`. | `Wuber/Core/Places.lua:112`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:36`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:35` |
| `d08` | **OK** | Dungeon in Burning Steppes; faction `B`; `(0.325, 0.250)` inside map 1428 (hand pin offset 122 yd <300 yd; 0 faction guards within 400 yd); level 50-59 fits `high`. | `Wuber/Core/Places.lua:96`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:19`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:18` |
| `d09` | **OK** | Dungeon in Western Plaguelands; faction `B`; `(0.692, 0.731)` inside map 1422 (0 faction guards within 400 yd); level 46-57 fits `high`. | `Wuber/Core/Places.lua:105`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:13`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:12` |
| `d10` | **OK** | Dungeon in Eastern Plaguelands; faction `B`; `(0.261, 0.116)` inside map 1423 (hand pin offset 232 yd <300 yd; 0 faction guards within 400 yd); level 54-59 fits `high`. | `Wuber/Core/Places.lua:104`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:14`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:13` |
| `d11` | **WRONG** | Name, faction (B), and level (55-59 -> high) hold, but `x = -8400, y = 1500` is 118.8 yd south of Silithus map 1451's southern bound (`Region_0 = -8281.25`), projecting outside the map at `(0.298, 1.051)` and 305.8 yd south of pin `(0.29, 0.92)`. | `Wuber/Core/Places.lua:113`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:42`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:41` |
| `t01h` | **OK** | Town in The Barrens; faction `H` matches `W.TAXI`; `(0.515, 0.304)` inside map 1413; level 10-33 fits `low`; Horde guards verified: 74 (min   4.7yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:65`, `Wuber/Core/Flights.lua:799`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:4`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:5`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t01a` | **OK** | Town in Westfall (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.566, 0.527)` inside map 1436; level 9-18 fits `low`; Alliance guards verified: 23 (min   0.8yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:179`, `Wuber/Core/Flights.lua:781`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:27`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:26`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t02h` | **OK** | Town in The Barrens (266-only; absent on `origin/main`); faction `H` matches `W.TAXI`; `(0.445, 0.591)` inside map 1413; level 10-33 fits `low`; Horde guards verified: 31 (min   3.8yd); Alliance guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:204`, `Wuber/Core/Flights.lua:838`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:4`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:5`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t02a` | **OK** | Town in Redridge Mountains (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.253, 0.590)` inside map 1433; level 15-25 fits `low`; Alliance guards verified: 77 (min   7.0yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:180`, `Wuber/Core/Flights.lua:782`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:24`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:23`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t03h` | **OK** | Town in Silverpine Forest (266-only; absent on `origin/main`); faction `H` matches `W.TAXI`; `(0.456, 0.424)` inside map 1421; level 10-20 fits `low`; Horde guards verified: 28 (min   5.6yd); Alliance guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:182`, `Wuber/Core/Flights.lua:786`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:12`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:11`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t03a` | **OK** | Town in Darkshore; faction `A` matches `W.TAXI`; `(0.364, 0.456)` inside map 1439; level 11-19 fits `low`; Alliance guards verified: 68 (min   4.4yd); Horde guards: 0 (>400yd). | `Wuber/Core/Places.lua:80`, `Wuber/Core/Flights.lua:800`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:30`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:29`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t04h` | **OK** | Town in Ashenvale (266-only; absent on `origin/main`); faction `H` matches `W.TAXI`; `(0.122, 0.338)` inside map 1440; level 19-30 fits `low`; Horde guards verified: 14 (min   2.8yd); Alliance guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:201`, `Wuber/Core/Flights.lua:823`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:31`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:30`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t04a` | **OK** | Town in Duskwood (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.776, 0.444)` inside map 1431; level 10-30 fits `low`; Alliance guards verified: 51 (min   3.4yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:183`, `Wuber/Core/Flights.lua:788`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:22`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:21`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t05h` | **OK** | Town in Hillsbrad Foothills; faction `H` matches `W.TAXI`; `(0.602, 0.188)` inside map 1424; level 20-31 fits `low`; Horde guards verified: 55 (min   3.4yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:85`, `Wuber/Core/Flights.lua:789`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:15`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:14`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t05a` | **OK** | Town in Hillsbrad Foothills; faction `A` matches `W.TAXI`; `(0.494, 0.521)` inside map 1424; pin offset 110 yd (<300 yd); level 20-31 fits `low`; Alliance guards verified: 60 (min   5.0yd); Horde guards: 0 (>400yd). | `Wuber/Core/Places.lua:86`, `Wuber/Core/Flights.lua:790`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:15`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:14`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t06h` | **OK** | Town in Stonetalon Mountains; faction `H` matches `W.TAXI`; `(0.452, 0.599)` inside map 1442; pin offset 126 yd (<300 yd); level 15-25 fits `low`; Horde guards verified: 25 (min   2.5yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:74`, `Wuber/Core/Flights.lua:803`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:33`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:32`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t06a` | **OK** | Town in Stonetalon Mountains (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.365, 0.072)` inside map 1442; level 15-25 fits `low`; Alliance guards verified: 7 (min   5.1yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:198`, `Wuber/Core/Flights.lua:807`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:33`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:32`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t07h` | **OK** | Town in Ashenvale; faction `H` matches `W.TAXI`; `(0.733, 0.617)` inside map 1440; level 19-30 fits `low`; Horde guards verified: 39 (min   5.5yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:73`, `Wuber/Core/Flights.lua:824`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:31`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:30`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t07a` | **OK** | Town in Ashenvale (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.345, 0.480)` inside map 1440; level 19-30 fits `low`; Alliance guards verified: 53 (min   5.1yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:196`, `Wuber/Core/Flights.lua:802`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:31`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:30`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t08h` | **UNSURE** | Name, faction (H), and coords `(0.450, 0.491)` inside map 1441 hold; 30 (min   5.3yd) Horde guards, but `band = mid` (30-50) is borderline for Thousand Needles (`MapUtils` 24-35, `Polestar` 25-34). | `Wuber/Core/Places.lua:76`, `Wuber/Core/Flights.lua:804`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:32`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:31`, `addonlearn/src/Polestar/0.4.2-146148a/addon/Polestar/Maps/ZoneLevels.lua:41` |
| `t08a` | **OK** | Town in Feralas (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.895, 0.459)` inside map 1444; level 41-60 fits `mid`; Alliance guards verified: 6 (min   2.5yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:197`, `Wuber/Core/Flights.lua:805`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:35`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:34`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t09h` | **OK** | Town in Desolace; faction `H` matches `W.TAXI`; `(0.216, 0.740)` inside map 1443; pin offset 193 yd (<300 yd); level 30-39 fits `mid`; Horde guards verified: 37 (min   3.3yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:75`, `Wuber/Core/Flights.lua:809`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:34`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:33`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t09a` | **OK** | Town in Desolace (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.647, 0.104)` inside map 1443; level 30-39 fits `mid`; Alliance guards verified: 23 (min   3.0yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:199`, `Wuber/Core/Flights.lua:808`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:34`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:33`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t10h` | **OK** | Town in Arathi Highlands; faction `H` matches `W.TAXI`; `(0.731, 0.326)` inside map 1417; level 30-40 fits `mid`; Horde guards verified: 40 (min   2.4yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:90`, `Wuber/Core/Flights.lua:792`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:8`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:7`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t10a` | **OK** | Town in Arathi Highlands (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.458, 0.461)` inside map 1417; level 30-40 fits `mid`; Alliance guards verified: 36 (min   2.2yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:184`, `Wuber/Core/Flights.lua:791`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:8`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:7`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t11h` | **OK** | Town in Dustwallow Marsh; faction `H` matches `W.TAXI`; `(0.356, 0.318)` inside map 1445; level 36-61 fits `mid`; Horde guards verified: 29 (min   1.7yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:71`, `Wuber/Core/Flights.lua:821`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:36`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:35`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t11a` | **OK** | Town in Dustwallow Marsh; faction `A` matches `W.TAXI`; `(0.675, 0.512)` inside map 1445; level 36-61 fits `mid`; Alliance guards verified: 83 (min   3.6yd); Horde guards: 0 (>400yd). | `Wuber/Core/Places.lua:72`, `Wuber/Core/Flights.lua:806`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:36`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:35`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t12h` | **OK** | Town in Feralas; faction `H` matches `W.TAXI`; `(0.754, 0.443)` inside map 1444; level 41-60 fits `mid`; Horde guards verified: 42 (min   2.3yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:69`, `Wuber/Core/Flights.lua:813`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:35`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:34`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t12a` | **OK** | Town in Feralas; faction `A` matches `W.TAXI`; `(0.303, 0.433)` inside map 1444; level 41-60 fits `mid`; Alliance guards verified: 41 (min   3.6yd); Horde guards: 0 (>400yd). | `Wuber/Core/Places.lua:70`, `Wuber/Core/Flights.lua:812`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:35`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:34`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t13h` | **OK** | Town in The Hinterlands; faction `H` matches `W.TAXI`; `(0.817, 0.819)` inside map 1425; pin offset 144 yd (<300 yd); level 41-49 fits `mid`; Horde guards verified: 32 (min   3.6yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:91`, `Wuber/Core/Flights.lua:837`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:16`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:15`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t13a` | **OK** | Town in The Hinterlands (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.111, 0.461)` inside map 1425; level 41-49 fits `mid`; Alliance guards verified: 26 (min   2.2yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:185`, `Wuber/Core/Flights.lua:814`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:16`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:15`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t14h` | **OK** | Town in Azshara; faction `H` matches `W.TAXI`; `(0.220, 0.497)` inside map 1447; level 42-55 fits `high`; Horde guards verified: 7 (min   2.5yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:79`, `Wuber/Core/Flights.lua:815`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:38`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:37`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t14a` | **OK** | Town in Azshara (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.119, 0.775)` inside map 1447; level 42-55 fits `high`; Alliance guards verified: 4 (min   3.8yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:202`, `Wuber/Core/Flights.lua:825`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:38`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:37`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t15h` | **OK** | Town in Felwood (266-only; absent on `origin/main`); faction `H` matches `W.TAXI`; `(0.344, 0.539)` inside map 1448; level 47-54 fits `high`; Horde guards verified: 12 (min   4.0yd); Alliance guards: 1 (min 377.8yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:200`, `Wuber/Core/Flights.lua:817`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:39`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:38`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t15a` | **OK** | Town in Felwood (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.625, 0.242)` inside map 1448; level 47-54 fits `high`; Alliance guards verified: 6 (min   2.5yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:203`, `Wuber/Core/Flights.lua:826`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:39`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:38`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t16h` | **WRONG** | Name (266-only), faction (H: taxi 70), coords `(0.656, 0.242)` on map 1428, and level (50-59 -> high) hold, but `STOWAWAYS-WORLD-270.md:15` promises a guarded town; `DangerHubs.lua` shows 0 Horde guard disks within 400 yd of Flame Crest (unlike twin `t16a` Morgan's Vigil with 8 Alliance guards). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:188`, `Wuber/Core/Flights.lua:831`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:19`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:18`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t16a` | **OK** | Town in Burning Steppes (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.844, 0.683)` inside map 1428; level 50-59 fits `high`; Alliance guards verified: 8 (min   1.6yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:189`, `Wuber/Core/Flights.lua:832`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:19`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:18`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t17h` | **OK** | Town in Stranglethorn Vale; faction `H` matches `W.TAXI`; `(0.325, 0.293)` inside map 1434; level 30-50 fits `mid`; Horde guards verified: 36 (min   3.8yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:84`, `Wuber/Core/Flights.lua:795`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:25`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:24`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t17a` | **OK** | Town in Wetlands; faction `A` matches `W.TAXI`; `(0.095, 0.597)` inside map 1437; level 20-30 fits `low`; Alliance guards verified: 87 (min   1.5yd); Horde guards: 0 (>400yd). | `Wuber/Core/Places.lua:93`, `Wuber/Core/Flights.lua:784`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:28`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:27`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t18h` | **OK** | Town in Swamp of Sorrows; faction `H` matches `W.TAXI`; `(0.461, 0.547)` inside map 1435; level 36-43 fits `mid`; Horde guards verified: 59 (min   2.3yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:89`, `Wuber/Core/Flights.lua:822`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:26`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:25`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t18a` | **OK** | Town in Blasted Lands (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.655, 0.244)` inside map 1419; level 46-63 fits `high`; Alliance guards verified: 64 (min   2.4yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:186`, `Wuber/Core/Flights.lua:816`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:10`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:9`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t19h` | **OK** | Town in Badlands; faction `H` matches `W.TAXI`; `(0.041, 0.449)` inside map 1418; level 36-45 fits `mid`; Horde guards verified: 21 (min   2.5yd); Alliance guards: 0 (>400yd). | `Wuber/Core/Places.lua:88`, `Wuber/Core/Flights.lua:796`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:9`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:8`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t19a` | **OK** | Town in Western Plaguelands (266-only; absent on `origin/main`); faction `A` matches `W.TAXI`; `(0.429, 0.850)` inside map 1422; level 46-57 fits `high`; Alliance guards verified: 9 (min   3.2yd); Horde guards: 0 (>400yd). | `origin/claude/266-flight-places:Wuber/Core/Places.lua:187`, `Wuber/Core/Flights.lua:827`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:13`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:12`, `addonlearn/polestar-src/addon/Polestar/Nav/DangerHubs.lua:1` |
| `t20h` | **OK** | Dungeon in Silverpine Forest; faction `H`; `(0.448, 0.677)` inside map 1421 (0 faction guards within 400 yd); level 10-20 fits `low`. | `Wuber/Core/Places.lua:108`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:12`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:11` |
| `t20a` | **UNSURE** | Name, faction (A), and level (1-12 -> low) hold, and `(x, y)` is inside map 1426 `(0.177, 0.391)`, but `pin = hand` `(x, y)` is 309.9 yd from `Places.lua`'s `(0.24, 0.39)` pin (exceeds `HERE_YARDS = 300`; verify exact door coords in-game). | `Wuber/Core/Places.lua:109`, `addonlearn/polestar-src/rust/tests/golden/data/input/sources/wago/1.60.1.70450/UiMapAssignment.csv:17`, `addonlearn/src/MapUtils/1.7.33-forever/MapUtils/zonelevels.lua:16` |

---

## Fairness Counts Recomputation

**Result: ALL COUNTS HOLD.** Every per-faction count in `STOWAWAYS-WORLD-270.md` (lines 22–32, 153–158, 374–383, 391–394) is confirmed by the Lua 5.1 script below: 83 spots across 63 rows (43 shared, 20 twins), 0 twin structural mismatches (every twin pair has one `"H"` and one `"A"` with identical `kind`, `first`, and `creatures`), 63 spots per faction (23 zones, 28 towns, 12 dungeon doors), 28 common / 40 uncommon / 7 rare spots per faction, 5 first stops per faction, identical per-creature counts for all 8 Stowaways, and exact band-by-kind totals (with the 3 documented band-mismatched twin rows `t17`, `t18`, `t19`).

### Script (`lua5.1`)

```lua
-- Recompute fairness counts from origin/claude/270-google-inputs:docs/inputs-270/stowaways-spots-270.lua
local fh = assert(io.popen("git show origin/claude/270-google-inputs:docs/inputs-270/stowaways-spots-270.lua"))
local src = fh:read("*a")
fh:close()
local data = assert(loadstring(src))()

local RARITY = {
    s1 = "common", s2 = "common", s4 = "common", s6 = "common", s7 = "common",
    s3 = "uncommon", s5 = "uncommon", s8 = "rare",
}
local NAMES = {
    s1 = "Fizzle", s2 = "Hitch", s3 = "Shortcut", s4 = "Backseat",
    s5 = "Roundabout", s6 = "Detour", s7 = "Layover", s8 = "Jetlag",
}
local ORDER = { "s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8" }

local rows = {}
local total_spots = #data.spots
for _, s in ipairs(data.spots) do
    rows[s.row] = rows[s.row] or {}
    rows[s.row][#rows[s.row] + 1] = s
end

local n_rows, n_shared, n_twin = 0, 0, 0
local twin_mismatches, band_diffs = {}, {}
for rid, list in pairs(rows) do
    n_rows = n_rows + 1
    if #list == 1 and list[1].faction == "B" then
        n_shared = n_shared + 1
    elseif #list == 2 then
        n_twin = n_twin + 1
        local a, b = list[1], list[2]
        if not ((a.faction == "H" and b.faction == "A") or (a.faction == "A" and b.faction == "H")) then
            twin_mismatches[#twin_mismatches + 1] = rid .. ": factions"
        end
        if a.kind ~= b.kind then twin_mismatches[#twin_mismatches + 1] = rid .. ": kind" end
        if (a.first == true) ~= (b.first == true) then twin_mismatches[#twin_mismatches + 1] = rid .. ": first" end
        local ca, cb = table.concat(a.creatures, ","), table.concat(b.creatures, ",")
        if ca ~= cb then twin_mismatches[#twin_mismatches + 1] = rid .. ": creatures" end
        if a.band ~= b.band then
            local h = a.faction == "H" and a or b
            local al = a.faction == "A" and a or b
            band_diffs[#band_diffs + 1] = string.format("%s (%s:%s vs %s:%s)", rid, h.place, h.band, al.place, al.band)
        end
    else
        twin_mismatches[#twin_mismatches + 1] = rid .. ": bad count " .. #list
    end
end
table.sort(band_diffs)

local function count_side(side)
    local c = {
        total = 0, shared = 0, own = 0, first = 0,
        kind = { zone = 0, town = 0, dungeon = 0 },
        rarity = { common = 0, uncommon = 0, rare = 0 },
        band = { low = 0, mid = 0, high = 0 },
        kb = {
            zone = { low = 0, mid = 0, high = 0 },
            town = { low = 0, mid = 0, high = 0 },
            dungeon = { low = 0, mid = 0, high = 0 },
        },
        creature = {},
    }
    for _, cid in ipairs(ORDER) do c.creature[cid] = 0 end
    for _, s in ipairs(data.spots) do
        if s.faction == "B" or s.faction == side then
            c.total = c.total + 1
            if s.faction == "B" then c.shared = c.shared + 1 else c.own = c.own + 1 end
            if s.first then c.first = c.first + 1 end
            c.kind[s.kind] = c.kind[s.kind] + 1
            c.band[s.band] = c.band[s.band] + 1
            c.kb[s.kind][s.band] = c.kb[s.kind][s.band] + 1
            local seen_r = {}
            for _, cid in ipairs(s.creatures) do
                c.creature[cid] = c.creature[cid] + 1
                seen_r[RARITY[cid]] = true
            end
            for r in pairs(seen_r) do c.rarity[r] = c.rarity[r] + 1 end
        end
    end
    return c
end

local H, A = count_side("H"), count_side("A")

print(string.format("Total spots: %d | Rows: %d (shared: %d, twin: %d)", total_spots, n_rows, n_shared, n_twin))
print(string.format("Twin structural mismatches: %d", #twin_mismatches))
print("Twin band differences (" .. #band_diffs .. "): " .. table.concat(band_diffs, "; "))
print("")
print(string.format("%-28s %8s %8s", "Metric", "Horde", "Alliance"))
print(string.rep("-", 46))
print(string.format("%-28s %8d %8d", "Spots", H.total, A.total))
print(string.format("%-28s %8d %8d", "Shared", H.shared, A.shared))
print(string.format("%-28s %8d %8d", "Own (twins)", H.own, A.own))
print(string.format("%-28s %8d %8d", "Kind: zone", H.kind.zone, A.kind.zone))
print(string.format("%-28s %8d %8d", "Kind: town", H.kind.town, A.kind.town))
print(string.format("%-28s %8d %8d", "Kind: dungeon", H.kind.dungeon, A.kind.dungeon))
print(string.format("%-28s %8d %8d", "Rarity: common", H.rarity.common, A.rarity.common))
print(string.format("%-28s %8d %8d", "Rarity: uncommon", H.rarity.uncommon, A.rarity.uncommon))
print(string.format("%-28s %8d %8d", "Rarity: rare", H.rarity.rare, A.rarity.rare))
print(string.format("%-28s %8d %8d", "First stops", H.first, A.first))
print("")
print(string.format("%-28s %8s %8s", "Creature (rarity)", "Horde", "Alliance"))
print(string.rep("-", 46))
for _, cid in ipairs(ORDER) do
    local label = string.format("%s %s (%s)", cid, NAMES[cid], RARITY[cid])
    print(string.format("%-28s %8d %8d", label, H.creature[cid], A.creature[cid]))
end
print("")
print(string.format("%-14s %5s %5s %5s | %5s %5s %5s", "Band by kind", "H:low", "H:mid", "H:hi", "A:low", "A:mid", "A:hi"))
print(string.rep("-", 52))
for _, k in ipairs({ "zone", "town", "dungeon" }) do
    print(string.format("%-14s %5d %5d %5d | %5d %5d %5d", k,
        H.kb[k].low, H.kb[k].mid, H.kb[k].high,
        A.kb[k].low, A.kb[k].mid, A.kb[k].high))
end
print(string.format("%-14s %5d %5d %5d | %5d %5d %5d", "ALL",
    H.band.low, H.band.mid, H.band.high,
    A.band.low, A.band.mid, A.band.high))
```

### Exact Command Output

Run from the repository root with `lua5.1`:

```text
Total spots: 83 | Rows: 63 (shared: 43, twin: 20)

Twin structural mismatches: 0

Twin band differences (3): t17 (Grom'gol:mid vs Menethil Harbor:low); t18 (Stonard:mid vs Nethergarde Keep:high); t19 (Kargath:mid vs Chillwind Camp:high)



Metric                          Horde Alliance

----------------------------------------------

Spots                              63       63

Shared                             43       43

Own (twins)                        20       20

Kind: zone                         23       23

Kind: town                         28       28

Kind: dungeon                      12       12

Rarity: common                     28       28

Rarity: uncommon                   40       40

Rarity: rare                        7        7

First stops                         5        5



Creature (rarity)               Horde Alliance

----------------------------------------------

s1 Fizzle (common)                 11       11

s2 Hitch (common)                  12       12

s3 Shortcut (uncommon)             33       33

s4 Backseat (common)               13       13

s5 Roundabout (uncommon)           28       28

s6 Detour (common)                 12       12

s7 Layover (common)                12       12

s8 Jetlag (rare)                    7        7



Band by kind   H:low H:mid  H:hi | A:low A:mid  A:hi

----------------------------------------------------

zone               3    10    10 |     3    10    10

town               8    11     9 |     9     8    11

dungeon            2     6     4 |     2     6     4

ALL               13    27    23 |    14    24    25
```
