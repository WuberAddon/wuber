-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local SI = "s" -- (design 1 H: money is letters, "23s", no coin icons)
local function G(s) return "|cfff9c53e" .. s .. "|r" end -- (design 1 P) an amount beside a time is gold letters
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

local MIA, BEA, DAN, GUS, SLY = "Mia Runner", "Bea Jones", "Dan Rider", "Gus Hill", "Sly Fox"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

-- a rider whose ride (driven by Mia, summoned by Bea) is at `state`
local function riderWithRide(state, extra, opts)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local ride = { id = "r6", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = BEA, payto = "Bea", summoner = BEA, service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.db.tipPct = 0
	r.W.Fire("RIDE")
	return w, r
end

---------------------------------------------------------------------------
-- streaks (#19): streak days, favourite driver, lifetime spent on Trips and Done
---------------------------------------------------------------------------

local function statsOf(r, s)
	r.W.Stats = function()
		local base = { rides = 6, places = 3, spent = 32000, saved = 3600, savedValue = 10000, favouriteDriver = MIA,
			favouriteKey = key(MIA), favouriteCount = 5, streakDays = 4 }
		for k, v in pairs(s or {}) do base[k] = v end
		return base
	end
end

test("r6 ui: streaks - Trips shows the streak, the go-to driver and the lifetime spent; Done the same in one line", function()
	local w, r = riderWithRide("done", { paid = 5000 })
	statsOf(r)
	r.W.UI.Show("done")
	w:advance(3)
	ok(has(r, "4-day ride streak · 5 rides with Mia · 3g 20s in all", true), "Done: " .. texts(r))
	r.W.UI.Dismiss(true)
	w:advance(1)
	r:clickText("Trips")
	w:advance(2)
	-- (3.0.0) three columns, each a value over what it is; their tooltips keep the long lines
	local function column(name)
		for _, h in ipairs(r.W.UI.trips.habits) do if h:IsVisible() and h.label:GetText() == name then return h.value:GetText() end end
	end
	eq(column("Ride streak"), "4 days", "Trips streak: " .. texts(r))
	eq(column("Your go-to driver"), "Mia", "go-to driver: " .. texts(r))
	eq(column("Spent on summons"), "3g 20s", "spent: " .. texts(r))
	local long = r.W.UI.TripsHabits()
	eq(long[2], "4-day ride streak · ride tomorrow to keep it", "the streak chip's tooltip")
	eq(long[1], "Your go-to driver: Mia · 5 rides", "the go-to chip's tooltip")
	eq(long[3], "Spent 3g 20s on summons in all", "the spent chip's tooltip")
	-- a one-day streak or a one-ride favourite says nothing
	statsOf(r, { streakDays = 1, favouriteCount = 1 })
	r.W.UI.UpdateTrips()
	w:advance(1)
	ok(not has(r, "Ride streak", true) and not has(r, "go-to driver", true), "nothing to say: " .. texts(r))
	eq(column("Spent on summons"), "3g 20s", "what was spent stays: " .. texts(r))
	clean(w)
end)

test("r6 ui: flight - the pay strip, Found and Done use the ride's cost (fare + tip); Trips shows the lifetime", function()
	local w, r = riderWithRide("arrived", { flightCost = 2300, flightExact = 1 })
	r.W.FlightCost = function() return 9999, 1 end -- the ride's own cost wins
	r.W.db.tipPct = 20
	r.W.UI.Show("found")
	w:advance(2)
	-- fare 50s + 20% tip = 60s: 60 - 23 = 37
	ok(has(r, "Flying here costs " .. G("23" .. SI) .. " · this summon really costs " .. G("37" .. SI), true), "Found: " .. texts(r))
	-- the trade with the driver: the strip's line
	w:addBot(MIA, { spot = "Orgrimmar" })
	H.state[r.env.TradeFrame].shown = true
	r.W.ride.state = "paying"
	w:openTrade(w:player(MIA), r.player)
	w:advance(1)
	ok(#r:findText("^Wuber: Pay Bea") > 0, "the strip")
	ok(#r:findText("Flying here costs 23s · this summon really costs 37s", false, true) >= 1, "under the strip (the game world: plain s): " .. texts(r))
	w:tradeCancel(r.player)
	-- Done: what was paid
	r.W.ride.state, r.W.ride.paid = "done", 6000
	r.W.Fire("RIDE")
	r.W.UI.Show("done")
	w:advance(2)
	ok(has(r, "Flying: " .. G("23" .. SI) .. " · this summon really cost " .. G("37" .. SI), true), "Done: " .. texts(r))
	-- unpaid: no flight line
	r.W.ride.unpaid, r.W.ride.paid = true, nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not has(r, "Flying", true), "unpaid: no flight line")
	-- Trips: the lifetime (the engine's W.Stats().flightSaved; exact costs only, never "about")
	statsOf(r, { flightSaved = 41200, flightAbout = true })
	r.W.UI.Dismiss(true)
	w:advance(1)
	r:clickText("Trips")
	w:advance(2)
	ok(has(r, "4g 12s saved vs flying", true), "Trips, the time-saved caption: " .. texts(r))
	eq(r.W.UI.TripsHabits()[4], "Saved 4g 12s of flight costs", "and the long line")
	ok(not has(r, "Saved about", true), "never 'about'")
	statsOf(r, { flightSaved = 0 })
	r.W.db.uiFlightSaved = nil
	r.W.UI.UpdateTrips()
	ok(not has(r, "saved vs flying", true), "none: hidden")
	clean(w)
end)
