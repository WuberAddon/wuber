-- Both names of the walk (2.9.11, Net.ChannelScale "Both names", Net.RingTurn Mod.passed): a driver who speaks on the first name
-- says it on the second one too while somebody is there, and passes on whom they hear on the other one; nothing in a world on
-- one name; the second name's own drivers always go first; and a driver passed on is only ever added below the others or asked.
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

test("both names 2911: a world on one name: nothing is ever sent on the second one, and no driver is passed on", function()
	local w = world(1)
	local ds = { driver(w, "Aa", 10000), driver(w, "Bb", 11000), driver(w, "Cc", 12000) }
	local r = rider(w, "One")
	w:advance(20)
	for _, d in ipairs(ds) do d.W.SetDriving(true) end
	Swarm.setWindow(r, true)
	local t = w.time
	for i = 1, 20 do ds[1 + i % 3].price = 10000 + 100 * i w:advance(60) end
	for _, d in ipairs(ds) do
		eq(place(d), 1, d.player.name .. " speaks on the first name")
		eq(chan(d).status().copies, 0, d.player.name .. ": no copy")
		eq(scale(d).status().passed, 0, d.player.name .. ": nobody passed on")
	end
	for _, e in ipairs(w.addonLog) do
		if e.at >= t and e.chatType == "CHANNEL" and (e.text or ""):match("^D~") then eq(select(2, e.text:gsub("~", "~")) < 36, true, "no field 35: " .. e.text) end
	end
	T.clean(w)
end)

test("both names 2911: a driver on the first name is heard at first hand on the second one, changes and closing too, and never moves there", function()
	for seed = 1, 2 do
		local w, near, _, _, r2 = split(seed)
		local row = function() return r2.W.drivers[key(near)] end
		ok(til(w, 330, function() return row() and not row().told and row().chanOn ~= nil end), "seed " .. seed .. ": heard on the second name")
		near.price = 15500
		local took = til(w, 30, function() return row() and row().price == 15500 end)
		ok(took, "seed " .. seed .. ": the new price is there within 30 s (" .. tostring(took) .. ")")
		eq(place(near), 1, "seed " .. seed .. ": the driver speaks on the first name as before")
		eq(chan(near).current():lower(), chan(near).Name(1):lower(), "seed " .. seed .. ": and stays there: a copy's echo moves nobody")
		eq(chan(near).status().testSends, 0, "seed " .. seed .. ": a copy is no test")
		near.W.SetDriving(false)
		ok(til(w, 10, function() return row() == nil end), "seed " .. seed .. ": closing is heard there too")
		T.clean(w)
	end
end)

test("both names 2911: a copy names the driver's own name to a rider who hears that one, and the second name to a rider who does not", function()
	local w, near, _, r1, r2 = split(3)
	w:advance(330)
	local slots = function(c) return c.W.Mod("Net.ChannelSlots") end
	local f = { [7] = "open", [27] = "1" }
	local two = chan(r1).Name(2)
	for _, r in ipairs({ r1, r2 }) do -- (this driver is the only voice)
		for k in pairs(r.W.drivers) do if k ~= key(near) then r.W.drivers[k] = nil end end
		slots(r).heard("D", key(near), f, two)
	end
	eq(next((slots(r1).named())), 1, "the rider on the first name stays with it")
	eq(next((slots(r2).named())), 2, "the rider it gives nothing stays where this driver is heard")
	T.clean(w)
end)

test("both names 2911: a rider's look at the second name while they live on the first one starts nothing there", function()
	local w = world(4)
	local d, r = driver(w, "Aa", 10000), rider(w, "One")
	w:advance(20)
	d.W.SetDriving(true)
	w:advance(60)
	local one, two = chan(d).Name(1):lower(), chan(d).Name(2):lower()
	scale(d).noteThere(one, "Q", key(r), {})
	w:advance(200)
	scale(d).noteThere(two, "Q", key(r), {})
	w:advance(330)
	eq(chan(d).status().copies, 0, "asked on the first name a while ago: that is where this rider listens")
	scale(d).noteThere(two, "Q", "Another Rider", {})
	w:advance(60)
	ok(chan(d).status().copies > 0, "one who only asks on the second name gets a copy")
	T.clean(w)
end)

