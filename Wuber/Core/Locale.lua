-- Module: Core.Locale
-- Purpose: the words Wuber shows, in the language of the game client. A key is the exact English text and a
--   missing key shows itself, so a client without a translation reads English. The translations are
--   Wuber/Locales/<locale>.lua (one per language, listed in Wuber.toc before this file); each adds a function to
--   W.LocalePacks, and this file runs the client's one at load, before any file that reads W.L at load.
-- API: W.L, W.LC, W.Lf, W.Format, W.Plural, W.LWords, W.Locale (Code, Client, LANGUAGES, CHOICES, ON, Offered, Wanted,
--   Active, Decimal, ShortDate, Saved, Command, fallbacks, PluralForm, Font, font, ScriptFont, Use, Packs, Building, Add)
-- Internals: L, packs, SHORT_MONTHS, apply, fillWords, builders, rebuild, english, pluralRule, FONTS, fellBack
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

-- Text with Hangul, kana or Chinese characters drawn in a Latin font comes out as boxes: such text takes the
-- client's font for that script (Polestar's Theme.ScriptFont), unless the shown language already uses one.
-- UTF-8 lead bytes E3-E9: U+3000-U+9FFF (CJK punctuation, kana, Chinese); EA-ED: U+A000-U+DFFF (Hangul).
local SCRIPT_FONTS = { hangul = "Fonts\\2002.TTF", han = "Fonts\\ARKai_T.ttf" }
function Locale.ScriptFont(text)
	if type(text) ~= "string" or (FONTS[shown] and shown ~= "ruRU") then return nil end
	local at = text:find("[\227-\237]")
	if not at then return nil end
	return SCRIPT_FONTS[text:byte(at) >= 234 and "hangul" or "han"]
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