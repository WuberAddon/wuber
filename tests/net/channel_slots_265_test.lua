-- The channel slot plan of 2.6.5 (Net.ChannelSlots, on top of Net.Channels' name walk; the maintainer's decisions of 13 Dec
-- 2026): per world LIVE (only drivers send there), LEGACY WuberNet (listened to, never sent on), three silent STANDBY names;
-- free slots only, never past 18 joined; every client listens on every Wuber channel it holds (no split brain); an old
-- version's Q on WuberNet is answered by whisper; a driver row of the other faction makes a name SHARED (the walk moves, the
-- breaker does not count it); the test addon's channel log. The fake game's channel limit is set to Forever's 20.
-- Measured game facts these tests assume (evidence of 13 Dec 2026): 20 channels a character; a failed join is silent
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

-- (failing first: before the slot plan a client held one name, WuberNet first, and nothing else)
test("channel slots 265: a free character holds LIVE (past WuberNet), LEGACY WuberNet and three standbys, all hidden", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 60)
		local C = chan(r)
		eq(r.W.CHANNEL, C.Name(2), "seed " .. seed .. ": LIVE is the faction's first own name")
		eq(r.W.OnNetwork(), true, "seed " .. seed .. ": in LIVE")
		ok(inList(r, "WuberNet"), "seed " .. seed .. ": LEGACY WuberNet joined")
		for i = 3, 5 do ok(inList(r, C.Name(i)), "seed " .. seed .. ": standby " .. C.Name(i) .. " joined") end
		ok(not inList(r, C.Name(6)), "seed " .. seed .. ": no fourth standby")
		local n, all = ours(r)
		eq(n, 5, "seed " .. seed .. ": five names of ours")
		ok(all <= 18, "seed " .. seed .. ": never past 18 joined (" .. all .. ")")
		local st = r.W.ChannelSlots()
		eq(#st.plan, 5, "seed " .. seed .. ": the plan has five rows")
		eq(st.plan[1].role, "live", "LIVE first")
		eq(st.plan[2].role, "legacy", "LEGACY second")
		ok(not r.W.net.warned, "nothing said in chat")
		T.clean(w)
	end
end)

test("channel slots 265: fewer free slots drop the standbys from the last, then LEGACY; none: no join at all, whispers list the driver", function()
	for _, case in ipairs({ { free = 3, want = { "live", "legacy", "standby" } }, { free = 1, want = { "live" } },
		{ free = 0, want = {} } }) do
		local w = slotWorld(2)
		local joins = watchJoins(w)
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		-- the player's own channels, joined before Wuber looks (the game's and theirs: 18 - free in all)
		w:advance(4)
		local have = #r.player.channels
		for i = 1, 18 - case.free - have do w:joinChannel(r, "Mine" .. i) end
		local mine = #r.player.channels
		T.settle(w, 60)
		local st = r.W.ChannelSlots()
		local roles = {}
		for _, p in ipairs(st.plan) do roles[#roles + 1] = p.role end
		local n, all = ours(r)
		local free = 18 - (all - n) -- (the game's own channels may come in after the player's: count what is there)
		local full = { "live", "legacy", "standby", "standby", "standby" }
		local want = {}
		for i = 1, math.max(0, math.min(5, free)) do want[i] = full[i] end
		ok(free <= case.free, case.free .. " free asked, " .. free .. " free found")
		eq(table.concat(roles, ","), table.concat(want, ","), free .. " free: the plan")
		eq(n, #want, free .. " free: names of ours joined")
		ok(all <= 18, case.free .. " free: never past 18 (" .. all .. ")")
		eq(mine - (#r.player.channels - n), 0, case.free .. " free: none of the player's channels left")
		if free <= 0 then
			local tried = 0
			for _, j in ipairs(joins) do if j.who == TESTCHAR and chan(r).isName(j.name) then tried = tried + 1 end end
			eq(tried, 0, "no join of ours at all")
			eq(r.W.OnNetwork(), false, "off the channel")
			-- the whisper network still lists the driver
			r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = r.env.time() - 10 } }
			T.goOnline(d)
			r.W.UI.Show("home")
			ok(until_(w, 120, function() return hears(r, d) end) ~= nil, "the rider lists the driver by whisper")
		end
		ok(not r.W.net.warned, "nothing said in chat")
		T.clean(w)
	end
end)

test("channel slots 265: the player joins more channels later: Wuber gives back its standbys, never a channel of the player's", function()
	local w = slotWorld(3)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 60)
	eq((ours(r)), 5, "five of ours")
	local _, all = ours(r)
	for i = 1, 18 - all + 2 do w:joinChannel(r, "Later" .. i) end
	w:advance(40)
	local n, total = ours(r)
	ok(n <= 3, "standbys given back (" .. n .. " of ours)")
	ok(total <= 18 or n == 1, "back to 18 or only LIVE left (" .. total .. ")")
	for i = 1, 18 - all + 2 do ok(inList(r, "Later" .. i), "the player's channel Later" .. i .. " kept") end
	eq(r.W.OnNetwork(), true, "LIVE kept")
	T.clean(w)
end)

