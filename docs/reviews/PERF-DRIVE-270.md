# Driver Evening Performance Audit (2.7.0)

Report-only performance audit of a busy Warlock driver evening across `Wuber/Drive/*`, `Wuber/UI/Driver/*`, `Wuber/UI/Eats/*`, and `Wuber/Theme/*`, measured with the fake game's timing and memory tools. No addon or test files were modified.

## Measurement Commands & Baseline Summary

All measurements were run from the repository root with official Lua 5.1 (`lua5.1`) against `origin/main` (0 fake-game errors in every run):

1. **20-minute busy driver session — sampled CPU & allocation by function (`--funcs`)**
   ```sh
   lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt
   ```
   - Scenario: Warlock driver online, 6 riders whispering/queued, Drive tab open, World Map open, 200 Trade chat lines/min.
   - `kb_baseline_fake_game_no_addon`: 31,178 KB | `kb_login`: 64,919 KB | `kb_end`: 72,940 KB (+8,021 KB over 20 min)
   - `tables_kb_login`: 758 KB -> `tables_kb_end`: 868 KB (+110 KB; `W.db` grew 21 KB -> 114 KB, +93 KB)
   - `widgets_login`: 4,385 -> `widgets_end`: 4,791 (+406) | `loadkb_total`: 9,866 KB
   - `chat_line_cpu_ms`: 3.250 ms/line | `chat_line_kb`: 592.93 KB/line
   - `onupdate_scripts_total`: 23 (`onupdate_scripts_visible_now`: 8)
   - `prof_cpu_total_s`: 249.3 s (`fake_game_errors`: 0)

2. **15-minute busy driver session — exact addon-owned garbage & game API call counts (`--own`)**
   ```sh
   lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt
   ```
   - `kb_login`: 70,296 KB -> `kb_at_005min`: 73,325 KB -> `kb_at_010min`: 74,653 KB -> `kb_end`: 75,940 KB
   - `garbage_kb_per_minute_avg`: 430,632 KB/min
   - `own_garbage_kb_per_minute_avg`: **20,502 KB/min** (`own_garbage_kb_per_minute_after_10`: **20,533 KB/min** steady-state)
   - `fake_garbage_kb_per_minute_avg`: 410,130 KB/min
   - `calls_total`: **8,250,369** game API calls (~550,025/min), led by `issecretvalue` (3,083,043), `IsShown` (409,231), `date` (365,658), `UnitClass` (263,250), `GetTime` (232,471), `SetText` (174,780), `GetWidth` (174,275), `SetVertexColor` (164,714), `GetChildren` (161,001), `IsTruncated` (160,432), `SetPoint` (137,682), `GetBottom` (134,795), `GetTop` (127,509), `ClearAllPoints` (125,932), `GetNumPoints` (114,739), `C_Map.GetBestMapForUnit` (114,151), `GetSubZoneText` (98,036), `GetStringHeight` (92,115), `SetFont` (83,100), `GetRegions` (78,206), `SetWidth` (50,316).

3. **Screen-change profiler (`--screens --deep`)**
   ```sh
   lua5.1 tools/profile-tests.lua --screens --deep
   ```
   - Worst driver transitions (ms + 1 s settle / KB allocated):
     - `earn1` (Drive console -> Earnings, first time): **360.0 ms + 364.0 ms settle = 724.0 ms**, **165,912 KB**, 252 frames, 51 fontstrings, 512 textures, 1,248 `SetPoint`, 749 `SetSize`
     - `msgs1` (Drive console -> Messages, first time): **47.0 ms + 22.0 ms = 69.0 ms**, **10,179 KB**, 45 frames, 62 fontstrings, 264 textures, 648 `SetPoint`
     - `crew1` (Drive console -> Crew, first time): **10.0 ms + 20.0 ms = 30.0 ms**, **1,215 KB**, 25 frames, 109 textures
     - `drive1` / `drive2` / `drive_refresh`: **2,949 KB** / **2,689 KB** / **2,196 KB** (with 0 new widgets on `drive2` and `drive_refresh`)
   - `idle_open` OnUpdate scripts still running: `Wuber/FX/Effects.lua:398`, `Wuber/Theme/Forms.lua:383`, `Wuber/UI/Kit.lua:101`.

