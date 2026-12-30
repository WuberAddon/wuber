-- 20261220-073701-H-Wuber-Net-Favourites-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle Net.Favourites: two drivers to a watched place within 4 s merge and pick the cheapest", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.ToggleWatch("Ratchet")
	local gotDrv, gotCount, gotList
	r.W.Listen("WATCH_HIT", function(drv, count, list)
		gotDrv, gotCount, gotList = drv, count, list
	end)
	w:inject(T.ANITA, "D~1~Ratchet~1413~500~500~20000~~open~1~0~~2.3.1", "CHANNEL")
	w:advance(0.5)
	w:inject(T.BOB, "D~1~Ratchet~1413~500~500~10000~~open~1~0~~2.3.1", "CHANNEL")
	w:advance(4.5)
	ok(gotDrv ~= nil, "WATCH_HIT fired")
	eq(gotCount, 2, "both open drivers arriving within 4 s are merged into one WATCH_HIT")
	eq(#gotList, 2, "WATCH_HIT list contains both drivers")
	eq(gotDrv.key, r.W.Key(T.BOB), "the cheapest driver in the 4 s batch is chosen")
	T.clean(w)
end)
