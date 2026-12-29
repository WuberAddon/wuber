-- 2.9.6: how much of another player's summon count (D field 22) and Eats title rank (E field 8) is shown (Net/Counts.lua,
-- W.CountBelieved): an honest driver is never held back, a count nobody can have reached is, nobody is hidden, and what goes
-- on the wire is as in 2.9.5. The fake game's date is before the count existed: dated() moves the server's clock past it.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "counts 296"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local BOB, KEY = T.BOB, "bob stone"
local DAY = 86400

-- 22 December, on a server whose ruleset is known (the fake game's own GUIDs carry no server number)
local function dated(w)
	w:skipRealClock(35 * DAY)
	w.realm = T.H.FOUNDER_REALM
end

local function rider(opts)
	local w = T.newWorld()
	dated(w)
	local r = T.rider(w, T.TESTCHAR, opts)
	T.settle(w)
	return w, r, r.W.CountBelieved
end

local function hear(w, r, rank, state)
	w:inject(BOB, "D~1~Ratchet~1413~500~500~5000~~" .. (state or "open") .. "~1~0~~2.9.6" .. ("~"):rep(11) .. (rank or ""), "WHISPER", r)
	w:advance(0.5)
	return r.W.drivers[KEY]
end

test("counts 296: a first count is shown as heard, whatever the title, unless nobody can have it yet", function()
	local w, r, C = rider()
	for i, n in ipairs({ 1, 999, 1000, 5000, 9500 }) do eq(C("driver " .. i, n), n, "first heard with " .. n) end
	eq(C("liar one", 99999), nil, "no driver can have 99,999 a month after the count began")
	eq(C("liar one", 20000), nil, "nor 20,000")
	eq(C("liar one", 11000), nil, "nor 11,000: 300 riders every single day are 10,100 by now")
	eq(C("liar one", 40), 40, "and the true count after it is shown at once")
	w:skipRealClock(330 * DAY)
	eq(C("late one", 99999), 99999, "a year on somebody could")
	T.clean(w)
end)

test("counts 296: a jump nobody can make shows the old count grown by the limit, and never the burst twice", function()
	local w, r, C = rider()
	eq(C(KEY, 12), 12)
	w:skipRealClock(60)
	eq(C(KEY, 5000), 12 + 40 + 2, "a minute later: 40 at once and two a minute")
	eq(C(KEY, 5000), 54, "asked again in the same second: no more")
	for _ = 1, 60 do w:skipRealClock(60) C(KEY, 5000) end
	local n = C(KEY, 5000)
	ok(n >= 173 and n <= 174, "an hour of repeating it: " .. n)
	w:skipRealClock(DAY)
	n = C(KEY, 5000)
	ok(n >= 936 and n <= 938, "a day later the day's limit holds: " .. n)
	eq(C(KEY, 13), 13, "back to an honest count: shown")
	T.clean(w)
end)

test("counts 296: about 40, some hours later about 1,160: not believed; the count held back catches up by itself", function()
	for _, often in ipairs({ false, true }) do -- (heard again only at the end, or every minute)
		local w, r, C = rider()
		eq(C(KEY, 40), 40)
		if often then for _ = 1, 360 do w:skipRealClock(60) C(KEY, 1160) end else w:skipRealClock(6 * 3600) end
		local n = C(KEY, 1160)
		ok(n >= 489 and n <= 490, "six hours on: 300 and 25 an hour more, not 1,120: " .. n)
		ok(r.W.RankOf(n) < r.W.RankOf(1160), "and so not the title of 1,000")
		w:skipRealClock(27 * 3600)
		eq(C(KEY, 1160), 1160, "a day and a half after the first hearing it could be: shown as heard")
		T.clean(w)
	end
end)

test("counts 296: honest drivers, the busiest imaginable, are never held back (relog, a week away, the PC's clock, two PCs, a new name)", function()
	local w, r, C = rider()
	local seed = 7
	local function rnd(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
	local n = 2990
	eq(C(KEY, n), n)
	-- 8 hours an evening for a week, a landing a minute without a break, up to two in the same minute, beacons lost at random
	for day = 1, 7 do
		local landed = 0
		for _ = 1, 8 * 60 do
			w:skipRealClock(60)
			local more = landed < 480 and rnd(3) - 1 or 0
			n, landed = n + more, landed + more
			if rnd(4) > 1 then eq(C(KEY, n), n, "day " .. day) end
		end
		w:skipRealClock(16 * 3600)
	end
	r = w:reload(r) or r
	w:advance(3)
	C = r.W.CountBelieved
	eq(C(KEY, n + 40), n + 40, "after a relog")
	w:skipRealClock(7 * DAY)
	n = n + 4000
	eq(C(KEY, n), n, "after the rider was away for a week")
	w:skipPcClock(-400 * DAY)
	eq(C(KEY, n + 30), n + 30, "the PC's clock put back")
	w:skipPcClock(800 * DAY)
	w:skipRealClock(600)
	n = n + 60
	eq(C(KEY, n), n, "and forward")
	eq(C(KEY, 3), 3, "his other PC has its own count")
	eq(C(KEY, n), n, "back on the first PC: his full count at once")
	eq(C("bob newname", n), n, "a renamed driver is a first hearing")
	w:skipRealClock(600)
	eq(C(KEY, n), n)
	w:skipRealClock(-3)
	eq(C(KEY, n + 5), n + 5, "the server's clock a few seconds back")
	w:skipRealClock(-2 * DAY)
	eq(C(KEY, n + 2000), n + 2000, "the server's clock put right by days: a first hearing")
	T.clean(w)
end)

test("counts 296: two players of one name in two worlds, and a world or clock not known, never hold anybody back", function()
	local w, r, C = rider()
	eq(C(KEY, 5), 5)
	local known, server, clock = r.W.RulesetKnown, r.W.ServerId, r.env.GetServerTime
	r.W.RulesetKnown = function() return "XX-other" end
	eq(C(KEY, 4000), 4000, "the namesake in the other world")
	r.W.RulesetKnown = function() return nil end
	r.W.ServerId = function() return 5999 end
	eq(C(KEY, 20), 20, "ruleset unknown: the character's own server number tells the worlds apart")
	eq(C(KEY, 9000), 60, "and the limit holds there too")
	r.W.ServerId = function() return nil end
	eq(C(KEY, 9000), 9000, "world unknown: as heard")
	eq(C(KEY, 99999), nil, "but never one that nobody can have")
	r.W.ServerId = function() error("x") end
	eq(C(KEY, 9000), 9000, "a failure: as heard")
	r.W.RulesetKnown, r.W.ServerId = known, server
	r.env.GetServerTime = function() return nil end
	eq(C(KEY, 9000), 9000, "no server clock: as heard")
	r.env.GetServerTime = clock
	eq(C(KEY, 6), 6, "and none of it was remembered")
	eq(C(KEY, 9000), 45, "40 at once since the first hearing, no more")
	T.clean(w)
end)

test("counts 296: the saved table is bounded, the one not heard for longest goes first, and rubbish in it is survived", function()
	local w, r, C = rider()
	eq(r.W.db.countsHeard, nil, "nothing is made at login")
	local Mod = r.W.Mod("Net.Counts")
	for i = 1, Mod.MAX + 20 do
		w:skipRealClock(1)
		C("driver " .. i, i)
	end
	local function size() local n = 0 for _ in pairs(r.W.db.countsHeard) do n = n + 1 end return n end
	eq(size(), Mod.MAX, "at the cap")
	eq(C("driver " .. (Mod.MAX + 20), 90000), Mod.MAX + 20 + 40, "the latest is still known")
	eq(C("driver 1", 9000), 9000, "the oldest is a first hearing again")
	local nan, inf = 0 / 0, 1 / 0
	local id = next(r.W.db.countsHeard):match("^(D~.-~)") .. KEY
	for i, bad in ipairs({ "x", 7, true, {}, { n = "a", at = 1, h = 1, d = 1 }, { n = nan, at = nan, h = nan, d = nan },
		{ n = -5, at = 1, h = 1, d = 1 }, { n = 1, at = inf, h = 1, d = 1 }, { n = 1, at = 9e9, h = 1, d = 1 } }) do
		r.W.db.countsHeard = { [id] = bad, [5] = bad, junk = bad }
		eq(C(KEY, 700 + i), 700 + i, "rubbish row " .. i)
		eq(C(KEY, 9000), 740 + i, "and it is a good row now")
	end
	local big = {}
	for i = 1, 5000 do big["D~x~" .. i] = { n = 1, at = 1, h = 1, d = 1 } end
	r.W.db.countsHeard = big
	eq(C(KEY, 8), 8)
	eq(size(), 1, "far more rows than Wuber writes: started again")
	r.W.db.countsHeard = "x"
	eq(C(KEY, 9), 9)
	for _, v in ipairs({ -1, 1.5, nan, inf, "12", {}, false }) do C(KEY, v) C(v, 5) C(KEY, 5, v) end
	eq(C(KEY, nil), nil)
	eq(r.W.lastError, nil)
	T.clean(w)
end)

test("counts 296: the driver heard on the wire: every reader gets the believed number and he stays listed", function()
	local w, r = rider()
	local d = hear(w, r, 240)
	eq(d and d.rank, 240)
	d = hear(w, r, 99999)
	ok(d, "still listed")
	ok(d.rank >= 280 and d.rank < 290, "the believed number: " .. tostring(d.rank))
	eq(r.W.UI.Driver(KEY).rank, d.rank, "the screens' view of him too")
	eq(#r.W.DriversSorted(), 1, "in the list")
	ok(r.W.RankOf(d.rank) == 4, "the title below the claimed one")
	eq(hear(w, r, nil).rank, nil, "no count sent: none shown")
	r.W.db.countsHeard = nil
	d = hear(w, r, 99999)
	ok(d and d.rank == nil and #r.W.DriversSorted() == 1, "a first count nobody can have: listed, without a title")
	T.clean(w)
end)

test("counts 296: a Mage's title rank: honest steps pass, a leap within minutes does not, the Mage stays listed", function()
	local w, r, C = rider({ class = "WARRIOR" })
	eq(C(KEY, 6, "E"), 6, "a first hearing: as heard")
	eq(C("mage two", 0, "E"), 0)
	eq(C("mage two", 6, "E"), 3, "20 deliveries at most in no time")
	w:skipRealClock(3600)
	eq(C("mage two", 6, "E"), 6, "an hour on it could be")
	eq(C("mage three", 2, "E"), 2)
	eq(C("mage three", 3, "E"), 3, "the next title just after the last beacon (14 to 15 deliveries)")
	eq(C(KEY, 5), 5, "a summon count is remembered apart from a title rank")
	eq(C("mage four", 9, "E"), 9, "a rank this version does not know: as heard")
	T.clean(w)

	w = T.newWorld()
	dated(w)
	local m = E.mage(w, T.ANA, { spot = "Orgrimmar" })
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	eq(b.W.Eats.Couriers()[1] and b.W.Eats.Couriers()[1].rank, 0, "the new Mage's rank")
	m.W.Char().eatsTitle = { n = 500, seen = {} }
	w:advance(70)
	local c = b.W.Eats.Couriers()[1]
	ok(c, "still listed")
	eq(c and c.rank, 3, "her leap is not believed yet")
	T.clean(w)
end)

test("counts 296: a count held back costs a driver nothing else: same place in the list, booked, summoned, paid and rated as ever", function()
	local w = T.newWorld()
	dated(w)
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local sent = 40
	d.W.Drive.RankCount = function() return sent end -- (what this driver's Wuber says)
	T.goOnline(d)
	w:advance(2)
	local function order()
		w:inject(T.BOB, "D~1~Ratchet~1413~500~500~4000~~open~1~0~~2.9.6", "WHISPER", r)
		w:inject(T.BEA, "D~1~Ratchet~1413~500~500~6000~~open~1~0~~2.9.6", "WHISPER", r)
		w:advance(0.5)
		local out = {}
		for _, e in ipairs(r.W.DriversSorted()) do out[#out + 1] = e.key end
		return table.concat(out, ", ")
	end
	eq(r.W.drivers["anita lift"].rank, 40)
	local before = order()
	sent = 1160
	w:advance(80)
	local shown = r.W.drivers["anita lift"].rank
	ok(shown >= 80 and shown < 90, "held back: " .. tostring(shown))
	eq(order(), before, "the same place in the list")
	r.W.db.autoAccept = false
	ok(r.W.RequestRide("anita lift"), "the ride is asked for")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r:clickText("Accept invite")
	w:advance(1)
	w:summon(d, T.TESTCHAR)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(4)
	w:openTrade(d, r)
	w:tradeMoney(r, 5000)
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(2)
	eq(T.rideState(r), "done", "paid")
	ok(r.W.Rate(5), "and rated")
	w:advance(3)
	T.clean(w)
end)

local releaseDir = dofile(T.dir .. "/lib/release_dir.lua")(T)

test("counts 296: the wire is as in 2.9.5: an old rider reads a new driver's count, a new rider an old driver's", function()
	local dir, why = releaseDir("v2.9.5")
	if not dir then
		print("SKIP counts 296 (2.9.5): " .. tostring(why))
		return
	end
	local OLD = { Wuber = dir }
	for _, oldDriver in ipairs({ false, true }) do
		local w = T.newWorld()
		dated(w)
		local d = T.driver(w, T.ANITA, { addonDirs = oldDriver and OLD or nil })
		local r = T.rider(w, T.TESTCHAR, { addonDirs = not oldDriver and OLD or nil })
		T.settle(w)
		eq((oldDriver and d or r).W.VERSION, "2.9.5", "the released code runs")
		d.W.Char().rank = { n = 2345, seen = {} }
		T.goOnline(d)
		w:advance(80)
		local row = r.W.drivers["anita lift"]
		eq(row and row.rank, 2345, (oldDriver and "old driver, new rider" or "new driver, old rider") .. ": the count arrives")
		d.W.Char().rank = { n = 2349, seen = {} } -- (a new row: a number typed into the sealed one is put back)
		w:advance(80)
		eq(r.W.drivers["anita lift"].rank, 2349, "and grows")
		local ds = w:messages("D", T.ANITA)
		eq(T.fields(ds[#ds])[24], "2349", "field 22 is the true count")
		eq(#w.errors, 0, "no Lua error on either side")
		T.clean(w)
	end
end)

local function hex(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end

test("counts 296: SHA-256 gives the published answers and Python's at every block edge", function()
	local w, r = rider()
	local sha = r.W.Mod("Net.Counts").Sha256
	local all = {}
	for i = 0, 255 do all[i + 1] = string.char(i) end
	for _, v in ipairs({
		{ "", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" },
		{ "abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" },
		{ "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1" },
		{ "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
			"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1" },
		{ ("a"):rep(55), "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318" },
		{ ("a"):rep(56), "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a" },
		{ ("a"):rep(63), "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34" },
		{ ("a"):rep(64), "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb" },
		{ ("a"):rep(65), "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0" },
		{ ("a"):rep(1000), "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3" },
		{ table.concat(all), "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880" },
	}) do
		eq(hex(sha(v[1])), v[2], #v[1] .. " bytes")
	end
	T.clean(w)
end)

test("counts 296: the tables of SHA-256 are made at the first call, not at login", function()
	local w, r = rider()
	local sha, seen = r.W.Mod("Net.Counts").Sha256, {}
	local function look()
		for i = 1, 60 do
			local name, v = debug.getupvalue(sha, i)
			if not name then break end
			seen[name] = v == nil and "empty" or "made"
		end
		return seen.K
	end
	eq(look(), "empty", "nothing worked out at login")
	sha("abc")
	eq(look(), "made", "but then")
	T.clean(w)
end)
