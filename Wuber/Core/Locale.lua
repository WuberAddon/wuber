-- Module: Core.Locale
-- Purpose: the words Wuber shows, in the language of the game client. A key is the exact English text and a
--   missing key shows itself, so a client without a translation reads English. The translations are
--   Wuber/Locales/<locale>.lua (one per language, listed in Wuber.toc before this file); each adds a function to
--   W.LocalePacks, and this file runs the client's one at load, before any file that reads W.L at load.
-- API: W.L, W.LC, W.Lf, W.Format, W.Plural, W.Locale (Code, Client, LANGUAGES, CHOICES, PluralForm, Font, font,
--   ScriptFont, Use, Packs)
-- Internals: L, packs, apply, english, pluralRule, FONTS
-- Uses: (none)
-- Later: (none)
-- Events: (none)
-- Standalone: yes
-- Test: tests/locale/locale_test.lua
-- From: Polestar (addon/Polestar/Core/Init.lua "Translations", Core/Locale.lua and Theme/Theme.lua ScriptFont),
--   Copyright (c) 2026 The Polestar authors, GPL-3.0 (see docs/THIRD-PARTY.md).
--   Modified for Wuber: one Lua file per language inside the Wuber folder instead of a load-on-demand addon per
--   language; the client's language only (no Language setting yet); esMX falls back to esES; W.Format with its
--   own %n$ positions so the fake game (plain Lua 5.1) and the client run the same code; W.Plural with each
--   language's plural rule; the client's own font for Cyrillic, Korean and Chinese (Wuber's Inter is Latin-only).
--
-- How code uses it (docs/localisation/README.md):
--   W.L["Open"]                          a label: the key is the English text, byte for byte
--   W.LC("menu", "Open")                 a word with more than one meaning: the key is "menu: Open"
--   W.Lf("%s is on the way", name)       a sentence with names or numbers: one key, never pieces glued with ..
--   W.Plural(n, "%d Soul Shard", "%d Soul Shards")   one key per English form; ruRU adds "plural few: <many>"
-- Never through W.L: what is sent to other players' addons, saved, compared or matched in chat.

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
		if i > n then return nil end
		list[k] = args[i]
	end
	return format(body, unpack(list, 1, #order))
end

function W.Format(fmt, ...)
	if type(fmt) ~= "string" then return "" end
	if fmt:find("%%%d+%$") then return positional(fmt, ...) or fmt end
	return format(fmt, ...)
end

-- The translation of the format key, filled in. A translation whose places do not fit the arguments (a broken
-- line in a language file) falls back to the English, so a typo never stops a screen.
function W.Lf(key, ...)
	local ok, text = pcall(W.Format, L[key], ...)
	if ok and text then return text end
	local okE, english = pcall(W.Format, key, ...)
	return okE and english or tostring(key)
end

local Locale = {}
W.Locale = Locale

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
	local ok, text = pcall(W.Format, fmt, n, ...)
	if ok and text then return text end
	local okE, english = pcall(W.Format, (n == 1) and one or many, n, ...)
	return okE and english or tostring(many)
end

-- The language packs the Locales/ files left (each: function(L) L["English"] = "translation" ... end).
local packs = W.LocalePacks or {}
W.LocalePacks = nil

local function apply(loc)
	for k in pairs(L) do L[k] = nil end
	shown = english(loc) and "enUS" or loc
	if shown == "enUS" then return true end
	local base = FALLBACK[shown]
	if base and packs[base] then pcall(packs[base], L) end
	local fn = packs[shown]
	if type(fn) ~= "function" then return false end
	local ok = pcall(fn, L)
	return ok
end

function Locale.Code() return shown end
function Locale.Client() return client end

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

apply(client)
-- read by Theme/Tokens.lua while the files load (a field, not a call: tools/check.lua's load-time rule)
Locale.font = Locale.Font()
-- the other languages are not needed in the game: let them go
do
	local keep = {}
	keep[shown] = packs[shown]
	if FALLBACK[shown] then keep[FALLBACK[shown]] = packs[FALLBACK[shown]] end
	packs = keep
end

Mod.L, Mod.apply = L, apply
