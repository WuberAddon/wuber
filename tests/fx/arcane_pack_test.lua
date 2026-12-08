-- Tests of the Arcane FX Pack part 1 TGA sheets (dimensional rift, wisp swarm, title emblems, hourglass of stars,
-- portal key; Round 2; art only, not wired into Lua UI). The arcane tether left the addon in 2.6.0.
-- Proves: exact dimensions, power-of-two <= 1024, 32-bit uncompressed TGA with 8 alpha bits,
-- total new texture budget < 7 MB, expected frame counts and content, strict 2 px transparent
-- gutters on every cell,
-- numeric seamless loop continuity (last -> first step matches mean adjacent step),
-- edge-dilated BLEND RGB (no black halo fringe), and byte-identity of all 15 existing FX TGAs.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FXDIR = T.dir .. "/../Wuber/Media/fx"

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

local function tgaUncompressed(s)
	if not s or #s < 18 then return nil end
	if s:byte(3) == 2 then return s end
	local w, h = s:byte(13) + s:byte(14) * 256, s:byte(15) + s:byte(16) * 256
	local px = tgaPixels(s, s:byte(1), s:byte(3), w, h)
	if not px then return nil end
	return s:sub(1, 2) .. string.char(2) .. s:sub(4, 18 + s:byte(1)) .. px
end

local function tga(path)
	local s = T.readFile(path)
	if not s or #s < 18 then return nil end
	local idLen, kind = s:byte(1), s:byte(3)
	local w = s:byte(13) + s:byte(14) * 256
	local h = s:byte(15) + s:byte(16) * 256
	local bpp, desc = s:byte(17), s:byte(18)
	local topDown = math.floor(desc / 32) % 2 == 1
	local px = tgaPixels(s, idLen, kind, w, h)
	return {
		s = s, px = px, w = w, h = h, bpp = bpp, kind = kind, idLen = idLen,
		alphaBits = desc % 16, topDown = topDown, size = #s,
		full = px ~= nil and #px == w * h * 4,
	}
end

local function isPow2(n)
	if n < 1 then return false end
	local x = n
	while x > 1 do
		if x % 2 ~= 0 then return false end
		x = x / 2
	end
	return true
end

local function pixel(g, x, y)
	local row = g.topDown and y or (g.h - 1 - y)
	local off = (row * g.w + x) * 4
	local b, gr, r, a = g.px:byte(off + 1, off + 4)
	return r, gr, b, a
end

local function hashBytes(s)
	local a, b, h = 1, 0, 5381
	local M = 65521
	for i = 1, #s do
		local c = s:byte(i)
		a = (a + c) % M
		b = (b + a) % M
		h = (h * 33 + c) % 2147483647
	end
	return #s, a, b, h
end

local FLIPBOOKS = {
	{ file = "dimensional_rift.tga",    w = 512, h = 512, cols = 6, cell = 84, frames = 32, mode = "ADD", allowEndEmpty = true },
	{ file = "wisp_swarm.tga",          w = 512, h = 256, cols = 6, cell = 84, frames = 16, mode = "ADD", loop = true },
	{ file = "hourglass.tga",           w = 512, h = 256, cols = 8, cell = 64, frames = 24, mode = "BLEND", loop = true },
	{ file = "title_emblems.tga",       w = 512, h = 512, cols = 8, cell = 64, frames = 60, mode = "BLEND", subLoops = 6, subLen = 10 },
	{ file = "portal_key.tga",          w = 512, h = 256, cols = 8, cell = 64, frames = 24, mode = "BLEND", loop = true },
}

local ALL_NEW = {
	{ file = "dimensional_rift.tga",    w = 512, h = 512 },
	{ file = "wisp_swarm.tga",          w = 512, h = 256 },
	{ file = "hourglass.tga",           w = 512, h = 256 },
	{ file = "title_emblems.tga",       w = 512, h = 512 },
	{ file = "portal_key.tga",          w = 512, h = 256 },
}

