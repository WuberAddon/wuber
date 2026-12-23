-- 2.9.9, looked at from outside: a driver whose own messages name no version at all.
--   1  the ground of the rule: whatever a released copy sends, its D names its version. Every release from 2.4.3 on runs as it was
--      released; every D that leaves it is read: from the first second after the login, in every state, with the longest words
--      there can be (a D is shortened to fit), with a crew, in raid mode, closed and opened again, after a /reload.
--   2  what a rider sees of a driver who names none, and who must stay listed all the same.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 no version look". Without the release tags: SKIP.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local V = dofile(T.dir .. "/lib/vig.lua")
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local SPOT, ANA, RIDER = "Ratchet", "Ana Smith", "Gold Rider"
local PRICE = 7000

local EVERY = { "2.4.3", "2.4.4", "2.4.5", "2.4.6", "2.4.7", "2.4.8", "2.4.9", "2.5.0", "2.5.1", "2.5.2", "2.5.3", "2.6.0", "2.6.1", "2.6.2", "2.6.3", "2.6.4",
	"2.6.5", "2.7.0", "2.7.1", "2.7.2", "2.7.3", "2.7.4", "2.7.5", "2.7.6", "2.8.0", "2.8.1", "2.8.2", "2.9.0", "2.9.1", "2.9.2", "2.9.3", "2.9.4",
	"2.9.5", "2.9.6", "2.9.7", "2.9.8", "now" }

---------------------------------------------------------------------------
-- 1. What released copies send
---------------------------------------------------------------------------

