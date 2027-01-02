-- Version 3, UI.Rider.Done: "nobody could take it" pins the rider's wish. That is a message to other players, so the page says it once,
-- when the result arrives, and not at every redraw. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local turns = dofile(T.dir .. "/lib/turns.lua")(T)

-- a rider whose booking ended with nobody; pins: every time the wish was asked for
local function nobody(over)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	local W, pins, bs = r.W, {}, { active = false, place = "Gadgetzan", list = {}, declined = {}, status = "nobody" }
	for k, v in pairs(over or {}) do bs[k] = v end
	local Acts = W.Mod("UI.Rider.Confirm").Acts
	Acts.pinFor = function(place) pins[#pins + 1] = place return true end
	local function result(id)
		W.ride = { id = id, driver = "", driverKey = "", dest = "Gadgetzan", price = 0, state = "declined", at = r.env.GetTime() }
		W.Fire("RIDE")
		W.UI.RefreshNow()
	end
	local function redraw(n) for _ = 1, n do W.UI.RefreshNow() w:advance(0.5) end end
	W.Booking.ON, W.Booking.State = true, function() return bs end
	return w, r, W, pins, result, redraw, bs
end

test("v3 done: nobody took the ride - the wish is asked for once, however often the page is drawn", function()
	local w, _, W, pins, result, redraw = nobody()
	result("a")
	W.UI.Toggle(true)
	w:advance(2)
	redraw(6)
	eq(W.UI.state.screen, "sorry", "the page")
	eq(#pins, 1, "asked once")
	eq(pins[1], "Gadgetzan")
	W.UI.SelectTab("Trips")
	w:advance(1)
	W.UI.SelectTab("Ride")
	redraw(3)
	eq(#pins, 1, "the same result seen again is no new one")
	result("b")
	redraw(3)
	eq(#pins, 2, "another ride nobody took is")
	T.clean(w)
end)

test("v3 done: nobody took the ride during a fight or in an instance - the wish waits until that is over", function()
	for _, name in ipairs({ "InCombat", "InInstance" }) do
		local w, _, W, pins, result, redraw = nobody()
		result("a")
		local real = W[name]
		W[name] = function() return true end
		W.UI.Toggle(true)
		w:advance(2)
		redraw(3)
		eq(#pins, 0, name .. ": nothing is sent")
		W[name] = real
		redraw(3)
		eq(#pins, 1, name .. ": once it is over")
		T.clean(w)
	end
end)

test("v3 done: a single driver's no after such a result is that driver's own no", function()
	local w, r, W, _, result, redraw, bs = nobody({ list = { { key = "mia runner" } } })
	result("a")
	W.UI.Toggle(true)
	w:advance(2)
	local title = W.UI.state.screens.sorry.title
	eq(title.wuberText, "Nobody could take it right now")
	redraw(2)
	eq(title.wuberText, "Nobody could take it right now", "and stays that")
	W.ride = { id = "b", driver = "Mia Runner", driverKey = "mia runner", dest = "Gadgetzan", price = 5000, state = "declined", reason = "busy", at = r.env.GetTime() }
	W.Fire("RIDE")
	redraw(2)
	ok(bs.status == "nobody", "the old result is still there")
	eq(title.wuberText, "Mia can't take this one")
	T.clean(w)
end)

-- The rest runs on the engine itself: bookings that end with nobody and leave no ride behind, so the two results have the same name.
local ANA, BEA = T.ANA, T.BEA
local function opened(...)
	local w = T.newWorld()
	local r = T.rider(w)
	local drivers = {}
	for i, name in ipairs({ ... }) do
		drivers[i] = T.driver(w, name, { spot = "Ratchet", netOnly = true })
		T.goOnline(drivers[i], { price = 4000 + 1000 * i })
	end
	T.settle(w)
	if drivers[2] then turns(r, ...) end -- (4.2.1: close fares, and whom this rider asks first among them is the rider's own order)
	r.W.UI.Toggle(true)
	w:advance(2)
	return w, r, r.W, drivers[1], drivers[2]
end
local function drawn(w, W)
	W.UI.RefreshNow()
	w:advance(1)
	eq(W.UI.state.screen, "sorry", "the page")
	return W.UI.state.screens.sorry
end
local function pinned(W) local mine = W.Bounty.Mine() return mine and mine.place or nil end
local function wishes(w) return #T.msgs(w, "W", T.TESTCHAR) end

test("v3 done: the same place twice with nobody, then one driver's own no - that driver's words, and no wish goes out", function()
	local w, r, W, ana, bea = opened(ANA, BEA)
	for i = 1, 2 do
		ok(W.Booking.Start("Ratchet", 10000), "booking " .. i)
		local row = W.drivers[W.Key(BEA)]
		row.state = "paused" -- (gone when it is her turn: the booking ends without a ride)
		w:advance(1)
		ana.W.DeclineRequest(ana.W.incoming[1].id, "busy")
		w:advance(1)
		row.state = "open"
		eq(W.ride, nil, "no ride is left")
		eq(drawn(w, W).title.wuberText, "Nobody could take it right now", "result " .. i)
		W.UI.Dismiss()
		w:advance(901) -- (2.9.6: who said no goes behind the others for 15 minutes; after that Ana is asked first again)
	end
	eq(pinned(W), nil, "drivers are open there: no wish")
	W.RequestRide(W.Key(BEA))
	w:advance(1)
	T.goOffline(ana)
	w:advance(5)
	local before = wishes(w)
	bea.W.DeclineRequest(bea.W.incoming[1].id, "full")
	T.goOffline(bea)
	r.W.drivers = {} -- (nobody is known to be open: only the words keep the wish from going out)
	w:advance(1)
	local s = drawn(w, W)
	eq(s.title.wuberText, W.Lf("%s can't take this one", W.ShowName(BEA, "driver")))
	eq(s.sub.wuberText, "Their group is full right now.")
	w:advance(20)
	eq(pinned(W), nil)
	eq(wishes(w), before, "nothing was sent")
	T.clean(w)
end)

test("v3 done: nobody for the same place again much later - the wish is pinned again", function()
	local w, _, W = opened()
	W.Booking.Start("Gadgetzan", 5000)
	drawn(w, W)
	eq(pinned(W), "Gadgetzan", "the first time")
	W.UI.Dismiss()
	w:advance(1)
	W.UI.CancelBounty()
	w:advance(40 * 60)
	eq(pinned(W), nil)
	W.Booking.Start("Gadgetzan", 5000)
	drawn(w, W)
	eq(pinned(W), "Gadgetzan", "and the second")
	T.clean(w)
end)

test("v3 done: the only driver says no while still shown as open - the wish is pinned once that driver has closed", function()
	local w, _, W, ana = opened(ANA)
	W.Booking.Start("Ratchet", 10000)
	w:advance(1)
	ana.W.DeclineRequest(ana.W.incoming[1].id, "busy")
	w:advance(3)
	eq(drawn(w, W).title.wuberText, "Nobody could take it right now")
	eq(pinned(W), nil, "a driver there is open: refused")
	T.goOffline(ana)
	w:advance(8)
	eq(drawn(w, W).sub.wuberText, "Drivers see you want it.")
	eq(pinned(W), "Ratchet")
	T.clean(w)
end)

test("v3 done: a wish the player had pinned already and takes down on this page stays down", function()
	local w, r, W = opened()
	ok(W.Bounty.Pin("Gadgetzan", 5000))
	W.Booking.Start("Gadgetzan", 5000)
	local s = drawn(w, W)
	eq(s.unpin:IsVisible(), true)
	r:clickOn(s.unpin)
	w:advance(1)
	for _ = 1, 3 do drawn(w, W) end
	eq(pinned(W), nil)
	T.clean(w)
end)
