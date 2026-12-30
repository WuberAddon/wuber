-- 2.9.6: a driver's D carries both the summon count (field 22, Net/Counts.lua) and the VIG mark (fields 25 and 34,
-- Net/Vig.lua). The two are judged on the same message and never through each other. And whole rides between this version,
-- 2.9.5 and 2.8.2, in both directions, with a count and a mark on both sides: the ride's own messages, its queue, its price
-- and its payment are those of 2.9.5.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 one message"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local GOLD, OTHER = "Vig Lock", "Pop Lock"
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
	V.use(c.W)
	return c
end

local function hear(w, r, name, o)
	V.online(w, name)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.6", "0", "1", "1"
	f[22], f[25], f[34] = tostring(o.count or ""), o.mark or "", o.held or ""
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
	w:advance(0.5)
	local key = r.W.Key(name)
	return r.W.drivers[key], r.W.hiddenDrivers[key]
end
local function prove(w, r, name, text)
	local W = r.W
	w:inject(name, W.Encode("VG", "2", W.Mod("Net.Vig").stamp(text, W.Key(name)), text:sub(1, 60), text:sub(61, 120), text:sub(121)), "WHISPER", r)
	w:advance(12)
end

test("296 one message: a real mark with a count that leaps: the gold and the first place stay, only the count waits", function()
	local w = world()
	local r = now296(T.rider(w, T.TESTCHAR))
	T.settle(w)
	hear(w, r, "Dan Driver", { price = 4000, count = 7 })
	eq(hear(w, r, GOLD, { count = 240, mark = "1", held = "1" }).rank, 240, "a first count is shown as heard")
	prove(w, r, GOLD, (V.proof(GOLD)))
	eq(r.W.IsVig(GOLD), true, "gold")
	local d = hear(w, r, GOLD, { count = 99999, mark = "1", held = "1" })
	ok(d and d.rank >= 280 and d.rank < 290, "the count waits: " .. tostring(d and d.rank))
	eq(r.W.IsVig(GOLD), true, "still gold")
	eq(r.W.DriversSorted()[1].key, r.W.Key(GOLD), "and first, though dearer")
	eq(r.W.IsHidden(GOLD), false)
	T.clean(w)
end)

test("296 one message: a false mark with a count that leaps: left out, and the believed count when the claim is taken back", function()
	local w = world()
	local r = now296(T.rider(w, T.TESTCHAR))
	T.settle(w)
	eq(hear(w, r, GOLD, { count = 500, mark = "1", held = "1" }).rank, 500)
	prove(w, r, GOLD, (V.proof(OTHER)))
	local shown, aside = hear(w, r, GOLD, { count = 99999, mark = "1", held = "1" })
	eq(shown, nil, "not offered")
	ok(aside and aside.rank >= 540 and aside.rank < 550, "the row kept aside has the believed count: " .. tostring(aside and aside.rank))
	shown = hear(w, r, GOLD, { count = 99999 })
	ok(shown and shown.rank >= 540 and shown.rank < 550, "back in the list with it: " .. tostring(shown and shown.rank))
	eq(r.W.IsVig(GOLD), false)
	T.clean(w)
end)

test("296 one message: an older driver's count is judged, the mark gives no gold, and the driver is listed", function()
	local w = world()
	local r = now296(T.rider(w, T.TESTCHAR))
	T.settle(w)
	for _, ver in ipairs({ "2.9.5", "2.8.2" }) do
		local name = ver == "2.9.5" and "Dan Driver" or "Cal Driver"
		eq(hear(w, r, name, { ver = ver, count = 300, mark = "1" }).rank, 300, ver)
		local d = hear(w, r, name, { ver = ver, count = 99999, mark = "1" })
		ok(d and d.rank >= 340 and d.rank < 350, ver .. ": listed, the count held back: " .. tostring(d and d.rank))
		eq(r.W.IsVig(name), false, ver)
	end
	T.clean(w)
end)

