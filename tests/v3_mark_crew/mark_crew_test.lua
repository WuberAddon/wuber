-- Version 3: two players who could click stand in the driver's group and are not in the crew. The Drive tab, "Can riders see you?"
-- and the pause say so by name, and one button takes them as helpers at once: they click the portal and count from that moment. Who has
-- Wuber is asked once, and with their Yes their own window is in the crew too. Only by the driver's click; a rider is never offered;
-- nobody counts before that click. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL, DEE = "Ana Smith", "Bea Jones", "Cal Brown", "Dee White"
local SPOT = "Undercity"
local BOTH = "In your group but not in your crew yet: Bea Jones, Cal Brown."
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives; Bea has Wuber (o.bea) or not, Cal and Dee do not
local function setup(o)
	o = o or {}
	local crew = {}
	for _, name in ipairs(o.crew or {}) do crew[#crew + 1] = { name = name, role = "helper", app = false } end
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = { [key(ANA)] = {
		captain = o.captain or "", wizard = true, welcomed = true, crew = crew, mode = o.mode } } } } })
	a.crewRule = true
	local b = o.bea and w:addClient(BEA, { spot = SPOT, class = "MAGE" }) or nil
	if not b then w:addBot(BEA, { spot = SPOT, class = o.lock and "WARLOCK" or "MAGE" }) end
	for _, name in ipairs({ CAL, DEE, "Eve Stone", "Fay Green" }) do w:addBot(name, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group(o.group or { ANA, BEA, CAL })
	w:advance(2)
	return w, a, a.W.Drive, b
end

local function names(g)
	local out = {}
	for i, p in ipairs(g and g.list or {}) do out[i] = p.name end
	table.sort(out)
	return table.concat(out, ",")
end
local function crewLine(DR)
	local found
	for _, l in ipairs(DR.Readiness()) do
		if l.about == "crew" and l.ok == false then
			ok(not found, "said once")
			found = l
		end
	end
	return found
end
-- the pill with this label on the console, on screen
local function pill(a, label)
	local v = a.W.Driver.ui.console
	local places = { v.openHeader and v.openHeader.invite, v.openHeader and v.openHeader.find }
	for _, line in ipairs(v.ready and v.ready.lines or {}) do for _, p in ipairs(line.pills) do places[#places + 1] = p end end
	for _, p in pairs(places) do if H.visible(p) and p.label:GetText() == label then return p end end
	return nil
end
local function redraw(w, a)
	a.W.Driver.RefreshNow()
	w:advance(0.5)
end

test("mark crew 1: closed, the Ready card names who is here; one click takes them, and a Yes puts their own window in the crew", function()
	local w, a, DR, b = setup({ bea = true })
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	redraw(w, a)
	local line = crewLine(DR)
	eq(line.text, BOTH, "the crew line names both")
	eq(line.fixes[1].label, "Add to crew", "the button that marks them")
	eq(line.fixes[2].label, "Crew", "and the way to others")
	eq(DR.CrewLine(), BOTH, "why Open waits")
	-- nothing by itself
	w:advance(60)
	eq(next(DR.offers), nil, "no offer without a click")
	eq(#DR.char().crew, 0, "nobody is in the crew")
	eq(DR.CrewHere(), 1, "and nobody counts")
	redraw(w, a)
	local btn = pill(a, "Add to crew")
	ok(btn ~= nil, "the button is on the page")
	a:clickOn(btn)
	w:advance(1)
	ok(DR.CrewEntry(key(BEA)) ~= nil and DR.CrewEntry(key(CAL)) ~= nil, "both are helpers now")
	eq(DR.CrewEntry(key(CAL)).app, false, "Cal is a helper without Wuber")
	eq(DR.CrewHere(), 3, "three can click")
	eq(#DR.char().crew, 2, "these two and nobody else")
	eq(DR.CrewGuests(), nil, "nothing left to say")
	eq(crewLine(DR), nil, "the crew line is no hindrance any more")
	redraw(w, a)
	eq(pill(a, "Add to crew"), nil, "the button is gone")
	-- Bea has Wuber: one card, and her Yes puts her own window in the crew
	w:advance(3)
	eq(DR.offers[key(BEA)] and DR.offers[key(BEA)].state, "waiting", "Bea is asked")
	b.W.Drive.AnswerOffer(ANA, true)
	w:advance(2)
	eq(DR.CrewEntry(key(BEA)).app, true, "Bea's window is in the crew")
	eq(b.W.Drive.char().captain, ANA, "and knows whose it is")
	eq(DR.CrewHere(), 3, "she counts once")
	ok(DR.SetOpen(true), "Open works")
	T.clean(w)
end)

test("mark crew 2: open and paused for the crew: the pause, the big button and the check say it, and driving goes on by itself", function()
	local w, a, DR = setup({ crew = { "Eve Stone", "Fay Green" }, group = { ANA, "Eve Stone", "Fay Green" } })
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	w:leave("Eve Stone")
	w:leave("Fay Green")
	w:advance(1.5)
	eq(DR.Plan().sub, DR.CREW_LINE, "nobody else is here: invite them, as before")
	eq(a.W.Driver.ReachState(1000).todo, "Your crew isn't complete. Invite your clickers to the group.", "the check too")
	w:join(w:player(ANA), w:player(BEA))
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused for the crew")
	eq(DR.Plan().sub, BOTH, "the pause says who is here")
	local s = a.W.Driver.ReachState(1000)
	eq(s.key, "paused", "riders see the driver as paused")
	eq(s.todo, BOTH, "and why")
	local off = s.rows and a.W.Driver.ReachFacts(1000)
	off.listed, off.bstate = false, nil
	eq(a.W.Driver.ReachState(1000, off).todo, BOTH, "not listed at all: the same words")
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	redraw(w, a)
	ok(pill(a, "Add to crew") ~= nil and pill(a, "Invite my crew") ~= nil, "the two buttons under the card")
	local d = a.W.Mod("UI.Driver.Reach").Data({ view = "sheet" })
	eq(d.fix, BOTH, "the check sheet: fix this first")
	eq(d.mend.label, "Add to crew", "with the button")
	w:advance(25)
	ok(DR.NetBeacon() == nil or DR.NetBeacon().state == "paused", "not listed as open without the click")
	eq(#DR.char().crew, 2, "and nobody is taken without it")
	d = a.W.Mod("UI.Driver.Reach").Data({ view = "sheet" })
	ok(a.W.Mod("UI.Driver.Reach").Acts.addCrew(d.mend.arg), "it takes them")
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "no pause any more, without another click")
	eq(DR.NetBeacon().state, "open", "listed as open")
	eq(DR.customers[key(BEA)], nil, "a clicker is no rider")
	T.clean(w)
end)

test("mark crew 3: a rider is never offered as crew: booked, invited, by whisper, just paid, left, blocked", function()
	local w, a, DR = setup()
	eq(names(DR.CrewGuests()), BEA .. "," .. CAL, "two who are no riders")
	local function cust(more)
		local c = { key = key(BEA), name = BEA, state = "joined", source = "group", at = a.env.GetTime(), order = 1, price = 10000, paid = 0 }
		for k, v in pairs(more) do c[k] = v end
		DR.customers[c.key] = c
		return c
	end
	cust({})
	eq(names(DR.CrewGuests()), BEA .. "," .. CAL, "a row made only because they joined the group is no rider yet")
	cust({ state = "arrived", walked = true })
	eq(names(DR.CrewGuests()), BEA .. "," .. CAL, "nor one who stood here all along")
	for what, more in pairs({
		booked = { source = "wuber", wuberRide = "abcdef" }, invited = { source = "public", invitedAt = 1 }, manual = { source = "manual" },
		whispered = { source = "whisper" }, lead = { state = "lead", source = "whisper" }, asks = { msg = "summon pls" },
		paid = { state = "paid", paid = 10000 }, done = { state = "done" }, gift = { gifted = true }, summoned = { tries = 1 }, landed = { state = "arrived" },
	}) do
		cust(more)
		eq(names(DR.CrewGuests()), CAL, what .. ": not offered")
	end
	-- the row of a rider who paid goes: still not offered
	local c = cust({ source = "whisper", state = "paid", paid = 10000 })
	DR.Remove(c, "left")
	eq(DR.customers[key(BEA)], nil, "the row is gone")
	eq(names(DR.CrewGuests()), CAL, "just paid: not offered")
	w:advance(3700)
	eq(names(DR.CrewGuests()), BEA .. "," .. CAL, "an hour later they are")
	DR.recentPaid[1] = { key = key(CAL), name = CAL, paidAt = a.env.time() }
	eq(names(DR.CrewGuests()), BEA, "paid by trade before a /reload: not offered")
	DR.recentPaid[1] = nil
	for _, t in ipairs({ DR.ignored, DR.owing, DR.leftUnpaid, DR.db.blocklist }) do
		t[key(CAL)] = t == DR.ignored or { key = key(CAL), name = CAL, at = 0, reason = "x" }
		eq(names(DR.CrewGuests()), BEA, "taken off the list, owing, left unpaid or blocked: not offered")
		t[key(CAL)] = nil
	end
	T.clean(w)
end)

test("mark crew 4: a click counts only for the players its button named", function()
	local w, a, DR = setup()
	local sig = DR.CrewGuests().sig
	w:join(w:player(ANA), w:player(DEE))
	w:advance(1.5)
	eq(DR.CrewGuests().line, "In your group but not in your crew yet: Bea Jones, Cal Brown +1.", "three: two names and a number")
	eq(DR.AddCrewGuests(sig), false, "the button named others")
	eq(next(DR.offers), nil, "nobody is asked")
	eq(#DR.char().crew, 0, "nobody is taken")
	-- one of them said no while the button was drawn with their name
	local drawn = DR.CrewGuests()
	DR.offers[key(BEA)] = { name = BEA, at = a.env.GetTime(), state = "no" }
	eq(DR.AddCrewGuests(drawn.sig), false, "one said no since: not added")
	eq(#DR.char().crew, 0, "nobody is in the crew")
	eq(names(DR.CrewGuests()), CAL .. "," .. DEE, "who said no is not offered again")
	-- one of them asks for a ride meanwhile
	drawn = DR.CrewGuests()
	DR.customers[key(DEE)] = { key = key(DEE), name = DEE, state = "joined", source = "whisper", at = a.env.GetTime(), order = 1, price = 10000, paid = 0 }
	eq(DR.AddCrewGuests(drawn.sig), false, "one is a rider since: nobody is added")
	eq(#DR.char().crew, 0, "nobody is in the crew")
	-- the click that names who is here
	ok(DR.AddCrewGuests(DR.CrewGuests().sig), "the button as it is now")
	eq(#DR.char().crew, 1, "takes the one it names") ok(DR.CrewEntry(key(CAL)) ~= nil, "Cal")
	T.clean(w)
end)

test("mark crew 5: raid summons, a crew member, a helper and a full crew see nothing new", function()
	local w, a, DR = setup()
	DR.char().mode = "raid"
	eq(DR.CrewGuests(), nil, "raid summons")
	T.clean(w)
	w, a, DR = setup({ captain = DEE })
	eq(DR.CrewGuests(), nil, "in another's crew")
	T.clean(w)
	w, a, DR = setup({ crew = { BEA, CAL }, group = { ANA, BEA, CAL, DEE } })
	eq(DR.CrewGuests(), nil, "the crew is complete: whoever else is here is not looked at")
	ok(DR.SetOpen(true), "and Open works")
	T.clean(w)
	local w2 = T.newWorld()
	local h = w2:addClient(ANA, { spot = SPOT, class = "MAGE" })
	h.crewRule = true
	w2:addBot(BEA, { spot = SPOT, class = "MAGE" })
	T.settle(w2)
	w2:group({ ANA, BEA })
	w2:advance(2)
	eq(h.W.Drive.CrewGuests(), nil, "a player who does not drive")
	T.clean(w2)
end)

test("mark crew 6: a Warlock without Wuber can summon at once, as from the Crew page", function()
	local w, a, DR = setup({ lock = true, group = { ANA, BEA } })
	ok(DR.AddCrewGuests(DR.CrewGuests().sig), "added")
	eq(DR.CrewEntry(key(BEA)).role, "lock", "a Warlock")
	eq(DR.CastOrder()[2], key(BEA), "who summons too")
	T.clean(w)
end)
