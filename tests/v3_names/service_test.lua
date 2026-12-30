-- (3.0.0) A driver who set no service name is drawn by the character's true name, also where an older copy kept only its plain letters:
-- what W.PlainName leaves of it ("Driver", "Jrgen") is not drawn. Display only. While names are hidden it is the alias, never the name.
-- Made-up names. Loaded by tests/run.lua with its helper table T.   Run: lua5.1 tests/run.lua --files=v3_names/service_test
local T = ...
if not T.HAVE_UI then return end
local test, ok, eq = T.test, T.ok, T.eq

local function client()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return c.W, w, c
end
-- the first answer only
local function shown(W, service, name) return (W.ShowService(service, name)) end
local LEFT = { { "Метелица Гринвальд", "Driver" }, { "바람소리", "Driver" }, { "山風", "Driver" }, { "Jürgen", "Jrgen" }, { "Éloïse Mirval", "lose Mirval" } }

test("v3 names, service: what cleaning left of a name is drawn as the true name", function()
	local W = client()
	for _, p in ipairs(LEFT) do
		eq(W.PlainName(p[1]), p[2], p[1] .. ": what is sent, as before")
		eq((W.CleanService(p[2], p[1])), p[1], p[1] .. ": what is heard of it")
		eq(shown(W, p[2], p[1]), p[1], p[1] .. ": what is drawn")
		eq(shown(W, p[2], p[1]), W.ShowName(p[1], "driver", "as"), "as W.ShowName gives it")
	end
	-- a long one: the driver cleans it, and who hears it cuts it to a service name's length
	local long = "Éloïsabetha Wolfenschlägersteiner"
	local sent = W.PlainName(long)
	local heard = W.Clean(sent, 24)
	ok(#heard < #sent, "setup: it is cut: " .. heard)
	eq(shown(W, heard, long), long, "the long one")
end)

test("v3 names, service: a plain name, a chosen service name and my own name stay as they are", function()
	local W = client()
	eq(shown(W, "Driver", "Mia Runner"), "Driver", "a plain name that typed the word Driver")
	eq(shown(W, "Mia Runner", "Mia Runner"), "Mia Runner", "a plain name, none set")
	eq(shown(W, "Fast Summons", "Метелица Гринвальд"), "Fast Summons", "a chosen one")
	eq(shown(W, "24", "Метелица Гринвальд"), "24", "what is left of a chosen one")
	eq(shown(W, "Jrgen's Rides", "Jürgen"), "Jrgen's Rides", "their name and more")
	eq(shown(W, "", "Jürgen"), "Jürgen", "none at all, as before")
	eq(shown(W, nil, "Jürgen"), "Jürgen", "nor this")
	eq(shown(W, "Driver", nil), "Driver", "no name known")
	eq(select("#", W.ShowService("Fast Summons", "Jürgen")), 1, "nothing more is said then")
	W.myName, W.myKey = "Jürgen", W.Key("Jürgen")
	for _, hide in ipairs({ false, true }) do
		W.db.streamHide = hide
		eq(shown(W, "Jrgen", "Jürgen"), "Jürgen", "my own row, hide names " .. tostring(hide))
	end
end)

test("v3 names, service: hide names wins: the alias, never the name, for a driver first seen this way too", function()
	local W = client()
	W.db.streamHide = true
	for i, p in ipairs(LEFT) do
		eq(shown(W, p[2], p[1]), "Driver " .. i, p[1] .. ": first seen by the service")
		eq(W.ShowName(p[1], "driver"), "Driver " .. i, "and the same player everywhere")
		ok(not select(2, W.ShowService(p[2], p[1])):find(p[1], 1, true), "nor does the text searched have the name")
	end
	eq(shown(W, "Driver", "Mia Runner"), "Driver", "a plain name keeps what it typed")
	W.db.streamHide = false
	eq(shown(W, "Jrgen", "Jürgen"), "Jürgen", "switched off: the name again")
	W.db.streamHide = true
	eq(shown(W, "Jrgen", "Jürgen"), "Driver 4", "switched on again: the alias again")
end)

test("v3 names, service: the driver list draws the name, finds the driver by the old text, and the engine's row is untouched", function()
	local W = client()
	local Cards = W.Mod("UI.Rider.Cards")
	for _, p in ipairs(LEFT) do
		local d = { name = p[1], key = W.Key(p[1]), dest = "Undercity", price = 10000, state = "open", team = 3, heard = 0, service = p[2] }
		for _, hide in ipairs({ false, true }) do
			W.db.streamHide = hide
			W.drivers = { [d.key] = d }
			local v
			for _, one in ipairs(W.UI.Drivers()) do if one.key == d.key then v = one end end
			ok(v, p[1] .. " is on the list")
			eq(v.service, W.ShowName(p[1], "driver", "as"), "drawn")
			eq(v.service == p[1], not hide, "the true name only while names are not hidden")
			eq(d.service, p[2], "the engine's row")
			ok(Cards.matches(v, { text = p[2] }), p[1] .. " is found by " .. p[2])
			ok(Cards.matches(v, { text = p[1] }), "and by the name, as before")
			eq(Cards.matches(v, { text = "Driver 9" }), false, "not by another text")
		end
	end
end)

test("v3 names, service: a second look cleans nothing again", function()
	local W = client()
	local clean, n = W.PlainName, 0
	W.PlainName = function(...) n = n + 1 return clean(...) end
	for _ = 1, 3 do for _, p in ipairs(LEFT) do W.ShowService(p[2], p[1]) W.ShowService("Mia Runner", "Mia Runner") end end
	W.PlainName = clean
	ok(n > 0 and n <= 2 * #LEFT, "cleaned once for each such name, never for a plain one: " .. n)
end)