4. **Speed budget suite (`tests/speed/`)**
   ```sh
   lua5.1 tests/run.lua "speed/"
   ```
   - Result: `PASS  script runs: the costliest single run of every player path is inside its budget (tests/speed/runs.lua)` (`1 passed, 0 failed`).

---

## Top 10 Hot Spots

### 1. `Wuber/Theme/Forms.lua:401-485` & `:665-681` — `collectRows` full-tree walk on every `SetContentHeight`

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt`
- **Numbers:**
  - `prof_02`: `Theme/Tokens.lua:146 < Theme/Forms.lua:407 < Theme/Forms.lua:419 < Theme/Forms.lua:466` — **1,541.9 ms/min (12.4% CPU)**, 91,074 KB/min total (347 KB/min addon-owned)
  - `prof_03`: `Theme/Tokens.lua:146 < Theme/Forms.lua:407 < Theme/Forms.lua:419 < Theme/Forms.lua:419` — **1,356.8 ms/min (10.9% CPU)**, 76,229 KB/min total (313 KB/min addon-owned)
  - `prof_05`: `Theme/Tokens.lua:146 < Theme/Forms.lua:466 < Theme/Forms.lua:401 < Theme/Forms.lua:665` — **777.9 ms/min (6.2% CPU)**, 49,512 KB/min total (265 KB/min addon-owned)
  - `prof_09`: `Theme/Tokens.lua:146 < Theme/Forms.lua:437 < Theme/Forms.lua:466 < Theme/Forms.lua:401` — **220.7 ms/min (1.8% CPU)**, 13,307 KB/min
  - `prof_18` + `prof_19`: `Theme/Forms.lua:419` (`reach`) — **147.2 ms/min (1.2% CPU)**, **1,729 KB/min addon-owned**
  - **Combined: 4,044.5 ms/min (~32.5% of total profiled CPU)** and **2,654 KB/min addon-owned garbage**, driving **161,001 `GetChildren`**, **78,206 `GetRegions`**, **134,795 `GetBottom`**, **127,509 `GetTop`**, and **92,115 `GetStringHeight`** calls in 15 min.
- **Root cause:** Every driver console redraw calls `s:SetContentHeight(h)` (`Forms.lua:669`), which unconditionally invokes `self:Resnap()` -> `self:Snap()` (`:665`) -> `collectRows(c, fullH())` (`:401`) whenever `rows` is non-nil. Inside `reach` (`:419`), `stacked` (`:437`), and `addInside` (`:456`), every visited frame allocates a fresh anonymous closure and table via `pcall(function() return { fr:GetChildren() } end)` and `pcall(function() return { fr:GetRegions() } end)` and calls `T.Try` on `GetTop`/`GetBottom`/`GetStringHeight`, even when the scroll height and visible rows did not change.
- **Proposed fix (in `Wuber/Theme/Forms.lua`):**
  1. Replace per-frame `pcall(function() return { fr:GetChildren() } end)` with module-level vararg helpers so zero closures are allocated per node.
  2. Guard `SetContentHeight` so `Resnap()` is deferred/coalesced or skipped when `h == lastH` and no row geometry changed.
  ```lua
  -- Module-level helpers (zero per-call closure allocation)
  local function packKids(fr) return { fr:GetChildren() } end
  local function packRegs(fr) return { fr:GetRegions() } end

  -- In T.Scroll's SetContentHeight:
  function s.SetContentHeight(self, h, forceSnap)
      h = math.max(1, tonumber(h) or 1)
      local sameH = self._lastContentH == h
      self._lastContentH = h
      if not sameH then c:SetHeight(h) end
      local view = fullH()
      if view <= 0 then view = tonumber(Try(self, "GetHeight")) or h end
      if rows then
          if forceSnap or not sameH or self._lastViewH ~= view then
              self._lastViewH = view
              self:Resnap()
          end
          return
      end
      self.max = math.max(0, h - view)
      if self.target > self.max then self:ScrollTo(self.max, true) end
      pcall(fd.Update, fd)
  end
  ```

---

### 2. `Wuber/Theme/Tokens.lua:958-1066`, `:532`, `:914`, `:1112-1124` — Unconditional `T.Fit` on `SetWidth` and `W.After(0)` hover-check storm

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt`
  - `lua5.1 tools/profile-tests.lua --screens --deep`
