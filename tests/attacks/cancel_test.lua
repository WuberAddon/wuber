-- tests/attacks/cancel_test.lua: Cancel always cancels the live ride or booking, whoever the driver is by now, out of a fight and in
-- one, on the page that looks for a driver and on the ride's page. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local eq, ok = T.eq, T.ok

local function screenOf(S) return S.r.W.UI.state.screens end
local function begin(S, way)
	if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
	S.w:advance(0.5)
	local over, button = S.r.env.WuberCancelButton, screenOf(S)[S.r.W.UI.state.screen].cancel
	if way == "drawn" then
		ok(S.r:topAt(button) ~= over, "control: the invisible button is away in the fight")
	else
		eq(S.r:topAt(button), over, "control: the invisible button lies over the drawn one")
	end
end

for _, way in ipairs(C.CANCEL_WAYS) do
	A.attack("cancel-hop-" .. way, "the booking went on to the next driver, the page still names the first; " .. way, function()
		local S = C.booked(SCREENS.place)
		begin(S, way)
		local button = screenOf(S).finding.cancel
		C.declineNow(S, T.ANITA)
		eq(S.r.W.ride and S.r.W.ride.driverKey, S.bkey, "control: the second driver is asked now")
		ok(C.sees(S.r, "Anita") and not C.sees(S.r, "Bob"), "control: the page still names the first driver")
		C.cancels(S, button, T.BOB, way)
	end)

	A.attack("cancel-ask-" .. way, "a request that waits for its answer; " .. way, function()
		local S = C.booked(SCREENS.confirm)
		begin(S, way)
		C.cancels(S, screenOf(S).finding.cancel, T.ANITA, way)
	end)

	A.attack("cancel-ride-" .. way, "a ride the driver said yes to, whose price and place changed since; " .. way, function()
		local S = C.booked(SCREENS.confirm)
		C.accepted(S)
		begin(S, way)
		C.undrawn(S, function() S.a.offer.price = C.HIKED end, function() return S.r.W.drivers[S.akey].price == C.HIKED end)
		C.cancels(S, screenOf(S).found.cancel, T.ANITA, way)
	end)

	A.attack("cancel-yes-" .. way, "the driver said yes a moment ago, the page still looks for one; " .. way, function()
		local S = C.booked(SCREENS.place)
		begin(S, way)
		local button = screenOf(S).finding.cancel
		S.w:inject(T.ANITA, table.concat({ "A", S.r.W.PROTO, S.r.W.ride.id, C.SHOWN, 5 }, "~"), "WHISPER", S.r)
		eq(S.r.W.ride.state, "accepted", "control: the driver said yes")
		eq(S.r.W.UI.state.screen, "finding", "control: the page is not drawn again yet")
		C.cancels(S, button, T.ANITA, way)
	end)
end

A.attack("cancel-moved", "a drag of the window was left hanging (the button-up was lost)", function()
	local S = C.booked(SCREENS.place)
	S.r.W.UI.state.moving = true
	S.w:advance(1.5)
	C.cancels(S, screenOf(S).finding.cancel, T.ANITA, "after")
end)

A.attack("cancel-sliding", "clicked in the moment the page slides in", function()
	local S = C.booked(SCREENS.place)
	S.r.W.UI.state.animUntil = S.r.env.GetTime() + 0.4
	S.r.W.UI.RefreshNow()
	C.cancels(S, screenOf(S).finding.cancel, T.ANITA, "after")
end)
