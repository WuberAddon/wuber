-- The same messages as main: a window that reloads in the middle of a ride. The rider just after asking, in the group and with
-- the portal up; the driver with a rider in the group and one in the queue, and before the fare. A reload keeps the saved
-- variables and nothing else. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function reload(w, c, seconds)
	local name = c.player.name
	w:reload(c)
	c = w:player(name).client
	w:advance(seconds)
	return c
end

X.same("the rider reloads just after asking, in the group and with the portal up", function(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	r = reload(w, r, 3)
	if r.player.pendingInvite then r.env.AcceptGroup() end -- (the window that would have taken it is gone: the player's own click)
	P.reach(w, r, "ingroup")
	r = reload(w, r, 5)
	eq(P.state(r), "ingroup", "the ride is still there")
	P.cast(w, d, P.RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	r = reload(w, r, 3)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	r = reload(w, r, 5)
	P.pay(w, d, r, 10000)
	P.stars(w, r, 5)
	eq(P.state(r), "done", "the ride is over")
	eq(r.player.money, 490000, "paid once")
	P.idle(w, 20)
end, "R, A, S:invited, S:summoning, S:arrived, S:paid")

X.same("the driver reloads with a rider in the group and one in the queue, and again before the fare", function(w)
	local d, r1, r2 = P.driver(w), P.rider(w, P.RIDER), P.rider(w, P.RIDER2)
	T.settle(w)
	P.oneRide(d)
	P.open(w, d)
	local clickers = d.clickers
	for _, r in ipairs({ r1, r2 }) do P.knows(w, r, P.DRIVER) end
	P.request(w, r1, P.DRIVER)
	P.reach(w, r1, "ingroup")
	P.request(w, r2, P.DRIVER)
	w:advance(3)
	eq(P.rowState(d, P.RIDER2), "queued", "the second waits")
	d = reload(w, d, 8)
	P.oneRide(d)
	d.clickers = clickers
	eq(P.rowState(d, P.RIDER), "joined", "the first is still on the list")
	P.cast(w, d, P.RIDER)
	P.portal(w, clickers[1], clickers[2])
	P.takeSummon(w, r1)
	P.reach(w, r1, "arrived")
	d = reload(w, d, 8)
	P.oneRide(d)
	d.clickers = clickers
	-- (by hand: with a second rider ready the big button summons first in 3.0.0, and offers the gold as soon as the cast runs)
	P.pay(w, d, r1, 10000, true)
	P.stars(w, r1, 5)
	eq(r1.player.money, 490000, "paid once")
	eq(P.rowState(d, P.RIDER), "paid", "the driver knows")
	P.idle(w, 60)
end, "R 2, A 2, P, S:summoning, S:arrived, S:paid")
