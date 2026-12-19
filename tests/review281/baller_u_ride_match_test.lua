-- Review of 2.8.1, note 3: a kind U (BALLER) message needs a matching ride. Driver side (Wuber/Drive/Queue.lua,
-- Mod.heardBaller): only a customer whose ride id equals the message's (both present) turns BALLER. Everyone
-- (Wuber/Net/Rides.lua, Mod.heardBaller): a U without a well-formed ride id (six letters, as W.NewRideId makes) is
-- ignored and marks nobody. Bystanders with no ride to match still show shades from the sender's own key.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function world(cRide)
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local DW = driver.W
	local c = { name = TESTCHAR, key = DW.Key(TESTCHAR), state = "arrived", price = 5000, paid = 0, at = DW.Now(),
		source = "wuber", wuberRide = cRide }
	DW.Drive.customers[c.key] = c
	return w, driver, rider, obs, c
end

local function heard(client, fields)
	local Rides = client.W.Mod("Net.Rides")
	return Rides.heardBaller(TESTCHAR, TESTCHAR, client.W.Key(TESTCHAR), fields)
end

test("review281 U match: driver side turns BALLER only for the customer's own ride id", function()
	local w, driver, _, _, c = world("rideAb")
	heard(driver, { "otherX", "1" })
	eq(c.baller, nil, "another ride's U: not BALLER")
	heard(driver, { "rideAb", "1" })
	eq(c.baller, true, "the customer's own ride: BALLER")
	heard(driver, { "rideAb", "0" })
	eq(c.baller, nil, "own ride undo clears it")
	T.clean(w)
end)

test("review281 U match: driver side, a customer with no ride id never turns BALLER", function()
	local w, driver, _, _, c = world(nil)
	heard(driver, { "rideAb", "1" })
	eq(c.baller, nil, "no c.wuberRide: not BALLER")
	T.clean(w)
end)

test("review281 U match: a U with no or a malformed ride id is ignored by everyone (no mark)", function()
	local w, driver, _, obs, c = world("rideAb")
	for _, bad in ipairs({ {}, { "", "1" }, { "ab12cd", "1" }, { "abc", "1" }, { "abcdefgh", "1" }, { "ri de", "1" } }) do
		eq(heard(driver, bad), false, "driver drops a U with ride id " .. tostring(bad[1]))
		eq(heard(obs, bad), false, "onlooker drops a U with ride id " .. tostring(bad[1]))
	end
	eq(c.baller, nil, "the driver's customer was never marked")
	eq(driver.W.BallerMarked(TESTCHAR), false, "no shades on the driver's client")
	eq(obs.W.BallerMarked(TESTCHAR), false, "no shades on the onlooker's client")
	T.clean(w)
end)

test("review281 U match: a bystander still shows shades from the sender's own key for a well-formed U", function()
	local w, _, _, obs = world("rideAb")
	eq(heard(obs, { "rideAb", "1" }), true, "taken")
	eq(obs.W.BallerMarked(TESTCHAR), true, "the onlooker shows the sender's shades")
	heard(obs, { "rideAb", "0" })
	eq(obs.W.BallerMarked(TESTCHAR), false, "undo clears them")
	T.clean(w)
end)