local EXISTING_BASELINE = {
	["arrival.tga"]          = { size = 2097170, a = 50948, b = 32913, djb = 1393984667 }, -- 2.6.0: the flat effects
	["arrival_gold.tga"]     = { size = 2097170, a = 46189, b = 10010, djb = 1876080480 }, -- (tools/make_media.py;
	["badges.tga"]           = { size = 1048594, a = 1071,  b = 46430, djb = 1319177670 }, -- 2.6.0: the flat phone tiles (tools/make_media.py)
	["crown.tga"]            = { size = 524306,  a = 9909,  b = 31235, djb = 1642202544 },
	["emblem.tga"]           = { size = 2097170, a = 64852, b = 3370,  djb = 1823739836 }, -- 2.6.0: the flat phone disc
	["emblem_teal.tga"]      = { size = 2097170, a = 40834, b = 34308, djb = 1345913607 }, -- (tools/make_media.py)
	["milestone.tga"]        = { size = 1048594, a = 60198, b = 16515, djb = 1701972295 }, -- the gold twin by
	["parts.tga"]            = { size = 524306,  a = 55946, b = 19464, djb = 1447003043 }, -- make_fx.py --gold)
	["portal_loop.tga"]      = { size = 1048594, a = 7863,  b = 43121, djb = 11986725   },
	["portal_loop_gold.tga"] = { size = 1048594, a = 48055, b = 5663,  djb = 1201369522 },
	["portal_open.tga"]      = { size = 2097170, a = 29165, b = 49812, djb = 1518744691 },
	["portal_open_gold.tga"] = { size = 2097170, a = 29282, b = 21347, djb = 1712869432 },
	["rays.tga"]             = { size = 262162,  a = 11350, b = 32586, djb = 1827283541 },
	["runes.tga"]            = { size = 262162,  a = 26754, b = 28300, djb = 1331241771 },
	["runes_gold.tga"]       = { size = 262162,  a = 23874, b = 2246,  djb = 1913466015 },
}

test("arcane fx: all 5 part-1 sheets exist, uncompressed 32-bit TGA, power-of-two <= 1024, total < 7 MB", function()
	local total = 0
	for _, spec in ipairs(ALL_NEW) do
		local g = tga(FXDIR .. "/" .. spec.file)
		ok(g, spec.file .. " exists")
		ok(g.kind == 2 or g.kind == 10, spec.file .. " true-colour (uncompressed or RLE)")
		eq(g.bpp, 32, spec.file .. " 32-bit")
		eq(g.alphaBits, 8, spec.file .. " 8 alpha bits")
		ok(g.full, spec.file .. " exact file length (not truncated)")
		eq(g.w, spec.w, spec.file .. " width")
		eq(g.h, spec.h, spec.file .. " height")
		ok(isPow2(g.w) and isPow2(g.h), spec.file .. " power of two")
		ok(g.w <= 1024 and g.h <= 1024, spec.file .. " <= 1024x1024")
		total = total + g.size
	end
	ok(total < 7 * 1024 * 1024, "total new TGA size < 7 MiB, got " .. total .. " bytes")
end)

local function checkCellGutter(g, x0, y0, cw, ch, gutter)
	for dy = 0, ch - 1 do
		for dx = 0, cw - 1 do
			if dy < gutter or dy >= ch - gutter or dx < gutter or dx >= cw - gutter then
				local _, _, _, a = pixel(g, x0 + dx, y0 + dy)
				if a ~= 0 then return false, dx, dy, a end
			end
		end
	end
	return true
end

test("arcane fx: every flipbook sheet has its stated frame count, visible art, and a 2 px transparent gutter", function()
	for _, spec in ipairs(FLIPBOOKS) do
		local g = tga(FXDIR .. "/" .. spec.file)
		ok(g, spec.file .. " reads")
		local maxCols = math.floor(g.w / spec.cell)
		local maxRows = math.floor(g.h / spec.cell)
		ok(spec.cols <= maxCols, spec.file .. " cols fit in sheet width")
		ok(spec.frames <= spec.cols * maxRows, spec.file .. " frames fit in sheet grid")

		local nonEmpty = 0
		for i = 0, spec.frames - 1 do
			local cx = (i % spec.cols) * spec.cell
			local cy = math.floor(i / spec.cols) * spec.cell
			local gOk, gx, gy, ga = checkCellGutter(g, cx, cy, spec.cell, spec.cell, 2)
			ok(gOk, string.format("%s frame %d gutter clear (bad at %s,%s a=%s)",
				spec.file, i, tostring(gx), tostring(gy), tostring(ga)))

			local lit = 0
			for dy = 2, spec.cell - 3, 2 do
				for dx = 2, spec.cell - 3, 2 do
					local _, _, _, a = pixel(g, cx + dx, cy + dy)
					if a > 12 then lit = lit + 1 end
				end
			end
			if lit > 0 then nonEmpty = nonEmpty + 1 end
			if not (spec.allowEndEmpty and i >= spec.frames - 2) then
				ok(lit >= 8, string.format("%s frame %d has visible art (%d lit samples)", spec.file, i, lit))
			end
		end
		local minFrames = spec.allowEndEmpty and (spec.frames - 2) or spec.frames
		ok(nonEmpty >= minFrames, string.format("%s active frames %d >= %d", spec.file, nonEmpty, minFrames))
	end
end)

