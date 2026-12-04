-- The fake game's language fonts: which font file each client language gives Wuber's text, which characters that font can
-- draw, how wide its glyphs are and how tall its lines. Used by tools/preview/textlayout.lua (width and line height of a
-- FontString set to one of these fonts), by the harness (STANDARD_TEXT_FONT of a localised client) and by the glyph tests
-- (tests/localisation/glyph_coverage_test.lua, font_model_test.lua) and the layout sweep's "tofu" kind.
--   local LF = dofile("tests/lib/locale_fonts.lua")
--   LF.LOCALES                         enUS deDE frFR esES esMX ptBR ruRU koKR zhCN zhTW
--   LF.locale[loc]                     { standard = STANDARD_TEXT_FONT of that client, wuber = the file Wuber's text takes
--                                        (Core/Locale.lua Locale.Font; nil = Inter), face = id of LF.faces, guess = {..} }
--   LF.wuberFont(loc, weight)          the path Wuber's text is drawn in on that client (Inter weight, or the client font)
--   LF.face(path)                      the face model of a font file (by its file name, any case), or nil: not modelled
--   LF.covers(path, cp)                true / false / nil (nil: that font is not modelled)
--   LF.problem(path, text)             nil, or why the text cannot be drawn: invalid UTF-8 (a split letter) or the first
--                                      character the font lacks. Colour codes, |T..|t and |H..|h are not text.
--   LF.validUtf8(s)                    true, or false and the byte position of the first bad byte
--   LF.wide(cp)                        true when cp is a full-width character (Han, Hangul, kana, CJK punctuation, fullwidth forms)
--   LF.lineMul(path)                   the line step of that font relative to Inter's (1.0 for every Latin font and for ARIALN)
--   LF.widthModel(name)                for tools/preview/textlayout.lua: { adv, fallback, wide, asc, desc, lineMul } of the CJK faces
-- What is REAL, what is a STAND-IN and what is a GUESS (the game's own fonts are packed in its data, none is on disk):
--   Inter                     REAL: the shipped files, cmap from the files, widths tools/preview/fontmetrics.lua
--   ARIALN.TTF (ruRU)         widths: STAND-IN, Arial x 0.82 (tools/preview/fontmetrics.py), now with Cyrillic; coverage: GUESS
--   2002.TTF (koKR)           coverage GUESS (KS X 1001); widths STAND-IN (malgun.ttf)
--   ARKai_T.ttf (zhCN)        coverage GUESS (GB2312); widths STAND-IN (msyh.ttc)
--   bLEI00D.ttf (zhTW)        the FILE NAME is a GUESS (the zhTW client's STANDARD_TEXT_FONT; Core/Locale.lua falls back to
--                             ARKai_T when it has no STANDARD_TEXT_FONT); coverage GUESS (Big5); widths STAND-IN (msjh.ttc)
-- Game-measured numbers (the Lab's ruler probe on a deDE client, English strings; the game measured NO translated string and NO Cyrillic,
-- Hangul or Han string): line height = the font size (1.0) for Inter, Arial Narrow and Friz Quadrata; width game/raw median 1.024 for ARIALN
-- at 13 (tools/preview/textlayout.lua TL.FONT_RATIOS) and 1.03 to 1.04 for Inter (TL.RATIOS). Everything for the CJK fonts below is the
-- Windows stand-in, not a game measurement.
-- Full-width advance ~1.0 em is what the stand-ins measure (Han in msyh and msjh, Hangul in malgun); the game's own fonts may
-- differ a little. Latin letters inside a CJK font take the stand-in's Latin advances. Line height: the stand-in's ascent +
-- descent over Inter's (CJK text is taller).
local here = (debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):match("^(.*)/[^/]*$")) or "."
local DATA = dofile(here .. "/locale_font_data.lua")
local METRICS = dofile(here .. "/../../tools/preview/fontmetrics.lua")

local LF = {}
LF.LOCALES = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
LF.INTER = { regular = "Interface\\AddOns\\Wuber\\Media\\fonts\\Inter-Regular.ttf", medium = "Interface\\AddOns\\Wuber\\Media\\fonts\\Inter-Medium.ttf",
	bold = "Interface\\AddOns\\Wuber\\Media\\fonts\\Inter-Bold.ttf" }

