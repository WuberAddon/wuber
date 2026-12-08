-- The arcane fx pack as the maintainer picked it: nine pieces, six from one pack and three from the
-- other; two of them (the arcane tether and the constellation ring) left the addon in 2.6.0 (D3), seven stay. Fails if a chosen sheet or its generator is missing, if a sheet is not the exact file that was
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
	-- (2.6.0) the title emblems are the flat phone medals now, drawn by tools/make_media.py
	{ "title emblems (6 driver ranks)", "title_emblems.tga", "tools/make_media.py", "tools/fx_arcane_emblems.gif", 1048594, 63700, 31310, 473671769 },
	{ "hourglass of stars", "hourglass.tga", "tools/fx/hourglass_blend.py", "tools/fx_arcane_hourglass.gif", 524306, 9457, 30949, 698447830 },
	{ "portal key (bonus piece)", "portal_key.tga", "tools/fx/portal_key_blend.py", "tools/fx_arcane_key.gif", 524306, 37251, 43521, 1782454021 },
	{ "soul-shard crystal", "soulshard.tga", "tools/fx/soulshard_arcane_blend.py", "tools/fx_arcane_soulshard.gif", 524306, 26515, 64431, 1895290780 },
	{ "summoning circle", "summon.tga", "tools/fx/summon_arcane_blend.py", "tools/fx_arcane_summon.gif", 2097170, 886, 2761, 190902894 },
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

local function tgaUncompressed(s)
	if not s or #s < 18 then return nil end
	if s:byte(3) == 2 then return s end
	if s:byte(3) ~= 10 then return nil end
	local w, h, idLen = s:byte(13) + s:byte(14) * 256, s:byte(15) + s:byte(16) * 256, s:byte(1)
	local want, out, len, pos, n = w * h * 4, {}, 0, 19 + idLen, #s
	while len < want and pos <= n do
		local b = s:byte(pos)
		pos = pos + 1
		local run = b >= 128
		local cnt = (run and (b - 128) or b) + 1
		if run then
			local p = s:sub(pos, pos + 3)
			if #p < 4 then return nil end
			pos = pos + 4
			for _ = 1, cnt do out[#out + 1] = p end
		else
			local bytes = cnt * 4
			local chunk = s:sub(pos, pos + bytes - 1)
			if #chunk < bytes then return nil end
			pos = pos + bytes
			out[#out + 1] = chunk
		end
		len = len + cnt * 4
	end
	if len ~= want then return nil end
	return s:sub(1, 2) .. string.char(2) .. s:sub(4, 18 + idLen) .. table.concat(out)
end

test("arcane fx final pack: all 7 chosen pieces still in the addon are present as the exact picked sheets, with generator and preview", function()
	eq(#CHOSEN, 7, "seven pieces listed (the tether and the constellation ring left the addon in 2.6.0)")
	for _, p in ipairs(CHOSEN) do
		local name, sheet, gen, gif, size, a, b, h = p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8]
		local raw = tgaUncompressed(T.readFile(FX .. sheet))
		ok(raw, name .. ": " .. sheet .. " present and decodes")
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
