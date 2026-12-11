-- Placeholder of the rings build: the many-clients proof of "off = unchanged" (tests/lib/swarm.lua) is filled in here.
local T = ...
local test, ok = T.test, T.ok

test("rings off = unchanged: many clients", function()
	-- Not run yet: it waits for the many-clients harness (tests/lib/swarm.lua), which is merged later. The lead replaces
	-- this body with the proof: hundreds of clients, switch off as the code is and stripped, the same traffic.
	print("      SKIPPED (waits for the many-clients harness): rings off = unchanged: many clients")
	ok(true, "skipped: waits for the many-clients harness")
end)
