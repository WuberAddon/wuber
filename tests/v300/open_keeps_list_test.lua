-- 3.0.0: opening as a driver takes nobody off the driver's own list. What other drivers passed on (Net.RingRider's told rows) used to
-- go at the press of Open; it runs out in its own time now, as it does for a rider.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local PLACES = { "Orgrimmar", "Gadgetzan", "Everlook", "Booty Bay", "Cenarion Hold", "Thunder Bluff" }

-- 18 drivers who are on their channel, and a Warlock with the whole of Wuber who comes online among them with the window open
local function evening()
	local w = T.newWorld({ seed = 3, frameStep = 1 })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit, w.numberEarly = true, true, 20, true
	for i = 1, 18 do
		local c = Swarm.addClient(w, "Dr" .. string.char(96 + i) .. " Test", { light = true, driver = true })
		c.swarmDest = PLACES[i % #PLACES + 1]
		c.W.Char().price = 20000 + i * 100
		w:advance(1)
		c.W.SetDriving(true)
	end
	w:advance(300)
	local me = Swarm.addClient(w, T.ANITA, { class = "WARLOCK", spot = "Ratchet" })
	me.W.Char().frontDoor = true
	w:advance(10)
	me.W.UI.Toggle(true)
	return w, me
end
local function list(c)
	local out, n, told = {}, 0, 0
	for key, d in pairs(c.W.drivers) do
		if key ~= c.W.myKey then out[key], n, told = d, n + 1, told + (d.told and 1 or 0) end
	end
	return out, n, told
end

test("open keeps the list: whoever opens as a driver still lists everybody they listed before, for the next minute", function()
	local w, me = evening()
	w:advance(6)
	local before, n, told = list(me)
	ok(told >= 3 and n - told >= 3, "setup: some passed on (" .. told .. "), some heard (" .. n - told .. ")")
	T.goOnline(me, { wait = 1 })
	ok(me.W.BeaconFor(nil), "setup: open")
	for i = 1, 60 do
		local now = list(me)
		for key, d in pairs(before) do ok(now[key], ("%s, %s, is gone %d s after Open"):format(key, d.told and "passed on" or "heard", i)) end
		w:advance(1)
	end
	T.clean(w)
end)

test("open keeps the list: a row that only one driver gave goes in its own time; that driver is not blamed for it by somebody who drives", function()
	for _, drives in ipairs({ false, true }) do
		local w = T.newWorld({ seed = 5 })
		local me = w:addClient(T.ANITA, { class = "WARLOCK", spot = "Ratchet" })
		me.W.Char().frontDoor = true
		T.settle(w)
		if drives then T.goOnline(me) end
		local RR, TT = me.W.Mod("Net.RingRider"), me.W.Mod("Net.RingTurn").TT
		local key, t = "bea told", me.W.Now()
		me.W.drivers[key] = RR.inner.buildRow({ key = key, name = "Bea Told", state = "o", price = 15000, age = 5 }, "Orgrimmar", "teller", t)
		RR.L.told[key] = { vouchers = { teller = t }, firsts = {}, tellers = { teller = true }, since = t }
		w:advance(RR.K.ROW_LIFE - 5)
		RR.L.told[key].vouchers.teller = me.W.Now() - 100
		ok(me.W.drivers[key], "listed for " .. RR.K.ROW_LIFE .. " s")
		w:advance(8)
		eq(me.W.drivers[key], nil, "then not any more")
		eq(TT.ban["teller|" .. key] == nil, drives, drives and "who drives asked nobody: no blame" or "a rider's: not taken from that driver again for a while")
		T.clean(w)
	end
end)
