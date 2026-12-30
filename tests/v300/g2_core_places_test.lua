-- 3.0.0: a place said in another language among other words, and the flight point a rider's own way is measured from.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)

test("v300 places: a name with letters outside ASCII is known among other words, in every language Latin letters are written in", function()
	local w = T.newWorld()
	local W = T.rider(w, "Pat Rider", {}).W
	T.settle(w)
	for text, want in pairs({ ["Düsterbruch Ost"] = "Dire Maul", ["Monastère écarlate Cath"] = "Scarlet Monastery", ["Bahía del Botín docks"] = "Booty Bay",
		["Sommet d'Éternité gate"] = "Summit of Eternity", ["Sertões Norte"] = "The Barrens" }) do
		local p = W.PlaceNamed(text)
		eq(p and p.name, want, text)
	end
	local n = 0
	for _, lang in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR" }) do
		local L = dofile(H.root .. "/tests/lib/locales/" .. lang .. ".lua")
		for _, part in ipairs({ "maps", "places", "subzones" }) do
			for _, e in pairs(L[part] or {}) do
				local name = type(e) == "table" and e[1] or e
				local p = type(name) == "string" and name:find("[\195]") and W.ExactPlace(name)
				-- (a town of one word, or of one behind an article, is left alone among other words)
				if p and not (p.kind == "town" and not W.PlaceWords(name):gsub("^%a%a%a? ", ""):find(" ")) then
					n = n + 1
					local q = W.PlaceNamed(name .. " xx")
					eq(q and q.name, p.name, lang .. ": " .. name)
				end
			end
		end
	end
	ok(n > 40, "names looked at: " .. n)
	T.clean(w)
end)

test("v300 places: one word of another language is still no town, and a word in other letters is not passed over", function()
	local w = T.newWorld()
	local W = T.rider(w, "Pat Rider", {}).W
	T.settle(w)
	for _, text in ipairs({ "Spulcre xx", "Sépulcre xx", "в Trinquete xx", "Croisée xx" }) do eq(W.PlaceNamed(text), nil, text) end
	T.clean(w)
end)

test("v300 places: a rider's own way to any place ends at a flight point that a flight goes to", function()
	G.with(function() for _, side in ipairs({ "Horde", "Alliance" }) do
		local w = T.newWorld()
		local r = T.rider(w, nil, { spot = side == "Horde" and "Undercity" or "Stormwind", faction = side })
		T.settle(w)
		local W, s, asked = r.W, side == "Horde" and "H" or "A", {}
		W.FlightKnown = setmetatable({ Gaps = function() return { perContinent = { [0] = { checked = true }, [1] = { checked = true } } } end,
			Is = function(id) asked[#asked + 1] = id return true end }, { __index = W.FlightKnown })
		local n, at = 0, W.FLY.TaxiData().at
		for _, p in ipairs(W.PLACES) do
			asked = {}
			local own = W.OwnWay(p.name)
			if own and own.state == "known" and not at[W.NormPlace(p.name)] then
				n = n + 1
				ok(W.FLY.Linked(asked[1], s), side .. ", " .. p.name .. ": flight point " .. tostring(asked[1]))
			end
			if own and side == "Alliance" and p.name == "Gnomeregan" then eq(asked[1], 6, "Gnomeregan: Ironforge") end
		end
		ok(n > 10, side .. ": places looked at: " .. n)
		T.clean(w)
	end end)
end)
