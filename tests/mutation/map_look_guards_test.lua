-- (3.0.0) Tests from a mutation run over the world map's look for drivers (Net/Discovery.lua): each guards a line that no other test
-- noticed when it was broken, and each line keeps down what one player who opens the map asks of others. Loaded by tests/run.lua with
-- its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a rider whose window stays shut, long after the login round, and nobody else there; o.driver: an open driver is there
local function world(o)
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true -- (as in the game)
	if o and o.driver then
		local d = T.driver(w, "Bella Lock", { netOnly = true })
		T.settle(w)
		T.goOnline(d)
	end
	local r = T.rider(w, T.TESTCHAR)
	w:advance(200)
	r.map = r.env.WorldMapFrame
	return w, r, r.W.Mod("Net.Discovery")
end

-- guards Wuber/Net/Discovery.lua, Mod.mapMay: "if spent then map.left = map.left - 1 end"
test("mutation net: the world map alone asks at most three drivers for their lists, an open window as many as before", function()
	local w, r, D = world()
	r.W.drivers = {}
	r.map:Show()
	w:advance(3)
	ok(D.mapBegun() and D.mapOnly(), "control: the map looks")
	for i = 1, 3 do
		ok(D.mapMay(), "question " .. i)
		D.mapMay(true)
	end
	ok(not D.mapMay(), "no fourth")
	if T.HAVE_UI then
		r.W.UI.Toggle(true)
		w:advance(2)
		ok(D.mapMay(), "the window asks on")
	end
	T.clean(w)
end)

-- guards Wuber/Net/Discovery.lua, mapNoTable: "if map.tries < NETK.MAP_TRIES then"
test("mutation net: a map that stays open where nobody answers asks three times, then once in about two minutes", function()
	local w, r, D = world()
	r.W.drivers = {}
	r.map:Show()
	local rounds, was = 0, false
	for _ = 1, 300 do
		w:advance(1)
		local _, keep = D.mapLooks()
		if keep and not was then rounds = rounds + 1 end
		was = keep
	end
	ok(rounds >= 2, "control: it asks again: " .. rounds)
	ok(rounds <= 7, "in five minutes, never every half minute: " .. rounds)
	T.clean(w)
end)

-- guards Wuber/Net/Discovery.lua, listOld: "fresh < NETK.MAP_FRESH"
test("mutation net: the map looks when two drivers were heard in the last minute, and not when three were", function()
	for _, n in ipairs({ 2, 3 }) do
		local w, r, D = world({ driver = true })
		r.map:Show()
		w:advance(25)
		r.map:Hide()
		local _, row = next(r.W.drivers)
		ok(row, "control: a driver was found")
		w:advance(150)
		ok(r.W.Mod("Net.ChannelSlots").role() == nil, "control: Wuber is not in use")
		local list = {}
		for i = 1, n do
			local d = {}
			for k, v in pairs(row) do d[k] = v end
			d.state, d.heard, d.told = "open", r.env.GetTime(), nil
			list["driver " .. i] = d
		end
		r.W.drivers = list
		r.map:Show()
		w:advance(2)
		eq(D.mapBegun(), n < 3, n .. " drivers heard lately")
		T.clean(w)
	end
end)

-- guards Wuber/Net/Discovery.lua, mapStep: "t - map.lookAt >= (next(W.drivers) == nil and NETK.MAP_LISTEN or NETK.MAP_HEAR)"
test("mutation net: the map listens five seconds before it asks anybody", function()
	local w, r, D = world()
	r.W.drivers = {}
	r.map:Show()
	local began, asks
	for _ = 1, 200 do
		w:advance(0.1)
		if not began and D.mapBegun() then began = w.time end
		if D.mapLooks() then asks = w.time break end
	end
	ok(began and asks, "control: it looks, and it asks")
	ok(asks - began >= 4.8, ("it listened %.1f s"):format(asks - began))
	T.clean(w)
end)
