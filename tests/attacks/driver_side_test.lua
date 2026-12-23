-- tests/attacks/driver_side_test.lua: the other end of a request, a Cancel and a yes. What the rider sends reaches the driver's own
-- list, in the driver's fight too; what the driver answers never raises the price. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

A.attack("driver-fights-asked", "the driver is in a fight as the request comes: it waits in her list", function()
	local S = C.scene()
	local b = C.open(S, SCREENS.confirm)
	C.fight(S, S.a)
	S.w:advance(0.5)
	C.mark(S)
	S.r:clickOn(b)
	S.w:advance(0.3)
	C.oneRequest(S, C.sent(S), "after", { to = T.ANITA, place = C.PLACE, price = C.SHOWN })
	T.clean(S.w)
end)

A.attack("driver-fights-cancelled", "the driver is in a fight as the rider cancels: the rider leaves her list", function()
	local S = C.booked(SCREENS.confirm)
	T.ok(C.holds(S, T.ANITA), "control: the rider is in her list")
	C.fight(S, S.a)
	S.w:advance(0.5)
	C.cancels(S, S.r.W.UI.state.screens.finding.cancel, T.ANITA, "after")
end)

for _, fight in ipairs({ false, true }) do
	A.attack("yes-dearer-page" .. (fight and "-fight" or ""), "asked at 1g 1s the driver says yes at 8g" .. (fight and ", in a fight" or ""), function()
		local S = C.booked(SCREENS.confirm)
		if fight then C.fight(S) end
		A.promise(C.yesKeepsPrice(S, T.ANITA, C.HIKED, C.SHOWN), "and the ride goes on")
		A.promise(C.seesPrice(S.r, C.SHOWN), "at the 1g 1s the page says")
		T.clean(S.w)
	end)
end
A.attack("yes-dearer-place", "\"up to 1g 2s\", asked at 1g 1s: the driver says yes at 1g 2s", function()
	local S = C.booked(SCREENS.place)
	A.promise(C.yesKeepsPrice(S, T.ANITA, 10200, C.SHOWN), "and the ride goes on")
	T.clean(S.w)
end)
A.attack("yes-dearer-next", "the second driver of a booking says yes at 8g", function()
	local S = C.booked(SCREENS.place)
	C.declineNow(S, T.ANITA)
	C.yesKeepsPrice(S, T.BOB, C.HIKED, 10200)
	T.clean(S.w)
end)
