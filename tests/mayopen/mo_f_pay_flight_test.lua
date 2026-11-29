-- May-I-open, group f: the pay window waits for a cinematic and at most 20 s for the map, the mid-flight offer a fight hid comes back, the full-screen moments skip a cinematic (P12, P13, P15).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


local MIA = "Mia Runner"

local function payWorld()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local t0 = r.env.GetTime()
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = t0, queue = 0, ver = "2.3.0" }
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	r.W.ride = { id = "mo12", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = t0, payee = MIA, payto = "Mia", service = "Mia's Rides" }
	return w, r
end

test("mayopen f: P12 the pay window waits for a cinematic", function()
	local w, r = payWorld()
	L.cinematic(r, true)
	r.W.UI.OpenForPay("arrived")
	w:advance(3)
	ok(r.W.UI.IsShown() ~= true, "the window does not open in a cinematic")
	L.cinematic(r, false)
	w:advance(3)
	ok(r.W.UI.IsShown() == true, "it opens when the cinematic is over")
	T.clean(w)
end)

test("mayopen f: P12b the pay window waits for the map, and opens anyway after 20 s", function()
	local w, r = payWorld()
	L.playerMap(w, r, true)
	r.W.UI.OpenForPay("arrived")
	w:advance(10)
	ok(r.W.UI.IsShown() ~= true, "not over the open map")
	w:advance(14)
	ok(r.W.UI.IsShown() == true, "after 20 s it opens anyway, because money is owed")
	T.clean(w)
	local w2, r2 = payWorld()
	L.playerMap(w2, r2, true)
	r2.W.UI.OpenForPay("arrived")
	w2:advance(5)
	ok(r2.W.UI.IsShown() ~= true, "map open: waiting")
	L.playerMap(w2, r2, false)
	w2:advance(3)
	ok(r2.W.UI.IsShown() == true, "it opens as soon as the map is shut")
	T.clean(w2)
end)

local UC_TM = {
	{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
}

local function flight()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", screenW = 1365, screenH = 768 })
	T.settle(w)
	r.W.db.flights = r.W.db.flights or {}
	r.W.db.flights["H|undercity|tarren mill"] = { t = 240, tat = r.env.time(), tsrc = "own" }
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime() }
	w:openTaxiMap(r, UC_TM)
	w:fly(r, 2, 240, "Tarren Mill")
	w:advance(3)
	return w, r
end

test("mayopen f: P13 a mid-flight offer a fight hid comes back on the same flight", function()
	local w, r = flight()
	local card = r.env.WuberInFlight
	ok(card and L.up(card), "setup: the offer is up")
	w:enterCombat(r)
	w:advance(1)
	ok(not L.up(card), "a fight hides it")
	w:leaveCombat(r)
	w:advance(4)
	ok(L.up(r.env.WuberInFlight), "it comes back on the same flight")
	T.clean(w)
end)

test("mayopen f: P15 a full-screen moment does not play in a cinematic", function()
	local w, c = L.settled()
	local FX = c.W.FX
	local before = FX.Fullscreen("paid")
	ok(before, "control: a full-screen moment plays when nothing is in the way")
	w:advance(6)
	L.cinematic(c, true)
	eq(FX.Fullscreen("paid"), nil, "none in a cinematic")
	T.clean(w)
end)
