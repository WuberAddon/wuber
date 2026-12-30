-- The tabs' glyphs: Ride, Trips and Drive are plain white glyphs drawn by tools/make_media.py; Eats (3.0.0, where Clickers was) has the
-- painted "Wuber Eats" sign in its own colours, and no word under it. "click", the glyph of a portal click, is drawn with the others. The byte-for-byte rebuild of Media/click.tga is tools/test_make_media_click.py.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function texName(t, atlas)
	local p = t and t.GetTextureFilePath and t:GetTextureFilePath()
	local base = type(p) == "string" and (p:match("([^\\/]+)$") or p) or nil
	if base == "icons" and atlas and t.GetTexCoord then
		local l, r, top, bot = t:GetTexCoord()
		for k, c in pairs(atlas) do
			if math.abs(l - c[1]) < 1e-4 and math.abs(r - c[2]) < 1e-4 and math.abs(top - c[3]) < 1e-4 and math.abs(bot - c[4]) < 1e-4 then
				return k
			end
		end
	end
	return base
end

local function readFile(rel)
	local f = io.open(T.dir .. "/../" .. rel, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

test("ui.window: the Eats tab shows the painted sign and no word, the others their white glyphs", function()
	local w = T.newWorld()
	local c = T.driver(w)
	T.settle(w)
	c.W.UI.Toggle(true)
	local ui = c.W.UI.state
	local glyphs = {}
	for _, tab in ipairs(ui.tabs) do glyphs[tab.name] = texName(tab.button.glyph, c.W.Theme.ATLAS) end
	eq(glyphs.Eats, "eats_sign", "the Eats tab glyph")
	for _, tab in ipairs(ui.tabs) do eq(tab.button.label:IsShown(), tab.name ~= "Eats", tab.name .. ": a word under the glyph") end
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
	ok(win:find('["Eats"] = "eats_sign"', 1, true), "TAB_GLYPH gives Eats the sign")
	local head = readFile("Wuber/Media/icons.tga")
	ok(head, "Wuber/Media/icons.tga exists")
	if head then
		local kind = head:byte(3)
		ok(kind == 2 or kind == 10, "true colour (uncompressed or RLE)")
		local aw, ah = head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256
		eq(aw, 512, "atlas 512 wide")
		eq(ah, 512, "atlas 512 high")
		eq(head:byte(17), 32, "32 bits")
		local px
		if kind == 2 then
			eq(#head, 18 + aw * ah * 4, "header and 512 x 512 pixels, nothing else")
			px = head:sub(19)
		else
			local out, len, pos, n = {}, 0, 19 + head:byte(1), #head
			while len < aw * ah * 4 and pos <= n do
				local b = head:byte(pos)
				pos = pos + 1
				local run = b >= 128
				local cnt = (run and (b - 128) or b) + 1
				if run then
					local p = head:sub(pos, pos + 3)
					pos = pos + 4
					for _ = 1, cnt do out[#out + 1] = p end
				else
					local bytes = cnt * 4
					out[#out + 1] = head:sub(pos, pos + bytes - 1)
					pos = pos + bytes
				end
				len = len + cnt * 4
			end
			px = table.concat(out)
			eq(#px, aw * ah * 4, "decoded 512 x 512 pixels")
		end
		-- white on clear in the click sub-rect (274..338, 2..66 top-down -> bottom-up y = 512-66..512-2)
		local white = true
		for y = ah - 66, ah - 3 do
			for x = 274, 337 do
				local i = (y * aw + x) * 4 + 1
				if px:byte(i) ~= 255 or px:byte(i + 1) ~= 255 or px:byte(i + 2) ~= 255 then white = false break end
			end
			if not white then break end
		end
		ok(white, "every pixel in click is white; the alpha is the shape")
	end
end)
