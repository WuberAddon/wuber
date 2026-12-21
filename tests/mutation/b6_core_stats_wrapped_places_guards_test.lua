-- Mutation run guards for Wuber/Core/Stats.lua, Wuber/Core/Wrapped.lua, Wuber/Core/Places.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W
end

-- Core.Stats

-- guards Wuber/Core/Stats.lua:41 (return -> nil: DayInfo falls back to UTC days when date() is unavailable)
test("mutation b6 core: DayInfo falls back to UTC day division when date is unavailable", function()
	local w, c, W = setupClient()
	local origDate = rawget(c.env, "date")
	c.env.date = false
	local day, hour, wday = W.DayInfo(1700000000)
	c.env.date = origDate
	eq(day, math.floor(1700000000 / 86400), "UTC day returned")
	eq(hour, nil, "hour is nil without date")
	eq(wday, nil, "wday is nil without date")
	T.clean(w)
end)

-- guards Wuber/Core/Stats.lua:52 (return -> nil: PlaceKey falls back to lower() when NormPlace is absent)
test("mutation b6 core: PlaceKey falls back to lowercase when NormPlace is absent", function()
	local w, _, W = setupClient()
	local origExact, origNorm = W.ExactPlace, W.NormPlace
	W.ExactPlace, W.NormPlace = nil, nil
	local k = W.PlaceKey("Stormwind")
	W.ExactPlace, W.NormPlace = origExact, origNorm
	eq(k, "stormwind", "fallback lowercase key")
	T.clean(w)
end)

-- guards Wuber/Core/Stats.lua:74 (drop statement: flightSaved not accumulated for exact flights)
-- guards Wuber/Core/Stats.lua:75 (swap or->and: flightRides not accumulated for exact flights)
test("mutation b6 core: AddTrip accumulates flightSaved and flightRides only for exact flightCost", function()
	local w, c, W = setupClient()
	W.InitDB()
	W.AddTrip({ dest = "Booty Bay", price = 5000, flightCost = 1200, flightExact = 1, at = c.env.time() })
	W.AddTrip({ dest = "Ratchet", price = 5000, flightCost = 800, flightExact = 0, at = c.env.time() })
	local s = W.Stats()
	eq(s.flightSaved, 1200, "exact flightCost accumulated")
	eq(s.flightRides, 1, "exact flightRides counted")
	T.clean(w)
end)

-- guards Wuber/Core/Stats.lua:192 (swap or->and: RiderLabel loses tier/rides parsing)
-- guards Wuber/Core/Stats.lua:193 (local value -> nil: RiderLabel parts table nil)
-- guards Wuber/Core/Stats.lua:195 (cmp ==->~=: RiderLabel pluralization wrong)
-- guards Wuber/Core/Stats.lua:196 (return -> nil: RiderLabel returns nil)
test("mutation b6 core: RiderLabel formats tier and singular or plural ride count", function()
	local w, _, W = setupClient()
	eq(W.RiderLabel(3, 31), "Gold rider \194\183 31 rides", "tier 3 and plural rides")
	eq(W.RiderLabel(0, 1), "1 ride", "singular ride without tier")
	eq(W.RiderLabel(0, 0), "", "empty label for zero tier and zero rides")
	eq(W.RiderLabel(4, 2), "2 rides", "out-of-range tier omitted")
	T.clean(w)
end)

