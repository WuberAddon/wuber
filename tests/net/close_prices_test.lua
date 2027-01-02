-- 2.9.8: close prices share the riders. When a rider picks a place, every free driver whose price in the order
-- (W.OrderPrice) is close to the cheapest counts as the same price. Close: the cheapest is rounded up to the next step (10
-- silver below 1 gold, 25 silver from 1 gold on; an exact step stays), and the band ends 1 gold above that or at 150 % of it,
-- whichever is less. Those in it stand by the rider's own steady number (W.TieRank), the dearer ones after them, cheapest
-- first. The lists a rider reads stay cheapest first.
-- What a rider gets is looked at from outside: W.DriverList.OpenFor and the booking (W.Booking).
--   the band    who shares and who does not, the edges to the copper, who sets the lowest price
--   steady      the order heard in changes nothing; one rider always gets the same driver
--   even        over many riders everybody in the band gets the same share (fixed names: the same numbers at every run)
--   as before   the gold mark older releases claim, WUBER HOUR, own word first, let down last, riders waiting, counts, the lists
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "close prices"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/lib/strangers.lua")
local ME, SPOT = T.TESTCHAR, "Ratchet"
local G = 10000 -- one gold in copper
local CLAIM = { [25] = "1", [34] = "1" } -- (2.6.3 to 4.2.0: "I have the gold mark, and a proof of it")

-- a driver's beacon, heard by whisper; o: price, state, dest, and f = { [D field] = value }
local function hear(w, r, name, o)
	if type(o) == "number" then o = { price = o } end
	if not w:player(name) then S.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(o.price), o.state or "open", "1", "4", r.W.VERSION
	f[13], f[14], f[16] = "0", "1", "1"
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
end

-- a rider who has heard these drivers: list of { name, price or o }, in this order
local function rider(list)
	local w = T.newWorld()
	local r = T.rider(w, ME, { money = 5000000 })
	T.settle(w)
	for _, e in ipairs(list) do hear(w, r, e[1], e[2]) end
	w:advance(1)
	for _, e in ipairs(list) do ok(r.W.drivers[r.W.Key(e[1])], "setup: heard " .. e[1]) end
	return w, r
end

-- the same client as another rider: the steady number is made from the rider's name
local function as(r, i) r.W.myKey = r.W.Key("Rider Number" .. i) end

local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end
local function offered(r, cap) return names(r.W.DriverList.OpenFor(SPOT, cap)) end

-- the booking asks the first three of the same order
local function planned(r)
	local out = {}
	for i, e in ipairs(r.W.Booking.Plan(SPOT).drivers) do out[i] = e.name end
	return table.concat(out, ",")
end

-- names in the order of this rider's steady number
local function byRank(r, list)
	local out = {}
	for i, n in ipairs(list) do out[i] = n end
	table.sort(out, function(a, b) return r.W.TieRank(r.W.Key(a)) < r.W.TieRank(r.W.Key(b)) end)
	return out
end

