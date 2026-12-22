-- Cards of every kind as drawing lists, for the one question whether a thin border meets its corners (tools/test_gallery.py, "Borders",
-- draws and measures them): the line pure green, the fill pure red, on nothing.
--   lua5.1 tests/gallery/borders.lua <folder>          every kind at every scale of SCALES, on whole and on broken positions
-- Each file b<n>.json is a scene of tests/gallery/scene.lua with one thing more: cards = { { kind =, box = { l, b, r, t } of its line, radius = } }.
local root = "."
local out = assert(arg and arg[1], "name a folder")
package.path = root .. "/tests/?.lua;" .. package.path
arg = { [0] = root .. "/tests/run.lua" }
local H = require("harness")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
E.tag({ Wuber = H.ADDONS.Wuber })
local Scene = assert(loadfile(root .. "/tests/gallery/scene.lua"))(H, E)

local KINDS = { "plain", "raised", "alert", "warn", "gold", "vig", "founder", "sheet", "float" }
local SCALES = { 0.64, 0.71, 0.8, 0.9, 1, 1.07, 1.15, 1.3 }
local SCREENS = { { 1920, 1080 }, { 2560, 1440 }, { 1366, 768 } }
-- where a card stands and how large it is, in screen pixels: on whole ones, on halves (where rounding can go either way), and anywhere
local STANDS = { { 0, 0, 130, 90 }, { 0.5, 0.5, 131, 91 }, { 0.25, 0.75, 130.5, 90.5 }, { 0.37, 0.61, 127.3, 93.9 }, { 0.5, 0, 129.5, 101 } }

local n = 0
for _, screen in ipairs(SCREENS) do
	local w = H.NewWorld({})
	w.oneKeyboard = true -- (tests/gallery/scene.lua)
	local c = w:addClient("Pip Rider", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" }, screenW = screen[1] / screen[2] * 768, screenH = 768, physW = screen[1], physH = screen[2] })
	w:advance(5)
	local T, px = c.W.Theme, screen[2] / 768
	assert(T.HasArt(), "the new pictures are there")
	for _, look in ipairs(screen[2] == 1080 and T.LOOK_ORDER or { "mix" }) do
		T.SetLook(look)
		for _, scale in ipairs(look ~= "mix" and { 1 } or screen[2] == 1080 and SCALES or { 0.64, 1, 1.3 }) do
			local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
			host:SetFrameStrata("TOOLTIP")
			host:SetPoint("CENTER") host:SetSize(10, 10) host:SetScale(scale)
			local cards, list = {}, {}
			local unit = px * scale -- pixels in one unit of the host
			for row, s in ipairs(STANDS) do
				for col, kind in ipairs(KINDS) do
					local card = T.Card(host, s[3] / unit, s[4] / unit, { kind = kind })
					card:SetPoint("TOPLEFT", c.env.UIParent, "BOTTOMLEFT", (10 + (col - 1) * 140 + s[1]) / unit, (10 + row * 110 + s[2]) / unit)
					local line = card.border
					line.low = nil
					line:SetColor({ 0, 1, 0, 1 }) card.bg:SetColor({ 1, 0, 0, 1 }) card.shadow:SetShown(false)
					if line.faded then line.low = 1 line:SetColor({ 0, 1, 0, 1 }) end
					list[#list + 1] = { card, kind }
				end
			end
			local scene = Scene.take(c)
			for _, x in ipairs(list) do
				local p = x[1].border.parts
				local a, b = H.rect(p.TL), H.rect(p.BR)
				cards[#cards + 1] = { kind = x[2], box = { a.l, b.b, b.l + b.w, a.b + a.h }, radius = p.TL:GetWidth() * scale }
			end
			n = n + 1
			local fh = assert(io.open(("%s/b%02d.json"):format(out, n), "wb"))
			fh:write(Scene.json({ crop = { 0, 0, math.min(screen[1], 1290) / px, math.min(screen[2], 680) / px }, screen = scene.screen, px = scene.px, items = scene.items, cards = cards, scale = scale, look = look, size = screen[2] }))
			fh:close()
			host:Hide()
		end
	end
end
print(n .. " scenes")
