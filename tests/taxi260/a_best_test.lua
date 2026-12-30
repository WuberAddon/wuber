-- Taxi ideas A (2.6.0): the rider list's third sort, "Best" (2.9.6: ready now, then the lowest price with the riders waiting
-- counted in; a crew, a usual time and a count of summons, which nobody can check, decide nothing), its saved choice and
-- the Sort chip's round Price, Ready now, Best.
-- Loaded by tests/run.lua with its helper table T (tests/taxi260/ is found by name).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
-- a D from name; o: price, state, queue, team (crew in the group, 1-3), avg (D field 21), rank (D field 22)
-- (D field n is item n + 2 of the line: item 1 is the kind, item 2 the protocol)
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[10] = tostring(o.team or 3)
	f[15] = tostring(o.queue or 0)
	if o.avg or o.rank then
		for i = 19, 24 do f[i] = f[i] or "" end
		f[23] = o.avg and tostring(o.avg) or ""
		f[24] = o.rank and tostring(o.rank) or ""
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end

local function rider(saved)
	saved = saved or { coach = false }
	saved.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = saved } })
	w:advance(15)
	return w, r
end

test("taxi A best: ready now comes first, then the lower price, then the shorter queue", function()
	local w, r = rider()
	beacon(w, "Paused Ideal", { state = "paused", price = 5000, avg = 20, rank = 900 })
	beacon(w, "Busy Short", { state = "busy", queue = 1 })
	beacon(w, "Busy Long", { state = "busy", queue = 4, price = 5000 })
	beacon(w, "Open Short Crew", { team = 2, price = 5000, avg = 20 })
	beacon(w, "Open Full", { team = 3, price = 9000, avg = 200 })
	eq(names(r.W.DriverList.Sorted("best")), "Open Short Crew,Open Full,Busy Short,Busy Long,Paused Ideal",
		"open before busy before paused; the lower price first, whatever the crew; the shorter queue first")
	T.clean(w)
end)

test("taxi A best: a usual time and a count of summons decide nothing: the lower price, then the player's own steady order", function()
	local w, r = rider()
	beacon(w, "No Time", { price = 5000, rank = 50 })
	beacon(w, "Slow Cheap", { avg = 120, price = 5000 })
	beacon(w, "Quick Dear", { avg = 40, price = 9000 })
	beacon(w, "Quick Cheap Few", { avg = 40, price = 6000, rank = 3 })
	beacon(w, "Quick Cheap Many", { avg = 40, price = 6000, rank = 300 })
	local d = r.W.drivers["quick cheap many"]
	ok(d and d.avgSummon == 40 and d.rank == 300 and d.team == 3, "control: the fields were heard")
	local function pair(a, b) return r.W.TieRank(r.W.Key(a)) < r.W.TieRank(r.W.Key(b)) and a .. "," .. b or b .. "," .. a end
	eq(names(r.W.DriverList.Sorted("best")), pair("Slow Cheap", "No Time") .. "," .. pair("Quick Cheap Few", "Quick Cheap Many") .. ",Quick Dear",
		"the cheapest first; at one price the steady order (W.TieRank)")
	T.clean(w)
end)

test("taxi A best: the other orders and the filter are untouched", function()
	local w, r = rider()
	beacon(w, "Busy One", { state = "busy", queue = 2, price = 5000 })
	beacon(w, "Open Dear", { price = 9000, avg = 20 })
	beacon(w, "Open Cheap", { price = 6000, avg = 300 })
	local DL = r.W.DriverList
	eq(names(DL.Sorted("price")), names(r.W.DriversSorted()), "price as before")
	eq(names(DL.Sorted("ready")), "Open Cheap,Open Dear,Busy One", "ready as before")
	eq(names(DL.Sorted("best")), "Open Cheap,Open Dear,Busy One", "best: the price before the usual summon")
	eq(names(DL.Sorted("best", { free = true })), "Open Cheap,Open Dear", "a filter works with best")
	T.clean(w)
end)

test("taxi A best: the saved order, the chip's round and an unknown saved value", function()
	local w, r = rider()
	local LB = r.W.Mod("UI.Rider.ListBar")
	eq(LB.Order(), "best", "best by default (3.0.0)")
	eq(LB.NextOrder("price"), "ready", "Price then Ready now")
	eq(LB.NextOrder("ready"), "best", "Ready now then Best")
	eq(LB.NextOrder("best"), "price", "Best then Price")
	LB.SetOrder("price")
	eq(r.W.db.ui.driverSort, "price", "kept in W.db.ui.driverSort")
	eq(LB.Order(), "price", "read back")
	LB.SetOrder("best")
	eq(r.W.db.ui.driverSort, nil, "best is the default: nothing saved")
	r.W.db.ui.driverSort = "cheapest"
	eq(LB.Order(), "best", "an unknown saved value reads as best")
	LB.SetOrder("nonsense")
	eq(r.W.db.ui.driverSort, nil, "an unknown order is not saved")
	T.clean(w)
end)

-- the keys of the rows on Home, top to bottom
local function order(r)
	local rows = {}
	for key, c in pairs(r.W.UI.state.cards) do
		if c.IsShown and c:IsShown() and not c.off then rows[#rows + 1] = { key = key, y = c:GetTop() or 0 } end
	end
	table.sort(rows, function(a, b) if a.y ~= b.y then return a.y > b.y end return a.key < b.key end)
	local out = {}
	for i, row in ipairs(rows) do out[i] = row.key end
	return table.concat(out, ",")
end

local function showHome(w, r)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	w:advance(1)
	r.W.UI.Show("home")
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(2)
end

local function has(r, text) return #r:findText(text, false, true) > 0 end

test("taxi A best: the Sort chip goes Price, Ready now, Best and back; Best orders Home's rows and is kept over a reload", function()
	local w, r = rider()
	beacon(w, "Open Cheap", { price = 15000 })
	beacon(w, "Busy Long", { state = "busy", queue = 4, price = 15000 })
	beacon(w, "Busy Short", { state = "busy", queue = 1, price = 16000 })
	r.W.Mod("UI.Rider.ListBar").SetOrder("price")

	showHome(w, r)
	eq(order(r), "open cheap,busy long,busy short", "Price order as before (open first, the cheapest first)")
	r:clickText("Sort: Price")
	w:advance(1)
	ok(has(r, "Sort: Ready now"), "Ready now second")
	r:clickText("Sort: Ready now")
	w:advance(1)
	ok(has(r, "Sort: Best"), "Best third: " .. T.list(r:visibleTexts()):sub(1, 300))
	eq(r.W.db.ui.driverSort, nil, "best, the default, saves nothing")
	eq(order(r), "open cheap,busy short,busy long", "Best: open first, then the price with the riders waiting counted in")

	r:clickText("Sort: Best")
	w:advance(1)
	ok(has(r, "Sort: Price"), "and back to Price")
	eq(r.W.db.ui.driverSort, "price", "saved")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	local w2, r2 = rider({ coach = false, ui = { driverSort = "best" } })
	beacon(w2, "Busy Long", { state = "busy", queue = 4, price = 5000 })
	beacon(w2, "Busy Short", { state = "busy", queue = 1, price = 6000 })
	showHome(w2, r2)
	ok(has(r2, "Sort: Best"), "the saved Best shows after a reload")
	eq(order(r2), "busy short,busy long", "and orders the rows")
	T.clean(w)
	T.clean(w2)
end)
