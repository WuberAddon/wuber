-- The way back to the walk's first name (2.9.11, Net.Channels CHK.LOOK_BACK): a driver who speaks above it looks at it again
-- after 90 s, then 3 minutes, then every CHK.LOOK_DOWN s (2.9.17: 5 minutes), and goes back only on the driver's own echo there. Also:
-- a test's echo is waited for from the moment the message left, and the check page says when the next look comes.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, BEA = T.ANITA, T.BOB, T.BEA

local function chan(c) return c.W.Mod("Net.Channels") end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function world(seed)
	local w = T.newWorld({ seed = seed, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
-- The copy a client gets of its own message, by channel: fn(lower name) -> seconds late (math.huge: never), nil: as usual.
local function ownCopy(w, client, fn)
	local real, last = w.sendAddon, nil
	w.sendAddon = function(self, c, prefix, text, chatType, target, ...)
		local e = chatType == "CHANNEL" and self:channelOf(c.player, tonumber(target))
		last = e and e.name:lower() or nil
		return real(self, c, prefix, text, chatType, target, ...)
	end
	w.echoDelay = function(c) if c == client and last then return fn(last) end end
end
-- An open driver whose shift began on the second name, where the driver's own message had just come back.
local function openedOnSecond(w, opts)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	local two = chan(d).Name(2)
	w:joinChannel(d, two)
	w:advance(1)
	d.W.CHANNEL = two
	chan(d).echoed(two)
	T.goOnline(d, opts)
	return d
end
local function til(w, limit, fn)
	local t0 = w.time
	while w.time - t0 <= limit do
		if fn() then return w.time - t0 end
		w:advance(0.5)
	end
	return nil
end

test("channel back 2911: a shift that opened on the second name is on the first again within two minutes, and only after the driver's own message came back there", function()
	for seed = 1, 3 do
		local w = world(seed)
		local d = openedOnSecond(w)
		eq(place(d), 2, "seed " .. seed .. ": the shift starts on the second name")
		local one, back = chan(d).Name(1):lower(), nil
		local real = chan(d).echoed
		chan(d).echoed = function(n) if type(n) == "string" and n:lower():find(one, 1, true) then back = back or w.time end return real(n) end
		local took = til(w, 130, function() return place(d) == 1 end)
		ok(took ~= nil, "seed " .. seed .. ": on the first name again (" .. tostring(took) .. " s)")
		ok(back ~= nil and back <= w.time, "seed " .. seed .. ": the driver's own message came back there first")
		eq(chan(d).status().lookDowns, 1, "seed " .. seed .. ": one look was enough")
		T.clean(w)
	end
end)

test("channel back 2911: the driver's page knows the seconds to the next look, and none on the first name", function()
	local w = world(1)
	local d = openedOnSecond(w)
	local f = d.W.Driver.ReachFacts()
	ok(type(f.lookIn) == "number" and f.lookIn > 0 and f.lookIn <= 100, "on the second name: " .. tostring(f.lookIn))
	ok(til(w, 150, function() return place(d) == 1 end), "back on the first name")
	eq(d.W.Driver.ReachFacts().lookIn, nil, "nothing to wait for there")
	T.clean(w)
end)

test("channel back 2911: closing and opening again does not put the look back off", function()
	local w = world(1)
	local d = openedOnSecond(w)
	w:advance(60)
	T.goOffline(d)
	w:advance(5)
	local two = chan(d).Name(2)
	if place(d) == 2 then chan(d).echoed(two) end
	T.goOnline(d)
	ok(til(w, 60, function() return place(d) == 1 end) ~= nil, "on the first name by the time the first look was due")
	T.clean(w)
end)

test("channel back 2911: while the first name gives the driver nothing back, a new shift opens on the second one at once, also after a look at the first", function()
	local w = world(4)
	local d = openedOnSecond(w)
	local one = chan(d).Name(1):lower()
	ownCopy(w, d, function(n) if n == one then return math.huge end end)
	ok(til(w, 150, function() return chan(d).status().lookDowns >= 1 end), "a look at the first name was made")
	w:advance(30)
	eq(place(d), 2, "it gave nothing: still on the second name")
	-- closed until the next look is due or past, then opened: never on the silent name first
	for _, rest in ipairs({ 20, 150, 200 }) do
		T.goOffline(d)
		w:advance(rest)
		T.goOnline(d)
		local onOne = 0
		for _ = 1, 40 do
			w:advance(0.5)
			if place(d) == 1 then onOne = onOne + 1 end
		end
		eq(onOne, 0, "closed for " .. rest .. " s: half seconds spent on the silent name")
	end
	-- and the looks go on all the same: once it works again the driver is back
	w.echoDelay = nil
	ok(til(w, 2100, function() return place(d) == 1 end) ~= nil, "back once the own message comes back there")
	T.clean(w)
end)

test("channel back 2911: others who speak on the first name never bring a driver there: without an own echo the driver stays, and looks at most fourteen times in an hour", function()
	local w = world(2)
	local others = { T.driver(w, BOB), T.driver(w, BEA) }
	T.settle(w, 40)
	for _, o in ipairs(others) do T.goOnline(o) end
	local d = openedOnSecond(w)
	local one = chan(d).Name(1):lower()
	ownCopy(w, d, function(n) if n == one then return math.huge end end)
	local moved = til(w, 3600, function() return place(d) == 1 end)
	eq(moved, nil, "never on the first name")
	local st = chan(d).status()
	ok(st.lookDowns >= 3 and st.lookDowns <= 14, "looks in the hour: " .. st.lookDowns)
	eq(st.lookDownsMoved, 0, "none of them moved the driver")
	eq(st.signs, 0, "and the name the driver speaks on was never in doubt")
	-- (2.9.16) the check page: the driver's own channel works, so it names no fault; when the next look comes is still known
	local s, f = d.W.Driver.ReachState(), d.W.Driver.ReachFacts()
	ok(s.level == "ok" or s.level == "check", "the page: " .. tostring(s.level) .. ", " .. tostring(s.line))
	ok(type(f.lookIn) == "number", "the seconds to the next look: " .. tostring(f.lookIn))
	-- the name works for the driver again: the next look brings the driver back
	w.echoDelay = nil
	ok(til(w, 2100, function() return place(d) == 1 end) ~= nil, "back once the own message comes back there")
	T.clean(w)
end)

test("channel back 2911: a test message that waited in the outbox has its whole echo wait: a slow way out is no silent name", function()
	local w = world(3)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(60)
	eq(place(d), 1, "on the first name")
	-- every test message leaves 9 s after it was asked for, and its echo takes 2.5 s; one ordinary message gets no echo
	local real = d.W.ChannelTestD
	d.W.ChannelTestD = function(n) d.W.After(9, function() real(n) end) return true end
	local lost = false
	ownCopy(w, d, function(name)
		if name:find("^wuberstop") then return nil end -- (3.0.0: a driver asks on her stops too, that is no message on her name)
		if not lost then lost = true return math.huge end
		return 2.5
	end)
	ok(til(w, 400, function() return chan(d).status().inDoubt > 0 end) ~= nil, "the lost echo puts the name in doubt")
	local took = til(w, 60, function() return chan(d).status().inDoubt == 0 end)
	ok(took ~= nil, "one test clears it (" .. tostring(took) .. " s)")
	eq(place(d), 1, "still on the first name")
	eq(chan(d).status().silent, 0, "nothing was given up")
	T.clean(w)
end)
