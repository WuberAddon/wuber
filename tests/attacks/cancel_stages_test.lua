-- tests/attacks/cancel_stages_test.lua: Cancel at every later moment of a ride (a silent driver, invited, in the group, summoning), and
-- on a page that comes up while the fight already runs, over whatever invisible button is stuck there. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local eq, ok = T.eq, T.ok

local function screenOf(S) return S.r.W.UI.state.screens end
local function begin(S, way)
	if way == "stuck" then C.fightStuck(S) elseif way == "drawn" then C.fight(S) end
	S.w:advance(0.5)
end

-- how far the ride is when the player cancels
local STAGES = {
	{ "invited", "the driver sent the invitation", function(S) C.stage(S, "invited") end },
	{ "ingroup", "the rider is in the driver's group", function(S) C.joined(S) end },
	{ "summoning", "the summon is being cast", function(S) C.joined(S) C.stage(S, "summoning") end },
}
for _, way in ipairs(C.CANCEL_WAYS) do
	A.attack("cancel-silent-" .. way, "the first driver never answered, the second is asked: both lists end empty; " .. way, function()
		local S = C.booked(SCREENS.place)
		begin(S, way)
		C.waitFor(S, "the second driver's turn", function() return S.r.W.ride and S.r.W.ride.driverKey == S.bkey end)
		S.w:advance(1)
		A.promise(not C.holds(S, T.ANITA) and C.holds(S, T.BOB), "a silent driver is let go before the next one is asked")
		C.cancels(S, screenOf(S).finding.cancel, T.BOB, way)
	end)
	for _, stage in ipairs(STAGES) do
		A.attack("cancel-" .. stage[1] .. "-" .. way, stage[2] .. "; " .. way, function()
			local S = C.booked(SCREENS.confirm)
			C.accepted(S)
			stage[3](S)
			eq(S.r.W.UI.state.screen, "found", "control: the ride's page is up")
			begin(S, way)
			C.cancels(S, screenOf(S).found.cancel, T.ANITA, way)
		end)
	end
end

-- The invisible Request was stuck when the fight began. The request goes out, and on the page that follows Cancel lies where Request was.
for _, name in ipairs({ "confirm", "place", "home" }) do
	local screen = SCREENS[name]
	A.attack("cancel-next-" .. screen.id, "Request is stuck in a fight; asked from " .. screen.name .. ", then Cancel on the page that follows", function()
		local S = C.scene()
		local b = C.open(S, screen)
		C.fightStuck(S)
		S.w:advance(0.5)
		S.r:clickOn(b)
		S.w:advance(1.5)
		eq(S.r.W.ride and S.r.W.ride.driverKey, S.akey, "control: the driver is asked")
		eq(S.r.W.UI.state.screen, "finding", "control: the page that looks for a driver is up")
		C.cancelInBigPlace(S)
		C.cancels(S, screenOf(S).finding.cancel, T.ANITA, "stuck")
	end)
end

-- The other way round: Cancel is stuck, and Request of the page opened next lies where it was.
for _, name in ipairs({ "confirm", "place", "home" }) do
	local screen = SCREENS[name]
	A.attack("request-next-" .. screen.id, "Cancel is stuck in a fight; the ride is cancelled, then Request on " .. screen.name, function()
		C.requestAfterCancel(screen)
	end)
end

-- A small card over one end of Cancel: the rest of it still cancels.
for _, way in ipairs({ "quiet", "stuck", "drawn" }) do
	A.attack("edge-cancel-" .. way, "a card floats over the edge of Cancel; " .. way, function()
		local S = C.booked(SCREENS.confirm)
		C.cardOnEdge(S, screenOf(S).finding.cancel, T.ANITA, way)
	end)
end

-- The fight began on the page that looks for a driver; the ride's page is made and drawn during it.
for _, way in ipairs({ "stuck", "drawn" }) do
	A.attack("cancel-later-" .. way, "the driver says yes during the fight, then Cancel on the ride's page; " .. way, function()
		local S = C.booked(SCREENS.confirm)
		ok(rawget(screenOf(S), "found") == nil, "control: the ride's page was never up")
		if way == "stuck" then C.cancelInBigPlace(S) end
		begin(S, way)
		C.accepted(S)
		S.w:advance(1)
		C.cancels(S, screenOf(S).found.cancel, T.ANITA, way)
	end)
end
