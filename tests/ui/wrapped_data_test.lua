-- Tests of UI.Wrapped.Data. Loaded by tests/run.lua with its helper table T.
-- Year-in-review numbers, card building, privacy, window boundaries, and malformed input handling.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, min, sec)
	return os.time({ year = y, month = m, day = d, hour = h or 12, min = min or 0, sec = sec or 0 })
end

local function findCard(cards, id)
	for i = 1, #cards do
		if cards[i].id == id then return cards[i] end
	end
	return nil
end

local function hasRole(cards, role)
	for i = 1, #cards do
		if cards[i].role == role then return true end
	end
	return false
end

local function newDataEnv()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local Mod = W.Mod("UI.Wrapped.Data")
	return W, w, r, Mod
end

test("Wrapped Data: contract and empty W.db", function()
	local W, w, r, Mod = T.contract("UI.Wrapped.Data", "tests/ui/wrapped_data_test.lua", {
		["Mod.Build"] = "function",
		["Mod.IsWindow"] = "function",
		["Mod.FunTitle"] = "function",
		["Mod.FormatDuration"] = "function",
		["Mod.YEAR"] = "number",
	})
	ok(Mod, "W.Mod(\"UI.Wrapped.Data\")")
	eq(Mod.YEAR, 2026, "default year is 2026")

	W.db = {}
	local data = Mod.Build(2026)
	eq(data.empty, true, "empty data flagged")
	eq(data.hasRider, false, "no rider activity")
	eq(data.hasDriver, false, "no driver activity")
	eq(data.hasEats, false, "no eats activity")
	eq(#data.cards, 1, "one empty card")
	eq(data.cards[1].role, "empty", "first card role is empty")
	eq(data.cards[1].id, "empty", "first card id is empty")

	T.clean(w)
end)

test("Wrapped Data: tiny data (1 paid 2026 ride)", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		rides = {
			{ at = at(2026, 6, 15, 14), dest = "Undercity", driver = "Alice", price = 5000, saved = 300 },
		},
	}
	local data = Mod.Build(2026)
	eq(data.empty, false, "not empty")
	eq(data.hasRider, true, "hasRider true")
	eq(data.hasDriver, false, "hasDriver false")
	eq(data.hasEats, false, "hasEats false")
	eq(data.rider.rides2026, 1, "one 2026 ride")
	eq(data.rider.spent2026, 5000, "spent 50s")
	eq(data.rider.saved2026, 300, "saved 300s")
	eq(data.rider.places2026, 1, "one place")
	eq(data.rider.capped, false, "not capped")
	eq(hasRole(data.cards, "rider"), true, "has rider cards")
	eq(hasRole(data.cards, "driver"), false, "no driver cards")
	eq(hasRole(data.cards, "eats"), false, "no eats card")

	-- Unpaid ride should be ignored
	W.db.rides = {
		{ at = at(2026, 6, 15, 14), dest = "Undercity", driver = "Alice", price = 5000, unpaid = true },
	}
	local unpaidData = Mod.Build(2026)
	eq(unpaidData.empty, true, "unpaid-only ride counts as empty")
	eq(unpaidData.rider.rides2026, 0, "unpaid ride excluded")

	T.clean(w)
end)

