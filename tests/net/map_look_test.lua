-- (3.0.0) The map look: a player who opens the world map with Wuber's pins on, and whose list is empty or old, looks for drivers once,
-- with far fewer questions than an opened Wuber window; and all the times when nothing may be sent. Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local TESTCHAR = T.TESTCHAR

-- a rider whose window stays shut, long after the login round; o.driver: an open driver for Ratchet is there
local function world(o)
	o = o or {}
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true -- (as in the game)
	local d
	if o.driver ~= false then
		d = T.driver(w, "Bella Lock", { netOnly = true })
		T.settle(w)
		T.goOnline(d)
	end
	local r = T.rider(w, TESTCHAR)
	w:advance(200) -- (the login's own round is over)
	r.map = r.env.WorldMapFrame
	return w, r, d
end
local function sent(w, from) -- the questions of the rider since `from`
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == TESTCHAR and e.at >= from and e.text:sub(1, 2) == "Q~" then n = n + 1 end
	end
	return n
end
local function pins(r)
	local n = 0
	for _ in pairs(r.W.drivers) do n = n + 1 end
	return n
end

test("map look: opening the map alone finds the drivers within seconds", function()
	local w, r = world()
	r.W.drivers = {}
	local t = w.time
	r.map:Show()
	w:advance(10)
	eq(pins(r), 1, "a driver for the pins, 10 s after the map opened")
	ok(sent(w, t) > 0, "asked for")
	T.clean(w)
end)

-- what the rider sent since `from`: Qs, and whether they are in one of Wuber's channels
local function inChannel(r)
	for _, e in ipairs(r.player.channels) do if e.name:lower():find("^wuber") then return true end end
	return false
end
-- opens the map for `secs`, with an empty list, and gives back the questions sent
local function look(w, r, secs)
	r.W.drivers = {}
	local t = w.time
	r.map:Show()
	w:advance(secs)
	return sent(w, t)
end

test("map look: a map open for under a second sends nothing, however often", function()
	local w, r = world()
	local t = w.time
	for _ = 1, 20 do
		look(w, r, 0.8)
		r.map:Hide()
		w:advance(1.7)
	end
	eq(sent(w, t), 0, "no question")
	ok(not inChannel(r), "no channel joined")
	T.clean(w)
end)

test("map look: nothing with the pins off, in a fight, in a dungeon or battleground, on a ride, or for an open driver", function()
	local function none(what, set)
		local w, r = world()
		set(r, w)
		eq(look(w, r, 20), 0, what .. ": no question")
		ok(not inChannel(r), what .. ": no channel joined")
		T.clean(w)
	end
	none("pins off", function(r) r.W.db.mapPins = false end)
	none("fight", function(r) r.player.combat = true end)
	none("dungeon", function(r) r.player.instance = "party" end)
	none("battleground", function(r) r.player.instance = "pvp" end)
	none("ride", function(r, w)
		r.W.ride = { id = "x1", driver = "Bella Lock", addr = "Bella Lock", driverKey = r.W.Key("Bella Lock"), dest = "Ratchet", price = 1, state = "summoning", startedAt = w.time }
	end)
	local w, _, d = world()
	d.W.drivers = {}
	local M = d.W.Mod("Net.Discovery")
	d.env.WorldMapFrame:Show()
	w:advance(5)
	eq(M.mapLooks(), false, "an open driver's map does not look")
	T.clean(w)
end)

test("map look: a fight that ends while the map is open lets the look begin", function()
	local w, r = world()
	r.player.combat = true
	eq(look(w, r, 10), 0, "nothing in the fight")
	r.player.combat = false
	w:advance(10)
	eq(pins(r), 1, "the driver is there after it")
	T.clean(w)
end)

test("map look: a fresh list asks nothing, and closing and opening looks once in 60 s", function()
	local w, r = world()
	look(w, r, 10)
	eq(pins(r), 1, "found")
	local D = r.W.Mod("Net.Discovery")
	local at = D.mapLookAt()
	for _ = 1, 4 do
		r.map:Hide()
		w:advance(2)
		r.W.drivers = {} -- (even with nothing listed)
		r.map:Show()
		w:advance(8)
	end
	eq(D.mapLookAt(), at, "no second look in 60 s")
	r.map:Hide()
	for _ = 1, 100 do if pins(r) > 0 and w.time - at > 62 then break end w:advance(1) end
	eq(pins(r), 1, "heard on the channel, the name is still held")
	local t = w.time
	r.map:Show()
	w:advance(3)
	eq(D.mapLookAt(), at, "a list with drivers starts none")
	eq(sent(w, t), 0, "and asks nothing")
	r.map:Hide()
	r.W.drivers = {}
	w:advance(60)
	r.W.drivers = {}
	r.map:Show()
	w:advance(5)
	ok(D.mapLookAt() > at, "an empty list after that looks again")
	T.clean(w)
end)

test("map look: map then window, and window then map, ask a driver once", function()
	for _, first in ipairs({ "map", "window" }) do
		local w, r = world()
		r.W.drivers = {}
		local t = w.time
		if first == "map" then r.map:Show() else r.W.UI.Show() end
		w:advance(12)
		local n = sent(w, t)
		ok(n > 0, first .. ": it asks")
		if first == "map" then r.map:Hide() r.W.UI.Show() else r.W.UI.Toggle() r.map:Show() end
		w:advance(15)
		local to = {}
		for _, e in ipairs(w.addonLog) do
			if e.from == TESTCHAR and e.at >= t and e.text:sub(1, 2) == "Q~" and e.target == "Bella Lock" then to[#to + 1] = e.at end
		end
		ok(#to <= 1 and sent(w, t) <= n + 1, first .. " first: the driver is asked once, the channel once more at most: " .. #to .. ", " .. sent(w, t) .. " of " .. n)
		eq(pins(r), 1, first .. " first: the driver is listed")
		T.clean(w)
	end
end)

test("map look: the pins stay while the map stays open, for a few messages, and the name goes after it", function()
	local w, r = world()
	look(w, r, 30)
	eq(pins(r), 1, "found")
	local t, gaps = w.time, 0
	for _ = 1, 60 do
		w:advance(10)
		if pins(r) == 0 then gaps = gaps + 1 end
	end
	eq(gaps, 0, "the pin never goes in ten minutes")
	local n = sent(w, t)
	ok(n <= 12, "about one question in 110 s, and the small round every 300 s: " .. n)
	ok(inChannel(r), "the name is held while the map is open")
	r.map:Hide()
	w:advance(150)
	ok(not inChannel(r), "and given up after it closed")
	T.clean(w)
end)

test("map look: without the map's files nothing looks and nothing breaks", function()
	local w, r = world()
	local M = r.W.Map
	for _, v in ipairs({ false, {}, { OpenFor = function() error("no") end }, { OpenFor = function() return "x" end } }) do
		r.W.Map = v or nil
		eq(look(w, r, 15), 0, "no question")
		r.map:Hide()
	end
	r.W.Map = M
	T.clean(w)
end)

test("map look: OpenMap's map counts as well", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true
	local d = T.driver(w, "Bella Lock", { netOnly = true })
	T.settle(w)
	T.goOnline(d)
	local r = T.rider(w, TESTCHAR, { openMap = { stitched = true } })
	w:advance(200)
	r.W.drivers = {}
	w:openMap(r, 1413)
	w:advance(10)
	eq(pins(r), 1, "found with OpenMap")
	T.clean(w)
end)

-- another rider's question on the name r is in
local function other(w, r, i)
	local who = "Other" .. string.char(96 + i) .. " Rider"
	w:addBot(who)
	w:inject(who, ("Q~1~~~~~~~3.0.0~a%02db"):format(i), "CHANNEL", nil, nil, r.W.CHANNEL)
end

test("map look: while other riders are heard asking on the channel the map asks nobody, and asks when they are quiet", function()
	local w, r = world()
	r.W.drivers = {}
	local t = w.time
	r.map:Show()
	w:advance(3)
	for i = 1, 22 do other(w, r, i) w:advance(2) end
	eq(sent(w, t), 0, "listens only")
	w:advance(60)
	ok(sent(w, t) > 0, "then it asks")
	T.clean(w)
end)

test("map look: a rider who asks after the map began to ask stops its further questions", function()
	local w, r = world()
	local D = r.W.Mod("Net.Discovery")
	r.W.drivers = {}
	r.map:Show()
	for _ = 1, 20 do if D.mapLooks() then break end w:advance(0.5) end
	ok(D.mapLooks() and D.mapMay() and not D.mapListens(), "the map asks")
	other(w, r, 1)
	w:advance(1.5)
	ok(D.mapListens() and not D.mapMay() and not D.mapAsks(), "and stops")
	T.clean(w)
end)
