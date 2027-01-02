-- 2.9.6: a lowered price settles before it counts for the order (Net/Beacons.lua W.OrderPrice).
--   the rule      for ten minutes a driver keeps the place of the highest price heard from them; a raise counts at once; time
--                 alone moves them when it is over, with one redraw; what is shown, asked and limited is the present price
--   every road    up and down, a little lower each time, another place, closing and opening, another realm type, the driver's
--                 own table, the community's channel, the WUBER HOUR mark: a lower price settles for ten minutes all the same
--   own word      nobody else's word gets into a driver's record, and no price of one ride does
--   at once       a driver who travelled, a slip put right, WUBER HOUR, a rider who has just logged in
--   the driver    the price hint and the board of places go by the same prices
--   the cost      records stay small and go; a list of 300 costs no more to sort
--   measured      one driver whose price moves, five steady ones, twenty riders: who is asked first
--                 (WUBER_SETTLE_SAY=1 prints the numbers)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 settled"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")
local ME, SPOT, FAR = T.TESTCHAR, "Ratchet", "Orgrimmar"
local MOVER, FAIR = "Moving Mm", { "Fair Ax", "Fair Bx" }

local function D(r, o)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(o.price or 5000), o.state or "open", "1", "4", r.W.VERSION
	f[13], f[14], f[16] = "0", "1", "1"
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	return "D~1~" .. table.concat(f, "~")
end
local function say(w, r, name, o)
	if type(o) == "number" then o = { price = o } end
	if not w:player(name) then S.online(w, name) end
	w:inject(name, D(r, o), o.chat or "WHISPER", r)
