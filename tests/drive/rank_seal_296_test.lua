-- 2.9.6: a driver's own Wuber does not take a summon count typed into the saved file (Drive/Rank.lua, settle): the count is
-- saved with a small seal over it; one that differs stays when an honest driver can have reached it and is put back when not.
-- The fake game's date is before the count existed: world() moves the server's clock to 22 December.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "rank seal"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, KEY = T.ANITA, "anita lift"
local DAY = 86400

local function saved(rank, key) return { Wuber = { chars = { [key or KEY] = { rank = rank } } } } end

local function world()
	local w = T.newWorld()
	w:skipRealClock(35 * DAY)
	return w
end

local function driver(w, rank, opts)
	opts = opts or {}
	if rank then opts.saved = saved(rank) end
	local d = T.driver(w, opts.name or ANITA, opts)
	w:advance(3)
	return d
end

local function row(d) return d.W.Char().rank end
local function count(d) return d.W.Drive.RankCount() end

-- one confirmed landing of a new rider, as Net.Inbox hands it on
local landed = 0
local function land(d)
	landed = landed + 1
	local name = "Rider Number" .. landed
	local key, list = d.W.Key(name), d.W.Drive.customers
	list[key] = { key = key, name = name, wuberRide = "r" .. landed, tries = 1, state = "arrived" }
	local counted = d.W.Mod("Drive.Rank").heard(name, name, key, { "r" .. landed })
	list[key] = nil
	return counted
end

-- the saved file is changed by hand between two logins
local function edit(w, d, fn)
	fn(row(d))
	d = w:reload(d)
	w:advance(3)
	return d
end

test("rank seal: the first start with 2.9.6 keeps a possible count, whatever the title, and takes an impossible one away", function()
	for _, n in ipairs({ 0, 1, 42, 999, 1160, 5000, 9500 }) do
		local w = world()
		local d = driver(w, { n = n, seen = {} })
		eq(count(d), n, "kept: " .. n)
		eq(row(d).removed, nil, "nothing removed")
		T.clean(w)
	end
	for _, n in ipairs({ 11000, 20000, 99999, 5e8 }) do
		local w = world()
		local d = driver(w, { n = n, seen = {} })
		eq(count(d), 0, "nobody can have " .. n)
		eq(row(d).n, 0, "saved so")
		eq(row(d).removed, n, "the number is kept beside it")
		ok(land(d), "and the next landing counts")
		eq(count(d), 1)
		T.goOnline(d)
		w:advance(5)
		for _, e in ipairs(w:messages("D", ANITA)) do ok((tonumber(T.fields(e)[24]) or 0) <= 1, "never sent") end
		T.clean(w)
	end
end)

test("rank seal: a sealed count changed in the file or while playing goes back to the last good one", function()
	local w = world()
	local d = driver(w, { n = 40, seen = {} })
	for _ = 1, 3 do ok(land(d)) end
	eq(count(d), 43)
	d = edit(w, d, function(r) r.n = 1160 end)
	eq(count(d), 43, "the same day: nothing gained")
	eq(row(d).removed, 1160)
	d = edit(w, d, function(r) r.n = 25000 end)
	eq(count(d), 43)
	eq(row(d).removed, 25000, "the highest one is kept")
	d = edit(w, d, function(r) r.n = 50 end)
	eq(count(d), 43, "a small step neither")
	eq(row(d).removed, 25000)
	row(d).n = 9000 -- (the saved table is a global)
	eq(count(d), 43, "put back before it is sent")
	row(d).n = 9000
	d.env.GetServerTime = function() return nil end
	ok(land(d))
	eq(row(d).good.n, 43, "a landing without a server clock seals no number typed in")
	d = edit(w, d, function(r) r.good.n, r.n = 30000, 30000 end)
	eq(count(d), 0, "the good count changed too: its seal does not fit, and nobody can have 30,000")
	T.clean(w)
end)

test("rank seal: hand edits every week for two months gain 600 at most, in all", function()
	for _, typed in ipairs({ 300, 5000 }) do -- (a careful step, a bold one)
		local w = world()
		local d = driver(w, { n = 100, seen = {} })
		ok(land(d))
		for week = 1, 9 do
			w:skipRealClock(7 * DAY)
			d = edit(w, d, function(r) r.n = r.n + typed end)
			ok(land(d), "a real landing in between changes nothing")
			eq(count(d), 101 + math.min(week, 2) * 300 + week, "week " .. week)
		end
		eq(row(d).good.used, 2)
		T.clean(w)
	end
end)

test("rank seal: a real landing always counts and is sealed, also after a relog", function()
	local w = world()
	local d = driver(w)
	eq(count(d), 0, "a new character")
	for i = 1, 60 do ok(land(d)) eq(count(d), i) end -- (faster than any limit: a landing this Wuber saw is never doubted)
	d = w:reload(d)
	w:advance(3)
	eq(count(d), 60)
	eq(row(d).good.n, 60)
	eq(row(d).good.seal, d.W.Mod("Drive.Rank").seal(60, row(d).good.at, 0))
	T.clean(w)
end)

