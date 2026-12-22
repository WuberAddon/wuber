-- Driver list, Build B: the list bar on Home (Sort, Open now, hidden count, recent places), the driver's note on the row,
-- in its tip and on Confirm, the "heard" words for a quiet driver, and asking a driver as before.
-- Loaded by tests/run.lua with its helper table T (tests/driverlist/ is found by name, no line needed there).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TESTCHAR = T.TESTCHAR

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
-- a D from name; o: dest, price, state, queue, seats, starter, note
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[10] = tostring(o.team or f[10])
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	if o.note then
		-- D field 23 is the 25th item of the line (item 1 is the kind, item 2 the protocol)
		for i = 19, 24 do f[i] = "" end
		f[25] = o.note
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function rider(w, saved)
	local r = T.rider(w, TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = saved or { coach = false, listButtons = true } } })
	w:advance(15)
	return r
end

local function showHome(w, r)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach() -- the first-open tip card covers the lower list
	w:advance(1)
	r.W.UI.Show("home")
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(2)
end

local function has(r, text) return #r:findText(text, false, true) > 0 end
local function texts(r) return T.list(r:visibleTexts()):sub(1, 400) end

-- the keys of the rows on Home, top to bottom
local function order(r)
	local rows = {}
	for key, c in pairs(r.W.UI.state.cards) do
		if c.IsShown and c:IsShown() then rows[#rows + 1] = { key = key, y = c:GetTop() or 0 } end
	end
	table.sort(rows, function(a, b) if a.y ~= b.y then return a.y > b.y end return a.key < b.key end)
	local out = {}
	for i, row in ipairs(rows) do out[i] = row.key end
	return table.concat(out, ",")
end

local function many(w, n)
	for i = 1, n do
		beacon(w, string.format("Driver%02d Test", i), { price = 5000 + i * 100 })
	end
end

-- 1. the bar draws on Home, folded (a small window) and unfolded (a big one), with 0, 1 and 12 drivers
for _, n in ipairs({ 0, 1, 12 }) do
	for _, wide in ipairs({ false, true }) do
		test("driver list B: the bar draws on Home with " .. n .. " drivers, " .. (wide and "unfolded" or "folded"), function()
			local w = T.newWorld()
			local r = T.rider(w, TESTCHAR, { screenW = wide and 1920 or 1365, screenH = wide and 1080 or 768, saved = { Wuber = { coach = false, listButtons = true } } })
			w:advance(15)
			many(w, n)
			r.W.UI.Toggle(true)
			w:advance(3)
			r.W.UI.EndCoach()
			w:advance(1)
			r.W.UI.Show("home")
			w:advance(3)
			local Fold = r.W.UI.Fold
			if wide then Fold.Fits = function() return true end end -- the fake chat frame may sit in the way: the side pane has room here
			if wide and not Fold.IsUnfolded() then Fold.Toggle() w:advance(2) end
			r.W.UI.Refresh(true)
			w:advance(2)
			eq(Fold.IsUnfolded(), wide, "control: the window is " .. (wide and "unfolded" or "folded"))
			local s = r.W.UI.state.screens.home
			if n == 0 then
				ok(not has(r, "Sort:"), "no drivers: no bar, the empty state as before: " .. texts(r))
				ok(has(r, "Tell me when a driver opens") and has(r, "More"), "the empty state has main button and More")
			else
				ok(has(r, "Sort: Best"), "the Sort chip shows: " .. texts(r))
				ok(has(r, "Open now"), "the Open now chip shows")
				ok(has(r, "Drivers set their own price and note. Wuber can't check them."), "the grey line shows")
				ok(H.visible(s.listBar), "the bar frame is up")
			end
			eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
			T.clean(w)
		end)
	end
end

-- 2. the Sort chip
test("driver list B: the Sort chip switches Price and Ready now, reorders and is kept over a reload", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Paused Cheap", { price = 5000, state = "paused" })
	beacon(w, "Open Dear", { price = 9000 })
	beacon(w, "Open Cheap", { price = 6000 })
	beacon(w, "Busy Long", { price = 5000, state = "busy", queue = 5 })
	beacon(w, "Busy Short", { price = 9000, state = "busy", queue = 1 })
	r.W.Mod("UI.Rider.ListBar").SetOrder("price")
	showHome(w, r)
	local price = order(r)
	eq(price, "open cheap,open dear,busy long,busy short,paused cheap", "Price order is as today")
	r:clickText("Sort: Price")
	w:advance(1)
	ok(has(r, "Sort: Ready now"), "the chip now says Ready now: " .. texts(r))
	eq(r.W.db.ui.driverSort, "ready", "kept in W.db.ui.driverSort")
	eq(order(r), "open cheap,open dear,busy short,busy long,paused cheap", "open first, then busy by the shortest queue, then paused")
	r:clickText("Sort: Ready now")
	w:advance(1)
	r:clickText("Sort: Best") -- (2.6.0) Ready now goes on to Best, then back to Price
	w:advance(1)
	eq(order(r), price, "back to Price")
	r:clickText("Sort: Price")
	w:advance(1)
	-- a reload: a new session with the saved value
	local w2 = T.newWorld()
	local r2 = rider(w2, { coach = false, listButtons = true, ui = { driverSort = "ready" } })
	beacon(w2, "Paused Cheap", { price = 5000, state = "paused" })
	beacon(w2, "Busy Long", { price = 5000, state = "busy", queue = 5 })
	beacon(w2, "Busy Short", { price = 9000, state = "busy", queue = 1 })
	showHome(w2, r2)
	ok(has(r2, "Sort: Ready now"), "the saved sort shows after a reload: " .. texts(r2))
	eq(order(r2), "busy short,busy long,paused cheap", "and orders the rows")
	T.clean(w)
	T.clean(w2)
end)

-- 3. Open now
test("driver list B: Open now hides busy, paused and full drivers, says how many, Show turns it off, never saved", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Open One", { price = 5000 })
	beacon(w, "Busy One", { price = 5100, state = "busy", queue = 2 })
	beacon(w, "Paused One", { price = 5200, state = "paused" })
	beacon(w, "Full One", { price = 5300, seats = 0 })
	showHome(w, r)
	eq(order(r), "open one,full one,busy one,paused one", "control: everyone is listed")
	ok(not has(r, "hidden"), "no hidden line yet")
	r:clickText("Open now")
	w:advance(1)
	eq(order(r), "open one", "only the free driver")
	ok(has(r, "3 busy drivers hidden · Show"), "the grey line says how many: " .. texts(r))
	r:clickText("hidden", { pattern = true })
	w:advance(1)
	eq(order(r), "open one,full one,busy one,paused one", "Show turns it off")
	ok(not has(r, "hidden"), "the line is gone")
	r:clickText("Open now")
	w:advance(1)
	eq(order(r), "open one", "on again")
	local saved = r.W.db.ui
	ok(saved == nil or saved.freeOnly == nil, "not saved in W.db.ui")
	ok(r.W.db.freeOnly == nil, "not saved in W.db")
	T.clean(w)
end)

test("driver list B: Open now with everyone busy leaves the line and the chip, not the empty screen", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Busy One", { state = "busy", queue = 1 })
	showHome(w, r)
	r:clickText("Open now")
	w:advance(1)
	ok(has(r, "1 busy driver hidden · Show"), "one hidden: " .. texts(r))
	ok(not has(r, "No drivers online"), "the empty screen does not say nobody is online")
	r:clickText("hidden", { pattern = true })
	w:advance(1)
	ok(has(r, "Svc") or order(r) == "busy one", "the driver is back")
	T.clean(w)
end)

-- 4. the note
local NOTE = "Free for guildies"
test("driver list B: a note shows on the row, in its tip and on Confirm", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Noted Driver", { note = NOTE, starter = "3", team = 3 })
	beacon(w, "Plain Driver", { price = 6000 })
	showHome(w, r)
	ok(r.W.UI.state.cards["noted driver"].subText:find("Ratchet · " .. NOTE, 1, true), "the second line of the row carries the note: " .. r.W.UI.state.cards["noted driver"].subText)
	local c = r.W.UI.state.cards["noted driver"]
	ok(c and H.visible(c), "control: the row")
	eq(H.truncation(c.sub), nil, "the note is not cut")
	local plain = r.W.UI.state.cards["plain driver"]
	ok(not plain.subText:find(NOTE, 1, true), "a driver with no note shows none")
	r:hoverOn(c)
	local tip = (r.env.GameTooltipTextLeft2:GetText() or "")
	ok(tip:find(NOTE, 1, true), "the tooltip has the note: " .. tip)
	T.openConfirm(r, "noted driver")
	ok(has(r, NOTE), "Confirm shows the note under the name: " .. texts(r))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("driver list B: a long note is on the row, whole, and in the tooltip and on Confirm", function()
	local w = T.newWorld()
	local r = rider(w)
	local long = "Free summons for guild and pals!" -- 32 bytes
	beacon(w, "Noted Driver", { note = long })
	beacon(w, "Plain Driver", { price = 6000 })
	showHome(w, r)
	local c = r.W.UI.state.cards["noted driver"]
	local p = r.W.UI.state.cards["plain driver"]
	-- (3.0.0) rows are short, as many drivers as possible stand in view: a note that finds no room before the fare has the line below
	ok(c.subText:find(long, 1, true), "the row says all of it: " .. c.subText)
	ok(H.visible(c.more) and (c.more:GetText() or ""):find(long, 1, true), "on the line below, in one piece")
	ok(c.tip():find(long, 1, true), "the tooltip has it")
	eq(H.truncation(c.sub), nil, "not cut")
	eq(H.truncation(c.more), nil, "nor the line below")
	eq(p:GetHeight(), 34, "a plain row")
	eq(c:GetHeight(), 34 + 11 + 3, "one line taller, no more")
	T.openConfirm(r, "noted driver")
	local fs = r:findText(long, false, true)[1]
	ok(fs, "Confirm shows it whole")
	eq(H.truncation(fs), nil, "not cut on Confirm")
	T.clean(w)
end)

test("driver list B: with Show drivers' notes off, or a hidden driver, no note shows", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Noted Driver", { note = NOTE, team = 3 })
	showHome(w, r)
	local function says() local one = r.W.UI.state.cards["noted driver"] return one and one.subText:find(NOTE, 1, true) ~= nil end
	ok(says(), "control: shown: " .. r.W.UI.state.cards["noted driver"].subText)
	r.W.db.showDriverNotes = false
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not says() and not has(r, NOTE), "off: not on the row: " .. texts(r))
	local c = r.W.UI.state.cards["noted driver"]
	r:hoverOn(c)
	ok(not (r.env.GameTooltipTextLeft2:GetText() or ""):find(NOTE, 1, true), "off: not in the tip")
	T.openConfirm(r, "noted driver")
	ok(not has(r, NOTE), "off: not on Confirm")
	r.W.db.showDriverNotes = nil
	r.W.HideDriver("noted driver", true)
	local LB = r.W.Mod("UI.Rider.ListBar")
	eq(LB.NoteOf({ key = "noted driver", raw = { note = NOTE } }), nil, "a hidden driver's note never shows")
	T.clean(w)
end)

-- 5. heard
test("driver list B: a row not heard for 131 s says heard 2 min ago; at 129 s it does not", function()
	for _, case in ipairs({ { 129, false }, { 131, true } }) do
		local w = T.newWorld()
		local r = rider(w)
		beacon(w, "Quiet Driver", {})
		showHome(w, r)
		ok(not has(r, "heard"), "control: a fresh row says nothing")
		local d = r.W.drivers["quiet driver"]
		ok(d and d.heard, "control: the driver is listed")
		d.heard = r.env.GetTime() - case[1] -- the beacon is exactly this many seconds old
		r.W.UI.Refresh(true)
		w:advance(0.05)
		eq(has(r, "heard 2 min ago"), case[2], "after " .. case[1] .. " s: " .. texts(r))
		T.clean(w)
	end
end)

-- 6. recent places
local function seen(w, place, names)
	for _, n in ipairs(names) do beacon(w, n, { dest = place }) end
end

test("driver list B: recent places show only with 2+ drivers, at most 3, a tap sets the bell, Ping drivers stays", function()
	local w = T.newWorld()
	local r = rider(w)
	seen(w, "Orgrimmar", { "Aa One", "Aa Two", "Aa Three" })
	seen(w, "Undercity", { "Bb One", "Bb Two" })
	seen(w, "Ratchet", { "Cc One", "Cc Two" })
	seen(w, "Gadgetzan", { "Dd One", "Dd Two" })
	seen(w, "Booty Bay", { "Ee One" })
	w:advance(200) -- all gone from the list (150 s), still seen
	-- age sightings past 24h (within 48h) so the 48-hour recent-places line shows instead of Seen earlier today
	for _, s in pairs(r.W.db.seenDrivers) do s.at = r.env.time() - 25 * 3600 end
	showHome(w, r)
	ok(has(r, "Seen in the last 48 hours:"), "the line shows: " .. texts(r))
	ok(has(r, "Orgrimmar (3)"), "the biggest first")
	local n = 0
	for _, place in ipairs({ "Orgrimmar", "Undercity", "Ratchet", "Gadgetzan", "Booty Bay" }) do
		if has(r, place .. " (") then n = n + 1 end
	end
	eq(n, 3, "at most three places")
	ok(not has(r, "Booty Bay ("), "one driver is no place")
	ok(has(r, "Tell me when a driver opens") and has(r, "More"), "the empty state still shows main button and More")
	ok(not r.W.UI.IsWatching("Orgrimmar"), "control: not watching")
	r:clickText("Orgrimmar (3)")
	w:advance(1)
	ok(r.W.UI.IsWatching("Orgrimmar"), "a tap sets the bell for that place")
	T.clean(w)
end)

test("driver list B: the recent line sits under a short list and not under a long one", function()
	local w = T.newWorld()
	local r = rider(w)
	seen(w, "Orgrimmar", { "Aa One", "Aa Two" })
	w:advance(200)
	beacon(w, "Live One", { dest = "Ratchet" })
	showHome(w, r)
	ok(has(r, "Seen in the last 48 hours:"), "under a short list: " .. texts(r))
	many(w, 8)
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not has(r, "Seen in the last 48 hours:"), "not under a long list")
	T.clean(w)
end)