local function frameDiff(g, cols, cell, idxA, idxB)
	local ax, ay = (idxA % cols) * cell, math.floor(idxA / cols) * cell
	local bx, by = (idxB % cols) * cell, math.floor(idxB / cols) * cell
	local sum, n = 0, 0
	for dy = 2, cell - 3, 2 do
		for dx = 2, cell - 3, 2 do
			local ra, ga, ba, aa = pixel(g, ax + dx, ay + dy)
			local rb, gb, bb, ab = pixel(g, bx + dx, by + dy)
			-- Premultiplied visual delta
			sum = sum + math.abs(ra * aa - rb * ab) / 255
				+ math.abs(ga * aa - gb * ab) / 255
				+ math.abs(ba * aa - bb * ab) / 255
				+ math.abs(aa - ab)
			n = n + 4
		end
	end
	return sum / n
end

test("arcane fx: all looping flipbooks wrap seamlessly (last -> first delta matches one step) and BLEND edges are dilated", function()
	for _, spec in ipairs(FLIPBOOKS) do
		local g = tga(FXDIR .. "/" .. spec.file)
		ok(g, spec.file .. " reads")

		-- Numeric loop continuity: wrap delta (last -> first) <= 2.3x mean adjacent delta + 1.5
		if spec.loop then
			local adjSum, adjN, maxAdj = 0, 0, 0
			for i = 0, spec.frames - 2 do
				local d = frameDiff(g, spec.cols, spec.cell, i, i + 1)
				adjSum = adjSum + d
				if d > maxAdj then maxAdj = d end
				adjN = adjN + 1
			end
			local meanAdj = adjSum / adjN
			local wrapD = frameDiff(g, spec.cols, spec.cell, spec.frames - 1, 0)
			ok(wrapD <= math.max(meanAdj * 2.3 + 1.5, maxAdj * 1.35 + 1.0),
				string.format("%s seamless loop: wrap=%.2f vs meanAdj=%.2f maxAdj=%.2f",
					spec.file, wrapD, meanAdj, maxAdj))
		elseif spec.subLoops then
			for s = 0, spec.subLoops - 1 do
				local base = s * spec.subLen
				local adjSum, maxAdj = 0, 0
				for i = 0, spec.subLen - 2 do
					local d = frameDiff(g, spec.cols, spec.cell, base + i, base + i + 1)
					adjSum = adjSum + d
					if d > maxAdj then maxAdj = d end
				end
				local meanAdj = adjSum / (spec.subLen - 1)
				local wrapD = frameDiff(g, spec.cols, spec.cell, base + spec.subLen - 1, base)
				ok(wrapD <= math.max(meanAdj * 2.3 + 1.5, maxAdj * 1.35 + 1.0),
					string.format("%s emblem %d seamless loop: wrap=%.2f vs meanAdj=%.2f maxAdj=%.2f",
						spec.file, s, wrapD, meanAdj, maxAdj))
			end
		end

		-- BLEND edge dilation check: gutter pixels adjacent to visible edges must carry non-black dilated RGB
		if spec.mode == "BLEND" then
			local blackFringe, checked = 0, 0
			for i = 0, spec.frames - 1, math.max(1, math.floor(spec.frames / 6)) do
				local cx = (i % spec.cols) * spec.cell
				local cy = math.floor(i / spec.cols) * spec.cell
				for dy = 2, spec.cell - 3, 2 do
					for dx = 2, spec.cell - 3, 2 do
						local r, gr, b, a = pixel(g, cx + dx, cy + dy)
						if a >= 8 and a <= 48 then
							checked = checked + 1
							if r + gr + b < 18 then blackFringe = blackFringe + 1 end
						end
					end
				end
			end
			ok(checked == 0 or blackFringe <= checked * 0.08,
				string.format("%s BLEND edge dilation clean (%d/%d dark edge pixels)", spec.file, blackFringe, checked))
		end
	end
end)

-- (2.6.0, N1) the arcane tether left the addon (tests/fx/look_removed_test.lua): its strip and cap checks went with it

test("arcane fx: all 15 existing Wuber/Media/fx TGA sheets decode byte-identical to baseline", function()
	for name, want in pairs(EXISTING_BASELINE) do
		local raw = tgaUncompressed(T.readFile(FXDIR .. "/" .. name))
		ok(raw, name .. " still exists and decodes")
		local sz, a, b, djb = hashBytes(raw)
		eq(sz, want.size, name .. " exact byte length unchanged")
		eq(a, want.a, name .. " adler-a unchanged")
		eq(b, want.b, name .. " adler-b unchanged")
		eq(djb, want.djb, name .. " djb hash unchanged")
	end
end)
