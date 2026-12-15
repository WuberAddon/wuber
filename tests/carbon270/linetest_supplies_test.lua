-- Proof test for Settings "What would this line do?" (Drive.LineTest) with portal + food/water lines (#793 / PR #843):
-- DR.WouldDo must match DR.PublicLine by holding portal requests that also ask for Mage food/water as "lead" unless
-- an active Wuber Eats Mage can supply what was asked, while still skipping offers below the driver's price.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("carbon270 line tester: portal request asking for food or water matches Drive.Queue (lead without Eats Mage, invite with one)", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, DR = a.W, a.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic, o.answerPortals = true, true, true, true
	DR.char().price = 10000 -- 1g
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)

	-- 1. Solo Warlock (no Eats Mage): portal + water/food waits as a lead; plain portal invites; low price skips
	eq(DR.WouldDo("wtb port to uc", "public").action, "invite", "plain portal request invites")
	local rWater = DR.WouldDo("wtb port to uc and water", "public")
	eq(rWater.action, "lead", "portal + water without Mage is held as a lead (got: " .. tostring(rWater.action) .. ")")
	ok(type(rWater.reason) == "string" and rWater.reason ~= "" and #rWater.reason <= 60, "short non-empty reason")
	eq(DR.WouldDo("lf port uc and food", "public").action, "lead", "portal + food without Mage is held as a lead")
	eq(DR.WouldDo("wtb port to uc and water 50s", "public").action, "skip", "offer below price still skips")

	-- 2. Active Wuber Eats Mage in group with water (no food): water line invites, food line stays a lead
	local origEats, origClass, origOnline = W.Eats, DR.UnitClassKey, DR.Online
	DR.units["mage helper"] = "party1"
	DR.UnitClassKey = function(k) return k == "mage helper" and "MAGE" or "WARLOCK" end
	DR.Online = function() return true end
	W.Eats = {
		Delivering = function() return false end,
		CanMake = function() return 0 end,
		Couriers = function() return { { key = "mage helper", maxWater = 5, maxFood = 0 } } end,
	}
	eq(DR.WouldDo("wtb port to uc and water", "public").action, "invite", "portal + water invites when crew Mage supplies water")
	eq(DR.WouldDo("lf port uc and food", "public").action, "lead", "portal + food stays lead when crew Mage only supplies water")

	W.Eats, DR.UnitClassKey, DR.Online = origEats, origClass, origOnline
	DR.units["mage helper"] = nil
	T.clean(w)
end)
