-- The same messages as main: asking for a ride. One driver, a place with hops to a second and a third driver, a no from
-- each kind of driver. How the runs are held side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function whole(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r, true)
	P.pay(w, d, r, 10000)
	P.stars(w, r, 5)
	eq(P.state(r), "done", "the ride is over")
	eq(r.player.money, 490000, "the rider paid 1g")
	P.idle(w, 30)
end
local WHOLE = "D, Q, R, A, G 3, S:invited, S:summoning, S:portal, Y, L, S:arrived, S:paid, T, WUBERT.CAST, WUBERT.END, WUBERT.PAID"
X.same("one driver asked by the Request click, invited, summoned, paid, rated", whole, WHOLE, nil, {
	{ "the invisible button lies 90 px above the drawn one", "UI/Secure.lua", "bt - oy / pe)", "bt - oy / pe + 90)" },
	{ "between two players with 3.0.0 the yes is another message", "Net/Requests.lua", 'if not W.SendTo(to, "A", acceptArgs(id, price, eta, sendRec)) then return false end',
		'if not W.SendTo(to, W.VerAtLeast(W.VERSION, "3.0.0") and "A3" or "A", acceptArgs(id, price, eta, sendRec)) then return false end' },
})
-- every script plays as version 3.0.0 (X.NEXT); this one also as what main says it is today, until this tree says 3
if X.NEXT ~= X.OWN then X.same("the same ride with today's version", whole, WHOLE, { version = X.Base.version() }) end

-- three drivers at one place: the first says no, the second never answers, the third takes the rider
X.same("a place asked by the Request click: a no, 20 s of silence, the third driver drives", function(w)
	local d1 = P.driver(w, P.DRIVER, { price = 10000, clickerNames = { "Gus Helper", "Hal Helper" } })
	local d2 = P.driver(w, P.SECOND, { price = 11000, clickerNames = { "Ivy Helper", "Jon Helper" } })
	local d3 = P.driver(w, P.THIRD, { price = 12000 })
	local r = P.rider(w)
	T.settle(w)
	for _, d in ipairs({ d1, d2, d3 }) do P.open(w, d) end
	r.W.db.bookMaxGold = 2
	P.wouldAsk(w, r, P.SPOT, { P.DRIVER, P.SECOND, P.THIRD })
	d1.W.Drive.Blacklist(P.RIDER, "test")
	w:closeClient(d2, false) -- (the window crashed: the player is online and answers nothing)
	P.requestPlace(w, r, P.SPOT)
	P.wait(w, 60, "the third driver's yes", function() return r.W.ride and r.W.ride.driverKey == P.key(P.THIRD) and P.state(r) ~= "requesting" end)
	P.finish(w, d3, r, 12000, 4)
	eq(P.state(r), "done", "the ride is over")
	eq(r.player.money, 488000, "the rider paid the third driver's 1g 20s")
	P.idle(w, 30)
end, "R 3, N, N:blocked, C, A, S:invited, S:arrived, S:paid, T")

X.same("a place nobody drives to in the end: every driver says no", function(w)
	local d1 = P.driver(w, P.DRIVER)
	local d2 = P.driver(w, P.SECOND, { price = 11000, clickerNames = { "Gus Helper", "Hal Helper" } })
	local r = P.rider(w)
	T.settle(w)
	P.open(w, d1)
	P.open(w, d2)
	r.W.db.bookMaxGold = 2
	P.wouldAsk(w, r, P.SPOT, { P.DRIVER, P.SECOND })
	d1.W.Drive.Blacklist(P.RIDER, "test")
	d2.W.Drive.Blacklist(P.RIDER, "test")
	P.requestPlace(w, r, P.SPOT)
	P.wait(w, 30, "nobody", function() return not r.W.Booking.State().active end)
	eq(r.W.Booking.State().status, "nobody", "nobody took the rider")
	P.idle(w, 20)
end, "R 2, N 2, N:blocked 2")

X.same("one driver says no: closed, blocked, paused", function(w)
	local d, r = P.driver(w), P.rider(w)
	local DR = d.W.Drive
	T.settle(w)
	P.open(w, d)
	local function refused(reason)
		P.wait(w, 20, "the no", function() return P.state(r) == "declined" end)
		eq(r.W.ride.reason, reason, "why")
		r.W.ClearRide()
		w:advance(5)
	end
	-- each no crosses the driver's change: the rider's list still said open when the rider clicked
	local function no(change, reason)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER, change)
		P.wait(w, 20, "the no", function() return P.state(r) == "declined" end)
		eq(r.W.ride.reason, reason, "why")
		r.W.ClearRide()
		w:advance(5)
	end
	no(function() DR.SetOpen(false) end, "closed")
	DR.SetOpen(true)
	P.idle(w, 65)
	no(function() DR.Blacklist(P.RIDER, "test") end, "blocked")
	DR.Unblacklist(P.RIDER)
	P.idle(w, 65)
	no(function() DR.SetPaused(true) end, "closed")
end, "R 3, N 3, N:closed 2, N:blocked, X")
