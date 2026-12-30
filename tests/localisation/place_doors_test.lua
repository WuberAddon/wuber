-- (3.0.0) Dungeons with more than one way in. A driver at the back entrance of Stratholme (the service gate) read as "Unknown": the
-- older copies know the pin of the main gate only, and name the rest by the zone's text in the driver's own language.
--   outside    at every spot a source gives for the gate, whatever the game's subzone text is there, in every language
--   inside     with the texts the game may give there, or none, and no position
--   the rider  reads "Stratholme", from a driver of today and from the older copies, over a real message too
--   elsewhere  at the other landmarks of the zone a driver is in the zone, and not at the dungeon
-- The doors of the other dungeons (tests/lib/place_grid.lua G.DOORS) and their insides the same way. Where the game's subzone texts
-- are not known for sure they are tried in all the shapes that are; the numbers are from the installed guides and real messages.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local OLD = { "v2.9.9", "v2.9.8", "v2.9.6" }
local GATE_SUBS = { "", "Stratholme", "Service Entrance", "Eastwall Gate", "Stratholme - Service Entrance", "Stratholme Service Entrance",
	"Northpass Tower", "Quel'Lithien Lodge", "Plaguewood", "Eastern Plaguelands" }
local INSIDE = { { "Stratholme", "" }, { "Stratholme", "Stratholme" }, { "Stratholme", "The Gauntlet" }, { "Stratholme", "Service Entrance" },
	{ "Stratholme - Service Entrance", "" }, { "Stratholme - Main Gate", "Crusaders' Square" }, { "", "Stratholme" } }

