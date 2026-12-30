-- Version 3, the page after a no: its main button is the way on. Nobody drives there: the bell. Another driver does: their page, and the
-- second press of a double-click books nobody. The clicks go where the words are drawn. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function sorry(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, money = 500000 })
	T.settle(w)
	local W, t = r.W, r.env.GetTime()
	W.db.watch = {}
	if o.next then
		local bea = w:addClient("Bea Jones", { spot = "Booty Bay", class = "WARLOCK" })
		T.settle(w)
		W.drivers["bea jones"] = { name = "Bea Jones", key = "bea jones", dest = "Booty Bay", price = 10000, state = "open", team = 3, queue = 0, service = "Bea's Rides", heard = t, addr = bea.player.name }
	end
	if o.nobody then
		local bs = { active = false, status = "nobody", place = "Booty Bay", list = {}, declined = {} }
		W.Booking.ON, W.Booking.State = true, function() return bs end
	end
	W.ride = { id = "r9", driver = "Mia Runner", driverKey = "mia runner", dest = "Booty Bay", price = 10000, state = "declined", reason = "busy", at = t }
	W.UI.Toggle(true)
	w:advance(3)
	W.Fire("RIDE")
	w:advance(1)
	eq(W.UI.state.screen, "sorry", "control: the page after a no")
	return w, r, W, W.UI
end
local function middle(f) local a = H.rect(f) return a.l + a.w / 2, a.b + a.h / 2 end

test("v3 done ways: nobody drives there: the bell is the main button, a double-click switches it on and not off again", function()
	local w, r, W, UI = sorry({ nobody = true })
	local s = UI.state.screens.sorry
	eq(#r:findText("^Try another driver$"), 0, "nobody to try")
	W.db.watch = {} -- (the wish that is pinned here by itself rings the bell too)
	UI.RefreshNow()
	w:advance(1)
	eq(s.again.label.wuberText, "Tell me when a driver opens")
	eq(s.again.style, "primary")
	local x, y = middle(s.again)
	r:clickAt(x, y)
	w:advance(0.2)
	r:clickAt(x, y)
	w:advance(1)
	ok(W.IsWatched("Booty Bay"), "it is on")
	eq(s.again.label.wuberText, "We'll tell you when one's online")
	ok(s.again.style ~= "primary", "and quiet")
	r:clickAt(x, y)
	w:advance(1)
	ok(not W.IsWatched("Booty Bay"), "a click later takes it back")
	r:clickText("See all drivers")
	w:advance(2)
	eq(UI.state.screen, "home", "and there is a way back")
	T.clean(w)
end)

test("v3 done ways: another driver is known: the main button opens their page, a double-click asks nobody, a click later does", function()
	local w, r, W, UI = sorry({ next = true })
	local s = UI.state.screens.sorry
	eq(s.again.label.wuberText, "Try another driver")
	local x, y = middle(s.again)
	r:clickAt(x, y)
	w:advance(0.2)
	eq(UI.state.screen, "confirm", "their page")
	r:clickAt(x, y)
	w:advance(1)
	ok(not (W.ride and W.ride.driverKey == "bea jones"), "the second press asked nobody")
	eq(UI.state.screen, "confirm", "and the page is still up")
	local b = UI.state.screens.confirm.request
	r:clickAt(middle(b))
	w:advance(1)
	eq(W.ride and W.ride.driverKey, "bea jones", "control: a click later asks")
	T.clean(w)
end)
