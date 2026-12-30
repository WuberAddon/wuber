-- 3.0.0: the channel names a player is in. A name that gives the player their own words back is a name of theirs again, whatever was
-- thought of it before; what was a driver's second name is an ordinary name for the rider that driver becomes; and a try beside the
-- own name gets the second seat, or it says nothing.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BEA, TESTCHAR = T.ANITA, T.BEA, T.TESTCHAR

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function spread(c) return c.W.Mod("Net.ChannelSpread") end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function inner(c) -- (what Net.ChannelSlots keeps)
	for i = 1, 60 do
		local n, v = debug.getupvalue(slots(c).tick, i)
		if n == "S" then return v end
	end
end
local function key(c) return c.W.Key(c.player.name) end
local function world(seed)
	local w = T.newWorld({ seed = seed or 1, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit, w.numberEarly = true, true, 20, true
	return w
end
local function til(w, limit, fn)
	local t0 = w.time
	while w.time - t0 <= limit do
		if fn() then return w.time - t0 end
		w:advance(0.5)
	end
	return nil
end
local function isIn(c, l)
	for _, e in ipairs(c.player.channels) do if e.name:lower() == l and not e.pending then return true end end
	return false
end

test("v300 names: a first name that refused a rider and lets them in again keeps them, also while nobody drives, and the next driver is found there", function()
	for seed = 1, 3 do
		local w = world(seed)
		local r = T.rider(w, TESTCHAR)
		local d = T.driver(w, ANITA)
		T.settle(w, 40)
		local one, no = chan(r).Name(1):lower(), true
		w:disableChannel(one, function(c) return no and c == r end)
		r.W.UI.Toggle()
		ok(til(w, 30, function() return place(r) == 2 and r.W.OnNetwork() end), "setup: refused, on the second name")
		w:advance(5)
		no = false
		local back = til(w, 300, function() return isIn(r, one) end)
		ok(back, "the first name lets this rider in again")
		w:advance(10)
		local out = 0
		for _ = 1, 120 do w:advance(1) if not isIn(r, one) then out = out + 1 end end
		eq(out, 0, "seed " .. seed .. ": seconds out of it in the two minutes after")
		eq(place(r), 1, "and it is the rider's own name")
		T.goOnline(d)
		ok(til(w, 15, function() return r.W.drivers[key(d)] end), "a driver who opens is found within 15 s")
		T.clean(w)
	end
end)

test("v300 names: a question of a rider who drove before is no copy of a driver's word: it comes back, and the name counts as alive", function()
	local w = world(2)
	local c, d2 = T.driver(w, ANITA), T.driver(w, BEA)
	T.settle(w, 40)
	T.goOnline(c)
	w:advance(20)
	local C, S = chan(c), slots(c)
	local two = C.Name(2)
	C.copyTo = two:lower() -- (as after a copy of this driver's D there)
	ok(C.isCopy(two, "D"), "control: a D there is a copy")
	ok(C.isCopy(two, "Q"), "and while the driver is open so is all they say there")
	c.W.SetDriving(false)
	ok(C.isCopy(two, "X"), "a late closing word too")
	eq(C.isCopy(two, "Q"), false, "a rider's question is not")
	w:advance(130)
	c.W.UI.Toggle(true)
	w:advance(20)
	c.env.JoinTemporaryChannel(two)
	w:advance(3)
	local at = w.time
	eq(c.W.SendChannelOn(two, "Q", "", "", "", "", "", "", "3.0.0", "ab12"), true, "asked there")
	w:advance(3)
	ok(C.echoedSince(two, 0), "it came back")
	local heard = false
	for _, l in pairs({ two:lower() }) do local st = C.state().live heard = heard or st == l end
	ok(heard, "and is noted as a name that works for this player")
	T.clean(w)
end)

-- A world of light clients. out[client] = true: the first name takes this client's joins and gives and takes nothing, without a word.
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local function quietWorld(seed)
	local w = T.newWorld({ seed = seed, frameStep = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local out = {}
	local function seat(client)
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
-- Four drivers on the first name and one on the second; a rider on the second one, whom the first one gave nothing.
local function split(seed)
	local w, out = quietWorld(seed)
	local ds = {}
	for i, name in ipairs({ "Near Test", "Mid Test", "Low Test", "Wide Test", "Far Test" }) do
		local c = Swarm.addClient(w, name, { light = true, driver = true })
		c.W.SetLocalDriver(function()
			if c.W.Char().drive ~= true then return nil end
			return { dest = "Orgrimmar", mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = 10000 + i * 100,
				service = c.W.Me(), state = "open", team = 3, seats = 4 }
		end)
		ds[i] = c
	end
	local r = Swarm.addClient(w, "Look Rider", { light = true })
	out[ds[5]], out[r] = true, true
	w:advance(20)
	for _, d in ipairs(ds) do d.W.SetDriving(true) end
	ok(til(w, 400, function() return place(ds[1]) == 1 and place(ds[5]) == 2 end), "setup: drivers on both names")
	Swarm.setWindow(r, true)
	ok(til(w, 400, function() return place(r) == 2 end), "setup: the rider is on the second one")
	w:advance(60)
	return w, out, ds, r
end
local function say(r, ds, places) for i, p in ipairs(places) do slots(r).noteNamed(key(ds[i]), p) end end

test("v300 names: the name a rider tries beside their own gets the second seat, also when drivers name the third one", function()
	for seed = 1, 2 do
		local w, out, ds, r = split(seed)
		out[r] = nil -- (the first name works for this rider from now on)
		local one, took = chan(r).Name(1):lower(), nil
		inner(r).deaf[one] = nil -- (the time it was left alone for is over)
		for s = 1, 40 do
			say(r, ds, { 1, 1, 3, 3, 1 })
			local plan = slots(r).plan()
			if s == 1 then eq(plan[2] and plan[2].name:lower(), one, "the second seat") end
			w:advance(1)
			if isIn(r, one) then took = s break end
		end
		ok(took, "seed " .. seed .. ": in the first name after " .. tostring(took) .. " s")
		T.clean(w)
	end
end)

test("v300 names: a try cut short because the rider opened as a driver, or left Wuber alone, does not count against that name", function()
	for _, how in ipairs({ "drives", "away" }) do
		local w, _, ds, r = split(2)
		local S, C = slots(r), chan(r)
		local one = C.Name(1):lower()
		-- (every join of the first name is a slow one: the try goes on for some seconds)
		local join = w.joinChannel
		function w.joinChannel(self, client, name) if client == r and name:lower() == one then return 0 end return join(self, client, name) end
		local began = nil
		for s = 1, 420 do
			say(r, ds, { 1, 1, 1, 1, 2 })
			w:advance(1)
			if inner(r).trial then began = s break end
		end
		ok(began, how .. ": setup: a try has begun")
		local was = S.role
		S.role = function() return how == "drives" and "driver" or nil end
		if how == "drives" then S.plan() else S.tick() end
		if how == "drives" then eq(inner(r).trial, nil, how .. ": the try is over at once") end
		w:advance(30)
		S.role = was
		w:advance(3)
		ok((inner(r).deaf[one] or -1e9) <= r.env.GetTime(), how .. ": the name is not put aside for it")
		T.clean(w)
	end
end)

test("v300 names: a stop that stays in the game's list after it was left holds up none of the looks after it", function()
	local w = world(5)
	local d = T.driver(w, ANITA)
	T.goOnline(d)
	w:advance(30)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	local stuck
	local leave = r.env.LeaveChannelByName
	r.env.LeaveChannelByName = function(name, ...)
		if spread(r).isName(name) and (not stuck or stuck == name:lower()) then stuck = name:lower() return end
		return leave(name, ...)
	end
	w:advance(220)
	ok(stuck, "setup: one stop cannot be left")
	eq(spread(r).status().stats.joins, spread(r).K.ROUND, "every look of the round was made")
	T.clean(w)
end)

test("v300 names: a channel of Wuber that the game puts in a chat window late is taken out again", function()
	local w = world(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	r.W.UI.Toggle()
	w:advance(20)
	local n = spread(r).Name(17)
	r.removedChannels = {}
	r:chatEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "7. " .. n, "", "", 0, 7, n)
	local gone = false
	for _, c in ipairs(r.removedChannels) do gone = gone or c:lower() == n:lower() end
	ok(gone, "out of the chat windows")
	T.clean(w)
end)

test("v300 names: a question that can not be sent is no try, and makes the next one wait no longer", function()
	local w = world(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	local S = slots(r)
	r.W.UI.Toggle()
	ok(til(w, 30, function() return S.status().stats.coldAsks > 0 end), "setup: the first question")
	local st = inner(r)
	st.takenAt = -1e9
	S.returned(r.W.CHANNEL) -- (the game gave it back)
	local send, blocked = r.W.SendChannel, 0
	r.W.SendChannel = function(kind, ...) if kind == "Q" then blocked = blocked + 1 return false end return send(kind, ...) end
	for _ = 1, 8 do S.coldAsk(true) end
	ok(blocked >= 8, "setup: none could be sent")
	eq(st.cold.back, 0, "no longer wait")
	eq(st.cold.tries, 1, "and no try more")
	r.W.SendChannel = send
	local at = S.status().stats.coldAsks
	w:advance(1)
	S.coldAsk(true)
	w:advance(50)
	ok(S.status().stats.coldAsks - at <= 3, "then a question or two, not one for each that never went: " .. S.status().stats.coldAsks - at)
	T.clean(w)
end)
