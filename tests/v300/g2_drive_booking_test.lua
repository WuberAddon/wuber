-- 3.0.0: what a ride was accepted at stays with it: after the driver's /reload, on a second request while its summon runs, and when a rider
-- with an older Wuber asks again although the fare is due. And the crew hears of another place for every rider.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local KEY = P.key(P.RIDER)

local function booked()
	local w = T.newWorld()
	local d = P.driver(w, P.DRIVER)
	T.settle(w)
	P.open(w, d)
	local r = P.rider(w)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	return w, d, r
end

test("v300 booking: after a /reload the accepted request names what is still due, a gift and the WUBER HOUR lock", function()
	local w, d = booked()
	local c = P.row(d, P.RIDER)
	c.paid, c.wuberHour = 4000, true
	w:advance(1)
	d = w:reload(d)
	w:advance(4)
	eq(P.row(d, P.RIDER).paid, 4000, "control: the row is back")
	local inc = d.W.incoming[1]
	ok(inc, "the request is back")
	eq(inc.price, 6000, "less what they gave")
	eq(inc.noCharge, nil)
	eq(inc.wuberHour, true)
	T.clean(w)
end)

test("v300 booking: asked again while my summon runs: the new yes keeps the WUBER HOUR lock", function()
	local w, d = booked()
	local DR, c = d.W.Drive, P.row(d, P.RIDER)
	c.wuberHour, c.tries, c.caster, c.castAt = true, 1, d.W.myKey, w.time
	DR.SetState(c, "summoning")
	local hour = "none"
	local accept = d.W.AcceptRequest
	d.W.AcceptRequest = function(id, eta, buyer, ask, free, lock) hour = lock return accept(id, eta, buyer, ask, free, lock) end
	DR.ENGINE.onRequest({ id = "QwErTy", buyer = P.RIDER, dest = P.SPOT, price = 10000, riderVer = d.W.VERSION })
	eq(P.row(d, P.RIDER).wuberRide, "QwErTy", "control: the row took the new ride")
	eq(hour, true)
	T.clean(w)
end)

test("v300 booking: landed and the fare is due: a new request changes nothing, whatever version asks", function()
	for _, ver in ipairs({ "2.9.25", "2.2.0", "" }) do
		local w, d = booked()
		local DR, c = d.W.Drive, P.row(d, P.RIDER)
		c.tries, c.price, c.wuberPrice = 1, 20000, 20000
		DR.SetState(c, "arrived")
		c.price = 20000
		local id = c.wuberRide
		DR.ENGINE.onRequest({ id = "QwErTy", buyer = P.RIDER, dest = P.SPOT, price = 10000, riderVer = ver })
		eq(P.row(d, P.RIDER), c)
		eq(c.wuberRide, id, "the same ride, asked by " .. ver)
		eq(c.price, 20000, "the same fare, asked by " .. ver)
		T.clean(w)
	end
end)

test("v300 booking: the crew is told of another place for a rider with a new Wuber too", function()
	local w, d = booked()
	local DR, c = d.W.Drive, P.row(d, P.RIDER)
	local said
	DR.Send = function(kind, ...) if kind == "ST" then said = { ... } end end
	DR.SendState(c)
	eq(said[9], c.wuberRide, "control: the ride id")
	eq(said[10], nil, "nothing more as long as they want our place")
	c.wants = "Undercity"
	DR.SendState(c)
	eq(said[10], "Undercity")
	T.clean(w)
end)

test("v300 booking: with names hidden, the driver who leads and is closed has the one made-up name", function()
	local w, d = booked()
	local W, DR = d.W, d.W.Drive
	W.db.streamer = true
	W.StreamOn = function() return true end
	local shown = DR.WhoShown(P.key(P.SECOND))
	eq(W.ShowName(shown, "driver"), shown)
	T.clean(w)
end)
