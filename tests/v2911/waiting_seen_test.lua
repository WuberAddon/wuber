-- 2.9.11: waiting riders are judged by what the rider sees. A driver's row says how many riders wait (D field 13) and how many are
-- ahead (field 28). While a driver holds this player's ride, the player is one of them, so every release says busy, a rider in
-- the queue or a rider ahead in each of its D's then. A row that says less counts, for this player alone, with the riders they know
-- of (Net/Rides.lua W.SeenWaiting; Net/DriverList.lua: FreeOnly, "best", "offer", "ready").
--   nobody is told, nothing is sent, the words on the screens and the order by price stay ("Open now" shows who is free; 3.0.0: the
--   list's own order, who can summon now first, goes by it too, as it goes by the riders a row names)
--   in doubt the row counts as it is: every honest course below leaves everything as it was
-- WUBER_WAIT_SAY=1 prints what was heard. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2911 waiting"
local T = ...
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local test, eq, ok = T.test, T.eq, T.ok
local ANA, DEE = "Ana Smith", "Dee Ward"
local RIDERS = { "Bea Jones", "Cal Stone", "Dan Reed", "Eve Moss" }
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower()) end
local function until_(w, seconds, fn)
	for s = 1, seconds do
		w:advance(1)
		if fn() then return s end
	end
end

-- Ana drives at SPOT with two clickers; Dee drives there too, a little dearer, and nobody rides with her. o.row(b, a): what Ana's
-- D says instead of what she counts. o.auto: Ana invites by herself (else riders wait in her queue). o.next false: she has a
-- Wuber older than 3.0.0 that takes one rider after the other.
local function scene(o)
	o = o or {}
	local w = T.newWorld({ seed = o.seed or 1 })
	local a = T.driver(w, ANA, { spot = SPOT, shards = 20 })
	for _, n in ipairs({ "Click One", "Click Two" }) do
		w:addBot(n, { spot = SPOT })
		w:invite(a, n)
	end
	w:advance(1)
	local s = { w = w, a = a, r = {} }
	if o.dee ~= false then s.dee = T.driver(w, DEE, { spot = SPOT, shards = 20 }) end
	for i = 1, o.riders or 1 do s.r[i] = T.rider(w, RIDERS[i], { spot = FAR, money = 9000000 }) end
	w:advance(15)
	local DR = a.W.Drive
	for k, v in pairs({ autoInvite = o.auto ~= false, autoTrade = false, maxGroup = 10 }) do DR.SetOpt(k, v) end
	if o.next == false then Old.switch(a, false) end
	DR.SetPrice(20000)
	if o.row then
		local real = DR.NetBeacon
		DR.NetBeacon = function(...)
			local b = real(...)
			if b then o.row(b, a) end
			return b
		end
	end
	DR.SetOpen(true)
	if s.dee then
		s.dee.W.Drive.SetPrice(21000)
		s.dee.W.Drive.SetOpen(true)
	end
	ok(until_(w, 60, function()
		for _, r in ipairs(s.r) do if not r.W.drivers[key(ANA)] or s.dee and not r.W.drivers[key(DEE)] then return false end end
		return true
	end), "setup: listed")
	return s
end
-- the row that says nobody waits, whoever does
local function nobody(b) b.queue, b.ahead = 0, nil if b.state == "busy" then b.state = "open" end end

local function book(s, i)
	local ride = s.r[i].W.RequestRide(key(ANA))
	ok(ride, "setup: asked")
	ok(until_(s.w, 8, function() return ride.acceptedAt end), "setup: taken")
	return ride
end
local function joined(s, i)
	ok(until_(s.w, 40, function() return s.r[i].W.ride.state == "ingroup" end), "setup: in the group, not " .. tostring(s.r[i].W.ride.state))
end
-- the summon, the landing and the fare
local function served(s, i)
	local r, w = s.r[i], s.w
	w:summon(s.a, r.player.name)
	w:advance(2)
	eq(r.W.ride.state, "portal", "setup: the summon is up")
	r.W.AcceptSummon()
	w:advance(6)
	ok(r.W.ride.state == "arrived" or r.W.ride.state == "done", "setup: landed, not " .. tostring(r.W.ride.state)) -- (done: paid before)
