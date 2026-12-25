local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

-- WUBER_COLD_SEED: the seed of the channel scenes (default 1); the hosted runs draw other numbers, so sweep 1 to 12 before a push
local SEED = tonumber(os.getenv("WUBER_COLD_SEED") or "") or 1

local function slotWorld(seed)
	local w = T.newWorld({ seed = SEED or seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

test("coldAsk: returns false when disabled, for a driver, or before joining a channel", function()
	local wOff = T.newWorld({ seed = SEED })
	local rOff = T.rider(wOff, TESTCHAR)
	rOff.W.UI.Show("home")
	eq(rOff.W.Mod("Net.ChannelSlots").coldAsk(), false, "false when channelSlots is off")
	T.clean(wOff)

	local w = slotWorld(1)
	local d = T.driver(w, "Anita Lift")
	T.goOnline(d)
	ok(until_(w, 30, function() return d.W.OnNetwork() end) ~= nil, "setup: driver on network")
	eq(d.W.Mod("Net.ChannelSlots").coldAsk(), false, "false for a driver")

	local r = T.rider(w, TESTCHAR)
	eq(r.W.Mod("Net.ChannelSlots").coldAsk(), false, "false for a rider not on the network")
	T.clean(w)
end)

test("coldAsk: sends cold Q when on network with no drivers, respects gap and SendChannel failure", function()
	local w = slotWorld(1)
	local r = T.rider(w, TESTCHAR)
	local CS = r.W.Mod("Net.ChannelSlots")
	CS.K.COLD_LISTEN = 0 -- (2.9.17: she listens a second before she asks; not what this one is about)
	local origSend = r.W.SendChannel
	local sentKinds = {}
	local allowSend = false
	r.W.SendChannel = function(kind, ...)
		if not allowSend then return false end
		sentKinds[#sentKinds + 1] = kind
		return origSend(kind, ...)
	end

	r.W.UI.Show("home")
	ok(until_(w, 30, function() return r.W.OnNetwork() end) ~= nil, "setup: rider on network")
	eq(CS.coldAsk(), false, "returns false when SendChannel fails")

	allowSend = true
	eq(CS.coldAsk(), true, "returns true when on network with UI open and no drivers listed")
	eq(sentKinds[#sentKinds], "Q", "sends a Q beacon on the channel")
	eq(CS.coldAsk(), false, "returns false on immediate repeat within gap")
	T.clean(w)
end)

test("coldAsk: returns false when rider already lists a driver", function()
	local w = slotWorld(1)
	local d = T.driver(w, "Anita Lift")
	T.goOnline(d)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	ok(until_(w, 45, function() return r.W.drivers[r.W.Key(d.player.name)] ~= nil end) ~= nil, "setup: rider lists driver")
	eq(r.W.Mod("Net.ChannelSlots").coldAsk(), false, "returns false when a driver is already listed")
	T.clean(w)
end)
