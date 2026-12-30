-- Cases taken out of tests/winners/net_rides_test.lua when version 3 was split up: they look at the screens of the part "done" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- gap bool:265:49:1. (3.0.0) The row of stars is gone from the page; the engine still takes a rating (older versions send them), and still
-- none before the rider is there.
test("breakit Net.Rides: a rating before arrival is refused and nothing of it is kept", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	r.W.ride = {
		id = "AAAAAA",
		driver = T.ANITA,
		driverKey = "anita lift",
		dest = "Ratchet",
		price = 5000,
		paid = 5000,
		state = "done",
	}
	r.W.UI.Toggle(true)
	T.settle(w)
	w:addBot(T.ANITA)
	w:inject(T.ANITA, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~2.3.1", "CHANNEL")
	w:advance(0.1)
	ok(r.W.RequestRide("anita lift") ~= nil, "new ride starts in requesting state")
	eq(r.W.Rate(5), false, "refused before arrival")
	eq(r.W.ride.rated, nil, "the ride is not rated")
	eq(r.W.ride.stars, nil, "and has no stars")
	r.W.ride.state, r.W.ride.paid = "arrived", 5000
	eq(r.W.Rate(5), true, "control: there and paid, it is taken")
	eq(r.W.ride.stars, 5)
	T.clean(w)
end)
