-- (3.0.0) A place under another name (Core/Places.lua W.PlaceNamed, W.ExactPlace, W.SearchPlaces): dungeon wings, short names and
-- names in the languages of the game, and what must not become a place. The spots and the wire: place_grid_test.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)

-- As the game's group finder, the dungeon guides and players write them
local WINGS = {
	Stratholme = { "Stratholme - Main Gate", "Stratholme - Service Entrance", "Stratholme Service Entrance", "Stratholme (Main Gate)", "Stratholme (Service Gate)",
		"Stratholme Main Gate", "Strat UD", "Strat Live", "Strat undead", "strat back door", "stratholme live side" },
	["Dire Maul"] = { "Dire Maul - East", "Dire Maul (West)", "Dire Maul (North)", "Dire Maul East", "DM East", "DM North", "Diremaul tribute" },
	["Scarlet Monastery"] = { "Scarlet Monastery - Library", "Scarlet Monastery - Graveyard", "Scarlet Monastery - Armory", "Scarlet Monastery - Cathedral",
		"Scarlet Monastery (Cathedral)", "Scarlet Cathedral", "Scarlet Library", "Scarlet Armory", "Scarlet Graveyard", "SM Cath", "SM Lib" },
	["Blackrock Mountain"] = { "Blackrock Depths", "Lower Blackrock Spire", "Upper Blackrock Spire", "Blackrock Spire", "Molten Core", "Blackwing Lair", "BRD", "UBRS" },
	Maraudon = { "Maraudon - Purple", "Maraudon Orange", "Mara princess" },
	["Ahn'Qiraj"] = { "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Ahn'Qiraj Temple", "AQ40" },
	["Sunken Temple"] = { "The Temple of Atal'Hakkar", "Sunken Temple" },
	["Stormwind Stockade"] = { "Stormwind Stockades", "The Stockade" }, ["The Hall of Thanes"] = { "Hall of Thanes" }, ["The Deadmines"] = { "Deadmines" },
	Thelsamar = { "Loch Modan-Thelsamar", "Thelsamar, Loch Modan" }, Everlook = { "Everlook Winterspring" }, ["Light's Hope Chapel"] = { "Light's Hope Chapel, Eastern Plaguelands" },
}
test("300 place names: wings and longer texts name their place, in every client, and are shown as nothing else", function()
	local g = G.world({ "enUS", "frFR", "koKR" }, { side = "H" })
	for lang, c in pairs(g.H) do
		local W = c.W
		for place, texts in pairs(WINGS) do
			for _, text in ipairs(texts) do
				local p = W.PlaceNamed(text)
				eq(p and p.name, place, lang .. ": " .. text)
				eq((W.ValidDest(W.CleanDest(text))), place, lang .. ": a driver says " .. text)
			end
		end
	end
end)

