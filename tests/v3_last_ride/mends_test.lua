-- Version 3, the last polish of the rider's pages: no tip marked beside BALLER MODE, a long wait in
-- minutes, a place nobody goes to, a driver who has gone, a no with a button for what it asks, and the two counts of the medals.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local MIA, KEY = "Mia Runner", "mia runner"

local function rider(age)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(age or 60)
	r.W.db.tipPct = 0
	return w, r, r.W, r.W.UI
end
local function driver(r, dest, price, state)
	r.W.drivers[KEY] = { name = MIA, key = KEY, dest = dest, price = price, state = state or "open", team = 3, crew = 3, queue = 0, service = "Mia's Rides", heard = r.env.GetTime() }
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

local function landed(r, tip)
	r.W.db.tipPct = tip
	r.W.ride = { id = "r9", driver = MIA, driverKey = KEY, dest = "Undercity", price = 5000, state = "arrived", arrivedAt = r.env.GetTime(), at = r.env.GetTime(), payee = MIA, payto = "Mia" }
end
test("v3 last ride: BALLER MODE on: no tip box is marked, whatever was chosen, and the sum is the same as ever", function()
	for _, tip in ipairs({ 0, 10, 50 }) do
		local w, r, W, UI = rider()
		W.SetAdvanced(true)
		landed(r, tip)
		local Mod = W.Mod("UI.Rider.Ride")
		local function marked()
			local n, what = 0, nil
			for _, t in ipairs(Mod.Data().pay.tips) do if t.on then n, what = n + 1, t.pct or "own" end end
			return n, what
		end
		local n, what = marked()
		eq(n, 1, "one is chosen") eq(what, tip == 50 and "own" or tip)
		local before = UI.PayTotal(UI.Ride())
		W.ride.baller = true
		eq((marked()), 0, "none is marked beside BALLER MODE (" .. tip .. " %)")
		eq(Mod.Data().pay.baller.on, true)
		eq(UI.PayTotal(UI.Ride()), before + W.BALLER_TIP, "the tip chosen before is still in the sum")
		W.ride.baller = nil
		eq((marked()), 1, "off again: the choice is marked again")
		done(w)
	end
end)

