# Driver evening performance audit (2.7.0), findings that still hold

A report-only audit of a busy Warlock driver evening (Drive, Driver UI, Eats UI, Theme), first written against an earlier main with the fake game's timing and memory tools (`tools/perf-audit.lua --role driver --minutes 20 --funcs`, `--own`, and `tools/profile-tests.lua --screens --deep`). This copy keeps only what was checked against the code of main on 15 Dec 2026 and still looks the way the audit describes. **The numbers are the original run's, from an older main, and were not re-measured**: treat them as a lead and measure again before changing code. Nothing here changes behaviour by itself.

Dropped because main has moved on:

- Scroll row-snap walk (`Wuber/Theme/Forms.lua`, old hot spot 1): the snap geometry is cached and the idle edge-fade script detaches since the audit. Re-measure before touching it.
- Label refit and hover timers (`Wuber/Theme/Tokens.lua`, old hot spot 2): being done in its own change.
- Chat place matching (`Wuber/Drive/Places.lua`, old hot spot 3): `DR.DestNames()` is cached by destination and words, and two chat-cost changes since cut the garbage and time per line. `nearWord` still loops over every single-word alias for each unseen word (cached per word, 4,000 entries); bucketing the aliases by length is the only part left, and only if a fresh measurement still shows it.

## Still true on main

### A. `DR.Changed()` redraws the driver console 90+ times a minute (`Wuber/Drive/Core.lua`, about line 427)

`DR.Changed()` fires "DRIVE" 0.05 s after any call, and any passive chat lead or tick calls it. Every "DRIVE" redraws the driver console, whether or not a rider in the queue changed.

- Original numbers: 90.2 calls/min at 1.6 ms (about 147 ms/min), plus the 1 s `DR.Tick` (about 49 ms/min) and the console redraws it causes (about 68 ms/min, 4 MB/min of garbage).
- Idea: pass a kind to `DR.Changed` and let the quiet kinds ("lead", "tick") wait 0.25 s while a state change still goes at 0.05 s.
- Check before doing it: nothing a player sees may get slower for the urgent kinds (a ride state, a payment).

### B. The docked big button is placed four times a second (`Wuber/Drive/Button.lua`, `W.Every(0.25, ...)` near line 1357)

`B.Place()` runs on every tick while docked and formats a signature string each time (`placeDocked`, near line 293), then runs `skin()` and `wanted()`.

- Original numbers: about 497 calls/min, 128 ms/min, 3.4 MB/min of garbage.
- Idea: compare the raw numbers before formatting the signature, skip `skin()` when the docked state did not change, and poll every second while nothing moves.
- Check before doing it: the button must still follow the window while it is dragged, scrolled or folded (the existing tests for the docked button).

### C. `DR.LogTotals` and today's start are recomputed on every console redraw (`Wuber/Drive/Log.lua`, `Wuber/UI/Driver/State.lua`)

`D.Today()` calls `DR.LogTotals(since, "me")`, which parses every line of the asks log and every ride string each time, and `TodayStart()` calls `date("*t", t)` each time.

- Original numbers: about 30 ms/min and 133 KB/min of garbage; about 365,000 `date` calls in 15 minutes.
- Idea: a version counter bumped by each log write and a small cache keyed by (since, scope); cache the start of the day until midnight.
- Check before doing it: every writer to the log must bump the counter, and a day change while the window is open must still roll over.

### D. Earnings first-open cost (`Wuber/UI/Driver/Earnings.lua`, `sliceLift`, `sliceTopPad`, `cueTick`)

The page walks every frame and text under its content, including the 168 heatmap cells, up to four times in each of two helpers, and it asks again while the page has no top yet. A 5 Hz `OnUpdate` also polls the "Scroll for more" cue whenever the page is open.

- Original numbers: first open 360 ms plus 364 ms settle and about 166 MB allocated; second open 6 ms and 0.6 MB.
- Idea: keep a list of the page's own texts (leave the heatmap cells out), wait once when the content has no top yet, and call the cue from the scroll's own update instead of a timer.
- Check before doing it: the page changed a lot on 14 and 15 Dec, so redo the work against today's code and prove with a test that the old code did the extra walk. The lift and the cue must give the same picture as now.

### E. Always-on edge-fade update on unmanaged scroll lists (`Wuber/Theme/Forms.lua`, `onEdgeUpdate`)

Managed lists now detach the script once nothing changes; other lists keep it running at 60 Hz for the thumb and 5 Hz for the fade. Original numbers: about 138 ms/min across lists. Worth a look only if a fresh profile still shows it.

### F. Hidden Eats consoles are redrawn on every EATS and SETTINGS event (`Wuber/UI/Eats/Console.lua`, `Eats.RefreshConsole`)

Every console ever made is redrawn, shown or not.

- Idea: skip consoles that are not visible and redraw them when they next show.
- **Warning:** `draw()` ends with `con:Show()`, so a redraw can bring a hidden console back. Skipping on "not visible" alone could leave a console hidden that the old code would have shown again (for example one hidden only by its own flag). It is only safe once it is shown that nothing relies on the redraw to show it. This is why the change was not carried over.

### G. Messages first open (`Wuber/UI/Driver/Messages.lua`)

First open of the Messages screen allocated about 10 MB (45 frames, 62 texts) in the original run. The idea was to build the previews only when a row is opened. Not checked against main; measure first.

## Priority

1. D (largest single hitch, but needs a redo on today's Earnings), 2. A, 3. C, 4. B, 5. the rest.
