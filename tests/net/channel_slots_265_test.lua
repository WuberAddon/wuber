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
local lastRow = {}
local function seeRows(r, drivers)
	for _, d in ipairs(drivers) do
		local x = r.W.drivers[r.W.Key(d.player.name)]
		if x then
			lastRow[r.player.name .. d.player.name] = ("heard=%s chanAt=%s place=%s via=%s told=%s whisperAt=%s t=%s"):format(
				tostring(x.heard), tostring(x.chanAt), tostring(x.chanPlace), tostring(x.via), tostring(x.told),
				tostring(x.whisperAt), tostring(r.W.Mod("Net.Base").now()))
		end
	end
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
	return "[" .. tostring(lastRow[r.player.name .. d.player.name]) .. " rider on " .. tostring(r.W.CHANNEL)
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

local function channelSends(w, who, from)
	local n, kinds = 0, {}
	for _, e in ipairs(w.addonLog) do
		if e.chatType == "CHANNEL" and e.prefix == "WUBER" and e.from == who and e.at >= (from or 0) then
			n = n + 1
			kinds[(e.text or ""):match("^([^~]*)")] = true
		end
	end
	return n, kinds
end

-- Drivers settled on name 2 (WuberNet dead in this world from the start).
local function onName2(w, drivers)
	w:disableChannel("WuberNet")
	for _, d in ipairs(drivers) do T.goOnline(d) end
	return until_(w, DIES + 200, function()
		for _, d in ipairs(drivers) do
			if not (d.W.CHANNEL == chan(d).Name(2) and d.W.OnNetwork()) then return false end
		end
		return true
	end)
end

-- (failing first: a client joined WuberNet 6 s after login, window or not)
test("channel slots 265: B1 nothing is joined before the window opens or a shift starts; then LIVE and NEXT, hidden", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		knows(r, { d })
		T.settle(w, 120)
		eq((ours(r)), 0, "seed " .. seed .. ": the rider joined nothing at login")
		eq((ours(d)), 0, "seed " .. seed .. ": the driver joined nothing at login")
		local before = #r.player.channels
		T.goOnline(d)
		ok(until_(w, 60, function() return d.W.OnNetwork() and inList(d, chan(d).Name(2)) end) ~= nil,
			"seed " .. seed .. ": the shift started: the driver holds LIVE (WuberNet) and NEXT")
		eq(d.W.CHANNEL, "WuberNet", "seed " .. seed .. ": WuberNet is alive here: it is LIVE")
		r.W.UI.Show("home")
		ok(until_(w, 90, function() return r.W.OnNetwork() and inList(r, chan(r).Name(2)) end) ~= nil,
			"seed " .. seed .. ": the window opened: the rider holds the driver's names")
		for i, ch in ipairs(r.player.channels) do
			if chan(r).isName(ch.name) then ok(i > before, "seed " .. seed .. ": ours after the game's channels") end
		end
		r.W.UI.Toggle(false)
		w:advance(600)
		eq((ours(r)), 2, "seed " .. seed .. ": the window closed: still in until logout")
		ok(not r.W.net.warned and not d.W.net.warned, "nothing said in chat")
		T.clean(w)
	end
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
test("channel slots 265: B3 a rider sends 0 channel messages; a driver's hour on name 2 is at most 6 + 12 + 1, D and X only", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
	local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB), T.rider(w, CAL) }
	T.settle(w, 30)
	ok(onName2(w, { d, d2 }) ~= nil, "both drivers on name 2")
	for _, r in ipairs(riders) do
		knows(r, { d, d2 })
		r.W.UI.Show("home")
		r.W.Ping()
	end
	local t0 = w.time
	w:advance(3600)
	T.goOffline(d)
	w:advance(30)
	for _, r in ipairs(riders) do eq((channelSends(w, r.player.name)), 0, r.player.name .. " sent nothing on a channel") end
	local n, kinds = channelSends(w, ANITA, t0)
	ok(n <= 19, "the driver's hour: " .. n .. " channel messages")
	for k in pairs(kinds) do ok(k == "D" or k == "X", "a driver's channel kind: " .. k) end
	ok(kinds.X, "her X went on the channel")
	for _, r in ipairs(riders) do ok(hears(r, d2), r.player.name .. " lists the open driver") end
	T.clean(w)
end)

