-- The Wuber Eats courier beacon (kind E) on the 2.6.5 channel (13 Dec 2026, Fable's sweep and job 5202's follow-up): the
-- send gate let only D, X, H and W through, so a delivering Mage's beacon was dropped on a healthy channel and no rider
-- saw her. Then every other kind that goes on the channel, so that none is held without somebody having decided it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local MAGE, RIDER, ANITA = T.ANA, T.TESTCHAR, T.ANITA
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

test("eats beacon 265: a delivering Mage's beacon reaches a rider on a healthy channel", function()
	local w = slotWorld(2)
	local m = E.mage(w, MAGE)
	local b = T.rider(w, RIDER, { class = "WARRIOR" })
	T.settle(w, 30)
	m.W.UI.Show("home")
	b.W.UI.Show("home")
	ok(until_(w, 60, function() return m.W.OnNetwork() and b.W.OnNetwork() and m.W.CHANNEL == b.W.CHANNEL end) ~= nil,
		"setup: Mage and rider in the same name of ours (" .. tostring(m.W.CHANNEL) .. " / " .. tostring(b.W.CHANNEL) .. ")")
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	eq(m.W.Eats.SetDelivering(true), true, "Delivering: on")
	ok(until_(w, 90, function() return #b.W.Eats.Couriers() == 1 end) ~= nil,
		"the rider's list shows the courier (" .. #T.msgs(w, "E", MAGE, "CHANNEL") .. " E sent on the channel)")
	m.W.Eats.SetDelivering(false)
	ok(until_(w, 30, function() return #b.W.Eats.Couriers() == 0 end) ~= nil, "and drops her when she stops delivering")
	T.clean(w)
end)

-- How many of our channel names the game lists for this client.
local function ourNames(c)
	local _, _, ours = c.W.Mod("Net.ChannelSlots").listed()
	return ours
end

test("eats beacon 265: a delivering Mage with the window closed for 5 minutes still sends her courier beacon", function()
	local w = slotWorld(2)
	local m = E.mage(w, MAGE)
	local b = T.rider(w, RIDER, { class = "WARRIOR" })
	T.settle(w, 30)
	m.W.UI.Show("home")
	b.W.UI.Show("home")
	ok(until_(w, 60, function() return m.W.OnNetwork() and b.W.OnNetwork() and m.W.CHANNEL == b.W.CHANNEL end) ~= nil,
		"setup: Mage and rider in the same name of ours")
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	eq(m.W.Eats.SetDelivering(true), true, "Delivering: on")
	m.W.UI.Toggle(false)
	w:advance(1) -- (the closing animation)
	eq(m.W.UI.IsShown(), false, "setup: the window is closed")
	w:advance(300)
	eq(m.W.Eats.Delivering(), true, "still Delivering")
	ok(m.W.OnNetwork(), "the Mage still holds a name of ours")
	local before = #T.msgs(w, "E", MAGE, "CHANNEL")
	local most = 0
	for _ = 1, 180 do
		w:advance(1)
		most = math.max(most, ourNames(m))
	end
	ok(#T.msgs(w, "E", MAGE, "CHANNEL") >= before + 2, "beacons still go out, one a minute")
	ok(most >= 1 and most <= 2, "one or two Wuber channels, never more (" .. most .. ")")
	eq(#b.W.Eats.Couriers(), 1, "and the rider's list still shows the courier")
	-- the 2-minute tail after Delivering stops, then no name of ours is held
	m.W.Eats.SetDelivering(false)
	w:advance(100)
	ok(ourNames(m) >= 1, "100 s after Delivering stopped the name is still held")
	w:advance(40)
	eq(ourNames(m), 0, "after the 2-minute tail no Wuber channel is held")
	T.clean(w)
end)

-- Every channel kind, and whether the send gate lets it through for a player whose window is open and for an open driver.
-- (D and X are a driver's; Q stays off the channel: a rider's questions go by whisper, her cold ask apart.)
local GATE = {
	D = { rider = false, driver = true },
	X = { rider = false, driver = true },
	Q = { rider = false, driver = false },
	U = { rider = false, driver = false }, -- BALLER shades: a U with no flag stays off; one with its flag goes in the side window (baller_mode_test)
	H = { rider = true, driver = true },
	W = { rider = true, driver = true },
	E = { rider = true, driver = true },
	VG = { rider = false, driver = true }, -- a driver's proof, now and then after her D; a rider's goes by whisper
}

test("eats beacon 265: every channel kind is listed, and none is held that should go", function()
	local w = slotWorld(6)
	local r = T.rider(w, RIDER)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	r.W.UI.Show("home")
	T.goOnline(d)
	ok(until_(w, 60, function() return r.W.OnNetwork() and d.W.OnNetwork() end) ~= nil, "setup: both in a name of ours")
	local kinds = {}
	for kind in pairs(r.W.Mod("Net.Base").CHANNEL_KINDS) do
		kinds[#kinds + 1] = kind
		ok(GATE[kind] ~= nil, "channel kind " .. kind .. " is decided here")
	end
	table.sort(kinds)
	for kind in pairs(GATE) do ok(r.W.Mod("Net.Base").CHANNEL_KINDS[kind], kind .. " is still a channel kind") end
	for _, kind in ipairs(kinds) do
		local g = GATE[kind]
		if g then
			eq(r.W.Mod("Net.ChannelSlots").maySend(kind), g.rider, kind .. " from a rider")
			eq(d.W.Mod("Net.ChannelSlots").maySend(kind), g.driver, kind .. " from an open driver")
		end
	end
	T.clean(w)
end)


-- (the network merge, 14 Dec 2026) A Delivering Mage counts as a rider for the channel plan (her beacon needs a name of
-- ours), but with her window shut she is not looking for a ride: the rider's bridge to WuberNet and the one-slot swap
-- (both for a rider who lists no driver) are not hers. Else a courier with one free slot moved it to WuberNet, where no
-- 2.6.5 rider hears her beacon, and one with two joined WuberNet as a second name.
local function inWuberNet(c)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == "wubernet" and not ch.pending then return true end
	end
	return false
end

for _, room in ipairs({ { label = "two free slots", channels = nil }, { label = "one free slot", channels = 19 } }) do
	test("eats beacon 265: a delivering Mage with her window shut (" .. room.label .. ") never goes to WuberNet", function()
		local w = slotWorld(4)
		local m = E.mage(w, MAGE, { channels = room.channels })
		T.settle(w, 30)
		m.W.Mod("Net.ChannelSlots").noteVersion("Someone-Elsewhere", "Q", {}) -- (a 2.6.4 client heard on her world lately)
		m.W.UI.Show("home")
		ok(until_(w, 60, function() return m.W.OnNetwork() end) ~= nil, "setup: the Mage holds a name of ours")
		m:setBag(5350, 40)
		m.W.Eats.SignUp()
		eq(m.W.Eats.SetDelivering(true), true, "Delivering: on")
		m.W.UI.Toggle(false)
		w:advance(1)
		eq(m.W.UI.IsShown(), false, "setup: the window is closed")
		w:advance(200) -- (her window's 2-minute tail, and a leave)
		local before, everOld = #T.msgs(w, "E", MAGE, "CHANNEL"), false
		for _ = 1, 240 do
			w:advance(1)
			if inWuberNet(m) then everOld = true end
		end
		ok(not everOld, "never in WuberNet with the window shut (" .. room.label .. ")")
		ok(m.W.OnNetwork(), "still in her faction name")
		ok(#T.msgs(w, "E", MAGE, "CHANNEL") >= before + 2, "her beacons still go out")
		T.clean(w)
	end)
end
