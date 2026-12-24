-- 2.9.13: a driver who set no service name is shown by the character's whole name, whatever letters it is written in ("Björn", not
-- "Bjrn"; a Cyrillic, Korean or Chinese one is no longer the word "Driver"). What is sent stays byte for byte as 2.9.12 sends it: an
-- older Wuber shows what it always did, and the row of a driver with an older Wuber has the whole name here too.
-- Made-up names. Loaded by tests/run.lua with its helper table T.   Run: lua5.1 tests/run.lua --files=v2912/own_name_test
local T = ...
if not T.HAVE_UI then return end
local test, ok, eq, H = T.test, T.ok, T.eq, T.H

-- the name; what 2.9.12 sends and shows for it
local NAMES = {
	{ "Björn Halvard", "Bjrn Halvard" }, { "Éloïse Mirval", "lose Mirval" }, { "Łukasz Żurawek", "ukasz urawek" },
	{ "Метелица Гринвальд", "Driver" }, { "바람소리", "Driver" }, { "山風", "Driver" },
}
local LONG = "Éloïsabétha Wolfenschläg" -- (its 23 plain letters)
local WIDEST = "Метелицавьюг Гринвальдова" -- (12 and 12 letters, the game's most: 49 bytes)
local PLAIN = "Abcdefghijkl Mnopqrstuvwx"

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o)
	T.settle(w)
	return r.W, w, r
end
-- r hears a D of that name with this service name
local function hear(w, r, name, service)
	w:inject(name, "D~1~Undercity~~~~10000~" .. service .. "~open~1~4~~2.9.12", "CHANNEL")
	w:advance(1)
	return r.W.drivers[r.W.Key(name)]
end

test("2912 own name: whole when none is set, and when a D has what is left of it", function()
	local W, w, r = rider()
	for _, p in ipairs(NAMES) do
		eq(W.CleanService("", p[1]), p[1], "none set")
		eq(W.CleanService(nil, p[1]), p[1], "none given")
		eq(W.CleanService(p[2], p[1]), p[1], "what 2.9.12 sends of " .. p[1])
		eq(W.CleanService("Cheap gold", p[1]), p[1], "a refused one")
		eq(select(2, W.CleanService("Cheap gold", p[1])), "word", "and why")
		eq(W.PlainName(p[1]), p[2], "what is sent, as before")
		for _, sent in ipairs({ p[2], "" }) do
			local d = hear(w, r, p[1], sent)
			eq(d and d.service, p[1], "the row of " .. p[1] .. " who sends '" .. sent .. "'")
		end
	end
	eq(W.CleanService(W.PlainName(LONG), LONG), LONG, "a long one")
	eq(W.CleanService(W.PlainName(WIDEST), WIDEST), WIDEST, "the longest in Cyrillic")
	eq(W.CleanService(PLAIN, PLAIN), PLAIN, "25 plain letters: the last one too")
	T.clean(w)
end)

test("2912 own name: a typed service name, a place and a plain name are as before", function()
	local W, w = rider()
	eq(W.CleanService("Björn's Cabs", "Björn Halvard"), "Bjrn's Cabs", "typed letters: not in this release")
	eq(W.CleanService("Fast Cabs", "Метелица Гринвальд"), "Fast Cabs", "a typed one")
	eq(W.CleanService("Driver", "Mia Runner"), "Driver", "a plain name that typed the word")
	eq(W.CleanService("Bjrn", "Mia Runner"), "Bjrn", "somebody else's letters")
	eq(W.CleanService("", "Mia Runner"), "Mia Runner", "a plain name")
	eq(W.CleanService("", nil), "Driver", "no name known")
	eq(W.CleanService("", "?"), "Driver", "nor here")
	eq(W.CleanDest("Björn"), "Bjrn", "a place is cleaned as before")
	for _, s in ipairs({ "Fast Cabs", "", "Mia Runner" }) do eq(W.PlainName(s), s, "sent as it is") end
	T.clean(w)
end)

test("2912 own name: only whole letters that can be seen", function()
	local W, w = rider()
	eq(W.CleanService("", "Bj\195\182rn\226\128\174x"), "Björnx", "no turned direction")
	eq(W.CleanService("", "Bj\195\182r\226\128\139n"), "Björn", "nothing invisible")
	eq(W.CleanService("", "Bj\195\182rn\195"), "Björn", "no half letter")
	eq(W.CleanService("", "Bj\195\182r\192\175n\1"), "Björn", "no letter written too long, no control character")
	eq(W.CleanService("", "|cffff0000Bj\195\182rn|r"):find("|", 1, true), nil, "no colour code")
	T.clean(w)
end)

