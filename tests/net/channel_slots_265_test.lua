-- The channel slots of 2.6.5 (Net.ChannelSlots, on top of Net.Channels' name walk; the network spec of 13 Dec 2026, part
-- B): joined on first use (B1); two slots, LIVE and NEXT, free slots only, never past 18 (B2); only open drivers send, D and
-- X only (B3); everybody listens on LIVE and NEXT, so a move never splits the network (B10); following (B11); riders hold
-- what their drivers name and never test (B13); the netreport counters and the test addon's channel log (B15); the saved
-- live name per world the Helper reads. The fake game's channel limit is set to Forever's 20.
-- Measured game facts these tests assume (EU-PvE, 13 Dec 2026): 20 channels a character; a failed join is silent
-- (GetChannelName stays 0); a killed channel refuses sends with 7; addon messages on a live channel echo at once.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA, CAL, ANA = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL, T.ANA

local DIES = 400 -- s a disabled name may take to be given up (retries 20 + 40 + 80 s, the dead signs, the rejoin)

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

local function ours(c)
	local n = 0
	for _, ch in ipairs(c.player.channels) do if chan(c).isName(ch.name) then n = n + 1 end end
	return n, #c.player.channels
end

local function hears(r, d) return r.W.drivers[r.W.Key(d.player.name)] ~= nil end

-- Why a rider's row of a driver went (for the failure text): the row as last seen and the rider's channel state.
-- Avoid string.format on every 5-second tick for passing rows; keep raw fields for failure text.
local lastRow = {}
local function seeRows(r, drivers)
	for _, d in ipairs(drivers) do
		local x = r.W.drivers[r.W.Key(d.player.name)]
		if x then
			lastRow[r.player.name .. d.player.name] = { x.heard, x.chanAt, x.chanPlace, x.via, x.told, x.whisperAt,
				r.W.Mod("Net.Base").now() }
		end
	end
end
local function fmtRow(v)
	if type(v) ~= "table" then return tostring(v) end
	return ("heard=%s chanAt=%s place=%s via=%s told=%s whisperAt=%s t=%s"):format(
		tostring(v[1]), tostring(v[2]), tostring(v[3]), tostring(v[4]), tostring(v[5]), tostring(v[6]), tostring(v[7]))