test("Wrapped Data: huge data (100 rides, 10000 drive log lines, 999999g)", function()
	local W, w, r, Mod = newDataEnv()
	local rides = {}
	local baseTs = at(2026, 1, 10, 12)
	for i = 1, 100 do
		rides[i] = {
			at = baseTs + (i - 1) * 3600,
			dest = (i % 2 == 0) and "Orgrimmar" or "Undercity",
			driver = "Driver" .. (i % 5),
			price = 10000,
			saved = 600,
		}
	end

	local driveLines = {}
	local bigCopper = 999999 * 10000 -- 999,999g in copper on first ride
	local dBaseTs = at(2026, 3, 1, 18)
	for i = 1, 10000 do
		local c = (i == 1) and bigCopper or 5000
		driveLines[i] = (dBaseTs + i * 60) .. "," .. c .. ",Rider" .. (i % 20) .. ",Gadgetzan,t,5000"
	end

	W.db = {
		rides = rides,
		drive = {
			log = {
				rides = driveLines,
			},
		},
	}

	local data = Mod.Build(2026)
	eq(data.empty, false, "not empty")
	eq(data.hasRider, true, "has rider")
	eq(data.hasDriver, true, "has driver")
	eq(data.rider.rides2026, 100, "100 rides counted")
	eq(data.rider.capped, true, "capped flag set when 100 rides start in 2026")
	eq(data.rider.spent2026, 1000000, "total spent 100g")
	eq(data.rider.saved2026, 60000, "total saved 60000s")
	eq(data.driver.summons, 10000, "10000 summons counted")
	eq(data.driver.uniqueRiders, 20, "20 unique riders")
	eq(data.driver.gold, bigCopper + 9999 * 5000, "huge gold summed accurately")
	eq(data.driver.tips, bigCopper - 5000, "huge tip summed accurately")
	eq(data.funTitle, "Gold Rain Maker", "fun title for >= 50g driver earnings")

	local intro = findCard(data.cards, "intro")
	ok(intro and intro.detail ~= "", "intro notes capped trip log")

	T.clean(w)
end)

test("Wrapped Data: rider-only with baller, streaks, busiest day, medals, clicks", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		rides = {
			-- Day 1 (3 rides -> busiest day)
			{ at = at(2026, 5, 1, 9), dest = "Undercity", driver = "D1", price = 5000, saved = 300, baller = true },
			{ at = at(2026, 5, 1, 12), dest = "Undercity", driver = "D1", price = 5000, saved = 300 },
			{ at = at(2026, 5, 1, 15), dest = "Ratchet", driver = "D2", price = 6000, saved = 400 },
			-- Consecutive days 2, 3, 4 -> 4-day streak
			{ at = at(2026, 5, 2, 10), dest = "Gadgetzan", driver = "D1", price = 5000, saved = 250, baller = true },
			{ at = at(2026, 5, 3, 10), dest = "Orgrimmar", driver = "D3", price = 4000, saved = 200 },
			{ at = at(2026, 5, 4, 10), dest = "Moonglade", driver = "D2", price = 7000, saved = 500 },
			-- Outside 2026 (ignored)
			{ at = at(2025, 12, 31, 23), dest = "Booty Bay", driver = "D9", price = 99999, saved = 9999 },
		},
		milestones = {
			first_ride = at(2026, 5, 1, 9),
			five_rides = at(2026, 5, 3, 10),
			old_medal = at(2025, 8, 1, 10),
		},
		clicker = { all = 42 },
	}

	local data = Mod.Build(2026)
	eq(data.hasRider, true, "hasRider")
	eq(data.hasDriver, false, "no driver")
	eq(data.hasEats, false, "no eats")
	eq(hasRole(data.cards, "driver"), false, "no driver cards")
	ok(#data.cards >= 8, "at least 8 cards for full rider profile")

	eq(data.rider.rides2026, 6, "6 rides in 2026")
	eq(data.rider.spent2026, 32000, "spent total")
	eq(data.rider.saved2026, 1950, "saved total")
	eq(data.rider.places2026, 5, "5 unique places")
	eq(data.rider.topPlace, "Undercity", "top place")
	eq(data.rider.topPlaceCount, 2, "top place count")
	eq(data.rider.topDriverCount, 3, "top driver count")
	eq(data.rider.busiestDayCount, 3, "busiest day count")
	ok(data.rider.busiestDayLabel ~= nil, "busiest day label present")
	eq(data.rider.bestStreak, 4, "4-day streak")
	eq(data.rider.ballerRides, 2, "2 baller rides")
	eq(data.rider.medals2026, 2, "2 medals in 2026")
	eq(data.rider.medalsTotal, 3, "3 total medals")
	eq(data.rider.clicks, 42, "42 portal clicks")
	eq(data.funTitle, "Gold Shades Legend", "baller fun title")

	ok(findCard(data.cards, "rider_baller") ~= nil, "rider_baller card present")
	ok(findCard(data.cards, "rider_medals") ~= nil, "rider_medals card present")
	ok(findCard(data.cards, "share") ~= nil, "share card present")

	T.clean(w)
end)

