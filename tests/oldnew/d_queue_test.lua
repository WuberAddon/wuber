-- The same messages as main: more riders than one. The queue and its places, "Take the next rider while one is on the
-- way", a last ride. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function three(w)
	local d = P.driver(w)
	local rs = { P.rider(w, P.RIDER), P.rider(w, P.RIDER2), P.rider(w, P.RIDER3) }
	T.settle(w)
	return d, rs, d.W.Drive
end

X.same("three riders ask at once and are served one after another; the second leaves the queue and asks again", function(w)
	local d, rs, DR = three(w)
	DR.SetOpt("oneAtATime", true)
	P.open(w, d)
	for _, r in ipairs(rs) do P.knows(w, r, P.DRIVER) end
	for _, r in ipairs(rs) do P.request(w, r, P.DRIVER) end
	w:advance(2)
	eq(P.rowState(d, P.RIDER2), "queued", "the second waits")
	eq(P.rowState(d, P.RIDER3), "queued", "the third waits")
	eq(rs[3].W.ride.position, 2, "the third rider's place")
	P.cancel(w, rs[2])
	w:advance(2)
	eq(rs[3].W.ride.position, 1, "moved up")
	P.idle(w, 33)
	P.request(w, rs[2], P.DRIVER)
	P.finish(w, d, rs[1], 10000, 5)
	P.finish(w, d, rs[3], 10000, 4)
	P.finish(w, d, rs[2], 10000, 3)
	for _, r in ipairs(rs) do eq(r.player.money, 490000, r.player.name .. " paid once") end
	eq(d.player.money, 1030000, "the driver was paid three times")
	P.idle(w, 20)
end, "R 4, A 4, P 3, C, S:invited 3, S:arrived 3, S:paid 3, T 3")

X.same("two riders in the group at once, the next one taken while one is on the way, then the last ride: busy", function(w)
	local d, rs, DR = three(w)
	DR.SetOpt("takeNextRider", true)
	P.open(w, d)
	for _, r in ipairs(rs) do P.knows(w, r, P.DRIVER) end
	P.request(w, rs[1], P.DRIVER)
	P.request(w, rs[2], P.DRIVER)
	P.reach(w, rs[1], "ingroup")
	P.reach(w, rs[2], "ingroup")
	-- the third rider's click crosses "Last ride"
	P.request(w, rs[3], P.DRIVER, function() DR.SetLastRide(true) end)
	P.wait(w, 10, "the driver's no", function() return P.state(rs[3]) == "declined" end)
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.cast(w, d, P.RIDER2)
	P.takeSummon(w, rs[1])
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, rs[2])
	P.pay(w, d, rs[1], 10000)
	P.pay(w, d, rs[2], 10000)
	P.stars(w, rs[1], 5)
	P.stars(w, rs[2], 1)
	-- (the driver's clicks thank the riders and take them out of the group; then the shift is over)
	P.wait(w, 60, "the last ride closes the shift", function() if DR.IsOpen() then P.press(d) end return not DR.IsOpen() end)
	w:advance(10)
	eq(d.player.money, 1020000, "paid twice")
end, "R 3, A 2, N:busy, S:invited 2, S:arrived 2, S:paid 2, T 2, X", { advanced = true })
