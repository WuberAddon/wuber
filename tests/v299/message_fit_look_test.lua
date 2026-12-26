-- 2.9.9, two rules looked at from outside, with whole clients of the real releases in the fake game. Only what a rider sees and
-- may click is asked: the list, the place's tile, the map, the booking, the request.
--   1  a driver whose own beacon names a version and holds a field that came with a later one is not offered while it is so.
--      Written to find a driver who goes missing though every message of theirs fits: every release from 2.6.4 with everything it can send, in every state;
--      an update or a step back in the middle of a session; a rider's /reload; late, repeated, shortened and whispered beacons;
--      a driver known from another driver's table; two players under one name; a rider in the middle of a ride.
--   2  a usual summon time under 20 seconds is read as one that was not sent.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 fit look". Without the release tags the tests that
-- need them say SKIP.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local V = dofile(T.dir .. "/lib/vig.lua")
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local SPOT, ANA, BOB, RIDER = "Ratchet", "Ana Smith", "Bob Stone", "Gold Rider"
local PRICE = 7000

-- every release that can still be met, oldest first, and the last D field each can fill (Net.Beacons beaconArgs of its tag)
-- (field 27 needs the real channels: the test with every release at once has them)
local RELEASES = { { "2.6.4", 25 }, { "2.6.5", 26 }, { "2.7.0", 26 }, { "2.7.1", 26 }, { "2.7.2", 29 }, { "2.7.3", 29 }, { "2.7.4", 29 },
	{ "2.7.5", 29 }, { "2.7.6", 29 }, { "2.8.0", 29 }, { "2.8.1", 29 }, { "2.8.2", 31 }, { "2.9.0", 32 }, { "2.9.1", 33 }, { "2.9.2", 33 },
	{ "2.9.3", 33 }, { "2.9.4", 33 }, { "2.9.5", 33 }, { "2.9.6", 34 }, { "2.9.7", 34 }, { "2.9.8", 34 }, { "now", 34 } }

local dirs = {}
local function dirOf(ver)
	if ver == "now" then return nil, true end
	if dirs[ver] == nil then
		local dir, why = release("v" .. ver)
		dirs[ver] = dir or false
		if not dir then print("SKIP 299 fit look, " .. ver .. ": " .. tostring(why)) end
	end
	return dirs[ver] or nil, dirs[ver] ~= false
end

---------------------------------------------------------------------------
-- Clients
---------------------------------------------------------------------------

-- walk: with the channels as the real game has them (Net.ChannelSlots), so a driver names its place on them (field 27)
local function world(seed, walk)
	local w = T.newWorld({ seed = seed or 5 })
	Swarm.fastClock(w)
	if walk then w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20 end
	return w
end
-- (everybody plays on one server: its number is in the realm claim, field 32)
local function onServer(c)
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. 7401 .. "-0A1B2C3D" end
		return old(unit)
	end
	return c
end
local function rider(w, name, o)
	local r = onServer(T.rider(w, name or RIDER, o))
	V.use(r.W)
	return r
end
local function known(dir) -- (tests/lib/swarm.lua knowFolders: a folder the fake game does not know is slow)
	if dir and not H.ADDONS["Wuber (" .. dir .. ")"] then H.ADDONS["Wuber (" .. dir .. ")"] = dir end
end
-- A driver with the real engine and the real beacon of its release.
local function driver(w, name, ver, o)
	o = o or {}
	local dir = dirOf(ver)
	known(dir)
	return onServer(T.driver(w, name, { addonDirs = dir and { Wuber = dir } or nil, version = dir and ver or nil, saved = o.saved, spot = o.spot }))
end
-- beacon values laid over the engine's own
local function dress(c, extra)
	local E = c.W.engine
	if not E.plainBeacon then
		E.plainBeacon = E.beacon
		E.beacon = function()
			local b = E.plainBeacon()
			if b then for k, v in pairs(c.extra or {}) do b[k] = v end end
			return b
		end
	end
	c.extra = extra
end
local FULL = { onCall = true, ahead = 2, showPass = true, danger = 2, dangerSecs = 60, avgSummon = 45, rank = 321, glow = "X", guildHouse = true,
	wuberHour = true, summoner = "Cal Brown", queue = 0, team = 3, seats = 4 }
local function full(state)
	local e = {}
	for k, v in pairs(FULL) do e[k] = v end
	e.state = state
	return e
