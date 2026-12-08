-- The flat effects (2.6.0, the maintainer's approved preview): the arrival burst and its gold twin, the milestone
-- pop, the coin in parts.tga, the new paid flash and the portal mark, all drawn by tools/make_media.py.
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
	ok(n >= 18, "the SHEETS table was read (" .. n .. " entries)")
	local nb = 0
	for name, b in pairs(B) do
		local sh = S[b.sheet]
		if sh then
			nb = nb + 1
			local cells = sh.cols * math.floor((sh.h - sh.y0) / sh.cell)
			ok(b.first + b.count <= cells, name .. ": frames " .. b.first .. "+" .. b.count .. " fit the " .. cells .. " cells of " .. b.sheet)
		end
	end
	ok(nb >= 10, "the BOOKS table was read (" .. nb .. " entries)")
end)

test("flat fx: the paid flash is wired (SHEETS.paid, BOOKS.paid, the book in EFFECTS.paid)", function()
	local sh, b = sheets().paid, books().paid
	ok(sh, "SHEETS.paid")
	if sh then
		eq(sh.file, "paid") eq(sh.w, 512) eq(sh.h, 512) eq(sh.cell, 128) eq(sh.cols, 4) eq(sh.blend, "BLEND")
	end
	ok(b, "BOOKS.paid")
	if b then eq(b.sheet, "paid") eq(b.first, 0) eq(b.count, 16) eq(b.fps, 20) end
	ok(effect("paid"):find('kind = "book", book = "paid"', 1, true), "EFFECTS.paid plays the paid book")
end)

test("flat fx: the coin shower has 12 bigger coins and no ray layer", function()
	local body = effect("coins")
	ok(body ~= "", "EFFECTS.coins found")
	local n = tonumber(body:match('part = "coin", n = (%d+)'))
	eq(n, 12, "12 coins (was 30)")
	ok(not body:find('part = "rays"', 1, true), "no rays layer")
	local lo = tonumber(body:match('part = "coin".-size = { ([%d%.]+),'))
	ok(lo and lo > 0.11, "the smallest coin is bigger than the old largest (0.11), got " .. tostring(lo))
end)

test("flat fx: the one-shots fade out (last frame near clear) and show art early on", function()
	local S, B = sheets(), books()
	for _, name in ipairs({ "arrival", "arrival_gold", "milestone", "paid" }) do
		local sh, b = S[name], B[name]
		local g = sh and load(sh)
		ok(g and b, name .. " sheet and book")
		if g and b then
			local last = cellAlpha(g, sh, b.first + b.count - 1)
			ok(last < 4, string.format("%s last frame mean alpha %.2f < 4", name, last))
			local peak = 0
			for i = b.first, b.first + math.floor(b.count / 2) do peak = math.max(peak, cellAlpha(g, sh, i)) end
			ok(peak > 20, string.format("%s has art in its first half (peak mean alpha %.1f)", name, peak))
		end
	end
end)