-- for 40 riders: exactly `band` in the rider's own order, then `after` as given; and the booking has its first three
local function shares(r, band, after, what)
	for i = 1, 40 do
		as(r, i)
		local want = byRank(r, band)
		for _, n in ipairs(after or {}) do want[#want + 1] = n end
		eq(offered(r), table.concat(want, ","), what .. ", rider " .. i)
		eq(planned(r), table.concat(want, ",", 1, math.min(3, #want)), what .. ", booking of rider " .. i)
	end
end

local function named(prefix, prices)
	local list, all = {}, {}
	for i, p in ipairs(prices) do
		all[i] = prefix .. " " .. string.char(64 + math.ceil(i / 26)) .. string.char(97 + (i - 1) % 26) .. "x"
		list[i] = { all[i], p }
	end
	return list, all
end

---------------------------------------------------------------------------
-- The band
---------------------------------------------------------------------------

local function band(what, prices, inBand)
	test("close prices: " .. what, function()
		local list, all = named("Driver", prices)
		local w, r = rider(list)
		local near, after = {}, {}
		for i, n in ipairs(all) do eq(r.W.OrderPrice(r.W.drivers[r.W.Key(n)]), prices[i], "setup: the price of " .. n) end
		for i, n in ipairs(all) do if i <= inBand then near[#near + 1] = n else after[#after + 1] = n end end
		shares(r, near, after, what)
		T.clean(w)
	end)
end
band("2g, 2g50 and 3g share, 5g after them", { 2 * G, 2.5 * G, 3 * G, 5 * G }, 3)
band("1g and 1g50 share, 2g after", { G, 1.5 * G, 2 * G }, 2)
band("5g and 6g share, 7g after", { 5 * G, 6 * G, 7 * G }, 2)
band("10g and 11g share, 15g after", { 10 * G, 11 * G, 15 * G }, 2)
-- (3.0.0: a very low fare, under 1g or under half of what is usual there, is last and sets no fare for the rest: tests/net/quiet_price_test.lua)
band("50s with 2g and 3g: those two share, 50s after them", { 2 * G, 3 * G, 0.5 * G }, 2)
band("1g10s with 2g and 3g: 1g10s always first, then the cheaper", { 1.1 * G, 2 * G, 3 * G }, 1)
band("edge of 150 %: 1g50 shares with 1g, a copper more does not", { G, 1.5 * G, 1.5 * G + 1 }, 2)
band("edge of 1 gold: 5g shares with 4g, a copper more does not", { 4 * G, 5 * G, 5 * G + 1 }, 2)
band("edge where both meet: 3g shares with 2g, a copper more does not", { 2 * G, 3 * G, 3 * G + 1 }, 2)
band("1g98s counts as 2g: 3g shares, a copper more does not", { 19800, 30000, 30001 }, 2)
band("1g99s99c counts as 2g: 3g shares, a copper more does not", { 19999, 30000, 30001 }, 2)
band("1g75s is a step: 2g62s50c shares, a copper more does not", { 17500, 26250, 26251 }, 2)
band("2g and a copper counts as 2g25s: 3g25s shares, a copper more does not", { 20001, 32500, 32501 }, 2)
band("51s counts as 60s: 90s shares, a copper more does not", { 5100, 9000, 9001 }, 2)
band("50s is a step: 75s shares, a copper more does not", { 5000, 7500, 7501 }, 2)
band("91s does not count as 1g: 1g50s and a copper more share, 91s after them", { 15000, 15001, 9100 }, 2)
band("1g and a copper counts as 1g25s: 1g87s50c shares, a copper more does not", { 10001, 18750, 18751 }, 2)
band("measured from the cheapest, no chain: 2g and 3g share, 4g and 5g after", { 2 * G, 3 * G, 4 * G, 5 * G }, 2)
band("one driver only", { 3 * G }, 1)

test("close prices: who cannot be offered does not set the lowest price (paused, elsewhere, hidden, only told of)", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 3 * G }, { "Paused Cx", { price = G, state = "paused" } },
		{ "Away Dx", { price = G, dest = "Orgrimmar" } }, { "Hidden Ex", G }, { "Told Fx", G } })
	r.W.HideDriver(r.W.Key("Hidden Ex"))
	r.W.drivers[r.W.Key("Told Fx")].told = true
	shares(r, { "Near Ax", "Near Bx" }, nil, "2g and 3g share")
	T.clean(w)
end)

test("close prices: a price limit still leaves out who asks more", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 2.5 * G }, { "Near Cx", 3 * G } })
	for i = 1, 40 do
		as(r, i)
		eq(offered(r, 2.5 * G), table.concat(byRank(r, { "Near Ax", "Near Bx" }), ","), "rider " .. i)
	end
	T.clean(w)
end)

test("close prices: a lowered price counts for the band once it has settled (W.OrderPrice)", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 3 * G }, { "Lowered Cx", 6 * G } })
	w:advance(120)
	hear(w, r, "Lowered Cx", 2 * G)
	w:advance(1)
	eq(r.W.OrderPrice(r.W.drivers[r.W.Key("Lowered Cx")]), 6 * G, "setup: the order still has the price before")
	shares(r, { "Near Ax", "Near Bx" }, { "Lowered Cx" }, "after the two")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Steady
---------------------------------------------------------------------------