test("2912 own name: the driver's D is 2.9.12's; 2.9.12 and this copy each show what they should", function()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local dir, why = dofile(T.dir .. "/lib/real_load.lua")(H, Swarm).release(T.dir .. "/..", "v2.9.12")
	if not dir then print("SKIP the release: " .. tostring(why)) end
	for _, p in ipairs(NAMES) do
		local w = T.newWorld()
		local d = T.driver(w, p[1])
		local r = T.rider(w, T.TESTCHAR)
		local old = dir and Swarm.addClient(w, "Olda Rider", { light = true, addonDirs = { Wuber = dir } })
		local od = dir and Swarm.addClient(w, "Ördög Olda", { light = true, driver = true, addonDirs = { Wuber = dir } })
		T.settle(w)
		T.goOnline(d)
		local f = { d.W.Mod("Net.Beacons").beaconArgs(d.W.DriverBeacon()) }
		eq(f[6], p[2], "field 6 of the D of " .. p[1])
		w:advance(20)
		local key = r.W.Key(p[1])
		eq(r.W.drivers[key] and r.W.drivers[key].service, p[1], "heard here")
		if old then
			local x = old.W.drivers[key]
			eq(x and x.service, p[2], "heard by 2.9.12, as ever")
			od.W.SetLocalDriver(function() return { dest = "Ratchet", price = 20000, service = od.W.Me(), state = "open", team = 1, seats = 4 } end)
			od.W.SetDriving(true)
			w:advance(5)
			local y = r.W.drivers[r.W.Key("Ördög Olda")]
			eq(y and y.service, "Ördög Olda", "a driver with 2.9.12, heard here")
		end
		T.clean(w)
	end
end)

test("2912 own name: the list, the pin's card, hidden names, favourites and rainchecks", function()
	local W, w, r = rider()
	for _, p in ipairs({ NAMES[1], NAMES[2], NAMES[3] }) do
		local key = W.Key(p[1])
		W.ToggleFav(p[1])
		W.db.hidden = nil
		hear(w, r, p[1], p[2])
		local v
		for _, one in ipairs(W.UI.Drivers()) do if one.key == key then v = one end end
		eq(v and v.service, p[1], "the title in the list")
		eq(W.ShowService(W.drivers[key].service, p[1]), p[1], "the pin, the card of a flight, the ride")
		ok(W.IsFav(v.key), "the favourite from before is this driver")
		W.db.streamHide = true
		ok(W.ShowService(W.drivers[key].service, p[1]):find("^Driver %d+$"), "hidden: the alias")
		W.db.streamHide = nil
	end
	-- a raincheck kept from 2.9.12 (its service name is what was left): found by the driver, not by a namesake of the word "Driver"
	local K = W.Key("Метелица Гринвальд")
	local now = r.env.GetServerTime()
	local RC = W.Raincheck
	hear(w, r, "Метелица Гринвальд", "Driver")
	hear(w, r, "Вьюга Сизова", "Driver")
	W.db.rainchecks = { ABCDEF12 = { driverKey = K, driver = "Метелица Гринвальд", service = "Driver", cover = 10000, expires = now + 9999, state = "active", at = now } }
	eq(RC.ForDriver(W.drivers[K]), "ABCDEF12", "their raincheck")
	eq(RC.ForDriver(W.drivers[W.Key("Вьюга Сизова")]), nil, "nobody else's")
	T.clean(w)
end)

test("2912 own name: letters this client's font lacks: the word as before, never empty boxes; on a client that has them the name", function()
	for _, c in ipairs({ { nil, "바람소리", "Driver" }, { nil, "Метелица", "Driver" }, { nil, "Björn", "Björn" }, { nil, "Łukasz", "Łukasz" },
		{ "deDE", "Метелица", "Driver" }, { "ruRU", "Метелица", "Метелица" }, { "ruRU", "Björn", "Björn" }, { "ruRU", "山風", "Driver" },
		{ "koKR", "바람소리", "바람소리" }, { "zhCN", "山风", "山风" }, { "zhTW", "山風", "山風" } }) do
		local W, w = rider({ locale = c[1], languageOn = c[1] and true or nil })
		eq(W.ShowService(W.CleanService("", c[2]), c[2]), c[3], (c[1] or "English") .. " client, " .. c[2])
		eq(W.ShowService("Fast Cabs", c[2]), "Fast Cabs", "a typed one")
		T.clean(w)
	end
end)

test("2912 own name: whole in the driver's messages, and no line is cut by it", function()
	for _, name in ipairs({ "Björn Halvard", WIDEST }) do
		for _, loc in ipairs({ "enUS", "deDE", "ruRU", "frFR", "koKR", "zhCN", "ptBR", "esES" }) do
			local w = T.newWorld()
			local d = T.driver(w, name, { spot = "Undercity", locale = loc ~= "enUS" and loc or nil, languageOn = loc ~= "enUS" or nil })
			T.settle(w)
			local W, DR = d.W, d.W.Drive
			W.Char().price = 125000
			eq(DR.ServiceName(), name, "the name riders are told")
			local real, plain = DR.ServiceName, W.PlainName(name)
			local c = { name = "Bartholomewx Applebottomx", key = "bartholomewx applebottomx", price = 125000, paid = 125000 }
			local whole = 0
			for kind in pairs(DR.TEMPLATES) do
				local text = DR.Text(kind, c)
				DR.ServiceName = function() return plain end
				local before = DR.Text(kind, c)
				DR.ServiceName = real
				local limit = kind == "advert" and DR.ADVERT_MAX or DR.TEXT_MAX
				ok(#text <= limit, kind .. ": " .. #text .. " bytes")
				if #before < limit then eq(text:sub(-1), before:sub(-1), loc .. " " .. kind .. " ends as before: " .. text) end
				if text:find(name, 1, true) then whole = whole + 1 end
			end
			ok(whole > 0, loc .. ": the whole name is said")
			if name ~= WIDEST and loc == "enUS" then eq(DR.Text("price", c):find("^Björn Halvard: "), 1, DR.Text("price", c)) end
			T.clean(w)
		end
	end
end)
