-- (3.0.0) A rider waits in the driver's group for longer than ten minutes, because a clicker is late. The ride waits with them as long as the
-- driver is heard, and the summon after it costs its fare as any other. A driver who has gone ends it after ten minutes, as before.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq = T.test, T.eq
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function inGroup()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	r.W.UI.Toggle(false)
	return w, d, r, d.W.Drive
end
-- secs pass; here: the driver is at the keyboard
local function wait(w, d, secs, here)
	for _ = 1, secs / 30 do
		w:advance(30)
		if here then d.W.Drive.driverActAt = d.env.GetTime() end
	end
end

for _, how in ipairs({ "open", "closed", "away" }) do
	test("long wait in the group: the driver is " .. how .. ": still a ride after 12 minutes, summoned, and the fare is due", function()
		local w, d, r, DR = inGroup()
		DR.SetOpt("awayPause", how == "away")
		if how == "closed" then DR.SetOpen(false) end
		wait(w, d, 720, how ~= "away")
		eq(r.W.ride.state, "ingroup")
		eq(P.rowState(d, P.RIDER), "joined", "and on the driver's list")
		P.cast(w, d, P.RIDER)
		P.portal(w, P.CLICK1, P.CLICK2)
		P.reach(w, r, "portal")
		eq(r.W.AcceptSummon(), true)
		P.reach(w, r, "arrived")
		P.wait(w, 5, "the driver sees them there", function() return P.rowState(d, P.RIDER) == "arrived" end)
		eq(DR.Due(P.row(d, P.RIDER)), 10000)
		T.clean(w)
	end)
end

test("long wait in the group: the driver has gone: over after ten minutes, and not much later", function()
	local w, d, r = inGroup()
	w:logout(d)
	wait(w, d, 540)
	eq(r.W.ride.state, "ingroup", "not before")
	wait(w, d, 180)
	eq(r.W.ride.state, "failed")
	eq(r.W.ride.paid, nil)
	T.clean(w)
end)

test("long wait in the group: the rider's own way out stays", function()
	local w, d, r = inGroup()
	wait(w, d, 660, true)
	r.W.CancelRide()
	eq(r.W.ride.state, "cancelled")
	w:advance(3)
	eq(#d.W.Drive.LeftUnpaidList(), 0, "nothing is owed")
	T.clean(w)
end)
