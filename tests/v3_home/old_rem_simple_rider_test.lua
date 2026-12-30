-- Cases taken out of tests/v24/rem_simple_rider_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- helper: three completed rides with one driver to a place (for usual, habit, tier and Wrapped)
local function seedRides(r, driverName, dest, extraMonths)
	local key = r.W.Key(driverName)
	local nowTs = (type(r.env.time) == "function" and r.env.time()) or 1763600000
	local list = {
		{ dest = dest, driver = driverName, driverKey = key, at = nowTs - 7200, price = 10000, saved = 540, stars = 5 },
		{ dest = dest, driver = driverName, driverKey = key, at = nowTs - 86400 - 3600, price = 10000, saved = 540, stars = 5 },
		{ dest = dest, driver = driverName, driverKey = key, at = nowTs - 2 * 86400 - 3600, price = 10000, saved = 540, stars = 5 },
	}
	if extraMonths then
		for i = 1, 3 do
			list[#list + 1] = { dest = dest, driver = driverName, driverKey = key, at = nowTs - 35 * 86400 - i * 3600, price = 10000, saved = 540, stars = 5 }
			list[#list + 1] = { dest = dest, driver = driverName, driverKey = key, at = nowTs - 65 * 86400 - i * 3600, price = 10000, saved = 540, stars = 5 }
		end
	end
	r.W.db.rides = list
	r.W.db.totals = nil -- tiers, habits and Wrapped count from the trips again
end

test("v24 simple rider: 3 list watch bell hidden in Simple while the empty state asks for a summon", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(1)
	r:clickText("See all drivers")
	w:advance(0.5)
	r:clickText("Ratchet")
	w:advance(0.5)
	ok(#r:findText("Drivers to Ratchet", false, true) > 0, "filtered to Ratchet")
	eq(#r:findText("Tell me when one opens", false, true), 0, "list watch button hidden in Simple")
	r.W.SetAdvanced(true)
	w:advance(0.5)
	eq(#r:findText("Tell me when one opens", false, true), 0, "nor in Advanced while the driver is open (3.0.0)")
	for _, x in pairs(r.W.drivers) do x.state = "busy" end
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(#r:findText("Tell me when one opens", false, true) > 0, "list watch button shown in Advanced once the driver is busy")
	r.W.SetAdvanced(false)
	w:advance(0.5)
	T.goOffline(d)
	w:advance(2)
	ok(#r:findText("Ask for a summon", false, true) > 0, "a price can be offered, in Simple too: whoever asks is told")
	eq(#r:findText("Tell me when a driver opens", false, true), 0, "(3.0.0) and no second button for it")
	eq(#r:findText("Tell me when one opens", false, true), 0, "the old list form is gone from the empty state")
	T.clean(w)
end)

test("v24 simple rider: 7 raid card uses the screen's one main button even with usual and drivers listed", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true, spot = "Orgrimmar" })
	seedRides(r, d.player.name, "Ratchet")
	-- (fga f2) the first click lands while the splash is up: its press ends the splash, and the first-open guide would
	-- come over Home 0.6 s later and take the click on Your usual (by design); this test is about the raid button
	r.W.db.coach = true
	r.W.db.firstOpen = nil -- (the window opens by itself at a new player's first login: tests/v3_first_open/; here the player opens it)
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(2)
	local asked = 0
	local raidInfo = { runner = T.BOB, place = "Molten Core", summoners = { T.BOB }, queued = false }
	r.W.UI.RaidHere = function() return raidInfo end
	r.W.Drive.RaidAsk = function()
		asked = asked + 1
		raidInfo.queued = true
		return true
	end
	r.W.UI.Toggle(true)
	w:advance(1)
	ok(#r:findText("Get summoned to Molten Core", false, true) > 0, "raid card shown")
	local mine = r.W.UI.state.cards[r.W.Key(d.player.name)]
	ok(mine and mine:IsVisible(), "the usual driver keeps their row (3.0.0: the card is a row like the others)")
	eq(#r:findText("Summon me", false, true), 1, "exactly one Summon me button")
	eq(#r:findText("Ride again", false, true), 0, "no second Ride again main button while raid button shows")
	-- the scrolled list is clipped in the game but the fake game still hit-tests a row behind the button: click the button itself
	r:click(r:clickable(r:findText("Summon me", false, true)[1]))
	w:advance(0.5)
	eq(asked, 1, "clicking main button invokes RaidAsk")
	ok(#r:findText("You're on the summon list", false, true) > 0, "raid card shows queued text")
	eq(#r:findText("Summon me", false, true), 0, "raid main button gone once queued")
	ok(#r:findText("Ride again · Ratchet · 1g", false, true) > 0, "main button falls back to Ride again when queued")
	raidInfo.queued = false
	r.W.UI.Refresh(true)
	w:advance(0.5)
	r:clickOn(r.W.UI.state.cards[r.W.Key(d.player.name)])
	w:advance(0.5)
	ok(#r:findText("Summon to Ratchet", false, true) > 0, "clicking their row opens Confirm")
	T.clean(w)
end)