- **Numbers:**
  - `prof_06`, `prof_08`, `prof_12`-`prof_17`, `prof_20`-`prof_21`, `prof_23`, `prof_25`, `prof_27`-`prof_31`, `prof_40`: **1,858.0 ms/min (~14.9% of total CPU)** spent inside `T.Fit` (`:958`) -> `roomOf` (`:532`) and `realFit` (`:914`), called from `UI/Driver/Build.lua:1412, 312, 1482`, `UI/Driver/Draw.lua:1687, 252`, `UI/Driver/Rows.lua:1136, 595`, and `Theme/Widgets.lua:318`.
  - `timer_06`: `Theme/Tokens.lua:1061 | C_Timer.After | calls/min=557.1 | cpu_ms/min=12.0` (`556.1/min` in `--own`).
  - `timer_08`: `Theme/Tokens.lua:281 | C_Timer.After | calls/min=2.9 | ms/call=2.741 | cpu_ms/min=8.0` (`20.9 ms/min` in `--own`).
  - 15-min API counts: **50,316 `SetWidth`**, **174,780 `SetText`**, **160,432 `IsTruncated`**, **114,739 `GetNumPoints`**, **83,100 `SetFont`**, **64,200 `GetPoint`**.
  - `profile-tests.lua --screens --deep` (`open1`): `Tokens.lua:170 (drawn)` 97,495 calls, `:58 (Snap)` 91,755 calls, `:158 (fontSize)` 90,888 calls, `:488 (measureAt)` 71,660 calls, `:146 (Try)` 64,315 calls.
- **Root cause:**
  1. `fs.SetWidth` (`Tokens.lua:1120-1124`) calls `setWidth(self, w)` and `T.Fit(self)` unconditionally even when `tonumber(w) == self.wuberRoom`.
  2. `fs.SetText` (`:1112-1119`) calls `setText(self, text)` before checking `t ~= self.wuberText`.
  3. `T.Fit` (`:1061`) schedules a new closure via `W.After(0, function() ... end)` on every redraw for any truncated single-line label, creating 557 timers/min.
- **Proposed fix (in `Wuber/Theme/Tokens.lua`):**
  ```lua
  -- In T.Text wrapper (Tokens.lua:1112-1124):
  fs.SetText = function(self, text)
      local t = text ~= nil and tostring(text) or ""
      if t == self.wuberText then return end
      setText(self, text)
      self.wuberText = t
      T.Fit(self)
  end
  fs.SetWidth = function(self, w)
      local nw = tonumber(w)
      if nw and self.wuberRoom == nw then return end
      setWidth(self, w)
      self.wuberRoom = nw
      T.Fit(self)
  end

  -- Replace per-label W.After(0, ...) at Tokens.lua:1061 with one shared batch queue:
  local wholeQueue, wholePending = {}, false
  local function flushWhole()
      wholePending = false
      local q = wholeQueue
      wholeQueue = {}
      for fs in pairs(q) do
          fs.wuberWholeAsk = nil
          if not fs.wuberWhole and T.CutOneLine(fs) then T.WholeOnHover(fs) end
      end
  end
  -- Inside T.Fit:
  if not fs.wuberWhole and not fs.wuberWholeAsk and not wrap and lines < 2 and T.WholeOnHover
      and room and text ~= "" and T.MeasureText(text, px, weight) > room then
      fs.wuberWholeAsk = true
      wholeQueue[fs] = true
      if not wholePending then
          wholePending = true
          W.After(0, flushWhole)
      end
  end
  ```

---

### 3. `Wuber/Drive/Places.lua:225-263`, `:346-364`, `:523-625` — Chat-line fuzzy place scan & uncached `DR.DestNames()`

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
- **Numbers:**
  - `chatfn_01`: `Drive/Places.lua:225` (`farApart`) — **40.5% of chat-line addon instructions (32,790 instructions/line)**
  - `chatfn_02`: `Drive/Places.lua:553` (`scan`) — **27.3% of chat-line addon instructions (22,070 instructions/line)**
  - `chatfn_04`: `Drive/Places.lua:239` (`distance`) — **3.9% (3,182 instructions/line)**
  - `chatfn_07`: `Drive/Places.lua:546` (`DR.Mentions`) — **1.2% (973 instructions/line)**
  - `chat_line_cpu_ms`: **3.250 ms/line**, `chat_line_kb`: **592.93 KB/line** (at 200 Trade lines/min)
  - `prof_04` (`780.5 ms/min`, 6.3%), `prof_07` (`338.0 ms/min`, 2.7%, 570 KB/min own), `prof_10` (`156.2 ms/min`, 1.3%, 293 KB/min own), `prof_11` (`144.1 ms/min`, 1.2%, 277 KB/min own), `prof_35` (`38.2 ms/min`), `prof_36` (`37.1 ms/min`), `prof_38` (`Drive/Places.lua:141 < 150 < 348 < 346`: `34.1 ms/min`, **741 KB/min addon-owned**).
  - **Combined: 1,528.2 ms/min (~12.3% of total CPU)** and **2,278 KB/min addon-owned garbage**, plus **#1 load memory (`loadkb_01=Drive/Places.lua | 1,269 KB`)**.
