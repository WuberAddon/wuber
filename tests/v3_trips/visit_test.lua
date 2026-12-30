-- Version 3, UI.Rider.Trips: what an opening of the page writes (the medals, the seen mark of the month's recap), and that
-- drawing it again writes nothing. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d) return os.time({ year = y, month = m, day = d, hour = 12, min = 0, sec = 0 }) end

-- a rider on the 3rd of November with n rides in October; Trips not opened yet
local function rider(n, simple)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W, realDate = r.W, r.env.date
	r.env.date = function(fmt, t)
		if fmt == "*t" and t == nil then return { year = 2026, month = 11, day = 3, hour = 12, min = 0, sec = 0, wday = 3 } end
		return realDate(fmt, t)
	end
	W.db.advanced = not simple
	W.db.rides = {}
	for i = 1, n do
		W.db.rides[i] = { at = at(2026, 10, i), dest = i % 2 == 0 and "Ratchet" or "Undercity", driver = "Mia Runner",
			driverKey = "mia runner", price = 5000, saved = 600 }
	end
	W.RebuildTotals()
	W.db.milestones, W.db.tierSeen = {}, 0
	W.UI.Toggle(true)
	w:advance(1)
	return w, r, W
end

-- everything saved, as text (tables by sorted key)
local function dump(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. dump(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

test("v3 trips visit: opening the page records the medals whose rule holds and marks the month's recap as seen", function()
	local w, _, W = rider(5)
	eq(next(W.db.milestones), nil, "nothing recorded yet")
	eq(W.db.wrapped and W.db.wrapped.seen, nil, "October's card was not shown yet")
	local heard = {}
	W.Listen("MILESTONE", function(id) heard[#heard + 1] = id end)
	W.UI.SelectTab("Trips")
	w:advance(1)
	ok(W.db.milestones.first and W.db.milestones.rides5 and W.db.milestones.loyal and W.db.milestones.tier1, "the medals of five rides with one driver")
	eq(#heard, 1, "one celebration for all of them")
	eq(W.db.wrapped.seen, "2026-10")
	T.clean(w)
end)

test("v3 trips visit: drawing the page again writes nothing", function()
	local w, r, W = rider(5)
	W.UI.SelectTab("Trips")
	w:advance(5) -- (opening the window asks the driver they know; the game's "not on" answer goes into the log, which is saved too: let it come first)
	local before = dump(W.db)
	for _ = 1, 3 do W.UI.UpdateTrips() end
	W.Fire("RESIZE")
	W.UI.RefreshNow()
	w:advance(1)
	eq(dump(W.db), before, "the saved data is what it was")
	-- a rule that holds while the page is up is not the drawing's to record
	W.db.totals.rides = 30
	W.UI.UpdateTrips()
	eq(W.db.milestones.rides25, nil, "a redraw records no medal")
	W.UI.SelectTab("Ride")
	W.UI.SelectTab("Trips")
	ok(W.db.milestones.rides25, "the next opening does")
	ok(r ~= nil)
	T.clean(w)
end)

test("v3 trips visit: Simple shows no recap card, so it uses none up; switching to Advanced on the page shows it", function()
	local w, _, W = rider(5, true)
	W.UI.SelectTab("Trips")
	w:advance(1)
	ok(W.db.milestones.first, "medals are recorded in Simple too")
	eq(W.db.wrapped and W.db.wrapped.seen, nil, "October is still to be shown")
	W.db.advanced = true
	W.Fire("SETTINGS", "advanced")
	eq(W.db.wrapped.seen, "2026-10")
	T.clean(w)
end)

test("v3 trips visit: Core.Wrapped answers which month is due and which can be opened, and only MarkSeen writes", function()
	local w, _, W = rider(3)
	local CW = W.Mod("Core.Wrapped")
	W.db.wrapped = nil
	local before = dump(W.db)
	local y, m, r = CW.Due()
	eq(y, 2026) eq(m, 10) eq(r.rides, 3)
	local months = CW.Months()
	eq(#months, 1) eq(months[1].year, 2026) eq(months[1].month, 10) eq(months[1].recap.rides, 3)
	eq(dump(W.db), before, "asking writes nothing")
	CW.MarkSeen(y, m)
	eq(W.db.wrapped.seen, "2026-10")
	eq(CW.Due(), nil, "once")
	eq(#CW.Months(), 1, "it can still be opened")
	table.remove(W.db.rides)
	W.db.wrapped = nil
	eq(CW.Due(), nil, "two rides are no recap")
	T.clean(w)
end)
