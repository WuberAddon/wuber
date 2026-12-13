-- tests/speed/first_driver_drawn_test.lua: what a rider with an open window SEES first, and how soon.
-- A rider opens the window on an empty list and waits for the first driver. When her answer arrived, the news waited a
-- tenth of a second to be gathered with other changes (Net.Beacons W.DriversChanged: one pass for a burst of drivers) and
-- the window then drew within a quarter second: 0.1 to 0.35 s between the answer and the driver on the screen. For the
-- first driver of an empty list there is no burst to gather: she is now told to the screens at once and drawn at the
-- next frame. Everything else is gathered exactly as before: a change to a list that already shows a driver, and the
-- first driver while the window is shut (nobody is waiting).
-- Loaded by tests/run.lua (every tests/speed/*_test.lua) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local BOB, TESTCHAR = T.BOB, T.TESTCHAR

-- A driver and a rider who hear each other; fifty frames a second, so "the next frame" can be told from a tenth of a
-- second. log: when a change to a list with a driver on it was reported, when the screens were told, when the window drew.
local function world(open)
	local w = T.newWorld({ seed = 11, frameStep = 0.02 })
	local d = T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local log = { calls = {}, fires = {}, draws = {} }
	local realChanged = W.DriversChanged
	W.DriversChanged = function(...)
		if next(W.drivers) ~= nil then log.calls[#log.calls + 1] = w.time end
		return realChanged(...)
	end
	W.Listen("DRIVERS", function() log.fires[#log.fires + 1] = w.time end)
	local realDraw = W.UI.RefreshNow
	W.UI.RefreshNow = function(...)
		log.draws[#log.draws + 1] = w.time
		return realDraw(...)
	end
	if open then
		W.UI.Show("home")
		w:advance(3)
	end
	return w, d, r, log
end

-- the first time at or after "from" in a list of times
local function firstFrom(times, from)
	for _, at in ipairs(times) do
		if at >= from then return at end
	end
	return nil
end

test("first driver drawn: on an open window's empty list the first driver is told to the screens at once and drawn at the next frame", function()
	local w, d, r, log = world(true)
	eq(next(r.W.drivers), nil, "nobody is listed when the window opens")
	T.goOnline(d)
	w:advance(3)
	local listedAt = log.calls[1]
	ok(listedAt ~= nil, "the driver was listed")
	if listedAt then
		local told = firstFrom(log.fires, listedAt)
		local drawn = told and firstFrom(log.draws, told)
		ok(told ~= nil and told - listedAt <= 0.03, "the screens are told within 0.03 s of her being listed (" .. tostring(told and told - listedAt) .. ")")
		ok(drawn ~= nil and drawn - listedAt <= 0.05, "the window is drawn again within 0.05 s of her being listed (" .. tostring(drawn and drawn - listedAt) .. ")")
	end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("first driver drawn: a change to a list that already shows a driver is gathered for a tenth of a second, as before", function()
	local w, d, r, log = world(true)
	T.goOnline(d)
	w:advance(3)
	ok(next(r.W.drivers) ~= nil, "a driver is listed")
	local n, at = #log.fires, w.time
	r.W.DriversChanged()
	r.W.DriversChanged()
	r.W.DriversChanged()
	w:advance(0.06)
	eq(#log.fires, n, "three changes in the same instant are not told within 0.06 s")
	w:advance(0.1)
	eq(#log.fires, n + 1, "and are told once")
	ok(log.fires[n + 1] - at >= 0.09, "a tenth of a second later (" .. tostring(log.fires[n + 1] and log.fires[n + 1] - at) .. ")")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("first driver drawn: with the window shut the first driver is gathered as before", function()
	local w, d, r, log = world(false)
	eq(next(r.W.drivers), nil, "nobody is listed")
	T.goOnline(d)
	w:advance(3)
	local listedAt = log.calls[1]
	ok(listedAt ~= nil, "the driver was listed")
	if listedAt then
		local told = firstFrom(log.fires, listedAt)
		ok(told ~= nil and told - listedAt >= 0.09, "the screens are told a tenth of a second after she was listed (" .. tostring(told and told - listedAt) .. ")")
	end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