test("rank seal: some days with an older version (it counts on without a seal) and forward again: nothing is lost", function()
	local w = world()
	local d = driver(w, { n = 700, seen = {} })
	ok(land(d))
	for day = 1, 5 do
		w:skipRealClock(DAY)
		row(d).n = row(d).n + 60 -- (2.9.5 adds to n and leaves the rest of the row alone)
	end
	d = w:reload(d)
	w:advance(3)
	eq(count(d), 701 + 300)
	eq(row(d).removed, nil)
	eq(row(d).good.n, 1001, "sealed again")
	w:skipRealClock(3 * DAY)
	row(d).n = row(d).n + 90
	d = w:reload(d)
	w:advance(3)
	eq(count(d), 1091, "and a second time")
	ok(land(d))
	eq(count(d), 1092)
	T.clean(w)
end)

test("rank seal: a crash before saving and a restored older file: the older count with its older seal is good, and goes on", function()
	local w = world()
	local d = driver(w, { n = 300, seen = {} })
	ok(land(d))
	local r = row(d)
	local old = { n = r.n, seen = {}, good = { n = r.good.n, at = r.good.at, used = r.good.used, seal = r.good.seal } }
	for _ = 1, 5 do land(d) end
	w:skipRealClock(9 * DAY)
	w:logout(d)
	d = driver(w, old)
	eq(count(d), 301)
	ok(land(d))
	eq(count(d), 302)
	eq(row(d).removed, nil)
	T.clean(w)
end)

test("rank seal: several characters and accounts, a renamed one and one row moved by hand each keep their own count", function()
	local w = world()
	local d = driver(w, { n = 500, seen = {} })
	ok(land(d))
	local db = w:logout(d)
	db.Wuber.chars["bob stone"] = { rank = { n = 90, seen = {} } }
	local b = T.driver(w, T.BOB, { saved = db })
	w:advance(3)
	eq(count(b), 90, "the second character of the account")
	ok(land(b))
	db = w:logout(b)
	db.Wuber.chars["cal newname"] = db.Wuber.chars[KEY] -- (the player moves the row to the new name)
	local c = T.driver(w, "Cal Newname", { saved = db })
	w:advance(3)
	eq(count(c), 501, "the renamed character's row")
	eq(row(c).removed, nil)
	local e = T.driver(w, "Dee Fresh", {})
	w:advance(3)
	eq(count(e), 0, "another account, a new character")
	T.clean(w)
end)

test("rank seal: a damaged file: no error, and an honest driver loses nothing", function()
	local inf, nan = 1 / 0, 0 / 0
	for i, bad in ipairs({ false, "x", 7, {}, { n = 5 }, { n = 640, at = 1795900000, used = 0, seal = "1" }, { n = "a", at = {}, seal = 5 }, { n = nan, at = inf, seal = "x" } }) do
		local w = world()
		local d = driver(w, { n = 640, seen = {}, good = bad or nil })
		eq(count(d), 640, "broken seal " .. i)
		eq(row(d).good.n, 640, "sealed anew")
		T.clean(w)
	end
	local w = world()
	local d = driver(w, { n = 640, seen = {} })
	for _, bad in ipairs({ "x", nan, inf, -4, {}, true }) do
		row(d).n = bad
		eq(count(d), 640, "the count itself broken: " .. tostring(bad))
	end
	row(d).n = nil
	eq(count(d), 640, "or gone")
	row(d).n = 12
	eq(count(d), 640, "or lowered")
	T.clean(w)
end)

test("rank seal: a wrong server clock: the count stays", function()
	local w = T.newWorld() -- (the clock before the count began)
	local d = driver(w, { n = 25000, seen = {} })
	eq(count(d), 25000, "a clock that cannot be right judges nothing")
	ok(land(d))
	eq(count(d), 25001)
	T.clean(w)

	w = world()
	d = driver(w, { n = 800, seen = {} })
	d.env.GetServerTime = function() return nil end
	ok(land(d))
	eq(row(d).good.n, 801, "sealed under the last time")
	eq(count(d), 801, "no server clock: the landing counts")
	eq(row(d).good.used, 0)
	d = w:reload(d)
	w:advance(3)
	eq(count(d), 801, "and stays")
	w:skipRealClock(400 * DAY) -- far ahead ...
	ok(land(d))
	w:skipRealClock(-400 * DAY) -- ... and put right
	d.env.GetServerTime = function() return nil end
	ok(land(d))
	eq(row(d).good.n, 803)
	d = w:reload(d)
	w:advance(3)
	eq(count(d), 803, "a seal from the future: the count stays")
	row(d).n = 1000
	eq(count(d), 1000, "also one that an older version counted on from it")
	eq(row(d).removed, nil)
	T.clean(w)
end)

test("rank seal: the title card and the test addon's previews put no count in", function()
	local w = world()
	local d = driver(w)
	d.W.Char().rank = nil
	d.W.Fire("DRIVE_RANK", 5000, 9, "Knows a Shortcut", true)
	w:advance(1)
	eq(count(d), 0, "a card for 5,000 makes no count of 5,000")
	d.W.Char().rank = nil
	ok(land(d))
	local real = row(d)
	d.W.Char().rank = { n = 73, seen = {} } -- (a preview swaps the row and puts it back)
	eq(count(d), 73)
	d.W.Char().rank = real
	eq(count(d), 1, "the real one is untouched")
	eq(real.good.n, 1)
	T.clean(w)
end)