test("channel slots 265: LIVE killed mid-evening: drivers fail over to the joined standby with no new join; three in a row trip the breaker", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local joins = watchJoins(w)
		local d = T.driver(w, ANITA)
		local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
		local r = T.rider(w, TESTCHAR)
		local r2 = T.rider(w, BOB)
		T.settle(w, 60)
		T.goOnline(d)
		T.goOnline(d2)
		ok(until_(w, 120, function() return hears(r, d) and hears(r2, d2) end) ~= nil, "seed " .. seed .. ": heard on LIVE")
		local C = chan(d)
		local lost, samples = 0, 0
		for k = 1, 2 do
			local name, nextName = C.Name(k + 1), C.Name(k + 2)
			local at = w.time
			w:disableChannel(name)
			local took = until_(w, DIES, function()
				samples = samples + 1
				if not (hears(r, d) and hears(r, d2) and hears(r2, d) and hears(r2, d2)) then lost = lost + 1 end
				return d.W.CHANNEL == nextName and d2.W.CHANNEL == nextName and d.W.OnNetwork() and d2.W.OnNetwork()
			end)
			ok(took ~= nil, "seed " .. seed .. ": kill " .. k .. ": both drivers on " .. nextName .. " (" .. tostring(took) .. " s)")
			ok(took == nil or took >= 140, "seed " .. seed .. ": not before the retries (" .. tostring(took) .. ")")
			local again = 0
			for _, j in ipairs(joins) do
				if j.at > at and j.name == nextName:lower() and (j.who == ANITA or j.who == BEA) then again = again + 1 end
			end
			eq(again, 0, "seed " .. seed .. ": kill " .. k .. ": the standby was already joined (no new join)")
			w:advance(30)
		end
		eq(lost, 0, "seed " .. seed .. ": no rider lost a driver during two kills (" .. lost .. " of " .. samples .. " looks)")
		eq(C.status().breaker, false, "seed " .. seed .. ": two kills: no breaker")
		w:disableChannel(C.Name(4))
		ok(until_(w, DIES, function() return C.status().breaker end) ~= nil, "seed " .. seed .. ": the third kill trips the breaker")
		w:advance(30)
		eq((ours(d)), 0, "seed " .. seed .. ": the driver left every name of ours")
		eq(d.W.OnNetwork(), false, "seed " .. seed .. ": whispers only")
		ok(not d.W.net.warned and not r.W.net.warned, "nothing said in chat")
		T.clean(w)
	end
end)

test("channel slots 265: a refusal just after a loading screen moves nothing; the same refusal later is only a retry", function()
	local w = slotWorld(2)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 60)
	local live = r.W.CHANNEL
	r:fire("PLAYER_ENTERING_WORLD", false, true)
	w:advance(2)
	local idx = r.W.ChannelIndex()
	r:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", idx .. ". " .. live, "", "", 0, idx, live)
	w:advance(5)
	eq(r.W.CHANNEL, live, "LIVE kept")
	eq(r.W.OnNetwork(), true, "still in it")
	eq(chan(r).status().kills24, 0, "nothing counted")
	w:advance(600)
	eq(r.W.CHANNEL, live, "ten minutes later: LIVE kept")
	eq((ours(r)), 5, "every slot still held")
	T.clean(w)
