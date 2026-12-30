-- Mixed players: the Wuber of the last main commit (tests/lib/baseline.lua) and this tree's in one ride, each window as it
-- was built, its own version said. An old rider with a new driver, a new rider with an old driver, and crews with one of
-- each, every ride from the click on Request to the stars: asked, invited, summoned by the driver's button, landed, paid by
-- trade, thanked, rated, and what each side was told on the way. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local test, ok, eq = T.test, T.ok, T.eq

-- what a rider's window is told by a driver during one ride, and what the driver hears back: every step once at least
local function heardAll(w, driver, rider, id)
	local function count(from, to, kind, word)
		local n = 0
		for _, e in ipairs(X.sent(w, from, "WUBER", kind)) do
			local f = T.fields(e)
			if e.target and P.key(e.target) == P.key(to) and f[3] == id and (not word or f[4] == word) then n = n + 1 end
		end
		return n
	end
	eq(count(rider, driver, "R"), 1, "asked once")
	eq(count(driver, rider, "A"), 1, "one yes")
	for _, word in ipairs({ "invited", "summoning", "portal", "arrived", "paid" }) do eq(count(driver, rider, "S", word), 1, "told once: " .. word) end
	ok(count(driver, rider, "G") >= 3, "the live tracker")
	eq(count(rider, driver, "L"), 1, "landed")
	eq(count(rider, driver, "Y"), 1, "the summon was accepted")
	eq(count(rider, driver, "T"), w:clientOf(rider).side == "new" and 0 or 1, "rated once by a rider who is asked for stars")
	eq(count(rider, driver, "C") + count(driver, rider, "N"), 0, "no cancel, no refusal")
end

