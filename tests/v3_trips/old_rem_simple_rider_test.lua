-- Cases taken out of tests/v24/rem_simple_rider_test.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- helper: three completed rides with one driver to a place (for usual, habit, tier and Wrapped)
local function seedRides(r, driverName, dest, extraMonths)
	local key = r.W.Key(driverName)
	local nowTs = (type(r.env.time) == "function" and r.env.time()) or 1763600000
	local list = {
		{ dest = dest, driver = driverName, driverKey = key, at = nowTs - 7200, price = 5000, saved = 540, stars = 5 },
		{ dest = dest, driver = driverName, driverKey = key, at = nowTs - 86400 - 3600, price = 5000, saved = 540, stars = 5 },
		{ dest = dest, driver = driverName, driverKey = key, at = nowTs - 2 * 86400 - 3600, price = 5000, saved = 540, stars = 5 },
	}
	if extraMonths then
		for i = 1, 3 do
			list[#list + 1] = { dest = dest, driver = driverName, driverKey = key, at = nowTs - 35 * 86400 - i * 3600, price = 5000, saved = 540, stars = 5 }
			list[#list + 1] = { dest = dest, driver = driverName, driverKey = key, at = nowTs - 65 * 86400 - i * 3600, price = 5000, saved = 540, stars = 5 }
		end
	end
	r.W.db.rides = list
	r.W.db.totals = nil -- tiers, habits and Wrapped count from the trips again
end

test("v24 simple rider: 15 Trips hides habit chips, Milestones and Wrapped in Simple, moves history up, keeps Rainchecks", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	seedRides(r, T.ANITA, "Ratchet", true)
	r.W.Raincheck = r.W.Raincheck or {}
	r.W.Raincheck.Mine = function()
		return { { id = "rc1", state = "active", driver = T.ANITA, cover = 5000 } }
	end
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(0.5)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	eq(#r:findText("Go-to:", false, true), 0, "habit chips hidden in Simple")
	eq(#r:findText("Spent ", false, true), 0, "spent chip hidden in Simple")
	eq(#r:findText("Milestones", false, true), 0, "Milestones hidden in Simple")
	eq(#r:findText("First Ride", false, true), 0, "milestone grid hidden in Simple")
	eq(#r:findText("Wrapped", false, true), 0, "Wrapped hidden in Simple")
	ok(#r:findText("Rainchecks (1)", false, true) > 0, "Rainchecks stays in Simple")
	ok(#r:findText("Your trips", false, true) > 0, "Your trips visible in Simple")
	local simpleHistTop = r.W.UI.trips.histTop
	r.W.SetAdvanced(true)
	w:advance(0.5)
	ok(#r:findText("Go-to:", false, true) > 0, "habit chips shown in Advanced")
	-- r50 H24-01: the first medal row hides under the cue at scroll 0, so scroll the folded page a little first
	do
		local M, tv = r.W.Mod("UI.Rider.Trips"), r.W.Mod("UI.Rider.Trips").view()
		-- (the Wrapped card and chips push the grid down: scroll until its first row lies whole above the cue)
		local y = math.min(math.max(100, (tv.gridTop or 0) + 96 - ((tv.clipH or 470) - 30) + 2), tv.scrollMax or 0)
		tv.scroll, tv.scrollTarget = y, y
		tv.content:ClearAllPoints()
		tv.content:SetPoint("TOPLEFT", tv.clip, "TOPLEFT", 0, y)
		M.trimCells()
	end
	ok(#r:findText("First Ride", false, true) > 0, "milestone grid shown in Advanced")
	ok(#r:findText("Wrapped", false, true) > 0, "Wrapped shown in Advanced")
	ok(#r:findText("Rainchecks (1)", false, true) > 0, "Rainchecks stays in Advanced")
	ok(simpleHistTop < r.W.UI.trips.histTop, "Your trips moved up in Simple when power-user blocks hid")
	T.clean(w)
end)