test("300 place names: two places, none, or a place that does not fit the driver's map are not guessed", function()
	G.with(function()
		local W = G.world({ "enUS" }, { side = "H" }).H.enUS.W
		for _, text in ipairs({ "Stratholme or Scholomance", "Orgrimmar and Undercity", "Everlook Gadgetzan", "cheap gold at goldshop", "Main Gate", "Service Entrance",
			"Library", "East", "UD", "Live", "nice portal here", "xx", "" }) do
			eq(W.PlaceNamed(text), nil, '"' .. text .. '"')
			eq((W.ValidDest(W.CleanDest(text))), "Unknown", '"' .. text .. '"')
		end
		-- words of a driver's own never reach a rider: only the place's name, or the map's
		eq((W.ValidDest("best summons Stratholme ask me")), "Stratholme", "the place alone")
		eq((W.ValidDest("best summons ask me", 1423, 0.5, 0.5)), "Eastern Plaguelands", "the map's zone")
		eq((W.ValidDest("best summons Stratholme ask me", 1446, 0.7, 0.7)), "Tanaris", "a place among words, on a map where it is not")
		-- a place said by its name goes before the map (a crew's runner stands elsewhere than the summons)
		eq((W.ValidDest("Kargath", 1452, 0.5, 0.5)), "Kargath", "a known name, another map")
		eq((W.ValidDest("Strat", 1446, 0.7, 0.7)), "Stratholme", "a short name, another map")
	end)
end)

test("300 place names: each client finds every place by the name its own game gives it, typed whole or in part", function()
	G.with(function()
		local g, n = G.world(G.L.OTHER), G.tally()
		-- Two places of one name in a language cannot be told apart by it: the search gives both
		for _, lang in ipairs(G.L.OTHER) do
			for _, p in ipairs(g.H[lang].W.PLACES) do
				local W = g[p.side or "H"][lang].W -- (the search leaves out the other faction's towns)
				p = W.ExactPlace(p.name)
				local e = G.L.data(lang).places[p.name]
				if e and tostring(G.L.status(e)):find("^CONFIRMED") and not tostring(G.L.status(e)):find("flight node") then
					local own = G.L.text(e)
					local found = W.SearchPlaces(own)
					n:cell("search " .. lang, found[1] == p, "%s (%s): %s", own, p.name, found[1] and found[1].name or "nothing")
					n:cell("name " .. lang, W.ExactPlace(own) == p, "%s (%s): %s", own, p.name, W.ExactPlace(own) and W.ExactPlace(own).name or "nothing")
					n:cell("english " .. lang, W.SearchPlaces(p.name)[1] == p and W.ExactPlace(p.name) == p, "%s", p.name)
				end
			end
		end
		ok(n.wrong == 0, n:sum())
		ok(n.cells > 2000, "every language was asked: " .. n.cells)
		for _, c in ipairs({ { "ruRU", "Оргри", "Orgrimmar" }, { "koKR", "오그리", "Orgrimmar" }, { "zhCN", "斯坦索", "Stratholme" }, { "zhTW", "斯坦索", "Stratholme" },
			{ "deDE", "Östliche Pest", "Eastern Plaguelands" }, { "frFR", "Maleterres de l'e", "Eastern Plaguelands" }, { "esES", "Tierras de la Peste del E", "Eastern Plaguelands" } }) do
			local first = g.H[c[1]].W.SearchPlaces(c[2])[1]
			eq(first and first.name, c[3], c[1] .. ": " .. c[2] .. " typed in the search box")
		end
	end)
end)

test("300 place names: the names other languages send are those of the locale data, and none belongs to two places", function()
	local g = G.world({ "enUS" }, { side = "H" })
	local W = g.H.enUS.W
	local owner, n = {}, 0
	for _, lang in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR" }) do
		for _, p in ipairs(W.PLACES) do
			local e = G.L.data(lang).places[p.name]
			if e and tostring(G.L.status(e)):find("^CONFIRMED") then
				local text = W.CleanDest(G.L.text(e))
				local key = W.NormPlace(text)
				ok(owner[key] == nil or owner[key] == p.name, lang .. ": " .. text .. " is " .. tostring(owner[key]) .. " and " .. p.name)
				owner[key], n = p.name, n + 1
				eq(W.ExactPlace(text) and W.ExactPlace(text).name, p.name, lang .. ": " .. text .. " as it arrives in English")
			end
		end
	end
	ok(n > 350, "all of them: " .. n)
	-- what German and French players type for the towns: the names of the later game too, and what Wuber's own hint tells them to
	for text, place in pairs({ Unterstadt = "Undercity", Sturmwind = "Stormwind", Eisenschmiede = "Ironforge", Beutebucht = "Booty Bay", Ratschet = "Ratchet",
		Wegekreuz = "Crossroads", Cabestan = "Ratchet" }) do
		eq((W.PlaceFromWords(text, true) or {}).name, place ~= "Stormwind" and place ~= "Ironforge" and place or nil, text)
		eq((W.ValidDest(text)), place, text .. " said by a driver")
	end
	-- the hint in the search box names two places as the example (3.0.0: French and Portuguese only the second, so that it fits): typed in
	-- that client, they are those places
	for _, lang in ipairs(G.L.OTHER) do
		local pack, L = { Module = function() return {} end }, {}
		assert(loadfile(T.dir .. "/../Wuber/Locales/" .. lang .. ".lua"))("Wuber", pack)
		pack.LocalePacks[lang](L)
		local C = G.world({ lang }, { side = "H" }).H[lang].W
		local one, two = L["Search places (Undercity, Ratchet...)"]:gsub("（", "("):gsub("、", ","):gsub("…", "."):match("%((.-),%s*([^.]+)")
		if not one then two = L["Search places (Undercity, Ratchet...)"]:match("%(([^,.]+)%.") end
		if one or lang ~= "frFR" and lang ~= "ptBR" then eq((C.PlaceFromWords(one, true) or {}).name, "Undercity", lang .. ": " .. tostring(one)) end
		eq((C.PlaceFromWords(two, true) or {}).name, "Ratchet", lang .. ": " .. tostring(two))
	end
end)

test("300 place names: the game's area numbers in Core.Places are areas of that place's own names", function()
	local W = G.world({ "enUS" }, { side = "H" }).H.enUS.W
	local f = assert(io.open(T.dir .. "/../Wuber/Core/Places.lua", "rb"))
	local src = f:read("*a")
	f:close()
	local n = 0
	for place, ids in src:match("local AREAS = %[%[(.-)%]%]"):gmatch("([^;%d\n]+) ([%d ]+)") do
		ok(W.ExactPlace(place) and W.ExactPlace(place).name == place, place .. " is a place")
		for id in ids:gmatch("%d+") do
			local area = H.AREA_NAMES and H.AREA_NAMES[tonumber(id)] or dofile(T.dir .. "/lib/area_names.lua")[tonumber(id)]
			ok(area, "area " .. id .. " (" .. place .. ") is in tests/lib/area_names.lua")
			local p = W.PlaceNamed(area)
			eq(p and p.name, place, "area " .. id .. ", " .. area)
			n = n + 1
		end
	end
	ok(n > 150, "all of them: " .. n)
end)

test("300 place names: what riders ask for is counted for its place, in whatever language and words it was asked", function()
	local W = G.world({ "enUS" }, { side = "H" }).H.enUS.W
	for text, zone in pairs({ ["Maleterres de l'est Eastern Plag"] = "Eastern Plaguelands", ["stliche Pestlnder"] = "Eastern Plaguelands", ["Strat UD"] = "Eastern Plaguelands",
		["Stratholme - Service Entrance"] = "Eastern Plaguelands", ["Brachland"] = "The Barrens", ["Unterstadt"] = "Undercity", ["Fossoyeuse"] = "Undercity" }) do
		eq(W.BusyZones.ZoneOf(text), zone, text)
	end
	eq(W.BusyZones.ZoneOf("cheap gold here"), nil, "words of no place")
end)

test("300 place names: a zone in the player's own language is told in English to the rest of Wuber, never by its broken letters", function()
	G.with(function()
		local g = G.world(G.LANGS, { side = "H" })
		for _, lang in ipairs(G.LANGS) do
			local c = g.H[lang]
			for _, s in ipairs({ { 1423, "Eastern Plaguelands" }, { 1446, "Tanaris" }, { 1420, "Tirisfal Glades" }, { 2482, "Mount Hyjal" } }) do
				G.stand(c, { mapID = s[1], x = 0.9, y = 0.9, zone = s[2] })
				eq(c.W.ZoneHere(), s[2], lang .. ": the zone here")
				eq(c.W.PlaceOfMap(s[1]), s[2], lang .. ": by its map")
			end
			eq(c.W.PlaceLabel("Mount Hyjal"), G.L.mapName(lang, 2482, "Mount Hyjal"), lang .. ": Mount Hyjal by the client's own name")
		end
	end)
end)
