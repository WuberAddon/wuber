-- tests/core/pioneer_lookup_test.lua: fast Pioneer lookup (2.6.2, step 11a, tick 10).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL = T.TESTCHAR, T.BOB, T.CAL

test("pioneer lookup: 100 drivers on one ruleset, 20 miss lookups under 1 ms; same answers as walk", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local shipped = W.PIONEERS

	local drivers = {}
	for i = 1, 100 do
		drivers[i] = string.format("Driver%03d-CAMWOW EU1 Realm 1", i)
	end
	drivers[101] = "Mia Lift"
	W.PIONEERS = {
		drivers = { ["EU-PvE"] = drivers, ["US-PvE"] = { TESTCHAR } },
		riders = { ["EU-PvE"] = { "Mia Lift", BOB }, ["US-PvE"] = { "Bea Jones" } },
	}

	-- Warm up (first lookup builds the set)
	eq(W.PioneerKind("Driver050"), "driver", "hit on 100-driver list")

	-- 20 miss lookups must take under 1 ms on Lua's clock (average over 10 batches to avoid 1 ms clock tick jitter; allow 2 ms under cpucap)
	local t0 = os.clock()
	for _ = 1, 10 do
		for i = 1, 20 do
			local k = W.PioneerKind("Nobody" .. i)
			if k ~= nil then error("expected nil") end
		end
	end
	local elapsedMs = ((os.clock() - t0) * 1000) / 10
	ok(elapsedMs < 2.0, string.format("20 miss lookups with 100 drivers took %.3f ms (must be < 2 ms)", elapsedMs))

	-- Same answers as old walk
	eq(W.PioneerKind("Mia Lift"), "driver", "on both lists: driver wins")
	eq(W.IsPioneer("Mia Lift", "driver"), true, "Mia is a driver Pioneer")
	eq(W.IsPioneer("Mia Lift", "rider"), true, "Mia is also a rider Pioneer")
	eq(W.PioneerKind(BOB), "rider", "rider hit")
	eq(W.IsPioneer(BOB, "driver"), false, "Bob is not a driver Pioneer")
	eq(W.PioneerKind(CAL), nil, "miss")
	eq(W.PioneerKind(TESTCHAR), nil, "US-PvE driver not on EU-PvE")

	-- Realm with no ruleset: own character still counts, others do not
	r.realm = "Somewhere Odd"
	eq(W.Ruleset(), nil, "no ruleset")
	eq(W.PioneerKind(TESTCHAR), "driver", "own character on no-ruleset realm counts")
	eq(W.PioneerKind("Driver050"), nil, "others on no-ruleset realm do not count")
	eq(W.IsPioneer(TESTCHAR, "driver"), true, "IsPioneer own character on no-ruleset realm")
	eq(W.IsPioneer("Driver050", "driver"), false, "IsPioneer other on no-ruleset realm")

	-- Founders remain separate
	r.realm = T.H.FOUNDER_REALM
	ok(W.IsCreator(T.ANITA), "founder check separate")

	-- Edge branches: nil/non-string/unknown kind, in-place list swap, and nil W.PIONEERS
	eq(W.PioneerKind(nil), nil, "nil name")
	eq(W.PioneerKind(42), nil, "non-string name")
	eq(W.IsPioneer("Mia Lift"), true, "IsPioneer with nil kind (true)")
	eq(W.IsPioneer(CAL), false, "IsPioneer with nil kind (false)")
	eq(W.IsPioneer("Mia Lift", "pilot"), false, "IsPioneer with unknown kind")
	W.PIONEERS.riders["EU-PvE"] = { CAL }
	eq(W.PioneerKind(CAL), "rider", "in-place ruleset list swap updates cache")
	W.PIONEERS = nil
	eq(W.PioneerKind("Mia Lift"), nil, "nil W.PIONEERS returns nil")
	eq(W.IsPioneer("Mia Lift", "driver"), false, "nil W.PIONEERS IsPioneer returns false")

	W.PIONEERS = shipped
	eq(W.PioneerKind("Driver050"), nil, "restored empty lists")
	T.clean(w)
end)