test("Wrapped Data: driver-only stats (tips, unique riders, top dest, hour, helpers, rank)", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		drive = {
			log = {
				rides = {
					-- Hour 20 has 2 rides totaling 18000c
					at(2026, 10, 5, 20) .. ",10000,Dan,Undercity,t,5000",   -- tip 5000
					at(2026, 10, 6, 20) .. ",8000,Eve,Undercity,t,5000",    -- tip 3000
					-- Hour 9 has 1 ride totaling 5000c, same rider Dan
					at(2026, 10, 6, 9) .. ",5000,Dan,Ratchet,t,5000",       -- tip 0 (exact price)
					-- price == 0 -> no tip counted
					at(2026, 10, 7, 14) .. ",4000,Fay,Gadgetzan,t,0",       -- tip 0 (price 0)
					-- Outside 2026 (ignored)
					at(2025, 10, 7, 14) .. ",50000,Old,Undercity,t,5000",
				},
				cut = {
					{ at = at(2026, 10, 6, 21), clicks = { Farra = 4, Hayley = 2, Zero = 0 } },
					{ at = at(2026, 10, 7, 21), clicks = { farra = 1, Sam = 3 } },
					{ at = at(2025, 10, 7, 21), clicks = { OldHelper = 5 } },
				},
			},
		},
	}

	local data = Mod.Build(2026)
	eq(data.hasRider, false, "no rider")
	eq(data.hasDriver, true, "has driver")
	eq(hasRole(data.cards, "rider"), false, "no rider cards")
	eq(hasRole(data.cards, "driver"), true, "has driver cards")

	local d = data.driver
	eq(d.summons, 4, "4 summons in 2026")
	eq(d.gold, 27000, "gold total")
	eq(d.tips, 8000, "tips counted only when price > 0 and copper > price")
	eq(d.uniqueRiders, 3, "3 unique riders (Dan, Eve, Fay)")
	eq(d.topDest, "Undercity", "top destination")
	eq(d.topDestCount, 2, "top destination count")
	eq(d.busiestHour, 20, "busiest hour by gold")
	eq(d.busiestHourGold, 18000, "busiest hour gold")
	eq(d.busiestDayCount, 2, "busiest day count")
	eq(d.bestStreak, 3, "3-day driver streak (Oct 5,6,7)")
	eq(d.helpers, 3, "3 unique helpers with clicks > 0 (Farra, Hayley, Sam)")
	ok(type(d.rankRung) == "number" and d.rankRung >= 1, "rankRung populated")
	ok(type(d.rankLabel) == "string" and d.rankLabel ~= "", "rankLabel populated")

	ok(findCard(data.cards, "driver_summons") ~= nil, "driver_summons card present")
	ok(findCard(data.cards, "driver_gold") ~= nil, "driver_gold card present")
	ok(findCard(data.cards, "driver_peak") ~= nil, "driver_peak card present")

	T.clean(w)
end)

test("Wrapped Data: both roles plus Mage Eats", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		rides = {
			{ at = at(2026, 4, 10, 12), dest = "Undercity", driver = "WarlockA", price = 5000, saved = 300, baller = true },
		},
		milestones = {
			m1 = at(2026, 4, 10, 12),
		},
		drive = {
			log = {
				rides = {
					at(2026, 4, 11, 18) .. ",7000,CustomerA,Ratchet,t,5000",
				},
			},
		},
		chars = {
			["Mage-Realm"] = { eatsTitle = { n = 12 } },
		},
	}

	local data = Mod.Build(2026)
	eq(data.hasRider, true, "hasRider")
	eq(data.hasDriver, true, "hasDriver")
	eq(data.hasEats, true, "hasEats")
	eq(data.eats.eatsDeliveries, 12, "12 eats deliveries")
	ok(#data.cards >= 10 and #data.cards <= 12, "10-12 cards for both roles + eats")

	local eatsCard = findCard(data.cards, "eats")
	ok(eatsCard ~= nil, "eats card present")
	eq(eatsCard.heroNum, 12, "eats heroNum")

	local shareCard = findCard(data.cards, "share")
	ok(shareCard ~= nil, "share card present")

	T.clean(w)
end)

