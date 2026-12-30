-- Tests for the three added themes: Parchment, Ocean, and Rose.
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

local NEW_THEMES = { "parchment", "ocean", "rose" }

test("themeswitcher b8: nine themes exist with parchment, ocean, rose, persist across login, and keep Classic intact", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANA)
	T.settle(w)
	local Th = c.W.Theme

	eq(#Th.THEME_ORDER, 9, "nine themes in THEME_ORDER")
	for _, id in ipairs(NEW_THEMES) do
		local th = Th.THEMES[id]
		ok(type(th) == "table", id .. " theme exists")
		if type(th) == "table" then
			eq(th.id, id, id .. ": id matches")
			ok(type(th.name) == "string" and th.name ~= "", id .. ": has name")
			ok(type(th.desc) == "string" and th.desc ~= "", id .. ": has desc")
			ok(type(th.c) == "table", id .. ": has colour table")
		end
	end

	-- Classic remains unchanged
	local classic = Th.THEMES.classic.c
	local orig = {
		black = Th.Hex("0B0B16"), nightTop = Th.Hex("141228"), panel = Th.Hex("181630"),
		card = Th.Hex("211E3B"), white = Th.Hex("F2EEFF"), muted = Th.Hex("ABA5C9"),
		accent = Th.Hex("A974F5"), gold = Th.Hex("F9C53E"), red = Th.Hex("FF5C7A"),
	}
	for k, want in pairs(orig) do
		local got = classic[k]
		ok(sameRGB(got[1], got[2], got[3], want), "classic token " .. k .. " unchanged")
	end
	T.clean(w)

	for _, id in ipairs(NEW_THEMES) do
		local w2 = T.newWorld()
		local c2 = T.rider(w2, T.ANA, { saved = { Wuber = { theme = id } } })
		T.settle(w2)
		eq(c2.W.db.theme, id, id .. ": saved theme preserved across InitDB")
		eq(c2.W.Theme.ThemeId(), id, id .. ": ThemeId matches at login")
		eq(c2.W.Theme.activeTheme, id, id .. ": activeTheme matches at login")
		if c2.W.Theme.THEMES[id] then
			ok(sameRGB(c2.W.Theme.C.card[1], c2.W.Theme.C.card[2], c2.W.Theme.C.card[3], c2.W.Theme.THEMES[id].c.card),
				id .. ": T.C.card matches theme at login")
		end
		T.clean(w2)
	end
end)

test("themeswitcher b8: clicking Parchment, Ocean, Rose in Settings via Client:clickOn switches live and saves", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANA)
	T.settle(w)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("window")
	w:advance(1)

	local st = c.W.UI.settings
	local ctl = st.controls.theme
	eq(#ctl.buttons, #c.W.Theme.THEME_ORDER, "one button per theme")

	local Find = c.W.Mod("UI.Settings.Find")
	for _, kw in ipairs(NEW_THEMES) do
		local hits = Find.match(kw)
		local found = false
		for _, m in ipairs(hits or {}) do
			if m.label == "Theme" then found = true end
		end
		ok(found, "Settings search for '" .. kw .. "' finds the Theme row")
	end

	for _, id in ipairs({ "parchment", "ocean", "rose", "classic" }) do
		local btn = ctl.byId[id]
		ok(btn ~= nil, id .. ": button exists")
		if btn then
			ok(btn.swatch and btn.swatch.bg and btn.swatch.card and btn.swatch.accent and btn.swatch.gold,
				id .. ": has live preview swatch")
			local th = c.W.Theme.THEMES[id]
			local br, bg, bb = texRGB(btn.swatch.bg)
			local cr, cg, cb = texRGB(btn.swatch.card)
			local ar, ag, ab = texRGB(btn.swatch.accent)
			local gr, gg, gb = texRGB(btn.swatch.gold)
			local real = c.W.Mod("UI.Settings.ThemePicker").Sample(c.W.Theme.LookId(), id) -- (3.0.0) the look's own glass in that theme (held against the real one in tests/v3_look/page_test)
			ok(sameRGB(br, bg, bb, real.top), id .. ": swatch bg matches the window's glass in that theme")
			ok(sameRGB(cr, cg, cb, real.card), id .. ": swatch card matches a card in that theme")
			ok(sameRGB(ar, ag, ab, th.c.accent), id .. ": swatch accent matches theme accent")
			ok(sameRGB(gr, gg, gb, th.c.gold), id .. ": swatch gold matches theme gold")

			-- (2.7.2) the Theme row sits below the two Streaming rows: scroll the choice into view first, as a player does
			c:scrollIntoView(btn)
			w:advance(0.2)
			c:clickOn(btn)
			w:advance(0.2)
			eq(c.W.db.theme, id, id .. ": saved to WuberDB.theme after clickOn")
			eq(c.W.Theme.activeTheme, id, id .. ": activeTheme updated after clickOn")
			eq(ctl.value, id, id .. ": control value updated")
			ok(btn.on == true and btn.ring.parts.TL:IsShown(), id .. ": clicked button marked chosen")
			ok(btn.label:IsTruncated() ~= true, id .. ": button label not truncated")
		end
	end

	T.clean(w)
end)

