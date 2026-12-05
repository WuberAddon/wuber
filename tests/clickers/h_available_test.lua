-- Clickers available (job brief; the maintainer said yes in game, 4 Dec 2026, to a player's idea): any character can press
-- "I can click" on the Clickers tab; Warlocks whose crew is short see them, with their zone (same zone first), and can
-- send the usual crew offer. Kind H, verbs V (available) and W (no longer), with the ask's limits. A 2.5.x client
-- (its Net/Clickers.lua and UI/Clickers.lua from a fixture) drops both without an error. Loaded by tests/run.lua with T.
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

-- the 2.5.x Clickers files (before V and W), for a client that replays the old code
local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
local OLD = {
	["Net/Clickers.lua"] = T.dir .. "/fixtures/old/clickers_2_5_net.lua.txt",
	["UI/Clickers.lua"] = T.dir .. "/fixtures/old/clickers_2_5_ui.lua.txt",
}
local function oldCode(addon, file, text)
	local path = addon == "Wuber" and OLD[file:gsub("\\", "/")]
	if path then return readAll(path) end
	return text
end

-- A Warlock driver ANA whose crew is short (BEA and CAL on the list, only BEA in the group: 2 of 3), a Mage DAN in
-- Orgrimmar and a Mage EVE in ANA's zone. opts.oldAna: ANA replays the 2.5.x Clickers code.
local function setup(opts)
	opts = opts or {}
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } }, rewrite = opts.oldAna and oldCode or nil })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	local e = opts.eve and w:addClient(EVE, { spot = SPOT, class = "MAGE" }) or nil
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d, e
end

-- presses I can click on a client's Clickers tab (through the topmost frame)
local function canClick(w, c)
	local b = openTab(w, c)
	local can = b and b.can
	ok(shown(can and can.btn), "the I can click button shows")
	c:clickOn(can.btn)
	w:advance(1)
	return b
end

