-- (3.0.0) Every place of W.PLACES x every language of the game: what a driver standing there says, and what riders in English, in the
-- driver's language and in a third one read of it, with the map and position of a beacon and without (the lists of others carry
-- none). Not one "Unknown", not one wrong place. The spots: tests/lib/place_grid.lua. Drivers with an older Wuber:
-- place_grid_old_test.lua. The names in each language: tests/lib/locales.
-- WUBER_GRID_FROM=<tag or commit> runs the same grid on that Wuber instead (how many cells were wrong before).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local FROM = os.getenv("WUBER_GRID_FROM")
local dir = FROM and assert(dofile(T.dir .. "/lib/release_dir.lua")(T)(FROM))

local HALVES = { { 1, 5 }, { 6, 10 } }
for h, half in ipairs(HALVES) do
	test("300 place grid: every place in every language reads right, driver and rider (" .. h .. " of 2)", function()
		G.with(function()
			local langs = {}
			for i = half[1], half[2] do langs[#langs + 1] = G.LANGS[i] end
			local ask = { unpack(langs) }
			if h == 2 then ask[#ask + 1] = "enUS" end
			local g = G.world(ask, { dir = dir })
			local en = g.H.enUS
			local spots = G.spots(en.W, FROM)
			ok(#spots > 400, "the grid has its spots: " .. #spots)
			local n = G.tally()
			if FROM then n.all = function(kind, where) io.write(kind, "\t", where, "\n") end end
			for i, lang in ipairs(langs) do
				local third = langs[i % #langs + 1]
				for _, s in ipairs(spots) do
					local d = g[s.side][lang]
					local name, f = G.drive(d, s)
					local at = s.want .. ", " .. s.how
					n:cell("driver " .. lang, name == s.want, "%s: %s", at, tostring(name))
					for _, to in ipairs({ "enUS", lang, third }) do
						if to ~= "enUS" or lang ~= "enUS" or third ~= to then
							local r = g[s.side][to]
							local got = G.read(r, f)
							n:cell("rider of a driver in " .. lang, got == s.want or (not f[2] and got == s.bare) or (not f[2] and not s.bare and got == "Unknown"),
								"%s: rider %s reads %q (%s) as %s", at, to, tostring(f[1]), tostring(f[2]), got)
							got = G.read(r, f, true)
							n:cell("list of a driver in " .. lang, got == s.bare or (not s.bare and got == "Unknown"), "%s: rider %s reads %q as %s", at, to, tostring(f[1]), got)
						end
					end
				end
			end
			if FROM then print("GRID " .. FROM .. ": " .. n.wrong .. " of " .. n.cells) end
			ok(n.wrong == 0, n:sum())
		end)
	end)
end
