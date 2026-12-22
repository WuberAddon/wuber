-- The shared pieces of a rider's pages as plain data and named acts (Wuber/UI/Rider/Booking.lua, Mod.Data and Mod.Acts): fly or
-- summon, "time is gold", the route, the rider's level, the bell of a place, "Leave group". The window is never built.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function world(o)
	local w = T.newWorld()
	local r = T.rider(w, nil, o)
	T.settle(w)
	return w, r, r.W, r.W.Mod("UI.Rider.Booking")
end
local function plain(v, path)
	local kind = type(v)
	if kind == "table" then
		ok(getmetatable(v) == nil, path .. ": no metatable")
		for k, x in pairs(v) do plain(x, path .. "." .. tostring(k)) end
	else ok(kind == "string" or kind == "number" or kind == "boolean", path .. " is a " .. kind) end
end
-- fly 9 min for 23s against a ready driver at 50s, with what is said otherwise
local function info(o)
	local i = { flySecs = 540, flightCost = 2300, fare = 5000, wait = 30, ready = 30, waitKnown = true, timeSaved = 510, rate = 100000 }
	for k, v in pairs(o or {}) do i[k] = v or nil end
	return i
end

test("v3 riderparts: fly or summon, every state in words", function()
	local w, _, _, Mod = world()
	local function says(o, want, what)
		local d = Mod.Data({ view = "compare", info = info(o) })
		plain(d, what)
		for k, v in pairs(want) do eq(d[k], v or nil, what .. ": " .. k) end
	end
	says(nil, { better = "summon", flyHead = "Fly", flyTime = "9 min", flyCost = "costing 23s", sumHead = "Summon", sumTime = "30 sec",
		sumCost = "costing 50s (net 27s)", sumCostShort = "costing 50s", verdict = "Summon wins by 9 min", line = false }, "timed, with both prices")
	says({ flyAbout = true, flightCost = false }, { flyTime = "about 9 min", flyCost = false, sumCost = "costing 50s", verdict = "Summon wins by about 9 min" }, "worked out, no price")
	says({ flyAbout = true }, { flyTime = "9 min", flyCost = "costing 23s" }, "a time beside its price has no about")
	says({ flySecs = false, timeSaved = 0 }, { flyTime = false, flyCost = "23s", better = "fly", verdict = "Flying is 27s cheaper" }, "a price without a time")
	says({ flightCost = 0, crossing = "zeppelin", flyHead = "Zeppelin", timeSaved = 0 },
		{ flyHead = "Zeppelin", flyCost = "free", better = "fly", verdict = "The zeppelin costs nothing" }, "a zeppelin")
	says({ flightCost = 9000 }, { sumCost = "costing 50s (saves 40s)" }, "a summon cheaper than the flight")
	says({ flightCost = 5000 }, { sumCost = "costing 50s" }, "the same price: nothing about saving")
	says({ line = "Net 27s vs flying" }, { sumCost = "costing 50s", line = "Net 27s vs flying" }, "the line below says the net")
	says({ wait = 120 }, { sumTime = "2 min" }, "minutes")
	says({ fare = 0 }, { sumTime = "about 30 sec", sumCost = "0g (saves 23s)" }, "on the house")
	says({ wait = false, waitKnown = false, ahead = 2 }, { sumTime = "2 ahead of you", sumCost = "50s (net 27s)", sumCostShort = "50s" }, "two ahead")
	says({ wait = false, waitKnown = false }, { sumTime = false, sumCost = "50s (net 27s)" }, "a wait nobody knows is not said")
	says({ timeSaved = 0, flightCost = 4900 }, { better = "same", verdict = "About the same" }, "even")
	local own = { state = "walk", from = "Thunder Bluff", flight = 420, ride = 660, total = 1080 }
	says({ own = own, flySecs = 1080, flightCost = false, flyHead = "On your own", timeSaved = 1020 },
		{ flyHead = "On your own", flyTime = "In all: at least 18 min", flyCost = false, verdict = "Saves at least 17 min" }, "a flight path the character lacks")
	eq(Mod.Data({ view = "compare" }), nil, "no driver: nothing to compare")
	T.clean(w)
end)

test("v3 riderparts: riders before you are said on the page too, and no wait is promised then", function()
	local w, r, W, Mod = world()
	W.TravelSaved = function() return 540, "same continent" end
	W.FlightCost = function() return nil end
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3, queue = 0, ahead = 2, heard = r.env.GetServerTime() }
	local d = Mod.Data({ view = "compare", driver = W.UI.Driver("mia runner") }) -- (as the page asks: UI.Driver's view has no "ahead" in it)
	eq(d.sumTime, "2 ahead of you") eq(d.sumCost, "50s", "and the fare without a wait")
	W.drivers["mia runner"].ahead = nil
	eq(Mod.Data({ view = "compare", driver = W.UI.Driver("mia runner") }).sumTime, "30 sec", "nobody before you: how long a summon takes")
	T.clean(w)
end)

test("v3 riderparts: the same table is filled again, and nothing of the last driver stays", function()
	local w, _, _, Mod = world()
	local out = Mod.Data({ view = "compare", info = info({ line = "a line" }) })
	local again = Mod.Data({ view = "compare", info = info({ flySecs = false, flightCost = 1000, wait = false, waitKnown = false }) }, out)
	ok(again == out, "one table")
	eq(out.line, nil, "the line is gone") eq(out.flyTime, nil, "the flight time too") eq(out.sumTime, nil, "and the wait")
	T.clean(w)
end)

