-- Prices are compared to the copper. Only exact ties at the lowest eligible
-- fare share bookings. Keep the old rounding boundaries as regression cases.
-- lua tests/run.lua "close prices:"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")
local ME, SPOT = T.TESTCHAR, "Ratchet"
local G = 10000 -- one gold in copper

-- a driver's beacon, heard by whisper; o: price, state, dest, and f = { [D field] = value }
local function hear(w, r, name, o)
	if type(o) == "number" then o = { price = o } end
	if not w:player(name) then V.online(w, name) end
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
	local r = T.rider(w, ME)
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

-- The plan contains at most three drivers at the current minimum.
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

-- Check the complete offer order and the quoted subset independently.
local function shares(r, tied, after, what)
	for i = 1, 40 do
		as(r, i)
		local want = byRank(r, tied)
		eq(planned(r), table.concat(want, ",", 1, math.min(3, #want)), what .. ", booking of rider " .. i)
		for _, n in ipairs(after or {}) do want[#want + 1] = n end
		eq(offered(r), table.concat(want, ","), what .. ", rider " .. i)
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
-- Former band boundaries, in ascending order
---------------------------------------------------------------------------

local function boundary(what, prices)
	test("close prices: " .. what, function()
		local list, all = named("Driver", prices)
		local w, r = rider(list)
		local after = {}
		for i, n in ipairs(all) do eq(r.W.OrderPrice(r.W.drivers[r.W.Key(n)]), prices[i], "setup: the price of " .. n) end
		for i = 2, #all do after[#after + 1] = all[i] end
		shares(r, { all[1] }, after, what)
		T.clean(w)
	end)
end
boundary("2g beats 2g50, 3g and 5g", { 2 * G, 2.5 * G, 3 * G, 5 * G })
boundary("1g beats 1g50 and 2g", { G, 1.5 * G, 2 * G })
boundary("5g beats 6g and 7g", { 5 * G, 6 * G, 7 * G })
boundary("10g beats 11g and 15g", { 10 * G, 11 * G, 15 * G })
boundary("50s beats 2g and 3g", { 0.5 * G, 2 * G, 3 * G })
boundary("former 150 percent threshold", { G, 1.5 * G, 1.5 * G + 1 })
boundary("former one gold threshold", { 4 * G, 5 * G, 5 * G + 1 })
boundary("both former thresholds coincide", { 2 * G, 3 * G, 3 * G + 1 })
boundary("1g98s stays exact", { 19800, 30000, 30001 })
boundary("one copper below 2g", { 19999, 30000, 30001 })
boundary("1g75s stays exact", { 17500, 26250, 26251 })
boundary("one copper above 2g", { 20001, 32500, 32501 })
boundary("51s stays exact", { 5100, 9000, 9001 })
boundary("50s stays exact", { 5000, 7500, 7501 })
boundary("91s stays exact", { 9100, 15000, 15001 })
boundary("one gold increments", { 2 * G, 3 * G, 4 * G, 5 * G })
boundary("one copper separates the two lowest", { 5000, 5001, 5002 })
boundary("one driver only", { 3 * G })

test("close prices: who cannot be offered does not set the lowest price (paused, elsewhere, hidden, only told of)", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 3 * G }, { "Paused Cx", { price = G, state = "paused" } },
		{ "Away Dx", { price = G, dest = "Orgrimmar" } }, { "Hidden Ex", G }, { "Told Fx", G } })
	r.W.HideDriver(r.W.Key("Hidden Ex"))
	r.W.drivers[r.W.Key("Told Fx")].told = true
	shares(r, { "Near Ax" }, { "Near Bx" }, "the cheapest eligible driver")
	T.clean(w)
end)

test("close prices: a price limit still leaves out who asks more", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 2.5 * G }, { "Near Cx", 3 * G } })
	for i = 1, 40 do
		as(r, i)
		eq(offered(r, 2.5 * G), "Near Ax,Near Bx", "rider " .. i)
		eq(names(r.W.Booking.Plan(SPOT, 2.5 * G).drivers), "Near Ax", "minimum under the cap")
	end
	T.clean(w)
end)

