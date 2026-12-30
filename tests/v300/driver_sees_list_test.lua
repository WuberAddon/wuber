-- 3.0.0: an open driver with the window shown lists the other drivers as soon as a rider does. Until now whoever drove asked nobody for a
-- table and heard the others one by one: minutes, and longer with every driver more.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local PLACES = { "Orgrimmar", "Undercity", "Thunder Bluff", "Crossroads", "Ratchet", "Booty Bay" }
local N = 70 -- (enough for a second channel: with fewer everybody hears everybody)

local function sell(c, i)
	c.W.SetLocalDriver(function()
		if c.W.Char().drive ~= true then return nil end
		return { dest = PLACES[i % #PLACES + 1], price = 10000 + (i % 7) * 1000, service = c.W.Me(), state = "open", team = 3, seats = 4 }
	end)
end
local function evening(seed, n)
	local w = T.newWorld({ seed = seed, frameStep = 1 })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local ds = {}
	for i = 1, n do
		ds[i] = Swarm.addClient(w, "D" .. string.char(96 + math.ceil(i / 26), 97 + i % 26) .. " Longsurname", { light = true, driver = true })
		sell(ds[i], i)
	end
	w:advance(60)
	for _, d in ipairs(ds) do d.W.SetDriving(true) w:advance(1) end
	w:advance(300)
	return w, ds
end
local function listed(me, ds)
	local n = 0
	for _, d in ipairs(ds) do if me.W.drivers[d.W.Key(d.player.name)] then n = n + 1 end end
	return n
end

test("driver sees the list: an open driver who looks has the others soon and keeps them", function()
	local w, ds = evening(4, N)
	local me = Swarm.addClient(w, "Zoe Newcomer", { light = true, driver = true })
	sell(me, 1)
	w:advance(5)
	Swarm.setWindow(me, true)
	me.W.SetDriving(true)
	w:advance(30)
	ok(me.W.BeaconFor(nil), "setup: open")
	local n = listed(me, ds)
	ok(n >= N * 0.5, n .. " of " .. N .. " after 30 s")
	w:advance(90)
	n = listed(me, ds)
	ok(n >= N * 0.85, n .. " of " .. N .. " after 2 min")
	for _ = 1, 6 do w:advance(30) ok(listed(me, ds) >= N * 0.85, listed(me, ds) .. " still listed") end
	T.clean(w)
end)

test("driver sees the list: with the window closed an open driver asks nobody for a table", function()
	local w = evening(5, 12)
	local me = Swarm.addClient(w, "Zoe Newcomer", { light = true, driver = true })
	sell(me, 1)
	w:advance(5)
	me.W.SetDriving(true)
	w:advance(5)
	eq(me.W.Mod("Net.RingRider").looks(), false, "setup: closed")
	local turns = me.W.Mod("Net.RingTurn").TT
	w:advance(120)
	eq(next(turns.asked), nil, "nobody was asked")
	T.clean(w)
end)