- **Root cause:**
  1. `DR.Mentions` (`:553-625`) iterates all `PLACES` aliases against all words of every Trade chat line. At `:605`, multi-word aliases call `nearWord(words[i])` without first checking whether `#words[i]` is within `limit` of `#joined`.
  2. `nearWord` (`:523-545`) linearly scans all of `SINGLES` for every unseen Trade word and drops the entire 4,000-entry cache at once (`:543`).
  3. `DR.DestNames()` (`:346-364`) allocates fresh `out`/`seen` tables and runs 6-pass `DR.Norm` regexes on every alias of the current destination on every chat line (`741 KB/min` addon-owned garbage).
- **Proposed fix (in `Wuber/Drive/Places.lua`):**
  ```lua
  -- 1) Bucket SINGLES by length in singlesNow() so nearWord only visits [lw-2 .. lw+2]:
  -- SINGLES_BY_LEN[ln] = { { n, limit, spelt }, ... }
  local function nearWord(word)
      local near = WORD_NEAR[word]
      if near then return near end
      local lw = #word
      if lw < 4 then return NO_NEAR end
      near = nil
      for len = lw - 2, lw + 2 do
          local bucket = SINGLES_BY_LEN[len]
          if bucket then
              for i = 1, #bucket do
                  local s = bucket[i]
                  local limit = s[2]
                  if lw - len <= limit and len - lw <= limit then
                      local d = distance(word, s[3], limit)
                      if d <= limit then
                          near = near or {}
                          near[s[1]] = d
                      end
                  end
              end
          end
      end
      near = near or NO_NEAR
      WORD_NEAR[word] = near
      WORD_NEAR_N = WORD_NEAR_N + 1
      if WORD_NEAR_N >= 4000 then WORD_NEAR, WORD_NEAR_N = {}, 0 end
      return near
  end

  -- 2) Guard multi-word single-token check at Places.lua:605 with length check:
  local lj = #joined
  if not hit and nw > 1 and limit > 0 and #words[i] >= 4
      and #words[i] - lj <= limit and lj - #words[i] <= limit then ... end

  -- 3) Cache DR.DestNames() keyed by (dest, destWords):
  local destCacheKey, destCacheOut
  function DR.DestNames()
      local dest = DR.Dest and DR.Dest() or ""
      local words = DR.char and DR.char().destWords or ""
      local key = tostring(dest) .. "\0" .. tostring(words)
      if destCacheKey == key and destCacheOut then return destCacheOut end
      -- ... existing build ...
      destCacheKey, destCacheOut = key, out
      return out
  end
  ```

---

### 4. `Wuber/UI/Driver/Earnings.lua:651-730` & `:828` — `sliceLift` / `sliceTopPad` 165.9 MB first-open spike & polling `cueTick`

- **Measured by:**
  - `lua5.1 tools/profile-tests.lua --screens --deep`
- **Numbers:**
  - `earn1` (Drive console -> Earnings, first time): **360.0 ms + 364.0 ms settle = 724.0 ms**, **165,912 KB (165.9 MB)** allocated, 252 frames, 51 fontstrings, 512 textures, 1,248 `SetPoint`, 276 `SetText`, 749 `SetSize`, 147 string measures.
  - `earn2` (second open, stamp cached): 6.0 ms + 12.0 ms settle, 580 KB — proving the spike is almost entirely the uncached `sliceLift`/`sliceTopPad` walk on `earn1` + settle.
  - `earn1` `--deep`: 22,238 `Base.lua:684 (secret)`, 16,589 `Base.lua:701 (Num)`, 2,668 `Theme/Tokens.lua:146 (Try)`.
