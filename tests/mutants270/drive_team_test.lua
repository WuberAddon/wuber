-- Mutant-killing tests for Wuber/Drive/Team.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d
end

test("m270 drive.team: Send offline guard, Whisper rr-lock guard, Do nil field handling, raidRunner mode R", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	-- L215: DR.Send does nothing when DR.on is false (offline)
	local sentBefore = DR.comm and DR.comm.sent or 0
	DR.on = false
	DR.Send("HI", "test")
	eq(DR.comm and DR.comm.sent or 0, sentBefore, "DR.Send sends nothing when DR.on is false")

	-- L229: DR.Whisper does nothing when DR.Lock() == "rr"
	local oldLock = DR.Lock
	DR.Lock = function() return "rr" end
	local wBefore = DR.comm and DR.comm.sent or 0
	DR.Whisper(T.ANA, "PING", "1")
	eq(DR.comm and DR.comm.sent or 0, wBefore, "DR.Whisper blocked when Lock() == 'rr'")
	DR.Lock = oldLock

	-- L238: DR.Do preserves nil fields without turning them into "nil"
	local seenA, seenB
	local oldApply = DR.Apply
	DR.Apply = function(kind, who, a, b)
		if kind == "M270TEST" then seenA, seenB = a, b end
		if oldApply then return oldApply(kind, who, a, b) end
	end
	DR.Do("M270TEST", "hello", nil)
	DR.Apply = oldApply
	eq(seenA, "hello", "DR.Do passes non-nil field")
	eq(seenB, nil, "DR.Do keeps nil field as nil")

	-- L453: DR.apps[key].mode == "R" identifies raidRunner
	if type(DR.RaidRunner) == "function" then
		DR.apps = DR.apps or {}
		local k = d.W.Key(T.ANA)
		DR.apps[k] = { name = T.ANA, key = k, mode = "R", at = d.W.Now() }
		local rr = DR.RaidRunner()
		eq(rr, k, "mode 'R' marks raidRunner")
		DR.apps[k] = nil
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
