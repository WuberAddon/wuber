-- Many riders who open Wuber in the same few seconds (2.9.17, Net.ChannelSlots coldPublic, coldHold): the drivers' few
-- whispers do not reach them all, so one driver answers on the name for everybody, soon, and says it again for who comes later;
-- a rider who hears others ask waits for that answer. One rider alone is answered by whisper within a few seconds, as before.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world(seed)
	local w = T.newWorld({ seed = seed, frameStep = 0.1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly = true -- (as in the game: the name has its number before the join is answered)
	return w
end
local function letter(i) return string.char(96 + i) end
local function drivers(w, n)
	local out = {}
	for i = 1, n do out[i] = T.driver(w, "Driv" .. letter(i) .. " Lift", { spot = i % 2 == 0 and "Orgrimmar" or "Ratchet" }) end
	return out
end
local function riders(w, n)
	local out = {}
	for i = 1, n do out[i] = T.rider(w, "Ride" .. letter(i) .. " Lift") end
	return out
end
local function lists(r, d) return r.W.drivers[r.W.Key(d.player.name)] ~= nil end
-- The channel messages of kind ("D", "Q") by names that start with who since log line from, on the names of the walk.
local function said(w, who, kind, from)
	local n = 0
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.chatType == "CHANNEL" and e.from:find("^" .. who) and tostring(e.text):sub(1, 1) == kind and not tostring(e.channel):lower():find("^wuberstop") then n = n + 1 end
	end
	return n
end
-- Opens rider i's window at[i] s from now; returns the s each waited for a first driver (nil: none in limit s).
local function come(w, rs, ds, at, limit)
	local t0, opened, got = w.time, {}, {}
	while w.time - t0 < limit do
		for i, r in ipairs(rs) do
			if not opened[i] and w.time - t0 >= at[i] then opened[i] = w.time r.W.UI.Toggle() end
		end
		w:advance(0.1)
		for i, r in ipairs(rs) do
			if opened[i] and not got[i] then
				for _, d in ipairs(ds) do if lists(r, d) then got[i] = w.time - opened[i] end end
			end
		end
	end
	return got
end

test("crowd 2917: two drivers and sixteen riders within five seconds: every rider lists a driver within ten seconds, and the drivers say little", function()
	for seed = 1, 3 do
		local w = world(seed)
		local ds, rs = drivers(w, 2), riders(w, 16)
		w:advance(8)
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(60)
		local at, from = {}, #w.addonLog
		for i = 1, #rs do at[i] = (i * 7 % 16) * 0.3 end
		local got = come(w, rs, ds, at, 30)
		for i = 1, #rs do ok(got[i] ~= nil and got[i] <= 10, ("seed %d: rider %d after %s s"):format(seed, i, tostring(got[i]))) end
		local n = said(w, "Driv", "D", from)
		ok(n <= 8, "seed " .. seed .. ": the two drivers' messages on the name in 30 s: " .. n)
		T.clean(w)
	end
end)

test("crowd 2917: a rider who comes when the drivers have no whisper left this minute is served within ten seconds too", function()
	for seed = 1, 2 do
		local w = world(seed)
		local ds, rs = drivers(w, 2), riders(w, 13)
		w:advance(8)
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(60)
		local at = {}
		for i = 1, 12 do at[i] = 0 end
		at[13] = 25
		local got = come(w, rs, ds, at, 45)
		for _, d in ipairs(ds) do ok(d.W.ChannelSlots().stats.coldSkipped > 0, "seed " .. seed .. ": a driver had no whisper left") end
		ok(got[13] ~= nil and got[13] <= 10, "seed " .. seed .. ": the late rider after " .. tostring(got[13]) .. " s")
		T.clean(w)
	end
end)

test("crowd 2917: a rider alone is answered within four seconds, and no driver says a word more on the name for it", function()
	local w = world(2)
	local ds, rs = drivers(w, 3), riders(w, 1)
	w:advance(8)
	for _, d in ipairs(ds) do T.goOnline(d) end
	w:advance(60)
	local before = {}
	for i, d in ipairs(ds) do before[i] = d.W.ChannelSlots().stats.coldPublic or 0 end
	local got = come(w, rs, ds, { 0 }, 20)
	ok(got[1] ~= nil and got[1] <= 4, "the first driver after " .. tostring(got[1]) .. " s")
	for i, d in ipairs(ds) do eq((d.W.ChannelSlots().stats.coldPublic or 0) - before[i], 0, "driver " .. i .. " on the name") end
	T.clean(w)
end)

test("crowd 2917: a rider who asks a second time was not reached: one driver of four says it on the name, also while the name is loud", function()
	for _, loud in ipairs({ false, true }) do
		local w = world(1)
		local ds = drivers(w, 4)
		w:advance(8)
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(80)
		if loud then
			for _, d in ipairs(ds) do local scale = d.W.Mod("Net.ChannelScale") scale.rate = function() return scale.K.T end end
		end
		local function asks(id)
			for _, d in ipairs(ds) do ok(d.W.Mod("Net.ChannelSlots").coldHeard("Ridea Lift", d.W.Key("Ridea Lift"), { "", "", "", "", "", "", "2.9.15", id }, d.W.CHANNEL, d.W.ChannelIndex()), "taken as a rider's first question") end
		end
		local function public()
			local n = 0
			for _, d in ipairs(ds) do n = n + (d.W.ChannelSlots().stats.coldPublic or 0) end
			return n
		end
		asks("ab12")
		w:advance(1)
		asks("ab12") -- (the same one twice, a moment apart: the second name brings it too)
		w:advance(4)
		eq(public(), 0, "the first question is a whisper's")
		w:advance(1)
		asks("ab122")
		w:advance(8)
		eq(public(), 1, (loud and "loud: " or "") .. "the second one is answered on the name, by one of them")
		T.clean(w)
	end
end)

-- (2.9.18: the riders' own questions made the name loud, and the answer for all of them was held back until they had stopped)
test("crowd 2918: riders who go on coming when the whispers are used up and the name is loud: each lists a driver within ten seconds, for few lines", function()
	for seed = 1, 2 do
		local w = world(seed)
		local ds, rs = drivers(w, 4), riders(w, 24)
		w:advance(8)
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(75)
		for _, d in ipairs(ds) do
			d.W.Mod("Net.ChannelSlots").K.COLD_BUDGET = 0
			d.W.Mod("Net.ChannelScale").K.T = 5 -- (as with four times as many players)
		end
		local at, from = {}, #w.addonLog
		for i = 1, #rs do at[i] = i * 1.5 end
		local got = come(w, rs, ds, at, 48)
		for i = 1, #rs do ok(got[i] ~= nil and got[i] <= 10, ("seed %d: rider %d after %s s"):format(seed, i, tostring(got[i]))) end
		local n = said(w, "Driv", "D", from)
		ok(n <= 16, "seed " .. seed .. ": the drivers' lines on the name in 48 s: " .. n)
		T.clean(w)
	end
end)

test("crowd 2918: the rounds for the whole list use up no more than half of a driver's lines: a rider who lists nobody still gets one", function()
	local w = world(1)
	local ds = drivers(w, 3)
	w:advance(8)
	for _, d in ipairs(ds) do T.goOnline(d) end
	w:advance(80)
	for _, d in ipairs(ds) do d.W.Mod("Net.ChannelSlots").K.COLD_BUDGET = 100 end -- (every question gets its whispers: the lines are the rounds' alone)
	local function asks(n, id)
		local name = "Ride" .. letter(n) .. " Lift"
		for _, d in ipairs(ds) do d.W.Mod("Net.ChannelSlots").coldHeard(name, d.W.Key(name), { "", "", "", "", "", "", "2.9.18", id }, d.W.CHANNEL, d.W.ChannelIndex()) end
	end
	for rush = 1, 4 do -- (five new riders at once, four times in 24 s: each rush asks for the whole list)
		for i = 1, 5 do asks((rush - 1) * 5 + i, "ab" .. rush .. i) end
		w:advance(6)
	end
	for _, d in ipairs(ds) do
		local mine = d.W.ChannelSlots().stats.coldPublic or 0
		ok(mine >= 1 and mine <= 2, d.player.name .. "'s lines in the rounds: " .. mine)
	end
	w:advance(8) -- (the rush is over: no round for the next question)
	local function public() local n = 0 for _, d in ipairs(ds) do n = n + (d.W.ChannelSlots().stats.coldPublic or 0) end return n end
	local had, first, last = public(), nil, nil
	asks(1, "ab112") -- (the second question of one of them)
	for i = 1, 80 do
		w:advance(0.1)
		if public() > had then had, first, last = public(), first or i, i end
	end
	-- (one as a rule; two who draw nearly the same wait both speak before they hear each other)
	ok(first ~= nil, "it is answered on the name")
	ok(last - first <= 5, "and nobody answers it once more: " .. (last - first) / 10 .. " s from the first answer to the last")
	T.clean(w)
end)

-- (2.9.18) The limits of the public answer, counted on the name. n drivers without a whisper left; new riders ask at the times in at
-- (s from now). Returns the public answers of the next secs s ({ s from now, driver }), without the drivers' own beacons.
local function answers(seed, n, loud, at, secs)
	local w = world(seed)
	local ds = drivers(w, n)
	w:advance(8)
	for _, d in ipairs(ds) do T.goOnline(d) end
	w:advance(100)
	for _, d in ipairs(ds) do
		d.W.Mod("Net.ChannelSlots").K.COLD_BUDGET = 0
		local scale = d.W.Mod("Net.ChannelScale")
		scale.rate = function() return loud and scale.K.T or 0 end
	end
	local out, had, t0, nextOne = {}, {}, w.time, 1
	for i, d in ipairs(ds) do had[i] = d.W.ChannelSlots().stats.coldPublic or 0 end
	while w.time - t0 < secs do
		while at[nextOne] and w.time - t0 >= at[nextOne] do
			local name = "Rideq" .. letter(math.floor(nextOne / 26) + 1) .. letter(nextOne % 26 + 1) .. " Lift"
			for _, d in ipairs(ds) do
				d.W.Mod("Net.ChannelSlots").coldHeard(name, d.W.Key(name), { "", "", "", "", "", "", "2.9.18", ("a%03d"):format(nextOne) }, d.W.CHANNEL, d.W.ChannelIndex())
			end
			nextOne = nextOne + 1
		end
		local from = #w.addonLog
		w:advance(0.1)
		for i, d in ipairs(ds) do
			local now = d.W.ChannelSlots().stats.coldPublic or 0
			if now > had[i] then
				eq(said(w, d.player.name, "D", from), 1, "the answer is a line on the name")
				had[i], out[#out + 1] = now, { t = w.time - t0, by = i }
			end
		end
	end
	T.clean(w)
	return out
end
local function every(gap, secs) local at = {} for t = 0, secs, gap do at[#at + 1] = t end return at end
-- The times of the answers; those within half a second are one (two who draw nearly the same wait speak before they hear each other).
local function turns(list)
	local out = {}
	for _, a in ipairs(list) do if not out[1] or a.t - out[#out] > 0.5 then out[#out + 1] = a.t end end
	return out
end

test("crowd 2918: the limits of the public answer: its gap, twice that on a loud name, four a minute from one driver, and no round of everybody when loud", function()
	local seed = tonumber(os.getenv("WUBER_LIMITS_SEED")) or 1
	-- (the second rider comes after the answer to the first)
	local quiet = turns(answers(seed, 12, false, { 0, 2 }, 6))
	ok(quiet[2] ~= nil, "quiet: both riders are answered")
	ok(quiet[2] - quiet[1] >= 2.4, ("quiet: %.1f s from one answer to the next"):format(quiet[2] - quiet[1]))

	local list = answers(seed, 12, true, every(2.6, 28), 32)
	local loud = turns(list)
	ok(#loud >= 4, "loud: the riders are still answered: " .. #loud .. " times")
	for i = 2, #loud do ok(loud[i] - loud[i - 1] >= 4.4, ("loud: %.1f s from one answer to the next"):format(loud[i] - loud[i - 1])) end

	local two, by = answers(seed, 2, false, every(2.6, 56), 58), { 0, 0 }
	for _, a in ipairs(two) do by[a.by] = by[a.by] + 1 end
	ok(by[1] <= 4 and by[2] <= 4, "two drivers in a minute: " .. by[1] .. " and " .. by[2])
	ok(by[1] + by[2] >= 6, "two drivers use their lines: " .. by[1] .. " and " .. by[2])

	local rush = answers(seed, 12, true, every(0.1, 0.9), 5)
	ok(#rush >= 1 and #rush <= 4, "ten riders in a second on a loud name, twelve drivers: " .. #rush .. " lines in 5 s")
end)

test("crowd 2917: a rider's second question is one that a driver before 2.9.17 answers on the name", function()
	local w = world(1)
	local r = riders(w, 1)[1]
	w:advance(8)
	r.W.UI.Toggle()
	w:advance(20)
	local ids = {}
	for _, e in ipairs(w.addonLog) do
		local text = tostring(e.text)
		if e.chatType == "CHANNEL" and e.from:find("^Ride") and text:sub(1, 1) == "Q" and tostring(e.channel):lower() == r.W.CHANNEL:lower() then
			ids[#ids + 1] = text:match("([^~]*)$")
		end
	end
	eq(#ids, 2, "two questions on the name")
	ok(ids[1]:match("^%w%w%w%w$") ~= nil, "the first has its id: a few drivers answer it by whisper: " .. ids[1])
	eq(ids[2], ids[1] .. "2", "the second is no such question for them (four signs are an id), and every one of them says its D")
	T.clean(w)
end)

test("crowd 2917: a rush of riders gets the whole list, not one driver only: five drivers and ten riders, all pairs within twelve seconds", function()
	for seed = 1, 2 do for _, budget in ipairs({ 0, 6 }) do
		local w = world(seed)
		local ds, rs = drivers(w, 5), riders(w, 10)
		w:advance(8)
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(75)
		for _, d in ipairs(ds) do d.W.Mod("Net.ChannelSlots").K.COLD_BUDGET = budget end -- (0: no whispered answer at all, the name alone)
		local at = {}
		for i = 1, #rs do at[i] = i * 0.2 end
		come(w, rs, ds, at, 2.1 + 12)
		for i, r in ipairs(rs) do
			for k, d in ipairs(ds) do ok(lists(r, d), ("seed %d, %d whispers a minute: rider %d lists driver %d"):format(seed, budget, i, k)) end
		end
		T.clean(w)
	end end
end)

local function hears(r, name) -- (name's question, on the name r is in)
	r.W.Mod("Net.ChannelSlots").coldHeard(name, r.W.Key(name), { "", "", "", "", "", "", "2.9.15", "ab12" }, r.W.CHANNEL, r.W.ChannelIndex())
end
local function asks(r) return r.W.ChannelSlots().stats.coldAsks end

test("crowd 2917: a rider who hears others ask waits three seconds for the answer they get, and asks when there was none", function()
	local w = world(1)
	local r = riders(w, 1)[1]
	w:advance(8)
	r.W.UI.Toggle()
	for _ = 1, 50 do if not r.W.OnNetwork() then w:advance(0.1) end end
	ok(r.W.OnNetwork(), "let in")
	w:advance(0.3) -- (and still listening)
	eq(asks(r), 0, "not asked yet")
	hears(r, "Rideb Lift")
	w:advance(1.8)
	eq(asks(r), 0, "still waiting")
	w:advance(2)
	eq(asks(r), 1, "nobody came: it asks")
	T.clean(w)

	w = world(1)
	r = riders(w, 1)[1]
	w:advance(8)
	r.W.UI.Toggle()
	for _ = 1, 50 do if not r.W.OnNetwork() then w:advance(0.1) end end
	w:advance(1.5)
	eq(asks(r), 1, "with nobody asking it asks after one second")
	T.clean(w)
end)

test("crowd 2917: the drivers a rider knows are asked by whisper at once, while the rider still listens", function()
	local w = world(1)
	local r = riders(w, 1)[1]
	w:advance(8)
	local slots, at = r.W.Mod("Net.ChannelSlots"), nil
	local whispers = slots.coldWhispers
	slots.coldWhispers = function() at = at or { t = w.time, asks = asks(r) } return whispers() end
	r.W.UI.Toggle()
	for _ = 1, 50 do if not r.W.OnNetwork() then w:advance(0.1) end end
	local t0 = w.time
	w:advance(3)
	ok(at ~= nil and at.t - t0 <= 0.2 and at.asks == 0, "asked by whisper after " .. tostring(at and at.t - t0) .. " s")
	eq(asks(r), 1, "and then on the name")
	T.clean(w)
end)

test("crowd 2917: a rider nothing reached among many starts again 55 seconds after the first question, one alone much later", function()
	for _, crowd in ipairs({ true, false }) do
		local w = world(1)
		local r = riders(w, 1)[1]
		w:advance(8)
		r.W.UI.Toggle()
		for _ = 1, 200 do
			w:advance(0.1)
			if asks(r) == 1 and crowd then hears(r, "Rideb Lift") crowd = nil end
			if asks(r) == 2 then break end
		end
		eq(asks(r), 2, "two tries")
		if crowd == false then
			w:advance(110)
			eq(asks(r), 2, "alone: none in the next 110 s")
		else
			w:advance(47)
			eq(asks(r), 2, "among many: none in the next 47 s")
			w:advance(5)
			eq(asks(r), 3, "and then again")
		end
		T.clean(w)
	end
end)

test("crowd 2917: a question that never went, or came back, is no try: it goes again soon, and later each time", function()
	local w = world(1)
	local r = riders(w, 1)[1]
	w:advance(8)
	local C, send = r.W.Mod("Net.Channels"), w.sendAddon
	local room, back, tries = false, false, {}
	local may = C.mayTransmit
	C.mayTransmit = function(kind, beside, ...) -- (no room in the minute's six messages; beside: the bridge's old name)
		if kind == "Q" and not beside then tries[#tries + 1] = w.time end
		if kind == "Q" and not room then return false end
		return may(kind, beside, ...)
	end
	r.W.UI.Toggle()
	w:advance(25)
	local at = {} for i, t in ipairs(tries) do at[i] = ("%.1f"):format(t - tries[1]) end ok(#tries >= 3 and #tries <= 5, "tries in 25 s without room: " .. table.concat(at, " "))
	ok(tries[3] - tries[2] > tries[2] - tries[1], "each later than the one before")
	room = true
	local from, went = #w.addonLog, nil
	-- (2.9.20: 13 s until then, and what went so soon was the question on WuberNet, which only 2.6.4 drivers heard. It is not asked
	-- any more; the one on the rider's own name goes after its own wait, which has doubled to 24 s here, as before)
	for i = 1, 260 do
		w:advance(0.1)
		if said(w, "Ride", "Q", from) > 0 then went = i / 10 break end
	end
	ok(went ~= nil and went <= 25, "with room again it went after " .. tostring(went) .. " s")
	T.clean(w)

	w = world(1)
	r = riders(w, 1)[1]
	w:advance(8)
	send, back, tries = w.sendAddon, true, {}
	w.sendAddon = function(self, client, prefix, text, chatType, target)
		if back and chatType == "CHANNEL" and tostring(text):sub(1, 1) == "Q" then
			tries[#tries + 1] = self.time
			return T.H.SEND_RESULT.InvalidChannel
		end
		return send(self, client, prefix, text, chatType, target)
	end
	r.W.UI.Toggle()
	w:advance(20)
	ok(#tries >= 3 and #tries <= 6, "tries in 20 s that came back: " .. #tries)
	T.clean(w)
end)
