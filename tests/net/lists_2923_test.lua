-- 3.0.0: riders keep an open driver on the list until that driver says otherwise. A channel names a player without their server, so
-- another server's player of the same name is heard there too; what they say of themselves is not the listed driver's word. A table
-- that calls a driver closed has them asked, and the first question on the channel goes though one driver was heard before it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local HERE, THERE, MINE = "Stormrage", "Doomhammer", "A" -- (two realms; the letter of EU-PvE)

local function world(seed)
	local w = T.newWorld({ seed = seed or 1, frameStep = 1 })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit, w.numberEarly = true, true, 20, true
	return w
end
local function key(c) return c.W.Key(c.player.name) end
local function chan(c) return c.W.Mod("Net.Channels") end
local function settle(c)
	c.env.GetRealmName = function() return HERE end
	c.W.SetRuleset("EU-PvE")
	return c
end
local function addDriver(w, name, price)
	local c = Swarm.addClient(w, name, { light = true, driver = true })
	c.W.SetLocalDriver(function()
		if c.W.Char().drive ~= true then return nil end
		return { dest = "Orgrimmar", mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = price,
			service = c.W.Me(), state = "open", team = 3, seats = 4 }
	end)
	return settle(c)
end
local function open(w, ds) for _, d in ipairs(ds) do d.W.SetDriving(true) w:advance(3) end w:advance(30) end
local function addRider(w, name, o)
	o = o or {} o.light = true
	return settle(Swarm.addClient(w, name, o))
end
local function clockOf(c) return c.env.GetServerTime() - c.W.Mod("Net.Transport").ORDER.DAY0 end
-- A D of a player of this name on another server: fields by number, n its order number.
local function beacon(n, o)
	local f = { "Orgrimmar", "1413", "500", "500", "9000", "", "open", "3", "4", "H", "2.9.20", "", "0", "1", THERE, "1" }
	for i = 17, 29 do f[i] = "" end
	f[26], f[29] = tostring(n), MINE
	for i, v in pairs(o or {}) do f[i] = v end
	return "D~1~" .. table.concat(f, "~")
end
local function fromMe(w, name, from, kind)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == name and e.chatType == "CHANNEL" and e.at >= from and tostring(e.text):match("^" .. kind .. "~") then n = n + 1 end
	end
	return n
end

-- One driver and two riders who list them; say(text): the player of the same name on another server, on the channel.
local function scene(seed)
	local w = world(seed)
	local d = addDriver(w, "Anor Hill", 19600) -- (version 3 sells from 1g; the older drivers here, whose words are written out, below it)
	w:advance(20)
	open(w, { d })
	local rs = { addRider(w, "Rida Way"), addRider(w, "Ridb Way") }
	w:advance(15)
	for _, r in ipairs(rs) do Swarm.setWindow(r, true) end
	w:advance(330)
	local v = { w = w, d = d, rs = rs }
	function v.say(text) w:inject("Anor Hill-" .. THERE, text, "CHANNEL", nil, nil, chan(d).Name(1)) end
	function v.listed()
		local n = 0
		for _, r in ipairs(rs) do local e = r.W.drivers[key(d)] if e and e.state == "open" and not e.told and e.price == 19600 then n = n + 1 end end
		return n
	end
	eq(v.listed(), 2, "setup: both riders list the driver")
	eq(rs[1].W.drivers[key(d)].realm, HERE, "setup: the row names the driver's realm")
	return v
end
local OTHER = { faction = { [10] = "A" }, ["realm type"] = { [29] = "B" }, ["fare too low"] = { [5] = "1" } }

test("lists 300: a player of the same name on another server, of the other faction or realm type, takes no driver off the list", function()
	for what, fields in pairs(OTHER) do
		local v = scene(2)
		local low = 2
		for i = 1, 6 do
			v.say(beacon(clockOf(v.d) + 1, fields))
			for _ = 1, 20 do v.w:advance(1) low = math.min(low, v.listed()) end
		end
		eq(low, 2, what .. ": riders who list the driver, the fewest in two minutes")
		T.clean(v.w)
	end
end)

test("lists 300: heard before the driver, that player keeps the driver off the list no longer than the driver's own next word", function()
	for what, fields in pairs(OTHER) do
		local v = scene(3)
		local r = v.rs[1]
		r.W.drivers[key(v.d)] = nil
		v.say(beacon(clockOf(v.d), fields))
		v.w:advance(1)
		eq(r.W.drivers[key(v.d)], nil, what .. ": no driver for this rider")
		v.w:advance(3)
		local B = r.W.Mod("Net.Beacons")
		local own = { "Orgrimmar", "1413", "500", "500", "9600", "", "open", "3", "4", "H", "2.9.20", "", "0", "1", HERE, "1" }
		for i = 17, 28 do own[i] = "" end
		own[29] = MINE
		B.heardBeacon("Anor Hill", "Anor Hill", key(v.d), own, "1", "CHANNEL", false)
		ok(r.W.drivers[key(v.d)] ~= nil, what .. ": listed at the driver's own word")
		T.clean(v.w)
	end
end)