end
-- the riders before rider i are summoned, pay and leave, until rider i is in the group (the group holds five)
local function served_before(s, i)
	local DR = s.a.W.Drive
	for _ = 1, #s.r do
		until_(s.w, 20, function() return s.r[i].W.ride.state == "ingroup" end)
		if s.r[i].W.ride.state == "ingroup" then return end
		for j = #s.r, 1, -1 do
			if j ~= i and s.r[j].W.ride and s.r[j].W.ride.state == "ingroup" then
				served(s, j)
				DR.Remove(DR.customers[key(RIDERS[j])], "paid")
				s.w:leave(RIDERS[j], "left")
				break
			end
		end
	end
	joined(s, i)
end
local function heard(s, i) return s.r[i or 1].W.drivers[key(ANA)] end
local function order(r, how)
	local out = {}
	for _, d in ipairs(r.W.DriverList.Sorted(how)) do if d.key == key(ANA) or d.key == key(DEE) then out[#out + 1] = d.name end end
	return table.concat(out, ",")
end
local function say(...) if os.getenv("WUBER_WAIT_SAY") then print("  ", ...) end end

---------------------------------------------------------------------------
-- A row that says less than the rider sees
---------------------------------------------------------------------------

test("2911 waiting: a row says nobody waits while the rider waits in the driver's group: to this rider the driver is not free now", function()
	local s = scene({ row = nobody })
	local r = s.r[1]
	eq(order(r, "best"), ANA .. "," .. DEE, "setup: the cheaper one first")
	eq(r.W.DriverList.FreeOnly(heard(s)), true, "setup: free by the row")
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	eq(heard(s).queue, 0, "setup: the row says nobody waits")
	eq(heard(s).state, "open", "setup: and open")
	served(s, 1)
	r.W.ClearRide()
	s.w:advance(5)
	local d = heard(s)
	say("row", d.state, d.queue, d.ahead)
	eq(r.W.DriverList.FreeOnly(d), false, "not one of the free drivers")
	eq(order(r, "ready"), DEE .. "," .. ANA, "among those ready now a free driver who asks a little more is before them")
	eq(r.W.UI.Drivers(nil, "price")[1].name, ANA, "the list by price stays cheapest first")
	-- (4.2.1) With the one rider seen waiting they stand where a driver stands who says "1 ahead": by the fare. Three seen waiting count, below.
	eq(order(r, "best"), ANA .. "," .. DEE, "best: the cheaper one first")
	eq(r.W.UI.Drivers()[1].name, ANA, "and in the list on the screen")
	local open = r.W.DriverList.Sorted("list", { free = true })
	eq(#open .. " " .. open[1].name, "1 " .. DEE, "open now: only the free one")
	eq(#r.W.UI.Drivers(), 2, "and nobody is gone from it")
	T.clean(s.w)
end)

local function seen(r) return r.W.SeenWaiting(key(ANA)) end

test("2911 waiting: in line the driver told the rider their place, and the row says fewer wait: it counts with that place", function()
	for _, c in ipairs({ { 0, 3 }, { 1, 3 }, { 3, 0 } }) do -- (what the row says, how many count: 3 is what it is)
		local s = scene({ riders = 3, auto = false, next = false, row = function(b) b.queue, b.ahead, b.state = c[1], nil, "open" end })
		for i = 1, 3 do book(s, i) end
		s.w:advance(5)
		eq(s.r[3].W.ride.position, 3, "setup: third in line")
		-- (it takes a row at least a minute after the booking, about one a minute comes, and then their place, told every minute)
		for _ = 1, 210 do s.w:advance(1) end
		eq(heard(s, 3).queue, c[1], "setup: the row")
		eq(seen(s.r[3]), c[2], "seen by the third, with a row that says " .. c[1])
		if c[2] == 3 then eq(order(s.r[3], "best"), DEE .. "," .. ANA, "three seen waiting: a free driver who asks a little more is before them") end
		eq(seen(s.r[1]), c[1] == 0 and 1 or 0, "seen by the first: only themselves")
		local W = s.r[3].W
		if c[2] > 0 then
			-- the price stays what counts most: 45 % dearer for three, as for a driver who says so
			local dee = W.drivers[key(DEE)]
			dee.orderPrice, dee.price = 28900, 28900
			local real = W.OrderPrice
			W.OrderPrice = function(d) return d.key == key(DEE) and dee.price or real(d) end
			eq(order(s.r[3], "best"), DEE .. "," .. ANA, "20 000 with three waiting is not before 28 900")
			dee.price = 29100
			eq(order(s.r[3], "best"), ANA .. "," .. DEE, "but before 29 100")
		end
		T.clean(s.w)
	end
end)

test("2911 waiting: it lasts an hour, or until a ride in which the row says it right; a rider who saw nothing is as before", function()
	local right = false
	local s = scene({ riders = 2, row = function(b) if not right then nobody(b) end end })
	local r = s.r[1]
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	served(s, 1)
	eq(seen(r), 1, "seen")
	eq(seen(s.r[2]), 0, "the other rider's list is as it was")
	eq(s.r[2].W.DriverList.FreeOnly(heard(s, 2)), true, "free by the row")
	eq(order(s.r[2], "best"), ANA .. "," .. DEE, "and before the dearer one")
	r.W.ClearRide()
	-- a second ride, and now the row counts them
	right = true
	s.a.W.Drive.Remove(s.a.W.Drive.customers[key(RIDERS[1])], "paid")
	s.w:leave(RIDERS[1], "left")
	s.w:move(RIDERS[1], FAR)
	r:fire("ZONE_CHANGED_NEW_AREA")
	s.w:advance(70)
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	eq(seen(r), 1, "until the summon it stands")
	served(s, 1)
	eq(seen(r), 0, "the row said it right all the way: over")
	T.clean(s.w)

	s = scene({ row = nobody })
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	served(s, 1)
	r = s.r[1]
	local at = r.env.GetTime()
	local real = r.env.GetTime
	for _, c in ipairs({ { 3590, 1 }, { 3620, 0 } }) do
		r.env.GetTime = function() return real() - real() + at + c[1] end
		eq(seen(r), c[2], c[1] .. " s later")
	end
	r.env.GetTime = real
	T.clean(s.w)
end)

test("2911 waiting: nothing is said or sent about it", function()
	local logs = {}
	for i, late in ipairs({ 60, 1e9 }) do
		local s = scene({ riders = 2, row = nobody })
		for _, r in ipairs(s.r) do r.W.Mod("Net.Rides").SEEN.LATE = late end
		book(s, 1)
		joined(s, 1)
		s.w:advance(150)
		served(s, 1)
		eq(seen(s.r[1]), i == 1 and 1 or 0, "setup: seen or not")
		s.w:advance(30)
		local out = {}
		for _, e in ipairs(s.w.addonLog) do out[#out + 1] = ("%.1f %s %s %s %s"):format(e.at, e.from, e.chatType, tostring(e.target), e.text) end
		logs[i] = table.concat(out, "\n")
		for _, r in ipairs(s.r) do
			for _, name in ipairs({ "rides", "notes", "seenDrivers", "hidden", "countsHeard" }) do
				ok(not tostring(r.W.db[name] and r.W.db[name][key(ANA)] and r.W.db[name][key(ANA)].n):find("%d"), "nothing is saved in " .. name)
			end
		end
		T.clean(s.w)
	end
	eq(logs[1] == logs[2], true, "every message is the same, to the letter, whether it was seen or not")
end)

---------------------------------------------------------------------------
-- Honest courses: everything stays as it was
---------------------------------------------------------------------------

-- Ana's D's reach everybody that many seconds late (her whispers do not)
local function lateRows(w, seconds)
	local send = w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		local was = self.latency
		if client.player.name == ANA and text:find("^D~") then self.latency = seconds end
		local res = send(self, client, prefix, text, ...)
		self.latency = was
		return res
	end
end
-- everything whispered to the rider in the next seconds is lost (a loading screen)
local function loseWhispers(w, name, seconds)
	local fire = w:clientOf(name)
	local real, till = fire.fire, w.time + seconds
	fire.fire = function(self, event, prefix, text, how, ...)
		if event == "CHAT_MSG_ADDON" and how == "WHISPER" and w.time < till then return end
		return real(self, event, prefix, text, how, ...)
	end
end

-- { what happens, the course (up to the summon), whether a row that says nobody waits is seen in the same course, options }
local COURSES = {
	{ "the summon takes eight minutes because the clickers are away", function(s) book(s, 1) joined(s, 1) s.w:advance(480) end, true },
	{ "two wait in the group, and one is summoned after the other", function(s)
		for i = 1, 2 do book(s, i) end
		for i = 1, 2 do joined(s, i) end
		s.w:advance(100)
		served(s, 1)
		s.w:advance(60)
		return 2
	end, true, { riders = 2 } },
	{ "the rider is slow to accept the invite, and in a fight", function(s)
		local r = s.r[1]
		r.W.db.autoAccept = false
		local ride = book(s, 1)
		s.w:enterCombat(r)
		s.w:advance(70)
		s.w:leaveCombat(r)
		eq(ride.state, "invited", "setup: not taken yet")
		r.popups.PARTY_INVITE = nil
		r.env.AcceptGroup()
		joined(s, 1)
		s.w:advance(90)
	end, true },
	{ "the rider lets an invite run out and asks again", function(s)
		local r = s.r[1]
		r.W.db.autoAccept = false
		book(s, 1)
		until_(s.w, 200, function() return not r.W.RideActive() end)
		ok(not r.W.RideActive(), "setup: that ride is over")
		r.popups.PARTY_INVITE = nil
		r.W.ClearRide()
		r.W.db.autoAccept = true
		s.w:advance(65)
		book(s, 1) joined(s, 1) s.w:advance(150)
	end, true },
	{ "a loading screen on the way, and what was whispered in it is lost", function(s)
		book(s, 1)
		joined(s, 1)
		s.w:advance(20)
		loseWhispers(s.w, RIDERS[1], 25)
		s.r[1]:fire("LOADING_SCREEN_ENABLED") s.r[1]:fire("PLAYER_LEAVING_WORLD")
		s.w:advance(25)
		s.r[1]:fire("LOADING_SCREEN_DISABLED") s.r[1]:fire("PLAYER_ENTERING_WORLD", false, false)
		s.w:advance(90)
	end, true },
	{ "lag: the driver's rows arrive 45 seconds late", function(s) lateRows(s.w, 45) book(s, 1) joined(s, 1) s.w:advance(200) end, true },
	{ "the queue fills in the seconds after the request", function(s)
		for i = 4, 1, -1 do ok(s.r[i].W.RequestRide(key(ANA)), "setup: asked") end
		served_before(s, 1)
		s.w:advance(90)
	end, true, { riders = 4 } },
	{ "a long line, no invites for five minutes, then one after the other", function(s)
		for i = 4, 1, -1 do book(s, i) end
		s.w:advance(300)
		s.a.W.Drive.SetOpt("autoInvite", true)
		served_before(s, 1)
		s.w:advance(90)
	end, true, { riders = 4, auto = false } },
	{ "one summon after the other (the driver takes no next rider)", function(s)
		for i = 2, 1, -1 do book(s, i) end
		s.w:advance(90)
		joined(s, 1)
		s.w:advance(90)
	end, true, { riders = 2, next = false } },
	{ "the driver reloads while the rider waits in the group", function(s)
		book(s, 1) joined(s, 1) s.w:advance(70)
		s.a = s.w:reload(s.a)
		s.w:advance(150)
	end, false },
	{ "the driver reloads while the riders are in line", function(s)
		for i = 2, 1, -1 do book(s, i) end
		s.w:advance(70)
		s.a = s.w:reload(s.a)
		s.w:advance(150)
		s.a.W.Drive.SetOpt("autoInvite", true)
		served_before(s, 1)
		s.w:advance(90)
	end, false, { riders = 2, auto = false } },
	{ "the rider reloads on the way", function(s)
		book(s, 1) joined(s, 1) s.w:advance(70)
		s.r[1] = s.w:reload(s.r[1])
		s.w:advance(150)
	end, false },
	{ "the driver's connection drops and comes back", function(s)
		book(s, 1) joined(s, 1) s.w:advance(70)
		local saved = s.w:logout(s.a)
		s.w:rosterChanged(s.r[1].player.group)
		s.w:advance(40)
		s.a.player.online = true
		-- (what the game had in memory was never saved)
		saved.Wuber.chars[key(ANA)].queue = nil
		s.a = s.w:addClient(ANA, { saved = saved, class = "WARLOCK", spot = SPOT, shards = 20 })
		s.w:rosterChanged(s.r[1].player.group)
		s.w:advance(120)
	end, false },
	{ "the rider pays before the summon", function(s)
		book(s, 1) joined(s, 1) s.w:advance(30)
		s.w:move(ANA, FAR)
		if s.w:openTrade(s.r[1].player, s.a.player) then
			s.w:tradeMoney(s.r[1].player, 20000)
			s.w:tradeAccept(s.r[1].player)
			s.w:tradeAccept(s.a.player)
		end
		s.w:move(ANA, SPOT)
		s.w:advance(150)
	end, false },
	{ "an older version or another addon whose rows carry no number of riders", function(s)
		local send = s.w.sendAddon
		function s.w:sendAddon(client, prefix, text, ...)
			if client.player.name == ANA and text:find("^D~") then
				local f = {}
				for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
				f[15], f[30] = "", f[30] and "" -- (behind "D~1~": fields 13 and 28)
				text = table.concat(f, "~")
			end
			return send(self, client, prefix, text, ...)
		end
		book(s, 1) joined(s, 1) s.w:advance(200)
		eq(heard(s).queue, nil, "setup: no number")
	end, false },
}

for _, c in ipairs(COURSES) do
	test("2911 waiting, an honest driver: " .. c[1], function()
		for _, says in ipairs({ "right", c[3] and "nobody" or nil }) do
			local o = { dee = false }
			for k, v in pairs(c[4] or {}) do o[k] = v end
			if says == "nobody" then o.row = nobody end
			local s = scene(o)
			local at = c[2](s) or 1
			served(s, at)
			local n = seen(s.r[at])
			say(c[1], says, n)
			if says == "right" then
				for i, r in ipairs(s.r) do
					eq(seen(r), 0, "rider " .. i .. " believes the row")
					local d = heard(s, i)
					if d then eq(r.W.DriverList.FreeOnly(d), d.state == "open" and (d.queue or 0) == 0 and not d.ahead and d.seats ~= 0, "free as the row says") end
				end
			else ok(n >= 1, "setup: the same course with a row that says nobody waits is seen") end
			T.clean(s.w, { throttled = true })
		end
	end)
end

-- the last row Ana sent, with other fields: { [number] = text }
local function rowWith(s, changes)
	local text
	for _, e in ipairs(s.w.addonLog) do if e.from == ANA and e.text:find("^D~") then text = e.text end end
	local f = {}
	for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	for i = #f + 1, 34 do f[i] = "" end
	f[26 + 2] = "" -- (the sender's own numbering)
	for i, v in pairs(changes) do f[i + 2] = v end
	return table.concat(f, "~")
end

test("2911 waiting, an honest driver: another driver of the same name, on another server, says nobody waits", function()
	local none = { [7] = "open", [13] = "0", [28] = "" }
	-- (what tells the two apart: the realm, the version, the title, many more summons, the place; the last one is the driver's own row)
	for i, c in ipairs({ { [15] = "Elsewhere" }, { [11] = "2.9.4" }, { [6] = "Portals by the lake" }, { [22] = "412" }, { [1] = "Ratchet", [2] = "1413" }, {} }) do
		local s = scene({ dee = false })
		book(s, 1)
		joined(s, 1)
		for k, v in pairs(none) do c[k] = v end
		s.w:advance(80)
		for _ = 1, 4 do
			s.w:inject(ANA, rowWith(s, c), "WHISPER", s.r[1])
			s.w:advance(5)
		end
		eq(heard(s).queue, 0, "setup: their row was heard")
		served(s, 1)
		eq(seen(s.r[1]), i == 6 and 1 or 0, "case " .. i)
		T.clean(s.w)
	end
end)

test("2911 waiting, an honest driver: rows on their way while the line moves", function()
	-- Each course: what the rider hears, in order: { "P", place }, { "D", queue } or { "W" } (a minute goes by); the last field: how many count.
	for i, c in ipairs({
		{ { "P", 3 }, { "D", 1 }, { "P", 1 }, { "P", 1 }, 0 }, -- (two were served; the place came after the row)
		{ { "P", 2 }, { "D", 1 }, { "I" }, 0 }, -- (the last word before the invite)
		{ { "P", 1 }, { "D", 0 }, { "I" }, 0 }, -- (the row that went out with the invite)
		{ { "P", 2 }, { "D", 2 }, { "D", 5 }, { "P", 2 }, 0 },
		{ { "P", 1 }, { "P", 3 }, { "D", 3 }, { "P", 3 }, 0 }, -- (others were taken first)
		{ { "P", 1 }, { "D", 1 }, { "P", 2 }, { "D", 2 }, { "P", 2 }, 0 }, -- (an older rider asked: my place rose just after a true row)
		{ { "P", 3 }, { "W" }, { "D", 1 }, { "P", 2 }, { "P", 2 }, 0 }, -- (place 1 got lost on its way, then an older rider asked)
		{ { "P", 3 }, { "W" }, { "D", 1 }, { "P", 3 }, 3 },
	}) do
		local s = scene({ dee = false, auto = false })
		local r = s.r[1]
		local ride = book(s, 1)
		s.w:advance(62)
		local send = s.w.sendAddon
		function s.w:sendAddon(client, ...) -- (from here on only the words below)
			if client.player.name == ANA then return 0 end
			return send(self, client, ...)
		end
		for j = 1, #c - 1 do
			local what, n = c[j][1], c[j][2]
			if what == "P" then s.w:inject(ANA, r.W.Encode("P", ride.id, n, 60), "WHISPER", r)
			elseif what == "W" then s.w:advance(62)
			elseif what == "D" then s.w:inject(ANA, rowWith(s, { [7] = "open", [13] = tostring(n), [28] = "" }), "WHISPER", r)
			else s.w:invite(s.a, RIDERS[1]) end
			s.w:advance(3)
		end
		eq(seen(r), c[#c], "case " .. i)
		T.clean(s.w)
	end
end)

test("2911 waiting, an honest driver: a crew of two Warlocks, and the other one summons the rider", function()
	for _, says in ipairs({ "right", "nobody" }) do
		local s = scene({ dee = false, row = says == "nobody" and nobody or nil })
		local b = T.driver(s.w, "Gil Hart", { spot = SPOT, shards = 20 })
		s.w:invite(s.a, "Gil Hart")
		s.w:advance(1)
		if b.popups.PARTY_INVITE then b.env.AcceptGroup() end
		s.w:advance(5)
		ok(b.player.group == s.a.player.group, "setup: one crew")
		b.W.Drive.SetOpen(true)
		s.w:advance(10)
		book(s, 1)
		joined(s, 1)
		s.w:advance(150)
		s.w:summon(b, RIDERS[1])
		s.w:advance(2)
		eq(s.r[1].W.ride.state, "portal", "setup: the summon is up")
		eq(seen(s.r[1]), says == "right" and 0 or 1, "the driver of the ride")
		eq(s.r[1].W.SeenWaiting("gil hart"), 0, "nothing about the other Warlock")
		T.clean(s.w, { throttled = true })
	end
end)

---------------------------------------------------------------------------
-- Side by side
---------------------------------------------------------------------------

-- Honest drivers at their own prices, and riders who ask Wuber for the best driver again and again: every request, every ride and
-- every message is the same with the look at the rows switched off. (2.9.11 held this against 2.9.10 too; version 3 has a lowest fare of
-- 1g and other lists, so its messages are not that one's: tests/oldnew/ compares the two.)
-- WUBER_WAIT_LONG=1: 40 minutes, with one more driver and rider.
test("2911 waiting: side by side, every honest driver gets the same riders as before", function()
	local LONG = os.getenv("WUBER_WAIT_LONG") == "1"
	local RIDE = { R = true, C = true, A = true, N = true, S = true, P = true, B = true, L = true, G = true, T = true }
	local DRIVERS = { { ANA, 20000 }, { DEE, 20500 }, { "Fay Hill", 21000 }, { "Gil Hart", 24000 } }
	local GO = { "Bea Jones", "Cal Stone", "Dan Reed", "Eve Moss", "Hal West" }
	if not LONG then DRIVERS[4], GO[5] = nil, nil end
	local function run(before, seed, old) -- (before: the look switched off, or with old that release's code)
		local w = T.newWorld({ seed = seed })
		local d, r, log, rides, looked = {}, {}, {}, 0, 0
		for i, x in ipairs(DRIVERS) do
			d[i] = T.driver(w, x[1], { spot = SPOT, shards = 28 })
			for k = 1, 2 do
				local n = ("Click %s%s"):format(({ "A", "B", "C", "D" })[i], ({ "a", "b" })[k])
				w:addBot(n, { spot = SPOT })
				w:invite(d[i], n)
			end
		end
		for i, n in ipairs(GO) do r[i] = T.rider(w, n, { spot = FAR, money = 90000000 }) end
		w:advance(15)
		for i, c in ipairs(d) do
			for k, v in pairs({ autoInvite = true, autoTrade = false, maxGroup = 10 }) do c.W.Drive.SetOpt(k, v) end
			if i == 2 then Old.switch(c, false) end
			c.W.Drive.SetPrice(DRIVERS[i][2])
			c.W.Drive.SetOpen(true)
		end
		w:advance(60)
		for _, c in ipairs(r) do
			local M = c.W.Mod("Net.Rides")
			if M.SEEN then if before then M.SEEN.LATE = 1e9 end looked = looked + 1 end
		end
		local since, nextAt = {}, {}
		for i = 1, #r do nextAt[i] = i * 25 end
		for t = 1, LONG and 2400 or 420 do
			w:advance(1)
			for i, c in ipairs(r) do
				local ride = c.W.ride
				if ride and ride.state == "ingroup" then
					since[i] = since[i] or t
					-- (the clickers are quick, slow or away: 20 s to four minutes)
					if t - since[i] >= 20 + (i * 53 + #log * 37) % 220 then
						local lock
						for _, x in ipairs(d) do if key(x.player.name) == ride.driverKey then lock = x end end
						log[#log + 1] = ("%d %s rides with %s for %s"):format(t, GO[i], ride.driverName or ride.driverKey, tostring(ride.price))
						rides = rides + 1
						w:summon(lock, GO[i])
						w:advance(2)
						c.W.AcceptSummon()
						w:advance(6)
						local cust = lock.W.Drive.customers[key(GO[i])]
						if cust then lock.W.Drive.Remove(cust, "paid") end
						w:leave(GO[i], "left")
						w:move(GO[i], FAR)
						c:fire("ZONE_CHANGED_NEW_AREA")
						c.W.ClearRide()
						since[i], nextAt[i] = nil, t + 30 + (i * 17) % 40
					end
				elseif not c.W.RideActive() and t >= nextAt[i] then
					if ride then c.W.ClearRide() end
					since[i], nextAt[i] = nil, t + 30
					c.W.Booking.Start(SPOT, 90000)
				end
			end
		end
		-- what the riders and drivers get: who rides with whom for how much, and the messages of the rides, for each pair in order
		local got = {}
		for _, line in ipairs(log) do
			local who = line:match("^%d+ (.-) rides")
			got[who] = (got[who] or "") .. line:gsub("^%d+ .- rides", " rides") .. ";"
		end
		for _, e in ipairs(w.addonLog) do
			local kind = e.text:match("^(%w+)")
			if e.chatType == "WHISPER" and RIDE[kind] then
				local pair = e.from .. " to " .. tostring(e.target)
				got[pair] = (got[pair] or "") .. kind
			end
		end
		for _, e in ipairs(w.addonLog) do log[#log + 1] = ("%.1f %s %s %s %s"):format(e.at, e.from, e.chatType, tostring(e.target), (e.text:gsub("%f[%d]2%.9%.1%d%f[%D]", "VER"):gsub("^(HI~.*)~%-$", "%1"))) end -- (each side names its own version; since 2.9.15 a hello says "-": in nobody's crew)
		for i, c in ipairs(r) do
			for _, x in ipairs(DRIVERS) do
				if not before then eq(c.W.SeenWaiting(key(x[1])), 0, GO[i] .. " believes " .. x[1]) end
			end
		end
		eq(looked, (before and old) and 0 or #r, "setup: which code ran")
		return log, rides, got
	end
	do
		local seed = LONG and 2 or 1
		local a, rides = run(true, seed)
		local b, _, now = run(false, seed)
		say("side by side with the look switched off", "rides", rides, "lines", #a)
		ok(rides >= (LONG and 40 or 6), "setup: enough rides, not " .. rides)
		for i = 1, math.max(#a, #b) do
			if a[i] ~= b[i] then error(("line %d differs:\n  before: %s\n  now:    %s"):format(i, tostring(a[i]), tostring(b[i])), 0) end
		end
		-- the released 2.9.10, where this clone has it: the same rides. (Until 2.9.17 every message was the same; 2.9.18 sends fewer
		-- names (K) on purpose, which moves the random waits of all that comes after)
		if old then
			local _, _, was = run(true, seed, old)
			local keys = {}
			for k in pairs(was) do keys[k] = true end
			for k in pairs(now) do keys[k] = true end
			for k in pairs(keys) do eq(now[k], was[k], "as with 2.9.10: " .. k) end
		end
	end
end)
