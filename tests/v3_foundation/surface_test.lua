-- tests/v3_foundation/surface_test.lua: cards that obey (Theme/Tokens.lua): T.Surface, T.Card, T.Rounded, T.PillFill, T.HasArt.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KINDS = { "plain", "picked", "field", "typing", "raised", "alert", "warn", "gold", "vig", "founder", "sheet", "float" }

local function world(art)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.Theme.PICTURES = art and 3 or nil
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(360, 640)
	host:SetPoint("CENTER")
	return w, c.W, c.W.Theme, host, c.env
end
local function word(r, g, b, a) return ("%.3f %.3f %.3f %.3f"):format(r, g, b, a or 1) end
-- (a gradient: the colour at one end of it, where the picture itself is white)
local function atEnd(t, n)
	local g = T.H.state[t].gradient
	if not g then return word(t:GetVertexColor()) end
	eq(word(t:GetVertexColor()), word(1, 1, 1, 1), "nothing lies in the gradient")
	return word(g[n].r, g[n].g, g[n].b, g[n].a)
end
local function drawn(s) return s.foot and atEnd(s.parts.TL, 3) or word((s.parts.M or s.parts.TL):GetVertexColor()) end
local function drawnFoot(s) return atEnd(s.parts.BR, 2) end
local function corner(s) return s.parts.TL:GetWidth() end
local function shown(s)
	for _, t in pairs(s.parts) do if t:IsShown() then return true end end
	return false
end

test("v3 surface: a card of a kind has that kind's colour, corner, line and shadow, and the kind wins over typed values", function()
	local w, W, Th, host = world()
	for _, kind in ipairs(KINDS) do
		local card = Th.Card(host, 300, 120, { kind = kind, radius = 3, border = "teal", colour = "gold", shadow = true })
		eq(drawn(card.bg), word(Th.RGB(Th.Look(kind .. ".fill"), Th.Look(kind .. ".alpha"))), kind .. ": the fill")
		local low = Th.Look(kind .. ".low")
		if low then eq(drawnFoot(card.bg), word(Th.RGB(low, Th.Look(kind .. ".alpha"))), kind .. ": the fill at its foot") end
		eq(corner(card.bg), Th.Look(kind .. ".radius"), kind .. ": the corner") eq(corner(card.border), corner(card.bg), kind .. ": its line fits it")
		eq(card.border.colour, Th.Look(kind .. ".border"), kind .. ": the line's colour") eq(shown(card.border), true, kind .. ": it shows")
		eq(card.surface.shadow ~= nil, Th.Look(kind .. ".shadow") > 0, kind .. ": a shadow only where the look has one")
	end
	local card = Th.Card(host, 300, 120, { kind = "plain" })
	card:SetKind("alert")
	eq(drawn(card.bg), word(Th.RGB(Th.Look("alert.fill"), Th.Look("alert.alpha"))), "another kind later") eq(card.border.colour, "red", "with its line")
	eq(W.lastError, nil, "control: no error so far")
	card:SetKind("nonsense")
	ok(tostring(W.lastError):find("nonsense", 1, true), "an unknown kind is an error") eq(card.surface.kind, "plain", "and draws a plain card")
	W.lastError = nil
	T.clean(w)
end)

test("v3 surface: a card follows the theme and the look by itself; a fill the caller coloured keeps the caller's colour", function()
	local w, _, Th, host = world()
	local gold, mine, sheet = Th.Card(host, 300, 60, { kind = "gold" }), Th.Card(host, 300, 60, { kind = "plain" }), Th.Card(host, 300, 400, { kind = "sheet" })
	mine.bg:SetColor("accent", 0.5)
	eq(corner(sheet.bg), 34, "The Mix's corner")
	for _, id in ipairs({ "daylight", "fel_fire", "night" }) do
		Th.SetTheme(id)
		eq(drawn(gold.bg), word(Th.RGB(Th.Look("gold.fill"), Th.Look("gold.alpha"))), id .. ": the gold card")
		eq(drawn(mine.bg), word(Th.RGB("accent", 0.5)), id .. ": the caller's colour, in this theme")
	end
	Th.SetLook("slab")
	eq(corner(sheet.bg), 18, "One Piece's corner") eq(corner(sheet.border), 18, "and its line")
	eq(drawn(gold.bg), word(Th.RGB(Th.Look("gold.fill"), Th.Look("gold.alpha"))), "another look: the gold card")
	mine:SetKind("plain")
	eq(drawn(mine.bg), word(Th.RGB(Th.Look("plain.fill"), Th.Look("plain.alpha"))), "SetKind gives the fill back to the look")
	T.clean(w)
end)

