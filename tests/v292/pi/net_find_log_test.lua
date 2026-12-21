-- 20261220-074804-H-Wuber-Net-FindLog-lua
local T = ...
local test, eq = T.test, T.eq

test("pitrickle findlog: OnLogin resets sessionHeardN so sessionHeard does not evict after 1 driver", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	-- Fill sessionHeard up to SESSION_CAP (500)
	for i = 1, 500 do
		W.FindLog.Heard("driver" .. i, "channel")
	end

	-- Re-trigger login reset; tables are cleared, counters should also reset
	c:fire("PLAYER_LOGIN")
	W.FindLog.Clear()

	W.FindLog.Heard("anita", "channel")
	w:advance(1)
	W.FindLog.Heard("testchar", "channel")
	w:advance(1)
	W.FindLog.Heard("anita", "channel")

	local anitaHeard = 0
	for _, e in ipairs(W.db.findLog or {}) do
		if e.e == "heard" and e.key == "anita" then
			anitaHeard = anitaHeard + 1
		end
	end
	eq(anitaHeard, 1, "same driver should only be logged as heard once in a session")

	T.clean(w)
end)
