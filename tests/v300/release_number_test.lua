-- (3.0.0) What version 3 does under its own number. Until the release this tree says an older one, so a rule that waits for "from 3.0.0 on"
-- sleeps in every window that is not told otherwise. Here the new windows say 3.0.0, and each kind of ride is played three times: both
-- players on 3.0.0, and 3.0.0 with the released 2.9.31 on either side. The hands: tests/oldnew/lib.lua. Loaded by tests/run.lua with its
-- helper table T; lua tests/run.lua --files=v300/release_number_test
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
-- the old windows run 2.9.31 (its tag), not main's last commit
X.Base.dir = dofile(T.dir .. "/lib/baseline.lua")(T, { sha = "f8986658cf21512c1b6b4eb91e443ae247befb09" }).dir

local SAYS = { old = "2.9.31", new = "3.0.0" }
local PAIRS = { { "new", "new" }, { "old", "new" }, { "new", "old" } }

-- play(w, a, b): a is the driver's side (the captain's, the Mage's), b the rider's (the mate's, the buyer's)
local function each(what, play)
	for _, p in ipairs(PAIRS) do
		test(("release number: %s, %s and %s"):format(what, SAYS[p[1]], SAYS[p[2]]), function()
			X.withOld(function() play(p[1], p[2]) end)
		end)
	end
end
local function world(sides, tradeOrder)
	local w = X.world(sides, { version = { old = "own", new = "3.0.0" }, tradeOrder = tradeOrder })
	local add = w.addClient
	w.addClient = function(self, name, o)
		local c = add(self, name, o)
		eq(c.W.VERSION, SAYS[c.side], "control: " .. name .. "'s Wuber")
		return c
	end
	return w
end

-- a driver and a rider in the driver's group, still to be summoned
local function joined(a, b, open)
	local w = world({ [P.DRIVER] = a, [P.RIDER] = b })
	local d, r = P.driver(w), P.rider(w)
	P.noEats(d, r)
	T.settle(w)
	P.open(w, d)
	if open then open(w, d, r) end
	P.knows(w, r, P.DRIVER)
	eq(r.W.drivers[P.key(P.DRIVER)].ver, SAYS[a], "the rider reads the driver's version")
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(1)
	eq(P.row(d, P.RIDER).wuberVer, SAYS[b], "the driver reads the rider's version")
	return w, d, r
end
-- nobody owes, is listed or blocked for this ride
local function clear(d, what)
	local DR, k = d.W.Drive, P.key(P.RIDER)
	eq(DR.leftUnpaid[k], nil, what .. ": not listed as gone without paying")
	eq(DR.BlockEntry(k), nil, what .. ": not blocked")
end

