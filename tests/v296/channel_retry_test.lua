-- 2.9.6: what an open driver does while "Wuber's channel isn't answering" (Net.Channels' outage: her own messages come back
-- on no name she tried). A player's report on 2.9.5: others were heard on the second name all the time, yet after the first
-- round no later try asked that name again (it stayed joined as NEXT and held the slot, so each later try tested one new
-- name and gave up), and when her messages came back she settled on an empty name, up to an hour away from the riders. The
-- sheet's "Trying again in N s" counted every rest from 300 s.
-- The promises here: a later try asks the names others are heard on first, then up to CHK.SILENT_RUN new ones; the tests
-- stay inside their own limit and are spread over many drivers; the wait shown is the wait left.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local ME, O1, O2, RIDER = T.ANITA, T.BEA, T.CAL, T.TESTCHAR
local LONGER = 0.1 -- a rest is longer by up to this part of its length (each driver her own draw)
local BACK = 90 -- s after her messages come back on a name with others in which she speaks there, at a try (the tests take 10 s a name)

local function chan(c) return c.W.Mod("Net.Channels") end
local function world(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
-- a driver or a rider on the network code alone (many of them, for an hour, in a few seconds). dir: another version's folder
local function client(w, name, isDriver, dir, channels)
	return Swarm.addClient(w, name, { light = true, driver = isDriver, addonDirs = dir and { Wuber = dir } or nil, channels = channels })
end
local function open(c) ok(c.W.SetDriving(true) ~= false, "the driver goes online") end
-- the game takes c's messages on places from..to of the walk and nothing comes back, or (on = false) all is well again
local function silent(w, c, from, to, on)
	for i = from, to do w:muteChannel(chan(c).Name(i), c, on) end
end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function speaksOn(c, i) return place(c) == i and c.W.OnNetwork() and chan(c).aliveFor(chan(c).Name(i)) end
local function until_(w, limit, fn)
	local t = w.time
	while w.time - t <= limit do
		if fn() then return w.time - t end
		w:advance(1)
	end
	return nil
end
local function row(r, d) return r.W.drivers[r.W.Key(d.player.name)] end
local function worst(list, span)
	local most = 0
	for i = 1, #list do
		local n = 0
		for j = i, #list do if list[j].at - list[i].at < span then n = n + 1 end end
		most = math.max(most, n)
	end
	return most
end
-- her channel messages on the walk's names from session time t on: { at, place }; those on the stops (2.9.8,
-- Net.ChannelSpread) have a limit of their own and are checked here against that one
local function sends(w, c, t)
	local out, stops, spread = {}, {}, c.W.Mod("Net.ChannelSpread")
	for _, e in ipairs(w.addonLog) do
		if e.from == c.player.name and e.chatType == "CHANNEL" and e.at >= t then
			if spread.isName(e.channel) then stops[#stops + 1] = { at = e.at }
			else out[#out + 1] = { at = e.at, place = chan(c).indexOf(e.channel) } end
		end
	end
	local n = worst(stops, spread.K.SEND_WINDOW)
	ok(n <= spread.K.SEND_MAX, "at most " .. spread.K.SEND_MAX .. " messages a minute on the stops (" .. n .. ")")
	return out
end
-- the places she sent on between two session times, each once, in order (place 1, the doubted name, left out)
local function asked(list, from, to)
	local out, seen = {}, {}
	for _, s in ipairs(list) do
		if s.at >= from and s.at < to and s.place ~= 1 and not seen[s.place] then
			seen[s.place] = true
			out[#out + 1] = s.place
		end
	end
	return out
end
local function rests(w, c, limit, count)
	local out, was = {}, false
	until_(w, limit, function()
		local r = chan(c).resting()
		if r and not was then out[#out + 1] = { from = w.time }
		elseif was and not r then out[#out].to = w.time end
		was = r
		return #out >= count and out[count].to ~= nil
	end)
	return out
end

-- two drivers for whom only place 1 is silent (they speak on place `at`), and her, open and well on place 1 with them
local function cast(seed, at, dir, channels)
	local w = world(seed)
	local o1, o2 = client(w, O1, true, dir), client(w, O2, true, dir)
	local d = client(w, ME, true, nil, channels)
	w:advance(40)
	silent(w, o1, 1, at - 1) silent(w, o2, 1, at - 1)
	open(o1) open(o2)
	w:advance(60)
	open(d)
	w:advance(60)
	ok(speaksOn(d, 1), "she speaks on place 1 before the trouble")
	ok(speaksOn(o1, at) and speaksOn(o2, at), "the others speak on place " .. at)
	return w, d, o1, o2
end
local function clean(w) Swarm.assertClean(w) end

test("channel retry 296: her messages come back after 400 s everywhere but on place 1: she speaks with the others on place 2 at that try, never on an empty name", function()
	for seed = 1, 3 do
		local w, d = cast(seed, 2)
		silent(w, d, 1, 40)
		-- (the trouble shows at her next message; the 400 s count from her first sign)
		ok(until_(w, 600, function() return chan(d).status().doubts >= 1 end), "the silence is noticed")
		w:advance(400)
		eq(chan(d).resting(), true, "seed " .. seed .. ": in her first rest")
		silent(w, d, 2, 40, false)
		ok(until_(w, 300, function() return not chan(d).resting() end), "the rest ends")
		local strayed
		local took = until_(w, BACK, function()
			local p = place(d)
			if p ~= 1 and p ~= 2 then strayed = p end
			return speaksOn(d, 2)
		end)
		eq(strayed, nil, "seed " .. seed .. ": the empty name she spoke on")
		ok(took, "seed " .. seed .. ": on place 2 within " .. BACK .. " s of the rest's end (she is on " .. tostring(place(d)) .. ")")
		w:advance(300)
		ok(speaksOn(d, 2), "seed " .. seed .. ": and stays there")
		clean(w)
	end
end)

test("channel retry 296: every name bad for her: each try asks place 2, where others are heard, then three new names; inside the tests' limit, nothing dead, the rests as before", function()
	local w, d = cast(2, 2)
	local t = w.time
	silent(w, d, 1, 40)
	local r = rests(w, d, 3000, 3)
	eq(#r, 3, "three rests")
	for i, long in ipairs({ 300, 600, 1200 }) do
		local is = r[i].to - r[i].from
		ok(is >= long - 1 and is <= long * (1 + LONGER) + 1, "rest " .. i .. " lasts " .. long .. " s (" .. (r[i].to - r[i].from) .. ")")
	end
	local list = sends(w, d, t)
	for i = 2, 3 do
		local got = asked(list, r[i - 1].to, r[i].from)
		eq(got[1], 2, "try " .. i .. ": place 2 is asked first")
		eq(#got, 1 + chan(d).CHK.SILENT_RUN, "try " .. i .. ": place 2 and three new names (" .. table.concat(got, " ") .. ")")
		for k = 3, #got do eq(got[k], got[k - 1] + 1, "try " .. i .. ": the new names in the walk's order") end
	end
	local a, b = asked(list, r[1].to, r[2].from), asked(list, r[2].to, r[3].from)
	eq(b[2], a[#a] + 1, "the third try goes on after the second's last name")
	local K = chan(d).CHK
	ok(worst(list, K.TEST_WINDOW) <= K.TEST_MAX, "at most " .. K.TEST_MAX .. " messages in " .. K.TEST_WINDOW .. " s (" .. worst(list, K.TEST_WINDOW) .. ")")
	eq(#chan(d).status().dead, 0, "nothing dead")
	eq(chan(d).status().skippedNow, 0, "nothing skipped")
	eq(place(d), 1, "still on place 1")
	clean(w)
end)

test("channel retry 296: place 2 is bad for her too: she goes to the name she heard others on, else to one that works", function()
	-- the others speak on place 3, heard there when her first round tested it; place 2 stays silent for her
	local w, d, o1 = cast(1, 3)
	silent(w, d, 1, 40)
	local said
	ok(until_(w, 900, function()
		local id = chan(d).Name(3)
		if not said and select(1, d.env.GetChannelName(id)) > 0 then said = true o1.W.SendBeacon() end
		return chan(d).resting()
	end), "she rests")
	ok(said, "she tested place 3 while another driver spoke there")
	silent(w, d, 3, 40, false)
	until_(w, 400, function() return not chan(d).resting() end)
	ok(until_(w, BACK, function() return speaksOn(d, 3) end), "on place 3 with the others (she is on " .. tostring(place(d)) .. ")")
	clean(w)
	-- the others speak on place 2, which never works for her; everything after it does
	local w2, d2 = cast(2, 2)
	silent(w2, d2, 1, 40)
	ok(until_(w2, 900, function() return chan(d2).resting() end), "she rests")
	silent(w2, d2, 3, 40, false)
	until_(w2, 400, function() return not chan(d2).resting() end)
	ok(until_(w2, BACK, function() return place(d2) > 2 and speaksOn(d2, place(d2)) end), "on a name that works (she is on " .. tostring(place(d2)) .. ")")
	clean(w2)
end)

test("channel retry 296: room for one Wuber channel only: place 2 is asked again at the next try", function()
	local w, d = cast(2, 2, nil, 17)
	silent(w, d, 1, 40)
	ok(until_(w, 900, function() return chan(d).resting() end), "she rests")
	silent(w, d, 2, 40, false)
	until_(w, 400, function() return not chan(d).resting() end)
	ok(until_(w, 240, function() return speaksOn(d, 2) end), "on place 2 with the others (she is on " .. tostring(place(d)) .. ")")
	clean(w)
end)

test("channel retry 296: twelve drivers fail at the same moment and try again: no storm, each inside the tests' limit, and they end on one name", function()
	local w = world(3)
	local ds = {}
	for i = 1, 12 do ds[i] = client(w, "Driver " .. string.char(64 + i) .. "x", true) end
	w:advance(40)
	for _, d in ipairs(ds) do open(d) w:advance(7) end
	w:advance(400)
	local t = w.time
	for _, d in ipairs(ds) do silent(w, d, 1, 40) end
	local from, rest = {}, {} -- [driver] = when her first rest began, and its length
	for _ = 1, 1000 do
		w:advance(1)
		for i, d in ipairs(ds) do
			local r = chan(d).resting()
			if r and not from[i] then from[i] = w.time elseif from[i] and not r and not rest[i] then rest[i] = w.time - from[i] end
		end
	end
	for _, d in ipairs(ds) do silent(w, d, 2, 40, false) end
	w:advance(1500)
	local K, all, onTwo = chan(ds[1]).CHK, {}, 0
	for i, d in ipairs(ds) do
		local list = sends(w, d, t)
		ok(worst(list, 60) <= K.PER_MIN + 4, "driver " .. i .. ": " .. worst(list, 60) .. " channel messages in the worst minute")
		ok(worst(list, K.TEST_WINDOW) <= K.TEST_MAX + K.PER_MIN, "driver " .. i .. ": " .. worst(list, K.TEST_WINDOW) .. " in the worst five minutes")
		ok(chan(d).status().testsUnsent == 0, "driver " .. i .. ": no test over the limit")
		for _, s in ipairs(list) do all[#all + 1] = s end
		if speaksOn(d, 2) then onTwo = onTwo + 1 end
	end
	table.sort(all, function(a, b) return a.at < b.at end)
	ok(worst(all, 1) <= 6, "at most half of them speak in the same second (" .. worst(all, 1) .. ")")
	ok(worst(all, 10) <= 18, "never more than one and a half messages a driver in ten seconds (" .. worst(all, 10) .. ")")
	local lengths, differ = {}, 0
	for _, n in pairs(rest) do if not lengths[n] then lengths[n] = true differ = differ + 1 end end
	ok(differ >= 6, "their first rests differ in length, so they do not all try again together (" .. differ .. " lengths)")
	eq(onTwo, #ds, "all of them speak on place 2 again")
	clean(w)
end)

test("channel retry 296: a rider with the window open on place 2 has the driver's own word from that channel again at that try", function()
	local w, d = cast(1, 2)
	local r = client(w, RIDER, false)
	silent(w, r, 1, 1)
	w:advance(20)
	Swarm.setWindow(r, true)
	w:advance(60)
	eq(place(r), 2, "the rider listens where the others speak")
	silent(w, d, 1, 40)
	ok(until_(w, 900, function() return chan(d).resting() end), "the driver rests")
	silent(w, d, 2, 40, false)
	until_(w, 400, function() return not chan(d).resting() end)
	local from = w.time
	local took = until_(w, BACK, function()
		local x = row(r, d)
		return x and not x.told and x.chanAt and x.chanAt >= from and x.chanName == chan(d).Name(2):lower()
	end)
	ok(took, "heard first-hand on place 2 within " .. BACK .. " s of the rest's end")
	clean(w)
end)

local releaseDir = dofile(T.dir .. "/lib/release_dir.lua")(T)

test("channel retry 296: among 2.9.5 drivers and a 2.9.5 rider: she is back with them at that try, and the old rider lists her", function()
	local dir, why = releaseDir("v2.9.5")
	if not dir then
		print("SKIP channel retry 296 (2.9.5): " .. tostring(why))
		return
	end
	local w, d, o1, o2 = cast(3, 2, dir)
	eq(o1.W.VERSION, "2.9.5", "the others run the released code")
	local r = client(w, RIDER, false, dir)
	silent(w, r, 1, 1)
	w:advance(20)
	Swarm.setWindow(r, true)
	silent(w, d, 1, 40)
	ok(until_(w, 900, function() return chan(d).resting() end), "she rests")
	silent(w, d, 2, 40, false)
	until_(w, 400, function() return not chan(d).resting() end)
	local from = w.time
	ok(until_(w, BACK, function() return speaksOn(d, 2) end), "on place 2 with the 2.9.5 drivers (she is on " .. tostring(place(d)) .. ")")
	w:advance(5)
	for _, c in ipairs({ r, o1, o2 }) do
		local x = row(c, d)
		ok(x and x.chanAt and x.chanAt >= from, c.player.name .. " (2.9.5) has heard her there")
	end
	clean(w)
end)

test("channel retry 296: the sheet shows the time left of every rest, the longer ones too, counting down", function()
	if not T.HAVE_UI then return end
	local w = world(2)
	local d = T.driver(w, ME)
	T.settle(w, 40)
	silent(w, d, 1, 40)
	T.goOnline(d)
	local function shown() return tonumber((d.W.Driver.ReachState().todo or ""):match("(%d+)")) end
	for i, long in ipairs({ 300, 600 }) do
		ok(until_(w, 900, function() return chan(d).resting() end), "rest " .. i)
		eq(d.W.Driver.ReachState().key, "rest", "rest " .. i .. " is shown")
		local first = shown()
		ok(first and first >= long - 2 and first <= long * (1 + LONGER), "rest " .. i .. " starts at " .. long .. " s (" .. tostring(first) .. ")")
		w:advance(long / 2)
		ok(math.abs(first - shown() - long / 2) <= 1, "half way " .. (long / 2) .. " s fewer (" .. tostring(shown()) .. ")")
		local left = shown()
		local took = until_(w, 900, function() return not chan(d).resting() end)
		ok(math.abs(took - left) <= 2, "and it ends when the sheet said (" .. tostring(took) .. " s, shown " .. left .. ")")
	end
	T.clean(w)
end)