-- every D of this player that left so far: the versions named, and the first that is not the client's own
local function versionsOf(w, name, says)
	local n, odd, long = 0, nil, 0
	for _, m in ipairs(w:messages("D", name)) do
		local f = T.fields(m)
		n = n + 1
		long = math.max(long, #m.text)
		if f[13] ~= says then odd = odd or ("'" .. tostring(f[13]) .. "' in " .. m.text) end
	end
	return n, odd, long
end

local LONG = "Wwwwwwwwwwww Wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww"
local WORDS = { "", "Quick and friendly", ("Ä"):rep(17), ("w"):rep(60) }
local function beaconOf(state, i)
	return { dest = i % 2 == 0 and SPOT or "Grom'gol Base Camp", mapID = 1413, x = 0.6271, y = 0.3704, price = i % 3 == 0 and 99999999 or PRICE,
		service = i % 2 == 0 and "Ana Rides" or LONG, state = state, team = 3, seats = 40, queue = 40, summoner = i % 2 == 0 and "Cal Brown" or LONG,
		danger = 2, dangerSecs = 999, showPass = true, avgSummon = 900, rank = 99999, onCall = true, ahead = 2, guildHouse = true, glow = "X",
		wuberHour = true, unlisted = i % 4 == 0 or nil, badge = "crystal" }
end

for _, ver in ipairs(EVERY) do
	test("299 no version look: every D of a real " .. ver .. " names its version: from the first second on, in every state, with the longest words", function()
		local dir, why
		if ver ~= "now" then
			dir, why = release("v" .. ver)
			if not dir then print("SKIP 299 no version look, " .. ver .. ": " .. tostring(why)) return end
			if not H.ADDONS["Wuber (" .. dir .. ")"] then H.ADDONS["Wuber (" .. dir .. ")"] = dir end
		end
		local w = T.newWorld({ seed = 9 })
		local i, state = 1, "open"
		local function start(saved)
			local c = Swarm.addClient(w, ANA, { light = true, driver = true, addonDirs = dir and { Wuber = dir } or nil, saved = saved or { Wuber = { vig = true, vigSeen = true } } })
			local guid = c.env.UnitGUID
			c.env.UnitGUID = function(unit) if unit == "player" then return "Player-" .. 7401 .. "-0A1B2C3D" end return guid(unit) end
			c.env.GetRealmName = function() return "CAMWOW EU4 Realm 7 with a long name" end
			c.W.SetLocalDriver(function() return state and beaconOf(state, i) or nil end)
			return c
		end
		local c = start()
		c.W.Char().drive = true
		c.W.SendBeacon() -- (at once: nothing has settled yet)
		w:advance(1)
		-- (the first tags still said "-dev", one the number of an earlier one)
		if ver ~= "now" then ok(c.W.VERSION == ver or c.W.VERSION:find("-dev", 1, true), "setup: the released code runs: " .. c.W.VERSION) end
		Swarm.addClient(w, RIDER, { light = true })
		w:advance(20)
		local W = c.W
		for _, known in ipairs({ false, true }) do
			if known and W.SetRuleset then W.SetRuleset("EU-PvE") end
			if known and W.VigProof then
				V.use(W)
				W.db.vigProofs = { [W.myKey] = "1.x" }
				W.VigProof() -- (it has looked at its saved proof before the test's key was there: that answer goes)
				V.give(W)
			end
			for k = 1, 8 do
				i, state = k, ({ "open", "busy", "paused" })[k % 3 + 1]
				W.Char().driverNote = WORDS[k % 4 + 1]
				W.SendBeacon()
				w:advance(35)
			end
			state = nil -- closed, and open again
			W.SendBeacon()
			w:advance(10)
			state = "open"
			W.SendBeacon()
			w:advance(20)
		end
		local n, odd, long = versionsOf(w, ANA, W.VERSION)
		eq(odd, nil, "a D without its version")
		ok(n >= 12, "setup: enough of them left, " .. n)
		ok(long >= 150, "setup: long ones among them, " .. long)
		ok(W.VERSION:find("^%d+%.%d+%.%d+"), "setup: it has one to name")
	end)
end

-- the whole window, as a player drives: a crew, a ride, paused, raid mode, a /reload in the middle; the crew's own windows run Wuber too
for _, ver in ipairs({ "2.6.4", "2.7.2", "2.8.2", "2.9.5", "2.9.8", "now" }) do
	test("299 no version look: a whole " .. ver .. " window with a crew, a ride, raid mode and a /reload: every D of everybody names its version", function()
		local dir, why
		if ver ~= "now" then
			dir, why = release("v" .. ver)
			if not dir then print("SKIP 299 no version look, window " .. ver .. ": " .. tostring(why)) return end
		end
		local w = H.NewWorld({})
		local function crew()
			return { Wuber = { chars = { ["ana smith"] = { wizard = true, price = 12000, captain = "",
				crew = { { name = "Cal Brown", role = "helper", app = true }, { name = "Bob Helper", role = "helper", app = false } } } } } }
		end
		local dirs = dir and { Wuber = dir } or nil
		w:addBot("Bob Helper", { spot = "Undercity", class = "MAGE" })
		local d = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20, addonDirs = dirs, saved = crew(), allowMissing = true })
		local c = w:addClient("Cal Brown", { spot = "Undercity", class = "MAGE", addonDirs = dirs, allowMissing = true })
		local r = Swarm.addClient(w, RIDER, { light = true })
		w:advance(3)
		ok(d.W.Drive.SetOpen(true) ~= false, "setup: opens")
		w:advance(60)
		w:group({ ANA, "Cal Brown", "Bob Helper" })
		w:advance(60)
		d.W.Drive.SetPaused(true) w:advance(40) d.W.Drive.SetPaused(false) w:advance(40)
		r.W.RequestRide("ana smith") w:advance(30) r.W.CancelRide() w:advance(30)
		if d.W.Drive.SetMode then d.W.Drive.SetMode("raid") w:advance(40) d.W.Drive.SetMode("sell") end
		if c.W.Drive and c.W.Drive.SetOpen then c.W.Drive.SetOpen(true) w:advance(60) end
		local says = d.W.VERSION
		d = w:reload(d)
		d.W.Drive.SetOpen(true)
		w:advance(90)
		d.W.Drive.SetOpen(false)
		w:advance(20)
		local n, odd = versionsOf(w, ANA, says)
		eq(odd, nil, "the driver")
		ok(n >= 6, "setup: enough of them left, " .. n)
		eq(select(2, versionsOf(w, "Cal Brown", says)), nil, "the crew's window")
	end)