test("v3 surface: hidden stays hidden through a theme change; a low card is round and no more", function()
	local w, _, Th, host = world()
	local card = Th.Card(host, 300, 60, { kind = "float" })
	eq(shown(card.surface.shadow), true, "control: a float has a shadow")
	card.surface:SetShown(false)
	Th.SetTheme("fel")
	eq(shown(card.bg), false, "the fill") eq(shown(card.border), false, "the line") eq(shown(card.surface.shadow), false, "the shadow")
	card.surface:SetShown(true)
	eq(shown(card.bg) and shown(card.border) and shown(card.surface.shadow), true, "and all of it comes back")
	card:SetHeight(20)
	eq(corner(card.bg), 10, "20 high: half of it") eq(corner(card.border), 10, "the line too")
	card:SetHeight(200)
	eq(corner(card.bg), 20, "grown again: the kind's own")
	T.clean(w)
end)

test("v3 surface: what a caller hides or colours stays so through themes and looks, on the line and the shadow as on the fill, until SetKind", function()
	local w, _, Th, host = world()
	local card = Th.Card(host, 300, 60, { kind = "float" })
	card.border:SetShown(false) card.shadow:SetShown(false)
	local mine = Th.Card(host, 300, 60, { kind = "gold" })
	mine.border:SetColor("teal")
	local bare = Th.Card(host, 300, 60, { kind = "gold" })
	bare.bg:SetShown(false)
	for _, change in ipairs({ function() Th.SetTheme("fel") end, function() Th.SetLook("phone") end, function() card:SetHeight(90) mine:SetHeight(20) mine:SetHeight(60) end }) do
		change()
		eq(shown(card.border), false, "the line stays hidden") eq(shown(card.shadow), false, "the shadow too") eq(shown(card.bg), true, "control: the fill is there")
		eq(mine.border.colour, "teal", "the line keeps the caller's colour") eq(drawn(mine.bg), word(Th.RGB(Th.Look("gold.fill"), Th.Look("gold.alpha"))), "control: its fill follows the look")
		eq(shown(bare.bg), false, "a hidden fill") eq(shown(bare.border), true, "control: its line is there")
	end
	card.surface:SetShown(false) card.surface:SetShown(true)
	eq(shown(card.border), false, "the card hidden and shown again: still without its line")
	card.surface:SetShown(false) card.border:SetShown(true)
	eq(shown(card.border), false, "a line does not come out of a hidden card") card.surface:SetShown(true)
	eq(shown(card.border), true, "it comes with it")
	mine:SetKind("gold") bare:SetKind("gold") card:SetKind("float")
	eq(mine.border.colour, "gold", "SetKind gives the line back to the look") eq(shown(bare.bg), true, "and the fill") eq(shown(card.shadow), true, "and the shadow")
	T.clean(w)
end)

test("v3 surface: a frame has one surface: asked again it takes the new kind and lays no second set of pictures", function()
	local w, _, Th, host, env = world()
	local f = env.CreateFrame("Frame", nil, host)
	f:SetSize(300, 60)
	local s = Th.Surface(f, "plain")
	local n = select("#", f:GetRegions())
	s.fill:SetColor("accent") s:SetShown(false)
	for _ = 1, 4 do eq(Th.Surface(f, "warn"), s, "the same one") end
	eq(select("#", f:GetRegions()), n, "not one picture more")
	eq(s.kind, "warn", "of the new kind") eq(drawn(s.fill), word(Th.RGB(Th.Look("warn.fill"), Th.Look("warn.alpha"))), "drawn as that") eq(shown(s.fill), true, "and it shows, as a new one would")
	local card = Th.Card(host, 300, 60, { kind = "gold" })
	eq(Th.Surface(card, "gold"), card.surface, "a card's is its own")
	T.clean(w)
end)

