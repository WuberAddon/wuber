-- Red team d: two characters of one account share the saved table. A rider's ride in progress (W.db.ride) must stay
-- with the character that booked it: the second character who logs in within the restore time is not on that ride.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

test("rt d: multibox: an alt logging in does not inherit the other character's ride in progress", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet", class = "WARLOCK", shards = 10 })
	local a = T.rider(w, TESTCHAR, { spot = "Orgrimmar", money = 100000 })
	T.settle(w) T.goOnline(d) w:advance(5)
	d.W.Drive.SetOpt("autoTrade", false)
	a.W.db.autoAccept = false
	a.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(3)
	local stage = a.W.ride and a.W.ride.state
	ok(stage and stage ~= "done", "control: the first character has a ride under way (" .. tostring(stage) .. ")")
	local saved = w:logout(a)
	w:advance(20)
	local b = w:addClient("Cara Dunn", { saved = saved, spot = "Orgrimmar", money = 50000, allowMissing = true })
	T.settle(w) w:advance(10)
	eq(b.W.ride, nil, "the second character is on a ride it never booked: " .. tostring(b.W.ride and (b.W.ride.state .. " with " .. tostring(b.W.ride.driver))))
	T.clean(w)
end)
