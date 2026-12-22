-- Version 3, UI.Rider.Trips: Mod.Data for every state of the Trips page. The window is never built here. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MIA, NIA, DAY = "Mia Runner", "Nia Walker", 86400

local function has(text, part, what) ok(type(text) == "string" and text:find(part, 1, true), (what or part) .. ": " .. tostring(text)) end

-- a rider whose Trips page was never opened
local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(5)
	local W = r.W
	W.SetAdvanced(true)
	W.db.rides, W.db.milestones, W.db.rainchecks = {}, {}, nil
	W.RebuildTotals()
	return w, r, W, W.Mod("UI.Rider.Trips")
end

local function trip(r, W, daysAgo, o)
	local t = { at = r.env.GetServerTime() - daysAgo * DAY, dest = "Undercity", driver = MIA, price = 5000, saved = 600 }
	for k, v in pairs(o or {}) do t[k] = v end
	W.db.rides[#W.db.rides + 1] = t
	W.RebuildTotals()
	return t
end

local function dump(v, seen)
	if type(v) == "function" then return "function" end
	if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
	seen = seen or {}
	if seen[v] then return "again" end
	seen[v] = true
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k], seen) end
	seen[v] = nil
	return "{" .. table.concat(out, ",") .. "}"
end

local function ids(list)
	local out = {}
	for i, it in ipairs(list or {}) do out[i] = it.id end
	return table.concat(out, " ")
end
local function byId(list, id) for _, it in ipairs(list) do if it.id == id then return it end end end

