-- Whispers are the floor (2.6.5, the network spec of 13 Dec 2026, A1): the whisper side does not know channels exist. The
-- same evening is played three times: no channel at all (every slot taken by the player's own channels, so Wuber joins
-- none: B2), a live channel, and a channel joined and then dead (sends refused, nothing delivered; the drivers walk and
-- pause). Riders' whisper questions, drivers' whispers and how much of the time the rider lists both drivers stay within
-- the no-channel figures (the seed spread), and the dead channel is never worse than none. Then every name dead and the
-- pause on: riders still find drivers by whisper. Driver whispers are those to the rider (drivers who hear each other on a
-- channel also whisper each other: that is the release's ring work, not the floor). Assumed game behaviour: a dead channel accepts nothing and echoes
-- nothing (measured 13 Dec 2026, EU-PvE); whispers always arrive. The speed-feel rows of the same three states are
-- measured with tools/speed-feel.lua (WUBER_SIM_CHANNEL), not here.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BEA = T.ANITA, T.TESTCHAR, T.BEA

local DIES = 400

local function chan(c) return c.W.Mod("Net.Channels") end
local function hears(r, d) return r.W.drivers[r.W.Key(d.player.name)] ~= nil end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

local function ours(c)
	local n = 0
	for _, ch in ipairs(c.player.channels) do if chan(c).isName(ch.name) then n = n + 1 end end
	return n
end

-- One evening: "none", "live" or "dead". Returns the rider's listed share, the drivers' whispers and the rider's questions
-- over 20 minutes after both drivers opened.
local function evening(seed, state)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR)
	local stamp = r.env.time()
	r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
		[r.W.Key(BEA)] = { name = BEA, addr = BEA, at = stamp - 10 } }
	T.settle(w, 30)
	if state == "none" then
		for _, c in ipairs({ d, d2, r }) do
			for i = 1, 18 - #c.player.channels do w:joinChannel(c, "Mine" .. i) end
		end
	end
	T.goOnline(d)
	T.goOnline(d2)
	if state ~= "none" then
		ok(until_(w, 120, function() return d.W.OnNetwork() and d2.W.OnNetwork() end) ~= nil, state .. " seed " .. seed .. ": the drivers joined")
	end
	r.W.UI.Show("home")
	if state ~= "none" then
		ok(until_(w, 120, function() return r.W.OnNetwork() end) ~= nil, state .. " seed " .. seed .. ": the rider joined their name")
	end
	if state == "dead" then
		for i = 1, 40 do w:disableChannel(chan(r).Name(i)) end -- (joined, and from now on nothing is delivered)
	end
	local t0, shown, samples, s1, s2 = w.time, 0, 0, 0, 0
	for _ = 1, 240 do
		w:advance(5)
		samples = samples + 2
		if hears(r, d) then shown, s1 = shown + 1, s1 + 1 end
		if hears(r, d2) then shown, s2 = shown + 1, s2 + 1 end
	end
	local dW, rQ = 0, 0
	for _, e in ipairs(w.addonLog) do
		if e.at >= t0 and e.chatType == "WHISPER" then
			if (e.from == ANITA or e.from == BEA) and e.target and e.target:find(TESTCHAR, 1, true) then dW = dW + 1 end
			if e.from == TESTCHAR and (e.text or ""):match("^Q") then rQ = rQ + 1 end
		end
	end
	if state == "none" then eq(ours(r) + ours(d), 0, "none seed " .. seed .. ": no channel of ours joined") end
	ok(not r.W.net.warned and not d.W.net.warned, "nothing said in chat")
	T.clean(w)
	return { listed = shown / samples, dW = dW, rQ = rQ, l1 = s1 / 240, l2 = s2 / 240 }
end

local function spread(rows, k)
	local lo, hi = math.huge, -math.huge
	for _, x in ipairs(rows) do lo, hi = math.min(lo, x[k]), math.max(hi, x[k]) end
	return lo, hi
end

local function mean(rows, k)
	local s = 0
	for _, x in ipairs(rows) do s = s + x[k] end
	return s / #rows
end

