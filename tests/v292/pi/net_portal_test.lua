-- 20261220-092631-H-Wuber-Net-Portal-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle Net.Portal: queued ritual waits full 1.5 s after immediate f", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { netOnly = true })
	local r = T.rider(w, T.TESTCHAR)
	r.W.VERSION = "2.3.0"
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("bob stone")
	ok(ride, "a ride")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "accepted")
	w:advance(1)

	-- t = 0.0: send initial phase "c" immediately
	ok(d.W.SendRitual(ride.id, T.TESTCHAR, "c", 0, 2, "Bob Stone", 0), "initial c sent")
	-- t = 0.1: queue "h", scheduling a timer for t = 1.5
	w:advance(0.1)
	ok(d.W.SendRitual(ride.id, T.TESTCHAR, "h", 1, 2, "Bob Stone", 0), "h queued")
	-- t = 1.0: "f" bypasses the gap and sends at once (updates s.at to 1.0), leaving the t = 1.5 timer armed
	w:advance(0.9)
	ok(d.W.SendRitual(ride.id, T.TESTCHAR, "f", 1, 2, "Bob Stone", 0), "f sent at once")
	-- t = 1.1: queue "q"; it must wait 1.5 s after "f" (until t = 2.5)
	w:advance(0.1)
	ok(d.W.SendRitual(ride.id, T.TESTCHAR, "q", 0, 2, "Bob Stone", 0), "q queued after f")

	-- t = 1.9: past the stale t = 1.5 timer, but 0.6 s before the 1.5 s gap after "f" expires
	w:advance(0.8)
	ok(r.W.ride and r.W.ride.ritual, "rider heard ritual")
	eq(r.W.ride.ritual.phase, "f", "q must not fire early on the stale timer before 1.5 s after f")

	-- t = 3.4: well past t = 2.5, so "q" should now have been sent and received
	w:advance(1.5)
	eq(r.W.ride.ritual.phase, "q", "q arrives once the 1.5 s gap after f has elapsed")
	T.clean(w)
end)