test("Wrapped Data: privacy - no driver or rider names in returned cards or funTitle", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		rides = {
			{ at = at(2026, 7, 1, 12), dest = "Undercity", driver = "SecretDriverName", driverKey = "secretdrivername", price = 5000, saved = 300 },
			{ at = at(2026, 7, 2, 12), dest = "Undercity", driver = "SecretDriverName", driverKey = "secretdrivername", price = 5000, saved = 300 },
		},
		drive = {
			log = {
				rides = {
					at(2026, 7, 3, 19) .. ",9000,SecretRiderName,Ratchet,t,5000",
				},
				cut = {
					{ at = at(2026, 7, 3, 20), clicks = { SecretRiderName = 5 } },
				},
			},
		},
	}

	local data = Mod.Build(2026)
	local forbidden = { "SecretDriverName", "SecretRiderName", "secretdrivername", "secretridername" }
	local fields = { "title", "kicker", "heroText", "sub", "detail" }

	for _, bad in ipairs(forbidden) do
		eq(tostring(data.funTitle or ""):find(bad, 1, true), nil, "funTitle must not contain " .. bad)
		for i = 1, #data.cards do
			local c = data.cards[i]
			for _, f in ipairs(fields) do
				local val = tostring(c[f] or "")
				eq(val:find(bad, 1, true), nil, c.id .. "." .. f .. " must not contain " .. bad)
			end
		end
	end

	T.clean(w)
end)

test("Wrapped Data: IsWindow boundaries", function()
	local W, w, r, Mod = newDataEnv()
	eq(Mod.IsWindow(at(2026, 12, 19, 23, 59, 59)), false, "2026-12-19 23:59:59 is before window")
	eq(Mod.IsWindow(at(2026, 12, 20, 0, 0, 0)), true, "2026-12-20 00:00:00 starts window")
	eq(Mod.IsWindow(at(2027, 1, 15, 23, 59, 59)), true, "2027-01-15 23:59:59 ends window")
	eq(Mod.IsWindow(at(2027, 1, 16, 0, 0, 0)), false, "2027-01-16 00:00:00 is after window")
	T.clean(w)
end)

test("Wrapped Data: malformed data degrades gracefully without errors", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		rides = "not-a-table",
		drive = {
			log = {
				rides = {
					"garbage-string",
					"",
					"abc,def,ghi",
					12345,
					true,
					at(2026, 8, 1, 12) .. ",notanumber,Bob,Ratchet,t,5000",
				},
				cut = "not-a-table",
			},
		},
		milestones = "bad",
		chars = {
			["Bad-Realm"] = { eatsTitle = "not-a-table" },
			["Neg-Realm"] = { eatsTitle = { n = -5 } },
		},
	}

	local data = Mod.Build(2026)
	eq(data.empty, true, "malformed data produces empty result")
	eq(#data.cards, 1, "one empty card")
	eq(data.cards[1].role, "empty", "empty role")

	-- Table rides with nil timestamps and non-table entries
	W.db = {
		rides = {
			"bad-row",
			{ at = nil, dest = "Undercity", price = 5000 },
			{ at = "not-a-number", dest = "Ratchet", price = 5000 },
			{ at = at(2026, 8, 2, 12), dest = nil, price = "bad", saved = nil },
			{ at = at(2026, 8, 3, 12), dest = "Ratchet", price = math.huge, saved = -math.huge },
		},
		chars = {
			["Inf-Realm"] = { eatsTitle = { n = math.huge } },
		},
	}
	local data2 = Mod.Build(2026)
	eq(data2.empty, false, "single valid timestamp ride still builds")
	eq(data2.rider.rides2026, 2, "valid 2026 rides counted")
	eq(data2.rider.spent2026, 0, "bad/inf price treated as 0")
	eq(data2.rider.saved2026, 0, "nil/inf saved treated as 0")
	eq(data2.hasEats, false, "inf eats count ignored")
	eq(Mod.FormatDuration(math.huge), "0m", "FormatDuration(inf) clamped to 0m")

	T.clean(w)
end)


