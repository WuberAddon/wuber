-- tests/speed/longrun_mem_idle_city_test.lua: 6-hour memory & churn gate for the idle_city role.
local T = ...
local test, ok = T.test, T.ok
local L = dofile(T.dir .. "/speed/longrun_mem_lib.lua")

test("longrun memory: idle_city 6h floor growth < 1 MB and idle churn < 1 MB/min", function()
	local r = L.run(T, "idle_city")
	ok(r.growth < L.FLOOR_GROWTH_LIMIT_KB, string.format(
		"idle_city floor growth %.1f KB >= %d KB (h1=%.1f, h6=%.1f)",
		r.growth, L.FLOOR_GROWTH_LIMIT_KB, r.floorH1, r.floorH6))
	ok(r.idleAvg < L.IDLE_RATE_LIMIT_KB_MIN, string.format(
		"idle_city idle churn %.1f KB/min >= %d KB/min (max=%.1f)",
		r.idleAvg, L.IDLE_RATE_LIMIT_KB_MIN, r.idleMax))
end)
