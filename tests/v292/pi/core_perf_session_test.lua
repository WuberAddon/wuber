local T = ...
local test, ok = T.test, T.ok

test("v292 pi Core.Perf: Run restarting or stopping session does not leak outer call", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.Perf.SetOn(true)
	local okRun = W.Perf.Run("restart_outer", function()
		w.time = w.time + 0.05
		W.Perf.SetOn(true)
		w.time = w.time + 0.01
	end)
	ok(okRun, "Perf.Run succeeded")

	local rep = W.Perf.Report()
	ok(rep:find("0 calls", 1, true) ~= nil, "new session should have 0 calls, got:\n" .. rep)
	ok(rep:find("restart_outer", 1, true) == nil, "outer call leaked into new session:\n" .. rep)

	local okStop = W.Perf.Run("stop_outer", function()
		w.time = w.time + 0.02
		W.Perf.SetOn(false)
	end)
	ok(okStop, "Perf.Run stop succeeded")
	local repStop = W.Perf.Report()
	ok(repStop:find("0 calls", 1, true) ~= nil, "stopped session should have 0 calls, got:\n" .. repStop)
	ok(repStop:find("stop_outer", 1, true) == nil, "outer call leaked into stopped session:\n" .. repStop)

	T.clean(w)
end)
