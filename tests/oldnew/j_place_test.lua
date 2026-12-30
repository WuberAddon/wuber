-- The same messages as main: a place asked for, whoever drives there: "Summon me" on Ride home and the place's own page. The
-- next driver after a no, Cancel at the first and at the second driver, the price limit: a driver above it is never asked, and
-- a yes above it is not taken. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function asked(w, name)
	local n = 0
	for _, e in ipairs(X.sent(w, P.RIDER, "WUBER", "R")) do if e.target and P.key(e.target) == P.key(name) then n = n + 1 end end
	return n
end

X.same("Summon me on Ride home: a no, then the second driver drives", function(w)
	local d1 = P.driver(w, P.DRIVER, { clickerNames = { "Gus Helper", "Hal Helper" } })
	local d2 = P.driver(w, P.SECOND, { price = 11000 })
	local r = P.rider(w)
	T.settle(w)
	P.open(w, d1)
	P.open(w, d2)
	P.wouldAsk(w, r, P.SPOT, { P.DRIVER, P.SECOND })
	d1.W.Drive.Blacklist(P.RIDER, "test")
	P.answer(w, r)
	r:clickText("^" .. P.SPOT .. "$", { pattern = true }) -- the tile
	w:advance(1)
	P.clickWords(r, "Summon me", "WuberRequestButton")
	w:advance(0.3)
	local b = r.W.Booking.State()
	eq(b.active and b.place, P.SPOT, "a booking for the place")
	eq(b.maxCopper, 11000, "up to the price the button said")
	P.wait(w, 30, "the second driver's yes", function() return r.W.ride and r.W.ride.driverKey == P.key(P.SECOND) and P.state(r) ~= "requesting" end)
	P.finish(w, d2, r, 11000, 5)
	eq(r.player.money, 489000, "1g 10s")
	P.idle(w, 20)
end, "R 2, N:blocked, A, S:invited, S:arrived, S:paid", nil, {
	{ "Summon me asks nobody", "UI/Rider/Home.lua", "UI.ArmPlaceRequest((not (W.net and W.net.cantSend)) and go or nil, selected, hi, woke)", "UI.ArmPlaceRequest(nil)" },
})

X.same("a place, cancelled while the first driver is asked, and while the second is", function(w)
	local d1 = P.driver(w, P.DRIVER, { clickerNames = { "Gus Helper", "Hal Helper" } })
	local d2 = P.driver(w, P.SECOND, { price = 11000 })
	local r = P.rider(w)
	T.settle(w)
	P.open(w, d1)
	P.open(w, d2)
	P.wouldAsk(w, r, P.SPOT, { P.DRIVER, P.SECOND })
	P.requestPlace(w, r, P.SPOT, function() w.latency = 3 end) -- a slow server
	eq(P.state(r), "requesting", "no answer yet")
	P.cancel(w, r)
	eq(r.W.Booking.State().active, false, "no booking any more")
	w:advance(10)
	w.latency = nil
	P.idle(w, 65)
	eq(asked(w, P.SECOND), 0, "the second driver was never asked")
	d1.W.Drive.Blacklist(P.RIDER, "test")
	w:closeClient(d2, false) -- (the window crashed: no answer comes)
	P.requestPlace(w, r, P.SPOT)
	P.wait(w, 20, "the second driver is asked", function() return asked(w, P.SECOND) == 1 end)
	w:advance(2)
	eq(P.state(r), "requesting", "no answer")
	P.cancel(w, r)
	P.idle(w, 40)
	eq(r.W.RideActive(), false, "nothing comes after a cancel")
	eq(r.W.Booking.State().active, false, "no booking any more")
	eq(r.player.group, nil, "in nobody's group")
end, "R 3, C 2, N:blocked", nil, {
	{ "Cancel leaves a place's booking running", "UI/Secure.lua", "		call(W.Booking.Cancel)\n		if rv then ui.dismissed[rv.id] = true end\n		call(W.ClearRide)\n", "" },
})

X.same("a place with a price limit: a driver above it is not asked, a yes above it is not taken", function(w)
	local d1 = P.driver(w, P.DRIVER, { price = 190000, clickerNames = { "Gus Helper", "Hal Helper" } })
	local d2 = P.driver(w, P.SECOND, { price = 14000, clickerNames = { "Ivy Helper", "Jon Helper" } })
	local d3 = P.driver(w, P.THIRD, { price = 14500 })
	local r = P.rider(w)
	T.settle(w)
	for _, d in ipairs({ d1, d2, d3 }) do P.open(w, d) end
	r.W.db.bookMaxGold = 10 -- (3.0.0 reads none: 10g for everybody)
	P.wouldAsk(w, r, P.SPOT, { P.SECOND, P.THIRD })
	-- the second driver's window crashed; a yes comes in their name with a fare of 1g 50s (no Wuber so far sends one above the
	-- fare that was asked)
	w:closeClient(d2, false)
	local ride = P.requestPlace(w, r, P.SPOT)
	eq(ride.driverKey, P.key(P.SECOND), "the cheapest first")
	eq(r.W.Booking.State().maxCopper, 14500, "up to the highest price the button said")
	w:inject(P.SECOND, table.concat({ "A", "1", ride.id, "15000", "5" }, "~"), "WHISPER", r)
	w:advance(1)
	eq(asked(w, P.THIRD), 1, "the next driver at once")
	P.wait(w, 30, "the third driver's yes", function() return r.W.ride and r.W.ride.driverKey == P.key(P.THIRD) and P.state(r) ~= "requesting" end)
	P.finish(w, d3, r, 14500, 5)
	eq(asked(w, P.DRIVER), 0, "the driver above the limit was never asked")
	eq(r.player.money, 485500, "1g 45s")
	P.idle(w, 20)
end, "R 2, A, C, S:arrived, S:paid", nil, {
	{ "a price limit ten times too high", "UI/Secure.lua", "g * 10000", "g * 100000" },
	{ "a yes above the limit is taken", "Net/Rides.lua", "if booking.active and r.id == booking.rideId and price and booking.maxCopper and price > booking.maxCopper then", "if false then" },
})