end
local function why(r, d, w)
	local lastD, lastX, xs = "-", "-", {}
	if w then
		for _, e in ipairs(w.addonLog) do
			if e.from == d.player.name then
				local k = (e.text or ""):sub(1, 1)
				if k == "D" and e.chatType == "CHANNEL" then lastD = e.at .. "/" .. tostring(e.channel) .. "/" .. tostring(e.result) end
				if k == "X" then xs[#xs + 1] = e.at .. "/" .. e.chatType end
			end
		end
		lastX = table.concat(xs, ",", math.max(1, #xs - 3))
	end
	local B = d.W.Mod("Net.Beacons")
	return "[" .. fmtRow(lastRow[r.player.name .. d.player.name]) .. " rider on " .. tostring(r.W.CHANNEL)
		.. (r.W.OnNetwork() and "" or " (out)") .. "; driver on " .. tostring(d.W.CHANNEL)
		.. (d.W.OnNetwork() and "" or " (out)") .. " open=" .. tostring(B.beaconFor and B.beaconFor(nil) ~= nil)
		.. " lastChanD=" .. lastD .. " X=" .. lastX .. " " .. tostring(d.W.ChannelStatusLine and d.W.ChannelStatusLine()) .. "]"
end

-- A rider's channel state for a failure text: her LIVE, the plan, the names she holds, the named places, the skipped names.
local function riderState(r)
	local st = slots(r).status()
	local plan = {}
	for _, p in ipairs(st.plan or {}) do plan[#plan + 1] = p.role .. "=" .. p.name .. (p.joined and "+" or "-") end
	local named = {}
	for i, n in pairs(slots(r).named()) do named[#named + 1] = i .. "x" .. n end
	table.sort(named)
	local list = {}
	for _, ch in ipairs(r.player.channels) do
		if chan(r).isName(ch.name) then list[#list + 1] = ch.name .. (ch.pending and "?" or "") end
	end
	local signs = {}
	for k, v in pairs((st.stats or {}).signs or {}) do signs[#signs + 1] = k .. ":" .. v end
	return ("{rider CHANNEL=%s on=%s plan=%s named=%s in=%s failed=%s signs=%s}"):format(tostring(r.W.CHANNEL),
		tostring(r.W.OnNetwork()), table.concat(plan, ","), table.concat(named, ","), table.concat(list, ","),
		tostring((st.stats or {}).failed), table.concat(signs, ","))
end

local function knows(r, list)
	local seen = {}
	for _, d in ipairs(list) do
		seen[r.W.Key(d.player.name)] = { name = d.player.name, addr = d.player.name, at = r.env.time() - 10 }
	end
	r.W.db.seenDrivers = seen
end

local function watchJoins(w)
	local log = {}
	local realJoin = w.joinChannel
	function w.joinChannel(self, client, cname)
		if type(cname) == "string" then
			log[#log + 1] = { who = client.player.name, name = cname:lower(), at = self.time }
		end
		return realJoin(self, client, cname)
	end
	return log
end

-- (2.9.9) stops: how many of them went on a stop (Net.ChannelSpread); these are counted apart
local function channelSends(w, who, from)
	local n, kinds, stops = 0, {}, 0
	for _, e in ipairs(w.addonLog) do
		if e.chatType == "CHANNEL" and e.prefix == "WUBER" and e.from == who and e.at >= (from or 0) then
			if (e.channel or ""):lower():find("^wuberstop") then
				stops = stops + 1
				eq((e.text or ""):match("^([^~]*)"), "Q", "nothing but a question on a stop")
			else
				n = n + 1
				kinds[(e.text or ""):match("^([^~]*)")] = true
			end
		end
	end
	return n, kinds, stops
end

-- Drivers settled on name 1 (the faction's first name: WuberNet is no place of the walk any more).
local function onName1(w, drivers)
	for _, d in ipairs(drivers) do T.goOnline(d) end
	return until_(w, DIES + 200, function()
		for _, d in ipairs(drivers) do
			if not (d.W.CHANNEL == chan(d).Name(1) and d.W.OnNetwork()) then return false end
		end
		return true
	end)
end

-- (failing first: a client joined WuberNet 6 s after login, window or not; v2: a rider stayed in two names until logout)
test("channel slots 265: B1 v2 nothing at login; a driver holds LIVE and NEXT, a rider one name, while in use and 2 minutes after", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local joins = watchJoins(w)
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		knows(r, { d })
		T.settle(w, 120)
		eq((ours(r)), 0, "seed " .. seed .. ": the rider joined nothing at login")
		eq((ours(d)), 0, "seed " .. seed .. ": the driver joined nothing at login")
		local before = #r.player.channels
		-- (her one look at WuberNet was taken in an earlier session and heard no 2.6.4 client: the rider's bridge does not
		-- hold it; rider_bridge_265_test)
		chan(r).state().oldLookAt = 1
		r.W.Mod("Net.ChannelSlots").K.FEW = 0 -- (2.9.6: with one driver heard she looks round; v296/first_name_test)
		T.goOnline(d)
		ok(until_(w, 60, function() return d.W.OnNetwork() and inList(d, chan(d).Name(1)) end) ~= nil,
			"seed " .. seed .. ": the shift started: the driver holds LIVE (the first name) and NEXT")
		eq(d.W.CHANNEL, chan(d).Name(1), "seed " .. seed .. ": the first name is LIVE")
		r.W.UI.Show("home")
		ok(until_(w, 90, function() return r.W.OnNetwork() and inList(r, chan(r).Name(1)) end) ~= nil,
			"seed " .. seed .. ": the window opened: the rider holds the driver's name")
		w:advance(30)
		eq((ours(r)), 1, "seed " .. seed .. ": a rider holds one name")
		for i, ch in ipairs(r.player.channels) do
			if chan(r).isName(ch.name) then ok(i > before, "seed " .. seed .. ": ours after the game's channels") end
		end
		-- a reopen inside the 2 minutes costs no join
		r.W.UI.Toggle(false)
		w:advance(60)
		local n0 = 0
		for _, j in ipairs(joins) do if j.who == TESTCHAR then n0 = n0 + 1 end end
		r.W.UI.Show("home")
		w:advance(30)
		local n1 = 0
		for _, j in ipairs(joins) do if j.who == TESTCHAR then n1 = n1 + 1 end end
		eq(n1 - n0, 0, "seed " .. seed .. ": a reopen inside the 2 minutes costs no join")
		-- the window closed: out 2 minutes later
		r.W.UI.Toggle(false)
		w:advance(150)
		eq((ours(r)), 0, "seed " .. seed .. ": the window closed: out of every name 1 minutes later")
		-- the driver closed: out of both 2 minutes later
		T.goOffline(d)
		w:advance(150)
		eq((ours(d)), 0, "seed " .. seed .. ": the driver closed: out of both names 2 minutes later")
		ok(not r.W.net.warned and not d.W.net.warned, "nothing said in chat")
		T.clean(w)
	end
end)

-- (failing first: a walk name joined at login stayed joined)
test("channel slots 265: B1 v2 a walk name left joined by a crash is left at the first screen, nothing said", function()
	local w = slotWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local left = chan(r).Name(3)
	w:joinChannel(r, left)
	local listedNow = false
	for _, ch in ipairs(r.player.channels) do if ch.name:lower() == left:lower() then listedNow = true end end
	ok(listedNow, "the leftover is joined")
	-- (3.0.0: the first screen of a new start; after a /reload the names stay two minutes, tests/net/channel_stuck_300_test.lua)
	r:fire("PLAYER_ENTERING_WORLD", true, false)
	ok(until_(w, 5, function() return not inList(r, left) end) ~= nil, "left within 5 s of the first screen")
	w:advance(60)
	eq((ours(r)), 0, "nothing of ours joined")
	ok(not r.W.net.warned, "nothing said in chat")
	T.clean(w)
end)

test("channel slots 265: B2 16 other channels: LIVE and NEXT; 17: LIVE only; 18: none and no join; never the player's", function()
	for _, case in ipairs({ { others = 16, want = 2 }, { others = 17, want = 1 }, { others = 18, want = 0 } }) do
		local w = slotWorld(2)
		local joins = watchJoins(w)
		local d = T.driver(w, ANITA)
		local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
		local r = T.rider(w, TESTCHAR)
		knows(r, { d })
		T.settle(w, 30)
		for i = 1, case.others - #d.player.channels do w:joinChannel(d, "Mine" .. i) end
		local mine = #d.player.channels
		eq(mine, case.others, case.others .. " other channels")
		T.goOnline(d)
		T.goOnline(d2)
		w:advance(120)
		local n, all = ours(d)
		eq(n, case.want, case.others .. " others: names of ours")
		ok(all <= 18, case.others .. " others: never past 18 (" .. all .. ")")
		eq(all - n, mine, case.others .. " others: none of the player's channels left")
		if case.want > 0 then
			chan(r).state().oldLookAt = 1 -- (her one look at WuberNet was taken before: rider_bridge_265_test)
			r.W.UI.Show("home")
			w:advance(60)
			eq((ours(r)), 1, case.others .. " others at the driver: the rider holds one name")
		end
		if case.want == 0 then
			local tried = 0
			for _, j in ipairs(joins) do if j.who == ANITA and chan(d).isName(j.name) then tried = tried + 1 end end
			eq(tried, 0, "no join of ours at all")
			-- the whisper network still carries her
			r.W.UI.Show("home")
			ok(until_(w, 120, function() return hears(r, d) end) ~= nil, "the rider lists the driver by whisper")
		end
		T.clean(w)
	end
end)

-- (failing first: a rider asked every driver with a Q on the channel; drivers beaconed every minute)
-- (13 Dec 2026, the never-worse grid: a rider who lists nobody sends her cold ask, a Q, at most twice; nothing else)
test("channel slots 265: B3 a rider sends no channel message but her cold ask; a driver's hour on name 1 is at most 6 + 12 + 2, D and X only", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
	local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB), T.rider(w, CAL) }
	T.settle(w, 30)
	ok(onName1(w, { d, d2 }) ~= nil, "both drivers on name 1")
	for _, r in ipairs(riders) do
		knows(r, { d, d2 })
		r.W.UI.Show("home")
		r.W.Ping()
	end
	local t0 = w.time
	w:advance(3600)
	T.goOffline(d)
	w:advance(30)
	for _, r in ipairs(riders) do
		local n, kinds, stops = channelSends(w, r.player.name)
		-- (2.9.9: no ride in an hour with the window open: ten questions on stops in ten minutes)
		ok(stops <= 60, r.player.name .. "'s hour on stops: " .. stops)
		-- (2.9.6: and with fewer than five drivers heard her look rounds', nine an hour on names nobody else is on)
		-- (2.9.17: and one on her own name before the first round, as she knew these drivers and never asked there; without it
		-- they took her for a rider of another name and said their D there too)
		ok(n <= 2 + 9 + 1, r.player.name .. " sent at most her cold ask and her look rounds' on a channel (" .. n .. ")")
		for k in pairs(kinds) do eq(k, "Q", r.player.name .. "'s channel kind") end
	end
	local n, kinds, stops = channelSends(w, ANITA, t0)
	ok(n <= 20, "the driver's hour: " .. n .. " channel messages")
	ok(stops <= 27, "and on her three stops, as nobody rode with her: " .. stops)
	for k in pairs(kinds) do ok(k == "D" or k == "X", "a driver's channel kind: " .. k) end
	ok(kinds.X, "her X went on the channel")
	for _, r in ipairs(riders) do ok(hears(r, d2), r.player.name .. " lists the open driver") end
	T.clean(w)
end)


-- (failing first: an X lost on the channel was never sent again)
test("channel slots 265: B3 v2 an X whose echo is held back goes twice; one that comes back goes once", function()
	for _, lost in ipairs({ false, true }) do
		local w = slotWorld(1)
		local d = T.driver(w, ANITA)
		local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
		T.settle(w, 30)
		ok(onName1(w, { d, d2 }) ~= nil, "both drivers on name 1")
		w:advance(60)
		if lost then w.echoDelay = function(c) return c == d and math.huge or nil end end
		local t0 = w.time
		T.goOffline(d)
		w:advance(60)
		local xs = 0
		for _, e in ipairs(w.addonLog) do
			if e.at >= t0 and e.from == ANITA and e.chatType == "CHANNEL" and (e.text or ""):match("^X") then xs = xs + 1 end
		end
		eq(xs, lost and 2 or 1, (lost and "an X with no echo" or "an X that came back") .. ": channel X sent")
		T.clean(w)
	end
end)

-- B10: half the drivers lose LIVE 2 minutes before the other half. Every driver ends on NEXT, and no rider lists fewer
-- drivers meanwhile than in the same scene with no channel (spec v3's wording, B11: riders follow by what their drivers
-- name, mostly in table answers; a row only a whisper gave lives its whisper life either way). Runs are not paired: the
-- seeds' sums are compared, with one minute of one rider and one driver as the slack.
local function b10(seed, none)
	local w = slotWorld(seed)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }),
		T.driver(w, ANA) }
	local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB) }
	T.settle(w, 30)
	if none then
		for _, c in ipairs({ drivers[1], drivers[2], drivers[3], drivers[4], riders[1], riders[2] }) do
			for i = 1, 18 - #c.player.channels do w:joinChannel(c, "Mine" .. i) end
		end
		for _, d in ipairs(drivers) do T.goOnline(d) end
		w:advance(300)
	else
		ok(onName1(w, drivers) ~= nil, "seed " .. seed .. ": every driver on name 1")
	end
	for _, r in ipairs(riders) do
		knows(r, drivers)
		r.W.UI.Show("home")
	end
	local all = until_(w, 300, function()
		for _, r in ipairs(riders) do for _, d in ipairs(drivers) do if not hears(r, d) then return false end end end
		return true
	end) ~= nil
	if not none then ok(all, "seed " .. seed .. ": every rider lists every driver") end -- (with no channel: only measured)
	local live = drivers[1].W.CHANNEL
	local first = { [drivers[1]] = true, [drivers[2]] = true }
	if not none then w:disableChannel(live, function(c) return first[c] == true end) end
	local lost, why1 = 0, {}
	local function look()
		for _, r in ipairs(riders) do
			for _, d in ipairs(drivers) do
				if not hears(r, d) then
					lost = lost + 1
					if #why1 < 3 then why1[#why1 + 1] = r.player.name .. "-" .. d.player.name .. "@" .. w.time .. why(r, d, w) end
				end
			end
			seeRows(r, drivers)
		end
	end
	for _ = 1, 24 do w:advance(5) look() end
	if not none then w:disableChannel(live) end -- (now for everybody)
	for _ = 1, 120 do w:advance(5) look() end
	if not none then
		for _, d in ipairs(drivers) do eq(d.W.CHANNEL, chan(d).Name(2), "seed " .. seed .. ": " .. d.player.name .. " moved on") end
	end
	T.clean(w)
	return lost, table.concat(why1, " ")
end

-- Split B10 into one test per seed so each shard runs 1 pair (2 worlds) instead of 3 pairs (6 worlds).
for seed = 1, 3 do
	test(("channel slots 265: B10 seed %d: half the drivers move to the next name 1 minutes before the rest: no rider lists fewer than with no channel"):format(seed), function()
		local lost, why1 = b10(seed, false)
		local base = b10(seed, true)
		ok(lost <= base + 4, ("seed %d: riders' missing driver samples with the move %d, with no channel %d (%s)"):format(seed, lost, base, why1))
		print(("    B10 seed %d: missing driver samples, channel with the move %d, no channel %d"):format(seed, lost, base))
	end)
end

-- B11: one false walker moves alone; a second mover brings everyone over.
-- (v2: another driver's word never moves a driver whose LIVE works; v1's jump is gone)
-- B11 v3: another driver's word counts only as a voice: a driver this client lists first-hand as open now, one a
-- driver. (failing first: v2's quiet move took a lone driver on a working LIVE over to two drivers heard on NEXT, and a
-- voice counted 10 minutes whoever had said it)
test("channel slots 265: B11 v3 a lone driver on a quiet working LIVE with two drivers heard on NEXT does not move", function()
	for seed = 1, 2 do
		local w = slotWorld(seed)
		local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }) }
		T.settle(w, 30)
		ok(onName1(w, drivers) ~= nil, "seed " .. seed .. ": every driver on name 1")
		local n2, n3 = chan(drivers[1]).Name(1), chan(drivers[1]).Name(2)
		for _, d in ipairs(drivers) do
			local s = chan(d).state()
			for i, at in ipairs(s.kills) do s.kills[i] = at - 86400 end
		end
		local k1 = #chan(drivers[1]).state().kills
		w:disableChannel(n2, function(c) return c ~= drivers[1] end) -- (the other two lose name 1; hers still works)
		ok(until_(w, DIES, function()
			return drivers[2].W.CHANNEL ~= n2 and drivers[3].W.CHANNEL ~= n2 and drivers[2].W.OnNetwork() and drivers[3].W.OnNetwork()
		end) ~= nil, "seed " .. seed .. ": the other two moved on")
		w:advance(1500)
		eq(drivers[1].W.CHANNEL, n2, "seed " .. seed .. ": she stays on her working LIVE (no move without a sign)")
		eq(chan(drivers[1]).state().dead[n2:lower()], nil, "seed " .. seed .. ": her LIVE is not dead")
		eq(#chan(drivers[1]).state().kills, k1, "seed " .. seed .. ": no strike for her")
		ok(n3 ~= nil, "seed " .. seed .. ": the walk has a name 2")
		T.clean(w)
	end
end)

-- One player logging through four characters, each naming place 400 (rows this client holds for them, open): a voice is
-- one a driver and only while listed open first-hand, so the alts that went count for nothing.
local function fakeVoice(c, key, place, told)
	local now = c.W.Mod("Net.Base").now()
	c.W.drivers[key] = { key = key, name = key, addr = key, state = "open", heard = now, whisperAt = now, told = told }
	slots(c).noteNamed(key, place)
end

test("channel slots 265: B11 v3 one player's four alts naming place 400: no driver moves; their voices go with their rows", function()
	local w = slotWorld(3)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "every driver on name 1")
	knows(r, drivers)
	r.W.UI.Show("home")
	local n2 = chan(r).Name(1)
	ok(until_(w, 120, function() return r.W.CHANNEL == n2 and r.W.OnNetwork() end) ~= nil, "the rider on the drivers' name " .. riderState(r))
	local alts = { "Altone-Realm", "Alttwo-Realm", "Altthree-Realm", "Altfour-Realm" }
	for _, c in ipairs({ drivers[1], r }) do
		for _, k in ipairs(alts) do fakeVoice(c, k, 400) end
	end
	eq((slots(drivers[1]).named())[400], 4, "four voices for place 400 while four alts are listed open")
	-- three of them logged off: a whisper to each bounced (the row goes, and with it the voice)
	for _, c in ipairs({ drivers[1], r }) do
		for i = 1, 3 do c.W.drivers[alts[i]] = nil end
	end
	eq((slots(drivers[1]).named())[400], 1, "one voice left: the alt still online")
	eq(slots(drivers[1]).voicePlace, nil, "v4: there is no place from voices for a driver (fast-forward deleted)")
	-- a told row (hearsay) is no voice either
	fakeVoice(r, "Toldone-Realm", 400, true)
	eq((slots(r).named())[400], 1, "a told row names nothing")
	w:advance(1200)
	for _, d in ipairs(drivers) do eq(d.W.CHANNEL, n2, d.player.name .. " did not move") end
	eq(r.W.CHANNEL, n2, "the rider is on the honest drivers' name " .. riderState(r))
	T.clean(w)
end)