end

---------------------------------------------------------------------------
-- 2. What a rider sees
---------------------------------------------------------------------------

local function has(list, key)
	for _, d in ipairs(list or {}) do if d.key == key then return true end end
	return false
end
local function offered(r, name) -- "": in every place a rider meets an open driver; "all": in none; else where they are missing
	local W = r.W
	local key, out, n = W.Key(name), {}, 0
	W.UI.Show("home")
	W.UI.state.homeList = true
	W.UI.RefreshNow()
	r.world:advance(0.5)
	for where, yes in pairs({ list = has(W.UI.Drivers(), key), sorted = has(W.DriversSorted(), key), price = has(W.DriverList.Sorted("price"), key),
		offer = has(W.DriverList.OpenFor(SPOT), key), booking = has(W.Booking.Plan(SPOT).drivers, key), row = W.drivers[key] ~= nil and not W.IsHidden(key) }) do
		n = n + 1
		if not yes then out[#out + 1] = where end
	end
	table.sort(out)
	return #out == n and "all" or table.concat(out, ",")
end
local function listed(r, name, what) eq(offered(r, name), "", what .. ": missing in") end
local function gone(r, name, what) eq(offered(r, name), "all", what .. ": out of") end

local function world(seed)
	local w = T.newWorld({ seed = seed or 31 })
	Swarm.fastClock(w)
	local r = T.rider(w, RIDER)
	V.use(r.W)
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(2)
	return w, r
end
local order = 6000000
-- a D by hand; f = { [field] = value }. o.short: it ends at that field; o.plain: no order number
local function text(f, o)
	o = o or {}
	local t = {}
	for i = 1, 34 do t[i] = "" end
	t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9] = SPOT, "1413", "627", "370", tostring(PRICE), ANA, "open", "3", "20"
	t[10], t[13], t[16], t[27] = "H", "0", "1", "1"
	order = order + 1
	if not o.plain then t[26] = tostring(order) end
	for i, v in pairs(f or {}) do t[i] = tostring(v) end
	local last = 16
	for i = 17, 34 do if t[i] ~= "" then last = i end end
	return "D~1~" .. table.concat(t, "~", 1, o.short or last)
end
local function say(w, r, name, t, how, wait)
	how = how or "CHANNEL"
	if not w:player(name) then V.online(w, name) end
	w:inject(name, t, how, how == "WHISPER" and r or nil)
	w:advance(wait or 30)
end
local WAYS = { { "WHISPER", "WHISPER" }, { "CHANNEL", "CHANNEL" }, { "WHISPER", "CHANNEL" }, { "CHANNEL", "WHISPER" } }

-- (no place on the map, no order number, not for the starter list, a summoner named)
local BARE = { [2] = "", [3] = "", [4] = "", [14] = "", [16] = "0", [17] = "Cal Brown" }

