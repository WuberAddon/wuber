-- Heard in chat (the list): sellers heard in public chat, kept for a few minutes in memory only. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world(on)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	if on then r.W.db.heardSellers = true end
	return w, d, r
end

local function say(w, who, text, kind, chan) w:chatFrom(who, text, kind or "CHANNEL", chan or "Trade") end

local function apiDrivers(r)
	local api = r.env and r.env.WuberAPI
	local ok, list = pcall(function() return api and api.Drivers and api.Drivers() or {} end)
	return ok and type(list) == "table" and list or {}
end

local function names(r)
	local out = {}
	for _, row in ipairs(r.W.Heard.List()) do out[#out + 1] = row.name end
	return out
end

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

local function dump(v, seen)
	if type(v) ~= "table" then return tostring(v) end
	seen = seen or {}
	if seen[v] then return "<loop>" end
	seen[v] = true
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local out = {}
	for _, k in ipairs(keys) do
		local val = v[k]
		if val == nil then val = v[tonumber(k)] end
		out[#out + 1] = k .. "=" .. dump(val, seen)
	end
	return "{" .. table.concat(out, ",") .. "}"
end

test("heard list: the switch is on on a fresh install and nothing is parsed when turned off", function()
	local w, d, r = world(false)
	eq(r.W.db.heardSellers, true, "on by default")
	eq(r.W.DEFAULTS.heardSellers, true, "the default is on")
	r.W.db.heardSellers = false
	local DR = r.W.Drive
	local calls, real = 0, DR.SellerLine
	DR.SellerLine = function(...) calls = calls + 1 return real(...) end
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	say(w, "Bea Seller", "WTS summons to Orgrimmar 1g", "SAY")
	w:advance(3)
	eq(calls, 0, "no line was read with the switch off")
	eq(#r.W.Heard.List(), 0, "nothing listed")
	T.clean(w)
end)

test("heard list: plain adverts are listed, with selling or gold in them too; a lone cheap summon line and buyer lines are not", function()
	local w, d, r = world(true)
	say(w, "Dan Seller", "selling summons to Undercity 2g") w:advance(1.2)
	say(w, "Bea Seller", "cheap summon to Orgrimmar 50s") w:advance(1.2)
	say(w, "Cal Seller", "WTS summons to Stormwind 1 gold") w:advance(1.2)
	say(w, "Jon Seller", "WTS summons to Stormwind 1g") w:advance(1.2)
	say(w, "Kim Seller", "offering summon to Orgrimmar 50s") w:advance(1.2)
	say(w, "Lee Seller", "WTS summons to Undercity 1g, whisper me") w:advance(1.2)
	say(w, "Mo Seller", "available for summons to Orgrimmar 1g, pm me") w:advance(1.2)
	say(w, "Eve Buyer", "WTB summon to Undercity")
	say(w, "Fay Buyer", "anyone selling summons to Undercity?")
	say(w, "Gus Buyer", "Anyone selling summons to Orgrimmar")
	say(w, "Hal Buyer", "need cheap summon to Stormwind pls")
	say(w, "Ivy Buyer", "looking for gold summon to Undercity")
	w:advance(3)
	local got = names(r)
	table.sort(got)
	eq(table.concat(got, ","), "Cal Seller,Dan Seller,Jon Seller,Kim Seller,Lee Seller,Mo Seller", "the plain adverts; not \"cheap summon to Orgrimmar 50s\" (a buyer may write it); no buyer") w:advance(1.2)
	T.clean(w)
end)

test("heard list: one row per sender, newest first, at most 8, gone after 300 seconds", function()
	local w, d, r = world(true)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	w:advance(2)
	say(w, "Bea Seller", "WTS summons to Orgrimmar 1g")
	w:advance(2)
	say(w, "Dan Seller", "WTS summons to Stormwind 3g")
	w:advance(2)
	local rows = r.W.Heard.List()
	eq(#rows, 2, "one row per sender")
	eq(rows[1].name, "Dan Seller", "newest first")
	eq(rows[1].place, "Stormwind", "the newer line replaced the older")
	for i = 1, 10 do say(w, "Sam" .. string.char(64 + i) .. " Seller", "WTS summons to Undercity 1g") w:advance(1.2) end
	eq(#r.W.Heard.List(), 8, "at most 8 rows")
	w:advance(301)
	eq(#r.W.Heard.List(), 0, "gone after 300 seconds")
	T.clean(w)
end)

test("heard list: a Wuber driver, the player and a hidden seller never get a row", function()
	local w, d, r = world(true)
	d.W.Drive.SetOpen(true)
	w:advance(5)
	say(w, T.ANITA.name or "Anita Lift", "WTS summons to Undercity 2g")
	say(w, r.player.name, "WTS summons to Undercity 2g")
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	r.W.Heard.Hide(r.W.Key("Dan Seller"))
	say(w, "Dan Seller", "WTS summons to Orgrimmar 2g")
	w:advance(2)
	eq(#r.W.Heard.List(), 0, "no row: " .. table.concat(names(r), ","))
	T.clean(w)
end)

test("heard list: a heard seller is never a driver, never in a list, a count or a ride record", function()
	local w, d, r = world(true)
	local fired = 0
	r.W.Listen("DRIVERS", function() fired = fired + 1 end)
	w:advance(3)
	local W = r.W
	local before = { drivers = count(W.drivers), sorted = #W.DriversSorted(), ui = #W.UI.Drivers(), api = #apiDrivers(r), fired = fired, ride = W.ride }
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	say(w, "Bea Seller", "offering summon to Orgrimmar 50s")
	W.UI.Toggle(true)
	w:advance(3)
	eq(#W.Heard.List(), 2, "two rows heard")
	eq(count(W.drivers), before.drivers, "W.drivers")
	eq(#W.DriversSorted(), before.sorted, "W.DriversSorted")
	eq(#W.UI.Drivers(), before.ui, "UI.Drivers")
	eq(#apiDrivers(r), before.api, "WuberAPI.Drivers")
	eq(W.drivers[W.Key("Dan Seller")], nil, "not a driver")
	eq(W.ride, before.ride, "no ride record")
	T.clean(w)
end)

test("heard list: nothing is written to the saved data and no addon message is sent", function()
	local w, d, r = world(true)
	w:advance(3)
	local W = r.W
	local saved = dump(W.db)
	local sent = #(w.addonLog or {})
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	say(w, "Bea Seller", "offering summon to Orgrimmar 50s", "YELL")
	W.Heard.Hide(W.Key("Bea Seller"))
	eq(#W.Heard.List(), 1)
	eq(dump(W.db), saved, "the saved data is the same")
	eq(#(w.addonLog or {}), sent, "no addon message")
	T.clean(w)
end)

test("heard whisper: the macro is built from the sender, the table's place and the price only", function()
	local w, d, r = world(true)
	say(w, "Dan Seller", "WTS summons to Undercity 2g whisper Bob Evil for a deal")
	say(w, "Bea Seller", "WTS summons to Stratholme")
	local W = r.W
	local macro, to = W.Heard.Whisper(W.Key("Dan Seller"))
	eq(to, "Dan-Seller", "the sender")
	eq(macro, "WTB summon to Undercity for 2g", "the place and money are Wuber's own words")
	local m2 = W.Heard.Whisper(W.Key("Bea Seller"))
	eq(m2, "WTB summon to Stratholme", "no price read: no 'for'")
	eq(W.Heard.Whisper("nobody here"), nil, "gone")
	T.clean(w)
end)

test("heard whisper: one per seller per 300 seconds and three per 60 seconds", function()
	local w, d, r = world(true)
	local W = r.W
	local who = { "Aaa Seller", "Bbb Seller", "Ccc Seller", "Ddd Seller" }
	for _, n in ipairs(who) do say(w, n, "WTS summons to Undercity 1g") w:advance(1.2) end
	local k = W.Key
	ok(W.Heard.Whisper(k(who[1])), "first allowed")
	W.Heard.Whispered(k(who[1]))
	local _, why = W.Heard.Whisper(k(who[1]))
	eq(why, "gap", "not the same seller again")
	W.Heard.Whispered(k(who[2])) W.Heard.Whispered(k(who[3]))
	local _, why2 = W.Heard.Whisper(k(who[4]))
	eq(why2, "cap", "three in a minute")
	w:advance(61)
	say(w, who[4], "WTS summons to Undercity 1g")
	ok(W.Heard.Whisper(k(who[4])), "allowed again after a minute")
	w:advance(300)
	say(w, who[1], "WTS summons to Undercity 1g")
	ok(W.Heard.Whisper(k(who[1])), "the same seller after 300 seconds")
	T.clean(w)
end)

test("heard whisper: nothing is whispered or sent on its own", function()
	local w, d, r = world(true)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	r.W.UI.Toggle(true)
	w:advance(600)
	eq(#w.whispers, 0, "no whisper")
	eq(#w.macros, 0, "no macro")
	T.clean(w)
end)

