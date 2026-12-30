-- Module: Core.Locale
-- Purpose: the words Wuber shows, in the language of the game client. A key is the exact English text and a
--   missing key shows itself, so a client without a translation reads English. The translations are
--   Wuber/Locales/<locale>.lua (one per language, listed in Wuber.toc before this file); each adds a function to
--   W.LocalePacks, and this file runs the client's one at load, before any file that reads W.L at load.
-- API: W.L, W.LC, W.Lf, W.Format, W.Plural, W.LWords, W.Locale (Code, Client, LANGUAGES, CHOICES, ON, Offered, Wanted,
--   Active, Decimal, ShortDate, Saved, Command, fallbacks, PluralForm, Font, font, look, ScriptFont, OneFont, FontGone, Drawable, Use, Packs, Building, Add)
-- Internals: L, packs, SHORT_MONTHS, apply, fillWords, builders, rebuild, english, pluralRule, FONTS, COVER, BIG5, LOOK, fellBack
-- Uses: (none)
-- Later: (none)
-- Events: (none)
-- Standalone: yes
-- Test: tests/locale/gate_test.lua
-- From: Polestar (addon/Polestar/Core/Init.lua "Translations", Core/Locale.lua and Theme/Theme.lua ScriptFont),
--   Copyright (c) 2026 The Polestar authors, GPL-3.0 (see docs/THIRD-PARTY.md).
--   Modified for Wuber: one Lua file per language inside the Wuber folder instead of a load-on-demand addon per
--   language; the client's language only, behind the language gate (Locale.ON, below); esMX falls back to esES; W.Format with its
--   own %n$ positions so the fake game (plain Lua 5.1) and the client run the same code; W.Plural with each
--   language's plural rule; the client's own font for Cyrillic, Korean and Chinese (Wuber's Inter is Latin-only).
--
-- How code uses it (docs/localisation/README.md):
--   W.L["Open"]                          a label: the key is the English text, byte for byte
--   W.LC("menu", "Open")                 a word with more than one meaning: the key is "menu: Open"
--   W.Lf("%s is on the way", name)       a sentence with names or numbers: one key, never pieces glued with ..
--   W.Plural(n, "%d Soul Shard", "%d Soul Shards")   one key per English form; ruRU adds "plural few: <many>"
-- Never through W.L: what is sent to other players' addons, saved, compared or matched in chat.
--
-- The language gate: a client shows its own language when that language is switched on for players in Locale.ON
-- (2.5.0: all nine), from the moment the files load. A player who wants English anyway saves that
-- (WuberDB.showEnglish: the Settings row "Show Wuber in English", or /wuber language off); it is read at
-- ADDON_LOADED and takes effect after a /reload. A language taken off Locale.ON shows English again; for testing
-- such a language, one saved switch (WuberDB.languageTest, set by /wuber language on) shows it after a /reload.

local _, W = ...
local Mod = W.Module("Core.Locale", {})

local type, rawget, pairs, pcall, select, tostring, tonumber = type, rawget, pairs, pcall, select, tostring, tonumber
local format = string.format

-- The translations: a key is the English text, and a missing key renders as itself.
local L = setmetatable({}, { __index = function(_, key) return key end })
W.L = L

-- A word with more than one meaning gets a key per meaning: W.LC("menu", "Open") is the translation of
-- "menu: Open", and "Open" while there is none.
function W.LC(context, text)
	return rawget(L, context .. ": " .. text) or text
end

-- string.format with numbered places ("%2$s ... %1$d", for a language that needs another word order). The
-- game's own string.format knows them, plain Lua 5.1 does not: this one runs the same in both. All places of
-- a text are numbered, or none. "%%" stays a percent sign.
local function positional(fmt, ...)
	local n = select("#", ...)
	local args = { ... }
	local order = {}
	local body = fmt:gsub("%%%%", "\001"):gsub("%%(%d+)%$", function(i)
		order[#order + 1] = tonumber(i)
		return "%"
	end):gsub("\001", "%%%%")
	local list = {}
	for k = 1, #order do
		local i = order[k]
		if i < 1 or i > n then return nil end
		list[k] = args[i]
	end
	return format(body, unpack(list, 1, #order))
end

local function formatStrict(fmt, ...)
	if type(fmt) ~= "string" then return "" end
	if fmt:find("%%%d+%$") then return positional(fmt, ...) end
	return format(fmt, ...)
end

function W.Format(fmt, ...)
	if type(fmt) ~= "string" then return "" end
	return formatStrict(fmt, ...) or fmt
end

local Locale = {}
W.Locale = Locale

-- Every time W.Lf or W.Plural could not fill its text and fell back (the English, or the bare key), the key is
-- noted here (the first 20). The fake game fails any test that leaves one (tests/run.lua): an English client
-- must never take that path, and a translation must fit its English. A test that breaks a line on purpose
-- empties the list itself.
Locale.fallbacks = {}
local function fellBack(key)
	local list = Locale.fallbacks
	if type(list) == "table" and #list < 20 then list[#list + 1] = tostring(key) end
end

-- The translation of the format key, filled in. A translation whose places do not fit the arguments (a broken
-- line in a language file) falls back to the English, so a typo never stops a screen.
function W.Lf(key, ...)
	local ok, text = pcall(formatStrict, L[key], ...)
	if ok and text then return text end
	fellBack(key)
	local okE, english = pcall(W.Format, key, ...)
	return okE and english or tostring(key)
end

-- The languages Wuber ships a file for (the same list as Polestar's), named in their own language for the
-- settings and in English for the files. A client in another language (itIT) plays in English.
Locale.LANGUAGES = {
	deDE = "German", esES = "Spanish (Spain)", esMX = "Spanish (Latin America)", frFR = "French", koKR = "Korean",
	ptBR = "Portuguese (Brazil)", ruRU = "Russian", zhCN = "Simplified Chinese", zhTW = "Traditional Chinese",
}
Locale.CHOICES = { "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

-- A language that reads another one's lines where its own file has none: Latin American Spanish takes the
-- Spanish of Spain before English.
local FALLBACK = { esMX = "esES" }

local function english(loc) return loc == nil or loc == "enUS" or loc == "enGB" end

local client = type(GetLocale) == "function" and GetLocale() or "enUS"
if type(client) ~= "string" or english(client) then client = "enUS" end
local shown = "enUS"

-- The language gate: the languages switched on for players (2.5.0: all nine). A client in one of them reads its
-- language from the moment the files load. To take ONE language off, delete its line: its clients then read
-- English, with no Settings row, as before 2.5.0 (the saved test switch still shows it for testing).
Locale.ON = {
	deDE = true, -- German
	frFR = true, -- French
	esES = true, -- Spanish (Spain)
	esMX = true, -- Spanish (Latin America); reads esES where it has no line of its own
	ptBR = true, -- Portuguese (Brazil)
	ruRU = true, -- Russian (drawn in the client's font)
	koKR = true, -- Korean (drawn in the client's font)
	zhCN = true, -- Simplified Chinese (drawn in the client's font)
	zhTW = true, -- Traditional Chinese (drawn in the client's font)
}

-- Is this client's language one Wuber shows to players? Then the player may choose English instead (the saved
-- setting showEnglish), and Settings has the row for it. Never on an English client, nor on one whose language has
-- no file (itIT) or was taken off Locale.ON.
function Locale.Offered()
	if client == "enUS" then return false end
	-- (the fake game only: tests/harness.lua sets it for a client made with languageOn, as if switched on)
	return Locale.ON[client] == true or W.languageOnForTests == true
end

-- The language Wuber shows on this client (db: WuberDB, nil while the files load): its own when that is switched
-- on for players, unless the player saved "Show Wuber in English"; for a language that is not switched on, its
-- own only while the saved test switch is on; English otherwise.
function Locale.Wanted(db)
	if client == "enUS" then return "enUS" end
	if Locale.Offered() then
		if type(db) == "table" and db.showEnglish == true then return "enUS" end
		return client
	end
	if type(db) == "table" and db.languageTest == true then return client end
	return "enUS"
end

-- The plural form a count takes in a language: "one", "few" or "many" (CLDR's rules, cut to what the
-- shipped languages need). English, German, Spanish: one for 1. French and Brazilian Portuguese: one for 0
-- and 1. Russian: one (1, 21, 31 ...), few (2-4, 22-24 ...), many. Korean and Chinese: one form.
local function pluralRule(loc, n)
	n = tonumber(n) or 0
	if loc == "koKR" or loc == "zhCN" or loc == "zhTW" then return "many" end
	local whole = n == math.floor(n)
	if loc == "ruRU" then
		if not whole then return "few" end
		local m10, m100 = n % 10, n % 100
		if m10 == 1 and m100 ~= 11 then return "one" end
		if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then return "few" end
		return "many"
	end
	if loc == "frFR" or loc == "ptBR" then return (n >= 0 and n < 2 and whole) and "one" or "many" end
	return (n == 1) and "one" or "many"
end
function Locale.PluralForm(n, loc) return pluralRule(loc or shown, n) end

-- W.Locale.Decimal(text): a number already formatted with a decimal point ("1.7") as the shown language writes it
-- ("1,7" in German, French, Castilian Spanish, Brazilian Portuguese and Russian). For drawing only: never for what is
-- parsed, saved or sent. English (and every language that writes a point) gets the same text back.
local DECIMAL_COMMA = { deDE = true, frFR = true, esES = true, ptBR = true, ruRU = true }
function Locale.Decimal(text)
	if type(text) ~= "string" or not DECIMAL_COMMA[shown] then return text end
	return (text:gsub("(%d)%.(%d)", "%1,%2"))
end

-- W.Plural(n, one, many [, ...]): the English singular and plural (each a key, each may hold %d or %s), filled
-- in with n and the rest. Russian's middle form is the key "plural few: <many>"; a language with one form
-- uses the translation of <many>.
function W.Plural(n, one, many, ...)
	local form = pluralRule(shown, n)
	local fmt
	if form == "one" then
		fmt = rawget(L, one) or one
	elseif form == "few" then
		fmt = rawget(L, "plural few: " .. many) or rawget(L, many) or many
	else
		fmt = rawget(L, many) or many
	end
	local ok, text = pcall(formatStrict, fmt, n, ...)
	if ok and text then return text end
	fellBack(many)
	local okE, english = pcall(W.Format, (n == 1) and one or many, n, ...)
	return okE and english or tostring(many)
end

-- The language packs the Locales/ files left (each: function(L) L["English"] = "translation" ... end).
local packs = W.LocalePacks or {}
W.LocalePacks = nil

-- Words a file keeps in a table from the moment it loads (labels, tips, lists of choices). The language can still
-- change after the files have loaded (the saved switches are read at ADDON_LOADED), so such a table is made
-- through W.LWords: build runs now and again each time the language changes, and fills the SAME table, so every
-- file that kept a reference reads the new words. build returns a fresh table (its fields are copied in), or
-- fills the table it is handed, or just sets what it must (a global the game reads).
--   local WORDS = W.LWords(function() return { title = W.L["Settings"], hint = W.L["Hover over anything for help"] } end)
-- Outside W.LWords no file looks a text up while it loads (tests/locale/k_loadtime_test.lua).
local builders, building = {}, false
local function rebuild(fill)
	building = true
	local ok, err = pcall(fill)
	building = false
	if not ok then error(err, 0) end
end
function W.LWords(build)
	local t = {}
	local function fill()
		for k in pairs(t) do t[k] = nil end
		local src = build(t)
		if type(src) == "table" and src ~= t then
			for k, v in pairs(src) do t[k] = v end
		end
	end
	builders[#builders + 1] = fill
	rebuild(fill)
	return t
end
function Locale.Building() return building end

-- W.Locale.ShortDate(at): a day and a short month as the shown language writes them ("3. Dez.", "3 déc.", "3 дек"),
-- or nil on a client that shows English, so the caller keeps its own date("%d %b") and English reads exactly as
-- before. For drawing only: never for what is saved, sent or compared.
local SHORT_MONTHS = W.LWords(function() return {
	W.LC("short month", "Jan"), W.LC("short month", "Feb"), W.LC("short month", "Mar"), W.LC("short month", "Apr"),
	W.LC("short month", "May"), W.LC("short month", "Jun"), W.LC("short month", "Jul"), W.LC("short month", "Aug"),
	W.LC("short month", "Sep"), W.LC("short month", "Oct"), W.LC("short month", "Nov"), W.LC("short month", "Dec"),
} end)
function Locale.ShortDate(at)
	if shown == "enUS" or type(date) ~= "function" then return nil end
	local ok, t = pcall(date, "*t", at)
	if not ok or type(t) ~= "table" or not SHORT_MONTHS[tonumber(t.month) or 0] or not tonumber(t.day) then return nil end
	local okF, text = pcall(W.Format, W.LC("short date", "%d %s"), tonumber(t.day), SHORT_MONTHS[tonumber(t.month)])
	return okF and text or nil
end

-- The words features bring in their own folder (W.Feature's `words`: language -> { English = translation }). A text the shared
-- language files already hold keeps their translation, so a feature can never change another screen's words.
local featureWords = {}
local function addWords(words)
	for _, loc in ipairs({ shown, FALLBACK[shown] }) do
		for key, text in pairs(words[loc] or {}) do
			if rawget(L, key) == nil then L[key] = text end
		end
	end
end

local function fillWords(loc)
	for k in pairs(L) do L[k] = nil end
	shown = english(loc) and "enUS" or loc
	if shown == "enUS" then return true end
	local base = FALLBACK[shown]
	if base and packs[base] then pcall(packs[base], L) end
	local fn = packs[shown]
	local ok = type(fn) == "function" and pcall(fn, L)
	for i = 1, #featureWords do addWords(featureWords[i]) end
	return ok
end

-- A feature's words, handed over while its declaration loads: only the languages this client can show are kept.
function Locale.Add(words)
	local own = { [client] = words[client] }
	if FALLBACK[client] then own[FALLBACK[client]] = words[FALLBACK[client]] end
	if next(own) == nil then return end
	featureWords[#featureWords + 1] = own
	addWords(own)
end

local function apply(loc)
	local ok = fillWords(loc)
	for i = 1, #builders do rebuild(builders[i]) end
	return ok
end

function Locale.Code() return shown end
function Locale.Client() return client end
function Locale.Active() return shown ~= "enUS" end

-- Tests and the language preview: show another language. fn (optional) is that language's pack, read from its
-- file by the caller: in the game only the client's own pack is kept once it is in, to free the memory.
function Locale.Use(loc, fn)
	if type(loc) ~= "string" then return false end
	if type(fn) == "function" then packs[loc] = fn end
	return apply(loc)
end
function Locale.Packs() return packs end

-- Wuber's own font (Inter) is Latin-only, and a font set by its file keeps none of the game's fallback for
-- other scripts: on a Russian, Korean or Chinese client the text takes the client's own font, which has them.
-- Fonts\ARIALN.TTF on a Russian client has Cyrillic (Wuber's usual fallback, narrow like Inter's layout);
-- the Korean and Chinese clients' default font is STANDARD_TEXT_FONT. -> path | nil (nil: Inter as always)
local FONTS = { ruRU = "Fonts\\ARIALN.TTF", koKR = "Fonts\\2002.TTF", zhCN = "Fonts\\ARKai_T.ttf", zhTW = "Fonts\\ARKai_T.ttf" }
function Locale.Font()
	local f = FONTS[shown]
	if not f then return nil end
	if shown == client and (shown == "koKR" or shown == "zhCN" or shown == "zhTW") and type(STANDARD_TEXT_FONT) == "string" then
		return STANDARD_TEXT_FONT
	end
	return f
end

-- (3.0.0) Letters the font of Wuber's text lacks come out as empty boxes: another player's name can be Cyrillic, Korean or Chinese on any
-- client. Such text is drawn in a font of the game's own that has all its letters (Theme/Tokens.lua, T.FaceFor: the one place).
-- Which letters a font has was read from the game's own font files (client 1.60.1; tools/fonts/locale-glyphs.py --game), as code points from,
-- to, from, to. Every client has these files, whatever its language. Symbols and punctuation (U+2000 to U+3040) are not judged.
local COVER = {
	inter = { 0xA0, 0xAC, 0xAE, 0x148, 0x14A, 0x17F, 0x218, 0x21B },
	arial = { 0xA0, 0x17F, 0x386, 0x38A, 0x38C, 0x38C, 0x38E, 0x3A1, 0x3A3, 0x3CE, 0x401, 0x40C, 0x40E, 0x44F, 0x451, 0x45C, 0x45E, 0x45F, 0x490, 0x491 },
	korean = { 0xAC00, 0xD7A3, 0x410, 0x44F, 0x401, 0x401, 0x451, 0x451, 0xA0, 0xFF, 0x111, 0x111, 0x126, 0x127, 0x131, 0x133, 0x138, 0x138, 0x13F, 0x142, 0x149, 0x14B,
		0x152, 0x153, 0x160, 0x161, 0x166, 0x167, 0x178, 0x178, 0x17D, 0x17E, 0x3041, 0x3093, 0x30A1, 0x30F6, 0x3131, 0x318E, 0xFF01, 0xFF5E },
	han = { 0x4E00, 0x9FA5, 0x410, 0x44F, 0x401, 0x401, 0x451, 0x451, 0xA1, 0xA4, 0xA7, 0xA8, 0xAA, 0xAA, 0xAD, 0xAD, 0xAF, 0xB4, 0xB6, 0xBA, 0xBC, 0x17E,
		0x1EA0, 0x1EB3, 0x1EB6, 0x1EF9, 0x3041, 0x3094, 0x30A1, 0x30FE, 0x3131, 0x318E, 0xF900, 0xFA2D, 0xFF01, 0xFF5E },
	-- (Traditional Chinese: its Chinese characters are BIG5's, below)
	big5 = { 0x410, 0x44F, 0xA2, 0xA3, 0xA7, 0xA7, 0xAF, 0xB1, 0xB7, 0xB7, 0xD7, 0xD7, 0xF7, 0xF7, 0x3041, 0x3093, 0x30A1, 0x30F6, 0xFF01, 0xFF5E },
}
-- the Chinese characters of the Traditional Chinese client's fonts, U+4E00 to U+9FA5: six to a letter, lowest bit first, plus 48
local BIG5 = [==[;noL334J?\1[Ycdl08020cENnX\MiQT1Oo2lg[c0oSj=_oc840KFm[lloooWNWooo_jmm10`\kh_^_mo30]n55^nnomko^:4[o_ZlockmCB[hIgO<0oo]KocjcBng_fjmoa_ENWIonknk@[o^^WhA4XYn6D=D<\L`eGTa=00[MbbGm<LbLdk=X]Oda_1nCK_OnSb;VTO0PeSR`njLYh^M3fkWKk3T>YlkNSWD]4d_^954Cmm`235:P`;@SXOooB6Joo1k7oO[_gk5310oWiomOMNWE`io_Loo?<@0MoK>f[nOO910CooK]GkW3]O40>nOn_?gjOO^PHoooW_n?8afOelmS;PFggkWM5R7egoO?lo`Wj=Pg7o`mf?Jbn\<5XQNn3GMg`mIPdXnO00Fmjohd0VhnN?01f]>SM=@n[Loocmo5QNkNoo[2`onn6?Y:Wo_ol6a_ff:`_i3kgkL^94fS4ldKA]n;HDaNl^ELXKO_o?TglHo7\On]NoOegNgi?o;HYjKWRHX?egglNoeKCPmR1gmb?iBoooGo3hoofOhoZ[KV]KkGO5aWJNkg;?JmJ[j^=[O`OLi=hmlme`oomI5XioWA8=E\hgcWoLcdkmJh5@on3Xoooj10lgMo<0e=mZ3S_e^go@oOk[NMR@\^YQfOm9lJoQgOK==[ZMQONBO:>GD9o[o\2fQ]3oh^kcoggNEn;hLdOOo?TmOioo_?]c4KKSlf:gS]N4Im=dS@[_K?oiOLlfSm?ij_R\g?f>][K[1hoonMool:`obdckloO10^oMecK31Looko_>oN50oomN_gG_8^=e8?oole^kMm_E=hgG\JiooE]ko0D`iofio_iMgih_^e5i?of7Om7hOkofGkO00loNkCmoOo10hooo?^oN00`_Lmgoo?o1P^nimlkmG_o_o?0HmoOko^kko90@ngOgogOnR_0JO\ohkgo[TnIkggWN?P__^Gm3M]kWm_]li_cOncljZMXncaOUloiW@L_ngfMckj7n=c^Ico3?moo?`NOjnIP[FJPofEmeO5m?c?j1?OkKAo9AoUeNM?m>_fKZ?gW>o3nn[KO0dnooj[g_g20`mo`OooaolkooE200LGkH_kc?o]o6000jf_okNn=^Ono?00mNoGofOoo?`go_002Qm^k=Okmo]mol?`4Hkkeno__nNiO62@ONNWomWZoj[70=o?mjcmne_24`k:goLoGlHo2kh^PoSfm2OdaS?Od:ajmo^ogLJo?94_LGg;obmcNkdVo_MgDgIfhno]kN_^OgIUlClG[nSojG]moomm30h]mooKkonmjn_8`VoOlkUnoooO000Llog7oomog_100glfOmonooomoonT200hkoiogokkVOmoobN>00Sgmnoclgfoooo510hKon_O>?Go^o_om20oKkOkOcmGoNm3doooe]Oo?<iomnGbmln;o_Ooh_Oog5VgnO?<E=lATO7:QnkF4h]kiMG0HfoFUO9jmK1O41N[GGgooE5Tbm6FYocNi;coocemimaMan^CC6^cl=Qm^eObdk?JMgk?gN_gVoG73YoieeG^e3HooPMjlN\;boLgSM7nniOgNooo4oPNg>l_Mkm`mOYn6Le_o?0abOoo7QGan]NcYi_8oj?DKe[oji]o2S`ooOC1?jMVkoeJfo?NNPI3Q_laI`S7=WcL2_<dfogbo]_o=Xooo2o^Woo?j?e`l4=Oi=fMbnFo<Kn15kad>OWa1ojKo_OYk3_hJ[SjoO`c?MNono08o_k;Zo_fcolBYminE[coh?\9o7Pnnoo60:gE0Lelo0J__djOl_od1Gjlo<\oj]Lj_=BmYNjo[8WOoWoco^_dQ]6dNoMLMOOon8[KFlIk7`=dC?onMA9?X^Ag7dMNhNcmllOFo`=l]o5?;32<HNX3\[cMl3_eGooT@loOE0k;fo1@Koc_c4`:k@Ck5<ooo3O^nkn?Pl_oCRkWj=IjInNcbYcLSm1kJPnh?8MM_l5FmeYmooooo1KofooClOIklk?hkNak5l?Ko]oO_G4nnbGo]38looloSkooooCloe?lJooML_jo1000000000000000000000000@WSC_cTojoe^oXoWMlMo\_oo[nO;f_mo_k_?ng_]DGT_h8GhAe19T_?>mNff?^h^=5`kmcogNPncOWE0H[k[^1H6flo3Fg[lg7fl_PnOcKm[omKkY_onMLnm]oL7nWd9ogF[b_o]FkKKli`n7_oknkoG30h_fkgkO>mo<0[EmojoWonoG0000hg_bogoKmoL0Pnogb_o_OogoJko38PP^ooKojM]k[_OnWA4hCnoUOOeWgkog80hgOkOaokomkoo0X]oIj_foo9nGoooLoomQkONo[Ojmnmka_?_72nmofigg9WGOJkkkKj1hl]oMnNhnooo6Ko?Go0nCooW3OmoMofmC`ooooo?n?hkXOg?7lgoommQWkoO_LkmKo\_^ommkk_AO\kRS_N_l?\Wk?KI76Og1nGoo2VmgoI^GoO\knoNNFYicooUoNi]K9RNnNA?aV700likOklMgMFmkYc:=CimLeOoB?]goNj?^^Mdn=Ddom_ZokOMjogmm]ooOmgmjnMncoOKjm6ikee5OG3000000000000000000000000Xn^oOldJg__obMfnkMonIoooKU^Jooe]cOeOJn:00000000000@_Og[<SmoYiZmc_eVWojonmgO@OoVnooo[dNcOkOikoofbE7fogoU_g74@B1njInS_]lOonKogONFcobm_no_o100000000V85n50BWJn3`O]5OooQklno1hf5_U^ocN=^NoooO[c^lk4nGhZf4lonc_ohoo[OmoOooO?_oo]Gh?Gck1okj3noJooJgkj_k=LoW^Sn_]gK5nPmmiQmog<]?\5mOkmYo?oo1oJloo_>nd7?hgG]OO_ookh=1`nOoGkBchNe`mfo^oGo;0MFomgkMDPoObnog01leko6oWW2F7_oOl?0000000000000000000000000000000000000000bCCkoAfj\ghnWn?oam?00000000@mAm7hK7l_AnN`koaUoKn^UUG]aVoo7ookbQWoJm[odlmoM9Wcm24eeAGeMood>TgmGO8[XnjWolZ0bB_oOm?Wgd[Fj2jMoSkg[SO00000000<_CmOU60P8[^BUM]Nao=;ko_@_ZKmof200000000?WjioS;>Zookb[MCo_o^;WOmjgmWogmmkLm?000000000@ZK^maTnGT:S_cnYGOWOL_;k:gne_M?>MTccGi1l2Cge>HS^m1hkemM4H8P_6W`Xc>N[oDoEo`=7V^700000000000000000^9nkKn3Dkj]=nbYo2WNokPOnkZgoAeoom]no][monon]Oo_o_Zoj60000000000000PHKcoiY_c:FlHe@lkeOlYg__3KLKOecooWfcoConkcmm?108g4A5]==]
local KIND = { ["arialn.ttf"] = "arial", ["2002.ttf"] = "korean", ["2002b.ttf"] = "korean", ["arkai_t.ttf"] = "han", ["arkai_c.ttf"] = "han", ["arhei.ttf"] = "han",
	["blei00d.ttf"] = "big5", ["bkai00m.ttf"] = "big5", ["bhei00m.ttf"] = "big5", ["bhei01b.ttf"] = "big5" }
local USUAL = { ruRU = "arial", koKR = "korean", zhCN = "han", zhTW = "big5" }
-- The first bytes of the letters each font may lack: text without one of them is looked at no further.
local LOOK = { inter = "[\198-\225\227-\244]", arial = "[\198-\207\210-\225\227-\244]", korean = "[\196-\225\227-\233\238-\244]",
	han = "[\198-\225\234-\244]", big5 = "[\195-\225\228-\244]" }
local FACES = { "Fonts\\ARIALN.TTF", "Fonts\\2002.TTF", "Fonts\\ARKai_T.ttf" }
local FACE_KIND = { "arial", "korean", "han" }

-- (a no-break space and three quotation marks some of the fonts lack: drawn as the plain ones, Locale.Drawable)
local MARKS = { [0xA0] = true, [0xAB] = true, [0xBB] = true }
local PLAIN = { ["\194\160"] = " ", ["\226\128\175"] = " ", ["\194\171"] = '"', ["\194\187"] = '"', ["\226\128\158"] = '"' }

local function kindOf(path)
	if type(path) ~= "string" then return "inter" end
	return KIND[path:lower():match("[^\\/]+$") or ""] or USUAL[client] or "arial"
end
local function has(kind, cp)
	if cp >= 0x2000 and cp <= 0x3040 or MARKS[cp] then return true end
	if kind == "big5" and cp >= 0x4E00 and cp <= 0x9FA5 then
		local at = cp - 0x4E00
		return math.floor((BIG5:byte(math.floor(at / 6) + 1) - 48) / 2 ^ (at % 6)) % 2 == 1
	end
	local list = COVER[kind]
	for i = 1, #list, 2 do
		if cp >= list[i] and cp <= list[i + 1] then return true end
	end
	return false
end
local function codeOf(ch)
	local a, b, c, d = ch:byte(1, 4)
	if a < 224 then return (a - 192) * 64 + (b or 128) - 128 end
	if a < 240 then return (a - 224) * 4096 + ((b or 128) - 128) * 64 + (c or 128) - 128 end
	return (a - 240) * 262144 + ((b or 128) - 128) * 4096 + ((c or 128) - 128) * 64 + (d or 128) - 128
end
local LETTER = "[\194-\244][\128-\191]*"
local function lacking(kind, text)
	local n = 0
	for ch in text:gmatch(LETTER) do
		if not has(kind, codeOf(ch)) then n = n + 1 end
	end
	return n
end

-- ScriptFont(text, base): the game's font to draw text in when the font of Wuber's text (base: a font file; nil: this client's) lacks some
-- of its letters. -> path | nil (nil: the usual font has them all), and true when no single font has every letter (two scripts in one text: the path
-- is the one that lacks the fewest). Cyrillic on a Korean or Chinese client is drawn in Arial Narrow: their own fonts draw it as wide as a
-- Chinese character.
local gone, known, knownN, knownKind = {}, {}, 0, nil
function Locale.ScriptFont(text, base)
	if type(text) ~= "string" then return nil end
	local kind = kindOf(base or Locale.font)
	if not text:find(LOOK[kind]) then return nil end
	if kind ~= knownKind or knownN >= 200 then known, knownN, knownKind = {}, 0, kind end
	local hit = known[text]
	if not hit then
		local least, face = lacking(kind, text), nil
		if least > 0 or (kind ~= "arial" and text:find("[\208-\210]")) then
			for i = 1, #FACES do
				local n = not gone[FACES[i]] and lacking(FACE_KIND[i], text) or nil
				if n and (n < least or (i == 1 and n == 0)) then least, face = n, FACES[i] end
			end
		end
		hit = { face, least > 0 or nil }
		known[text], knownN = hit, knownN + 1
	end
	return hit[1], hit[2]
end
-- whether one font of the game's own has every letter of a text (the same answer on every client: all have these files)
function Locale.OneFont(text)
	for i = 1, #FACES do if lacking(FACE_KIND[i], text) == 0 then return true end end
	return false
end
-- a font the game would not set: never asked for again
function Locale.FontGone(path)
	gone[path] = true
	knownN = 200
end
-- Drawable(text, path, lacks): text as path (ScriptFont's answer; nil: the usual font) can draw it: a name it has no letters for
-- (lacks) as a neutral word. Display only: nobody sends or saves what comes out of here.
function Locale.Drawable(text, path, lacks, base)
	if path and path ~= FACES[1] then text = text:gsub("\194[\160\171\187]", PLAIN):gsub("\226[\128-\191][\128-\191]", PLAIN) end
	if not lacks then return text end
	local kind = kindOf(path or base or Locale.font)
	return (text:gsub("[\194-\225\227-\244][\128-\225\227-\244]*", function(run)
		if lacking(kind, run) > 0 then return W.L["Someone"] end
	end))
end

-- the languages a client can still need: its own (and the one its own falls back to)
local function keepOnly(loc)
	local keep = {}
	keep[loc] = packs[loc]
	if FALLBACK[loc] then keep[FALLBACK[loc]] = packs[FALLBACK[loc]] end
	packs = keep
end

-- The game hands Wuber its saved settings only after every file has loaded, so at load only Locale.ON can
-- switch a language on; the saved choice of English and the saved test switch are read at ADDON_LOADED
-- (Locale.Saved, from Core/Runtime.lua).
apply(Locale.Wanted(nil))
-- read by Theme/Tokens.lua while the files load (a field, not a call: tools/check.lua's load-time rule)
Locale.font = Locale.Font()
Locale.look = LOOK[kindOf(Locale.font)] -- (what makes a text worth a look: T.FaceFor)
-- the other languages are not needed in the game: let them go (the client's own stays until the saved
-- switch is read)
keepOnly(client)

-- ADDON_LOADED: the saved choice of English (showEnglish) and the saved test switch. The words change, and the
-- tables of words with them (W.LWords); a font chosen at load (Locale.font) does not. So a Russian, Korean or
-- Chinese client that chose English draws the English in the client's own font (Fonts\ARIALN.TTF, the client's
-- standard font), not in Inter: those fonts have the Latin letters too, the words are whole, only their shape and
-- width differ a little from an English client's. (And a language shown only by the test switch keeps Inter.)
function Locale.Saved(db)
	local want = Locale.Wanted(db)
	-- (a language whose pack was let go comes back only with a /reload)
	if want ~= shown and (want == "enUS" or packs[want] ~= nil) then apply(want) end
	keepOnly(shown)
end

-- /wuber language [on|off]. For a language switched on for players it is the Settings row "Show Wuber in English"
-- typed: off saves the choice of English, on takes it away; like the row it takes effect after a /reload (screens
-- already built keep their words, so nothing changes half-way). For a language that is not switched on it is the
-- test switch: the fake game and checks on a real client use it to see the client's language.
function Locale.Command(rest)
	local word = (type(rest) == "string" and rest or ""):lower():match("^%s*(%S*)") or ""
	local name = Locale.LANGUAGES[client]
	local db = W.db
	local offered = Locale.Offered()
	if word == "on" or word == "off" then
		if offered then
			if type(db) == "table" then db.showEnglish = (word == "off") or nil end
		else
			if type(db) == "table" then db.languageTest = (word == "on") or nil end
			Locale.Saved(db)
		end
	end
	if client == "enUS" then
		W.Print(L["The game client is in English: Wuber shows English."])
	elseif offered then
		local english = type(db) == "table" and db.showEnglish == true
		if english and shown == "enUS" then
			W.Print(W.Lf("Wuber shows English, as you chose. /wuber language on goes back to %s (%s), after a /reload.", name or client, client))
		elseif english then
			W.Print(W.Lf("Wuber shows English after a /reload. /wuber language on keeps %s (%s).", name or client, client))
		elseif shown == client then
			W.Print(W.Lf("Wuber shows %s (%s). /wuber language off shows English instead, after a /reload.", name or client, client))
		else
			W.Print(W.Lf("Wuber shows %s (%s) after a /reload. /wuber language off keeps English.", name or client, client))
		end
	elseif shown == client then
		W.Print(W.Lf("Language test on: Wuber shows %s (%s). /wuber language off goes back to English.", name or client, client))
	elseif type(db) == "table" and db.languageTest == true then
		W.Print(W.Lf("Language test on: Wuber shows %s (%s) after a /reload.", name or client, client))
	else
		W.Print(W.Lf("Wuber shows English: %s (%s) is not switched on yet. /wuber language on tries it.", name or client, client))
	end
	return shown
end

Mod.L, Mod.apply = L, apply