-- B9, B12 v3: a place named by others moves nobody; bad places are read as empty; the table header's place flag names her
-- place whenever her own message came back there, alone or not. (failing first: v2's flag said "0" for a lone driver, so
-- nobody could find the first driver on a new name)
test("channel slots 265: B9 B12 v3 two liars naming place 300 move nobody; bad places are empty; a lone driver's flag is her place", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.OnNetwork() end) ~= nil, "on her first name")
	ok(until_(w, 120, function() return d.W.ChannelPlaceFlag() == "1" end) ~= nil,
		"alone on her first name, her own message came back: the flag is 1 (" .. tostring(d.W.ChannelPlaceFlag()) .. ")")
	local s = slots(d)
	s.noteNamed("Liarone-Realm", 300)
	s.noteNamed("Liartwo-Realm", 300)
	eq(next((s.named())), nil, "two characters nobody lists open are no voices")
	for _, bad in ipairs({ "abc", "0", "-3", "401", "2.5" }) do
		fakeVoice(d, "Bad-" .. bad, 2)
		s.noteNamed("Bad-" .. bad, bad)
	end
	for i in pairs(s.named()) do eq(i, 2, "only real places are named (" .. tostring(i) .. ")") end
	fakeVoice(d, "Liarone-Realm", 300)
	fakeVoice(d, "Liartwo-Realm", 300)
	w:advance(1200)
	eq(d.W.CHANNEL, chan(d).Name(1), "she did not move")
	eq(next(chan(d).state().dead), nil, "nothing written dead")
	eq(s.liveFrom(), 1, "a driver's walk starts at the lowest name (no saved place)")
	T.clean(w)