-- B10: half the drivers lose LIVE 2 minutes before the other half.
test("channel slots 265: B10 half the drivers move to the next name 2 minutes before the rest: no rider loses any driver", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }),
			T.driver(w, ANA) }
		local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB) }
		T.settle(w, 30)
		ok(onName2(w, drivers) ~= nil, "seed " .. seed .. ": every driver on name 2")
		for _, r in ipairs(riders) do
			knows(r, drivers)
			r.W.UI.Show("home")
		end
		ok(until_(w, 300, function()
			for _, r in ipairs(riders) do for _, d in ipairs(drivers) do if not hears(r, d) then return false end end end
			return true
		end) ~= nil, "seed " .. seed .. ": every rider lists every driver")
		local live = drivers[1].W.CHANNEL
		local first = { [drivers[1]] = true, [drivers[2]] = true }
		w:disableChannel(live, function(c) return first[c] == true end)
		local lost = {}
		local function look()
			for _, r in ipairs(riders) do
				for _, d in ipairs(drivers) do
					if not hears(r, d) then lost[#lost + 1] = r.player.name .. "-" .. d.player.name .. "@" .. w.time .. why(r, d, w) end
				end
				seeRows(r, drivers)
			end
		end
		for _ = 1, 24 do w:advance(5) look() end
		w:disableChannel(live) -- (now for everybody)
		for _ = 1, 120 do w:advance(5) look() end
		eq(#lost, 0, "seed " .. seed .. ": no rider lost a driver (" .. table.concat(lost, " ", 1, math.min(#lost, 6)) .. ")")
		for _, d in ipairs(drivers) do eq(d.W.CHANNEL, chan(d).Name(3), "seed " .. seed .. ": " .. d.player.name .. " moved on") end
		T.clean(w)
	end
end)

-- B11: one false walker moves alone; a second mover brings everyone over.
test("channel slots 265: B11 one driver with a false refusal moves alone; two movers bring every driver over within 10 s", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }),
			T.driver(w, ANA) }
		T.settle(w, 30)
		ok(onName2(w, drivers) ~= nil, "seed " .. seed .. ": every driver on name 2")
		local n2, n3 = chan(drivers[1]).Name(2), chan(drivers[1]).Name(3)
		local kills = chan(drivers[3]).status().kills24 -- (WuberNet's death on arrival is #822's to count or not)
		w:disableChannel(n2, function(c) return c == drivers[1] end) -- (only she is refused)
		ok(until_(w, DIES, function() return drivers[1].W.CHANNEL == n3 and drivers[1].W.OnNetwork() end) ~= nil,
			"seed " .. seed .. ": the false walker moved")
		w:advance(600)
		for i = 2, 4 do eq(drivers[i].W.CHANNEL, n2, "seed " .. seed .. ": " .. drivers[i].player.name .. " did not follow one") end
		w:disableChannel(n2, function(c) return c == drivers[1] or c == drivers[2] end)
		local named = until_(w, DIES + 300, function()
			return (slots(drivers[3]).named()[3] or 0) >= 2 and (slots(drivers[4]).named()[3] or 0) >= 2
		end)
		ok(named ~= nil, "seed " .. seed .. ": the others heard two drivers on the next name")
		local took = until_(w, 30, function()
			return drivers[3].W.CHANNEL == n3 and drivers[4].W.CHANNEL == n3 and drivers[3].W.OnNetwork() and drivers[4].W.OnNetwork()
		end)
		ok(took ~= nil and took <= 10, "seed " .. seed .. ": every driver over within 10 s (" .. tostring(took) .. ")")
		eq(chan(drivers[3]).status().kills24, kills, "seed " .. seed .. ": following is no strike")
		T.clean(w)
	end
end)

-- B13: riders hold what their drivers name.
test("channel slots 265: B13 a rider with a stale saved name is on the drivers' name within one opening; follows three moves", function()
	local w = slotWorld(2)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName2(w, drivers) ~= nil, "the drivers on name 2")
	-- a stale saved name from an older session: WuberNet
	chan(r).state().live = "WuberNet"
	knows(r, drivers)
	r.W.UI.Show("home")
	local n2 = chan(r).Name(2)
	ok(until_(w, 60, function() return r.W.CHANNEL == n2 and r.W.OnNetwork() end) ~= nil, "on the drivers' name")
	for k = 3, 5 do
		-- (each move kills a name that was alive for the drivers: a strike; three in 24 h would pause them (B14), which is
		-- not this test's matter: the strikes are a day old here)
		for _, d in ipairs(drivers) do
			local s = chan(d).state()
			for i, at in ipairs(s.kills) do s.kills[i] = at - 86400 end
		end
		local was = chan(drivers[1]).Name(k - 1)
		w:disableChannel(was)
		local want = chan(r).Name(k)
		ok(until_(w, DIES + 200, function() return r.W.CHANNEL == want and r.W.OnNetwork() end) ~= nil,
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

test("channel slots 265: B13 a lone false walker does not take the rider off the others' name", function()
	local w = slotWorld(3)
	local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }) }
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName2(w, drivers) ~= nil, "the drivers on name 2")
	knows(r, drivers)
	r.W.UI.Show("home")
	local n2 = chan(r).Name(2)
	ok(until_(w, 120, function() return r.W.CHANNEL == n2 end) ~= nil, "on name 2")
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
	for _, k in ipairs({ "passed=", "strikes24=", "paused=no", "sent=", "dropped=", "throttled=", "signs=", "joinfail=" }) do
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
test("channel slots 265: saved per world: the LIVE name proven live and when, the dead names; each faction its own key", function()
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
		eq(s and s.live, c.W.CHANNEL, c.player.name .. ": live is the LIVE name")
		ok(s and type(s.liveAt) == "number" and math.abs(s.liveAt - c.env.time()) <= 300, c.player.name .. ": liveAt is a time() of now")
	end
	local old = dH.W.CHANNEL
	w:disableChannel(old, function(c) return c == dH end)
	ok(until_(w, DIES, function() return dH.W.CHANNEL ~= old and dH.W.OnNetwork() end) ~= nil, "the Horde driver moved on")
	ok(until_(w, 400, function()
		local s = dH.W.db.chanCycle.worlds[chan(dH).world()]
		return s.live == dH.W.CHANNEL
	end) ~= nil, "live is the new name once proven")
	local s = dH.W.db.chanCycle.worlds[chan(dH).world()]
	ok(type(s.dead[old:lower()]) == "number", "the dead name is saved with its time")
	local a = dA.W.db.chanCycle.worlds[chan(dA).world()]
	eq(a.dead[old:lower()], nil, "not dead in the Alliance world")
	T.clean(w)
end)