test("296 one message: a driver whose mark is false is still another Wuber on the channel (Can riders see you?)", function()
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

-- One Warlock and two riders, all with the mark, the driver with a count: both ask, the second waits in the queue; the first is
-- summoned, pays and rates, then the second. dDir, rDir: the released folder on that side (nil: this version). Returns what
-- was whispered about the rides, in order, with the ids left out, and what each side has at the end.
-- cast: the driver presses the big button and two clickers click the portal. Without it the game's box opens at the rider and the
-- driver's window has no cast of its own, as after a /reload in the middle of the summon.
local OWN = { D = true, X = true, Q = true, K = true, F = true, VG = true, U = true, M = true, B = true }
local function rides(dDir, rDir, cast)
	local w = world()
	local function client(make, name, dir, o)
		o.addonDirs = dir and { Wuber = dir } or nil
		o.saved = dir and { Wuber = { vig = true, vigSeen = true } } or nil
		local c = make(w, name, o)
		if not dir then
			now296(c)
			V.give(c.W)
			c.W.db.vigSeen = true
		end
		eq(c.W.VigFlag(), "1", name .. " has the mark")
		return c
	end
	local d = client(T.driver, T.ANITA, dDir, {})
	local r1 = client(T.rider, T.TESTCHAR, rDir, {})
	local r2 = client(T.rider, T.BOB, rDir, {})
	T.settle(w)
	d.W.Char().rank = { n = 2345, seen = {} }
	if cast then
		-- (not on the crew list: since 2.9.6 a rider is not told the names of those who only click, 2.9.5 told them)
		for _, n in ipairs({ P.CLICK1, P.CLICK2 }) do w:addBot(n, { spot = "Ratchet", class = "MAGE" }) end
		w:group({ d.player.name, P.CLICK1, P.CLICK2 })
		w:advance(1)
	end
	T.goOnline(d, { price = 10000 }) -- (a fare that every version allows: version 3's lowest is 1g)
	w:advance(40)
	local key, out = "anita lift", {}
	for _, r in ipairs({ r1, r2 }) do
		r.W.db.autoAccept = false
		local row = r.W.drivers[key]
		ok(row, "listed")
		eq(row.rank, 2345, "the count arrives")
		-- (gold: an old rider believes the flag; a new one needs the proof, which a 2.9.5 driver does not have)
		eq(r.W.IsVig(key), rDir ~= nil or dDir == nil, "gold")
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
		if cast then
			P.cast(w, d, name)
			P.portal(w, P.CLICK1, P.CLICK2)
		else
			w:summon(d, name)
		end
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
		-- (3.0.0: a rider in the group hears their place among those to be summoned; it carries no money and no step)
		if e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and not OWN[kind] and kind ~= "P" then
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

local function versions()
	local v295, why = release("v2.9.5")
	local v282 = release("v2.8.2")
	if not (v295 and v282) then print("SKIP 296 one message, the released versions: " .. tostring(why)) return nil end
	return v295, v282
end

test("296 one message: whole rides with a queue between this version, 2.9.5 and 2.8.2: the same messages, prices and payments as before", function()
	local v295, v282 = versions()
	if not v295 then return end
	local plain = rides(v295, v295, true)
	ok(plain:find("Bob Stone done", 1, true) and plain:find("count 2347", 1, true), "both rides ended, paid and counted:\n" .. plain)
	local _, sent = plain:gsub("G~1~ride%d~s~", "")
	eq(sent, 2, "both summons were cast and went through")
	eq(rides(nil, nil, true), plain, "this version on both sides")
	eq(rides(nil, v295, true), plain, "this driver, 2.9.5 riders")
	eq(rides(v295, nil, true), plain, "a 2.9.5 driver, these riders")
	eq(rides(nil, v282, true), rides(v295, v282, true), "this driver, 2.8.2 riders: as a 2.9.5 driver")
	eq(rides(v282, nil, true), rides(v282, v295, true), "a 2.8.2 driver, these riders: as 2.9.5 riders")
end)

-- (3.0.0) The driver's window knows of no cast of its own, and the rider has just accepted the summon. A driver before 3.0.0 told
-- them that the rift had closed; now they are told what a real cast tells: the portal was done, the summon went out.
-- (A summon that is really gone: tests/v300/reload_mid_summon_test.lua and summon_went_out_test.lua.)
local function wentOut(text)
	local out, n, last = {}, 0, ""
	for line in (text .. "\n"):gmatch("(.-)\n") do
		local to, ride = line:match("^Anita Lift > (.-): G~1~(ride%d)~f~0~2~Anita~0$")
		if to and last == to .. " > Anita Lift: Y~1~" .. ride then
			n = n + 1
			out[#out + 1] = ("Anita Lift > %s: S~1~%s~portal"):format(to, ride)
			out[#out + 1] = ("Anita Lift > %s: G~1~%s~s~0~2~Anita~0"):format(to, ride)
		else
			out[#out + 1] = line
		end
		last = line
	end
	eq(n, 2, "a driver before 3.0.0 says it to both, right after their yes")
	return table.concat(out, "\n")
end

test("296 one message: the same rides when the driver's window knows of no cast: a rider who has accepted reads that the summon went out, not that the rift closed", function()
	local v295, v282 = versions()
	if not v295 then return end
	local plain = rides(v295, v295)
	ok(plain:find("Bob Stone done", 1, true) and plain:find("count 2347", 1, true), "both rides ended, paid and counted:\n" .. plain)
	local now = wentOut(plain)
	eq(rides(nil, nil), now, "this version on both sides")
	eq(rides(nil, v295), now, "this driver, 2.9.5 riders")
	eq(rides(v295, nil), plain, "a 2.9.5 driver, these riders")
	eq(rides(nil, v282), wentOut(rides(v295, v282)), "this driver, 2.8.2 riders: as a 2.9.5 driver")
	eq(rides(v282, nil), rides(v282, v295), "a 2.8.2 driver, these riders: as 2.9.5 riders")
end)
