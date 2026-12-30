-- Round 37 b2: UI.SummonWait and the Skip the bird card. (3.0.0) Both count the same wait for every driver (W.SUMMON_SECS), whatever
-- average the driver sends.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function setup(avg)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, service = "Wuber", heard = r.env.GetTime(), avgSummon = avg }
	W.ride = { id = "gJBrSi", state = "done", driver = "anita lift", driverKey = "anita lift", dest = "Orgrimmar", price = 5000 }
	return w, r, W
end

test("r37 b2: UI.SummonWait gives the shared wait, whatever is sent", function()
	local w, r, W = setup(nil)
	local UI = W.UI
	ok(type(UI.SummonWait) == "function", "UI.SummonWait is there")
	local def = W.SUMMON_SECS or 30
	eq(UI.SummonWait({}), def, "nil")
	eq(UI.SummonWait({ avgSummon = 9 }), def, "9")
	eq(UI.SummonWait({ avgSummon = 10 }), def, "10")
	eq(UI.SummonWait({ avgSummon = 45.7 }), def, "45.7")
	eq(UI.SummonWait({ avgSummon = 900 }), def, "900")
	eq(UI.SummonWait({ avgSummon = 901 }), def, "901")
	eq(UI.SummonWait({ avgSummon = "abc" }), def, "a string")
	eq(UI.SummonWait(), def, "no table")
	T.clean(w)
end)

test("r37 b2: a driver averaging 300 s with a 200 s flight is picked like any other; the why-text speaks of the shared wait", function()
	local w, r, W = setup(300)
	local Mod = W.Mod("UI.Bird")
	local real = W.FlightTime
	W.FlightTime = function() return 200, "est" end
	local d, info = Mod.Pick()
	eq(d and d.key, "anita lift", "picked")
	eq(info.back, 200 - W.SUMMON_SECS, "back")
	W.FlightTime = function() return 25, "est" end
	eq(Mod.Pick(), nil, "a flight as quick as a summon: nobody")
	w:openTaxiMap(r, { { name = "Thunder Bluff, Mulgore", type = "CURRENT" }, { name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 } })
	w:advance(0.5)
	ok(Mod.Why() and Mod.Why():find("shorter than a summon's wait", 1, true), "why: " .. tostring(Mod.Why()))
	W.FlightTime = real
	T.clean(w)
end)

test("r37 b2: a driver averaging 45 s with a 150 s flight is picked, back is the flight less 30, as without an average", function()
	local w, r, W = setup(45)
	local Mod = W.Mod("UI.Bird")
	local real = W.FlightTime
	W.FlightTime = function() return 150, "est" end
	local d, info = Mod.Pick()
	ok(d, "picked")
	eq(info.back, 150 - (W.SUMMON_SECS or 30), "back")
	W.drivers["anita lift"].avgSummon = nil
	local _, info2 = Mod.Pick()
	eq(info2.back, 150 - (W.SUMMON_SECS or 30), "no average: as before")
	W.FlightTime = real
	T.clean(w)
end)

test("r37 b2: for a driver who says no average the card's back and the booking card's time saved are the same number", function()
	local w, r, W = setup(nil)
	local f1, f2 = W.FlightTime, W.TravelSaved
	W.FlightTime = function() return 150, "est" end
	W.TravelSaved = function() return 150, "est" end
	local _, info = W.Mod("UI.Bird").Pick()
	ok(info, "picked")
	local di = W.Mod("UI.Rider.Booking").DialInfo(W.UI.Drivers()[1], 5000)
	eq(di.timeSaved, info.back, "same number")
	eq(info.back, 120, "150 less 30")
	W.FlightTime, W.TravelSaved = f1, f2
	T.clean(w)
end)
