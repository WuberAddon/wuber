-- tools/i18n/i18n.lua: Wuber's translation tools (localisation, target 2.5.0). Pure Lua 5.1.
-- Adapted from Polestar's forge i18n (keys, sync, check: tools/lib/i18n/*.js, rust/crates/forge-i18n),
-- Copyright (c) 2026 The Polestar authors, GPL-3.0 (docs/THIRD-PARTY.md). Modified for Wuber: one Lua tool
-- instead of Rust and JavaScript; the files are Wuber/Locales/<locale>.lua (a function filling L); the
-- English of every text the code does not yet send through W.L is listed too (as "not converted yet"), so the
-- translators can start before the code is done; a check of width, colour codes and the glossary.
--
--   lua5.1 tools/i18n/i18n.lua keys                 every key in the code: file:line, kind and the English
--   lua5.1 tools/i18n/i18n.lua inventory [--by-file|--rows]  the player-facing literals, grouped (sizes the work)
--   lua5.1 tools/i18n/i18n.lua sync [<locale>...]    write Wuber/Locales/<locale>.lua (keeps every translation)
--   lua5.1 tools/i18n/i18n.lua check [<locale>...] [--lenient]   FAIL on a missing, extra or doubled key, a broken format,
--                                                    colour code, texture or line break, a banned word, a
--                                                    known width overrun; WARN where the glossary's word is
--                                                    not used. Exit 1 on any FAIL. --lenient (the suite's
--                                                    test): texts not converted yet may be missing or stale.
--   lua5.1 tools/i18n/i18n.lua keysmd               write docs/localisation/KEYS.md (the translators' list)
--   lua5.1 tools/i18n/i18n.lua sample <locale> <file.lua>   merge translations from a file of L["en"] = "xx" lines
--   loadfile("tools/i18n/i18n.lua")("--lib")         the functions, for tests/locale/*_test.lua
--
-- Run from the repository root (or pass --root <dir>).

local LIB = {}
local ROOT = "."

LIB.LOCALES = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
LIB.NAMES = {
	deDE = "German", esES = "Spanish (Spain)", esMX = "Spanish (Latin America)", frFR = "French", koKR = "Korean",
	ptBR = "Portuguese (Brazil)", ruRU = "Russian", zhCN = "Simplified Chinese", zhTW = "Traditional Chinese",
}

---------------------------------------------------------------------------
-- Files
---------------------------------------------------------------------------

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end
LIB.readAll = readAll

local function writeAll(path, s)
	local f = assert(io.open(path, "wb"))
	f:write(s)
	f:close()
end

-- The Lua files of the addon, in .toc order (the order a key's "first use" follows), without Locales/ and without the feature
-- folders: a feature brings its own words (tools/features.lua checks them with LIB.keysOf and LIB.checkFile).
function LIB.addonFiles(root)
	root = root or ROOT
	local toc = readAll(root .. "/Wuber/Wuber.toc") or ""
	local out = {}
	for line in toc:gmatch("[^\r\n]+") do
		local f = line:match("^%s*([^#%s][^\r\n]-%.lua)%s*$")
		if f then
			f = f:gsub("\\", "/")
			if not f:find("^Locales/") and not f:find("^Features/") then out[#out + 1] = f end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- A small Lua lexer: the string literals of a file with their line and the text around them on that line.
---------------------------------------------------------------------------

local ESC = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v", ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }
local function unescape(s)
	local out = s:gsub("\\(%d%d?%d?)", function(d) return string.char(tonumber(d)) end)
	out = out:gsub("\\(.)", function(c) return ESC[c] or c end)
	return out
end
LIB.unescape = unescape

-- -> list of { text, line, before, after, s, e }
function LIB.strings(src)
	local out = {}
	local i, n, line = 1, #src, 1
	while i <= n do
		local a = src:find("[%-\"'%[\n]", i)
		if not a then break end
		local c = src:sub(a, a)
		if c == "\n" then
			line = line + 1
			i = a + 1
		elseif c == "-" then
			if src:sub(a, a + 1) == "--" then
				local eq = src:match("^%-%-%[(=*)%[", a)
				if eq then
					local close = "]" .. eq .. "]"
					local j = src:find(close, a, true)
					j = j and (j + #close - 1) or n
					local _, nl = src:sub(a, j):gsub("\n", "")
					line = line + nl
					i = j + 1
				else
					local j = src:find("\n", a, true)
					i = j or (n + 1)
				end
			else
				i = a + 1
			end
		elseif c == "[" then
			local eq = src:match("^%[(=*)%[", a)
			if eq then
				local close = "]" .. eq .. "]"
				local body = a + #eq + 2
				local j = src:find(close, body, true) or (n + 1)
				local text = src:sub(body, j - 1):gsub("^\n", "")
				local ls = a
				while ls > 1 and src:sub(ls - 1, ls - 1) ~= "\n" do ls = ls - 1 end
				out[#out + 1] = { text = text, line = line, before = src:sub(ls, a - 1), after = "", long = true, s = a, e = j + #close - 1 }
				local _, nl = src:sub(a, j):gsub("\n", "")
				line = line + nl
				i = j + #close
			else
				i = a + 1
			end
		else
			local j = a + 1
			while j <= n do
				local d = src:sub(j, j)
				if d == "\\" then
					j = j + 2
				elseif d == c or d == "\n" then
					break
				else
					j = j + 1
				end
			end
			local ls = a
			while ls > 1 and src:sub(ls - 1, ls - 1) ~= "\n" do ls = ls - 1 end
			local le = src:find("\n", j, true) or (n + 1)
			out[#out + 1] = { text = unescape(src:sub(a + 1, j - 1)), line = line, before = src:sub(ls, a - 1),
				after = src:sub(j + 1, le - 1), s = a, e = j }
			i = j + 1
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Keys: what the code sends through W.L, W.LC, W.Lf and W.Plural
---------------------------------------------------------------------------

-- the text before a literal on its line -> kind ("L", "Lf", "LC context", "LC", "Plural one", "Plural many") or nil
local function keyKind(before)
	if before:find("%f[%w_]L%s*%[%s*$") then return "L" end
	if before:find("Lf%s*%(%s*$") then return "Lf" end
	if before:find("LC%s*%(%s*$") then return "LC context" end
	if before:find("LC%s*%(%s*[\"'][^\"']*[\"']%s*,%s*$") then return "LC" end
	if before:find("Plural%s*%([^,\"']-,%s*$") then return "Plural one" end
	if before:find("Plural%s*%([^,\"']-,%s*[\"'].-[\"']%s*,%s*$") then return "Plural many" end
	return nil
end
LIB.keyKind = keyKind

-- -> keys (list in first-use order of { key, file, line, kind, uses, where }), byKey
local manyForm = {} -- the keys W.Plural uses as the many form (filled by keysIn)
local function keysIn(files, read)
	local keys, byKey = {}, {}
	manyForm = {}
	local function add(key, file, line, kind)
		local k = byKey[key]
		if k then
			k.uses = k.uses + 1
			k.where[#k.where + 1] = file .. ":" .. line
			return
		end
		k = { key = key, file = file, line = line, kind = kind, uses = 1, where = { file .. ":" .. line } }
		byKey[key] = k
		keys[#keys + 1] = k
	end
	for _, f in ipairs(files) do
		local src = read(f)
		if src then
			local ctx
			for _, s in ipairs(LIB.strings(src)) do
				local kind = keyKind(s.before)
				if kind == "LC context" then
					ctx = s.text
				elseif kind == "LC" then
					if ctx then add(ctx .. ": " .. s.text, f, s.line, "LC") end
					ctx = nil
				elseif kind == "Plural one" or kind == "Plural many" then
					add(s.text, f, s.line, "plural")
					-- Russian's middle form is asked of the many form only (W.Plural)
					if kind == "Plural many" then manyForm[s.text] = true end
				elseif kind then
					add(s.text, f, s.line, kind)
				end
			end
		end
	end
	return keys, byKey
end
function LIB.codeKeys(root)
	root = root or ROOT
	return keysIn(LIB.addonFiles(root), function(f) return readAll(root .. "/Wuber/" .. f) end)
end
-- the keys of these files only (texts: { { file, text }, ... }) and Russian's "plural few: " keys among them
function LIB.keysOf(texts)
	local files, text = {}, {}
	for i, t in ipairs(texts) do files[i], text[t.file] = t.file, t.text end
	local keys, byKey = keysIn(files, function(f) return text[f] end)
	local few = {}
	for _, k in ipairs(keys) do
		if manyForm[k.key] then few[#few + 1] = "plural few: " .. k.key end
	end
	return keys, byKey, few
end

---------------------------------------------------------------------------
-- Inventory: literals that read like words a player sees, not yet keys
---------------------------------------------------------------------------

local WIDGET = {}
for w in ("Frame Button Texture FontString EditBox ScrollFrame Slider CheckButton StatusBar Model Cooldown Line " ..
	"MaskTexture Animation Alpha Translation Rotation Scale Path Flipbook Dialog Tooltip Minimap Center Wuber"):gmatch("%S+") do
	WIDGET[w] = true
end
-- calls whose string arguments are code, not words (events, frames, colours, patterns, protocol)
local CODE_CALLS = { "DR%.Send", "W%.Send", "SendAddonMessage", "C_ChatInfo", "W%.Fire", "W%.On", "W%.Listen", "W%.Module",
	"W%.Mod", "W%.Safe", "RegisterEvent", "SetScript", "HookScript", "CreateFrame", "CreateFont", "SetAttribute",
	"GetAttribute", "RegisterForClicks", "RegisterForDrag", "T%.RGB", "hex", "T%.Code", "T%.Tex", "T%.Icon", "SetTexture",
	"SetAtlas", "SetPoint", "SetFont", "SetJustify[HV]", "SetDrawLayer", "SetBlendMode", "SetFrameStrata", "PlaySound",
	"W%.Sound", ":match", ":find", ":gsub", ":gmatch", "string%.match", "string%.find", "string%.gsub", "string%.gmatch",
	"W%.IsBlocked", "W%.Debug", "W%.Log", "W%.Perf", "W%.Error", "error", "assert", "rawget", "rawset", "GetAddOnMetadata",
	"IsAddOnLoaded", "LoadAddOn", "C_Map", "C_Timer", "UI%.Show", "D%.ShowScreen", "UI%.MayOpen", "setOpt", "getOpt",
	"W%.Opt", "hooksecurefunc", "type", "tonumber", "tostring", "select", "setmetatable", "W%.Words",
	-- a module's own function called by name (call("Ritual"), dr("SetStation")): an identifier, never words
	"%f[%w_]call", "%f[%w_]dr" }
local STAY_ENGLISH_FILES = { ["Core/Locale.lua"] = true, ["Core/Words.lua"] = true, ["Net/Transport.lua"] = true, ["Net/Base.lua"] = true, ["Core/Registry.lua"] = true }
local GAME_FILES = { ["Core/Places.lua"] = true, ["Core/Flights.lua"] = true, ["Core/FlightPaths.lua"] = true,
	["Core/FlightTimes.lua"] = true, ["Drive/Places.lua"] = true }
LIB.STAY_ENGLISH_FILES, LIB.GAME_FILES = STAY_ENGLISH_FILES, GAME_FILES

-- Not words to translate: the founders' character names (Core/Base.lua) and the like. Lower case, as compared.
local NOT_WORDS = { ["anita lift"] = true, ["farra way"] = true, ["hayley cab"] = true, ["wuber rocks"] = true }
LIB.NOT_WORDS = NOT_WORDS

local function pathish(t)
	return t:find("\\", 1, true) or t:find("/", 1, true) or t:find("%.tga$") or t:find("%.ttf$") or t:find("%.blp$")
		or t:find("Interface") or t:find("^[A-Z0-9_]+$") or t:find("^[a-z0-9_.:%-]+$") or t:find("^%%[a-z0-9.%%-]*$")
		or t:find("^|[cTtrA]")
end

-- The game's own names the code writes in English (the /cast name, by spell id in the game): never a key
local GAME_TEXTS = { ["Ritual of Summoning"] = true }

-- -> group ("key", "static", "concat", "format", "english", "game") or nil (not words)
function LIB.classify(file, s)
	local t = s.text:gsub("^%s+", ""):gsub("%s+$", "")
	if not t:find("%a%a") or pathish(t) or NOT_WORDS[t:lower()] then return nil end
	if not t:find(" ") then
		if not t:find("^%u%l+[%.!%?:]?$") or WIDGET[t] then return nil end
	end
	if keyKind(s.before) then return "key" end
	if STAY_ENGLISH_FILES[file] then return "english" end
	for _, c in ipairs(CODE_CALLS) do
		if s.before:find(c .. "%s*%(?%s*$") then return "english" end
	end
	if t:find("[Wuber]", 1, true) or t:find("[Wuber Eats]", 1, true) then return "english" end -- (the advert tags: sent in English)
	if GAME_FILES[file] or GAME_TEXTS[t] then return "game" end
	if s.before:find("%.%.%s*$") or (s.after or ""):find("^%s*%.%.") then return "concat" end
	if t:find("%%[%-%+ #0]*%d*%.?%d*[sdif]") then return "format" end
	return "static"
end

-- -> rows { file, line, group, text }
function LIB.inventory(root)
	root = root or ROOT
	local rows = {}
	for _, f in ipairs(LIB.addonFiles(root)) do
		local src = readAll(root .. "/Wuber/" .. f)
		if src then
			for _, s in ipairs(LIB.strings(src)) do
				local g = LIB.classify(f, s)
				if g then rows[#rows + 1] = { file = f, line = s.line, group = g, text = s.text } end
			end
		end
	end
	return rows
end

-- Every key a language file holds: the code's keys, then the static texts not converted yet (their English is
-- final: it becomes the key as it is), each once, under the file that first uses it.
-- -> list of { key, file, line, kind, uses, where, pending }, byKey, few (Russian's "plural few: " keys)
function LIB.allKeys(root)
	local keys, byKey = LIB.codeKeys(root)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = k end
	for _, r in ipairs(LIB.inventory(root)) do
		if (r.group == "static" or r.group == "format") and not byKey[r.text] then
			local k = { key = r.text, file = r.file, line = r.line, kind = "pending", uses = 1, where = { r.file .. ":" .. r.line }, pending = true }
			byKey[r.text] = k
			out[#out + 1] = k
		elseif (r.group == "static" or r.group == "format") and byKey[r.text].pending then
			local k = byKey[r.text]
			k.uses = k.uses + 1
			k.where[#k.where + 1] = r.file .. ":" .. r.line
		end
	end
	local few = {}
	for _, k in ipairs(keys) do
		if k.kind == "plural" and manyForm[k.key] then few[#few + 1] = "plural few: " .. k.key end
	end
	-- stable: first by the file's place in the .toc, then by line
	local order = {}
	for i, f in ipairs(LIB.addonFiles(root)) do order[f] = i end
	table.sort(out, function(a, b)
		local fa, fb = order[a.file] or 0, order[b.file] or 0
		if fa ~= fb then return fa < fb end
		if (a.pending and 1 or 0) ~= (b.pending and 1 or 0) then return not a.pending end
		if a.line ~= b.line then return a.line < b.line end
		return a.key < b.key
	end)
	return out, byKey, few
end

---------------------------------------------------------------------------
-- Language files
---------------------------------------------------------------------------

-- A Lua string literal for s, on one line.
local function quote(s)
	return '"' .. s:gsub("[%c\"\\]", function(c)
		if c == "\n" then return "\\n" end
		if c == "\t" then return "\\t" end
		if c == '"' then return '\\"' end
		if c == "\\" then return "\\\\" end
		return string.format("\\%03d", c:byte())
	end) .. '"'
end
LIB.quote = quote

local function decode(lit)
	local f = loadstring("return " .. lit)
	if not f then return nil end
	local ok, v = pcall(f)
	if ok and type(v) == "string" then return v end
	return nil
end

-- One "L[...] = ..." line -> "translated" | "untranslated" | "bad", key, value; nil when the line is not one.
local function entryLine(line)
	local dash, rest = line:match("^%s*(%-?%-?)%s*L%[(.*)$")
	if not rest then return nil end
	-- the key literal ends at the first unescaped quote followed by "]"
	local j = 2
	while j <= #rest do
		local c = rest:sub(j, j)
		if c == "\\" then j = j + 2
		elseif c == '"' then break
		else j = j + 1 end
	end
	local klit = rest:sub(1, j)
	local after = rest:sub(j + 1)
	local vlit = after:match("^%]%s*=%s*(\".*\")%s*$")
	if not vlit then return nil end
	local key, val = decode(klit), decode(vlit)
	if not key or not val then return "bad" end
	return (dash == "--") and "untranslated" or "translated", key, val
end
LIB.entryLine = entryLine

-- Reads a language file: -> { entries = { key -> { value, translated, line } }, order, dup, retired, bad }
function LIB.parseFile(src)
	local res = { entries = {}, order = {}, dup = {}, retired = {}, bad = {} }
	if not src then return res end
	local inRetired = false
	local ln = 0
	local notes = {}
	for line in (src .. "\n"):gmatch("([^\n]*)\n") do
		ln = ln + 1
		line = line:gsub("\r$", "")
		if line:find("^%s*%-%- No longer in the code") then inRetired = true end
		-- a translator's "-- note: ..." line (a shorter version, a question) stays above the entry it precedes
		if line:find("^%s*%-%- note:") then notes[#notes + 1] = (line:gsub("^%s+", "")) end
		local state, key, val = entryLine(line)
		if state == "bad" then
			res.bad[#res.bad + 1] = ln
		elseif key then
			if inRetired then
				res.retired[#res.retired + 1] = line
			else
				if res.entries[key] then res.dup[#res.dup + 1] = key end
				res.entries[key] = { value = val, translated = state == "translated", line = ln, notes = (#notes > 0) and notes or nil }
				res.order[#res.order + 1] = key
			end
			notes = {}
		elseif not line:find("^%s*%-%- note:") then
			notes = {}
		end
	end
	return res
end

local MODULE_HEADER = [[
-- Module: Locales.%s
-- Purpose: the %s (%s) words of Wuber, machine translated (corrections welcome); Core/Locale.lua runs them on
--   that client.
-- API: W.LocalePacks.%s
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: (none)
-- Standalone: yes
]]

local HEADER = [[
-- %s (%s): Wuber's words. Machine translated, corrections welcome (see "Translations" in CONTRIBUTING.md).
-- Written by tools/i18n/i18n.lua sync; the translations are yours.
-- Keys are the English text exactly as the code writes it: never change a key, translate the right-hand side.
-- A line starting "-- L[" is not translated yet and shows in English: remove the "-- " and write the
-- translation in place of the English. A key missing here shows in English.
-- Keep every %%s %%d %%.1f (or number them all: %%2$s %%1$d), every |cff......|r colour, |T...|t picture and \n
-- line break of the English. "context: text" keys: translate the text after the colon, in that meaning.
-- "plural few: ..." (Russian only): the form for 2-4, 22-24 ...; the key without it is the form for 5-20.
-- Lines are grouped under the file that first uses them; "not converted yet" groups are texts the code still
-- shows in English: translate them too, they will be used as they are. Words and context: docs/localisation/.
-- A line "-- note: ..." right above an entry (a shorter version, a doubt) is kept there by sync.
]]

function LIB.render(loc, keys, few, old)
	old = old or { entries = {}, retired = {} }
	local out = { string.format(MODULE_HEADER, loc, LIB.NAMES[loc] or loc, loc, loc) .. string.format(HEADER, LIB.NAMES[loc] or loc, loc) }
	out[#out + 1] = "local _, W = ..."
	out[#out + 1] = string.format("local Mod = W.Module(%q, {})", "Locales." .. loc)
	out[#out + 1] = "W.LocalePacks = W.LocalePacks or {}"
	out[#out + 1] = string.format("W.LocalePacks.%s = function(L)", loc)
	local used = {}
	local group
	local function line(key)
		used[key] = true
		local e = old.entries[key]
		local pre = (e and e.notes) and (table.concat(e.notes, "\n") .. "\n") or ""
		if e and e.translated then return pre .. "L[" .. quote(key) .. "] = " .. quote(e.value) end
		local english = key:match("^plural few: (.*)$") or key
		return pre .. "-- L[" .. quote(key) .. "] = " .. quote(english)
	end
	for _, k in ipairs(keys) do
		local g = k.file .. (k.pending and " (not converted yet)" or "")
		if g ~= group then
			out[#out + 1] = ""
			out[#out + 1] = "-- " .. g
			group = g
		end
		out[#out + 1] = line(k.key)
	end
	if loc == "ruRU" and #few > 0 then
		out[#out + 1] = ""
		out[#out + 1] = "-- Plural: the form for 2-4, 22-24 ... (W.Plural)"
		for _, key in ipairs(few) do out[#out + 1] = line(key) end
	end
	local retired = {}
	for _, l in ipairs(old.retired or {}) do retired[#retired + 1] = l end
	for key, e in pairs(old.entries) do
		if not used[key] and e.translated then retired[#retired + 1] = "-- L[" .. quote(key) .. "] = " .. quote(e.value) end
	end
	if #retired > 0 then
		table.sort(retired)
		out[#out + 1] = ""
		out[#out + 1] = "-- No longer in the code (its English changed or it went away): reuse or delete."
		for _, l in ipairs(retired) do out[#out + 1] = l end
	end
	out[#out + 1] = "end"
	out[#out + 1] = ""
	return table.concat(out, "\n")
end

function LIB.localePath(root, loc) return (root or ROOT) .. "/Wuber/Locales/" .. loc .. ".lua" end

function LIB.sync(root, locs)
	local keys, _, few = LIB.allKeys(root)
	for _, loc in ipairs(locs) do
		local path = LIB.localePath(root, loc)
		local old = LIB.parseFile(readAll(path))
		writeAll(path, LIB.render(loc, keys, few, old))
	end
	return #keys
end

---------------------------------------------------------------------------
-- Checks
---------------------------------------------------------------------------

local function utf8len(s)
	local _, n = s:gsub("[^\128-\191]", "")
	return n
end
LIB.utf8len = utf8len

-- The places of a format, in order: "s", "d", "i", "f" (a numbered one as "2$s"); "%%" skipped.
function LIB.formats(s)
	local out = {}
	for spec in s:gsub("%%%%", ""):gmatch("%%([%d%$%-%+ #%.]*[sdif])") do
		out[#out + 1] = (spec:match("^(%d+%$)") or "") .. spec:sub(-1)
	end
	return out
end

-- The places as the arguments they read, in argument order (numbered ones put in their place).
local function argTypes(s)
	local f = LIB.formats(s)
	local numbered, plain = {}, {}
	for _, p in ipairs(f) do
		local i = p:match("^(%d+)%$")
		if i then numbered[tonumber(i)] = p:sub(-1) else plain[#plain + 1] = p:sub(-1) end
	end
	if next(numbered) then
		if #plain > 0 then return nil, "mixes numbered and plain places" end
		local out = {}
		for i = 1, #f do
			if not numbered[i] then return nil, "numbered places skip %" .. i .. "$" end
			out[i] = numbered[i]
		end
		return out
	end
	return plain
end
LIB.argTypes = argTypes

local function norm(t) return (t == "i") and "d" or t end

-- Colour codes, pictures and line breaks: the same count of each.
local function tokens(s)
	local _, c = s:gsub("|c%x%x%x%x%x%x%x%x", "")
	local _, r = s:gsub("|r", "")
	local _, t = s:gsub("|T.-|t", "")
	local _, n = s:gsub("\n", "")
	local _, bn = s:gsub("|n", "")
	return { colour = c, reset = r, picture = t, newline = n + bn }
end

-- Words a translation may never hold: a web address (Wuber sends players to no site).
-- (21 Dec 2026, the maintainer: the word "free" is allowed, in English and every translation.)
LIB.BANNED_ANY = { "www%.", "https?:", "%.com", "discord%.gg" }

-- One language file against the keys. -> fails, warns, { keys, translated }
function LIB.checkFile(loc, src, keys, few, opts)
	opts = opts or {}
	local fails, warns = {}, {}
	if not src then
		fails[1] = loc .. ": no file Wuber/Locales/" .. loc .. ".lua"
		return fails, warns, { keys = #keys, translated = 0 }
	end
	local parsed = LIB.parseFile(src)
	local chunk, err = loadstring(src, "=" .. loc)
	if not chunk then
		fails[#fails + 1] = loc .. ": does not compile: " .. tostring(err)
	else
		local W = { Module = function() return {} end }
		local okRun, e2 = pcall(chunk, "Wuber", W)
		local fn = okRun and W.LocalePacks and W.LocalePacks[loc]
		if not okRun then fails[#fails + 1] = loc .. ": does not run: " .. tostring(e2)
		elseif type(fn) ~= "function" then fails[#fails + 1] = loc .. ": sets no W.LocalePacks." .. loc
		else
			local okL, e3 = pcall(fn, {})
			if not okL then fails[#fails + 1] = loc .. ": its function fails: " .. tostring(e3) end
		end
	end
	for _, ln in ipairs(parsed.bad) do fails[#fails + 1] = loc .. ":" .. ln .. " a line the tools cannot read" end
	for _, key in ipairs(parsed.dup) do fails[#fails + 1] = loc .. ": key set twice: " .. quote(key) end
	local want = {}
	for _, k in ipairs(keys) do want[k.key] = k end
	if loc == "ruRU" then for _, key in ipairs(few) do want[key] = { key = key, kind = "few" } end end
	-- opts.lenient (the test suite): a text not converted yet may be missing and a line the code lost may stay, so
	-- a pull request that adds or changes English elsewhere does not need a sync; the converted keys must be there.
	for _, k in ipairs(keys) do
		if not parsed.entries[k.key] and not (opts.lenient and k.pending) then
			fails[#fails + 1] = loc .. ": missing key " .. quote(k.key)
		end
	end
	if loc == "ruRU" then
		for _, key in ipairs(few) do
			if not parsed.entries[key] then fails[#fails + 1] = loc .. ": missing key " .. quote(key) end
		end
	end
	local translated = 0
	for _, key in ipairs(parsed.order) do
		local e = parsed.entries[key]
		if not want[key] then
			if not opts.lenient then fails[#fails + 1] = loc .. ":" .. e.line .. " extra key (not in the code): " .. quote(key) end
		end
		if e.translated and (want[key] or opts.lenient) then
			translated = translated + 1
			local english = key:match("^plural few: (.*)$") or key
			if want[key] and want[key].kind == "LC" then english = key:match("^.-: (.*)$") or key end
			-- A plain label (W.L, W.LC, a text not converted yet) is shown as it is, so its places only count when the
			-- English plainly has one ("%s", "%d"): "10% for" is a percent sign, not the place "% f".
			local kind = want[key] and want[key].kind or "L"
			local formatted = kind == "Lf" or kind == "few" or tostring(kind):find("^Plural")
				or english:gsub("%%%%", ""):find("%%[%d%$%-%+#%.]*[sdif]")
			local a = argTypes(english)
			local b, errB = argTypes(e.value)
			if not formatted then
				a, b = nil, b or {}
			end
			if not b then
				fails[#fails + 1] = loc .. ":" .. e.line .. " format: " .. errB .. ": " .. quote(e.value)
			elseif a then
				local same = #a == #b
				for i = 1, math.max(#a, #b) do
					if norm(a[i]) ~= norm(b[i]) then same = false end
				end
				if not same then
					fails[#fails + 1] = string.format("%s:%d format places differ from the English (%s vs %s): %s", loc, e.line,
						table.concat(a, ","), table.concat(b, ","), quote(key))
				end
			end
			local ta, tb = tokens(english), tokens(e.value)
			for _, what in ipairs({ "colour", "reset", "picture", "newline" }) do
				if ta[what] ~= tb[what] then
					fails[#fails + 1] = string.format("%s:%d %s codes differ from the English (%d vs %d): %s", loc, e.line, what,
						ta[what], tb[what], quote(key))
				end
			end
			local low = e.value:lower()
			for _, p in ipairs(LIB.BANNED_ANY) do
				if low:find(p) and not english:lower():find(p) then
					fails[#fails + 1] = loc .. ":" .. e.line .. " banned word (" .. p .. "): " .. quote(e.value)
				end
			end
			local max = opts.widths and opts.widths[key]
			if max and utf8len(e.value) > max then
				fails[#fails + 1] = string.format("%s:%d too long for its place (%d characters, at most %d): %s", loc, e.line,
					utf8len(e.value), max, quote(e.value))
			end
			if opts.glossary then
				for term, words in pairs(opts.glossary) do
					local wd = type(words) == "table" and words[loc]
					if type(wd) == "string" and english:lower():find("%f[%a]" .. term:gsub("%p", "%%%0") .. "s?%f[%A]")
						and not low:find(wd:lower(), 1, true) then
						warns[#warns + 1] = string.format("%s:%d glossary: %q is %q: %s", loc, e.line, term, wd, quote(e.value))
					end
				end
			end
		end
	end
	return fails, warns, { keys = #keys, translated = translated }
end

function LIB.loadData(root, rel)
	local chunk = loadfile((root or ROOT) .. "/" .. rel)
	if not chunk then return nil end
	local ok, t = pcall(chunk)
	return ok and t or nil
end

function LIB.check(root, locs, lenient)
	local keys, _, few = LIB.allKeys(root)
	local opts = { lenient = lenient, widths = LIB.loadData(root, "docs/localisation/widths.lua"), glossary = LIB.loadData(root, "docs/localisation/glossary.lua") }
	local allFails, allWarns, counts = {}, {}, {}
	for _, loc in ipairs(locs) do
		local f, w, c = LIB.checkFile(loc, readAll(LIB.localePath(root, loc)), keys, few, opts)
		for _, x in ipairs(f) do allFails[#allFails + 1] = x end
		for _, x in ipairs(w) do allWarns[#allWarns + 1] = x end
		counts[loc] = c
	end
	return allFails, allWarns, counts, #keys
end

---------------------------------------------------------------------------
-- KEYS.md: every key with where it shows and what to keep
---------------------------------------------------------------------------

local function where(k)
	local w = k.where[1]
	if #k.where > 1 then w = w .. " (+" .. (#k.where - 1) .. ")" end
	return w
end

local function cell(s) return (s:gsub("\n", "\\n"):gsub("|", "&#124;")) end

function LIB.keysMd(root)
	local keys, _, few = LIB.allKeys(root)
	local widths = LIB.loadData(root, "docs/localisation/widths.lua") or {}
	local notes = LIB.loadData(root, "docs/localisation/notes.lua") or {}
	local glossary = LIB.loadData(root, "docs/localisation/glossary.lua") or {}
	local out = {
		"# Wuber's translation keys",
		"",
		"Written by \96lua5.1 tools/i18n/i18n.lua keysmd\96; do not edit by hand (context notes: \96docs/localisation/notes.lua\96,",
		"widths: \96docs/localisation/widths.lua\96). Each key is the English text exactly as the code writes it. How to",
		"translate: \96docs/localisation/README.md\96; the shared words: \96docs/localisation/GLOSSARY.md\96.",
		"",
		"Columns: **where** is the file and line that first shows it (and how many other places use it);",
		"**kind**: \96label\96 (a short text on a button, tab or heading: keep it short), \96sentence\96, \96format\96 (holds",
		"places a name or number fills: keep each \96%s\96 / \96%d\96 of the same kind, or number them all \96%2$s %1$d\96),",
		"\96plural\96 (one form of W.Plural; Russian also has \96plural few:\96), \96context\96 (\96context: text\96: translate",
		"the text after the colon in that meaning), \96pending\96 (the code still shows it in English as it is; it will",
		"use this key once converted); **places**: the format places to keep; **max**: the most characters that fit,",
		"where known (else keep a label within about 1.3 times the English); **notes**: context, and where a game",
		"word comes from the client instead.",
		"",
		string.format("%d keys (ruRU has %d more: the plural few forms).", #keys, #few),
		"",
		"| key | where | kind | places | max | notes |",
		"|---|---|---|---|---|---|",
	}
	for _, k in ipairs(keys) do
		local f = LIB.formats(k.key)
		local kind = k.kind
		local pend = kind == "pending"
		if kind == "L" or pend then
			if #f > 0 then kind = "format"
			elseif not k.key:find("[%.!%?:]$") and #k.key <= 24 then kind = "label"
			else kind = "sentence" end
			if pend then kind = "pending, " .. kind end
		elseif kind == "Lf" then kind = "format"
		elseif kind == "LC" then kind = "context" end
		local note = notes[k.key] or ""
		local low = k.key:lower()
		local terms = {}
		for term in pairs(glossary) do
			if low:find("%f[%a]" .. term:gsub("%p", "%%%0") .. "s?%f[%A]") then terms[#terms + 1] = term end
		end
		if #terms > 0 then
			table.sort(terms)
			note = (note ~= "" and (note .. "; ") or "") .. "glossary: " .. table.concat(terms, ", ")
		end
		out[#out + 1] = string.format("| %s | %s | %s | %s | %s | %s |", cell(k.key), where(k), kind,
			#f > 0 and table.concat(f, " ") or "", widths[k.key] and tostring(widths[k.key]) or "", cell(note))
	end
	out[#out + 1] = ""
	return table.concat(out, "\n"), #keys
end

---------------------------------------------------------------------------
-- Command line
---------------------------------------------------------------------------

local function main(args)
	local cmd = args[1]
	local rest = {}
	local i = 2
	while i <= #args do
		if args[i] == "--root" then ROOT = args[i + 1]; i = i + 2
		else rest[#rest + 1] = args[i]; i = i + 1 end
	end
	local locs = {}
	for _, a in ipairs(rest) do if a:find("^%a%a%u%u$") then locs[#locs + 1] = a end end
	if #locs == 0 then locs = LIB.LOCALES end
	if cmd == "keys" then
		local keys = LIB.codeKeys(ROOT)
		for _, k in ipairs(keys) do print(where(k) .. "\t" .. k.kind .. "\t" .. quote(k.key)) end
		print(#keys .. " keys in the code")
	elseif cmd == "inventory" then
		local rows = LIB.inventory(ROOT)
		local groups, distinct, per = {}, {}, {}
		for _, r in ipairs(rows) do
			groups[r.group] = (groups[r.group] or 0) + 1
			if r.group == "static" or r.group == "format" or r.group == "key" then distinct[r.text] = true end
			per[r.file] = per[r.file] or {}
			per[r.file][r.group] = (per[r.file][r.group] or 0) + 1
		end
		local nd = 0
		for _ in pairs(distinct) do nd = nd + 1 end
		local g = {}
		for k, v in pairs(groups) do g[#g + 1] = k .. " " .. v end
		table.sort(g)
		print(string.format("inventory: %d literals; %s; %d distinct key/static/format texts", #rows, table.concat(g, ", "), nd))
		for _, a in ipairs(rest) do
			if a == "--by-file" then
				local files = {}
				for f in pairs(per) do files[#files + 1] = f end
				table.sort(files)
				for _, f in ipairs(files) do
					local parts = {}
					for k, v in pairs(per[f]) do parts[#parts + 1] = k .. "=" .. v end
					table.sort(parts)
					print(string.format("  %-34s %s", f, table.concat(parts, " ")))
				end
			elseif a == "--rows" then
				for _, r in ipairs(rows) do print(r.file .. ":" .. r.line .. "\t" .. r.group .. "\t" .. quote(r.text)) end
			end
		end
	elseif cmd == "sync" then
		local n = LIB.sync(ROOT, locs)
		print(string.format("sync: %d keys written to %d language files", n, #locs))
	elseif cmd == "check" then
		local lenient = false
		for _, a in ipairs(rest) do if a == "--lenient" then lenient = true end end
		local fails, warns, counts, n = LIB.check(ROOT, locs, lenient)
		for _, f in ipairs(fails) do print("FAIL " .. f) end
		for _, w in ipairs(warns) do print("WARN " .. w) end
		for _, loc in ipairs(locs) do
			local c = counts[loc]
			print(string.format("  %s %-24s %d of %d translated", loc, LIB.NAMES[loc] or "", c.translated, n))
		end
		print(string.format("i18n check: %d languages, %d keys, %d failures, %d warnings", #locs, n, #fails, #warns))
		if #fails > 0 then os.exit(1) end
	elseif cmd == "keysmd" then
		local md, n = LIB.keysMd(ROOT)
		writeAll(ROOT .. "/docs/localisation/KEYS.md", md)
		print("keysmd: " .. n .. " keys written to docs/localisation/KEYS.md")
	elseif cmd == "sample" then
		local loc, src = rest[1], readAll(rest[2] or "")
		assert(loc and src, "usage: sample <locale> <file.lua>")
		local add = LIB.parseFile(src)
		local path = LIB.localePath(ROOT, loc)
		local old = LIB.parseFile(readAll(path))
		local n = 0
		for key, e in pairs(add.entries) do
			if e.translated then old.entries[key] = e; n = n + 1 end
		end
		local keys, _, few = LIB.allKeys(ROOT)
		writeAll(path, LIB.render(loc, keys, few, old))
		print(string.format("sample: %d translations merged into %s", n, path))
	else
		print("usage: lua5.1 tools/i18n/i18n.lua keys|inventory [--by-file|--rows]|sync|check|keysmd|sample [<locale>...] [--root dir]")
		os.exit(2)
	end
end

if (...) == "--lib" then return LIB end
main({ ... })
