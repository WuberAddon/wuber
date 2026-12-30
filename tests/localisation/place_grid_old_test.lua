-- (3.0.0) The grid of place_grid_test.lua with older copies of Wuber, whole and unchanged (their release tags), on one side:
--   an older driver in every language at every place: a rider of today reads that place from the text, the map and the position;
--   a driver of today: an older rider never reads anything worse than from a driver of the rider's own version at the same spot.
-- And the words a driver sends in two languages at once, cut at 32 bytes (a French client's zone texts), and in one other language
-- with no map (the lists others pass on). A place is only ever told as itself, as the zone it is in, or not at all.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

local function letters(text) return (tostring(text or ""):lower():gsub("[^a-z]", "")) end
for _, tag in ipairs({ "v2.9.9", "v2.9.6", "v2.6.5" }) do
	test("300 place grid, older copies: " .. tag .. " in every language, as the driver and as the rider", function()
		local dir, why = release(tag)
		if not dir then return T.pending and T.pending(why) or ok(false, why) end
		G.with(function()
			local new, old = G.world(G.LANGS), G.world(G.LANGS, { dir = dir })
			local spots = G.spots(new.H.enUS.W)
			local n = G.tally()
			for i, lang in ipairs(G.LANGS) do
				local third = G.LANGS[i % #G.LANGS + 1]
				for _, s in ipairs(spots) do
					local at = s.want .. ", " .. s.how
					local zone = s.place.zone or s.want
					local _, fo = G.drive(old[s.side][lang], s)
					local _, fn = G.drive(new[s.side][lang], s)
					local said = letters(fo[1])
					local nothing = said == "" or said == "unknown" or said == "halls" or said == "cave" -- (no letter of it travelled, or only its map's name)
					local far = not fo[2] or s.how == "inside, on its own map" -- (the older driver does not say which door it went in by)
						or (tag == "v2.6.5" and s.want == "Light's Hope Chapel") -- (its pin was elsewhere then: the driver says the zone)
					local function around(name) return name == s.bare or name == zone or name == s.zone end
					-- an older driver, a rider of today
					for _, to in ipairs({ "enUS", third }) do
						local got = G.read(new[s.side][to], fo)
						n:cell("a " .. tag .. " driver in " .. lang, got == s.want or (far and around(got)) or (not fo[2] and nothing and got == "Unknown"),
							"%s: rider %s reads %q (%s) as %s", at, to, tostring(fo[1]), tostring(fo[2]), got)
						got = G.read(new[s.side][to], fo, true)
						n:cell("a list with a " .. tag .. " driver in " .. lang, got == s.want or around(got) or (nothing and got == "Unknown"),
							"%s: rider %s reads %q as %s", at, to, tostring(fo[1]), got)
					end
					-- an older rider, a driver of today against one of the rider's own version
					-- (or what an English driver of that version has always said there: 2.9.9 told a new dungeon by its name only in
					-- Russian, Korean and Chinese, where 2.9.6 read "Unknown")
					local _, fe = G.drive(old[s.side].enUS, s)
					for _, to in ipairs({ "enUS", lang }) do
						local r = old[s.side][to]
						local own, map = r.W.CleanDest(G.L.place(to, s.zone)), T.H.MAPS[s.place.mapID or 0]
						local ground = map and r.W.CleanDest(G.L.place(to, map[1])) -- ("Riverglades": that copy knows the zone by its map only)
						local function rank(name)
							if name == s.want then return 3 end
							if name == s.bare or name == zone or name == s.zone or (own ~= "" and name == own) or name == ground then return 2 end
							return name == "Unknown" and 1 or 0
						end
						for _, bare in ipairs({ false, true }) do
							local was, is = G.read(r, fo, bare), G.read(r, fn, bare)
							n:cell("a " .. tag .. " rider in " .. to, rank(is) >= rank(was) or is == G.read(r, fe, bare), "%s: a driver in %s said %q, read %s; now says %q, read %s%s", at, lang,
								tostring(fo[1]), was, tostring(fn[1]), is, bare and " (a list)" or "")
						end
					end
				end
			end
			ok(n.wrong == 0, n:sum())
		end)
	end)
end

test("300 place grid, older copies: a zone said in another language, alone or with its English name, cut on the way", function()
	G.with(function()
		local g = G.world({ "enUS", "deDE", "ruRU" }, { side = "H" })
		local n, told = G.tally(), 0
		for _, p in ipairs(g.H.enUS.W.PLACES) do
			if p.kind ~= "town" then
				local name = G.text(p.name)
				for _, lang in ipairs(G.L.OTHER) do
					local own = G.L.place(lang, name)
					local texts = { own, own .. " (" .. name .. ")", own .. " " .. name, name .. " (" .. own .. ")" }
					for _, text in ipairs(texts) do
						for to, r in pairs(g.H) do
							local W = r.W
							local sent = W.CleanDest(text)
							local got = W.ValidDest(sent)
							told = told + (got == p.name and 1 or 0)
							local none = letters(sent) == "" or (#sent >= 30 and got == "Unknown")
							n:cell("text of " .. lang, got == p.name or got == p.zone or (none and got == "Unknown"), "%q read in %s as %s, not %s", sent, to, got, p.name)
							local map = p.mapID
							if p.kind == "zone" then
								got = W.PlaceFromBeacon((W.ValidDest(sent, map, 0.5, 0.5)), map, 0.5, 0.5)
								local free = W.PlaceAt(map, 0.5, 0.5) == nil and not W.TownNear(W.WorldPos(map, 0.5, 0.5))
								if free then n:cell("text of " .. lang .. " with its map", got == p.name, "%q read in %s as %s, not %s", sent, to, got, p.name) end
							end
						end
					end
				end
			end
		end
		ok(n.wrong == 0, n:sum())
		ok(told > 5000, "most are told by the text alone: " .. told .. " of " .. n.cells)
	end)
end)