-- guards Wuber/Core/Stats.lua:209 (cmp ~=->==: RankOf rejects valid numbers or accepts invalid)
-- guards Wuber/Core/Stats.lua:210 (local value -> nil: RankOf rung nil)
-- guards Wuber/Core/Stats.lua:212 (cmp >=-><: RankOf picks wrong rung)
-- guards Wuber/Core/Stats.lua:214 (local value -> nil: RankOf nxt nil)
-- guards Wuber/Core/Stats.lua:215 (return -> nil: RankOf returns nil)
test("mutation b6 core: RankOf returns rung, title and next threshold or nil on invalid input", function()
	local w, _, W = setupClient()
	eq(W.RankOf(-1), nil, "negative count rejected")
	eq(W.RankOf("10"), nil, "non-number rejected")
	eq(W.RankOf(0 / 0), nil, "NaN rejected")
	local r1, t1, n1 = W.RankOf(0)
	eq(r1, 1, "rung 1 at 0")
	eq(t1, "Learner", "Learner title")
	eq(n1, 10, "next threshold 10")
	local r2, t2, n2 = W.RankOf(10)
	eq(r2, 2, "rung 2 at 10")
	eq(t2, "Cabbie", "Cabbie title")
	eq(n2, 50, "next threshold 50")
	local r5, t5, n5 = W.RankOf(1000)
	eq(r5, 5, "rung 5 at 1000")
	eq(t5, "Has The Knowledge", "rung 5 title")
	eq(n5, 2000, "next threshold 2000")
	local r9, t9, n9 = W.RankOf(5000)
	eq(r9, 9, "rung 9 at 5000")
	eq(t9, "Knows a Shortcut", "rung 9 title (gold begins)")
	eq(n9, 10000, "next threshold 10000")
	local r16, t16, n16 = W.RankOf(99999)
	eq(r16, 16, "rung 16 at 99999")
	eq(t16, "Literally Uber", "top title")
	eq(n16, nil, "no next threshold at top rung")
	T.clean(w)
end)

-- Core.Wrapped

-- guards Wuber/Core/Wrapped.lua:79 (return -> nil: dayOf falls back to floor(at/86400) without W.DayInfo)
test("mutation b6 core: Wrapped.Month computes streak when W.DayInfo is absent", function()
	local w, c, W = setupClient()
	W.InitDB()
	local WrappedMod = W.Mod("Core.Wrapped")
	local day1 = c.env.time({ year = 2026, month = 10, day = 5, hour = 12, min = 0, sec = 0 })
	local day2 = c.env.time({ year = 2026, month = 10, day = 6, hour = 12, min = 0, sec = 0 })
	W.db.rides = {
		{ at = day1, dest = "Booty Bay", price = 5000 },
		{ at = day2, dest = "Ratchet", price = 5000 },
	}
	local origDayInfo = W.DayInfo
	W.DayInfo = nil
	local m = WrappedMod.Month(2026, 10)
	W.DayInfo = origDayInfo
	ok(m ~= nil, "month recap returned")
	eq(m.streak, 2, "2-day streak computed without W.DayInfo")
	T.clean(w)
end)

-- Core.Places

-- guards Wuber/Core/Places.lua:302 (return -> nil: DestHere returns Unknown when no location APIs answer)
-- guards Wuber/Core/Places.lua:319 (return -> nil: ZoneHere falls back to DestHere when zone text is missing)
test("mutation b6 core: DestHere returns Unknown and ZoneHere falls back to DestHere when zone text missing", function()
	local w, c, W = setupClient()
	local origSub, origReal, origZone, origBest =
		c.env.GetSubZoneText, c.env.GetRealZoneText, c.env.GetZoneText, c.env.C_Map.GetBestMapForUnit
	c.env.GetSubZoneText = function() return nil end
	c.env.GetRealZoneText = function() return nil end
	c.env.GetZoneText = function() return nil end
	c.env.C_Map.GetBestMapForUnit = function() return nil end
	local name, place = W.DestHere()
	eq(name, "Unknown", "DestHere returns Unknown")
	eq(place, nil, "DestHere returns nil place")
	eq(W.ZoneHere(), "Unknown", "ZoneHere falls back to DestHere")
	c.env.GetSubZoneText = function() return "Ratchet" end
	eq(W.ZoneHere(), "Ratchet", "ZoneHere uses DestHere subzone when zone text missing")
	c.env.GetSubZoneText, c.env.GetRealZoneText, c.env.GetZoneText, c.env.C_Map.GetBestMapForUnit =
		origSub, origReal, origZone, origBest
	T.clean(w)
end)

