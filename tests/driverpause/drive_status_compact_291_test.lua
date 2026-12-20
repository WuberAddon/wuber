-- 2.9.1: the Drive tab's status card and its button row are compact, and the band's pills always show their words.
-- The maintainer, testing the 2.9.0 RC: "the big button area and the buttons underneath it take up far too much
-- vertical space in the main window"; in the same shot the Part-time clock showed as an EMPTY white pill (white words on
-- a white fill). Wuber/UI/Driver/State.lua (HERO_H, SLOT_H, PILL_H, the gaps), Build.lua (D.BAND_INK, the band pills).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- a Warlock driver with the Drive tab's console up (the welcome skipped, as "Just open the console" does)
local function console(size, theme, open)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = d.W
	if size then W.UI.SetSize(size) end
	if theme then W.Theme.SetTheme(theme) end
	W.UI.Toggle(true)
	w:advance(2)
	pcall(W.UI.SelectTab, "Drive")
	w:advance(2)
	local St = W.Mod("UI.Driver.State")
	local ch = St and St.Char and St.Char()
	if ch then ch.welcomed = true end
	pcall(W.Driver.Refresh)
	w:advance(1)
	if open then pcall(W.Driver.SetOnline, true) w:advance(2) end
	return w, d, W.Driver.ui and W.Driver.ui.console
end

-- WCAG contrast of two colours (r, g, b in 0..1)
local function lum(r, g, b)
	local function ch(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
end
local function contrast(a, b)
	local la, lb = lum(a[1], a[2], a[3]), lum(b[1], b[2], b[3])
	if la < lb then la, lb = lb, la end
	return (la + 0.05) / (lb + 0.05)
end

test("drive status compact: the card is its words plus padding and the row is shorter (Medium and Small, closed and open)", function()
	for _, size in ipairs({ "medium", "small" }) do
		for _, open in ipairs({ false, true }) do
			local w, d, v = console(size, nil, open)
			local how = size .. (open and " open" or " closed") .. ": "
			ok(v ~= nil, how .. "the console is up")
			if v then
				-- in the game's own units (the window's size is a scale over them)
				eq(v.hero:GetHeight(), 132, how .. "the card (was 146)")
				eq(v.slot:GetHeight(), 100, how .. "the big button's slot: the floating button's own height (was 112)")
				eq(v.open:GetHeight(), 36, how .. "Open / Pause / Advertise (was 40)")
				eq(v.pause:GetHeight(), 36, how .. "Pause")
				eq(v.advert:GetHeight(), 36, how .. "Advertise")
				-- from the card's top to the row's bottom: 132 + 8 + 36 (was 146 + 12 + 40)
				local span = (v.hero:GetTop() or 0) - (v.open:GetBottom() or 0)
				ok(math.abs(span - 176) < 0.01, how .. "card and row together 176 (was 198): " .. tostring(span))
				-- the page under them starts 8 below the row (was 12), so more of it shows
				local gap = (v.open:GetBottom() or 0) - (v.scroll:GetTop() or 0)
				ok(math.abs(gap - (v.rowExtra and -(v.rowExtra) + 8 or 8)) < 0.01 or math.abs(gap - 8) < 0.01, how .. "row to page 8: " .. tostring(gap))
				-- the band's pills sit in the card's top band, clear of the slot (the big button lies over the slot)
				for _, p in ipairs({ v.clock, v.skip }) do
					ok((v.hero:GetTop() or 0) - (p:GetTop() or 0) >= 4 - 0.01, how .. "a band pill is 4 under the card's top")
					ok((p:GetBottom() or 0) - (v.slot:GetTop() or 0) >= 0, how .. "a band pill ends above the slot")
				end
				-- docked, the big button is exactly over the slot (it takes the slot's size; its code is not changed)
				local b = d.W.Drive and d.W.Drive.button
				if open and b and b:IsShown() then
					local sr, br = H.rect(v.slot), H.rect(b)
					ok(sr and br and math.abs(sr.w - br.w) < 0.5 and math.abs(sr.h - br.h) < 0.5
						and math.abs(sr.l - br.l) < 0.5 and math.abs(sr.b - br.b) < 0.5, how .. "the big button is docked over the slot")
				end
			end
			eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end
end)

test("drive status compact: the Part-time clock and Skip show their words in every look, even drawn without see-through", function()
	local w, d, v = console()
	local Th = d.W.Theme
	ok(v ~= nil, "the console is up")
	local looks = {}
	for _, id in ipairs(Th.THEME_ORDER or {}) do looks[#looks + 1] = id end
	for _, id in ipairs({ "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe" }) do
		looks[#looks + 1] = id
	end
	local seen = 0
	for _, id in ipairs(looks) do
		if pcall(Th.SetTheme, id) and Th.activeTheme == id then
			seen = seen + 1
			w:advance(0.5)
			pcall(d.W.Driver.Refresh)
			w:advance(0.5)
			for name, p in pairs({ clock = v.clock, skip = v.skip }) do
				local fillTok = p.fill.colour
				eq(fillTok, "ink", id .. ": the " .. name .. " pill's fill is the look's ink")
				local r, g, b = Th.RGB(fillTok)
				local tr, tg, tb = p.label:GetTextColor()
				-- the fill at FULL strength (the maintainer's game drew the old one opaque) still leaves the words readable
				local c = contrast({ r, g, b }, { tr, tg, tb })
				ok(c >= 4.5, ("%s: the %s pill's words on its fill, opaque: contrast %.2f"):format(id, name, c))
			end
		end
	end
	ok(seen >= 9, "looks checked: " .. seen)
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