- **Root cause:** On `earn1`, `applyStrip` (`:696-730`) runs `sliceLift` (`:651`) and `sliceTopPad` (`:674`), each walking the entire content hierarchy (including all 168 heatmap cell buttons and 24 chart bar frames) up to 4 times via `{ f:GetRegions() }` and `{ f:GetChildren() }` and querying `GetTop()`/`GetBottom()` on every FontString. Because `c:GetTop()` is `nil` before the first frame resolves, `s.liftStamp` is left `nil` (`:718`), so the full walk runs again during the 1 s settle. Meanwhile `s.cueTick` (`:828`) runs an `OnUpdate` loop polling `moreCue(s)` at 5 Hz whenever Earnings is open.
- **Proposed fix (in `Wuber/UI/Driver/Earnings.lua`):**
  1. Skip walking `sliceLift`/`sliceTopPad` when `N(c:GetTop()) == nil`, and iterate a flat list of known page text widgets (the ~20 top-level labels + heatmap hour labels) instead of recursing through all 168 heatmap cells.
  2. Call `moreCue(s)` from `s.scroll`'s scroll callback and `s.update()` instead of a 5 Hz `OnUpdate` frame (`s.cueTick`).
  ```lua
  -- In applyStrip (Earnings.lua:702):
  if need then
      if not N(c:GetTop()) then
          -- Layout not resolved yet: defer once instead of walking twice
          if not s.liftDeferred then
              s.liftDeferred = true
              W.After(0, function() s.liftDeferred = nil if s.frame:IsShown() then s.update() end end)
          end
          return 0
      end
      -- ... existing stamp check; walk s.textRefs instead of all 168 heatmap cell children ...
  end
  ```

---

### 5. `Wuber/Drive/Core.lua:427-434` & `:1459` — Aggressive 0.05 s `DR.Changed()` coalescer & 1 s `DR.Tick`

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt`
- **Numbers:**
  - `timer_01`: `Drive/Core.lua:430 | C_Timer.After | calls/min=90.2 | ms/call=1.632 | cpu_ms/min=147.3` (`120.3 ms/min` in `--own`)
  - `timer_04`: `Drive/Core.lua:1459 | C_Timer.NewTicker | calls/min=124.2 | ms/call=0.391 | cpu_ms/min=48.6` (`46.1 ms/min` in `--own`)
  - **Combined: 195.9 ms/min** (plus downstream console redraws: `prof_22` `67.6 ms/min`, `3,970 KB/min`).
- **Root cause:** Any passive chat lead or minor state tick calls `DR.Changed()`, which fires `"DRIVE"` after 0.05 s (90+ times/min during busy Trade chat). Every `"DRIVE"` event triggers a full `UI/Driver/Console.lua` redraw even when no rider in the active queue changed state.
- **Proposed fix (in `Wuber/Drive/Core.lua`):**
  ```lua
  local dirty, dirtyFast = false, false
  function DR.Changed(kind)
      local urgent = (kind ~= "lead" and kind ~= "tick")
      if dirty and (dirtyFast or not urgent) then return end
      dirty = true
      if urgent then dirtyFast = true end
      W.After(urgent and 0.05 or 0.25, function()
          if not dirty then return end
          dirty, dirtyFast = false, false
          W.Fire("DRIVE")
      end)
  end
  ```

---

### 6. `Wuber/Drive/Button.lua:1357`, `:674`, `:272` — High-frequency big-button placement ticker (497 calls/min)

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt`
- **Numbers:**
  - `timer_02`: `Drive/Button.lua:1357 | C_Timer.NewTicker | calls/min=497.3 | ms/call=0.257 | cpu_ms/min=128.0` (`503.1/min`, `85.4 ms/min` in `--own`)
  - `prof_26`: `Drive/Button.lua:272 < Drive/Button.lua:674 < Drive/Button.lua:1357` — **56.3 ms/min (0.5% CPU)**, **3,418 KB/min** churn.
