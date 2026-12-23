-- The same messages as main: rides that do not happen, the driver's side and the game's boxes. The driver drops
-- the rider at every stage, an invite and a summon box said no to, a rider who walks out, a driver who closes.
-- Side by side: tests/lib/twin.lua.
-- Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function open(w, o)
	local d, r = P.driver(w, P.DRIVER, o), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return d, r, d.W.Drive
end

-- asked and in the driver's group
local function grouped(w, r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(1)
end

X.same("the driver drops the rider in the queue, with the invite up, in the group", function(w)
	local d, r, DR = open(w)
	DR.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "accepted")
	w:advance(2)
	DR.Do("DROP", P.RIDER)
	w:advance(2)
	P.over(w, d, r)
	DR.SetOpt("autoInvite", true)
	r.W.db.autoAccept = false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "accepted")
	w:advance(2)
	DR.Do("DROP", P.RIDER)
	w:advance(2)
	r.env.DeclineGroup()
	P.over(w, d, r)
	r.W.db.autoAccept = true
	grouped(w, r)
	DR.Do("DROP", P.RIDER)
	w:advance(5)
	P.over(w, d, r)
end, "R 3, A 3, N:busy 3, WUBERT.DROP 3")

X.same("an invite said no to and asked again too soon, a rider who walks out, a summon box said no to and asked again, a driver who closes", function(w)
	local d, r = open(w)
	local r2, r3 = P.rider(w, P.RIDER2), P.rider(w, P.RIDER3)
	T.settle(w)
	r.W.db.autoAccept = false
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "accepted")
	w:advance(2)
	r.env.DeclineGroup()
	P.wait(w, 10, "the driver's no", function() return P.state(r) == "declined" end)
	eq(r.W.ride.reason, "invite", "why")
	P.over(w, d, r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.wait(w, 10, "the driver's no", function() return P.state(r) == "declined" end)
	eq(r.W.ride.reason, "hold", "why")
	grouped(w, r2)
	w:leave(P.RIDER2)
	w:advance(10)
	r2.W.CancelRide()
	P.over(w, d, r2)
	grouped(w, r3)
	P.cast(w, d, P.RIDER3)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon box", function() return r3.player.pendingSummon end)
	w:advance(1)
	r3.env.C_SummonInfo.CancelSummon()
	P.wait(w, 150, "the ride gives up", function() return P.state(r3) == "failed" end)
	P.wait(w, 150, "the driver may cast again", function() return P.rowState(d, P.RIDER3) ~= "waiting" end)
	r3.W.ClearRide()
	P.knows(w, r3, P.DRIVER)
	P.request(w, r3, P.DRIVER)
	P.finish(w, d, r3)
	d.W.Drive.SetOpen(false)
	P.pay(w, d, r3, 10000)
	P.idle(w, 30)
	eq(r3.player.money, 490000, "the driver closed, the fare is still paid")
end, "R 5, A 4, C, N:invite, N:busy, N:hold, S:failed, S:arrived, S:paid, X")