end)

-- (failing first: a rider asked every driver with a Q on the channel; every driver answered there)
test("channel slots 265: riders never send on a channel; drivers send D and X on LIVE only, never on LEGACY or a standby", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
	local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB), T.rider(w, CAL) }
	T.settle(w, 60)
	T.goOnline(d)
	T.goOnline(d2)
	for _, r in ipairs(riders) do
		r.W.UI.Show("home")
		r.W.Ping()
	end
	w:advance(600)
	T.goOffline(d)
	w:advance(30)
	local live = d.W.CHANNEL:lower()
	local byRider, offLive, kinds = 0, 0, {}
	for _, e in ipairs(w.addonLog) do
		if e.chatType == "CHANNEL" and e.prefix == "WUBER" then
			if e.from == TESTCHAR or e.from == BOB or e.from == CAL then byRider = byRider + 1 end
			if e.from == ANITA or e.from == BEA then
				if tostring(e.channel):lower() ~= live then offLive = offLive + 1 end
				kinds[e.text:match("^([^~]*)")] = true
			end
		end
	end
	eq(byRider, 0, "no rider sent anything on a channel")
	eq(offLive, 0, "no driver sent on LEGACY or a standby")
	for k in pairs(kinds) do ok(k == "D" or k == "X", "a driver's channel kind: " .. k) end
	ok(kinds.D and kinds.X, "drivers sent D and X")
	for _, r in ipairs(riders) do ok(hears(r, d2), r.player.name .. " lists the open driver") end
	T.clean(w)
end)

test("channel slots 265: old versions on WuberNet: their Q is answered by whisper, their driver is heard on LEGACY", function()
	local w = slotWorld(2)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	-- 2.6.4-like clients: no walk, no plan: they sit on WuberNet and ask there
	local old = T.rider(w, BOB, { channelCycle = false, channelSlots = false })
	local oldD = T.driver(w, BEA, { spot = "Orgrimmar", channelCycle = false, channelSlots = false })
	old.W.CHANNEL_CYCLE_ON, old.W.CHANNEL_SLOTS_ON, oldD.W.CHANNEL_CYCLE_ON, oldD.W.CHANNEL_SLOTS_ON = false, false, false, false
	old.W.CHANNEL, oldD.W.CHANNEL = "WuberNet", "WuberNet"
	T.settle(w, 60)
	eq(old.W.CHANNEL, "WuberNet", "the old rider sits on WuberNet")
	T.goOnline(d)
	T.goOnline(oldD)
	w:advance(30)
	local at = w.time
	old.W.UI.Show("home")
	old.W.Ping()
	local answered = until_(w, 60, function()
		for _, e in ipairs(w.addonLog) do
			if e.at >= at and e.from == ANITA and e.chatType == "WHISPER" and e.target and e.target:find(BOB, 1, true)
				and (e.text or ""):match("^D") then return true end
		end
		return false
	end)
	ok(answered ~= nil, "the new driver whispered the old rider its D (" .. tostring(answered) .. " s)")
	ok(until_(w, 60, function() return hears(old, d) end) ~= nil, "the old rider lists the new driver")
	ok(until_(w, 120, function() return hears(r, oldD) end) ~= nil, "the new rider hears the old driver on LEGACY")
	local onOld = 0
	for _, e in ipairs(w.addonLog) do
		if e.chatType == "CHANNEL" and (e.from == ANITA or e.from == TESTCHAR) and tostring(e.channel):lower() == "wubernet" then
			onOld = onOld + 1
		end
	end
	eq(onOld, 0, "no new client ever sent on WuberNet")
	T.clean(w)
end)

