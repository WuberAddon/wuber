-- Tests of Core.Runtime (garage keeper 2): per-dispatch scratch cache for W.UnitName,
-- W.InCombat, W.InGroup, W.InInstance clears at the end of each event and on W.Try.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("Core.Runtime: per-event cache cuts repeat game calls and clears after OnEvent and W.Try", function()
	local w = T.newWorld()
	local c = T.rider(w, "Bob")
	local W, env = c.W, c.env

	local calls = { unit = 0, combat = 0, group = 0, inst = 0 }
	local fakeName, fakeCombat, fakeGroup, fakeInst = "Bob", false, false, false
	local origUnit, origCombat, origGroup, origInst = env.UnitName, env.InCombatLockdown, env.IsInGroup, env.IsInInstance
	env.UnitName = function(u) calls.unit = calls.unit + 1; return fakeName end
	env.InCombatLockdown = function() calls.combat = calls.combat + 1; return fakeCombat end
	env.IsInGroup = function() calls.group = calls.group + 1; return fakeGroup end
	env.IsInInstance = function() calls.inst = calls.inst + 1; return fakeInst end

	local onEvent = W.frame:GetScript("OnEvent")
	local got = {}
	W.On("GARAGE_TEST_EVT", function()
		got[1] = { W.UnitName("player"), W.InCombat(), W.InGroup(), W.InInstance() }
		fakeName, fakeCombat, fakeGroup, fakeInst = "Alice", true, true, true
		got[2] = { W.UnitName("player"), W.InCombat(), W.InGroup(), W.InInstance() }
		W.Try("garage", function() end)
		got[3] = { W.UnitName("player"), W.InCombat(), W.InGroup(), W.InInstance() }
	end)

	onEvent(W.frame, "GARAGE_TEST_EVT")
	eq(calls.unit, 2, "UnitName called once before W.Try, once after")
	eq(calls.combat, 2, "InCombatLockdown called once before W.Try, once after")
	eq(calls.group, 2, "IsInGroup called once before W.Try, once after")
	eq(calls.inst, 2, "IsInInstance called once before W.Try, once after")
	eq(got[1][1], "Bob", "first read sees initial UnitName")
	eq(got[2][1], "Bob", "second read in same event uses cache")
	eq(got[2][2], false, "second InCombat in same event uses cache")
	eq(got[3][1], "Alice", "read after W.Try sees updated UnitName")
	eq(got[3][2], true, "read after W.Try sees updated InCombat")

	-- After OnEvent finishes, cache is cleared: a new value is seen immediately.
	fakeName, fakeCombat, fakeGroup, fakeInst = "Cara", false, true, false
	eq(W.UnitName("player"), "Cara", "cache cleared after OnEvent for UnitName")
	eq(W.InCombat(), false, "cache cleared after OnEvent for InCombat")
	eq(W.InGroup(), true, "cache cleared after OnEvent for InGroup")
	eq(W.InInstance(), false, "cache cleared after OnEvent for InInstance")
	eq(calls.unit, 3, "outside OnEvent does not stay cached")

	env.UnitName, env.InCombatLockdown, env.IsInGroup, env.IsInInstance = origUnit, origCombat, origGroup, origInst
end)
