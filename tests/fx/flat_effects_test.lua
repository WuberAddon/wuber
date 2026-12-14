-- The flat effects (2.6.0, the maintainer's approved preview): the coin in parts.tga and the portal mark, drawn by
-- tools/make_media.py. (2.6.5: the arrival, milestone and paid art became the after-dark moments; their checks are in
-- tests/fx/after_dark_test.lua, and the flat sheets' own checks left with the sheets.)
-- Every SHEETS entry in Wuber/FX/Effects.lua has its file with the stated size and a grid its books fit in; the
-- one-shots end dark; the frames show the flat pieces (violet disc, gold twin, white star, green tile, gold coin);
-- rows 0-191 of parts.tga are unchanged; the coin shower has 12 bigger coins and no rays; EFFECTS.paid plays
-- the paid book; arrival, milestone and paid are their flat book alone, timed to it; the portal mark's spiral
-- is the approved preview's (it trails an anticlockwise turn: the map pins turn it that way); arrival, its gold
-- twin, milestone and paid are drawn with BLEND on clear ground (real alpha), so they stay flat over bright
-- ground; tools/make_fx.py refuses to write the old sheets over them.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MEDIA = T.dir .. "/../Wuber/Media"
local SRC = T.readFile(T.dir .. "/../Wuber/FX/Effects.lua") or ""

local function tgaPixels(s, idLen, kind, w, h)
	local off, want = 18 + idLen, w * h * 4
	if kind == 2 then return #s == off + want and s:sub(off + 1, off + want) or nil end
	if kind ~= 10 then return nil end
	local out, len, pos, n = {}, 0, off + 1, #s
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
	return table.concat(out)
end

local function tga(path)
	local s = T.readFile(path)
	if not s or #s < 18 then return nil end
	local g = { s = s, idLen = s:byte(1), kind = s:byte(3), w = s:byte(13) + s:byte(14) * 256,
		h = s:byte(15) + s:byte(16) * 256, bpp = s:byte(17), desc = s:byte(18) }
	g.alphaBits = g.desc % 16
	g.topDown = math.floor(g.desc / 32) % 2 == 1
	g.px = tgaPixels(s, g.idLen, g.kind, g.w, g.h)
	g.full = g.px ~= nil and #g.px == g.w * g.h * 4
	return g
end

local function pixel(g, x, y)
	local row = g.topDown and y or (g.h - 1 - y)
	local off = (row * g.w + x) * 4
	local b, gr, r, a = g.px:byte(off + 1, off + 4)
	return r, gr, b, a
end

-- the SHEETS and BOOKS tables, read from the source text
local function sheets()
	local out, body = {}, SRC:match("\nlocal SHEETS = {(.-)\n}")
	for name, file, w, h, cell, cols, rest in (body or ""):gmatch("\n\t([%w_]+) = { file = \"([%w_]+)\", w = (%d+), h = (%d+), cell = (%d+), cols = (%d+)([^\n]*)") do
		out[name] = { file = file, w = tonumber(w), h = tonumber(h), cell = tonumber(cell), cols = tonumber(cols),
			y0 = tonumber(rest:match("y0 = (%d+)")) or 0, blend = rest:match('blend = "(%u+)"') }
	end
	return out
end
local function books()
	local out = {}
	for name, sheet, first, count, fps in SRC:gmatch("\n%s*([%w_]+) = { sheet = \"([%w_]+)\", first = (%d+), count = (%d+), fps = (%d+)") do
		out[name] = { sheet = sheet, first = tonumber(first), count = tonumber(count), fps = tonumber(fps) }
	end
	return out
end
local function effect(name)
	return SRC:match("\nEFFECTS%." .. name .. " = {(.-)\n}\n") or ""
end

-- mean alpha of one cell, and the colour at its centre
local function cellAlpha(g, sh, i)
	local x0, y0 = (i % sh.cols) * sh.cell, sh.y0 + math.floor(i / sh.cols) * sh.cell
	local sum, n = 0, 0
	for dy = 0, sh.cell - 1, 2 do
		for dx = 0, sh.cell - 1, 2 do
			local _, _, _, a = pixel(g, x0 + dx, y0 + dy)
			sum, n = sum + a, n + 1
		end
	end
	return sum / n
end
local function cellPixel(g, sh, i, fx, fy)
	local x0, y0 = (i % sh.cols) * sh.cell, sh.y0 + math.floor(i / sh.cols) * sh.cell
	return pixel(g, x0 + math.floor(fx * sh.cell), y0 + math.floor(fy * sh.cell))
end

local function load(sh)
	return tga(MEDIA .. "/fx/" .. sh.file .. ".tga")
end

test("flat fx: every SHEETS key has its file, at its size, 32-bit uncompressed, and its books fit the grid", function()
	local S, B, n = sheets(), books(), 0
	for name, sh in pairs(S) do
		n = n + 1
		local g = load(sh)
		ok(g, name .. ": Media/fx/" .. sh.file .. ".tga is on disk")
		if g then
			eq(g.w, sh.w, name .. " width")
			eq(g.h, sh.h, name .. " height")
			ok(g.kind == 2 or g.kind == 10, name .. " true-colour (uncompressed or RLE)")
			eq(g.bpp, 32, name .. " 32-bit")
			eq(g.alphaBits, 8, name .. " 8 alpha bits")
			ok(g.full, name .. " not truncated")
		end
	end
	ok(n >= 12, "the SHEETS table was read (" .. n .. " entries)")
	local nb = 0
	for name, b in pairs(B) do
		local sh = S[b.sheet]
		if sh then
			nb = nb + 1
			local cells = sh.cols * math.floor((sh.h - sh.y0) / sh.cell)
			ok(b.first + b.count <= cells, name .. ": frames " .. b.first .. "+" .. b.count .. " fit the " .. cells .. " cells of " .. b.sheet)
		end
	end
	ok(nb >= 4, "the BOOKS table was read (" .. nb .. " entries)")
end)

test("flat fx: the coin frames in parts.tga are a flat gold coin turning by width; rows 0-191 unchanged", function()
	local sh = sheets().coins
	local g = load(sh)
	local r, gr, b, a = cellPixel(g, sh, 0, 0.5, 0.3)
	ok(a > 200 and r > gr and gr > b, string.format("coin frame 0: gold face (%d,%d,%d,%d)", r, gr, b, a))
	local function litCols(i)
		local n = 0
		for dx = 0, sh.cell - 1 do
			local _, _, _, aa = pixel(g, (i % sh.cols) * sh.cell + dx, sh.y0 + sh.cell / 2)
			if aa > 128 then n = n + 1 end
		end
		return n
	end
	ok(litCols(2) < litCols(0) / 3, "frame 2 is edge-on: narrower than a third of frame 0 (" .. litCols(2) .. " vs " .. litCols(0) .. ")")
	ok(litCols(4) >= litCols(0) - 1, "frame 4 is face-on again")
	-- adler/djb over rows 0-191 (top-down), pinned from the sheet before the coin changed
	local A, Bv, H = 1, 0, 5381
	for y = 0, 191 do
		local row = g.topDown and y or (g.h - 1 - y)
		local off = row * g.w * 4
		for i = off + 1, off + g.w * 4 do
			local c = g.px:byte(i)
			A = (A + c) % 65521
			Bv = (Bv + A) % 65521
			H = (H * 33 + c) % 2147483647
		end
	end
	eq(A, 18067, "parts rows 0-191 adler-a")
	eq(Bv, 39281, "parts rows 0-191 adler-b")
	eq(H, 582467749, "parts rows 0-191 djb")
end)

test("flat fx: the portal mark is the violet disc with the approved preview's white spiral (it trails an anticlockwise turn)", function()
	local g = tga(MEDIA .. "/portal.tga")
	ok(g and g.w == 128 and g.h == 128 and g.full, "portal.tga 128x128, whole")
	if not g then return end
	for _, c in ipairs({ { 0, 0 }, { 127, 0 }, { 0, 127 }, { 127, 127 } }) do
		local _, _, _, a = pixel(g, c[1], c[2])
		eq(a, 0, "corner clear")
	end
	local k = 128 / 100
	-- the outer arm: the preview's spiral (not mirrored) passes (37, 33) of its 100 grid; the mirror would pass (63, 33)
	local r, gr, b, a = pixel(g, math.floor(37 * k), math.floor(33 * k))
	ok(a > 240 and r > 235 and gr > 235 and b > 235, string.format("white arm at (37,33) (%d,%d,%d,%d)", r, gr, b, a))
	r, gr, b, a = pixel(g, math.floor(63 * k), math.floor(33 * k))
	ok(a > 240 and b > r and r > gr, string.format("violet disc at (63,33), no arm there (%d,%d,%d,%d)", r, gr, b, a))
end)

test("flat fx: tools/make_fx.py refuses to write the old sheets over the flat ones (only --gold, --arcane may run)", function()
	local py = T.readFile(T.dir .. "/../tools/make_fx.py") or ""
	local main = py:match("\ndef main%(%):(.-)\nif __name__") or ""
	ok(main ~= "", "control: main() found")
	local guard = main:find("refuse_flat", 1, true)
	local crown = main:find('print("crown"', 1, true)
	ok(guard and crown and guard < crown, "main() calls the guard before it draws anything")
	ok(py:find("def refuse_flat", 1, true) and py:find("sys.exit(2)", 1, true), "the guard exits 2 with a message")
	ok(py:find("FLAT_SHEETS", 1, true), "the guard names the flat sheets it protects")
end)
