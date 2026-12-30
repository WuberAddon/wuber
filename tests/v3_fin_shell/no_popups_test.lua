-- Version 3: nothing of Wuber's opens by itself, unless the player is in the middle of something with another person or asked for it.
-- Long sessions as players live them, with the window shut: login, a wait, flights, a fight, another zone, drivers and riders on the channel,
-- things earned, a new week, WUBER HOUR, a reload. After every half second it is looked at what of Wuber's stands on the game's own screen.
-- The one exception by name: the window at the very first login of an account that never had Wuber (tests/v3_first_open/first_open_test.lua).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local up = assert(loadfile(T.dir .. "/lib/by_itself.lua"))(T)

local MAP = {
	{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	{ name = "Hammerfall, Arathi", type = "REACHABLE", cost = 530 },
}
local HOUR = 1797783300 -- 16:15 by the server's clock
local WEEK = 7 * 86400

-- what an older Wuber may have saved: everything that came by itself switched on, or a player who never saw any of it
local function saved(kind)
	if kind == "new" then return nil end
	return { Wuber = { coach = true, sizeAsked = true, tipsOn = true, newsSeen = "2.9.9", newsCard = true, weeklyRecap = true, midFlight = true,
		flightOffers = true, eatsOffers = true, mageTip = true, ridersWaiting = true, helperNudge = true, nextStop = true, onlyWhenOpened = false,
		rides = { { at = H.EPOCH - 6 * 86400, dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000 },
			{ at = H.EPOCH - 5 * 86400, dest = "Undercity", driver = "Bea Jones", driverKey = "bea jones", price = 5000 } } } }
end

-- the drivers, sellers and riders of the channel
local function people(w)
	w:addBot("Mia Runner")
	w:addBot("Kim Lee")
	w:inject("Mia Runner", "D~1~Tarren Mill~1424~620~190~5000~~open~3~0~~2.9.9", "CHANNEL")
	w:inject("Kim Lee", "D~1~Ratchet~1413~500~500~5000~~open~3~0~~2.9.9", "CHANNEL")
end

local function earned(c)
	c.W.Fire("MILESTONE", "first", { "first", "rides5" })
	c.W.Fire("EATS", "title", 2)
end
local function drove(c)
	local ch = c.W.Char()
	ch.firstFare = { copper = 5000, who = "Dan" }
	ch.rank = { n = 10, seen = {}, cardRung = 2 }
	c.W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	c.W.Fire("DRIVE_NEWS")
end

-- one long session of a player with the window shut; `hour` on: also WUBER HOUR
local function session(w, c, seen, how)
	seen.advance(w, 90)
	eq(seen.new(), "", how .. ": after the login")
	people(w)
	seen.advance(w, 60)
	eq(seen.new(), "", how .. ": drivers come online")
	earned(c)
	if how:find("Warlock", 1, true) then drove(c) end
	seen.advance(w, 30)
	eq(seen.new(), "", how .. ": something was earned")
	w:enterCombat(c)
	seen.advance(w, 10)
	w:leaveCombat(c)
	seen.advance(w, 20)
	eq(seen.new(), "", how .. ": a fight")
	w:move(c.player.name, "Undercity")
	seen.advance(w, 30)
	eq(seen.new(), "", how .. ": another zone")
	c.env.GetGameTime = function() return 16, 15 end
	c.env.GetServerTime = function() return HOUR end
	seen.advance(w, 30)
	c.env.GetGameTime = function() return 16, 25 end
	c.env.GetServerTime = function() return HOUR + 600 end
	seen.advance(w, 30)
	eq(seen.new(), "", how .. ": WUBER HOUR")
end

for _, kind in ipairs({ "new", "old" }) do
	for _, class in ipairs({ "WARRIOR", "MAGE", "WARLOCK" }) do
		local how = (kind == "new" and "a new " or "an old ") .. (class:sub(1, 1) .. class:sub(2):lower())
		test("no pop-ups: " .. how .. ", window shut: login, drivers, things earned, a fight, a zone, WUBER HOUR, a flight, a reload, a new week: nothing opens", function()
			local done = up.begin()
			local w = T.newWorld()
			local c = T.rider(w, T.TESTCHAR, { class = class, spot = "Orgrimmar", saved = saved(kind), frontDoor = false })
			local seen = up.watch(c)
			session(w, c, seen, how)
			-- in the air; the card beside the flight master's map comes with that map and goes with it
			w:openTaxiMap(c, MAP)
			w:advance(1)
			w:fly(c, 2, 120, "Tarren Mill")
			w:advance(3)
			seen = up.watch(c)
			seen.advance(w, 125)
			eq(seen.new(), "", how .. ": in the air and landed")
			c = w:reload(c)
			seen = up.watch(c)
			seen.advance(w, 90)
			eq(seen.new(), "", how .. ": after a reload")
			w:skipRealClock(WEEK)
			c = w:reload(c)
			seen = up.watch(c)
			session(w, c, seen, how .. " in a new week")
			eq(c.W.UI.IsShown(), false, "the window was never opened")
			eq(#w.errors, 0, table.concat(w.errors, "; "))
			-- and what was earned is not lost: it is said when the player opens Wuber
			c.W.UI.Toggle(true)
			w:advance(4)
			ok(#(c.W.db.milestoneNews or {}) > 0, how .. ": what was earned still waits")
			local line = c.W.UI.state.pop
			local other = kind == "new" and class == "WARLOCK" -- (their first page is the setup, which has its own words)
			ok(other or line and line.open and H.visible(line), how .. ": and is said in the window")
			done()
			T.clean(w)
		end)
	end
end

-- a ride: the rider's own booking opens what it needs; once it is paid and the window is shut, nothing of it comes back
test("no pop-ups: a ride booked, taken and paid, the window shut on the way: the end of the ride opens nothing, for rider and driver", function()
	local done = up.begin()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.db.coach, r.W.db.coach = true, true
	T.goOnline(d)
	w:advance(5)
	d.W.Drive.SetOpt("autoTrade", false)
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	if r.W.ride and r.W.ride.state ~= "accepted" and #r:findText("Accept invite") > 0 then r:clickText("Accept invite") end
	w:advance(1)
	d.W.Drive.Do("CAST", T.TESTCHAR)
	w:advance(1)
	w:summon(d, T.TESTCHAR)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(3)
	-- paid by hand, and the window shut before the ride ends
	ok(w:openTrade(d, r), "a trade")
	r.W.UI.Toggle(false)
	w:tradeMoney(r, r.W.ride.price)
	w:tradeAccept(d)
	w:tradeAccept(r)
	r.W.UI.Toggle(false)
	w:advance(1)
	r.W.UI.Toggle(false)
	w:advance(1)
	-- (the light of the payment, a moment over the game that takes no click, is over in a few seconds)
	for _ = 1, 24 do
		w:advance(0.5)
		eq(r.W.UI.IsShown(), false, "the window stays shut when the fare is paid")
		eq(r.W.UI.OtherCardUp(), nil, "no card")
	end
	local seen = up.watch(r)
	seen.advance(w, 200)
	eq(r.W.UI.IsShown(), false, "the window stays shut after the ride")
	eq(seen.new(), "", "and nothing asks about the driver")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	done()
	T.clean(w)
end)