test("close prices: ten and forty drivers: the same order whatever order they were heard in, and the same at every look", function()
	for _, n in ipairs({ 10, 40 }) do
		local prices = {}
		for i = 1, n do prices[i] = 2 * G + ((i * 7) % n) * math.floor(4 * G / n) end -- 2g to nearly 6g, all different
		local list, all = named("Many", prices)
		local near, after, price = {}, {}, {}
		for i, name in ipairs(all) do
			price[name] = prices[i]
			local to = prices[i] <= 3 * G and near or after
			to[#to + 1] = name
		end
		table.sort(after, function(a, b) return price[a] < price[b] end)
		ok(#near > 2 and #after > 2, "setup: some in the band, some after it")
		for _, step in ipairs({ 1, 3, n - 1, 7 }) do -- (each has no factor in common with 10 or 40: every driver once)
			local turned = {}
			for i = 1, n do turned[i] = list[(i * step) % n + 1] end
			local w, r = rider(turned)
			shares(r, near, after, n .. " drivers, heard by " .. step)
			as(r, 1)
			local first = offered(r)
			w:advance(5)
			for _ = 1, 5 do eq(offered(r), first, "the same rider asks again") end
			T.clean(w)
		end
	end
end)

---------------------------------------------------------------------------
-- Even
---------------------------------------------------------------------------

test("close prices: over 3,000 riders each of 2g, 2g, 2g50, 2g50 and six times 3g is first for a tenth of them", function()
	local list, all = named("Share", { 2 * G, 2 * G, 2.5 * G, 2.5 * G, 3 * G, 3 * G, 3 * G, 3 * G, 3 * G, 3 * G })
	local w, r = rider(list)
	local first = {}
	for i = 1, 3000 do
		as(r, i)
		local n = r.W.DriverList.OpenFor(SPOT)[1].name
		first[n] = (first[n] or 0) + 1
	end
	-- 300 each; chance alone moves that by about 16, so 90 is more than five times that (and the names are fixed)
	for i, n in ipairs(all) do
		local c = first[n] or 0
		ok(c >= 210 and c <= 390, n .. " at " .. list[i][2] .. ": first for " .. c .. " of 3,000, about 300 expected")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The booking
---------------------------------------------------------------------------

test("close prices: after a refusal the booking asks the next of the band, the dearer one last, and who refused stands last", function()
	local w = T.newWorld()
	local r = T.rider(w, ME)
	local price = { [T.ANA] = 3 * G, [T.BEA] = 2.5 * G, [T.CAL] = 2 * G, [T.BOB] = 5 * G }
	local client = {}
	for _, n in ipairs({ T.ANA, T.BEA, T.CAL, T.BOB }) do
		client[r.W.Key(n)] = T.driver(w, n, { spot = SPOT, netOnly = true })
		T.goOnline(client[r.W.Key(n)], { price = price[n] })
	end
	T.settle(w)
	local want = byRank(r, { T.ANA, T.BEA, T.CAL })
	want[4] = T.BOB
	ok(r.W.Booking.Start(SPOT), "setup: the booking starts")
	for i, n in ipairs(want) do
		local key = r.W.Key(n)
		eq(r.W.Booking.State().asking.key, key, "asked as number " .. i)
		w:advance(1)
		if i == 4 then break end
		local req = client[key].W.incoming[1]
		ok(req, "number " .. i .. " has the request")
		client[key].W.DeclineRequest(req.id, "busy")
		w:advance(1)
		if i == 1 then
			local now = r.W.DriverList.OpenFor(SPOT)
			eq(now[1].key, r.W.Key(want[2]), "a new pick starts with the next one")
			eq(now[4].key, key, "who refused is last, behind the dearer one too")
		end
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- As before
---------------------------------------------------------------------------

test("close prices: a driver whose older Wuber claims a gold mark is no exception: last when dearer than the band, one of the others within it", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 2 * G }, { "Marked Cx", { price = 5 * G, f = CLAIM } } })
	for i = 1, 40 do
		as(r, i)
		eq(offered(r), table.concat(byRank(r, { "Near Ax", "Near Bx" }), ",") .. ",Marked Cx", "rider " .. i)
	end
	T.clean(w)
	w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 2 * G }, { "Marked Cx", { price = 2 * G, f = CLAIM } } })
	for i = 1, 40 do
		as(r, i)
		eq(offered(r), table.concat(byRank(r, { "Near Ax", "Near Bx", "Marked Cx" }), ","), "at one price, rider " .. i)
	end
	T.clean(w)
