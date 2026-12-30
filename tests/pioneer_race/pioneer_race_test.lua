-- Tests for 2.6.4 step 04a: Pioneer Drivers race line and places-left constants.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function setupDriver(w, name, opts)
	opts = opts or {}
	local d = T.driver(w, name or T.BOB)
	T.settle(w)
	d.W.PIONEER_PLACES = opts.places or 1000
	d.W.PIONEER_LEFT = opts.left ~= nil and opts.left or 82
	if opts.listed then
		local rs = d.W.Ruleset() or "EU-PvE"
		d.W.PIONEERS = { riders = {}, drivers = { [rs] = { d.W.Me() } } }
	else
		d.W.PIONEERS = { riders = {}, drivers = {} }
	end
	d.W.db.drive.stats.rides = opts.paidRides ~= nil and opts.paidRides or 1
	local ch = d.W.Char()
	ch.rank = { n = opts.confirmed ~= nil and opts.confirmed or 317, seen = {} }
	if opts.advanced ~= nil then
		d.W.SetAdvanced(opts.advanced)
	end
	T.openDrive(d)
	return d
end

test("pioneer_race: constants and race line at 317 of 420 with 82 left, plus singular 1 place left", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { simple = true })
	T.settle(w)
	eq(d.W.PIONEER_PLACES, 1000, "W.PIONEER_PLACES is 1000")
	eq(type(d.W.PIONEER_LEFT), "number", "W.PIONEER_LEFT is a number")
	ok(d.W.PIONEER_LEFT >= 0 and d.W.PIONEER_LEFT <= d.W.PIONEER_PLACES, "W.PIONEER_LEFT in 0..1000")

	d.W.PIONEER_LEFT = 82
	d.W.db.drive.stats.rides = 1
	d.W.Char().rank = { n = 317, seen = {} }
	T.goOnline(d)
	T.openDrive(d)
	eq(d.W.Advanced(), false, "starts in Simple mode")
	local box = d.W.Driver.ui.console.pioneerRace
	ok(box ~= nil and box:IsVisible(), "pioneerRace box visible in Simple mode")
	eq(plain(box.text:GetText()), "Pioneer Driver: 317 of 420 confirmed summons.",
		"shows confirmed summons line in Simple mode at 317/420")
	eq(plain(box.sub:GetText()), "82 of 1000 places were left when this version came out.",
		"shows places left line in Simple mode with 82 left")

	-- Advanced mode also shows it
	d.W.SetAdvanced(true)
	d.W.Driver.RefreshNow()
	eq(plain(box.text:GetText()), "Pioneer Driver: 317 of 420 confirmed summons.",
		"shows confirmed summons line in Advanced mode")
	eq(plain(box.sub:GetText()), "82 of 1000 places were left when this version came out.",
		"shows places left line in Advanced mode")

	-- Singular when 1 place left
	d.W.PIONEER_LEFT = 1
	d.W.Driver.RefreshNow()
	eq(plain(box.sub:GetText()), "1 of 1000 place was left when this version came out.",
		"1 place left reads in the singular")
	T.clean(w)
end)

test("pioneer_race: hidden before first paid fare, at 0 left, at 420 summons, and for listed driver", function()
	-- Before first paid fare -> hidden; after first paid fare -> shown
	local w1 = T.newWorld()
	local d1 = setupDriver(w1, T.BOB, { paidRides = 0, confirmed = 317, left = 82 })
	ok(not hasText(d1, "Pioneer Driver:"), "hidden before first paid fare")
	d1.W.db.drive.stats.rides = 1
	d1.W.Driver.RefreshNow()
	ok(hasText(d1, "Pioneer Driver: 317 of 420 confirmed summons."), "shown after first paid fare")
	T.clean(w1)

	-- 0 places left -> hidden
	local w2 = T.newWorld()
	local d2 = setupDriver(w2, T.BOB, { paidRides = 5, confirmed = 317, left = 0 })
	ok(not hasText(d2, "Pioneer Driver:"), "hidden when W.PIONEER_LEFT is 0")
	T.clean(w2)

	-- 420 confirmed summons -> hidden
	local w3 = T.newWorld()
	local d3 = setupDriver(w3, T.BOB, { paidRides = 5, confirmed = 420, left = 82 })
	ok(not hasText(d3, "Pioneer Driver:"), "hidden at 420 confirmed summons")
	T.clean(w3)

	-- Already listed as Pioneer Driver -> hidden
	local w4 = T.newWorld()
	local d4 = setupDriver(w4, T.BOB, { paidRides = 5, confirmed = 317, left = 82, listed = true })
	ok(not hasText(d4, "Pioneer Driver:"), "hidden for already-listed Pioneer Driver")
	T.clean(w4)
end)

test("pioneer_race: close button hides line for that character only", function()
	local w = T.newWorld()
	local d = setupDriver(w, T.BOB, { paidRides = 2, confirmed = 317, left = 82 })
	ok(hasText(d, "Pioneer Driver: 317 of 420 confirmed summons."), "visible before clicking close")

	local closeBtn = d.W.Driver.ui.console.pioneerRace and d.W.Driver.ui.console.pioneerRace.close
	ok(closeBtn ~= nil and closeBtn:IsVisible(), "close button exists and is visible")
	d:clickOn(closeBtn)

	eq(d.W.Char().pioneerRaceHidden, true, "pioneerRaceHidden saved on character")
	ok(not hasText(d, "Pioneer Driver:"), "hidden after clicking close")
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "Pioneer Driver:"), "stays hidden after RefreshNow")

	-- Another character on a fresh client does not inherit pioneerRaceHidden
	local d2 = setupDriver(w, T.CAL, { paidRides = 2, confirmed = 10, left = 82 })
	eq(d2.W.Char().pioneerRaceHidden, false, "other character has pioneerRaceHidden = false")
	ok(hasText(d2, "Pioneer Driver: 10 of 420 confirmed summons."), "other character still sees the race line")
	T.clean(w)
end)

test("pioneer_race: hidden for helper role and in raid mode", function()
	local w = T.newWorld()
	local d = setupDriver(w, T.BOB, { paidRides = 2, confirmed = 317, left = 82 })
	ok(hasText(d, "Pioneer Driver: 317 of 420 confirmed summons."), "visible for driver in sell mode")

	-- Helper role -> hidden
	local origRole = d.W.Drive.Role
	d.W.Drive.Role = function() return "helper" end
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "Pioneer Driver:"), "hidden when D.Role() == 'helper'")
	d.W.Drive.Role = origRole

	-- Raid mode -> hidden
	local origMode = d.W.Drive.Mode
	d.W.Drive.Mode = function() return "raid" end
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "Pioneer Driver:"), "hidden when RaidMode() is true")
	d.W.Drive.Mode = origMode
	d.W.Driver.RefreshNow()
	ok(hasText(d, "Pioneer Driver: 317 of 420 confirmed summons."), "visible again when back to driver sell mode")
	T.clean(w)
end)