end)

-- B9 v3: there is no saved place: a driver whose note names a higher place starts on the lowest usable name.
-- (failing first: v2 started her walk at her saved place)
test("channel slots 265: B9 v3 no saved place: after a /reload she is on the lowest usable name, live is only a note", function()
	local w = slotWorld(2)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.OnNetwork() end) ~= nil, "on her first name")
	ok(until_(w, 120, function() return chan(d).state().live == chan(d).Name(1) end) ~= nil, "her note: the first name")
	chan(d).state().live = chan(d).Name(4) -- (a note from an older session: a higher place)
	local d2 = w:reload(d)
	T.settle(w, 10)
	T.goOnline(d2)
	ok(until_(w, 60, function() return d2.W.OnNetwork() end) ~= nil, "on the network after the /reload")
	eq(d2.W.CHANNEL, chan(d2).Name(1), "on the lowest usable name, not her old note")
	local s = chan(d2).state()
	ok(type(s.liveAt) == "number" and math.abs(s.liveAt - d2.env.GetServerTime()) <= 300, "live / liveAt: a server time of now")
	T.clean(w)
end)

-- B13: riders hold what their drivers name.
test("channel slots 265: B13 v3 a rider with a stale saved name is on the drivers' name within one opening; follows three moves once both drivers name them", function()
	local w = slotWorld(2)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "the drivers on name 1")
	-- a stale saved name from an older session: WuberNet
	chan(r).state().live = "WuberNet"
	knows(r, drivers)
	r.W.UI.Show("home")
	local n2 = chan(r).Name(1)
	ok(until_(w, 60, function() return r.W.CHANNEL == n2 and r.W.OnNetwork() end) ~= nil, "on the drivers' name")
	for k = 2, 4 do
		-- (each move kills a name that was alive for the drivers: a strike; three in 24 h would pause them (B14), which is
		-- not this test's matter: the strikes are a day old here)
		for _, d in ipairs(drivers) do
			local s = chan(d).state()
			for i, at in ipairs(s.kills) do s.kills[i] = at - 86400 end
		end
		local was = chan(drivers[1]).Name(k - 1)
		w:disableChannel(was)
		local want = chan(r).Name(k)
		-- (two drivers: the rider moves once the place they name is no longer a tie, i.e. when the other driver's newer
		-- D or answer names it, or her older row has lived its life; spec v3 B11/B13: no bridge from one voice)
		ok(until_(w, DIES + 760, function() return r.W.CHANNEL == want and r.W.OnNetwork() end) ~= nil,
			"the rider followed to " .. want .. " " .. riderState(r) .. why(r, drivers[1], w))
		local got = until_(w, 60, function() seeRows(r, drivers) return hears(r, drivers[1]) and hears(r, drivers[2]) end)
		ok(got ~= nil, "both drivers listed on " .. want .. " " .. why(r, drivers[1], w) .. why(r, drivers[2], w))
	end
	local s = chan(r).state()
	local dead = 0
	for _ in pairs(s.dead) do dead = dead + 1 end
	eq(dead, 0, "the rider wrote no dead name")
	eq(#s.kills, 0, "the rider wrote no strike")
	eq(chan(r).status().paused, false, "no pause for a rider")
	T.clean(w)
end)

-- (2.9.17: before, she waited on the name that refused her, tried it again after a minute, and heard nobody meanwhile)
test("channel slots 265: B13 v2 a rider whom her drivers' name refuses hears them on the next name within seconds; nothing counts after a loading screen", function()
	local w = slotWorld(2)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "the drivers on name 1")
	knows(r, drivers)
	local n2 = chan(r).Name(1)
	w:disableChannel(n2, function(c) return c == r end) -- (refused for her alone, for a while)
	r.W.UI.Show("home")
	ok(until_(w, 10, function() return r.W.OnNetwork() and r.W.CHANNEL == chan(r).Name(2) end) ~= nil, "on the second name within seconds")
	ok(until_(w, 60, function() return hears(r, drivers[1]) and hears(r, drivers[2]) end) ~= nil, "she hears both drivers there")
	w:advance(600)
	eq(r.W.CHANNEL, chan(r).Name(2), "their voices name the refused one: she stays where she hears them")
	-- a failed join just after a loading screen counts for nothing
	local before = slots(r).status().stats.retries
	r:fire("PLAYER_ENTERING_WORLD", false, false)
	slots(r).signGate(n2, "nojoin")
	eq(slots(r).status().stats.retries, before, "a failed join within 30 s of a loading screen waits for nothing")
	eq(next(chan(r).state().dead), nil, "the rider wrote no dead name")
	T.clean(w)
end)

test("channel slots 265: B13 a lone false walker does not take the rider off the others' name", function()
	local w = slotWorld(3)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "the drivers on name 1")
	knows(r, drivers)
	r.W.UI.Show("home")
	local n2 = chan(r).Name(1)
	ok(until_(w, 120, function() return r.W.CHANNEL == n2 end) ~= nil, "on name 1")
	w:disableChannel(n2, function(c) return c == drivers[1] end)
	ok(until_(w, DIES, function() return drivers[1].W.CHANNEL ~= n2 end) ~= nil, "the false walker moved")
	local off = 0
	for _ = 1, 60 do
		w:advance(10)
		if r.W.CHANNEL ~= n2 then off = off + 1 end
		for _, d in ipairs(drivers) do if not hears(r, d) then off = off + 1 end end
	end
	eq(off, 0, "the rider stayed on the others' name and kept every driver")
	T.clean(w)