test("themeswitcher b8: every text colour passes WCAG AA contrast (4.5:1+) on all surfaces in every theme", function()
	local w = T.newWorld()
	local c = T.rider(w, T.ANA)
	T.settle(w)
	local Th = c.W.Theme

	for _, id in ipairs(NEW_THEMES) do
		ok(Th.THEMES[id] ~= nil, id .. " exists in T.THEMES")
	end

	local pairsToCheck = {
		{ "white", "black", 4.5 }, { "white", "nightTop", 4.5 }, { "white", "panel", 4.5 },
		{ "white", "card", 4.5 }, { "white", "hover", 4.5 }, { "white", "raised", 4.5 }, { "white", "well", 4.5 },
		{ "muted", "black", 4.5 }, { "muted", "panel", 4.5 }, { "muted", "card", 4.5 },
		{ "off", "card", 4.5 }, { "offText", "card", 4.5 },
		{ "ink", "gold", 4.5 }, { "ink", "accent", 4.5 },
		{ "accent", "black", 4.5 }, { "accent", "panel", 4.5 }, { "accent", "card", 4.5 },
		{ "gold", "black", 4.5 }, { "gold", "panel", 4.5 }, { "gold", "card", 4.5 },
		{ "goldLight", "black", 4.5 }, { "goldLight", "panel", 4.5 }, { "goldLight", "card", 4.5 },
		{ "teal", "black", 4.5 }, { "teal", "panel", 4.5 }, { "teal", "card", 4.5 },
		{ "amber", "black", 4.5 }, { "amber", "panel", 4.5 }, { "amber", "card", 4.5 },
		{ "red", "black", 4.5 }, { "red", "panel", 4.5 }, { "red", "card", 4.5 },
	}

	for _, id in ipairs(Th.THEME_ORDER) do
		local col = Th.THEMES[id].c
		for _, pair in ipairs(pairsToCheck) do
			local ratio = contrast(col[pair[1]], col[pair[2]])
			ok(ratio >= pair[3], ("%s: %s on %s contrast %.2f < %.1f"):format(id, pair[1], pair[2], ratio, pair[3]))
		end
	end

	T.clean(w)
end)

test("themeswitcher b8: every screen renders cleanly under Parchment, Ocean, and Rose with 0 errors", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	local r = T.rider(w, T.ANA)
	T.settle(w)
	T.goOnline(d, w, { dest = "Orgrimmar", price = 50000 })
	w:advance(2)

	r.W.db.coach = true
	d.W.db.coach = true
	r.W.UI.Toggle(true)
	d.W.UI.Toggle(true)
	w:advance(3)

	local ThR = r.W.Theme
	local ThD = d.W.Theme

	for _, id in ipairs(NEW_THEMES) do
		ok(ThR.THEMES[id] ~= nil, id .. " exists in T.THEMES")
		if ThR.THEMES[id] then
			local errBeforeR = #(r.W.errorLog or {})
			local errBeforeD = #(d.W.errorLog or {})

			ThR.SetTheme(id)
			ThD.SetTheme(id)
			w:advance(0.5)

			eq(ThR.activeTheme, id, id .. ": rider activeTheme set")
			eq(ThD.activeTheme, id, id .. ": driver activeTheme set")

			r.W.UI.Show("home")
			w:advance(0.3)
			r.W.UI.Show("confirm", T.BOB)
			w:advance(0.3)
			r.W.UI.SelectTab("Trips")
			w:advance(0.3)
			r.W.UI.OpenSettings()
			w:advance(0.3)
			r.W.UI.OpenSettings("window")
			w:advance(0.3)
			r.W.UI.OpenHelp("settings")
			w:advance(0.3)
			r.W.UI.CloseHelp(true)
			r.W.UI.CloseSettings(true)
			r.W.UI.SelectTab("Ride")
			r.W.UI.Show("home")
			w:advance(0.3)

			T.openDrive(d, w)
			w:advance(0.3)
			for _, scr in ipairs({ "crew", "messages", "earnings", "customers", "demand" }) do
				if d.W.Driver and d.W.Driver.screens and d.W.Driver.screens[scr] then
					d.W.Driver.ShowScreen(scr)
					w:advance(0.2)
				end
			end
			d.W.Driver.ShowScreen("console")
			w:advance(0.2)

			eq(#(r.W.errorLog or {}), errBeforeR, id .. ": 0 rider Lua errors")
			eq(#(d.W.errorLog or {}), errBeforeD, id .. ": 0 driver Lua errors")
		end
	end

	T.clean(w)
end)
