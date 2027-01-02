-- 2.9.8: whom Wuber offers when a rider picks a place: fares close to the cheapest count as one fare, and those drivers share
-- the riders evenly (Net/DriverList.lua shareCloseFares; W.DriverList.OpenFor, W.Booking.Plan).
--   close         at most 1 gold above the cheapest, and at most half as much again; dearer ones after them, the cheapest first.
--                 The cheapest counts as the next full step (10 silver below 1 gold, 25 silver from there on)
--   one rider     has the same driver first at every click (W.TieRank), and who is asked is who was shown
--   before that   as it was: heard first-hand, open, who let this player down last, WUBER HOUR
--   never         through a claim, the gold mark of an older release, a queue, a full group, a price lowered for a moment, over the limit
--   the lists     stay cheapest first
-- WUBER_CLOSE_SAY=1 prints the shares. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "298 close fares"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")
local ME, SPOT, LIMIT = T.TESTCHAR, "Ratchet", 100000
local HOUR = { [33] = "1" }
-- ten drivers at one place: two at 2g, two at 2g 50s, six at 3g
local TEN = { { "Two Aa", 20000 }, { "Two Bb", 20000 }, { "Half Aa", 25000 }, { "Half Bb", 25000 }, { "Three Aa", 30000 },
	{ "Three Bb", 30000 }, { "Three Cc", 30000 }, { "Three Dd", 30000 }, { "Three Ee", 30000 }, { "Three Ff", 30000 } }

local function say(w, r, name, price, o)
	o = o or {}
	if not w:player(name) then S.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(price), o.state or "open", "1", tostring(o.seats or 4), r.W.VERSION
	f[13], f[14], f[16] = tostring(o.queue or 0), "1", "1"
	if o.ahead then f[28] = tostring(o.ahead) end
	if o.claim then f[25], f[34] = "1", "1" end -- (2.6.3 to 4.2.0: "I have the gold mark, and a proof of it")
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
end
local function sayAll(w, r, list) for _, d in ipairs(list) do say(w, r, d[1], d[2], d[3]) end end
local function rider(seed, name)
	local w = T.newWorld({ seed = seed or 1 })
	local r = R.rider(w, name or ME, { rewrite = R.onLists, packed = true, turn = true })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	return w, r
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end
local function plan(r, cap) return r.W.Booking.Plan(SPOT, cap or LIMIT).drivers end
-- n riders who hear the same: only the rider's own name differs, and W.TieRank is all that depends on it.
-- fn(list) for each, with the whole offer; the share of the riders each driver is first for
local function riders(r, n, fn)
	local W, me, share = r.W, r.W.myKey, {}
	for i = 1, n do
		W.myKey = ("rider %s%d late"):format(string.char(97 + i % 26), i * 7919)
		local list = W.DriverList.OpenFor(SPOT, LIMIT)
		share[list[1].name] = (share[list[1].name] or 0) + 1 / n
		if fn then fn(list, i) end
	end
	W.myKey = me
	return share
