-- Proof tests for 2.6.4 step 06b: Riders helped ("You have brought 212 riders where they needed to be. +7 tonight.").
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function seedRide(c, at, copper, name, team)
	local l = c.W.db.drive.log
	if team then
		l.team[#l.team + 1] = string.format("%d,%d,%s,Orgrimmar,Lock1,Lock1", at, copper, name or "Rider")
	else
		l.rides[#l.rides + 1] = string.format("%d,%d,%s,Orgrimmar,t,%d", at, copper, name or "Rider", copper)
	end
end

local function clearLog(c)
	c.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {} }
end

test("riders_helped: DR.RidersHelped counts all-time and tonight paid rides from the log", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR = d.W.Drive
	ok(type(DR.RidersHelped) == "function", "DR.RidersHelped exists")

	local nowSec = d.env.time()
	clearLog(d)
	local total, tonight = DR.RidersHelped()
	eq(total, 0, "empty log total is 0")
	eq(tonight, 0, "empty log tonight is 0")

	-- Free ride (0 copper) and crew team ride do not count in this driver's own paid rides
	seedRide(d, nowSec - 10, 0, "FreeRider")
	seedRide(d, nowSec - 10, 5000, "TeamRider", true)
	total, tonight = DR.RidersHelped()
	eq(total, 0, "0-copper and team rides do not count")
	eq(tonight, 0, "0-copper and team rides tonight is 0")

	-- One paid ride before shift, one paid ride during open shift
	seedRide(d, nowSec - 7200, 5000, "OldRider")
	d.W.db.drive.log.shift = { start = nowSec - 600, seen = nowSec }
	-- Stub selling open so ShiftCheck keeps the shift open
	d.W.db.drive.open = true
	seedRide(d, nowSec - 60, 5000, "ShiftRider")
	total, tonight = DR.RidersHelped()
	eq(total, 2, "all-time paid rides = 2")
	eq(tonight, 1, "this shift paid rides = 1")

	-- Closed shift -> tonight is 0, all-time remains 2
	d.W.db.drive.open = false
	d.W.db.drive.log.shift = { start = nowSec - 600, stop = nowSec - 10, seen = nowSec - 10 }
	total, tonight = DR.RidersHelped()
	eq(total, 2, "all-time paid rides remains 2 when closed")
	eq(tonight, 0, "tonight is 0 when shift is closed")

	T.clean(w)
end)

test("riders_helped: singular and plural wording via W.Plural", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local D = d.W.Driver
	ok(type(D.RidersHelpedText) == "function", "D.RidersHelpedText exists")

	eq(D.RidersHelpedText(0, 0), nil, "0 rides -> nil")
	eq(D.RidersHelpedText(1, 0), "You have brought 1 rider where they needed to be.", "1 rider, 0 tonight")
	eq(D.RidersHelpedText(1, 1), "You have brought 1 rider where they needed to be. +1 tonight.", "1 rider, +1 tonight")
	eq(D.RidersHelpedText(212, 7), "You have brought 212 riders where they needed to be. +7 tonight.", "212 riders, +7 tonight")

	T.clean(w)
end)

test("riders_helped: shows on unfolded console and Shift complete card", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local nowSec = d.env.time()
	clearLog(d)
	seedRide(d, nowSec - 7200, 5000, "OldRider")
	seedRide(d, nowSec - 60, 5000, "ShiftRider")
	if d.W.Drive.SetOpen then d.W.Drive.SetOpen(true) end
	d.W.db.drive.log.shift = { start = nowSec - 600, seen = nowSec }

	d.wide = true
	d.W.db.coach = true
	if d.W.UI and d.W.UI.WindowWide then d.W.UI.WindowWide(true) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	if d.W.Driver and d.W.Driver.RefreshNow then d.W.Driver.RefreshNow() end
	w:advance(1)
	if d.W.Driver and d.W.Driver.RefreshNow then d.W.Driver.RefreshNow() end
	ok(hasText(d, "You have brought 2 riders where they needed to be. +1 tonight."), "unfolded console shows riders helped")

	-- Shift complete card
	d.W.Driver.lastShift = { start = nowSec - 600, stop = nowSec, open = 600, rides = 1, copper = 5000, tips = 0, crewRides = 0, crewCopper = 0 }
	d.W.Driver.ShowSheet("shift")
	w:advance(1)
	ok(hasText(d, "You have brought 2 riders where they needed to be. +1 tonight."), "shift complete card shows riders helped")

	T.clean(w)
end)

test("riders_helped: hides at 0 rides, omits +tonight when closed, clamps tonight to total, and drops before rank when compacting", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local D = d.W.Driver
	local nowSec = d.env.time()
	clearLog(d)
	d.wide = true
	d.W.db.coach = true
	if d.W.UI and d.W.UI.WindowWide then d.W.UI.WindowWide(true) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	if D.RefreshNow then D.RefreshNow() end
	w:advance(1)

	-- 0 rides: hidden on unfolded console and Shift complete card (even if lastShift.rides > 0)
	ok(not hasText(d, "You have brought"), "0 rides hides riders helped on console")
	D.lastShift = { start = nowSec - 600, stop = nowSec, open = 600, rides = 3, copper = 15000, tips = 0, crewRides = 0, crewCopper = 0 }
	D.ShowSheet("shift")
	w:advance(1)
	local s = d.W.UI.drive.screens.shift
	ok(not s.helped:IsShown(), "0 logged rides hides s.helped even when lastShift.rides > 0")
	s.frame:Close(true)

	-- 2 rides, closed shift -> console shows all-time without +tonight
	seedRide(d, nowSec - 7200, 5000, "OldRider1")
	seedRide(d, nowSec - 3600, 5000, "OldRider2")
	d.W.Fire("DRIVE_LOG")
	if D.RefreshNow then D.RefreshNow() end
	w:advance(1)
	ok(hasText(d, "You have brought 2 riders where they needed to be."), "closed shift shows all-time riders helped")
	ok(not hasText(d, "tonight."), "closed shift omits +tonight on console")

	-- Clamp: lastShift.rides = 5 with only 2 logged rides -> clamps tonight to 2
	D.lastShift = { start = nowSec - 600, stop = nowSec, open = 600, rides = 5, copper = 25000, tips = 0, crewRides = 0, crewCopper = 0 }
	D.ShowSheet("shift")
	w:advance(1)
	ok(plain(s.helped.wuberText) == "You have brought 2 riders where they needed to be. +2 tonight.", "clamps tonight to total")

	-- Compacting: when room is tight with Fair split rows + rank countdown, helped drops before rank
	d.W.Char().rank = { n = 43, seen = {} }
	local sb, root = D.ui.console.statusBox, D.ui.root
	sb.GetBottom = function() return 480 end
	root.GetBottom = function() return 0 end
	D.lastShift.cut = {
		rows = {
			{ key = d.W.myKey, name = T.BOB, casts = 5, clicks = 0, share = 21000 },
			{ key = "vex shade", name = "Vex Shade", casts = 2, clicks = 1, share = 12000 },
			{ key = "nyla", name = "Nyla", casts = 0, clicks = 3, share = 9000 },
		},
		rule = "clicks",
		pct = 40,
	}
	s.update()
	ok(s.compact == true, "tight room compacts shift card")
	ok(s.rank:IsShown(), "rank stays shown when helped is dropped first")
	ok(not s.helped:IsShown(), "helped drops before rank when compacting")

	T.clean(w)
end)