test("lists 300: a driver whose own word named another type or faction stays out until a word of theirs names mine", function()
	local w = world(1)
	local r = addRider(w, "Rida Way")
	w:advance(5)
	local B, K = r.W.Mod("Net.Beacons"), r.W.Key("Flip Hill")
	local function hear(o)
		local f = { "Orgrimmar", "1413", "500", "500", "9600", "", "open", "3", "4", "H", "2.9.20", "", "0", "1", HERE, "1" }
		for i = 17, 29 do f[i] = "" end
		for i, v in pairs(o) do f[i] = v end
		B.heardBeacon("Flip Hill", "Flip Hill", K, f, "1", "CHANNEL", false)
		return r.W.drivers[K] ~= nil
	end
	eq(hear({ [29] = "B" }), false, "another type")
	eq(hear({}), false, "no type named: still out")
	eq(hear({ [29] = "B" }), false, "another type again")
	eq(hear({ [29] = MINE }), true, "my type: listed")
	eq(hear({ [29] = "B" }), false, "the same realm, another type: the driver has corrected it, and is out")
	r.W.Mod("Net.Base").fb.saidOther[K] = nil -- (as after a whisper of mine that bounced: nothing the driver said)
	eq(hear({ [29] = MINE }), false, "a name that bounced stays out its time")
	T.clean(w)
end)

test("lists 300: an open driver whose namesake on another server closes is listed again within ten seconds, every time", function()
	for _, what in ipairs({ "closes", "closes, numbered ahead", "is paused", "is busy" }) do
		local v = scene(4)
		local ahead = what == "closes, numbered ahead" and 110 or 1
		local off, longest = 0, 0
		for i = 1, 5 do
			local n = clockOf(v.d) + ahead
			if what:find("closes") then v.say("X~1" .. ("~"):rep(26) .. n) else v.say(beacon(n, { [7] = what:match("%a+$") })) end
			for _ = 1, 60 do
				v.w:advance(1)
				off = v.listed() < 2 and off + 1 or 0
				longest = math.max(longest, off)
			end
		end
		eq(v.listed(), 2, what .. ": both riders list the driver")
		ok(longest <= 10, what .. ": seconds in a row a rider lacked the driver: " .. longest)
		T.clean(v.w)
	end
end)

test("lists 300: the driver's own beacon is said again once in half a minute at most, never for a namesake who is open, nor after closing", function()
	local v = scene(5)
	local from = v.w.time
	local usual = fromMe(v.w, "Anor Hill", from - 120, "D")
	for _ = 1, 60 do v.say("X~1" .. ("~"):rep(26) .. clockOf(v.d) + 1) v.w:advance(2) end
	local n = fromMe(v.w, "Anor Hill", from, "D")
	ok(n >= 3 and n <= 5 + usual, "sixty closings in two minutes: own beacons " .. n)
	v.w:advance(60)
	from = v.w.time
	for _ = 1, 10 do v.say(beacon(clockOf(v.d) + 1)) v.w:advance(10) end
	ok(fromMe(v.w, "Anor Hill", from, "D") <= 1, "an open namesake: no more than the usual beacon")
	v.d.W.SetDriving(false)
	v.w:advance(20)
	from = v.w.time
	v.say("X~1" .. ("~"):rep(26) .. clockOf(v.d) + 1)
	v.w:advance(60)
	eq(fromMe(v.w, "Anor Hill", from, "D"), 0, "closed: nothing is said")
	eq(v.listed(), 0, "and nobody lists the driver")
	T.clean(v.w)
end)

test("lists 300: a driver's own beacons coming back are the driver's own, late and after a /reload too", function()
	local v = scene(6)
	local text
	for _, e in ipairs(v.w.addonLog) do if e.from == "Anor Hill" and e.chatType == "CHANNEL" and tostring(e.text):match("^D~") then text = e.text end end
	v.w:advance(20)
	local from = v.w.time
	v.say(text) v.w:advance(40)
	eq(fromMe(v.w, "Anor Hill", from, "D"), 0, "a late one: nothing is said for it")
	local O = v.d.W.Mod("Net.Transport").ORDER
	local last = O.last
	O.loaded, O.last = false, 0 -- (as after a /reload: the saved number is read)
	eq(O.foreign(last, last + 50), false, "the last one before the /reload")
	eq(O.foreign(last + 9, last + 50), true, "a higher number is somebody else's")
	ok(O.next() > last + 9, "and the driver's next one goes above it")
	T.clean(v.w)
end)

