local T = ...
local test, eq = T.test, T.eq

test("v292 pi Stow.Here: stopping one watch of the same function leaves the other running", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	local S = c.W.Stow
	local n = 0
	local function onTick() n = n + 1 end
	local stop1 = S.Watch(onTick)
	local stop2 = S.Watch(onTick)
	eq(n, 2, "called once per Watch registration")
	stop1()
	w:advance(4.5)
	eq(n, 4, "second watch still runs every two seconds after stop1")
	c:fire("ZONE_CHANGED")
	eq(n, 5, "second watch still runs on zone change")
	stop2()
	w:advance(10)
	c:fire("ZONE_CHANGED_NEW_AREA")
	eq(n, 5, "stopped after stop2")
	T.clean(w)
end)