test("v3 last ride: the time until the invite is in seconds up to a minute and a half, then in minutes", function()
	local w, r, W = rider()
	W.ride = { id = "r9", driver = MIA, driverKey = KEY, dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	local Mod = W.Mod("UI.Rider.Ride")
	for _, c in ipairs({ { 40, "40 s" }, { 89, "89 s" }, { 90, "2 min" }, { 253, "5 min" }, { 600, "10 min" } }) do
		W.ride.eta = c[1]
		eq(Mod.Data().line, "A group invite is on its way in about " .. c[2] .. ".", c[1] .. " s")
	end
	done(w)
end)

test("v3 last ride: a place nobody goes to says so and offers the alert; a dear driver there is one like any other", function()
	local w, r, W, UI = rider()
	W.Booking.ON = true
	W.db.bookMaxGold = 10
	local Mod = W.Mod("UI.Rider.Confirm")
	local page = { view = "place", place = "Ratchet" }
	local d = Mod.Data(page)
	eq(d.why, "nobody") eq(d.slot, nil, "it asks nobody")
	eq(d.driver, nil, "(3.0.0) no driver's row without a driver") eq(d.line, "Nobody summons there right now")
	eq(d.ask.label, "Tell me when a driver opens") eq(d.ask.off, nil)
	ok(not d.stop.text:find("10g", 1, true) and d.stop.offer == nil, "nothing about a limit: " .. d.stop.text)
	eq(UI.IsWatching("Ratchet"), false, "the page itself switches nothing on")
	eq((UI.Act(Mod, d.ask.act, d.ask.arg)), true)
	eq(UI.IsWatching("Ratchet"), true, "the player's click does")
	eq(Mod.Data(page).ask.label, "We'll tell you when one's online")
	UI.Act(Mod, d.ask.act, d.ask.arg)
	eq(UI.IsWatching("Ratchet"), false, "and takes it back")
	-- somebody is there, and busy
	driver(r, "Ratchet", 15000, "busy")
	d = Mod.Data(page)
	eq(d.line, "No driver is open to Ratchet right now.", "a busy driver does summon there")
	eq(d.ask.act, "watch")
	-- somebody is there, over what an older Wuber saved as the limit (3.0.0: the fare is said, and the player decides)
	r.env.GetMoney = function() return 5000000 end
	driver(r, "Ratchet", 190000)
	d = Mod.Data(page)
	eq(d.driver.name, "1 open driver") eq(d.why, nil)
	eq(d.slot.max, 190000, "the button asks up to the fare it says")
	ok(d.ask.label:find("19g", 1, true), d.ask.label)
	ok(d.stop == nil or not tostring(d.stop.text):find("limit", 1, true), "no word about a limit")
	done(w)
end)

test("v3 last ride: while Wuber is still listening it claims no place is without a driver", function()
	local w, _, W = rider(12)
	W.Booking.ON = true
	local Mod = W.Mod("UI.Rider.Confirm")
	local page = { view = "place", place = "Ratchet" }
	local d = Mod.Data(page)
	eq(d.line, "Searching...", "soon after the login")
	eq(d.ask.act, "watch", "the alert is there already")
	w:advance(25)
	eq(Mod.Data(page).line, "Nobody summons there right now", "after that it has asked around")
	local note = "Wuber isn't on its channel. It keeps trying; whispers still work."
	W.ChannelNote = function() return note end
	d = Mod.Data(page)
	eq(d.line, "Searching...", "off its channel it does not know")
	eq(d.stop.text, note, "and says why")
	done(w)
end)

test("v3 last ride: the place's page, open since the login, is drawn again when Wuber has asked around", function()
	local w, _, W, UI = rider(12)
	W.Booking.ON = true
	UI.Toggle(true)
	w:advance(3)
	UI.Show("place", "Ratchet")
	w:advance(1)
	local s = UI.state.screens.confirm
	eq(s.sub.wuberText, "Searching...")
	w:advance(20)
	eq(s.sub.wuberText, "Nobody summons there right now")
	done(w)
end)

test("v3 last ride: the page of a driver who has gone leads to all drivers", function()
	local w, r, W, UI = rider()
	UI.Toggle(true)
	w:advance(3)
	UI.Show("confirm", "nobody known")
	w:advance(1)
	local s = UI.state.screens.confirm
	eq(s.data.title, "This driver went offline")
	eq(s.request.label.wuberText, "See all drivers")
	eq(UI.SlotButtons().request, nil, "it asks nobody")
	r:clickOn(s.request)
	w:advance(1)
	eq(UI.state.screen, "home")
	eq(UI.HomeView(), "list", "the whole list")
	done(w)
end)

test("v3 last ride: a no that asks for something has the button for it: leave the group, then ask the same driver again", function()
	local w, r, W, UI = rider()
	local Mod, asked, group, left = W.Mod("UI.Rider.Done"), 0, true, 0
	r.env.IsInGroup = function() return group end
	W.LeaveGroup = function() left, group = left + 1, false return true end
	local request = W.RequestRide
	W.RequestRide = function(...) asked = asked + 1 return request(...) end
	driver(r, "Undercity", 5000)
	W.ride = { id = "r9", driver = MIA, driverKey = KEY, dest = "Undercity", price = 5000, state = "declined", reason = "group", at = r.env.GetTime() }
	local SORRY = { view = "sorry" }
	for _, reason in ipairs({ "group", "helper" }) do
		W.ride.reason, group = reason, true
		local d = Mod.Data(SORRY)
		eq(d.leave and d.leave.label, "Leave group", reason) eq(d.same, nil, "not before that")
		eq(d.again.label, "Try another driver", "the way on that was there")
		local n = left
		UI.Act(Mod, "leave")
		eq(left, n + 1)
		d = Mod.Data(SORRY)
		eq(d.leave, nil) eq(d.sub, "You left your group", reason) eq(d.same and d.same.label, "Ask again")
	end
	W.ride.reason = "invite"
	local d = Mod.Data(SORRY)
	eq(d.leave, nil) eq(d.same and d.same.arg, KEY, "the invite that was missed: ask the same driver")
	for _, reason in ipairs({ "busy", "full", "blocked", "hold", "price" }) do
		W.ride.reason = reason
		d = Mod.Data(SORRY)
		eq(d.same, nil, reason) eq(d.leave, nil, reason)
	end
	W.ride.reason = "invite"
	W.drivers[KEY].state = "paused"
	eq(Mod.Data(SORRY).same, nil, "nobody is sent to a driver who has paused")
	W.drivers[KEY].state = "open"
	-- the page itself: one button, that says the one and then the other
	W.ride.reason, group = "group", true
	W.Fire("RIDE")
	UI.Toggle(true)
	w:advance(3)
	UI.Show("sorry")
	w:advance(1)
	local s = UI.state.screens.sorry
	eq(s.again.label.wuberText, "Leave group", "(3.0.0: the gold button)")
	eq(s.help.label.wuberText, "Try another driver", "the quiet one")
	r:clickOn(s.again)
	w:advance(1)
	eq(group, false)
	UI.Refresh()
	w:advance(1)
	eq(s.again.label.wuberText, "Ask again")
	ok(H.visible(s.again), "and it is there")
	eq(asked, 0)
	W.drivers[KEY].price = 6000 -- (3.0.0: at the same price one click asks, tests/nopay/said_no_test.lua; a dearer one is read first)
	r:clickOn(s.again)
	w:advance(1)
	eq(UI.state.screen, "confirm") eq(UI.state.confirmKey, KEY, "the driver's page")
	eq(asked, 0, "nothing was asked by itself")
	done(w)
end)

test("v3 last ride: the page of the trips and the shelf count the same medals", function()
	local w, _, W = rider()
	W.SetAdvanced(true)
	local d = W.Mod("UI.Rider.Shelf").Data()
	eq(d.count, W.Mod("UI.Rider.Trips").Data().medalsCount .. " earned")
	eq(d.total, #W.MILESTONES)
	done(w)
end)