test("flat fx: the frames show the flat pieces (violet disc, gold twin, white star, green tile)", function()
	local S = sheets()
	local g = load(S.arrival)
	-- (the preview's discs and tiles fade from the first frame on, as its CSS keyframes do in the browser)
	local r, gr, b, a = cellPixel(g, S.arrival, 3, 0.5, 0.36)
	ok(a > 180 and b > r and r > gr, string.format("arrival frame 3: violet disc above the centre (%d,%d,%d,%d)", r, gr, b, a))
	g = load(S.arrival_gold)
	r, gr, b, a = cellPixel(g, S.arrival_gold, 3, 0.5, 0.36)
	ok(a > 180 and r > b, string.format("arrival_gold frame 3: gold (%d,%d,%d,%d)", r, gr, b, a))
	g = load(S.milestone)
	r, gr, b, a = cellPixel(g, S.milestone, 1, 0.5, 0.5)
	ok(a > 150 and r > 230 and gr > 230 and b > 230, string.format("milestone frame 1: the white star at the centre (%d,%d,%d,%d)", r, gr, b, a))
	g = load(S.paid)
	r, gr, b, a = cellPixel(g, S.paid, 2, 0.42, 0.42)
	ok(a > 150 and gr > r and gr > b, string.format("paid frame 2: the green tile (%d,%d,%d,%d)", r, gr, b, a))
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
		local off = 18 + g.idLen + row * g.w * 4
		for i = off + 1, off + g.w * 4 do
			local c = g.s:byte(i)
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
	ok(g and g.w == 256 and g.h == 256 and g.full, "portal.tga 256x256, whole")
	if not g then return end
	for _, c in ipairs({ { 0, 0 }, { 255, 0 }, { 0, 255 }, { 255, 255 } }) do
		local _, _, _, a = pixel(g, c[1], c[2])
		eq(a, 0, "corner clear")
	end
	local k = 256 / 100
	-- the outer arm: the preview's spiral (not mirrored) passes (37, 33) of its 100 grid; the mirror would pass (63, 33)
	local r, gr, b, a = pixel(g, math.floor(37 * k), math.floor(33 * k))
	ok(a > 240 and r > 235 and gr > 235 and b > 235, string.format("white arm at (37,33) (%d,%d,%d,%d)", r, gr, b, a))
	r, gr, b, a = pixel(g, math.floor(63 * k), math.floor(33 * k))
	ok(a > 240 and b > r and r > gr, string.format("violet disc at (63,33), no arm there (%d,%d,%d,%d)", r, gr, b, a))
end)

test("flat fx: arrival, milestone and paid are the flat book alone (no glow, ring, flare, rays, runes or particle layers), timed to the book", function()
	local B = books()
	for _, name in ipairs({ "arrival", "milestone", "paid" }) do
		local body = effect(name)
		ok(body ~= "", "EFFECTS." .. name .. " found")
		ok(body:find('kind = "book", book = "' .. name .. '"', 1, true), name .. " plays its flat book")
		for _, part in ipairs({ "glow", "ring", "flare", "rays", "runes", "mote", "spark", "star", "twinkle", "coin" }) do
			ok(not body:find('part = "' .. part .. '"', 1, true), name .. ": no " .. part .. " layer")
		end
		ok(not body:find('kind = "sprite"', 1, true), name .. ": no sprite layer")
		ok(not body:find('kind = "burst"', 1, true), name .. ": no burst layer")
		local dur, b = tonumber(body:match("dur = ([%d%.]+)")), B[name]
		ok(dur and b and math.abs(dur - b.count / b.fps) < 0.001,
			name .. " lasts as long as its book (" .. tostring(dur) .. " s vs " .. tostring(b and b.count / b.fps) .. " s)")
	end
	-- the founder's gold arrival is built from EFFECTS.arrival, so it is flat too
	ok(SRC:find("EFFECTS.arrival_gold = goldOf(EFFECTS.arrival)", 1, true), "arrival_gold follows arrival")
end)

-- BLEND over a ground colour (straight alpha), and ADD as the game draws it, for one pixel
local function over(r, gr, b, a, ground, mode)
	local k = a / 255
	if mode == "ADD" then
		return math.min(255, ground[1] + r * k), math.min(255, ground[2] + gr * k), math.min(255, ground[3] + b * k)
	end
	return r * k + ground[1] * (1 - k), gr * k + ground[2] * (1 - k), b * k + ground[3] * (1 - k)
end
local SNOW = { 235, 235, 240 } -- a bright ground (snow, a lit wall)

test("flat fx: arrival, arrival_gold, milestone and paid draw with BLEND on clear ground (real alpha)", function()
	local S, B = sheets(), books()
	for _, name in ipairs({ "arrival", "arrival_gold", "milestone", "paid" }) do
		local sh, b = S[name], B[name] or B[name:gsub("_gold$", "")]
		ok(sh, name .. " sheet")
		if sh then
			eq(sh.blend, "BLEND", name .. " is drawn with BLEND, like the badges and coins")
			local g = load(sh)
			if g and b then
				local clearCorners, soft, solid = true, 0, 0
				for i = b.first, b.first + b.count - 1 do
					for _, c in ipairs({ { 0.02, 0.02 }, { 0.97, 0.02 }, { 0.02, 0.97 }, { 0.97, 0.97 } }) do
						local _, _, _, a = cellPixel(g, sh, i, c[1], c[2])
						if a ~= 0 then clearCorners = false end
					end
					for fy = 0.1, 0.9, 0.05 do
						local _, _, _, a = cellPixel(g, sh, i, 0.5, fy)
						if a > 0 and a < 255 then soft = soft + 1 end
						if a > 180 then solid = solid + 1 end
					end
				end
				ok(clearCorners, name .. ": every frame's corners are clear (alpha 0), not painted black")
				ok(soft > 0, name .. ": soft edges (alpha between 0 and 255)")
				ok(solid > 0, name .. ": solid art (alpha over 180)")
			end
		end
	end
end)

test("flat fx: over a bright ground the flat art keeps its colour (BLEND), where ADD washes it white", function()
	local S = sheets()
	local function at(name, i, fx, fy)
		local g = load(S[name])
		return cellPixel(g, S[name], i, fx, fy)
	end
	-- the violet disc of the arrival
	local r, gr, b, a = at("arrival", 3, 0.5, 0.36)
	local R, G, Bc = over(r, gr, b, a, SNOW, "BLEND")
	ok(Bc - G > 60 and R - G > 20, string.format("arrival disc over snow stays violet (%d,%d,%d)", R, G, Bc))
	local AR, AG, AB = over(r, gr, b, a, SNOW, "ADD")
	ok(math.min(AR, AG, AB) > 230, string.format("control: ADD would wash it white (%d,%d,%d)", AR, AG, AB))
	-- the founder's gold disc
	r, gr, b, a = at("arrival_gold", 3, 0.5, 0.36)
	R, G, Bc = over(r, gr, b, a, SNOW, "BLEND")
	ok(R - Bc > 60, string.format("gold disc over snow stays gold (%d,%d,%d)", R, G, Bc))
	-- the green tile of the paid flash
	r, gr, b, a = at("paid", 2, 0.42, 0.42)
	R, G, Bc = over(r, gr, b, a, SNOW, "BLEND")
	ok(G - R > 40 and G - Bc > 40, string.format("paid tile over snow stays green (%d,%d,%d)", R, G, Bc))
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
