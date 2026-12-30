-- tests/perf/driver_order_cost_test.lua: a crowd of forty drivers is put in order without working everything out again.
-- Every news of a driver has the lists drawn again, and every open driver works out her ring once a second. Both sorted forty rows
-- from the start, and asked each comparison for numbers made letter by letter from two names.
--   1. W.DriversSorted gives the order of the plain rule through 400 changes (fares, states, marks, drivers coming and going).
--   2. What it costs when nothing or little has moved, and what the ring's tick costs.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local seed = 99
local function rnd(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
local PLACES = { "Orgrimmar", "Ratchet", "Undercity", "Gadgetzan" }

local function driverRow(w, i)
	local name = "Drv" .. string.char(96 + (i - 1) % 26 + 1) .. " Lift" .. string.char(96 + math.floor((i - 1) / 26) + 1)
	local key = name:lower()
	return key, { key = key, name = name, addr = name, dest = PLACES[i % #PLACES + 1], price = 10000 + (i % 3) * 5000, state = "open", team = 1,
		heard = w.time, via = "CHANNEL", at = w.time, ver = "3.0.2" }
end

local function crowd(n, driving)
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet", netOnly = true })
	T.settle(w)
	if driving then T.goOnline(c) w:advance(5) end
	for i = 1, n do
		local key, d = driverRow(w, i)
		c.W.drivers[key] = d
	end
	return w, c, c.W
end

local function plain(W)
	local list = {}
	for _, d in pairs(W.drivers) do list[#list + 1] = d end
	local function stand(d) return (d.told == true and 2 or 0) + (d.wuberHour == true and d.state == "open" and 0 or 1) end
	table.sort(list, function(a, b)
		if stand(a) ~= stand(b) then return stand(a) < stand(b) end
		if W.OrderPrice(a) ~= W.OrderPrice(b) then return W.OrderPrice(a) < W.OrderPrice(b) end
		if (a.wuberHour == true) ~= (b.wuberHour == true) then return a.wuberHour == true end
		if (a.creator == true) ~= (b.creator == true) then return a.creator == true end
		if W.TieRank(a.key) ~= W.TieRank(b.key) then return W.TieRank(a.key) < W.TieRank(b.key) end
		return a.key < b.key
	end)
	return list
end

local function text(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.key .. ":" .. d.price end
	return table.concat(out, ",")
end

test("driver order: the same order as the plain rule through 400 changes of a crowd", function()
	local w, _, W = crowd(40)
	eq(#W.DriversSorted(), 40, "the crowd is listed")
	for n = 1, 400 do
		for _ = 1, (n % 50 == 0) and 30 or rnd(3) do
			local key, fresh = driverRow(w, rnd(60))
			local d, what = W.drivers[key], rnd(7)
			if not d then W.drivers[key] = fresh
			elseif what == 1 then W.drivers[key] = nil
			elseif what == 2 then d.price = 10000 + rnd(8) * 2500
			elseif what == 3 then d.state = d.state == "open" and "busy" or "open"
			elseif what == 4 then d.told = not d.told or nil
			elseif what == 5 then d.creator = not d.creator or nil
			elseif what == 6 then d.wuberHour = not d.wuberHour or nil
			else W.drivers[key] = fresh end -- (a new table for the same driver)
		end
		local got, want = text(W.DriversSorted()), text(plain(W))
		if got ~= want then eq(got, want, "after change " .. n) end
	end
	T.clean(w)
end)

local function measure(times, fn)
	collectgarbage("collect")
	collectgarbage("stop")
	local ops, kb = 0, collectgarbage("count")
	debug.sethook(function() ops = ops + 100 end, "", 100)
	for i = 1, times do fn(i) end
	debug.sethook()
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	return ops / times, kb / times
end

test("driver order: forty drivers are sorted again for under 9,000 instructions and 3 KB, and the best of them for under 40,000", function()
	local w, _, W = crowd(40)
	W.DriversSorted()
	local list = W.DriversSorted()
	local ops, kb = measure(20, function(i)
		list[i].price = 10000 + (i % 5) * 2500 -- (one fare changes before each)
		W.DriversSorted()
	end)
	print(("driver order: price %d instructions, %.1f KB"):format(ops, kb))
	local bops, bkb = measure(20, function() W.DriverList.Sorted("best") end)
	print(("driver order: best %d instructions, %.1f KB"):format(bops, bkb))
	ok(ops < 9000, "instructions a list: " .. ops)
	ok(kb < 3, "KB a list: " .. kb)
	ok(bops < 40000, "instructions a list, best first: " .. bops)
	local place = W.drivers[driverRow(w, 1)].dest
	eq(#W.DriverList.OpenFor(place), 10, "ten of the forty go there")
	local oops, okb = measure(20, function() W.DriverList.OpenFor(place) end)
	print(("driver order: one place %d instructions, %.1f KB"):format(oops, okb))
	ok(oops < 35000, "instructions for the drivers of one place: " .. oops)
	T.clean(w)
end)

test("driver order: best, offer, list and ready give the same order from an unsorted list as from a sorted one", function()
	local w, _, W = crowd(40)
	local real = W.DriversSorted
	for n = 1, 150 do
		for _ = 1, rnd(4) do
			local key, fresh = driverRow(w, rnd(60))
			local d, what = W.drivers[key], rnd(6)
			if not d then W.drivers[key] = fresh
			elseif what == 1 then W.drivers[key] = nil
			elseif what == 2 then d.price = 5000 + rnd(8) * 2500
			elseif what == 3 then d.state = ({ "open", "busy", "paused" })[rnd(3)]
			elseif what == 4 then d.told = not d.told or nil
			elseif what == 5 then d.creator = not d.creator or nil
			else d.wuberHour = not d.wuberHour or nil end
		end
		for _, order in ipairs({ "best", "offer", "list", "ready" }) do
			W.DriversSorted = real
			local got = text(W.DriverList.Sorted(order))
			W.DriversSorted = function() return real() end
			local want = text(W.DriverList.Sorted(order))
			if got ~= want then eq(got, want, order .. " after change " .. n) end
		end
	end
	W.DriversSorted = real
	T.clean(w)
end)

test("driver order: an open driver's tick among forty others costs under 60,000 instructions", function()
	local w, _, W = crowd(40, true)
	w:advance(3)
	for i = 1, 40 do local key, d = driverRow(w, i) W.drivers[key] = d end
	W.NetTick()
	local ops, kb = measure(1, function() for _ = 1, 10 do W.NetTick() end end)
	print(("driver order: tick %d instructions, %.1f KB"):format(ops / 10, kb / 10))
	ok(ops / 10 < 60000, "instructions a tick: " .. ops / 10)
	T.clean(w)
end)