- **Root cause:** `W.Every(0.25, ...)` (`:1357`) calls `B.Place()` (`:674`) -> `placeDocked` (`:272`) on every tick whenever the button is docked, querying 8 geometry/scale/strata methods, allocating a formatted `sig` string (`:293`), and unconditionally running `skin(b, state.dockedNow)` (`:698`) and `wanted()` (`:699`, iterating `DR.customers`).
- **Proposed fix (in `Wuber/Drive/Button.lua`):**
  1. Compare raw numeric geometry fields before formatting `sig`, and skip `skin()` when `state.dockedNow` did not change.
  2. Drive docked repositioning from `OnSizeChanged`/drag/scroll hooks and slow the fallback poll at `:1357` from `0.25` to `1.0` s when stationary.
  ```lua
  -- In placeDocked (Button.lua:293): compare numbers before allocating a formatted string
  local p = state.dockGeom
  if p and p[1] == l and p[2] == bt and p[3] == w and p[4] == h
      and p[5] == s and p[6] == strata and p[7] == level then
      return true
  end
  state.dockGeom = { l, bt, w, h, s, strata, level }
  ```

---

### 7. `Wuber/Theme/Forms.lua:383`, `:366`, `:293` — Always-on `EdgeFade` `OnUpdate` across 6+ scroll frames

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt`
  - `lua5.1 tools/profile-tests.lua --screens --deep`
- **Numbers:**
  - `prof_24` (`Theme/Forms.lua:293 < 366 < 383`): **60.7 ms/min (0.5% CPU)**, 3,974 KB/min
  - `prof_34` (`Theme/Forms.lua:293 < 366 < 580`): **40.2 ms/min (0.3% CPU)**, 2,529 KB/min
  - `prof_37` (`Theme/Forms.lua:293 < 366 < 624`): **36.8 ms/min (0.3% CPU)**, 2,513 KB/min
  - **Combined: 137.7 ms/min (1.1% CPU)**, **9,016 KB/min** churn; **6 `Theme/Forms.lua:383` `OnUpdate` scripts** registered (`onupdate_04/07/09/10/12/14/20`, 1 visible running at 60 fps: `0.60 ms/s` in `--own`), plus 2 at `Theme/Forms.lua:723`. Also reported on `idle_open` in `profile-tests.lua --screens`.
- **Root cause:** `holder:SetScript("OnUpdate", ...)` (`Forms.lua:383`) stays attached forever, running `fd.Follow` at 60 Hz and `fd.Update` at 5 Hz even when the scroll frame is idle and `offset == target`.
- **Proposed fix (in `Wuber/Theme/Forms.lua`):**
  ```lua
  -- Attach OnUpdate only while scrolling (offset ~= target or thumb drag); detach when settled
  local function onEdgeUpdate(_, elapsed)
      if fd.thumb then pcall(fd.Follow, fd) end
      fd.wait = fd.wait - (tonumber(elapsed) or 0)
      if fd.wait <= 0 then
          fd.wait = 0.2
          pcall(fd.Update, fd)
          if not fd.dragging and math.abs((fd.fOff or 0) - (fd.lastOff or 0)) < 0.1 then
              holder:SetScript("OnUpdate", nil)
          end
          fd.lastOff = fd.fOff
      end
  end
  function fd.Wake()
      fd.wait = 0
      holder:SetScript("OnUpdate", onEdgeUpdate)
  end
  ```

---

### 8. `Wuber/UI/Driver/Draw.lua:1046, 1687`, `UI/Driver/Build.lua:1412, 312, 1482`, `UI/Driver/Rows.lua:595, 694, 1136`, `UI/Driver/Console.lua:866` — Uncached driver console redraws (2.2 MB per `drive_refresh`)

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/profile-tests.lua --screens --deep`
- **Numbers:**
  - `profile-tests.lua --screens`: `drive_refresh` (`D.RefreshNow()`) allocates **2,196 KB** with **0 new widgets**; `drive2` allocates **2,689 KB** with **0 new widgets**.
  - `perf-driver-funcs.txt`:
    - `UI/Driver/Build.lua:1412, 312, 1482` (`prof_06, 08, 13, 15, 25, 31`): **1,037.0 ms/min** (via `T.Fit`)
    - `UI/Driver/Draw.lua:1046, 1687, 252` (`prof_14, 22, 27, 28`): **262.6 ms/min**
    - `UI/Driver/Rows.lua:595, 694, 1136` (`prof_30, 32, 40`): **120.4 ms/min**, **243 KB/min addon-owned**
    - `timer_05`: `UI/Driver/Console.lua:866` (`124.2 calls/min`, **17.4 ms/min**)
    - `onupdate_02, 05, 22`: 3 visible `UI/Driver/State.lua:108` `OnUpdate` scripts (`1.20 ms/s` at 60 fps in `--own`).
