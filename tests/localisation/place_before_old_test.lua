-- (3.0.0) What a crew window of today tells an older one about where it stands (W.PlaceBefore), at the dungeons that are new in 3.0.0:
-- the very words the older copy has for that spot, in every language of the game, or one place would be two stations to it. The older
-- copies are the releases themselves (tests/lib/release_dir.lua). Outside its doors only: no crew summons from inside a dungeon.
-- lua5.1 tests/run.lua "300 place before"
local T = ...
local test, ok = T.test, T.ok
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

for _, tag in ipairs({ "v2.9.11", "v2.9.6", "v2.8.2" }) do
	test("300 place before: at a dungeon that is new in 3.0.0 an older mate is told what " .. tag .. " reads there, in every language", function()
		local dir, why = release(tag)
		if not dir then return T.pending and T.pending(why) or ok(false, why) end
		G.with(function()
			local new, old = G.world(G.LANGS), G.world(G.LANGS, { dir = dir })
			local n, doors = G.tally(), {}
			for _, s in ipairs(G.spots(new.H.enUS.W)) do
				if s.place.since == "3.0.0" and s.place.kind == "dungeon" and not s.how:find("^inside") then
					doors[s.want] = true
					for _, lang in ipairs(G.LANGS) do
						local a, b = new[s.side][lang], old[s.side][lang]
						G.stand(a, s) G.stand(b, s)
						local said, own = a.W.PlaceBefore(tag ~= "v2.9.11"), b.W.DestHere()
						n:cell(lang, b.W.SamePlace(b.W.CleanDest(said), own), "%s, %s: told %q, it reads %q", s.want, s.how, tostring(said), tostring(own))
					end
				end
			end
			local count = 0
			for _ in pairs(doors) do count = count + 1 end
			T.eq(count, 3, "control: the three new dungeons")
			ok(n.cells >= 60, "control: " .. n.cells .. " spots")
			ok(n.wrong == 0, n:sum())
		end)
	end)
end