test("lists 300: one driver heard just before the first question: the rider asks all the same, and lists the others within 15 s", function()
	for _, one in ipairs({ true, false }) do for seed = 1, 2 do
		local w = world(seed)
		local ds = {}
		for i, name in ipairs({ "Anor Hill", "Belka Hill", "Corvi Hill", "Dunmo Hill" }) do ds[i] = addDriver(w, name, 9000 + 300 * i) end
		w:advance(20)
		open(w, ds)
		w:advance(600)
		w:addBot("Early Hill", { spot = "Orgrimmar" })
		local r = addRider(w, "Rida Way")
		w:advance(12)
		if one then
			for i = 1, 25 do if r.W.Mod("Net.ChannelSlots").riderFree() <= 1 then break end w:gameChannelArrives(r, "Other" .. i) end
		end
		local join, name = w.joinChannel, chan(r).Name(1)
		function w.joinChannel(self, c, n)
			local a, b = join(self, c, n)
			if c == r and n:lower() == name:lower() then
				self:after(self.joinDelay + 0.3, function() w:inject("Early Hill", beacon(clockOf(r), { [15] = HERE }), "CHANNEL", nil, nil, name) end)
			end
			return a, b
		end
		Swarm.setWindow(r, true)
		w:advance(15)
		local n = 0
		for _, d in ipairs(ds) do if r.W.drivers[key(d)] then n = n + 1 end end
		eq(n, 4, "seed " .. seed .. (one and ", room for one name" or ", room for two") .. ": the four others listed")
		local from = 0
		for _, e in ipairs(w.addonLog) do if e.from == "Rida Way" and e.chatType == "CHANNEL" and tostring(e.text):match("^Q~") then from = from + 1 end end
		eq(from, 1, "with one question on the channel")
		T.clean(w)
	end end
end)

-- A rider who holds drivers on the channel's word alone; tell(rows): a table that this rider asked the teller for.
local function tables(names)
	local w = world(3)
	local r = addRider(w, "Rida Way")
	w:advance(10)
	local TT, L = r.W.Mod("Net.RingTurn"), r.W.Mod("Net.RingRider").L
	local B = r.W.Mod("Net.Beacons")
	w:addBot("Tell Hill", { spot = "Orgrimmar" })
	for _, name in ipairs(names) do w:addBot(name, { spot = "Orgrimmar" }) end
	local function hear(name, via)
		local f = { "Orgrimmar", "1413", "500", "500", "9600", "", "open", "3", "4", "H", "2.9.20", "", "0", "1", HERE, "1" }
		for i = 17, 28 do f[i] = "" end
		f[29] = MINE
		B.heardBeacon(name, name, r.W.Key(name), f, "1", via or "CHANNEL", false)
		local d = r.W.drivers[r.W.Key(name)]
		if d and not via then d.chanAt, d.whisperAt = w.time, nil end
	end
	local v = { w = w, r = r, TT = TT, L = L, hear = hear }
	function v.tell(from, name, state)
		local k = r.W.Key(from)
		TT.TT.asked[k] = { at = w.time, rec = { sentAt = w.time }, tellers = {} }
		TT.heard(k, { what = "f", rows = { { name = name, key = r.W.Key(name), state = state, price = state == "g" and 0 or 9600, age = 0, mark = 1, place = "Orgrimmar" } }, unknown = {}, place = "Orgrimmar" })
	end
	function v.row(name) return r.W.drivers[r.W.Key(name)] end
	Swarm.setWindow(r, true)
	return v
end

test("lists 300: a driver one table calls closed is asked, and stays as heard while the answer is on its way; without one the row goes", function()
	local v = tables({ "Anor Hill", "Belka Hill" })
	v.hear("Tell Hill") v.hear("Anor Hill") v.hear("Belka Hill")
	v.tell("Tell Hill", "Anor Hill", "g")
	v.tell("Tell Hill", "Belka Hill", "g")
	ok(v.row("Anor Hill") and not v.row("Anor Hill").told, "still the driver's own word")
	local asked
	for _ = 1, 12 do
		v.w:advance(1)
		for _, e in ipairs(v.w.addonLog) do
			if e.from == "Rida Way" and e.target == "Anor Hill" and not asked then asked = true v.hear("Anor Hill", "WHISPER") end
		end
	end
	ok(asked, "the driver is asked")
	local told, gone
	for s = 1, 260 do
		v.w:advance(1)
		local d = v.row("Belka Hill")
		if d and d.told then told = told or s end
		if not d then gone = gone or s end
	end
	ok(v.row("Anor Hill") and not v.row("Anor Hill").told, "who answered stays listed")
	ok(told and told <= 30, "who did not is shown as told after so many s: " .. tostring(told))
	ok(gone and gone <= 200, "and gone after " .. tostring(gone) .. " s")
	T.clean(v.w)
end)

test("lists 300: a driver two tables name stays shown when a third calls them closed, and is asked", function()
	local v = tables({ "Anor Hill", "Second Hill", "Third Hill" })
	v.hear("Tell Hill") v.hear("Second Hill") v.hear("Third Hill")
	v.tell("Tell Hill", "Anor Hill", "o")
	v.tell("Second Hill", "Anor Hill", "o")
	v.w:advance(5)
	local d = v.row("Anor Hill")
	ok(d and d.told, "setup: shown on others' word")
	v.tell("Third Hill", "Anor Hill", "g")
	ok(v.row("Anor Hill"), "still shown")
	local meta = v.L.told[v.r.W.Key("Anor Hill")]
	ok(meta and meta.goneAt, "to be asked at the next turn")
	T.clean(v.w)
end)
