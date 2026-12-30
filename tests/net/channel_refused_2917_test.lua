-- A first channel name the game does not let a player into (2.9.17, Net.Base joinAsked, Net.Channels turnAway): nothing is
-- sent on a name before the game has answered the join; a refused name is left for the next one at once, rider and driver
-- alike; it is remembered for this world, so a login, a /reload and a new shift start on the name that works; and a driver
-- looks at it again in the background, so those who were refused and those who were not still meet.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, BEA, TESTCHAR = T.ANITA, T.BOB, T.BEA, T.TESTCHAR

local function chan(c) return c.W.Mod("Net.Channels") end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function world(seed)
	local w = T.newWorld({ seed = seed or 1, frameStep = 0.1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly = true -- (as in the game: the name has its number before the join is answered)
	return w
end
local function til(w, limit, fn)
	local t0 = w.time
	while w.time - t0 <= limit do
		if fn() then return w.time - t0 end
		w:advance(0.1)
	end
	return nil
end
local function isWalk(name) return type(name) == "string" and name:lower():find("^wuber%a+[hax]%d*$") ~= nil end
-- The walk's names a client is in now.
local function inNames(c)
	local out = {}
	for _, e in ipairs(c.player.channels) do if isWalk(e.name) then out[#out + 1] = e.name:lower() end end
	return out
end
-- Every join of a name of the walk by player who, with its time.
local function watchJoins(w, who)
	local at, real = {}, w.joinChannel
	w.joinChannel = function(self, client, name, ...)
		if client.player.name == who and isWalk(name) then at[#at + 1] = { name = name:lower(), t = self.time } end
		return real(self, client, name, ...)
	end
	return at
end
local function sentOn(w, who, from)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == who and e.chatType == "CHANNEL" and isWalk(e.channel) and e.at >= (from or 0) then out[#out + 1] = e end
	end
	return out
end
local function firstName(w)
	local c = T.rider(w, BEA)
	T.settle(w, 40)
	local one = chan(c).Name(1):lower()
	w:logout(c)
	return one
end
local function refuseFor(w, one, who) w:disableChannel(one, function(c) return who[c.player.name] == true end) end

test("channel refused 2917: nothing is sent on a channel before the game has answered the join, however long it takes", function()
	for _, delay in ipairs({ 0.2, 0.9, 2.5 }) do
		local w = world(2)
		w.joinDelay = delay
		local d, r = T.driver(w, ANITA), T.rider(w, TESTCHAR)
		w:advance(3)
		T.goOnline(d)
		r.W.UI.Toggle()
		w:advance(60)
		eq((d.earlySends or 0) + (r.earlySends or 0), 0, delay .. " s: messages sent too early")
		eq(place(d), 1, delay .. " s: the driver is on the first name")
		ok(r.W.drivers[r.W.Key(ANITA)] ~= nil, delay .. " s: the rider lists the driver")
		eq(chan(d).status().signs, 0, delay .. " s: a slow answer is no bad sign for the name")
		T.clean(w)
	end
end)

test("channel refused 2917: a join the game never answers counts by the channel list after three seconds", function()
	local w = world(1)
	local r = T.rider(w, TESTCHAR)
	local fire = r.fire
	r.fire = function(self, event, ...) -- (she is let in, but the game's answer never reaches the addon)
		if event == "CHAT_MSG_CHANNEL_NOTICE" then return end
		return fire(self, event, ...)
	end
	w:advance(2)
	r.W.UI.Toggle()
	local asked = til(w, 40, function() return r.W.ChannelIndex() ~= nil or #inNames(r) > 0 end)
	ok(asked ~= nil, "the name is in the list")
	eq(r.W.ChannelIndex(), nil, "it does not count yet")
	local took = til(w, 6, function() return r.W.ChannelIndex() ~= nil end)
	ok(took ~= nil and took >= 2.5 and took <= 3.6, "it counts after three seconds: " .. tostring(took))
	T.clean(w)
end)

test("channel refused 2917: a driver whom the first name refuses is on the second one within two seconds, and riders there and on the first list this driver", function()
	for seed = 1, 3 do
		local w = world(seed)
		local one = firstName(w)
		refuseFor(w, one, { [ANITA] = true })
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 40)
		local joins = watchJoins(w, ANITA)
		local d = T.driver(w, ANITA)
		w:advance(40 + seed * 1.3) -- (at another moment of its own 5 s clock each time)
		T.goOnline(d)
		r.W.UI.Toggle()
		ok(til(w, 60, function() return #joins > 0 end) ~= nil, "seed " .. seed .. ": the first name was tried")
		local took = til(w, 10, function() return place(d) == 2 and d.W.ChannelIndex() ~= nil end)
		ok(took ~= nil and took <= 2, "seed " .. seed .. ": on the second name after " .. tostring(took) .. " s")
		local seen = til(w, 30, function() return r.W.drivers[r.W.Key(ANITA)] ~= nil end)
		ok(seen ~= nil and seen <= 30, "seed " .. seed .. ": with nobody else about, the rider on the first name lists the driver after " .. tostring(seen) .. " s")
		for _, e in ipairs(sentOn(w, ANITA)) do ok(e.channel:lower() ~= one, "seed " .. seed .. ": nothing was sent on the refused name") end
		T.clean(w)
	end
end)

test("channel refused 2917: a rider whom the first name refuses asks on the second one at once and stays there", function()
	local w = world(3)
	local one = firstName(w)
	refuseFor(w, one, { [TESTCHAR] = true })
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(30)
	local joins = watchJoins(w, TESTCHAR)
	local r = T.rider(w, TESTCHAR)
	local lines = #(r.chat or {})
	w:advance(2)
	r.W.UI.Toggle()
	ok(til(w, 60, function() return #joins > 0 end) ~= nil, "a name was tried")
	local took = til(w, 20, function() return r.W.drivers[r.W.Key(ANITA)] ~= nil end)
	ok(took ~= nil and took <= 6, "the driver is listed after " .. tostring(took) .. " s")
	eq(place(r), 2, "on the second name")
	local away = 0
	for _ = 1, 600 do
		w:advance(0.1)
		if place(r) ~= 2 then away = away + 1 end
		local names = inNames(r)
		ok(#names <= 2, "never more than two names of ours: " .. table.concat(names, ","))
	end
	eq(away, 0, "tenths of a second off the second name in the next minute")
	eq(#(r.chat or {}), lines, "no chat line about it")
	T.clean(w)
end)

test("channel refused 2917: the walk itself joins the next name within a second, also without Net.ChannelSlots", function()
	local w = world(1)
	local one = firstName(w)
	w.channelSlots = false
	refuseFor(w, one, { [ANITA] = true })
	local joins = watchJoins(w, ANITA) -- (without the slots a player joins at login)
	local d = T.driver(w, ANITA)
	ok(til(w, 60, function() return #joins > 0 end) ~= nil, "the first name was tried")
	eq(joins[1].name, one, "that one first")
	local took = til(w, 10, function() return place(d) == 2 and d.W.ChannelIndex() ~= nil end)
	ok(took ~= nil and took <= 1.5, "on the second name after " .. tostring(took) .. " s")
	T.clean(w)
end)

test("channel refused 2917: when every name refuses a driver the walk goes on quickly but in no storm of joins", function()
	local w = world(1)
	local real = w.joinChannel
	w.joinChannel = function(self, client, name, ...)
		if client.player.name == ANITA and isWalk(name) then client.refuseJoins = 1 end
		return real(self, client, name, ...)
	end
	local joins = watchJoins(w, ANITA)
	local d = T.driver(w, ANITA)
	w:advance(3)
	T.goOnline(d)
	w:advance(120)
	ok(#joins >= 6, "names tried: " .. #joins)
	for i = 7, #joins do ok(joins[i].t - joins[i - 6].t >= 6, "seven joins within " .. (joins[i].t - joins[i - 6].t) .. " s") end
	ok(#joins <= 60, "joins in two minutes: " .. #joins)
	eq(next(d.W.db.chanCycle.worlds[chan(d).world()].refused or {}), nil, "with no name that works, nothing is remembered")
	T.clean(w)
end)

-- Every channel message of everybody comes back ("not in that channel") while hole.on; joins are answered as usual.
local function holeIn(w)
	local hole, send = { on = false, back = 0 }, w.sendAddon
	w.sendAddon = function(self, client, prefix, text, chatType, target)
		if hole.on and chatType == "CHANNEL" then
			hole.back = hole.back + 1
			return T.H.SEND_RESULT.InvalidChannel
		end
		return send(self, client, prefix, text, chatType, target)
	end
	return hole
end
local function remembered(c)
	local s = c.W.db.chanCycle and c.W.db.chanCycle.worlds[chan(c).world()]
	return s and next(s.refused or {}) or nil
end

test("channel refused 2917: only the game's own notice sends a rider on: twenty seconds in which every message comes back do not", function()
	for seed = 1, 3 do
		local w = world(seed)
		local hole = holeIn(w)
		local d = T.driver(w, ANITA)
		T.settle(w, 40)
		T.goOnline(d)
		w:advance(60)
		local r = T.rider(w, TESTCHAR)
		w:advance(8)
		hole.on = true
		r.W.UI.Toggle()
		local t0 = w.time
		local away = til(w, 20, function() return place(r) ~= 1 end)
		hole.on = false
		ok(hole.back >= 2, "seed " .. seed .. ": messages came back: " .. hole.back)
		eq(away, nil, "seed " .. seed .. ": the rider left the first name")
		local seen = til(w, 60, function() return r.W.drivers[r.W.Key(ANITA)] ~= nil end)
		ok(seen ~= nil and w.time - t0 <= 40, "seed " .. seed .. ": the driver is listed " .. tostring(seen) .. " s after it")
		eq(place(r), 1, "seed " .. seed .. ": on the first name")
		eq(remembered(r), nil, "seed " .. seed .. ": no refusal is remembered")
		T.clean(w)
	end
end)

test("channel refused 2917: a join answered after 5, 8 or 12 s is only slow: rider and driver stay on the first name and meet soon after", function()
	for _, delay in ipairs({ 5, 8, 12 }) do
		for seed = 1, 2 do
			local w, name = world(seed), delay .. " s, seed " .. seed .. ": "
			w.joinDelay = delay
			local joins = watchJoins(w, TESTCHAR)
			local d, r = T.driver(w, ANITA), T.rider(w, TESTCHAR)
			w:advance(3)
			T.goOnline(d)
			r.W.UI.Toggle()
			local away
			local seen
			for i = 1, 600 do
				w:advance(0.1)
				if place(r) ~= 1 or place(d) ~= 1 then away = away or i / 10 end
				if not seen and r.W.drivers[r.W.Key(ANITA)] then seen = i / 10 end
			end
			eq(away, nil, name .. "off the first name")
			ok(seen ~= nil and seen <= delay + 7, name .. "the driver is listed after " .. tostring(seen) .. " s")
			ok(#joins <= 6, name .. "joins in a minute: " .. #joins)
			eq(chan(d).status().signs, 0, name .. "no bad sign for the driver's name")
			eq(remembered(r), nil, name .. "no refusal is remembered")
			T.clean(w)
		end
	end
end)

test("channel refused 2917: a join that is not answered yet has not failed, whoever asked for it", function()
	-- (a message that goes out when the first three seconds are over comes back: from then on the answer is waited for again)
	for _, who in ipairs({ TESTCHAR, ANITA }) do
		local w = world(1)
		w.joinDelay = 7
		local c = who == ANITA and T.driver(w, who) or T.rider(w, who)
		local slots = c.W.Mod("Net.ChannelSlots")
		slots.K.COLD_LISTEN = 0 -- (a rider's question goes at once)
		T.settle(w, 40)
		local signs, failed = chan(c).status().signs, slots.stats and slots.stats.failed or c.W.ChannelSlots().stats.failed
		if who == ANITA then T.goOnline(c) else c.W.UI.Toggle() end
		for i = 1, 200 do
			w:advance(0.1)
			eq(c.W.net.joinFails or 0, 0, who .. ": failed joins after " .. i / 10 .. " s")
		end
		eq(c.W.ChannelSlots().stats.failed, failed, who .. ": failed joins beside the name spoken on")
		eq(chan(c).status().signs, signs, who .. ": bad signs")
		eq(place(c), 1, who .. ": on the first name")
		ok(c.W.OnNetwork(), who .. ": in it")
		T.clean(w)
	end
end)

test("channel refused 2917: five minutes of slow chat cost a rider no more joins and no later first driver than 2.9.15", function()
	-- (2.9.15 in this scene: joins answered after 6 s: 17 joins, the driver after 10 to 11 s; after 8 s: 25 joins, 129 s)
	for _, case in ipairs({ { delay = 6, joins = 17, first = 11.5 }, { delay = 8, joins = 25, first = 20 } }) do
		local w = world(2)
		local d = T.driver(w, ANITA)
		T.settle(w, 40)
		T.goOnline(d)
		w:advance(60)
		w.joinDelay = case.delay
		local r = T.rider(w, TESTCHAR)
		w:advance(2)
		local joins = watchJoins(w, TESTCHAR)
		r.W.UI.Toggle()
		local seen = til(w, 300, function() return r.W.drivers[r.W.Key(ANITA)] ~= nil end)
		ok(seen ~= nil and seen <= case.first, case.delay .. " s: the driver is listed after " .. tostring(seen) .. " s")
		w:advance(300 - (seen or 0))
		eq(place(r), 1, case.delay .. " s: on the first name")
		ok(#joins <= case.joins, case.delay .. " s: joins in five minutes: " .. #joins)
		T.clean(w)
	end
end)

test("channel refused 2917: what counts as the game's answer to a join", function()
	local w = world(1)
	local r = T.rider(w, TESTCHAR)
	w:advance(5)
	local B, n = r.W.Mod("Net.Base"), "WuberRideH"
	B.joinAsked(n)
	ok(B.waitingJoin(n) and not B.answered(n), "asked: it is waited for")
	B.joinAnswered(n)
	ok(B.answered(n), "let in")
	w:advance(11)
	B.joinAnswered(n, true)
	ok(B.answered(n) and not B.turnedAway(n), "a stray notice long after the answer is none")
	B.joinAsked(n)
	w:advance(1)
	B.joinAnswered(n, true)
	ok(B.turnedAway(n) and not B.answered(n), "refused")
	B.joinAsked(n)
	ok(B.waitingJoin(n) and not B.turnedAway(n), "asked anew")
	w:advance(3.5)
	ok(B.turnedAway(n), "a second join the game says nothing to changes nothing: still refused")
	local fresh = "WuberLiftH"
	B.joinAsked(fresh)
	w:advance(3.5)
	ok(B.answered(fresh), "no answer after three seconds: the list decides")
	B.channelSent(false, fresh, true)
	ok(B.waitingJoin(fresh), "but a message that comes back then says that the answer is still to come")
	w:advance(12)
	B.joinAnswered(fresh, true)
	ok(B.turnedAway(fresh), "and it may still be a refusal, however late")
	T.clean(w)
end)

test("channel refused 2917: a stray refusal notice for a name on which the driver is heard: never off the network, back within half a minute", function()
	local w = world(1)
	local d, r = T.driver(w, ANITA), T.rider(w, TESTCHAR)
	T.settle(w, 40)
	r.W.UI.Toggle()
	T.goOnline(d)
	ok(til(w, 20, function() return d.W.ChannelIndex() ~= nil and chan(d).aliveFor(d.W.CHANNEL) end), "the driver's own message came back")
	d:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. " .. d.W.CHANNEL, "", "", 0, 6, d.W.CHANNEL)
	local off = 0
	for _ = 1, 600 do
		w:advance(0.1)
		if d.W.ChannelIndex() == nil then off = off + 1 end
	end
	eq(off, 0, "tenths of a second off the network")
	eq(place(d), 1, "on the first name")
	eq(remembered(d), nil, "no refusal is remembered")
	T.clean(w)
end)

test("channel refused 2917: nothing goes on a name beside the one spoken on before the game has answered that join either", function()
	local w = world(1)
	w.joinDelay = 2
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	local two = chan(d).Name(2)
	local seen = til(w, 60, function()
		for _, e in ipairs(d.player.channels) do if e.name:lower() == two:lower() and e.pending then return true end end
	end)
	ok(seen ~= nil, "the second name is being joined")
	eq(d.W.SendChannelOn(two, "D", "x"), false, "a message for it is not taken")
	w:advance(1)
	eq(d.earlySends or 0, 0, "and none went")
	T.clean(w)
end)

test("channel refused 2917: while names refuse a player one after the other no other part of Wuber joins one before its time", function()
	local w = world(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	local joins = watchJoins(w, ANITA)
	local B = d.W.Mod("Net.Base")
	B.slowUntil = B.now() + 30
	T.goOnline(d)
	local function names() -- (the stops are no names of the walk)
		local out = {}
		for _, j in ipairs(joins) do if not j.name:find("^wuberstop") then out[#out + 1] = j.name end end
		return out
	end
	w:advance(B.slowUntil - B.now() - 0.5) -- (going online took a moment of it)
	eq(table.concat(names(), ","), "", "joins before the time")
	w:advance(30)
	ok(#names() >= 2, "and after it both names are joined: " .. table.concat(names(), ","))
	T.clean(w)
end)

test("channel refused 2917: the driver's second name is not joined before that time either", function()
	local w = world(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	local two = chan(d).Name(2):lower()
	local function has() for _, n in ipairs(inNames(d)) do if n == two then return true end end return false end
	ok(til(w, 20, function() return place(d) == 1 and d.W.OnNetwork() end) ~= nil and not has(), "on the first name, not yet in the second one")
	local B = d.W.Mod("Net.Base")
	B.slowUntil = B.now() + 30
	ok(til(w, 29.5, has) == nil, "not in the second one before the time")
	ok(til(w, 20, has) ~= nil, "in it afterwards")
	T.clean(w)
end)

test("channel refused 2917: the game letting a player in ends a remembered refusal, also when nothing is sent there; a join that did not take does not", function()
	local w = world(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	r.W.UI.Toggle()
	w:advance(10)
	local s = r.W.db.chanCycle.worlds[chan(r).world()]
	s.refused.wuberroadh = w.time
	local function notice(index) r:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", index .. ". WuberRoadH", "", "", 0, index, "WuberRoadH") end
	notice(0)
	ok(s.refused.wuberroadh ~= nil, "a join without a number: kept")
	notice(7)
	eq(s.refused.wuberroadh, nil, "let in: forgotten")
	T.clean(w)
end)

local function refusedOnce(w, who, driver)
	local one = firstName(w)
	local bad = { [who] = true }
	refuseFor(w, one, bad)
	local make = driver and T.driver or T.rider
	local c = make(w, who)
	T.settle(w, 40)
	if driver then T.goOnline(c) else c.W.UI.Toggle() end
	w:advance(20)
	eq(place(c), 2, "refused once: on the second name")
	return one, bad, w:logout(c)
end

-- (2.9.20) A refusal of an earlier session kept a rider off the first name for up to half an hour, though it lets riders in again
-- minutes later: she asks it once at once, and is on the next one as fast as before when it refuses her again.
test("channel refused 2917: after a login the rider asks the refused name once and is on the one that worked at once", function()
	local w = world(2)
	local one, _, saved = refusedOnce(w, TESTCHAR, false)
	w:advance(30)
	local joins = watchJoins(w, TESTCHAR)
	local r = T.rider(w, TESTCHAR, { saved = saved })
	w:advance(2)
	r.W.UI.Toggle()
	local took = til(w, 20, function() return place(r) == 2 and r.W.OnNetwork() end)
	ok(took ~= nil and took <= 3, "on the second name after " .. tostring(took) .. " s")
	w:advance(20)
	eq(place(r), 2, "on the second name")
	local n = 0
	for _, j in ipairs(joins) do if j.name == one then n = n + 1 end end
	eq(n, 1, "joins of the refused name")
	T.clean(w)
end)

test("channel refused 2917: after a login the driver starts on the name that worked, and is back on the first one within half a minute when it lets this driver in again", function()
	for seed = 1, 3 do
		local w = world(seed)
		local _, bad, saved = refusedOnce(w, ANITA, true)
		w:advance(30)
		bad[ANITA] = nil
		local d = T.driver(w, ANITA, { saved = saved })
		local joins = watchJoins(w, ANITA)
		w:advance(3)
		T.goOnline(d)
		ok(til(w, 20, function() return d.W.ChannelIndex() ~= nil end), "seed " .. seed .. ": in a channel")
		eq(place(d), 2, "seed " .. seed .. ": the start is on the second name")
		eq(joins[1] and joins[1].name, chan(d).Name(2):lower(), "seed " .. seed .. ": joined first")
		local took = til(w, 40, function() return place(d) == 1 end)
		ok(took ~= nil and took <= 30, "seed " .. seed .. ": back on the first name after " .. tostring(took) .. " s")
		eq(next(d.W.db.chanCycle.worlds[chan(d).world()].refused), nil, "seed " .. seed .. ": and the refusal is forgotten")
		T.clean(w)
	end
end)

test("channel refused 2917: a refused rider stays on the second name however quiet it is, where the drivers of the first one can be reached", function()
	for _, drivers in ipairs({ 1, 3 }) do
		local w = world(drivers)
		refuseFor(w, firstName(w), { [TESTCHAR] = true })
		local ds = {}
		for i = 1, drivers do ds[i] = T.driver(w, ({ ANITA, BOB, BEA })[i]) end
		T.settle(w, 40)
		for _, d in ipairs(ds) do T.goOnline(d) w:advance(2) end
		w:advance(60)
		local r = T.rider(w, TESTCHAR)
		w:advance(2)
		r.W.UI.Toggle()
		w:advance(20)
		for i = 1, 88 do
			eq(place(r), 2, drivers .. " drivers: the place after " .. i * 10 .. " s")
			w:advance(10)
		end
		T.clean(w)
	end
end)

test("channel refused 2917: a rider with a remembered refusal is on the first name at once when it lets riders in again, stays there, and the refusal is forgotten", function()
	local w = world(2)
	local one, bad, saved = refusedOnce(w, TESTCHAR, false)
	w:advance(30)
	bad[TESTCHAR] = nil
	local r = T.rider(w, TESTCHAR, { saved = saved })
	w:advance(2)
	r.W.UI.Toggle()
	local world1 = r.W.db.chanCycle.worlds[chan(r).world()]
	ok(world1.refused[one] ~= nil, "it is remembered")
	local back = til(w, 30, function() return place(r) == 1 and r.W.OnNetwork() end)
	ok(back ~= nil and back <= 3, "on the first name after " .. tostring(back) .. " s")
	for i = 1, 60 do w:advance(10) eq(place(r), 1, "still there after " .. i * 10 .. " s") end
	eq(next(world1.refused), nil, "and the refusal is forgotten")
	T.clean(w)
end)

test("channel refused 2917: a rider who lists one driver only looks at the refused name beside the one that works: back on it within 25 minutes", function()
	local w = world(2)
	local one = firstName(w)
	local gone = { [TESTCHAR] = true }
	refuseFor(w, one, gone)
	local d, r = T.driver(w, ANITA), T.rider(w, TESTCHAR)
	T.settle(w, 40)
	T.goOnline(d)
	r.W.UI.Toggle()
	ok(til(w, 60, function() return place(r) == 2 and r.W.drivers[r.W.Key(ANITA)] end) ~= nil, "on the second name, with the driver listed")
	gone[TESTCHAR] = nil
	local back
	for i = 1, 25 * 60 do
		w:advance(1)
		if place(r) == 1 and r.W.OnNetwork() then back = i break end
	end
	ok(back ~= nil, "back on the first name")
	eq(chan(r).refuses(one), false, "the refusal is over")
	T.clean(w)
end)

test("channel refused 2917: a refusal nobody saw to is told again: not left on that name", function()
	local w = world(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	r.W.UI.Toggle()
	w:advance(20)
	eq(place(r), 1, "on the first name")
	local B, one = r.W.Mod("Net.Base"), r.W.CHANNEL
	B.joinAsked(one)
	B.joinAnswered(one, true) -- (the name was in doubt, say, when the notice came: nothing else happened)
	eq(r.W.ChannelIndex(), nil, "it does not count any more")
	ok(til(w, 15, function() return place(r) == 2 and r.W.OnNetwork() end) ~= nil, "on the second name")
	T.clean(w)
end)

test("channel refused 2917: a message that comes back before the join is answered is no bad sign for the name", function()
	local w = world(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(20)
	local B, one, signs = d.W.Mod("Net.Base"), d.W.CHANNEL, chan(d).status().signs
	B.joinAsked(one)
	B.channelSent(false, one)
	w:advance(1)
	eq(chan(d).status().signs, signs, "bad signs")
	B.joinAnswered(one)
	B.channelSent(false, one)
	w:advance(1)
	ok(chan(d).status().signs > signs, "one that comes back afterwards is one")
	T.clean(w)
end)

test("channel refused 2917: a rider the first name goes on refusing misses no more than three seconds when it is tried again", function()
	local w = world(2)
	local one = firstName(w)
	refuseFor(w, one, { [TESTCHAR] = true })
	local d, r = T.driver(w, ANITA), T.rider(w, TESTCHAR)
	T.settle(w, 40)
	T.goOnline(d)
	r.W.UI.Toggle()
	w:advance(30)
	eq(place(r), 2, "refused: on the second name")
	ok(r.W.drivers[r.W.Key(ANITA)] ~= nil, "the driver on the first name is listed")
	local joins, off, worst = watchJoins(w, TESTCHAR), 0, 0
	for _ = 1, 21000 do
		w:advance(0.1)
		if place(r) == 2 and r.W.ChannelIndex() then off = 0 else off = off + 0.1 worst = math.max(worst, off) end
	end
	local tried = 0
	for _, x in ipairs(joins) do if x.name == one then tried = tried + 1 end end
	-- (once after CHK.SKIP[1] s, and by her looks round, in the second seat, while she speaks on the name that works)
	ok(tried >= 1 and tried <= 7, "the refused name was tried " .. tried .. " times in 35 minutes")
	ok(worst <= 3, "off the second name for " .. worst .. " s")
	T.clean(w)
end)

test("channel refused 2917: a refused driver says the D once more 9 to 12 s later, for those who joined the second name after them, and only once", function()
	for seed = 1, 3 do
		local w = world(seed)
		refuseFor(w, firstName(w), { [ANITA] = true })
		T.settle(w, 40)
		local d = T.driver(w, ANITA)
		w:advance(3)
		T.goOnline(d)
		w:advance(120)
		local said = {}
		for _, e in ipairs(sentOn(w, ANITA)) do if e.text:sub(1, 2) == "D~" then said[#said + 1] = e.at end end
		eq(#said, 2, "seed " .. seed .. ": Ds in two minutes")
		ok(said[2] - said[1] >= 7 and said[2] - said[1] <= 14, "seed " .. seed .. ": the second one after " .. tostring(said[2] - said[1]) .. " s")
		T.clean(w)
	end
end)

test("channel refused 2917: a driver still refused after a login never stops speaking on the name that works", function()
	local w = world(2)
	local one, _, saved = refusedOnce(w, ANITA, true)
	w:advance(30)
	local d = T.driver(w, ANITA, { saved = saved })
	local joins = watchJoins(w, ANITA)
	w:advance(3)
	T.goOnline(d)
	til(w, 20, function() return d.W.ChannelIndex() ~= nil end)
	local away = 0
	for _ = 1, 3600 do
		w:advance(1)
		if place(d) ~= 2 then away = away + 1 end
	end
	eq(away, 0, "seconds off the second name in an hour")
	local looks = 0
	for _, j in ipairs(joins) do if j.name == one then looks = looks + 1 end end
	ok(looks >= 8 and looks <= 15, "looks at the first name in the hour: " .. looks)
	T.clean(w)
end)

test("channel refused 2917: a remembered refusal ends six hours after the last one", function()
	local w = world(1)
	local one, _, saved = refusedOnce(w, TESTCHAR, false)
	for _, s in pairs(saved.Wuber.chanCycle.worlds) do
		for n, at in pairs(s.refused or {}) do s.refused[n] = at - 21600 end
	end
	local joins = watchJoins(w, TESTCHAR)
	local r = T.rider(w, TESTCHAR, { saved = saved })
	w:advance(2)
	r.W.UI.Toggle()
	til(w, 60, function() return #joins > 0 end)
	eq(joins[1] and joins[1].name, one, "the first name is tried first again")
	T.clean(w)
end)

test("channel refused 2917: a driver whom the first name puts out in the middle of a shift is on the second one within 40 s of the first message that comes back, and it is remembered", function()
	for seed = 4, 6 do
		local w = world(seed)
		local one = firstName(w)
		local d = T.driver(w, ANITA)
		T.settle(w, 40)
		T.goOnline(d)
		w:advance(60)
		eq(place(d), 1, "seed " .. seed .. ": on the first name")
		refuseFor(w, one, { [ANITA] = true })
		local from = w.time
		local function back() for _, e in ipairs(sentOn(w, ANITA, from)) do if e.channel:lower() == one and e.result == T.H.SEND_RESULT.InvalidChannel then return true end end end
		ok(til(w, 700, back) ~= nil, "seed " .. seed .. ": a message came back")
		local took = til(w, 60, function() return place(d) == 2 end)
		ok(took ~= nil and took <= 40, "seed " .. seed .. ": on the second name after " .. tostring(took) .. " s")
		ok(til(w, 200, function() return d.W.db.chanCycle.worlds[chan(d).world()].refused[one] ~= nil end), "seed " .. seed .. ": and it is remembered")
		T.clean(w)
	end
end)

test("channel refused 2917: the driver's page never shows how many seconds are left until another name is looked at", function()
	local w = world(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(20)
	local f = d.W.Driver.ReachFacts()
	f.most, f.lookIn = { name = "WuberLiftH", place = 2 }, 1799
	f.rider, f.age = nil, 600
	local s = d.W.Driver.ReachState(w.time, f)
	ok(not (tostring(s.line) .. tostring(s.todo)):find("WuberLiftH"), "the channel works: nothing about another name")
	ok(not tostring(s.todo):find("%d"), "no number: " .. tostring(s.todo))
	f.rider = 30
	s = d.W.Driver.ReachState(w.time, f)
	eq(s.key, "ok", "a rider asked half a minute ago: riders can see this driver")
	T.clean(w)
end)

-- 2.9.20: a name that refused the player and that the game keeps in the list takes none of the two seats. That must have an end:
-- the list has 20 places, and the player needs them for Trade in the next city or a guild's own channel.
-- (3.0.0: six, four up to 2.9. With four names refused and none to be left, a driver was in no name at all until a full log out,
-- though the fifth would have taken them. The two names more only while three places stay free.)
local function stuckWorld(who, others, refused)
	local w = world(5)
	w.frameStep = 1
	local c = who == "driver" and T.driver(w, ANITA, { netOnly = true, channels = others }) or T.rider(w, TESTCHAR, { channels = others })
	local C = chan(c)
	for i = 1, refused or C.CHK.PLACES do
		local name = C.Name(i)
		if name then w:disableChannel(name, function(x) return x == c end) end
	end
	w.refusedStays = true -- (as in the game: a leave of a refused name does nothing)
	T.settle(w, 40)
	if who == "driver" then c.W.SetDriving(true) else c.W.UI.Show("home") end
	return w, c, C
end

test("channel refused 2920: every name refuses and none can be left: never more than six in the list, and the last places stay free", function()
	for _, who in ipairs({ "driver", "rider" }) do for _, others in ipairs({ 5, 14, 16 }) do
		local w, c = stuckWorld(who, others)
		local most, full = 0, 0
		for _ = 1, 240 do
			w:advance(5)
			if who == "rider" and not c.W.UI.IsShown() then c.W.UI.Show("home") end
			local n = 0
			for _, name in ipairs(inNames(c)) do if not name:find("^wuberstop") then n = n + 1 end end -- (the stops have a limit of their own)
			most, full = math.max(most, n), math.max(full, #c.player.channels)
		end
		local tag = who .. ", " .. others .. " other channels: "
		ok(most >= 2, tag .. "the scene: more than one name was tried (" .. most .. ")")
		ok(most <= (others == 5 and 6 or 4), tag .. "names of the walk in the list at most: " .. most)
		ok(full <= 18, tag .. "channels in all at most: " .. full .. " of 20")
		T.clean(w)
	end end
end)

test("channel refused 2920: one refused name that cannot be left costs no seat, with few and with many other channels", function()
	for _, others in ipairs({ 5, 14 }) do
		local w, d, C = stuckWorld("driver", others, 1)
		w:advance(120)
		-- (3.0.0: a look at the refused name takes the standby name's seat for 15 s, every three minutes, and may fall on this moment: a
		-- leave of it is waited for up to CHK.LEAVE_WAIT s, tests/v300/keep_seat_test.lua)
		local held
		til(w, 20, function()
			held = {}
			for _, e in ipairs(d.player.channels) do if not e.deaf then held[e.name:lower()] = true end end
			return held[C.Name(2):lower()] and held[C.Name(3):lower()]
		end)
		ok(held[C.Name(2):lower()] and held[C.Name(3):lower()], others .. " other channels: the driver holds the next two names ("
			.. table.concat(inNames(d), ",") .. ")")
		eq(place(d), 2, others .. " other channels: and speaks on the second")
		T.clean(w)
		local w2, r, C2 = stuckWorld("rider", others, 1)
		w2:advance(120)
		eq(place(r), 2, others .. " other channels: the rider is on the second name")
		eq(r.env.GetChannelName(C2.Name(2)) > 0, true, others .. " other channels: and in it")
		T.clean(w2)
	end
end)

test("channel refused 300: a name whose leave did nothing counts again once it goes on giving something", function()
	local w = world(5)
	w.frameStep = 1
	local d, o = T.driver(w, ANITA, { netOnly = true }), T.driver(w, T.BEA, { netOnly = true })
	T.settle(w, 40)
	d.W.SetDriving(true) o.W.SetDriving(true)
	w:advance(60)
	local C, real = chan(d), w.leaveChannel
	local two = C.Name(2)
	w.leaveChannel = function(self, client, name, ...)
		if client == d and tostring(name):lower() == two:lower() then return end
		return real(self, client, name, ...)
	end
	local S = d.W.Mod("Net.ChannelSlots")
	S.noteLeft(two) -- (the leave went, and the game kept the name)
	C.nextAfter = function() return C.Name(3) end -- (the driver wants the third name beside the first now)
	local function has(name) for _, e in ipairs(d.player.channels) do if e.name:lower() == name:lower() then return true end end return false end
	-- others are heard there all the time: the driver is in it, so no third name is joined
	local third = 0
	for i = 1, 20 do
		w:inject("Passer By", "Q~1~~~~~~~3.0.0", "CHANNEL", nil, nil, two)
		w:advance(5)
		if has(C.Name(1)) and has(two) and has(C.Name(3)) then third = third + 1 end
	end
	eq(third, 0, "looks with three names of the walk")
	-- nothing comes from it any more after a leave: it takes no seat, and the next name is joined
	for _, e in ipairs(d.player.channels) do if e.name:lower() == two:lower() then e.deaf = true end end
	w.channels[two:lower()].members[d] = nil
	S.noteLeft(two)
	w:advance(60)
	ok(has(C.Name(3)), "the name after it is joined")
	T.clean(w)
end)

-- (2.9.20) Drivers of 2.6.5 to 2.9.19 who heard a 2.6.4 client hold the first name and WuberNet, nothing else (here: this code with
-- their switch on). A rider the first name gives nothing asks there once, and leaves it again (Net.ChannelSlots Mod.oldVisit).
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local function visitWorld(how, free, seed, old, new)
	local w = world(seed)
	w.frameStep = 1
	local v = { w = w, ds = {}, new = {}, joins = {}, sent = 0, visits = 0, inOld = 0 }
	local join, send = w.joinChannel, w.sendAddon
	local function seat(c) -- (a full first name: the join goes through, nothing is given or taken there)
		if how ~= "full" or c ~= v.r then return end
		for _, e in ipairs(c.player.channels) do
			if not e.pending and e.name:lower() == v.one then
				e.deaf = true
				if w.channels[v.one] then w.channels[v.one].members[c] = nil end
			end
		end
	end
	function w.joinChannel(self, c, name, ...)
		if c == v.r and v.open then
			v.joins[#v.joins + 1] = name:lower()
			if name:lower() == "wubernet" then v.visits = v.visits + 1 end
		end
		local a, b = join(self, c, name, ...)
		self:after(self.joinDelay + 0.001, function() seat(c) end, c, "seat")
		return a, b
	end
	function w.sendAddon(self, c, ...)
		seat(c)
		if c == v.r and v.open then v.sent = v.sent + 1 end
		return send(self, c, ...)
	end
	for i = 1, old + new do
		local d = Swarm.addClient(w, (({ "Ann", "Bea", "Cyd" })[i] or "Dri" .. string.char(96 + i)) .. " Lock", { driver = true, light = true })
		if i <= old then d.W.CHANNEL_OLD_ON = true else v.new[d] = true end
		v.ds[i] = d
	end
	v.r = Swarm.addClient(w, "Look Rider", { light = true, channels = 20 - free })
	v.one = chan(v.r).Name(1):lower()
	if how == "third" then -- (neither the first nor the second name lets her in)
		w:disableChannel(v.one, function(c) return c == v.r end)
		w:disableChannel(chan(v.r).Name(2), function(c) return c == v.r end)
	end
	if how == "refused" then w:disableChannel(v.one, function(c) return c == v.r end) end
	-- (later: the new drivers are refused there too, so they and she are on the second name, the old ones on the first)
	if how == "later" then w:disableChannel(v.one, function(c) return c == v.r or v.new[c] == true end) end
	T.settle(w, 40)
	for _, d in ipairs(v.ds) do d.W.SetDriving(true) end
	v.heard = function() -- (the old ones heard a 2.6.4 client lately)
		for i = 1, old do v.ds[i].W.Mod("Net.ChannelSlots").noteVersion("Someone-Else", "Q", {}) end
	end
	w:advance(20)
	v.heard()
	w:advance(60)
	v.open = true
	Swarm.setWindow(v.r, true)
	return v
end
-- s seconds go by: when she first listed a driver (v.first), how many she lists, whether she is on WuberNet
local function watchVisit(v, secs)
	for s = 1, secs do
		if s % 60 == 0 then v.heard() end
		v.w:advance(1)
		v.n, v.on = 0, false
		for _, d in ipairs(v.ds) do
			local x = v.r.W.drivers[d.W.Key(d.player.name)]
			if x and not x.told then v.n = v.n + 1 end
		end
		if v.n > 0 then v.first = v.first or s elseif v.first then v.none = (v.none or 0) + 1 end
		for _, e in ipairs(v.r.player.channels) do v.on = v.on or e.name:lower() == "wubernet" end
		if v.on then v.inOld = v.inOld + 1 end
	end
end

test("channel refused 2920: a rider the first name gives nothing finds the drivers of 2.6.5 to 2.9.19 within 25 s, and leaves WuberNet", function()
	for seed = 1, 3 do for _, how in ipairs({ "refused", "full" }) do for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld(how, free, seed, 2, 0)
		local tag = ("%s, %d free, seed %d: "):format(how, free, seed)
		watchVisit(v, 600)
		ok(v.first and v.first <= 25, tag .. "first driver after " .. tostring(v.first))
		eq(v.n, 2, tag .. "both are listed ten minutes later")
		eq(v.none, nil, tag .. "never nobody in between")
		eq(v.visits, 1, tag .. "WuberNet joined once")
		ok(v.inOld <= 15, tag .. "seconds on WuberNet: " .. v.inOld)
		eq(v.on, false, tag .. "and left")
		-- (a look round, every three minutes, holds another name for ten seconds: one that is on now is waited for)
		for _ = 1, 25 do if #inNames(v.r) > 1 then v.w:advance(1) end end
		eq(#inNames(v.r), 1, tag .. "her place is a name of the walk's again")
		T.clean(v.w)
	end end end
end)

test("channel refused 2920: a rider whom two names refuse and who lists nobody asks on WuberNet at once, with room for two names", function()
	for seed = 1, 4 do
		local v = visitWorld("third", 2, seed, 2, 0)
		watchVisit(v, 300)
		ok(v.first and v.first <= 12, "seed " .. seed .. ": first driver after " .. tostring(v.first))
		eq(v.n, 2, "seed " .. seed .. ": both are listed")
		eq(v.on, false, "seed " .. seed .. ": WuberNet is left")
		T.clean(v.w)
	end
end)

test("channel refused 2920: every join answered 30 s late: she comes back to the first name when its answer is there, and stays", function()
	for seed = 1, 3 do
		local v = visitWorld("fine", 2, seed, 0, 2)
		Swarm.setWindow(v.r, false)
		watchVisit(v, 200)
		v.w.numberEarly = true
		local join = v.w.joinChannel
		function v.w.joinChannel(self, c, name, ...)
			local was = self.joinDelay
			if c == v.r then self.joinDelay = 30 end
			local a, b = join(self, c, name, ...)
			self.joinDelay = was
			return a, b
		end
		Swarm.setWindow(v.r, true)
		local names, last, working = 0, nil, 0
		for _ = 1, 600 do
			v.w:advance(1)
			local is = v.r.W.CHANNEL:lower()
			if is ~= last then names, last = names + 1, is end
			for _, e in ipairs(v.r.player.channels) do if e.name:lower() == is and not e.pending and not e.deaf then working = working + 1 end end
		end
		eq(last, v.one, "seed " .. seed .. ": on the first name")
		ok(names <= 4, "seed " .. seed .. ": names one after the other: " .. names)
		ok(working >= 500, "seed " .. seed .. ": seconds in a name that works, of 600: " .. working)
		T.clean(v.w)
	end
end)

test("channel refused 2920: a fight while she waits: WuberNet is asked after it, with one free place too, and left", function()
	for _, how in ipairs({ "refused", "full" }) do for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld(how, free, 1, 2, 0)
		watchVisit(v, free == 2 and 0 or 12) -- (with room for two her visit begins as soon as she is on her name)
		v.w:enterCombat(v.r)
		watchVisit(v, free == 2 and 100 or 88)
		eq(v.visits, 0, how .. ", " .. free .. " free: WuberNet joined in the fight")
		v.w:leaveCombat(v.r)
		watchVisit(v, 120)
		ok(v.first and v.first <= 145, how .. ", " .. free .. " free: first driver after " .. tostring(v.first))
		eq(v.visits, 1, how .. ", " .. free .. " free: WuberNet joined once")
		eq(v.on, false, how .. ", " .. free .. " free: and left")
		T.clean(v.w)
	end end
end)

test("channel refused 2920: with one updated driver open she visits WuberNet once at most, with room for one name too when the first name refused her; nor does a rider the first name lets in", function()
	for _, how in ipairs({ "refused", "full" }) do for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld(how, free, 1, 1, 1)
		watchVisit(v, 300)
		ok(v.first and v.first <= 25, how .. ", " .. free .. " free: first driver after " .. tostring(v.first))
		-- (2.9.21: with one place too, few drivers count like none. 3.0.0: in a full first name she asks once although she lists
		-- somebody, so she finds out that it is silent)
		eq(v.visits, 1, how .. ", " .. free .. " free: WuberNet joined")
		eq(v.on, false, how .. ", " .. free .. " free: and left")
		T.clean(v.w)
	end end
	for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld("fine", free, 1, 0, 0)
		watchVisit(v, 1300)
		eq(v.visits, 0, "nobody open, in the first name, " .. free .. " free: WuberNet joined")
		T.clean(v.w)
	end
end)

test("channel refused 2920: nobody open: the question on WuberNet comes every five minutes, once an hour with one free place, and costs few joins", function()
	-- (2.9.19 in the same hour: joins, messages. With two places she may join six times more: at ten minutes from one question
	-- to the next it was as many as in 2.9.19, but a driver who opened after her question was found that much later, and nobody who
	-- updates may stop seeing drivers. Few riders are in that place: refused by the first name, and nobody listed. Four messages
	-- more: three questions in a visit that nobody answers. And the refused first name is asked again, every ten minutes in the end: 9
	-- to 12 times in this hour by the waits' spread, a join the game answers at once, with no message. Most drivers speak there, and
	-- no look at another name is given up for it, or a driver there would be found later than in 2.9.19)
	for _, c in ipairs({ { "refused", 2, 29, 105 }, { "refused", 1, 6, 57 }, { "full", 2, 37, 114 }, { "full", 1, 14, 67 } }) do
		local v = visitWorld(c[1], c[2], 1, 0, 0)
		watchVisit(v, 3600)
		local tag = c[1] .. ", " .. c[2] .. " free: "
		ok(v.visits >= 1 and v.visits <= (c[2] == 1 and 1 or 12), tag .. "visits " .. v.visits)
		ok(v.inOld <= v.visits * 30, tag .. "seconds on WuberNet: " .. v.inOld)
		eq(v.on, false, tag .. "left")
		ok(#v.joins <= c[3] + (c[2] == 1 and 0 or c[1] == "refused" and 14 or 6), tag .. "joins " .. #v.joins .. ", 2.9.19 " .. c[3])
		local first, others = 0, 0
		for _, l in ipairs(v.joins) do if l == v.one then first = first + 1 elseif l ~= "wubernet" then others = others + 1 end end
		ok(c[1] ~= "refused" or first <= 12, tag .. "of these the first name " .. first)
		ok(others <= 25, tag .. "of these names she looks at " .. others)
		ok(v.sent <= c[4] + 4, tag .. "messages " .. v.sent .. ", 2.9.19 " .. c[4])
		T.clean(v.w)
	end
end)

test("channel refused 2920: a driver of 2.6.5 to 2.9.19 who opens after her question is found at the next one, five minutes later", function()
	for _, how in ipairs({ "refused", "full" }) do
		local v = visitWorld(how, 2, 1, 2, 0)
		for _, d in ipairs(v.ds) do d.W.SetDriving(false) end
		watchVisit(v, 60)
		eq(v.first, nil, how .. ": setup: nobody is open at her first question")
		for _, d in ipairs(v.ds) do d.W.SetDriving(true) end
		watchVisit(v, 300)
		ok(v.first and v.first <= 270, how .. ": found after the driver opened, s: " .. tostring(v.first))
		eq(v.n, 2, how .. ": both are listed")
		eq(v.visits, 2, how .. ": WuberNet joined")
		eq(v.on, false, how .. ": and left")
		T.clean(v.w)
	end
end)

test("channel refused 2920: the window shut before an answer and opened again a minute later: she asks again soon, not five minutes later", function()
	for seed = 1, 3 do for _, how in ipairs({ "refused", "full" }) do for _, at in ipairs(how == "full" and { 16, 17 } or { 5, 6 }) do
		local v = visitWorld(how, 2, seed, 2, 0)
		local tag = ("%s, seed %d, shut after %d s: "):format(how, seed, at)
		watchVisit(v, at)
		eq(v.visits, 1, tag .. "setup: her visit has begun")
		Swarm.setWindow(v.r, false)
		watchVisit(v, 60)
		eq(v.on, false, tag .. "WuberNet is left meanwhile")
		if not v.first then -- (an answer may still have come by whisper)
			Swarm.setWindow(v.r, true)
			watchVisit(v, 200)
			ok(v.inOld <= 20, tag .. "seconds on WuberNet in both visits: " .. v.inOld)
			ok(v.first and v.first <= 35, tag .. "a driver after so many s with the window open again: " .. tostring(v.first))
			eq(v.on, false, tag .. "and WuberNet is left again")
		end
		T.clean(v.w)
	end end end
end)

test("channel refused 2920: opening and shutting the window again and again makes a few visits more, no storm", function()
	for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld("refused", free, 1, 0, 0)
		for _ = 1, 10 do
			Swarm.setWindow(v.r, true)
			watchVisit(v, 17)
			Swarm.setWindow(v.r, false)
			watchVisit(v, 43)
		end
		-- (every five minutes, and three more with two places; the window opens ten times)
		ok(v.visits >= 1 and v.visits <= (free == 1 and 2 or 5), free .. " free: visits in ten minutes: " .. v.visits)
		eq(v.on, false, free .. " free: and left")
		ok(v.inOld <= v.visits * 18, free .. " free: seconds on WuberNet: " .. v.inOld)
		T.clean(v.w)
	end
end)

-- Her questions on WuberNet: with a request id (a few drivers answer by whisper), and without (every driver there says their D).
local function askedOld(v)
	local cold, plain = 0, 0
	for _, e in ipairs(v.w.addonLog) do
		if e.from == v.r.player.name and tostring(e.channel):lower() == "wubernet" and e.text:find("Q~", 1, true) then
			if select(2, e.text:gsub("~%w%w%w%w$", "")) > 0 then cold = cold + 1 else plain = plain + 1 end
		end
	end
	return cold, plain
end

test("channel refused 2920: the drivers have given their whispers to others: she asks them all, and lists them in the same visit", function()
	for _, how in ipairs({ "refused", "full" }) do for _, free in ipairs({ 2, 1 }) do for _, late in ipairs({ false, true }) do
		local v = visitWorld(how, free, 1, 2, 0)
		local tag = ("%s, %d free%s: "):format(how, free, late and ", they answered somebody just before she came" or "")
		for _, d in ipairs(v.ds) do
			local M = d.W.Mod("Net.ChannelSlots")
			M.coldGiven = function() return M.K.COLD_BUDGET, {} end
		end
		watchVisit(v, 12)
		if late then for _, d in ipairs(v.ds) do d.W.Mod("Net.ChannelSlots").bridgeAnswer("WuberNet") end end
		watchVisit(v, 280)
		ok(v.first and v.first <= (late and 45 or 32), tag .. "a driver after so many s: " .. tostring(v.first))
		eq(v.n, 2, tag .. "both listed at the end")
		eq(v.visits, 1, tag .. "WuberNet joined")
		eq(v.on, false, tag .. "and left")
		T.clean(v.w)
	end end end
end)

test("channel refused 2920: how often she asks there: once when a driver answers; with nobody there twice, three times with one free place", function()
	for _, c in ipairs({ { 2, 2, "0 1" }, { 2, 0, "0 2" }, { 1, 2, "1 0" }, { 1, 0, "1 2" } }) do
		local v = visitWorld("refused", c[1], 1, c[2], 0)
		watchVisit(v, 200)
		local cold, plain = askedOld(v)
		local tag = c[1] .. " free, " .. c[2] .. " drivers: "
		eq(cold .. " " .. plain, c[3], tag .. "her questions to a few and to all")
		ok(v.inOld <= 30, tag .. "seconds on WuberNet: " .. v.inOld)
		T.clean(v.w)
	end
end)

-- A rider the first name refuses, on the second one with its drivers; from then on (v.watch) they name the third, whose join
-- the game answers after so many s (once: only the first of them).
local function thirdWorld(answer, seed, once)
	local v = visitWorld("refused", 6, seed or 1, 0, 2)
	local w = v.w
	w.numberEarly = true -- (as in the game: a joined name has its number at once)
	v.two, v.three = chan(v.r).Name(2):lower(), chan(v.r).Name(3):lower()
	local join = w.joinChannel
	function w.joinChannel(self, c, name, ...)
		local was = self.joinDelay
		if c == v.r and (name:lower() == v.three or v.all) then
			self.joinDelay = answer
			if once then answer = was end
		end
		local a, b = join(self, c, name, ...)
		self.joinDelay = was
		return a, b
	end
	watchVisit(v, 30)
	eq(v.n, 2, "setup: she lists both")
	eq(v.r.W.CHANNEL:lower(), v.two, "setup: on the second name")
	v.moves, v.on3 = 0, 0
	function v.watch(secs)
		for _ = 1, secs do
			for _, d in ipairs(v.ds) do v.r.W.Mod("Net.ChannelSlots").noteNamed(d.W.Key(d.player.name), 3) end
			local was = v.r.W.CHANNEL:lower()
			w:advance(1)
			local is = v.r.W.CHANNEL:lower()
			if is ~= was then v.moves = v.moves + 1 end
			if is == v.three then v.on3 = v.on3 + 1 end
		end
	end
	return v
end

test("channel refused 2920: a name whose join the game never answers: back on the one that works after 20 s, and hardly there again", function()
	for seed = 1, 3 do
		local v = thirdWorld(1e9, seed)
		v.watch(10)
		eq(v.r.W.CHANNEL:lower(), v.three, "setup: she follows the drivers")
		v.watch(25)
		eq(v.r.W.CHANNEL:lower(), v.two, "back on the second name")
		ok(place(v.r) == 2 and v.r.W.OnNetwork(), "and in it")
		ok(v.on3 <= 30, "seconds on the name that never answers: " .. v.on3)
		v.watch(1500)
		ok(v.moves <= 4, "changes of the name in 25 minutes: " .. v.moves)
		ok(v.on3 <= 50, "seconds there in 25 minutes: " .. v.on3)
		T.clean(v.w)
	end
end)

test("channel refused 2920: a join answered late is only slow: she stays there; one answered after 25 s makes no to and fro", function()
	for _, after in ipairs({ 0.3, 5, 8, 12, 18 }) do
		local v = thirdWorld(after)
		v.watch(120)
		eq(v.moves, 1, after .. " s: changes of the name")
		eq(v.r.W.CHANNEL:lower(), v.three, after .. " s: on the name the drivers say")
		T.clean(v.w)
	end
	for _, once in ipairs({ true, false }) do
		local v = thirdWorld(25, 1, once)
		v.watch(900) -- (nobody speaks on the third name here: after ten minutes there it is deaf by the older rule)
		local tag = once and "25 s the first time: " or "25 s each time: "
		ok(v.moves <= (once and 3 or 4), tag .. "changes of the name in 15 minutes: " .. v.moves)
		eq(v.r.W.CHANNEL:lower(), v.three, tag .. "where she is in the end") -- (3.0.0: also when every join takes that long: let in once, she keeps the place and asks for no other join)
		ok(v.r.W.OnNetwork(), tag .. "and in it")
		T.clean(v.w)
	end
end)

test("channel refused 2920: a name whose join is never answered, and no other name gave her own words back: on to the next one after 40 s", function()
	-- (when a name gave them back she waits 20 s, the test above. With none it can be the whole game that is slow, and a name left
	-- after 20 s would have let her in at 30: K.JOIN_NONE_ALL. 2.9.19 stayed there for good)
	for seed = 1, 3 do
		local v = thirdWorld(1e9, seed)
		v.r.W.Mod("Net.ChannelSlots").K.DEAF_SEEN = 1
		v.watch(50)
		ok(v.on3 >= 15 and v.on3 <= 46, "seed " .. seed .. ": seconds on the name that never answers: " .. v.on3)
		ok(v.r.W.CHANNEL:lower() ~= v.three, "seed " .. seed .. ": not there any more")
		ok(place(v.r) ~= nil and v.r.W.OnNetwork(), "seed " .. seed .. ": in a name that works")
		T.clean(v.w)
	end
end)

test("channel refused 2920: the game answers no join at all, or every one late: few joins, slower each time", function()
	-- (joins of the walk's names, the looks into other names included: 13 before 2.9.20, when she stayed on the third name)
	for _, answer in ipairs({ 1e9, 25, 60 }) do
		local v = thirdWorld(answer)
		v.r.W.Mod("Net.ChannelSlots").K.DEAF_SEEN, v.all, v.joins = 1, true, {}
		v.watch(900)
		local n, C = 0, chan(v.r)
		for _, l in ipairs(v.joins) do if C.indexOf(l) then n = n + 1 end end
		ok(n <= 20, answer .. " s: joins in 15 minutes: " .. n)
		ok(v.moves <= 10, answer .. " s: changes of the name in 15 minutes: " .. v.moves)
		if answer < 100 then ok(place(v.r) ~= nil and v.r.W.OnNetwork(), answer .. " s: and she is in a name") end
		T.clean(v.w)
	end
end)

test("channel refused 2920: a rider on the second name lists its drivers and, soon, those of 2.6.5 to 2.9.19 on the first", function()
	for seed = 1, 3 do for _, late in ipairs({ false, true }) do
		local v = visitWorld("later", 2, seed, 2, 1)
		local tag = ("seed %d%s: "):format(seed, late and ", they answered somebody just before she came" or "")
		watchVisit(v, 3)
		if late then for i = 1, 2 do v.ds[i].W.Mod("Net.ChannelSlots").bridgeAnswer("WuberNet") end end
		watchVisit(v, late and 27 or 15)
		eq(v.n, 3, tag .. "drivers listed")
		watchVisit(v, 3570)
		eq(v.visits, 1, tag .. "WuberNet joined in an hour")
		ok(v.inOld <= (late and 28 or 15), tag .. "seconds on WuberNet: " .. v.inOld)
		eq(v.on, false, tag .. "and left")
		local cold, plain = askedOld(v)
		ok(cold == 0 and plain <= (late and 2 or 1), tag .. "questions there: " .. cold .. " " .. plain)
		eq(v.n, 3, tag .. "listed an hour later")
		T.clean(v.w)
	end end
end)

test("channel refused 2920: the drivers of 2.6.5 to 2.9.19 found in the visit stay listed while the window is open, with no second visit", function()
	for seed = 1, 3 do
		local v = visitWorld("later", 2, seed, 8, 12)
		watchVisit(v, 20)
		local low, at = 99, nil
		for s = 21, 900 do
			if s % 60 == 0 then v.heard() end
			v.w:advance(1)
			local n = 0
			for i = 1, 8 do if v.r.W.drivers[v.ds[i].W.Key(v.ds[i].player.name)] then n = n + 1 end end
			if n < low then low, at = n, s end
		end
		eq(low, 8, "seed " .. seed .. ": the fewest of them listed in 15 minutes, first after " .. tostring(at) .. " s")
		eq(v.visits, 1, "seed " .. seed .. ": WuberNet joined")
		T.clean(v.w)
	end
end)

test("channel refused 2920: no visit to WuberNet beside five drivers with room for one name, on the first name, or a second time within the hour", function()
	local v = visitWorld("later", 1, 1, 0, 5)
	watchVisit(v, 600)
	eq(v.visits .. " " .. v.n, "0 5", "one free: visits, drivers listed")
	T.clean(v.w)
	v = visitWorld("fine", 2, 1, 0, 2)
	watchVisit(v, 600)
	eq(v.visits .. " " .. v.n, "0 2", "on the first name: visits, drivers listed")
	T.clean(v.w)
	v = visitWorld("later", 2, 1, 0, 2)
	for _ = 1, 20 do
		Swarm.setWindow(v.r, true)
		watchVisit(v, 60)
		Swarm.setWindow(v.r, false)
		watchVisit(v, 60)
	end
	eq(v.visits, 1, "the window opened twenty times in 40 minutes: visits")
	eq(v.on, false, "and left")
	T.clean(v.w)
end)

-- 2.9.21: a rider with one place and few drivers visits too. A single row that leads to nobody (a driver who answers no question) kept her
-- from the drivers on WuberNet: the visit was for a rider who lists nobody at all.
local function stray(v)
	local w, name = v.w, "Stray Lock"
	w:addBot(name, { spot = "Ratchet" })
	w:inject(name, "D~1~Ratchet~1413~500~500~6000~~open~1~0~~" .. v.r.W.VERSION .. "~~~~Stormrage", "WHISPER", v.r)
	w:advance(1)
	return function() return v.r.W.drivers[v.r.W.Key(name)] ~= nil end
end
test("minute 2921: a rider with one place and few drivers visits WuberNet too: one stray row does not keep her from the drivers there", function()
	-- (four: some of them answer no question with a request id, so the visit asks again without one, listing somebody or not)
	for _, how in ipairs({ "refused", "third" }) do for seed = 1, 3 do
		local v = visitWorld(how, 1, seed, 4, 0)
		local listed, tag = stray(v), how .. ", seed " .. seed .. ": "
		ok(listed(), tag .. "setup: the stray row is listed")
		local all, lost
		for s = 1, 120 do
			watchVisit(v, 1)
			if v.n == 4 then all = all or s end
			lost = lost or not listed() or all and v.n < 4
		end
		ok(all and all <= 30, tag .. "all four drivers there listed after " .. tostring(all) .. " s")
		eq(v.visits, 1, tag .. "WuberNet joined")
		ok(not lost, tag .. "nobody she lists is lost by it")
		eq(v.on, false, tag .. "WuberNet is left")
		ok(v.inOld <= 15, tag .. "seconds away from her own name: " .. v.inOld)
		T.clean(v.w)
	end end
	-- (two there: she still has few after it, and does not go again within the hour)
	local v = visitWorld("refused", 1, 1, 2, 0)
	stray(v)
	watchVisit(v, 1200)
	eq(v.visits .. " " .. v.n, "1 2", "two drivers there, twenty minutes: visits, drivers listed")
	ok(v.inOld <= 26, "seconds away from her own name: " .. v.inOld)
	T.clean(v.w)
end)

-- (WuberNet is the rider's only place then: a fight that begins in the visit keeps them off their own name until it is over.)
test("minute 2921: that visit never begins while a ride is asked for or on, ends when one is asked for, and comes after the ride", function()
	for _, at in ipairs({ 8, 17 }) do -- (before the visit would begin, and in it)
		local v = visitWorld("refused", 1, 2, 2, 1)
		local drv
		for d in pairs(v.new) do drv = d end
		watchVisit(v, at)
		eq(v.on, at == 17, "setup: on WuberNet when the ride is asked for")
		ok(v.r.W.drivers[drv.W.Key(drv.player.name)], "setup: the driver of the own name is listed")
		v.r.W.RequestRide(drv.W.Key(drv.player.name))
		ok(v.r.W.RideActive(), "setup: a ride is asked for")
		watchVisit(v, 8) -- (the next look, K.TICK, ends the visit)
		for _, q in pairs(drv.W.incoming or {}) do drv.W.AcceptRequest(q.id, 30) end
		local inRide = 0
		for _ = 1, 60 do
			watchVisit(v, 1)
			if v.on and v.r.W.RideActive() then inRide = inRide + 1 end
		end
		eq(inRide, 0, "asked at " .. at .. " s: seconds on WuberNet in the ride")
		eq(v.r.W.ride.state, "accepted", "asked at " .. at .. " s: the driver's answer came, and the ride is on")
		if at == 8 then
			eq(v.visits, 0, "and no visit")
			v.r.W.CancelRide()
			watchVisit(v, 40)
			eq(v.visits, 1, "it comes when the ride is over")
		end
		T.clean(v.w)
	end
end)

-- (With an empty list a rider visits also in a ride; a visit begun for few drivers ends with the ride all the same.)
test("300 one seat: a visit for more drivers ends when a ride is asked for, also when the list is empty then", function()
	local v = visitWorld("refused", 1, 2, 2, 1)
	local W, drv = v.r.W, nil
	for d in pairs(v.new) do drv = d end
	watchVisit(v, 17)
	eq(v.on, true, "setup: on WuberNet when the ride is asked for")
	W.RequestRide(drv.W.Key(drv.player.name))
	ok(W.RideActive(), "setup: a ride is asked for")
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	setmetatable(W.drivers, { __newindex = function() end }) -- (nobody is listed any more)
	local inRide = 0
	for i = 1, 18 do
		watchVisit(v, 1)
		if i > 8 and v.on and W.RideActive() then inRide = inRide + 1 end
	end
	eq(next(W.drivers), nil, "setup: the list stays empty")
	eq(inRide, 0, "seconds on WuberNet in the ride, after the next look (K.TICK)")
	T.clean(v.w)
end)

test("lists 300: a ride that began before the question on WuberNet had gone: it is asked soon after the ride, not five minutes later", function()
	for seed = 1, 2 do
		local v = visitWorld("refused", 1, seed, 2, 1)
		local tag, drv = "seed " .. seed .. ": "
		for d in pairs(v.new) do drv = d end
		local function asked()
			for _, e in ipairs(v.w.addonLog) do if e.from == "Look Rider" and tostring(e.channel):lower() == "wubernet" then return true end end
			return false
		end
		for _ = 1, 40 do if v.visits > 0 then break end watchVisit(v, 1) end
		eq(v.visits, 1, tag .. "setup: the visit has begun")
		eq(asked(), false, tag .. "setup: no question yet")
		v.r.W.RequestRide(drv.W.Key(drv.player.name))
		ok(v.r.W.RideActive(), tag .. "setup: a ride is asked for")
		watchVisit(v, 20)
		eq(v.on, false, tag .. "WuberNet is left for it")
		eq(asked(), false, tag .. "setup: still no question")
		v.r.W.CancelRide()
		local at
		for s = 1, 400 do
			watchVisit(v, 1)
			if asked() then at = s break end
		end
		ok(at and at <= 60, tag .. "asked there so many s after the ride: " .. tostring(at))
		T.clean(v.w)
	end
end)

test("channel refused 2920: a rider who knows many drivers of other days: her question on the channel goes before her whispers to them", function()
	for seed = 1, 3 do
		local v = visitWorld("fine", 2, seed, 0, 2)
		Swarm.setWindow(v.r, false)
		local seen = v.r.W.db.seenDrivers or {}
		v.r.W.db.seenDrivers = seen
		for i = 1, 16 do
			local name = "Gone" .. string.char(96 + i) .. " Lock"
			seen[v.r.W.Key(name)] = { name = name, addr = name, at = v.r.env.time() - i }
		end
		v.r = v.w:reload(v.r)
		v.r.W.UI = v.r.W.UI or {}
		v.r.W.UI = v.r.W.UI or {}
		v.r.W.UI.IsShown = function() return v.r.swarmWindow == true end
		v.r.swarmWindow = false
		v.w:advance(200)
		local from, first, whispers = #v.w.addonLog, nil, 0
		Swarm.setWindow(v.r, true)
		for s = 1, 40 do
			v.w:advance(1)
			for i = from + 1, #v.w.addonLog do
				local e = v.w.addonLog[i]
				if e.from == v.r.player.name and e.text:find("Q~", 1, true) then
					if e.chatType == "WHISPER" then whispers = whispers + 1 else first = first or s end
				end
			end
			from = #v.w.addonLog
		end
		ok(whispers >= 8, "seed " .. seed .. ": setup: she whispers to those she knows: " .. whispers)
		ok(first and first <= 6, "seed " .. seed .. ": her first question on the channel after so many s: " .. tostring(first))
		T.clean(v.w)
	end
end)

test("channel refused 2920: a rider who turns driver in the middle of the visit leaves WuberNet, and is no rider in a visit any more", function()
	for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld("refused", free, 1, 0, 0)
		watchVisit(v, 18)
		eq(v.visits, 1, free .. " free: setup: her visit has begun")
		v.r.W.SetDriving(true)
		local M = v.r.W.Mod("Net.ChannelSlots")
		if M.role() == "driver" then
			watchVisit(v, 30)
			eq(v.on, false, free .. " free: WuberNet is left")
			ok(place(v.r) ~= nil and v.r.W.OnNetwork(), free .. " free: in a name of the walk's")
		end
		T.clean(v.w)
	end
end)

test("channel refused 2920: a WuberNet that refuses her too is asked once, not again after a /reload, and she keeps her name", function()
	for _, free in ipairs({ 2, 1 }) do
		local v = visitWorld("refused", free, 1, 0, 0)
		v.w:disableChannel("WuberNet", function(c) return c == v.r end)
		watchVisit(v, 900)
		eq(v.visits, 1, free .. " free: WuberNet joined")
		eq(#inNames(v.r), 1, free .. " free: she is in a name of the walk's")
		v.r = v.w:reload(v.r)
		v.r.W.UI = v.r.W.UI or {}
		v.r.W.UI = v.r.W.UI or {}
		v.r.W.UI.IsShown = function() return v.r.swarmWindow == true end
		Swarm.setWindow(v.r, true)
		watchVisit(v, 300)
		eq(v.visits, 1, free .. " free: and not again after a /reload")
		eq(#inNames(v.r), 1, free .. " free: in a name of the walk's after it too")
		T.clean(v.w)
	end
end)

-- (2.9.20) The first name is full for a while in the evening: it refuses a rider and lets the next one in a minute later. She asks it
-- again from her second seat, keeps what she has meanwhile, and keeps the first name when it lets her in (Net.ChannelSlots lookHome).
test("channel refused 2920: a first name that refused a rider and lets riders in again: she is in it within two minutes, loses no driver by it and stays", function()
	for seed = 1, 3 do
		local v = visitWorld("later", 3, seed, 3, 2)
		local tag = "seed " .. seed .. ": "
		watchVisit(v, 20)
		eq(place(v.r), 2, tag .. "refused: on the second name")
		v.w:disableChannel(v.one, function(c) return v.new[c] == true end)
		local inOne, off, least, later = nil, 0, 9, 9
		for s = 1, 600 do
			watchVisit(v, 1)
			local on1, on2 = false, false
			for _, e in ipairs(v.r.player.channels) do
				local l = e.name:lower()
				if l == v.one and not e.pending and not e.deaf then on1 = true end
				if l == chan(v.r).Name(2):lower() then on2 = true end
			end
			if on1 then inOne = inOne or s elseif inOne then off = off + 1 end
			if s > 10 and s <= 300 then least = math.min(least, v.n) elseif s > 300 then later = math.min(later, v.n) end
			if not on1 then ok(on2, tag .. s .. " s: the second name is kept until the first one lets her in") end
		end
		ok(inOne and inOne <= 120, tag .. "in the first name after " .. tostring(inOne))
		eq(off, 0, tag .. "seconds out of it afterwards")
		eq(least, 5, tag .. "drivers listed at least in the first five minutes, those of both names")
		ok(later >= 3, tag .. "drivers listed at least after that: " .. later)
		T.clean(v.w)
	end
end)

test("channel refused 2920: how often the first name is asked again: few joins, none on a ride, with room for one name or with the window shut, one after a /reload", function()
	local function count(v, secs, each)
		v.joins = {}
		for _ = 1, secs do if each then each() end watchVisit(v, 1) end
		local n = 0
		for _, l in ipairs(v.joins) do if l == v.one then n = n + 1 end end
		return n
	end
	local v = visitWorld("later", 3, 1, 1, 6)
	watchVisit(v, 5)
	local n = count(v, 600)
	ok(n >= 4 and n <= 6, "in ten minutes: " .. n)
	local hour = count(v, 1800)
	ok(hour <= 5, "in the next half an hour: " .. hour)
	eq(place(v.r), 2, "she speaks on the second name all along")
	v.r.W.RideActive = function() return true end
	eq(count(v, 600), 0, "on a ride")
	v.r.W.RideActive = function() return false end
	Swarm.setWindow(v.r, false)
	eq(count(v, 100), 0, "with the window shut")
	v.r = v.w:reload(v.r)
	v.r.W.UI = v.r.W.UI or {}
	v.r.W.UI.IsShown = function() return v.r.swarmWindow == true end
	Swarm.setWindow(v.r, true)
	n = count(v, 15)
	ok(n >= 1 and n <= 2, "in the first 15 s after a /reload: " .. n)
	eq(place(v.r), 2, "and on the second name")
	T.clean(v.w)
	v = visitWorld("later", 1, 1, 1, 6)
	watchVisit(v, 30)
	n = count(v, 600)
	ok(n <= 1, "with room for one name: " .. n)
	T.clean(v.w)
end)

test("channel refused 2920: the first name refuses her and stays in the list, the next one never answers: in a name with drivers within half a minute, for a quarter of an hour", function()
	for seed = 1, 3 do for _, silent in ipairs({ 2, 3 }) do
		local v = visitWorld("later", 6, seed, 2, 2)
		Swarm.setWindow(v.r, false)
		v.w:advance(200)
		v.r = v.w:reload(v.r)
		v.r.W.UI = v.r.W.UI or {}
		v.r.W.UI.IsShown = function() return v.r.swarmWindow == true end
		local w, dead = v.w, chan(v.r).Name(silent):lower()
		w:disableChannel(v.one, function(c) return c.player == v.r.player end)
		w.numberEarly, w.refusedStays = true, true
		local join, leave = w.joinChannel, w.leaveChannel
		function w.joinChannel(self, c, name, ...)
			local was = self.joinDelay
			if c.player == v.r.player and name:lower() == dead then self.joinDelay = 1e9 end
			local a, b = join(self, c, name, ...)
			self.joinDelay = was
			return a, b
		end
		function w.leaveChannel(self, c, name, ...) -- (nor can the silent one be left)
			if c.player == v.r.player then
				for _, e in ipairs(c.player.channels) do if e.name:lower() == tostring(name):lower() and e.pending then return end end
			end
			return leave(self, c, name, ...)
		end
		w:advance(5)
		Swarm.setWindow(v.r, true)
		local out, later, listed, steps, on = 0, 0, 0, 0, nil
		v.joins = {}
		for s = 1, 900 do
			if silent == 3 and s <= 60 then for _, d in ipairs(v.ds) do v.r.W.Mod("Net.ChannelSlots").noteNamed(d.W.Key(d.player.name), 3) end end
			watchVisit(v, 1)
			local is, really = v.r.W.CHANNEL:lower(), false
			for _, e in ipairs(v.r.player.channels) do if e.name:lower() == is and not e.pending and not e.deaf then really = true end end
			if not really then out, later = out + 1, later + (s > 60 and 1 or 0) end
			if s > 60 and is ~= on then steps = steps + 1 end
			on = is
			if v.n > 0 then listed = listed + 1 end
		end
		local tag = ("seed %d, name %d never answers: "):format(seed, silent)
		ok(out <= 60, tag .. "seconds in no channel, of 900: " .. out)
		-- (each step to another name costs a second or two: the one she is on is left before the next one is joined. Three steps at most: the
		-- first look round, and ten minutes later the next one and the way back)
		ok(steps <= 3, tag .. "steps to another name after the first minute: " .. steps)
		ok(later <= steps + 1, tag .. "seconds in no channel after the first minute: " .. later .. ", steps: " .. steps)
		ok(listed >= 850, tag .. "seconds with a driver listed: " .. listed)
		local asked = 0
		for _, l in ipairs(v.joins) do if l == v.one then asked = asked + 1 end end
		ok(asked >= 3 and asked <= 12, tag .. "the first name is asked again though it stays in the list: " .. asked .. " times")
		T.clean(w)
	end end
end)

-- As the game's logs of 25 Dec 2026 show it: the refused name keeps its place in the list, a leave does nothing, and it is still
-- there after a /reload, marked by the list's third value. No log shows whether the game answers a second join of it (w.refusedAgain).
local function reloaded(v)
	v.r = v.w:reload(v.r)
	v.r.W.UI = v.r.W.UI or {}
	v.r.W.UI.IsShown = function() return v.r.swarmWindow == true end
end
local function entryOf(c, name)
	for _, e in ipairs(c.player.channels) do if e.name:lower() == name:lower() then return e end end
end
test("channel refused 2920: a refused name still in the list after a /reload is not taken for joined: on the second name within 10 s, with its drivers", function()
	for seed = 1, 3 do for _, again in ipairs({ true, false }) do
		local tag = ("seed %d, a second join %s: "):format(seed, again and "answered" or "not answered")
		local v = visitWorld("later", 6, seed, 2, 2)
		v.w.numberEarly, v.w.refusedStays, v.w.refusedAgain = true, true, again
		Swarm.setWindow(v.r, false)
		v.w:advance(200) -- (every name of the first look is left)
		Swarm.setWindow(v.r, true)
		watchVisit(v, 30)
		local e = entryOf(v.r, v.one)
		ok(e and e.stays, tag .. "the scene: refused, and still in the list")
		eq(place(v.r), 2, tag .. "the scene: on the second name")
		local list, third = { v.r.env.GetChannelList() }, nil
		for i = 1, #list, 3 do if tostring(list[i + 1]):lower() == v.one then third = list[i + 2] end end
		eq(third, true, tag .. "the scene: marked in the list")
		reloaded(v)
		ok(entryOf(v.r, v.one) ~= nil, tag .. "the scene: there after the /reload too")
		v.w:advance(3)
		v.joins = {}
		Swarm.setWindow(v.r, true)
		local worked, off = nil, 0
		for s = 1, 300 do
			watchVisit(v, 1)
			local now_ = entryOf(v.r, v.r.W.CHANNEL)
			local really = now_ ~= nil and not now_.pending and not now_.deaf and v.r.W.OnNetwork() == true
			if really then worked = worked or s elseif worked then off = off + 1 end
		end
		ok(worked and worked <= 10, tag .. "in a name that works after " .. tostring(worked))
		eq(off, 0, tag .. "seconds out of it afterwards")
		ok(v.n >= 2, tag .. "the drivers of the second name are listed: " .. tostring(v.n))
		local asked = 0
		for _, l in ipairs(v.joins) do if l == v.one then asked = asked + 1 end end
		ok(asked >= 1 and asked <= 6, tag .. "the first name is asked " .. asked .. " times in five minutes")
		-- The first name lets riders in now. She asks it every ten minutes by then, up to 800 s apart: in it again when the game
		-- answers a second join of a name in the list, and never taken for it when the game does not.
		v.w:disableChannel(v.one, function(c) return v.new[c] == true end)
		local inOne, on1 = nil, 0
		for x = 1, 900 do
			watchVisit(v, 1)
			local first = entryOf(v.r, v.one)
			if first and not first.pending and not first.deaf then inOne = inOne or x end
			if place(v.r) == 1 and not inOne then on1 = on1 + 1 end
		end
		eq(inOne ~= nil, again, tag .. "in the first name again (" .. tostring(inOne) .. " s)")
		eq(on1, 0, tag .. "seconds on the first name while it gives her nothing")
		ok(v.n >= 2, tag .. "drivers listed in the end: " .. tostring(v.n))
		T.clean(v.w)
	end end
end)

test("channel refused 2920: a driver's own names in the list after a /reload are what they were", function()
	local w = world(1)
	w.refusedStays = true
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(60)
	eq(place(d), 1, "on the first name")
	local two = w:reload(d)
	local joins = watchJoins(w, ANITA)
	w:advance(30)
	eq(place(two), 1, "and after the /reload")
	eq(#joins, 0, "with no join")
	T.clean(w)
end)

test("channel refused 2920: every join answered 70 s late: the names left meanwhile are hers again, and she finds the drivers", function()
	for seed = 1, 3 do
		local v = visitWorld("fine", 2, seed, 0, 2)
		Swarm.setWindow(v.r, false)
		watchVisit(v, 800)
		eq(v.n, 0, "setup: nobody listed any more")
		v.w.numberEarly = true
		local join = v.w.joinChannel
		function v.w.joinChannel(self, c, name, ...)
			local was = self.joinDelay
			if c == v.r then self.joinDelay = 70 end
			local a, b = join(self, c, name, ...)
			self.joinDelay = was
			return a, b
		end
		v.first = nil
		Swarm.setWindow(v.r, true)
		watchVisit(v, 600)
		ok(v.first and v.first <= 240, "seed " .. seed .. ": first driver after " .. tostring(v.first))
		eq(v.r.W.CHANNEL:lower(), v.one, "seed " .. seed .. ": on the first name")
		T.clean(v.w)
	end
end)
