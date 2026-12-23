-- Tests for 2.6.4 step 02a: Your first shift (five ticks on the Ready card and console).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function has(a, text)
	for _, t in ipairs(a:visibleTexts()) do
		if plain(t):find(text, 1, true) then return true end
	end
	return false
end

local function tickById(ticks, id)
	for _, t in ipairs(ticks or {}) do
		if t.id == id then return t end
	end
	return nil
end

test("first_shift: driver with no paid rides sees five ticks; each turns on from its own state", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	a.crewRule = true
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	ok(type(DR.FirstShiftTicks) == "function", "DR.FirstShiftTicks exists")

	T.openDrive(a)

	local ticks = DR.FirstShiftTicks()
	ok(type(ticks) == "table", "first shift ticks returned for driver with 0 paid rides")
	eq(#ticks, 5, "five ticks returned")
	eq(ticks[1].id, "crew", "tick 1 is crew")
	eq(ticks[2].id, "pricePlace", "tick 2 is pricePlace")
	eq(ticks[3].id, "open", "tick 3 is open")
	eq(ticks[4].id, "firstRider", "tick 4 is firstRider")
	eq(ticks[5].id, "firstFare", "tick 5 is firstFare")

	eq(tickById(ticks, "crew").done, false, "crew unticked with no crew in group")
	eq(tickById(ticks, "pricePlace").done, true, "pricePlace ticked with default price and known spot")
	eq(tickById(ticks, "open").done, false, "open unticked while closed")
	eq(tickById(ticks, "firstRider").done, false, "firstRider unticked before any rider")
	eq(tickById(ticks, "firstFare").done, false, "firstFare unticked before first fare")

	ok(has(a, "Your first shift"), "console shows Your first shift in Advanced mode")
	ok(has(a, "Crew"), "console shows Crew tick")
	ok(has(a, "Price and place"), "console shows Price and place tick")
	ok(has(a, "Open"), "console shows Open tick")
	ok(has(a, "First rider"), "console shows First rider tick")
	ok(has(a, "First fare"), "console shows First fare tick")

	-- Simple mode also shows them on the console
	W.db.advanced = false
	DR.char().crew = { { name = "Bea Click", key = "bea click" } }
	W.Driver.RefreshNow()
	ok(has(a, "Your first shift"), "console shows Your first shift in Simple mode")
	W.db.advanced = true
	DR.char().crew = {}
	W.Driver.RefreshNow()

	local ch = DR.char()
	-- Price and place turns off when price is below W.MIN_PRICE
	local origChar = DR.char
	DR.char = function() return { price = 0, dest = "Orgrimmar", crew = {}, summoners = {}, stations = {}, captain = "" } end
	eq(tickById(DR.FirstShiftTicks(), "pricePlace").done, false, "pricePlace unticked when price < W.MIN_PRICE")
	DR.char = origChar
	eq(tickById(DR.FirstShiftTicks(), "pricePlace").done, true, "pricePlace ticked when price >= W.MIN_PRICE")

	-- Price and place turns off when place is unknown ("our spot")
	local origDestHere = W.DestHere
	W.DestHere = function() return nil end
	ch.dest = ""
	eq(tickById(DR.FirstShiftTicks(), "pricePlace").done, false, "pricePlace unticked when dest is empty and DestHere is nil")
	ch.dest = "Orgrimmar"
	eq(tickById(DR.FirstShiftTicks(), "pricePlace").done, true, "pricePlace ticked when ch.dest is set")
	W.DestHere = origDestHere

	-- Crew tick follows Open button rule including crewOnCall (not only 2 in group)
	ch.crew = { { name = "Bea Click", key = "bea click" } }
	W.db.drive.opts.crewOnCall = true
	eq(tickById(DR.FirstShiftTicks(), "crew").done, false, "crew unticked with crewOnCall but only 1 saved crew")
	ch.crew = {
		{ name = "Bea Click", key = "bea click" },
		{ name = "Cal Click", key = "cal click" },
	}
	eq(tickById(DR.FirstShiftTicks(), "crew").done, true, "crew ticked when crewOnCall is on with 2 saved crew")

	-- Open tick turns on when open
	local opened = DR.SetOpen(true)
	ok(opened, "driver can open with crewOnCall and 2 saved crew")
	ticks = DR.FirstShiftTicks()
	eq(tickById(ticks, "open").done, true, "open ticked when open")
	W.Driver.Refresh(true)
	ok(has(a, "Your first shift"), "Your first shift stays visible when open and ready")

	-- First rider tick: lead does not count, queued rider or wreq log does
	DR.customers["bob lead"] = { name = "Bob Lead", key = "bob lead", state = "lead" }
	eq(tickById(DR.FirstShiftTicks(), "firstRider").done, false, "lead does not tick firstRider")
	W.db.drive.log.wreq["1"] = 1
	eq(tickById(DR.FirstShiftTicks(), "firstRider").done, true, "wreq log ticks firstRider")
	W.db.drive.log.wreq["1"] = nil
	eq(tickById(DR.FirstShiftTicks(), "firstRider").done, false, "firstRider unticked when wreq cleared")
	DR.customers["bob rider"] = { name = "Bob Rider", key = "bob rider", state = "queued", source = "whisper" }
	eq(tickById(DR.FirstShiftTicks(), "firstRider").done, true, "queued rider ticks firstRider")

	T.clean(w)
end)

test("first_shift: first fare removes ticks for good, also after reload", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	T.openDrive(a)
	ok(type(DR.FirstShiftTicks()) == "table", "ticks present before first fare")
	ok(has(a, "Your first shift"), "Your first shift shown before first fare")

	-- Complete first fare
	DR.LogRide(5000, "Bob Rider", "t", 5000)
	DR.CountRide({ name = "Bob Rider", key = "bob rider", state = "paid" })
	eq(DR.FirstShiftTicks(), nil, "ticks nil after first fare")
	W.Driver.RefreshNow()
	eq(has(a, "Your first shift"), false, "Your first shift hidden after first fare")

	-- Reload: still gone for good
	a = w:reload(a)
	w:advance(15)
	T.openDrive(a)
	eq(a.W.Drive.FirstShiftTicks(), nil, "ticks still nil after reload")
	eq(has(a, "Your first shift"), false, "Your first shift still hidden after reload")

	T.clean(w)
end)

test("first_shift: driver with prior rides, raid mode, and helpers never see ticks", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive

	-- Driver with stats.rides > 0 (even if log is empty)
	W.db.drive.stats.rides = 2
	eq(DR.FirstShiftTicks(), nil, "driver with stats.rides > 0 never sees ticks")
	W.db.drive.stats.rides = 0

	-- Driver with log.rides > 0 (even if stats.rides was reset to 0)
	DR.LogRide(5000, "Bob Rider", "t", 5000)
	eq(DR.FirstShiftTicks(), nil, "driver with log.rides > 0 never sees ticks")

	-- Fresh driver in raid mode, a Warlock helper, or a non-Warlock helper never sees ticks
	local b = T.driver(w, T.BEA, { spot = "Orgrimmar" })
	w:advance(15)
	b.W.Drive.SetMode("raid")
	eq(b.W.Drive.FirstShiftTicks(), nil, "raid mode driver never sees ticks")
	b.W.Drive.SetMode("sell")
	b.W.Drive.char().captain = "anita lift"
	eq(b.W.Drive.FirstShiftTicks(), nil, "Warlock helper (IsCaptain == false) never sees ticks")
	local c = T.rider(w, T.CAL, { spot = "Orgrimmar", class = "MAGE" })
	w:advance(15)
	c.W.Drive.char().captain = "anita lift"
	eq(c.W.Drive.FirstShiftTicks(), nil, "helper never sees ticks")

	T.clean(w)
end)

test("first_shift: active alerts or riders move ticks below business without pushing ready card; 2-line headings never overlap", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	T.openDrive(a)
	local v = D.ui.console

	-- (3.0) the ticks have a card of their own, never inside the Ready card. Idle: near the top, over the riders
	ok(v.firstShift and v.firstShift:IsShown(), "the ticks show when idle")
	ok(v.firstShift:GetBottom() >= v.qhead:GetTop() - 0.5, "over the riders")

	-- Something is missing: the Ready card stands over them and is as tall as its words need
	local old = T.H.textMetrics
	T.H.textMetrics = dofile("tools/preview/textlayout.lua") -- (words wrap as in the game)
	local text = "Two of your crew are missing"
	DR.Readiness = function() return { { ok = false, text = text } } end
	D.RefreshNow()
	ok(v.ready:IsShown() and v.ready:GetBottom() >= v.firstShift:GetTop() - 0.5, "the Ready card is over the ticks, never on them")
	local one = v.ready:GetHeight()
	text = "Two of your crew are missing, and the words here are so long that they need a second and maybe a third line of the card"
	D.RefreshNow()
	ok(v.ready:GetHeight() > one + 10, "the card grows with its words (was " .. one .. ", now " .. v.ready:GetHeight() .. ")")
	ok(v.ready.lines[1].text:GetTop() <= v.ready.title:GetBottom() + 0.5, "the words stay under the heading")
	ok(v.ready:GetBottom() >= v.firstShift:GetTop() - 0.5, "and push the ticks down")

	T.H.textMetrics = old

	-- With an active rider the ticks go to the end of the page; the Ready card stays where it was
	local at = v.ready:GetTop()
	DR.customers["bob rider"] = { name = "Bob Rider", key = "bob rider", state = "queued", source = "whisper" }
	D.RefreshNow()
	ok(math.abs(v.ready:GetTop() - at) < 0.5, "the Ready card did not move")
	ok(v.firstShift and v.firstShift:IsShown(), "v.firstShift shown below when rider is queued")
	ok(v.firstShift:GetTop() <= v.rows[1]:GetBottom() + 0.5, "under the riders")
	ok(has(a, "Your first shift"), "Your first shift still visible with active rider")

	T.clean(w)
end)
