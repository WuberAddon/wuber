-- Version 3, Net.Channels: how a driver whose own messages stopped coming back on a name looks at it once more.
--   1. The game takes its time to leave a name. A join sent while it still lists the name does nothing, and the driver ends up
--      outside. So the rejoin goes only once the name is out of the game's list (CHK.LEAVE_WAIT s at most).
--   2. Whoever hears others on the name right now is in it. Leaving it only to join again proves nothing and can cost the place
--      in a full name: it is tested where the driver is.
-- Both ways a driver who really is outside gets back, as before (tests/net/channel_back_2911_test.lua). Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function chan(c) return c.W.Mod("Net.Channels") end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function til(w, limit, fn)
	local t0 = w.time
	while w.time - t0 <= limit do
		if fn() then return w.time - t0 end
		w:advance(0.5)
	end
	return nil
end
-- A driver on the first name, and (speaking) players there who say a word every 5 s, so that the name is heard all the time.
local function world(seed, speaking)
	local w = T.newWorld({ seed = seed, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, T.ANITA)
	local o = T.driver(w, T.BOB)
	T.settle(w, 40)
	T.goOnline(d)
	T.goOnline(o)
	w:advance(30)
	eq(place(d), 1, "setup: on the first name")
	if speaking then
		local function say()
			w:inject("Passer By", "Q~1~~~~~~~3.0.0", "CHANNEL", nil, nil, chan(d).Name(1))
			w:after(5, say)
		end
		w:after(5, say)
	end
	return w, d, o
end
-- The driver's own copy on one name: lost while fn() is true. Everybody else goes on hearing everything.
local function loseCopy(w, d, name, fn)
	local real, last = w.sendAddon, nil
	w.sendAddon = function(self, c, prefix, text, chatType, target, ...)
		local e = chatType == "CHANNEL" and self:channelOf(c.player, tonumber(target))
		last = e and e.name:lower() or nil
		return real(self, c, prefix, text, chatType, target, ...)
	end
	w.echoDelay = function(c) if c == d and last == name and fn() then return math.huge end end
end
-- How often d left the name
local function leaves(w, d, name)
	local n, real = { 0 }, w.leaveChannel
	w.leaveChannel = function(self, c, what, later)
		if c == d and not later and type(what) == "string" and what:lower() == name then n[1] = n[1] + 1 end
		return real(self, c, what, later)
	end
	return n
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("keep seat 300: put out of the first name without a word, in a game that takes three seconds to leave: back on it with the last look", function()
	for seed = 1, 3 do
		local w, d = world(seed)
		local one = chan(d).Name(1):lower()
		w.leaveLag = 3
		w:kickFromChannel(one, d, { stuck = 60 })
		ok(til(w, 330, function() return place(d) ~= 1 end) ~= nil, "seed " .. seed .. ": noticed: speaks on another name")
		local took = til(w, 260, function() return place(d) == 1 and chan(d).status().doubts > 0 and not chan(d).doubting() end)
		ok(took ~= nil, "seed " .. seed .. ": back on the first name")
		local ch = w.channels[one]
		ok(ch and ch.members[d], "seed " .. seed .. ": and really in it")
		done(w)
	end
end)

test("keep seat 300: the join goes only once the name is out of the game's list", function()
	local w, d = world(1)
	local one = chan(d).Name(1):lower()
	w.leaveLag = 3
	w:kickFromChannel(one, d, { stuck = 60 })
	local real, early, joins = w.joinChannel, 0, 0
	w.joinChannel = function(self, c, name)
		if c == d and type(name) == "string" and name:lower() == one then
			joins = joins + 1
			for _, e in ipairs(d.player.channels) do if e.name:lower() == one then early = early + 1 end end
		end
		return real(self, c, name)
	end
	til(w, 600, function() return joins > 0 end)
	ok(joins > 0, "joined again")
	eq(early, 0, "never while still listed")
	done(w)
end)

test("keep seat 300: a name the game keeps listed for minutes is given up as before, and counted as stuck", function()
	local w, d = world(1)
	local one = chan(d).Name(1):lower()
	w:kickFromChannel(one, d, { stuck = 900 })
	ok(til(w, 600, function() return chan(d).status().silent > 0 end) ~= nil, "given up")
	eq(chan(d).status().looksStuck, 1, "the leave did nothing: counted")
	eq(place(d), 2, "the driver speaks on the second name")
	ok(til(w, 1500, function() return place(d) == 1 end) ~= nil, "and is on the first again after the game let go")
	done(w)
end)

test("keep seat 300: a driver who hears the others on the name is not taken out of it for the look", function()
	for seed = 1, 3 do
		local w, d = world(seed, true)
		local one = chan(d).Name(1):lower()
		loseCopy(w, d, one, function() return chan(d).status().tests <= 4 end) -- (the control and the three tests in place: it is back for the last look)
		local n = leaves(w, d, one)
		-- a name with a waiting line: whoever leaves it finds it full (joined, and nothing comes)
		local real = w.joinChannel
		w.joinChannel = function(self, c, name)
			local out = { real(self, c, name) }
			if c == d and name:lower() == one then for _, e in ipairs(d.player.channels) do if e.name:lower() == one then e.deaf = true end end end
			return unpack(out)
		end
		ok(til(w, 330, function() return chan(d).status().doubts > 0 end) ~= nil, "seed " .. seed .. ": the lost copy is noticed")
		ok(til(w, 330, function() return not chan(d).doubting() end) ~= nil, "seed " .. seed .. ": decided")
		eq(n[1], 0, "seed " .. seed .. ": never left")
		eq(place(d), 1, "seed " .. seed .. ": speaks on the first name again")
		ok(w.channels[one].members[d], "seed " .. seed .. ": still in it")
		done(w)
	end
end)

test("keep seat 300: hears the others, but the own message never comes back: moves on as before, without the extra rejoin", function()
	local w, d = world(2, true)
	local one = chan(d).Name(1):lower()
	loseCopy(w, d, one, function() return true end)
	local n = leaves(w, d, one)
	ok(til(w, 660, function() return chan(d).status().silent > 0 end) ~= nil, "given up")
	eq(place(d), 2, "speaks on the second name")
	w:advance(3)
	eq(n[1], 1, "left once, when it was given up")
	done(w)
end)