end
-- everything this release can put into a beacon: also the note, the realm type and the VIG mark as that release has it
local function dressFull(c)
	local W = c.W
	dress(c, FULL)
	W.Char().driverNote = "Quick and friendly"
	if W.SetRuleset then W.SetRuleset("EU-PvE") end
	if W.VigProof then
		V.use(W)
		W.db.vigProofs = { [W.myKey] = "1.x" }
		W.VigProof() -- (after a reload the client has looked at its saved proof with the key it ships with: that answer goes)
		V.give(W)
	else
		W.db.vig, W.db.vigSeen = true, true
	end
end
local function beacons(w, name) return w:messages("D", name) end
-- the last field with something in it, and the version named, of a beacon as it left
local function lastField(m)
	local f, last = T.fields(m), 0
	for i = 3, #f do if f[i] ~= "" then last = i - 2 end end
	return last, f[13]
end
local function untilBeacons(w, name, n, what)
	local had = #beacons(w, name)
	for _ = 1, 60 * n + 120 do
		if #beacons(w, name) >= had + n then w:advance(1) return end
		w:advance(2)
	end
	error((what or "") .. ": " .. n .. " more beacons of " .. name .. " never came", 0)
end

---------------------------------------------------------------------------
-- What the rider sees
---------------------------------------------------------------------------

local function has(list, key)
	for _, d in ipairs(list or {}) do if d.key == key then return true end end
	return false
end
local function texts(r) return table.concat(r:visibleTexts(), " | ") end
-- Every place a rider meets a driver, by name; open: they may be booked now. A driver of another state is only in the lists.
local function shown(r, name, open)
	local W = r.W
	local key, out = W.Key(name), {}
	W.UI.Show("home")
	W.UI.state.homeList = true
	W.UI.RefreshNow()
	r.world:advance(0.5)
	out.list = has(W.UI.Drivers(), key)
	out.sorted = has(W.DriversSorted(), key) and has(W.DriverList.Sorted("price"), key) and has(W.DriverList.Sorted("ready"), key)
	out.screen = texts(r):find(name, 1, true) ~= nil
	out.row = W.drivers[key] ~= nil and not W.IsHidden(key)
	if open then
		out.offer = has(W.DriverList.OpenFor(SPOT), key)
		out.booking = has(W.Booking.Plan(SPOT).drivers, key)
	end
	return out
