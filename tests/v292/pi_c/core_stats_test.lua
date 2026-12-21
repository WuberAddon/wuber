local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261219-230106-H-Wuber-Core-Stats-lua.lua
test("pitrickle Core.Stats: CheckMilestones driveMedalsFor backfill does not swallow new rider milestones", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)

	r.W.db.driveMedalsFor = nil
	r.W.db.milestones = {}
	r.W.db.tierSeen = 0
	r.W.db.rides = {}
	r.W.db.totals = nil

	local fired = {}
	local origFire = r.W.Fire
	r.W.Fire = function(ev, ...)
		if ev == "MILESTONE" then fired[#fired + 1] = { ... } end
		return origFire(ev, ...)
	end

	r.W.AddTrip({ at = 1700049600, driver = "Anita Lift", driverKey = "anita lift", dest = "Ratchet", price = 500 })
	local new = r.W.CheckMilestones()

	ok(#new > 0, "newly earned rider milestone is returned")
	eq(#fired, 1, "MILESTONE event fires for newly earned rider milestone")
	ok((r.W.db.milestones.first or 0) > 0, "first ride milestone is stamped with time(), not 0")
	T.clean(w)
end)