- **Root cause:** `D.PaintOpenHeader` (`Draw.lua:1687`), `drawFirstShift` (`Build.lua:1412`), `drawQueue` (`Draw.lua:1046`), and `layRow` (`Rows.lua:595`) unconditionally re-run `T.SetFont`, `D.WrapLines`, `ClearAllPoints`/`SetPoint`, `SetWidth`, and explicit `T.Fit(...)` on every refresh even when row text and card width have not changed.
- **Proposed fix (in `Wuber/UI/Driver/Rows.lua` & `Draw.lua`):**
  ```lua
  -- In Rows.lua:595 (layRow): skip layout pass when row text & width are unchanged
  local function layRow(r)
      local wdt = N(r:GetWidth()) or 300
      local sig = table.concat({
          tostring(r.name.wuberText or ""),
          tostring(r.what.wuberText or ""),
          tostring(r.right.wuberText or ""),
          tostring(math.floor(wdt + 0.5)),
          tostring(r.chipSig or ""),
      }, "\0")
      if r._laySig == sig then return end
      r._laySig = sig
      -- ... existing layout ...
  end
  ```

---

### 9. `Wuber/Drive/Log.lua:347, 805-835`, `Wuber/UI/Driver/State.lua:214-229`, & `Wuber/Drive/Careful.lua:485-488` — Linear `DR.LogTotals` rescan + fast-growing `W.db` tables