test("clickers available: contract: the new names", function()
	local W, w = T.contract("Net.Clickers", "tests/clickers/a_core_test.lua", {
		["W.Clickers.Available"] = "function", ["W.Clickers.IsAvailable"] = "function", ["W.Clickers.CanAvail"] = "function",
		["W.Clickers.AvailList"] = "function",
	})
	eq(W.Clickers.IsAvailable(), false, "nobody listed by default")
	eq(#W.Clickers.AvailList(), 0, "an empty list")
	T.clean(w)
end)

test("clickers available: a V with a 32-byte place and a big map id fits in 60 bytes; a W is tiny", function()
	local w = T.newWorld()
	local r = T.rider(w)
	ok(#r.W.Encode("H", "V", string.rep("x", 32), 999999, "H") <= 60, "V <= 60 bytes")
	ok(#r.W.Encode("H", "W", "H") <= 20, "W is tiny")
	T.clean(w)
end)

test("clickers available: I can click sends one V at once, again every 5 minutes, at most 6, ends with W after 30 minutes", function()
	local w, a, d = setup()
	local chatBefore = #d.chatLines
	canClick(w, d)
	eq(d.W.Clickers.IsAvailable(), true, "listed")
	local v = verbs(w, DAN, "V")
	eq(#v, 1, "one V at once")
	eq(v[1] and v[1][4], "Orgrimmar", "the zone")
	eq(v[1] and v[1][6], "H", "the faction")
	w:advance(120)
	eq(#verbs(w, DAN, "V"), 1, "nothing more in 2 minutes")
	w:advance(200)
	eq(#verbs(w, DAN, "V"), 2, "the second after 5 minutes")
	w:advance(25 * 60)
	eq(#verbs(w, DAN, "V"), 6, "six, never a seventh")
	eq(#verbs(w, DAN, "W"), 1, "one W after 30 minutes")
	eq(d.W.Clickers.IsAvailable(), false, "it ended by itself")
	eq(#d.chatLines, chatBefore, "nothing printed to chat")
	T.clean(w)
end)

test("clickers available: nothing goes out while the send queue holds anything", function()
	local w, a, d = setup()
	local real = d.W.QueueLength
	d.W.QueueLength = function() return 1 end
	eq(d.W.Clickers.Available(true), true, "listed")
	w:advance(30)
	eq(#verbs(w, DAN, "V"), 0, "no V while the queue is not empty")
	d.W.QueueLength = real
	w:advance(2)
	eq(#verbs(w, DAN, "V"), 1, "the V goes once the queue is empty")
	T.clean(w)
end)

test("clickers available: a Warlock with a short crew lists the clickers with their zone, same zone first; Add to crew sends the crew offer", function()
	local w, a, d, e = setup({ eve = true })
	canClick(w, d)
	w:advance(62)
	canClick(w, e)
	w:advance(2)
	local list = a.W.Clickers.AvailList()
	eq(#list, 2, "two clickers")
	eq(list[1] and list[1].key, key(EVE), "same zone first")
	eq(list[1] and list[1].place, SPOT, "with the zone")
	eq(list[2] and list[2].key, key(DAN), "then the other")
	eq(list[2] and list[2].place, "Orgrimmar", "with the zone")
	eq(a.W.drivers[key(DAN)], nil, "never a driver")
	eq(#d.W.Clickers.AvailList(), 0, "a Mage sees no Clickers available list")
	local chatBefore = #a.chatLines
	local b = openTab(w, a)
	local row = b and b.avail and b.avail.rows[2]
	ok(shown(row), "DAN's row shows")
	ok(row and row.button and shown(row.button), "with Add to crew")
	local texts = H.drawnTextSet(a)
	ok(texts["Clickers available"], "under its heading")
	a:clickOn(row.button)
	w:advance(2)
	local o = a.W.Drive.offers[key(DAN)]
	ok(o and o.state == "waiting", "the usual crew offer went to DAN")
	eq(#a.chatLines, chatBefore, "nothing printed to chat")
	T.clean(w)
end)

test("clickers available: switching it off sends W and the row goes; joining a group with a Warlock ends it too", function()
	local w, a, d, e = setup({ eve = true })
	local b = canClick(w, d)
	w:advance(2)
	eq(#a.W.Clickers.AvailList(), 1, "listed on ANA's side")
	ok(shown(b.can.toggle) and b.can.toggle.on, "the switch shows, on")
	d:clickOn(b.can.toggle)
	w:advance(2)
	eq(d.W.Clickers.IsAvailable(), false, "off")
	eq(#verbs(w, DAN, "W"), 1, "one W")
	eq(#a.W.Clickers.AvailList(), 0, "the row is gone")
	canClick(w, e)
	w:advance(2)
	eq(#a.W.Clickers.AvailList(), 1, "EVE listed")
	w:group({ EVE, CAL })
	w:advance(3)
	eq(e.W.Clickers.IsAvailable(), true, "a group without a Warlock keeps it")
	w:group({ ANA, BEA, EVE })
	w:advance(3)
	eq(e.W.Clickers.IsAvailable(), false, "grouped with a Warlock: it ended")
	eq(#verbs(w, EVE, "W"), 1, "with one W")
	T.clean(w)
end)

test("clickers available: other faction, hidden and blocked dropped; one counted a minute; 20 rows at most; the board off keeps none", function()
	local w, a = setup()
	local Mod = a.W.Mod("Net.Clickers")
	local CL = a.W.Clickers
	local function hear(name, fac, place)
		Mod.heard(name .. "-Realm", name, key(name), { "V", place or "Stratholme", "0", fac or "H" }, "CHANNEL")
	end
	hear("Zed Other", "A")
	eq(#CL.AvailList(), 0, "other faction dropped")
	a.W.db.hidden = { [key("Hid Den")] = true }
	hear("Hid Den")
	eq(#CL.AvailList(), 0, "hidden dropped")
	hear("Ola One", "H", "Stratholme")
	hear("Ola One", "H", "Gadgetzan")
	eq(#CL.AvailList(), 1, "one row")
	eq(CL.AvailList()[1].place, "Stratholme", "the second within a minute did not count")
	Mod.heard("Ola One-Realm", "Ola One", key("Ola One"), { "V", "Strat", "0", "H" }, "WHISPER")
	eq(CL.AvailList()[1].place, "Stratholme", "a V by whisper does not count")
	for i = 1, 25 do hear("Click" .. string.char(64 + i)) end
	eq(#CL.AvailList(), 20, "20 rows at most")
	Mod.heard("Ola One-Realm", "Ola One", key("Ola One"), { "W", "H" }, "CHANNEL")
	local has = false
	for _, r in ipairs(CL.AvailList()) do if r.key == key("Ola One") then has = true end end
	eq(has, false, "a W removes the row")
	w:advance(7 * 60)
	eq(#CL.AvailList(), 0, "a row goes 6 minutes after its last message")
	hear("Pat New")
	eq(#CL.AvailList(), 1, "heard again")
	a.W.db.clickersBoard = false
	a.W.Fire("SETTINGS", "clickersBoard")
	eq(#CL.AvailList(), 0, "the board off: nothing kept")
	hear("Pat Two")
	a.W.db.clickersBoard = nil
	eq(#CL.AvailList(), 0, "nothing was kept while it was off")
	eq(next(a.W.drivers), nil, "no driver written")
	T.clean(w)
end)

test("clickers available: a 2.5.x client ignores V and W: no error, nothing kept, no event, its own ask as before", function()
	local w, a, d = setup({ oldAna = true })
	ok(a.W.Clickers.Available == nil, "ANA runs the 2.5.x code (no I can click)")
	local fired = 0
	a.W.Listen("CLICKERS", function() fired = fired + 1 end)
	canClick(w, d)
	w:advance(2)
	eq(#verbs(w, DAN, "V"), 1, "DAN's V went out")
	d.W.Clickers.Available(false)
	w:advance(2)
	eq(#verbs(w, DAN, "W"), 1, "and the W")
	eq(#a.W.Clickers.List(), 0, "nothing on the old board")
	eq(fired, 0, "no event")
	eq(#w.errors, 0, "no error: " .. tostring(w.errors[1]))
	eq(a.W.Clickers.Ask(true), true, "the old client still asks")
	w:advance(2)
	eq(#d.W.Clickers.List(), 1, "and the new client lists it")
	T.clean(w)
end)
