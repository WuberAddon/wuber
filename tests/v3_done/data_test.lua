-- Version 3, UI.Rider.Done: Mod.Data for every state of the three pages after a ride (paid, not paid, crew; a no and nobody; thanks to a
-- seller heard in chat), and what each button does. The window is never built here. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MIA = "Mia Runner"

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.SetAdvanced(true)
	r.W.db.tipPct = 0
	return w, r, r.W, r.W.Mod("UI.Rider.Done")
end
local function ride(r, state, o)
	local t = { id = "r9", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = state, at = r.env.GetTime(),
		payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(o or {}) do t[k] = v end
	r.W.ride = t
	return t
end
local function driver(r, name, dest, price, state)
	local key = name:lower()
	r.W.drivers[key] = { name = name, key = key, dest = dest, price = price, state = state or "open", team = 3, service = name:match("^%S+") .. "'s Rides", heard = r.env.GetTime() }
	return key
end
local DONE, SORRY = { view = "done" }, { view = "sorry" }

test("v3 done data: a paid ride - the place, what was really paid and to whom, what it saved, one way on", function()
	local w, r, _, Mod = rider()
	eq(Mod.Data(DONE), nil, "no ride: nothing to say")
	ride(r, "done", { paid = 6000, saved = 840 })
	local d = Mod.Data(DONE)
	eq(d.kind, "paid")
	eq(d.title, "Undercity")
	eq(d.paidLine, "Paid 60s to Mia", "the tip is in it")
	eq(d.thanksLine, "Thank you for riding with Mia")
	eq(d.saved, "You saved about 14 min of flying · saved to your trips")
	eq(d.rated, nil, "nobody is asked for stars")
	eq(d.unpaidLines, nil)
	eq(d.done.label, "Done")
	eq(d.done.tip, "Back to the drivers. This trip is saved in Trips.")
	ok(d.shareLine:find("Summoned to Undercity by", 1, true), "the line to share")
	ok(d.shareTip:find(d.shareLine, 1, true), "and its tooltip says it whole")
	eq(d.leave, nil)
	r.W.ride.savedHow = "own"
	eq(Mod.Data(DONE, d).saved, "You saved 14 min of flying · saved to your trips", "a time that was measured")
	r.W.ride.saved, r.W.ride.paid = 0, 0
	Mod.Data(DONE, d)
	eq(d.saved, "Saved to your trips")
	eq(d.paidLine, "Paid 50s to Mia", "no trade total: the fare")
	r.W.ride.price = 0
	eq(Mod.Data(DONE, d).paidLine, nil, "a ride on the house")
	r.W.SetAdvanced(false)
	Mod.Data(DONE, d)
	eq(d.habit, nil, "Simple: no habits")
	eq(d.flight, nil, "no flight")
	eq(d.shareLine, nil, "nothing to share")
	T.clean(w)
end)

test("v3 done data: GLOW UP's row only for a tip that counted", function()
	local w, r, _, Mod = rider()
	ride(r, "done", { paid = 6000, glow = { tier = 3, up = true } })
	local d = Mod.Data(DONE)
	eq(d.glowTier, 3)
	eq(d.glowLine, "Your tip took Mia to BLAZING")
	r.W.ride.glow = nil
	eq(Mod.Data(DONE, d).glowLine, nil)
	eq(d.glowTier, nil)
	T.clean(w)
end)

test("v3 done data: an unpaid end says what it risks and how to pay still; removed before the summon owes nothing", function()
	local w, r, _, Mod = rider()
	ride(r, "done", { unpaid = true, saved = 840, arrivedAt = 1, payee = MIA })
	local d = Mod.Data(DONE)
	eq(d.kind, "unpaid")
	eq(d.title, "Ride ended")
	for _, field in ipairs({ "paidLine", "thanksLine", "saved", "flight", "habit", "glowLine", "shareLine", "leave" }) do eq(d[field], nil, field) end
	eq(d.unpaidLines[1], "Not paid, so no level progress.")
	eq(d.unpaidLines[2], "Drivers can block riders who don't pay.")
	eq(d.unpaidLines[3], d.mailLine)
	ok(d.mailLine:find("50s", 1, true) and d.mailLine:find(MIA, 1, true), "the amount and the whole name: " .. tostring(d.mailLine))
	eq(d.done.tip, "Back to the drivers. An unpaid ride isn't saved in Trips.")
	r.W.ride.endedBy = "rider"
	Mod.Data(DONE, d)
	eq(#d.unpaidLines, 2, "who ended it knows")
	eq(d.unpaidLines[2], d.mailLine)
	r.W.ride.removed = true
	Mod.Data(DONE, d)
	eq(table.concat(d.unpaidLines, "/"), "Removed from the group")
	eq(d.mailLine, nil)
	T.clean(w)
end)

test("v3 done data: a crew ride has nothing to rate or save", function()
	local w, r, _, Mod = rider()
	ride(r, "done", { crewRide = true, price = 0 })
	local d = Mod.Data(DONE)
	eq(d.kind, "crew")
	eq(d.title, "Undercity")
	eq(d.thanksLine, "Crew ride")
	eq(d.saved, nil)
	eq(d.paidLine, nil)
	eq(d.done.tip, "Back to the list of drivers.")
	T.clean(w)
end)

test("v3 done data: one button beside Done - leave the group, else share", function()
	local w, r, W, Mod = rider()
	ride(r, "done", { paid = 5000 })
	local blocked = true
	W.IsBlocked = function(what) return blocked and what == "leave" end
	W.InGroupWith = function() return true end
	W.GroupKeys = function() return { ["mia runner"] = true } end
	r.env.IsInGroup = function() return true end
	local d = Mod.Data(DONE)
	eq(d.leave and d.leave.label, "Leave group", "the game wants a click for it")
	W.ride.wasGrouped = true
	eq(Mod.Data(DONE, d).leave, nil, "it was my own group")
	ok(d.shareLine, "so the arrival can be shared")
	W.ride.wasGrouped, W.ride.origGroup = nil, { ["mia runner"] = true }
	eq(Mod.Data(DONE, d).leave, nil, "somebody of the group I had is here")
	W.ride.origGroup, W.db.autoLeave = nil, false
	eq(Mod.Data(DONE, d).leave, nil, "switched off in Settings")
	W.db.autoLeave, blocked = nil, false
	eq(Mod.Data(DONE, d).leave, nil, "Wuber leaves by itself")
	T.clean(w)
end)

test("v3 done data: a driver's no in its own words, and the next driver to the same place", function()
	local w, r, _, Mod = rider()
	ride(r, "declined", { reason = "busy" })
	local d = Mod.Data(SORRY)
	eq(d.kind, "no")
	eq(d.title, "Mia can't take this one")
	eq(d.sub, "They're busy with another ride.")
	eq(d.again.label, "Try another driver")
	eq(d.next, nil)
	for _, field in ipairs({ "told", "unpin", "watch" }) do eq(d[field], nil, field) end
	local says = { full = "Their group is full right now.", crew = "You're on their crew, so they can't take you as a rider.",
		hold = "Try again a little later.", group = "You're in a group. Leave it so Mia can invite you.", odd = "They can't take your ride right now." }
	local group = false
	r.env.IsInGroup = function() return group end
	for reason, words in pairs(says) do
		r.W.ride.reason, group = reason, reason == "group" -- (the engine gives that reason only in a group)
		eq(Mod.Data(SORRY, d).sub, words, reason)
	end
	r.W.ride.reason, group = "helper", true
	eq(Mod.Data(SORRY, d).title, "You're helping Mia right now")
	r.W.ride.state = "timeout"
	eq(Mod.Data(SORRY, d).title, "No answer from Mia")
	eq(d.again.label, "Ask again", "nobody else goes there")
	eq(d.sub, "Try again a little later.")
	eq(d.again.act, "again", "the click is the same: the list")
	eq(d.glyph, "ride")
	r.W.ride.state = "cancelled"
	eq(Mod.Data(SORRY, d).sub, "Nothing to pay. Pick another driver when you're ready.")
	r.W.ride.paid = 10000
	eq(Mod.Data(SORRY, d).sub, "Pick another driver when you're ready.", "something was paid")
	driver(r, MIA, "Undercity", 10000)
	driver(r, "Dan Fox", "Ratchet", 10000)
	driver(r, "Cal Brown", "Undercity", 10000, "paused")
	eq(Mod.Data(SORRY, d).next, nil, "not the same one, another place or a paused one")
	local bea = driver(r, "Bea Jones", "Undercity", 20000)
	Mod.Data(SORRY, d)
	eq(d.next.key, bea)
	eq(d.next.title, "Bea's Rides · Bea")
	eq(d.next.price, "2g")
	eq(d.again.act, "tryNext", "the button opens her page")
	eq(d.again.arg, bea)
	T.clean(w)
end)

test("v3 done data: a very low fare is offered as the next one only when there is no other", function()
	local w, r, W, Mod = rider()
	ride(r, "declined", { reason = "busy" })
	local eve = driver(r, "Eve Stone", "Undercity", 5000)
	W.DriverList.Quiet = function(d) return (type(d) == "table" and d.price or 0) < 10000 end
	eq(Mod.Data(SORRY).next.key, eve, "the only one")
	eq(Mod.Data(SORRY).next.price, "50s", "at the real fare")
	local bea = driver(r, "Bea Jones", "Undercity", 20000)
	eq(Mod.Data(SORRY).next.key, bea)
	T.clean(w)
end)

test("v3 done data: the next one is who can take the rider now, however the list on Home is sorted", function()
	local w, r, W, Mod = rider()
	ride(r, "declined", { reason = "busy" })
	driver(r, "Eve Stone", "Undercity", 15000)
	local bea = driver(r, "Bea Jones", "Undercity", 20000)
	W.drivers["eve stone"].queue = 1
	W.IsVig = function(key) return key == "eve stone" end
	W.db.listButtons = true
	local List = W.Mod("UI.Rider.ListBar")
	for _, order in ipairs({ "best", "ready", "price" }) do
		List.SetOrder(order)
		eq(W.UI.Drivers()[1].key, "eve stone", order .. ": control: the VIG is first in the list")
		W.drivers[bea].price = 16000 -- (with a rider waiting, 1g 50s counts as 1g 72s)
		eq(Mod.Data(SORRY).next.key, bea, order .. ": the one nobody waits for")
	end
	W.drivers["eve stone"].queue = 0
	eq(Mod.Data(SORRY).next.key, "eve stone", "nobody waits any more")
	T.clean(w)
end)

test("v3 done data: nobody took it - the wish, the bell, and what has to be said once", function()
	local w, r, W, Mod = rider()
	ride(r, "declined", { id = "n1", dest = "Gadgetzan" })
	local bs = { active = false, status = "nobody", place = "Gadgetzan", list = {} }
	W.Booking.ON, W.Booking.State = true, function() return bs end
	local bea = driver(r, "Bea Jones", "Gadgetzan", 20000)
	eq(Mod.Data(SORRY).next, nil, "no driver beside nobody")
	W.drivers[bea] = nil
	local d = Mod.Data(SORRY)
	eq(d.kind, "nobody")
	eq(d.title, "No driver is open to Gadgetzan right now.")
	eq(d.told.place, "Gadgetzan")
	eq(d.told.id, "n1/Gadgetzan")
	eq(d.sub, nil, "nothing is pinned yet")
	eq(d.unpin, nil)
	eq(d.watch.label, "Tell me when a driver opens")
	eq(d.watch.style, "primary", "the page's main button")
	eq(d.again.label, "See all drivers", "nobody is there to try: the quiet way back")
	eq(d.again.act, "again")
	eq(W.Bounty.Mine(), nil, "looking sends nothing")
	eq(Mod.Acts.nobody(d.told), true)
	Mod.Data(SORRY, d)
	eq(d.sub, "Drivers see you want it.")
	eq(d.unpin.label, "Remove")
	Mod.Acts.unpin()
	eq(Mod.Data(SORRY, d).unpin, nil)
	W.db.watch = {} -- (a pinned wish rings the bell too)
	Mod.Acts.watch(Mod.Data(SORRY, d).watch.arg)
	eq(Mod.Data(SORRY, d).watch.label, "We'll tell you when one's online")
	eq(d.watch.style, "dark", "done: a quiet one")
	bs.list = { { key = "mia runner" } }
	eq(Mod.Data(SORRY, d).title, "Nobody could take it right now", "some were asked")
	eq(d.told.list, bs.list)
	eq(d.again.label, "Ask again", "who was asked can be asked again")
	Mod.Acts.nobody(d.told)
	eq(Mod.Data(SORRY, d).kind, "nobody", "still the same ride")
	W.ride.id = "n2"
	eq(Mod.Data(SORRY, d).kind, "no", "another ride's no is its own")
	eq(Mod.Data({ view = "sorry", place = "Ratchet" }, d).title, "No driver is open to Ratchet right now.")
	Mod.Acts.left()
	eq(W.UI.state.dismissedBooking, bs.list, "it is not shown again")
	W.Booking.ON = false
	T.clean(w)
end)

test("v3 done data: thanks to a seller heard in chat", function()
	local w, _, W, Mod = rider()
	eq(Mod.Data({ view = "thanks" }), nil, "nobody to thank")
	local said, ended = 0, 0
	W.Heard.Card = function() return { key = "bea jones", name = "Bea Jones", place = "Undercity" } end
	W.Heard.SayThanks = function() said = said + 1 return true end
	W.Heard.CardDone = function() ended = ended + 1 end
	local d = Mod.Data({ view = "thanks" })
	eq(d.title, "Undercity")
	eq(d.here, "You're here")
	eq(d.question, "Good summon from Bea?")
	eq(d.why, "Bea sells summons in chat and isn't on Wuber yet.")
	eq(d.found, "You found Bea in \"Heard in chat\"")
	ok(d.say.tip:find(W.Heard.THANKS, 1, true), "the whole sentence before it is in the chat box")
	eq(W.UI.Act(Mod, d.say.act), true)
	eq(W.UI.Act(Mod, d.thanked.act), true)
	eq(said, 1)
	eq(ended, 1)
	T.clean(w)
end)

test("v3 done acts: no stars, sharing once a ride", function()
	local w, r, W, Mod = rider()
	ride(r, "done", { paid = 5000 })
	local d = Mod.Data(DONE)
	eq(Mod.Acts.rate, nil, "no act gives stars (3.0.0)")
	Mod.Acts.shared("r9")
	eq(Mod.Data(DONE, d).shareLine, nil, "once")
	T.clean(w)
end)

test("v3 done data: the same table filled again says the same and makes no new offers", function()
	local w, r, _, Mod = rider()
	ride(r, "done", { paid = 5000, saved = 600 })
	local d = Mod.Data(DONE)
	local done, title = d.done, d.title
	ok(Mod.Data(DONE, d) == d and d.done == done and d.title == title)
	ride(r, "declined", { reason = "busy" })
	driver(r, "Bea Jones", "Undercity", 20000)
	local s = Mod.Data(SORRY)
	local item = s.next
	ok(Mod.Data(SORRY, s).next == item)
	T.clean(w)
end)

-- (3.0.0) the driver gave the ride away
local function gifted(r, o)
	local t = ride(r, "done", { price = 0, gifted = true, saved = 840 })
	for k, v in pairs(o or {}) do t[k] = v end
	r.W.db.giftSaved = { id = t.id, saved = 30000 }
	return t
end

test("v3 done data: a gifted ride says what it saved and who gave it, and has one line for the guild", function()
	local w, r, _, Mod = rider()
	gifted(r)
	local d = Mod.Data(DONE)
	eq(d.gift, true)
	eq(d.paidLine, "You saved 3g")
	eq(d.thanksLine, "Mia gave you this ride")
	eq(d.tell, nil, "in no guild: no button for it")
	w:setGuild(T.TESTCHAR, "Night Shift")
	d = Mod.Data(DONE, d)
	eq(d.tell.label, "Tell your guild")
	eq(d.shareLine, nil, "it is the one button")
	eq(d.ask, nil)
	local lines = #w:messages()
	eq(r.W.UI.Act(Mod, "tell"), true)
	w:advance(1)
	eq(r.chatBox, "/g Just got a free summon, saved 3g!", "it stands in the chat box, for the player's Enter")
	ok(#r.chatBox <= 255)
	eq(#w:messages(), lines, "and nothing was sent")
	eq(Mod.Data(DONE, d).tell, nil, "once a ride")
	r.W.db.giftSaved = { id = "r9" }
	d = Mod.Data(DONE, d)
	eq(d.paidLine, nil, "no number that is not known")
	r.W.UI.Act(Mod, "tell")
	w:advance(1)
	eq(r.chatBox, "/g Just got a free summon!")
	T.clean(w)
end)

test("v3 done data: a gifted ride leaves out what the player has spent so far; the rides with that driver stay", function()
	local w, r, _, Mod = rider()
	local t = r.env.GetServerTime()
	r.W.db.rides = {}
	for i = 1, 5 do r.W.db.rides[i] = { dest = "Undercity", driver = MIA, at = t - (5 - i) * 86400, saved = 600, price = 5000 } end
	r.W.RebuildTotals()
	ride(r, "done", { paid = 5000 })
	eq(Mod.Data(DONE).habit, "5-day ride streak · 5 rides with Mia · 2g 50s in all", "a paid ride: as it was")
	gifted(r)
	local d = Mod.Data(DONE)
	eq(d.paidLine, "You saved 3g")
	eq(d.habit, "5-day ride streak · 5 rides with Mia", "no second sum beside what was saved")
	-- two rides with two drivers, days apart: the sum is all there was to say
	r.W.db.rides = { { dest = "Undercity", driver = MIA, at = t - 9 * 86400, price = 5000 }, { dest = "Undercity", driver = "Bea Jones", at = t, price = 5000 } }
	r.W.RebuildTotals()
	eq(Mod.Data(DONE, d).habit, nil, "then no line")
	ride(r, "done", { paid = 5000 })
	eq(Mod.Data(DONE).habit, "1g in all")
	T.clean(w)
end)

test("v3 done data: a guild ride on the house and a ride with nothing to pay keep today's words, and there is nothing to tell", function()
	local w, r, _, Mod = rider()
	w:setGuild(T.TESTCHAR, "Night Shift")
	for _, o in ipairs({ { guildRide = true }, { gifted = false } }) do
		gifted(r, o)
		local d = Mod.Data(DONE)
		eq(d.gift, nil)
		eq(d.paidLine, nil)
		eq(d.thanksLine, "Thank you for riding with Mia")
		eq(d.tell, nil)
	end
	T.clean(w)
end)

test("v3 done data: less paid than the fare: the page says what the trades said", function()
	local w, r, _, Mod = rider()
	ride(r, "done", { price = 10000, paidSoFar = 4000 })
	eq(Mod.Data(DONE).paidLine, "Paid 40s to Mia")
	r.W.ride.paidSoFar = nil
	eq(Mod.Data(DONE).paidLine, "Paid 1g to Mia", "no gold was seen: the fare")
	T.clean(w)
end)

test("v3 done data: another addon turned the invite down: that is said, in every language", function()
	local EN = "Another addon turned the invite down. Switch off its invite blocking, then ask again."
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { locale = loc })
		w:advance(15)
		ride(r, "declined", { reason = "invite" })
		local Mod = r.W.Mod("UI.Rider.Done")
		local plain = Mod.Data(SORRY).sub
		r.W.ride.otherDeclined = true
		local said = Mod.Data(SORRY).sub
		ok(said ~= plain, loc .. ": other words than for an invite that was not accepted")
		eq(said, r.W.L[EN], loc)
		if loc ~= "enUS" then ok(said ~= EN, loc .. ": translated") end
		T.clean(w)
	end
end)
