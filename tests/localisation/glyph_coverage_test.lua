-- Glyph coverage: every string of every Wuber/Locales/<loc>.lua must be drawable by the font that language's client gives Wuber's text
-- (tests/lib/locale_fonts.lua: Inter on the Latin languages, ARIALN on ruRU, 2002.TTF on koKR, ARKai_T on zhCN, bLEI00D on zhTW).
-- The test READS the locale files (no list of strings): a new or changed string is checked the next run. It fails naming the locale
-- and the KEY, and why (a character the font lacks, or a letter cut in two that is no valid UTF-8). The failures that exist today are
-- in tests/localisation/glyph_known_failures.lua: they pass while they fail and go red once fixed (take the line off then).
-- Which letters each font has was read from the font files, the game's own out of the installed client (tools/fonts/game-fonts.py).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local root = H.root
local LF = dofile(root .. "/tests/lib/locale_fonts.lua")
local KNOWN = dofile(T.dir .. "/localisation/glyph_known_failures.lua")

local FONT = { ruRU = "Fonts\\ARIALN.TTF", koKR = "Fonts\\2002.TTF", zhCN = "Fonts\\ARKai_T.ttf", zhTW = "Fonts\\bLEI00D.ttf" }
local INTER = LF.INTER.regular

for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("glyph coverage: every string of " .. loc .. ".lua is drawable by the font that client gives Wuber", function()
		local font = LF.wuberFont(loc, "regular")
		local rows = LF.pack(root, loc)
		-- the loader sees every entry of the file (a line L["key"] = ...), so a new string cannot slip past it
		local f = assert(io.open(root .. "/Wuber/Locales/" .. loc .. ".lua", "rb"))
		local lines = 0
		for line in f:lines() do if line:find('^L%["') or line:find("^L%[%[") then lines = lines + 1 end end
		f:close()
		ok(#rows >= lines and #rows > 3000, loc .. ": the loader read " .. #rows .. " strings, the file has " .. lines .. " entries")
		local known, fails, stale = KNOWN[loc] or {}, {}, {}
		local failing = {}
		for _, r in ipairs(rows) do
			local key, value = r[1], r[2]
			local why = type(value) ~= "string" and "the value is not a string" or LF.problem(font, value)
			if why then
				failing[key] = true
				if not known[key] then fails[#fails + 1] = ('%s key "%s": %s'):format(loc, key:sub(1, 80), why) end
			end
		end
		for key in pairs(known) do if not failing[key] then stale[#stale + 1] = key end end
		table.sort(stale)
		ok(#fails == 0, #fails .. " string(s) the font cannot draw:\n  " .. table.concat(fails, "\n  "))
		ok(#stale == 0, "now drawable: take it off tests/localisation/glyph_known_failures.lua: " .. table.concat(stale, "; "))
	end)
end

-- Planted bad strings: the check must catch each of these (a checker that passes everything would pass the real files too).
test("glyph coverage: a Chinese character is caught on koKR (and every Hangul syllable draws)", function()
	local outside = LF.chr(0x56FD)
	local why = LF.problem(FONT.koKR, "\236\149\136\235\133\149 " .. outside)
	ok(why and why:find("U%+56FD"), "got " .. tostring(why))
	for cp = 0xAC00, 0xD7A3 do if LF.problem(FONT.koKR, LF.chr(cp)) then error(("U+%04X"):format(cp)) end end
end)

test("glyph coverage: a Hangul syllable is caught on zhCN, a simplified-only character on zhTW", function()
	local why = LF.problem(FONT.zhCN, "Wuber " .. LF.chr(0xD55C))
	ok(why and why:find("U%+D55C"), "got " .. tostring(why))
	eq(LF.problem(FONT.zhCN, LF.chr(0x5B78)), nil, "the traditional form draws on zhCN too (its font has all of GBK)")
	eq(LF.problem(FONT.zhCN, LF.chr(0x5B66)), nil, "the simplified form draws on zhCN")
	eq(LF.problem(FONT.zhTW, LF.chr(0x5B78)), nil, "the traditional form draws on zhTW")
	ok(LF.problem(FONT.zhTW, LF.chr(0x5B66)), "the simplified form is not in the font")
end)

test("glyph coverage: a letter cut in two (not valid UTF-8) is caught, whole or in the middle of a string", function()
	local word = "\208\191\209\128\208\184\208\179\208\187" -- "прегл"-like Cyrillic: lead byte D0 + BF ...
	eq(LF.problem(FONT.ruRU, word), nil, "whole Cyrillic draws in ARIALN")
	local cut = ("\208\191"):sub(1, 1):upper() .. ("\208\191"):sub(2) .. "x"
	eq(LF.problem(FONT.ruRU, cut), nil, "plain C Lua puts a cut letter back together: nothing to see (the real client broke it, see the case model)")
	local split = word:sub(1, 1) .. "x" .. word:sub(2) -- a byte-wise split
	local why, how = LF.problem(FONT.ruRU, split)
	ok(why and how == "utf8", "got " .. tostring(why))
	ok(LF.problem(INTER, "Wuber " .. word), "Cyrillic is not drawable by Inter (Latin only)")
	ok(not LF.validUtf8("\255"), "a lone 0xFF byte is not UTF-8")
end)

test("glyph coverage: the real files are checked against the font their locale gets, and a letter outside it is named by locale and key", function()
	-- the failure message names locale and key: plant a string in a copy of the rows and judge it as the test above does
	local rows = LF.pack(root, "koKR")
	rows[#rows + 1] = { "A key added later", "text " .. LF.chr(0x56FD) }
	local font, found = LF.wuberFont("koKR", "regular"), nil
	for _, r in ipairs(rows) do if LF.problem(font, r[2]) and r[1] == "A key added later" then found = r end end
	ok(found, "a new string with a missing character is found by its key")
end)