-- (failing first: a row of the other faction was dropped, but the shared channel was kept)
test("channel slots 265: faction guard: an Alliance row on a Horde channel never shows; the name is SHARED, the walk moves at once, no kill counted", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 60)
	T.goOnline(d)
	ok(until_(w, 120, function() return hears(r, d) end) ~= nil, "heard")
	local live, nextName = r.W.CHANNEL, chan(r).Name(3)
	local text = r.W.Encode("D", "Ironforge", 1455, 500, 500, 50000, "Gnome Dogg", "open", 1, 4, "A", "2.6.5")
	w:inject("Gnome Dogg", text, "CHANNEL", nil, "WUBER", live)
	w:advance(1)
	eq(r.W.drivers[r.W.Key("Gnome Dogg")], nil, "the Alliance row never shows")
	ok(until_(w, 15, function() return r.W.CHANNEL == nextName and r.W.OnNetwork() end) ~= nil,
		"the rider moved to the joined standby at once")
	ok(not inList(r, live), "the shared name was left")
	eq(chan(r).status().kills24, 0, "no kill counted")
	eq(chan(r).status().breaker, false, "no breaker")
	eq(slots(r).isShared(live), true, "SHARED for this world")
	w:advance(600)
	ok(not inList(r, live), "never joined again")
	eq(r.W.net.chanShared, 1, "counted once")
	-- the driver heard the same row on the same name: it moved too, and the rider hears it again
	w:inject("Gnome Dogg", text, "CHANNEL", nil, "WUBER", live) -- (nobody of ours is there any more)
	r.W.drivers[r.W.Key(ANITA)] = nil
	ok(until_(w, 900, function() return hears(r, d) end) ~= nil, "the rider hears the driver after the move")
	T.clean(w)
end)

test("channel slots 265: each faction walks alone with the plan: Horde LIVE dead, Alliance LIVE alive at the same time", function()
	local w = slotWorld(2)
	local hEU = T.rider(w, TESTCHAR)
	local aEU = T.rider(w, BOB, { faction = "Alliance" })
	T.settle(w, 60)
	local hName, aName = hEU.W.CHANNEL, aEU.W.CHANNEL
	ok(hName ~= aName, "Horde and Alliance LIVE names differ (" .. hName .. ", " .. aName .. ")")
	for i = 1, 50 do
		eq(chan(hEU).Name(i + 1, "H") == chan(aEU).Name(i + 1, "A"), false, "no name of both factions at step " .. i)
	end
	w:disableChannel(hName, function(c) return (c.player.faction or "Horde") == "Horde" end)
	w:advance(600)
	eq(aEU.W.CHANNEL, aName, "the Alliance world kept its LIVE name")
	eq(chan(aEU).status().kills24, 0, "no kill in the Alliance world")
	T.clean(w)
end)

