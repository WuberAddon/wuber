-- "I can click" (3.0.0), the clicker's side: the quiet button on the Drive tab of who drives for nobody, its page (UI.Driver.ICanClick), what
-- it sends, and that players on 2.9 and on version 3 find each other. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker", "Eve Near"
local SPOT = "Undercity"
local ON, NOBODY = "You're on the list. Warlocks nearby can invite you.", "Nobody is looking right now."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function shown(f) return f ~= nil and f:IsVisible() == true end

-- the H messages of one verb a player sent: over the channel (the community copy aside), or by whisper
local function verbs(w, from, verb, chat)
	local n = 0
	for _, e in ipairs(T.msgs(w, "H", from, chat or "CHANNEL")) do
		if (chat == "WHISPER" or e.target == nil or type(e.target) == "number") and T.fields(e)[3] == verb then n = n + 1 end
	end
	return n
end

-- A Warlock driver ANA whose crew is short (2 of 3 here), and DAN, who drives for nobody. opts.old: ANA runs the released 2.9.6;
-- opts.class: DAN's; opts.alone: no ANA
local function setup(opts)
	opts = opts or {}
	local w, a = T.newWorld(), nil
	if not opts.alone then
		local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
		local o = { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } } } } }
		if opts.old then o = Old.opts("2.9.6", o) end
		a = w:addClient(ANA, o)
		a.crewRule = true
	end
	local d = w:addClient(DAN, { spot = opts.spot or "Orgrimmar", class = opts.class or "MAGE", simple = opts.advanced ~= true })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	if a then w:group({ ANA, BEA }) end
	w:advance(2)
	return w, a, d
end

-- the Drive tab open, as a player opens it: its first page
local function drive(w, c)
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c.W.UI.SelectTab("Drive")
	w:advance(2)
	return c.W.Mod("UI.Driver.Wizard").view
end
-- "I can click" pressed there: the page
local function press(w, c)
	local v = drive(w, c)
	ok(shown(v.can), "the button is there")
	c:clickOn(v.can)
	w:advance(2)
	return c.W.Mod("UI.Driver.ICanClick").view
end
local function names(v)
	local out = {}
	for i, it in ipairs(v.data.rows) do out[i] = it.name end
	return table.concat(out, ",")
end
local function button(v, name) return v.rows:Row(key(name)).btn end

