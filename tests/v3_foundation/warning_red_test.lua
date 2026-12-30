-- Version 3, Theme.Tokens: a warning is red on dark glass, not a pale pink that reads as plain text, and it can still be read at the
-- brightest place of the window over a white world. Loaded by tests/run.lua.
local T = ...
local test, ok = T.test, T.ok

local function toward(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end
-- the least contrast a colour has where words stand, snow behind the glass: the glass, its gleam, the portal's light, the shade
local function least(Th, colour)
	local top, foot, gleam, halo, shade = Th.Look("win.top"), Th.Look("win.low"), Th.Look("win.sheen"), Th.Look("win.halo"), Th.Look("text.shade")
	local worst
	for _, at in ipairs({ { 29, 4 }, { 29, 21 }, { 104, 57 }, { 180, 57 }, { 29, 100 }, { 80, 160 }, { 180, 260 }, { 180, 360 }, { 29, 480 }, { 180, 620 } }) do
		local x, y = at[1], at[2]
		local c = toward({ 1, 1, 1 }, toward(top, foot, y / 640), top[4] + (foot[4] - top[4]) * y / 640)
		c = toward(c, gleam, gleam[4] * math.max(0, 1 - (((x - 29) / 302) ^ 2 + (y / 206) ^ 2) ^ 0.5))
		c = toward(c, halo, halo[4] * math.max(0, 1 - ((x - 180) ^ 2 + (y - 160) ^ 2) ^ 0.5 / 220))
		local n = Th.Contrast(colour, toward(c, shade, shade[4]))
		worst = math.min(worst or n, n)
	end
	return worst
end

test("v3 warnings: red in every look and every dark theme, and readable at the brightest place", function()
	local w = T.newWorld()
	local W = T.rider(w, T.TESTCHAR, {}).W
	w:advance(5)
	local Th = W.Theme
	local n = 0
	for look in pairs(Th.LOOKS) do
		Th.SetLook(look)
		for theme in pairs(Th.THEMES) do
			Th.SetTheme(theme)
			if not Th.IsLight() then
				n = n + 1
				for _, role in ipairs({ "warn", "bad", "danger2" }) do
					local c, plain, what = Th.C[role], Th.C.red, look .. ", " .. theme .. ", " .. role
					local hue = math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3])
					local full = math.max(plain[1], plain[2], plain[3]) - math.min(plain[1], plain[2], plain[3])
					ok(hue >= full * 0.58, ("%s: %.2f of colour, the theme's red has %.2f"):format(what, hue, full))
					ok(least(Th, c) >= 2.95, ("%s: %.2f to 1 at the brightest place"):format(what, least(Th, c)))
				end
			end
		end
	end
	ok(n >= 12, "dark themes were looked at: " .. n)
	T.clean(w)
end)
