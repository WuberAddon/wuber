-- Cases taken out of tests/winners/net_rides_test.lua when version 3 was split up: they look at the screens of the part "done" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- gap bool:265:49:1, written by an automated writer
test("breakit Net.Rides: clicking a star before arrival shows rating could not be sent (as drawn)", function()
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
	r:click(r.W.UI.state.screens.done.stars[5])
	eq(#r:findText("Couldn't send your rating"), 1, "shows failure note when rating before arrival")
	eq(#r:findText("Thanks! You gave 5 stars."), 0, "does not claim rating was sent")
	T.clean(w)
end)
