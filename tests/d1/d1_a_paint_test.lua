-- Design round 1, group A: the paint helpers. No glows, one flat card, one corner size, pills that are
-- rounded rectangles over 32 high, and three kinds of button (no violet filled button).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function theme()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	w:advance(2)
	return w, c.W.Theme, c.env
end
local function frame(env, w, h)
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	if w then f:SetSize(w, h) end
	return f
end
local function regions(f) return select("#", f:GetRegions()) end
local function near(a, b) return math.abs(a - b) < 0.01 end
local function corner(slice) return slice.parts.TL:GetWidth() end

test("d1 a: T.OuterGlow and T.EdgeGlow draw nothing and their objects still take the callers' calls", function()
	local w, Th, env = theme()
	local f = frame(env, 200, 80)
	local before = regions(f)
	local g = Th.OuterGlow(f, "gold", 0.5, 18)
	local e = Th.EdgeGlow(f, "magenta", 0.3)
	eq(regions(f), before, "no texture made on the frame")
	for _, o in ipairs({ g, e }) do
		ok(type(o) == "table" and type(o.parts) == "table" and next(o.parts) == nil, "an object with no parts")
		ok(pcall(function()
			o:SetColor("gold", 0.9)
			o:SetColor("accent")
			o:SetAlpha(0.4)
			o:SetShown(true)
			o:SetShown(false)
			o:Show()
			o:Hide()
		end), "SetColor, SetAlpha, SetShown, Show and Hide are safe")
	end
	eq(regions(f), before, "still none after the calls")
	T.clean(w)
end)

test("d1 a: T.Card is one flat fill with corner 14 unless the caller asks for more (3.0.0: what is asked is drawn)", function()
	local w, Th, env = theme()
	local host = frame(env, 400, 400)
	local plain = Th.Card(host, 300, 120)
	eq(regions(plain), 9, "only the nine parts of the fill")
	eq(corner(plain.bg), 14, "corner 14")
	eq(plain.bg.colour, "card", "the card colour by default")
	for _, t in ipairs({ plain:GetRegions() }) do
		ok(not tostring(t:GetTextureFilePath() or ""):find("shadow", 1, true), "no shadow picture")
	end
	ok(pcall(function()
		plain.shadow:SetColor("shadow")
		plain.shadow:SetShown(false)
		plain.shadow:SetAlpha(0.2)
	end), "card.shadow is safe to call")
	eq(regions(plain), 9, "and draws nothing")
	ok(Th.Card(host, 10, 10, { shadow = false }).shadow == nil, "shadow = false: no shadow field, as before")
	-- since 3.0.0 the corner, line and shadow a caller types are drawn; until then all three were ignored
	local asked = Th.Card(host, 300, 120, { radius = 22, shadow = true, border = "gold", colour = "panel" })
	eq(asked.bg.colour, "panel", "the colour asked for")
	eq(corner(asked.bg), 22, "the corner")
	eq(regions(asked), 26, "a fill and a shadow of nine parts, a line of eight (it has no middle)")
	eq(asked.border.colour, "gold", "the line's colour")
	T.clean(w)
end)

test("d1 a: T.Rounded gives the corner asked for (3.0.0), 14 when none is, never more than half the height, also when sized later", function()
	local w, Th, env = theme()
	for _, r in ipairs({ 8, 10, 12, 13, 14, 16, 18, 22, 23 }) do
		eq(corner(Th.Rounded(frame(env, 200, 60), "card", r)), r, "asked " .. r)
	end
	eq(corner(Th.Rounded(frame(env, 200, 60), "card")), 14, "no radius asked")
	eq(corner(Th.Rounded(frame(env, 200, 28), "card")), 14, "28 high: 14")
	eq(corner(Th.Rounded(frame(env, 200, 20), "card", 12)), 10, "20 high: half the height")
	eq(corner(Th.Rounded(frame(env, 200, 6), "card", 12)), 3, "6 high: 3")
	local late = frame(env)
	local s = Th.Rounded(late, "card")
	late:SetSize(200, 20)
	eq(corner(s), 10, "sized later to 20 high: 10")
	late:SetHeight(64)
	eq(corner(s), 14, "and grown to 64: 14")
	-- an edge fits what it lies on: the older cards type a corner for the fill and the app's one for the edge
	local card = frame(env, 200, 60)
	eq(corner(Th.Rounded(card, "card", 18)), 18, "a fill with a corner of its own")
	eq(corner(Th.Rounded(card, "line", Th.CORNER.radius)), 18, "the edge laid on it")
	eq(corner(Th.Rounded(card, "line", Th.CORNER.radius, "BACKGROUND", -1, 1)), 19, "an outline 1 outside keeps the same shape: 19")
	eq(corner(Th.Rounded(frame(env, 200, 60), "line", nil, "BACKGROUND", -1, 1)), 15, "and round the app's corner: 15")
	-- the handset keeps its own corners: it uses T.NineSlice itself
	eq(Th.NineSlice(frame(env, 200, 60), "rounded", 43, 0.25).parts.TL:GetWidth(), 43, "T.NineSlice keeps the radius it is given")
	T.clean(w)
end)

