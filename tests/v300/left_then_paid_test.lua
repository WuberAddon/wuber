-- 3.0.0: a rider leaves with the summon on their screen, comes back, rides and pays. "Left after the summon" says nothing about them any
-- more. It stays for everybody else, and for a ride they did take and never paid.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function leftAtTheBox()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "box", function() return r.player.pendingSummon end)
	w:advance(3)
	w:leave(P.RIDER)
	w:advance(5)
	eq(#d.W.Drive.LeftUnpaidList(), 1, "control: the driver is asked about them")
	return w, d, r
end
local function back(w, d, r)
	r.W.CancelRide()
	r.W.ClearRide()
	w:advance(40)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
end

test("v300 left at the box, back, landed and paid: nothing is left to decide about them", function()
	local w, d, r = leftAtTheBox()
	back(w, d, r)
	P.reach(w, r, "ingroup")
	eq(#d.W.Drive.LeftUnpaidList(), 1, "back in the group is not paid yet")
	local other = d.W.Drive.leftUnpaid[P.key(P.RIDER)]
	d.W.Drive.leftUnpaid["dan miller"] = { key = "dan miller", name = "Dan Miller", due = 10000, at = other.at, c = { key = "dan miller", state = "waiting" } }
	P.finish(w, d, r, 10000)
	w:advance(5)
	eq(d.W.Drive.Due(P.row(d, P.RIDER)), 0, "control: paid")
	local list = d.W.Drive.LeftUnpaidList()
	eq(#list, 1, "one row less")
	eq(list[1].key, "dan miller", "the other player's stays")
	T.clean(w)
end)

test("v300 took the first summon and never paid it, back, landed and paid the second: the first is still open", function()
	local w, d, r = leftAtTheBox()
	d.W.Drive.leftUnpaid[P.key(P.RIDER)].c.summonAccepted = true
	back(w, d, r)
	P.finish(w, d, r, 10000)
	w:advance(5)
	eq(#d.W.Drive.LeftUnpaidList(), 1, "still for the driver to decide")
	T.clean(w)
end)
