-- Tests of the arcane fx pack sheets (art only: nothing in the addon loads them yet). Loaded by
-- tests/run.lua with its helper table T. Each sheet: stated size, power of two, uncompressed 32-bit
-- TGA with 8 alpha bits, the stated number of frames (cells with something in them, the rest empty),
-- a fully transparent 2 px gutter round every used cell, and the fake game finds it as addon media.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MEDIA = T.dir .. "/../Wuber/Media/fx/"
local GUTTER = 2

-- name = { w, h, cell width, cell height, columns, frames }
local GRIDS = {
	summon = { 1024, 512, 96, 96, 10, 40 },
	rift = { 512, 256, 64, 64, 8, 32 },
	soulshard = { 512, 256, 64, 64, 8, 32 },
	wisps = { 512, 128, 64, 64, 8, 16 },
	hourglass = { 512, 256, 64, 64, 8, 24 },
	titles = { 512, 512, 64, 64, 8, 60 },
	constellation = { 512, 128, 64, 64, 8, 16 },
	stamp = { 512, 256, 64, 64, 8, 24 },
}
local ORDER = { "summon", "rift", "soulshard", "wisps", "hourglass", "titles", "constellation", "stamp" }

local function load(name)
	local t = T.readFile(MEDIA .. name .. ".tga")
	if not t then return nil end
	local w, h = t:byte(13) + t:byte(14) * 256, t:byte(15) + t:byte(16) * 256
	local s = { t = t, w = w, h = h, kind = t:byte(3), bpp = t:byte(17), alphaBits = t:byte(18) % 16, idLen = t:byte(1),
		topDown = math.floor(t:byte(18) / 32) % 2 == 1 }
	s.full = #t == 18 + s.idLen + w * h * 4
	return s
end

-- alpha of pixel (x, y), y = 0 at the top of the picture
local function alpha(s, x, y)
	local row = s.topDown and y or (s.h - 1 - y)
	return s.t:byte(18 + s.idLen + (row * s.w + x) * 4 + 4)
end

local function pow2(x)
	local p = 1
	while p < x do p = p * 2 end
	return p == x
end

local function header(name, s, w, h)
	ok(s, name .. ".tga exists")
	eq(s.kind, 2, name .. " uncompressed true-colour")
	eq(s.bpp, 32, name .. " 32-bit")
	eq(s.alphaBits, 8, name .. " 8 alpha bits")
	ok(s.full, name .. " not truncated")
	eq(s.w, w, name .. " width")
	eq(s.h, h, name .. " height")
	ok(pow2(s.w) and pow2(s.h) and s.w <= 1024 and s.h <= 1024, name .. " power of two, at most 1024")
end

-- does the rectangle hold any pixel with alpha > 0?
local function anyAlpha(s, x0, y0, w, h)
	for y = y0, y0 + h - 1 do
		for x = x0, x0 + w - 1 do
			if alpha(s, x, y) > 0 then return true end
		end
	end
	return false
end

-- the gutter of a cell: every pixel within 2 px of its edge is fully transparent
local function gutterClear(s, x0, y0, w, h)
	for y = y0, y0 + h - 1 do
		local edgeRow = y < y0 + GUTTER or y >= y0 + h - GUTTER
		for x = x0, x0 + w - 1 do
			if edgeRow or x < x0 + GUTTER or x >= x0 + w - GUTTER then
				if alpha(s, x, y) ~= 0 then return false, x, y end
			end
		end
	end
	return true
end

for _, name in ipairs(ORDER) do
	local g = GRIDS[name]
	test("arcane fx: " .. name .. ".tga is " .. g[1] .. "x" .. g[2] .. ", 32-bit, " .. g[6] .. " frames with a clear gutter", function()
		local s = load(name)
		header(name, s, g[1], g[2])
		local cw, ch, cols, frames = g[3], g[4], g[5], g[6]
		local rows = math.floor(g[2] / ch)
		local used = 0
		for i = 0, cols * rows - 1 do
			local x0, y0 = (i % cols) * cw, math.floor(i / cols) * ch
			local filled = anyAlpha(s, x0, y0, cw, ch)
			if i < frames then
				ok(filled, name .. " frame " .. i .. " has art")
				local clear, x, y = gutterClear(s, x0, y0, cw, ch)
				ok(clear, name .. " frame " .. i .. " gutter clear (" .. tostring(x) .. "," .. tostring(y) .. ")")
			else
				ok(not filled, name .. " cell " .. i .. " past the last frame is empty")
			end
			if filled then used = used + 1 end
		end
		eq(used, frames, name .. " frame count")
		-- nothing outside the grid (summon's 10x5 cells of 96 leave a strip at the right and bottom)
		if cols * cw < s.w then ok(not anyAlpha(s, cols * cw, 0, s.w - cols * cw, s.h), name .. " right margin empty") end
		if rows * ch < s.h then ok(not anyAlpha(s, 0, rows * ch, s.w, s.h - rows * ch), name .. " bottom margin empty") end
	end)
end

-- tether: four looks (arcane, calm, storm, pulse) x 4 frames, one row of 32 each (row = look * 4 + frame)
test("arcane fx: tether.tga is 512x512, 4 looks x 4 frames of start cap 64 | middle 384 | end cap 64, rows of 32, clear gutters", function()
	local s = load("tether")
	header("tether", s, 512, 512)
	for f = 0, 15 do
		local x0 = 0
		for _, w in ipairs({ 64, 384, 64 }) do
			ok(anyAlpha(s, x0, f * 32, w, 32), "tether frame " .. f .. " part at x " .. x0 .. " has art")
			local clear, x, y = gutterClear(s, x0, f * 32, w, 32)
			ok(clear, "tether frame " .. f .. " part at x " .. x0 .. " gutter clear (" .. tostring(x) .. "," .. tostring(y) .. ")")
			x0 = x0 + w
		end
	end
end)

test("arcane fx: the pack stays modest (under 7 MB of TGA)", function()
	local total = 0
	for _, name in ipairs(ORDER) do total = total + #T.readFile(MEDIA .. name .. ".tga") end
	total = total + #T.readFile(MEDIA .. "tether.tga")
	ok(total < 7 * 1024 * 1024, "arcane sheets total " .. total .. " bytes")
end)

test("arcane fx: the fake game finds every sheet as Wuber media (and flags a wrong name)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local f = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local tex = f:CreateTexture(nil, "ARTWORK")
	local names = { "tether" }
	for _, n in ipairs(ORDER) do names[#names + 1] = n end
	for _, n in ipairs(names) do
		local p = "Interface\\AddOns\\Wuber\\Media\\fx\\" .. n
		eq(tex:SetTexture(p), true, n .. " loads")
		eq(w.missingFiles[p], nil, n .. " not missing")
	end
	local bad = "Interface\\AddOns\\Wuber\\Media\\fx\\no_such_arcane_sheet"
	eq(tex:SetTexture(bad), false, "a wrong name does not load")
	w.missingFiles[bad] = nil
	T.clean(w)
end)