local function capsShown(fill)
	for _, t in ipairs(fill.parts) do if not t:IsShown() then return false end end
	return true
end

test("d1 a: a pill over 32 high is a rounded rectangle with the look's corner; 32 high or less it stays fully round", function()
	local w, Th, env = theme()
	Th.PICTURES = 0 -- (the older pictures: what a player sees until the restart that brings the new ones)
	local host = frame(env, 400, 400)
	local tall = Th.Pill(host, "Request", "primary", 300, 46)
	eq(tall.fill.capsule, false, "46 high: not a capsule")
	ok(not capsShown(tall.fill), "its round caps are hidden")
	ok(tall.fill.rect and tall.fill.rect.parts.M:IsShown(), "a rounded rectangle shows")
	eq(tall.fill.rect.parts.TL:GetWidth(), Th.Look("primary.radius"), "with the corner of the look table")
	local small = Th.Pill(host, "Share", "dark", 92, 28)
	eq(small.fill.capsule, true, "28 high: a capsule")
	ok(capsShown(small.fill) and small.fill.rect == nil, "the round caps show, no rectangle")
	eq(small.fill.parts[1]:GetWidth(), 14, "caps half the height")
	eq(Th.Pill(host, "x", "dark", 92, 32).fill.capsule, true, "32 high: still a capsule")
	eq(Th.Pill(host, "x", "dark", 92, 34).fill.capsule, false, "34 high: a rounded rectangle")
	-- sized later
	tall:SetHeight(30)
	eq(tall.fill.capsule, true, "the 46 pill made 30 high turns into a capsule")
	ok(capsShown(tall.fill) and not tall.fill.rect.parts.M:IsShown(), "caps shown, rectangle hidden")
	-- hidden stays hidden through a change of shape
	small.fill:SetShown(false)
	small.fill:SetHeight(40)
	ok(not capsShown(small.fill) and not small.fill.rect.parts.M:IsShown(), "a hidden fill stays hidden")
	small.fill:SetShown(true)
	ok(small.fill.rect.parts.M:IsShown() and not capsShown(small.fill), "and shows as the rectangle")
	T.clean(w)
end)

test("d1 a: with the new pictures a pill is one shape: round to its middle up to 32 high, the look's corner above", function()
	local w, Th, env = theme()
	eq(Th.HasArt(), true, "control: the new pictures")
	local host = frame(env, 400, 400)
	local k = Th.PixelScale(host)
	-- (a corner is cut on a whole pixel of the screen)
	local function cornerIs(fill, units, what)
		local px = corner(fill.art) * k
		ok(math.abs(px - units * k) <= 1 and math.abs(px - math.floor(px + 0.5)) < 0.001, ("%s: %.2f pixels for %.2f"):format(what, px, units * k))
	end
	local function shown(fill)
		local n = 0
		for _, t in ipairs(fill.parts) do if t:IsShown() then n = n + 1 end end
		return n
	end
	local tall, small = Th.Pill(host, "Request", "primary", 300, 46), Th.Pill(host, "Share", "dark", 92, 28)
	eq(tall.fill.capsule, false, "46 high: not a capsule") eq(small.fill.capsule, true, "28 high: a capsule")
	cornerIs(tall.fill, Th.Look("primary.radius"), "46 high: the corner of the look table") eq(shown(tall.fill), 7, "all of it shows: four corners, two sides, one middle")
	cornerIs(small.fill, 14, "28 high: half the height") eq(shown(small.fill), 5, "and it shows: no sides between corners that meet")
	eq(Th.Pill(host, "x", "dark", 92, 32).fill.capsule, true, "32 high: still a capsule")
	eq(Th.Pill(host, "x", "dark", 92, 34).fill.capsule, false, "34 high: a rounded rectangle")
	tall:SetHeight(30)
	eq(tall.fill.capsule, true, "made 30 high: a capsule") cornerIs(tall.fill, 15, "made 30 high")
	small.fill:SetShown(false)
	small.fill:SetHeight(40)
	eq(shown(small.fill), 0, "a hidden fill stays hidden through a change of shape")
	small.fill:SetShown(true)
	eq(shown(small.fill), 7, "and shows as the rectangle") cornerIs(small.fill, Th.Look("dark.radius"), "40 high")
	T.clean(w)
end)