test("v3 riderparts: time is gold as data, with its link to Settings as an offer", function()
	local w, r, W, Mod = world({ spot = "Orgrimmar", faction = "Horde" })
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Orgrimmar", { known = { "Thunder Bluff" } }))
	w:advance(0.5) w:closeTaxiMap(r) w:advance(2)
	local arg = { view = "gold", driver = { dest = "Gadgetzan", price = 20000, queue = 0 }, place = true }
	local d = Mod.Data(arg)
	plain(d, "gold")
	eq(#d.rows, 6, "own way, by summon, saves, worth, each minute, verdict")
	eq(d.rows[6].style, "verdict", "the verdict is last")
	eq(d.rate.act, "worth", "the rate is a link")
	eq(d.rate.label, Mod.RateLine(), "in the words of the rate")
	arg.place = nil
	eq(#Mod.Data(arg, d).rows, 3, "under the comparison: worth, each minute, verdict; the other rows are gone")
	W.TIMEGOLD_ON = false
	eq(Mod.Data(arg, d), nil, "switched off: nothing")
	W.TIMEGOLD_ON = true
	local opened
	W.UI.OpenSettings = function(at) opened = at end
	eq(W.UI.Act(Mod, d.rate.act), true, "the link's act")
	eq(opened, "worth", "opens the setting")
	T.clean(w)
end)

test("v3 riderparts: the route says from where, to where and how it crosses the sea", function()
	local w, _, W, Mod = world()
	W.DestHere = function() return "Brill", { name = "Brill", kind = "town" } end
	W.FlightRoute, W.FlightCost = function() return nil end, function() return nil end
	W.FLY = nil
	local d = Mod.Data({ view = "route", to = "Undercity" })
	plain(d, "route")
	eq(d.from, "Brill") eq(d.to, "Undercity") eq(d.via, nil, "no sea")
	eq(d.tip, "Brill to Undercity. From where you stand to where the driver summons you.")
	Mod.Data({ view = "route", from = "Orgrimmar", to = "Undercity", via = "zeppelin" }, d)
	eq(d.viaWord, "zeppelin") eq(d.tip, "Orgrimmar to Undercity. Flying there takes a zeppelin on the way.")
	Mod.Data({ view = "route", from = "Stormwind", to = "Ratchet", via = "boat" }, d)
	eq(d.tip, "Stormwind to Ratchet. Flying there takes a boat on the way.")
	eq(Mod.Data({ view = "route" }, d), nil, "nowhere to go")
	T.clean(w)
end)

test("v3 riderparts: the rider's level, none in Simple and none before Bronze", function()
	local w, _, W, Mod = world()
	W.SetAdvanced(true)
	local rides = 0
	W.TierProgress = function()
		local t = W.Tier(rides)
		return t, rides, 0, W.TIERS[t + 1] and W.TIERS[t + 1].at
	end
	local tierOf = W.Tier
	W.Tier = function(n) return tierOf(n or rides) end
	eq(Mod.Data({ view = "level" }), nil, "a new rider has no chip")
	rides = 9
	local d = Mod.Data({ view = "level" })
	plain(d, "level")
	eq(d.text, "Bronze rider") eq(d.medal, "tier_bronze")
	eq(d.tip, "Bronze from 3 rides, Silver from 10, Gold from 25. 1 more ride to the next level.")
	rides = 30
	eq(Mod.Data({ view = "level" }, d).text, "Gold rider") eq(d.tip, "Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level.")
	W.SetAdvanced(false)
	eq(Mod.Data({ view = "level" }, d), nil, "Simple")
	T.clean(w)
end)

test("v3 riderparts: the bell of a place, on and off by its act", function()
	local w, _, W, Mod = world()
	local arg = { view = "watch", place = "Ratchet" }
	local d = Mod.Data(arg)
	plain(d, "watch")
	eq(d.on, false) eq(d.off, nil) eq(d.tip, "Get a note the moment a driver to Ratchet comes online.")
	eq(W.UI.Act(Mod, d.act, d.arg), true, "the click")
	ok(W.IsWatched("Ratchet"), "the place is watched")
	eq(Mod.Data(arg, d).on, true) eq(d.tip, "You'll get a note when a driver to Ratchet comes online. Click to stop.")
	W.UI.Act(Mod, d.act, d.arg)
	eq(Mod.Data(arg, d).on, false, "and off again")
	W.UI.state.filter = { place = "Booty Bay" } -- (what the list shows is not this button's place)
	eq(Mod.Data({ view = "watch" }, d).off, "Search for a place first.", "no place yet") eq(d.tip, d.off)
	local fine, why = W.UI.Act(Mod, "watch")
	eq(fine, false) eq(why, "place", "and the act says why")
	T.clean(w)
end)

test("v3 riderparts: Leave group leaves, or says that only the game's menu can", function()
	local w, _, W, Mod = world()
	local d = Mod.Data({ view = "leave" })
	plain(d, "leave")
	eq(d.label, "Leave group")
	local works, said = true, nil
	W.LeaveGroup = function() return works end
	W.UI.Toast = function(text) said = text end
	eq(W.UI.Act(Mod, d.act), true) eq(said, "You left your group")
	works = false
	local fine, why = W.UI.Act(Mod, d.act)
	eq(fine, false) eq(why, "game") eq(said, "Leave your group from your portrait menu")
	T.clean(w)
end)