test("close prices: a lowered price counts before the historical price settles", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 3 * G }, { "Lowered Cx", 6 * G } })
	w:advance(120)
	hear(w, r, "Lowered Cx", 2 * G)
	w:advance(1)
	eq(r.W.OrderPrice(r.W.drivers[r.W.Key("Lowered Cx")]), 6 * G, "setup: the order still has the price before")
	shares(r, { "Near Ax", "Lowered Cx" }, { "Near Bx" }, "the current fare joins the tie immediately")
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
			local to = prices[i] == 2 * G and near or after
			to[#to + 1] = name
		end
		table.sort(after, function(a, b) return price[a] < price[b] end)
		eq(#near, 1, "one cheapest driver")
		eq(#after, n - 1, "all other drivers cost more")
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

test("close prices: only the two drivers tied at 2g split the 3,000 riders", function()
	local list, all = named("Share", { 2 * G, 2 * G, 2.5 * G, 2.5 * G, 3 * G, 3 * G, 3 * G, 3 * G, 3 * G, 3 * G })
	local w, r = rider(list)
	local first = {}
	for i = 1, 3000 do
		as(r, i)
		local n = r.W.DriverList.OpenFor(SPOT)[1].name
		eq(n, byRank(r, { all[1], all[2] })[1], "rider " .. i .. " gets the tie winner")
		first[n] = (first[n] or 0) + 1
	end
	-- Two tied drivers expect 1,500 riders each, with a standard deviation of about 27.
	for i, n in ipairs(all) do
		local c = first[n] or 0
		if i <= 2 then
			ok(math.abs(c - 1500) <= 150, n .. ": first for " .. c .. " of 3,000, about 1,500 expected")
		else
			eq(c, 0, n .. " costs more and cannot win")
		end
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The booking
---------------------------------------------------------------------------

test("close prices: after each refusal the booking asks only the remaining tied drivers", function()
	local w = T.newWorld()
	local r = T.rider(w, ME)
	local price = { [T.ANA] = 2 * G, [T.BEA] = 2 * G, [T.CAL] = 2 * G, [T.BOB] = 5 * G }
	local client = {}
	for _, n in ipairs({ T.ANA, T.BEA, T.CAL, T.BOB }) do
		client[r.W.Key(n)] = T.driver(w, n, { spot = SPOT, netOnly = true })
		T.goOnline(client[r.W.Key(n)], { price = price[n] })
	end
	T.settle(w)
	local want = byRank(r, { T.ANA, T.BEA, T.CAL })
	ok(r.W.Booking.Start(SPOT), "setup: the booking starts")
	for i, n in ipairs(want) do
		local key = r.W.Key(n)
		eq(r.W.Booking.State().asking.key, key, "asked as number " .. i)
		w:advance(1)
		eq(r.W.Booking.State().maxCopper, 2 * G, "the limit remains the original quote")
		local req = client[key].W.incoming[1]
		ok(req, "number " .. i .. " has the request")
		client[key].W.DeclineRequest(req.id, "busy")
		w:advance(1)
		if i == 1 then
			local now = r.W.DriverList.OpenFor(SPOT)
			eq(now[1].key, r.W.Key(want[2]), "a new pick starts with the next one")
			eq(now[3].key, key, "who refused comes last among equal fares")
			eq(now[4].key, r.W.Key(T.BOB), "the dearer driver remains last")
		end
	end
	eq(r.W.Booking.State().active, false, "the quoted offers are exhausted")
	eq(client[r.W.Key(T.BOB)].W.incoming[1], nil, "no request to the dearer driver")
	eq(planned(r), table.concat(want, ","), "a new booking still uses only the lowest price")
	T.clean(w)
end)

test("close prices: a new booking still picks the single lowest fare after a refusal", function()
	local w, r = rider({ { T.ANA, 3 * G }, { T.BEA, 2.5 * G }, { T.CAL, 2 * G }, { T.BOB, 5 * G } })
	local W = r.W
	local first = W.Booking.Start(SPOT, 5 * G)
	eq(first.driver, T.CAL, "initial booking")
	w:advance(1)
	w:inject(T.CAL, W.Encode("N", first.id, "busy"), "WHISPER", r)
	w:advance(1)
	eq(W.Booking.State().active, false, "no dearer retry")
	eq(W.LetDown(W.Key(T.CAL)), true, "the refusal was recorded")
	eq(offered(r), table.concat({ T.CAL, T.BEA, T.ANA, T.BOB }, ","), "still in price order")
	eq(W.Booking.Start(SPOT, 5 * G).driver, T.CAL, "a new booking asks the same cheapest driver")
	w:advance(1)
	local sent = T.msgs(w, "R", ME)
	eq(#sent, 2, "one contact per booking")
	for _, e in ipairs(sent) do eq(e.target, T.CAL, "only the cheapest was contacted") end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- As before
---------------------------------------------------------------------------

test("close prices: a verified mark cannot promote a higher price", function()
	local w, r = rider({ { "Near Ax", 2 * G }, { "Near Bx", 2 * G }, { "Marked Cx", 5 * G } })
	V.mark(r.W, "Marked Cx")
	shares(r, { "Near Ax", "Near Bx" }, { "Marked Cx" }, "verified status")
	T.clean(w)
end)

test("close prices: Wuber Hour cannot promote a higher price", function()
	local w = T.newWorld()
	local r = T.rider(w, ME)
	T.settle(w)
	r.env.GetGameTime = function() return 16, 50 end
	hear(w, r, "Hour Ax", { price = 6700, f = { [33] = "1" } })
	hear(w, r, "Near Bx", 6000)
	hear(w, r, "Near Cx", 6000)
	w:advance(1)
	eq(r.W.drivers[r.W.Key("Hour Ax")].wuberHour, true, "setup: the mark counts")
	shares(r, { "Near Bx", "Near Cx" }, { "Hour Ax" }, "Wuber Hour")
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

test("close prices: a shorter queue wins only between drivers at the same fare", function()
	local w, r = rider({ { "Free Ax", 2 * G }, { "Free Bx", 3 * G }, { "Waiting Cx", { price = 2 * G, f = { [13] = 1 } } },
		{ "Ahead Dx", { price = 2 * G, f = { [28] = 1 } } } })
	eq(r.W.drivers[r.W.Key("Waiting Cx")].queue, 1, "setup: one waiting")
	eq(r.W.drivers[r.W.Key("Ahead Dx")].ahead, 1, "setup: one ahead")
	for i = 1, 40 do
		as(r, i)
		local list = r.W.DriverList.OpenFor(SPOT)
		local want = "Free Ax," .. table.concat(byRank(r, { "Waiting Cx", "Ahead Dx" }), ",")
		eq(names(list), want .. ",Free Bx", "the dearer free driver stays last, rider " .. i)
		eq(planned(r), want, "all three tied drivers may be asked")
		eq(#list, 4, "nobody is left out")
	end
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