test("d1 a: a pill has no hover glow; the hover and pressed fills stay", function()
	local w, Th, env = theme()
	local b = Th.Pill(frame(env, 400, 400), "Request", "primary", 300, 46)
	local before = regions(b)
	b:GetScript("OnEnter")(b)
	eq(regions(b), before, "no texture made on hover")
	for _, t in ipairs({ b:GetRegions() }) do
		ok(not (t.GetTextureFilePath and tostring(t:GetTextureFilePath() or ""):find("glow", 1, true)), "no glow picture on the pill")
	end
	ok(type(b.glow) == "table" and not b.glow:IsShown(), "b.glow is there and never shown")
	ok(pcall(function() b.glow:SetVertexColor(1, 1, 1, 1) b.glow:Show() b.glow:Hide() end), "b.glow is safe to call")
	eq(b.fill.colour, "goldLight", "the hover fill")
	b:GetScript("OnMouseDown")(b)
	eq(b.fill.colour, "goldPress", "the pressed fill")
	b:GetScript("OnMouseUp")(b)
	b:GetScript("OnLeave")(b)
	eq(b.fill.colour, "gold", "and back")
	T.clean(w)
end)

test("d1 a: three kinds of button, as the look table draws them: gold main, a tinted second, a link without a fill", function()
	local w, Th = theme()
	local S = Th.PILL_STYLES
	-- the one bright violet fill is that of a chosen option, never a button's
	local function brightViolet(c)
		local r, g, b, a = Th.RGB(c)
		return a >= 0.5 and b > 0.8 and b > r and r > g and b - g > 0.25
	end
	ok(brightViolet("accent") and brightViolet("glow") and not brightViolet("raised") and not brightViolet("gold"), "the rule knows violet")
	for name, st in pairs(S) do
		for _, k in ipairs({ "bg", "hover", "press" }) do
			if name ~= "violet" then ok(not brightViolet(st[k]), name .. "." .. k .. " is not a violet fill") end
		end
		ok(st.glow == nil, name .. ": no glow colour")
	end
	eq(S.primary.bg, "gold", "main: gold")
	eq(S.primary.text, "ink", "main: ink words")
	eq(S.dark.text, "white", "second: white words")
	local r0, g0, b0, a0 = Th.RGB(S.dark.bg)
	local r1, g1, b1, a1 = Th.RGB(S.dark.hover)
	ok(r1 > r0 and g1 > g0 and b1 > b0 and r1 - r0 < 0.1 and a0 == 1 and a1 == 1, "second: hover a little lighter")
	Th.GlassWindow(true)
	a0, a1 = select(4, Th.RGB(S.dark.bg)), select(4, Th.RGB(S.dark.hover))
	ok(a0 < 1 and a1 > a0, "second: in a glass window it lets the glass through, less of it under the mouse")
	eq(S.off.text, Th.Look("off.text"), "off, in a glass window: the look's words, which read over snow")
	Th.GlassWindow(false)
	eq(S.ghost.text, "link", "link: the colour of links")
	eq(select(4, Th.RGB(S.ghost.bg)), 0, "link: no fill")
	local hv, pr = select(4, Th.RGB(S.ghost.hover)), select(4, Th.RGB(S.ghost.press))
	ok(hv > 0 and pr > hv, "link: a fill on hover, more of it pressed")
	ok(Th.Contrast(S.danger.text, S.danger.press) >= 4.5, "the one that takes something away: red words that read on it, pressed too")
	eq(S.off.text, "offText", "off stays")
	-- the old name is the look of a chosen option or an on state: the one violet with ink words, never white
	ok(type(S.violet) == "table", "the name violet is still a style")
	eq(S.violet.bg, "accent", "chosen: the one violet")
	eq(S.violet.text, "ink", "chosen: ink words (white on violet is 2.8 to 1)")
	T.clean(w)
end)

-- The one exception, by the maintainer's approved drawing: "Say thanks" (violet with ink words) above the gold Done.
local DRAWN_VIOLET = { ["UI/Rider/Done.lua"] = 'T.Pill(box, W.L["Say thanks"], "violet"' }

test("d1 a: no screen builds a pill in the old violet style", function()
	local found = {}
	local n = 0
	for _, folder in ipairs({ "UI", "UI/Driver", "UI/Rider", "UI/Settings", "UI/Map", "Drive" }) do
		for _, path in ipairs(T.H.listFiles(T.dir .. "/../Wuber/" .. folder, "lua")) do
			n = n + 1
			local src = T.readFile(path) or ""
			for rel, line in pairs(DRAWN_VIOLET) do
				local at, to = src:find(line, 1, true)
				if at and path:gsub("\\", "/"):sub(-#rel) == rel then src = src:sub(1, at - 1) .. src:sub(to + 1) end -- (that one button only)
			end
			if src:find('T%.Pill%([^\n]-,%s*"violet"') then found[#found + 1] = path end
		end
	end
	ok(n > 40, "the screens were read: " .. n)
	eq(table.concat(found, ", "), "", "files that still ask T.Pill for violet")
end)