- **Measured by:**
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 15 --own --out tests/out/perf-driver-own.txt`
- **Numbers:**
  - `grows_01`: `W.db.drive.log.asks | entries login=0 end=667` (in 20 min; `0 -> 500` in 15 min — ~2,000 entries/hour)
  - `grows_02`: `W.db.drive.oops.unsure | entries login=0 end=200`
  - `module_03`: `W.db | login_kb=21 | end_kb=114 | growth_kb=93` (+279 KB/hr SavedVariables growth)
  - `prof_39`: `Drive/Log.lua:805 < UI/Driver/State.lua:88 < UI/Driver/State.lua:223 < UI/Driver/Draw.lua:136` — **30.5 ms/min (0.2% CPU)**, **133 KB/min addon-owned**
  - `calls_date`: **365,658** calls in 15 min (~24,377/min), driven by repeated `date("*t", t)` / `hourKey` formatting during log scans and `TodayStart()` (`UI/Driver/State.lua:217`).
- **Root cause:** `DR.LogTotals(since, scope)` (`Log.lua:805`) is called on every console redraw via `D.Today()` (`State.lua:223`), linearly regex-parsing every string in `l.asks` (`:match("^(%d+),(%a+),")`) and `gmatch`-splitting every ride string into a fresh `parts = {}` table (`:790-792`), even when no new ride or ask was logged. `TodayStart()` (`State.lua:214`) calls `date("*t", t)` on every redraw.
- **Proposed fix (in `Wuber/Drive/Log.lua` & `Wuber/UI/Driver/State.lua`):**
  ```lua
  -- In Drive/Log.lua: bump logVer on write and memoize DR.LogTotals
  local logVer, totalsCache = 0, {}
  local function bumpLog()
      logVer = logVer + 1
      totalsCache = {}
  end
  -- Call bumpLog() in LogRide, LogAsk, LogOpen, etc.
  function DR.LogTotals(since, scope)
      local key = tostring(since or 0) .. ":" .. tostring(scope or "me")
      local cached = totalsCache[key]
      if cached then return cached end
      -- ... existing computation ...
      totalsCache[key] = t
      return t
  end

  -- In UI/Driver/State.lua:214: cache TodayStart() until midnight
  local cachedDayStart, cachedDayEnd = nil, 0
  local function TodayStart()
      local t = N(call(time))
      if not t then return nil end
      if cachedDayStart and t < cachedDayEnd then return cachedDayStart end
      local ok, d = pcall(date, "*t", t)
      local start = (ok and type(d) == "table")
          and (t - ((N(d.hour) or 0) * 3600 + (N(d.min) or 0) * 60 + (N(d.sec) or 0)))
          or (t - (t % 86400))
      cachedDayStart, cachedDayEnd = start, start + 86400
      return start
  end
  ```

---

### 10. `Wuber/UI/Driver/Messages.lua:111-160` (`msgs1` 10.2 MB spike) & `Wuber/UI/Eats/*` (`Console.lua:254-303`, `Tracker.lua:77-88`, idle Eats tickers)

- **Measured by:**
  - `lua5.1 tools/profile-tests.lua --screens --deep`
  - `lua5.1 tools/perf-audit.lua --role driver --minutes 20 --funcs --out tests/out/perf-driver-funcs.txt`
- **Numbers:**
  - `msgs1` (Drive console -> Messages, first time): **47.0 ms + 22.0 ms settle = 69.0 ms**, **10,179 KB** allocated, 45 frames, 62 fontstrings, 264 textures, 648 `SetPoint`, 286 `SetText`, 429 `SetSize`, 168 string measures, 2,850 `Theme/Tokens.lua:146 (Try)` calls.
  - `Wuber/UI/Eats/*`: `W.Eats` holds **18 KB retained / 0 KB growth** during a Warlock driver evening (`module_08`), and `UI/Eats/Card.lua:63` lazily defers `buildOn` until shown. However, two Eats tickers (`Eats/Mage.lua:263` and `Eats/Track.lua:348`) run **124.2 calls/min each** (`1.6 ms/min` combined) even for a non-Mage Warlock driver with no Eats order, and `UI/Eats/Console.lua:328` (`Eats.RefreshConsole`) redraws every created console unconditionally on any `EATS` or `SETTINGS` event (even while hidden), re-running `ClearAllPoints`/`SetPoint`/`SetPara` on every line (`Console.lua:254-303`, `Tracker.lua:77-88`).
- **Proposed fix (in `Wuber/UI/Driver/Messages.lua` & `Wuber/UI/Eats/Console.lua`):**
  ```lua
  -- In UI/Eats/Console.lua:328: skip hidden consoles and mark dirty until OnShow
  function Eats.RefreshConsole()
      for _, con in ipairs(consoles) do
          if con:IsVisible() then
              con._dirty = nil
              redraw(con)
          else
              con._dirty = true
          end
      end
      syncSecure()
  end

  -- In UI/Driver/Messages.lua: defer preview expansion (textOf/sample) until a row is opened
  -- rather than computing all 17 template previews synchronously during msgs1 build.
  ```

---

## Summary Priority Order

| Priority | Area | Key File(s) | Measured Cost | Expected Win |
|---|---|---|---|---|
| 1 | Scroll row-snap walk | `Wuber/Theme/Forms.lua:401-485, 669` | 32.5% CPU (4,045 ms/min), 2,654 KB/min own | Cuts ~1/3 of busy-evening CPU & 239k `GetChildren`/`GetRegions` calls |
| 2 | Label refit & hover timers | `Wuber/Theme/Tokens.lua:958-1066, 1112-1124` | 14.9% CPU (1,858 ms/min), 557 timers/min | Eliminates redundant `SetWidth` refits and 557 `C_Timer.After(0)`/min |
| 3 | Chat place matching | `Wuber/Drive/Places.lua:225, 346, 523-625` | 12.3% CPU (1,528 ms/min), 71.7% chat instructions | Cuts Trade-chat CPU & 741 KB/min `DestNames` churn |
| 4 | Earnings first-open walk | `Wuber/UI/Driver/Earnings.lua:651-730, 828` | 165,912 KB & 724 ms on `earn1` | Eliminates 165 MB first-open hitch |
| 5 | Driver coalescer & redraws | `Wuber/Drive/Core.lua:430`, `UI/Driver/Rows.lua:595` | 195.9 ms/min timers, 2,196 KB/`drive_refresh` | Cuts redundant full-console redraws |
| 6 | Big-button dock poll | `Wuber/Drive/Button.lua:272, 674, 1357` | 497 calls/min, 128.0 ms/min | Cuts 4x/sec geometry & string formatting churn |
| 7 | Scroll `EdgeFade` `OnUpdate` | `Wuber/Theme/Forms.lua:383` | 137.7 ms/min, 6 always-on `OnUpdate` scripts | Zero idle scroll `OnUpdate` cost |
| 8 | Log totals & `W.db` growth | `Wuber/Drive/Log.lua:347, 805`, `UI/Driver/State.lua:214` | +93 KB/20 min, 365k `date()` calls | Eliminates O(N) ask-log regex scan per redraw |
| 9 | Messages & Eats redraws | `Wuber/UI/Driver/Messages.lua:111`, `Wuber/UI/Eats/Console.lua:328` | 10,179 KB on `msgs1`, hidden Eats redraws | Faster Messages open; zero hidden Eats work |
