-- Localisation of the rider's Home, map, driver cards, heard rows and booking dial (Wuber/UI/Rider/Home.lua, HomeMap.lua,
-- Cards.lua, HeardRows.lua, Booking.lua): sentences with names and numbers are one key with places (W.Lf / W.Plural), so a
-- language pack's sentence is filled in, and an English client reads the same bytes as before. Loaded by tests/run.lua
-- (tests/locale is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a made-up German pack: "[de] " and the English key, places kept
local function pack(keys)
	return function(L) for _, k in ipairs(keys) do L[k] = "[de] " .. k end end
end

-- fn's answer on an English client, then on a German one (the pack above), then English again
local function bothWays(W, keys, fn)
	W.Locale.Use("enUS")
	local en = fn()
	W.Locale.Use("deDE", pack(keys))
	local de = fn()
	W.Locale.Use("enUS")
	return en, de
end

local function newRider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return w, r
end

test("locale k riderB: Booking's verdicts fill the places of the pack's sentences, English unchanged", function()
	local w, r = newRider()
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")
	local en, de = bothWays(W, { "Summon wins by about %s" }, function() return Booking.Verdict({ timeSaved = 420, flyAbout = true }, 100000) end)
	eq(en, "Summon wins by about 7 min", "English: summon wins")
	eq(de, "[de] Summon wins by about 7 min", "German: summon wins")
	en, de = bothWays(W, { "Summon wins by %s" }, function() return Booking.Verdict({ timeSaved = 420 }, 100000) end)
	eq(en, "Summon wins by 7 min", "English: summon wins, exact")
	eq(de, "[de] Summon wins by 7 min", "German: summon wins, exact")
	local info = { timeSaved = 420, flyAbout = true, crossing = "zeppelin", flightCost = 0, fare = 5000 }
	en, de = bothWays(W, { "The %s costs nothing, about %s slower", "zeppelin" }, function() return Booking.Verdict(info, -5000) end)
	eq(en, "The zeppelin costs nothing, about 7 min slower", "English: the crossing costs nothing")
	eq(de, "[de] The [de] zeppelin costs nothing, about 7 min slower", "German: the crossing costs nothing")
	local fly = { timeSaved = 120, flightCost = 1000, fare = 6000 }
	en, de = bothWays(W, { "Flying is %s cheaper, %s slower" }, function() return Booking.Verdict(fly, -5000) end)
	eq(en, "Flying is 50s cheaper, 2 min slower", "English: flying is cheaper")
	eq(de, "[de] Flying is 50s cheaper, 2 min slower", "German: flying is cheaper")
	en, de = bothWays(W, { "The %s wins", "boat" }, function() return Booking.Verdict({ timeSaved = 0, crossing = "boat", flightCost = 0, fare = 0 }, -5000) end)
	eq(en, "The boat wins", "English: the boat wins")
	eq(de, "[de] The [de] boat wins", "German: the boat wins")
	T.clean(w)
end)

test("locale k riderB: Cards' hot-drop line, usual summon and busy chip fill the places", function()
	local w, r = newRider()
	local W = r.W
	local M = W.Mod("UI.Rider.Cards")
	local en, de = bothWays(W, { "%s's crew fought enemy players %s ago. You may land in a fight." }, function() return select(2, W.UI.DangerLine(2, 120, "Ana")) end)
	eq(en, "Ana's crew fought enemy players 2 min ago. You may land in a fight.", "English: hot drop")
	eq(de, "[de] Ana's crew fought enemy players 2 min ago. You may land in a fight.", "German: hot drop")
	en, de = bothWays(W, { "The crew fought enemy players recently. You may land in a fight." }, function() return select(2, W.UI.DangerLine(2, nil, nil)) end)
	eq(en, "The crew fought enemy players recently. You may land in a fight.", "English: crew, recently")
	eq(de, "[de] The crew fought enemy players recently. You may land in a fight.", "German: crew, recently")
	en, de = bothWays(W, { "about %d sec" }, function() return M.usualSummon({ state = "open", queue = 0, avgSummon = 45 }) end)
	eq(en, "about 45 sec", "English: usual summon")
	eq(de, "[de] about 45 sec", "German: usual summon")
	en, de = bothWays(W, { "Busy · %s waiting" }, function() return (M.chipFor({ state = "busy", queue = 3 })) end)
	eq(en, "Busy · 3 waiting", "English: busy chip")
	eq(de, "[de] Busy · 3 waiting", "German: busy chip")
	en, de = bothWays(W, { "Updated %s" }, function() return M.updatedText({ heard = r.env.GetTime() - 5 }) end)
	ok(en:find("^Updated "), "English: updated (" .. tostring(en) .. ")")
	ok(de:find("^%[de%] Updated "), "German: updated (" .. tostring(de) .. ")")
	T.clean(w)
end)

test("locale k riderB: Cards' toasts name the driver through the pack's sentence", function()
	local w, r = newRider()
	local W = r.W
	local got
	W.UI.Toast = function(msg) got = msg end
	local en, de = bothWays(W, { "%s is hidden. Show them again in Settings." }, function() W.UI.HideDriver("mia runner", "Mia Runner") return got end)
	ok(en and en:find(" is hidden. Show them again in Settings.", 1, true), "English: hidden toast (" .. tostring(en) .. ")")
	eq(de, "[de] " .. tostring(en), "German: hidden toast")
	T.clean(w)
end)

test("locale k riderB: Home's bell toast (on, then off) fills the place", function()
	local w, r = newRider()
	local W = r.W
	local got
	W.UI.Toast = function(msg) got = msg end
	local keys = { "We'll tell you when a driver to %s comes online", "No more alerts for %s" }
	local en, de = bothWays(W, keys, function() W.UI.ToggleWatch("Undercity") return got end)
	eq(en, "We'll tell you when a driver to Undercity comes online", "English: bell on")
	eq(de, "[de] No more alerts for Undercity", "German: the second press turns the bell off")
	T.clean(w)
end)