-- The half-moved network (NO SPLIT-BRAIN): half the drivers lose LIVE 2 minutes before the other half.
test("channel slots 265: half the drivers move to the next name 2 minutes before the rest: no rider loses any driver", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local drivers = { T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" }), T.driver(w, CAL, { spot = "Orgrimmar" }),
			T.driver(w, ANA) }
		local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB) }
		T.settle(w, 60)
		for _, d in ipairs(drivers) do T.goOnline(d) end
		ok(until_(w, 180, function()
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
					if not hears(r, d) then lost[#lost + 1] = r.player.name .. "-" .. d.player.name .. "@" .. w.time end
				end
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

test("channel slots 265: the test addon's channel log: off for players; on, every event, the last 500 lines, in the netreport", function()
	local w = slotWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 60)
	eq(r.W.channelLog, nil, "nothing kept for a player")
	local bug = r.W.UI and r.W.UI.Bug
	local rep = (bug and bug.NetReport and bug.NetReport()) or ""
	ok(not rep:find("channel log", 1, true), "no log in a player's netreport")
	r.W.ChannelLogOn = true
	local live = r.W.CHANNEL
	r:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "8. " .. live, "", "", 0, 8, live)
	w:advance(30)
	local text = table.concat(r.W.channelLog or {}, "\n")
	ok(text:find("killed", 1, true) ~= nil, "the kill is in the log")
	ok(text:find("move", 1, true) ~= nil or text:find("joined", 1, true) ~= nil, "the move is in the log")
	for i = 1, 600 do r.W.ChannelLog("test", i) end
	eq(#r.W.channelLog, 500, "500 lines kept")
	ok(r.W.channelLog[500]:find("test 600", 1, true) ~= nil, "the newest last")
	rep = (bug and bug.NetReport and bug.NetReport()) or ""
	ok(not bug or rep:find("channel log (500):", 1, true) ~= nil, "the log is in the netreport")
	T.clean(w)
end)

-- EVERY DRIVER IS A BRIDGE: channels may reach one chat layer only, whispers reach the whole realm. A driver who hears
-- another on a channel lists her in her whispered answer, so a rider on another layer learns her in one answer.
test("channel slots 265: two layers: a rider on layer B lists a layer-A driver from one whispered answer of a driver who heard her", function()
	for seed = 1, 3 do
		local w = slotWorld(seed)
		local a1 = T.driver(w, ANITA)
		local bx = T.driver(w, BEA)
		local r = T.rider(w, TESTCHAR)
		w:splitChannel(r, "layer B")
		r.W.db.seenDrivers = { [r.W.Key(BEA)] = { name = BEA, addr = BEA, at = r.env.time() - 10 } }
		T.settle(w, 60)
		T.goOnline(a1)
		T.goOnline(bx)
		ok(until_(w, 120, function() return bx.W.drivers[bx.W.Key(ANITA)] ~= nil end) ~= nil,
			"seed " .. seed .. ": the bridge heard the layer-A driver on the channel")
		eq(hears(r, a1), false, "seed " .. seed .. ": the rider on layer B does not hear her on a channel")
		local at = w.time
		r.W.Mod("Net.RingRider").want("Ratchet")
		r.W.UI.Show("home")
		local took = until_(w, 90, function() return hears(r, a1) end)
		ok(took ~= nil, "seed " .. seed .. ": the rider lists the layer-A driver (" .. tostring(took) .. " s)")
		local direct = 0
		for _, e in ipairs(w.addonLog) do
			if e.at >= at and e.from == ANITA and e.chatType == "WHISPER" and e.target and e.target:find(TESTCHAR, 1, true)
				and e.at <= at + (took or 0) then direct = direct + 1 end
		end
		eq(direct, 0, "seed " .. seed .. ": she was listed before she whispered the rider anything (from the bridge's answer)")
		T.clean(w)
	end
end)

-- The Helper reads WuberDB.chanCycle.worlds after logout: per world "ruleset|H" / "ruleset|A" the LIVE name last proven
-- live (live, liveAt = time()) and the dead names (dead = { [lower name] = time() }).
test("channel slots 265: saved per world: the LIVE name proven live and when, the dead names; each faction its own key", function()
	local w = slotWorld(1)
	local dH = T.driver(w, ANITA)
	local rH = T.rider(w, TESTCHAR)
	local rA = T.rider(w, BOB, { faction = "Alliance" })
	local dA = T.driver(w, BEA, { faction = "Alliance" })
	T.settle(w, 60)
	T.goOnline(dH)
	T.goOnline(dA)
	ok(until_(w, 120, function() return hears(rH, dH) and hears(rA, dA) end) ~= nil, "each rider hears its driver")
	for _, pair in ipairs({ { rH, "H" }, { rA, "A" }, { dH, "H" } }) do
		local c, f = pair[1], pair[2]
		local world = chan(c).world()
		ok(world:sub(-2) == "|" .. f, "the world key ends in |" .. f .. " (" .. world .. ")")
		local s = c.W.db.chanCycle and c.W.db.chanCycle.worlds and c.W.db.chanCycle.worlds[world]
		ok(type(s) == "table", c.player.name .. ": the world's table is saved")
		eq(s and s.live, c.W.CHANNEL, c.player.name .. ": live is the LIVE name")
		ok(s and s.live and s.live:match("^Wuber[%w]+$") and #s.live <= 16, c.player.name .. ": a Wuber name of 16 at most (" .. tostring(s and s.live) .. ")")
		ok(s and type(s.liveAt) == "number" and math.abs(s.liveAt - c.env.time()) <= 300, c.player.name .. ": liveAt is a time() of now")
	end
	-- a kill: the dead name is saved in that world, and live follows the next name once it is proven
	local old = dH.W.CHANNEL
	w:disableChannel(old, function(c) return (c.player.faction or "Horde") == "Horde" end)
	ok(until_(w, DIES, function() return dH.W.CHANNEL ~= old and dH.W.OnNetwork() end) ~= nil, "the Horde driver moved on")
	w:advance(30)
	T.goOffline(dH)
	w:advance(5)
	T.goOnline(dH)
	ok(until_(w, 60, function()
		local s = dH.W.db.chanCycle.worlds[chan(dH).world()]
		return s.live == dH.W.CHANNEL
	end) ~= nil, "live is the new name after its first echo")
	local s = dH.W.db.chanCycle.worlds[chan(dH).world()]
	ok(type(s.dead[old:lower()]) == "number", "the dead name is saved with its time")
	local a = rA.W.db.chanCycle.worlds[chan(rA).world()]
	eq(a.dead[old:lower()], nil, "not dead in the Alliance world")
	T.clean(w)
end)

-- The maintainer's fixed call (13 Dec 2026): Wuber never stops working. Every channel dead and the breaker tripped: the
-- riders still find the drivers by whisper, as well as on an evening with no channel at all (the whisper-only figures).
local function floorWithSlots(seed, killMidway)
	local w = slotWorld(seed)
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR)
	local stamp = r.env.time()
	r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
		[r.W.Key(BEA)] = { name = BEA, addr = BEA, at = stamp - 10 } }
	if not killMidway then
		for i = 1, 40 do w:disableChannel(chan(r).Name(i)) end -- (no channel at all, all evening)
	end
	T.settle(w, 60)
	T.goOnline(d)
	T.goOnline(d2)
	r.W.UI.Show("home")
	ok(until_(w, 240, function() return hears(r, d) and hears(r, d2) end) ~= nil, "seed " .. seed .. ": the rider lists both drivers")
	if killMidway then
		for i = 1, 40 do w:disableChannel(chan(r).Name(i)) end -- (every name dies mid-evening)
	end
	ok(until_(w, 4 * DIES, function() return chan(d).status().breaker and chan(d2).status().breaker end) ~= nil,
		"seed " .. seed .. ": the drivers' breaker tripped")
	local t0, shown, samples = w.time, 0, 0
	for _ = 1, 120 do
		w:advance(5)
		samples = samples + 2
		if hears(r, d) then shown = shown + 1 end
		if hears(r, d2) then shown = shown + 1 end
	end
	local dW, rQ = 0, 0
	for _, e in ipairs(w.addonLog) do
		if e.at >= t0 and e.chatType == "WHISPER" then
			if e.from == ANITA or e.from == BEA then dW = dW + 1 end
			if e.from == TESTCHAR and (e.text or ""):match("^Q") then rQ = rQ + 1 end
		end
	end
	ok(not d.W.OnNetwork() and not d2.W.OnNetwork(), "seed " .. seed .. ": the drivers are on whispers only")
	ok(not r.W.net.warned and not d.W.net.warned, "nothing said in chat")
	T.clean(w)
	return { listed = shown / samples, dW = dW, rQ = rQ }
end

test("channel slots 265: every channel dead and the breaker tripped: riders still find drivers by whisper, within the whisper-only figures", function()
	local worse = {}
	for seed = 1, 3 do
		local base = floorWithSlots(seed, false)
		local killed = floorWithSlots(seed, true)
		local tag = ("seed %d: listed %.0f%% / %.0f%%, driver whispers %d / %d, rider questions %d / %d"):format(seed,
			killed.listed * 100, base.listed * 100, killed.dW, base.dW, killed.rQ, base.rQ)
		ok(killed.listed >= 0.8, "the drivers stay listed after every channel died (" .. tag .. ")")
		if killed.listed < base.listed - 0.1 or killed.dW > base.dW * 1.3 + 5 or killed.rQ > base.rQ * 1.3 + 5 then
			worse[#worse + 1] = tag
		end
	end
	eq(#worse, 0, "no figure worse than whispers alone (killed / whisper-only: " .. table.concat(worse, "; ") .. ")")
end)
