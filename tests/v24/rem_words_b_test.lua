-- Wuber 2.4, the word rule on three rider screens: nobody online, waiting for the portal, ride ended unpaid. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: Home's parts by their old names)

-- a real ride with the driver, run as far as "in the group" (the same helper as tests/v24/rem_simple_rider_test.lua)
local function rideToGroup(w, d, r)
	local ride = r.W.RequestRide(r.W.Key(d.player.name))
	w:advance(1)
	d.W.AcceptRequest(d.W.incoming[1].id, 5)
	w:advance(2)
	return ride
end

-- three rides with one driver to a place, on three days at the same hour (their usual place and usual hours)
local function seedRides(r, driverName, dest, n)
	local key = r.W.Key(driverName)
	local nowTs = r.env.time()
	local list = {}
	for i = 1, n or 6 do
		list[i] = { dest = dest, driver = driverName, driverKey = key, at = nowTs - i * 86400, price = 5000, saved = 540, stars = 5 }
	end
	r.W.db.rides = list
	r.W.db.totals = nil
end

-- what a tooltip on a frame says: its title and its body (as the game would show them)
local function tipOf(f)
	local tip = f and f.wuberTip
	if not tip then return nil, nil end
	local title, body = tip.title, tip.text
	if type(title) == "function" then title = title(f) end
	if type(body) == "function" then body = body(f) end
	return title, body
end

local function any(r, text)
	return #r:findText(text, false, true) > 0
end

-- (3.0.0) "Searching..." until Wuber has listened for a while; only then is it said that nobody is there
local function untilListened(w, r)
	for _ = 1, 60 do if not r.W.NotListenedYet() then return end w:advance(1) end
	error("still searching after a minute")
end