test("Wrapped Data (2.8.2): the year's own streak and BALLER trips, never the lifetime ones", function()
	local W, w, r, Mod = newDataEnv()
	W.db = {
		rides = {
			{ at = at(2026, 7, 1, 12), dest = "Undercity", driver = "D1", price = 5000, saved = 300 },
			{ at = at(2026, 7, 9, 12), dest = "Ratchet", driver = "D1", price = 5000, saved = 300 },
		},
		totals = { rides = 40, streak = 9, bestStreak = 12 },
		ballerRides = 7,
	}
	local data = Mod.Build(2026)
	eq(data.rider.bestStreak, 1, "no two days in a row this year: streak 1, not the lifetime 12")
	eq(data.rider.ballerRides, 0, "no BALLER trip this year: 0, not the lifetime 7")
	eq(findCard(data.cards, "rider_baller"), nil, "no BALLER card")
	eq(data.rider.ridesLifetime, 40, "lifetime rides still shown as lifetime")
	T.clean(w)
end)

test("Wrapped Data (2.8.2): the driver title is the game's (DR.RankInfo), not one worked out from the year", function()
	local W, w, r, Mod = newDataEnv()
	W.db = { drive = { log = { rides = { at(2026, 10, 5, 20) .. ",10000,Dan,Undercity,t,5000" } } } }
	W.Drive = W.Drive or {}
	local orig = W.Drive.RankInfo
	-- stub: DR.RankInfo answers as for a driver with 300 verified summons (Drive.Rank's own tests cover the count)
	W.Drive.RankInfo = function() return { n = 300, rung = 4, title = "Chauffeur" } end
	local d = Mod.Build(2026).driver
	eq(d.rankRung, 4, "rung from RankInfo")
	eq(d.rankLabel, W.RANKS[4].label, "label of that rung")
	W.Drive.RankInfo = orig
	T.clean(w)
end)

test("Wrapped Data (2.8.2): a big history is read once and kept until it changes", function()
	local W, w, r, Mod = newDataEnv()
	local lines = {}
	for i = 1, 10000 do lines[i] = (at(2026, 3, 1, 18) + i * 60) .. ",5000,Rider" .. (i % 20) .. ",Gadgetzan,t,5000" end
	W.db = { rides = { { at = at(2026, 6, 1, 12), dest = "Undercity", driver = "D1", price = 5000 } }, drive = { log = { rides = lines } } }
	local a = Mod.Build(2026)
	local b = Mod.Build(2026)
	ok(rawequal(a, b), "second Build returns the kept result")
	W.db.rides[#W.db.rides + 1] = { at = at(2026, 6, 2, 12), dest = "Ratchet", driver = "D2", price = 5000 }
	local c = Mod.Build(2026)
	ok(not rawequal(a, c), "a new trip builds again")
	eq(c.rider.rides2026, 2, "the new trip counts")
	lines[#lines + 1] = (at(2026, 9, 1, 18)) .. ",7000,Newbie,Ratchet,t,5000"
	eq(Mod.Build(2026).driver.summons, 10001, "a new earnings line builds again")
	T.clean(w)
end)

test("Wrapped Data (2.8.2): the window follows the server's clock, not the PC's", function()
	local W, w, r, Mod = newDataEnv()
	local env = r.env
	local origSrv, origTime = env.GetServerTime, env.time
	local server = at(2026, 12, 19, 12)
	env.GetServerTime = function() return server end
	-- the PC clock says the window is open; the server says it is not yet
	env.time = function(tbl) if tbl == nil then return at(2026, 12, 25, 12) end return origTime(tbl) end
	eq(Mod.IsWindow(), false, "19 Dec on the server: not yet (PC clock ignored)")
	server = at(2026, 12, 20, 12)
	eq(Mod.IsWindow(), true, "20 Dec on the server: open")
	server = at(2027, 1, 15, 12)
	eq(Mod.IsWindow(), true, "15 Jan on the server: still open")
	server = at(2027, 1, 16, 12)
	eq(Mod.IsWindow(), false, "16 Jan on the server: over")
	env.GetServerTime, env.time = origSrv, origTime
	T.clean(w)
end)