-- 7. asking a driver is as before
test("driver list B: requesting from a row goes through Confirm and the existing R, no new message kinds", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w) T.goOnline(d) w:advance(5)
	local r = rider(w)
	showHome(w, r)
	local before = #w:messages(nil, TESTCHAR)
	r:clickText("Sort: Best")
	w:advance(1)
	r:clickText("Open now")
	w:advance(1)
	eq(#w:messages(nil, TESTCHAR), before, "the list bar sends nothing")
	local key = r.W.Key(T.ANITA)
	local c = r.W.UI.state.cards[key]
	ok(c, "control: Anita's row")
	r:clickOn(c)
	w:advance(2.5)
	ok(r.W.UI.state.confirmKey == key, "the row opens Confirm")
	T.clickRequest(r)
	w:advance(2)
	local kinds = {}
	for _, e in ipairs(w:messages(nil, TESTCHAR)) do kinds[e.text:match("^([^~]*)")] = true end
	for kind in pairs(kinds) do
		ok(kind == "R" or kind == "Q" or kind == "H" or kind == "A" or kind == "G" or kind == "K" or kind == "T", "no new kind: " .. kind)
	end
	ok(kinds.R, "the existing R went out")
	T.clean(w)
end)

-- 8. every new button takes its own click (the topmost frame at its centre is the button or something inside it)
local function takesItsClick(r, f, what)
	ok(H.visible(f), what .. " is shown")
	local top = r:topAt(f)
	local p = top
	while p and p ~= f do p = p:GetParent() end
	ok(p == f, what .. " is covered by " .. tostring(top and top:GetDebugName()))
