-- The fake game's language fonts (tests/lib/locale_fonts.lua): the table per locale agrees with Wuber's own (Core/Locale.lua), the CJK
-- widths are full-width, ARIALN has Cyrillic, CJK lines are taller than Inter's, and English widths did not change.
-- Every number is about a Windows stand-in or a guess about the game's own font (said in the model); this pins that the model keeps
-- its shape, not that the game's fonts are exactly so.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local root = H.root
local LF = dofile(root .. "/tests/lib/locale_fonts.lua")
local TL = dofile(root .. "/tools/preview/textlayout.lua")
local function near(a, b, tol, msg) ok(math.abs(a - b) <= (tol or 0.0001), (msg or "") .. ": got " .. tostring(a) .. ", want " .. tostring(b)) end

for _, loc in ipairs(LF.LOCALES) do
	test("font model: " .. loc .. "'s font table is what Core/Locale.lua gives Wuber's text on that client", function()
		local w = T.newWorld()
		local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", locale = loc, languageOn = true, addons = { "Wuber" } })
		w:advance(3)
		local row = LF.locale[loc]
		ok(row, "no font table for " .. loc)
		local font = c.W.Locale.font
		eq(font, row.wuber, loc .. ": W.Locale.font (nil = Inter)")
		eq(c.W.Locale.Font(), row.wuber, loc .. ": W.Locale.Font()")
		if row.wuber then eq(c.W.Theme.FONT, row.wuber, loc .. ": the theme's text font") end
		if loc == "koKR" or loc == "zhCN" or loc == "zhTW" then eq(c.env.STANDARD_TEXT_FONT, row.standard, loc .. ": STANDARD_TEXT_FONT of the client") end
		ok(LF.face(LF.wuberFont(loc, "regular")), loc .. ": the font Wuber draws in has a face model")
	end)
end

test("font model: zhTW's file name and the CJK widths are marked guesses; which letters a font has is read from its file", function()
	local has = {}
	for _, g in ipairs(LF.locale.zhTW.guess) do has[g] = true end
	ok(has.file and has.widths and not has.coverage, "zhTW: file and widths are guesses")
	for _, loc in ipairs({ "ruRU", "koKR", "zhCN" }) do
		local g = {}
		for _, x in ipairs(LF.locale[loc].guess) do g[x] = true end
		ok((g.widths or g.standard) and not g.coverage, loc .. " says what is a guess")
	end
	ok(LF.faces["inter-regular.ttf"].real and not LF.faces["inter-regular.ttf"].guess, "Inter is the real font")
end)

test("font model: CJK full-width characters are one em in the CJK fonts (measured on the stand-ins)", function()
	TL.RAW = true
	local cases = { { "Fonts\\ARKai_T.ttf", 0x56FD }, { "Fonts\\bLEI00D.ttf", 0x570B }, { "Fonts\\2002.TTF", 0xD55C } }
	for _, cs in ipairs(cases) do
		local w = TL.width(cs[1], 14, LF.chr(cs[2]) .. LF.chr(cs[2]) .. LF.chr(cs[2]) .. LF.chr(cs[2]))
		near(w / (4 * 14), 1.0, 0.06, cs[1] .. ": one em per full-width character")
	end
	-- kana, CJK punctuation and fullwidth forms are full-width too, in any CJK font
	for _, cp in ipairs({ 0x3042, 0x3002, 0xFF0C, 0xFF21 }) do
		near(TL.width("Fonts\\ARKai_T.ttf", 14, LF.chr(cp)) / 14, 1.0, 0.06, ("U+%04X"):format(cp))
	end
	-- a Latin letter in a CJK font takes the stand-in's own advance, not the full width and not the width of "n" of another font
	local n, a = TL.width("Fonts\\ARKai_T.ttf", 14, "n") / 14, TL.width("Fonts\\ARKai_T.ttf", 14, "A") / 14
	ok(n > 0.45 and n < 0.7 and a > n, "Latin advances of the CJK stand-in: n=" .. n .. " A=" .. a)
	TL.RAW = nil
end)