test("v3 find clickers, click side: one press puts the player on the list and says so; Stop takes them off", function()
	local w, a, d = setup()
	local said = #d.chatLines
	local first = drive(w, d)
	eq(first.main.label:GetText(), "Invite a friend", "the big button is what it was")
	ok(shown(first.can) and first.can.label:GetText() == "I can click", "the quiet one is there")
	eq(first.can.style, "dark", "and never gold")
	eq(verbs(w, DAN, "V"), 0, "nothing is sent for looking")
	local v = press(w, d)
	eq(d.W.Driver.CurrentScreen(), "canclick", "its page")
	eq(d.W.Clickers.IsAvailable(), true, "on the list")
	eq(verbs(w, DAN, "V"), 1, "one message")
	ok(H.drawnTextSet(d)[ON], "the page says so")
	ok(shown(v.empty) and v.empty:GetText() == NOBODY, "nobody asks yet")
	eq(#a.W.Clickers.AvailList(), 1, "a version 3 driver who is short sees them")
	local stop = v.card.controls[1].frame
	eq(stop.label:GetText(), "Stop")
	d:clickOn(stop)
	w:advance(2)
	eq(d.W.Clickers.IsAvailable(), false, "off the list")
	eq(verbs(w, DAN, "W"), 1, "and told once")
	eq(#a.W.Clickers.AvailList(), 0, "the driver sees nobody")
	eq(stop.label:GetText(), "I can click", "the way back on is in the same place")
	d:clickOn(v.back)
	w:advance(1)
	eq(d.W.Driver.CurrentScreen(), "console", "back on the Drive tab")
	ok(shown(first.can), "with its button")
	eq(#d.chatLines, said, "nothing in the chat")
	T.clean(w)
end)

test("v3 find clickers, click side: the second half of a double click does not stop it again", function()
	local w, _, d = setup()
	local first = drive(w, d)
	d:clickOn(first.can)
	w:advance(0.4)
	local v = d.W.Mod("UI.Driver.ICanClick").view
	d:clickOn(v.card.controls[1].frame)
	w:advance(1)
	eq(d.W.Clickers.IsAvailable(), true, "still on the list")
	T.clean(w)
end)

test("v3 find clickers, click side: one message each five minutes, six at most, and it ends by itself", function()
	local w, _, d = setup()
	local v = press(w, d)
	w:advance(240)
	eq(verbs(w, DAN, "V"), 1, "one in the first four minutes")
	w:advance(80)
	eq(verbs(w, DAN, "V"), 2, "the second after five")
	d.W.UI.Toggle(false) -- (the window may be shut meanwhile)
	w:advance(1500)
	eq(verbs(w, DAN, "V"), 6, "six in half an hour, never a seventh")
	eq(d.W.Clickers.IsAvailable(), false, "over")
	w:advance(600)
	eq(verbs(w, DAN, "V"), 6, "and no more after it")
	eq(verbs(w, DAN, "W"), 1, "one word at its end")
	ok(v, "the page was there")
	T.clean(w)
end)

for _, version in ipairs({ "2.9.6", "3" }) do
	test("v3 find clickers, click side: a player on version 3 and a driver on " .. version .. " find each other, both ways", function()
		local w, a, d = setup({ old = version ~= "3" })
		if version ~= "3" then ok(a.W.UI.ClickersBoard.Board, "ANA runs the old release") end
		a.W.UI.Toggle(true)
		eq(a.W.Clickers.Ask(true), true, "ANA asks")
		w:advance(3)
		local v = press(w, d)
		eq(names(v), ANA, "DAN's page lists the driver who asks")
		eq(v.rows:Row(key(ANA)).sub:GetText(), SPOT, "and where they are")
		ok(not shown(v.empty), "not 'nobody'")
		local list = a.W.Clickers.AvailList()
		eq(#list, 1, "ANA sees who can click")
		eq(list[1].key, key(DAN))
		eq(list[1].place, "Orgrimmar", "and where they are")
		local b = button(v, ANA)
		eq(b.label:GetText(), "Offer to click")
		d:clickOn(b)
		w:advance(2)
		eq(verbs(w, DAN, "O", "WHISPER"), 1, "one offer")
		eq(#a.W.Clickers.Offers(), 1, "ANA has it")
		eq(b.label:GetText(), "Offered")
		d:clickOn(b)
		w:advance(2)
		eq(verbs(w, DAN, "O", "WHISPER"), 1, "a second click sends nothing")
		w:advance(63)
		eq(button(v, ANA).label:GetText(), "Offer to click", "a minute later they can be told again")
		a.W.Clickers.Ask(false)
		w:advance(3)
		eq(names(v), "", "ANA no longer asks: gone from the page")
		T.clean(w)
	end)
end

test("v3 find clickers, click side: hidden, blocked and ignored players are not shown; the nearest stands first", function()
	local w, _, d = setup({ alone = true, spot = "Orgrimmar" })
	local W = d.W
	local function hear(name, place, map)
		W.Mod("Net.Clickers").heard(name .. "-Realm", name, key(name), { "A", place, tostring(map), "2", "H", "30" }, "CHANNEL")
	end
	local here = d.env.C_Map.GetBestMapForUnit("player")
	local world = { [here] = { 1, 0, 0 }, [9001] = { 1, 500, 0 }, [9002] = { 1, 4000, 0 }, [9003] = { 0, 10, 0 } }
	W.WorldPos = function(map) local p = world[map] if p then return p[1], p[2], p[3] end end
	hear("Far Off", "Gadgetzan", 9002)
	hear("Other Land", "Stratholme", 9003)
	hear("Close By", "Ratchet", 9001)
	hear("Right Here", "Orgrimmar", here)
	hear("Hid Den", "Orgrimmar", here)
	hear("Bloc Ked", "Orgrimmar", here)
	hear("Ig Nored", "Orgrimmar", here)
	local v = press(w, d)
	ok(names(v):find("Hid Den", 1, true) and names(v):find("Bloc Ked", 1, true) and names(v):find("Ig Nored", 1, true), "all of them asked")
	W.db.hidden = { [key("Hid Den")] = true }
	W.Drive.db.blocklist[key("Bloc Ked")] = { reason = "", at = "" }
	d.env.C_FriendList = d.env.C_FriendList or {}
	d.env.C_FriendList.IsIgnored = function(name) return name == "Ig Nored" end
	W.Driver.RefreshNow()
	eq(names(v), "Right Here,Close By,Far Off,Other Land", "the nearest first, and none of the three")
	T.clean(w)
end)

test("v3 find clickers, click side: a group invite is not accepted for them; in a Warlock's group the list ends and the page goes", function()
	local w, a, d = setup()
	press(w, d)
	a.env.C_PartyInfo.InviteUnit(DAN)
	w:advance(5)
	eq(d.W.InGroup(), false, "the invite waits for the player's own click")
	eq(d.W.Clickers.IsAvailable(), true, "still on the list")
	w:group({ ANA, BEA, DAN })
	w:advance(3)
	eq(d.W.Clickers.IsAvailable(), false, "with a Warlock now: off the list")
	eq(verbs(w, DAN, "W"), 1, "told once")
	eq(d.W.Driver.CurrentScreen(), "console", "the page has gone")
	ok(not shown(d.W.Mod("UI.Driver.Wizard").view.can), "and so has the button")
	T.clean(w)
end)

test("v3 find clickers, click side: who gets the button, and who does not", function()
	for _, how in ipairs({ "MAGE", "WARLOCK", "advanced" }) do
		local w, _, d = setup({ alone = true, class = how == "WARLOCK" and how or "MAGE", advanced = how == "advanced" })
		d.crewRule = true
		local can = drive(w, d).can
		ok(shown(can), how .. ", not set up: a quiet button")
		-- (never both: a Warlock who can summon looks for clickers there)
		eq(can.label:GetText(), how == "WARLOCK" and "Find clickers" or "I can click", how)
		T.clean(w)
	end
	-- an account whose messages reach nobody
	for _, why in ipairs({ "listens", "refused" }) do
		local w, _, d = setup({ alone = true })
		if why == "listens" then d.W.ListenOnly = function() return true end else d.W.net.cantSend = true end
		ok(not shown(drive(w, d).can), why .. ": no button")
		local acts = d.W.Mod("UI.Driver.ICanClick").Acts
		eq((acts.list()), false, why .. ": and nothing behind it")
		w:advance(3)
		eq(verbs(w, DAN, "V"), 0)
		T.clean(w)
	end
	-- a driver with a crew has the console
	local w, a = setup()
	a.W.UI.Toggle(true)
	w:advance(2.5)
	a.W.UI.SelectTab("Drive")
	w:advance(1)
	eq(a.W.Driver.Mode(), "console")
	a.W.Driver.ShowScreen("wizard")
	w:advance(1)
	eq(a.W.Mod("UI.Driver.Wizard").view.can.label:GetText(), "Find clickers", "in the setup they open again the other one stands there")
	eq(#a:findText("I can click", false, true), 0, "and not this one")
	T.clean(w)
end)

test("v3 find clickers, click side: a driver's question stands on the page too", function()
	local w, a, d = setup()
	local v = press(w, d)
	d.W.UI.CrewOffer = function() end -- (its card was put aside)
	a.W.Drive.OfferCrew(DAN)
	w:advance(3)
	ok(shown(v.ask), "the question is there to be answered")
	eq(d.W.Drive.IsCaptain(), true, "and nothing was answered for them")
	T.clean(w)
end)
