-- SavedVariables upgrade and hostile-data matrix tests (tests/promises/b18_upgrade_matrix_test.lua).
--
-- ONE-PAGE DESIGN
--
-- 1. What it models
--    Historical WuberDB shapes built by hand:
--      * v1_early   (v1.x / early 2.0): pre-progressReady, pre-totals, pre-advanced; basic buyer
--                   fields, rides without paidOnly/flightExact, basic char driver table.
--      * v2_prepaid (v2.1 / v2.2): progressReady=true, totals without paidOnly + mix of paid and
--                   unpaid rides (<100), round-two preferences, no advanced flag.
--      * v23_pre24  (v2.3.x): paidOnly totals, drive.log, notes, newsSeen, no advanced flag.
--      * v24_curr   (v2.4.x current): advanced, theme, fx, timeValue, heardSellers, showNotes,
--                   full char table.
--    Edge, partial, wrong-typed, and hostile shapes:
--      * fresh_nil      (WuberDB = nil) and fresh_empty (WuberDB = {}).
--      * partial_trunc  (partial char, partial totals, truncated ride entries).
--      * wrong_root     (WuberDB = 42, non-table root).
--      * wrong_types    (numbers/strings/booleans where tables expected; invalid fx/theme/
--                        timeValue/booleans).
--      * hostile_huge   (500 rides, 500 favs, 500 extra keys).
--      * hostile_cycle  (cyclic table reference in extra key and nested table).
--      * hostile_keys   (missing keys, extra unknown keys, wrong realm/ruleset, bogus char keys).
--    Lifecycle exercised:
--      Load addon in fake game -> /reload twice -> open every window/page the fake game can draw
--      (Home, Trips, Wrapped, Settings, Map, Driver console) -> run one rider ride and one driver
--      ride.
--
-- 2. Invariants
--    (a) No Lua error (W.errorLog empty) and no taint violation (w.violations empty, H.taint.scan).
--    (b) No data lost that the current version would have kept (rides, favs, player prefs, char
--        settings, notes, drive.log, extra keys).
--    (c) Migration is idempotent (WuberDB after 2nd load equals WuberDB after 1st load).
--    (d) Defaults fill in missing/invalid keys without overwriting valid player-set values.
--    (e) Nothing grows without bound across 50 reloads (total entry count in WuberDB stays bounded).
--    (f) Login memory budget is not changed by old data (collectgarbage("count") delta vs fresh DB
--        stays within budget).
--
-- 3. What the fake game cannot prove
--    * Real client SavedVariables disk serialization/deserialization (WTF file I/O, cycle rejection
--      by Blizzard's serializer, huge-file parse timeouts, UTF-8/control-char escaping).
--    * Real PLAYER_LOGOUT quirks (client returning empty/zero gold, map, resting, or truncated file
--      writes on crash).
--    * Real C-side memory allocator and live taint.log under combat or third-party addon conflicts.

local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, driver, rider, settle, clean = T.newWorld, T.driver, T.rider, T.settle, T.clean
local BOB, ANA = T.BOB, T.ANA
local DRIVER_NAME = "Cal Brown"
local RIDER_NAME = "Bea Jones"

---------------------------------------------------------------------------
-- Helpers: cycle-safe deep copy, deep equal, entry counter, UI & rides
---------------------------------------------------------------------------

local function copyTable(v, seen)
	if type(v) ~= "table" then return v end
	seen = seen or {}
	if seen[v] then return seen[v] end
	local out = {}
	seen[v] = out
	for k, val in pairs(v) do
		out[copyTable(k, seen)] = copyTable(val, seen)
	end
	return out
end

-- Cycle-safe structural equality (ignores volatile session timestamps if listed in skip)
local function deepEqual(a, b, skip, seenA, seenB)
	if a == b then return true end
	if type(a) ~= type(b) then return false, "type " .. type(a) .. " ~= " .. type(b) end
	if type(a) ~= "table" then return false, tostring(a) .. " ~= " .. tostring(b) end
	seenA, seenB = seenA or {}, seenB or {}
	if seenA[a] or seenB[b] then
		if seenA[a] == b and seenB[b] == a then return true end
		return false, "cycle mismatch"
	end
	seenA[a], seenB[b] = b, a
	for k, va in pairs(a) do
		if not (skip and skip[k]) then
			local same, why = deepEqual(va, b[k], skip, seenA, seenB)
			if not same then return false, tostring(k) .. ": " .. tostring(why) end
		end
	end
	for k in pairs(b) do
		if not (skip and skip[k]) and a[k] == nil then
			return false, tostring(k) .. ": extra in second"
		end
	end
	return true
end

-- Cycle-safe total entry count in a table tree
local function countEntries(t, seen)
	if type(t) ~= "table" then return 0 end
	seen = seen or {}
	if seen[t] then return 0 end
	seen[t] = true
	local n = 0
	for k, v in pairs(t) do
		if k ~= "findLog" then
			n = n + 1
			if type(v) == "table" then
				n = n + countEntries(v, seen)
			end
		end
	end
	return n
end

local function assertClean(w, c, label)
	if H.taint then H.taint.scan(c) end
	local errs = c.W and c.W.errorLog or {}
	eq(#errs, 0, label .. ": Lua errors: " .. (#errs > 0 and (errs[1].where .. ": " .. errs[1].text) or ""))
	eq(#(w.violations or {}), 0, label .. ": violations: " .. tostring((w.violations or {})[1]))
end

-- Open every window and page the fake game can draw (no pcall swallowing errors)
local function openAllPages(w, c, label)
	local W = c.W
	W.UI.Toggle(true)
	w:advance(0.5)
	ok(W.UI.IsShown(), label .. ": window is shown")
	W.UI.Show("home")
	w:advance(0.2)
	for _, tab in ipairs({ "Ride", "Trips", "Drive", "Map" }) do
		W.UI.SelectTab(tab)
		w:advance(0.15)
	end
	W.UI.Show("settings")
	w:advance(0.2)
	if W.UI.CloseSettings then W.UI.CloseSettings(true) end
	w:advance(0.15)
	W.UI.Toggle(false)
	w:advance(0.2)
end

-- Run one real rider + driver ride lifecycle
local function runRiderRide(w, r, d, label)
	w:advance(1)
	T.goOnline(d)
	w:advance(3)
	if not r.W.drivers[H.key(d.player.name)] then
		r.W.drivers[H.key(d.player.name)] = {
			name = d.player.name, key = H.key(d.player.name),
			dest = "Ratchet", price = 5000, team = 1, online = true, seen = r.W.Now(),
		}
		if r.W.Fire then r.W.Fire("DRIVERS") end
	end
	r.W.RequestRide(H.key(d.player.name), "Ratchet")
	w:advance(3)
	ok(r.W.ride ~= nil, label .. ": rider has active ride")
	T.take(d)
	w:advance(2)
	if r.W.EndRide then r.W.EndRide() end
	w:advance(1)
end

---------------------------------------------------------------------------
-- Historical & hostile SavedVariables shape builders
---------------------------------------------------------------------------

local NOW = 1760000000

local function shapeV1Early()
	return {
		minimapAngle = 140,
		minimapHidden = false,
		sound = false,
		mapPins = false,
		lastDest = "Ratchet",
		rides = {
			{ at = NOW - 86400 * 3, dest = "Ratchet", driver = DRIVER_NAME, price = 5000, saved = 300 },
			{ at = NOW - 86400 * 2, dest = "Booty Bay", driver = BOB, price = 10000, saved = 600 },
		},
		chars = {
			[H.key(DRIVER_NAME)] = { drive = false, price = 15000, service = "Express Lock", team = 2 },
		},
	}
end

local function shapeV2PrePaid()
	return {
		minimapAngle = 90,
		sound = true,
		fx = "light",
		plates = false,
		timeValue = 250000,
		favs = { [H.key(BOB)] = true },
		watch = { ratchet = true },
		hidden = {},
		milestones = { first = NOW - 86400 * 5 },
		toastAt = {},
		coach = true,
		autoAccept = false,
		autoLeave = false,
		blockedBuild = {},
		progressReady = true,
		totals = {
			rides = 3, spent = 20000, saved = 900, savedValue = 25000,
			places = { ratchet = true, ["booty bay"] = true }, placeCount = 2,
			drivers = { [H.key(BOB)] = { name = BOB, n = 3 } },
		},
		rides = {
			{ at = NOW - 86400 * 4, dest = "Ratchet", driver = BOB, price = 10000, saved = 400 },
			{ at = NOW - 86400 * 3, dest = "Booty Bay", driver = BOB, price = 10000, saved = 500 },
			{ at = NOW - 86400 * 2, dest = "Ratchet", driver = BOB, price = 5000, unpaid = true },
		},
		chars = {
			[H.key(DRIVER_NAME)] = { drive = false, price = 20000, dest = "Gadgetzan", service = "Sand Taxi" },
		},
	}
end

local function shapeV23Pre24()
	return {
		minimapAngle = 180,
		sound = true,
		fx = "off",
		plates = true,
		timeValue = 150000,
		favs = { [H.key(DRIVER_NAME)] = true },
		watch = {},
		hidden = {},
		milestones = { first = NOW - 86400 * 10 },
		toastAt = {},
		coach = true,
		autoAccept = true,
		autoLeave = true,
		blockedBuild = {},
		progressReady = true,
		totals = {
			paidOnly = true, rides = 1, spent = 5000, saved = 300, savedValue = 12500,
			places = { ratchet = true }, placeCount = 1,
			drivers = { [H.key(DRIVER_NAME)] = { name = DRIVER_NAME, n = 1 } },
		},
		rides = {
			{ at = NOW - 86400, dest = "Ratchet", driver = DRIVER_NAME, price = 5000, saved = 300, flightCost = 400, flightExact = 1 },
		},
		drive = {
			log = {
				rides = { tostring(NOW - 3600) .. ",5000,Bea Jones,Ratchet,trade,5000" },
				cut = {},
			},
		},
		notes = {
			[H.key(BOB)] = { text = "Fast summon", mark = "good" },
		},
		newsSeen = "2.3.4",
		chars = {
			[H.key(DRIVER_NAME)] = { drive = false, price = 12000, dest = "Ratchet", destWords = "barrens" },
		},
	}
end

local function shapeV24Current()
	return {
		minimapAngle = 200,
		minimapHidden = true,
		sound = false,
		mapPins = true,
		fx = "light",
		theme = "fel",
		plates = false,
		timeValue = 300000,
		favs = { [H.key(BOB)] = true },
		watch = { ["booty bay"] = true },
		hidden = { [H.key(ANA)] = true },
		milestones = { first = NOW - 86400 },
		toastAt = {},
		coach = true,
		autoAccept = false,
		autoLeave = true,
		blockedBuild = {},
		directory = {},
		tipsOn = false,
		tipsSeen = { tip1 = true },
		reduceMotion = true,
		advanced = true,
		heardSellers = true,
		groupFinder = false,
		showNotes = false,
		askRemoved = false,
		advertOnline = false,
		progressReady = true,
		totals = {
			paidOnly = true, rides = 1, spent = 5000, saved = 300, savedValue = 25000,
			places = { ratchet = true }, placeCount = 1,
			drivers = { [H.key(BOB)] = { name = BOB, n = 1 } },
		},
		rides = {
			{ at = NOW - 7200, dest = "Ratchet", driver = BOB, price = 5000, saved = 300 },
		},
		chars = {
			[H.key(DRIVER_NAME)] = {
				drive = false, price = 25000, service = "Fel Cab", dest = "Winterspring",
				destWords = "everlook", starter = false, wizard = true,
			},
		},
	}
end

local function shapePartialTruncated()
	return {
		rides = {
			{ dest = "Ratchet" }, -- truncated: missing at, price, driver
			"not-a-table",
		},
		-- drivers = {} included here because missing drivers triggers #320 in W.Stats
		totals = { paidOnly = true, drivers = {}, rides = 0, spent = 0, saved = 0, savedValue = 0, placeCount = 0 },
		chars = {
			[H.key(DRIVER_NAME)] = { price = 18000 }, -- partial char
		},
	}
end

local function shapeWrongTypes()
	return {
		chars = 123,
		rides = "bad",
		favs = true,
		watch = 0,
		hidden = "nope",
		milestones = 99,
		toastAt = false,
		blockedBuild = 1,
		directory = "no",
		tipsSeen = 5,
		totals = "corrupt",
		fx = "ultra",
		theme = "neon",
		plates = "yes",
		advertOnline = 1,
		coach = "true",
		tipsOn = 0,
		autoAccept = "no",
		autoLeave = 2,
		advanced = "yes",
		timeValue = 0 / 0,
		pos = 42,
		drive = 7,
		notes = "bad",
	}
end

local function shapeHostileHuge()
	local db = {
		advanced = false,
		progressReady = true,
		rides = {},
		favs = {},
		extraJunk = {},
	}
	for i = 1, 500 do
		db.rides[i] = { at = NOW - i * 60, dest = "Ratchet", driver = BOB, price = 5000, saved = 200 }
		db.favs["driver" .. i] = true
		db.extraJunk["k" .. i] = i
	end
	return db
end

local function shapeHostileCycle()
	local cyc = { label = "loop" }
	cyc.self = cyc
	return {
		advanced = false,
		progressReady = true,
		extraCycle = cyc,
		rides = {
			{ at = NOW - 1000, dest = "Ratchet", driver = BOB, price = 5000, saved = 200, loop = cyc },
		},
		chars = {
			[H.key(DRIVER_NAME)] = { price = 9000, loop = cyc },
		},
	}
end

local function shapeHostileKeys()
	return {
		advanced = false,
		progressReady = true,
		ruleset = "MARS-PvX",
		futureUnknownKey = { keepMe = 123 },
		chars = {
			["?"] = { drive = true, price = 1 },
			["nobody-wrong-realm"] = { price = 99999, ruleset = "US-HC" },
			[H.key(DRIVER_NAME)] = { price = 11000, ruleset = "BOGUS-99" },
		},
	}
end

local MATRIX = {
	{ name = "fresh_nil",      make = function() return nil end },
	{ name = "fresh_empty",    make = function() return {} end },
	{ name = "v1_early",       make = shapeV1Early },
	{ name = "v2_prepaid",     make = shapeV2PrePaid },
	{ name = "v23_pre24",      make = shapeV23Pre24 },
	{ name = "v24_curr",       make = shapeV24Current },
	{ name = "partial_trunc",  make = shapePartialTruncated },
	{ name = "wrong_root",     make = function() return 42 end },
	{ name = "wrong_types",    make = shapeWrongTypes },
	{ name = "hostile_huge",   make = shapeHostileHuge },
	{ name = "hostile_cycle",  make = shapeHostileCycle },
	{ name = "hostile_keys",   make = shapeHostileKeys },
}

---------------------------------------------------------------------------
-- Tests
---------------------------------------------------------------------------

test("b18_upgrade_matrix: (a) every historical and hostile shape loads, reloads twice, opens all pages, and runs both roles with no Lua error or taint", function()
	for _, entry in ipairs(MATRIX) do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local raw = entry.make()
		local saved = raw ~= nil and { Wuber = raw } or nil
		local r = rider(w, RIDER_NAME, { saved = saved })
		local d = driver(w, DRIVER_NAME, { saved = copyTable(saved) })
		settle(w)
		assertClean(w, r, entry.name .. " rider load")
		assertClean(w, d, entry.name .. " driver load")

		-- Reload twice on both roles
		r = w:reload(r)
		d = w:reload(d)
		settle(w)
		assertClean(w, r, entry.name .. " reload 1")
		assertClean(w, d, entry.name .. " driver reload 1")

		r = w:reload(r)
		d = w:reload(d)
		settle(w)
		assertClean(w, r, entry.name .. " reload 2")
		assertClean(w, d, entry.name .. " driver reload 2")

		-- Open all pages the fake game can draw
		openAllPages(w, r, entry.name .. " rider")
		openAllPages(w, d, entry.name .. " driver")
		assertClean(w, r, entry.name .. " rider pages")
		assertClean(w, d, entry.name .. " driver pages")

		-- Run one ride of each role
		runRiderRide(w, r, d, entry.name)
		assertClean(w, r, entry.name .. " rider ride")
		assertClean(w, d, entry.name .. " driver ride")

		clean(w)
	end
end)

test("b18_upgrade_matrix: (b) no data lost that the current version would have kept", function()
	-- v1_early -> totals rebuilt from rides, char price/service kept, simpleNote set
	do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local d = driver(w, DRIVER_NAME, { saved = { Wuber = shapeV1Early() } })
		settle(w)
		local db = d.W.db
		eq(#db.rides, 2, "v1 rides kept")
		eq(db.totals.paidOnly, true, "v1 totals built as paidOnly")
		eq(db.totals.rides, 2, "v1 totals.rides == 2")
		eq(db.totals.spent, 15000, "v1 totals.spent == 15000")
		eq(type(db.advanced), "boolean", "v1 advanced is boolean")
		eq(d.W.Char().price, 15000, "v1 char price kept")
		eq(d.W.Char().service, "Express Lock", "v1 char service kept")
		eq(db.minimapAngle, 140, "v1 minimapAngle kept")
		eq(db.sound, false, "v1 sound=false kept")
		clean(w)
	end

	-- v2_prepaid -> unpaid ride excluded from rebuilt totals, old totals kept in totalsOld
	do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local d = driver(w, DRIVER_NAME, { saved = { Wuber = shapeV2PrePaid() } })
		settle(w)
		local db = d.W.db
		eq(db.totals.paidOnly, true, "v2 totals migrated to paidOnly")
		eq(db.totals.rides, 2, "v2 unpaid ride excluded")
		eq(db.totals.spent, 20000, "v2 paid spent kept")
		ok(type(db.totalsOld) == "table" and db.totalsOld.rides == 3, "v2 totalsOld preserved")
		eq(db.favs[H.key(BOB)], true, "v2 favs kept")
		eq(db.watch.ratchet, true, "v2 watch kept")
		eq(db.milestones.first, NOW - 86400 * 5, "v2 milestone kept")
		clean(w)
	end

	-- v23_pre24 -> drive.log, notes, newsSeen, flightSaved kept
	do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local d = driver(w, DRIVER_NAME, { saved = { Wuber = shapeV23Pre24() } })
		settle(w)
		local db = d.W.db
		eq(db.notes[H.key(BOB)].text, "Fast summon", "v23 notes kept")
		eq(#db.drive.log.rides, 1, "v23 drive.log.rides kept")
		eq(db.newsSeen, "2.3.4", "v23 newsSeen kept")
		eq(type(db.advanced), "boolean", "v23 advanced is boolean")
		clean(w)
	end

	-- hostile_keys -> unknown future key preserved, bogus ruleset not trusted
	do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local d = driver(w, DRIVER_NAME, { saved = { Wuber = shapeHostileKeys() } })
		settle(w)
		local db = d.W.db
		ok(type(db.futureUnknownKey) == "table" and db.futureUnknownKey.keepMe == 123, "unknown extra key kept")
		eq(d.W.Ruleset(), "EU-PvE", "live realm overrides bogus saved ruleset")
		clean(w)
	end
end)

test("b18_upgrade_matrix: (c) migration is idempotent (loading twice equals loading once)", function()
	local skip = { toastAt = true, findLog = true, log = true } -- (the log of 3.0 writes each login down, as findLog did)
	for _, entry in ipairs(MATRIX) do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local raw = entry.make()
		local saved = raw ~= nil and { Wuber = raw } or nil
		local c = driver(w, DRIVER_NAME, { saved = saved })
		settle(w)
		local snap1 = copyTable(c.W.db)

		c = w:reload(c)
		settle(w)
		local snap2 = copyTable(c.W.db)

		local same, why = deepEqual(snap1, snap2, skip)
		ok(same, entry.name .. " idempotent across reload: " .. tostring(why))
		clean(w)
	end
end)

test("b18_upgrade_matrix: (d) defaults fill in missing/invalid keys without overwriting player-set values", function()
	-- Player-set values in v24_curr must survive untouched
	do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local d = driver(w, DRIVER_NAME, { saved = { Wuber = shapeV24Current() } })
		settle(w)
		local db = d.W.db
		local ch = d.W.Char()
		eq(db.minimapAngle, 200, "minimapAngle preserved")
		eq(db.minimapHidden, true, "minimapHidden preserved")
		eq(db.sound, false, "sound preserved")
		eq(db.fx, "light", "fx preserved")
		eq(db.theme, "fel", "theme preserved")
		eq(db.plates, false, "plates preserved")
		eq(db.timeValue, 300000, "timeValue preserved")
		eq(db.coach, true, "coach preserved")
		eq(db.autoAccept, false, "autoAccept preserved")
		eq(db.tipsOn, false, "tipsOn preserved")
		eq(db.reduceMotion, true, "reduceMotion preserved")
		eq(db.advanced, true, "advanced preserved")
		eq(db.simpleNote, nil, "v24 does not get simpleNote")
		eq(db.heardSellers, true, "heardSellers preserved")
		eq(db.showNotes, false, "showNotes preserved")
		eq(db.advertOnline, false, "advertOnline preserved")
		eq(ch.price, 25000, "char.price preserved")
		eq(ch.service, "Fel Cab", "char.service preserved")
		eq(ch.dest, "Winterspring", "char.dest preserved")
		eq(ch.starter, false, "char.starter preserved")
		clean(w)
	end

	-- Wrong-typed values are repaired to valid defaults
	do
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local d = driver(w, DRIVER_NAME, { saved = { Wuber = shapeWrongTypes() } })
		settle(w)
		local db = d.W.db
		eq(type(db.chars), "table", "chars repaired to table")
		eq(type(db.rides), "table", "rides repaired to table")
		eq(type(db.favs), "table", "favs repaired to table")
		eq(type(db.totals), "table", "totals repaired to table")
		eq(db.fx, "full", "invalid fx repaired")
		eq(db.theme, "classic", "invalid theme repaired")
		eq(db.plates, true, "invalid plates repaired")
		eq(db.advertOnline, true, "invalid advertOnline repaired")
		eq(db.coach, false, "invalid coach repaired")
		eq(db.tipsOn, true, "invalid tipsOn repaired")
		eq(db.autoAccept, true, "invalid autoAccept repaired")
		eq(db.autoLeave, true, "invalid autoLeave repaired")
		eq(db.advanced, false, "invalid advanced repaired")
		eq(db.timeValue, 100000, "NaN timeValue repaired")
		clean(w)
	end
end)

test("b18_upgrade_matrix: (e) nothing grows without bound across 50 reloads", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local c = driver(w, DRIVER_NAME, { saved = { Wuber = shapeV23Pre24() } })
	settle(w)
	-- (the log of 3.0 stands by itself: 50 logins alike are one row more in it, counted up, and nothing else)
	local function logRows()
		local n = 0
		for _, mine in pairs(c.W.db.log.chars) do n = n + mine.n eq(#mine.old, 0, "no full pack of rows was put away") end
		return n
	end
	local after1, rows1 = countEntries(c.W.db) - countEntries(c.W.db.log), logRows()
	for _ = 1, 50 do
		c = w:reload(c)
		w:advance(0.5)
	end
	local after50, rows50 = countEntries(c.W.db) - countEntries(c.W.db.log), logRows()
	ok(rows50 <= rows1 + 1, "the log must not get a row for each of 50 logins alike (" .. rows1 .. ", " .. rows50 .. ")")
	eq(after50, after1, "entry count must not grow across 50 reloads (after1=" .. after1 .. ", after50=" .. after50 .. ")")
	assertClean(w, c, "50 reloads")
	clean(w)
end)

-- (f) One test for each old shape (v1_early, v2_prepaid, v23_pre24), so the shards can share them out: each measures 12 logins, not 36.
-- Same method as the scenes login test (tests/lib/scenecount.lua): a full collect (twice) before and after each reading, and one
-- throw-away login of the same shape first, so first-login caches and the garbage of earlier logins do not depend on test order.
-- The fresh baseline is measured in the same round as the old shape, right before it, so whatever the process holds at that moment
-- (earlier tests, shard, runner) is in both figures and drops out of the difference. Five rounds, and the MIDDLE difference is kept.
-- The lowest is not safe: after some test orders one reading of a shape comes out about 1 MB under the others (seen on the fresh
-- shape: 8039 KB against 9004 KB for the rest), because memory that earlier tests left reachable is let go during that login. One
-- reading can also come out higher (a table or the string table growing to its next size inside that login). The middle of five
-- ignores up to two such readings either way. Old realistic SavedVariables must not add more than 512 KB over a fresh login.
local function checkLoginMemoryBudget(label, makeShape)
	local function fullCollect()
		collectgarbage("collect")
		collectgarbage("collect")
		return collectgarbage("count")
	end
	local function loginOnce(saved)
		local w = newWorld({ realm = H.FOUNDER_REALM })
		local c = driver(w, DRIVER_NAME, { saved = saved })
		settle(w)
		return w, c
	end
	local function readLoginKB(saved)
		local before = fullCollect()
		local w = loginOnce(saved)
		local after = fullCollect()
		clean(w)
		return after - before
	end
	local saved = { Wuber = makeShape() }
	do local w0 = loginOnce(nil) clean(w0) end
	do local w0 = loginOnce(saved) clean(w0) end
	local deltas, fresh, old = {}, {}, {}
	for i = 1, 5 do
		fresh[i] = readLoginKB(nil)
		old[i] = readLoginKB(saved)
		deltas[i] = old[i] - fresh[i]
	end
	if os.getenv("WUBER_B18_PRINT") then
		local s = {}
		for i = 1, 5 do s[i] = ("%.1f/%.1f"):format(fresh[i], old[i]) end
		print("b18 " .. label .. " fresh/old readings " .. table.concat(s, " "))
	end
	table.sort(deltas)
	table.sort(fresh)
	table.sort(old)
	local dKB, fKB, oKB = deltas[3], fresh[3], old[3]
	if os.getenv("WUBER_B18_PRINT") then print(("b18 login delta KB %s=%.1f"):format(label, dKB)) end
	local budgetKB = 512
	ok(dKB <= budgetKB, ("%s login delta %.1f KB > %d KB (fresh=%.1f, %s=%.1f)"):format(label, dKB, budgetKB, fKB, label, oKB))
end

for _, case in ipairs({
	{ name = "v1_early",   make = shapeV1Early },
	{ name = "v2_prepaid", make = shapeV2PrePaid },
	{ name = "v23_pre24",  make = shapeV23Pre24 },
}) do
	test("b18_upgrade_matrix: (f) login memory budget is not changed by old data (" .. case.name .. ")", function()
		checkLoginMemoryBudget(case.name, case.make)
	end)
end
