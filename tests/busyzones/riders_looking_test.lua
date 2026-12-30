-- Riders are looking (2.6.5 step 05b, 265-D17 + 12 Dec named-places addition):
-- For a Warlock online, not open, not in combat or an instance, when 2 or more riders asked in the last 10 minutes
-- (Net.BusyZones) or pinned a wish (Net.Bounty) at places where no driver is heard open:
--   1. Minimap button shows a 9px gold dot (wantedDot) and hover line naming up to 5 busiest places with counts
--      ("Drivers wanted: Everlook (2), Kargath (1). Nobody is open there.", then "and %d more"; count-only fallback
--      "Drivers wanted: 2 riders asked, nobody is open." when no place is named).
--   2. Drive tab shows a small gold mark.
--   3. Settings > Driving switch "Tell me when riders are waiting" (on by default for Warlocks).
-- (3.0.0) No notice comes with it any more: a closed driver sees the dot, the mark and the line on the Drive tab, and nothing else.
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

-- every notice that speaks of riders who wait: none may come by itself
local function noticesOf(client)
	local seen = {}
	local origToast = client.W.UI.Toast
	client.W.UI.Toast = function(text, kind, ...)
		local t = origToast(text, kind, ...)
		local say = tostring(text)
		if t and (kind == "ask" or say:find("Drivers wanted", 1, true) or say:find("looking for a ride", 1, true) or say:find("riders want", 1, true)) then
			seen[#seen + 1] = say
		end
		return t
	end
	return seen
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
	return w, d, noticesOf(d)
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

test("riders looking: 1 ask gives none; 2 Q asks give gold dot, hover line, Drive tab mark, and never a notice", function()
	local w, d, notices = makeWorld()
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

	-- 2nd ask within 10 minutes, nobody open: gold dot, hover line and tab mark
	askQ(w, R2)
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "2 asks: minimap gold dot shows")
	eq(findHoverWanted(d), "Drivers wanted: 2 riders asked, nobody is open.", "2 Q asks: count-only hover line")
	ok(dtab.mark and dtab.mark:IsShown(), "2 asks: Drive tab mark shows")
	-- 30 minutes later, two others ask: dot, hover and tab mark stay
	jumpClock(w, 1800)
	askQ(w, R3)
	askQ(w, R4)
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "half an hour later: minimap gold dot stays")
	eq(findHoverWanted(d), "Drivers wanted: 2 riders asked, nobody is open.", "half an hour later: hover line stays")
	ok(dtab.mark and dtab.mark:IsShown(), "half an hour later: Drive tab mark stays")

	-- Hours and a day later: still no notice
	for _, secs in ipairs({ 5500, 7300, 72000 }) do
		jumpClock(w, secs)
		askQ(w, R5)
		askQ(w, R6)
		w:advance(1)
		ok(mm.wantedDot and mm.wantedDot:IsShown(), "later: minimap dot shows")
	end
	eq(#notices, 0, "no notice came: " .. tostring(notices[1]))
	T.clean(w)
end)

test("riders looking (12 Dec places): BusyZones + Bounty merged busiest first, deduplicated per rider, open driver's place left out, and N more at 5 in the hover", function()
	local w, d, notices = makeWorld()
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
	eq(#notices, 1, "the notice shown by hand is seen by the count")
	notices[1] = nil

	-- Single rider R1 both sends Q and pins a wish for Everlook -> still 1 rider, no nudge!
	askQ(w, R1)
	pinWish(w, R1, "Everlook")
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "same single rider in BusyZones + Bounty counts once: no nudge")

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
	eq(#notices, 0, "no notice of it")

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

	-- Overflow cut: 6 unserved places -> hover shows top 5 + "and 1 more"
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
	eq(#notices, 0, "no notice of it")
	T.clean(w)
end)

test("riders looking: Settings switch 'Tell me when riders are waiting' (default on) and all guards (open, combat, instance, non-Warlock, follower) tested both ways", function()
	local w, d, notices = makeWorld()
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

	-- Click the real switch OFF -> no dot, no hover line, no tab mark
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

	-- Click the switch back ON -> dot, hover line and tab mark appear!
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
	eq(#notices, 0, "switch on: and no notice")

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
	local wMage, dMage = makeWorld({ class = "MAGE" })
	askQ(wMage, R1)
	askQ(wMage, R2)
	wMage:advance(1)
	ok(not (dMage.env.WuberMinimapButton.wantedDot and dMage.env.WuberMinimapButton.wantedDot:IsShown()), "non-Warlock: no dot")
	T.clean(wMage)

	local wFol, dFol = makeWorld({ captain = "Zed Driver" })
	askQ(wFol, R1)
	askQ(wFol, R2)
	wFol:advance(1)
	ok(not (dFol.env.WuberMinimapButton.wantedDot and dFol.env.WuberMinimapButton.wantedDot:IsShown()), "follower Warlock: no dot")
	dFol.W.Drive.char().captain = ""
	askQ(wFol, R3)
	wFol:advance(1)
	ok(dFol.env.WuberMinimapButton.wantedDot and dFol.env.WuberMinimapButton.wantedDot:IsShown(), "promoted to captain: dot shows")
	T.clean(wFol)
end)

test("riders looking: turning off drive.watchBounty excludes already-received Bounty wishes while keeping BusyZones asks", function()
	local w, d, notices = makeWorld({ grouped = false })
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

	-- Turn off Show what riders want: Net.Bounty.Demand() still holds the received wishes for 30 min,
	-- so ridersLooking() must ignore W.Bounty.Demand() when opts().watchBounty == false.
	W.db.drive.opts.watchBounty = false
	W.Fire("SETTINGS", "drive.watchBounty")
	w:advance(0.5)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "watchBounty off: minimap dot hidden")
	eq(findHoverWanted(d), nil, "watchBounty off: hover line hidden")
	ok(not (driveTabButton(d).mark and driveTabButton(d).mark:IsShown()), "watchBounty off: Drive tab mark hidden")

	pinWish(w, R3, "Gadgetzan")
	w:advance(1)
	ok(not (mm.wantedDot and mm.wantedDot:IsShown()), "watchBounty off: a new wish lights no dot")

	-- BusyZones asks still count while watchBounty is off (and do not merge the suppressed Gadgetzan wishes)
	askPlace(d, R4, "Everlook")
	askPlace(d, R5, "Everlook")
	w:advance(1)
	ok(mm.wantedDot and mm.wantedDot:IsShown(), "watchBounty off: BusyZones asks still light dot")
	eq(findHoverWanted(d), "Drivers wanted: Everlook (2). Nobody is open there.", "watchBounty off: hover names only BusyZones asks")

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
	eq(#notices, 0, "no notice of any of it")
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
	local w, d, notices = makeWorld({ simple = true, neverDrove = true })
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
	ok(tipText:find("minimap button", 1, true) ~= nil and tipText:find("Off: no dot.", 1, true) ~= nil,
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
	eq(#notices, 0, "and no notice")
	T.clean(w)
end)
