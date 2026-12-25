-- Fable's final sweep of 2.6.5 (13 Dec 2026), the channel walk's part (Net.Channels): each finding proven here with a
-- test that failed on the code it was read on, named after the player's case. M1: the walk and the slots agree on who
-- is an open driver (the beacon). M4: a failed or changed standby name (NEXT) is no doubt about the name she speaks on.
-- M11: a rider's saved name ages and a silent one falls back to place 1. And a silent name's driver moves well inside a
-- minute (the noecho control no longer waits for the verdict).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok = T.test, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

local function inList(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() and not ch.pending then return true end
	end
	return false
end

local function names(c)
	local out = {}
	for _, ch in ipairs(c.player.channels) do out[#out + 1] = ch.index .. "." .. ch.name .. (ch.pending and "?" or "") .. (ch.deaf and "!" or "") end
	return table.concat(out, " ")
end

-- A name whose joins do nothing at all (no entry, no notice: the game's silent kind), for every client.
local function silentJoins(w, bad)
	local real = w.joinChannel
	function w.joinChannel(self, client, name)
		if type(name) == "string" and name:lower() == bad:lower() then return end
		return real(self, client, name)
	end
end

-- M1: a driver whose beacon comes from another addon (WuberAPI.SetDriver, or Net's own plain driver with the engine
-- locked off: the simulations' light drivers) is an open driver for the slots (the beacon) but was never one for the walk
-- (W.Drive.IsOpen): on a world whose first name is dead she held the dead name for ever and never reached name 2.
test("fable 265 M1: a driver whose addon drives for her on a world whose first name is dead speaks on name 2", function()
	local w = slotWorld(11)
	local d = T.driver(w, ANITA, { netOnly = true })
	T.settle(w, 30)
	w:disableChannel(chan(d).Name(1))
	T.goOnline(d)
	ok(slots(d).tester() == true, "setup: the slots count her as an open driver")
	ok(chan(d).tester() == slots(d).tester(), "the walk and the slots agree that she is an open driver")
	local two = chan(d).Name(2)
	local at = until_(w, 180, function() return d.W.CHANNEL == two and d.W.OnNetwork() and chan(d).aliveFor(two) end)
	ok(at ~= nil, "she speaks on name 2 within 180 s and her own message comes back there (" .. tostring(d.W.CHANNEL)
		.. ": " .. names(d) .. ")")
	T.clean(w)
end)

-- M4: WuberNet works; the standby name (place 2) refuses every join, by the game's notice or silently. v1 read the failed
-- join of NEXT as a doubt about the name she speaks on: her control moved her voice off WuberNet, where the 2.6.4 riders
-- listen (B4). A sign about a name she does not speak on is no doubt: that name is stepped over and NEXT is the one after.
for _, case in ipairs({ { tag = "refused with a notice", silent = false }, { tag = "a join that does nothing", silent = true } }) do
	test("fable 265 M4 (" .. case.tag .. "): a driver whose standby name cannot be joined keeps speaking on the first name", function()
		local w = slotWorld(12)
		local d = T.driver(w, ANITA)
		local one, two = chan(d).Name(1), chan(d).Name(2)
		if case.silent then silentJoins(w, two) else w:disableChannel(two) end
		T.settle(w, 30)
		T.goOnline(d)
		ok(until_(w, 60, function() return d.W.CHANNEL == one and d.W.OnNetwork() end) ~= nil,
			"setup: she speaks on the first name (" .. tostring(d.W.CHANNEL) .. ": " .. names(d) .. ")")
		local moved
		until_(w, 300, function()
			if d.W.CHANNEL ~= one then moved = moved or tostring(d.W.CHANNEL) end
			return false
		end)
		ok(moved == nil, "she never stops speaking on the first name (moved to " .. tostring(moved) .. ": " .. names(d) .. ")")
		ok(chan(d).aliveFor(one), "her own message still comes back on the first name")
		ok(inList(d, chan(d).Name(3)), "she holds name 3 as her standby name (" .. names(d) .. ")")
		T.clean(w)
	end)
end

-- M11: a returning rider's saved name (the last name she heard a driver on) never aged and was never left while silent:
-- her world's drivers had moved back to WuberNet, she sat alone on the old name and listed nobody.
local function savedRider(w, place, age)
	local r = T.rider(w, TESTCHAR)
	local s = chan(r).state()
	s.heardLive, s.heardAt = chan(r).Name(place), chan(r).clock() - age
	return r
end

local function listsDriver(r, d)
	local e = r.W.drivers and r.W.drivers[r.W.Key(d.player.name)]
	return e ~= nil
end

test("fable 265 M11: a rider whose saved name is two days old starts on the first name with her world's drivers", function()
	local w = slotWorld(13)
	local d = T.driver(w, ANITA)
	local r = savedRider(w, 3, 2 * 86400)
	local one = chan(d).Name(1)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.CHANNEL == one and d.W.OnNetwork() end) ~= nil, "setup: the driver is on the first name")
	r.W.UI.Show("home")
	local at = until_(w, 90, function() return r.W.CHANNEL == one and inList(r, one) and listsDriver(r, d) end)
	ok(at ~= nil, "she is on the first name and lists the driver within 90 s (" .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	T.clean(w)
end)

test("fable 265 M11: a rider whose saved name stays silent falls back to the first name within two minutes", function()
	local w = slotWorld(14)
	local d = T.driver(w, ANITA)
	local r = savedRider(w, 3, 3600)
	local one = chan(d).Name(1)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.CHANNEL == one and d.W.OnNetwork() end) ~= nil, "setup: the driver is on the first name")
	r.W.UI.Show("home")
	ok(until_(w, 30, function() return inList(r, chan(r).Name(3)) end) ~= nil, "setup: she first joins her saved name (" .. names(r) .. ")")
	local at = until_(w, 120, function() return r.W.CHANNEL == one and inList(r, one) and listsDriver(r, d) end)
	ok(at ~= nil, "she is on the first name and lists the driver within 120 s (" .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	T.clean(w)
end)

-- M11, place 1: her saved name is place 1 (WuberNet; under faction first, her faction's name), where her walk falls
-- back to anyway. A returning rider who opened Wuber while no driver was online had place 1 set aside after 60 s and was
-- moved onto place 2 for ten minutes, away from where her drivers come online.
test("fable 265 M11 (place 1): a rider whose saved name is place 1 stays there while no driver is online", function()
	local w = slotWorld(16)
	local r = savedRider(w, 1, 3600)
	local one = chan(r).Name(1)
	T.settle(w, 30)
	r.W.UI.Show("home")
	ok(until_(w, 30, function() return inList(r, one) end) ~= nil, "setup: she joins place 1 (" .. names(r) .. ")")
	local moved
	until_(w, 180, function()
		if r.W.CHANNEL ~= one then moved = moved or tostring(r.W.CHANNEL) end
		return false
	end)
	ok(moved == nil, "she stays on place 1 (moved to " .. tostring(moved) .. ": " .. names(r) .. ")")
	ok(slots(r).status().stats.steps == 0, "place 1 is never set aside (" .. tostring(slots(r).status().stats.steps) .. ")")
	T.clean(w)
end)

-- M11, the cold ask: her two cold Qs went on the silent saved name; once moved off it, her cold ask stayed on its
-- 120 s wait and she listed nobody on WuberNet until a driver's periodic beacon came. A new name is a new cold ask.
test("fable 265 M11 (cold ask): a rider moved off her silent saved name asks at once on WuberNet", function()
	local w = slotWorld(14)
	local d = T.driver(w, ANITA)
	local one = chan(d).Name(1) -- (place 1: WuberNet, or under faction first her faction's name)
	local r = savedRider(w, 3, 3600)
	T.settle(w, 30)
	r.W.UI.Show("home")
	ok(until_(w, 30, function() return slots(r).status().stats.coldAsks >= 2 end) ~= nil,
		"setup: her two cold Qs go on her saved name (" .. names(r) .. ")")
	-- (2.9.20: she asks on place 1 from her second seat too, the test below; the driver comes after that question)
	ok(until_(w, 30, function() return r.W.CHANNEL ~= one and not inList(r, one) and slots(r).status().stats.lookAsks >= 1 end) ~= nil,
		"setup: and one on place 1, which she left again (" .. names(r) .. ")")
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.CHANNEL == one and d.W.OnNetwork() end) ~= nil, "setup: the driver is on place 1")
	local before = slots(r).status().stats.coldAsks
	ok(until_(w, 120, function() return r.W.CHANNEL == one and inList(r, one) end) ~= nil,
		"setup: she moves to place 1 (" .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	ok(until_(w, 15, function() return slots(r).status().stats.coldAsks > before end) ~= nil,
		"a cold Q goes on place 1 within 15 s of her move (" .. tostring(slots(r).status().stats.coldAsks) .. ")")
	ok(until_(w, 15, function() return listsDriver(r, d) end) ~= nil, "and she lists the driver")
	T.clean(w)
end)

-- 2.9.20: with room for two she does not wait for her saved name to be called silent: place 1 is asked from her second seat at once.
test("fable 265 M11 (2.9.20, room for two): a rider on a silent saved name lists the driver of place 1 within 15 s", function()
	local w = slotWorld(14)
	local d = T.driver(w, ANITA)
	local one = chan(d).Name(1)
	local r = savedRider(w, 3, 3600)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.CHANNEL == one and d.W.OnNetwork() end) ~= nil, "setup: the driver is on place 1")
	r.W.UI.Show("home")
	local at = until_(w, 60, function() return listsDriver(r, d) end)
	ok(at ~= nil and at <= 15, "she lists the driver (" .. tostring(at) .. " s; " .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	ok(until_(w, 120, function() return r.W.CHANNEL == one and inList(r, one) end) ~= nil, "and she moves to place 1 (" .. names(r) .. ")")
	T.clean(w)
end)

-- (job 5202's separate finding) A driver's name goes silent for her (an owner muted her: her sends are taken, nothing comes
-- back). The noecho sign started a control on NEXT, but she only spoke on another name after the verdict's re-run, about
-- 155 s later: the mute came while the doubt about her first name still ran, and that name and hers took both slots. She now
-- speaks where her message comes back well inside a minute. (The second case, long after her move, is a guard.)
-- (lag: the game's leave is asynchronous, as in WoW: the older doubt's name she gives up is still listed on that frame)
for _, case in ipairs({ { tag = "two minutes after her move", wait = 120 }, { tag = "long after her move", wait = 900 },
	{ tag = "a leave that takes a second", wait = 120, lag = 1 },
	-- (muted 20 s after a send: her echo was checked only once a minute, so the send at the mute went unchecked and she
	-- noticed at her next beacon, about five minutes later; on the hosted runners' numbers "long after" was such a case)
	{ tag = "muted 20 s after a send", wait = 120, sendBefore = 20 } }) do
	test("fable 265 noecho (" .. case.tag .. "): a driver muted on her name speaks where her message comes back within 60 s", function()
		local w = slotWorld(15)
		local d = T.driver(w, ANITA)
		T.settle(w, 30)
		w:disableChannel(chan(d).Name(1))
		T.goOnline(d)
		local two = chan(d).Name(2)
		ok(until_(w, 600, function() return d.W.CHANNEL == two and d.W.OnNetwork() and chan(d).aliveFor(two) end) ~= nil,
			"setup: she speaks on name 2")
		w:advance(case.wait)
		if case.sendBefore then
			d.W.SendBeacon()
			w:advance(case.sendBefore)
		end
		w.leaveLag = case.lag
		d.W.ChannelLogOn = true
		w:muteChannel(two, d, true)
		-- (faction first: her name is governed, so an unchanged D may wait for her "still here"; a price change is a lone
		-- change and goes within seconds, as a real send of hers would)
		d.W.Char().price = (d.W.Char().price or d.W.MIN_PRICE) + 1
		d.W.SendBeacon()
		local away = until_(w, 60, function()
			return d.W.CHANNEL ~= two and d.W.OnNetwork() and chan(d).aliveFor(d.W.CHANNEL)
		end)
		if not away then print(d.W.ChannelLogText()) end
		ok(away ~= nil, "she speaks where her message comes back within 60 s (" .. tostring(away) .. " s; "
			.. tostring(d.W.CHANNEL) .. ": " .. names(d) .. ")")
		T.clean(w)
	end)
end
