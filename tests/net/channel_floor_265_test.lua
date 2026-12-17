-- Whispers are the floor (2.6.5, the network spec v3 of 13 Dec 2026, A1): the whisper side does not know channels exist.
-- The same evening is played in several ways, seeds 1 to 12 (WUBER_FLOOR_SEEDS=n for fewer), judged on the seed spread (runs
-- are not paired: the channel modules draw random numbers, so one seed's evenings are not the same evening): no channel
-- at all (every slot taken by the player's own channels, so Wuber joins none: B2); a live channel; a channel dead from the
-- first second (every name switched off before anybody joins: joins refused, nothing ever delivered); a channel live for
-- 5 minutes, then dead. Dead from the start against none: the rider's listed share, her whisper questions a minute and the
-- drivers' whispers to her a minute within the no-channel spread, BOTH ways. Live and live-then-dead against none: listed
-- no worse, the rider's questions a minute not above none, beyond the spread. Also measured and printed, not gated (spec
-- A1 v3: "to be explained before this test gates anything"): "none" itself against the 9-tenths bar, and "none" made the
-- other way (free slots, every join failing) against the 20-channels "none". Then every name dead and the pause on:
-- riders still find drivers by whisper. Driver whispers are those to the rider. Assumed game behaviour: a dead channel
-- refuses the join and delivers nothing (measured 13 Dec 2026, EU-PvE); whispers always arrive.
-- Loaded by tests/run.lua with its helper table T. Split in two parts by its natural seam (each judged state plays its own 12
-- "none" evenings, so the tests share no state): this file runs "dead from the start" and the measured "none made two ways";
-- tests/net/channel_floor_265b_test.lua loads this file with half "b" and runs the live, live-then-dead and every-name-dead
-- tests. As one part the four 12-seed tests held one hosted quick-changed chunk past its time limit under the surface guard.
local T, half = ...
half = half or "a"
local B_TESTS = {
	["channel floor 265: A1 v3, seeds 1 to 12: a live channel is never worse than no channel"] = true,
	["channel floor 265: A1 v3, seeds 1 to 12: live for 5 minutes, then dead is never worse than no channel"] = true,
	["channel floor 265: every name dead (an outage or the pause): riders still list drivers within the no-channel figures"] = true,
}
local function test(name, fn)
	if (B_TESTS[name] and "b" or "a") == half then T.test(name, fn) end
end
local eq, ok = T.eq, T.ok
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

-- One evening: "none", "off" (free slots, every join fails), "live", "deadstart" (every name off before anybody joins)
-- or "livedead" (live 5 minutes, then every name off). Returns the rider's listed share (after the first minute), the
-- drivers' whispers to her and her questions, both a minute, over 20 minutes after the rider opened.
local MINUTES = 20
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
			-- (all 20 of the game's slots: with 18 a rider still takes her one name in the last two, by design)
			for i = 1, 20 - #c.player.channels do w:joinChannel(c, "Mine" .. i) end
		end
	elseif state == "off" then
		w.joinFails = true
	elseif state == "deadstart" then
		for i = 1, 40 do w:disableChannel(chan(r).Name(i)) end -- (before anybody joins: refused from the first second)
	end
	T.goOnline(d)
	T.goOnline(d2)
	if state == "live" or state == "livedead" then
		ok(until_(w, 120, function() return d.W.OnNetwork() and d2.W.OnNetwork() end) ~= nil, state .. " seed " .. seed .. ": the drivers joined")
	end
	r.W.UI.Show("home")
	local t0, shown, samples, s1, s2 = w.time, 0, 0, 0, 0
	for k = 1, MINUTES * 12 do
		w:advance(5)
		if state == "livedead" and k == 60 then
			for i = 1, 40 do w:disableChannel(chan(r).Name(i)) end -- (live 5 minutes, then nothing is delivered)
		end
		if k > 12 then -- (after the first minute)
			samples = samples + 2
			if hears(r, d) then shown, s1 = shown + 1, s1 + 1 end
			if hears(r, d2) then shown, s2 = shown + 1, s2 + 1 end
		end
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
	-- (let this evening's clients go: kept to the end of its test, the evenings of one test took over 1 GB and ran
	-- a PC out of memory)
	T.H.release()
	collectgarbage("collect")
	local per = samples / 2
	return { listed = shown / samples, dW = dW / MINUTES, rQ = rQ / MINUTES, l1 = s1 / per, l2 = s2 / per }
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

local SEEDS = tonumber(os.getenv("WUBER_FLOOR_SEEDS")) or 12

-- "none" and the other evenings asked for, SEEDS of each. Returns the results by state, the line that prints them, and
-- band(figure, least slack): the no-channel spread of one figure, widened by itself.
-- One test per judged state: as one test the 60 evenings held a single shard about four times longer than any other (each
-- test plays its own "none" evenings, because the shards are separate processes).
local function play(states)
	local res = {}
	for _, state in ipairs(states) do res[state] = {} end
	for seed = 1, SEEDS do
		for _, state in ipairs(states) do res[state][seed] = evening(seed, state) end
	end
	local lines = {}
	for _, state in ipairs(states) do
		local lo, hi = spread(res[state], "listed")
		lines[#lines + 1] = ("%s: listed %.0f%% (%.0f-%.0f; %.0f/%.0f), driver whispers %.2f/min, rider questions %.2f/min"):format(state,
			mean(res[state], "listed") * 100, lo * 100, hi * 100, mean(res[state], "l1") * 100, mean(res[state], "l2") * 100,
			mean(res[state], "dW"), mean(res[state], "rQ"))
	end
	local tag = table.concat(lines, "; ")
	-- the no-channel spread of each figure (at least a small slack: 5 points listed, 0.1 a minute)
	local function band(k, floor)
		local lo, hi = spread(res.none, k)
		local s = math.max(floor, hi - lo)
		return lo - s, hi + s
	end
	print("    " .. tag)
	return res, tag, band
end

-- (failing first: v2's "dead" evening began live for a minute, and it was checked against "none" one way only)
test("channel floor 265: A1 v3, seeds 1 to 12: dead from the start within the no-channel spread, both ways", function()
	local res, tag, band = play({ "none", "deadstart" })
	local llo, lhi = band("listed", 0.05)
	local qlo, qhi = band("rQ", 0.1)
	local wlo, whi = band("dW", 0.1)
	local dl, dq, dw = mean(res.deadstart, "listed"), mean(res.deadstart, "rQ"), mean(res.deadstart, "dW")
	ok(dl >= llo and dl <= lhi, "dead from the start: listed within the no-channel spread, both ways (" .. tag .. ")")
	ok(dq >= qlo and dq <= qhi, "dead from the start: rider questions a minute within the no-channel spread (" .. tag .. ")")
	ok(dw >= wlo and dw <= whi, "dead from the start: driver whispers a minute within the no-channel spread (" .. tag .. ")")
end)

for _, case in ipairs({ { "live", "a live channel" }, { "livedead", "live for 5 minutes, then dead" } }) do
	local state = case[1]
	test("channel floor 265: A1 v3, seeds 1 to 12: " .. case[2] .. " is never worse than no channel", function()
		local res, tag, band = play({ "none", state })
		local llo = band("listed", 0.05)
		local _, qhi = band("rQ", 0.1)
		ok(mean(res[state], "listed") >= llo, state .. ": listed no worse than no channel (" .. tag .. ")")
		ok(mean(res[state], "rQ") <= qhi, state .. ": rider questions a minute not above no channel (" .. tag .. ")")
	end)
end

-- measured, not gated: none against the 9-tenths bar; none made the other way (free slots, joins failing)
test("channel floor 265: A1 v3, seeds 1 to 12: no channel made two ways, measured", function()
	local res = play({ "none", "off" })
	local noneBar = mean(res.none, "listed") >= 0.9
	print(("    none against the 9-tenths bar: %s; 20 own channels %.0f%% against free slots with failing joins %.0f%%"):format(
		noneBar and "met" or "NOT met (spec A1 v3: to be explained before it gates)", mean(res.none, "listed") * 100,
		mean(res.off, "listed") * 100))
end)

-- The maintainer's fixed call (13 Dec 2026): Wuber never stops working. Every channel dead (an outage or the pause): the riders
-- still find the drivers by whisper, as well as on an evening with no channel at all.
test("channel floor 265: every name dead (an outage or the pause): riders still list drivers within the no-channel figures", function()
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
		-- (spec v3: a name is dead only on a refused join after a control that passed; with every name gone at once no
		-- control passes, so this is an outage, and the pause only when three names died one by one before. Either way she is
		-- on whispers only: #822's B14 A1 test owns the pause itself)
		-- (an outage: her D rests and she sends no D on the channel; the pause: no channel for a day)
		local function off(c) return chan(c).status().paused or (chan(c).resting and chan(c).resting()) or not c.W.OnNetwork() end
		ok(until_(w, 4 * DIES, function() return off(d) and off(d2) end) ~= nil,
			"seed " .. seed .. ": the drivers paused or off the channel")
		local shown, samples = 0, 0
		for _ = 1, 120 do
			w:advance(5)
			samples = samples + 2
			if hears(r, d) then shown = shown + 1 end
			if hears(r, d2) then shown = shown + 1 end
		end
		T.clean(w)
		local base = evening(seed, "none")
		if shown / samples < base.listed - 0.1 then
			worse[#worse + 1] = ("seed %d: listed %.0f%% / %.0f%%"):format(seed, shown / samples * 100, base.listed * 100)
		end
	end
	eq(#worse, 0, "no figure worse than whispers alone (paused / no channel: " .. table.concat(worse, "; ") .. ")")
end)
