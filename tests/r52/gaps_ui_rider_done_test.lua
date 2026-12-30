-- Final home: tests/ui/rider/done_test.lua; add it to the per-module list in tests/run.lua.
-- Pins: the Done screen's words (place and what was really paid, to whom; thank-you; time-saved line with "about" unless measured);
-- Pins: no stars are asked for (3.0.0), and one rating a ride where a rating is given (W.Rate);
-- Pins: the unpaid end ("Ride ended", no stars, no saved-to-trips line) and its Done tip;
-- Pins: the Sorry screen's words per ending (declined reasons, no answer, cancelled paid and unpaid, failed);
-- Pins: the Next best driver card (cheapest other open or busy driver to the same place).
-- Why it matters to a player: this is the last thing a rider sees. If it broke, a rider would be told "nothing to pay" when they paid,
-- would see a victory screen for a ride they never paid for, or would not be offered the next driver after a no.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local MIA = "Mia Runner"
local DOT = "\194\183"

-- a rider with a ride in the given state, the window open on that ride's screen (the shape of tests/d3/d3_f3_rider_fixes_test.lua)
local function rideScreen(state, extra, screen)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local ride = { id = "r9", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.db.tipPct = 0
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show(screen)
	w:advance(3)
	return w, r, r.W.UI.state.screens[screen]
end

local function has(r, text) return #r:findText(text, nil, true) > 0 end

local function toasts(r)
	local said = {}
	local UI = r.W.UI
	local toast = UI.Toast
	UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return toast(text, ...) end
	return said
end

local function tipWords(f)
	local tip = f.wuberTip
	return type(tip.text) == "function" and tip.text(f) or tip.text
end

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: contract (registered, deps, header, public names)", function()
	local W, w, r, Mod = T.contract("UI.Rider.Done", "tests/ui/rider/done_test.lua", {
		["Mod.buildDone"] = "function", ["Mod.buildSorry"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Rider.Done\")")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: a paid ride says where, what was really paid and to whom, and thanks the driver", function()
	local w, r, s = rideScreen("done", { paid = 6000, saved = 840 }, "done")
	eq(s.title.wuberText, "Undercity", "where")
	eq(s.paid.wuberText, "Paid 60s to Mia", "the tip is in what was paid") -- Done.lua:336-338
	ok(has(r, "riding with Mia"), "the thank-you (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")") -- Done.lua:340
	eq(s.savedPill.words, "You saved about 14 min of flying " .. DOT .. " saved to your trips", "an estimate says about") -- Done.lua:350
	eq(s.unpaid, false, "not an unpaid end")
	eq(tipWords(s.done), "Back to the drivers. This trip is saved in Trips.", "the Done tip for a paid ride") -- Done.lua:228
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: a measured flight time says no about; no time saved says only that it is saved", function()
	local w, r, s = rideScreen("done", { paid = 5000, saved = 840, savedHow = "own" }, "done")
	eq(s.savedPill.words, "You saved 14 min of flying " .. DOT .. " saved to your trips", "own time: exact") -- Done.lua:348-350
	r.W.ride.savedHow = "shared"
	r.W.UI.RefreshNow()
	w:advance(0.5)
	eq(s.savedPill.words, "You saved 14 min of flying " .. DOT .. " saved to your trips", "a shared time: exact too")
	r.W.ride.saved = 0
	r.W.UI.RefreshNow()
	w:advance(0.5)
	eq(s.saved.wuberText, "Saved to your trips", "nothing saved: just the note") -- Done.lua:352
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: the title falls back to the fare, then to the driver's short name, then to the place alone", function()
	local w, r, s = rideScreen("done", { paid = 0 }, "done")
	eq(s.paid.wuberText, "Paid 50s to Mia", "no trade total: the fare; payee Mia") -- Done.lua:337-338
	r.W.ride.payto, r.W.ride.payee = nil, nil
	r.W.UI.RefreshNow()
	w:advance(0.5)
	eq(s.paid.wuberText, "Paid 50s to Mia", "no payee: the driver's short name") -- Done.lua:338
	r.W.ride.price, r.W.ride.paid = 0, nil
	r.W.UI.RefreshNow()
	w:advance(0.5)
	eq(s.title.wuberText, "Undercity", "a free ride: the place alone")
	ok(not s.paid:IsVisible(), "and no payment") -- Done.lua:338
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: no stars are asked for, rated or not; a rating counts once, is saved with the trip and told to the driver", function()
	local w, r, s = rideScreen("done", { paid = 5000 }, "done")
	local function none(when)
		eq(s.stars, nil, when .. ": the page has none")
		for _, words in ipairs({ "Tap a star", "Thanks for rating", "Thanks! You gave", "Rate your" }) do ok(not has(r, words), when .. ": no '" .. words .. "'") end
	end
	none("a paid ride")
	local W, told = r.W, {}
	local trip = { id = "r9", dest = "Undercity" }
	W.ride.trip = trip
	W.SendTo = function(_, kind, id, n) told[#told + 1] = kind .. " " .. tostring(id) .. " " .. tostring(n) return true end
	eq(W.Rate(4), true, "rated")
	eq(W.ride.stars, 4) eq(trip.stars, 4, "saved with the trip")
	eq(W.Rate(1), false, "a second rating is refused")
	eq(trip.stars, 4, "and changes nothing")
	eq(table.concat(told, ", "), "T r9 4", "the driver is told once")
	W.UI.RefreshNow()
	w:advance(0.5)
	none("a rated ride")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: an unpaid end is no victory - Ride ended, no stars, no saved line, and Done says it is not saved", function()
	local w, r, s = rideScreen("done", { unpaid = true, saved = 840 }, "done")
	eq(s.title.wuberText, "Ride ended", "the title") -- Done.lua:313
	eq(s.unpaid, true, "marked unpaid")
	eq(r.W.Rate(5), false, "nothing to rate")
	ok(not s.savedPill:IsShown(), "no 'saved to your trips' line for a ride that is not saved") -- Done.lua:327
	ok(not s.flightPill:IsShown(), "no flight line")
	eq(s.hero.look, "shut", "the portal is shut")
	eq(tipWords(s.done), "Back to the drivers. An unpaid ride isn't saved in Trips.", "the Done tip") -- Done.lua:228
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: the Done button puts the ride away and leaves the rider on the driver list", function()
	local w, r, s = rideScreen("done", { paid = 5000 }, "done")
	r:clickText("Done")
	w:advance(2)
	eq(r.W.ride, nil, "the ended ride is cleared") -- Window.lua:666-672
	eq(r.W.UI.state.screen, "home", "back on the list")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: Sorry says what happened for each ending and each decline reason", function()
	local w, r, s = rideScreen("declined", { reason = "busy" }, "sorry")
	eq(s.title.wuberText, "Mia can't take this one", "declined") -- Done.lua:475
	eq(s.sub.wuberText, "They're busy with another ride.", "busy") -- Done.lua:374
	local function look(state, reason)
		r.W.ride.state, r.W.ride.reason = state, reason
		r.W.UI.RefreshNow()
		w:advance(0.5)
		return s.title.wuberText, (s.sub.wuberText:gsub("\n", " "))
	end
	local _, sub = look("declined", "full")
	eq(sub, "Their group is full right now.", "full")
	_, sub = look("declined", "closed")
	eq(sub, "They've just closed for now.", "closed")
	_, sub = look("declined", "blocked")
	eq(sub, "They can't take your request.", "blocked")
	_, sub = look("declined", "price")
	eq(sub, "Their price has just changed.", "price")
	_, sub = look("declined", "something new")
	eq(sub, "They can't take your ride right now.", "an unknown reason gets the plain words") -- Done.lua:476
	_, sub = look("declined", nil)
	eq(sub, "They can't take your ride right now.", "no reason")
	local title
	title, sub = look("timeout", nil)
	eq(title, "No answer from Mia", "timeout") -- Done.lua:458
	eq(sub, "Try again a little later.", "timeout words, nobody else goes there")
	title, sub = look("failed", nil)
	eq(title, "This ride didn't work out", "failed") -- Done.lua:471
	eq(sub, "Something went wrong along the way. Try another driver.", "failed words")
	title, sub = look("cancelled", nil)
	eq(title, "Ride cancelled", "cancelled") -- Done.lua:462
	eq(sub, "Nothing to pay. Pick another driver when you're ready.", "cancelled with nothing paid: nothing to pay") -- Done.lua:467
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: a cancelled ride the rider paid for does not say 'Nothing to pay'", function()
	local w, r, s = rideScreen("cancelled", { paid = 5000 }, "sorry")
	r.W.UI.RefreshNow()
	w:advance(0.5)
	eq(s.sub.wuberText, "Pick another driver when you're ready.", "AUD-190: no 'Nothing to pay'") -- Done.lua:464-466
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: Next best driver is the cheapest other open or busy driver to the same place, and a click books them", function()
	local w, r, s = rideScreen("declined", { reason = "busy" }, "sorry")
	local W, t = r.W, r.env.GetTime()
	W.drivers = W.drivers or {}
	local function add(name, key, dest, price, state)
		W.drivers[key] = { name = name, key = key, dest = dest, price = price, state = state or "open", team = 3, service = name:match("^(%S+)") .. "'s Rides", heard = t }
	end
	add("Mia Runner", "mia runner", "Undercity", 3000) -- the one who said no: never offered back
	add("Cal Brown", "cal brown", "Undercity", 4000, "paused") -- paused: never
	add("Dan Fox", "dan fox", "Ratchet", 3500) -- another place: never
	add("Bea Jones", "bea jones", "Undercity", 6000)
	add("Eve Stone", "eve stone", "Undercity", 7000, "busy")
	W.UI.RefreshNow()
	w:advance(1)
	ok(s.alt:IsShown(), "the card shows")
	eq(s.alt.key, "bea jones", "the cheapest eligible driver") -- Done.lua:382-392
	eq(s.alt.name.wuberText, "Bea's Rides " .. DOT .. " Bea", "service and short name") -- Done.lua:484
	eq(s.alt.price.wuberText, "60s", "their fare")
	W.drivers["bea jones"] = nil
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.alt.key, "eve stone", "a busy driver is still an option") -- Done.lua:385 (only paused is excluded)
	W.drivers["eve stone"] = nil
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.alt.key, nil, "nobody left: no card") -- Done.lua:488
	ok(not s.alt:IsShown(), "hidden")
	add("Bea Jones", "bea jones", "Undercity", 6000)
	W.UI.RefreshNow()
	w:advance(1)
	r:clickOn(s.alt)
	w:advance(3)
	eq(W.UI.state.screen, "confirm", "the click opens Bea's booking card") -- Done.lua:437-438
	ok(has(r, "Summon to Undercity"), "with her card (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.done: Try another driver, or Ask again when nobody else goes there, clears the ended ride", function()
	local w, r, s = rideScreen("timeout", nil, "sorry")
	r:clickText("Ask again")
	w:advance(2)
	eq(r.W.ride, nil, "the ride is cleared") -- Done.lua:446, Window.lua:666
	eq(r.W.UI.state.screen, "home", "back on the list")
	T.clean(w)
end)

test("ui.rider.done: 03c all asked drivers decline or time out shows Nobody could take it right now with bell, no Next best", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	local W = r.W
	W.Booking.ON = true
	W.drivers = W.drivers or {}
	local t = r.env.GetTime()
	local function add(name, key, price)
		W.drivers[key] = { name = name, key = key, dest = "Booty Bay", price = price, state = "open", team = 3, service = name .. "'s", heard = t }
	end
	add("Ana One", "ana one", 10000)
	add("Bea Two", "bea two", 15000)
	add("Cal Three", "cal three", 20000)
	T.settle(w)
	W.UI.Toggle(true)
	if W.UI.state.splashing then W.UI.EndSplash() end
	w:advance(2)

	local ride = W.Booking.Start("Booty Bay", 100000)
	ok(ride ~= nil, "booking started")
	-- 1st driver declines
	W.Mod("Net.Rides").heardDecline(W.ride.driverKey, { W.ride.id, "busy" })
	-- 2nd driver declines
	W.Mod("Net.Rides").heardDecline(W.ride.driverKey, { W.ride.id, "full" })
	-- 3rd driver times out
	w:advance(21)
	W.UI.RefreshNow()
	w:advance(1)

	eq(W.UI.state.screen, "sorry", "all 3 failed -> sorry screen")
	local s = W.UI.state.screens.sorry
	eq(s.title.wuberText, "Nobody could take it right now", "03c title")
	eq(s.alt:IsShown(), false, "no Next best card on 03c screen")
	ok(s.watch and s.watch:IsShown(), "bell pill is shown")
	-- If auto-pin succeeded (drivers expired), watch is already on; if served, watch is off: test both states
	if W.IsWatched("Booty Bay") then
		eq(s.watch.label:GetText(), "We'll tell you when one's online", "bell label when watching")
		r:clickOn(s.watch)
		w:advance(1)
		eq(W.IsWatched("Booty Bay"), false, "clicking bell turns watch off")
		eq(s.watch.label:GetText(), "Tell me when a driver opens", "bell label when not watching")
		r:clickOn(s.watch)
		w:advance(1)
		eq(W.IsWatched("Booty Bay"), true, "clicking bell again turns watch on")
	else
		eq(s.watch.label:GetText(), "Tell me when a driver opens", "bell label when not watching")
		r:clickOn(s.watch)
		w:advance(1)
		eq(W.IsWatched("Booty Bay"), true, "clicking bell turns watch on")
		eq(s.watch.label:GetText(), "We'll tell you when one's online", "bell label when watching")
		r:clickOn(s.watch)
		w:advance(1)
		eq(W.IsWatched("Booty Bay"), false, "clicking bell again turns watch off")
	end

	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.done: 03c single-driver booking after a nobody booking keeps today's Sorry screen", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	local W = r.W
	W.Booking.ON = true
	W.drivers = W.drivers or {}
	local t = r.env.GetTime()
	W.drivers["ana one"] = { name = "Ana One", key = "ana one", dest = "Booty Bay", price = 10000, state = "open", team = 3, service = "Ana's", heard = t }
	T.settle(w)
	W.UI.Toggle(true)
	if W.UI.state.splashing then W.UI.EndSplash() end
	w:advance(2)

	local ride = W.Booking.Start("Booty Bay", 100000)
	ok(ride ~= nil, "booking started")
	W.Mod("Net.Rides").heardDecline(W.ride.driverKey, { W.ride.id, "busy" })
	W.UI.RefreshNow()
	w:advance(1)
	eq(W.UI.state.screens.sorry.title.wuberText, "Nobody could take it right now", "booking failed -> 03c")
	r:clickText("Ask again") -- (nobody is there to try)
	w:advance(1)
	eq(W.UI.state.screen, "home", "back at the list")

	-- Now a single-driver ride declines: must keep today's Sorry screen
	W.ride = { id = "single-1", driver = "Ana One", driverKey = "ana one", short = "Ana", dest = "Booty Bay", price = 10000, state = "declined", reason = "busy", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	w:advance(1)
	eq(W.UI.state.screen, "sorry", "single-driver decline opens sorry")
	eq(W.UI.state.screens.sorry.title.wuberText, "Ana can't take this one", "single-driver keeps today's Sorry title")

	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.done: 03c no open driver gives place reason, pins wish once per 30 min, not in combat or instance, Unpin removes", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	local W = r.W
	W.Booking.ON = true
	W.UI.Toggle(true)
	if W.UI.state.splashing then W.UI.EndSplash() end
	w:advance(2)

	local s = W.UI.state.screens.sorry
	-- Stub W.Booking.State for no open driver to Gadgetzan
	local origState = W.Booking.State
	W.Booking.State = function()
		return { active = false, place = "Gadgetzan", list = {}, declined = {}, status = "nobody" }
	end
	W.ride = { id = "nobody-open-1", driver = "", driverKey = "", dest = "Gadgetzan", price = 0, state = "declined", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	w:advance(1)

	eq(W.UI.state.screen, "sorry", "sorry screen shown")
	eq(s.title.wuberText, "No driver is open to Gadgetzan right now.", "no-open-driver reason")
	local mine = W.Bounty.Mine()
	ok(mine ~= nil and mine.place == "Gadgetzan", "wish pinned automatically for Gadgetzan")
	eq(mine.copper, W.UI.BOUNTY_PICKS[1], "uses Home's default bounty amount")
	eq(s.sub.wuberText, "Drivers see you want it.", "pinned line shown")
	ok(s.unpin and s.unpin:IsShown(), "Unpin button shown")

	-- Click Unpin -> removes wish
	r:clickOn(s.unpin)
	w:advance(1)
	eq(W.Bounty.Mine(), nil, "Unpin removes wish")
	eq(s.unpin:IsShown(), false, "Unpin hidden after unpinning")

	-- Second visit within 30 min -> does NOT pin again
	w:advance(60)
	W.ride = { id = "nobody-open-2", driver = "", driverKey = "", dest = "Gadgetzan", price = 0, state = "declined", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	eq(W.Bounty.Mine(), nil, "second visit within 30 min does not re-pin")

	-- Visit in combat -> does NOT pin
	local origInCombat = W.InCombat
	W.InCombat = function() return true end
	w:advance(1800)
	W.ride = { id = "nobody-open-3", driver = "", driverKey = "", dest = "Gadgetzan", price = 0, state = "declined", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	eq(W.Bounty.Mine(), nil, "in combat does not auto-pin")
	W.InCombat = origInCombat

	-- Visit in instance -> does NOT pin
	local origInInst = W.InInstance
	W.InInstance = function() return true end
	W.ride = { id = "nobody-open-4", driver = "", driverKey = "", dest = "Gadgetzan", price = 0, state = "declined", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	eq(W.Bounty.Mine(), nil, "in instance does not auto-pin")
	W.InInstance = origInInst

	-- Visit out of combat & out of instance after 30 min -> pins again!
	W.ride = { id = "nobody-open-5", driver = "", driverKey = "", dest = "Gadgetzan", price = 0, state = "declined", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	ok(W.Bounty.Mine() ~= nil and W.Bounty.Mine().place == "Gadgetzan", "after 30 min out of combat/instance pins again")

	W.Booking.State = origState
	W.Booking.ON = false
	T.clean(w)
end)
