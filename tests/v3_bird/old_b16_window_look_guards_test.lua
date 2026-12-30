-- Cases taken out of tests/mutation/b16_window_look_guards_test.lua when version 3 was split up: they look at the screens of the part "bird" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeRider()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.rider(w, "Dan Miller", { zone = "Orgrimmar" })
	T.settle(w)
	return w, c, c.W, c.W.UI
end

---------------------------------------------------------------------------
-- Wuber/UI/Bird.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Bird.lua:86 (cmp >=-> <: Pick requires summon to save at least 60s)
test("mutation b16 bird Pick skips drivers when summon saves under 60 seconds", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	local origCost, origTime = W.FlightCost, W.FlightTime
	W.drivers["warlock-one"] = {
		key = "warlock-one", name = "Warlock One", short = "Warlock",
		dest = "Thunder Bluff", price = 5000, state = "open",
	}
	W.FlightCost = function() return 1000 end
	W.FlightTime = function() return 70, "own" end -- 70 - 30 = 40 < 60
	local d = Bird.Pick()
	eq(d, nil, "driver saving only 40s is not picked")

	W.FlightTime = function() return 120, "own" end -- 120 - 30 = 90 >= 60
	local d2, info2 = Bird.Pick()
	ok(d2 ~= nil, "driver saving 90s is picked")
	eq(d2.key, "warlock-one", "picked expected driver")
	eq(info2.back, 90, "time back is 90s")
	W.FlightCost, W.FlightTime = origCost, origTime
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:89 (cmp <-> >=: Pick chooses cheaper driver when prominence is equal)
test("mutation b16 bird Pick chooses cheaper driver among equal prominence", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	local origCost, origTime, origDrivers, origProm = W.FlightCost, W.FlightTime, UI.Drivers, UI.Prominence
	local list = {
		{ key = "expensive-one", name = "Expensive One", short = "Expensive", dest = "Thunder Bluff", price = 9000, state = "open" },
		{ key = "cheap-one", name = "Cheap One", short = "Cheap", dest = "Thunder Bluff", price = 3000, state = "open" },
	}
	UI.Drivers = function() return list end
	UI.Prominence = function() return 1 end
	W.FlightCost = function() return 1000 end
	W.FlightTime = function() return 180, "own" end
	local d = Bird.Pick()
	ok(d ~= nil, "a driver was picked")
	eq(d.key, "cheap-one", "cheaper driver wins tie")
	W.FlightCost, W.FlightTime, UI.Drivers, UI.Prominence = origCost, origTime, origDrivers, origProm
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:293 (cmp >-> <=: Message distinguishes price > cost, == cost, and < cost)
test("mutation b16 bird Message formats price above, equal to, and below flight cost", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	local d = { short = "Ada", dest = "Gadgetzan", price = 5000 }
	local mHigher = Bird.Message(d, { cost = 2000, secs = 180, back = 150, about = false })
	ok(mHigher:find("really ", 1, true) ~= nil, "higher price shows net cost")
	local mEqual = Bird.Message(d, { cost = 5000, secs = 180, back = 150, about = false })
	ok(mEqual:find("costs the same as flying", 1, true) ~= nil, "equal price says same as flying")
	local mCheaper = Bird.Message(d, { cost = 8000, secs = 180, back = 150, about = false })
	ok(mCheaper:find("saves ", 1, true) ~= nil, "cheaper summon says it saves gold")
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:348 (cmp ==-> ~=: Why reports off when birdTip is false)
test("mutation b16 bird Why reports off when Flight offers setting is disabled", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	W.db.birdTip = false
	local why = Bird.Why()
	ok(type(why) == "string" and why:find("off", 1, true) ~= nil, "Why explains birdTip is off")
	W.db.birdTip = true
	T.clean(w)
end)
