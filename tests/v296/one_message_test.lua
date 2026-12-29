-- 2.9.6: the summon count in a driver's D (field 22, Net/Counts.lua) is judged by itself, whatever else the message says. And
-- whole rides between this version, 2.9.5 and 2.8.2, in both directions, with a count on the driver's side: the ride's own
-- messages, its queue, its price and its payment are those of 2.9.5.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 one message"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/hear.lua")
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local OTHER = "Pop Lock"
local DAY = 86400

-- 22 December, on a server whose ruleset is known
local function world()
	local w = T.newWorld()
	w:skipRealClock(35 * DAY)
	w.realm = T.H.FOUNDER_REALM
	return w
end
local function now296(c)
	c.W.VERSION = "2.9.6"
	V.world(c.W)
	return c
end

local function hear(w, r, name, o)
	V.online(w, name)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.6", "0", "1", "1"
	f[22], f[25], f[26], f[34] = tostring(o.count or ""), o.mark or "", tostring(o.order or ""), o.held or ""
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
	w:advance(0.5)
	local key = r.W.Key(name)
	return r.W.drivers[key], r.W.hiddenDrivers[key]
end
test("296 one message: a first count is shown as heard, one that leaps waits, and the driver keeps the place of the price", function()
	local w = world()
	local r = now296(T.rider(w, T.TESTCHAR))
	T.settle(w)
	hear(w, r, "Dan Driver", { price = 5000, count = 7 })
	eq(hear(w, r, OTHER, { price = 6000, count = 240 }).rank, 240, "a first count is shown as heard")
	w:advance(12)
	local d = hear(w, r, OTHER, { price = 6000, count = 99999 })
	ok(d and d.rank >= 280 and d.rank < 290, "the count waits: " .. tostring(d and d.rank))
	eq(r.W.IsHidden(OTHER), false, "listed")
	eq(r.W.DriversSorted()[1].name, "Dan Driver", "the cheaper one first, whatever the counts")
	T.clean(w)
end)

test("296 one message: a driver left out for a version that does not fit, with a count that leaps: the believed count when they are back", function()
	local w = world()
	local r = now296(T.rider(w, T.TESTCHAR))
	T.settle(w)
	eq(hear(w, r, OTHER, { ver = "2.9.5", count = 500, held = "1", order = 1 }).rank, 500)
	w:advance(25)
	local shown, aside = hear(w, r, OTHER, { ver = "2.9.5", count = 99999, held = "1", order = 2 })
	eq(shown, nil, "not offered")
	ok(aside and aside.rank >= 540 and aside.rank < 550, "the row kept aside has the believed count: " .. tostring(aside and aside.rank))
	shown = hear(w, r, OTHER, { ver = "2.9.5", count = 99999, order = 3 })
	ok(shown and shown.rank >= 540 and shown.rank < 550, "back in the list with it: " .. tostring(shown and shown.rank))
	T.clean(w)
end)

test("296 one message: a count is judged the same beside what an older Wuber claims for itself (fields 25 and 34)", function()
	local w = world()
	local r = now296(T.rider(w, T.TESTCHAR))
	T.settle(w)
	for ver, name in pairs({ ["2.9.31"] = OTHER, ["2.9.5"] = "Dan Driver", ["2.8.2"] = "Cal Driver" }) do
		local held = ver == "2.9.31" and "1" or nil
		eq(hear(w, r, name, { ver = ver, count = 300, mark = "1", held = held }).rank, 300, ver)
		local d = hear(w, r, name, { ver = ver, count = 99999, mark = "1", held = held })
		ok(d and d.rank >= 340 and d.rank < 350, ver .. ": listed, the count held back: " .. tostring(d and d.rank))
	end
	T.clean(w)
end)

test("296 one message: a driver left out of the lists is still another Wuber on the channel (Can riders see you?)", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, D = a.W, a.W.Driver
	W.Drive.IsOpen = function() return true end
	local row = { key = "pop lock", state = "open", chanAt = a.env.GetTime() - 60, chanName = "wubernet" }
	W.drivers, W.hiddenDrivers = { ["pop lock"] = row }, {}
	local before = D.ReachFacts(a.env.GetTime()).others
	ok(before and before.age == 60, "heard a minute ago")
	W.drivers, W.hiddenDrivers = {}, { ["pop lock"] = row }
	local after = D.ReachFacts(a.env.GetTime()).others
	eq(after and after.age, 60, "the same when they are left out of the lists")
	T.clean(w)
end)

