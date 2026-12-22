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
	eq(count(rider, driver, "T"), 1, "rated once")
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
	P.pay(w, caster, r, 5000)
	eq(P.state(r), "done", "the rider's ride is over")
	eq(r.W.ride.paid, 5000, "the rider's window saw the fare go")
	eq(had - r.player.money, 5000, "the rider paid 50s")
	eq(caster.player.money - purse, 5000, "the Warlock got 50s")
	for _, c in ipairs(crew or { d }) do
		local s = P.rowState(c, r.player.name)
		ok(s == "paid" or s == "done", c.player.name .. " (" .. c.side .. ") knows the ride is paid: " .. tostring(s))
	end
	P.stars(w, r, 5)
	eq(#d.W.Drive.Log().ratings, 1, "the driver counts the stars")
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
