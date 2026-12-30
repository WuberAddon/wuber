-- 3.0.0: a rider whom the first name gives nothing is on the second one. When voices name the first one again later, the rider tries it
-- beside the second one and stays where something comes (Net.ChannelSlots S.trial): before, the rider moved there first and heard
-- nothing of either for a minute and a half.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)

local function chan(c) return c.W.Mod("Net.Channels") end
local function scale(c) return c.W.Mod("Net.ChannelScale") end
local function turn(c) return c.W.Mod("Net.RingTurn") end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function key(c) return c.W.Key(c.player.name) end

-- A world of light clients in the walk's names. out[client] = true: the first name takes this client's joins and gives and
-- takes nothing (put out, or a full channel: the client is told nothing).
local function world(seed)
	local w = T.newWorld({ seed = seed or 1, frameStep = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local out = {}
	local function seat(client) -- (as soon as the join is through, before anything is sent there)
		for _, e in ipairs(client.player.channels) do
			if out[client] and not e.pending and e.name:lower() == chan(client).Name(1):lower() then
				e.deaf = true
				if w.channels[e.name:lower()] then w.channels[e.name:lower()].members[client] = nil end
			end
		end
	end
	local join, send = w.joinChannel, w.sendAddon
	function w.joinChannel(self, client, name)
		local a, b = join(self, client, name)
		self:after(self.joinDelay + 0.001, function() seat(client) end, client, "seat")
		return a, b
	end
	function w.sendAddon(self, client, ...) seat(client) return send(self, client, ...) end
	return w, out
end
local function driver(w, name, price, version)
	local c = Swarm.addClient(w, name .. " Test", { light = true, driver = true, version = version })
	c.price, c.st = price or 10000, "open"
	c.W.SetLocalDriver(function()
		if c.W.Char().drive ~= true then return nil end
		return { dest = "Orgrimmar", mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = c.price,
			service = c.W.Me(), state = c.st, team = 3, seats = 4 }
	end)
	return c
end
local function rider(w, name) return Swarm.addClient(w, name .. " Test", { light = true }) end
local function til(w, limit, fn)
	local t0 = w.time
	while w.time - t0 <= limit do
		if fn() then return w.time - t0 end
		w:advance(1)
	end
	return nil
end
-- D and X sent by client on a name since a moment.
local function sentOn(w, name, from, who)
	local n, last, at = 0, nil, nil
	for _, e in ipairs(w.addonLog) do
		if e.at >= from and e.chatType == "CHANNEL" and (not who or e.from == who.player.name) and (e.text or ""):match("^[DX]~")
			and (e.channelName or e.channel or ""):lower() == name:lower() then n, last, at = n + 1, e.text, e.at end
	end
	return n, last, at
end
-- Two drivers on the first name (near and mid) and one on the second (far), and a rider with the window open on each.
local function split(seed)
	local w, out = world(seed)
	local near, far, mid = driver(w, "Near", 11000), driver(w, "Far", 12000), driver(w, "Mid", 11500)
	local r1, r2 = rider(w, "One"), rider(w, "Two")
	out[far], out[r2] = true, true
	w:advance(20)
	near.W.SetDriving(true) far.W.SetDriving(true) mid.W.SetDriving(true)
	ok(til(w, 400, function() return place(near) == 1 and place(far) == 2 end), "a driver on each name (" .. tostring(place(near)) .. ", " .. tostring(place(far)) .. ")")
	Swarm.setWindow(r1, true) Swarm.setWindow(r2, true)
	ok(til(w, 400, function() return place(r1) == 1 and place(r2) == 2 end), "a rider on each name (" .. tostring(place(r1)) .. ", " .. tostring(place(r2)) .. ")")
	w:advance(60)
	return w, near, far, r1, r2, out, mid
end
-- The two drivers of the first name say place i of theirs. (Only a driver whom the rider lists as open is a voice: a made-up name is none,
-- and when the first name was tried hung on when these two spoke.)
local function say(r, near, mid, i)
	for _, d in ipairs({ near, mid }) do r.W.Mod("Net.ChannelSlots").noteNamed(key(d), i) end
end

-- 400 s in which two drivers say the first one, more than the second one has; back: the first name works again for this rider.
-- Returns whether the rider was in the second name all the time, the questions sent on the first one, where the rider is at the end, and
-- how many times a driver spoke on the first name.
local function named(back)
	local w, near, _, _, r2, out, mid = split(2)
	local C = chan(r2)
	if back then out[r2] = nil end
	local t0, always, asked = w.time, true, 0
	for _ = 1, 40 do
		say(r2, near, mid, 1)
		w:advance(10)
		local on = false
		for _, e in ipairs(r2.player.channels) do on = on or not e.pending and e.name:lower() == C.Name(2):lower() end
		always = always and on
	end
	for _, e in ipairs(w.addonLog) do
		if e.at >= t0 and e.chatType == "CHANNEL" and e.from == r2.player.name and (e.channelName or e.channel or ""):lower() == C.Name(1):lower() then asked = asked + 1 end
	end
	local at, spoke = place(r2), sentOn(w, C.Name(1), t0)
	T.clean(w)
	return always, asked, at, spoke
end
test("deaf name 300: named again while it still gives nothing: two questions there, and the rider never leaves the second name", function()
	local always, asked, at = named(false)
	ok(always, "in the second name all the time") eq(at, 2, "and there at the end")
	eq(asked, 2, "questions on the first name")
end)
test("deaf name 300: named again and working again: the rider goes there", function()
	local _, asked, at, spoke = named(true)
	eq(at, 1, "on the first name again")
	ok(asked + spoke >= 1, "after a question there that came back, or a driver's word there")
end)

-- The trial had an end when the name gives nothing and when it never lets the rider in, but not when the rider is in it and their questions
-- never leave: each was asked again at the next look, and the second seat was taken for good.
-- Third: the drivers name the second name for some seconds as the trial begins. The first one was left and joined anew then, and no
-- name is left twice within two minutes (Net.Channels mayLeaveAgain).
test("deaf name 300: the rider is let in, but no question of theirs is taken there: the trial ends, and the second seat is free again", function()
	for _, how in ipairs({ "refused", "never taken", "refused, the drivers name the second name meanwhile" }) do
		local w, near, _, _, r2, out, mid = split(2)
		local C = chan(r2)
		local one = C.Name(1):lower()
		out[r2] = nil
		local real = w.sendAddon -- (nobody else is heard there either: a driver's word would show the name works, and the rider goes there)
		w.sendAddon = function(self, client, prefix, text, chatType, target)
			local c = client ~= r2 and chatType == "CHANNEL" and self:channelOf(client.player, tonumber(target) or 0)
			if c and c.name:lower() == one then return 0 end
			return real(self, client, prefix, text, chatType, target)
		end
		if how ~= "never taken" then
			local send = r2.W.SendChannelOn
			r2.W.SendChannelOn = function(name, ...) return name:lower() ~= one and send(name, ...) end
		else
			local send = w.sendAddon
			w.sendAddon = function(self, client, prefix, text, chatType, target)
				local c = client == r2 and chatType == "CHANNEL" and self:channelOf(client.player, tonumber(target) or 0)
				if c and c.name:lower() == one then return T.H.SEND_RESULT.GeneralError end
				return send(self, client, prefix, text, chatType, target)
			end
		end
		local tried, longest, run, second, away = false, 0, 0, true, how:find("meanwhile", 1, true) and 6 or 0
		for s = 1, 480 do
			if run >= 1 and away > 0 then away = away - 1 say(r2, near, mid, 2)
			else say(r2, near, mid, 1) end
			w:advance(1)
			local on, two = false, false
			for _, e in ipairs(r2.player.channels) do
				on = on or e.name:lower() == one
				two = two or not e.pending and e.name:lower() == C.Name(2):lower()
			end
			run, second = on and run + 1 or 0, second and two
			tried, longest = tried or on, math.max(longest, run)
		end
		ok(tried, how .. ": setup: the first name is tried")
		ok(longest <= 60, how .. ": in the first name beside the second one for " .. longest .. " s at a stretch")
		ok(second, how .. ": in the second name all the time")
		T.clean(w)
	end
end)

-- One seat beside the rider's own name, four wishes for it (2.9.20 and 3.0.0 together): the trial above, the first name of a rider it
-- refused (lookHome), the visit to WuberNet, and the early look at the next name.
-- (3.0.0) The trial may end before the refusal is looked at: the refused name is no place any more, or the drivers name the second one by then.
-- The refusal counts all the same: the next question there came 4 minutes later instead of half a minute.
test("deaf name 300: a first name that refuses the rider while it is tried is no deaf name: it is asked again, and the rider goes there once it lets them in", function()
	for _, away in ipairs({ false, true }) do
		local w, near, _, _, r2, out, mid = split(2)
		local C, K, tag = chan(r2), r2.W.Mod("Net.ChannelSlots").K, away and "the drivers name the second name meanwhile: " or ""
		local one, open = C.Name(1), false
		out[r2] = nil
		w:disableChannel(one, function(c) return c == r2 and not open end)
		local function named(limit, fn)
			return til(w, limit, function() say(r2, near, mid, 1) return fn() end)
		end
		local first = named(K.DEAF_FIRST + 60, function() return (r2.refusedJoins or 0) > 0 end)
		ok(first, tag .. "the first name was tried, and refused the rider")
		open = true
		for _ = 1, away and 6 or 0 do say(r2, near, mid, 2) w:advance(1) end
		local took = named(K.HOME_AGAIN[1] * 4 / 3 + 30, function() return place(r2) == 1 end)
		ok(took, tag .. "on the first name soon after it lets the rider in")
		T.clean(w)
	end
end)
test("deaf name 300: the saved name gives nothing and the first one refuses the rider: the driver on the third name is listed within 15 s", function()
	-- (three wish for the one seat then: the first name asked again, the visit to WuberNet, and the early look, which finds the driver)
	for seed = 1, 3 do for _, saved in ipairs({ true, false }) do
		local w, tag = world(seed), (saved and "saved" or "new") .. ", seed " .. seed .. ": "
		w.channelLimit, w.numberEarly = 20, true
		local d, r = driver(w, "Far"), rider(w, "One")
		local C, two = chan(r), nil
		local function silent() -- (the second name takes this rider's joins and gives and takes nothing)
			for _, e in ipairs(two and r.player.channels or {}) do
				if not e.pending and e.name:lower() == two then
					e.deaf = true
					if w.channels[two] then w.channels[two].members[r] = nil end
				end
			end
		end
		local join, send = w.joinChannel, w.sendAddon
		function w.joinChannel(self, client, name)
			local a, b = join(self, client, name)
			self:after(self.joinDelay + 0.001, silent, client, "silent")
			return a, b
		end
		function w.sendAddon(self, client, ...) silent() return send(self, client, ...) end
		w:disableChannel(C.Name(1), function() return true end)
		w:disableChannel(C.Name(2), function(c) return c == d end)
		T.settle(w, 40)
		two = C.Name(2):lower()
		d.W.SetDriving(true)
		w:advance(80)
		eq(place(d), 3, tag .. "the driver is on the third name")
		if saved then
			local st = C.state()
			st.heardLive, st.heardAt = C.Name(2), r.env.GetServerTime and r.env.GetServerTime() or os.time()
		end
		Swarm.setWindow(r, true)
		local took = til(w, 60, function() return r.W.drivers[key(d)] ~= nil end)
		ok(took and took <= 15, tag .. "listed after " .. tostring(took))
		T.clean(w)
	end end
end)

-- A rider whom the first name refuses. The window was open once an hour ago: since then the second name is the rider's, and the first one
-- is asked from beside it as soon as the window opens again. v.joined: when WuberNet was joined last; v.late: s the rider's own words on
-- a channel take; v.silent: the second name takes the rider's joins and gives and takes nothing.
local function onSecond(seed)
	local w = world(seed)
	w.channelLimit = 20
	local v = { w = w, r = rider(w, "One"), late = 0 }
	local send, join, two = w.sendAddon, w.joinChannel, chan(v.r).Name(2):lower()
	local function silent()
		for _, e in ipairs(v.silent and v.r.player.channels or {}) do
			if not e.pending and e.name:lower() == two then
				e.deaf = true
				if w.channels[two] then w.channels[two].members[v.r] = nil end
			end
		end
	end
	function w.sendAddon(self, client, prefix, text, chatType, target)
		silent()
		if client ~= v.r or chatType ~= "CHANNEL" or v.late == 0 then return send(self, client, prefix, text, chatType, target) end
		self:after(v.late, function() send(self, client, prefix, text, chatType, target) end, client, "late")
		return 0
	end
	function w.joinChannel(self, client, name)
		if client == v.r and name:lower() == "wubernet" then v.joined = self.time end
		local a, b = join(self, client, name)
		self:after(self.joinDelay + 0.001, silent, client, "silent")
		return a, b
	end
	w:disableChannel(chan(v.r).Name(1), function() return true end)
	T.settle(w, 40)
	Swarm.setWindow(v.r, true)
	w:advance(40)
	Swarm.setWindow(v.r, false)
	w:advance(3700)
	v.joined = nil
	return v
end

test("deaf name 300: the rider's own words are back a second late: the visit to WuberNet begins as soon as the first name has refused, whatever the look's beat", function()
	-- (on a busy evening one rider in fifteen was held back for this one second and was on WuberNet six seconds later: the seat beside the
	-- second name still counted for the first one by then, and the join was tried again only at the next look, five seconds on)
	for _, late in ipairs({ 0, 0.8, 1.6 }) do for beat = 0, 4 do
		local v, tag = onSecond(1), ("%.1f s late, beat %d: "):format(late, beat)
		v.w:advance(beat)
		v.late = late
		Swarm.setWindow(v.r, true)
		local took = til(v.w, 40, function() return v.joined ~= nil end)
		ok(took and took <= (late <= 1 and 4 or 6), tag .. "WuberNet joined after " .. tostring(took))
		T.clean(v.w)
	end end
end)

-- (beat: s later that the window is opened. The moment decides which stop of Net.ChannelSpread the driver and the rider draw first: when
-- it is the same one they meet there after 6 s, else on the third name after 16 s at the latest, as it was before every open driver
-- held stops. So five moments, and the limit of a rider who draws no luck.)
test("deaf name 300: the second name gives nothing and nobody answers on WuberNet: the driver on the third name is listed within 16 s, whenever the window opens", function()
	for seed = 1, 3 do for _, beat in ipairs({ 0, 2, 4, 9, 17 }) do
		local v, tag = onSecond(seed), ("seed %d, beat %d: "):format(seed, beat)
		local w, r, two = v.w, v.r, chan(v.r).Name(2)
		local d = driver(w, "Far")
		w:disableChannel(two, function(c) return c == d end)
		w:advance(40)
		d.W.SetDriving(true)
		w:advance(80 + beat)
		eq(place(d), 3, tag .. "the driver is on the third name")
		v.late, v.silent = 0.5, true
		Swarm.setWindow(r, true)
		local took = til(w, 60, function() return r.W.drivers[key(d)] ~= nil end)
		ok(took and took <= 16, tag .. "listed after " .. tostring(took))
		T.clean(w)
	end end
end)