end

test("driver list B: Sort, Open now, Show and a recent place each take their own click", function()
	local w = T.newWorld()
	local r = rider(w)
	seen(w, "Orgrimmar", { "Aa One", "Aa Two" })
	w:advance(200)
	beacon(w, "Open One", { dest = "Ratchet" })
	beacon(w, "Busy One", { dest = "Ratchet", state = "busy", queue = 1 })
	showHome(w, r)
	local s = r.W.UI.state.screens.home
	-- (2.8.1) Ride home has more room: the sheet is held where 2.8.0's list began (170 + 128), so the foot is under the fold
	-- of this short window as before (the handle's snap flag keeps Home's refresh from placing it back)
	if s.grab then s.grab.snapping = true end
	s.sheet:ClearAllPoints()
	s.sheet:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -(298 - r.W.Mod("UI.Kit").LIST_TOP))
	s.sheet:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 0)
	r.W.UI.Refresh(true)
	w:advance(1)
	takesItsClick(r, s.listBar.sort, "the Sort chip")
	takesItsClick(r, s.listBar.free, "the Open now chip")
	r:clickText("Open now")
	w:advance(1)
	takesItsClick(r, s.listFoot.show, "the Show button")
	-- the chip is under the fold of a short window: the player scrolls the list to its end
	local st = r.W.UI.state
	ok((st.scrollMax or 0) > 0, "control: the list scrolls")
	r:wheelOn(s.clip, -1)
	w:advance(2)
	ok((st.scroll or 0) > 0, "control: the list moved")
	r.W.UI.Refresh(true)
	w:advance(1)
	ok((st.scrollTarget or 0) > 0, "a refresh keeps the rider's place in the list (the foot counts in the scroll range)")
	takesItsClick(r, s.listFoot.places[1], "the recent place chip")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
