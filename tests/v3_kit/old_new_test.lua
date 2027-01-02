-- The test build of version 3 (3.0.0 in the code, marked in its toc, so "3.0.0-dev" to everybody else) and main's Wuber in one ride, both ways.
-- tests/oldnew/m_mixed_test.lua plays the same with this tree's own number and as "3.0.0-rc1", tests/net/price_floor_test.lua with a 50s driver and
-- WUBER HOUR; here is what they leave out: the mark, that nobody is told of a new release, and a summon cast while a trade with
-- somebody else is open (what the maintainer's test plays). Loaded by tests/run.lua with its helper table T.
local T = ...
if not T.HAVE_UI then return end
local test, ok, eq = T.test, T.ok, T.eq
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function world(driverSide, riderSide)
	local side = { [P.DRIVER] = driverSide, [P.RIDER] = riderSide }
	local w = X.world(side, { version = { old = "own", new = "3.0.0" } })
	local add = w.addClient
	w.addClient = function(self, name, o)
		local own = {}
		for k, v in pairs(o or {}) do own[k] = v end
		local before = own.prepare
		own.prepare = function(env, client)
			client.testBuild = side[name] == "new" -- (the toc line tools/test-build.py writes)
			if before then before(env, client) end
		end
		return add(self, name, own)
	end
	return w
end

-- one paid ride; trade: a trade with a clicker is open when the driver casts
local function ride(w, d, r, trade)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(1)
	if trade then ok(w:openTrade(d, w:player(P.CLICK1)), "a trade with a clicker is open") w:advance(1) end
	P.cast(w, d, P.RIDER)
	if trade then ok(d.player.trade, "it is still open while the driver casts") end
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	if d.player.trade then w:tradeCancel(d) w:advance(1) end
	local had, purse = r.player.money, d.player.money
	eq(r.W.ride.price, 10000, "the fare the rider sees")
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done", "the rider's ride is over")
	eq(r.W.ride.paid, 10000, "the rider's window saw the fare go")
	eq(had - r.player.money, 10000, "the rider paid 1g")
	eq(d.player.money - purse, 10000, "the driver got 1g")
end

for _, s in ipairs({ { "new", "old" }, { "old", "new" } }) do
	test("v3 kit old and new: the marked test build " .. (s[1] == "new" and "drives" or "rides with") .. " main's Wuber, a paid ride and one cast with a trade open", function()
		X.withOld(function()
			local w = world(s[1], s[2])
			local d, r = P.driver(w), P.rider(w)
			local new, old = s[1] == "new" and d or r, s[1] == "new" and r or d
			eq(new.W.WireVersion(), "3.0.0-dev", "setup: the build is marked")
			eq(old.W.WireVersion(), X.Base.version(), "setup: main's Wuber is not")
			T.settle(w)
			d.W.Drive.SetOpt("autoTrade", false) -- (the trades are opened by the test, when it says so)
			P.open(w, d)
			ride(w, d, r, false)
			P.over(w, d, r)
			w:move(P.RIDER, "Orgrimmar")
			w:advance(5)
			ride(w, d, r, true)
			eq((d.W.Drive.Stats()).rides, 2, "the driver counts both")
			eq((d.W.Drive.Stats()).copper, 20000, "and their gold")
			eq(#r.W.db.rides, 2, "the rider's Trips has both")
			ok(not old:said("is out%. Get it"), "main's Wuber speaks of no new release")
			ok(not new:said("is out%. Get it"), "nor does the test build")
			w:advance(10)
			T.clean(w)
		end)
	end)
end