test("v3 trips data: no ride yet", function()
	local w, _, W, Mod = rider()
	local d = Mod.Data()
	eq(d.title, "Trips")
	eq(d.savedText, "0m")
	eq(d.savedLine, "Your first ride starts the count")
	has(d.savedTip, "(60 min to 1h). Your time's worth is in Settings.")
	eq(d.level.name, "New rider")
	eq(d.level.medal, nil, "no medal before Bronze")
	eq(d.level.line, "3 more to Bronze")
	eq(d.level.share, 0)
	eq(#d.habits, 0, "nothing to say about habits")
	eq(d.rainchecks, nil)
	eq(d.recap, nil)
	eq(#d.medals, #W.MILESTONES, "every milestone")
	eq(d.medalsCount, "0 of " .. #W.MILESTONES)
	eq(#d.trips, 0)
	eq(d.tripsCount, nil)
	eq(d.empty, "No trips yet. Your first ride shows up here.")
	eq(W.UI.trips.body, nil, "the page itself was not needed")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 trips data: the time saved, what it is worth, and exact flight prices before it; money rounded there and only there", function()
	local w, r, W, Mod = rider()
	trip(r, W, 0, { saved = 16920, savedValue = 12345 })
	local d = Mod.Data()
	eq(d.savedText, "4h 42m")
	eq(d.savedLine, "1 ride across 1 place · worth 1g 23s of your time", "whole silver from 1g")
	has(d.savedTip, "(18 min to 5h), worth 1g 23s of your time.", "minutes to the next full hour")
	trip(r, W, 0, { dest = "Ratchet", saved = 60, savedValue = 1234567 })
	eq(Mod.Data().savedLine, "2 rides across 2 places · worth 125g of your time", "whole gold from 100g")
	trip(r, W, 0, { saved = 0, flightCost = 10745, flightExact = 1 })
	d = Mod.Data()
	eq(d.savedLine, "1g 7s saved vs flying · 3 rides across 2 places", "a flight master's own price goes first")
	has(d.savedTip, "What the flight masters would have charged for the same trips: 1g 7s 45c.", "exact in the tooltip")
	T.clean(w)
end)

test("v3 trips data: the levels, worked out from the one number of rides the page shows", function()
	local w, _, W, Mod = rider()
	local rides = 0
	W.Stats = function() return { rides = rides, saved = 0, savedValue = 0, places = 1 } end
	W.TierProgress = function() return 1, 5, 3, 10 end -- (it counted five)
	for _, case in ipairs({
		{ 0, "New rider", nil, "3 more to Bronze", 0 },
		{ 2, "New rider", nil, "1 more to Bronze", 2 / 3 },
		{ 3, "Bronze Rider", "tier_bronze", "7 more to Silver", 0 },
		{ 5, "Bronze Rider", "tier_bronze", "5 more to Silver", 2 / 7 },
		{ 10, "Silver Rider", "tier_silver", "15 more to Gold", 0 },
		{ 25, "Gold Rider", "tier_gold", "The top level. Legend.", 1 },
	}) do
		rides = case[1]
		local level = Mod.Data().level
		eq(level.name, case[2], rides .. " rides")
		eq(level.medal, case[3], rides .. " rides: the medal")
		eq(level.line, case[4])
		ok(math.abs(level.share - case[5]) < 0.001, rides .. " rides: the bar " .. level.share)
	end
	T.clean(w)
end)

test("v3 trips data: my own marks: Pioneer (a founder has none) and the Silver Badge with the time its shades have left", function()
	local w, _, W, Mod = rider()
	local kind, founder, left = nil, false, "Gold Aviator Shades: 2 days left"
	W.PioneerKind = function(key) return key == W.myKey and kind or nil end
	W.IsCreator = function() return founder end
	W.BallerShadesLine = function() return left end
	local d = Mod.Data()
	eq(d.level.pioneer, nil)
	eq(d.level.silver, false)
	kind, W.db.ballerBadge = "driver", 1
	d = Mod.Data(nil, d)
	eq(d.level.pioneer, "driver")
	eq(d.level.silver, true)
	local lines = d.level.silverTip()
	eq(lines[1], "Earned by going BALLER MODE on a ride.")
	eq(lines[2][1], left)
	left = nil
	eq(d.level.silverTip()[2], nil, "asked each time the tooltip opens")
	founder = true
	eq(Mod.Data(nil, d).level.pioneer, nil, "a founder")
	T.clean(w)
end)

test("v3 trips data: a habit shows once there is something to say", function()
	local w, _, W, Mod = rider()
	local stats = { rides = 1, saved = 0, savedValue = 0, places = 1, favouriteDriver = MIA, favouriteCount = 1, streakDays = 1, spent = 0 }
	W.Stats = function() return stats end
	eq(ids(Mod.Data().habits), "", "one ride with a driver and one day are no habit")
	stats.favouriteCount, stats.streakDays, stats.spent = 5, 4, 64000
	local d = Mod.Data()
	eq(ids(d.habits), "driver streak spent")
	eq(d.habits[1].value, "Mia")
	eq(d.habits[1].title, "Your go-to driver")
	has(d.habits[1].tip, "5 rides")
	eq(d.habits[2].value, "4 days")
	eq(d.habits[2].title, "Ride streak")
	eq(d.habits[2].tip, "4-day ride streak · ride tomorrow to keep it")
	eq(d.habits[3].value, "6g 40s")
	eq(d.habits[3].title, "Spent on summons")
	eq(d.habits[3].tip, "Spent 6g 40s on summons in all")
	stats.spent = 123450
	eq(Mod.Data(nil, d).habits[3].value, "12g 35s", "a round sum on the page")
	eq(d.habits[3].tip, "Spent 12g 34s 50c on summons in all", "to the copper in the tooltip")
	stats.streakDays = 0
	eq(ids(Mod.Data(nil, d).habits), "driver spent")
	T.clean(w)
end)

test("v3 trips data: rainchecks still good, the newest first, each with its driver, its cover and its last day", function()
	local w, r, W, Mod = rider()
	local now = r.env.time()
	W.db.rainchecks = {
		abcd0001 = { state = "active", driver = MIA, driverKey = "mia runner", cover = 5000, at = now - 20, expires = now + 3 * DAY },
		abcd0002 = { state = "active", service = "Undercity Express", cover = 7500, at = now - 10, expires = now + 5 * DAY },
		abcd0003 = { state = "active", driver = NIA, driverKey = "nia walker", cover = 9000, at = now - 5, expires = now - 1 },
		abcd0004 = { state = "used", driver = NIA, driverKey = "nia walker", cover = 9100, at = now - 5, expires = now + DAY },
	}
	local d = Mod.Data()
	eq(d.rainchecks.title, "Rainchecks (2)", "the one past its day and the used one are not counted")
	local first, second, last = d.rainchecks.tip:match("^(.-)\n(.-)\n(.-)$")
	eq(first, "Undercity Express: one summon at no charge, up to 75s, until " .. W.UI.RaincheckDate(now + 5 * DAY))
	has(second, "one summon at no charge, up to 50s, until " .. W.UI.RaincheckDate(now + 3 * DAY))
	eq(last, "Used when you book that crew again (Confirm says so).")
	eq(d.rainchecks.tipTitle, "Rainchecks", "no number in the tooltip's name")
	eq(d.rainchecks.sub, first .. "\n+1 more", "the newest one's words on the page")
	W.db.rainchecks.abcd0001 = nil
	eq(Mod.Data(nil, d).rainchecks.sub, first)
	W.db.rainchecks = nil
	eq(Mod.Data(nil, d).rainchecks, nil, "gone again")
	T.clean(w)
end)

test("v3 trips data: a milestone's tooltip: its day, no day when nobody knows it, or how to earn it", function()
	local w, r, W, Mod = rider()
	local at = r.env.time({ year = 2026, month = 12, day = 3, hour = 12 })
	W.db.milestones = { first = at, rides5 = 0 }
	local d = Mod.Data()
	eq(d.medalsCount, "2 of " .. #W.MILESTONES)
	local first, rides5, rides10 = byId(d.medals, "first"), byId(d.medals, "rides5"), byId(d.medals, "rides10")
	ok(first.earned and rides5.earned and not rides10.earned)
	eq(first.tip(), "Earned on 3 Dec. Take your first ride.")
	eq(rides5.tip(), "Earned. Take 5 rides.", "never the first of January 1970")
	eq(rides10.tip(), "How to earn: Take 10 rides.")
	eq(rides10.tile, "ms_tile_lock", "a grey tile")
	ok(first.tile ~= rides10.tile, "its family's tile: " .. tostring(first.tile))
	T.clean(w)
end)

test("v3 trips data: the trips, the newest first; an unpaid end is none; guild rides, gifts, no place, no driver", function()
	local w, r, W, Mod = rider()
	local at = r.env.time({ year = 2026, month = 11, day = 5, hour = 12 })
	trip(r, W, 0, { at = at, stars = 5 })
	trip(r, W, 0, { at = at + 1, unpaid = true, dest = "Gadgetzan" })
	trip(r, W, 0, { at = at + 2, dest = "Ratchet", driver = NIA, price = 0, guild = true, saved = 0, stars = 1 })
	trip(r, W, 0, { at = at + 3, dest = "Booty Bay", price = 0, gift = true, saved = nil })
	W.db.rides[#W.db.rides + 1] = { price = 1234567 }
	local d = Mod.Data()
	eq(#d.trips, 4)
	eq(d.tripsCount, "4 trips")
	eq(d.empty, nil)
	local odd, gift, guild, plain = d.trips[1], d.trips[2], d.trips[3], d.trips[4]
	eq(odd.title, "Somewhere")
	eq(odd.sub, "with a driver", "no date, no time saved")
	eq(odd.price, "123g 45s 67c", "exact")
	eq(odd.stars, nil, "not rated: no stars")
	eq(odd.tipTitle, "To ?")
	eq(odd.tip(), "With a driver. Not rated.")
	eq(gift.price, "Gift")
	eq(guild.price, "On the house")
	eq(guild.stars, 1)
	has(guild.tip(), "You gave 1 star.")
	ok(not guild.tip():find("Saved about", 1, true), "nothing saved, nothing said")
	eq(plain.title, "Undercity")
	eq(plain.sub, "with Mia · 5 Nov", "one short line: what it saved is in the tooltip")
	eq(plain.who, "Mia")
	eq(odd.who, nil)
	eq(plain.price, "50s")
	eq(plain.stars, 5)
	eq(plain.tipTitle, "To Undercity")
	has(plain.tip(), " on 5 Nov. Saved about 10 min of flying. You gave 5 stars.")
	T.clean(w)
end)

test("v3 trips data: the medals for the narrow page: the newest earned first, then what is still to earn", function()
	local w, r, W, Mod = rider()
	local now = r.env.time()
	W.db.milestones = { first = now - 50, rides5 = now - 10, explorer = 0, loyal = now - 10 }
	local d = Mod.Data()
	eq(d.got, 4)
	eq(#d.best, #W.MILESTONES, "every one of them once")
	eq(table.concat({ d.best[1].id, d.best[2].id, d.best[3].id, d.best[4].id }, " "), "loyal rides5 first explorer", "of one moment the later one, one without a day last")
	local seen, nth = {}, 0
	for i, it in ipairs(d.best) do
		ok(not seen[it.id], it.id .. " once")
		seen[it.id] = true
		if i > d.got then ok(not it.earned and it.nth > nth, "what is to earn keeps its order") nth = it.nth end
	end
	T.clean(w)
end)

test("v3 trips data: a month's name stands over its trips once they are of more than one", function()
	local w, r, W, Mod = rider()
	local function on(month, d) return r.env.time({ year = 2026, month = month, day = d, hour = 12 }) end
	trip(r, W, 0, { at = on(11, 3) })
	trip(r, W, 0, { at = on(11, 5) })
	local d = Mod.Data()
	eq(#d.lines, 2, "one month: no heading")
	ok(d.lines[1].first and not d.lines[2].first)
	W.db.rides = {}
	for _, at in ipairs({ on(9, 30), on(10, 1), on(10, 2), on(11, 3) }) do trip(r, W, 0, { at = at }) end
	d = Mod.Data(nil, d)
	local said = {}
	for i, it in ipairs(d.lines) do said[i] = it.head or it.sub:match("· (.+)$") .. (it.first and "*" or "") end
	eq(table.concat(said, ", "), "November, 3 Nov*, October, 2 Oct*, 1 Oct, September, 30 Sep*")
	eq(#d.trips, 4, "a heading is no trip")
	T.clean(w)
end)

test("v3 trips data: the number of rides is said once; with more rides than are kept the list says what it is", function()
	local w, r, W, Mod = rider()
	for i = 1, 100 do W.db.rides[i] = { at = r.env.GetServerTime() - (101 - i) * 3600, dest = "Undercity", driver = MIA, price = 5000, saved = 600 } end
	W.RebuildTotals()
	local d = Mod.Data()
	eq(d.tripsCount, "100 trips", "all of them are listed")
	W.db.totals.rides = 500
	d = Mod.Data(nil, d)
	has(d.savedLine, "500 rides")
	ok(not d.level.line:find("%d"), "no number beside the level: " .. d.level.line)
	eq(d.tripsCount, "From your last 100 rides")
	T.clean(w)
end)

test("v3 trips data: Simple has the time saved, the level, the rainchecks and the trips, and nothing else", function()
	local w, r, W, Mod = rider()
	for i = 1, 5 do trip(r, W, i) end
	local d = Mod.Data()
	ok(d.medals and d.habits and d.shelf, "with everything on")
	W.SetAdvanced(false)
	d = Mod.Data(nil, d)
	eq(d.simple, true)
	for _, field in ipairs({ "habits", "medals", "best", "got", "medalsTitle", "medalsCount", "shelf", "recap" }) do eq(d[field], nil, field) end
	eq(#d.trips, 5)
	eq(d.level.name, "Bronze Rider")
	T.clean(w)
end)

test("v3 trips data: a second look makes no new table and no new function; an item is known by its own id", function()
	local w, r, W, Mod = rider()
	for i = 6, 1, -1 do trip(r, W, i) end
	local twin = trip(r, W, 1) -- (the same place at the same moment)
	local d = Mod.Data()
	local seen = {}
	for i, it in ipairs(d.trips) do
		ok(not seen[it.id], "its own id: " .. it.id)
		seen[it.id] = { it, it.tip, i }
	end
	local medal, tip = d.medals[3], d.medals[3].tip
	local first = dump(d)
	eq(Mod.Data(nil, d), d, "the same table")
	eq(dump(d), first, "nothing changed, nothing said anew")
	eq(d.medals[3], medal)
	eq(medal.tip, tip)
	twin.at = r.env.GetServerTime()
	trip(r, W, 0, { dest = "Ratchet" })
	Mod.Data(nil, d)
	eq(#d.trips, 8)
	local kept = 0
	for _, it in ipairs(d.trips) do
		if seen[it.id] then
			kept = kept + 1
			ok(seen[it.id][1] == it and seen[it.id][2] == it.tip, "moved down, the same item")
		end
	end
	eq(kept, 6)
	T.clean(w)
end)

test("v3 trips data: asking writes nothing, sends nothing and fires nothing", function()
	local w, r, W, Mod = rider()
	for i = 1, 30 do trip(r, W, i, { stars = 5 }) end
	W.db.rainchecks = { abcd0001 = { state = "active", driver = MIA, driverKey = "mia runner", cover = 5000, at = r.env.time(), expires = r.env.time() + DAY } }
	local fired, real = 0, W.Fire
	W.Fire = function(...) fired = fired + 1 return real(...) end
	local saved, sent = dump(W.db), #w:messages(nil, T.TESTCHAR)
	local d
	for _ = 1, 3 do d = Mod.Data(nil, d) end
	W.Fire = real
	eq(dump(W.db), saved, "nothing saved")
	eq(next(W.db.milestones), nil, "no medal recorded by looking")
	eq(#w:messages(nil, T.TESTCHAR), sent)
	eq(fired, 0)
	T.clean(w)
end)