end
local function every(r, name, open, want, what)
	local wrong = {}
	for where, yes in pairs(shown(r, name, open)) do if yes ~= want then wrong[#wrong + 1] = where end end
	table.sort(wrong)
	eq(table.concat(wrong, ","), "", what .. (want and ": missing in" or ": still in"))
end
local function listed(r, name, what) every(r, name, true, true, what) end
local function gone(r, name, what) every(r, name, true, false, what) end
-- for a place with this one driver: the tile's fare, the map's count, the board
local function placeSays(r)
	local W = r.W
	local fare
	for _, pk in ipairs((W.Mod("UI.Rider.Home").pickWhereTiles(W.UI.Drivers()))) do if W.SamePlace(pk.place, SPOT) then fare = pk.minPrice end end
	local open = 0
	for _, e in ipairs(W.DriverList.PlaceSummary()) do if W.SamePlace(e.place, SPOT) then open = e.open end end
	return ("tile %s, map %s, board %s"):format(tostring(fare), tostring((W.Map.DriversTo({ name = SPOT }))), open)
end
local HERE, NOBODY = "tile " .. PRICE .. ", map 1, board 1", "tile nil, map 0, board 0"

---------------------------------------------------------------------------
-- 1. Who fits: every release, everything it can send, every state
---------------------------------------------------------------------------

for _, rel in ipairs(RELEASES) do
	local ver, top = rel[1], rel[2]
	test("299 fit look: a " .. ver .. " driver with every field that release has is listed in every state, and booked", function()
		local _, have = dirOf(ver)
		if not have then return end
		local w = world()
		local r = rider(w)
		local d = driver(w, ANA, ver)
		dressFull(d)
		T.settle(w)
		T.goOnline(d, { price = PRICE })
		untilBeacons(w, ANA, 4, ver)
		local all = beacons(w, ANA)
		local last, says = lastField(all[#all])
		eq(last, top, "setup: the last field in use")
		eq(says, d.W.VERSION, "setup: the version it says")
		listed(r, ANA, ver .. ", open")
		eq(placeSays(r), HERE, ver .. ": the place")
		for _, state in ipairs({ "busy", "paused" }) do
			dress(d, full(state))
			d.W.SendBeacon()
			untilBeacons(w, ANA, 3, ver .. " " .. state)
			eq(r.W.drivers[r.W.Key(ANA)] and r.W.drivers[r.W.Key(ANA)].state, state, "setup: the rider heard it")
			every(r, ANA, false, true, ver .. ", " .. state)
		end
		dress(d, nil) -- (and a plain one: nothing optional)
		d.W.SendBeacon()
		untilBeacons(w, ANA, 3, ver .. " plain")
		listed(r, ANA, ver .. ", plain")
		ok(r.W.RequestRide(r.W.Key(ANA)), ver .. ": may be asked")
		w:advance(3)
		eq(#T.msgs(w, "R", RIDER) > 0 and T.msgs(w, "R", RIDER)[1].target, ANA, ver .. ": the request goes to them")
		T.clean(w)
	end)
end

for _, walk in ipairs({ false, true }) do
test("299 fit look: every release at once at one place, " .. (walk and "with the real channels" or "on one channel") .. ": a rider who listens for twenty minutes never misses one", function()
	local w = world(7, walk)
	local r = rider(w)
	local all = {}
	for i, rel in ipairs(RELEASES) do
		local dir, have = dirOf(rel[1])
		if have then
			local name = "Driver " .. string.char(64 + i) .. "xa"
			local c = onServer(Swarm.addClient(w, name, { light = true, driver = true, addonDirs = dir and { Wuber = dir } or nil }))
			local own = c.W
			own.SetLocalDriver(function()
				if own.Char().drive ~= true then return nil end
				local b = full("open")
				b.dest, b.mapID, b.x, b.y, b.price, b.service = SPOT, 1413, 0.627, 0.37, PRICE + i, name
				return b
			end)
			own.SetRuleset("EU-PvE")
			own.Char().driverNote = "Hello there"
			if not own.VigProof then own.db.vig, own.db.vigSeen = true, true end
			all[#all + 1] = { c = c, name = name, ver = rel[1] }
		end
	end
	T.settle(w)
	for _, e in ipairs(all) do e.c.W.SetDriving(true) w:advance(1) end
	r.W.UI.Show("home")
	w:advance(90)
	-- (2.9.20) 2.6.4 speaks only on WuberNet, where nobody sits any more: on the real channels it is not looked for
	local function gone(e) return walk and e.ver == "2.6.4" end
	local missing, seen = {}, {}
	for _ = 1, 120 do
		w:advance(10)
		for _, e in ipairs(all) do
			local key = r.W.Key(e.name)
			if has(r.W.DriversSorted(), key) and not r.W.IsHidden(key) then seen[e.ver] = true
			elseif not gone(e) and (seen[e.ver] or not walk) then missing[e.ver] = (missing[e.ver] or 0) + 1 end
		end
	end
	for _, e in ipairs(all) do
		ok(seen[e.ver] or gone(e), e.ver .. ": listed at some look")
		if walk and not gone(e) then
			local named
			for _, m in ipairs(beacons(w, e.name)) do named = named or (T.fields(m)[29] or "") ~= "" end
			ok(named, "setup: " .. e.ver .. " sent field 27")
		end
	end
	local out = {}
	for ver, n in pairs(missing) do out[#out + 1] = ver .. " x" .. n end
	table.sort(out)
	eq(table.concat(out, ", "), "", "missing at some look")
	T.clean(w, { throttled = true })
end)
end

---------------------------------------------------------------------------
-- 2. The version changes in the middle of a session
---------------------------------------------------------------------------

-- the driver's game reloads with another release's files in the folder; what was saved stays
local function changeTo(w, d, ver)
	local dir = dirOf(ver)
	known(dir)
	d.addonDirs = dir and { Wuber = dir } or nil
	local n = onServer(w:reload(d))
	n.W.Char().frontDoor = true
	dressFull(n)
	w:advance(8)
	if not n.W.DriverBeacon() then T.goOnline(n, { price = PRICE }) end
	return n
end

for _, ch in ipairs({ { "2.9.5", "2.9.6" }, { "2.9.5", "now" }, { "2.6.4", "now" }, { "2.8.2", "2.9.0" }, { "2.9.1", "2.9.8" } }) do
	for _, way in ipairs({ { ch[1], ch[2] }, { ch[2], ch[1] } }) do
		test("299 fit look: from " .. way[1] .. " to " .. way[2] .. " and back in the middle of a session: listed at every second", function()
			local _, a = dirOf(way[1])
			local _, b = dirOf(way[2])
			if not (a and b) then return end
			local w = world(9)
			local r = rider(w)
			local d = driver(w, ANA, way[1])
			dressFull(d)
			T.settle(w)
			T.goOnline(d, { price = PRICE })
			r.W.UI.Show("home")
			untilBeacons(w, ANA, 3)
			listed(r, ANA, way[1])
			for _, ver in ipairs({ way[2], way[1] }) do
				d = changeTo(w, d, ver)
				untilBeacons(w, ANA, 1, "the first one after the change to " .. ver)
				local miss = 0
				for _ = 1, 240 do
					w:advance(1)
					if not has(r.W.DriversSorted(), r.W.Key(ANA)) then miss = miss + 1 end
				end
				eq(miss, 0, "seconds missing after the change to " .. ver)
				listed(r, ANA, "after the change to " .. ver)
				eq(placeSays(r), HERE, "the place after the change to " .. ver)
			end
			T.clean(w)
		end)
	end
end

---------------------------------------------------------------------------
-- 3. The certain case, from a real client
---------------------------------------------------------------------------

-- a client of this version, with a proof, that names an older version
local function misfit(w, name, says)
	local d = driver(w, name, "now")
	dressFull(d)
	d.real = d.W.VERSION
	d.W.VERSION = says or "2.9.5"
	return d
end

test("299 fit look: names 2.9.5 and sends field 34: one beacon is not enough, more are; nowhere to be seen, not to be asked", function()
	local w = world(11)
	local r = rider(w)
	local d = misfit(w, ANA)
	T.settle(w)
	r.W.UI.Show("home")
	d.W.Char().price = PRICE
	d.W.Driver.SetOnline(true)
	for _ = 1, 40 do
		w:advance(0.5)
		if #beacons(w, ANA) == 1 then break end
	end
	eq(#beacons(w, ANA), 1, "setup: one beacon")
	w:advance(0.5)
	if #beacons(w, ANA) == 1 then ok(has(r.W.DriversSorted(), r.W.Key(ANA)), "listed after the first beacon") end
	untilBeacons(w, ANA, 4)
	local last, says = lastField(beacons(w, ANA)[#beacons(w, ANA)])
	eq(last .. " " .. says, "34 2.9.5", "setup: what it sends")
	gone(r, ANA, "after more")
	eq(placeSays(r), NOBODY, "the place")
	eq((r.W.RequestRide(r.W.Key(ANA))), nil, "no request")
	w:advance(600)
	gone(r, ANA, "ten minutes on")
	-- it ends by itself, with the first that fits
	d.W.VERSION = d.real
	untilBeacons(w, ANA, 1)
	listed(r, ANA, "the version fits again")
	eq(placeSays(r), HERE, "the place, the version fits again")
	ok(r.W.RequestRide(r.W.Key(ANA)), "and may be asked")
	T.clean(w)
end)

test("299 fit look: it ends as well when the later field goes, or when they step back to a real 2.9.5", function()
	local w = world(12)
	local r = rider(w)
	local d = misfit(w, ANA)
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 4)
	gone(r, ANA, "setup")
	V.take(d.W)
	untilBeacons(w, ANA, 1)
	listed(r, ANA, "field 34 is gone")
	V.give(d.W)
	untilBeacons(w, ANA, 4)
	gone(r, ANA, "and back")
	if select(2, dirOf("2.9.5")) then
		d = changeTo(w, d, "2.9.5")
		untilBeacons(w, ANA, 1)
		listed(r, ANA, "a real 2.9.5")
	end
	T.clean(w)
end)

test("299 fit look: another driver at the place stays as they are beside one who is left out", function()
	local w = world(13)
	local r = rider(w)
	local d = misfit(w, ANA)
	local b = driver(w, BOB, "now")
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	T.goOnline(b, { price = PRICE })
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 4)
	untilBeacons(w, BOB, 1)
	gone(r, ANA, "left out")
	listed(r, BOB, "the other one")
	eq(placeSays(r), HERE, "the place names the other one's fare")
	-- and a driver told by the other one's table does not come back by it
	w:advance(300)
	gone(r, ANA, "five minutes on, beside a driver who has heard them")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. Any doubt: listed
---------------------------------------------------------------------------

-- a beacon by hand: f = { [field] = value }; every one has the next order number, as a real driver's
local nextOrder = 5000000
local function text(f)
	local t = {}
	for i = 1, 34 do t[i] = "" end
	t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9] = SPOT, "1413", "627", "370", tostring(PRICE), ANA, "open", "1", "4"
	t[10], t[11], t[13], t[14], t[16] = "H", "2.9.5", "0", "1", "1"
	nextOrder = nextOrder + 1
	t[26] = tostring(nextOrder)
	for i, v in pairs(f or {}) do t[i] = tostring(v) end
	local last = 16
	for i = 17, 34 do if t[i] ~= "" then last = i end end
	return "D~1~" .. table.concat(t, "~", 1, last)
end
-- heard, and then wait seconds go by (30: as far apart as a driver's beacons may be at the least when nothing changes)
local function say(w, r, name, f, how, wait)
	how = how or "WHISPER"
	if not w:player(name) then V.online(w, name) end
	w:inject(name, type(f) == "string" and f or text(f), how, how == "WHISPER" and r or nil)
	w:advance(wait or 30)
end
local function plainWorld(seed)
	local w = world(seed or 21)
	local r = rider(w)
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(2)
	return w, r
end
local ODD = { [11] = "2.9.5", [25] = "1", [34] = "1" }

test("299 fit look: by hand as by a real client: odd ones half a minute apart by whisper, on the channel, or in turn", function()
	for _, ways in ipairs({ { "WHISPER", "WHISPER" }, { "CHANNEL", "CHANNEL" }, { "WHISPER", "CHANNEL" }, { "CHANNEL", "WHISPER" } }) do
		local w, r = plainWorld()
		for i = 1, 6 do say(w, r, ANA, ODD, ways[i % 2 + 1]) end
		gone(r, ANA, table.concat(ways, " and "))
		say(w, r, ANA, { [11] = "2.9.8", [25] = "1", [34] = "1" }, ways[1], 1)
		listed(r, ANA, "one that fits, " .. ways[1])
		T.clean(w)
	end
end)

test("299 fit look: a version that is no plain older number is never judged", function()
	for _, ver in ipairs({ "2.9.5-dev", "2.9.5-rc1", "2.9.5-beta.2", "2.9.0-dev", " ", "2.9.6", "2.9.7", "2.9.8", "2.9.9", "2.9.10", "2.9.10-dev", "2.9.60", "2.10.0",
		"2.10", "3.0", "3.0.0", "3", "10.0.0", "abc", "v2.9.5", "2.9.x", "2..9.5", "2.9.5.", ".2.9.5", "2.9.5 b", "2,9,5", "?" }) do
		local w, r = plainWorld()
		for _ = 1, 5 do say(w, r, ANA, { [11] = ver, [34] = "1", [25] = "1" }) end
		listed(r, ANA, "version '" .. ver .. "'")
		T.clean(w)
	end
end)

test("299 fit look: one odd beacon that arrives more than once, by whatever way and however late, is still one", function()
	local w, r = plainWorld()
	say(w, r, ANA, { [11] = "2.9.8", [34] = "1" })
	local odd = text(ODD)
	for _ = 1, 4 do say(w, r, ANA, odd) end
	say(w, r, ANA, odd, "CHANNEL")
	listed(r, ANA, "the same beacon five times")
	T.clean(w)
end)

test("299 fit look: beacons cut short, with extra fields, or empty ones at the end", function()
	local w, r = plainWorld()
	local f = { [11] = "2.9.5", [17] = "Cal Brown", [21] = "45", [23] = "Quick and friendly", [28] = "2", [29] = "A", [30] = "X", [31] = "1", [32] = "A7401", [33] = "1" }
	for cut = 0, 60 do
		local whole = text(f)
		say(w, r, ANA, whole:sub(1, #whole - cut))
		ok(has(r.W.DriversSorted(), r.W.Key(ANA)), "cut by " .. cut)
	end
	for _ = 1, 4 do say(w, r, ANA, text(f) .. "~") end
	listed(r, ANA, "field 34 there and empty")
	for _ = 1, 4 do say(w, r, ANA, text(f) .. "~~~") end
	listed(r, ANA, "more empty ones")
	T.clean(w)
end)

test("299 fit look: two odd ones less than 20 seconds apart are one; from 20 on they are two", function()
	for _, ways in ipairs({ { "WHISPER", "WHISPER" }, { "WHISPER", "CHANNEL" }, { "CHANNEL", "WHISPER" }, { "CHANNEL", "CHANNEL" } }) do
		for _, gap in ipairs({ 1, 10, 19, 21, 60, 300 }) do
			local w, r = plainWorld()
			say(w, r, ANA, ODD, ways[1], gap)
			say(w, r, ANA, ODD, ways[2], 1)
			local what = gap .. " s, " .. table.concat(ways, " then ")
			if gap < 20 then listed(r, ANA, what) else gone(r, ANA, what) end
			T.clean(w)
		end
	end
end)

test("299 fit look: one by whisper and one on the channel, the later sent one heard first: listed", function()
	for _, ways in ipairs({ { "WHISPER", "CHANNEL" }, { "CHANNEL", "WHISPER" } }) do
		local w, r = plainWorld()
		local first, second = text(ODD), text(ODD)
		say(w, r, ANA, second, ways[1])
		say(w, r, ANA, first, ways[2])
		listed(r, ANA, "the older one came last")
		T.clean(w)
	end
end)

test("299 fit look: a driver who fits, heard by both ways in turn for ten minutes, is listed at every second", function()
	local w, r = plainWorld()
	local miss = 0
	for s = 1, 600 do
		if s % 25 == 1 then
			say(w, r, ANA, { [11] = s > 300 and "2.9.8" or "2.9.5", [25] = "1", [33] = "1", [34] = s > 300 and "1" or "" }, s % 50 == 1 and "WHISPER" or "CHANNEL", 0)
		end
		w:advance(1)
		if s > 5 and not has(r.W.DriversSorted(), r.W.Key(ANA)) then miss = miss + 1 end
	end
	eq(miss, 0, "seconds missing")
	T.clean(w)
end)

-- (the game reads a new file only when it starts: after an update and a /reload alone the newest files may not be there)
test("299 fit look: a rider whose game has not loaded the file of the rule: every driver is listed", function()
	local w = world(23)
	local r = Swarm.addClient(w, RIDER, { light = true, rewrite = function(addon, file, body)
		if addon == "Wuber" and file:gsub("/", "\\"):find("Net\\Vig.lua", 1, true) then return "" end
		return body
	end })
	T.settle(w)
	eq(r.W.VigHides, nil, "setup: the file is not there")
	w.errors = {}
	for _ = 1, 4 do say(w, r, ANA, ODD) end
	ok(has(r.W.DriversSorted(), r.W.Key(ANA)), "listed")
	eq(#w.errors, 0, "and nothing went wrong")
end)

-- The one who speaks under the driver's name is another player: the game may name their world, or give the plain name alone.
-- A driver who fits is heard once a minute. Whatever the other one sends between, the name is listed at every second.
for _, other in ipairs({ "Ana Smith-Realm9" }) do
	for _, how in ipairs({ "WHISPER", "CHANNEL" }) do
		for _, honest in ipairs({ "WHISPER", "CHANNEL" }) do
			test("299 fit look: two players, one name (" .. (other == ANA and "plain" or "with a world") .. ", " .. how .. " beside " .. honest .. "): the one who fits is never out", function()
				local w, r = plainWorld()
				eq(r.W.Key(other), r.W.Key(ANA), "setup: one key")
				local miss, looks = 0, 0
				for s = 1, 600 do
					if s % 60 == 5 then say(w, r, ANA, { [11] = "2.9.8" }, honest, 0) end
					if s > 125 and s % 11 == 0 then say(w, r, other, ODD, how, 0) end
					w:advance(1)
					if s > 60 then
						looks = looks + 1
						if not has(r.W.DriversSorted(), r.W.Key(ANA)) then miss = miss + 1 end
					end
				end
				eq(miss, 0, "seconds missing, of " .. looks)
				T.clean(w)
			end)
		end
	end
end

test("299 fit look: the other player of the name spoke first, a while ago: the one who fits is listed with their first beacon", function()
	for _, other in ipairs({ "Ana Smith-Realm9", ANA }) do
		for _, how in ipairs({ "WHISPER", "CHANNEL" }) do
			local w, r = plainWorld()
			for _ = 1, 6 do say(w, r, other, ODD, how) end
			say(w, r, ANA, { [11] = "2.9.8" }, how, 1)
			listed(r, ANA, other .. " before, " .. how)
			T.clean(w)
		end
	end
end)

test("299 fit look: another player's messages about a driver count for nothing: only the driver's own beacon does", function()
	if not select(2, dirOf("2.9.5")) then return end
	local w = world(23)
	local r = rider(w)
	local d = driver(w, ANA, "2.9.5")
	dressFull(d)
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 2)
	-- Bob sends odd beacons that carry Ana's name wherever a beacon can carry a name, and names Ana in a list of names
	for _ = 1, 6 do
		say(w, r, BOB, { [11] = "2.9.5", [34] = "1", [6] = ANA, [17] = ANA, [23] = ANA, [15] = ANA })
		w:inject(BOB, "K~1~" .. ANA .. "~" .. ANA, "WHISPER", r)
		w:advance(1)
	end
	listed(r, ANA, "named by somebody else")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 5. Another driver's table, a ride, a raid, a reload
---------------------------------------------------------------------------

test("299 fit look: a driver who fits, known from another driver's table is listed as before", function()
	for _, ver in ipairs({ "2.9.5", "2.9.7", "now" }) do
		if select(2, dirOf(ver)) then
			local w = world(25)
			local d, b = driver(w, ANA, ver), driver(w, BOB, "now")
			dressFull(d)
			T.settle(w)
			T.goOnline(d, { price = PRICE })
			T.goOnline(b, { price = PRICE + 500 })
			untilBeacons(w, ANA, 3)
			local r = rider(w)
			T.settle(w)
			r.W.UI.Show("home")
			local miss, first = 0, nil
			for s = 1, 300 do
				w:advance(1)
				local yes = has(r.W.DriversSorted(), r.W.Key(ANA))
				if yes then first = first or s elseif first then miss = miss + 1 end
			end
			ok(first, ver .. ": listed")
			eq(miss, 0, ver .. ": and stays so")
			listed(r, ANA, ver)
			T.clean(w)
		end
	end
end)

test("299 fit look: a driver whose request is out or who is on the way with me is not touched", function()
	local w = world(31)
	local r = rider(w)
	local d = driver(w, ANA, "now")
	dressFull(d)
	dress(d, nil)
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	untilBeacons(w, ANA, 2)
	local ride = r.W.RequestRide(r.W.Key(ANA))
	ok(ride, "asked")
	local real = d.W.VERSION
	d.W.VERSION = "2.9.5"
	local bad = { declined = true, failed = true, cancelled = true, timeout = true }
	for _ = 1, 40 do
		say(w, r, ANA, ODD, "CHANNEL", 1)
		say(w, r, ANA, ODD, "WHISPER", 1)
		local now = r.W.ride
		ok(now and now.id == ride.id, "the same ride")
		if now.state ~= "timeout" then ok(not bad[now.state], "it goes on: " .. tostring(now.state) .. " " .. tostring(now.reason)) end
		if bad[now.state] then break end
		ok(r.W.HeardDriver(r.W.Key(ANA)), "the driver's row is there for the ride")
	end
	eq(#T.msgs(w, "C", RIDER), 0, "nothing was called off")
	d.W.VERSION = real
	T.clean(w)
end)

-- The same ride twice, stage by stage: with beacons that fit all the time, and with odd ones from the moment it was asked for.
test("299 fit look: a whole ride goes the same with beacons that fit and with odd ones", function()
	local function ride(odd)
		local w = world(32)
		local r = rider(w)
		local d = T.driver(w, ANA, { netOnly = true })
		V.use(d.W)
		T.settle(w)
		T.goOnline(d, { price = PRICE })
		untilBeacons(w, ANA, 2)
		local log = {}
		local function look(what)
			for _ = 1, 3 do say(w, r, ANA, { [11] = odd and "2.9.5" or "2.9.8", [34] = "1" }, "CHANNEL", 8) end
			local v = r.W.ride
			log[#log + 1] = what .. "=" .. tostring(v and v.state) .. "/" .. tostring(v and v.price) .. "/" .. tostring(r.W.HeardDriver(r.W.Key(ANA)) ~= nil)
		end
		ok(r.W.RequestRide(r.W.Key(ANA)), "asked")
		w:advance(1)
		look("asked")
		local inc = d.W.incoming[1]
		ok(inc, "the driver has it")
		d.W.AcceptRequest(inc.id, 5, d.W.Str(inc.buyer))
		w:advance(1)
		look("accepted")
		w:invite(d, d.W.Str(inc.buyer))
		w:advance(2)
		look("invited")
		T.clean(w)
		return table.concat(log, " ")
	end
	eq(ride(true), ride(false))
end)

test("299 fit look: after the rider's /reload a driver who fits is listed", function()
	if not select(2, dirOf("2.9.5")) then return end
	local w = world(33)
	local r = rider(w)
	local d = driver(w, ANA, "2.9.5")
	dressFull(d)
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 3)
	for _ = 1, 3 do
		r = w:reload(r)
		V.use(r.W)
		w:advance(10)
		r.W.UI.Show("home")
		untilBeacons(w, ANA, 2)
		listed(r, ANA, "after a reload")
	end
	T.clean(w)
end)

test("299 fit look: left out, then the rider reloads while the driver updates: listed with the first beacon that fits", function()
	local w = world(34)
	local r = rider(w)
	local d = misfit(w, ANA)
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 4)
	gone(r, ANA, "setup")
	r = w:reload(r)
	V.use(r.W)
	d.W.VERSION = d.real
	w:advance(10)
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 1)
	listed(r, ANA, "after both")
	T.clean(w)
end)

test("299 fit look: a rider who hid the driver keeps them hidden, and one who shows them again sees them once they fit", function()
	local w, r = plainWorld(35)
	local key = r.W.Key(ANA)
	for _ = 1, 4 do say(w, r, ANA, ODD) end
	gone(r, ANA, "left out")
	eq(r.W.HiddenByMe(key), false, "it is not the rider's own hiding")
	r.W.HideDriver(key)
	say(w, r, ANA, { [11] = "2.9.8" })
	gone(r, ANA, "hidden by the rider: a fit changes nothing")
	r.W.HideDriver(key, false)
	say(w, r, ANA, { [11] = "2.9.8" })
	listed(r, ANA, "shown again")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 6. The usual summon time under 20 seconds
---------------------------------------------------------------------------

-- everything a rider reads about one driver, on each screen
local function screens(r)
	local W, out = r.W, {}
	local key = W.Key(ANA)
	W.UI.Show("home") W.UI.state.homeList = true W.UI.RefreshNow() r.world:advance(0.5)
	out[#out + 1] = "HOME " .. texts(r)
	W.UI.Show("confirm", key) r.world:advance(2.5) W.UI.RefreshNow() r.world:advance(0.5)
	out[#out + 1] = "CONFIRM " .. texts(r)
	W.UI.Show("place", SPOT) r.world:advance(1) W.UI.RefreshNow() r.world:advance(0.5)
	out[#out + 1] = "PLACE " .. texts(r)
	local v = W.UI.Driver(key)
	out[#out + 1] = "WAIT " .. tostring(W.UI.SummonWait(v)) .. " " .. tostring(W.UI.SummonWait(W.drivers[key]))
	out[#out + 1] = "MAP " .. tostring(W.Map.TagText({ name = SPOT }))
	out[#out + 1] = "OFFER " .. #W.DriverList.OpenFor(SPOT) .. " " .. placeSays(r)
	return (table.concat(out, "\n"):gsub("%d%d:%d%d", "clock"))
end
local function reads(secs)
	local w, r = plainWorld(41)
	for _ = 1, 3 do say(w, r, ANA, { [11] = "2.9.8", [21] = secs }) end
	listed(r, ANA, "usual time '" .. tostring(secs) .. "'")
	local s = screens(r)
	T.clean(w)
	return s
end

test("299 fit look: a usual summon time under 20 seconds reads as none on every screen; 20 is believed", function()
	local none = reads("")
	for _, secs in ipairs({ "0", "1", "9", "10", "13", "19", "019" }) do eq(reads(secs), none, secs .. " seconds reads as none") end
	local twenty = reads("20")
	ok(twenty:find("about 20 sec", 1, true), "20 is said: " .. twenty)
	ok(twenty:find("WAIT 20 20", 1, true), "and counted with")
	ok(reads("21"):find("about 21 sec", 1, true), "21 is said")
end)

test("299 fit look: a usual time that falls under 20 takes the old one away, and comes back at 20", function()
	local w, r = plainWorld(42)
	local function wait() return r.W.UI.SummonWait(r.W.UI.Driver(r.W.Key(ANA))) end
	say(w, r, ANA, { [11] = "2.9.8", [21] = "44" })
	eq(wait(), 44)
	say(w, r, ANA, { [11] = "2.9.8", [21] = "19" })
	eq(wait(), r.W.SUMMON_SECS, "as one who sent none")
	listed(r, ANA, "at 19")
	say(w, r, ANA, { [11] = "2.9.8", [21] = "20" })
	eq(wait(), 20)
	T.clean(w)
end)

test("299 fit look: a real driver whose usual time is 13 seconds: listed, at their price, with no time said", function()
	if not select(2, dirOf("2.9.7")) then return end
	local w = world(43)
	local r = rider(w)
	local d = driver(w, ANA, "2.9.7") -- (a release that sends it)
	dress(d, { avgSummon = 13 })
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	r.W.UI.Show("home")
	untilBeacons(w, ANA, 2)
	eq(T.fields(beacons(w, ANA)[#beacons(w, ANA)])[23], "13", "setup: it is sent")
	listed(r, ANA, "13 seconds")
	eq(placeSays(r), HERE, "the place")
	eq(r.W.UI.SummonWait(r.W.UI.Driver(r.W.Key(ANA))), r.W.SUMMON_SECS, "the wait is the usual one")
	ok(not texts(r):find("Usually", 1, true), "no time said: " .. texts(r))
	T.clean(w)
end)