each("a whole paid ride", function(a, b)
	local w, d, r = joined(a, b)
	P.finish(w, d, r, 10000)
	eq(P.state(r), "done", "the ride is over")
	eq(r.W.ride.paid, 10000, "the rider's window saw the fare go")
	eq(r.player.money .. " " .. d.player.money, "490000 1010000", "1g, once")
	eq((d.W.Drive.Stats()).copper, 10000, "and the driver counts it")
	P.idle(w, 40)
	clear(d, "paid")
	eq(#w.invites, 1, "one invite")
	T.clean(w)
end)

each("a cancel during the cast", function(a, b)
	local w, d, r = joined(a, b)
	P.cast(w, d, P.RIDER)
	P.wait(w, 5, "the rider sees the cast", function() return P.state(r) == "summoning" end)
	P.cancel(w, r)
	w:advance(2)
	eq(#X.sent(w, P.RIDER, "WUBER", "C"), 1, "the cancel is sent once")
	local row = P.row(d, P.RIDER)
	ok(row == nil or row.cancelled == "app" or row.calledOff, "and the driver heard it") -- (calledOff: 2.9.31's name for it)
	w:cancelRitual(P.DRIVER)
	P.over(w, d, r)
	clear(d, "cancelled")
	eq(r.player.money .. " " .. d.player.money, "500000 1000000", "nobody paid")
	-- and the same two ride together after it
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r, 10000)
	eq(r.player.money .. " " .. d.player.money, "490000 1010000", "the next ride is paid once")
	T.clean(w)
end)

each("a ride made a gift", function(a, b)
	local w, d, r = joined(a, b)
	ok(d.W.Drive.GiftRide(P.row(d, P.RIDER)), "a gift")
	w:advance(10)
	eq(r.W.ride.gifted, true, "the rider is told")
	P.finish(w, d, r)
	P.wait(w, 20, "the ride is over", function() return P.state(r) == "done" end)
	P.idle(w, 40)
	eq(r.player.money .. " " .. d.player.money, "500000 1000000", "nobody paid")
	eq(#w.tradeSteps, 0, "and no trade window opened")
	clear(d, "a gift")
	T.clean(w)
end)

-- a guild ride on the house: a rider on 3.0.0 is promised a free ride only by a driver who says 3.0.0 (W.GuildRideWith)
each("a guild ride on the house", function(a, b)
	local w, d, r = joined(a, b, function(w, d, r)
		w:setGuild(P.DRIVER, "Portal Works")
		w:setGuild(P.RIDER, "Portal Works")
		T.settle(w)
		d.W.Drive.SetOpt("guildHouse", true)
		w:advance(5)
		P.knows(w, r, P.DRIVER)
		P.wait(w, 330, "the driver's word for it", function() return r.W.drivers[P.key(P.DRIVER)].guildHouse end)
		if b == "new" then eq(r.W.GuildRideWith(r.W.drivers[P.key(P.DRIVER)]), a == "new", "promised before the ride") end
	end)
	P.finish(w, d, r)
	eq(r.W.ride.guildRide, true, "a guild ride")
	P.idle(w, 40)
	eq(r.player.money .. " " .. d.player.money, "500000 1000000", "nobody paid")
	clear(d, "a guild ride")
	T.clean(w)
end)

-- a crew made by hand: the captain asks, the mate says yes; then the mate's Warlock casts and is paid
each("a crew link and a ride of that crew", function(a, b)
	for _, riderSide in ipairs({ "new", "old" }) do
		local w = world({ [P.DRIVER] = a, [P.SECOND] = b, [P.CLICK1] = a, [P.CLICK2] = b, [P.RIDER] = riderSide })
		local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } })
		local r = P.rider(w)
		T.settle(w)
		for _, c in ipairs(crew) do
			local heard = 0
			for _, m in ipairs(c.W.Drive.Crew()) do if m.here and m.heard then heard = heard + 1 end end
			eq(heard, 4, c.player.name .. " hears the whole crew")
			eq(c.W.Drive.IsOpen(), true, c.player.name .. " follows the captain")
		end
		for _, c in ipairs(crew) do for _, peer in pairs(c.W.Drive.peers) do eq(peer.place, P.SPOT, "one place, one name") end end
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		P.cast(w, crew[2], P.RIDER)
		P.portal(w, P.CLICK1, P.CLICK2)
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		P.pay(w, crew[2], r, 10000)
		eq(P.state(r), "done", "the ride is over")
		eq(crew[2].player.money, 1010000, "the mate who cast has the gold")
		for _, c in ipairs(crew) do
			local s = P.rowState(c, P.RIDER)
			ok(s == nil or s == "paid" or s == "done", c.player.name .. " knows it is paid: " .. tostring(s))
		end
		P.idle(w, 40)
		for _, c in ipairs(crew) do clear(c, c.player.name) end
		T.clean(w)
	end
end)

each("an order of food, brought and paid", function(a, b)
	local WATER, BREAD = 5350, 5349
	local w = world({ [T.ANA] = a, [T.BEA] = b }, "real")
	local m = w:addClient(T.ANA, { spot = "Orgrimmar", class = "MAGE", money = 100000 })
	local r = P.rider(w, T.BEA, { class = "PRIEST" })
	T.settle(w)
	m:setBag(WATER, 40)
	m:setBag(BREAD, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	P.look(r)
	P.idle(w, 60)
	local id, why = r.W.Eats.PlaceOrder(P.key(T.ANA), { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
	ok(type(id) == "string", "the order goes out: " .. tostring(why))
	w:advance(1)
	eq(#m.W.Eats.Offers(), 1, "the Mage has it")
	ok(m.W.Eats.AcceptOrder(id), "accepted")
	w:advance(1)
	eq((r.W.Eats.Order(id) or {}).state, "accepted", "the buyer hears the yes")
	ok(w:openTrade(m, r), "the trade window")
	w:advance(0.5)
	for i, s in ipairs({ { WATER, 20 }, { WATER, 20 }, { BREAD, 20 } }) do w:tradeItem(m, i, s[1], s[2]) end
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:advance(0.5)
	w:tradeAccept(r)
	w:tradeAccept(m)
	P.idle(w, 5)
	for _, c in ipairs({ m, r }) do eq((c.W.Eats.Order(id) or {}).state, "delivered", "brought, says " .. c.player.name .. "'s window") end
	eq(m.player.money .. " " .. r.player.money, "105000 495000", "the fee, once")
	T.clean(w)
end)
