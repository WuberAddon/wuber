-- Riders are looking (2.6.5 step 05b, 265-D17 + 12 Dec named-places addition):
-- For a Warlock online, not open, not in combat or an instance, when 2 or more riders asked in the last 10 minutes
-- (Net.BusyZones) or pinned a wish (Net.Bounty) at places where no driver is heard open:
--   1. Minimap button shows a 9px gold dot (wantedDot) and hover line naming up to 5 busiest places with counts
--      ("Drivers wanted: Everlook (2), Kargath (1). Nobody is open there.", then "and %d more"; count-only fallback
--      "Drivers wanted: 2 riders asked, nobody is open." when no place is named).
--   2. Drive tab shows a small gold mark.
--   3. Quiet toast naming up to 3 busiest places (then "and %d more"; count-only fallback
--      "2 riders are looking for a ride. Nobody is open.") with [Open up] (runs Open button's D.SetOnline(true) for a
--      set-up driver) or [See how] (opens Drive tab welcome card for a Warlock who never drove) and [Not now].
--      Caps saved with time() across /reload: at most once in 2 hours, twice a day; two "Not now" in a row silence the
--      toast for 7 days; never within 10 minutes of 05a's crew wish note (05a wins).
--   4. Settings > Driving switch "Tell me when riders are waiting" (on by default for Warlocks).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local LOCK = "Mia Warlock"
local DRV2 = "Zed Driver"
local C1, C2 = "Bea Helper", "Cal Helper"
local R1, R2, R3, R4, R5, R6, R7, R8 = "Dan Rider", "Eva Rider", "Fay Rider", "Gus Rider", "Hal Rider", "Ivy Rider", "Jay Rider", "Kay Rider"
local SPOT = "Undercity"

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

