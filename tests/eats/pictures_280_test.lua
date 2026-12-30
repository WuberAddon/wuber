-- Tests of the 2.8.0 Wuber Eats pictures: the files are 128 x 128 32-bit TGAs. (3.0.0) The food, water, "Wuber Eats is here" and Mage tip cards
-- are gone; the picture of the Mage's first look is in tests/eats/v4_test.lua.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "pictures 280"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function tga(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local h = f:read(18)
	f:close()
	if not h or #h < 18 then return nil end
	local function u16(i) return h:byte(i) + 256 * h:byte(i + 1) end
	return { kind = h:byte(3), w = u16(13), h = u16(15), bits = h:byte(17) }
end

test("pictures 280: the five card pictures are 128 x 128, 32-bit uncompressed TGAs", function()
	for _, n in ipairs({ "hungry", "thirsty", "here", "magetip", "mage" }) do
		local t = tga(H.root .. "/Wuber/Media/eats_pic_" .. n .. ".tga")
		ok(t ~= nil, "eats_pic_" .. n .. ".tga is in Wuber/Media")
		if t then
			eq(t.kind, 2, n .. ": uncompressed true colour")
			eq(t.bits, 32, n .. ": 32 bits")
			eq(t.w, 128, n .. ": width")
			eq(t.h, 128, n .. ": height")
		end
	end
end)