-- one paid ride; d the driver asked, caster who casts and is paid, crew the windows that follow
local function ride(w, d, r, caster, click, crew)
	P.knows(w, r, d.player.name)
	eq(r.W.drivers[P.key(d.player.name)].ver, d.W.VERSION:match("^[%d%.]+"), "the rider reads the driver's version")
	P.request(w, r, d.player.name)
	local id = r.W.ride.id
	P.reach(w, r, "ingroup")
	eq(P.row(d, r.player.name).wuberVer, r.W.VERSION:match("^[%d%.]+"), "the driver reads the rider's version")
	P.cast(w, caster, r.player.name)
	P.wait(w, 5, "the rider sees the summon begin", function() return P.state(r) == "summoning" or P.state(r) == "portal" end)
	for _, c in ipairs(crew or {}) do eq(P.rowState(c, r.player.name), "summoning", c.player.name .. " (" .. c.side .. ") sees the cast") end
	P.portal(w, click[1], click[2])
	P.takeSummon(w, r, true)
	P.reach(w, r, "arrived")
	P.wait(w, 5, "the driver sees the rider land", function() return P.rowState(d, r.player.name) == "arrived" end)
	for _, c in ipairs(crew or {}) do eq(P.rowState(c, r.player.name), "arrived", c.player.name .. " (" .. c.side .. ") sees the rider land") end
	local had, purse = r.player.money, caster.player.money
	P.pay(w, caster, r, 10000)
	eq(P.state(r), "done", "the rider's ride is over")
	eq(r.W.ride.paid, 10000, "the rider's window saw the fare go")
	eq(had - r.player.money, 10000, "the rider paid 1g")
	eq(caster.player.money - purse, 10000, "the Warlock got 1g")
	for _, c in ipairs(crew or { d }) do
		local s = P.rowState(c, r.player.name)
		ok(s == "paid" or s == "done", c.player.name .. " (" .. c.side .. ") knows the ride is paid: " .. tostring(s))
	end
	P.stars(w, r, 5)
	eq(#d.W.Drive.Log().ratings, r.side == "new" and 0 or 1, "the driver counts the stars of a rider who is asked for them")
	eq((caster.W.Drive.Stats()).rides, 1, "the Warlock who was paid counts the ride")
	heardAll(w, d.player.name, r.player.name, id)
	eq(#w.invites, 1, "one invite")
	w:advance(10)
	T.clean(w)
end

local function solo(driverSide, riderSide, version)
	X.withOld(function()
		local w = X.world({ [P.DRIVER] = driverSide, [P.RIDER] = riderSide }, { version = version or "own" })
		local d, r = P.driver(w), P.rider(w)
		T.settle(w)
		P.open(w, d)
		ride(w, d, r, d, d.clickers)
	end)
end

test("mixed players: a rider with main's Wuber and a driver with this tree's, one whole paid ride", function() solo("new", "old") end)
test("mixed players: a rider with this tree's Wuber and a driver with main's, one whole paid ride", function() solo("old", "new") end)

-- a test build of this tree says "3.0.0-rc1": main's Wuber must read that as a version it can deal with
test("mixed players: this tree as a test build (3.0.0-rc1), as the driver and as the rider of main's Wuber", function()
	solo("new", "old", { old = "own", new = "3.0.0-rc1" })
	solo("old", "new", { old = "own", new = "3.0.0-rc1" })
end)

-- rides that end early, and a place asked for, between windows that each say their own version: main's and this tree as version
-- 3's test build, and two of those. What one side does only from 3.0.0 on, or only towards a 3.0.0, is heard here.
local RC = { old = "own", new = "3.0.0-rc1" }
local function cancelAndPlace(first, second, riderSide)
	X.withOld(function()
		local w = X.world({ [P.DRIVER] = first, [P.SECOND] = second, [P.RIDER] = riderSide }, { version = RC })
		local d1 = P.driver(w, P.DRIVER, { clickerNames = { "Gus Helper", "Hal Helper" } })
		local d2, r = P.driver(w, P.SECOND, { price = 11000 }), P.rider(w)
		T.settle(w)
		P.open(w, d1)
		P.open(w, d2)
		-- cancelled in the group
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:advance(1)
		P.cancel(w, r)
		w:advance(3)
		eq(#X.sent(w, P.RIDER, "WUBER", "C"), 1, "the cancel is sent once")
		eq(P.rowState(d1, P.RIDER), nil, "and the driver heard it")
		P.over(w, d1, r)
		-- the place: the first driver says no, the second drives
		d1.W.Drive.Blacklist(P.RIDER, "test")
		P.wouldAsk(w, r, P.SPOT, { P.DRIVER, P.SECOND })
		P.requestPlace(w, r, P.SPOT)
		P.wait(w, 30, "the second driver's yes", function() return r.W.ride and r.W.ride.driverKey == P.key(P.SECOND) and P.state(r) ~= "requesting" end)
		P.finish(w, d2, r, 11000, 5)
		eq(r.player.money, 489000, "the rider paid the second driver's 1g 10s, once")
		eq(d2.player.money, 1011000, "who has it")
		eq((d2.W.Drive.Stats()).copper, 11000, "and counts it")
		eq(P.state(r), "done", "the ride is over")
		w:advance(10)
		T.clean(w)
	end)
end
test("mixed players: two test builds of this tree, one whole paid ride", function() solo("new", "new", RC) end)
test("mixed players: a cancel and a place with a second driver, between test builds of this tree only", function() cancelAndPlace("new", "new", "new") end)
test("mixed players: a cancel and a place with a second driver, a test build rides, one of each drives", function() cancelAndPlace("old", "new", "new") end)
test("mixed players: a cancel and a place with a second driver, main's Wuber rides, one of each drives", function() cancelAndPlace("new", "old", "old") end)

-- a crew of two Warlocks and two clickers, one old and one new of each; the captain is asked, the Warlock at `by` casts
local function crewRide(sides, riderSide, by)
	X.withOld(function()
		local names = { P.DRIVER, P.SECOND, P.CLICK1, P.CLICK2 }
		local of = { [P.RIDER] = riderSide }
		for i, n in ipairs(names) do of[n] = sides[i] end
		local w = X.world(of, { version = "own" })
		local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } })
		local r = P.rider(w)
		T.settle(w)
		for _, c in ipairs(crew) do
			local heard = 0
			for _, m in ipairs(c.W.Drive.Crew()) do if m.here and m.heard then heard = heard + 1 end end
			eq(heard, 4, c.player.name .. " (" .. c.side .. ") hears the whole crew")
			eq(c.W.Drive.IsOpen(), true, c.player.name .. " (" .. c.side .. ") follows the captain")
		end
		ride(w, crew[1], r, crew[by], { crew[3], crew[4] }, crew)
	end)
end

