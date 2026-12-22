-- (3.0.0) The two floors: what a player may SET (W.MIN_PRICE, 1g) and what is still HEARD (W.MIN_PRICE_HEARD, 50s), and that a
-- rider always pays the price they saw: whole rides between this tree's Wuber and main's (tests/oldnew/), WUBER HOUR both ways,
-- and rides agreed at 50s before the update (the released code of tests/fixtures/reload/, tests/lib/reload_ride.lua).
-- Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local LOWEST = "Wuber's lowest fare is %s: your price is %s"

local function told(c)
	local n = 0
	for _, text in ipairs(c.priceNews or {}) do if text == c.W.Lf(LOWEST, c.W.Money(c.W.MIN_PRICE), c.W.Money(c.W.MIN_PRICE)) then n = n + 1 end end
	return n
end
-- a driver's window with these saved fields; what the driver engine tells it is kept in c.priceNews
local function saved(w, char, name)
	name = name or T.ANITA
	local ch = { wizard = true }
	for k, v in pairs(char) do ch[k] = v end
	local c = T.driver(w, name, { spot = "Ratchet", shards = 20, saved = { Wuber = { chars = { [P.key(name)] = ch } } } })
	c.priceNews = {}
	c.W.Listen("DRIVE_ALERT", function(text) c.priceNews[#c.priceNews + 1] = text end)
	return c
end

test("price floor: 1g is the least that can be set, 50s the least that is heard", function()
	local w = T.newWorld()
	local d, r = T.driver(w), T.rider(w)
	T.settle(w)
	eq(d.W.MIN_PRICE, 10000, "set")
	eq(d.W.MIN_PRICE_HEARD, 5000, "heard")
	eq(d.W.Char().price, 10000, "a new driver starts at 1g")
	for _, copper in ipairs({ 1, 5000, 6700, 9999 }) do
		local got, raised = d.W.Drive.SetPrice(copper)
		eq(got, 10000, copper .. " becomes 1g")
		eq(raised, true, "and SetPrice says so")
		eq(d.W.Char().price, 10000, "kept as 1g")
	end
	eq(d.W.Drive.SetPrice(10000), 10000, "1g itself is fine")
	d.W.Drive.opts().skipLowOffers = false
	d.W.Drive.SetPrice(30000)
	eq(d.W.Drive.SetLowestPrice(5000), 10000, "the lowest offer a driver takes starts at 1g too")
	d.W.Char().lowestPrice = 5000 -- (a saved one)
	eq(d.W.Drive.LowestPrice("Ratchet"), 10000, "also a saved one")
	-- the rider's own offer
	ok(r.W.Bounty.Pin("Gadgetzan", 5000), "pinned")
	eq(r.W.Bounty.Mine().copper, 10000, "an offer of 50s is pinned as 1g")
	for i, copper in ipairs(r.W.UI.BOUNTY_PICKS) do ok(copper >= 10000, "quick pick " .. i) end
	T.clean(w)
end)

test("price floor: an older Wuber's 50s driver and 50s offer are heard as they are, less is not", function()
	local w = T.newWorld()
	local d, r = T.driver(w), T.rider(w)
	T.settle(w)
	w:inject("Old Lock", "D~1~Ratchet~1413~627~370~5000~Old~open~3~4~H~2.9.5", "CHANNEL")
	w:inject("Cheap Lock", "D~1~Ratchet~1413~627~370~4999~Cheap~open~3~4~H~2.9.5", "CHANNEL")
	w:advance(1)
	eq(r.W.drivers["old lock"].price, 5000, "listed at the real price")
	eq(r.W.drivers["cheap lock"], nil, "4999 is still too little")
	eq(r.W.Booking.Plan("Ratchet").drivers[1].price, 5000, "a booking asks at that price")
	eq(#r.W.Booking.Plan("Ratchet", 5000).drivers, 1, "a limit of 50s still finds them")
	w:addBot("Old Rider")
	w:inject("Old Rider", "W~1~Gadgetzan~5000~H~30", "CHANNEL")
	w:advance(1)
	local low
	for _, e in ipairs(d.W.Bounty.Demand()) do if e.place == "Gadgetzan" then low = e.low end end
	eq(low, 5000, "an older rider's offer of 50s is shown as 50s")
	-- somebody who still saw this driver at 50s, before their update: told that the price is another one, never taken at 1g unasked
	T.goOnline(d)
	w:inject("Old Rider", "R~1~ABCDEF~Ratchet~5000", "WHISPER", d)
	w:advance(2)
	local no = T.msgs(w, "N", T.ANITA)
	eq(#no, 1, "one answer")
	eq(T.fields(no[1])[4], "price", "no, the price")
	eq(#w.invites, 0, "not invited")
	T.clean(w)
end)

test("price floor: another addon's fare is held to 1g, WUBER HOUR's is not", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local fare, hour = 5000, nil
	d.W.provider = { name = "Other", beacon = function() return { dest = "Ratchet", mapID = 1413, x = 0.6, y = 0.3, price = fare, service = "Other",
		state = "open", team = 3, seats = 4, wuberHour = hour } end }
	eq(d.W.DriverBeacon().price, 10000, "50s goes out as 1g")
	fare = 25000
	eq(d.W.DriverBeacon().price, 25000, "2g 50s as it is")
	fare, hour = 6700, true
	eq(d.W.DriverBeacon().price, 6700, "67s in WUBER HOUR")
	d.W.provider = nil
	T.clean(w)
end)

test("price floor: a saved 50s becomes 1g once, and the driver is told once, when they are open", function()
	local w = T.newWorld()
	local d = saved(w, { price = 5000, lowestPrice = 6000 })
	T.settle(w)
	eq(d.W.Char().price, 10000, "raised")
	eq(d.W.Char().lowestPrice, 10000, "the lowest offer too")
	w:advance(30)
	eq(told(d), 0, "nothing is said while the driver is closed")
	ok(d.W.Drive.SetOpen(true) ~= false, "opens")
	w:advance(15)
	eq(told(d), 1, "told once open")
	eq(d.W.DriverBeacon().price, 10000, "riders see 1g")
	d.W.Drive.SetOpen(false)
	w:advance(2)
	d.W.Drive.SetOpen(true)
	w:advance(15)
	local n = w:reload(d)
	n.priceNews = {}
	n.W.Listen("DRIVE_ALERT", function(text) n.priceNews[#n.priceNews + 1] = text end)
	w:advance(30)
	eq(told(d) + told(n), 1, "never again, also not after a /reload")
	eq(n.W.Char().price, 10000, "still 1g")
	T.clean(w)
end)

test("price floor: nobody is told who had 1g or more, or who set a price first", function()
	local w = T.newWorld()
	local a, b = saved(w, { price = 12000 }), saved(w, { price = 5000 }, T.BOB)
	T.settle(w)
	eq(a.W.Char().price, 12000, "1g 20s stays")
	b.W.Drive.SetPrice(20000)
	for _, c in ipairs({ a, b }) do c.W.Drive.SetOpen(true) end
	w:advance(20)
	eq(told(a) + told(b), 0, "nothing to tell")
	eq(b.W.Char().price, 20000, "their own price")
	T.clean(w)
end)

test("price floor: in a crew the captain's 50s stays, the member's own price kept aside is raised", function()
	local w = T.newWorld()
	local c = saved(w, { price = 5000, captain = T.BOB, crew = { { name = T.BOB, role = "lock", app = true } }, crewOwn = { price = 5000 } })
	T.settle(w)
	eq(c.W.Drive.char().price, 5000, "what the crew's riders were told")
	eq(c.W.Drive.EffectivePrice(), 5000, "and what they are billed")
	eq(c.W.Char().crewOwn.price, 10000, "their own is 1g when they leave")
	c.W.Char().captain = ""
	eq(c.W.Drive.char().price, 10000, "on their own the least is 1g")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Money: whole rides
---------------------------------------------------------------------------

local function paidRide(w, d, r, fare)
	P.open(w, d)
	local row = P.knows(w, r, d.player.name)
	eq(row.price, fare, "the list says the fare")
	local had, purse = r.player.money, d.player.money
	P.request(w, r, d.player.name)
	eq(r.W.ride.price, fare, "the rider asks at that fare")
	P.finish(w, d, r, fare, 5)
	eq(r.W.ride.price, fare, "never another one")
	eq(P.state(r), "done", "the ride is over")
	eq(had - r.player.money, fare, "the rider paid what they saw")
	eq(d.player.money - purse, fare, "the driver has it")
	eq(d.W.Drive.Stats().copper, fare, "and counts it")
	eq(#X.sent(w, d.player.name, "WUBER", "N"), 0, "no refusal")
	w:advance(10)
	T.clean(w)
end

local function between(driverSide, riderSide, price, fare)
	X.withOld(function()
		local w = X.world({ [P.DRIVER] = driverSide, [P.RIDER] = riderSide }, { version = { old = "own", new = "3.0.0-rc1" } })
		local d, r = P.driver(w, P.DRIVER, { price = price }), P.rider(w)
		T.settle(w)
		paidRide(w, d, r, fare)
	end)
end
test("price floor: a version 3 rider books a 2.9 driver at 50s and pays 50s", function() between("old", "new", 5000, 5000) end)
test("price floor: a 2.9 rider books a version 3 driver at 1g and pays 1g", function() between("new", "old", 10000, 10000) end)
test("price floor: a version 3 driver saved at 50s drives a 2.9 rider for 1g, the fare both see", function() between("new", "old", 5000, 10000) end)

local SRV = 1797783540 -- (16:19 on a realm's day, tests/wuberhour/)
local function hour(driverSide, riderSide)
	X.withOld(function()
		local w = X.world({ [P.DRIVER] = driverSide, [P.RIDER] = riderSide }, { version = { old = "own", new = "3.0.0-rc1" } })
		local d, r = P.driver(w, P.DRIVER, { price = 20000 }), P.rider(w)
		for _, c in ipairs({ d, r }) do
			c.env.GetGameTime = function() return 16, 30 end
			c.env.GetServerTime = function() return SRV + 660 end
		end
		d.W.Char().wuberHourAuto = true
		T.settle(w)
		eq(d.W.Drive.WuberHourActive(), true, "WUBER HOUR is on")
		P.open(w, d)
		eq(P.knows(w, r, P.DRIVER).price, 6700, "the list says 67s")
		P.request(w, r, P.DRIVER)
		local had = r.player.money
		P.finish(w, d, r, 6700)
		eq(had - r.player.money, 6700, "the rider paid 67s")
		eq(r.W.ride.price, 6700, "the fare they saw")
		eq(d.W.Drive.Stats().copper, 6700, "the driver counts 67s")
		w:advance(5)
		T.clean(w)
	end)
end
test("price floor: WUBER HOUR stays 67s, version 3 drives and 2.9 rides", function() hour("new", "old") end)
test("price floor: WUBER HOUR stays 67s, 2.9 drives and version 3 rides", function() hour("old", "new") end)

-- what the driver's record of a rider says was agreed: a WUBER HOUR fare, and a lower offer from chat taken before the update
test("price floor: a fare the driver agreed to under 1g stays as agreed on their own record", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local DR = d.W.Drive
	DR.SetPrice(20000)
	eq(DR.AgreedPrice({ agreedPrice = 6700 }), 6700, "67s of the hour")
	eq(DR.AgreedPrice({ agreed = 6000, agreedFor = "Ratchet" }), 6000, "60s from chat")
	eq(DR.AgreedPrice({ agreed = 10, agreedFor = "Ratchet" }), 5000, "never under what can be heard")
	eq(DR.AgreedPrice({}), nil, "nothing agreed")
	T.clean(w)
end)

-- agreed at 50s, then one of them or both update in the middle of the ride: it ends at 50s
-- ("asking": the driver's Wuber had the rider's chat line and has them on its list, and the request itself comes after the /reload.
-- "looking" is not here: the rider's button shows the new 1g then.)
for _, o in ipairs({ { who = "driver", at = "asking" }, { who = "driver", at = "queued" }, { who = "driver", at = "group" }, { who = "driver", at = "landed" }, { who = "driver", at = "trade" },
	{ who = "rider", at = "group" }, { who = "rider", at = "landed" }, { who = "both", at = "group" }, { who = "both", at = "landed" } }) do
	o.from, o.fare = "2.9.5", 5000
	test("price floor: agreed at 50s, " .. Ride.name(o), function()
		local s = Ride.play(o)
		if o.who ~= "rider" then eq(s:driver().W.Char().price, 10000, "the next rider is asked 1g") end
	end)
end