-- guards Wuber/Core/Places.lua:335 (cmp ==->~=: ALLOWED_OWN ignored when own=true)
test("mutation b6 core: SentenceSpam allows ALLOWED_OWN words only when own is true", function()
	local w, _, W = setupClient()
	eq(W.SentenceSpam("WTS summon to Ratchet", true), nil, "WTS allowed in own sentence")
	eq(W.SentenceSpam("WTS summon to Ratchet", false), "word", "WTS blocked when own is false")
	T.clean(w)
end)

-- guards Wuber/Core/Places.lua:363 (cmp ==->~=: .org web address allowed as place nickname)
-- guards Wuber/Core/Places.lua:364 (return -> nil: ALLOWED_PLACES nickname not stripped in sentence)
test("mutation b6 core: SentenceSpam allows org as place nickname but blocks .org web address", function()
	local w, _, W = setupClient()
	eq(W.SentenceSpam("summon to org ready", false), nil, "plain org allowed in sentence")
	eq(W.SentenceSpam("visit example.org now", false), "word", ".org still blocked as web suffix")
	T.clean(w)
end)

-- guards Wuber/Core/Places.lua:389 (return -> nil: spaced short tokens forming blocked word before long token ignored)
test("mutation b6 core: SpamReason catches spaced short-token spam followed by a normal word", function()
	local w, _, W = setupClient()
	eq(W.SpamReason("g o l d express"), "word", "spaced blocked word before normal word is caught")
	T.clean(w)
end)

-- guards Wuber/Core/Places.lua:582 (swap and->or: TravelSaved skips crossing when W.Faction is nil)
-- guards Wuber/Core/Places.lua:584 (cmp ==->~=: TravelSaved skips faction crossing)
-- guards Wuber/Core/Places.lua:589 (cmp ==->~=: TravelSaved skips reverse crossing direction)
-- guards Wuber/Core/Places.lua:593 (local value -> nil: TravelSaved crossing time nil)
-- guards Wuber/Core/Places.lua:594 (cmp <->>=: TravelSaved picks slowest crossing instead of quickest)
test("mutation b6 core: TravelSaved uses quickest faction crossing in both directions", function()
	local w, c, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	-- Orgrimmar (Kalimdor) -> Undercity (Eastern Kingdoms) uses Horde zeppelin
	local s1, how1 = W.TravelSaved("Undercity")
	ok(type(s1) == "number" and s1 >= 120, "Horde Org->UC returns travel time")
	eq(how1, "by zeppelin", "Horde Org->UC goes by zeppelin")

	-- Reverse direction: Undercity -> Orgrimmar
	w:move("Ana Smith", "Undercity")
	w:advance(1)
	local s2, how2 = W.TravelSaved("Orgrimmar")
	ok(type(s2) == "number" and s2 >= 120, "Horde UC->Org returns travel time")
	eq(how2, "by zeppelin", "Horde UC->Org goes by zeppelin")

	-- Without W.Faction, all crossings are considered and shortest is picked
	local origFaction = W.Faction
	W.Faction = nil
	local s3, how3 = W.TravelSaved("Orgrimmar")
	W.Faction = origFaction
	ok(type(s3) == "number" and s3 >= 120, "crossing works when W.Faction is nil")
	eq(how3, "by zeppelin", "quickest crossing picked when W.Faction is nil")
	T.clean(w)
end)

-- guards Wuber/Core/Places.lua:592 (swap and->or: TravelSaved matches crossing when only one continent matches)
test("mutation b6 core: TravelSaved ignores crossings with missing port coords or non-matching third continent", function()
	local w, c, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	local origPW = W.PlaceWorld
	W.PlaceWorld = function(p)
		if p and p.name == "Stormwind" then return 530, 100, 100 end
		if p and p.name == "Grom'gol" then return nil end
		return origPW(p)
	end
	local s, how = W.TravelSaved("Stormwind")
	W.PlaceWorld = origPW
	eq(s, 600, "falls back to 600s when no crossing bridges the two continents")
	eq(how, "by boat", "fallback crossing mode is by boat")
	T.clean(w)
end)