end)

test("channel slots 265: B15 the netreport counts; the test addon's channel log: off for players, the last 500 lines", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	T.goOnline(d)
	w:advance(60)
	eq(d.W.channelLog, nil, "nothing kept for a player")
	local bug = d.W.UI and d.W.UI.Bug
	local rep = (bug and bug.NetReport and bug.NetReport()) or ""
	ok(not rep:find("channel log", 1, true), "no log in a player's netreport")
	local line = d.W.ChannelWalkLine()
	ok(line:find("place=1", 1, true) ~= nil, "the place of LIVE (" .. line .. ")")
	for _, k in ipairs({ "dead=", "strikes24=", "paused=no", "sent=", "dropped=", "throttled=", "signs=", "joinfail=", "bridges=",
		"xagain=", "riderretries=", "leftovers=" }) do
		ok(line:find(k, 1, true) ~= nil, "counter " .. k)
	end
	ok(not line:lower():find("wuber", 1, true) and not line:find(ANITA, 1, true), "no names in it")
	ok(not bug or rep:find("channel walk:", 1, true) ~= nil, "the line is in the netreport")
	d.W.ChannelLogOn = true
	for i = 1, 600 do d.W.ChannelLog("test", i) end
	eq(#d.W.channelLog, 500, "500 lines kept")
	ok(d.W.channelLog[500]:find("test 600", 1, true) ~= nil, "the newest last")
	rep = (bug and bug.NetReport and bug.NetReport()) or ""
	ok(not bug or rep:find("channel log (500):", 1, true) ~= nil, "the log is in the netreport")
	T.clean(w)
end)

-- The Helper reads WuberDB.chanCycle.worlds after logout: per world "ruleset|H" / "ruleset|A" the LIVE name last proven
-- live (live, liveAt = time()) and the dead names (dead = { [lower name] = time() }).
test("channel slots 265: saved per world: the LIVE name proven live and when, a dead name with its time; each faction its own key", function()
	local w = slotWorld(1)
	local dH = T.driver(w, ANITA)
	local dA = T.driver(w, BEA, { faction = "Alliance" })
	T.settle(w, 30)
	T.goOnline(dH)
	T.goOnline(dA)
	ok(until_(w, 120, function() return dH.W.OnNetwork() and dA.W.OnNetwork() end) ~= nil, "both on their LIVE")
	w:advance(120)
	for _, pair in ipairs({ { dH, "H" }, { dA, "A" } }) do
		local c, f = pair[1], pair[2]
		local world = chan(c).world()
		ok(world:sub(-2) == "|" .. f, "the world key ends in |" .. f .. " (" .. world .. ")")
		local s = c.W.db.chanCycle and c.W.db.chanCycle.worlds and c.W.db.chanCycle.worlds[world]
		ok(type(s) == "table", c.player.name .. ": the world's table is saved")
		eq(s and s.live and s.live:lower(), c.W.CHANNEL:lower(), c.player.name .. ": live is the LIVE name")
		ok(s and type(s.liveAt) == "number" and math.abs(s.liveAt - c.env.time()) <= 300, c.player.name .. ": liveAt is a time() of now")
	end
	local old = dH.W.CHANNEL
	w:disableChannel(old, function(c) return c == dH end)
	ok(until_(w, DIES, function() return dH.W.CHANNEL ~= old and dH.W.OnNetwork() end) ~= nil, "the Horde driver moved on")
	ok(until_(w, 400, function()
		local s = dH.W.db.chanCycle.worlds[chan(dH).world()]
		return s.live ~= nil and s.live:lower() == dH.W.CHANNEL:lower()
	end) ~= nil, "live is the new name once proven")
	local s = dH.W.db.chanCycle.worlds[chan(dH).world()]
	-- (spec v3: a name is dead only when the game refuses her join at the last look; a name that only went quiet for her is
	-- skipped in memory. When it is dead, it is saved with the server time, never true)
	local v = s.dead[old:lower()]
	ok(v == nil or type(v) == "number", "a dead name is saved with its time, never true (" .. tostring(v) .. ")")
	local a = dA.W.db.chanCycle.worlds[chan(dA).world()]
	eq(a.dead[old:lower()], nil, "not dead in the Alliance world")
	T.clean(w)
end)

-- B1 v3: the game brings a crashed session's channels back 2 to 10 s after the first screen: a walk name that appears 8 s
-- after login, while Wuber is not in use, is left within 5 s of appearing. (failing first: v2 looked once, at the first
-- screen)
test("channel slots 265: B1 v3 a walk name the game rejoins 8 s after login is left within 5 s, nothing said", function()
	local w = slotWorld(2)
	local r = T.rider(w, TESTCHAR)
	r:fire("PLAYER_ENTERING_WORLD", true, false)
	w:advance(8)
	local late = chan(r).Name(2)
	w:joinChannel(r, late) -- (the game's own late rejoin)
	ok(until_(w, 1, function() return inList(r, late) end) ~= nil, "the late rejoin took")
	ok(until_(w, 5, function() return not inList(r, late) end) ~= nil, "left within 5 s of appearing")
	w:advance(120)
	eq((ours(r)), 0, "nothing of ours joined")
	ok(not r.W.net.warned, "nothing said in chat")
	T.clean(w)
end)

-- B2/B8 v3: room is COUNTED. A driver's join that did not take with room in her list is a dead sign at once; with no
-- room (18 joined) nothing is tried and nothing is a sign. (failing first: v2 read a failed join as a sign only when
-- another join had taken in the minute before)
test("channel slots 265: B8 v3 a driver's join that does not take with room is a sign at once; no room: no join, no sign", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	T.goOnline(d)
	local n2 = chan(d).Name(2)
	ok(until_(w, 60, function() return d.W.OnNetwork() and inList(d, n2) end) ~= nil, "on LIVE with NEXT joined")
	w:advance(90) -- (past the loading-screen quiet and the last join)
	local before = (slots(d).status().stats.signs or {}).nojoin or 0
	w.joinFails = true
	d.env.LeaveChannelByName(n2) -- (NEXT is gone from her list: the next look joins it again, and the join does not take)
	ok(until_(w, 30, function() return ((slots(d).status().stats.signs or {}).nojoin or 0) > before end) ~= nil,
		"NEXT's failed join with room: a sign (" .. tostring(d.W.ChannelWalkLine()) .. ")")
	w.joinFails = nil
	T.clean(w)
	-- no room
	w = slotWorld(2)
	d = T.driver(w, ANITA)
	T.settle(w, 30)
	for i = 1, 18 - #d.player.channels do w:joinChannel(d, "Mine" .. i) end
	w:advance(2)
	local joins = watchJoins(w)
	T.goOnline(d)
	w:advance(300)
	local mine = 0
	for _, j in ipairs(joins) do if j.who == ANITA and chan(d).isName(j.name) then mine = mine + 1 end end
	eq(mine, 0, "18 joined: no join of ours tried")
	eq((slots(d).status().stats.signs or {}).nojoin, nil, "18 joined: no sign")
	T.clean(w)
end)

-- B12 v3: a driver's voice is gone the second her X is read.
test("channel slots 265: B12 v3 a driver's voice is gone the second her X is read", function()
	local w = slotWorld(1)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "the drivers on name 1")
	knows(r, drivers)
	r.W.UI.Show("home")
	ok(until_(w, 600, function() return (slots(r).named())[1] == 2 end) ~= nil, "two voices name place 1 " .. riderState(r))
	T.goOffline(drivers[1])
	ok(until_(w, 30, function() return not hears(r, drivers[1]) end) ~= nil, "her X read: her row is gone")
	eq((slots(r).named())[1], 1, "and with it her voice")
	T.clean(w)
end)

-- B13 v3: riders hold one name: the place most voices name; the bridge to the next place only with two voices and a fifth
-- of all, 3 minutes at most, once per most-named place. (failing first: v2 held the next name on ONE voice for as long as
-- it was named: one driver one name up kept every rider in two names)
local function riderPlan(r)
	local names = {}
	for _, p in ipairs((slots(r).plan())) do names[#names + 1] = p.name end
	return names
end

test("channel slots 265: B13 v3 25 drivers on place 2 and one on 3: one name; a real move: both for 3 minutes, then 3 alone; two liars: 3 minutes, once", function()
	local w = slotWorld(4)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	r.W.UI.Show("home")
	local n2, n3 = chan(r).Name(2), chan(r).Name(3)
	local keys = {}
	for i = 1, 25 do keys[i] = "Driver" .. i .. "-Realm"; fakeVoice(r, keys[i], 2) end
	fakeVoice(r, "Upone-Realm", 3)
	local plan = riderPlan(r)
	eq(#plan, 1, "one driver one name up: she holds one name")
	eq(plan[1], n2, "the most-named")
	-- a real move: the drivers go over one by one, every 12 s
	local both, alone3 = nil, nil
	for i = 1, 25 do
		fakeVoice(r, keys[i], 3)
		for j = 1, 25 do if j > i then fakeVoice(r, keys[j], 2) end end
		w:advance(12)
		plan = riderPlan(r)
		if #plan == 2 and not both then both = w.time end
		if both and #plan == 1 and plan[1] == n3 and not alone3 then alone3 = w.time end
		if both and w.time - both > 180 then ok(#plan == 1, "never two names past 3 minutes (" .. table.concat(plan, ",") .. ")") end
	end
	ok(both ~= nil, "she held both once a fifth of her drivers named the next place")
	ok(alone3 ~= nil, "and is on 3 alone after")
	-- two liars naming the next place while three honest drivers are on 2: 3 minutes in it, once
	w = slotWorld(5)
	r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	r.W.UI.Show("home")
	n2, n3 = chan(r).Name(2), chan(r).Name(3)
	for i = 1, 3 do fakeVoice(r, "Honest" .. i .. "-Realm", 2) end
	fakeVoice(r, "Liarone-Realm", 3)
	fakeVoice(r, "Liartwo-Realm", 3)
	eq(#riderPlan(r), 2, "two liars on the next place: the bridge")
	-- (2.9.20: a rider on the second name asks on the first one now and then, from the same second seat: ten seconds, no bridge)
	local held, looks, n1 = 0, 0, chan(r).Name(1)
	for _ = 1, 40 do
		w:advance(10)
		for i = 1, 3 do fakeVoice(r, "Honest" .. i .. "-Realm", 2) end
		fakeVoice(r, "Liarone-Realm", 3)
		fakeVoice(r, "Liartwo-Realm", 3)
		plan = riderPlan(r)
		if plan[2] == n1 then looks = looks + 1 elseif #plan == 2 then held = held + 10 end
	end
	ok(held <= 180, "the bridge lasted 3 minutes at most (" .. held .. " s)")
	ok(looks <= 1, "and she asked on the first name once at most (" .. looks .. ")")
	eq(riderPlan(r)[1], n2, "and she is on the honest drivers' name")
	T.clean(w)
end)


-- (failing first, Check C's own finding on #832: the bridge was remembered per most-named place and forgotten whenever that
-- changed, so drivers split evenly between two names gave her a fresh 3 minutes in both at every flip)
test("channel slots 265: B13 v4 drivers split between places 2 and 3 for 15 minutes, voices alternating: two names 180 s in all", function()
	local w = slotWorld(6)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	r.W.UI.Show("home")
	local two, flips, last = 0, 0, nil
	for step = 1, 90 do -- (10 s a step: 15 minutes; the freshest voice changes side every minute)
		local first, second = 2, 3
		if math.floor((step - 1) / 6) % 2 == 1 then first, second = 3, 2 end
		for i = 1, 4 do fakeVoice(r, "Low" .. i .. "-Realm", 2) end
		w:advance(0.1)
		for i = 1, 4 do fakeVoice(r, "High" .. i .. "-Realm", 3) end
		if first == 3 then
			w:advance(0.1)
			for i = 1, 4 do fakeVoice(r, "Low" .. i .. "-Realm", 2) end
		end
		local plan = riderPlan(r)
		if last and plan[1] ~= last then flips = flips + 1 end
		last = plan[1]
		if #plan == 2 then two = two + 10 end
		w:advance(10)
	end
	ok(flips >= 4, "the most-named place flipped (" .. flips .. " flips)")
	ok(two <= 180, "in two names 180 s in all over 15 minutes (" .. two .. " s)")
	T.clean(w)
end)

-- (failing first, the second PC's review of #832: Net.Channels.sign gave a rider's lock to the slots' gate, which says no
-- for every rider, before writing the lock down: the rider's lock wait never saw it)
test("channel slots 265: B8 v4 a lock told through Net.Channels.sign is written down for a rider too", function()
	local w = slotWorld(7)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local C = chan(r)
	local n3 = C.Name(3)
	local t = r.W.Mod("Net.Base").now()
	eq(C.lockedSince(n3, t - 1), false, "no lock yet")
	C.sign(n3, "banned")
	eq(C.lockedSince(n3, t - 1), true, "the ban is written down for her lock wait")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Spec v4 (13 Dec 2026): nobody follows (B11), two slots at most (B2), riders: the freshest voice, the silent name, a
-- locked name waits the ladder (B13).
---------------------------------------------------------------------------

-- A driver this rider lists open, speaking: on a channel name she is in (Mod.heard: the name delivered a message), or by
-- whisper / table (Mod.noteNamed only).
local function speak(r, key, place, onChannel)
	local now = r.W.Mod("Net.Base").now()
	local row = r.W.drivers[key]
	if not row then
		row = { key = key, name = key, addr = key, state = "open" }
		r.W.drivers[key] = row
	end
	row.heard, row.whisperAt, row.state = now, now, "open"
	if onChannel then
		slots(r).heard("D", key, nil, chan(r).Name(place))
	else
		slots(r).noteNamed(key, place)
	end
end

local function riderOn(r, place)
	return r.W.CHANNEL == chan(r).Name(place) and inList(r, chan(r).Name(place))
end

-- (failing first: v3's Mod.voicePlace ran a driver's control on the place two voices named)
test("channel slots 265: B11 v4 four alts and two modified clients naming 400 for an hour: no driver joins anything but LIVE, NEXT and her own control's names", function()
	local w = slotWorld(6)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }) }
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "every driver on name 1")
	local joins = watchJoins(w)
	local liars = { "Altone-Realm", "Alttwo-Realm", "Altthree-Realm", "Altfour-Realm", "Modone-Realm", "Modtwo-Realm" }
	local start = w.time
	for k = 1, 60 do
		for _, d in ipairs(drivers) do
			for _, key in ipairs(liars) do fakeVoice(d, key, 400) end
		end
		if k == 20 then
			for _, d in ipairs(drivers) do
				local s = chan(d).state()
				for i, at in ipairs(s.kills) do s.kills[i] = at - 86400 end
			end
			w:disableChannel(chan(drivers[1]).Name(1), function(c) return c == drivers[1] end) -- (her LIVE fails: her control)
		end
		w:advance(60)
	end
	local allowed = {}
	for i = 1, 4 do allowed[chan(drivers[1]).Name(i):lower()] = true end
	local bad = {}
	for _, j in ipairs(joins) do
		if j.at >= start and chan(drivers[1]).isName(j.name) and not allowed[j.name] then bad[#bad + 1] = j.who .. ">" .. j.name end
	end
	eq(table.concat(bad, ","), "", "no driver joined a name past her own walk's next steps (place 400 never)")
	eq(drivers[1].W.CHANNEL, chan(drivers[1]).Name(2), "the driver whose LIVE failed speaks on NEXT (2), not on 400")
	for i = 2, 3 do eq(drivers[i].W.CHANNEL, chan(drivers[i]).Name(1), drivers[i].player.name .. " stayed on her working LIVE") end
	T.clean(w)
end)

-- (failing first: v3 had no cap on Net.Channels' held names beside LIVE and NEXT)
test("channel slots 265: B2 v4 a driver with 16 other channels in a doubt: never three Wuber names, and her control runs in NEXT's slot", function()
	local w = slotWorld(7)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	for i = 1, 16 - #d.player.channels do w:joinChannel(d, "Other" .. i) end
	local mine = #d.player.channels
	ok(mine == 16, "16 other channels")
	ok(onName1(w, { d }) ~= nil, "on name 1")
	local n2, n3 = chan(d).Name(1), chan(d).Name(2)
	ok(until_(w, 60, function() return inList(d, n3) end) ~= nil, "she holds NEXT (" .. n3 .. ")")
	local s = chan(d).state()
	for i, at in ipairs(s.kills) do s.kills[i] = at - 86400 end
	w:disableChannel(n2)
	local most, others = 0, 99
	for _ = 1, 1200 do
		w:advance(0.5)
		local n, all = ours(d)
		most = math.max(most, n)
		others = math.min(others, all - n)
	end
	ok(most <= 2, "never three Wuber names (most at once: " .. most .. ")")
	eq(others, mine, "her " .. mine .. " channels were never left")
	eq(d.W.CHANNEL, n3, "her control ran and she speaks on 3 " .. why(d, d, w))
	T.clean(w)
end)

-- (failing first: v3's tie went to the lower place, so two drivers who went two names on held her on the old one)
test("channel slots 265: B13 v4 a tie goes to the place of the freshest voice; two drivers who go two names on: she is on theirs within 60 s", function()
	local w = slotWorld(8)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	r.W.UI.Show("home")
	speak(r, "Driverone-Realm", 2, false)
	speak(r, "Drivertwo-Realm", 2, false)
	ok(until_(w, 60, function() return riderOn(r, 2) end) ~= nil, "on name 2 " .. riderState(r))
	w:advance(30)
	speak(r, "Driverone-Realm", 4, false) -- (one has moved two names on: 1 against 1, hers is the freshest)
	eq(riderPlan(r)[1], chan(r).Name(4), "a tie: the freshest voice's place")
	local got = until_(w, 60, function() return riderOn(r, 4) end)
	ok(got ~= nil, "on their name within 60 s (" .. tostring(got) .. ") " .. riderState(r))
	speak(r, "Drivertwo-Realm", 4, false)
	w:advance(120)
	ok(riderOn(r, 4), "and stays " .. riderState(r))
	T.clean(w)
end)

-- (failing first: v3 waited for eleven of the twenty to answer: about 110 s here and minutes in a real world)
test("channel slots 265: B13 v4 a silent name: twenty drivers who go two names on, she is on theirs within 120 s; voices come back when they speak", function()
	local w = slotWorld(9)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	r.W.UI.Show("home")
	local keys = {}
	for i = 1, 20 do keys[i] = "Driver" .. i .. "-Realm"; speak(r, keys[i], 2, false) end
	ok(until_(w, 60, function() return riderOn(r, 2) end) ~= nil, "on name 2 " .. riderState(r))
	for k = 1, 60 do -- (five minutes of their D on name 2: one every 5 s)
		speak(r, keys[(k - 1) % 20 + 1], 2, true)
		w:advance(5)
	end
	-- they all go two names on now; their D names 4 one by one, 10 s apart (tables and whispers), nothing more on 2
	local moveAt, on4 = w.time, nil
	for i = 1, 20 do
		speak(r, keys[i], 4, riderOn(r, 4)) -- (heard on 4 once she is in it)
		for _ = 1, 20 do
			w:advance(0.5)
			if not on4 and riderOn(r, 4) then on4 = w.time - moveAt end
		end
	end
	ok(on4 ~= nil and on4 <= 120, "on their name within 120 s (" .. tostring(on4) .. ") " .. riderState(r))
	ok(slots(r).status().stats.asides > 0, "the silent-name rule set the old voices aside")
	for i = 1, 20 do speak(r, keys[i], 4, true) end -- (their next D on name 4)
	eq((slots(r).named())[4], 20, "every driver who spoke again is a voice again")
	ok(riderOn(r, 4), "and she stays on 4 " .. riderState(r))
	T.clean(w)
end)

-- (failing first: v4's silent-name rule with no way back kept her on the liars' name until their rows ended)
for seed = 1, 3 do
	test(("channel slots 265: B13 v4 seed %d: two liars against twelve honest drivers on a quiet live name for an hour: never off it longer than 90 s"):format(seed), function()
		local w = slotWorld(10 + seed)
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 30)
		r.W.UI.Show("home")
		math.randomseed(seed)
		local honest, nextAt = {}, {}
		for i = 1, 12 do
			honest[i] = "Honest" .. i .. "-Realm"
			speak(r, honest[i], 2, false)
			nextAt[i] = w.time + math.random() * 510
		end
		ok(until_(w, 60, function() return riderOn(r, 2) end) ~= nil, "seed " .. seed .. ": on name 2")
		local offSince, longest, t0 = nil, 0, w.time
		while w.time - t0 < 3600 do
			for i = 1, 12 do
				if w.time >= nextAt[i] then -- (her "still here" by the floor; heard on 2 only while the rider is in it)
					speak(r, honest[i], 2, inList(r, chan(r).Name(2)))
					nextAt[i] = w.time + 480 + math.random() * 60
				end
			end
			if math.floor(w.time) % 60 == 0 then
				speak(r, "Liarone-Realm", 3, false)
				speak(r, "Liartwo-Realm", 3, false)
			end
			w:advance(1)
			if riderOn(r, 2) then
				offSince = nil
			else
				offSince = offSince or w.time
				longest = math.max(longest, w.time - offSince)
			end
		end
		ok(longest <= 90, "seed " .. seed .. ": never off the honest name longer than 90 s (" .. longest .. " s) " .. riderState(r))
		print(("    seed %d: longest time off the honest name %d s, voices set aside %d"):format(seed, longest,
			slots(r).status().stats.asides))
		T.clean(w)
	end)
end

-- (failing first: a rider's join of a passworded name was tried again after 60 s and 10 minutes)
test("channel slots 265: B13 v4 a passworded name her drivers still name: one join, no dialog, no second join for 30 minutes", function()
	local w = slotWorld(12)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName1(w, drivers) ~= nil, "the drivers on name 1")
	local n2 = chan(r).Name(1)
	w.channels[n2:lower()].password = "x" -- (set after the drivers are in: they stay; a join now meets the password)
	knows(r, drivers)
	local joins = watchJoins(w)
	r.W.UI.Show("home")
	local mine = function()
		local n = 0
		for _, j in ipairs(joins) do if j.who == r.player.name and j.name == n2:lower() then n = n + 1 end end
		return n
	end
	ok(until_(w, 120, function() return mine() >= 1 end) ~= nil, "she knocked once " .. riderState(r))
	w:advance(1790)
	eq(mine(), 1, "no second join for 30 minutes")
	ok(slots(r).status().stats.lockWaits >= 1, "the lock's wait was the ladder's")
	eq(r.popups["CHAT_CHANNEL_PASSWORD"], nil, "no password dialog for her drivers' name")
	eq(next(chan(r).state().dead), nil, "a rider writes no dead name")
	T.clean(w)
end)

-- (failing first: v3's NEXT skipped only dead names, so a skipped name was joined again as NEXT at every look)
test("channel slots 265: B2 v4 a driver's NEXT is the walk's next usable name: a skipped name is never joined as NEXT", function()
	local w = slotWorld(13)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	ok(onName1(w, { d }) ~= nil, "on name 1")
	local n3, n4 = chan(d).Name(2), chan(d).Name(3)
	chan(d).lock(n3, "password")
	local joins = watchJoins(w)
	w:advance(600)
	for _, j in ipairs(joins) do
		ok(j.name ~= n3:lower(), "the skipped name 2 was not joined (" .. j.at .. ")")
	end
	local plan = slots(d).plan()
	eq(plan[2] and plan[2].name, n4, "NEXT is 4, the next usable name")
	T.clean(w)
end)

-- An open shift kept across a /reload: the leftover look leaves none of her names.
test("channel slots 265: v4 a /reload in an open shift: the leftover look leaves none of her names", function()
	local w = slotWorld(14)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	ok(onName1(w, { d }) ~= nil, "on name 1")
	local n2 = chan(d).Name(1)
	ok(until_(w, 300, function() return inList(d, n2) and #slots(d).plan() == 2 and inList(d, slots(d).plan()[2].name) end) ~= nil,
		"LIVE and NEXT held " .. why(d, d, w))
	local d2 = w:reload(d)
	local left = 0
	for _ = 1, 120 do
		w:advance(0.5)
		if not inList(d2, n2) then left = left + 1 end
	end
	eq(slots(d2).role(), "driver", "her shift is still open after the /reload")
	eq(slots(d2).status().stats.leftovers, 0, "the leftover look left nothing while her shift is open")
	ok(left <= 20, "her LIVE stayed (out of it " .. (left / 2) .. " s) " .. why(d2, d2, w))
	ok(until_(w, 60, function() return d2.W.CHANNEL == n2 and d2.W.OnNetwork() end) ~= nil, "on name 1 after the /reload")
	T.clean(w)
end)

-- (B2 v4 with room to spare: the cap is the walk's own, not the channel limit's)
test("channel slots 265: B2 v4 a driver with free slots in a doubt and a control: never three Wuber names", function()
	for seed = 1, 3 do
		local w = slotWorld(20 + seed)
		local d = T.driver(w, ANITA)
		T.settle(w, 30)
		ok(onName1(w, { d }) ~= nil, "seed " .. seed .. ": on name 1")
		local n2, n3 = chan(d).Name(1), chan(d).Name(2)
		local s = chan(d).state()
		for i, at in ipairs(s.kills) do s.kills[i] = at - 86400 end
		w:disableChannel(n2)
		local most, seen = 0, nil
		for _ = 1, 1200 do
			w:advance(0.5)
			local n = ours(d)
			if n > most then
				most = n
				if n >= 3 then
					local names = {}
					for _, ch in ipairs(d.player.channels) do
						if chan(d).isName(ch.name) then names[#names + 1] = ch.name .. (ch.pending and "?" or "") end
					end
					seen = ("t=%.1f %s CHANNEL=%s holds=%s"):format(w.time, table.concat(names, ","), tostring(d.W.CHANNEL),
						table.concat(chan(d).holds(), ","))
				end
			end
		end
		ok(most <= 2, "seed " .. seed .. ": never three Wuber names (most at once: " .. most .. ") " .. tostring(seen))
		eq(d.W.CHANNEL, n3, "seed " .. seed .. ": she speaks on 3 " .. why(d, d, w))
		T.clean(w)
	end
end)

-- A rider in her first name, "the old name", who is in use, with the plan the test sets; leaves of that name are counted (and do nothing
-- when stuck, as after a kick: it stays listed).
local function oldNameRider(seed, stuck)
	local w = slotWorld(seed)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local old = chan(r).Name(1)
	local sent, real = {}, w.leaveChannel
	function w.leaveChannel(self, client, cname)
		if type(cname) == "string" and cname:lower() == old:lower() then
			sent[#sent + 1] = self.time			if stuck then return end
		end
		return real(self, client, cname)
	end
	local plan = {}
	slots(r).plan = function() return plan end
	r.env.JoinTemporaryChannel(old)
	r.W.UI.Show("home")
	w:advance(1)
	ok(inList(r, old), "she is in the old name")
	eq(r.W.CHANNEL, old, "it is the name she holds")
	local function move() plan[1] = { name = chan(r).Name(2), role = "live" } end
	return w, r, sent, move
end

test("channel slots 265: a rider with no plan yet keeps her leave tries; she leaves the old name once her drivers move", function()
	local w, r, sent, move = oldNameRider(31)
	w:advance(300)
	eq(#sent, 0, "no plan: nothing is left")
	move()
	ok(until_(w, 30, function() return not inList(r, chan(r).Name(1)) end) ~= nil, "she left the old name (leaves sent: " .. #sent .. ")")
	T.clean(w)
end)

test("channel slots 265: a leave put off by combat does not use up the second try", function()
	local w, r, sent, move = oldNameRider(32, true)
	r.player.combat = true
	move()
	w:advance(200)
	eq(#sent, 0, "nothing left in combat")
	r.player.combat = false
	w:advance(60)
	eq(#sent, 1, "one leave after combat, not the retry on its heels")
	w:advance(120)
	eq(#sent, 2, "the retry, 2 minutes after the leave that went out")
	ok(sent[2] - sent[1] >= 120, "apart: " .. (sent[2] - sent[1]) .. " s")
	T.clean(w)
end)