-- One Warlock and two riders, the driver with a count: both ask, the second waits in the queue; the first is
-- summoned, pays and rates, then the second. dDir, rDir: the released folder on that side (nil: this version). Returns what
-- was whispered about the rides, in order, with the ids left out, and what each side has at the end.
local OWN = { D = true, X = true, Q = true, K = true, F = true, U = true, M = true, B = true }
local function rides(dDir, rDir)
	local w = world()
	local function client(make, name, dir, o)
		o.addonDirs = dir and { Wuber = dir } or nil
		local c = make(w, name, o)
		if not dir then now296(c) end
		return c
	end
	local d = client(T.driver, T.ANITA, dDir, {})
	local r1 = client(T.rider, T.TESTCHAR, rDir, {})
	local r2 = client(T.rider, T.BOB, rDir, {})
	T.settle(w)
	d.W.Char().rank = { n = 2345, seen = {} }
	T.goOnline(d)
	w:advance(40)
	local key, out = "anita lift", {}
	for _, r in ipairs({ r1, r2 }) do
		r.W.db.autoAccept = false
		local row = r.W.drivers[key]
		ok(row, "listed")
		eq(row.rank, 2345, "the count arrives")
	end
	ok(r1.W.RequestRide(key), "the first asks")
	w:advance(1)
	T.take(d)
	w:advance(1)
	ok(r2.W.RequestRide(key), "the second asks")
	w:advance(3)
	for _, r in ipairs({ r1, r2 }) do
		local name = r.player.name
		r.W.UI.Toggle(true)
		w:advance(2.5)
		if #r:findText("^Accept invite") > 0 then r:clickText("Accept invite") end
		w:advance(2)
		w:summon(d, name)
		w:advance(1)
		r:clickText("Accept summon")
		w:advance(4)
		w:openTrade(d, r)
		w:tradeMoney(r, r.W.ride.price)
		w:tradeAccept(d)
		w:tradeAccept(r)
		w:advance(2)
		out[#out + 1] = name .. " " .. tostring(T.rideState(r)) .. " " .. tostring(r.W.ride and r.W.ride.price)
		ok(r.W.Rate(5), "rated")
		w:advance(3)
	end
	out[#out + 1] = "count " .. d.W.Drive.RankCount()
	local ids, n = {}, 0
	for _, e in ipairs(w.addonLog) do
		local kind = e.text:match("^([^~]*)")
		if e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and not OWN[kind] then
			local f = {}
			for v in (e.text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
			if f[3] and #f[3] >= 4 then
				if not ids[f[3]] then n = n + 1 ids[f[3]] = "ride" .. n end
				f[3] = ids[f[3]]
			end
			for i = 4, #f do if f[i]:match("^2%.%d+%.%d+$") then f[i] = "version" end end
			out[#out + 1] = e.from .. " > " .. tostring(e.target) .. ": " .. table.concat(f, "~")
		end
	end
	-- (the fake game knows the one place that may whisper by this checkout's own path: a released folder is not at it)
	for _, v in ipairs(w.violations) do
		ok((dDir or rDir) and tostring(v):find("not sent from the auto-reply call site", 1, true), "violation: " .. tostring(v))
	end
	T.clean(w, { violations = true })
	return table.concat(out, "\n")
end

test("296 one message: whole rides with a queue between this version, 2.9.5 and 2.8.2: the same messages, prices and payments as before", function()
	local v295, why = release("v2.9.5")
	local v282 = release("v2.8.2")
	if not (v295 and v282) then print("SKIP 296 one message, the released versions: " .. tostring(why)) return end
	local plain = rides(v295, v295)
	ok(plain:find("Bob Stone done", 1, true) and plain:find("count 2347", 1, true), "both rides ended, paid and counted:\n" .. plain)
	eq(rides(nil, nil), plain, "this version on both sides")
	eq(rides(nil, v295), plain, "this driver, 2.9.5 riders")
	eq(rides(v295, nil), plain, "a 2.9.5 driver, these riders")
	eq(rides(nil, v282), rides(v295, v282), "this driver, 2.8.2 riders: as a 2.9.5 driver")
	eq(rides(v282, nil), rides(v282, v295), "a 2.8.2 driver, these riders: as 2.9.5 riders")
end)
