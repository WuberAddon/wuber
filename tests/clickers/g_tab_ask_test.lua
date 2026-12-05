-- Clickers tab (job brief, 4 Dec 2026 player feedback): a Warlock without clickers finds how to list on the Clickers tab
-- itself. One click on "I need clickers" turns driving on in sell mode (the Drive tab's Open path; paused while the crew
-- is short) and starts the ask; the card then shows the Crew page's switch and offers. Loaded by tests/run.lua with T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker", "Eve Near"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the H messages a player sent over the channel (the community copy aside), as field lists
local function hs(w, from, chat)
	local out = {}
	for _, e in ipairs(T.msgs(w, "H", from, chat or "CHANNEL")) do
		if e.target == nil or type(e.target) == "number" or chat == "WHISPER" then out[#out + 1] = T.fields(e) end
	end
	return out
end

-- the H messages of one verb (A, E, V, W) a player sent over the channel
local function verbs(w, from, verb)
	local out = {}
	for _, f in ipairs(hs(w, from)) do if f[3] == verb then out[#out + 1] = f end end
	return out
end

-- the Clickers tab open on a client; its board (built the first time the tab shows)
local function openTab(w, c)
	c.W.UI.Toggle(true)
	ok(c.W.UI.SelectTab("Clickers"), "the Clickers tab opens")
	w:advance(1)
	return c.W.UI.ClickersBoard.Board()
end

local function shown(f) return f ~= nil and f:IsVisible() == true end

-- a fresh Warlock ANA (never drove, no crew) and a Wuber Mage DAN elsewhere; opts.captain: ANA is in BEA's crew
local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local saved
	if opts.captain then saved = { Wuber = { chars = { [key(ANA)] = { captain = opts.captain, wizard = true, crew = {} } } } } end
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = saved })
	a.crewRule = true -- (the 2.4.8 crew rule, as in the game)
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	if opts.captain then w:addBot(opts.captain, { spot = SPOT, class = "WARLOCK" }) end
	T.settle(w)
	return w, a, d
end

test("clickers tab ask: a Warlock not driving clicks I need clickers once: open, paused for the crew, the ask is out, another client lists them", function()
	local w, a, d = setup()
	local DR = a.W.Drive
	eq(DR.IsOpen(), false, "not driving yet")
	eq(a.W.Clickers.Asking(), false, "not asking yet")
	local chatBefore = #a.chatLines
	local b = openTab(w, a)
	local need = b and b.need
	ok(shown(need), "the Warlock sees the card at the top")
	ok(shown(need and need.ask), "with the I need clickers button")
	ok(not shown(need and need.toggle), "no switch before the click")
	local texts = H.drawnTextSet(a)
	ok(texts["Need clickers yourself?"], "the card asks")
	a:clickOn(need.ask)
	w:advance(2)
	eq(DR.IsOpen(), true, "one click: driving is on")
	eq(DR.Mode(), "sell", "in sell mode")
	eq(DR.AutoPauseReason(), "crew", "paused: the crew is short")
	eq(DR.AutoPauseLine(), "Paused: crew not complete", "the Drive tab's pause line")
	eq(a.W.Clickers.Asking(), true, "and the ask is on")
	local asks = verbs(w, ANA, "A")
	eq(#asks, 1, "one ask on the channel")
	eq(#T.msgs(w, "D", ANA), 0, "never listed for riders while short")
	ok(shown(need.toggle) and need.toggle.on, "the card shows the switch, on")
	ok(not shown(need.ask), "the button is gone")
	texts = H.drawnTextSet(a)
	ok(texts["You show on other players' Clickers tab. Riders see you once 2 clickers are in your group."], "the line under it")
	local list = d.W.Clickers.List()
	eq(#list, 1, "DAN's board lists ANA")
	eq(list[1] and list[1].key, key(ANA), "by the event's sender")
	local db = openTab(w, d)
	ok(db and db.rows[1] and shown(db.rows[1]), "a row on DAN's Clickers tab")
	eq(d.W.drivers[key(ANA)], nil, "never a driver")
	eq(#a.chatLines, chatBefore, "nothing printed to chat")
	T.clean(w)
end)

test("clickers tab ask: turning the switch off ends the ask and leaves driving as it is", function()
	local w, a, d = setup()
	local b = openTab(w, a)
	a:clickOn(b.need.ask)
	w:advance(2)
	eq(#d.W.Clickers.List(), 1, "listed on DAN's board")
	a:clickOn(b.need.toggle)
	w:advance(2)
	eq(a.W.Clickers.Asking(), false, "the ask ended")
	eq(#verbs(w, ANA, "E"), 1, "one end message")
	eq(a.W.Drive.IsOpen(), true, "driving stays on")
	eq(#d.W.Clickers.List(), 0, "DAN's row is gone")
	ok(shown(b.need.ask), "the button is back")
	T.clean(w)
end)

test("clickers tab ask: a Warlock in someone else's crew sees the plain reason, no button", function()
	local w, a = setup({ captain = BEA })
	eq(a.W.Drive.IsCaptain(), false, "in BEA's crew")
	local b = openTab(w, a)
	local need = b and b.need
	ok(shown(need), "the card shows")
	ok(not shown(need.ask), "no button")
	ok(shown(need.why), "the reason shows")
	local texts = H.drawnTextSet(a)
	ok(texts["You're in a crew: your captain asks for clickers."], "in plain words")
	eq(#hs(w, ANA), 0, "nothing sent")
	T.clean(w)
end)

test("clickers tab ask: not a Warlock: no card; the empty board says how a Warlock lists", function()
	local w, a, d = setup()
	local b = openTab(w, d)
	ok(b, "DAN's board")
	ok(not shown(b.need), "no Need clickers card for a Mage")
	local texts = H.drawnTextSet(d)
	ok(texts["No Warlock is asking for clickers right now. Warlocks: press I need clickers above."], "the empty line")
	ok(not texts["Need clickers yourself?"], "not the Warlock's card")
	eq(#hs(w, DAN), 0, "nothing sent")
	T.clean(w)
end)

test("clickers tab ask: nothing goes out and driving stays off without the click", function()
	local w, a = setup()
	openTab(w, a)
	w:advance(120)
	eq(a.W.Drive.IsOpen(), false, "not open")
	eq(a.W.Clickers.Asking(), false, "not asking")
	eq(#hs(w, ANA), 0, "no H")
	T.clean(w)
end)