test("both names 2911: a driver whose one message was lost speaks on the second name for a moment: the others say nothing there", function()
	local w = world(6)
	local ds = {}
	for i = 1, 6 do ds[i] = driver(w, string.char(64 + i, 96 + i), 10000 + 100 * i) end
	w:advance(20)
	for _, d in ipairs(ds) do d.W.SetDriving(true) end
	w:advance(400)
	local a, lost, two = ds[1], false, false
	w.echoDelay = function(client) -- (one message of A's never comes back)
		if client == a and not lost then lost = true return math.huge end
	end
	a.price = 15000
	for _ = 1, 200 do w:advance(1) two = two or place(a) == 2 end
	ok(lost and two, "setup: A went to the second name")
	eq(place(a), 1, "A is back on the first name")
	for i = 1, 6 do eq(chan(ds[i]).status().copies, 0, ds[i].player.name .. " sent nothing for that") end
	T.clean(w)
end)

test("both names 2911: a driver only heard on the second name is passed on to the riders on the first one, asked, and listed by their own word", function()
	local passed = 0 -- (in one scene or another a table the rider asked for a moment before says it first)
	for seed = 1, 3 do
		local w, near, _, r1, _, out, mid = split(seed)
		-- (tables would say it as well, later: none here, so that what is seen is what was passed on)
		for _, c in ipairs({ near, mid }) do c.W.Mod("Net.RingList").turnTable = nil end
		r1.W.Mod("Net.ChannelSlots").K.BRIDGE_MAX = -1 -- (nor a short look at the second name of the rider's own)
		w:advance(300)
		local new = driver(w, "New", 9000) -- (nobody has ever heard of this one)
		out[new] = true
		w:advance(5)
		new.W.SetDriving(true)
		ok(til(w, 120, function() return place(new) == 2 end), "seed " .. seed .. ": on the second name")
		local row = function() return r1.W.drivers[key(new)] end
		local took = til(w, 45, function() return row() ~= nil end)
		ok(took, "seed " .. seed .. ": listed on the first name within 45 s (" .. tostring(took) .. ")")
		passed = passed + math.min(1, turn(r1).TT.st.passed or 0)
		-- (2.9.15: nobody is listed on others' word before a whisper got there, tests/v2915/told_reach_test.lua; the answer to it is here first)
		ok(til(w, 5, function() return row() and not row().told end), "seed " .. seed .. ": by their own word")
		eq(place(new), 2, "seed " .. seed .. ": the driver still speaks on the second name")
		T.clean(w)
	end
	ok(passed >= 1, "by what was passed on in " .. passed .. " of 3 scenes")
end)

---------------------------------------------------------------------------
-- What a stranger can do with it: nothing
---------------------------------------------------------------------------
-- A rider with the window open who lists two drivers heard on the channel, and the questions this rider sends from now on.
local function listed(seed)
	local w = world(seed)
	local a, b, r = driver(w, "Aa", 10000), driver(w, "Bb", 20000), rider(w, "One")
	w:advance(20)
	a.W.SetDriving(true) b.W.SetDriving(true)
	Swarm.setWindow(r, true)
	ok(til(w, 120, function()
		local x, y = r.W.drivers[key(a)], r.W.drivers[key(b)]
		return x and y and not x.told and not y.told
	end), "both listed at first hand")
	w:advance(50)
	return w, a, b, r
end
local function row(w, c, o)
	return { name = o.name or c.player.name, key = o.key or key(c), state = o.state or "o", price = o.price or c.price, age = 0, mark = 1, place = o.place or "Orgrimmar" }
end
local function asks(w, r, who, from)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.at >= from and e.from == r.player.name and e.chatType == "WHISPER" and (e.text or ""):match("^Q~") and e.target == who.player.name then n = n + 1 end
	end
	return n
end

test("both names 2911: what is passed on otherwise of a listed driver changes nothing: neither closed nor busy nor another price or place; that driver is asked", function()
	for _, o in ipairs({ { state = "g", price = 0 }, { state = "b" }, { price = 500000 }, { price = 9000 }, { place = "Undercity" } }) do
		local w, a, b, r = listed(1)
		local d, t = r.W.drivers[key(a)], w.time
		local state, price, dest, at = d.state, d.price, d.dest, nil
		for i, x in ipairs(r.W.DriversSorted()) do if x == d then at = i end end
		turn(r).passed(key(b), { row(w, a, o) })
		d = r.W.drivers[key(a)]
		ok(d ~= nil and not d.told, "still listed at first hand")
		eq(table.concat({ d.state, d.price, d.dest }, " "), table.concat({ state, price, dest }, " "), "as the driver said it")
		for i, x in ipairs(r.W.DriversSorted()) do if x == d then eq(i, at, "at the same place in the list") end end
		-- (a driver asked just before that is asked again only K.OPEN_SKIP s after it)
		ok(til(w, r.W.Mod("Net.RingRider").K.OPEN_SKIP + 20, function() return asks(w, r, a, t) > 0 end), "and asked soon")
		w:advance(20)
		d = r.W.drivers[key(a)]
		eq(table.concat({ d.state, d.price, d.dest }, " "), table.concat({ state, price, dest }, " "), "their own answer stands")
		T.clean(w)
	end
end)

test("both names 2911: the first D a rider ever hears of a driver is read whole: whom it passes on is taken with it", function()
	local w, a, b, r = listed(7)
	r.W.Mod("Net.Base").NETK.REACH_GATE = false -- (2.9.15: Ghost is nobody; what is read is looked at here, not who can be reached)
	local text = r.W.Mod("Net.RingList").packRow(row(w, a, { name = "Ghost Test", key = r.W.Key("Ghost Test"), price = 12000 }), 1)
	ok(text, "a row")
	b.W.Mod("Net.Beacons").scalePass = function() return text .. "@Orgrimmar" end
	r.W.drivers[key(b)] = nil
	b.price = 15500
	ok(til(w, 40, function() return r.W.drivers[key(b)] ~= nil and r.W.drivers[key(b)].price == 15500 end), "heard again")
	local d = r.W.drivers[r.W.Key("Ghost Test")]
	ok(d and d.told, "and whom they pass on is a row at once")
	T.clean(w)
end)

test("both names 2911: a name nobody listed is added once as a row below the others, and only a listed open driver's word adds one", function()
	local w, a, b, r = listed(2)
	r.W.Mod("Net.Base").NETK.REACH_GATE = false -- (2.9.15: as above)
	local new = row(w, a, { name = "Ghost Test", key = r.W.Key("Ghost Test"), price = 100 * 100 })
	turn(r).passed(r.W.Key("Nobody Test"), { new })
	eq(r.W.drivers[new.key], nil, "a player who is not listed passes on nobody")
	r.W.drivers[key(b)].told = true
	turn(r).passed(key(b), { new })
	eq(r.W.drivers[new.key], nil, "nor does one known by hearsay")
	r.W.drivers[key(b)].told = nil
	turn(r).passed(key(b), { new })
	local d = r.W.drivers[new.key]
	ok(d and d.told == true, "added as a told row")
	local list = r.W.DriversSorted()
	eq(list[#list], d, "under the drivers heard at first hand, also at a lower price")
	turn(r).passed(key(a), { row(w, a, { name = "Ghost Test", key = new.key, price = 90 * 100 }) })
	eq(d.price, 10000, "another price of a told row changes nothing either")
	local rows = {}
	for i = 1, 30 do rows[i] = row(w, a, { name = "Fake" .. string.char(96 + i % 26 + 1) .. string.char(97 + math.floor(i / 26)) .. " Test" }) rows[i].key = r.W.Key(rows[i].name) end
	turn(r).passed(key(b), rows)
	local n = 0
	for _, x in pairs(r.W.drivers) do if x.told then n = n + 1 end end
	ok(n <= r.W.Mod("Net.RingRider").K.TOLD_PER_TELLER, "one driver's word fills no list (" .. n .. ")")
	Swarm.setWindow(r, false)
	w:advance(5)
	local before = turn(r).TT.st.passed or 0
	turn(r).passed(key(a), { new })
	eq(turn(r).TT.st.passed or 0, before, "nothing is taken with the window closed")
	T.clean(w)
end)

test("both names 2911: false news of every driver costs a rider a few questions a minute, never more", function()
	local w = world(3)
	local ds, r = {}, rider(w, "One")
	for i = 1, 12 do ds[i] = driver(w, "Drv" .. string.char(96 + i), 10000 + 100 * i) end
	w:advance(20)
	for _, d in ipairs(ds) do d.W.SetDriving(true) end
	Swarm.setWindow(r, true)
	w:advance(90)
	local K, t = r.W.Mod("Net.RingRider").K, w.time
	local out0 = #turn(r).TT.passAsks
	for _ = 1, 40 do
		local rows = {}
		for i = 2, 12 do rows[#rows + 1] = row(w, ds[i], { state = "g", price = 0 }) end
		turn(r).passed(key(ds[1]), rows)
		w:advance(1)
	end
	ok(#turn(r).TT.passAsks - out0 <= K.PASS_ASKS, "at most " .. K.PASS_ASKS .. " in " .. K.POLL .. " s (" .. #turn(r).TT.passAsks .. ")")
	for i = 2, 12 do ok(r.W.drivers[key(ds[i])] ~= nil, "still listed: " .. ds[i].player.name) end
	-- and whoever is proven wrong is not listened to any more: nobody can have a driver asked again and again
	for _ = 1, 300 do
		turn(r).passed(key(ds[1]), { row(w, ds[2], { state = "g", price = 0 }) })
		w:advance(1)
	end
	local late = 0
	for _, at in ipairs(turn(r).TT.passAsks) do if r.W.Mod("Net.Base").now() - at < 200 then late = late + 1 end end
	eq(late, 0, "minutes on, false news makes this rider ask nobody")
	ok(turn(r).TT.passWrong[key(ds[1])].n >= K.PASS_WRONG, "that driver's news is not taken any more")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Room, size, reading
---------------------------------------------------------------------------
test("both names 2911: a copy waits while the second name's own drivers would have to: a crowd there is never slowed by us", function()
	-- (3.0.0: three seeds. Each try to go has a chance, and each one that fails doubles the wait, up to K.THERE_MAX s: of twelve seeds
	-- eleven go after 58 to 126 s and one, seed 1, after 223)
	local soon = 0
	for seed = 1, 3 do
		local w, near = split(seed)
		local two = chan(near).Name(2):lower()
		local K = scale(near).K
		local function crowd(drivers, msgs)
			local f = {} f[27] = "2"
			for i = 1, math.max(drivers, msgs) do scale(near).noteThere(two, "D", "crowd " .. (i % drivers + 1), f) end
		end
		w:advance(61)
		local before = chan(near).status().copies
		crowd(30, 14)
		near.price = 17700
		w:advance(20)
		eq(chan(near).status().copies, before, "30 drivers and 30 messages in the last minute there: no copy")
		ok((K.T - 30) * K.SHARE / 30 < 1, "(their own rule would hold them)")
		eq(sentOn(w, chan(near).Name(1), w.time - 20, near) >= 1, true, "on the first name the change went at once")
		local took = til(w, 300, function() return chan(near).status().copies > before end)
		ok(took, "seed " .. seed .. ": it goes once there is room again")
		if took <= 180 then soon = soon + 1 end
		T.clean(w)
	end
	ok(soon >= 2, "within three minutes in most worlds: " .. soon .. " of 3")
end)

test("both names 2911: a D with passed-on drivers stays within 250 bytes, keeps every other field, and an odd field 35 reads as nobody", function()
	local w, near, far, r1, _, _, mid = split(2)
	mid = key(mid)
	w:advance(400)
	local longest, seen = 0, 0
	for _, e in ipairs(w.addonLog) do
		if e.chatType == "CHANNEL" and (e.text or ""):match("^D~") then
			longest = math.max(longest, #e.text)
			local _, _, f = near.W.Decode(e.text)
			if f[35] and f[35] ~= "" then
				seen = seen + 1
				local rows = scale(near).passRead(f[35])
				ok(#rows >= 1 and #rows <= scale(near).K.PASS_ROWS, "read again: " .. f[35])
				ok(rows[1].key == key(far) or rows[1].key == key(near) or rows[1].key == mid, "a driver of the other name: " .. rows[1].key)
				ok((f[26] or "") ~= "" and (f[27] == "1" or f[27] == "2"), "the order number and the place are there")
			end
		end
	end
	ok(seen > 0, "some D passed a driver on (" .. seen .. ")")
	ok(longest <= 250, "no D over 250 bytes (" .. longest .. ")")
	for _, x in ipairs({ "", ";", "@", "x@y", ("a"):rep(400), "1101abc@", "zzzzzzzz@#zz;;;", "0100Far Test" }) do
		eq(#scale(r1).passRead(x), 0, "nobody in " .. x:sub(1, 20))
	end
	eq(#scale(r1).passRead(nil), 0, "nobody in nothing")
	T.clean(w)
end)

test("both names 2911: a driver whom one lost test message sent past the second name is back where the others are after a few minutes", function()
	for seed = 1, 3 do
		local w, out = world(seed)
		local far, late = driver(w, "Far", 12000), driver(w, "Late", 13000)
		out[far] = true
		w:advance(20)
		far.W.SetDriving(true) late.W.SetDriving(true)
		ok(til(w, 400, function() return place(far) == 2 and place(late) == 1 end), "one driver on each name")
		w:advance(120)
		-- now the first name goes silent for the second driver as well, and the first message on the second name is lost
		out[late] = true
		local one, two, lost = chan(late).Name(1):lower(), chan(late).Name(2):lower(), false
		for _, e in ipairs(late.player.channels) do if e.name:lower() == one then e.deaf = true end end
		w.channels[one].members[late] = nil
		local real, on = w.sendAddon, nil
		w.sendAddon = function(self, c, prefix, text, chatType, target, ...)
			local e = chatType == "CHANNEL" and self:channelOf(c.player, tonumber(target))
			on = e and e.name:lower() or nil
			return real(self, c, prefix, text, chatType, target, ...)
		end
		w.echoDelay = function(c)
			if c == late and on == two and not lost and chan(late).doubting() then lost = true return math.huge end
		end
		late.price = 14000
		ok(til(w, 600, function() return place(late) ~= 1 and not chan(late).doubting() end), "seed " .. seed .. ": moved on")
		ok(lost, "seed " .. seed .. ": the first message there was lost")
		-- (2.9.9: half an hour, the skipped name's whole rest)
		local took = til(w, 420, function() return place(late) == 2 end)
		ok(took, "seed " .. seed .. ": on the second name, where the other one is (" .. tostring(took) .. " s)")
		w:advance(300)
		eq(place(late), 2, "seed " .. seed .. ": and stays")
		T.clean(w)
	end
end)

test("both names 2911: a rider who is given nothing on the first name goes to the second one, where a driver is heard, and stays; a rider who hears a lone driver never leaves", function()
	for seed = 1, 2 do
		local w, near, far, r1, r2 = split(seed)
		-- (the drivers of the first name answer this rider by whisper, and each answer names the first name)
		local listens, there = 0, 0
		w:advance(400)
		for _ = 1, 40 do
			w:advance(30)
			listens = listens + 1
			if place(r2) == 2 then there = there + 1 end
			eq(place(r1), 1, "seed " .. seed .. ": the rider who hears the first name stays there")
		end
		ok(there >= listens * 0.8, "seed " .. seed .. ": the other one is on the second name nearly all the time (" .. there .. " of " .. listens .. ")")
		T.clean(w)
	end
	local w = world(4)
	local d, r = driver(w, "Aa", 10000), rider(w, "One")
	w:advance(20)
	d.W.SetDriving(true)
	Swarm.setWindow(r, true)
	w:advance(60)
	r.W.Mod("Net.ChannelSlots").heard("Q", "somebody", {}, chan(r).Name(2)) -- (a message on another name, once)
	for _ = 1, 60 do w:advance(30) eq(place(r), 1, "one quiet driver is enough to stay") end
	T.clean(w)
end)

test("both names 2911: a quiet name is no deaf one: whoever speaks on another name takes no rider off it", function()
	for seed = 1, 3 do
		local w = world(20 + seed)
		local r = rider(w, "One")
		w:advance(30)
		Swarm.setWindow(r, true)
		w:advance(20)
		local S, one, two = r.W.Mod("Net.ChannelSlots"), chan(r).Name(1), chan(r).Name(2)
		-- (what the game would deliver: a D on a name, heard by a rider who is in it, else the driver's whispered answer)
		local function speak(who, at)
			local name = at == 1 and one or two
			local now, inside = r.W.Mod("Net.Base").now(), false
			for _, e in ipairs(r.player.channels) do inside = inside or not e.pending and e.name:lower() == name:lower() end
			r.W.drivers[who] = { key = who, name = who, addr = who, state = "open", heard = now, whisperAt = now }
			if inside then S.heard("D", who, { [7] = "open", [27] = tostring(at) }, name) else S.noteNamed(who, at) end
		end
		local honest = { "Honesta-Realm", "Honestb-Realm", "Honestc-Realm" }
		for _, who in ipairs(honest) do speak(who, 1) end
		ok(til(w, 60, function() return place(r) == 1 end), "seed " .. seed .. ": on the first name")
		local due, off, away = w.time + 540, 0, 0
		for s = 1, 5400 do
			-- (three drivers who speak as seldom as a driver may and in the same second, and two who say something on the second
			-- name every minute)
			if w.time >= due then
				for _, who in ipairs(honest) do speak(who, 1) end
				due = w.time + 540
			end
			if s % 60 == 0 then speak("Loudone-Realm", 2) speak("Loudtwo-Realm", 2) end
			w:advance(1)
			off = place(r) == 1 and 0 or off + 1
			away = math.max(away, off)
		end
		eq(away, 0, "seed " .. seed .. ": seconds in one go off the quiet name")
		T.clean(w)
	end
end)

-- (a 2.9.9 driver takes the name they heard a driver on last for the one that driver speaks on: whose turn a rider in the trade
-- chat is goes by it, and after a copy both sides would leave that rider to each other)
test("both names 2911: a driver's own name is where the others hear them last: the copy goes first, and one that had to wait is followed by the beacon there", function()
	for _, version in ipairs({ "2.9.9", "2.9.11" }) do for seed = 1, 2 do
		local w, out = world(seed)
		local near, mid, far, r2 = driver(w, "Near", 11000), driver(w, "Mid", 11500, version), driver(w, "Far", 12000), rider(w, "Two")
		out[far], out[r2] = true, true
		w:advance(20)
		near.W.SetDriving(true) mid.W.SetDriving(true) far.W.SetDriving(true)
		Swarm.setWindow(r2, true)
		ok(til(w, 400, function() return place(near) == 1 and place(far) == 2 and chan(near).status().copies > 0 end), "seed " .. seed .. ": the first copy")
		eq((near.W.drivers[key(mid)] or {}).ver, version, "the other driver's version")
		local names, behind, worst, t, lost = { chan(near).Name(1), chan(near).Name(2) }, 0, 0, w.time, 0
		w.echoDelay = function(c) if c == near and lost > 0 then lost = lost - 1 return math.huge end end
		for s = 1, 900 do
			if s % 45 == 0 then near.price = 11000 + s end
			if s % 200 == 150 then lost = 1 end -- (now and then a beacon of theirs does not come back: the copy after it waits)
			w:advance(1)
			local _, _, at1 = sentOn(w, names[1], t - 60, near)
			local _, _, at2 = sentOn(w, names[2], t - 60, near)
			behind = at2 and at2 > (at1 or 0) and behind + 1 or 0
			worst = math.max(worst, behind)
		end
		local there, here = sentOn(w, names[2], t, near), sentOn(w, names[1], t, near)
		local who = version .. ", seed " .. seed
		ok(there >= 15, who .. ": the copies go: " .. there)
		if version == "2.9.9" then ok(worst <= 8, who .. ": the longest time (s) in which a copy was the last word: " .. worst) end
		ok(here <= 32, who .. ": beacons on their own name in 15 minutes: " .. here)
		if version == "2.9.11" then ok(here <= 26, who .. ": none more for a driver who reads the name in the copy: " .. here) end
		T.clean(w)
	end end
end)

test("both names 2911: every place of the list, passed on as it travels, is the place its driver said; another one is still asked about", function()
	local w, a, b, r = listed(1)
	local RL, TT, W = r.W.Mod("Net.RingList"), turn(r).TT, r.W
	local d, n = W.drivers[key(a)], 0
	for _, p in ipairs(W.PLACES) do
		local sent = RL.placeRead(RL.placeWire(W.Clean(W.PlaceWireText(p.name), 40)))
		TT.passed[key(a)] = nil
		d.dest = p.name
		turn(r).passed(key(b), { row(w, a, { place = sent, price = d.price }) })
		eq(TT.passed[key(a)], nil, p.name .. " passed on as " .. tostring(sent))
		n = n + 1
	end
	ok(n >= 100, "places looked at: " .. n)
	d.dest = "Orgrimmar"
	turn(r).passed(key(b), { row(w, a, { place = "Undercity", price = d.price }) })
	ok(TT.passed[key(a)], "another place is a question to that driver")
	T.clean(w)
end)

test("both names 2911: a second name where the driver's copies come back counts as the driver's own; else the page never says riders can see the driver", function()
	for _, back in ipairs({ true, false }) do
		local w, out = world(1)
		local d, ps, r = T.driver(w, T.ANITA), {}, rider(w, "Two")
		out[r] = true
		for i = 1, 3 do ps[i] = driver(w, "Far" .. string.char(96 + i), 12000 + 100 * i) out[ps[i]] = true end
		w:advance(20)
		for _, p in ipairs(ps) do p.W.SetDriving(true) end
		w:advance(200)
		local two = chan(d).Name(2):lower()
		d.W.Mod("Net.ChannelSpread").on = function() return false end -- (3.0.0: on a stop the rider would find the driver, and the tick be true)
		if not back then -- (the second name gives and takes nothing here either)
			local join = w.joinChannel
			function w.joinChannel(self, client, name)
				local x, y = join(self, client, name)
				if client == d and name:lower() == two then
					self:after(self.joinDelay + 0.002, function()
						for _, e in ipairs(d.player.channels) do if e.name:lower() == two then e.deaf = true end end
						if w.channels[two] then w.channels[two].members[d] = nil end
					end, d, "seat")
				end
				return x, y
			end
		end
		T.goOnline(d, { price = 5000 })
		Swarm.setWindow(r, true)
		w:advance(300)
		eq(place(d), 1, "the driver speaks on the first name")
		local named, seen = 0, 0
		for _ = 1, 60 do
			w:advance(10)
			for _, p in ipairs(back and {} or ps) do -- (known by their whispers alone, which name the second one)
				local now = d.W.Mod("Net.Base").now()
				d.W.drivers[key(p)] = { key = key(p), name = p.player.name, addr = p.player.name, state = "open", price = p.price, dest = "Orgrimmar", heard = now, whisperAt = now }
				d.W.Mod("Net.ChannelSlots").noteNamed(key(p), 2)
			end
			local s = d.W.Driver.ReachState(d.env.GetTime())
			if d.W.Driver.ReachFacts().most then named = named + 1 end
			if s.key == "ok" then seen = seen + 1 end
		end
		if back then
			eq(named, 0, "looks at which the driver's Wuber held the other name for the one most are on")
			ok(seen >= 50, "looks at which it said riders can: " .. seen .. " of 60")
		else
			ok(named >= 50, "nothing comes back there: looks at which the driver's Wuber knows it: " .. named .. " of 60")
			eq(seen, 0, "looks at which the page said riders can see the driver") -- (2.9.16: no warning there, and never a tick)
		end
		T.clean(w)
	end
end)

test("both names 2911: riders who asked on the driver's own name are forgotten when their question no longer counts, with everybody on one name too", function()
	local w = world()
	local a = driver(w, "Near", 11000)
	w:advance(20)
	a.W.SetDriving(true)
	w:advance(60)
	local M, l, O = scale(a), chan(a).Name(1):lower(), nil
	for i = 1, 60 do local n, v = debug.getupvalue(M.noteThere, i) if n == "O" then O = v end end
	local function kept() local n = 0 for _ in pairs(O.askedLive) do n = n + 1 end return n end
	for i = 1, 3000 do M.noteThere(l, "Q", "rider" .. i .. "-realm", {}) end
	eq(kept(), 3000, "while their question counts")
	w:advance(M.K.ASKED_LIVE / 2)
	for i = 1, 10 do M.noteThere(l, "Q", "late" .. i .. "-realm", {}) end
	w:advance(M.K.ASKED_LIVE / 2 + 61)
	M.noteThere(l, "D", "kim test", { [27] = "1" })
	eq(kept(), 10, "those who asked later are kept, the others are gone")
	T.clean(w)
end)

-- A rider's questions on a name since a moment, and when the last one went.
local function questions(w, r, name, from)
	local n, last = 0, nil
	for _, e in ipairs(w.addonLog) do
		if e.at >= from and e.chatType == "CHANNEL" and e.from == r.player.name and (e.text or ""):match("^Q~")
			and (e.channelName or e.channel or ""):lower() == name:lower() then n, last = n + 1, e.at end
	end
	return n, last
end
test("both names 2911: one lost question takes no rider off a sound name: it is asked once more, and never when one came back", function()
	for seed = 1, 3 do for lose = 0, 1 do
		local w = world(seed)
		local d, r = driver(w, "Aa", 10000), rider(w, "One")
		w:advance(20)
		d.W.SetDriving(true)
		w:advance(120)
		local lost, t = 0, w.time
		w.echoDelay = function(c) if c == r and lost < lose then lost = lost + 1 return math.huge end end
		Swarm.setWindow(r, true)
		w:advance(12)
		r.W.Mod("Net.ChannelSlots").heard("Q", "somebody", {}, chan(r).Name(2)) -- (a message on another name, once)
		local before = questions(w, r, chan(r).Name(1), t)
		local off = 0
		for _ = 1, 400 do w:advance(1) if place(r) ~= 1 then off = off + 1 end end
		local more = questions(w, r, chan(r).Name(1), t) - before
		eq(lost, lose, "seed " .. seed .. ": questions lost")
		eq(off, 0, "seed " .. seed .. ", " .. lose .. " lost: seconds off the sound name")
		ok(more <= lose, "seed " .. seed .. ", " .. lose .. " lost: questions asked again: " .. more)
		T.clean(w)
	end end
end)

test("both names 2911: a name that gives a rider nothing is left once the second question is silent too, a few seconds after it", function()
	for seed = 1, 3 do
		local w, out = world(seed)
		local near, mid, far, r = driver(w, "Near", 11000), driver(w, "Mid", 11500), driver(w, "Far", 12000), rider(w, "One")
		out[far], out[r] = true, true
		w:advance(20)
		near.W.SetDriving(true) mid.W.SetDriving(true) far.W.SetDriving(true)
		ok(til(w, 400, function() return place(near) == 1 and place(far) == 2 end), "seed " .. seed .. ": a driver on each name")
		local t, one = w.time, chan(r).Name(1)
		Swarm.setWindow(r, true)
		ok(til(w, 10, function() return questions(w, r, one, t) == 1 end), "seed " .. seed .. ": the first question goes")
		-- (two drivers' whispered answers: they are on the list and name the first name, so the rider does not step aside at
		-- once as one who lists nobody does)
		local now = r.W.Mod("Net.Base").now()
		for _, d in ipairs({ near, mid }) do
			r.W.drivers[key(d)] = { key = key(d), name = d.player.name, addr = d.player.name, state = "open", price = d.price, dest = "Orgrimmar", heard = now, whisperAt = now }
			r.W.Mod("Net.ChannelSlots").noteNamed(key(d), 1)
		end
		local took = til(w, 300, function() return place(r) == 2 end)
		local n, last = questions(w, r, one, t)
		ok(took, "seed " .. seed .. ": the rider goes to the name that works")
		eq(n, 2, "seed " .. seed .. ": questions there")
		ok(w.time - last <= 7, "seed " .. seed .. ": gone " .. (w.time - last) .. " s after the second one")
		ok(took <= 100, "seed " .. seed .. ": and " .. took .. " s after the first one")
		T.clean(w)
	end
end)

test("both names 2911: a flooded name costs no more for each message than a busy one", function()
	local w = world()
	local a = driver(w, "Near", 11000)
	w:advance(20)
	a.W.SetDriving(true)
	w:advance(60)
	local M, l = scale(a), chan(a).Name(1):lower()
	local function steps(n)
		local c = 0
		debug.sethook(function() c = c + 1 end, "", 1000)
		for _ = 1, n do M.noteThere(l, "D", "kim test", { [27] = "2" }) end
		debug.sethook()
		return c
	end
	steps(400)
	local busy = steps(1000)
	steps(4000)
	local flooded = steps(1000)
	ok(flooded <= busy * 1.5 + 5, "steps for 1000 messages: " .. busy .. ", after 4000 more: " .. flooded)
	T.clean(w)
end)

test("both names 2911: beacons on the second name from senders who are not on the driver's list start one look, not one each", function()
	local w = world(2)
	local a = driver(w, "Near", 11000)
	w:advance(20)
	a.W.SetDriving(true)
	w:advance(60)
	local two, n, after = chan(a).Name(2):lower(), 0, a.W.After
	a.W.After = function(...) n = n + 1 return after(...) end
	for i = 1, 500 do scale(a).noteThere(two, "D", "nobody" .. i .. "-realm", { [27] = "2" }) end
	a.W.After = after
	ok(n <= 1, "looks started by 500 beacons: " .. n)
	w:advance(120)
	eq(chan(a).status().copies, 0, "and nothing is said there for them")
	T.clean(w)
	-- a driver who really speaks there gets the first copy all the same
	local out
	w, out = world(3)
	a = driver(w, "Near", 11000)
	local far = driver(w, "Far", 12000)
	out[far] = true
	w:advance(20)
	a.W.SetDriving(true) far.W.SetDriving(true)
	ok(til(w, 400, function()
		if w.time > 40 and w.time % 60 < 1 then scale(a).noteThere(two, "D", "nobody" .. w.time .. "-realm", { [27] = "2" }) end
		return place(far) == 2
	end), "a driver on the second name")
	ok(til(w, 360, function() return chan(a).status().copies >= 1 end), "the first copy goes to them")
	T.clean(w)
end)
