-- Version 3, UI.Rider.Done: "nobody could take it" pins the rider's wish. That is a message to other players, so the page says it once,
-- when the result arrives, and not at every redraw. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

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