local function gates(place)
	local out = {}
	for _, d in ipairs(G.DOORS) do if d[1] == place then out[#out + 1] = d end end
	return out
end
local function third(i) return G.LANGS[i % #G.LANGS + 1] end

test("300 place doors: at the service gate of Stratholme, outside and inside, in every language", function()
	G.with(function()
		local g, n = G.world(G.LANGS, { side = "H" }), G.tally()
		for i, lang in ipairs(G.LANGS) do
			local d = g.H[lang]
			local function look(where, s)
				local name, f = G.drive(d, s)
				n:cell("driver " .. lang, name == "Stratholme", "%s: %s", where, name)
				for _, to in ipairs({ "enUS", lang, third(i) }) do
					n:cell("rider of a driver in " .. lang, G.read(g.H[to], f) == "Stratholme", "%s: rider %s reads %q", where, to, tostring(f[1]))
					n:cell("list of a driver in " .. lang, G.read(g.H[to], f, true) == "Stratholme", "%s: rider %s reads %q", where, to, tostring(f[1]))
				end
			end
			for _, door in ipairs(gates("Stratholme")) do
				for _, sub in ipairs(GATE_SUBS) do
					look(door[6] .. ', subzone "' .. sub .. '"', { mapID = door[2], x = door[3], y = door[4], zone = "Eastern Plaguelands", sub = sub })
				end
				look(door[6] .. ", no text at all", { mapID = door[2], x = door[3], y = door[4], zone = "", sub = "" })
			end
			-- inside: no position. The game's number of the dungeon tells it without any text; and the texts do without the number
			for _, t in ipairs(INSIDE) do look('inside, "' .. t[1] .. '" / "' .. t[2] .. '"', { mapID = 1423, x = 0.4, y = 0.2, zone = t[1], sub = t[2], inside = true }) end
			d.player.instanceID = 329
			look("inside, no text at all", { mapID = 1423, x = 0.4, y = 0.2, zone = "", sub = "", inside = true })
			d.player.instanceID = nil
		end
		ok(n.wrong == 0, n:sum())
	end)
end)

test("300 place doors: a driver with an older copy at any of the doors, in every language, is read at the dungeon", function()
	G.with(function()
		local new = G.world(G.LANGS, { side = "H" })
		local n, lost = G.tally(), {}
		for _, tag in ipairs(OLD) do
			local dir = assert(release(tag))
			local old = G.world(G.LANGS, { dir = dir, side = "H" })
			for i, lang in ipairs(G.LANGS) do
				local d = old.H[lang]
				for _, door in ipairs(G.DOORS) do
					for _, sub in ipairs(door[1] == "Stratholme" and GATE_SUBS or { "", door[1] }) do
						local _, f = G.drive(d, { mapID = door[2], x = door[3], y = door[4], zone = door[5], sub = sub })
						for _, to in ipairs({ "enUS", third(i) }) do
							local got = G.read(new.H[to], f)
							n:cell(tag .. " driver in " .. lang, got == door[1], '%s, %s, subzone "%s": rider %s reads %q as %s', door[1], door[6], sub, to, tostring(f[1]), got)
						end
					end
				end
				-- inside such a copy sends its text alone: right wherever a letter of it travels, else there is nothing to go by
				for _, t in ipairs(INSIDE) do
					local _, f = G.drive(d, { mapID = 1423, x = 0.4, y = 0.2, zone = t[1], sub = t[2], inside = true })
					local got = G.read(new.H.enUS, f)
					local nothing = not tostring(f[1]):find("%a") or f[1] == "Unknown"
					if nothing then lost[lang] = true end
					n:cell(tag .. " driver inside in " .. lang, got == "Stratholme" or nothing and got == "Unknown", '"%s" / "%s": %q as %s', t[1], t[2], tostring(f[1]), got)
				end
			end
		end
		ok(n.wrong == 0, n:sum())
		eq(lost.enUS or lost.deDE or lost.frFR or lost.esES, nil, "every language in Latin letters tells it inside too")
	end)
end)

test("300 place doors: real messages of drivers at the service gate are listed under Stratholme", function()
	G.with(function()
		local Eyes = dofile(T.dir .. "/lib/place_eyes.lua")(T)
		-- { the text as it came, x, y, version }: from drivers' own messages, and what an English and a Russian client send there
		local SAID = { { "Maleterres de l'est Eastern Plag", 0.469, 0.182, "2.9.8" }, { "Maleterres de l'est Eastern Plag", 0.459, 0.143, "2.9.8" },
			{ "Maleterres de l'est", 0.469, 0.182, "2.9.9" }, { "stliche Pestlnder", 0.414, 0.163, "2.9.6" }, { "Eastern Plaguelands", 0.415, 0.177, "2.9.9" },
			{ "Stratholme - Service Entrance", 0.416, 0.160, "2.9.9" }, { "", 0.416, 0.160, "2.9.9" }, { "Unknown", 0.416, 0.165, "2.9.9" } }
		for _, lang in ipairs({ "enUS", "deDE", "zhCN" }) do
			local w = T.newWorld()
			w:setLocale(lang)
			local r = T.rider(w, T.TESTCHAR, {})
			T.settle(w)
			local e = { w = w, r = r, order = {}, spots = {}, said = {}, last = {} }
			for i, s in ipairs(SAID) do
				local name = "Gate Driver" .. string.char(96 + i)
				Eyes.say(e, name, { mapID = 1423, x = s[2], y = s[3], text = s[1] }, { ver = s[4] })
				w:advance(1)
				local d = Eyes.row(e, name)
				ok(d, lang .. ": a row for " .. s[1])
				eq(d.dest, "Stratholme", lang .. ': "' .. s[1] .. '" at ' .. s[2] .. "/" .. s[3])
				ok(r.W.PlaceLabel(d.dest) ~= "Unknown", "it has words on the screen")
			end
		end
	end)
end)

test("300 place doors: at every real door of every dungeon, by the position and by the small area's name, in every language", function()
	G.with(function()
		local g, n = G.world(G.LANGS), G.tally()
		for i, lang in ipairs(G.LANGS) do
			for _, door in ipairs(G.DOORS) do
				local W = g.H.enUS.W
				local side = W.ExactPlace(door[1]).zone == "Stormwind" and "A" or "H"
				local d, name = g[side][lang], G.text(door[1])
				for _, sub in ipairs({ "", name, "Old Mill Field" }) do
					local got, f = G.drive(d, { mapID = door[2], x = door[3], y = door[4], zone = door[5], sub = sub })
					n:cell("driver " .. lang, got == door[1], '%s, %s, subzone "%s": %s', door[1], door[6], sub, got)
					for _, to in ipairs({ "enUS", third(i) }) do
						n:cell("rider of a driver in " .. lang, G.read(g[side][to], f) == door[1], "%s, %s: rider %s reads %q as %s", door[1], door[6], to, tostring(f[1]), G.read(g[side][to], f))
					end
				end
				local at = d.W.PlaceAt(door[2], door[3], door[4]) -- (the maps' own question; in a city it is the city)
				n:cell("W.PlaceAt", at and (at.name == door[1] or at.kind == "city" and at.mapID == door[2]), "%s, %s: %s", door[1], door[6], tostring(at and at.name))
			end
		end
		ok(n.wrong == 0, n:sum())
		ok(#G.DOORS >= 59, "doors looked at: " .. #G.DOORS)
	end)
end)

-- Landmarks of the zones with such doors (the game's explored areas): { map, x, y, the zone it must stay }
local AROUND = {
	{ 1423, "Eastern Plaguelands", { { 0.487, 0.189, "Northpass Tower" }, { 0.533, 0.584, "Corin's Crossing" }, { 0.595, 0.387, "Eastwall Tower" },
		{ 0.649, 0.247, "Northdale" }, { 0.122, 0.259, "Terrordale" }, { 0.618, 0.096, "Zul'Mashar" }, { 0.270, 0.294, "Plaguewood" }, { 0.448, 0.398, "Blackwood Lake" },
		{ 0.347, 0.433, "The Fungal Vale" }, { 0.742, 0.712, "Tyr's Hand" } } },
	{ 1427, "Searing Gorge", { { 0.221, 0.728, "Blackchar Cave" }, { 0.654, 0.639, "Grimesilt Dig Site" }, { 0.520, 0.706, "The Sea of Cinders" },
		{ 0.251, 0.392, "Firewatch Ridge" }, { 0.430, 0.527, "The Cauldron" } } },
	{ 1428, "Burning Steppes", { { 0.404, 0.317, "Blackrock Stronghold" }, { 0.165, 0.300, "Altar of Storms" }, { 0.210, 0.624, "Draco'dar" }, { 0.597, 0.385, "Ruins of Thaurissan" } } },
	{ 1418, "Badlands", { { 0.538, 0.338, "Hammertoe's Digsite" }, { 0.645, 0.338, "Dustwind Gulch" }, { 0.430, 0.338, "Angor Fortress" }, { 0.806, 0.539, "Lethlor Ravine" }, { 0.658, 0.217, "Camp Kosh" } } },
	{ 1444, "Feralas", { { 0.541, 0.565, "Feral Scar Vale" }, { 0.512, 0.176, "Oneiros" }, { 0.761, 0.299, "Gordunni Outpost" }, { 0.454, 0.227, "The Twin Colossals" } } },
	{ 1447, "Azshara", { { 0.475, 0.264, "Ursolan" }, { 0.567, 0.274, "Thalassian Base Camp" }, { 0.297, 0.698, "Forlorn Ridge" }, { 0.586, 0.175, "Legashi Encampment" } } },
	{ 1452, "Winterspring", { { 0.531, 0.405, "Lake Kel'Theril" }, { 0.676, 0.454, "Ice Thistle Hills" } } },
	{ 2482, "Mount Hyjal", { { 0.30, 0.30, "" }, { 0.80, 0.55, "" } } },
}
test("300 place doors: at the zone's other landmarks a driver stays in the zone", function()
	G.with(function()
		local g, n = G.world(G.LANGS, { side = "H" }), G.tally()
		for i, lang in ipairs(G.LANGS) do
			for _, z in ipairs(AROUND) do
				for _, s in ipairs(z[3]) do
					local name, f = G.drive(g.H[lang], { mapID = z[1], x = s[1], y = s[2], zone = z[2], sub = s[3] })
					n:cell("driver " .. lang, name == z[2], "%s: %s", s[3], name)
					for _, to in ipairs({ "enUS", third(i) }) do
						local r = g.H[to]
						n:cell("rider", G.read(r, f) == z[2], "%s: %s", s[3], G.read(r, f))
						f[1] = r.W.CleanDest(G.L.place(lang, z[2])) -- (as an older copy says it)
						n:cell("rider of an older copy", G.read(r, f) == z[2], "%s, %q: %s", s[3], f[1], G.read(r, f))
						f[1] = ""
						n:cell("rider, no text", G.read(r, f) == z[2], "%s: %s", s[3], G.read(r, f))
					end
				end
			end
		end
		ok(n.wrong == 0, n:sum())
	end)
end)

test("300 place doors: inside any dungeon the game's own number tells which, in every language and with no text", function()
	G.with(function()
		local g, n, count = G.world(G.LANGS, { side = "H" }), G.tally(), 0
		local W = g.H.enUS.W
		local have = {}
		for id, place in pairs(W.INSTANCE_PLACE) do
			local p = W.ExactPlace(place)
			ok(p and p.kind == "dungeon", place .. " is a dungeon of the list")
			have[p.name], count = true, count + 1
			for _, lang in ipairs(G.LANGS) do
				local d = g.H[lang]
				d.player.instanceID = id
				local name, f = G.drive(d, { mapID = 1411, x = 0.5, y = 0.5, zone = "", sub = "", inside = true })
				n:cell("inside, " .. lang, name == p.name, "%s: %s", place, name)
				n:cell("rider, " .. lang, G.read(g.H.enUS, f) == p.name, "%s: %q as %s", place, tostring(f[1]), G.read(g.H.enUS, f))
				d.player.instanceID = nil
			end
		end
		for _, p in ipairs(W.PLACES) do if p.kind == "dungeon" and not p.main then ok(have[p.name], "the game's number of " .. p.name) end end
		ok(count >= 34, "all of them: " .. count)
		ok(n.wrong == 0, n:sum())
	end)
end)