test("mixed players: a crew led by this tree's Wuber, main's Warlock casts and is paid by main's rider", function() crewRide({ "new", "old", "old", "new" }, "old", 2) end)
test("mixed players: a crew led by main's Wuber, this tree's Warlock casts and is paid by this tree's rider", function() crewRide({ "old", "new", "new", "old" }, "new", 2) end)
test("mixed players: a crew led by main's Wuber casts itself, the rider and one of each beside it", function() crewRide({ "old", "new", "old", "new" }, "new", 1) end)

-- Both Wubers have the board of clickers (kind H; version 3 keeps no tab for it). A main Warlock whose crew is short asks on it, a main player
-- offers and says they can click. This tree's player beside them hears both, says nothing by itself, sees nothing open or pop up, and still
-- gets the whole ride from that Warlock.
test("mixed players: main's Warlock asks for clickers on its board, this tree's player hears it and says nothing, and then rides with that Warlock", function()
	X.withOld(function()
		local HAND = "Fay Hand"
		local w = X.world({ [P.DRIVER] = "old", [HAND] = "old", [P.RIDER] = "new" }, { version = "own" })
		local d = w:addClient(P.DRIVER, { spot = P.SPOT, class = "WARLOCK", shards = 20, saved = P.crewSaved(P.DRIVER, { P.DRIVER }, { P.CLICK1, P.CLICK2 }) })
		d.crewRule = true
		d.clickers = {}
		for _, n in ipairs({ P.CLICK1, P.CLICK2 }) do w:addBot(n, { spot = P.SPOT, class = "MAGE" }) end
		local hand, r = w:addClient(HAND, { spot = P.SPOT, class = "MAGE" }), P.rider(w)
		T.settle(w)
		P.noEats(d, hand, r)
		w:group({ P.DRIVER, P.CLICK1 })
		w:advance(2)
		for _, c in ipairs({ d, hand, r }) do P.look(c) end
		w:advance(5)
		local function heardOf() -- how many of the board's messages this tree's player took in
			local n = 0
			for _, row in pairs(r.W.net.minutes) do n = n + (row.r.H or 0) end
			return n
		end
		eq(heardOf(), 0, "control: nobody asked yet")
		local screen, toasts, toast = r.W.UI.state.screen, 0, r.W.UI.Toast
		r.W.UI.Toast = function(...) toasts = toasts + 1 return toast(...) end
		eq(d.W.Clickers.Ask(true), true, "main's Warlock asks")
		P.idle(w, 330) -- (twice: once more after five minutes)
		local function said(from) -- how many of the board's messages left this player (whatever they are wrapped in)
			local n = 0
			for _, e in ipairs(w.addonLog) do if e.from == from and T.fields(e)[1] == "H" then n = n + 1 end end
			return n
		end
		ok(said(P.DRIVER) >= 2, "asked, and asked again: " .. said(P.DRIVER))
		eq(#hand.W.Clickers.List(), 1, "on the board of main's other player")
		local board = r.W.Clickers.List()
		eq(#board, 1, "and this tree's player heard it")
		eq(board[1].key .. " " .. board[1].need, P.key(P.DRIVER) .. " " .. hand.W.Clickers.List()[1].need, "the same Warlock, and as many clickers")
		eq(hand.W.Clickers.Offer(P.key(P.DRIVER)), true, "the offer")
		w:advance(3)
		eq(#d.W.Clickers.Offers(), 1, "main's Warlock heard it")
		local before = heardOf()
		ok(before >= 2, "this tree's player heard the ask, and the second one: " .. before)
		hand.W.Clickers.Available(true)
		P.idle(w, 70)
		eq(heardOf(), before + 1, "and who can click")
		hand.W.Clickers.Available(false)
		P.idle(w, 70)
		w:group({ P.DRIVER, P.CLICK1, P.CLICK2 })
		P.idle(w, 70)
		eq(d.W.Clickers.Asking(), false, "the crew is complete, the ask is over")
		eq(#r.W.Clickers.List(), 0, "this tree's player heard that too")
		eq(said(P.RIDER), 0, "this tree's player said nothing of all that")
		eq(r.W.UI.state.screen, screen, "their window stands on the page they left it on")
		eq(toasts, 0, "nothing popped up")
		r.W.UI.Toast = toast
		eq(#r:findText("clicker", false, true), 0, "nor showed them a word of it")
		eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
		ok(d.W.Drive.SetOpen(true) ~= false, "main's Warlock opens")
		w:advance(3)
		ride(w, d, r, d, { P.CLICK1, P.CLICK2 })
	end)
end)