end
local function rider(seed, name, opts)
	local w = T.newWorld({ seed = seed or 1 })
	opts = opts or {}
	opts.rewrite, opts.packed, opts.turn = R.onLists, true, true
	local r = R.rider(w, name or ME, opts)
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	-- (the fares here are 2.9.6's, from 50s on. Version 3 puts a fare under W.MIN_PRICE after the others, tests/net/quiet_price_test.lua:
	-- with the lowest fare back at 50s only the rule under test orders them. The same at version 3's own fares: the last test)
	r.W.MIN_PRICE = 5000
	r.W.DriverList.CLOSE_FARE = 0 -- (2.9.8: here every copper counts; who shares close fares: tests/v2961/close_fares_test.lua)
	T.settle(w)
	return w, r
end
local function setClock(r, h, m) r.env.GetGameTime = function() return h, m end end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end
-- a driver's place, the same in every order of the rider's Wuber, or the orders where it is not
local function place(r, name)
	local W = r.W
	local plan = {}
	for i, e in ipairs(W.Booking.Plan(SPOT, 1000000).drivers) do plan[i] = e.driver end
	local at, bad = nil, {}
	for what, list in pairs({ price = W.DriversSorted(), ready = W.DriverList.Sorted("ready"), best = W.DriverList.Sorted("best"),
		screen = W.UI.Drivers(), open = W.DriverList.OpenFor(SPOT), plan = plan }) do
		local n = 0
		for i, d in ipairs(list) do if d.name == name then n = i end end
		if at and n ~= at then bad[#bad + 1] = what .. " " .. n end
		at = at or n
	end
	return #bad == 0 and at or (tostring(at) .. ", but " .. table.concat(bad, ", "))
end
-- the usual scene: two steady drivers at 80s and 90s, and one at 1g 20s who has been there for a while
local function scene(seed, o)
	local w, r = rider(seed, nil, o)
	local s = { w = w, r = r }
	function s.fair() say(w, r, FAIR[1], 8000) say(w, r, FAIR[2], 9000) end
	function s.say(p) say(w, r, MOVER, p) end
	function s.place() return place(r, MOVER) end
	-- secs of game time; the steady ones are heard every minute, the third says what each(second) gives, every step s
	function s.play(secs, step, each)
		for t = step or 60, secs, step or 60 do
			w:advance(step or 60)
			if t % 60 == 0 then s.fair() end
			local p = each and each(t)
			if p then s.say(p) end
		end
	end
	s.fair()
	s.say(o and o.start or 12000)
	s.play(120, 60, function() return o and o.start or 12000 end)
	return s
end

---------------------------------------------------------------------------
-- The rule
---------------------------------------------------------------------------

test("296 settled: a lowered price is shown and asked at once and counts for the order ten minutes later, in every list", function()
	local s = scene(1)
	local W = s.r.W
	eq(s.place(), 3, "setup: the dearest is last")
	s.say(5000)
	eq(s.place(), 3, "lowered: still last")
	eq(W.UI.Driver(W.Key(MOVER)).price, 5000, "the row shows the present price")
	eq(W.OrderPrice(row(s.r, MOVER)), 12000, "the order has the one before")
	eq(W.OrderPrice(W.UI.Driver(W.Key(MOVER))), 12000, "from a screen's view of the row too")
	ok(W.Prominence(row(s.r, MOVER)) < W.Prominence(row(s.r, FAIR[2])), "their pin and card glow as before")
	eq(W.LowerFare(row(s.r, MOVER), row(s.r, FAIR[1])), false, "the fare to name is the steady one's")
	local n, from = W.Map.DriversTo({ name = SPOT })
	eq(n .. " " .. from, "3 8000", "the map counts all three and names that fare too")
	s.play(540, 60, function() return 5000 end)
	eq(s.place(), 3, "nine minutes later: still")
	s.play(120, 60, function() return 5000 end)
	eq(s.place(), 1, "eleven minutes later: first")
	eq(row(s.r, MOVER).orderPrice, nil, "nothing is left on the row")
	-- the request asks for the present price
	s.say(12000)
	s.say(5000)
	W.RequestRide(W.Key(MOVER))
	s.w:advance(1)
	local e = T.msgs(s.w, "R", ME)
	eq(tonumber(T.fields(e[#e])[5]), 5000, "asked for at the present price")
	T.clean(s.w)
end)

test("296 settled: a raise counts at once", function()
	local s = scene(2, { start = 5000 })
	eq(s.place(), 1, "setup: the cheapest is first")
	s.say(8500)
	eq(s.place(), 2, "raised: between the two")
	s.say(20000)
	eq(s.place(), 3, "and again: last")
	T.clean(s.w)
end)

test("296 settled: time alone moves the driver when it is over: one redraw then, none before", function()
	local s = scene(3, { screenW = 1365, screenH = 768, saved = { Wuber = { coach = false } } })
	local w, r = s.w, s.r
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	r.W.UI.Show("home")
	s.fair()
	s.say(5000)
	local from = w.time
	s.play(480, 60, function() return 5000 end)
	-- from here on nobody says anything any more (a row heard by whisper stays eleven minutes)
	w.addonLog = {}
	for _, n in ipairs({ MOVER, FAIR[1], FAIR[2] }) do w.ghosts[n:lower()] = true end
	w:advance(from + 590 - w.time)
	local fired, at = 0, nil
	r.W.Listen("DRIVERS", function() fired, at = fired + 1, w.time end)
	eq(s.place(), 3, "ten seconds before: last")
	w:advance(9.5)
	eq(fired, 0, "nothing is told before")
	w:advance(2)
	eq(fired, 1, "the lists are told once")
	ok(at - from >= 600 and at - from < 602, "at " .. (at - from) .. " s")
	eq(s.place(), 1, "first now")
	w:advance(1)
	r.W.UI.RefreshNow()
	eq(r.W.UI.Drivers()[1].name, MOVER, "on the screen too")
	w:advance(20)
	eq(fired, 1, "and nothing more after it")
	T.clean(w)
end)

test("296 settled: a price limit goes by the present price", function()
	local s = scene(4)
	s.say(5000)
	eq(names(s.r.W.DriverList.OpenFor(SPOT, 6000)), MOVER, "under the limit now: offered")
	eq(names(s.r.W.DriverList.OpenFor(SPOT, 8500)), FAIR[1] .. "," .. MOVER, "behind the steady one")
	s.say(12000)
	eq(names(s.r.W.DriverList.OpenFor(SPOT, 8500)), FAIR[1], "over it again: not offered")
	T.clean(s.w)
end)

test("296 settled: at the same price in the order nothing but the usual rules decides, a gold mark that an older release claims neither; the lower present price is no help", function()
	local firsts = 0
	for seed = 1, 6 do
		local w, r = rider(seed, "Rider " .. string.char(64 + seed) .. "x")
		local all = { MOVER, "Fair Ax", "Fair Bx", "Fair Cx", "Fair Dx" }
		for _, n in ipairs(all) do say(w, r, n, 9000) end
		w:advance(120)
		local before = names(r.W.DriversSorted())
		say(w, r, MOVER, 8900)
		for _, list in ipairs({ r.W.DriversSorted(), r.W.UI.Drivers(), r.W.DriverList.Sorted("best"), r.W.DriverList.Sorted("ready") }) do
			eq(names(list), before, "rider " .. seed .. ": the same order as before")
		end
		if r.W.DriversSorted()[1].name == MOVER then firsts = firsts + 1 end
		say(w, r, "Fair Cx", { price = 9000, f = { [25] = "1", [34] = "1" } })
		eq(names(r.W.DriverList.Sorted("best")), before, "the claim changes nothing at one price in the order")
		T.clean(w)
	end
	ok(firsts < 6, "the lowered one is not first for everybody")
end)

test("296 settled: the small cards and the news of favourites take the steady one of two", function()
	local s = scene(7)
	local w, r = s.w, s.r
	local W = r.W
	-- the card at a flight master's map, with both pins alike (Prominence has the settled price in it already)
	s.say(5000)
	local alike, cant = W.UI.Prominence, W.FlightUnreachable
	W.UI.Prominence, W.FlightUnreachable = function() return 0.5 end, function() return true end
	eq(W.Mod("UI.Bird").Pick().name, FAIR[1], "the card names the steady one")
	W.UI.Prominence, W.FlightUnreachable = alike, cant
	-- two favourites who open at the same moment
	local got
	W.Listen("FAV_ONLINE", function(d, _, all) got = d.name .. " of " .. #all end)
	W.ToggleFav(MOVER)
	W.ToggleFav(FAIR[1])
	say(w, r, MOVER, { price = 5000, state = "paused" })
	say(w, r, FAIR[1], { price = 8000, state = "paused" })
	w:advance(5)
	local fighting = true
	r.env.InCombatLockdown = function() return fighting end
	s.say(5000)
	s.fair()
	w:advance(15)
	fighting = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(1)
	eq(got, FAIR[1] .. " of 2", "the news names the steady one")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- By every road
---------------------------------------------------------------------------

test("296 settled: up and down every five seconds for twenty minutes is never first, nor right after", function()
	local s = scene(10)
	local high, firsts = false, 0
	s.play(1200, 5, function() high = not high return high and 12000 or 5000 end)
	for _ = 1, 60 do
		s.play(5, 5, function() high = not high return high and 12000 or 5000 end)
		if s.place() ~= 3 then firsts = firsts + 1 end
	end
	eq(firsts, 0, "looks with a better place than their higher price has")
	s.say(5000)
	s.play(540, 60, function() return 5000 end)
	eq(s.place(), 3, "then steady: nine minutes later still last")
	s.play(120, 60, function() return 5000 end)
	eq(s.place(), 1, "and after ten steady minutes first, as anybody")
	T.clean(s.w)
end)

test("296 settled: a little lower every few seconds counts as the price of ten minutes ago, and stays a short record", function()
	local s = scene(11, { start = 20000 })
	local at, price = {}, 20000
	for t = 5, 1800, 5 do
		s.w:advance(5)
		price = math.max(5000, price - 40)
		at[t] = price
		s.say(price)
		if t % 60 == 0 then s.fair() end
		local then_ = at[t - 600]
		if then_ then
			local now = s.r.W.OrderPrice(row(s.r, MOVER))
			ok(now >= math.max(then_ - 40, 5000) and now <= (at[t - 665] or 20000), t .. " s: " .. now .. ", ten minutes ago " .. then_)
		end
		ok(#(s.r.W.fallback.prices[s.r.W.Key(MOVER)]) <= 13, "a dozen older prices at most")
	end
	T.clean(s.w)
end)

test("296 settled: closing and opening, pausing, a loading screen or a new session of the driver change nothing", function()
	local s = scene(12)
	local w, r = s.w, s.r
	w:inject(MOVER, "X~1", "WHISPER", r)
	eq(row(r, MOVER), nil, "setup: closed")
	w:advance(5)
	s.say(5000)
	eq(s.place(), 3, "closed and open again at a lower price")
	s.say({ price = 5000, state = "paused" })
	w:advance(5)
	s.say(5000)
	eq(s.place(), 3, "paused and open")
	-- away for eight minutes (their row may go in the meantime), then back
	w:inject(MOVER, "X~1", "WHISPER", r)
	for _ = 1, 8 do w:advance(60) s.fair() end
	s.say(4000 + 1000)
	eq(s.place(), 3, "eight minutes away: still")
	s.play(180, 60, function() return 5000 end)
	eq(s.place(), 1, "ten minutes after the lower price was first heard")
	-- below the network's lowest fare: no price at all
	s.play(180, 60, function() return 12000 end) -- (longer than a slip)
	s.say(10)
	eq(row(r, MOVER), nil, "setup: not shown")
	s.say(5000)
	eq(s.place(), 3, "back with a price that counts: last")
	T.clean(w)
end)

test("296 settled: another place is a new start once in ten minutes, and coming back is none", function()
	local s = scene(13)
	local w, r = s.w, s.r
	-- there and back
	s.say({ price = 5000, dest = FAR })
	eq(r.W.OrderPrice(row(r, MOVER)), 5000, "a place they were not at: the price they come with")
	w:advance(5)
	s.say(5000)
	eq(s.place(), 3, "back at once at a lower price: the old one counts")
	-- the same, with the old price said at the other place first
	s = scene(14)
	s.say({ price = 12000, dest = FAR })
	s.w:advance(5)
	s.say({ price = 5000, dest = FAR })
	s.w:advance(5)
	s.say(5000)
	eq(s.place(), 3, "lowered over there and back")
	-- ... or a higher one
	s = scene(15)
	s.say({ price = 30000, dest = FAR })
	s.w:advance(5)
	s.say({ price = 5000, dest = FAR })
	s.w:advance(5)
	s.say(5000)
	eq(s.place(), 3, "raised and lowered over there and back")
	-- through several places, and by names of one place
	for i, trip in ipairs({ { FAR, "Crossroads", "Undercity", SPOT }, { "ratchet", "RATCHET" }, { "Nowhere At All", SPOT } }) do
		s = scene(15 + i)
		for _, dest in ipairs(trip) do
			s.w:advance(5)
			s.say({ price = 5000, dest = dest })
		end
		eq(s.place(), 3, "trip " .. i .. ": " .. table.concat(trip, ", "))
		T.clean(s.w)
	end
	-- back and forth all evening
	s = scene(19)
	local there, better = false, 0
	for _ = 1, 240 do
		s.w:advance(5)
		there = not there
		s.fair()
		s.say({ price = there and 12000 or 5000, dest = there and FAR or SPOT })
		if not there and s.r.W.OrderPrice(row(s.r, MOVER)) < 12000 then better = better + 1 end
	end
	eq(better, 0, "looks where the lower price counted here")
	T.clean(s.w)
end)

test("296 settled: a word that names another realm type, or comes by another road, settles the same", function()
	local s = scene(20, { })
	local w, r = s.w, s.r
	r.W.RulesetKnown = function() return "EU-PvE" end
	s.say({ price = 5000, f = { [29] = "B" } })
	eq(row(r, MOVER), nil, "setup: another realm type is not listed")
	eq(r.W.fallback.prices[r.W.Key(MOVER)].price, 12000, "and its price is not theirs here")
	s.say({ price = 5000, f = { [29] = "A" } })
	eq(s.place(), 3, "back: last")
	-- by whisper and over the channel in turn
	s = scene(21)
	for i = 1, 40 do
		s.w:advance(5)
		s.fair()
		s.say({ price = i % 2 == 0 and 5000 or 12000, chat = i % 2 == 0 and "CHANNEL" or "WHISPER" })
		eq(s.place(), 3, "round " .. i)
	end
	T.clean(s.w)
end)

test("296 settled: a driver's own row in their own table is their word too", function()
	local s = scene(22)
	local w, r = s.w, s.r
	r.W.UI.Toggle(true)
	-- they answer every table question with an own row at a lower price, and never say it in a beacon
	local seen, told = 0, false
	for t = 1, 300 do
		w:advance(1)
		if t % 60 == 0 then s.fair() end
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = seen + 1, #qs do
			local _, _, f = r.W.Decode(qs[i].text)
			if qs[i].target == MOVER and f and f[5] == "l" then
				local fields = r.W.Mod("Net.RingList").buildZ("f", { { name = MOVER, state = "o", price = 5000, age = 0, mark = 1 } }, nil, SPOT)
				w:inject(MOVER, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
			end
		end
		seen = #qs
		local d = row(r, MOVER)
		if d and d.price == 5000 then
			told = true
			eq(s.place(), 3, "the lower price came in a table, " .. t .. " s")
		end
	end
	ok(told, "setup: their own row was taken")
	T.clean(w)
end)

test("296 settled: the community's channel settles the same, and a namesake there leaves nothing behind", function()
	local s = scene(23)
	local w, r = s.w, s.r
	local function far(name, price) -- (as Net.Inbox hands on a D of that channel)
		local f = {}
		for i = 1, 34 do f[i] = "" end
		f[1], f[2], f[3], f[4], f[5], f[7] = SPOT, "1413", "500", "500", tostring(price), "open"
		f[8], f[9], f[11], f[13], f[16] = "1", "4", r.W.VERSION, "0", "1"
		r.W.Mod("Net.Beacons").heardBeacon(name, name, r.W.Key(name), f, "1", "CHANNEL", true)
	end
	far(MOVER, 5000)
	eq(row(r, MOVER).price, 5000, "setup: the row has the price from there")
	eq(s.place(), 3, "lowered over there only: last")
	s.say(5000)
	eq(s.place(), 3, "then here: last")
	-- somebody of a steady driver's name asks a fortune in another world
	far(FAIR[1], 990000)
	w:advance(1)
	s.fair()
	eq(place(r, FAIR[1]), 1, "their next word here: first as before")
	-- a name known from there alone starts anew with its first word here
	far("New Nn", 990000)
	w:advance(120)
	far("New Nn", 990000)
	say(w, r, "New Nn", 6000)
	eq(r.W.OrderPrice(row(r, "New Nn")), 6000, "the price from there does not count here")
	eq(place(r, "New Nn"), 1, "and they stand at their own")
	-- and one who is only heard there settles like anybody
	far("Only Oo", 30000)
	w:advance(120)
	s.fair()
	far("Only Oo", 5500)
	eq(r.W.OrderPrice(row(r, "Only Oo")), 30000, "heard there alone: the same rule")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A driver's own word alone
---------------------------------------------------------------------------

test("296 settled: nobody else puts a price into a driver's record: tables, a told row, a row that was theirs", function()
	local w, r = rider(30)
	local W = r.W
	local function fair() say(w, r, FAIR[1], 8000) say(w, r, FAIR[2], 9000) say(w, r, "Tia Teller", 9500) end
	fair()
	W.UI.Toggle(true)
	local seen = 0
	for t = 1, 240 do
		w:advance(1)
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = seen + 1, #qs do
			local to = qs[i].target
			if to == "Tia Teller" then
				local rows = {}
				for _, n in ipairs({ FAIR[1], "Unheard Uu" }) do rows[#rows + 1] = { name = n, state = "o", price = 990000, age = 0, mark = 1 } end
				w:inject(to, W.Encode("Z", unpack(W.Mod("Net.RingList").buildZ("f", rows, nil, SPOT))), "WHISPER", r)
				say(w, r, to, 9500)
			elseif to == FAIR[1] then say(w, r, to, 8000)
			elseif to == FAIR[2] then say(w, r, to, 9000) end
		end
		seen = #qs
	end
	fair()
	eq(place(r, FAIR[1]), 1, "a table that calls them dear: first as before")
	eq(W.fallback.prices[W.Key("Unheard Uu")], nil, "no record of a driver only told of")
	say(w, r, "Unheard Uu", 6000)
	eq(place(r, "Unheard Uu"), 1, "their own first word counts, whatever was told")
	-- a row of theirs that others' word may change for a while (they closed, a table said)
	local d = row(r, FAIR[1])
	d.told, d.price = true, 990000
	fair()
	eq(row(r, FAIR[1]).told, nil, "setup: heard themselves again")
	eq(place(r, FAIR[1]), 2, "as before, after the new one")
	for key, rec in pairs(W.fallback.prices) do
		eq(#rec, 0, key .. ": no older price")
		ok(rec.price < 10000, key .. ": " .. rec.price)
	end
	T.clean(w)
end)

test("296 settled: the price of one ride (a deal, a ride on the house) is no price of the driver", function()
	for i, price in ipairs({ "5000", "0", "7000" }) do
		local s = scene(30 + i, { start = 7000 })
		local w, r = s.w, s.r
		eq(s.place(), 1, "setup: first")
		r.W.RequestRide(r.W.Key(MOVER))
		w:advance(1)
		local e = T.msgs(w, "R", ME)
		w:inject(MOVER, r.W.Encode("A", T.fields(e[#e])[3], price, MOVER, MOVER), "WHISPER", r)
		w:advance(1)
		eq(r.W.ride.state, "accepted", "setup: accepted")
		local rec = r.W.fallback.prices[r.W.Key(MOVER)]
		eq(rec.price .. " " .. #rec, "7000 0", "the record as before")
		r.W.CancelRide()
		eq(row(r, MOVER).price, 7000, "their price")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- What counts at once
---------------------------------------------------------------------------

test("296 settled: a driver who has travelled may have another price there at once, also if it is set on arrival", function()
	local s = scene(40)
	local w, r = s.w, s.r
	s.say({ price = 12000, dest = FAR })
	w:advance(40)
	s.say({ price = 5000, dest = FAR })
	eq(r.W.OrderPrice(row(r, MOVER)), 5000, "40 s after they arrived")
	w:advance(20)
	s.say({ price = 12000, dest = FAR })
	w:advance(20)
	s.say({ price = 5000, dest = FAR })
	eq(r.W.OrderPrice(row(r, MOVER)), 12000, "up and down there: settles like anywhere")
	-- eleven minutes there, then on to the next place
	for _ = 1, 11 do w:advance(60) s.say({ price = 12000, dest = FAR }) end
	s.say(5000)
	s.fair()
	eq(s.place(), 1, "back after eleven minutes: another trip, another price")
	T.clean(w)
end)

test("296 settled: a slip put right within a minute is forgotten once; the price before it still counts", function()
	-- 70s, typed 10g, meant 60s
	local s = scene(41, { start = 7000 })
	s.say(100000)
	eq(s.place(), 3, "the wrong price counts while it stands")
	s.w:advance(15)
	s.say(6000)
	eq(s.r.W.OrderPrice(row(s.r, MOVER)), 7000, "put right: where they were")
	eq(s.place(), 1, "first as before")
	-- the same again within ten minutes: no slip any more
	s.w:advance(60)
	s.fair()
	s.say(100000)
	s.w:advance(15)
	s.say(6000)
	eq(s.place(), 3, "the second time it settles")
	-- the first price ever heard
	s = scene(42)
	say(s.w, s.r, "New Nn", 100000)
	s.w:advance(20)
	say(s.w, s.r, "New Nn", 6000)
	eq(place(s.r, "New Nn"), 1, "a new driver's first price, put right")
	-- not a slip: it stood for longer
	s = scene(43, { start = 7000 })
	s.say(100000)
	s.play(120, 60, function() return 100000 end)
	s.say(6000)
	eq(s.place(), 3, "two minutes at the high price: it settles")
	-- a high price in between changes nothing for the one before it
	s = scene(44)
	s.say(100000)
	s.w:advance(5)
	s.say(5000)
	eq(s.r.W.OrderPrice(row(s.r, MOVER)), 12000, "the price before the slip counts")
	eq(s.place(), 3, "last as before")
	T.clean(s.w)
end)

test("296 settled: a rider who has just logged in goes by the present prices, and nothing is saved", function()
	local s = scene(45)
	s.say(5000)
	eq(s.place(), 3, "setup: it settles for a rider who knew them")
	local function dump(t, seen)
		local out = {}
		seen = seen or {}
		if seen[t] then return "" end
		seen[t] = true
		for k, v in pairs(t) do out[#out + 1] = tostring(k) .. "=" .. (type(v) == "table" and dump(v, seen) or tostring(v)) end
		return table.concat(out, ";")
	end
	local saved = dump(s.r.env.WuberDB)
	for _, word in ipairs({ "orderPrice", "hourPrices", "calm", "till" }) do eq(saved:find(word .. "=", 1, true), nil, word .. " in the saved data") end
	local w, r = rider(46)
	say(w, r, FAIR[1], 8000)
	say(w, r, MOVER, 5000)
	eq(place(r, MOVER), 1, "new here: the present price")
	T.clean(w)
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- WUBER HOUR
---------------------------------------------------------------------------

local MARK = { [33] = "1" }

test("296 settled hour: everybody who drops to the hour's price counts with it at once, and nothing is left when it is over", function()
	local s = scene(50, { })
	local w, r = s.w, s.r
	setClock(r, 16, 15)
	local function hour(name, price) say(w, r, name, { price = price or 6700, f = MARK }) end
	setClock(r, 16, 20)
	hour(MOVER) hour(FAIR[2])
	say(w, r, FAIR[1], 8000)
	eq(r.W.OrderPrice(row(r, MOVER)), 6700, "from 1g 20s to the hour's price at once")
	eq(r.W.OrderPrice(row(r, FAIR[2])), 6700, "the other one too")
	eq(r.W.DriversSorted()[3].name, FAIR[1], "both before the one without the hour")
	-- the hour goes by
	for m = 21, 59 do setClock(r, 16, m) w:advance(60) hour(MOVER) hour(FAIR[2]) say(w, r, FAIR[1], 8000) end
	for m = 0, 19 do setClock(r, 17, m) w:advance(60) hour(MOVER) hour(FAIR[2]) say(w, r, FAIR[1], 8000) end
	setClock(r, 17, 20)
	s.say(12000)
	s.fair()
	eq(place(r, FAIR[1]) .. place(r, FAIR[2]) .. s.place(), "123", "over: everybody where they were before")
	eq(row(r, FAIR[2]).orderPrice, nil, "with nothing held")
	-- and a lower price than before the hour settles like any other
	s.say(5000)
	eq(s.place(), 3, "lower than before the hour: it settles")
	s.play(660, 60, function() return 5000 end)
	eq(s.place(), 1, "ten minutes later it counts")
	T.clean(w)
end)

test("296 settled hour: a price below the hour's settles in the hour as well; the mark switched on and off wins nothing", function()
	local s = scene(51)
	local w, r = s.w, s.r
	setClock(r, 16, 20)
	local function hour(name, price) say(w, r, name, { price = price, f = MARK }) end
	local function others() hour(FAIR[1], 6700) hour(FAIR[2], 6700) end
	others()
	hour(MOVER, 6700)
	w:advance(10)
	local before = names(r.W.DriversSorted())
	hour(MOVER, 6600)
	eq(r.W.OrderPrice(row(r, MOVER)), 6700, "a silver under the hour's price: as the others")
	eq(names(r.W.DriversSorted()), before, "the order of before")
	for i = 1, 30 do
		w:advance(5)
		others()
		if i % 3 == 0 then s.say(12000) elseif i % 3 == 1 then hour(MOVER, 5000) else hour(MOVER, 6700) end
		ok(r.W.OrderPrice(row(r, MOVER)) >= 6700, "round " .. i)
	end
	hour(MOVER, 5000)
	for _ = 1, 11 do w:advance(60) others() hour(MOVER, 5000) end
	eq(r.W.OrderPrice(row(r, MOVER)), 5000, "ten steady minutes at 50s: it counts")
	-- the first word with the mark is already below the hour's price
	s = scene(52)
	setClock(s.r, 16, 20)
	say(s.w, s.r, MOVER, { price = 5000, f = MARK })
	eq(s.r.W.OrderPrice(row(s.r, MOVER)), 6700, "one who was dearer: at the hour's price")
	-- one who stood below it before stays there
	s = scene(53, { start = 5000 })
	setClock(s.r, 16, 20)
	say(s.w, s.r, MOVER, { price = 5000, f = MARK })
	eq(s.r.W.OrderPrice(row(s.r, MOVER)), 5000, "one who was there before: at their own")
	T.clean(s.w)
end)

test("296 settled hour: when the mark goes before the driver speaks, the row stands where it did before the hour", function()
	local s = scene(54)
	local w, r = s.w, s.r
	setClock(r, 17, 19)
	s.say({ price = 6700, f = MARK })
	eq(r.W.OrderPrice(row(r, MOVER)), 6700, "in the hour")
	setClock(r, 17, 21)
	w:advance(12)
	eq(row(r, MOVER).wuberHour, nil, "setup: the mark went")
	s.fair()
	eq(s.place(), 3, "last again")
	T.clean(w)
end)

test("296 settled hour: a dearer price in the driver's own table takes the mark off their row", function()
	local s = scene(55)
	local w, r = s.w, s.r
	setClock(r, 16, 30)
	r.W.UI.Toggle(true)
	s.say({ price = 6700, f = MARK })
	eq(s.place(), 1, "setup: first with the mark")
	local seen, told = 0, false
	for t = 1, 300 do
		w:advance(1)
		if t % 60 == 0 then s.fair() end
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = seen + 1, #qs do
			local _, _, f = r.W.Decode(qs[i].text)
			if qs[i].target == MOVER and f and f[5] == "l" then
				local fields = r.W.Mod("Net.RingList").buildZ("f", { { name = MOVER, state = "o", price = 20000, age = 0, mark = 1 } }, nil, SPOT)
				w:inject(MOVER, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
			end
		end
		seen = #qs
		local d = row(r, MOVER)
		if d and d.price == 20000 then
			told = true
			eq(d.wuberHour, nil, "no mark at 2g")
			eq(s.place(), 3, "last, " .. t .. " s")
		end
	end
	ok(told, "setup: their own row was taken")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The driver's side
---------------------------------------------------------------------------

test("296 settled: the price hint and the board of places go by the prices of the order", function()
	local s = scene(60)
	local DL = s.r.W.DriverList
	local function hint() return table.concat({ DL.PriceRange(SPOT) }, " ") end
	local function board() for _, e in ipairs(DL.PlaceSummary()) do if e.place == SPOT then return e.lo .. " " .. e.mid .. " " .. e.hi .. " " .. e.priceCount end end end
	eq(hint(), "8000 9000 12000 3", "setup")
	s.play(300, 5, function(t) return t % 10 == 0 and 12000 or 5000 end)
	s.say(5000)
	s.w:advance(1)
	eq(hint(), "8000 9000 12000 3", "a price that comes and goes is not the lowest")
	eq(board(), "8000 9000 12000 3", "nor on the board")
	s.play(660, 60, function() return 5000 end)
	s.w:advance(1)
	eq(hint(), "5000 8000 9000 3", "one that stays is, after ten minutes")
	eq(board(), "5000 8000 9000 3", "on the board too")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- What it costs
---------------------------------------------------------------------------

test("296 settled: records go when their driver has been quiet for twelve minutes", function()
	local s = scene(70)
	local fb = s.r.W.fallback
	local function n(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end
	setClock(s.r, 16, 30)
	for i = 1, 40 do say(s.w, s.r, "Driver N" .. string.char(96 + i % 26 + 1) .. string.char(97 + math.floor(i / 26)), { price = 6000, f = MARK }) end
	eq(n(fb.hourPrices), 40, "setup: the hour's")
	eq(n(fb.prices), 3, "setup: the usual")
	s.w:advance(700)
	ok(n(fb.hourPrices) == 40 and n(fb.prices) == 3, "still there after eleven")
	s.w:advance(60)
	eq(n(fb.hourPrices) + n(fb.prices), 0, "all gone")
	T.clean(s.w)
end)

test("296 settled: a list of 300, half of them settling, takes no more memory to sort and hardly more work", function()
	local w, r = rider(71)
	local W = r.W
	for i = 1, 300 do
		local key = ("driver %03d"):format(i)
		W.drivers[key] = { key = key, name = key, addr = key, state = "open", dest = SPOT, price = 5000 + (i * 7919) % 9000, heard = W.Now(), via = "WHISPER", whisperAt = W.Now(), team = 1 }
	end
	local function cost(fn)
		fn() -- (the names' numbers are made once)
		collectgarbage("collect") collectgarbage("stop")
		local n, before = 0, collectgarbage("count")
		debug.sethook(function() n = n + 1 end, "", 100)
		fn()
		debug.sethook()
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		return n * 100, kb
	end
	for what, fn in pairs({ price = function() W.DriversSorted() end, best = function() W.DriverList.Sorted("best") end, ready = function() W.DriverList.Sorted("ready") end }) do
		for _, d in pairs(W.drivers) do d.orderPrice = nil end
		local n1, kb1 = cost(fn)
		for i = 1, 300, 2 do local d = W.drivers[("driver %03d"):format(i)] d.orderPrice = d.price + 3000 end
		local n2, kb2 = cost(fn)
		if os.getenv("WUBER_SETTLE_SAY") then print(("%s: %d instructions, %.1f KB; with 150 settling %d, %.1f KB"):format(what, n1, kb1, n2, kb2)) end
		ok(n2 <= n1 * 1.2, what .. ": " .. n2 .. " instructions, " .. n1 .. " without")
		ok(kb2 <= kb1 + 2, what .. ": " .. kb2 .. " KB, " .. kb1 .. " without")
	end
end)

---------------------------------------------------------------------------
-- Measured: real clients
---------------------------------------------------------------------------

local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)

-- One driver whose price moves as pattern(seconds, W) says, five steady ones at 2g to 2g 80s (twice what 2.9.6 took: version 3's lowest is 1g), twenty riders with the window open.
-- settle: the seconds of the rule (0: without it). Returns whom the riders' Wuber would ask first, looked at every 5 s.
local function evening(settle, pattern, minutes)
	local w = T.newWorld({ seed = 80 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 40
	Swarm.fastClock(w)
	local steady, riders = { "Ann Steady", "Bea Steady", "Cat Steady", "Dan Steady", "Eve Steady" }, {}
	local function driver(name, price)
		local d = Swarm.addClient(w, name, { light = true, driver = true })
		d.W.Char().price = price
		w:advance(1)
		ok(d.W.SetDriving(true) ~= false, name .. " is online")
		return d
	end
	for i, n in ipairs(steady) do driver(n, 18000 + i * 2000) end
	local mover = driver(MOVER, pattern(0))
	for i = 1, 20 do
		local r = Swarm.addClient(w, "Rider " .. string.char(64 + i) .. "x", { light = true })
		r.W.Mod("Net.Base").NETK.PRICE_SETTLE = settle
		r.W.DriverList.CLOSE_FARE = 0 -- (as above: every copper counts here)
		Swarm.setWindow(r, true)
		riders[i] = r
		w:advance(1)
	end
	w:advance(90)
	local o = { looks = 0, first = 0, empty = 0, lows = 0, early = 0 } -- (early: first in the first minute, when some riders have only just heard of them)
	for t = 5, minutes * 60, 5 do
		local p = pattern(t)
		if p ~= mover.W.Char().price then
			mover.W.Char().price = p
			mover.W.SendBeacon()
		end
		w:advance(5)
		for _, r in ipairs(riders) do
			local e = r.W.Booking.Plan(SPOT, 1000000).drivers[1]
			o.looks = o.looks + 1
			if not e then o.empty = o.empty + 1 elseif e.name == MOVER then
				o.first = o.first + 1
				if t <= 60 then o.early = o.early + 1 end
			end
			local d = row(r, MOVER)
			if d and d.price < 20000 then o.lows = o.lows + 1 end
		end
	end
	o.share = o.first / o.looks * 100
	return o
end

test("296 settled measured: a price that jumps under the others every few seconds is no longer asked first by twenty riders", function()
	local function jumps(t) return math.floor(t / 10) % 2 == 0 and 40000 or 19800 end -- (ten seconds at 4g, ten just under the lowest)
	local before, after = evening(0, jumps, 20), evening(600, jumps, 20)
	-- one who goes under the others once and stays there
	local function once(t) return t < 120 and 40000 or 19800 end
	local lone = evening(600, once, 20)
	if os.getenv("WUBER_SETTLE_SAY") then
		for name, o in pairs({ ["jumping, before"] = before, ["jumping, after"] = after, ["lowered once at 2 min, after"] = lone }) do
			print(("%s: first in %.1f %% of %d looks (nobody listed: %d; in the first minute: %d of the %d; seen at the lower price: %.1f %%)"):format(name, o.share, o.looks, o.empty, o.early, o.first, o.lows / o.looks * 100))
		end
	end
	ok(before.share > 25, "without the rule: first in " .. before.share .. " % of the looks")
	-- (a rider who has just logged in and hears the lower price first knows no other: that lasts until they have heard the higher one)
	eq(after.first - after.early, 0, "with it: never first once the riders have heard both prices")
	ok(after.share < 2, "and in all in " .. after.share .. " % of the looks")
	ok(after.lows > after.looks / 4, "though the riders saw the lower price: " .. after.lows .. " of " .. after.looks)
	ok(lone.share > 25 and lone.share < 55, "who lowers once and stays is first after ten minutes: " .. lone.share .. " %")
end)

test("296 settled: at version 3's fares, a very low one among them: the lowered price waits its ten minutes too", function()
	local w, r = rider(61)
	r.W.MIN_PRICE = 10000
	local W, price = r.W, 24000
	local function all() say(w, r, FAIR[1], 16000) say(w, r, FAIR[2], 18000) say(w, r, "Low Ll", 9000) say(w, r, MOVER, price) end
	local function play(mins) for _ = 1, mins do w:advance(60) all() end end
	local function best() return names(W.DriverList.OpenFor(SPOT)) end
	all()
	play(2)
	eq(best(), FAIR[1] .. "," .. FAIR[2] .. "," .. MOVER .. ",Low Ll", "setup: by the price, the very low fare after them")
	price = 12000
	all()
	eq(best(), FAIR[1] .. "," .. FAIR[2] .. "," .. MOVER .. ",Low Ll", "lowered: the same order")
	eq(W.UI.Driver(W.Key(MOVER)).price, 12000, "shown at the present price")
	play(9)
	eq(best(), FAIR[1] .. "," .. FAIR[2] .. "," .. MOVER .. ",Low Ll", "nine minutes later: still")
	play(2)
	eq(best(), MOVER .. "," .. FAIR[1] .. "," .. FAIR[2] .. ",Low Ll", "eleven minutes later: first; the very low fare stays last")
	T.clean(w)
end)