test("v24 words b: 1 nobody online reads No drivers online, Usually here <hours>, Tell me when a driver opens and More", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	seedRides(r, T.ANITA, "Ratchet", 6)
	r.W.UI.Toggle(true)
	w:advance(1)
	untilListened(w, r)
	r.W.UI.Refresh(true)
	w:advance(1)
	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	eq(e.title:GetText(), "No drivers online", "the title")
	ok(not any(r, "No drivers online right now"), "the old title is gone")
	local hours = tostring(e.line:GetText()):match("^Usually here (.+)$")
	ok(hours and hours:find("%d"), "the sub line is Usually here <hours>: " .. tostring(e.line:GetText()))
	ok(any(r, "Usually here " .. hours), "and it shows")
	ok(not any(r, "You've mostly seen drivers around"), "the long sentence is not on the screen")
	ok(H.visible(s.parts.empty.words), "a frame over the line takes the mouse")
	local title, body = tipOf(s.parts.empty.words)
	eq(title, "Usually here " .. hours, "its tooltip title is the short line")
	eq(body, "You've mostly seen drivers around " .. hours .. " (local time). They appear here as soon as they open.", "its tooltip body is the old sentence")
	ok(#r:findText("Tell me when a driver opens", false, true) > 0 and e.watch.label:GetText() == "Tell me when a driver opens", "the watch button reads Tell me when a driver opens")
	local wt = tipOf(e.watch)
	eq(wt, "Tell me when a driver comes online", "the watch tooltip keeps its title")
	ok(#r:findText("More", false, true) > 0, "the More link shows")
	r:clickOn(e.more)
	w:advance(0.5)
	ok(any(r, "Ping drivers"), "the ping button under More")
	ok(#r:findText("Why can't I see anyone?", false, true) > 0, "the why button under More reads Why can't I see anyone?")
	eq((tipOf(e.why)), "Why can't I see anyone?", "the link's tooltip title is unchanged")
	T.clean(w)
end)

test("v24 words b: 2 the usual-place note is not shown with nobody online, and shows as before with a driver listed elsewhere", function()
	local w = T.newWorld()
	local bob = T.driver(w, T.BOB, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	seedRides(r, T.ANITA, "Undercity", 6)
	r.W.UI.Toggle(true)
	w:advance(1)
	untilListened(w, r)
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(any(r, "No drivers online"), "control: the empty state is up")
	ok(not any(r, "nobody's there right now"), "no note while nobody is listed: " .. T.list(r:visibleTexts()):sub(1, 300))
	T.goOnline(bob)
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(any(r, "Bob"), "control: Bob is listed")
	ok(any(r, "Your usual: Undercity - nobody's there right now"), "the note shows with a driver listed: " .. T.list(r:visibleTexts()):sub(1, 300))
	T.clean(w)
end)

test("v24 words b: 3 Advanced, nobody online, a usual place nobody serves: the button reads Ask for a summon, its tooltip names the place", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { advanced = true, spot = "Orgrimmar" })
	T.settle(w)
	r.W.SetAdvanced(true)
	seedRides(r, T.ANITA, "Ratchet", 6)
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.Refresh(true)
	w:advance(1)
	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	r:clickOn(e.more)
	w:advance(0.5)
	eq(e.bountyGo.title:GetText(), "Ask for a summon", "the label")
	ok(#r:findText("Ask for a summon", false, true) > 0, "it shows under More")
	ok(not any(r, "Want a summon?") and not any(r, "Ask for a summon for"), "no older label")
	local title, body = tipOf(e.bountyGo)
	eq(title, "Ask for a summon to Ratchet", "the tooltip begins with the place")
	ok(body and body:find("drivers nearby see it for 30 minutes", 1, true), "and keeps today's words: " .. tostring(body))
	T.clean(w)
end)

test("v24 words b: 4 waiting for the portal: one short line that says what to do, nothing overlapping", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(1)
	rideToGroup(w, d, r)
	r.W.UI.Toggle(true)
	w:advance(2)
	ok(any(r, "You're in the group"), "the title: " .. T.list(r:visibleTexts()):sub(1, 400))
	ok(any(r, "Click Accept when the summon comes."), "what to do next, in the line under it")
	ok(any(r, "Waiting for the portal"), "the button")
	ok(not any(r, "is getting the portal ready"), "no sub sentence")
	ok(not any(r, "The Warlocks start the summon soon"), "no old step text")
	local title = r:findText("You're in the group", false, true)[1]
	local step = r:findText("Click Accept when the summon comes.", false, true)[1]
	ok(step:GetTop() <= title:GetBottom() + 0.5, "it is under the title: " .. tostring(step:GetTop()) .. " vs " .. tostring(title:GetBottom()))
	T.clean(w)
end)

test("v24 words b: 5 the passphrase, and under it on the page what it is for (3.0.0: no tooltip any more)", function()
	local w = dofile(T.dir .. "/lib/rings_off.lua")(T)(T.newWorld())
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	d.W.Drive.SetOpt("showPass", true) -- (the driver shows it: what their next beacon says is what the rider's page goes by)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(1)
	rideToGroup(w, d, r)
	r.W.Passphrase = function() return "Violet Otter" end
	r.W.ride.showPass = true
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.Refresh(true)
	w:advance(1)
	local hits = r:findText("Passphrase: ", false, true)
	ok(#hits > 0, "the line shows: " .. T.list(r:visibleTexts()):sub(1, 400))
	local line = hits[1].wuberText
	eq((line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), "Passphrase: Violet Otter\nYour driver sees the same words.", "the words, and what they are for")
	ok(not line:find(" - your driver sees", 1, true) and not any(r, "your driver sees"), "no long tail")
	local pass = r.W.UI.state.screens.found.pass
	ok(T.H.visible(pass) and not pass.text:IsTruncated(), "both lines are whole")
	T.clean(w)
end)

test("v24 words b: 6 ride ended unpaid: the two short sentences, and the mail line still follows", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1024, screenH = 768 })
	T.settle(w)
	T.goOnline(d) w:advance(5)
	r.W.UI.Toggle(true) w:advance(2.5)
	local function ride(extra)
		local x = { id = "wb6", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 50000, state = "done",
			at = r.env.GetTime(), service = "Mia's Rides", arrivedAt = r.env.time() }
		for k, v in pairs(extra or {}) do x[k] = v end
		return x
	end
	r.W.ride = ride({ unpaid = true })
	r.W.Fire("RIDE")
	w:advance(1)
	r.W.UI.Show("done") w:advance(3)
	local scr = r.W.UI.state.screens.done
	ok(T.H.visible(scr.unpaidText), "the unpaid card's words show")
	ok(any(r, "Not paid, so no level progress."), "the first sentence: " .. T.list(r:visibleTexts()):sub(1, 400))
	ok(any(r, "Drivers can block riders who don't pay."), "the second sentence")
	ok(not any(r, "Not paid through Wuber"), "the old sentence is gone")
	ok(not any(r, "leave without paying"), "and the old warning")
	local text = scr.unpaidText:GetText() or ""
	local a = text:find("Not paid, so no level progress.", 1, true)
	local b = text:find("Drivers can block riders who don't pay.", 1, true)
	local c = text:find("Still owe the fare? Send 5g to Mia Runner by mail, subject Wuber.", 1, true)
	ok(a and b and c and a < b and b < c, "the mail line follows the two sentences: " .. text)
	r.W.ride = ride({ unpaid = true, price = 0 })
	r.W.Fire("RIDE")
	w:advance(1)
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not any(r, "Still owe the fare?"), "no mail line when nothing is owed")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
