-- Mutation run guards for Wuber/Core/Perf.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	return w, c, c.W, c.W.Perf
end

-- guards Wuber/Core/Perf.lua:23 (drop statement: Perf.on not initialized to false)
-- guards Wuber/Core/Perf.lua:51 (return -> nil: IsOn returns nil instead of boolean)
-- guards Wuber/Core/Perf.lua:111 (Perf.Run skips fn or records when off)
test("mutation b9 core.perf: off by default and Run still returns fn results without recording", function()
	local w, _, _, Perf = setupClient()
	eq(Perf.on, false, "Perf.on starts false")
	eq(Perf.IsOn(), false, "Perf.IsOn() returns false by default")
	local okRun, a, b = Perf.Run("probe_off", function(x, y) return x + 1, y .. "!" end, 4, "hi")
	eq(okRun, true, "Perf.Run succeeds while off")
	eq(a, 5, "first return value preserved")
	eq(b, "hi!", "second return value preserved")
	local rep = Perf.Report()
	ok(rep:find("0 calls", 1, true) ~= nil, "no calls recorded while off")
	ok(rep:find("  none", 1, true) ~= nil, "empty report shows none")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:55 (drop statement: val = val == true)
-- guards Wuber/Core/Perf.lua:57 (drop statement: sessionToken not incremented on SetOn(true))
-- guards Wuber/Core/Perf.lua:65 (swap and->or: old timer turns off newer session)
test("mutation b9 core.perf: SetOn coerces non-boolean and sessionToken prevents stale timer auto-off", function()
	local w, _, _, Perf = setupClient()
	Perf.SetOn("yes")
	eq(Perf.IsOn(), false, "non-true truthy value coerces to false")

	Perf.SetOn(true)
	eq(Perf.IsOn(), true, "first session on")
	w:advance(300)
	Perf.SetOn(true)
	eq(Perf.IsOn(), true, "re-enabled session on at 300s")

	-- First session's 600s timer fires at t=600 (300s into second session)
	w:advance(305)
	eq(Perf.IsOn(), true, "stale timer from first session does not turn off second session")

	-- Second session's 600s timer fires at t=900
	w:advance(300)
	eq(Perf.IsOn(), false, "second session turns off after its own 600s")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:44 (if cond negated: checkTimeout inverted)
-- guards Wuber/Core/Perf.lua:45 (drop statement: checkTimeout fails to call SetOn(false))
-- guards Wuber/Core/Perf.lua:50 (drop statement: IsOn skips checkTimeout)
-- guards Wuber/Core/Perf.lua:129 (drop statement: Report skips checkTimeout)
test("mutation b9 core.perf: checkTimeout switches probe off in IsOn and Report when GetTime jumps", function()
	local w, c, _, Perf = setupClient()
	Perf.SetOn(true)
	eq(Perf.IsOn(), true, "probe is on")
	-- Jump GetTime directly without advancing W.After timers
	local baseTime = c.env.GetTime()
	c.env.GetTime = function() return baseTime + 601 end
	eq(Perf.IsOn(), false, "IsOn reflects timeout")
	local rep = Perf.Report()
	ok(rep:find("off", 1, true) ~= nil, "Report checks timeout and reports off")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:62 (drop statement: SetOn(true) does not clear previous stats)
-- guards Wuber/Core/Perf.lua:70 (stoppedAt not recorded on SetOn(false))
-- guards Wuber/Core/Perf.lua:130 (elapsed calculation broken)
test("mutation b9 core.perf: SetOn resets stats on enable and preserves elapsed time after off", function()
	local w, _, _, Perf = setupClient()
	Perf.SetOn(true)
	Perf.Run("first_run", function() w.time = w.time + 0.010 end)
	w:advance(5)
	Perf.SetOn(false)
	local offRep = Perf.Report()
	ok(offRep:find("5.0s, off,", 1, true) ~= nil, "off report preserves elapsed time")
	ok(offRep:find("first_run", 1, true) ~= nil, "off report preserves recorded handler")

	Perf.SetOn(true)
	local resetRep = Perf.Report()
	ok(resetRep:find("0.0s, on, 0 calls", 1, true) ~= nil, "re-enabling resets stats and elapsed time")
	ok(not resetRep:find("first_run", 1, true), "re-enabling clears previous handler stats")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:37 (cmp ~=->==: msNow fails when debugprofilestop is missing)
-- guards Wuber/Core/Perf.lua:39 (cmp ==->~=: msNow rejects number return)
-- guards Wuber/Core/Perf.lua:93 (swap and->or: finish runs arithmetic with nil t0/t1)
-- guards Wuber/Core/Perf.lua:95 (cmp <->>=: negative dt not clamped to 0)
test("mutation b9 core.perf: Run handles missing debugprofilestop and clamps negative dt", function()
	local w, c, _, Perf = setupClient()
	local origDbg = c.env.debugprofilestop
	c.env.debugprofilestop = false
	Perf.SetOn(true)
	local okNil, res = Perf.Run("no_dbg", function() return 42 end)
	eq(okNil, true, "Run succeeds without debugprofilestop")
	eq(res, 42, "return value preserved without debugprofilestop")
	ok(Perf.Report():find("0 calls", 1, true) ~= nil, "no call recorded without debugprofilestop")

	-- Simulate clock moving backwards between t0 and t1, and nil t1 after valid t0
	local seq = { 100, 90, 50 }
	local idx = 0
	c.env.debugprofilestop = function()
		idx = idx + 1
		if idx == 4 then return nil end
		return seq[idx] or 90
	end
	Perf.Run("backwards_clk", function() end)
	local okHalf = Perf.Run("half_nil", function() end)
	c.env.debugprofilestop = origDbg
	eq(okHalf, true, "Run succeeds when t1 is nil")
	local rep = Perf.Report()
	ok(rep:find("1 calls", 1, true) ~= nil, "call recorded")
	ok(rep:find("0.0ms", 1, true) ~= nil, "negative dt clamped to 0.0ms")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:102 (drop statement: count not incremented)
-- guards Wuber/Core/Perf.lua:103 (drop statement: total not accumulated)
-- guards Wuber/Core/Perf.lua:104 (cmp >-><=: worst not updated to larger dt)
-- guards Wuber/Core/Perf.lua:105 (drop statement: totalCalls not incremented)
test("mutation b9 core.perf: accumulates count, total, worst, and totalCalls accurately", function()
	local w, c, _, Perf = setupClient()
	local ticks = { 0, 5, 10, 30, 40, 42 }
	local i = 0
	c.env.debugprofilestop = function()
		i = i + 1
		return ticks[i] or 0
	end
	Perf.SetOn(true)
	local fn = function() end
	Perf.Run("same_tag", fn) -- 5ms
	Perf.Run("same_tag", fn) -- 20ms
	Perf.Run("same_tag", fn) -- 2ms
	local rep = Perf.Report()
	ok(rep:find("3 calls", 1, true) ~= nil, "totalCalls is 3")
	ok(rep:find("27.0ms (x3)", 1, true) ~= nil, "Top total shows 27.0ms (x3)")
	ok(rep:find("20.0ms (x3)", 1, true) ~= nil, "Top worst shows 20.0ms (x3)")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:117 (cmp <=->>: shortLabel truncates short names or skips long ones)
-- guards Wuber/Core/Perf.lua:118 (return -> nil: shortLabel returns nil)
test("mutation b9 core.perf: Report truncates long labels and caps total length at 600", function()
	local w, _, _, Perf = setupClient()
	Perf.SetOn(true)
	for i = 1, 8 do
		local tag = "very_long_handler_name_" .. i .. "_extra"
		Perf.Run(tag, function() w.time = w.time + 0.001 * i end)
	end
	local rep = Perf.Report()
	ok(#rep <= 600, "report length <= 600 (got " .. tostring(#rep) .. ")")
	ok(rep:find("..", 1, true) ~= nil, "long label truncated with ..")
	T.clean(w)
end)

-- guards Wuber/Core/Perf.lua:169 (drop statement: Command does not trim/lowercase arg)
-- guards Wuber/Core/Perf.lua:177 (return false->true: perf off returns true)
-- guards Wuber/Core/Perf.lua:184 (return -> nil: status command returns nil)
test("mutation b9 core.perf: Command trims and lowercases args and returns status boolean", function()
	local w, _, _, Perf = setupClient()
	eq(Perf.Command(""), false, "empty arg returns current off status")
	eq(Perf.Command("  ON  "), true, "trimmed uppercase ON enables probe and returns true")
	eq(Perf.Command("status"), true, "unknown arg returns current on status")
	eq(Perf.Command("  Off "), false, "trimmed mixed-case Off disables probe and returns false")
	T.clean(w)
end)