end
local function at(list, name) for i, d in ipairs(list) do if d.name == name then return i end end end
-- the drivers who got a request, in order, each once; the fare of the last request
local function asked(w, who)
	local out, seen = {}, {}
	for _, e in ipairs(T.msgs(w, "R", who)) do
		if not seen[e.target] then seen[e.target], out[#out + 1] = true, e.target end
	end
	return out
end

test("298 close fares: two at 2g, two at 2g 50s, six at 3g: each of the ten has a fair share of the riders", function()
	local w, r = rider(1)
	sayAll(w, r, TEN)
	local share = riders(r, 1000)
	for _, d in ipairs(TEN) do
		local s = share[d[1]] or 0
		if os.getenv("WUBER_CLOSE_SAY") then print(("  %-9s %5d c  %4.1f %%"):format(d[1], d[2], 100 * s)) end
		ok(s >= 0.06 and s <= 0.14, ("%s at %d c is first for %.1f %% of the riders, a tenth is fair"):format(d[1], d[2], 100 * s))
	end
	T.clean(w)
end)

test("298 close fares: one of them a little cheaper pushes nobody out, a real cut does", function()
	-- the cheapest's fare, and how many of the ten share then
	for i, c in ipairs({ { 19800, 10 }, { 19999, 10 }, { 17501, 10 }, { 17500, 4 }, { 15000, 2 } }) do
		local w, r = rider(4 + i)
		for k, d in ipairs(TEN) do say(w, r, d[1], k == 1 and c[1] or d[2]) end
		local share, line = riders(r, 1000), {}
		for k, d in ipairs(TEN) do
			local s = share[d[1]] or 0
			line[k] = ("%d c %.1f %%"):format(k == 1 and c[1] or d[2], 100 * s)
			if k <= c[2] then ok(s >= 0.6 / c[2] and s <= 1.4 / c[2], ("one at %d c: %s has %.1f %%, a share is %.0f"):format(c[1], d[1], 100 * s, 100 / c[2]))
			else eq(s, 0, ("one at %d c: %s is not close"):format(c[1], d[1])) end
		end
		if os.getenv("WUBER_CLOSE_SAY") then print("  " .. table.concat(line, ", ")) end
		T.clean(w)
	end
end)

test("298 close fares: who shares and who comes after, three fares at a time", function()
	-- three fares and how many of them share; the rest after them, the cheapest first
	-- (3.0.0: 1g 10s for one far below, not 50s: under 1g a fare is very low and last, tests/net/quiet_price_test.lua)
	for i, c in ipairs({ { 10000, 15000, 20000, 2 }, { 20000, 25000, 30000, 3 }, { 20000, 30000, 50000, 2 }, { 50000, 60000, 70000, 2 },
		{ 100000, 110000, 150000, 2 }, { 11000, 20000, 30000, 1 } }) do
		local w, r = rider(140 + i)
		sayAll(w, r, { { "Fare Aa", c[1] }, { "Fare Bb", c[2] }, { "Fare Cc", c[3] } })
		local W, me, n, first = r.W, r.W.myKey, c[4], {}
		for k = 1, 300 do
			W.myKey = "rider " .. k * 7919 .. " late"
			local list = W.DriverList.OpenFor(SPOT, 200000)
			first[list[1].price] = (first[list[1].price] or 0) + 1 / 300
			for at = n + 1, 3 do eq(list[at].price, c[at], c[1] .. ": place " .. at) end
		end
		W.myKey = me
		for at = 1, n do ok((first[c[at]] or 0) > 0.7 / n, ("%d, %d, %d: %d c is first for %.2f"):format(c[1], c[2], c[3], c[at], first[c[at]] or 0)) end
		T.clean(w)
	end
end)

test("298 close fares: the edge to the copper: 1 gold above the cheapest's step, and never more than half as much again", function()
	-- (3.0.0: fares under 1g share between themselves only, so no edge here has 1g inside it)
	for i, c in ipairs({ { 20000, 30000 }, { 10000, 15000 }, { 60000, 70000 }, { 13000, 22500 }, { 5500, 9000 }, { 5000, 7500 }, { 40000, 50000 },
		{ 5100, 9000 }, { 11000, 18750 }, { 19800, 30000 }, { 20001, 32500 }, { 10001, 18750 } }) do
		local low, edge = c[1], c[2]
		local w, r = rider(10 + i)
		sayAll(w, r, { { "Low Aa", low }, { "Edge Aa", edge }, { "Over Aa", edge + 1 }, { "Over Bb", edge + 2 } })
		local share = riders(r, 200, function(list) eq(names({ list[3], list[4] }), "Over Aa,Over Bb", "from " .. low .. ": a copper over the edge: after them, the cheapest first") end)
		ok((share["Edge Aa"] or 0) > 0.35 and (share["Low Aa"] or 0) > 0.35, ("from %d: %d shares evenly (%.2f, %.2f)"):format(low, edge, share["Low Aa"] or 0, share["Edge Aa"] or 0))
		T.clean(w)
	end
end)

test("298 close fares: one driver far below everybody has every rider, one driver alone is offered, nobody is nobody", function()
	local w, r = rider(20)
	eq(#plan(r), 0, "nobody heard")
	say(w, r, "Three Aa", 30000)
	eq(names(plan(r)), "Three Aa", "one driver")
	say(w, r, "Two Aa", 25000)
	say(w, r, "Low Aa", 10000)
	riders(r, 100, function(list) eq(names(list), "Low Aa,Two Aa,Three Aa", "far below: the cheapest first, as before") end)
	T.clean(w)
end)

test("298 close fares: one rider has the same driver at every click, whatever the drivers say of themselves meanwhile", function()
	local w, r = rider(30)
	sayAll(w, r, TEN)
	local first = names(plan(r))
	for i = 1, 5 do
		w:advance(20)
		for k, d in ipairs(TEN) do say(w, r, d[1], d[2], { claim = k % 2 == 0, seats = 1 + (i + k) % 4, f = { [8] = 3, [26] = 10, [27] = 9000 + i } }) end
		eq(names(plan(r)), first, "click " .. i .. ": the same drivers, whatever they claim")
	end
	T.clean(w)
end)

-- (4.2.1) Protects: a rider is not sent to the end of a long line. (One or two riders ahead do not count since 4.2.1: the next test.)
test("298 close fares: riders waiting and nobody ahead, three waiting or a full group: never in with the free ones, and behind them", function()
	for i, o in ipairs({ { queue = 3 }, { queue = 1 }, { seats = 0 }, { seats = 0, ahead = 1 } }) do
		local w, r = rider(40 + i)
		sayAll(w, r, { { "Free Aa", 20000 }, { "Free Bb", 30000 }, { "Taken Aa", 25000, o }, { "Far Aa", 40000 } })
		riders(r, 200, function(list)
			ok(at(list, "Taken Aa") == 3, "case " .. i .. ": after both free ones, before the far dearer one: " .. names(list))
		end)
		T.clean(w)
	end
	-- the cheapest has a line: the free ones close to them go first now, evenly, then the cheapest with their queue
	local w, r = rider(44)
	sayAll(w, r, { { "Taken Aa", 20000, { queue = 3 } }, { "Free Aa", 25000 }, { "Free Bb", 30000 } })
	local share = riders(r, 300, function(list) eq(list[3].name, "Taken Aa", "behind the free ones") end)
	ok((share["Free Aa"] or 0) > 0.38 and (share["Free Bb"] or 0) > 0.38, "the free ones share evenly")
	T.clean(w)
end)

-- (4.2.1) A driver with a rider or two ahead keeps their share.
test("298 close fares: with one or two riders ahead a driver shares evenly with the free ones", function()
	for i, o in ipairs({ { ahead = 1 }, { ahead = 2 }, { ahead = 1, queue = 1 }, { ahead = 2, queue = 2 } }) do
		local w, r = rider(144 + i)
		sayAll(w, r, { { "Taken Aa", 20000, o }, { "Free Aa", 25000 }, { "Taken Bb", 30000, o }, { "Far Aa", 40000 } })
		local share = riders(r, 300, function(list) eq(list[4].name, "Far Aa", "the far dearer one last") end)
		for _, n in ipairs({ "Taken Aa", "Free Aa", "Taken Bb" }) do
			ok((share[n] or 0) > 0.24 and (share[n] or 0) < 0.43, ("case %d: %s is first for %.2f, a third is fair"):format(i, n, share[n] or 0))
		end
		T.clean(w)
	end
end)

test("298 close fares: a gold mark that an older release claims changes nothing: a dearer one is last, a close one only shares", function()
	local w, r = rider(50)
	sayAll(w, r, { { "Two Aa", 20000 }, { "Claim Aa", 30000, { claim = true } }, { "Gold Lock", 45000, { claim = true } } })
	local share = riders(r, 300, function(list) eq(list[3].name, "Gold Lock", "the dearer one last, for every rider") end)
	ok((share["Claim Aa"] or 0) > 0.38 and (share["Claim Aa"] or 0) < 0.62, "the claim neither helps nor harms: " .. tostring(share["Claim Aa"]))
	T.clean(w)
	w, r = rider(51)
	sayAll(w, r, { { "Two Aa", 20000 }, { "Gold Lock", 25000, { claim = true } } })
	share = riders(r, 300)
	ok((share["Gold Lock"] or 0) > 0.38 and (share["Gold Lock"] or 0) < 0.62, "one close to the cheapest has an even share: " .. tostring(share["Gold Lock"]))
	T.clean(w)
end)

test("298 close fares: a WUBER HOUR driver goes first and never sets the fare for the others, nor does a driver under the lowest fare, who is last", function()
	for i, o in ipairs({ { claim = true }, { f = HOUR } }) do
		local w, r = rider(55 + i)
		if o.f then r.env.GetGameTime = function() return 16, 30 end end -- (WUBER HOUR runs)
		sayAll(w, r, { { "First Aa", 6700, o }, { "Two Aa", 20000 }, { "Three Aa", 30000 } })
		if o.f then eq(row(r, "First Aa").wuberHour, true, "setup: wears the mark") end
		local second = {}
		riders(r, 300, function(list)
			eq(list[o.f and 1 or 3].name, "First Aa", "case " .. i .. ": the same place for everybody")
			local n = list[o.f and 2 or 1].name
			second[n] = (second[n] or 0) + 1 / 300
		end)
		ok((second["Three Aa"] or 0) > 0.38 and (second["Two Aa"] or 0) > 0.38, "case " .. i .. ": the next ones share evenly")
		T.clean(w)
	end
end)

test("298 close fares: the founder is first at the cheapest fare, as before, and only shares when dearer", function()
	local w, r = rider(60)
	sayAll(w, r, { { "Two Aa", 20000 }, { "Two Bb", 20000 }, { "Three Aa", 30000 } })
	row(r, "Two Bb").creator = true
	riders(r, 100, function(list) eq(list[1].name, "Two Bb", "at the cheapest fare") end)
	row(r, "Two Bb").creator = nil
	row(r, "Three Aa").creator = true
	local share = riders(r, 600)
	ok((share["Three Aa"] or 0) > 0.23 and (share["Three Aa"] or 0) < 0.43, "dearer: a third of the riders: " .. tostring(share["Three Aa"]))
	T.clean(w)
end)

test("298 close fares: a price lowered for a moment brings nobody in and pushes nobody out", function()
	local w, r = rider(70)
	local function all(p) sayAll(w, r, { { "Two Aa", 20000 }, { "Three Aa", 30000 }, { "Flap Aa", p } }) end
	all(50000)
	w:advance(90)
	for i, p in ipairs({ 20000, 50000, 5000, 50000, 10000 }) do
		all(p)
		w:advance(70)
		local share = riders(r, 200, function(list) eq(list[3].name, "Flap Aa", "beacon " .. i .. " at " .. p .. ": last") end)
		ok((share["Two Aa"] or 0) > 0.35 and (share["Three Aa"] or 0) > 0.35, "beacon " .. i .. ": the steady two share evenly")
	end
	T.clean(w)
end)

test("298 close fares: over the rider's own limit is never offered, whoever the cheapest is", function()
	local w, r = rider(80)
	sayAll(w, r, TEN)
	local list = r.W.DriverList.OpenFor(SPOT, 25000)
	eq(#list, 4, "four at or under 2g 50s")
	for _, d in ipairs(list) do ok(d.price <= 25000, d.name) end
	T.clean(w)
end)

test("298 close fares: only open drivers heard first-hand: a cheap one named by others does not set the fare", function()
	local w, r = rider(85)
	sayAll(w, r, { { "Two Aa", 20000 }, { "Three Aa", 30000 }, { "Told Aa", 5000 }, { "Busy Aa", 5000, { state = "busy" } } })
	row(r, "Told Aa").told = true
	local share = riders(r, 300, function(list) eq(at(list, "Told Aa"), nil, "a told one is not offered") eq(at(list, "Busy Aa"), nil, "nor a busy one") end)
	ok((share["Two Aa"] or 0) > 0.38 and (share["Three Aa"] or 0) > 0.38, "the two share evenly")
	for _, d in ipairs({ "Two Aa", "Three Aa" }) do
		local list = r.W.DriverList.Sorted("offer")
		ok(at(list, d) < at(list, "Told Aa") and at(list, d) < at(list, "Busy Aa"), d .. " before both in the whole order")
	end
	T.clean(w)
end)

test("298 close fares: with 10 and 40 drivers it is one order, whatever the list looked like before the sort", function()
	for _, n in ipairs({ 10, 40 }) do
		for seed = 1, 6 do
			local w, r = rider(90 + seed)
			local rnd = T.rng and T.rng(seed) or nil
			local x = seed * 7919 + n
			local function pick(k) x = (x * 16807) % 2147483647 return rnd and rnd(k) or x % k + 1 end
			for i = 1, n do
				say(w, r, ("Mixed %s%s"):format(string.char(65 + (i - 1) % 26), string.char(97 + math.floor((i - 1) / 26))), 5000 + 2500 * pick(20),
					{ ahead = pick(5) == 1 and pick(2) or nil, queue = pick(6) == 1 and pick(3) or 0, seats = pick(8) == 1 and 0 or 4, state = pick(7) == 1 and "busy" or "open", f = pick(9) == 1 and HOUR or nil })
			end
			local W = r.W
			local want, sorted = names(W.DriverList.Sorted("offer")), W.DriversSorted
			for turn = 1, 12 do
				W.DriversSorted = function()
					local list = sorted()
					for i = #list, 2, -1 do local j = pick(i) list[i], list[j] = list[j], list[i] end
					return list
				end
				eq(names(W.DriverList.Sorted("offer")), want, n .. " drivers, seed " .. seed .. ", turn " .. turn)
			end
			W.DriversSorted = sorted
			T.clean(w)
		end
	end
end)

test("298 close fares: the lists stay cheapest first", function()
	local w, r = rider(100)
	sayAll(w, r, TEN)
	for what, list in pairs({ price = r.W.DriversSorted(), ready = r.W.DriverList.Sorted("ready"), best = r.W.DriverList.Sorted("best"), screen = r.W.UI.Drivers() }) do
		eq(#list, 10, what)
		for i = 2, #list do ok(list[i - 1].price <= list[i].price, what .. ": place " .. i) end
	end
	T.clean(w)
end)

test("298 close fares: the tile shows the fare of the driver the click asks, for every rider", function()
	local seen = {}
	for i = 1, 8 do
		local name = "Rider " .. string.char(64 + i) .. "x"
		local w, r = rider(110 + i, name)
		sayAll(w, r, TEN)
		local said
		for _, pk in ipairs((r.W.Mod("UI.Rider.Home").pickWhereTiles(r.W.UI.Drivers()))) do
			if r.W.SamePlace(pk.place, SPOT) then said = pk.minPrice end
		end
		local first = plan(r)[1]
		ok(r.W.Booking.Start(SPOT, LIMIT), "setup: asked")
		w:advance(1)
		eq(names({ { name = asked(w, name)[1] } }), first.name, name .. ": the one shown is the one asked")
		local e = T.msgs(w, "R", name)
		eq(tonumber(T.fields(e[1])[5]), first.price, name .. ": at their real price")
		eq(said, first.price, name .. ": the tile said so before the click")
		seen[first.price] = true
		r.W.Booking.Cancel()
		T.clean(w)
	end
	ok(seen[25000] or seen[30000], "setup: a dearer driver was the one for some of them")
end)

test("298 close fares: no answer from the first: the next in line is asked as soon as before, nobody twice", function()
	local w, r = rider(130)
	sayAll(w, r, TEN)
	local list = plan(r)
	ok(r.W.Booking.Start(SPOT, LIMIT), "setup: asked")
	local STEP = r.W.Mod("Net.Base").NETK.BOOK_STEP
	w:advance(1)
	eq(#asked(w, ME), 1, "one at a time")
	w:advance(STEP)
	eq(table.concat(asked(w, ME), ","), list[1].name .. "," .. list[2].name, "after " .. STEP .. " s the second one shown")
	w:advance(STEP)
	eq(table.concat(asked(w, ME), ","), list[1].name .. "," .. list[2].name .. "," .. list[3].name, "then the third")
	w:advance(STEP * 5)
	local all, seen = asked(w, ME), {}
	for _, n in ipairs(all) do ok(not seen[n], n .. " once") seen[n] = true end
	sayAll(w, r, TEN)
	local now = plan(r)
	ok(now[1].name ~= list[1].name, "who did not answer is not first at the next click")
	T.clean(w)
end)