test("v3 surface: a ring laid on a card fits it again when the card becomes another kind; a corner by name is that corner on any card", function()
	local w, _, Th, host = world()
	local card = Th.Card(host, 300, 60, { kind = "plain" })
	local ring = Th.Rounded(card, "accent", nil, "BACKGROUND", -5, 1)
	eq(corner(ring), 15, "one unit outside 14")
	card:SetKind("float")
	eq(corner(card.bg), 20, "control: a float's corner") eq(corner(ring), 21, "one unit outside 20")
	card:SetKind("plain")
	eq(corner(ring), 15, "and back")
	card:SetKind("float")
	eq(corner(Th.Rounded(card, "accent", Th.CORNER.radius)), 20, "T.CORNER.radius is the card's own corner")
	eq(corner(Th.Rounded(card, "accent", "plain.radius")), 14, "a name is that value")
	T.clean(w)
end)

test("v3 surface: what is laid on a pill fits the pill, whatever corner is typed: round while it is round, then the pill's own", function()
	local w, W, Th, host = world()
	local pill = Th.Pill(host, "Go", "dark", 200, 34)
	local ring = Th.Rounded(pill, "gold", 12, "BACKGROUND", -2, 1)
	local function own() return corner(pill.fill.capsule and { parts = { TL = pill.fill.parts[1] } } or pill.fill.rect) end
	eq(pill.fill.capsule, false, "control: 34 high is a rounded rectangle") eq(corner(ring), own() + 1, "a line one unit outside it")
	pill:SetHeight(30)
	eq(own(), 15, "control: 30 high is fully round") eq(corner(ring), 16, "and so is its line")
	pill:SetHeight(46)
	eq(pill.fill.capsule, false, "control: a rectangle again") eq(corner(ring), own() + 1, "and its line with it")
	for _, id in ipairs({ "fel", "daylight" }) do Th.SetTheme(id) eq(corner(ring), own() + 1, id .. ": still") end
	local flash = Th.Rounded(pill, "gold", 20)
	eq(corner(flash), own(), "a wash over all of it")
	eq(W.lastError, nil, "no error")
	T.clean(w)
end)

test("v3 surface: a card without a kind gets the corner, line and shadow it asks for, and an edge laid on a card fits that card", function()
	local w, _, Th, host = world()
	local plain = Th.Card(host, 300, 120)
	eq(corner(plain.bg), 14, "nothing asked: the app's corner") eq(plain.border, nil, "no line") eq(shown(plain.shadow), false, "and no shadow")
	local asked = Th.Card(host, 300, 120, { radius = 22, border = "gold", shadow = true })
	eq(corner(asked.bg), 22, "the corner") eq(drawn(asked.border), word(Th.RGB("gold")), "the line") eq(corner(asked.border), 22, "that fits") eq(shown(asked.shadow), true, "the shadow")
	asked.border:SetColor("red") Th.SetTheme("ember")
	eq(drawn(asked.border), word(Th.RGB("red")), "a line coloured later keeps that colour in a new theme")
	Th.FlatCard(asked)
	eq(corner(asked.edge), 22, "T.FlatCard's edge goes round the same corner")
	eq(corner(Th.Rounded(asked, "line", Th.CORNER.radius, "BACKGROUND", -5, 1)), 23, "an outline one unit outside is one larger")
	eq(Th.Card(host, 300, 60, { border = "edge" }).border.made, nil, "an old name that is no colour draws none")
	-- under a closed window
	host:Hide()
	local late = Th.Card(host, 300, 60, { border = "gold" })
	eq(next(late.border.parts), nil, "a card nobody has seen holds no pictures for its line")
	late.border:SetColor("red")
	host:Show()
	eq(drawn(late.border), word(Th.RGB("red")), "it is drawn when the card is first seen")
	T.clean(w)
end)

test("v3 surface: T.Rounded gives the corner asked for, the app's when none is, never more than half the height, also when sized later", function()
	local w, _, Th, host, env = world()
	local function frame(h)
		local f = env.CreateFrame("Frame", nil, host)
		if h then f:SetSize(200, h) end
		return f
	end
	for _, r in ipairs({ 8, 10, 12, 13, 14, 16, 18, 22, 23 }) do eq(corner(Th.Rounded(frame(60), "card", r)), r, "asked " .. r) end
	eq(corner(Th.Rounded(frame(60), "card")), 14, "none asked") eq(corner(Th.Rounded(frame(20), "card", 12)), 10, "20 high") eq(corner(Th.Rounded(frame(6), "card", 12)), 3, "6 high")
	eq(corner(Th.Rounded(frame(60), "line", nil, "BACKGROUND", -1, 1)), 15, "an outline round the app's corner")
	local late = frame()
	local s = Th.Rounded(late, "card")
	late:SetSize(200, 20)
	eq(corner(s), 10, "sized later to 20 high")
	late:SetHeight(64)
	eq(corner(s), 14, "and grown to 64")
	T.clean(w)
end)

