-- The Clickers tab's glyph: a plain white glyph drawn by tools/make_media.py like Ride, Trips and Drive (the maintainer:
-- the portal art stood out in the tab bar). The byte-for-byte rebuild of Media/click.tga is tools/test_make_media_click.py.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function texName(t)
	local p = t and t.GetTextureFilePath and t:GetTextureFilePath()
	return type(p) == "string" and (p:match("([^\\/]+)$") or p) or nil
end

local function readFile(rel)
	local f = io.open(T.dir .. "/../" .. rel, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

test("ui.window: the Clickers tab shows the plain click glyph, not the portal art", function()
	local w = T.newWorld()
	local c = T.driver(w)
	T.settle(w)
	local ui = c.W.UI.state
	local glyphs = {}
	for _, tab in ipairs(ui.tabs) do glyphs[tab.name] = texName(tab.button.glyph) end
	eq(glyphs.Clickers, "click", "the Clickers tab glyph")
	eq(glyphs.Ride, "ride", "the Ride tab glyph")
	eq(glyphs.Trips, "clock", "the Trips tab glyph")
	eq(glyphs.Drive, "wheel", "the Drive tab glyph")
	T.clean(w)
end)

test("ui.window: every tab glyph is a white glyph from tools/make_media.py, and click.tga is a 64 px TGA", function()
	local src = readFile("tools/make_media.py")
	ok(src, "tools/make_media.py is there")
	for _, n in ipairs({ "ride", "clock", "wheel", "click" }) do
		ok(src:find('("' .. n .. '", ', 1, true), n .. " is registered in make_media's TEXTURES")
	end
	ok(src:find('("click", click_glyph)', 1, true), "click is drawn by click_glyph")
	local win = readFile("Wuber/UI/Window.lua")
	ok(win:find('["Clickers"] = "click"', 1, true), "TAB_GLYPH gives Clickers the click glyph")
	ok(not win:find('["Clickers"] = "portal"', 1, true), "not the portal art")
	local head = readFile("Wuber/Media/click.tga")
	ok(head, "Wuber/Media/click.tga exists")
	if head then
		eq(head:byte(3), 2, "uncompressed true colour")
		eq(head:byte(13) + head:byte(14) * 256, 64, "64 wide")
		eq(head:byte(15) + head:byte(16) * 256, 64, "64 high")
		eq(head:byte(17), 32, "32 bits")
		eq(#head, 18 + 64 * 64 * 4, "header and 64 x 64 pixels, nothing else")
		-- white on clear, as the other tab glyphs: every pixel's colour is white (BGRA), only the alpha varies
		local white = true
		for i = 19, #head, 4 do
			if head:byte(i) ~= 255 or head:byte(i + 1) ~= 255 or head:byte(i + 2) ~= 255 then white = false break end
		end
		ok(white, "every pixel is white; the alpha is the shape")
	end
end)
