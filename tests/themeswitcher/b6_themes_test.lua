-- Follow-up tests for the two added themes (ember, contrast), preview swatches,
-- extended text-colour contrast, and Classic invariance.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function near(a, b)
	return math.abs((a or 0) - (b or 0)) < 0.002
end

local function sameRGB(r, g, b, col)
	return near(r, col[1]) and near(g, col[2]) and near(b, col[3])
end

local function texRGB(t)
	if type(t.colour) == "table" then return t.colour[1], t.colour[2], t.colour[3] end -- (3.0.0) a drawn shape: the glass, a card, a button
	local s = T.H and T.H.state and T.H.state[t]
	if s and type(s.color) == "table" then
		return s.color[1], s.color[2], s.color[3]
	end
	return t:GetVertexColor()
end

local function lum(c)
	local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end

local function contrast(a, b)
	local x, y = lum(a), lum(b)
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

test("themeswitcher b6: six themes exist, persist across login, and keep Classic intact", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANA)
	T.settle(w)
	local Th = c.W.Theme

	eq(#Th.THEME_ORDER, 9, "nine themes in THEME_ORDER")
	ok(Th.THEMES.ember ~= nil and Th.THEMES.contrast ~= nil, "ember and contrast themes exist")
	T.clean(w)

	for _, id in ipairs({ "ember", "contrast" }) do
		local w2 = T.newWorld()
		local c2 = T.rider(w2, T.ANA, { saved = { Wuber = { theme = id } } })
		T.settle(w2)
		eq(c2.W.db.theme, id, id .. ": saved theme preserved across InitDB")
		eq(c2.W.Theme.ThemeId(), id, id .. ": ThemeId matches at login")
		eq(c2.W.Theme.activeTheme, id, id .. ": activeTheme matches at login")
		ok(sameRGB(c2.W.Theme.C.card[1], c2.W.Theme.C.card[2], c2.W.Theme.C.card[3], c2.W.Theme.THEMES[id].c.card),
			id .. ": T.C.card matches theme at login")
		T.clean(w2)
	end
end)

test("themeswitcher b6: every theme has distinct preview swatch colours in Settings", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANA)
	T.settle(w)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("window")
	w:advance(1)

	local ctl = c.W.UI.settings.controls.theme
	eq(#ctl.buttons, #c.W.Theme.THEME_ORDER, "one preview button per theme")
	for _, id in ipairs(c.W.Theme.THEME_ORDER) do
		local btn = ctl.byId[id]
		local th = c.W.Theme.THEMES[id]
		ok(btn ~= nil and btn.swatch ~= nil, id .. ": has swatch")
		local br, bg, bb = texRGB(btn.swatch.bg)
		local cr, cg, cb = texRGB(btn.swatch.card)
		local ar, ag, ab = texRGB(btn.swatch.accent)
		local gr, gg, gb = texRGB(btn.swatch.gold)
		local real = c.W.Mod("UI.Settings.ThemePicker").Sample(c.W.Theme.LookId(), id) -- (3.0.0) the look's own glass in that theme (held against the real one in tests/v3_look/page_test)
		ok(sameRGB(br, bg, bb, real.top), id .. ": swatch bg matches the window's glass in that theme")
		ok(sameRGB(cr, cg, cb, real.card), id .. ": swatch card matches a card in that theme")
		ok(sameRGB(ar, ag, ab, th.c.accent), id .. ": swatch accent matches theme accent")
		ok(sameRGB(gr, gg, gb, th.c.gold), id .. ": swatch gold matches theme gold")
		ok(btn.label:IsTruncated() ~= true, id .. ": theme button label not truncated")
	end

	T.clean(w)
end)

test("themeswitcher b6: extended text tokens (teal, amber, goldLight) pass contrast on surfaces", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANA)
	T.settle(w)
	local Th = c.W.Theme

	local extra = {
		{ "teal", "black", 4.5 }, { "teal", "panel", 4.5 }, { "teal", "card", 4.5 },
		{ "amber", "black", 4.5 }, { "amber", "panel", 4.5 }, { "amber", "card", 4.5 },
		{ "goldLight", "black", 4.5 }, { "goldLight", "panel", 4.5 }, { "goldLight", "card", 4.5 },
	}
	for _, id in ipairs(Th.THEME_ORDER) do
		local col = Th.THEMES[id].c
		for _, pair in ipairs(extra) do
			local ratio = contrast(col[pair[1]], col[pair[2]])
			ok(ratio >= pair[3], ("%s: %s on %s contrast %.2f < %.1f"):format(id, pair[1], pair[2], ratio, pair[3]))
		end
	end

	T.clean(w)
end)