local function installToastCapture(client)
	local looking, crew = {}, {}
	local origToast = client.W.UI.Toast
	client.W.UI.Toast = function(text, kind, onClick, direct, button)
		local t = origToast(text, kind, onClick, direct, button)
		if t then
			local a1 = t.actions and t.actions[1] and t.actions[1]:IsShown() and t.actions[1].label:GetText() or nil
			local a2 = t.actions and t.actions[2] and t.actions[2]:IsShown() and t.actions[2].label:GetText() or nil
			if a1 == "Open my shift" then
				crew[#crew + 1] = { text = text, kind = kind, frame = t, a1 = a1 }
			elseif a1 == "Open up" or a1 == "See how" then
				looking[#looking + 1] = { text = text, kind = kind, frame = t, a1 = a1, a2 = a2 }
			end
		end
		return t
	end
	return looking, crew
end

local function makeWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local class = opts.class or "WARLOCK"
	local savedChars
	if opts.neverDrove then
		savedChars = {
			[key(LOCK)] = { captain = opts.captain or "", wizard = false, welcomed = false, crew = {} },
		}
	else
		local crew = opts.crew or {
			{ name = C1, role = "helper", app = false },
			{ name = C2, role = "helper", app = false },
		}
		savedChars = {
			[key(LOCK)] = { captain = opts.captain or "", wizard = true, crew = crew, mode = opts.mode or "sell" },
		}
	end
	local d = w:addClient(LOCK, {
		spot = SPOT,
		class = class,
		simple = opts.simple,
		crewRule = true,
		saved = { Wuber = { chars = savedChars } },
	})
	d.crewRule = true
	w:addBot(C1, { spot = SPOT, class = "MAGE" })
	w:addBot(C2, { spot = SPOT, class = "PRIEST" })
	w:addBot(DRV2, { spot = "Orgrimmar", class = "WARLOCK" })
	for _, r in ipairs({ R1, R2, R3, R4, R5, R6, R7, R8 }) do
		w:addBot(r, { spot = "Orgrimmar", class = "WARRIOR" })
	end
	T.settle(w)
	if opts.grouped then
		w:group({ LOCK, C1, C2 })
	end
	w:advance(2)
	local looking, crew = installToastCapture(d)
	return w, d, looking, crew
end

local function jumpClock(w, secs)
	w:advance(10)
	w.time = w.time + secs
	w.lastFrame = w.lastFrame + secs
	for _, t in ipairs(w.timers or {}) do
		if t.every then t.at = w.time + t.every end
	end
	w:advance(2)
end

local function askQ(w, riderName)
	w:inject(riderName, "Q~1", "CHANNEL")
end

local function askPlace(d, riderName, place)
	d.W.BusyZones.Heard(key(riderName), place)
end

local function pinWish(w, riderName, place, copper)
	w:inject(riderName, string.format("W~1~%s~%d~H~30", place, copper or 6000), "CHANNEL")
end

local function injectOpenDriver(w, name, dest, state)
	local f = { "D", "1", dest or "Orgrimmar", "1454", "500", "500", "5000", "Fast Rides", state or "open", "3", "4", "", "2.6.5", "", "0", "1", "", "1" }
	w:inject(name, table.concat(f, "~"), "CHANNEL")
end

local function minimapHoverLines(d)
	local mm = d.env.WuberMinimapButton
	ok(mm ~= nil, "WuberMinimapButton exists")
	H.state[mm].scripts.OnEnter(mm)
	local card = d.env.WuberTip
	local out = {}
	if card and card:IsShown() then
		for _, l in ipairs(card.lines or {}) do
			if l:IsShown() and l.words and l.words ~= "" then
				out[#out + 1] = l.words
			end
		end
	end
	H.state[mm].scripts.OnLeave(mm)
	return out
end

local function findHoverWanted(d)
	for _, line in ipairs(minimapHoverLines(d)) do
		if tostring(line):find("Drivers wanted:", 1, true) then return line end
	end
	return nil
end

local function driveTabButton(d)
	local ui = d.W.UI and d.W.UI.state
	for _, tab in ipairs((ui and ui.tabs) or {}) do
		if tab.name == "Drive" then return tab.button end
	end
	return nil
end

test("riders looking: 1 ask gives none; 2 Q asks give gold dot, hover line, Drive tab mark and 1 toast; 2h cap and 2/day cap hold toast while dot stays", function()
	local w, d, looking = makeWorld()
	local mm = d.env.WuberMinimapButton
	d.W.db.coach = true
	d.W.Char().frontDoor = true
	d.W.UI.Toggle(true)
	d.W.UI.EndSplash()
	w:advance(1)
	local dtab = driveTabButton(d)
	ok(dtab ~= nil, "Drive tab button exists")

	-- 1 ask: no nudge
	askQ(w, R1)
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "1 ask: no minimap gold dot")
	eq(findHoverWanted(d), nil, "1 ask: no Drivers wanted hover line")
	ok(not (dtab.mark and dtab.mark:IsShown()), "1 ask: no Drive tab mark")
	eq(#looking, 0, "1 ask: no toast")

	-- 2nd ask within 10 minutes, nobody open: gold dot, hover line, tab mark, and 1 toast
	askQ(w, R2)
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "2 asks: minimap gold dot shows")
	eq(findHoverWanted(d), "Drivers wanted: 2 riders asked, nobody is open.", "2 Q asks: count-only hover line")
	ok(dtab.mark and dtab.mark:IsShown(), "2 asks: Drive tab mark shows")
	eq(#looking, 1, "2 asks: one quiet toast")
	eq(looking[1].text, "2 riders are looking for a ride. Nobody is open.", "2 Q asks: count-only toast text")
	eq(looking[1].a1, "Open up", "set-up Warlock gets [Open up]")
	eq(looking[1].a2, "Not now", "second pill is [Not now]")

	-- Again within 2 hours (30 min later): no new toast, but dot, hover and tab mark stay
	jumpClock(w, 1800)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#looking, 1, "within 2 hours: no second toast")
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "within 2 hours: minimap gold dot stays")
	eq(findHoverWanted(d), "Drivers wanted: 2 riders asked, nobody is open.", "within 2 hours: hover line stays")
	ok(dtab.mark and dtab.mark:IsShown(), "within 2 hours: Drive tab mark stays")

	-- Past 2 hours (another 5500s -> 7300s > 7200s): 2nd toast of the day allowed
	jumpClock(w, 5500)
	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	eq(#looking, 2, "after 2 hours: second toast of the day fires")

	-- Past another 2 hours (still within 24h: 7300 + 7300 = 14600s < 86400s): capped at twice a day
	jumpClock(w, 7300)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#looking, 2, "third time in a day: capped at twice a day")
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "capped for toast: minimap dot still shows")

	-- Past 24 hours from the first toast: allowed again
	jumpClock(w, 72000)
	askQ(w, R5)
	askQ(w, R6)
	w:advance(1)
	eq(#looking, 3, "after 24 hours: toast allowed again")
	T.clean(w)
end)

test("riders looking (12 Dec places): BusyZones + Bounty merged busiest first, deduplicated per rider, open driver's place left out, and N more at 5 hover / 3 toast", function()
	local w, d, looking = makeWorld()
	local mm = d.env.WuberMinimapButton
	local oldMetrics = H.textMetrics
	H.textMetrics = dofile("tools/preview/textlayout.lua")
	local okM, errM = pcall(function()
		local freshToast = d.W.UI.Toast(
			"Drivers wanted: Feathermoon Stronghold (6), Light's Hope Chapel (5), Brackenwall Village (4) and 3 more. Nobody is open there.",
			"offer", function() end, true, { { label = "Open up", fn = function() end }, { label = "Not now", fn = function() end } })
		local freshBottom = freshToast.text:GetTop() - freshToast.text:GetStringHeight()
		local freshBtnTop = freshToast.actions[1]:GetTop()
		ok(freshBottom >= freshBtnTop, string.format("fresh 3-place multi-button toast text bottom (%.1f) clears [Open up] top (%.1f)", freshBottom, freshBtnTop))
		H.state[freshToast].scripts.OnClick(freshToast) -- direct-click: dismiss fresh proof toast
		w:advance(3)
	end)
	H.textMetrics = oldMetrics
	if not okM then error(errM, 0) end
	for i = #looking, 1, -1 do looking[i] = nil end

	-- Single rider R1 both sends Q and pins a wish for Everlook -> still 1 rider, no nudge!
	askQ(w, R1)
	pinWish(w, R1, "Everlook")
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "same single rider in BusyZones + Bounty counts once: no nudge")
	eq(#looking, 0, "same single rider: no toast")

	-- R2 also pins Everlook while switch is temporarily off, then R3 asks for Kargath (Everlook = 2, Kargath = 1) -> busiest first!
	d.W.db.ridersWaiting = false
	pinWish(w, R2, "Everlook")
	askPlace(d, R3, "Kargath")
	w:advance(1)
	d.W.db.ridersWaiting = true
	d.W.Fire("SETTINGS", "ridersWaiting")
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "Everlook (2) + Kargath (1): gold dot shows")
	eq(findHoverWanted(d), "Drivers wanted: Everlook (2), Kargath (1). Nobody is open there.", "hover lists busiest first with counts")
	eq(#looking, 1, "named-places toast fires")
	eq(looking[1].text, "Drivers wanted: Everlook (2), Kargath (1). Nobody is open there.", "toast lists busiest first with counts")

	-- An open driver opens at Everlook -> Everlook (2) is left out; only Kargath (1) remains (< 2) -> nudge hides!
	injectOpenDriver(w, DRV2, "Everlook", "open")
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "open driver at Everlook leaves only Kargath (1): dot hides")
	eq(findHoverWanted(d), nil, "open driver at Everlook leaves < 2 unserved: hover line hides")

	-- Add a 2nd rider for Kargath (now Kargath = 2 while DRV2 is open at Everlook) -> Kargath (2) shows, Everlook still left out!
	askPlace(d, R4, "Kargath")
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "Kargath reaches 2 unserved while Everlook is served: dot shows")
	eq(findHoverWanted(d), "Drivers wanted: Kargath (2). Nobody is open there.", "served Everlook is left out, unserved Kargath (2) named")

	-- DRV2 closes -> both Everlook (2) and Kargath (2) unserved again (alphabetical tiebreak: Everlook before Kargath)
	w:inject(DRV2, "X~1", "CHANNEL")
	w:advance(1)
	eq(findHoverWanted(d), "Drivers wanted: Everlook (2), Kargath (2). Nobody is open there.", "closed driver restores Everlook")

	-- Overflow cut: 6 unserved places -> hover shows top 5 + "and 1 more", toast (after 2h) shows top 3 + "and 3 more"
	jumpClock(w, 7300)
	d.W.BusyZones.Clear()
	d.W.bounties = {}
	d.W.db.ridersWaiting = false
	local six = {
		{ "Feathermoon Stronghold", { R1, R2, R3, R4, R5, R6 } },
		{ "Light's Hope Chapel", { "p1 a", "p2 a", "p3 a", "p4 a", "p5 a" } },
		{ "Brackenwall Village", { "p6 a", "p7 a", "p8 a", "p9 a" } },
		{ "Splintertree Post", { "p10 a", "p11 a", "p12 a" } },
		{ "Blackrock Mountain", { "p13 a", "p14 a" } },
		{ "Gadgetzan", { R7 } },
	}
	for _, entry in ipairs(six) do
		for _, who in ipairs(entry[2]) do
			d.W.BusyZones.Heard(key(who), entry[1])
		end
	end
	d.W.db.ridersWaiting = true
	d.W.Fire("SETTINGS", "ridersWaiting")
	w:advance(1)
	eq(findHoverWanted(d),
		"Drivers wanted: Feathermoon Stronghold (6), Light's Hope Chapel (5), Brackenwall Village (4), Splintertree Post (3), Blackrock Mountain (2) and 1 more. Nobody is open there.",
		"hover shows top 5 places and 'and 1 more'")
	eq(#looking, 2, "overflow toast fires after 2h")
	eq(looking[2].text,
		"Drivers wanted: Feathermoon Stronghold (6), Light's Hope Chapel (5), Brackenwall Village (4) and 3 more. Nobody is open there.",
		"toast shows top 3 places and 'and 3 more'")
	T.clean(w)
end)

test("riders looking: two 'Not now' clicks in a row silence toast for 7 days across /reload; [Open up] in between resets the streak", function()
	local w, d, looking = makeWorld({ grouped = true })

	-- 1st toast (via Q asks so 05a doesn't claim BOUNTY) -> click [Not now] (1 in a row)
	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	eq(#looking, 1, "1st toast shown")
	ok(looking[1].frame.actions and looking[1].frame.actions[2]:IsShown(), "[Not now] button visible")
	d:clickOn(looking[1].frame.actions[2])
	w:advance(1)

	-- 2h+ later: 2nd toast -> click [Open up] (breaks the "in a row" streak!), then close shift again
	jumpClock(w, 7300)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#looking, 2, "2nd toast shown")
	d:clickOn(looking[2].frame.actions[1])
	w:advance(1)
	eq(d.W.Drive.IsOpen(), true, "[Open up] opened the shift")
	d.W.Driver.SetOnline(false, nil, true)
	eq(d.W.Drive.IsOpen(), false, "closed shift again")

	-- Next day (25h later): 3rd toast -> click [Not now] (only 1 in a row because [Open up] reset it!)
	jumpClock(w, 90000)
	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	eq(#looking, 3, "3rd toast shown next day")
	d:clickOn(looking[3].frame.actions[2])
	w:advance(1)

	-- 2h+ later: 4th toast MUST still show (proves streak was reset!), and clicking [Not now] makes 2 in a row -> 7-day silence!
	jumpClock(w, 7300)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#looking, 4, "4th toast shown (single Not now did not silence)")
	d:clickOn(looking[4].frame.actions[2])
	w:advance(1)

	-- Advance 2 days + /reload: still within 7-day silence -> NO toast, though dot still shows!
	jumpClock(w, 2 * 86400)
	d = w:reload(d)
	d.crewRule = true
	w:advance(2)
	local lookingAfter, _ = installToastCapture(d)
	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	eq(#lookingAfter, 0, "two Not now in a row: silent after 2 days and /reload")
	ok(d.env.WuberMinimapButton.wantedDot and d.env.WuberMinimapButton.wantedDot:IsShown(), "dot still shows during 7-day toast silence")

	-- Advance past 7 days total (+5 days + 100s) -> silence lifts!
	jumpClock(w, 5 * 86400 + 100)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#lookingAfter, 1, "after 7 days: toast silence lifts")
	T.clean(w)
end)

test("riders looking: [Open up] calls D.SetOnline(true) like Open button (respecting combat); [See how] opens Drive welcome card for a Warlock who never drove", function()
	-- Part A: Set-up Warlock -> [Open up] calls D.SetOnline(true)
	local w, d, looking = makeWorld({ grouped = true })
	local D, DR = d.W.Driver, d.W.Drive
	if d.W.UI.WindowWide then d.W.UI.WindowWide(false) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(2)
	D.RefreshNow()

	local openCalls = {}
	local realSetOnline = D.SetOnline
	D.SetOnline = function(on, ...)
		openCalls[#openCalls + 1] = on
		return realSetOnline(on, ...)
	end
	local openBtn = D.ui and D.ui.console and D.ui.console.open
	ok(openBtn and openBtn:IsShown(), "console Open button is visible")
	d:clickOn(openBtn)
	eq(#openCalls, 1, "console Open button called D.SetOnline once")
	eq(openCalls[1], true, "console Open button passed true")
	realSetOnline(false, nil, true)
	d.W.UI.Toggle(false)
	w:advance(5) -- (the "Shift closed" note has its time: news does not push it off)

	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	eq(#looking, 1, "set-up Warlock gets toast")
	eq(looking[1].a1, "Open up", "button label is Open up")
	d:clickOn(looking[1].frame.actions[1])
	w:advance(1)
	eq(#openCalls, 2, "[Open up] called D.SetOnline(true) just like the Open button")
	eq(openCalls[2], true, "[Open up] passed true to D.SetOnline")
	eq(DR.IsOpen(), true, "shift is open")

	-- Combat guard on [Open up]
	realSetOnline(false, nil, true)
	jumpClock(w, 7300)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#looking, 2, "second toast out of combat")
	w:enterCombat(d)
	d:clickOn(looking[2].frame.actions[1])
	w:advance(1)
	eq(#openCalls, 2, "clicking [Open up] in combat does not call D.SetOnline")
	eq(DR.IsOpen(), false, "stays closed in combat")
	w:leaveCombat(d)
	T.clean(w)

	-- Part B: Warlock who never drove -> [See how] opens Drive tab welcome card
	local w2, d2, looking2 = makeWorld({ neverDrove = true, simple = true })
	eq(d2.W.UI.IsShown(), false, "window starts shut")
	askQ(w2, R1)
	askQ(w2, R2)
	w2:advance(1)
	eq(#looking2, 1, "never-drove Warlock gets toast")
	eq(looking2[1].a1, "See how", "never-drove Warlock gets [See how]")
	eq(looking2[1].a2, "Not now", "second button is [Not now]")
	d2:clickOn(looking2[1].frame.actions[1])
	w2:advance(1)
	eq(d2.W.UI.IsShown(), true, "[See how] opens Wuber window")
	eq(d2.W.UI.state.tab, "Drive", "[See how] selects Drive tab")
	eq(d2.W.Driver.Mode(), "welcome", "Drive tab is in welcome mode")
	ok(d2.W.Driver.ui and d2.W.Driver.ui.welcome and d2.W.Driver.ui.welcome:IsShown(), "[See how] shows the Drive welcome card")
	T.clean(w2)
end)

test("riders looking: Settings switch 'Tell me when riders are waiting' (default on) and all guards (open, combat, instance, non-Warlock, follower, pooled tip) tested both ways", function()
	local w, d, looking = makeWorld()
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	local mm = d.env.WuberMinimapButton

	-- Open Settings > Driving: switch is there and ON by default
	W.db.coach = true
	W.Char().frontDoor = true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	w:advance(1)
	W.UI.OpenSettings("driving")
	w:advance(1)
	local ctl = W.UI.settings and W.UI.settings.controls and W.UI.settings.controls.ridersWaiting
	ok(ctl ~= nil, "Settings > Driving has ridersWaiting switch")
	eq(ctl.on, true, "Tell me when riders are waiting is on by default")
	eq(ctl.row.label:GetText(), "Tell me when riders are waiting", "exact Settings label")

	-- Click the real switch OFF -> no dot, no hover line, no tab mark, no toast
	local function isUnder(child, ancestor)
		local p = child
		while p do
			if p == ancestor then return true end
			p = p.GetParent and p:GetParent() or nil
		end
		return false
	end
	local function clearTop(st, region)
		for _ = 1, 4 do
			local r = H.rect(region)
			local taker = r and d:frameAt(r.l + r.w / 2, r.b + r.h / 2)
			if taker == region or isUnder(taker, region) then return end
			st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (st.scrollTarget or 0) - 70))
			w:advance(0.3)
		end
	end
	d:scrollIntoView(ctl)
	w:advance(0.2)
	clearTop(W.UI.settings, ctl)
	d:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "switch toggled off")
	eq(W.db.ridersWaiting, false, "saved ridersWaiting = false")
	W.UI.CloseSettings(true)
	w:advance(0.5)

	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "switch off: no minimap gold dot")
	eq(findHoverWanted(d), nil, "switch off: no hover line")
	ok(not (driveTabButton(d).mark and driveTabButton(d).mark:IsShown()), "switch off: no Drive tab mark")
	eq(#looking, 0, "switch off: no toast")

	-- Click the switch back ON -> dot, hover line, tab mark, and toast appear!
	W.UI.OpenSettings("driving")
	w:advance(0.5)
	d:scrollIntoView(ctl)
	w:advance(0.2)
	clearTop(W.UI.settings, ctl)
	d:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "switch toggled back on")
	W.UI.CloseSettings(true)
	w:advance(0.5)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "switch on: minimap gold dot shows")
	eq(findHoverWanted(d), "Drivers wanted: 2 riders asked, nobody is open.", "switch on: hover line shows")
	ok(driveTabButton(d).mark and driveTabButton(d).mark:IsShown(), "switch on: Drive tab mark shows")
	eq(#looking, 1, "switch on: toast fires")

	-- Pooled toast dynamic tooltip check
	local t1 = looking[1].frame
	H.state[t1].scripts.OnEnter(t1)
	eq(d.env.WuberTip.lines[1].words, "Click to open your driver console.", "riders looking toast tip")
	H.state[t1].scripts.OnLeave(t1)
	w:advance(7)
	local tReuse = W.UI.Toast("Mia is online", "favonline", function() end)
	H.state[tReuse].scripts.OnEnter(tReuse)
	eq(d.env.WuberTip.lines[1].words, "Click to see this driver and book a ride.", "pooled toast keeps dynamic tooltip")
	H.state[tReuse].scripts.OnLeave(tReuse)

	-- Combat hides nudge; leaving combat restores it
	w:enterCombat(d)
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "in combat: dot hidden")
	eq(findHoverWanted(d), nil, "in combat: hover line hidden")
	w:leaveCombat(d)
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "out of combat: dot back")

	-- Instance hides nudge; leaving instance restores it
	d.env.IsInInstance = function() return true, "party" end
	W.UI.RefreshMinimap()
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "in instance: dot hidden")
	eq(findHoverWanted(d), nil, "in instance: hover line hidden")
	d.env.IsInInstance = function() return false, "none" end
	W.UI.RefreshMinimap()
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "outside instance: dot back")

	-- Driving open hides nudge; closing restores it
	w:group({ LOCK, C1, C2 })
	w:advance(2)
	eq(D.SetOnline(true), true, "open shift")
	W.UI.RefreshMinimap()
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "while open: dot hidden")
	eq(findHoverWanted(d), nil, "while open: hover line hidden")
	D.SetOnline(false, nil, true)
	W.UI.RefreshMinimap()
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "closed again: dot back")
	T.clean(w)

	-- Non-Warlock (Mage) and follower Warlock tested both ways
	local wMage, dMage, lookMage = makeWorld({ class = "MAGE" })
	askQ(wMage, R1)
	askQ(wMage, R2)
	wMage:advance(1)
	ok(not (dMage.env.WuberMinimapButton.wantedDot and dMage.env.WuberMinimapButton.wantedDot:IsShown()), "non-Warlock: no dot")
	eq(#lookMage, 0, "non-Warlock: no toast")
	T.clean(wMage)

	local wFol, dFol, lookFol = makeWorld({ captain = "Zed Driver" })
	askQ(wFol, R1)
	askQ(wFol, R2)
	wFol:advance(1)
	ok(not (dFol.env.WuberMinimapButton.wantedDot and dFol.env.WuberMinimapButton.wantedDot:IsShown()), "follower Warlock: no dot")
	eq(#lookFol, 0, "follower Warlock: no toast")
	dFol.W.Drive.char().captain = ""
	askQ(wFol, R3)
	wFol:advance(1)
	ok(dFol.env.WuberMinimapButton.wantedDot and dFol.env.WuberMinimapButton.wantedDot:IsShown(), "promoted to captain: dot shows")
	eq(#lookFol, 1, "promoted to captain: toast fires")
	T.clean(wFol)
end)

test("riders looking: 05a crew wish note and 05b toast never fire within 10 minutes of each other, and 05a wins when both match", function()
	-- Direction 1: Full-crew Warlock gets 2 Bounty wishes -> 05a crew note wins; 05b stays quiet for 10 min, then can fire
	local w, d, looking, crew = makeWorld({ grouped = true })
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#crew, 1, "05a crew wish note wins when full crew is grouped")
	eq(#looking, 0, "05b toast does not fire alongside 05a")

	-- 5 minutes later (< 10 min): Q asks arrive -> 05b still suppressed by 10-min gap
	jumpClock(w, 300)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	eq(#looking, 0, "5 minutes after 05a: 05b toast suppressed (< 10 min)")

	-- Past 10 minutes (> 600s): new Q ask -> 05b now allowed
	jumpClock(w, 310)
	askQ(w, R5)
	w:advance(1)
	eq(#looking, 1, "10+ minutes after 05a: 05b toast allowed")
	T.clean(w)

	-- Direction 2: Ungrouped Warlock gets 05b toast first; 5 min later crew groups and 2 wishes arrive -> 05a still fires on its own rule (05a wins!), and then suppresses 05b for 10 min
	local w2, d2, looking2, crew2 = makeWorld({ grouped = false })
	askQ(w2, R1)
	askQ(w2, R2)
	w2:advance(1)
	eq(#looking2, 1, "ungrouped Warlock gets 05b toast first")
	eq(#crew2, 0, "no 05a note while ungrouped")

	jumpClock(w2, 300)
	w2:group({ LOCK, C1, C2 })
	w2:advance(2)
	pinWish(w2, R3, "Everlook")
	pinWish(w2, R4, "Everlook")
	w2:advance(1)
	eq(#crew2, 1, "05a still fires on its own rule (the crew note wins)")
	-- Clear 05b's 2h cap so only 05a's 10-min gap holds 05b back, and verify 5 min vs 10+ min
	d2.W.db.drive.lookingToast.at = {}
	jumpClock(w2, 300)
	askQ(w2, R5)
	askQ(w2, R6)
	w2:advance(1)
	eq(#looking2, 1, "within 10 min of 05a: 05b suppressed")
	jumpClock(w2, 310)
	askQ(w2, R7)
	w2:advance(1)
	eq(#looking2, 2, "after 10 min from 05a: 05b allowed again")
	T.clean(w2)
end)

test("riders looking: turning off drive.watchBounty excludes already-received Bounty wishes while keeping BusyZones asks", function()
	local w, d, looking = makeWorld({ grouped = false })
	local W = d.W
	local mm = d.env.WuberMinimapButton
	W.db.coach = true
	W.Char().frontDoor = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	w:advance(1)

	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "watchBounty on: Bounty wishes light minimap gold dot")
	eq(findHoverWanted(d), "Drivers wanted: Gadgetzan (2). Nobody is open there.", "watchBounty on: hover names Gadgetzan (2)")
	ok(driveTabButton(d).mark and driveTabButton(d).mark:IsShown(), "watchBounty on: Drive tab mark shows")
	eq(#looking, 1, "watchBounty on: toast fires")

	-- Turn off Show what riders want: Net.Bounty.Demand() still holds the received wishes for 30 min,
	-- so ridersLooking() must ignore W.Bounty.Demand() when opts().watchBounty == false.
	W.db.drive.lookingToast.at = {}
	W.db.drive.opts.watchBounty = false
	W.Fire("SETTINGS", "drive.watchBounty")
	w:advance(0.5)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "watchBounty off: minimap dot hidden")
	eq(findHoverWanted(d), nil, "watchBounty off: hover line hidden")
	ok(not (driveTabButton(d).mark and driveTabButton(d).mark:IsShown()), "watchBounty off: Drive tab mark hidden")

	pinWish(w, R3, "Gadgetzan")
	w:advance(1)
	eq(#looking, 1, "watchBounty off: new Bounty wish does not fire 05b toast")

	-- BusyZones asks still count while watchBounty is off (and do not merge the suppressed Gadgetzan wishes)
	askPlace(d, R4, "Everlook")
	askPlace(d, R5, "Everlook")
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "watchBounty off: BusyZones asks still light dot")
	eq(findHoverWanted(d), "Drivers wanted: Everlook (2). Nobody is open there.", "watchBounty off: hover names only BusyZones asks")
	eq(#looking, 2, "watchBounty off: BusyZones asks still fire toast")

	-- Clear BusyZones and turn watchBounty back on: Bounty wishes count again
	W.BusyZones.Clear()
	W.Fire("BUSYZONES")
	w:advance(0.5)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "BusyZones cleared with watchBounty off: dot hidden")
	W.db.drive.opts.watchBounty = true
	W.Fire("SETTINGS", "drive.watchBounty")
	w:advance(0.5)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "watchBounty back on: Bounty wishes light dot again")
	eq(findHoverWanted(d), "Drivers wanted: Gadgetzan (2). Nobody is open there.", "watchBounty back on: earlier Gadgetzan (2) wishes restored")
	T.clean(w)
end)

test("riders looking: recycled multi-button toast clears explicit t.text width for 1-button and 0-button toasts", function()
	local w, d = makeWorld({ grouped = false })
	local W = d.W

	local t2 = W.UI.Toast("Drivers wanted: Everlook (2). Nobody is open there.", "offer", nil, true, {
		{ label = "Open up", fn = function() end },
		{ label = "Not now", fn = function() end },
	})
	ok(t2 ~= nil, "2-button toast shown")
	eq(H.state[t2.text].w, (t2.w or 320) - 69, "2-button toast sets explicit text width")
	w:advance(10)

	local t1 = W.UI.Toast("2 riders want Gadgetzan", "ask", nil, true, { label = "Open my shift", fn = function() end })
	eq(t1, t2, "1-button toast recycles pooled toast frame")
	local words, button = H.rect(t1.text), H.rect(t1.action)
	ok(words.l + words.w <= button.l and H.state[t1.text].w < (t1.w or 320) - 69, "1-button recycled toast: the words' width ends at the button")
	w:advance(10)

	local t2b = W.UI.Toast("Drivers wanted: Kargath (2). Nobody is open there.", "offer", nil, true, {
		{ label = "See how", fn = function() end },
		{ label = "Not now", fn = function() end },
	})
	eq(t2b, t1, "2-button toast recycles frame again")
	ok((H.state[t2b.text].w or 0) > 0, "2-button toast sets explicit text width again")
	w:advance(10)

	local t0 = W.UI.Toast("Mia is online", "favonline", nil, true)
	eq(t0, t2b, "0-button toast recycles pooled toast frame")
	eq(H.state[t0.text].w, (t0.w or 320) - 69, "0-button recycled toast: the words have the whole width again")
	T.clean(w)
end)

test("riders looking: Simple-mode Warlock sees and toggles Tell me when riders are waiting with its own tooltip", function()
	local w, d, looking = makeWorld({ simple = true, neverDrove = true })
	local W = d.W
	local mm = d.env.WuberMinimapButton
	eq(W.Advanced(), false, "Warlock is in Simple mode")

	W.UI.Toggle(true)
	W.UI.EndSplash()
	w:advance(1)
	W.UI.OpenSettings("driving")
	w:advance(1)
	local st = W.UI.settings
	local ctl = st and st.controls and st.controls.ridersWaiting
	ok(ctl ~= nil and H.visible(ctl), "ridersWaiting switch is visible in Simple mode Settings > Driving")
	local tipText = tostring(ctl and ctl.wuberTip and ctl.wuberTip.text or "")
	ok(tipText:find("minimap button", 1, true) ~= nil and tipText:find("Off: no dot or note.", 1, true) ~= nil,
		"tooltip describes the riders-waiting nudge: " .. tipText)
	ok(tipText:find("Wuber does not know where riders stand", 1, true) == nil,
		"tooltip does not reuse BusyZones explanation")

	d:scrollIntoView(ctl)
	w:advance(0.2)
	d:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "Simple-mode Warlock toggled switch off")
	eq(W.db.ridersWaiting, false, "saved ridersWaiting = false in Simple mode")
	W.UI.CloseSettings(true)
	w:advance(0.5)

	askQ(w, R1)
	askQ(w, R2)
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "Simple switch off: no gold dot")
	eq(#looking, 0, "Simple switch off: no See how toast")

	W.UI.OpenSettings("driving")
	w:advance(0.5)
	d:scrollIntoView(ctl)
	w:advance(0.2)
	d:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "Simple-mode Warlock toggled switch back on")
	W.UI.CloseSettings(true)
	w:advance(0.5)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "Simple switch back on: gold dot shows")
	eq(#looking, 1, "Simple switch back on: See how toast fires")
	eq(looking[1].a1, "See how", "never-drove Simple Warlock gets See how button")
	T.clean(w)
end)