end)

test("close prices: a WUBER HOUR driver is before a normal one at a close or lower price", function()
	local w = T.newWorld()
	local r = T.rider(w, ME)
	T.settle(w)
	r.env.GetGameTime = function() return 16, 50 end
	hear(w, r, "Hour Ax", { price = 6700, f = { [33] = "1" } })
	hear(w, r, "Near Bx", 6000)
	hear(w, r, "Near Cx", 6000)
	w:advance(1)
	eq(r.W.drivers[r.W.Key("Hour Ax")].wuberHour, true, "setup: the mark counts")
	for i = 1, 40 do
		as(r, i)
		eq(r.W.DriverList.OpenFor(SPOT)[1].name, "Hour Ax", "rider " .. i)
	end
	T.clean(w)
end)

test("close prices: a driver only told of is never before one heard first-hand", function()
	local w, r = rider({ { "Told Ax", 2 * G }, { "Heard Bx", 3 * G } })
	r.W.drivers[r.W.Key("Told Ax")].told = true
	for i = 1, 40 do
		as(r, i)
		eq(r.W.DriverList.OpenFor(SPOT)[1].name, "Heard Bx", "rider " .. i)
	end
	T.clean(w)
end)

-- (4.2.1) A driver with a rider or two ahead takes turns with the free ones. With more they stand behind, and so does a row that names more riders
-- waiting than ahead.
test("close prices: a driver with one or two riders ahead has their share of the band, one with three stands behind it", function()
	local w, r = rider({ { "Free Ax", 2 * G }, { "Free Bx", 3 * G }, { "Waiting Cx", { price = 2 * G, f = { [13] = 1, [28] = 1 } } },
		{ "Ahead Dx", { price = 2 * G, f = { [28] = 2 } } }, { "Only Ex", { price = 2 * G, f = { [13] = 1 } } }, { "Line Fx", { price = 2 * G, f = { [13] = 3 } } } })
	eq(r.W.drivers[r.W.Key("Waiting Cx")].queue, 1, "setup: one waiting")
	eq(r.W.drivers[r.W.Key("Ahead Dx")].ahead, 2, "setup: two ahead")
	eq(r.W.drivers[r.W.Key("Only Ex")].ahead, nil, "setup: one waiting, nobody ahead")
	eq(r.W.drivers[r.W.Key("Line Fx")].queue, 3, "setup: three waiting")
	shares(r, { "Free Ax", "Free Bx", "Waiting Cx", "Ahead Dx" }, { "Only Ex", "Line Fx" }, "one or two riders")
	T.clean(w)
end)

test("close prices: a count, a usual time, a crew and a mark without a proof move nobody", function()
	local w, r = rider({ { "Plain Ax", 2 * G }, { "Plain Bx", 2 * G },
		{ "Claims Cx", { price = 2 * G, f = { [8] = 3, [21] = 20, [22] = 900, [25] = "1" } } },
		{ "Claims Dx", { price = 5 * G, f = { [8] = 3, [21] = 10, [22] = 5000, [25] = "1" } } }, { "Plain Ex", 4 * G } })
	shares(r, { "Plain Ax", "Plain Bx", "Claims Cx" }, { "Plain Ex", "Claims Dx" }, "by the price alone")
	T.clean(w)
end)

test("close prices: the lists a rider reads stay cheapest first", function()
	local w, r = rider({ { "List Cx", 3 * G }, { "List Ax", 2 * G }, { "List Dx", 5 * G }, { "List Bx", 2.5 * G } })
	for i = 1, 40 do
		as(r, i)
		eq(names(r.W.UI.Drivers()), "List Ax,List Bx,List Cx,List Dx", "on the screen, rider " .. i)
		eq(names(r.W.DriversSorted()), "List Ax,List Bx,List Cx,List Dx", "the list behind it, rider " .. i)
	end
	T.clean(w)
end)