-- (without a number the same words may be one message heard twice: they are two when a minute lies between)
for _, o in ipairs({ { name = "with an order number", o = {} }, { name = "without one", f = BARE, o = { plain = true }, wait = 65 } }) do
	test("299 no version look: a driver who names no version, " .. o.name .. ": listed after one message, left out from the second", function()
		for _, ways in ipairs(WAYS) do
			local w, r = world()
			local what = table.concat(ways, " then ")
			say(w, r, ANA, text(o.f, o.o), ways[1], o.wait)
			listed(r, ANA, what .. ", one")
			say(w, r, ANA, text(o.f, o.o), ways[2], 1)
			gone(r, ANA, what .. ", two")
			w:advance(40)
			say(w, r, ANA, text(o.f, o.o), ways[1])
			gone(r, ANA, what .. ", three")
			local f = { [11] = "2.9.8" }
			for k, v in pairs(o.f or {}) do f[k] = v end
			say(w, r, ANA, text(f, o.o), ways[2], 1)
			listed(r, ANA, what .. ", and one that names a version ends it")
			say(w, r, ANA, text(o.f, o.o), ways[1], 1)
			listed(r, ANA, what .. ", one more without: one again")
			T.clean(w)
		end
	end)

	test("299 no version look: several at one moment are one, " .. o.name, function()
		for _, gap in ipairs({ 0, 1, 10, 19 }) do
			local w, r = world()
			say(w, r, ANA, text(o.f, o.o), "WHISPER", gap)
			say(w, r, ANA, text(o.f, o.o), "CHANNEL", 1)
			listed(r, ANA, gap .. " s apart")
			T.clean(w)
		end
	end)
end

test("299 no version look: without a number the same words within a minute are one message, other words 20 seconds on are two", function()
	local w, r = world()
	for _, way in ipairs(WAYS) do
		say(w, r, ANA, text(BARE, { plain = true }), way[1], 25)
		say(w, r, ANA, text(BARE, { plain = true }), way[2], 25)
		listed(r, ANA, "the same words, " .. table.concat(way, " then "))
		local moved = { [9] = "19" }
		for k, v in pairs(BARE) do moved[k] = v end
		say(w, r, ANA, text(moved, { plain = true }), way[1], 1)
		gone(r, ANA, "other words")
		say(w, r, ANA, text({ [11] = "2.9.8" }), way[1], 1)
	end
	T.clean(w)
end)

test("299 no version look: a version that says something, whatever it is, is no missing one: listed", function()
	-- ("lab": the practice drivers of the test addon; "2.9.": one shortened to four letters)
	for _, ver in ipairs({ "lab", "dev", "?", "-", "0", "abc", "2", "2.9", "2.9.", "2.9.8-dev", "2.9.9", "3.0.0", "v2.9.8", "2.9.x", "10.0.0" }) do
		local w, r = world()
		for _ = 1, 4 do say(w, r, ANA, text({ [11] = ver })) end
		listed(r, ANA, "version '" .. ver .. "'")
		T.clean(w)
	end
end)

test("299 no version look: a player who is asked, closed and open again: what is no D of theirs says nothing", function()
	local w, r = world()
	for _ = 1, 4 do
		say(w, r, ANA, text({ [11] = "2.9.8" }), "CHANNEL", 25)
		order = order + 1
		say(w, r, ANA, "X~1" .. ("~"):rep(26) .. order, "CHANNEL", 5) -- (the closing message has nothing but its order number)
		say(w, r, ANA, "X~1", "WHISPER", 5)
	end
	say(w, r, ANA, text({ [11] = "2.9.8" }), "CHANNEL", 1)
	listed(r, ANA, "open again")
	T.clean(w)
end)

test("299 no version look: another player of the name, named with their world, says nothing about the driver of ours", function()
	local w, r = world()
	local miss = 0
	for s = 1, 400 do
		if s % 60 == 5 then say(w, r, ANA, text({ [11] = "2.9.8" }), "CHANNEL", 0) end
		if s > 65 and s % 11 == 0 then say(w, r, "Ana Smith-Realm9", text(BARE, { plain = true }), s % 2 == 0 and "WHISPER" or "CHANNEL", 0) end
		w:advance(1)
		if s > 6 and not has(r.W.DriversSorted(), "ana smith") then miss = miss + 1 end
	end
	eq(miss, 0, "seconds missing")
	T.clean(w)
end)