test("font model: a CJK character in a Latin font is measured as a box of one em, not as the width of 'n' (it was half that)", function()
	TL.RAW = true
	local han = TL.width("Interface\\AddOns\\Wuber\\Media\\fonts\\Inter-Regular.ttf", 14, LF.chr(0x56FD))
	near(han / 14, 1.0, 0.0001, "Han in Inter")
	TL.RAW = nil
end)

test("font model: ARIALN has the Cyrillic letters (the Russian text is measured by its letters, not by the width of 'n')", function()
	local FONTS = dofile(root .. "/tools/preview/fontmetrics.lua")
	local m = FONTS["arialn.ttf"]
	local missing = 0
	for cp = 0x410, 0x44F do if not m.adv[cp] then missing = missing + 1 end end
	eq(missing, 0, "the Cyrillic capitals and small letters А-я")
	ok(m.adv[0x401] and m.adv[0x451], "Ё and ё")
	-- ruRU text: a wide letter (Ш) and a narrow one (л) differ, which a flat "n" fallback could not do
	TL.RAW = true
	local wide = TL.width("Fonts\\ARIALN.TTF", 14, LF.chr(0x428))
	local narrow = TL.width("Fonts\\ARIALN.TTF", 14, LF.chr(0x44C))
	ok(wide > narrow + 0.5, "Ш " .. wide .. " wider than ь " .. narrow)
	TL.RAW = nil
end)

test("font model: English widths did not change (the Latin advances of Inter and ARIALN are the numbers they were)", function()
	TL.RAW = true
	-- the raw advances (no game ratio, no pixel snapping), as tools/preview/fontmetrics.py wrote them before the Cyrillic range was added
	local want = {
		{ "inter-regular.ttf", 14, "Where to?", 67.7362 },
		{ "inter-medium.ttf", 14, "Drivers online", 92.582 },
		{ "inter-bold.ttf", 11, "Ride", 23.6918 },
		{ "arialn.ttf", 12, "Where to?", 45.3924 },
	}
	for _, w in ipairs(want) do
		local got = TL.width("Fonts\\" .. w[1], w[2], w[3])
		near(got, w[4], 0.01, w[1] .. " " .. w[3])
	end
	TL.RAW = nil
end)

test("font model: ARIALN carries the game-measured width ratio (1.024 at size 13) and Inter keeps its own table", function()
	TL.RAW = nil
	local raw = (function() TL.RAW = true local w = TL.width("Fonts\\ARIALN.TTF", 13, "Where to?") TL.RAW = nil return w end)()
	near(TL.width("Fonts\\ARIALN.TTF", 13, "Where to?") / raw, 1.024, 0.0005, "ARIALN at 13: the ruler probe's median of 53 strings")
	near(TL.ratio(14), 1.04, 0.0005, "Inter at 14 (the table measured on 2.4.3)")
	near(TL.ratio(11), 1.06, 0.0005, "Inter at 11")
end)

test("font model: CJK lines are taller than Inter's, Latin and ARIALN lines are not", function()
	for _, f in ipairs({ "Fonts\\ARKai_T.ttf", "Fonts\\bLEI00D.ttf", "Fonts\\2002.TTF" }) do
		local m = LF.lineMul(f)
		ok(m > 1.05 and m < 1.2, f .. " line height " .. m .. " x Inter's")
	end
	eq(LF.lineMul("Fonts\\ARIALN.TTF"), 1.0, "ARIALN keeps the line step it had")
	eq(LF.lineMul(LF.INTER.regular), 1.0, "Inter")
	local one = TL.layout("Fonts\\2002.TTF", 14, "a\nb", { width = 100 })
	local inter = TL.layout(LF.INTER.regular, 14, "a\nb", { width = 100 })
	ok(one.height > inter.height * 1.05, "two Korean lines " .. one.height .. " tall, two Inter lines " .. inter.height)
end)

test("font model: the glyph data stays small (the generated file under 120 KB)", function()
	local f = assert(io.open(root .. "/tests/lib/locale_font_data.lua", "rb"))
	local n = #f:read("*a")
	f:close()
	ok(n < 120 * 1024, "locale_font_data.lua is " .. n .. " bytes")
end)