-- code point ranges ("20-7e,a0") -> a sorted list; lookup by bisection
local function parse(s)
	local lo, hi = {}, {}
	for a, b in s:gmatch("(%x+)%-?(%x*)") do
		lo[#lo + 1] = tonumber(a, 16)
		hi[#hi + 1] = b ~= "" and tonumber(b, 16) or tonumber(a, 16)
	end
	return { lo = lo, hi = hi }
end
local function inSet(set, cp)
	local lo, hi, a, b = set.lo, set.hi, 1, #set.lo
	while a <= b do
		local m = math.floor((a + b) / 2)
		if cp < lo[m] then b = m - 1 elseif cp > hi[m] then a = m + 1 else return true end
	end
	return false
end
local function setFromRanges(list) -- { {lo,hi}, ... } in order
	local s = { lo = {}, hi = {} }
	for i, r in ipairs(list) do s.lo[i], s.hi[i] = r[1], r[2] end
	return s
end

local COVER = {
	inter = parse(DATA.cover.inter),       -- REAL (Inter's cmap)
	gb2312 = parse(DATA.cover.gb2312),     -- GUESS: the model of ARKai_T.ttf
	big5 = parse(DATA.cover.big5),         -- GUESS: the model of the zhTW client font
	ksx1001 = parse(DATA.cover.ksx1001),   -- GUESS: the model of 2002.TTF
	-- GUESS: Fonts\ARIALN.TTF on a Russian client = Latin-1 + Latin Extended-A + Cyrillic + General Punctuation (Arial Narrow's
	-- own set is wider, with Greek and more symbols; this is the part Wuber relies on, plus the numero sign U+2116 of the Windows-1251 set
-- the Russian locale file uses; refine with in-game evidence)
	arialn = setFromRanges({ { 0x20, 0x7E }, { 0xA0, 0x17F }, { 0x400, 0x4FF }, { 0x2000, 0x206F }, { 0x2116, 0x2116 } }),
}

-- full-width characters (East Asian Wide / Fullwidth, as the CJK fonts draw them: one em)
local WIDE = setFromRanges({ { 0x1100, 0x11FF }, { 0x2E80, 0x303F }, { 0x3040, 0x30FF }, { 0x3100, 0x318F }, { 0x31F0, 0x31FF },
	{ 0x3200, 0x33FF }, { 0x3400, 0x4DBF }, { 0x4E00, 0x9FFF }, { 0xA960, 0xA97F }, { 0xAC00, 0xD7AF }, { 0xF900, 0xFAFF },
	{ 0xFE30, 0xFE4F }, { 0xFF00, 0xFF60 }, { 0xFFE0, 0xFFE6 } })
function LF.wide(cp) return inSet(WIDE, cp) end

local INTER_H = (METRICS["inter-regular.ttf"].asc + METRICS["inter-regular.ttf"].desc)

-- a CJK face: Latin advances and the full-width advance from the Windows stand-in; lines taller than Inter's
local function cjk(stand, wideKey, cover, guessWhy)
	local s = DATA.stand[stand]
	local full = s.wide[wideKey]
	return { cover = COVER[cover], coverName = cover, stand = stand, adv = s.adv, full = full, fallback = s.adv[110],
		asc = s.asc, desc = s.desc, lineMul = (s.asc + s.desc) / INTER_H, guess = guessWhy }
end

-- the faces by file name (lower case)
LF.faces = {
	["inter-regular.ttf"] = { cover = COVER.inter, coverName = "inter", real = true, lineMul = 1.0 },
	["inter-medium.ttf"] = { cover = COVER.inter, coverName = "inter", real = true, lineMul = 1.0 },
	["inter-bold.ttf"] = { cover = COVER.inter, coverName = "inter", real = true, lineMul = 1.0 },
	["arialn.ttf"] = { cover = COVER.arialn, coverName = "arialn", lineMul = 1.0, guess = "coverage (Latin-1, Latin Ext-A, Cyrillic, General Punctuation); widths are Arial x 0.82" },
	["arkai_t.ttf"] = cjk("msyh", "han", "gb2312", "coverage = the GB2312 set; widths from msyh.ttc"),
	["blei00d.ttf"] = cjk("msjh", "hant", "big5", "the file name, coverage = the Big5 set; widths from msjh.ttc"),
	["2002.ttf"] = cjk("malgun", "hangul", "ksx1001", "coverage = KS X 1001 (2350 Hangul syllables, no modern others); widths from malgun.ttf"),
}
LF.faces["2002.ttf"].guess = "coverage = KS X 1001 (2350 Hangul syllables; most modern syllables are missing); widths from malgun.ttf"

LF.locale = {}
for _, l in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR" }) do
	LF.locale[l] = { standard = "Fonts\\FRIZQT__.TTF", wuber = nil, face = "inter-regular.ttf" }
end
-- (the Russian client's own standard font is believed to be FRIZQT___CYR.TTF; Wuber does not use it: it takes ARIALN.TTF)
LF.locale.ruRU = { standard = "Fonts\\FRIZQT___CYR.TTF", wuber = "Fonts\\ARIALN.TTF", face = "arialn.ttf", guess = { "standard" } }
LF.locale.koKR = { standard = "Fonts\\2002.TTF", wuber = "Fonts\\2002.TTF", face = "2002.ttf", guess = { "coverage", "widths" } }
LF.locale.zhCN = { standard = "Fonts\\ARKai_T.ttf", wuber = "Fonts\\ARKai_T.ttf", face = "arkai_t.ttf", guess = { "coverage", "widths" } }
-- GUESS: the zhTW client's STANDARD_TEXT_FONT is Fonts\bLEI00D.ttf (Core/Locale.lua falls back to ARKai_T when the global is missing)
LF.locale.zhTW = { standard = "Fonts\\bLEI00D.ttf", wuber = "Fonts\\bLEI00D.ttf", face = "blei00d.ttf", guess = { "file", "coverage", "widths" } }

local function base(path) return (tostring(path or ""):gsub("\\", "/"):match("([^/]+)$") or ""):lower() end
LF.base = base
function LF.face(path) return LF.faces[base(path)] end
function LF.wuberFont(loc, weight)
	local l = LF.locale[loc]
	if not l then return nil end
	return l.wuber or LF.INTER[weight or "regular"]
end

function LF.covers(path, cp)
	local f = LF.face(path)
	if not f then return nil end
	return inSet(f.cover, cp)
end

-- the next UTF-8 character at i: cp, length, or nil, nil (not valid UTF-8 there: a lone continuation byte, a cut lead byte,
-- an overlong form, a surrogate or past U+10FFFF)
local function char(s, i)
	local c = s:byte(i)
	if c < 0x80 then return c, 1 end
	local n, cp, min
	if c >= 0xC2 and c < 0xE0 then n, cp, min = 2, c % 32, 0x80
	elseif c >= 0xE0 and c < 0xF0 then n, cp, min = 3, c % 16, 0x800
	elseif c >= 0xF0 and c < 0xF5 then n, cp, min = 4, c % 8, 0x10000
	else return nil end
	for k = 1, n - 1 do
		local b = s:byte(i + k)
		if not b or b < 0x80 or b > 0xBF then return nil end
		cp = cp * 64 + (b % 64)
	end
	if cp < min or cp > 0x10FFFF or (cp >= 0xD800 and cp < 0xE000) then return nil end
	return cp, n
end
LF.char = char
-- the UTF-8 bytes of a code point (Lua 5.1 has no utf8 library)
function LF.chr(cp)
	if cp < 0x80 then return string.char(cp) end
	if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64) end
	if cp < 0x10000 then return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64) end
	return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64, 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end
function LF.validUtf8(s)
	local i = 1
	while i <= #s do
		local cp, n = char(s, i)
		if not cp then return false, i end
		i = i + n
	end
	return true
end

-- the text the font is asked to draw: colour codes, hyperlinks and inline textures are not glyphs
local function plain(text)
	text = tostring(text or "")
	text = text:gsub("||", "\1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n"):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1")
	return text
end
LF.plain = plain

-- nil when the text can be drawn in that font; else "invalid UTF-8 at byte N" or "U+XXXX not in <font>" (+ the character)
function LF.problem(path, text)
	local s = plain(text)
	local f = LF.face(path)
	local i = 1
	while i <= #s do
		local cp, n = char(s, i)
		if not cp then
			return ("invalid UTF-8 at byte %d (%s...)"):format(i, s:sub(math.max(1, i - 6), i + 3):gsub("[%z\1-\31]", "?")), "utf8", i
		end
		if f and cp > 0x20 and cp ~= 0xA0 and cp ~= 1 and not inSet(f.cover, cp) then
			return ("U+%04X %s is not in %s (%s)"):format(cp, s:sub(i, i + n - 1), base(path), f.coverName), "glyph", i, cp
		end
		i = i + n
	end
	return nil
end

-- (GUESS, derived from the finding itself) what the real client does to a UTF-8 letter cut in two and then upper-cased:
-- Settings/Rows.lua headingText() does rest:sub(1, 1):upper() .. rest:sub(2), which on "приглашения" upper-cases the lone lead
-- byte D0 and glues the rest back; the ruRU client drew "▯риглашения" (first letter a box), so its upper() / lower() do not hand
-- a dangling lead byte back unchanged. Plain C Lua does (the fake game's headingText was whole). LF.installCaseModel() makes
-- string.upper and string.lower break such a byte (it becomes 0xFF, never valid UTF-8) so the "tofu" kind sees it. Only the
-- layout sweep of a localised client installs it (tests/layout/run.lua); nothing else changes.
function LF.installCaseModel()
	if LF.caseInstalled then return end
	LF.caseInstalled = { upper = string.upper, lower = string.lower }
	local function broken(s)
		local n = #s
		for k = 0, 2 do
			local b = s:byte(n - k)
			if not b or b < 0x80 then return s end
			if b >= 0xC0 then
				local need = b >= 0xF0 and 3 or b >= 0xE0 and 2 or 1
				if k < need then return s:sub(1, n - k - 1) .. "\255" .. s:sub(n - k + 1) end
				return s
			end
		end
		return s
	end
	string.upper = function(s) local r = LF.caseInstalled.upper(s) if type(s) == "string" and #s > 0 and s:byte(#s) >= 0x80 then r = broken(r) end return r end
	string.lower = function(s) local r = LF.caseInstalled.lower(s) if type(s) == "string" and #s > 0 and s:byte(#s) >= 0x80 then r = broken(r) end return r end
end
function LF.removeCaseModel()
	if LF.caseInstalled then string.upper, string.lower = LF.caseInstalled.upper, LF.caseInstalled.lower LF.caseInstalled = nil end
end

-- every string a Wuber/Locales/<loc>.lua file gives: { { key, value }, ... } in file order (the English key is the text the code
-- writes; the value is what that client shows). root = the repository (or worktree) folder. Reads the file, no list of strings.
function LF.pack(root, loc)
	local chunk, err = loadfile(root .. "/Wuber/Locales/" .. loc .. ".lua")
	if not chunk then error(err, 0) end
	local W = { LocalePacks = {}, Module = function(_, t) return t end }
	chunk("Wuber", W)
	local out = {}
	local L = setmetatable({}, { __newindex = function(_, k, v) out[#out + 1] = { k, v } end })
	W.LocalePacks[loc](L)
	return out
end

function LF.lineMul(path)
	local f = LF.face(path)
	return f and f.lineMul or 1.0
end

-- for tools/preview/textlayout.lua: the width model of the CJK faces (Inter and ARIALN keep tools/preview/fontmetrics.lua)
function LF.widthModel(name)
	local f = LF.faces[base(name)]
	if not f or not f.stand then return nil end
	return { adv = f.adv, fallback = f.fallback, full = f.full, asc = f.asc, desc = f.desc, lineMul = f.lineMul }
end

return LF