test("299 no version look: a ride asked for goes on, and the rider can still end it", function()
	local w, r = world()
	say(w, r, ANA, text())
	ok(r.W.RequestRide("ana smith"), "asked")
	local id = r.W.ride and r.W.ride.id
	for _ = 1, 4 do say(w, r, ANA, text(), "WHISPER", 25) end
	ok(r.W.ride and r.W.ride.id == id and r.W.ride.driverKey == "ana smith", "the ride is the same one")
	ok(r.W.drivers["ana smith"] ~= nil, "and its driver has their row")
	r.W.CancelRide()
	w:advance(30)
	if r.W.ride then r.W.ClearRide() end
	say(w, r, ANA, text(), "WHISPER", 25)
	say(w, r, ANA, text(), "WHISPER", 2)
	gone(r, ANA, "once the ride is over")
	T.clean(w)
end)

test("299 no version look: misfits only after a long quiet time, for both reasons: the first is one, the second is two, one that fits ends it", function()
	local odd = { ["no version"] = {}, ["an older version and the proof"] = { [11] = "2.9.5", [25] = "1", [34] = "1" } }
	for what, f in pairs(odd) do
		for _, quiet in ipairs({ 60, 720, 3600 }) do
			for _, how in ipairs({ "WHISPER", "CHANNEL" }) do
				local w, r = world()
				local where = ("%s, %d s quiet, %s"):format(what, quiet, how)
				for _ = 1, 3 do say(w, r, ANA, text({ [11] = "2.9.8", [25] = "1", [34] = "1" }), how) end
				w:advance(quiet)
				say(w, r, ANA, text(f), how)
				listed(r, ANA, where .. ", the first")
				say(w, r, ANA, text(f), how, 1)
				gone(r, ANA, where .. ", the second")
				w:advance(quiet)
				say(w, r, ANA, text({ [11] = "2.9.8" }), how, 1)
				listed(r, ANA, where .. ", quiet again, and one that fits")
				T.clean(w)
			end
		end
	end
end)

-- (an update, a step back and a new login with the released code itself; each side of it names its own version)
test("299 no version look: a driver who updates or steps back in the middle of a session is listed at every second", function()
	for _, way in ipairs({ { "2.6.4", "now" }, { "2.9.5", "now" }, { "now", "2.9.5" }, { "2.9.5", "2.9.6" }, { "2.9.6", "2.9.5" } }) do
		local dirs, have = {}, true
		for _, ver in ipairs(way) do
			if ver ~= "now" then
				local dir, why = release("v" .. ver)
				if not dir then print("SKIP 299 no version look, update " .. ver .. ": " .. tostring(why)) have = false break end
				dirs[ver] = { Wuber = dir }
			end
		end
		if have then
			local w, r = world(12)
			local c = Swarm.addClient(w, ANA, { light = true, driver = true, addonDirs = dirs[way[1]], saved = { Wuber = { vig = true, vigSeen = true } } })
			local function drive()
				c.W.SetLocalDriver(function() return { dest = SPOT, mapID = 1413, x = 0.62, y = 0.37, price = PRICE, service = "Ana Rides", state = "open", team = 1, seats = 4, queue = 0 } end)
				if c.W.SetRuleset then c.W.SetRuleset("EU-PvE") end
				if c.W.VigProof then
					V.use(c.W)
					c.W.db.vigProofs = { [c.W.myKey] = "1.x" }
					c.W.VigProof()
					V.give(c.W)
				end
				c.W.SendBeacon()
			end
			drive()
			w:advance(60)
			ok(has(r.W.DriversSorted(), "ana smith"), "setup: heard")
			local miss = 0
			for turn = 1, 6 do -- there and back, three times
				c.addonDirs = dirs[way[turn % 2 + 1]]
				c = w:reload(c)
				drive()
				for _ = 1, 45 do
					w:advance(1)
					if not has(r.W.DriversSorted(), "ana smith") then miss = miss + 1 end
				end
			end
			eq(miss, 0, way[1] .. " and " .. way[2] .. ": seconds missing")
			T.clean(w)
		end
	end
end)