test("v3 surface: a pill takes its corner from the look by name", function()
	local w, _, Th, host = world()
	local f = Th.PillFill(host, "gold", 46, "BACKGROUND", 0, "primary.radius")
	eq(corner(f.rect), 12, "a main button's corner")
	eq(corner(Th.PillFill(host, "gold", 46).rect), 14, "none asked: the app's")
	eq(Th.PillFill(host, "gold", 28, "BACKGROUND", 0, "primary.radius").capsule, true, "a small one is fully round as before")
	T.clean(w)
end)

test("v3 surface: no new picture is drawn before the restart that brings it; then every corner is cut to the pixel", function()
	local function pictures(card)
		local v3, old = 0, 0
		for _, t in ipairs({ card:GetRegions() }) do
			local p = t:IsShown() and tostring(t:GetTextureFilePath() or "") or ""
			if p:find("\\v3\\", 1, true) then v3 = v3 + 1 elseif p ~= "nil" and p ~= "" then old = old + 1 end
		end
		return v3, old
	end
	local w, _, Th, host = world()
	eq(Th.HasArt(), false, "a /reload brings the Lua, not the pictures")
	local v3, old = pictures(Th.Card(host, 300, 120, { kind = "warn" }))
	eq(v3, 0, "none of the new ones") ok(old >= 17, "the older ones draw it")
	T.clean(w)

	w, _, Th, host = world(true)
	eq(Th.HasArt(), true, "after the restart")
	local card = Th.Card(host, 300, 120, { kind = "warn" })
	v3, old = pictures(card)
	eq(v3, 15, "the new ones draw it: a fill of seven, a line of eight") eq(old, 0, "and nothing else")
	local k = Th.PixelScale(card)
	local px = corner(card.bg) * k
	ok(math.abs(px - math.floor(px + 0.5)) < 0.001, "the corner is whole pixels: " .. px)
	ok(math.abs(px - 14 * k) <= 0.51, "and the look's, to the nearest")
	local q = Th.SheetAt("corner", px)
	local function sides(t) -- (the game answers with all four corners, the fake one with the four numbers it was given)
		local c = { t:GetTexCoord() }
		return c[1], #c == 8 and c[5] or c[2]
	end
	local l, r = sides(card.bg.parts.TL)
	ok(math.abs(l - q.x / 1024) < 0.0001 and math.abs(r - (q.x + q.n) / 1024) < 0.0001, "from its place in the sheet")
	local R = sides(card.bg.parts.TR)
	ok(math.abs(R - (q.x + q.n) / 1024) < 0.0001, "the right one is mirrored")
	card:SetHeight(20)
	ok(corner(card.bg) <= 10, "a low card is round")
	eq(card.border.parts.M, nil, "a line has no middle")
	-- the line's thickness is in the picture: whole pixels, shown one for one (v3_foundation/border_test.lua: at every scale and place)
	card:SetPoint("CENTER")
	local top, n = card.border.parts.T, corner(card.border) * k
	local e, c = Th.SheetAt("edge" .. math.max(1, math.floor(k + 0.5)), n), { top:GetTexCoord() }
	ok(tostring(top:GetTextureFilePath()):find("\\v3\\edge", 1, true), "a line of the sheet with lines")
	local tall = top:GetHeight() * k -- (corners that nearly meet: the upper ones go on for what is left, less than two pixels)
	ok(math.abs(tall - card.border.parts.TL:GetHeight() * k) < 0.001 and tall > e.n - 0.001 and tall < e.n + 2, "as tall as its corner: " .. tall)
	ok(math.abs(c[3] - e.y / 1024) < 0.0001 and math.abs(c[4] - (e.y + tall) / 1024) < 0.0001, "one for one, the whole pixels thick line of this screen's scale")
	T.clean(w)
end)
