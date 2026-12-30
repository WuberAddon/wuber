-- E3b-12: determinism & isolation tests for the two full-suite transcript diffs:
-- 1) (3.0.0) the drivers' rows are kept by T.List, which has no pool filled by pairs(): that test went.
-- 2) tests/hunt/lib.lua must not leak H.textMetrics on Hunt.init() and must apply/restore it on every Hunt.build().
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, rider, settle, clean = T.newWorld, T.rider, T.settle, T.clean

-- guard: Hunt.init and runPromise live in the test tree (tests/hunt/lib.lua), so the addon base cannot fail this; it keeps the isolation
test("e3b-12: Hunt.init does not leak H.textMetrics and Hunt.runPromise applies/restores it on every run", function()
	local oldTM = H.textMetrics
	H.textMetrics = nil
	local Hunt = dofile(T.dir .. "/hunt/lib.lua")
	Hunt.init({})
	eq(H.textMetrics, nil, "Hunt.init must not leak H.textMetrics")

	for runIdx = 1, 2 do
		H.textMetrics = nil
		local res = Hunt.runPromise("nowayout.rider_not_stuck_after_cancelled_trade", { role = "rider", ride = "arrived" }, 1, { always = false })
		eq(res.status, "pass", "run " .. runIdx .. ": " .. tostring(res.seen or res.detail or res.status))
		eq(H.textMetrics, nil, "run " .. runIdx .. ": Hunt.runPromise must restore H.textMetrics")
	end
	H.textMetrics = oldTM
end)

-- guard: the watch lives in the test tree (tests/hunt/lib/universal_util.lua), so the addon cannot fail this. It notes every message
-- of a world as long as the world lives: left on, it made the six-hour memory test red whenever a test of the hunt had run before it.
test("e3b-12: the hunt's watch on every world is off until a test asks for it", function()
	eq(H.huntWatch, nil, "the runner starts every test with the watch off")
	local U = dofile(T.dir .. "/hunt/lib/universal_util.lua")
	ok(newWorld().huntU, "control: a world of a test that asked is watched")
	H.huntWatch = nil -- as tests/run.lua does before the next test
	local w = newWorld()
	eq(w.huntU, nil, "a world of a test that did not ask keeps no log")
	ok(U.world({ w = w }).huntU, "and is watched once somebody asks for this world")
end)
