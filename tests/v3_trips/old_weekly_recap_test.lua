-- Cases taken out of tests/look260/weekly_recap_test.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, mi) return os.time({ year = y, month = m, day = d, hour = h or 12, min = mi or 0, sec = 0 }) end
local THIS = "2026-11-16"

-- saved data with two paid rides and a medal last week, one ride this week, an unpaid one last week
local function saved(extra)
	local db = {
		coach = true, newsSeen = "9.9.9",
		rides = {
			{ at = at(2026, 11, 3), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000 },
			{ at = at(2026, 11, 10), dest = "Undercity", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600, savedHow = "own" },
			{ at = at(2026, 11, 11), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000, unpaid = true },
			{ at = at(2026, 11, 15, 23, 30), dest = "Gadgetzan", driver = "Mia Runner", driverKey = "mia runner", price = 6000, saved = 1200 },
			{ at = at(2026, 11, 16, 9), dest = "Moonglade", driver = "Bea Jones", driverKey = "bea jones", price = 9000, saved = 300, savedHow = "own" },
		},
		-- (the Bronze level was reached on the 3rd: saved, so the first load's backfill adds nothing this week)
		-- (2.6.0, the trophy shelf) the places medals the early rides earned (Ratchet a town, Undercity a capital), saved too
		milestones = { first = at(2026, 11, 3), tier1 = at(2026, 11, 3), rides5 = at(2026, 11, 12), explorer = at(2026, 11, 16, 9),
			town = at(2026, 11, 3), city = at(2026, 11, 3) },
		tierSeen = 1,
	}
	for k, v in pairs(extra or {}) do db[k] = v end
	return { Wuber = db }
end

local function world(extra, opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = saved(extra) })
	if opts and opts.before then opts.before(w, r) end
	T.settle(w)
	return w, r
end

local function mod(r) return r.W.Mod("UI.Weekly") end
local function cardUp(r)
	local m = mod(r)
	return m ~= nil and m.Shown() == true
end
local function lineTexts(r)
	local c = mod(r).Card()
	local out = {}
	for _, l in ipairs(c.lines or {}) do out[#out + 1] = l.text end
	return out
end
local function has(list, s)
	for _, v in ipairs(list) do if v == s then return true end end
	return false
end

test("weekly recap 7: the Show my week button on Trips opens this week so far (also with the pop-up off)", function()
	local w, r = world({ weeklyRecap = false })
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	local b = r.W.UI.trips and r.W.UI.trips.week
	ok(b ~= nil and b:IsVisible(), "the button is on the Trips tab")
	if not b then T.clean(w) return end
	eq(b.title:GetText(), "Show my week", "its words")
	-- the page to its end: no Scroll cue there (the cue's band would leave the button out whole)
	local tr = r.W.UI.trips
	tr.scrollTarget = tr.scrollMax or 0
	w:advance(1)
	r:scrollIntoView(b)
	w:advance(0.3)
	r:clickOn(b)
	w:advance(1)
	ok(cardUp(r), "a real click opens the card")
	local c = mod(r).Card()
	eq(c.heading:GetText(), "This week so far", "this week's title")
	local lines = lineTexts(r)
	ok(has(lines, "Rides taken: 1"), "this week's one ride: " .. T.list(lines, " | "))
	ok(has(lines, "Top driver: Bea"), "this week's top driver")
	ok(has(lines, "Medals earned: Explorer"), "the medal earned this week: " .. T.list(lines, " | "))
	r:clickOn(c.got)
	w:advance(1)
	ok(not cardUp(r), "Got it closes it")
	eq(r.W.db.weekly and r.W.db.weekly.seen or nil, nil, "the button's card marks nothing seen")
	-- an empty week: the card says so
	r.W.db.rides = {}
	r.W.db.milestones = {}
	r:clickOn(b)
	w:advance(1)
	lines = lineTexts(r)
	eq(lines[1], "Nothing yet this week. Your rides, summons and medals show up here.", "nothing yet")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 15 (B5): Monday pop-up, Trips -> Show my week -> Got it, then reload: no second pop-up", function()
	local w, r = world()
	w:advance(8)
	ok(cardUp(r), "Monday pop-up shows")
	local c = mod(r).Card()
	eq(c.heading:GetText(), "Your week on Wuber", "last week's pop-up is up")
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	local tr = r.W.UI.trips
	tr.scrollTarget = tr.scrollMax or 0
	w:advance(1)
	r:scrollIntoView(tr.week)
	w:advance(0.3)
	r:clickOn(tr.week)
	w:advance(1)
	ok(cardUp(r), "Show my week keeps the card open")
	eq(c.heading:GetText(), "This week so far", "switched to this week")
	r:clickOn(c.got)
	w:advance(1)
	ok(not cardUp(r), "Got it closes it")
	eq(r.W.db.weekly and r.W.db.weekly.seen, THIS, "pop-up week marked seen")
	local savedAfter = r.W.db
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
	-- reload: the pop-up must not come back
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { saved = { Wuber = savedAfter } })
	T.settle(w2)
	w2:advance(10)
	ok(not cardUp(r2), "reload: no second pop-up")
	eq(mod(r2).Due(), nil, "not due again")
	eq(#w2.errors, 0, "no Lua errors")
	T.clean(w2)
end)

test("weekly recap 16 (B2 fix): Trips tab milestone tooltip says Earned. (not 1 Jan / 31 Dec) when stamped 0", function()
	local w, r = world({ weeklyRecap = false, advanced = true, milestonesFor = "2.6.0", milestonesRepaired = "2.6.1" })
	r.W.db.milestones.streak3 = 0
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	local cell
	for _, c in ipairs(r.W.UI.trips.cells or {}) do
		if c.m and c.m.id == "streak3" then cell = c; break end
	end
	ok(cell ~= nil and cell.m.earned == true, "streak3 tile exists and is earned")
	if not cell then T.clean(w) return end
	ok(cell.wuberTip and type(cell.wuberTip.text) == "function", "tile has tooltip text fn")
	local body = tostring(cell.wuberTip.text(cell) or "")
	ok(body:find("Earned.", 1, true) ~= nil, "tooltip says Earned.: " .. body)
	eq(body:find("Earned on", 1, true), nil, "tooltip has no bogus date: " .. body)
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 17 (B5 fix): Show my week before Monday pop-up has shown does not suppress the unseen pop-up", function()
	local w, r = world(nil, { before = function(_, r0) r0.player.instance = "party" end })
	w:advance(10)
	ok(not cardUp(r), "held inside an instance; Monday pop-up has not shown yet")
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	local tr = r.W.UI.trips
	tr.scrollTarget = tr.scrollMax or 0
	w:advance(1)
	r:scrollIntoView(tr.week)
	w:advance(0.3)
	r:clickOn(tr.week)
	w:advance(1)
	ok(cardUp(r), "Show my week opens")
	local c = mod(r).Card()
	r:clickOn(c.got)
	w:advance(1)
	ok(not cardUp(r), "Got it closes it")
	eq(r.W.db.weekly and r.W.db.weekly.seen, nil, "unseen Monday pop-up was not marked seen")
	r.W.UI.Toggle(false)
	r.player.instance = nil
	w:advance(25)
	ok(cardUp(r), "Monday pop-up still shows once out of the instance")
	eq(mod(r).Card().heading:GetText(), "Your week on Wuber", "it is last week's pop-up")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
