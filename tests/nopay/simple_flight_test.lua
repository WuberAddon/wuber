-- (3.0.0) What the summon costs beside flying is a line for Advanced: in Simple mode it stands neither on the page nor under the trade.
-- Loaded by tests/run.lua.
local T = ...
local test, eq = T.test, T.eq
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)

test("flying line: Simple mode shows no line about what the summon costs in flying", function()
	for _, simple in ipairs({ true, false }) do
		local st = {}
		for k, v in pairs(S.Rides.get("arrived")) do st[k] = v end
		st.simple = simple
		st.ride = {}
		for k, v in pairs(S.Rides.get("arrived").ride) do st.ride[k] = v end
		st.ride.flightCost, st.ride.flightExact = 2300, 1
		local w, c = S.scene(st)
		eq(c.W.Mod("UI.Rider.Ride").Data().pay.flight ~= nil, not simple, simple and "Simple" or "control: Advanced")
		T.clean(w)
		T.H.release()
		st.page, st.trade, st.ride.state = "strip", "Mia Runner", "paying"
		w, c = S.scene(st)
		local said = false
		for _, words in ipairs(c:visibleTexts()) do said = said or words:find("really costs", 1, true) ~= nil end
		eq(said, not simple, "under the trade window")
		T.clean(w)
		T.H.release()
	end
end)
