-- Find clickers (3.0.0; 2.5.0 to 2.9 "Clickers wanted"), the network side: Net.Clickers's ask rhythm, limits, ends, sender checks and offers.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the build switch off in a client's copy of Net/Clickers.lua (the hotfix line)
local function buildOff(addon, file, text)
	if addon == "Wuber" and file:gsub("\\", "/") == "Net/Clickers.lua" then
		local out, n = text:gsub("local BUILD_ON = true", "local BUILD_ON = false")
		assert(n == 1, "the build switch line is in Net/Clickers.lua")
		return out
	end
	return text
end

-- A Warlock driver ANA whose crew is short (BEA and CAL on the list, only BEA in the group: 2 of 3) and a Wuber
-- player DAN (a Mage) elsewhere. opts.anaOff / opts.danOff: that client's build switch is off.
local function setup(opts)
	opts = opts or {}
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } }, rewrite = opts.anaOff and buildOff or nil })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE", rewrite = opts.danOff and buildOff or nil })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

-- the H messages a player sent over the channel (the community copy aside), as field lists
local function hs(w, from, chat)
	local out = {}
	for _, e in ipairs(T.msgs(w, "H", from, chat or "CHANNEL")) do
		if e.target == nil or type(e.target) == "number" or chat == "WHISPER" then out[#out + 1] = T.fields(e) end
	end
	return out
end

test("v3 find clickers, core: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Net.Clickers", "tests/v3_find_clickers/core_test.lua", {
		["W.Clickers"] = "table", ["W.Clickers.Built"] = "function", ["W.Clickers.Holds"] = "function", ["W.Clickers.MinutesLeft"] = "function",
		["W.Clickers.CanAsk"] = "function", ["W.Clickers.Ask"] = "function", ["W.Clickers.Asking"] = "function",
		["W.Clickers.List"] = "function", ["W.Clickers.Offer"] = "function", ["W.Clickers.Offered"] = "function",
		["W.Clickers.Offers"] = "function", ["W.Clickers.DropOffer"] = "function", ["Mod.heard"] = "function", ["Mod.tick"] = "function",
	})
	eq(W.Clickers.Built(), true, "built (on by default)")
	eq(W.Clickers.Asking(), false, "nobody asks by default")
	eq(#W.Clickers.List(), 0, "an empty board")
	T.clean(w)
end)

test("v3 find clickers, core: an ask with a 32-byte place, a big map id and 30 minutes fits in 60 bytes", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local text = r.W.Encode("H", "A", string.rep("x", 32), 999999, 2, "H", 30)
	ok(#text <= 60, "H <= 60 bytes: " .. #text)
	eq(#r.W.Encode("H", "O", "H") <= 20, true, "an offer is tiny")
	T.clean(w)
end)

test("v3 find clickers, core: only a short-crewed captain Warlock may ask; a Mage, a complete crew and an open driver may not", function()
	local w, a, d = setup()
	local CL = a.W.Clickers
	eq(a.W.Drive.CrewShort(), true, "2 of 3 in the group: short")
	eq((CL.CanAsk()), true, "the Warlock may ask")
	local okD, whyD = d.W.Clickers.CanAsk()
	eq(okD, false, "the Mage may not ask")
	ok(whyD == "off" or whyD == "class", "why: " .. tostring(whyD))
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	local okA, whyA = CL.CanAsk()
	eq(okA, false, "crew complete: no ask")
	eq(whyA, "crew", "why")
	eq(CL.Ask(true), false, "Ask refused")
	ok(a.W.Drive.SetOpen(true), "Open works as before")
	w:advance(2)
	eq(select(2, CL.CanAsk()), "crew", "open with the crew: no ask")
	eq(#hs(w, ANA), 0, "no H sent")
	T.clean(w)
end)

test("v3 find clickers, core: an ask goes out at once, again every 5 minutes, at most 6, and ends by itself after 30 minutes", function()
	local w, a, d = setup()
	local CL = a.W.Clickers
	eq(CL.Ask(true), true, "asking")
	w:advance(1)
	local sent = hs(w, ANA)
	eq(#sent, 1, "one ask at once")
	eq(sent[1][1], "H", "kind")
	eq(sent[1][3], "A", "an ask")
	eq(sent[1][6], "1", "needs 1 more clicker")
	eq(sent[1][7], "H", "faction")
	w:advance(120)
	eq(#hs(w, ANA), 1, "nothing more in 2 minutes")
	w:advance(200)
	eq(#hs(w, ANA), 2, "the second after 5 minutes")
	w:advance(25 * 60)
	local all = hs(w, ANA)
	local asks, ends = 0, 0
	for _, f in ipairs(all) do
		if f[3] == "A" then asks = asks + 1 elseif f[3] == "E" then ends = ends + 1 end
	end
	eq(asks, 6, "six asks, never a seventh")
	eq(ends, 1, "one end message after 30 minutes")
	eq(CL.Asking(), false, "the switch turned itself off")
	eq(#d.W.Clickers.List(), 0, "the board is empty again")
	eq(#T.msgs(w, "D", ANA), 0, "never a beacon")
	T.clean(w)
end)

test("v3 find clickers, core: the board lists the asking Warlock once, by the event's sender; the crew complete ends it", function()
	local w, a, d = setup()
	a.W.Clickers.Ask(true)
	w:advance(2)
	local list = d.W.Clickers.List()
	eq(#list, 1, "one row on the board")
	eq(list[1] and list[1].key, key(ANA), "the sender")
	eq(list[1] and list[1].need, 1, "needs one")
	ok(list[1] and list[1].place ~= "", "a place")
	eq(d.W.drivers[key(ANA)], nil, "never a driver")
	w:group({ ANA, BEA, CAL })
	w:advance(3)
	eq(a.W.Clickers.Asking(), false, "the crew is complete: the ask ended")
	local ends = 0
	for _, f in ipairs(hs(w, ANA)) do if f[3] == "E" then ends = ends + 1 end end
	eq(ends, 1, "one end message")
	eq(#d.W.Clickers.List(), 0, "the row is gone")
	T.clean(w)
end)

test("v3 find clickers, core: nothing goes out while the send queue holds anything", function()
	local w, a = setup()
	local real = a.W.QueueLength
	a.W.QueueLength = function() return 1 end
	eq(a.W.Clickers.Ask(true), true, "asking")
	w:advance(30)
	eq(#hs(w, ANA), 0, "no H while the queue is not empty")
	a.W.QueueLength = real
	w:advance(2)
	eq(#hs(w, ANA), 1, "the ask goes once the queue is empty")
	T.clean(w)
end)

test("v3 find clickers, core: one offer by whisper, at most one a minute; the Warlock keeps it only while asking", function()
	local w, a, d = setup()
	eq(d.W.Clickers.Offer(key(ANA)), false, "nobody on the board yet")
	a.W.Clickers.Ask(true)
	w:advance(2)
	eq(d.W.Clickers.Offer(key(ANA)), true, "offered")
	local again, why = d.W.Clickers.Offer(key(ANA))
	eq(again, false, "a second offer within the minute is refused")
	eq(why, "wait", "why")
	w:advance(2)
	eq(#T.msgs(w, "H", DAN, "WHISPER"), 1, "one whisper")
	local offers = a.W.Clickers.Offers()
	eq(#offers, 1, "the Warlock heard one offer")
	eq(offers[1] and offers[1].key, key(DAN), "from the event's sender")
	ok(d.W.Clickers.List()[1].offered, "the row says offered")
	eq(a.W.Clickers.DropOffer(key(DAN)), true, "dropped")
	a.W.Clickers.Ask(false)
	w:advance(62)
	d.W.Clickers.Offer(key(ANA))
	w:advance(2)
	eq(#a.W.Clickers.Offers(), 0, "not asking: an offer is not kept")
	T.clean(w)
end)

test("v3 find clickers, core: sender checks: other faction, hidden and blocked dropped; one counted a minute; 20 rows at most; hidden later: gone at once", function()
	local w, a, d = setup()
	local Mod = d.W.Mod("Net.Clickers")
	local CL = d.W.Clickers
	local function hear(name, fac, place)
		Mod.heard(name .. "-Realm", name, key(name), { "A", place or "Stratholme", "0", "2", fac or "H", "30" }, "CHANNEL")
	end
	hear("Zed Other", "A")
	eq(#CL.List(), 0, "other faction dropped")
	d.W.db.hidden = { [key("Hid Den")] = true }
	hear("Hid Den")
	eq(#CL.List(), 0, "hidden dropped")
	hear("Ola One", "H", "Stratholme")
	hear("Ola One", "H", "Gadgetzan")
	eq(#CL.List(), 1, "one row")
	eq(CL.List()[1].place, "Stratholme", "the second within a minute did not count")
	Mod.heard("Ola One-Realm", "Ola One", key("Ola One"), { "A", "Strat", "0", "2", "H", "30" }, "WHISPER")
	eq(CL.List()[1].place, "Stratholme", "an ask by whisper does not count")
	for i = 1, 25 do hear("Lock" .. string.char(64 + i)) end
	eq(#CL.List(), 20, "20 rows at most")
	Mod.heard("Ola One-Realm", "Ola One", key("Ola One"), { "E", "H" }, "CHANNEL")
	local has = false
	for _, r in ipairs(CL.List()) do if r.key == key("Ola One") then has = true end end
	eq(has, false, "an end message removes the row")
	d.W.db.hidden[key("LockY")] = true
	for _, r in ipairs(CL.List()) do ok(r.key ~= key("LockY"), "hidden after they were heard: gone") end
	eq(#CL.List(), 18, "nobody else goes")
	eq(next(d.W.drivers), nil, "no driver written")
	T.clean(w)
end)