test("channel floor 265: A1 whispers the same with no channel, a live channel and a dead one; dead never worse than none", function()
	local res = { none = {}, live = {}, dead = {} }
	for seed = 1, 3 do
		for _, state in ipairs({ "none", "live", "dead" }) do res[state][seed] = evening(seed, state) end
	end
	local lines = {}
	for _, state in ipairs({ "none", "live", "dead" }) do
		lines[#lines + 1] = ("%s: listed %.0f%% (%.0f/%.0f), driver whispers %.0f, rider questions %.0f"):format(state,
			mean(res[state], "listed") * 100, mean(res[state], "l1") * 100, mean(res[state], "l2") * 100,
			mean(res[state], "dW"), mean(res[state], "rQ"))
	end
	local tag = table.concat(lines, "; ")
	local lo, hi = spread(res.none, "listed")
	local slack = math.max(0.05, hi - lo)
	for _, state in ipairs({ "live", "dead" }) do
		ok(mean(res[state], "listed") >= mean(res.none, "listed") - slack, state .. ": listed no worse than no channel (" .. tag .. ")")
	end
	-- (A1: in all three states the rider's whisper questions and the drivers' whispers to her are within the no-channel
	-- figures, both ways: a channel neither slows nor skips the whisper side, and a dead one adds no storm)
	local qlo, qhi = spread(res.none, "rQ")
	local wlo, whi = spread(res.none, "dW")
	local qs, ws = math.max(5, qhi - qlo), math.max(5, whi - wlo)
	for _, state in ipairs({ "live", "dead" }) do
		local q, dw = mean(res[state], "rQ"), mean(res[state], "dW")
		ok(q <= qhi + qs and q >= qlo - qs, state .. ": rider questions within the no-channel figures (" .. tag .. ")")
		ok(dw <= whi + ws and dw >= wlo - ws, state .. ": driver whispers to the rider within the no-channel figures (" .. tag .. ")")
	end
	print("    " .. tag)
end)

-- The maintainer's fixed call (13 Dec 2026): Wuber never stops working. Every channel dead and the pause on: the riders
-- still find the drivers by whisper, as well as on an evening with no channel at all.
test("channel floor 265: every name dead and the pause on: riders still list drivers within the no-channel figures", function()
	local worse = {}
	for seed = 1, 3 do
		local w = T.newWorld({ seed = seed })
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		local d = T.driver(w, ANITA)
		local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
		local r = T.rider(w, TESTCHAR)
		local stamp = r.env.time()
		r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
			[r.W.Key(BEA)] = { name = BEA, addr = BEA, at = stamp - 10 } }
		T.settle(w, 30)
		T.goOnline(d)
		T.goOnline(d2)
		r.W.UI.Show("home")
		ok(until_(w, 240, function() return hears(r, d) and hears(r, d2) end) ~= nil, "seed " .. seed .. ": listed")
		-- (every name dies mid-evening: the three the drivers were on were alive for them, three strikes, the pause; B14)
		for _ = 1, 3 do
			local was = d.W.CHANNEL
			w:disableChannel(was)
			until_(w, 4 * DIES, function()
				return chan(d).status().paused or (d.W.CHANNEL ~= was and d.W.OnNetwork() and chan(d).aliveFor(d.W.CHANNEL))
			end)
		end
		for i = 1, 40 do w:disableChannel(chan(r).Name(i)) end
		ok(until_(w, 4 * DIES, function() return chan(d).status().paused and chan(d2).status().paused end) ~= nil,
			"seed " .. seed .. ": the drivers' pause is on")
		local shown, samples = 0, 0
		for _ = 1, 120 do
			w:advance(5)
			samples = samples + 2
			if hears(r, d) then shown = shown + 1 end
			if hears(r, d2) then shown = shown + 1 end
		end
		ok(not d.W.OnNetwork() and not d2.W.OnNetwork(), "seed " .. seed .. ": the drivers are on whispers only")
		T.clean(w)
		local base = evening(seed, "none")
		if shown / samples < base.listed - 0.1 then
			worse[#worse + 1] = ("seed %d: listed %.0f%% / %.0f%%"):format(seed, shown / samples * 100, base.listed * 100)
		end
	end
	eq(#worse, 0, "no figure worse than whispers alone (paused / no channel: " .. table.concat(worse, "; ") .. ")")
end)
