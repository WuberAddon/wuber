-- 2.9.9, two rules about what a driver's beacon (D) says. An honest driver comes first in both: in doubt they are listed.
--   1. a D that does not fit the version it names (field 34, which came with 2.9.6, beside an older version), or that names none
--      though it has a field every release that names itself came with (26 or 27, from 2.6.5): from the second such D on the
--      driver is left out of this rider's lists, until a D fits again (Net.Beacons fit);
--   2. a usual summon (field 21) under 20 s is too short to be a whole ride: read as not sent (Net.Beacons heardBeacon).
-- "guard": what keeps an honest driver listed, one test each, red when that guard is taken out of the code. What both kinds of 1
-- share is played with both. Real windows of the released versions as drivers: version_fit_releases_test.lua.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 fit"
local T = ...
local eq, ok = T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/hear.lua")

local ANA, BEA, SPY = "Ana Smith", "Bea Jones", "Gold Rider"
local CODES = { ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D" }

-- the two kinds of a D that does not fit; kind: the one hear() sends in this test when no version is asked for
local LATER, NONE = { name = "" }, { name = " (names no version)", none = true }
local kind = LATER
local function test(name, fn) T.test(name, function() kind = LATER fn() end) end
local function both(name, fn)
	for _, k in ipairs({ LATER, NONE }) do T.test(name .. k.name, function() kind = k fn() end) end
end

local number = 4600000 -- the order number of the next D: each has its own, above the last
-- One D of that name. o: ver (2.9.5), held (field 34, "1"), order (false: none), hour, avg, chat, price, more (fields after the 34th).
-- Without held it ends before field 34, as an older release writes it. none: no version, a place on the channels (o.place, "1") and
-- no order number unless one is given; each a text of its own (they moved a step) unless o.same.
local function hear(w, r, name, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	number = number + 1
	local none = o.none or kind.none and not o.ver
	local f = {}
	for i = 1, 33 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", o.state or "open"
	f[8], f[9], f[10], f[11], f[13], f[14], f[16] = "1", "4", "", o.ver or "2.9.5", "0", "1", "1"
	f[21], f[33], f[34] = tostring(o.avg or ""), o.hour and "1" or "", o.held or "1"
	f[26] = o.order == nil and tostring(number) or o.order and tostring(o.order) or ""
	f[29] = o.letter or CODES[r.W.Ruleset() or ""] or ""
	f[10] = o.faction or f[10]
	if o.held == false then f[34] = nil end
	if none then
		f[11], f[26], f[27] = o.ver or "", o.order and tostring(o.order) or "", o.place or "1"
		f[3] = tostring(o.same and 500 or 100 + number % 800)
		for i = 34, o.letter and 30 or 28, -1 do f[i] = nil end
	end
	for _, v in ipairs(o.more or {}) do f[#f + 1] = v end
	w:inject(name, "D~1~" .. table.concat(f, "~"), o.chat or "CHANNEL", o.chat == "WHISPER" and r or nil)
	w:advance(0.5)
end

local function rider(o)
	local w = T.newWorld()
	local r = Swarm.addClient(w, SPY, { light = true, saved = o and o.saved })
	T.settle(w)
	return w, r
end
local function listed(r, name)
	local key = r.W.Key(name)
	for _, d in ipairs(r.W.DriversSorted()) do if d.key == key then return r.W.drivers[key] ~= nil and not r.W.IsHidden(key) end end
	return false
end
-- n of them, secs apart; whether the driver was listed after every one
local function many(w, r, name, n, secs, o)
	local always = true
	for _ = 1, n do
		hear(w, r, name, o)
		if not listed(r, name) then always = false end
		w:advance(secs)
		if not listed(r, name) then always = false end
	end
	return always
end
-- left out by the rule: the ground every guard test stands on
local function out(w, r, name)
	hear(w, r, name)
	w:advance(30)
	hear(w, r, name)
	eq(listed(r, name), false, "setup: left out")
end

---------------------------------------------------------------------------
-- 1. The rule
---------------------------------------------------------------------------

both("299 fit: a D that does not fit its version: listed after the first, left out from the second, back with the first that fits", function()
	for _, chat in ipairs({ "CHANNEL", "WHISPER" }) do
		local w, r = rider()
		hear(w, r, BEA, { ver = "2.9.7", chat = chat })
		hear(w, r, ANA, { chat = chat })
		w:advance(30)
		eq(listed(r, ANA), true, chat .. ": one says nothing yet")
		hear(w, r, ANA, { chat = chat })
		local key = r.W.Key(ANA)
		eq(listed(r, ANA), false, chat .. ": the second")
		ok(r.W.hiddenDrivers[key], "kept aside")
		eq(r.W.HiddenByMe(key), false, "not the player's own doing")
		eq(next(r.W.db.hidden or {}), nil, "nothing is saved")
		ok(not r.W.RequestRide(key) and not r.W.ride, "and can't be asked for a ride")
		eq(listed(r, BEA), true, "nobody else is touched")
		for _ = 1, 10 do
			hear(w, r, ANA, { chat = chat })
			w:advance(60)
			eq(listed(r, ANA), false, chat .. ": for as long as they don't fit")
		end
		hear(w, r, ANA, { ver = "2.9.7", chat = chat })
		eq(listed(r, ANA), true, chat .. ": one that fits: back in the same moment")
		w:advance(30)
		hear(w, r, ANA, { chat = chat })
		eq(listed(r, ANA), true, chat .. ": and it starts anew")
		T.clean(w)
	end
end)

both("299 fit: left out of every place that offers a driver, and back in all of them", function()
	local w = T.newWorld()
	local r = T.rider(w, SPY)
	T.settle(w)
	local W, key = r.W, r.W.Key(ANA)
	W.UI.Toggle(true)
	hear(w, r, ANA)
	hear(w, r, BEA, { ver = "2.9.7", price = 9000 })
	W.UI.Show("home")
	w:advance(2.5)
	local function pins()
		w:openMap(r, 1413)
		w:advance(1)
		local n = 0
		for _, f in ipairs(r.frames) do
			if T.S[f].parent == r.mapCanvas and rawget(f, "key") == key and T.H.visible(f) then n = n + 1 end
		end
		r.env.WorldMapFrame:Hide()
		w:advance(0.5)
		return n
	end
	local function offers()
		local found = {}
		local function has(name, list)
			for _, d in ipairs(list or {}) do if d.key == key then found[#found + 1] = name end end
		end
		has("sorted", W.DriversSorted())
		for _, o in ipairs({ "price", "ready", "best" }) do has(o, W.DriverList.Sorted(o)) end
		has("OpenFor", W.DriverList.OpenFor("Ratchet"))
		has("UI.Drivers", W.UI.Drivers())
		has("booking", W.Booking.Plan("Ratchet").drivers)
		if W.UI.Driver(key) then found[#found + 1] = "card" end
		for _, e in ipairs(W.DriverList.PlaceSummary() or {}) do if e.place == "Ratchet" and e.open > 1 then found[#found + 1] = "place count" end end
		for _, d in ipairs(r.env.WuberAPI.Drivers() or {}) do if W.Key(d.name) == key then found[#found + 1] = "api" end end
		w:advance(1)
		local card = W.UI.state.cards[key]
		if card and card:IsVisible() then found[#found + 1] = "on the screen" end
		local _, line = W.BookChatFilter(nil, "CHAT_MSG_SAY", "[Wuber] summons to Ratchet", ANA)
		if tostring(line):find("wuber:book", 1, true) then found[#found + 1] = "chat link" end
		return table.concat(found, ",")
	end
	local before = offers()
	for _, name in ipairs({ "sorted", "price", "ready", "best", "OpenFor", "UI.Drivers", "booking", "card", "place count", "on the screen", "chat link" }) do
		ok(before:find(name, 1, true), "offered before: " .. name .. " in " .. before)
	end
	eq(pins(), 1, "a pin before")
	w:advance(30)
	hear(w, r, ANA)
	w:advance(3)
	eq(offers(), "", "offered nowhere")
	eq(pins(), 0, "no pin")
	hear(w, r, ANA, { ver = "2.9.7" })
	w:advance(3)
	eq(offers(), before, "offered as before")
	eq(pins(), 1, "with the pin")
	T.clean(w)
end)

both("299 fit: heard by whisper every five minutes: left out from the second, also when the row had lapsed in between", function()
	local w, r = rider()
	hear(w, r, ANA, { chat = "WHISPER" })
	w:advance(900)
	eq(r.W.HeardDriver(r.W.Key(ANA)), nil, "the row lapsed")
	hear(w, r, ANA, { chat = "WHISPER" })
	eq(listed(r, ANA), false)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. The guards: an honest driver stays listed
---------------------------------------------------------------------------

both("299 fit guard: one is not enough, however long ago and however often the same one is heard", function()
	local w, r = rider()
	number = number + 1
	local order = number
	eq(many(w, r, ANA, 6, 40, { order = order }), true, "the same message again and again, on the channel")
	eq(many(w, r, ANA, 6, 40, { order = order, chat = "WHISPER" }), true, "and repeated by whisper")
	T.clean(w)
end)

both("299 fit guard: several at one moment are one (a loading screen lets go of many at once)", function()
	local w, r = rider()
	eq(many(w, r, ANA, 8, 1.5), true, "eight in 16 seconds")
	T.clean(w)
end)

test("299 fit guard: one that fits in between, or that leaves a doubt, starts the count anew", function()
	local w, r = rider()
	for _, between in ipairs({ { ver = "2.9.7" }, { held = false }, { ver = "2.9.5-dev" }, { order = false }, { more = { "x" } } }) do
		hear(w, r, ANA)
		w:advance(30)
		hear(w, r, ANA, between)
		w:advance(30)
		hear(w, r, ANA)
		eq(listed(r, ANA), true)
		hear(w, r, ANA, { ver = "2.9.7" })
	end
	T.clean(w)
end)

test("299 fit guard: a version that can't be read, is unknown, new, or a test build's: never left out", function()
	local w, r = rider()
	for _, ver in ipairs({ "2.9.6", "2.9.7", "2.9.8", "2.9.9", "2.9.10", "2.9.15", "2.10.0", "3.0.0", "2.9.5-dev", "2.9.1-dev", "2.9.5-rc1", "2.9.5b", "v2.9.5",
		"2.9.", "2.9", "2", "2.9.5.1", "2.9.55", "2.8.9", "2.7.7", "1.0.0", "2.6.4", "2.5.3", "29.5", "2,9,5", "5 2.9", "2.9.4 2.9.5", " 2.9.5", "2.9.5 ", "9.5", "2.9.1 2",
		"5 2.7.0", ".", "%d", "?" }) do
		eq(many(w, r, ANA, 3, 40, { ver = ver }), true, "version \"" .. ver .. "\"")
	end
	T.clean(w)
end)

test("299 fit guard: field 34 with anything but \"1\", a D with more fields than any known, or without its number: never left out", function()
	local w, r = rider()
	for what, o in pairs({ ["empty"] = { held = "" }, ["0"] = { held = "0" }, ["11"] = { held = "11" }, ["a word"] = { held = "Wuber" }, ["a 35th field"] = { more = { "" } },
		["a 35th field in use"] = { more = { "1" } }, ["no number"] = { order = false }, ["a number of 0"] = { order = 0 }, ["no real number"] = { order = "x7" } }) do
		eq(many(w, r, ANA, 4, 40, o), true, what)
	end
	T.clean(w)
end)

-- Names none: only the empty text is that, only beside a field from 2.6.5 or later, and only when texts were sent whole.
test("299 fit guard: a version that is only strange is not none", function()
	local w, r = rider()
	for _, ver in ipairs({ " ", "  ", "0", "-", "none", "nil", "?", ".", "dev", "-dev", "2.", "2.9.", "1" }) do
		eq(many(w, r, ANA, 3, 40, { none = true, ver = ver }), true, "version \"" .. ver .. "\"")
	end
	T.clean(w)
end)

test("299 fit guard: names none, and nothing in it is from 2.6.5 or later: perhaps a copy older than any known", function()
	local w, r = rider()
	for _, place in ipairs({ "", "0", "x", "1a", "-1", " 1", "1.5" }) do
		eq(many(w, r, ANA, 3, 40, { none = true, place = place }), true, "field 27 \"" .. place .. "\"")
	end
	for _, order in ipairs({ "0", "x7", "-3" }) do
		eq(many(w, r, ANA, 3, 40, { none = true, place = "", order = order }), true, "field 26 \"" .. order .. "\"")
	end
	eq(many(w, r, ANA, 3, 40, { none = true, more = { "", "", "", "", "", "", "", "" } }), true, "35 fields: newer than this version")
	hear(w, r, ANA, { none = true, place = "", order = 71 })
	w:advance(30)
	hear(w, r, ANA, { none = true, place = "", order = 72 })
	eq(listed(r, ANA), false, "with its number alone it is judged")
	T.clean(w)
end)

-- W.Encode shortens every text of a message that is too long, all to the same length: only at 0 letters a version is gone, and
-- then the driver's state is gone too.
test("299 fit guard: a D whose texts were all cut to nothing", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(ANA)
	V.online(w, ANA)
	local f = {} -- (22 numbers of nine digits; no release gets near this)
	for i = 1, 34 do f[i] = i > 30 and i < 34 and "" or 999999999 end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[11], f[27] = "Ratchet", 1413, 500, 500, 5000, "Svc", "open", "2.9.8", 1
	local _, _, got = W.Decode(W.Encode("D", unpack(f, 1, 34)))
	eq(got[1] .. "/" .. got[7] .. "/" .. got[11] .. "/" .. got[26] .. "/" .. got[27], "///999999999/1", "the texts are gone, the numbers are not")
	for _ = 1, 4 do
		w:inject(ANA, "D~1~" .. table.concat(got, "~"), "CHANNEL")
		w:advance(40)
		eq(W.IsHidden(key), false)
	end
	eq(next(W.Mod("Net.Beacons").unfit()), nil, "nothing is held against them")
	T.clean(w)
end)

test("299 fit guard: names none: one that fits in between, or that leaves a doubt, starts the count anew", function()
	local w, r = rider()
	for _, between in ipairs({ { ver = "2.9.7" }, { ver = "2.6.4", held = false }, { ver = "2.9.5-dev" }, { none = true, ver = "?" }, { none = true, place = "" },
		{ none = true, state = "" }, { none = true, more = { "", "", "", "", "", "", "", "1" } } }) do
		hear(w, r, ANA, { none = true })
		w:advance(30)
		hear(w, r, ANA, between)
		w:advance(30)
		hear(w, r, ANA, { none = true })
		eq(listed(r, ANA), true)
		hear(w, r, ANA, { ver = "2.9.7" })
	end
	T.clean(w)
end)

test("299 fit guard: names none and has no number: the same text is a repeat for a minute, on the channel and by whisper", function()
	local w, r = rider()
	for _, chat in ipairs({ "CHANNEL", "WHISPER" }) do
		hear(w, r, ANA, { ver = "2.9.7" })
		for _ = 1, 6 do
			hear(w, r, ANA, { none = true, same = true, chat = chat })
			w:advance(9)
			eq(listed(r, ANA), true)
		end
		w:advance(6)
		hear(w, r, ANA, { none = true, same = true, chat = chat })
		eq(listed(r, ANA), false, "after a minute the driver sent it anew: they stand still")
	end
	T.clean(w)
end)

test("299 fit: one of each kind are two that do not fit", function()
	for _, first in ipairs({ true, false }) do
		local w, r = rider()
		hear(w, r, ANA, { none = first })
		w:advance(30)
		eq(listed(r, ANA), true)
		hear(w, r, ANA, { none = not first })
		eq(listed(r, ANA), false)
		T.clean(w)
	end
end)

test("299 fit guard: no other field is judged: WUBER HOUR beside 2.9.0 was sent by real copies", function()
	local w, r = rider()
	for _, ver in ipairs({ "2.9.0", "2.8.2", "2.7.0", "2.6.4" }) do
		eq(many(w, r, ANA, 4, 40, { ver = ver, held = false, hour = true }), true, ver)
	end
	T.clean(w)
end)

both("299 fit guard: over the community's channel somebody else may have the name: no word against a driver, and one for them", function()
	local w, r = rider()
	local real = r.W.IsCommunityChannel
	local function far(o)
		r.W.IsCommunityChannel = function() return true end
		hear(w, r, ANA, o)
		r.W.IsCommunityChannel = real
	end
	for _ = 1, 5 do
		far()
		eq(listed(r, ANA), true)
		w:advance(40)
	end
	hear(w, r, ANA)
	eq(listed(r, ANA), true, "the first of their own")
	out(w, r, ANA)
	far()
	eq(listed(r, ANA), false, "it does not end it either")
	far({ ver = "2.9.7" })
	eq(listed(r, ANA), true, "but one that fits does")
	T.clean(w)
end)

both("299 fit guard: a sender whose name could be somebody else's too is never judged, so nobody can do this to another", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(ANA)
	for _, name in ipairs({ "Ana Smith-Realm5", "Ana Smith-CAMWOW EU4 Realm 7", "Ana-Smith", "Ana Smith-Jones", "Élodie Müller", "Åsa Öberg", "Ana" }) do
		eq(many(w, r, name, 4, 40), true, name)
		W.drivers[W.Key(name)] = nil
	end
	-- the driver of that name here is listed the whole time, whatever the one from elsewhere sends in between
	for _ = 1, 6 do
		hear(w, r, ANA, { ver = "2.9.7" })
		for _ = 1, 3 do
			hear(w, r, "Ana Smith-Realm5", { chat = "WHISPER" })
			eq(W.IsHidden(key), false)
			w:advance(25)
		end
	end
	T.clean(w)
end)

-- Two drivers of two servers can have one name. What another one sends is not theirs when it does not even take their row.
both("299 fit guard: a D that is no driver for me at all says nothing about the driver of that name here", function()
	for what, theirs in pairs({ ["the other faction"] = { faction = "A" }, ["another server type"] = { letter = "B" }, ["a fare below the lowest"] = { price = 50 } }) do
		local w, r = rider()
		r.W.SetRuleset("EU-PvE")
		theirs.none = kind.none
		for s = 0, 590, 10 do
			if s % 100 == 0 then hear(w, r, ANA, { ver = "2.9.7", chat = "WHISPER" }) end
			if s % 30 == 20 then hear(w, r, ANA, theirs) end
			w:advance(9.5)
			eq(r.W.IsHidden(r.W.Key(ANA)), false, what)
			-- (the very first with such a fare takes the row away until the driver's next own word, rule or no rule)
			if s >= 100 then eq(listed(r, ANA), true, what .. ", listed after " .. s .. " s") end
		end
		eq(next(r.W.Mod("Net.Beacons").unfit()), nil, what)
		T.clean(w)
	end
end)

both("299 fit guard: a ride asked for or under way goes on; the driver is left out once it is cleared", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(ANA)
	hear(w, r, ANA)
	ok(W.RequestRide(key), "asked")
	for _, state in ipairs({ W.ride.state, "accepted", "ingroup", "summoning", "portal", "done" }) do
		W.ride.state = state
		w:advance(5)
		hear(w, r, ANA)
		w:advance(20)
		hear(w, r, ANA)
		w:advance(2)
		eq(W.IsHidden(key), false, state)
		ok(W.drivers[key], state .. ": the row stays")
		eq(W.ride and W.ride.driverKey, key, state .. ": and the ride")
	end
	W.ClearRide()
	w:advance(3)
	eq(listed(r, ANA), false, "cleared")
	ok(W.drivers[key] == nil and W.hiddenDrivers[key], "the row is put aside")
	T.clean(w)
end)

both("299 fit guard: a raincheck they gave me can still be used", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(ANA)
	W.db.rainchecks = { Abcd1234 = { driverKey = key, driver = ANA, service = "Svc", cover = 5000, expires = r.env.time() + 86400, state = "active", at = r.env.time() } }
	eq(W.Raincheck.ForDriver(key), "Abcd1234", "setup")
	eq(many(w, r, ANA, 5, 40), true, "listed while it is open")
	W.db.rainchecks.Abcd1234.state = "used"
	w:advance(2)
	eq(listed(r, ANA), false, "used")
	T.clean(w)
end)

both("299 fit guard: when something in it throws, the driver is listed", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(ANA)
	-- looking for a raincheck fails
	out(w, r, ANA)
	local R = W.Raincheck.ForDriver
	W.Raincheck.ForDriver = function() error("boom") end
	eq(W.IsHidden(key), false)
	w:advance(3)
	eq(listed(r, ANA), true)
	W.Raincheck.ForDriver = R
	w:advance(3)
	eq(listed(r, ANA), false)
	-- reading the message fails half way (no sender to look at): what was held against them is dropped, and the D is read as ever
	local Fit = W.Mod("Net.Beacons")
	local fit, threw = Fit.fit, 0
	Fit.fit = function(k, _, f, c)
		local fine, why = pcall(fit, k, nil, f, c)
		if not fine then threw = threw + 1 error(why, 0) end
	end
	for _ = 1, 3 do
		hear(w, r, ANA)
		eq(listed(r, ANA), true)
		w:advance(30)
	end
	eq(threw, 3, "it threw")
	w.errors, W.lastError = {}, nil
	Fit.fit = nil -- (without it: nobody is judged, and no error either)
	hear(w, r, ANA)
	eq(listed(r, ANA), true)
	T.clean(w)
end)

both("299 fit guard: without a word for 12 minutes nothing is held against a driver whom others name", function()
	local w, r = rider()
	local key = r.W.Key(ANA)
	out(w, r, ANA)
	w:advance(600)
	eq(r.W.IsHidden(key), true, "after 10 minutes")
	w:advance(110)
	eq(r.W.HeardDriver(key), nil, "the row is gone")
	eq(r.W.IsHidden(key), false, "after 12")
	eq(next(r.W.db.hidden or {}), nil)
	T.clean(w)
end)

-- the list is exact: every release from 2.6.5 to 2.9.5, and nothing else that can be found inside its text
test("299 fit guard: judged are the seventeen releases that number their D and have no field 34, each by its whole name", function()
	local w, r = rider()
	local Fit = r.W.Mod("Net.Beacons")
	local n, f = 0, {}
	for i = 1, 34 do f[i] = "" end
	f[7], f[26], f[34] = "open", "71", "1"
	for a = 0, 3 do for b = 0, 12 do for c = 0, 12 do
		local ver = a .. "." .. b .. "." .. c
		Fit.fitReset()
		f[11] = ver
		Fit.fit(r.W.Key(ANA), ANA, f, false) -- (as Net.Inbox calls it; so many at once from one sender would not all be read)
		local judged = next(Fit.unfit()) ~= nil
		local known = ({ ["2.6"] = c == 5, ["2.7"] = c <= 6, ["2.8"] = c <= 2, ["2.9"] = c <= 5 })[a .. "." .. b] or false
		eq(judged, known, ver)
		n = n + (judged and 1 or 0)
	end end end
	eq(n, 17)
	T.clean(w)
end)

test("299 fit guard: a reset of the module forgets who was left out", function()
	local w, r = rider()
	out(w, r, ANA)
	r.W.Mod("Net.Beacons").fitReset()
	eq(next(r.W.Mod("Net.Beacons").unfit()), nil)
	eq(r.W.IsHidden(r.W.Key(ANA)), false)
	hear(w, r, ANA)
	eq(listed(r, ANA), true, "the next one is the first again")
	T.clean(w)
end)

both("299 fit guard: a reload of the rider's window starts with nothing", function()
	local w = T.newWorld()
	local r = T.rider(w, SPY)
	T.settle(w)
	out(w, r, ANA)
	r = w:reload(r)
	w:advance(10)
	hear(w, r, ANA)
	eq(listed(r, ANA), true)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. The usual summon
---------------------------------------------------------------------------

test("299 fit: a usual summon under 20 seconds is read as not sent, everywhere; exactly 20 is believed", function()
	local w = T.newWorld()
	local r = T.rider(w, SPY)
	T.settle(w)
	local W, key = r.W, r.W.Key(ANA)
	local usual = W.Mod("UI.Rider.Cards").usualSummon
	-- what a rider can see or be offered of it: the row, the card's words, the estimate, the place in every order
	local function seen(avg)
		hear(w, r, BEA, { ver = "2.9.7", avg = 45 })
		hear(w, r, ANA, { ver = "2.9.7", avg = avg })
		w:advance(1)
		local view, places = W.UI.Driver(key), {}
		for _, o in ipairs({ "price", "ready", "best" }) do
			for i, d in ipairs(W.DriverList.Sorted(o)) do if d.key == key then places[#places + 1] = o .. i end end
		end
		return tostring(W.drivers[key].avgSummon) .. " " .. tostring(view.avgSummon) .. " " .. tostring(usual(view)) .. " " .. W.UI.SummonWait(view) .. " "
			.. tostring(W.Mod("UI.Rider.Booking").DialInfo({ dest = "Ratchet", price = 5000, queue = 0, avgSummon = view.avgSummon }, 5000)) .. " " .. table.concat(places, " ")
	end
	local none = seen(""):gsub("table: %S+", "info")
	ok(none:find("^nil nil nil 30 "), "none sent: " .. none)
	for _, short in ipairs({ 10, 13, 17, 19 }) do eq((seen(short):gsub("table: %S+", "info")), none, short .. " s") end
	eq(listed(r, ANA), true, "and listed as ever")
	ok(seen(20):find("^20 20 about 20 sec 20 "), "20 s is believed")
	eq(seen(13):sub(1, 3), "nil", "a later one that is too short clears it")
	T.clean(w)
end)

test("299 fit: a driver's own window goes on showing their own usual summon, also when it is under 20 seconds", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, SPY)
	T.settle(w)
	d.W.db.drive.summons = {}
	for i = 1, 5 do d.W.db.drive.summons[i] = { total = 17, cast = 12 } end
	T.goOnline(d)
	w:advance(80)
	eq((d.W.Drive.SummonAvg()), 17, "their own figure")
	local ds = w:messages("D", T.ANITA)
	eq(T.fields(ds[#ds])[23], "17", "sent as before")
	local row = r.W.drivers[r.W.Key(T.ANITA)]
	ok(row, "listed")
	eq(row.avgSummon, nil, "not believed")
	T.clean(w)
end)
