-- The arcane fx pack as the maintainer picked it: nine pieces, six from one pack and three from the
-- other. Fails if a chosen sheet or its generator is missing, if a sheet is not the exact file that was
-- picked (size and checksums), or if a sheet, generator or preview of a piece that was not picked is
-- present. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ROOT = T.dir .. "/../"
local FX = ROOT .. "Wuber/Media/fx/"

-- piece = { sheet, generator, preview, size, adler a, adler b, djb }
local CHOSEN = {
	{ "dimensional rift", "dimensional_rift.tga", "tools/fx/dimensional_rift_blend.py", "tools/fx_arcane_rift.gif", 1048594, 18973, 47749, 1382573410 },
	{ "wisp swarm", "wisp_swarm.tga", "tools/fx/wisp_swarm_blend.py", "tools/fx_arcane_wisps.gif", 524306, 32378, 46, 1146409629 },
	{ "title emblems (6 driver ranks)", "title_emblems.tga", "tools/fx/title_emblems_blend.py", "tools/fx_arcane_emblems.gif", 1048594, 61201, 38659, 435816182 },
	{ "arcane tether", "arcane_tether.tga", "tools/fx/arcane_tether_blend.py", "tools/fx_arcane_tether.gif", 524306, 36764, 5257, 366864593 },
	{ "hourglass of stars", "hourglass.tga", "tools/fx/hourglass_blend.py", "tools/fx_arcane_hourglass.gif", 524306, 9457, 30949, 698447830 },
	{ "portal key (bonus piece)", "portal_key.tga", "tools/fx/portal_key_blend.py", "tools/fx_arcane_key.gif", 524306, 37251, 43521, 1782454021 },
	{ "soul-shard crystal", "soulshard.tga", "tools/fx/soulshard_arcane_blend.py", "tools/fx_arcane_soulshard.gif", 524306, 26515, 64431, 1895290780 },
	{ "summoning circle", "summon.tga", "tools/fx/summon_arcane_blend.py", "tools/fx_arcane_summon.gif", 2097170, 886, 2761, 190902894 },
	{ "constellation ring", "constellation.tga", "tools/fx/constellation_arcane_blend.py", "tools/fx_arcane_constellation.gif", 262162, 36380, 36812, 1421791267 },
}

-- files of the versions that were not picked; none may be in the tree
local NOT_CHOSEN = {
	"Wuber/Media/fx/rift.tga", "Wuber/Media/fx/wisps.tga", "Wuber/Media/fx/titles.tga", "Wuber/Media/fx/tether.tga",
	"Wuber/Media/fx/stamp.tga", "Wuber/Media/fx/soul_shard.tga", "Wuber/Media/fx/summon_circle_build.tga",
	"Wuber/Media/fx/summon_circle_loop.tga", "Wuber/Media/fx/constellation_ring.tga",
	"tools/fx/rift_arcane_blend.py", "tools/fx/wisps_arcane_blend.py", "tools/fx/titles_arcane_blend.py",
	"tools/fx/tether_arcane_blend.py", "tools/fx/hourglass_arcane_blend.py", "tools/fx/stamp_arcane_blend.py",
	"tools/fx/soul_shard_blend.py", "tools/fx/summon_circle_blend.py", "tools/fx/constellation_ring_blend.py",
	"tools/fx_arcane_stamp.gif", "tools/fx_arcane_titles.gif", "tools/fx_arcane_shard.gif",
	"tools/fx_arcane_contact.png", "tools/fx_arcane_contact_r2.png",
}

local function sums(s)
	local a, b, h = 1, 0, 5381
	for i = 1, #s do
		local c = s:byte(i)
		a = (a + c) % 65521
		b = (b + a) % 65521
		h = (h * 33 + c) % 2147483647
	end
	return a, b, h
end

local function exists(path)
	local f = io.open(path, "rb")
	if f then f:close() return true end
	return false
end

test("arcane fx final pack: all 9 chosen pieces are present as the exact picked sheets, with generator and preview", function()
	eq(#CHOSEN, 9, "nine pieces listed")
	for _, p in ipairs(CHOSEN) do
		local name, sheet, gen, gif, size, a, b, h = p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8]
		local raw = T.readFile(FX .. sheet)
		ok(raw, name .. ": " .. sheet .. " present")
		if raw then
			eq(#raw, size, name .. ": " .. sheet .. " size")
			local ga, gb, gh = sums(raw)
			eq(ga, a, name .. ": " .. sheet .. " adler-a (the picked version)")
			eq(gb, b, name .. ": " .. sheet .. " adler-b (the picked version)")
			eq(gh, h, name .. ": " .. sheet .. " djb (the picked version)")
		end
		ok(exists(ROOT .. gen), name .. ": generator " .. gen .. " present")
		ok(exists(ROOT .. gif), name .. ": preview " .. gif .. " present")
	end
end)

test("arcane fx final pack: no sheet, generator or preview of a piece that was not picked", function()
	for _, path in ipairs(NOT_CHOSEN) do
		ok(not exists(ROOT .. path), path .. " must not be in the tree")
	end
end)
