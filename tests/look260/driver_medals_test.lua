-- (2.6.4 step 06a) Ten driving medals on the Trophy shelf.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function driverWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local d = T.driver(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	d.W.db.milestones = {}
	d.W.db.driveMedalsFor = opts.driveMedalsFor ~= nil and opts.driveMedalsFor or "2.6.4"
	if d.W.db.drive and d.W.db.drive.log then
		local l = d.W.db.drive.log
		l.rides, l.team, l.asks, l.ratings, l.shift, l.open = {}, {}, {}, {}, {}, {}
	end
	d.events = 0
	d.W.Listen("MILESTONE", function() d.events = d.events + 1 end)
	return w, d
end

local function log(d)
	return d.W.db.drive.log
end

local function earned(d, id)
	return d.W.db.milestones[id] ~= nil
end

local function addRide(l, at, copper, name, place, price)
	l.rides[#l.rides + 1] = table.concat({ at, copper, name or "Rider", place or "Orgrimmar", "t", price or copper }, ",")
end

test("driver medals 1: First Fare is earned on a paid ride and is quiet", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	addRide(l, 1700000000, 0, "Rider One", "Orgrimmar", 0)
	W.CheckMilestones()
	ok(not earned(d, "firstfare"), "unpaid ride does not earn First Fare")
	eq(d.events, 0, "no MILESTONE event")

	addRide(l, 1700000100, 50000, "Rider One", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(earned(d, "firstfare"), "paid ride earns First Fare")
	eq(d.events, 0, "First Fare is quiet (no second card over First fare!)")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 2: First Shift and Five in a Shift check paid rides per shift", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	local t0 = 1700000000
	-- paid ride with no shift (previous day): First Shift not earned
	addRide(l, t0 - 86400, 50000, "Rider Zero", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(not earned(d, "firstshift"), "no shift: First Shift not earned")

	-- shift 1 with 4 paid rides: First Shift earned, Five in a Shift not earned
	l.shift = { start = t0, stop = t0 + 3600 }
	for i = 1, 4 do
		addRide(l, t0 + i * 60, 50000, "Rider " .. i, "Orgrimmar", 50000)
	end
	W.CheckMilestones()
	ok(earned(d, "firstshift"), "shift with paid ride earns First Shift")
	ok(not earned(d, "fiveshift"), "four paid rides in a shift: no Five in a Shift")

	-- shift 2 on the same day with 1 paid ride: still not 5 in one shift
	l.shift = { start = t0 + 4000, stop = t0 + 7000 }
	addRide(l, t0 + 4100, 50000, "Rider 5", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(not earned(d, "fiveshift"), "4 in shift 1 + 1 in shift 2: still no Five in a Shift")

	-- 4 more paid rides in shift 2 -> 5 in shift 2 -> Five in a Shift earned
	for i = 6, 9 do
		addRide(l, t0 + 4100 + i * 60, 50000, "Rider " .. i, "Orgrimmar", 50000)
	end
	W.CheckMilestones()
	ok(earned(d, "fiveshift"), "5 paid rides in one shift earns Five in a Shift")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 3: First Tip and First Five Stars", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	local t0 = 1700000000
	addRide(l, t0, 50000, "Rider One", "Orgrimmar", 50000)
	l.ratings = { t0 .. ",4,r1,Rider One" }
	W.CheckMilestones()
	ok(not earned(d, "firsttip"), "no tip when copper == price")
	ok(not earned(d, "fivestars"), "4 stars does not earn First Five Stars")

	addRide(l, t0 + 60, 60000, "Rider Two", "Orgrimmar", 50000)
	l.ratings[#l.ratings + 1] = (t0 + 60) .. ",5,r2,Rider Two"
	W.CheckMilestones()
	ok(earned(d, "firsttip"), "copper > price earns First Tip")
	ok(earned(d, "fivestars"), "5-star rating earns First Five Stars")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 4: Ten Riders counts distinct paying riders", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	local t0 = 1700000000
	for i = 1, 9 do
		addRide(l, t0 + i * 3000, 50000, "Rider " .. i, "Orgrimmar", 50000)
	end
	-- repeat of Rider 1, and an unpaid 10th rider
	addRide(l, t0 + 30000, 50000, "Rider 1", "Orgrimmar", 50000)
	addRide(l, t0 + 33000, 0, "Rider Ten", "Orgrimmar", 0)
	W.CheckMilestones()
	ok(not earned(d, "tenriders"), "9 paying riders (plus repeat and unpaid): no Ten Riders")

	addRide(l, t0 + 36000, 50000, "Rider Ten", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(earned(d, "tenriders"), "10 distinct paying riders earns Ten Riders")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 5: Night Shift checks 00:00..04:59 server time (05:00 excluded)", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	-- Align server time with local time for deterministic os.time hour checks
	local at0500 = os.time({ year = 2026, month = 11, day = 5, hour = 5, min = 0, sec = 0 })
	local at0000 = os.time({ year = 2026, month = 11, day = 5, hour = 0, min = 0, sec = 0 })
	local nowFn = function() return time() end
	d.env.GetServerTime = nowFn

	addRide(l, at0500, 50000, "Rider One", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(not earned(d, "nightshift"), "05:00 server time does not earn Night Shift")

	addRide(l, at0000, 50000, "Rider Two", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(earned(d, "nightshift"), "00:00 server time earns Night Shift")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 6: Far Post (outside capitals) and Pathfinder (5 places)", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	local t0 = 1700000000
	-- 4 capitals: no Far Post, only 4 places
	for i, city in ipairs({ "Orgrimmar", "Undercity", "Thunder Bluff", "Stormwind" }) do
		addRide(l, t0 + i * 3000, 50000, "Rider " .. i, city, 50000)
	end
	W.CheckMilestones()
	ok(not earned(d, "farpost"), "capitals only: no Far Post")
	ok(not earned(d, "pathfinder"), "4 places: no Pathfinder")

	-- 5th place outside capitals: Ratchet -> earns both Far Post and Pathfinder
	addRide(l, t0 + 15000, 50000, "Rider 5", "Ratchet", 50000)
	W.CheckMilestones()
	ok(earned(d, "farpost"), "Ratchet (outside capitals) earns Far Post")
	ok(earned(d, "pathfinder"), "5 different places earns Pathfinder")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 7: Rush Hour (3 paid rides within 20 minutes: 19 min passes, 21 min fails)", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	local t0 = 1700000000
	-- 3 paid rides spanning 21 minutes
	addRide(l, t0, 50000, "A", "Orgrimmar", 50000)
	addRide(l, t0 + 600, 50000, "B", "Orgrimmar", 50000)
	addRide(l, t0 + 21 * 60, 50000, "C", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(not earned(d, "rushhour"), "21 minutes apart: no Rush Hour")

	-- 3 paid rides spanning 19 minutes
	addRide(l, t0 + 21 * 60 + 600, 50000, "D", "Orgrimmar", 50000)
	addRide(l, t0 + 21 * 60 + 19 * 60, 50000, "E", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(earned(d, "rushhour"), "19 minutes apart: earns Rush Hour")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 8: first-load backfill awards existing log medals quietly after login settles", function()
	local w = T.newWorld()
	local t0 = 1700000000
	local pre = {
		milestones = {},
		drive = {
			log = {
				rides = {
					t0 .. ",50000,Rider One,Ratchet,t,50000",
					(t0 + 60) .. ",60000,Rider Two,Orgrimmar,t,50000",
				},
				team = {}, asks = {}, ratings = { t0 .. ",5,r1,Rider One" },
				shift = { start = t0 - 10, stop = t0 + 120 }, open = {},
			},
		},
	}
	local d = T.driver(w, T.TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = pre } })
	local events = 0
	d.W.Listen("MILESTONE", function() events = events + 1 end)
	T.settle(w)
	w:advance(2)
	eq(d.W.db.driveMedalsFor, "2.6.4", "backfill marked once")
	eq(events, 0, "backfill is quiet (0 MILESTONE events)")
	ok(earned(d, "firstfare") and earned(d, "firstshift") and earned(d, "firsttip")
		and earned(d, "fivestars") and earned(d, "farpost"), "backfilled earned medals from log")
	ok(not earned(d, "tenriders"), "unearned medal stays unearned")
	-- Opening the Trophy shelf shows the Driving group
	local foundDriving = false
	for _, g in ipairs(d.W.UI.ShelfGroups()) do
		if g.id == "driving" then
			foundDriving = true
			eq(#g.items, 10, "10 driving medals in Driving group")
		end
	end
	ok(foundDriving, "ShelfGroups includes driving")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 9: DR.LogRide and DR.LogRating trigger W.CheckMilestones directly", function()
	local w, d = driverWorld()
	local W = d.W
	local DR = W.Drive
	DR.LogRide(60000, "Rider Tip", "t", 50000)
	ok(earned(d, "firstfare"), "DR.LogRide triggers CheckMilestones for First Fare")
	ok(earned(d, "firsttip"), "DR.LogRide triggers CheckMilestones for First Tip")
	eq(d.events, 1, "one MILESTONE event fired (for First Tip; First Fare is quiet)")

	DR.LogRating("ride-99", "Rider Tip", 5)
	ok(earned(d, "fivestars"), "DR.LogRating triggers CheckMilestones for First Five Stars")
	eq(d.events, 2, "second MILESTONE event fired for First Five Stars")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("driver medals 10: First Shift does not credit a ride from another hour's open minutes", function()
	local w, d = driverWorld()
	local W = d.W
	local l = log(d)
	local t0 = os.time({ year = 2026, month = 11, day = 5, hour = 14, min = 0, sec = 0 })
	local otherHourKey = os.date("%Y%m%d%H", t0 - 3600)
	l.open[otherHourKey] = 30
	addRide(l, t0, 50000, "Rider One", "Orgrimmar", 50000)
	W.CheckMilestones()
	ok(not earned(d, "firstshift"), "open minutes in a different hour do not earn First Shift")

	local sameHourKey = os.date("%Y%m%d%H", t0)
	l.open[sameHourKey] = 15
	W.CheckMilestones()
	ok(earned(d, "firstshift"), "open minutes in the ride's own hour earn First Shift")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
